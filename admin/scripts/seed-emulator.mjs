// Fills the local Firestore emulator with made-up device snapshots so the
// dashboard can be built and checked without real data. Emulator only.
//
//   node scripts/seed-emulator.mjs [admin-email] [device-count]

const PROJECT = "genga-rw"
const HOST = "http://127.0.0.1:8080"
const BASE = `projects/${PROJECT}/databases/(default)/documents`

const adminEmail = process.argv[2] ?? "admin@genga.test"
const deviceCount = Number(process.argv[3] ?? 640)

const BRANDS = ["mtn_momo", "airtel_money", "bk", "equity", "im", "access", "ncba", "cash", "credit_card", "other"]
const BRAND_WEIGHTS = [46, 12, 9, 6, 3, 2, 2, 16, 2, 2]
const ICONS = ["default", "midnight", "volt"]
const ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
const DAY = 86_400_000

const rand = (min, max) => Math.floor(min + Math.random() * (max - min + 1))
const chance = (p) => Math.random() < p
const pick = (items, weights) => {
  let r = Math.random() * weights.reduce((a, b) => a + b, 0)
  for (let i = 0; i < items.length; i++) {
    r -= weights[i]
    if (r <= 0) return items[i]
  }
  return items[0]
}
const uid = () => Array.from({ length: 28 }, () => ALPHABET[rand(0, ALPHABET.length - 1)]).join("")

function value(v) {
  if (v instanceof Date) return { timestampValue: v.toISOString() }
  if (typeof v === "boolean") return { booleanValue: v }
  if (typeof v === "number") return { integerValue: String(v) }
  if (typeof v === "string") return { stringValue: v }
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } }
  return { mapValue: { fields: fields(v) } }
}
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, value(v)]))

function device() {
  const now = Date.now()
  // Skewed so more devices joined recently, like a growing app.
  const ageDays = Math.floor(Math.pow(Math.random(), 1.6) * 180)
  const firstSeen = new Date(now - ageDays * DAY - rand(0, DAY))
  const engaged = chance(0.7)
  // Habit decays roughly exponentially: many open daily, fewer each day after.
  const idleDays = engaged ? -Math.log(1 - Math.random()) * 3.2 : rand(5, 60)
  const lastSeen = new Date(Math.max(firstSeen.getTime(), now - idleDays * DAY - rand(0, 3_600_000)))

  const brands = Object.fromEntries(BRANDS.map((b) => [b, 0]))
  const stalled = chance(0.09)
  const accountCount = stalled ? 0 : rand(1, 5)
  for (let i = 0; i < accountCount; i++) {
    const b = pick(BRANDS, BRAND_WEIGHTS)
    brands[b] = (brands[b] ?? 0) + 1
  }
  const mainBrand = accountCount === 0 ? "cash" : Object.keys(brands).sort((a, b) => brands[b] - brands[a])[0]

  const transactions = stalled || chance(0.08) ? 0 : Math.round(rand(3, 30) * Math.max(1, ageDays / 10))
  const transactions30d = engaged ? Math.min(transactions, rand(8, 160)) : Math.min(transactions, rand(0, 6))
  const expenses = Math.round(transactions * (0.62 + Math.random() * 0.15))
  const incomes = Math.round((transactions - expenses) * 0.6)
  const family = chance(0.24) ? rand(1, 2) : 0
  const team = chance(0.07) ? 1 : 0
  const savingsGroups = chance(0.14) ? rand(1, 2) : 0

  const base = {
    v: 1,
    platform: chance(0.68) ? "ios" : "android",
    appVersion: pick(["1.0.0", "0.9.4", "0.9.1"], [70, 22, 8]),
    firstSeen,
    lastSeen,
    accounts: accountCount,
    brands,
    mainBrand,
    transactions,
    transactions30d,
    expenses,
    incomes,
    transfers: transactions - expenses - incomes,
    recurring: chance(0.4) ? rand(1, 6) : 0,
    spaces: 1 + family + team,
    spacesPersonal: 1,
    spacesFamily: family,
    spacesTeam: team,
    spaceMembers: family * rand(2, 5) + team * rand(3, 12),
    customCategories: chance(0.35) ? rand(1, 8) : 0,
    budgets: chance(0.38) ? rand(1, 6) : 0,
    debtsLent: chance(0.3) ? rand(1, 4) : 0,
    debtsBorrowed: chance(0.18) ? rand(1, 3) : 0,
    savingsGroups,
    savingsMembers: savingsGroups * rand(5, 15),
    momoCapture: brands.mtn_momo > 0 ? chance(0.78) : false,
    appIcon: pick(ICONS, [80, 12, 8]),
  }
  // Devices still on an older build send the first version of the report.
  if (chance(0.15)) return base
  return { ...base, ...v2(base, ageDays, engaged, idleDays) }
}

