"use client"

import { useCallback, useEffect, useRef, useState } from "react"
import { z } from "zod"

import { type ApiMessage, type ToolCall, type ToolName, TOOLS, agentReply, apiMessage, isToolName } from "@/lib/agent/catalog"
import { type ToolContext, runTool } from "@/lib/agent/run-tool"
import { auth } from "@/lib/firebase"

const chatMessage = z.intersection(apiMessage, z.object({ display: z.string().optional() }))
const chatSchema = z.object({
  id: z.string(),
  title: z.string(),
  named: z.boolean().default(false),
  updatedAt: z.number(),
  messages: z.array(chatMessage),
})

export type ChatMessage = z.infer<typeof chatMessage>
export type Chat = z.output<typeof chatSchema>
export type Mention = { label: string; token: string }
export type Pending = { call: ToolCall; name: ToolName; args: Record<string, unknown>; resolve: (ok: boolean) => void }

const KEY = "genga-admin-agent-chats"
const MAX_CHATS = 30
const MAX_STEPS = 6
const RESULT_CHARS = 6000
const OLD_RESULT_CHARS = 300

function loadChats(): Chat[] {
  try {
    const r = z.array(chatSchema).safeParse(JSON.parse(localStorage.getItem(KEY) ?? "[]"))
    return r.success ? r.data : []
  } catch {
    return []
  }
}

function saveChats(chats: Chat[]) {
  try {
    localStorage.setItem(KEY, JSON.stringify(chats.slice(0, MAX_CHATS)))
  } catch {}
}

// Results from earlier turns are cut short: the model rarely needs them
// again, and they are most of the tokens in a long chat.
function forApi(messages: ChatMessage[]): ApiMessage[] {
  const recent = messages.slice(-40)
  const start = Math.max(0, recent.findIndex((m) => m.role === "user"))
  const lastUser = recent.findLastIndex((m) => m.role === "user")
  return recent.slice(start).map((m, i): ApiMessage => {
    if (m.role === "user") return { role: "user", content: m.content }
    if (m.role === "tool") {
      const content = i + start < lastUser ? m.content.slice(0, OLD_RESULT_CHARS) : m.content
      return { role: "tool", tool_call_id: m.tool_call_id, content }
    }
    return m.tool_calls ? { role: "assistant", content: m.content, tool_calls: m.tool_calls } : { role: "assistant", content: m.content }
  })
}

async function post(path: string, body: object, signal?: AbortSignal): Promise<unknown> {
  const token = await auth.currentUser?.getIdToken()
  if (!token) throw new Error("Signed out.")
  const res = await fetch(path, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify(body),
    ...(signal ? { signal } : {}),
  })
  const json: unknown = await res.json().catch(() => null)
  if (!res.ok) {
    const error = z.object({ error: z.string() }).safeParse(json)
    throw new Error(error.success ? error.data.error : `Agent failed (${res.status}).`)
  }
  return json
}

async function ask(messages: ApiMessage[], force: ToolName | null, signal: AbortSignal) {
  return agentReply.parse(await post("/api/agent", force ? { messages, force } : { messages }, signal)).message
}

async function nameChat(question: string, answer: string): Promise<string> {
  const json = await post("/api/agent/title", { question: question.slice(0, 600), answer: answer.slice(0, 600) })
  return z.object({ title: z.string() }).parse(json).title
}

function parseArgs(raw: string): Record<string, unknown> {
  const r = z.record(z.string(), z.unknown()).safeParse(JSON.parse(raw || "{}"))
  return r.success ? r.data : {}
}

