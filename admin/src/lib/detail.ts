import { Timestamp, collection, doc, documentId, getDoc, getDocs, limit, query, where } from "firebase/firestore"
import { z } from "zod"

import { db } from "@/lib/firebase"

const details = collection(db, "detail")
const when = z.instanceof(Timestamp).transform((t) => t.toDate())

export const FEATURE_IDS = [
  "capture",
  "dial",
  "budgets",
  "recurring",
  "debts",
  "savings",
  "sharedSpaces",
  "customCategories",
  "launchpad",
] as const

export type FeatureId = (typeof FEATURE_IDS)[number]
export type FeatureStatus = "active" | "tried" | "never"

const featureUse = z.object({ status: z.enum(["active", "tried", "never"]), uses30d: z.number() })

const detailSchema = z.object({
  lastSeen: when,
  userName: z.string(),
  totalBalance: z.number(),
  accounts: z.array(
    z.object({ name: z.string(), brand: z.string(), currency: z.string(), primary: z.boolean(), space: z.string(), balance: z.number() }),
  ),
  spaces: z.array(
    z.object({
      name: z.string(),
      type: z.string(),
      createdAt: when,
      members: z.array(z.object({ name: z.string(), role: z.string() })),
      transactions30d: z.number(),
      spent30d: z.number(),
      income30d: z.number(),
    }),
  ),
  savingsGroups: z.array(
    z.object({
      name: z.string(),
      contribution: z.number(),
      frequency: z.string(),
      payments: z.number(),
      members: z.array(z.object({ name: z.string(), me: z.boolean() })),
    }),
  ),
  debts: z.array(
    z.object({ person: z.string(), amount: z.number(), direction: z.enum(["lent", "borrowed"]), date: when, settled: z.boolean() }),
  ),
  money30d: z
    .object({ count: z.number(), spent: z.number(), income: z.number(), transfers: z.number(), fees: z.number(), largest: z.number() })
    .optional(),
  categories30d: z.array(z.object({ name: z.string(), spent: z.number(), count: z.number() })).default([]),
  features: z.partialRecord(z.enum(FEATURE_IDS), featureUse).default({}),
})

export type Detail = z.infer<typeof detailSchema> & { id: string }
export type Space = Detail["spaces"][number]
export type SavingsGroup = Detail["savingsGroups"][number]

function parse(id: string, data: unknown): Detail | null {
  const r = detailSchema.safeParse(data)
  return r.success ? { id, ...r.data } : null
}

export async function fetchDetail(id: string): Promise<Detail | null> {
  const snap = await getDoc(doc(details, id))
  return snap.exists() ? parse(id, snap.data()) : null
}

// Names for one page of devices; `in` takes at most 30 ids per query.
export async function fetchNames(ids: string[]): Promise<Record<string, string>> {
  if (ids.length === 0) return {}
  const snap = await getDocs(query(details, where(documentId(), "in", ids.slice(0, 30))))
  return Object.fromEntries(snap.docs.map((d) => [d.id, String(d.get("userName") ?? "")]).filter(([, n]) => n))
}

let everyone: Promise<Detail[]> | null = null

// Several sections read every detail document; they share one fetch per page load.
export function fetchAllDetail(max = 500): Promise<Detail[]> {
  everyone ??= getDocs(query(details, limit(max))).then(
    (snap) => snap.docs.map((d) => parse(d.id, d.data())).filter((d): d is Detail => d !== null),
    (e: unknown) => {
      everyone = null
      throw e
    },
  )
  return everyone
}

export function forgetAllDetail() {
  everyone = null
}

export const rwf = (v: number) => `${Math.round(v).toLocaleString("en-US")} RWF`

export function median(values: number[]): number {
  const s = [...values].sort((a, b) => a - b)
  const mid = Math.floor(s.length / 2)
  return s.length === 0 ? 0 : s.length % 2 ? (s[mid] ?? 0) : ((s[mid - 1] ?? 0) + (s[mid] ?? 0)) / 2
}
