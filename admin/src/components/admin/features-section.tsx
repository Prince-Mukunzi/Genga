"use client"

import { motion } from "motion/react"
import { useEffect, useState } from "react"

import { EmptyState, GhostBar } from "@/components/admin/empty-state"
import { SectionHeader } from "@/components/admin/insight-sections"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import { Skeleton } from "@/components/ui/skeleton"
import { useAllDetail } from "@/hooks/use-all-detail"
import { type Detail, FEATURE_IDS, type FeatureId, median } from "@/lib/detail"
import { FEATURES } from "@/lib/features"
import { fetchDevicesByIds } from "@/lib/queries"

const TONES = {
  active: "var(--genga-brand)",
  tried: "color-mix(in oklab, var(--genga-amber) 75%, var(--genga-elevated))",
  never: "var(--genga-elevated)",
} as const

const LEGEND = [
  { id: "active", label: "Used it in the last 30 days" },
  { id: "tried", label: "Tried it, then stopped" },
  { id: "never", label: "Never touched it" },
] as const

type Stat = {
  id: FeatureId
  active: number
  tried: number
  never: number
  keep: number | null
  uses: number
  lift: number | null
}

const avg = (v: number[]) => (v.length === 0 ? 0 : v.reduce((s, x) => s + x, 0) / v.length)

function useActiveDays(details: Detail[] | null) {
  const [days, setDays] = useState<Record<string, number> | null>(null)
  useEffect(() => {
    if (!details || details.length === 0) return
    let live = true
    fetchDevicesByIds(details.map((d) => d.id)).then(
      (devices) =>
        live &&
        setDays(Object.fromEntries(devices.flatMap((d) => (d.activeDays30 === undefined ? [] : [[d.id, d.activeDays30] as const])))),
      () => live && setDays({}),
    )
    return () => {
      live = false
    }
  }, [details])
  return days
}

function stats(details: Detail[], days: Record<string, number>): Stat[] {
  return FEATURE_IDS.map((id) => {
    const with_ = details.filter((d) => d.features[id])
    const by = (s: string) => with_.filter((d) => d.features[id]?.status === s)
    const active = by("active")
    const tried = by("tried")
    const never = by("never")
    const daysOf = (list: Detail[]) => list.flatMap((d) => (days[d.id] === undefined ? [] : [days[d.id] ?? 0]))
    const a = daysOf(active)
    const n = daysOf(never)
    return {
      id,
      active: active.length,
      tried: tried.length,
      never: never.length,
      keep: active.length + tried.length >= 5 ? active.length / (active.length + tried.length) : null,
      uses: median(active.map((d) => d.features[id]?.uses30d ?? 0)),
      lift: a.length >= 3 && n.length >= 3 ? avg(a) - avg(n) : null,
    }
  }).sort((x, y) => y.active - x.active)
}

function Insight({ label, value, unit, text }: { label: string; value: number; unit: string; text: string }) {
  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="mt-5">
        <RollingNumber value={value} className="text-3xl font-medium tracking-tight" />
        <span className="ml-1 text-sm text-muted-foreground">{unit}</span>
      </p>
      <p className="mt-2 text-sm text-pretty text-muted-foreground">{text}</p>
    </Spotlight>
  )
}

function Insights({ rows }: { rows: Stat[] }) {
  const kept = rows.filter((r) => r.keep !== null).sort((a, b) => (b.keep ?? 0) - (a.keep ?? 0))
  const best = kept[0]
  const worst = kept.at(-1)
  const pull = rows.filter((r) => r.lift !== null).sort((a, b) => (b.lift ?? 0) - (a.lift ?? 0))[0]
  const pct = (v: number | null) => Math.round((v ?? 0) * 100)

  return (
    <div className="mb-3 grid gap-3 md:grid-cols-3">
      {best && (
        <Insight
          label="Sticks best"
          value={pct(best.keep)}
          unit="%"
          text={`of people who try ${FEATURES[best.id].label} are still using it.`}
        />
      )}
      {worst && worst !== best && (
        <Insight
          label="Dropped most"
          value={100 - pct(worst.keep)}
          unit="%"
          text={`of people who try ${FEATURES[worst.id].label} stop. Worth a look at why.`}
        />
      )}
      {pull && (
        <Insight
          label="Brings people back"
          value={Math.round((pull.lift ?? 0) * 10) / 10}
          unit="more days"
          text={`a month that people who use ${FEATURES[pull.id].label} open Genga, compared with those who never have.`}
        />
      )}
    </div>
  )
}

