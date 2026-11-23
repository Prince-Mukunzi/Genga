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
  const accountCount = rand(1, 5)
  for (let i = 0; i < accountCount; i++) {
    const b = pick(BRANDS, BRAND_WEIGHTS)
    brands[b] = (brands[b] ?? 0) + 1
  }
  const mainBrand = Object.keys(brands).sort((a, b) => brands[b] - brands[a])[0]

  const transactions = Math.round(rand(3, 30) * Math.max(1, ageDays / 10))
  const transactions30d = engaged ? Math.min(transactions, rand(8, 160)) : rand(0, 6)
  const expenses = Math.round(transactions * (0.62 + Math.random() * 0.15))
  const incomes = Math.round((transactions - expenses) * 0.6)
  const family = chance(0.24) ? rand(1, 2) : 0
  const team = chance(0.07) ? 1 : 0
  const savingsGroups = chance(0.14) ? rand(1, 2) : 0

  return {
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

const all = Array.from({ length: deviceCount }, () => write(`usage/${uid()}`, device()))
for (let i = 0; i < all.length; i += 200) await commit(all.slice(i, i + 200))

process.stdout.write(`Seeded ${deviceCount} devices. Admin: ${adminEmail}\n`)
