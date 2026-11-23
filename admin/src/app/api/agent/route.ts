import { agentRequest, groqTools } from "@/lib/agent/catalog"
import { authorize, complete, fail } from "@/lib/agent/groq"

const SYSTEM = `You are the Genga admin agent. Genga is a personal finance app in Rwanda; this dashboard shows usage its users share.
Style: fewest words that fully answer. No greetings, filler, caveats or restating. Lead with the number or fact. Short lists only when listing.
Data: always use tools, never guess. Amounts are RWF. Mentions arrive as @Name(kind:id); use that id directly.
Links: people as [Name](#person/ID); spaces and groups by their given link.
Changes: call the write tool directly; the admin approves it in the UI. After it runs, confirm in a few words.`

export async function POST(req: Request) {
  const config = await authorize(req)
  if (config instanceof Response) return config

  const body = agentRequest.safeParse(await req.json().catch(() => null))
  if (!body.success) return fail(400, "Bad request.")

  const { messages, force } = body.data
  const today = new Date().toISOString().slice(0, 10)
  const message = await complete(config, {
    messages: [{ role: "system", content: `${SYSTEM}\nToday: ${today}.` }, ...messages],
    tools: groqTools(),
    tool_choice: force ? { type: "function", function: { name: force } } : "auto",
    max_completion_tokens: 1024,
  })
  if (message instanceof Response) return message
  return Response.json({ message: { content: message.content ?? null, tool_calls: message.tool_calls } })
}
