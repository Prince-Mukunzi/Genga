import { Timestamp } from "firebase/firestore"
import { z } from "zod"

export const BRANDS = [
  { id: "mtn_momo", name: "MTN MoMo" },
  { id: "airtel_money", name: "Airtel Money" },
  { id: "bk", name: "Bank of Kigali" },
  { id: "equity", name: "Equity" },
  { id: "im", name: "I&M" },
  { id: "access", name: "Access" },
  { id: "ncba", name: "NCBA" },
  { id: "cash", name: "Cash" },
  { id: "credit_card", name: "Credit card" },
  { id: "other", name: "Other" },
] as const

export type BrandId = (typeof BRANDS)[number]["id"]

export function brandName(id: string): string {
  return BRANDS.find((b) => b.id === id)?.name ?? "Other"
}

const count = z.number().int().nonnegative()
const timestamp = z.instanceof(Timestamp).transform((t) => t.toDate())

export const snapshotSchema = z.object({
  v: z.literal(1),
  platform: z.enum(["ios", "android"]),
  appVersion: z.string(),
  firstSeen: timestamp,
  lastSeen: timestamp,
  accounts: count,
  brands: z.record(z.string(), count),
  mainBrand: z.string(),
  transactions: count,
  transactions30d: count,
  expenses: count,
  incomes: count,
  transfers: count,
  recurring: count,
  spaces: count,
  spacesPersonal: count,
  spacesFamily: count,
  spacesTeam: count,
  spaceMembers: count,
  customCategories: count,
  budgets: count,
  debtsLent: count,
  debtsBorrowed: count,
  savingsGroups: count,
  savingsMembers: count,
  momoCapture: z.boolean(),
  appIcon: z.string(),
})

export type Snapshot = z.infer<typeof snapshotSchema>

export type Device = Snapshot & { id: string }

export type DeviceStatus = "active" | "new" | "idle" | "dormant"

const DAY = 86_400_000

export function statusOf(d: Device, now = Date.now()): DeviceStatus {
  const since = now - d.lastSeen.getTime()
  if (now - d.firstSeen.getTime() < 7 * DAY) return "new"
  if (since < 7 * DAY) return "active"
  if (since < 30 * DAY) return "idle"
  return "dormant"
}

export type SpaceKind = "personal" | "family" | "team"

export function spaceKindOf(d: Device): SpaceKind {
  if (d.spacesTeam > 0) return "team"
  if (d.spacesFamily > 0) return "family"
  return "personal"
}

export function shortId(id: string): string {
  return `${id.slice(0, 4)}·${id.slice(4, 8)}`
}

export function timeAgo(date: Date, now = Date.now()): string {
  const s = Math.max(0, Math.round((now - date.getTime()) / 1000))
  if (s < 90) return "Just now"
  const m = Math.round(s / 60)
  if (m < 60) return `${m} min ago`
  const h = Math.round(m / 60)
  if (h < 24) return `${h} h ago`
  const d = Math.round(h / 24)
  if (d === 1) return "Yesterday"
  return `${d} days ago`
}