function retained(ageDays, from, to, engaged) {
  if (ageDays > 120 && chance(0.6)) return "unknown"
  if (ageDays <= to) return ageDays >= from && engaged ? "yes" : "pending"
  return chance(engaged ? 0.78 : 0.18) ? "yes" : "no"
}

function v2(d, ageDays, engaged, idleDays) {
  const recent = d.transactions30d
  const capture = d.momoCapture ? Math.round(recent * (0.25 + Math.random() * 0.4)) : 0
  const recurring = d.recurring > 0 ? Math.min(recent - capture, rand(1, 6)) : 0
  const dial = chance(0.35) ? Math.min(recent - capture - recurring, rand(1, 8)) : 0
  const active = engaged ? Math.min(30, Math.round(30 - idleDays * 2 - rand(0, 14))) : rand(0, 3)
  return {
    v: 2,
    appVersion: "1.1.0",
    activeDays30: Math.max(idleDays < 30 ? 1 : 0, Math.min(active, ageDays + 1)),
    retainedWeek2: retained(ageDays, 7, 13, engaged),
    retainedMonth2: retained(ageDays, 30, 59, engaged && chance(0.75)),
    sources30d: { manual: Math.max(recent - capture - recurring - dial, 0), capture, recurring, dial },
    firstTransaction: d.transactions === 0 ? "never" : pick(["same_day", "first_week", "later", "never"], [58, 22, 9, 11]),
    volumeBand: recent === 0 ? "none" : pick(["under_50k", "50k_250k", "250k_1m", "over_1m"], [22, 41, 27, 10]),
    budgetsOver: d.budgets > 0 && chance(0.45) ? rand(1, d.budgets) : 0,
    debtsSettled: chance(0.4) ? rand(1, 9) : 0,
    savingsPayments30d: d.savingsGroups > 0 ? rand(0, 5) * d.savingsGroups : 0,
    launchpad30d: chance(0.42) ? rand(1, 24) : 0,
    widget: chance(d.platform === "ios" ? 0.31 : 0.18),
    notifications: chance(0.64),
    osMajor: d.platform === "ios" ? pick([27, 26, 18, 17, 16], [38, 34, 16, 8, 4]) : pick([17, 16, 15, 14, 13, 12], [10, 28, 26, 18, 11, 7]),
    language: pick(["en", "rw", "fr", "sw"], [55, 32, 10, 3]),
  }
}

async function commit(writes) {
  const res = await fetch(`${HOST}/v1/${BASE}:commit`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: "Bearer owner" },
    body: JSON.stringify({ writes }),
    signal: AbortSignal.timeout(15_000),
  })
  if (!res.ok) throw new Error(`Emulator refused the write: ${res.status} ${await res.text()}`)
}

const write = (path, data) => ({ update: { name: `${BASE}/${path}`, fields: fields(data) } })

await commit([write("config/admins", { emails: [adminEmail] })])

const devices = Array.from({ length: deviceCount }, device)
const all = devices.map((d) => write(`usage/${uid()}`, d))
for (let i = 0; i < all.length; i += 200) await commit(all.slice(i, i + 200))

// A dashboard history with a few missed days, as if the admin skipped them.
const history = []
for (let back = 89; back >= 0; back--) {
  if (back > 0 && chance(0.12)) continue
  const day = new Date(Date.now() - back * DAY)
  const existing = devices.filter((d) => d.firstSeen <= day)
  const share = existing.length / deviceCount
  history.push(
    write(`stats/${day.toISOString().slice(0, 10)}`, {
      day: new Date(day.toISOString().slice(0, 10)),
      devices: existing.length,
      active30: Math.round(existing.length * (0.8 + Math.random() * 0.06)),
      active7: Math.round(existing.length * (0.6 + Math.random() * 0.08)),
      transactions: Math.round(devices.reduce((s, d) => s + d.transactions, 0) * Math.pow(share, 1.3)),
      transactions30d: Math.round(devices.reduce((s, d) => s + d.transactions30d, 0) * share * (0.9 + Math.random() * 0.2)),
    }),
  )
}
await commit(history)

process.stdout.write(`Seeded ${deviceCount} devices. Admin: ${adminEmail}\n`)