function Row({ r, total, index }: { r: Stat; total: number; index: number }) {
  const parts = [
    { id: "active", value: r.active },
    { id: "tried", value: r.tried },
    { id: "never", value: r.never },
  ] as const
  const share = total > 0 ? Math.round((r.active / total) * 100) : 0
  const facts = [
    r.uses > 0 && `a typical user, ${Math.round(r.uses)} ${FEATURES[r.id].use} a month`,
    r.keep !== null && `${Math.round(r.keep * 100)}% keep using it after trying`,
    r.lift !== null && r.lift >= 0.5 && `${Math.round(r.lift * 10) / 10} more active days`,
  ].filter(Boolean)

  return (
    <li className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-6 gap-y-3 px-6 py-5 sm:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)_auto]">
      <div className="min-w-0">
        <p className="text-[15px]">{FEATURES[r.id].label}</p>
        <p className="mt-0.5 text-sm text-pretty text-muted-foreground">{facts.length > 0 ? facts.join(" · ") : "Too few people yet to say more"}</p>
      </div>
      <div className="col-span-2 row-start-2 flex h-2 gap-0.5 overflow-hidden rounded-full sm:col-span-1 sm:row-start-auto">
        {parts.map((p, k) =>
          p.value > 0 ? (
            <motion.span
              key={p.id}
              title={`${p.value} ${LEGEND[k]?.label.toLowerCase()}`}
              className="h-full origin-left first:rounded-l-full last:rounded-r-full"
              style={{ flexGrow: p.value, backgroundColor: TONES[p.id] }}
              initial={{ scaleX: 0 }}
              whileInView={{ scaleX: 1 }}
              viewport={{ once: true }}
              transition={{ ...springs.roll, delay: 0.1 + index * 0.04 + k * 0.06 }}
            />
          ) : null,
        )}
      </div>
      <p className="w-16 text-right">
        <RollingNumber value={share} delay={index * 0.04} className="text-2xl font-medium tracking-tight" />
        <span className="text-sm text-muted-foreground">%</span>
      </p>
    </li>
  )
}

export function FeaturesSection() {
  const { details, error } = useAllDetail()
  const days = useActiveDays(details)
  const sharing = details?.filter((d) => Object.keys(d.features).length > 0) ?? null
  const rows = sharing && days ? stats(sharing, days) : null

  return (
    <Reveal>
      <SectionHeader
        title="What people use"
        hint={
          sharing?.length === 0
            ? "Which features people use, keep using and drop."
            : sharing
              ? `From the ${sharing.length.toLocaleString("en-US")} phones that share details. The number is who used it in the last 30 days.`
              : "Loading what each phone uses."
        }
      >
        {sharing?.length !== 0 && (
          <ul className="flex flex-wrap gap-x-5 gap-y-2 text-sm text-muted-foreground">
            {LEGEND.map((l) => (
              <li key={l.id} className="flex items-center gap-2">
                <span className="size-2.5 rounded-full ring-1 ring-border" style={{ backgroundColor: TONES[l.id] }} />
                {l.label}
              </li>
            ))}
          </ul>
        )}
      </SectionHeader>
      {error && <p className="mb-3 rounded-2xl border border-genga-red/30 bg-genga-red/10 px-4 py-3 text-sm text-genga-red">{error}</p>}
      {sharing?.length === 0 ? (
        <EmptyState
          title="No feature use yet"
          text="It arrives with the next report from phones on the newest app."
          className="p-0"
        >
          <div className="divide-y divide-border">
            {[60, 45, 30, 20, 12].map((w, k) => (
              <div key={k} className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-6 px-6 py-5 sm:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)_auto]">
                <div className="flex flex-col gap-2">
                  <GhostBar className="w-32" />
                  <GhostBar className="h-2 w-56" />
                </div>
                <span className="hidden h-2 rounded-full bg-foreground/[0.08] sm:block" style={{ width: `${w + 30}%` }} />
                <span className="block h-7 w-12 rounded-lg bg-foreground/[0.08]" />
              </div>
            ))}
          </div>
        </EmptyState>
      ) : !rows || !sharing ? (
        <div className="flex flex-col gap-3">
          <Skeleton className="h-36 rounded-[22px] bg-card" />
          <Skeleton className="h-96 rounded-[22px] bg-card" />
        </div>
      ) : (
        <>
          <Insights rows={rows} />
          <ol className="divide-y divide-border rounded-[22px] border border-border bg-card">
            {rows.map((r, k) => (
              <Row key={r.id} r={r} total={sharing.length} index={k} />
            ))}
          </ol>
        </>
      )}
    </Reveal>
  )
}