export function useAgent(ctx: ToolContext) {
  const [chats, setChats] = useState<Chat[]>(loadChats)
  const [activeId, setActiveId] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [pending, setPending] = useState<Pending | null>(null)
  const [running, setRunning] = useState<string | null>(null)
  const abort = useRef<AbortController | null>(null)
  const ctxRef = useRef(ctx)
  useEffect(() => {
    ctxRef.current = ctx
  }, [ctx])

  const commit = useCallback((id: string, messages: ChatMessage[]) => {
    setChats((all) => {
      const prev = all.find((c) => c.id === id)
      const first = messages.find((m) => m.role === "user")
      const title = prev?.title ?? (first?.display ?? (first?.role === "user" ? first.content : "")).slice(0, 48)
      const next = [{ id, title, named: prev?.named ?? false, updatedAt: Date.now(), messages }, ...all.filter((c) => c.id !== id)]
      saveChats(next)
      return next
    })
  }, [])

  const rename = useCallback((id: string, title: string) => {
    setChats((all) => {
      const next = all.map((c) => (c.id === id ? { ...c, title, named: true } : c))
      saveChats(next)
      return next
    })
  }, [])

  // One small extra request per chat, after its first real answer.
  const nameIfNeeded = useCallback(
    async (id: string, log: ChatMessage[]) => {
      const question = log.find((m) => m.role === "user")
      const answer = log.find((m) => m.role === "assistant" && m.content)
      if (question?.role !== "user" || answer?.role !== "assistant" || !answer.content) return
      try {
        rename(id, await nameChat(question.display ?? question.content, answer.content))
      } catch {}
    },
    [rename],
  )

  // Chats from before naming existed get a name too, one at a time.
  const backfilled = useRef(false)
  useEffect(() => {
    if (backfilled.current) return
    backfilled.current = true
    const unnamed = chats.filter((c) => !c.named).slice(0, 10)
    void (async () => {
      for (const c of unnamed) await nameIfNeeded(c.id, c.messages)
    })()
  }, [chats, nameIfNeeded])

  const execute = useCallback(async (call: ToolCall, signal: AbortSignal): Promise<string | null> => {
    const name = call.function.name
    if (!isToolName(name)) return JSON.stringify({ error: `Unknown tool ${name}.` })
    let args: Record<string, unknown>
    try {
      args = parseArgs(call.function.arguments)
    } catch {
      return JSON.stringify({ error: "Arguments were not valid JSON." })
    }
    if (TOOLS[name].write) {
      const ok = await new Promise<boolean>((resolve) => {
        setPending({ call, name, args, resolve })
        signal.addEventListener("abort", () => resolve(false), { once: true })
      })
      setPending(null)
      if (!ok) return null
    }
    setRunning(call.id)
    try {
      return JSON.stringify(await runTool(name, args, ctxRef.current)).slice(0, RESULT_CHARS)
    } catch (e) {
      return JSON.stringify({ error: e instanceof Error ? e.message : "Tool failed." })
    } finally {
      setRunning(null)
    }
  }, [])

  const send = useCallback(
    async (text: string, mentions: Mention[], force: ToolName | null) => {
      const display = text.trim()
      if (!display || busy) return
      let content = display
      for (const m of mentions) content = content.replace(m.label, m.token)

      const id = activeId ?? crypto.randomUUID()
      setActiveId(id)
      const log: ChatMessage[] = [...(chats.find((c) => c.id === id)?.messages ?? []), { role: "user", content, display }]
      commit(id, log)

      const controller = new AbortController()
      abort.current = controller
      setBusy(true)
      setError(null)
      try {
        for (let step = 0; step < MAX_STEPS; step++) {
          const reply = await ask(forApi(log), step === 0 ? force : null, controller.signal)
          const calls = reply.tool_calls ?? []
          log.push(calls.length ? { role: "assistant", content: reply.content, tool_calls: calls } : { role: "assistant", content: reply.content })
          commit(id, [...log])
          if (calls.length === 0) break

          let cancelled = false
          for (const call of calls) {
            const result = cancelled ? null : await execute(call, controller.signal)
            if (result === null) cancelled = true
            log.push({ role: "tool", tool_call_id: call.id, content: result ?? JSON.stringify({ cancelled: true }) })
          }
          commit(id, [...log])
          if (cancelled) {
            log.push({ role: "assistant", content: "Cancelled." })
            commit(id, [...log])
            break
          }
        }
        if (!chats.find((c) => c.id === id)?.named) void nameIfNeeded(id, log)
      } catch (e) {
        if (!controller.signal.aborted) setError(e instanceof Error ? e.message : "Something went wrong.")
      } finally {
        abort.current = null
        setBusy(false)
      }
    },
    [activeId, busy, chats, commit, execute, nameIfNeeded],
  )

  const stop = useCallback(() => abort.current?.abort(), [])

  const newChat = useCallback(() => {
    abort.current?.abort()
    setActiveId(null)
    setError(null)
  }, [])

  const selectChat = useCallback((id: string) => {
    abort.current?.abort()
    setActiveId(id)
    setError(null)
  }, [])

  const deleteChat = useCallback((id: string) => {
    setChats((all) => {
      const next = all.filter((c) => c.id !== id)
      saveChats(next)
      return next
    })
    setActiveId((a) => (a === id ? null : a))
  }, [])

  const chat = chats.find((c) => c.id === activeId) ?? null
  return { chats, chat, busy, error, pending, running, send, stop, newChat, selectChat, deleteChat }
}
