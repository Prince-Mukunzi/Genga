import { Timestamp } from "firebase/firestore"
import { z } from "zod"

export type BrandKind = "mobile" | "bank" | "other"

// Mirrors kBrands in lib/shared/brands/account_brand.dart. Cash, NCBA and
// "other" are lifted a step from their card colour so they read on the dark
// dashboard.
export const BRANDS = [
  { id: "mtn_momo", name: "MTN MoMo", short: "MoMo", kind: "mobile", color: "#ffcc00" },
  { id: "airtel_money", name: "Airtel Money", short: "Airtel", kind: "mobile", color: "#ed1c24" },
  { id: "bk", name: "Bank of Kigali", short: "BK", kind: "bank", color: "#0a5bbe" },
  { id: "equity", name: "Equity", short: "Equity", kind: "bank", color: "#a32a29" },
  { id: "im", name: "I&M", short: "I&M", kind: "bank", color: "#2b7fa8" },
  { id: "access", name: "Access", short: "Access", kind: "bank", color: "#f08a24" },
  { id: "ncba", name: "NCBA", short: "NCBA", kind: "bank", color: "#6b6164" },
  { id: "cash", name: "Cash", short: "Cash", kind: "other", color: "#8e8e96" },
  { id: "credit_card", name: "Credit card", short: "Cards", kind: "other", color: "#6a70b8" },
  { id: "other", name: "Other", short: "Other", kind: "other", color: "#55555c" },
] as const satisfies readonly { id: string; name: string; short: string; kind: BrandKind; color: string }[]

export type BrandId = (typeof BRANDS)[number]["id"]

export function brandName(id: string): string {
  return BRANDS.find((b) => b.id === id)?.name ?? "Other"
}

const count = z.number().int().nonnegative()
const timestamp = z.instanceof(Timestamp).transform((t) => t.toDate())

export const snapshotSchema = z.object({
  v: z.union([z.literal(1), z.literal(2), z.literal(3)]),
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
  activeDays30: count.optional(),
  osMajor: count.optional(),
  language: z.string().optional(),
  spent30d: count.optional(),
  income30d: count.optional(),
  fees30d: count.optional(),
  spendShare30d: z.record(z.string(), count).optional(),
  capture30d: z.record(z.enum(["momo", "equity"]), z.object({ read: count, missed: count })).optional(),
  spacesJoined: count.optional(),
  widget: z.boolean().optional(),
  notifications: z.boolean().optional(),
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
