import { z } from "zod"

const id = z.string().min(1).describe("Phone id")
const limit = z.number().int().min(1).max(25).default(10)

export const PAGES = ["overview", "money", "spaces", "features", "devices"] as const

// Shared by the server (sent to the model) and the browser (which runs the
// tools under the signed-in admin's Firestore rules).
export const TOOLS = {
  overview: {
    label: "Overview",
    hint: "Headline numbers across every phone",
    write: false,
    description: "App-wide totals: devices, activity, money, adoption, retention, funnel.",
    params: z.object({}),
  },
  find_people: {
    label: "Find people",
    hint: "Search named people, or rank them",
    write: false,
    description: "Search people by name (empty query = everyone), ranked by sort. total = sum of sort field over all matches; aheadOfNext = gap to the next person.",
    params: z.object({
      query: z.string().default(""),
      sort: z.enum(["balance", "spent30d", "transactions30d"]).default("balance"),
      limit,
    }),
  },
  person: {
    label: "Person",
    hint: "Everything about one phone",
    write: false,
    description: "Full profile of one phone: device, accounts, spaces, groups, debts, 30-day money, features, note, queued message.",
    params: z.object({ id }),
  },
  devices: {
    label: "Devices",
    hint: "Recent phones by status",
    write: false,
    description: "Up to 10 most recent phones for a status, plus the total count.",
    params: z.object({ filter: z.enum(["all", "active", "new", "dormant"]).default("all") }),
  },
  spaces: {
    label: "Spaces and groups",
    hint: "Shared spaces and savings groups",
    write: false,
    description: "Named shared spaces and savings groups, filtered by name.",
    params: z.object({ query: z.string().default(""), kind: z.enum(["all", "space", "group"]).default("all"), limit }),
  },
  open: {
    label: "Open",
    hint: "Go to a page or a person",
    write: false,
    description: "Navigate the dashboard to a page or a person.",
    params: z.object({ page: z.enum(PAGES).optional(), person: id.optional() }),
  },
  send_message: {
    label: "Send message",
    hint: "Queue an in-app message for a phone",
    write: true,
    description: "Queue a message shown once when the phone next opens Genga.",
    params: z.object({ id, title: z.string().min(1).max(60), body: z.string().min(1).max(240) }),
  },
  request_refresh: {
    label: "Request refresh",
    hint: "Ask a phone for a fresh report",
    write: true,
    description: "Ask a phone to send a fresh report next time it opens.",
    params: z.object({ id }),
  },
  save_note: {
    label: "Save note",
    hint: "Replace the admin note on a person",
    write: true,
    description: "Replace the private admin note on a phone.",
    params: z.object({ id, note: z.string().max(2000) }),
  },
  delete_phone_data: {
    label: "Delete phone data",
    hint: "Erase everything a phone sent",
    write: true,
    description: "Permanently delete all data a phone sent (usage, detail, inbox, note).",
    params: z.object({ id }),
  },
} as const

export type ToolName = keyof typeof TOOLS

export const TOOL_NAMES = Object.keys(TOOLS) as [ToolName, ...ToolName[]]

export function isToolName(v: string): v is ToolName {
  return v in TOOLS
}

export function groqTools() {
  return TOOL_NAMES.map((name) => {
    const parameters: Record<string, unknown> = { ...z.toJSONSchema(TOOLS[name].params, { io: "input" }) }
    delete parameters.$schema
    return { type: "function" as const, function: { name, description: TOOLS[name].description, parameters } }
  })
}

const toolCall = z.object({
  id: z.string().max(100),
  type: z.literal("function"),
  function: z.object({ name: z.string().max(60), arguments: z.string().max(4000) }),
})

export const apiMessage = z.discriminatedUnion("role", [
  z.object({ role: z.literal("user"), content: z.string().min(1).max(4000) }),
  z.object({ role: z.literal("assistant"), content: z.string().max(8000).nullable(), tool_calls: z.array(toolCall).max(8).optional() }),
  z.object({ role: z.literal("tool"), tool_call_id: z.string().max(100), content: z.string().max(12000) }),
])

export type ApiMessage = z.infer<typeof apiMessage>
export type ToolCall = z.infer<typeof toolCall>
export type AssistantMessage = Extract<ApiMessage, { role: "assistant" }>

export const agentRequest = z.object({
  messages: z.array(apiMessage).min(1).max(60),
  force: z.enum(TOOL_NAMES).optional(),
})

export const agentReply = z.object({
  message: z.object({ content: z.string().nullable(), tool_calls: z.array(toolCall).optional() }),
})

export const titleRequest = z.object({ question: z.string().min(1).max(600), answer: z.string().max(600) })
