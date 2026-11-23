"use client"

import { Copy01Icon, Delete02Icon, Download04Icon, Message01Icon, Note01Icon, RefreshIcon } from "@hugeicons/core-free-icons"
import { motion } from "motion/react"
import { useEffect, useState } from "react"

import { DeviceAvatar } from "@/components/admin/device-parts"
import { useInspector } from "@/components/admin/inspector-context"
import {
  ActionBar,
  Block,
  Composer,
  Confirm,
  Faces,
  Facts,
  Line,
  Reveal,
  errorText,
  useFlash,
} from "@/components/admin/sheet-parts"
import { Segmented } from "@/components/motion/segmented"
import { springs } from "@/components/motion/springs"
import { SheetDescription, SheetTitle } from "@/components/ui/sheet"
import { Skeleton } from "@/components/ui/skeleton"
import {
  type Inbox,
  type Note,
  deletePhoneData,
  downloadJson,
  fetchInbox,
  fetchNote,
  requestRefresh,
  saveNote,
  sendMessage,
} from "@/lib/actions"
import { type Detail, FEATURE_IDS, fetchDetail, forgetAllDetail, rwf } from "@/lib/detail"
import { FEATURES } from "@/lib/features"
import { fetchDevice } from "@/lib/queries"
import { type Device, brandName, shortId, timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

type Loaded = { device: Device | null; detail: Detail | null; inbox: Inbox; note: Note | null }
type Tab = "money" | "shared" | "features" | "phone"
type Panel = "message" | "note" | "delete" | null

const n = (v: number) => v.toLocaleString("en-US")

function usePerson(id: string) {
  const [state, setState] = useState<{ id: string; data: Loaded | null; error: string | null } | null>(null)
  const [version, setVersion] = useState(0)

  useEffect(() => {
    let live = true
    Promise.all([fetchDevice(id), fetchDetail(id), fetchInbox(id), fetchNote(id)]).then(
      ([device, detail, inbox, note]) => live && setState({ id, data: { device, detail, inbox, note }, error: null }),
      (e: unknown) => live && setState({ id, data: null, error: errorText(e) }),
    )
    return () => {
      live = false
    }
  }, [id, version])

  const current = state?.id === id ? state : null
  return { data: current?.data ?? null, error: current?.error ?? null, reload: () => setVersion((v) => v + 1) }
}

function NoteEditor({ initial, onSave, onCancel }: { initial: string; onSave: (note: string) => Promise<void>; onCancel: () => void }) {
  const [text, setText] = useState(initial)
  const [busy, setBusy] = useState(false)
  return (
    <div className="flex flex-col gap-2 rounded-2xl border border-border bg-card p-3">
      <p className="px-1 text-xs text-muted-foreground">Only admins see this.</p>
      <textarea
        autoFocus
        value={text}
        onChange={(e) => setText(e.target.value)}
        rows={3}
        maxLength={1000}
        placeholder="Met at the market, uses MTN for the shop..."
        className="w-full resize-none rounded-xl border border-border bg-genga-elevated/40 px-3.5 py-2.5 text-sm outline-none placeholder:text-muted-foreground focus:border-genga-faint"
      />
      <div className="flex justify-end gap-2">
        <button onClick={onCancel} className="h-9 rounded-full px-4 text-sm text-muted-foreground transition-colors hover:text-foreground">
          Cancel
        </button>
        <motion.button
          whileTap={{ scale: 0.95 }}
          transition={springs.press}
          disabled={busy}
          onClick={() => {
            setBusy(true)
            void onSave(text.trim()).finally(() => setBusy(false))
          }}
          className="h-9 rounded-full bg-primary px-4 text-sm font-medium text-primary-foreground disabled:opacity-50"
        >
          Save note
        </motion.button>
      </div>
    </div>
  )
}

function MoneyTab({ detail }: { detail: Detail }) {
  const m = detail.money30d
  const top = detail.categories30d[0]?.spent ?? 0
  return (
    <div className="flex flex-col gap-6">
      {m ? (
        <Facts
          items={[
            { label: "Spent", value: rwf(m.spent) },
            { label: "Came in", value: rwf(m.income) },
            { label: "Moved between accounts", value: rwf(m.transfers) },
            { label: "MoMo fees", value: rwf(m.fees) },
          ]}
        />
      ) : (
        <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">
          This phone has not sent its 30-day spending yet. It will on its next report.
        </p>
      )}

      {detail.categories30d.length > 0 && (
        <Block title="Where it went, last 30 days">
          {detail.categories30d.slice(0, 8).map((c, k) => (
            <div key={c.name} className="px-4 py-3 text-sm">
              <div className="flex items-baseline justify-between gap-4">
                <span className="truncate">{c.name}</span>
                <span className="tabular shrink-0">{rwf(c.spent)}</span>
              </div>
              <div className="mt-2 h-1 overflow-hidden rounded-full bg-genga-elevated">
                <motion.span
                  className="block h-full origin-left rounded-full bg-genga-brand"
                  style={{ width: `${top > 0 ? (c.spent / top) * 100 : 0}%` }}
                  initial={{ scaleX: 0 }}
                  animate={{ scaleX: 1 }}
                  transition={{ ...springs.roll, delay: 0.05 * k }}
                />
              </div>
              <p className="mt-1 text-xs text-muted-foreground">{c.count === 1 ? "1 time" : `${n(c.count)} times`}</p>
            </div>
          ))}
        </Block>
      )}

      <Block title="Accounts">
        {detail.accounts.map((a, k) => (
          <Line
            key={k}
            left={a.name}
            sub={`${brandName(a.brand)}${a.primary ? " · main" : ""}${a.space ? ` · ${a.space}` : ""}`}
            right={`${n(Math.round(a.balance))} ${a.currency}`}
            {...(a.balance < 0 ? { tone: "red" as const } : {})}
          />
        ))}
      </Block>
    </div>
  )
}

function SharedTab({ detail }: { detail: Detail }) {
  const { push } = useInspector()
  const shared = detail.spaces.filter((s) => s.type !== "personal")
  const open = detail.debts.filter((d) => !d.settled)
  const settled = detail.debts.length - open.length

  if (shared.length === 0 && detail.savingsGroups.length === 0 && detail.debts.length === 0) {
    return <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">Keeps everything to themselves so far.</p>
  }

  return (
    <div className="flex flex-col gap-6">
      {shared.length > 0 && (
        <Block title="Shared spaces">
          {shared.map((s) => (
            <Line
              key={s.name}
              lead={<Faces names={s.members.map((m) => m.name)} max={3} />}
              left={s.name}
              sub={`${s.type === "family" ? "Family" : "Team"} · ${s.transactions30d} transactions in 30 days`}
              onClick={() => push({ kind: "space", ownerId: detail.id, name: s.name })}
            />
          ))}
        </Block>
      )}
      {detail.savingsGroups.length > 0 && (
        <Block title="Savings groups">
          {detail.savingsGroups.map((g) => (
            <Line
              key={g.name}
              lead={<Faces names={g.members.map((m) => m.name)} max={3} />}
              left={g.name}
              sub={`${rwf(g.contribution)} ${g.frequency === "weekly" ? "a week" : "a month"} · ${g.members.length} members`}
              onClick={() => push({ kind: "group", ownerId: detail.id, name: g.name })}
            />
          ))}
        </Block>
      )}
      {detail.debts.length > 0 && (
        <Block title={settled > 0 ? `Open debts · ${settled} settled before` : "Open debts"}>
          {open.length === 0 ? (
            <Line left="Everything is settled" />
          ) : (
            open.map((d, k) => (
              <Line
                key={k}
                left={d.person}
                sub={`${d.direction === "lent" ? "Lent to them" : "Borrowed from them"} · ${timeAgo(d.date).toLowerCase()}`}
                right={rwf(d.amount)}
                tone={d.direction === "lent" ? "green" : "red"}
              />
            ))
          )}
        </Block>
      )}
    </div>
  )
}

const STATUS = {
  active: { dot: "bg-genga-green", text: (uses: number, use: string) => `${n(uses)} ${use} in 30 days` },
  tried: { dot: "bg-genga-amber", text: () => "Tried it, then stopped" },
  never: { dot: "bg-genga-faint", text: () => "Never used" },
} as const

function FeaturesTab({ detail }: { detail: Detail }) {
  const known = FEATURE_IDS.filter((f) => detail.features[f])
  if (known.length === 0) {
    return <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">This phone has not sent feature use yet.</p>
  }
  const order = { active: 0, tried: 1, never: 2 }
  const rows = known
    .map((f) => ({ f, use: detail.features[f] ?? { status: "never" as const, uses30d: 0 } }))
    .sort((a, b) => order[a.use.status] - order[b.use.status] || b.use.uses30d - a.use.uses30d)
  const active = rows.filter((r) => r.use.status === "active").length

  return (
    <Block title={`Uses ${active} of ${rows.length}`}>
      {rows.map(({ f, use }) => (
        <div key={f} className="flex items-center gap-3 px-4 py-3 text-sm">
          <span className={cn("size-2 shrink-0 rounded-full", STATUS[use.status].dot)} />
          <span className="flex-1 truncate">{FEATURES[f].label}</span>
          <span className="text-right text-xs text-muted-foreground">{STATUS[use.status].text(use.uses30d, FEATURES[f].use)}</span>
        </div>
      ))}
    </Block>
  )
}

function PhoneTab({ device, inbox, note }: { device: Device | null; inbox: Inbox; note: Note | null }) {
  return (
    <div className="flex flex-col gap-6">
      {device && (
        <Facts
          items={[
            { label: "Joined", value: timeAgo(device.firstSeen) },
            { label: "Last opened", value: timeAgo(device.lastSeen) },
            { label: "Transactions ever", value: n(device.transactions) },
            { label: "Days active of 30", value: device.activeDays30 === undefined ? "Unknown" : String(device.activeDays30) },
            { label: "Phone", value: `${device.platform === "ios" ? "iOS" : "Android"} ${device.osMajor ?? ""}`.trim() },
            { label: "Genga", value: `v${device.appVersion}` },
            { label: "MoMo capture", value: device.momoCapture ? "On" : "Off" },
            { label: "Reminders", value: device.notifications === undefined ? "Unknown" : device.notifications ? "On" : "Off" },
            { label: "Language", value: device.language?.toUpperCase() ?? "Unknown" },
            { label: "Home screen widget", value: device.widget === undefined ? "Unknown" : device.widget ? "Added" : "None" },
          ]}
        />
      )}
      <Block title="From you">
        <Line
          left={inbox.message ? `"${inbox.message.title}"` : "No message sent"}
          {...(inbox.message ? { sub: inbox.message.body, right: timeAgo(inbox.message.sentAt) } : {})}
        />
        <Line left="Fresh report asked for" right={inbox.refreshAt ? timeAgo(inbox.refreshAt) : "Never"} />
        {note && <Line left="Note saved" right={timeAgo(note.updatedAt)} />}
      </Block>
    </div>
  )
}

export function PersonView({ id }: { id: string }) {
  const { data, error, reload } = usePerson(id)
  const { close } = useInspector()
  const [tab, setTab] = useState<Tab>("money")
  const [panel, setPanel] = useState<Panel>(null)
  const flash = useFlash()

  const toggle = (p: Exclude<Panel, null>) => setPanel((cur) => (cur === p ? null : p))
  const run = async (work: () => Promise<void>, ok: string) => {
    try {
      await work()
      flash.show(ok)
      setPanel(null)
      reload()
    } catch (e) {
      flash.show(errorText(e), "error")
    }
  }

  if (error) return <p className="rounded-2xl border border-genga-red/30 bg-genga-red/10 p-4 text-sm text-genga-red">{error}</p>
  if (!data) {
    return (
      <div className="flex flex-col gap-4">
        <SheetTitle className="sr-only">Loading</SheetTitle>
        <Skeleton className="h-12 w-2/3 rounded-2xl bg-card" />
        <Skeleton className="h-16 rounded-2xl bg-card" />
        <Skeleton className="h-64 rounded-2xl bg-card" />
      </div>
    )
  }

  const { device, detail, inbox, note } = data
  const name = detail?.userName ?? shortId(id)

  return (
    <>
      <div className="flex items-center gap-3 pr-8">
        {device && <DeviceAvatar device={device} size={48} />}
        <div className="min-w-0">
          <SheetTitle className="truncate text-xl font-medium">{name}</SheetTitle>
          <SheetDescription className="text-xs">
            {device ? `${device.platform === "ios" ? "iPhone" : "Android"} · last opened ${timeAgo(device.lastSeen).toLowerCase()}` : "No usage report"}
            {" · "}
            {shortId(id)}
          </SheetDescription>
        </div>
      </div>

      <ActionBar
        actions={[
          { id: "message", label: "Message", icon: Message01Icon, onClick: () => toggle("message"), active: panel === "message" },
          {
            id: "refresh",
            label: "Refresh",
            icon: RefreshIcon,
            onClick: () => void run(() => requestRefresh(id), "Asked for a fresh report. It arrives when they next open Genga."),
          },
          { id: "note", label: "Note", icon: Note01Icon, onClick: () => toggle("note"), active: panel === "note" },
          {
            id: "copy",
            label: "Copy ID",
            icon: Copy01Icon,
            onClick: () => void navigator.clipboard.writeText(id).then(() => flash.show("Device ID copied.")),
          },
          {
            id: "export",
            label: "Export",
            icon: Download04Icon,
            onClick: () => {
              downloadJson(`genga-${name.toLowerCase().replace(/\s+/g, "-")}`, { id, usage: device, detail, inbox, note })
              flash.show("Downloaded everything we hold on them.")
            },
          },
          { id: "delete", label: "Delete", icon: Delete02Icon, onClick: () => toggle("delete"), tone: "red", active: panel === "delete" },
        ]}
      />

      {flash.node}

      <Reveal open={panel === "message"}>
        <Composer to={name} onCancel={() => setPanel(null)} onSend={(t, b) => run(() => sendMessage(id, t, b), `Message queued for ${name}.`)} />
      </Reveal>
      <Reveal open={panel === "note"}>
        <NoteEditor initial={note?.note ?? ""} onCancel={() => setPanel(null)} onSave={(t) => run(() => saveNote(id, t), "Note saved.")} />
      </Reveal>
      <Reveal open={panel === "delete"}>
        <Confirm
          text={`This removes ${name}'s report, names, balances, your note and any message waiting for them. If sharing is still on, the phone sends a new report the next time it opens.`}
          action="Delete their data"
          onCancel={() => setPanel(null)}
          onConfirm={async () => {
            try {
              await deletePhoneData(id)
              forgetAllDetail()
              close()
            } catch (e) {
              flash.show(errorText(e), "error")
            }
          }}
        />
      </Reveal>

      {note?.note && panel !== "note" && (
        <button onClick={() => toggle("note")} className="rounded-2xl border border-dashed border-border px-4 py-3 text-left text-sm text-pretty text-muted-foreground transition-colors hover:text-foreground">
          {note.note}
        </button>
      )}

      {detail ? (
        <>
          <div>
            <p className="text-xs text-muted-foreground">Across every account</p>
            <p className={cn("tabular mt-1 text-4xl font-medium tracking-tight", detail.totalBalance < 0 && "text-genga-red")}>{rwf(detail.totalBalance)}</p>
            {detail.money30d && (
              <p className="mt-1 text-sm text-muted-foreground">
                {rwf(detail.money30d.spent)} out, {rwf(detail.money30d.income)} in over the last 30 days
              </p>
            )}
          </div>
          <Segmented
            value={tab}
            onChange={setTab}
            className="w-full [&>button]:flex-1 [&>button]:justify-center"
            options={[
              { value: "money", label: "Money" },
              { value: "shared", label: "Shared" },
              { value: "features", label: "Features" },
              { value: "phone", label: "Phone" },
            ]}
          />
          <motion.div key={tab} initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={springs.snappy}>
            {tab === "money" && <MoneyTab detail={detail} />}
            {tab === "shared" && <SharedTab detail={detail} />}
            {tab === "features" && <FeaturesTab detail={detail} />}
            {tab === "phone" && <PhoneTab device={device} inbox={inbox} note={note} />}
          </motion.div>
        </>
      ) : (
        <>
          <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">
            This phone shares counts only. Names and balances appear once it updates the app and agrees to share them. Messages and refresh
            requests still reach it.
          </p>
          <PhoneTab device={device} inbox={inbox} note={note} />
        </>
      )}
    </>
  )
}
