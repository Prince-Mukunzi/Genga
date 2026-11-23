import {
  type AggregateSpec,
  type QueryCompositeFilterConstraint,
  type QueryConstraint,
  type QueryDocumentSnapshot,
  Timestamp,
  collection,
  documentId,
  getAggregateFromServer,
  getCountFromServer,
  doc,
  getDoc,
  getDocs,
  limit,
  or,
  orderBy,
  query,
  startAfter,
  sum,
  where,
} from "firebase/firestore"

import { db } from "@/lib/firebase"
import { BRANDS, type BrandId, type Device, snapshotSchema } from "@/lib/usage"

const usage = collection(db, "usage")
const DAY = 86_400_000

const ago = (days: number) => Timestamp.fromMillis(Date.now() - days * DAY)

async function aggregate<T extends AggregateSpec>(spec: T, ...constraints: QueryConstraint[]) {
  const snap = await getAggregateFromServer(query(usage, ...constraints), spec)
  return snap.data()
}

async function countWhere(...constraints: QueryConstraint[]): Promise<number> {
  const snap = await getCountFromServer(query(usage, ...constraints))
  return snap.data().count
}

async function countEither(filter: QueryCompositeFilterConstraint): Promise<number> {
  const snap = await getCountFromServer(query(usage, filter))
  return snap.data().count
}

export type Overview = {
  devices: number
  ios: number
  activeToday: number
  active7: number
  active30: number
  lastOpened: number[]
  momoCapture: number
  transactions: number
  transactions30d: number
  accounts: number
  expenses: number
  incomes: number
  transfers: number
  recurring: number
  spacesPersonal: number
  spacesFamily: number
  spacesTeam: number
  spaceMembers: number
  budgets: number
  customCategories: number
  debtsLent: number
  debtsBorrowed: number
  savingsGroups: number
  savingsMembers: number
  brandAccounts: Record<BrandId, number>
  brandMain: Record<BrandId, number>
  adoption: Adoption
}

export type Adoption = {
  momoCapture: number
  budgets: number
  customCategories: number
  recurring: number
  sharedSpace: number
  savingsGroups: number
  debts: number
}

const n = (v: number | null) => v ?? 0

// Firestore caps a request at five aggregates, and a document missing any
// summed field drops out of that whole request, so totals that must cover
// every device (the count, each brand) get a request of their own.
export async function fetchOverview(): Promise<Overview> {
  const brandIds = BRANDS.map((b) => b.id)
  // Index 0 is "opened in the last 24 hours", index 29 is "29 to 30 days ago".
  const lastOpenedP = Promise.all(
    Array.from({ length: 30 }, (_, day) =>
      countWhere(where("lastSeen", ">=", ago(day + 1)), where("lastSeen", "<", ago(day))),
    ),
  )

  const [a, b, c, d, brandSums, brandMain, counts, adoption] = await Promise.all([
    aggregate({
      transactions: sum("transactions"),
      transactions30d: sum("transactions30d"),
      accounts: sum("accounts"),
      recurring: sum("recurring"),
    }),
    aggregate({
      spacesPersonal: sum("spacesPersonal"),
      spacesFamily: sum("spacesFamily"),
      spacesTeam: sum("spacesTeam"),
      spaceMembers: sum("spaceMembers"),
      budgets: sum("budgets"),
    }),
    aggregate({
      expenses: sum("expenses"),
      incomes: sum("incomes"),
      transfers: sum("transfers"),
      customCategories: sum("customCategories"),
    }),
    aggregate({
      debtsLent: sum("debtsLent"),
      debtsBorrowed: sum("debtsBorrowed"),
      savingsGroups: sum("savingsGroups"),
      savingsMembers: sum("savingsMembers"),
    }),
    Promise.all(brandIds.map((id) => aggregate({ total: sum(`brands.${id}`) }))),
    Promise.all(brandIds.map((id) => countWhere(where("mainBrand", "==", id)))),
    Promise.all([
      countWhere(),
      countWhere(where("platform", "==", "ios")),
      countWhere(where("lastSeen", ">=", ago(1))),
      countWhere(where("lastSeen", ">=", ago(7))),
      countWhere(where("lastSeen", ">=", ago(30))),
      countWhere(where("momoCapture", "==", true)),
    ]),
    Promise.all([
      countWhere(where("budgets", ">", 0)),
      countWhere(where("customCategories", ">", 0)),
      countWhere(where("recurring", ">", 0)),
      countEither(or(where("spacesFamily", ">", 0), where("spacesTeam", ">", 0))),
      countWhere(where("savingsGroups", ">", 0)),
      countEither(or(where("debtsLent", ">", 0), where("debtsBorrowed", ">", 0))),
    ]),
  ])
  const [budgets, customCategories, recurring, sharedSpace, savingsGroups, debts] = adoption

  const brandAccounts = Object.fromEntries(brandIds.map((id, i) => [id, n(brandSums[i]?.total ?? null)])) as Record<BrandId, number>
  const brandMainMap = Object.fromEntries(brandIds.map((id, i) => [id, brandMain[i] ?? 0])) as Record<BrandId, number>
  const [devices, ios, activeToday, active7, active30, momoCapture] = counts

  return {
    devices: devices ?? 0,
    ios: ios ?? 0,
    activeToday: activeToday ?? 0,
    active7: active7 ?? 0,
    active30: active30 ?? 0,
    lastOpened: await lastOpenedP,
    momoCapture: momoCapture ?? 0,
    transactions: n(a.transactions),
    transactions30d: n(a.transactions30d),
    accounts: n(a.accounts),
    recurring: n(a.recurring),
    spacesPersonal: n(b.spacesPersonal),
    spacesFamily: n(b.spacesFamily),
    spacesTeam: n(b.spacesTeam),
    spaceMembers: n(b.spaceMembers),
    budgets: n(b.budgets),
    expenses: n(c.expenses),
    incomes: n(c.incomes),
    transfers: n(c.transfers),
    customCategories: n(c.customCategories),
    debtsLent: n(d.debtsLent),
    debtsBorrowed: n(d.debtsBorrowed),
    savingsGroups: n(d.savingsGroups),
    savingsMembers: n(d.savingsMembers),
    brandAccounts,
    brandMain: brandMainMap,
    adoption: {
      momoCapture: momoCapture ?? 0,
      budgets: budgets ?? 0,
      customCategories: customCategories ?? 0,
      recurring: recurring ?? 0,
      sharedSpace: sharedSpace ?? 0,
      savingsGroups: savingsGroups ?? 0,
      debts: debts ?? 0,
    },
  }
}

