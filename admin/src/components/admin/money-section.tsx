"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { EmptyState, GhostBar, GhostBarList, GhostDots, GhostStrip, GhostTile } from "@/components/admin/empty-state"
import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import { useAllDetail } from "@/hooks/use-all-detail"
import { type Detail, median } from "@/lib/detail"
import { BANDS, type Insights, SOURCES } from "@/lib/insights"
import { cn } from "@/lib/utils"

const SOURCE_META: Record<(typeof SOURCES)[number], { label: string; color: string }> = {
  capture: { label: "Captured from MoMo", color: "var(--genga-brand)" },
  recurring: { label: "Recurring bills", color: "var(--genga-brand-2)" },
  dial: { label: "Paid through Genga", color: "color-mix(in oklab, var(--genga-brand) 55%, var(--genga-neutral))" },
  manual: { label: "Typed by hand", color: "var(--genga-neutral)" },
}
const SOURCE_ORDER = ["capture", "recurring", "dial", "manual"] as const

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

function Sources({ i }: { i: Insights }) {
  const [hover, setHover] = useState<string | null>(null)
  const total = SOURCES.reduce((s, k) => s + i.sources[k], 0)
  const automatic = total - i.sources.manual

  if (total === 0)
    return (
      <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
        <p className="text-sm text-muted-foreground">How transactions get in</p>
        <EmptyState framed={false} title="Nothing recorded this month" text="Captured, recurring, dialled and typed transactions are split out here.">
          <span className="mt-2 block h-12 w-24 rounded-xl bg-foreground/[0.08]" />
          <div className="mt-auto pt-8">
            <GhostStrip parts={[4, 2, 1, 3]} />
          </div>
        </EmptyState>
      </Spotlight>
    )

  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
      <p className="text-sm text-muted-foreground">Recorded without typing</p>
      <p className="mt-2">
        <RollingNumber value={pct(automatic, total)} className="text-5xl font-medium tracking-tight" />
        <span className="text-2xl text-muted-foreground">%</span>
      </p>
      <p className="mt-1 text-xs text-muted-foreground">of {total.toLocaleString("en-US")} transactions in the last 30 days</p>
      <div className="mt-auto pt-8">
        <MixStrip
          label="How transactions get in"
          segments={SOURCE_ORDER.map((k) => ({ id: k, label: SOURCE_META[k].label, value: i.sources[k], color: SOURCE_META[k].color }))}
          hover={hover}
          onHover={setHover}
        />
        <ul className="mt-4 grid grid-cols-2 gap-x-6 gap-y-2 text-sm">
          {SOURCE_ORDER.map((k) => (
            <li
              key={k}
              onPointerEnter={() => setHover(k)}
              onPointerLeave={() => setHover(null)}
              className={cn("flex items-center justify-between transition-opacity", hover !== null && hover !== k && "opacity-40")}
            >
              <span className="flex items-center gap-2">
                <span className="size-2.5 rounded-full" style={{ backgroundColor: SOURCE_META[k].color }} />
                {SOURCE_META[k].label}
              </span>
              <span className="tabular text-muted-foreground">{pct(i.sources[k], total)}%</span>
            </li>
          ))}
        </ul>
      </div>
    </Spotlight>
  )
}

const BAND_SENTENCE: Record<(typeof BANDS)[number], string> = {
  none: "recorded no money moving",
  under_50k: "moved under 50,000 RWF",
  "50k_250k": "moved 50,000 to 250,000 RWF",
  "250k_1m": "moved 250,000 RWF to 1 million",
  over_1m: "moved over 1 million RWF",
}

const bandTone = (k: number) =>
  k === 0 ? "var(--genga-faint)" : `color-mix(in oklab, var(--genga-brand) ${[0, 30, 55, 80, 100][k] ?? 100}%, var(--genga-elevated))`

// Splits 100 dots across the bands so they always add up to exactly 100.
function hundred(values: number[]): number[] {
  const total = values.reduce((s, v) => s + v, 0)
  if (total === 0) return values.map(() => 0)
  const raw = values.map((v) => (v / total) * 100)
  const out = raw.map(Math.floor)
  const order = raw.map((r, k) => ({ k, rest: r - Math.floor(r) })).sort((a, b) => b.rest - a.rest)
  const short = 100 - out.reduce((s, v) => s + v, 0)
  for (let j = 0; j < short; j++) {
    const at = order[j]?.k ?? 0
    out[at] = (out[at] ?? 0) + 1
  }
  return out
}

type Group = { label: string; value: number }

