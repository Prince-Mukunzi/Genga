import type { PageId } from "@/components/admin/app-sidebar"
import type { InspectorView } from "@/components/admin/inspector-context"
import { deletePhoneData, fetchInbox, fetchNote, requestRefresh, saveNote, sendMessage } from "@/lib/actions"
import { TOOLS, type ToolName } from "@/lib/agent/catalog"
import { type Detail, fetchAllDetail, fetchDetail, fetchNames, forgetAllDetail } from "@/lib/detail"
import type { Insights } from "@/lib/insights"
import { type Overview, countDevices, fetchDevicePage, fetchDevice } from "@/lib/queries"
import { hashOf } from "@/lib/route"
import { brandName, statusOf, timeAgo } from "@/lib/usage"

export type ToolContext = {
  overview: Overview
  insights: Insights
  go: (page: PageId) => void
  open: (view: InspectorView) => void
}

const day = (d: Date) => d.toISOString().slice(0, 10)

function topEntries(record: Record<string, number>, n: number) {
  return Object.fromEntries(
    Object.entries(record)
      .filter(([, v]) => v > 0)
      .sort((a, b) => b[1] - a[1])
      .slice(0, n),
  )
}

function overview({ overview: o, insights: i }: ToolContext) {
  return {
    devices: o.devices,
    ios: o.ios,
    android: o.devices - o.ios,
    active: { today: o.activeToday, week: o.active7, month: o.active30 },
    transactions: { total: o.transactions, last30d: o.transactions30d, expenses: o.expenses, incomes: o.incomes, transfers: o.transfers },
    accounts: o.accounts,
    mainBrand: Object.fromEntries(Object.entries(topEntries(o.brandMain, 5)).map(([k, v]) => [brandName(k), v])),
    spaces: { personal: o.spacesPersonal, family: o.spacesFamily, team: o.spacesTeam, members: o.spaceMembers },
    budgets: o.budgets,
    debts: { lent: o.debtsLent, borrowed: o.debtsBorrowed, open: i.debtsOpen, settled: i.debtsSettled },
    savings: { groups: o.savingsGroups, members: o.savingsMembers, payments30d: i.savingsPayments },
    adoptionDevices: o.adoption,
    retention: { week2: i.week2, month2: i.month2 },
    funnel: i.funnel,
    habitDays30: i.habit,
    sources30d: i.sources,
    firstTransaction: i.firstTx,
    volume: i.bands,
    latestVersion: i.latestVersion,
    onLatest: i.onLatest,
    languages: topEntries(i.languages, 4),
  }
}

const spentOf = (d: Detail) => d.money30d?.spent ?? 0
const countOf = (d: Detail) => d.money30d?.count ?? 0

async function findPeople(raw: unknown) {
  const { query, sort, limit } = TOOLS.find_people.params.parse(raw)
  const q = query.trim().toLowerCase()
  const all = await fetchAllDetail()
  const key = sort === "balance" ? (d: Detail) => d.totalBalance : sort === "spent30d" ? spentOf : countOf
  const hits = all.filter((d) => d.userName.toLowerCase().includes(q)).sort((a, b) => key(b) - key(a))
  return {
    matches: hits.length,
    total: Math.round(hits.reduce((s, d) => s + key(d), 0)),
    people: hits.slice(0, limit).map((d, i) => {
      const next = hits[i + 1]
      return {
        id: d.id,
        name: d.userName,
        balance: Math.round(d.totalBalance),
        spent30d: Math.round(spentOf(d)),
        tx30d: countOf(d),
        aheadOfNext: next ? Math.round(key(d) - key(next)) : null,
        seen: timeAgo(d.lastSeen),
      }
    }),
  }
}

