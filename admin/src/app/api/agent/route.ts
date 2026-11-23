import { z } from "zod"

import { agentRequest, groqTools } from "@/lib/agent/catalog"
import { env } from "@/lib/env"

const serverEnv = z.object({
  GROQ_API_KEY: z.string().min(1),
  GROQ_MODEL: z.string().min(1).default("openai/gpt-oss-120b"),
})

const groqReply = z.object({
  choices: z.array(z.object({ message: z.object({ content: z.string().nullable().optional(), tool_calls: z.array(z.unknown()).optional() }) })).min(1),
})

const SYSTEM = `You are the Genga admin agent. Genga is a personal finance app in Rwanda; this dashboard shows usage its users share.
Style: fewest words that fully answer. No greetings, filler, caveats or restating. Lead with the number or fact. Short lists only when listing.
Data: always use tools, never guess. Amounts are RWF. Mentions arrive as @Name(kind:id); use that id directly.
Links: people as [Name](#person/ID); spaces and groups by their given link.
Changes: call the write tool directly; the admin approves it in the UI. After it runs, confirm in a few words.`

const ADMIN_TTL = 5 * 60_000
const admins = new Map<string, number>()

// The rules only let listed admins read config/admins, so a successful read
// with the caller's own token is the admin check.
async function isAdmin(token: string): Promise<boolean> {
  const now = Date.now()
  if ((admins.get(token) ?? 0) > now) return true
  for (const [t, until] of admins) if (until <= now) admins.delete(t)

  const base = env.NEXT_PUBLIC_USE_EMULATORS === "true" ? "http://127.0.0.1:8080" : "https://firestore.googleapis.com"
  const url = `${base}/v1/projects/${env.NEXT_PUBLIC_FIREBASE_PROJECT_ID}/databases/(default)/documents/config/admins`
  const res = await fetch(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(5000) })
  if (res.ok) admins.set(token, now + ADMIN_TTL)
  return res.ok
}

async function callGroq(key: string, payload: object): Promise<Response> {
  for (let attempt = 0; ; attempt++) {
    const res = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify(payload),
      signal: AbortSignal.timeout(30_000),
    })
    if (attempt >= 1 || (res.status !== 429 && res.status < 500)) return res
    await new Promise((r) => setTimeout(r, 800))
  }
}

const fail = (status: number, error: string) => Response.json({ error }, { status })

export async function POST(req: Request) {
  const config = serverEnv.safeParse(process.env)
  if (!config.success) return fail(503, "Set GROQ_API_KEY in admin/.env.local to use the agent.")

  const token = req.headers.get("authorization")?.replace(/^Bearer /, "")
  if (!token || !(await isAdmin(token))) return fail(403, "Not an admin.")

  const body = agentRequest.safeParse(await req.json().catch(() => null))
  if (!body.success) return fail(400, "Bad request.")

  const { GROQ_API_KEY, GROQ_MODEL } = config.data
  const { messages, force } = body.data
  const today = new Date().toISOString().slice(0, 10)

  const res = await callGroq(GROQ_API_KEY, {
    model: GROQ_MODEL,
    messages: [{ role: "system", content: `${SYSTEM}\nToday: ${today}.` }, ...messages],
    tools: groqTools(),
    tool_choice: force ? { type: "function", function: { name: force } } : "auto",
    temperature: 0.2,
    max_completion_tokens: 1024,
    ...(GROQ_MODEL.startsWith("openai/gpt-oss") ? { reasoning_effort: "low", include_reasoning: false } : {}),
  })

  if (!res.ok) {
    const detail = await res.text().catch(() => "")
    return fail(502, res.status === 429 ? "Groq rate limit hit. Try again in a moment." : `Groq error ${res.status}. ${detail.slice(0, 200)}`)
  }

  const parsed = groqReply.safeParse(await res.json())
  if (!parsed.success) return fail(502, "Unexpected reply from Groq.")
  const message = parsed.data.choices[0]?.message
  return Response.json({ message: { content: message?.content ?? null, tool_calls: message?.tool_calls } })
}