// One dot per person out of a hundred reads more plainly than a chart.
function Waffle({ title, groups, foot }: { title: string; groups: Group[]; foot?: string }) {
  const [hover, setHover] = useState<number | null>(null)
  const counts = hundred(groups.map((g) => g.value))
  const dots = counts.flatMap((c, k) => Array.from({ length: c }, () => k))

  if (dots.length === 0)
    return (
      <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
        <p className="text-sm text-muted-foreground">{title}</p>
        <EmptyState framed={false} title="No one to count yet" text="Each phone that reports becomes a dot here.">
          <GhostDots />
        </EmptyState>
      </Spotlight>
    )

  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6" onPointerLeave={() => setHover(null)}>
      <p className="text-sm text-muted-foreground">{title}</p>
      <div className="mt-5 grid grid-cols-20 gap-1.5" aria-hidden>
        {dots.map((k, d) => (
          <motion.span
            key={d}
            className="aspect-square rounded-full transition-opacity"
            style={{ backgroundColor: bandTone(k), opacity: hover === null || hover === k ? 1 : 0.2 }}
            initial={{ scale: 0 }}
            whileInView={{ scale: 1 }}
            viewport={{ once: true }}
            transition={{ ...springs.bouncy, delay: 0.1 + d * 0.006 }}
            onPointerEnter={() => setHover(k)}
          />
        ))}
      </div>
      <ul className="mt-6 flex flex-col gap-2 text-sm">
        {groups.map((g, k) => (
          <li
            key={g.label}
            onPointerEnter={() => setHover(k)}
            className={cn("flex items-center gap-3 transition-opacity", hover !== null && hover !== k && "opacity-40")}
          >
            <span className="size-2.5 shrink-0 rounded-full" style={{ backgroundColor: bandTone(k) }} />
            <span className="tabular w-7 font-medium">{counts[k]}</span>
            <span className="text-muted-foreground">{g.label}</span>
          </li>
        ))}
      </ul>
      {foot && <p className="mt-auto pt-6 text-xs text-muted-foreground">{foot}</p>}
    </Spotlight>
  )
}

function Stat({ label, value, hint }: { label: string; value: number; hint: string }) {
  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="mt-5">
        <RollingNumber value={value} format={compact} className="text-3xl font-medium tracking-tight" />
        <span className="ml-1.5 text-sm text-muted-foreground">RWF</span>
      </p>
      <p className="mt-2 text-xs text-muted-foreground">{hint}</p>
    </Spotlight>
  )
}

function WhereItGoes({ people }: { people: Detail[] }) {
  const byName = new Map<string, { spent: number; people: number }>()
  for (const d of people)
    for (const c of d.categories30d) {
      const cur = byName.get(c.name) ?? { spent: 0, people: 0 }
      byName.set(c.name, { spent: cur.spent + c.spent, people: cur.people + 1 })
    }
  const rows = [...byName.entries()].sort((a, b) => b[1].spent - a[1].spent).slice(0, 8)
  const total = [...byName.values()].reduce((s, v) => s + v.spent, 0)
  const top = rows[0]?.[1].spent ?? 0

  if (rows.length === 0 || total === 0)
    return (
      <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
        <p className="text-sm text-muted-foreground">Where spending goes</p>
        <EmptyState framed={false} title="No spending in the last 30 days" text="The biggest categories show up here once people spend." className="mt-5">
          <GhostBarList rows={6} />
        </EmptyState>
      </Spotlight>
    )

  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-6">
      <p className="text-sm text-muted-foreground">Where spending goes</p>
      <ol className="mt-5 flex flex-col gap-4">
        {rows.map(([name, v], k) => (
          <li key={name} className="text-sm">
            <div className="flex items-baseline justify-between gap-4">
              <span className="truncate">{name}</span>
              <span className="tabular shrink-0 text-muted-foreground">
                <span className="text-foreground">{pct(v.spent, total)}%</span> · {v.people} {v.people === 1 ? "person" : "people"}
              </span>
            </div>
            <div className="mt-2 h-1.5 overflow-hidden rounded-full bg-genga-elevated">
              <motion.span
                className="block h-full origin-left rounded-full bg-genga-brand"
                style={{ width: `${top > 0 ? (v.spent / top) * 100 : 0}%` }}
                initial={{ scaleX: 0 }}
                whileInView={{ scaleX: 1 }}
                viewport={{ once: true }}
                transition={{ ...springs.roll, delay: 0.1 + k * 0.05 }}
              />
            </div>
          </li>
        ))}
      </ol>
    </Spotlight>
  )
}