async function person(raw: unknown) {
  const { id } = TOOLS.person.params.parse(raw)
  const [device, detail, note, inbox] = await Promise.all([fetchDevice(id), fetchDetail(id), fetchNote(id), fetchInbox(id)])
  if (!device && !detail) return { error: "No phone with that id." }
  return {
    id,
    name: detail?.userName,
    device: device && {
      status: statusOf(device),
      platform: device.platform,
      app: device.appVersion,
      joined: day(device.firstSeen),
      seen: timeAgo(device.lastSeen),
      transactions: device.transactions,
      tx30d: device.transactions30d,
      momoCapture: device.momoCapture,
      activeDays30: device.activeDays30,
    },
    balance: detail && Math.round(detail.totalBalance),
    accounts: detail?.accounts.map((a) => `${a.name} (${brandName(a.brand)}): ${Math.round(a.balance)} ${a.currency}`),
    spaces: detail?.spaces.map((s) => ({ name: s.name, type: s.type, members: s.members.length, spent30d: s.spent30d, link: hashOf({ kind: "space", ownerId: id, name: s.name }) })),
    groups: detail?.savingsGroups.map((g) => ({ name: g.name, contribution: g.contribution, every: g.frequency, members: g.members.length, payments: g.payments })),
    openDebts: detail?.debts.filter((d) => !d.settled).map((d) => `${d.direction} ${d.amount} ${d.direction === "lent" ? "to" : "from"} ${d.person}`),
    money30d: detail?.money30d,
    topCategories30d: detail?.categories30d.slice(0, 5).map((c) => `${c.name}: ${c.spent}`),
    features: detail && Object.fromEntries(Object.entries(detail.features).map(([k, f]) => [k, f.status])),
    note: note?.note,
    queuedMessage: inbox.message?.title,
  }
}

async function devices(raw: unknown) {
  const { filter } = TOOLS.devices.params.parse(raw)
  const [page, total] = await Promise.all([fetchDevicePage(filter, "", null, 0), countDevices(filter, "")])
  const names = await fetchNames(page.devices.map((d) => d.id))
  return {
    total,
    devices: page.devices.map((d) => ({
      id: d.id,
      name: names[d.id],
      status: statusOf(d),
      platform: d.platform,
      seen: timeAgo(d.lastSeen),
      tx30d: d.transactions30d,
    })),
  }
}

async function spaces(raw: unknown) {
  const { query, kind, limit } = TOOLS.spaces.params.parse(raw)
  const q = query.trim().toLowerCase()
  const all = await fetchAllDetail()
  const rows = all.flatMap((d) => [
    ...(kind === "group"
      ? []
      : d.spaces
          .filter((s) => s.type !== "personal")
          .map((s) => ({ kind: "space" as const, name: s.name, type: s.type, owner: d.userName, members: s.members.length, spent30d: s.spent30d, link: hashOf({ kind: "space", ownerId: d.id, name: s.name }) }))),
    ...(kind === "space"
      ? []
      : d.savingsGroups.map((g) => ({ kind: "group" as const, name: g.name, owner: d.userName, members: g.members.length, contribution: g.contribution, link: hashOf({ kind: "group", ownerId: d.id, name: g.name }) }))),
  ])
  const hits = rows.filter((r) => r.name.toLowerCase().includes(q))
  return { matches: hits.length, items: hits.slice(0, limit) }
}

function open(raw: unknown, ctx: ToolContext) {
  const { page, person } = TOOLS.open.params.parse(raw)
  if (person) ctx.open({ kind: "person", id: person })
  else if (page) ctx.go(page)
  else return { error: "Give a page or a person." }
  return { ok: true }
}

async function write(name: ToolName, raw: unknown) {
  switch (name) {
    case "send_message": {
      const { id, title, body } = TOOLS.send_message.params.parse(raw)
      await sendMessage(id, title, body)
      return { ok: true }
    }
    case "request_refresh":
      await requestRefresh(TOOLS.request_refresh.params.parse(raw).id)
      return { ok: true }
    case "save_note": {
      const { id, note } = TOOLS.save_note.params.parse(raw)
      await saveNote(id, note)
      return { ok: true }
    }
    case "delete_phone_data":
      await deletePhoneData(TOOLS.delete_phone_data.params.parse(raw).id)
      forgetAllDetail()
      return { ok: true }
    default:
      return { error: `${name} is not a write tool.` }
  }
}

export async function runTool(name: ToolName, raw: unknown, ctx: ToolContext): Promise<unknown> {
  switch (name) {
    case "overview":
      return overview(ctx)
    case "find_people":
      return findPeople(raw)
    case "person":
      return person(raw)
    case "devices":
      return devices(raw)
    case "spaces":
      return spaces(raw)
    case "open":
      return open(raw, ctx)
    default:
      return write(name, raw)
  }
}
