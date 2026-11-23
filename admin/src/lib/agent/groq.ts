import { z } from "zod"

import { env } from "@/lib/env"

const serverEnv = z.object({
  GROQ_API_KEY: z.string().min(1),
  GROQ_MODEL: z.string().min(1).default("openai/gpt-oss-120b"),
})

export type GroqConfig = z.infer<typeof serverEnv>

const groqReply = z.object({
  choices: z.array(z.object({ message: z.object({ content: z.string().nullable().optional(), tool_calls: z.array(z.unknown()).optional() }) })).min(1),
})

export type GroqMessage = z.infer<typeof groqReply>["choices"][number]["message"]

export const fail = (status: number, error: string) => Response.json({ error }, { status })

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

// Returns the config when the caller may use the agent, or the response to send instead.
export async function authorize(req: Request): Promise<GroqConfig | Response> {
  const config = serverEnv.safeParse(process.env)
  if (!config.success) return fail(503, "Set GROQ_API_KEY in admin/.env.local to use the agent.")
  const token = req.headers.get("authorization")?.replace(/^Bearer /, "")
  if (!token || !(await isAdmin(token))) return fail(403, "Not an admin.")
  return config.data
}

async function post(key: string, payload: object): Promise<Response> {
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

export async function complete(
  config: GroqConfig,
  payload: object,
  effort: "low" | "medium" = "low",
): Promise<GroqMessage | Response> {
  const res = await post(config.GROQ_API_KEY, {
    model: config.GROQ_MODEL,
    temperature: 0.2,
    ...(config.GROQ_MODEL.startsWith("openai/gpt-oss") ? { reasoning_effort: effort, include_reasoning: false } : {}),
    ...payload,
  })
  if (!res.ok) {
    const detail = await res.text().catch(() => "")
    return fail(502, res.status === 429 ? "Groq rate limit hit. Try again in a moment." : `Groq error ${res.status}. ${detail.slice(0, 200)}`)
  }
  const parsed = groqReply.safeParse(await res.json())
  const message = parsed.success ? parsed.data.choices[0]?.message : undefined
  return message ?? fail(502, "Unexpected reply from Groq.")
}