const SPEND_BANDS = [
  { max: 0, label: "spent nothing" },
  { max: 50_000, label: "spent under 50,000 RWF" },
  { max: 250_000, label: "spent 50,000 to 250,000 RWF" },
  { max: 1_000_000, label: "spent 250,000 RWF to 1 million" },
  { max: Infinity, label: "spent over 1 million RWF" },
]

function spendGroups(people: Detail[]): Group[] {
  const counts = SPEND_BANDS.map(() => 0)
  for (const d of people) {
    const k = SPEND_BANDS.findIndex((b) => (d.money30d?.spent ?? 0) <= b.max)
    counts[k] = (counts[k] ?? 0) + 1
  }
  return SPEND_BANDS.map((b, k) => ({ label: b.label, value: counts[k] ?? 0 }))
}

function leftoverGroups(people: Detail[]): Group[] {
  const g = { none: 0, over: 0, thin: 0, some: 0, lots: 0 }
  for (const d of people) {
    const m = d.money30d
    if (!m || m.income <= 0) g.none++
    else {
      const kept = (m.income - m.spent) / m.income
      if (kept < 0) g.over++
      else if (kept < 0.1) g.thin++
      else if (kept < 0.3) g.some++
      else g.lots++
    }
  }
  return [
    { label: "recorded no money coming in", value: g.none },
    { label: "spent more than came in", value: g.over },
    { label: "kept back under a tenth", value: g.thin },
    { label: "kept back a tenth to almost a third", value: g.some },
    { label: "kept back a third or more", value: g.lots },
  ]
}

function RealFlows({ people, i }: { people: Detail[]; i: Insights }) {
  const sum = (f: (m: NonNullable<Detail["money30d"]>) => number) => people.reduce((s, d) => s + (d.money30d ? f(d.money30d) : 0), 0)
  const spent = sum((m) => m.spent)
  const fees = sum((m) => m.fees)
  const spenders = people.filter((d) => (d.money30d?.count ?? 0) > 0)

  return (
    <div className="flex flex-col gap-3">
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Stat label="Spent" value={spent} hint="By everyone together" />
        <Stat label="Came in" value={sum((m) => m.income)} hint="Salaries, sales and money received" />
        <Stat label="Typical person spends" value={median(spenders.map((d) => d.money30d?.spent ?? 0))} hint="Half spend more, half less" />
        <Stat label="Lost to MoMo fees" value={fees} hint={`${spent > 0 ? ((fees / spent) * 100).toFixed(1) : "0"}% of all spending`} />
      </div>
      <div className="grid gap-3 lg:grid-cols-2">
        <WhereItGoes people={people} />
        <Waffle title="Out of every 100 people" groups={spendGroups(people)} />
      </div>
      <div className="grid gap-3 lg:grid-cols-2">
        <Waffle title="What is left after spending, out of every 100 people" groups={leftoverGroups(people)} />
        <Sources i={i} />
      </div>
    </div>
  )
}

export function MoneySection({ i }: { i: Insights }) {
  const { details } = useAllDetail()
  const people = details?.filter((d) => d.money30d) ?? []

  if (people.length === 0 && i.reporting === 0)
    return (
      <Reveal>
        <SectionHeader title="How money moves" hint="How transactions get into Genga, and how much each person moves a month." />
        <EmptyState title="No money flows yet" text="Amounts appear once phones on the newest app share their month." framed={false}>
          <div className="grid gap-3 lg:grid-cols-2">
            <GhostTile className="p-6">
              <GhostBar className="w-40" />
              <span className="mt-4 block h-12 w-24 rounded-xl bg-foreground/[0.08]" />
              <div className="mt-auto pt-8">
                <GhostStrip parts={[4, 2, 1, 3]} />
              </div>
            </GhostTile>
            <GhostTile className="p-6">
              <GhostBar className="w-48" />
              <GhostDots />
            </GhostTile>
          </div>
        </EmptyState>
      </Reveal>
    )

  return (
    <Reveal>
      <SectionHeader
        title="How money moves"
        hint={
          people.length > 0
            ? `Real amounts from the ${people.length.toLocaleString("en-US")} phones that share them, over the last 30 days.`
            : `How transactions get into Genga, and how much each person moves a month. From the ${i.reporting.toLocaleString("en-US")} phones on the newest app.`
        }
      />
      {people.length > 0 ? (
        <RealFlows people={people} i={i} />
      ) : (
        <div className="grid gap-3 lg:grid-cols-2">
          <Sources i={i} />
          <Waffle title="Out of every 100 people, in the last 30 days" groups={BANDS.map((b) => ({ label: BAND_SENTENCE[b], value: i.bands[b] }))} />
        </div>
      )}
    </Reveal>
  )
}