export type DeviceFilter = "all" | "active" | "new" | "dormant"

export type DevicePage = {
  devices: Device[]
  last: QueryDocumentSnapshot | null
}

export const PAGE_SIZE = 10

function filterConstraints(filter: DeviceFilter): QueryConstraint[] {
  switch (filter) {
    case "all":
      return [orderBy("lastSeen", "desc")]
    case "active":
      return [where("lastSeen", ">=", ago(7)), orderBy("lastSeen", "desc")]
    case "new":
      return [where("firstSeen", ">=", ago(7)), orderBy("firstSeen", "desc")]
    case "dormant":
      return [where("lastSeen", "<", ago(30)), orderBy("lastSeen", "desc")]
  }
}

function parse(doc: QueryDocumentSnapshot): Device | null {
  const result = snapshotSchema.safeParse(doc.data())
  return result.success ? { id: doc.id, ...result.data } : null
}

function deviceConstraints(filter: DeviceFilter, search: string): QueryConstraint[] {
  const term = search.trim()
  return term
    ? [orderBy(documentId()), where(documentId(), ">=", term), where(documentId(), "<", `${term}\uf8ff`)]
    : filterConstraints(filter)
}

export async function countDevices(filter: DeviceFilter, search: string): Promise<number> {
  const snap = await getCountFromServer(query(usage, ...deviceConstraints(filter, search)))
  return snap.data().count
}

// Firestore has no offset, so reaching a page without a cursor reads the
// pages in between and drops them.
export async function fetchDevicePage(
  filter: DeviceFilter,
  search: string,
  after: QueryDocumentSnapshot | null,
  skipPages: number,
): Promise<DevicePage> {
  const constraints = deviceConstraints(filter, search)
  if (after) constraints.push(startAfter(after))
  constraints.push(limit((skipPages + 1) * PAGE_SIZE))

  const snap = await getDocs(query(usage, ...constraints))
  const docs = snap.docs.slice(skipPages * PAGE_SIZE)
  return { devices: docs.map(parse).filter((d): d is Device => d !== null), last: docs.at(-1) ?? null }
}

export type CohortStats = Pick<
  Overview,
  "devices" | "ios" | "activeToday" | "active7" | "active30" | "lastOpened" | "momoCapture" | "spacesPersonal" | "spacesFamily" | "spacesTeam"
>

// Everything here is scoped to devices whose first report fell in the
// range; each sum gets its own request because it needs its own index.
export async function fetchCohort(from: Date, to: Date): Promise<CohortStats> {
  const joined = [where("firstSeen", ">=", Timestamp.fromDate(from)), where("firstSeen", "<", Timestamp.fromDate(to))]
  const spaceSum = async (field: string) => n((await aggregate({ total: sum(field) }, ...joined)).total)

  const [lastOpened, devices, ios, momoCapture, spacesPersonal, spacesFamily, spacesTeam] = await Promise.all([
    Promise.all(
      Array.from({ length: 30 }, (_, day) =>
        countWhere(...joined, where("lastSeen", ">=", ago(day + 1)), where("lastSeen", "<", ago(day))),
      ),
    ),
    countWhere(...joined),
    countWhere(...joined, where("platform", "==", "ios")),
    countWhere(...joined, where("momoCapture", "==", true)),
    spaceSum("spacesPersonal"),
    spaceSum("spacesFamily"),
    spaceSum("spacesTeam"),
  ])
  const within = (days: number) => lastOpened.slice(0, days).reduce((s, c) => s + c, 0)

  return {
    devices,
    ios,
    activeToday: within(1),
    active7: within(7),
    active30: within(30),
    lastOpened,
    momoCapture,
    spacesPersonal,
    spacesFamily,
    spacesTeam,
  }
}

export async function fetchNewest(count: number): Promise<Device[]> {
  const snap = await getDocs(query(usage, orderBy("firstSeen", "desc"), limit(count)))
  return snap.docs.map(parse).filter((d): d is Device => d !== null)
}

export async function fetchDevice(id: string): Promise<Device | null> {
  const snap = await getDoc(doc(usage, id))
  const result = snapshotSchema.safeParse(snap.data())
  return snap.exists() && result.success ? { id, ...result.data } : null
}

// `in` takes at most 30 ids, so larger sets are read in parallel batches.
export async function fetchDevicesByIds(ids: string[]): Promise<Device[]> {
  const batches = Array.from({ length: Math.ceil(ids.length / 30) }, (_, k) => ids.slice(k * 30, k * 30 + 30))
  const snaps = await Promise.all(batches.map((b) => getDocs(query(usage, where(documentId(), "in", b)))))
  return snaps.flatMap((s) => s.docs.map(parse)).filter((d): d is Device => d !== null)
}
