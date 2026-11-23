"use client"

import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { TrendChart, type TrendPoint } from "@/components/admin/trend-chart"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Segmented } from "@/components/motion/segmented"
import { Spotlight } from "@/components/motion/spotlight"
import { HABIT, type Insights, type Retention } from "@/lib/insights"
import { cn } from "@/lib/utils"

type Series = "devices" | "active30" | "transactions30d"

const SERIES = [
  { value: "devices", label: "Devices" },
  { value: "active30", label: "Active" },
  { value: "transactions30d", label: "Transactions" },
] as const satisfies readonly { value: Series; label: string }[]

const HABIT_TONES = ["var(--genga-faint)", "var(--genga-neutral)", "var(--genga-brand-2)", "var(--genga-brand)"]

const whole = (v: number) => Math.round(v).toLocaleString("en-US")
const rate = (r: Retention) => (r.yes + r.no > 0 ? Math.round((r.yes / (r.yes + r.no)) * 100) : 0)

function points(i: Insights, series: Series): TrendPoint[] {
  if (series === "devices") return i.growth.map((g) => ({ at: g.week, value: g.devices }))
  return i.history.map((h) => ({ at: h.day, value: h[series] }))
}

function RetentionStat({ label, hint, r, delay }: { label: string; hint: string; r: Retention; delay: number }) {
  return (
    <div>
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="mt-2">
        <RollingNumber value={rate(r)} delay={delay} className="text-5xl font-medium tracking-tight" />
        <span className="text-2xl text-muted-foreground">%</span>
      </p>
      <p className="mt-1 text-xs text-muted-foreground">
        {hint} · {whole(r.yes + r.no)} devices
      </p>
    </div>
  )
}

export function GrowthSection({ i }: { i: Insights }) {
  const [series, setSeries] = useState<Series>("devices")
  const [hover, setHover] = useState<string | null>(null)
  const data = points(i, series)
  const thin = series !== "devices" && data.length < 2

  return (
    <Reveal>
      <SectionHeader title="Growth" hint="Joins, retention and habit" />
      <div className="grid gap-3 lg:grid-cols-[1.6fr_1fr]">
        <Spotlight className="rounded-[22px] border border-border bg-card p-6">
          <div className="mb-2 flex flex-wrap items-center justify-between gap-3">
            <p className="text-sm text-muted-foreground">
              {series === "devices" ? "Devices that joined, last 12 weeks" : "Saved each day you open the dashboard"}
            </p>
            <Segmented value={series} onChange={setSeries} options={SERIES} />
          </div>
          {thin ? (
            <div className="grid h-80 place-items-center text-center text-sm text-muted-foreground">
              History starts today. Each day you open the dashboard adds a point.
            </div>
          ) : (
            <TrendChart key={series} points={data} format={whole} />
          )}
        </Spotlight>

        <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
          <div className="grid grid-cols-2 gap-6">
            <RetentionStat label="Back in week 2" hint="Opened on days 7 to 13" r={i.week2} delay={0.1} />
            <RetentionStat label="Still here in month 2" hint="Opened on days 30 to 59" r={i.month2} delay={0.2} />
          </div>
          <div className="mt-auto pt-8">
            <MixStrip
              label="Days opened in the last 30"
              segments={HABIT.map((h, k) => ({ id: h.id, label: h.label, value: i.habit[h.id], color: HABIT_TONES[k] ?? "" }))}
              hover={hover}
              onHover={setHover}
            />
            <div className="mt-3 grid grid-cols-4 gap-2 text-xs">
              {HABIT.map((h, k) => (
                <span
                  key={h.id}
                  onPointerEnter={() => setHover(h.id)}
                  onPointerLeave={() => setHover(null)}
                  className={cn("transition-opacity", hover !== null && hover !== h.id && "opacity-40")}
                >
                  <span className="mb-1 block h-1 w-4 rounded-full" style={{ backgroundColor: HABIT_TONES[k] }} />
                  <span className="text-muted-foreground">{h.label}</span>
                </span>
              ))}
            </div>
          </div>
        </Spotlight>
      </div>
    </Reveal>
  )
}
