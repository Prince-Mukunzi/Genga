import {
  type QueryConstraint,
  Timestamp,
  collection,
  doc,

  getAggregateFromServer,
  getCountFromServer,
  getDocs,
  limit,
  orderBy,
  query,
  setDoc,
  sum,
  where,
} from "firebase/firestore"
import { z } from "zod"

import { db } from "@/lib/firebase"
import type { Overview } from "@/lib/queries"

const usage = collection(db, "usage")
const stats = collection(db, "stats")
const DAY = 86_400_000
const WEEKS = 12

const count = async (...c: QueryConstraint[]) => (await getCountFromServer(query(usage, ...c))).data().count
const total = async (field: string, ...c: QueryConstraint[]) =>
  (await getAggregateFromServer(query(usage, ...c), { total: sum(field) })).data().total ?? 0

const v2 = where("v", "==", 2)

export const SOURCES = ["manual", "capture", "recurring", "dial"] as const
export const FIRST_TX = ["same_day", "first_week", "later", "never"] as const
export const BANDS = ["none", "under_50k", "50k_250k", "250k_1m", "over_1m"] as const
export const LANGUAGES = ["en", "rw", "fr", "sw"] as const
export const HABIT = [
  { id: "rare", label: "1 to 3 days", min: 1, max: 3 },
  { id: "weekly", label: "4 to 9 days", min: 4, max: 9 },
  { id: "often", label: "10 to 19 days", min: 10, max: 19 },
  { id: "daily", label: "20 days or more", min: 20, max: 30 },
] as const

const IOS_VERSIONS = [28, 27, 26, 18, 17, 16, 15]
const ANDROID_VERSIONS = [17, 16, 15, 14, 13, 12, 11, 10]

type Tally<K extends string> = Record<K, number>

export type Retention = { yes: number; no: number }

export type HistoryPoint = {
  day: Date
  devices: number
  active30: number
  active7: number
  transactions: number
  transactions30d: number
}

export type Insights = {
  reporting: number
  growth: { week: Date; devices: number }[]
  history: HistoryPoint[]
  habit: Tally<(typeof HABIT)[number]["id"]>
  week2: Retention
  month2: Retention
  sources: Tally<(typeof SOURCES)[number]>
  funnel: { installed: number; account: number; transaction: number; thisMonth: number }
  firstTx: Tally<(typeof FIRST_TX)[number]>
  bands: Tally<(typeof BANDS)[number]>
  budgetsOver: number
  budgeters: number
  debtsSettled: number
  debtsOpen: number
  savingsPayments: number
  launchpadUses: number
  launchpadUsers: number
  widgetIos: number
  widgetAndroid: number
  reportingIos: number
  notifications: number
  os: { ios: Record<number, number>; android: Record<number, number> }
  languages: Tally<(typeof LANGUAGES)[number] | "other">
  latestVersion: string | null
  onLatest: number
}

async function tally<K extends string>(field: string, keys: readonly K[]): Promise<Tally<K>> {
  const values = await Promise.all(keys.map((k) => count(where(field, "==", k))))
  return Object.fromEntries(keys.map((k, i) => [k, values[i] ?? 0])) as Tally<K>
}

async function retention(field: string): Promise<Retention> {
  const [yes, no] = await Promise.all([count(where(field, "==", "yes")), count(where(field, "==", "no"))])
  return { yes, no }
}

async function versions(platform: "ios" | "android", list: number[]) {
  const values = await Promise.all(list.map((v) => count(where("platform", "==", platform), where("osMajor", "==", v))))
  return Object.fromEntries(list.map((v, i) => [v, values[i] ?? 0]))
}

// Devices only ever join, so how many had joined by each past week can be
// read off `firstSeen` without any stored history.
async function growth() {
  const now = Date.now()
  const weeks = Array.from({ length: WEEKS + 1 }, (_, i) => new Date(now - (WEEKS - i) * 7 * DAY))
  const values = await Promise.all(weeks.map((w) => count(where("firstSeen", "<=", Timestamp.fromDate(w)))))
  return weeks.map((week, i) => ({ week, devices: values[i] ?? 0 }))
}

const semver = (v: string) => v.split(".").map((p) => Number.parseInt(p, 10) || 0)
const newer = (a: string, b: string) => {
  const [x, y] = [semver(a), semver(b)]
  for (let k = 0; k < Math.max(x.length, y.length); k++) {
    const d = (x[k] ?? 0) - (y[k] ?? 0)
    if (d !== 0) return d > 0
  }
  return false
}

