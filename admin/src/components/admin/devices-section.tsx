"use client"

import { Download04Icon, GridViewIcon, LayoutTable01Icon, Search01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { AnimatePresence, LayoutGroup, motion } from "motion/react"
import { useState } from "react"

import {
  DeviceAvatar,
  DeviceMenu,
  DeviceName,
  DeviceStatusLabel,
  SpaceBadge,
  UsageBar,
} from "@/components/admin/device-parts"
import { EmptyState, GhostRows } from "@/components/admin/empty-state"
import { Pagination } from "@/components/admin/pagination"
import { useInspector } from "@/components/admin/inspector-context"
import { Segmented } from "@/components/motion/segmented"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import { Skeleton } from "@/components/ui/skeleton"
import { useDevices } from "@/hooks/use-devices"
import { useNames } from "@/hooks/use-names"
import { type DeviceFilter, PAGE_SIZE } from "@/lib/queries"
import { type Device, brandName, spaceKindOf, statusOf, timeAgo } from "@/lib/usage"

type View = "table" | "cards"

const FILTERS = [
  { value: "all", label: "All" },
  { value: "active", label: "Active" },
  { value: "new", label: "New" },
  { value: "dormant", label: "Dormant" },
] as const satisfies readonly { value: DeviceFilter; label: string }[]

const ROW = "grid grid-cols-[minmax(0,1.6fr)_0.8fr_1fr_0.8fr_1.2fr_0.9fr] items-center gap-4"

function exportCsv(devices: Device[]) {
  const header = ["device_id", "platform", "app_version", "status", "space", "main_account", "accounts", "transactions_30d", "transactions", "first_seen", "last_seen"]
  const rows = devices.map((d) => [
    d.id,
    d.platform,
    d.appVersion,
    statusOf(d),
    spaceKindOf(d),
    brandName(d.mainBrand),
    d.accounts,
    d.transactions30d,
    d.transactions,
    d.firstSeen.toISOString(),
    d.lastSeen.toISOString(),
  ])
  const csv = [header, ...rows].map((r) => r.map((v) => `"${String(v).replaceAll('"', '""')}"`).join(",")).join("\n")
  const url = URL.createObjectURL(new Blob([csv], { type: "text/csv" }))
  const a = document.createElement("a")
  a.href = url
  a.download = `genga-devices-${new Date().toISOString().slice(0, 10)}.csv`
  a.click()
  URL.revokeObjectURL(url)
}

type ItemProps = { device: Device; max: number; index: number; name: string | undefined; onOpen: (d: Device) => void }

const openOnKey = (e: React.KeyboardEvent, open: () => void) => {
  if (e.key === "Enter" || e.key === " ") {
    e.preventDefault()
    open()
  }
}

function Row({ device, max, index, name, onOpen }: ItemProps) {
  return (
    <motion.div
      role="row"
      tabIndex={0}
      onClick={() => onOpen(device)}
      onKeyDown={(e) => openOnKey(e, () => onOpen(device))}
      layout
      initial={{ opacity: 0, y: 10 }}
      animate={{ opacity: 1, y: 0 }}
      exit={{ opacity: 0, transition: { duration: 0.12 } }}
      transition={{ ...springs.layout, delay: Math.min(index, 12) * 0.025 }}
      className={`${ROW} cursor-pointer border-t border-border px-5 py-3 transition-colors outline-none hover:bg-genga-elevated/40 focus-visible:bg-genga-elevated/40`}
    >
      <span role="cell" className="flex min-w-0 items-center gap-3">
        <DeviceAvatar device={device} />
        <DeviceName device={device} name={name} />
      </span>
      <span role="cell"><SpaceBadge device={device} /></span>
      <span role="cell" className="truncate text-sm">{brandName(device.mainBrand)}</span>
      <span role="cell"><DeviceStatusLabel device={device} /></span>
      <span role="cell" className="flex items-center gap-3">
        <UsageBar device={device} max={max} className="w-16" />
        <span className="tabular text-sm">{device.transactions30d}</span>
      </span>
      <span role="cell" className="text-sm text-muted-foreground">{timeAgo(device.lastSeen)}</span>
    </motion.div>
  )
}

function Card({ device, max, index, name, onOpen }: ItemProps) {
  return (
    <motion.div
      layout
      tabIndex={0}
      onClick={() => onOpen(device)}
      onKeyDown={(e) => openOnKey(e, () => onOpen(device))}
      className="cursor-pointer outline-none"
      initial={{ opacity: 0, scale: 0.96 }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: 0.96, transition: { duration: 0.12 } }}
      transition={{ ...springs.layout, delay: Math.min(index, 12) * 0.03 }}
    >
      <Spotlight className="rounded-[22px] border border-border bg-card p-5">
        <div className="flex items-start gap-3">
          <DeviceAvatar device={device} size={48} />
          <span className="min-w-0 flex-1 pt-1"><DeviceName device={device} name={name} /></span>
          <span onClick={(e) => e.stopPropagation()} onKeyDown={(e) => e.stopPropagation()}>
            <DeviceMenu device={device} />
          </span>
        </div>
        <div className="mt-4 flex items-center gap-3">
          <SpaceBadge device={device} />
          <DeviceStatusLabel device={device} />
        </div>
        <div className="my-4 h-px bg-border" />
        <div className="grid grid-cols-2 gap-4 text-sm">
          <div>
            <p className="text-xs text-muted-foreground">Main account</p>
            <p className="mt-1 truncate">{brandName(device.mainBrand)}</p>
          </div>
          <div>
            <p className="text-xs text-muted-foreground">Last seen</p>
            <p className="mt-1">{timeAgo(device.lastSeen)}</p>
          </div>
        </div>
        <div className="mt-4 flex items-baseline justify-between text-sm">
          <span className="text-xs text-muted-foreground">Transactions · 30d</span>
          <span className="tabular">{device.transactions30d}</span>
        </div>
        <UsageBar device={device} max={max} className="mt-2 h-1.5" />
      </Spotlight>
    </motion.div>
  )
}

