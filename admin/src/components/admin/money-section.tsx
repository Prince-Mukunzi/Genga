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

const BAND_LABELS: Record<(typeof BANDS)[number], string> = {
  none: "Nothing",
  under_50k: "Under 50k",
  "50k_250k": "50k to 250k",
  "250k_1m": "250k to 1M",
  over_1m: "Over 1M",
}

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

// Columns rise left to right with the money band, so the shape of the
// market reads at a glance.
function Bands({ i }: { i: Insights }) {
  const [hover, setHover] = useState<string | null>(null)
  const total = BANDS.reduce((s, k) => s + i.bands[k], 0)
  const max = Math.max(...BANDS.map((k) => i.bands[k]), 1)
  const paying = i.bands["250k_1m"] + i.bands.over_1m

  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
      <div className="flex items-start justify-between gap-4">
        <div>
          <p className="text-sm text-muted-foreground">Money moved per device, last 30 days</p>
          <p className="mt-2 text-sm">
            <span className="text-genga-brand">{pct(paying, total)}%</span>
            <span className="text-muted-foreground"> move over 250k RWF a month</span>
          </p>
        </div>
        <span className="text-xs text-muted-foreground">RWF, in ranges</span>
      </div>
      <div className="mt-6 flex h-52 items-end gap-3" onPointerLeave={() => setHover(null)}>
        {BANDS.map((k, n) => {
          const on = hover === null || hover === k
          return (
            <div key={k} className="flex h-full flex-1 flex-col justify-end" onPointerEnter={() => setHover(k)}>
              <span className={cn("tabular mb-2 text-center text-sm transition-opacity", !on && "opacity-30")}>{pct(i.bands[k], total)}%</span>
              <motion.span
                className={cn("block origin-bottom rounded-[10px] transition-opacity", !on && "opacity-30")}
                style={{
                  height: `${Math.max((i.bands[k] / max) * 100, 2)}%`,
                  backgroundColor: k === "none" ? "var(--genga-faint)" : `color-mix(in oklab, var(--genga-brand) ${40 + n * 15}%, var(--genga-elevated))`,
                }}
                initial={{ scaleY: 0 }}
                whileInView={{ scaleY: 1 }}
                viewport={{ once: true }}
                transition={{ ...springs.bouncy, delay: 0.15 + n * 0.08 }}
              />
            </div>
          )
        })}
      </div>
      <div className="mt-3 flex gap-3 text-center text-xs text-muted-foreground">
        {BANDS.map((k) => (
          <span key={k} className="flex-1">
            {BAND_LABELS[k]}
          </span>
        ))}
      </div>
    </Spotlight>
  )
}

export function MoneySection({ i }: { i: Insights }) {
  return (
    <Reveal>
      <SectionHeader title="Money" hint={`How it gets in and how much moves · ${i.reporting.toLocaleString("en-US")} devices on the latest app`} />
      <div className="grid gap-3 lg:grid-cols-2">
        <Sources i={i} />
        <Bands i={i} />
      </div>
    </Reveal>
  )
}