// Firestore can't group by version, so the newest version among recently
// seen phones stands in for "the latest release".
async function latestVersion() {
  const snap = await getDocs(query(usage, orderBy("lastSeen", "desc"), limit(25)))
  const versions = snap.docs.map((d) => d.get("appVersion")).filter((v): v is string => typeof v === "string")
  const latest = versions.reduce<string | null>((best, v) => (best === null || newer(v, best) ? v : best), null)
  return { latest, on: latest ? await count(where("appVersion", "==", latest)) : 0 }
}

const historySchema = z.object({
  day: z.instanceof(Timestamp).transform((t) => t.toDate()),
  devices: z.number(),
  active30: z.number(),
  active7: z.number(),
  transactions: z.number(),
  transactions30d: z.number(),
})

async function history(): Promise<HistoryPoint[]> {
  const snap = await getDocs(query(stats, orderBy("day", "desc"), limit(90)))
  return snap.docs
    .map((d) => historySchema.safeParse(d.data()))
    .flatMap((r) => (r.success ? [r.data] : []))
    .reverse()
}

const dayId = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`

// Firestore keeps only each device's latest snapshot, so the dashboard saves
// the day's totals itself; the last load of a day wins.
export async function recordToday(o: Overview) {
  const now = new Date()
  await setDoc(doc(stats, dayId(now)), {
    day: Timestamp.fromDate(new Date(now.getFullYear(), now.getMonth(), now.getDate())),
    devices: o.devices,
    active30: o.active30,
    active7: o.active7,
    transactions: o.transactions,
    transactions30d: o.transactions30d,
  })
}

export async function fetchInsights(devices: number): Promise<Insights> {
  const [
    reporting,
    growthPoints,
    historyPoints,
    habitValues,
    week2,
    month2,
    sourceValues,
    funnel,
    firstTx,
    bands,
    habits,
    platform,
    ios,
    android,
    languages,
    version,
  ] = await Promise.all([
    count(v2),
    growth(),
    history(),
    Promise.all(HABIT.map((h) => count(where("activeDays30", ">=", h.min), where("activeDays30", "<=", h.max)))),
    retention("retainedWeek2"),
    retention("retainedMonth2"),
    Promise.all(SOURCES.map((s) => total(`sources30d.${s}`))),
    Promise.all([count(where("accounts", ">", 0)), count(where("transactions", ">", 0)), count(where("transactions30d", ">", 0))]),
    tally("firstTransaction", FIRST_TX),
    tally("volumeBand", BANDS),
    Promise.all([
      count(where("budgetsOver", ">", 0)),
      count(v2, where("budgets", ">", 0)),
      total("debtsSettled"),
      Promise.all([total("debtsLent", v2), total("debtsBorrowed", v2)]),
      total("savingsPayments30d"),
      total("launchpad30d"),
      count(where("launchpad30d", ">", 0)),
    ]),
    Promise.all([
      count(where("widget", "==", true), where("platform", "==", "ios")),
      count(where("widget", "==", true), where("platform", "==", "android")),
      count(v2, where("platform", "==", "ios")),
      count(where("notifications", "==", true)),
    ]),
    versions("ios", IOS_VERSIONS),
    versions("android", ANDROID_VERSIONS),
    tally("language", LANGUAGES),
    latestVersion(),
  ])

  const [budgetsOver, budgeters, debtsSettled, [lent, borrowed], savingsPayments, launchpadUses, launchpadUsers] = habits
  const [widgetIos, widgetAndroid, reportingIos, notifications] = platform
  const known = LANGUAGES.reduce((s, l) => s + languages[l], 0)

  return {
    reporting,
    growth: growthPoints,
    history: historyPoints,
    habit: Object.fromEntries(HABIT.map((h, i) => [h.id, habitValues[i] ?? 0])) as Insights["habit"],
    week2,
    month2,
    sources: Object.fromEntries(SOURCES.map((s, i) => [s, sourceValues[i] ?? 0])) as Insights["sources"],
    funnel: { installed: devices, account: funnel[0], transaction: funnel[1], thisMonth: funnel[2] },
    firstTx,
    bands,
    budgetsOver,
    budgeters,
    debtsSettled,
    debtsOpen: lent + borrowed,
    savingsPayments,
    launchpadUses,
    launchpadUsers,
    widgetIos,
    widgetAndroid,
    reportingIos,
    notifications,
    os: { ios, android },
    languages: { ...languages, other: Math.max(reporting - known, 0) },
    latestVersion: version.latest,
    onLatest: version.on,
  }
}
