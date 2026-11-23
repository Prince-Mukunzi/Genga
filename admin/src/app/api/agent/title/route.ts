import { titleRequest } from "@/lib/agent/catalog"
import { authorize, complete, fail } from "@/lib/agent/groq"

const PROMPT = `Name this admin chat in 2 to 4 words so it is easy to find later. Use the specific person, space or topic. Title case, no quotes, no punctuation. Reply with the title only.`

export async function POST(req: Request) {
  const config = await authorize(req)
  if (config instanceof Response) return config

  const body = titleRequest.safeParse(await req.json().catch(() => null))
  if (!body.success) return fail(400, "Bad request.")

  const message = await complete(config, {
    messages: [
      { role: "system", content: PROMPT },
      { role: "user", content: `Q: ${body.data.question}\nA: ${body.data.answer}` },
    ],
    max_completion_tokens: 256,
  })
  if (message instanceof Response) return message

  const title = (message.content ?? "").replace(/["'`*#.]/g, "").trim().split("\n")[0]?.slice(0, 40) ?? ""
  return title ? Response.json({ title }) : fail(502, "No title.")
}
