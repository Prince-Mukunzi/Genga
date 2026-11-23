"use client"

import { Cancel01Icon, Loading03Icon, Tick02Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { Fragment, type ReactNode, useEffect, useRef } from "react"

import { springs } from "@/components/motion/springs"
import type { ChatMessage, Pending } from "@/hooks/use-agent"
import { TOOLS, type ToolCall, isToolName } from "@/lib/agent/catalog"
import { useNames } from "@/hooks/use-names"
import { shortId } from "@/lib/usage"
import { cn } from "@/lib/utils"

const INLINE = /\[([^\]]+)\]\((#[^)\s]+)\)|\*\*([^*]+)\*\*|`([^`]+)`/g

function inline(text: string): ReactNode[] {
  const out: ReactNode[] = []
  let last = 0
  for (const m of text.matchAll(INLINE)) {
    out.push(text.slice(last, m.index))
    if (m[1] && m[2]) {
      out.push(
        <a key={m.index} href={m[2]} className="text-genga-brand underline-offset-2 hover:underline">
          {m[1]}
        </a>,
      )
    } else if (m[3]) out.push(<strong key={m.index} className="font-medium">{m[3]}</strong>)
    else if (m[4]) out.push(<code key={m.index} className="rounded bg-genga-elevated px-1 font-mono text-[12px]">{m[4]}</code>)
    last = m.index + m[0].length
  }
  out.push(text.slice(last))
  return out
}

// The model is told to be terse, so only links, bold, code and bullets need rendering.
function Rich({ text }: { text: string }) {
  const lines = text.trim().split("\n")
  return (
    <div className="flex flex-col gap-1 text-sm leading-6">
      {lines.map((line, i) => {
        const bullet = /^\s*(?:[-*•]|\d+\.)\s+(.*)$/.exec(line)
        if (bullet) {
          return (
            <div key={i} className="flex gap-2 pl-1">
              <span className="text-muted-foreground">·</span>
              <span>{inline(bullet[1] ?? "")}</span>
            </div>
          )
        }
        return line.trim() ? <p key={i}>{inline(line.replace(/^#+\s*/, ""))}</p> : null
      })}
    </div>
  )
}

function argSummary(args: string): string {
  try {
    const parsed: unknown = JSON.parse(args || "{}")
    if (typeof parsed !== "object" || parsed === null) return ""
    const values = Object.values(parsed).filter((v): v is string | number => typeof v === "string" || typeof v === "number")
    return values.map(String).filter(Boolean).join(" · ").slice(0, 60)
  } catch {
    return ""
  }
}

function Step({ call, result, running }: { call: ToolCall; result: string | undefined; running: boolean }) {
  const name = call.function.name
  const label = isToolName(name) ? TOOLS[name].label : name
  const failed = result !== undefined && /^\{"(error|cancelled)"/.test(result)
  const icon = running || result === undefined ? Loading03Icon : failed ? Cancel01Icon : Tick02Icon
  return (
    <div className="flex items-center gap-2 text-xs text-muted-foreground">
      <HugeiconsIcon icon={icon} size={13} className={cn((running || result === undefined) && "animate-spin", failed && "text-genga-red")} />
      <span className="text-foreground/80">{label}</span>
      <span className="truncate">{argSummary(call.function.arguments)}</span>
    </div>
  )
}

function Confirm({ pending }: { pending: Pending }) {
  const tool = TOOLS[pending.name]
  const danger = pending.name === "delete_phone_data"
  const id = typeof pending.args.id === "string" ? pending.args.id : null
  const names = useNames(id ? [id] : [])
  return (
    <motion.div
      initial={{ opacity: 0, y: 6 }}
      animate={{ opacity: 1, y: 0 }}
      transition={springs.snappy}
      className="flex flex-col gap-3 rounded-2xl border border-border bg-card p-3"
    >
      <div className="flex flex-col gap-1">
        <p className="text-sm font-medium">{tool.label}?</p>
        {Object.entries(pending.args).map(([k, v]) => (
          <p key={k} className="text-xs text-muted-foreground">
            <span className="text-foreground/70">{k === "id" ? "for" : k}</span> {k === "id" && id ? (names[id] ?? shortId(id)) : String(v)}
          </p>
        ))}
        {danger && <p className="text-xs text-genga-red">This can&apos;t be undone.</p>}
      </div>
      <div className="flex justify-end gap-2">
        <button onClick={() => pending.resolve(false)} className="h-8 rounded-full px-3.5 text-sm text-muted-foreground hover:text-foreground">
          Cancel
        </button>
        <button
          onClick={() => pending.resolve(true)}
          className={cn(
            "h-8 rounded-full px-3.5 text-sm font-medium",
            danger ? "bg-genga-red/15 text-genga-red" : "bg-primary text-primary-foreground",
          )}
        >
          {danger ? "Delete" : "Approve"}
        </button>
      </div>
    </motion.div>
  )
}

export function Messages({
  messages,
  busy,
  pending,
  running,
  error,
  className,
}: {
  messages: ChatMessage[]
  busy: boolean
  pending: Pending | null
  running: string | null
  error: string | null
  className?: string
}) {
  const end = useRef<HTMLDivElement>(null)
  const results = new Map(messages.flatMap((m) => (m.role === "tool" ? [[m.tool_call_id, m.content] as const] : [])))
  const thinking = busy && !pending && running === null && messages.at(-1)?.role !== "tool"

  useEffect(() => {
    end.current?.scrollIntoView({ block: "end" })
  }, [messages.length, pending, error, thinking])

  return (
    <div className={cn("flex flex-col gap-4 overflow-y-auto", className)}>
      {messages.map((m, i) => (
        <Fragment key={i}>
          {m.role === "user" && (
            <div className="ml-auto max-w-[85%] rounded-2xl rounded-br-md bg-genga-elevated px-3.5 py-2 text-sm whitespace-pre-wrap">
              {m.display ?? m.content}
            </div>
          )}
          {m.role === "assistant" && (
            <div className="flex flex-col gap-1.5">
              {m.tool_calls?.map((c) => <Step key={c.id} call={c} result={results.get(c.id)} running={running === c.id} />)}
              {m.content && <Rich text={m.content} />}
            </div>
          )}
        </Fragment>
      ))}
      {pending && <Confirm pending={pending} />}
      {thinking && (
        <motion.div
          className="flex gap-1 py-2"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
        >
          {[0, 1, 2].map((d) => (
            <motion.span
              key={d}
              className="size-1.5 rounded-full bg-muted-foreground"
              animate={{ opacity: [0.3, 1, 0.3] }}
              transition={{ duration: 1, repeat: Infinity, delay: d * 0.15 }}
            />
          ))}
        </motion.div>
      )}
      {error && <p className="text-sm text-genga-red">{error}</p>}
      <div ref={end} />
    </div>
  )
}