export function DevicesSection() {
  const [filter, setFilter] = useState<DeviceFilter>("all")
  const [view, setView] = useState<View>("table")
  const [search, setSearch] = useState("")
  const { devices, page, pages, total: matching, loading, error, goTo } = useDevices(filter, search)
  const names = useNames(devices.map((d) => d.id))
  const { open } = useInspector()
  const setOpen = (d: Device) => open({ kind: "person", id: d.id })
  const first = (page - 1) * PAGE_SIZE
  const max = Math.max(1, ...devices.map((d) => d.transactions30d))

  return (
    <section>

      <div className="mb-4 flex flex-wrap items-center gap-2">
        <Segmented value={filter} onChange={setFilter} options={FILTERS} />
        <label className="flex h-10 min-w-56 flex-1 items-center gap-2 rounded-full border border-border bg-card px-4 text-sm text-muted-foreground focus-within:border-ring">
          <HugeiconsIcon icon={Search01Icon} size={18} />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search device ID"
            className="w-full bg-transparent text-foreground outline-none placeholder:text-muted-foreground"
          />
        </label>
        <motion.button
          whileTap={{ scale: 0.95 }}
          transition={springs.press}
          onClick={() => exportCsv(devices)}
          disabled={devices.length === 0}
          className="flex h-10 items-center gap-2 rounded-full bg-primary px-4 text-sm font-medium text-primary-foreground transition-opacity hover:opacity-90 disabled:opacity-40"
        >
          <HugeiconsIcon icon={Download04Icon} size={18} />
          Export CSV
        </motion.button>
        <Segmented
          value={view}
          onChange={setView}
          options={[
            { value: "table", label: "Table", icon: LayoutTable01Icon },
            { value: "cards", label: "Cards", icon: GridViewIcon },
          ]}
        />
      </div>

      {error && <p className="mb-4 rounded-2xl border border-genga-red/30 bg-genga-red/10 px-4 py-3 text-sm text-genga-red">{error}</p>}

      <LayoutGroup>
        {devices.length === 0 ? null : view === "table" ? (
          <div role="table" className={`overflow-x-auto rounded-[22px] border border-border bg-card transition-opacity ${loading ? "opacity-50" : ""}`}>
            <div className="min-w-[760px]">
              <div role="row" className={`${ROW} px-5 py-3 text-xs text-muted-foreground`}>
                <span>Device</span>
                <span>Space</span>
                <span>Main account</span>
                <span>Status</span>
                <span>Transactions · 30d</span>
                <span>Last seen</span>
              </div>
              <AnimatePresence mode="popLayout">
                {devices.map((d, i) => (
                  <Row key={d.id} device={d} max={max} index={i} name={names[d.id]} onOpen={setOpen} />
                ))}
              </AnimatePresence>
            </div>
          </div>
        ) : (
          <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
            <AnimatePresence mode="popLayout">
              {devices.map((d, i) => (
                <Card key={d.id} device={d} max={max} index={i} name={names[d.id]} onOpen={setOpen} />
              ))}
            </AnimatePresence>
          </div>
        )}
      </LayoutGroup>

      {loading && devices.length === 0 && (
        <div className="mt-3 flex flex-col gap-2">
          {Array.from({ length: 3 }, (_, i) => (
            <Skeleton key={i} className="h-14 rounded-2xl bg-card" />
          ))}
        </div>
      )}
      {!loading && devices.length === 0 && !error && (
        <EmptyState
          title={search ? "No device ID starts with that" : "No devices here yet"}
          text={search ? "Device IDs are case sensitive. Paste the start of one from the app's settings." : "Phones land here as they report."}
          className="px-5 py-2"
        >
          <GhostRows rows={6} />
        </EmptyState>
      )}
      {devices.length > 0 && (
        <div className="mt-4 flex flex-wrap items-center justify-between gap-3">
          <p className="tabular text-sm text-muted-foreground">
            {first + 1}–{first + devices.length} of {matching.toLocaleString("en-US")}
          </p>
          <Pagination
            page={page}
            pages={pages}
            onChange={(p) => void goTo(p)}
          />
        </div>
      )}
    </section>
  )
}
