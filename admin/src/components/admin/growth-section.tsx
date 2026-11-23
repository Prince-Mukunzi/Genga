"use client"

import { useState } from "react"

import { EmptyState, GhostBar, GhostLine, GhostTile, NoValue } from "@/components/admin/empty-state"

import { StepRings } from "@/components/admin/step-rings"
import { SectionHeader } from "@/components/admin/insight-sections"
import { TrendChart, type TrendPoint } from "@/components/admin/trend-chart"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Segmented } from "@/components/motion/segmented"
import { Spotlight } from "@/components/motion/spotlight"
import type { Insights, Retention } from "@/lib/insights"

type Series = "devices" | "active30" | "transactions30d"

const SERIES = [
  { value: "devices", label: "People" },
  { value: "active30", label: "Active" },
  { value: "transactions30d", label: "Transactions" },
] as const satisfies readonly { value: Series; label: string }[]

const CAPTION: Record<Series, string> = {
  devices: "Phones with Genga installed, week by week",
  active30: "Phones opened in the 30 days before each date",
  transactions30d: "Transactions recorded in the 30 days before each date",
}

const whole = (v: number) => Math.round(v).toLocaleString("en-US")
const pct = (part: number, total: number) => (total > 0 ? Math.round((part / total) * 100) : 0)
const rate = (r: Retention) => (r.yes + r.no > 0 ? pct(r.yes, r.yes + r.no) : null)

function points(i: Insights, series: Series): TrendPoint[] {
  if (series === "devices") return i.growth.map((g) => ({ at: g.week, value: g.devices }))
  return i.history.map((h) => ({ at: h.day, value: h[series] }))
}

function Fact({ value, label, hint, delay }: { value: number | null; label: string; hint: string; delay: number }) {
  return (
    <div className="flex items-baseline gap-4 border-t border-border py-4 first:border-t-0 first:pt-0 last:pb-0">
      <span className="w-20 shrink-0">
        {value === null ? (
          <NoValue text="Too early" />
        ) : (
          <>
            <RollingNumber value={value} delay={delay} className="text-3xl font-medium tracking-tight" />
            <span className="text-lg text-muted-foreground">%</span>
          </>
        )}
      </span>
      <span className="text-sm">
        {label}
        <span className="block text-xs text-muted-foreground">{hint}</span>
      </span>
    </div>
  )
}

export function GrowthSection({ i }: { i: Insights }) {
  const [series, setSeries] = useState<Series>("devices")
  const data = points(i, series)
  const thin = series !== "devices" && data.length < 2
  const daily = i.habit.daily

  if (i.funnel.installed === 0)
    return (
      <Reveal>
        <SectionHeader title="Growth" hint="How many people have Genga, whether they come back, and how far new people get." />
        <EmptyState
          title="Growth starts with the first phone"
          text="Installs, people coming back and first steps fill in as phones report."
          framed={false}
        >
          <div className="grid gap-3 lg:grid-cols-[1.6fr_1fr]">
            <GhostTile className="p-6">
              <GhostBar className="w-56" />
              <GhostLine />
            </GhostTile>
            <GhostTile className="justify-center gap-8 p-6">
              {[0, 1, 2].map((k) => (
                <div key={k} className="flex items-center gap-4">
                  <span className="block h-8 w-16 rounded-lg bg-foreground/[0.08]" />
                  <span className="flex flex-col gap-2">
                    <GhostBar className="w-40" />
                    <GhostBar className="h-2 w-56" />
                  </span>
                </div>
              ))}
            </GhostTile>
          </div>
        </EmptyState>
      </Reveal>
    )

  return (
    <Reveal>
      <SectionHeader title="Growth" hint="How many people have Genga, whether they come back, and how far new people get." />
      <div className="grid gap-3 lg:grid-cols-[1.6fr_1fr]">
        <Spotlight className="rounded-[22px] border border-border bg-card p-6">
          <div className="mb-2 flex flex-wrap items-center justify-between gap-3">
            <p className="text-sm text-muted-foreground">{CAPTION[series]}</p>
            <Segmented value={series} onChange={setSeries} options={SERIES} />
          </div>
          {thin ? (
            <div className="grid h-72 place-items-center text-center text-sm text-muted-foreground">
              A point is saved each day you open the dashboard, so this fills in over time.
            </div>
          ) : (
            <TrendChart key={series} points={data} format={whole} />
          )}
        </Spotlight>

        <Spotlight className="flex flex-col justify-center rounded-[22px] border border-border bg-card p-6">
          <Fact value={rate(i.week2)} label="Came back the next week" hint="Opened Genga again 7 to 13 days after installing" delay={0.1} />
          <Fact value={rate(i.month2)} label="Still using it after a month" hint="Opened Genga 30 to 59 days after installing" delay={0.2} />
          <Fact value={i.reporting > 0 ? pct(daily, i.reporting) : null} label="Open it most days" hint="20 or more of the last 30 days" delay={0.3} />
        </Spotlight>
      </div>
      <Spotlight className="mt-3 rounded-[22px] border border-border bg-card p-6">
        <p className="mb-6 text-sm text-muted-foreground">
          Getting started · {pct(i.firstTx.same_day, Object.values(i.firstTx).reduce((s, v) => s + v, 0))}% record something on their first day
        </p>
        <StepRings i={i} />
      </Spotlight>
    </Reveal>
  )
}
