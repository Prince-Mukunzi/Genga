"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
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

// One dot per person out of a hundred reads more plainly than a chart.
function Bands({ i }: { i: Insights }) {
  const [hover, setHover] = useState<number | null>(null)
  const counts = hundred(BANDS.map((k) => i.bands[k]))
  const dots = counts.flatMap((c, k) => Array.from({ length: c }, () => k))

  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6" onPointerLeave={() => setHover(null)}>
      <p className="text-sm text-muted-foreground">Out of every 100 people, in the last 30 days</p>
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
        {BANDS.map((b, k) => (
          <li
            key={b}
            onPointerEnter={() => setHover(k)}
            className={cn("flex items-center gap-3 transition-opacity", hover !== null && hover !== k && "opacity-40")}
          >
            <span className="size-2.5 shrink-0 rounded-full" style={{ backgroundColor: bandTone(k) }} />
            <span className="tabular w-7 font-medium">{counts[k]}</span>
            <span className="text-muted-foreground">{BAND_SENTENCE[b]}</span>
          </li>
        ))}
      </ul>
    </Spotlight>
  )
}

export function MoneySection({ i }: { i: Insights }) {
  return (
    <Reveal>
      <SectionHeader
        title="How money moves"
        hint={`How transactions get into Genga, and how much each person moves a month. From the ${i.reporting.toLocaleString("en-US")} phones on the newest app.`}
      />
      <div className="grid gap-3 lg:grid-cols-2">
        <Sources i={i} />
        <Bands i={i} />
      </div>
    </Reveal>
  )
}
