"use client"

import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { springs } from "@/components/motion/springs"
import type { Insights } from "@/lib/insights"
import { cn } from "@/lib/utils"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

const STEP_TONES = [
  "var(--genga-neutral)",
  "color-mix(in oklab, var(--genga-brand) 55%, var(--genga-neutral))",
  "var(--genga-brand-2)",
  "var(--genga-brand)",
]

// Each ring is one step, its arc the share of installs that reached it, so
// the drop-off reads as the rings shortening toward the center.
export function StepRings({ i }: { i: Insights }) {
  const [hover, setHover] = useState<number | null>(null)
  const steps = [
    { label: "Installed Genga", value: i.funnel.installed },
    { label: "Added an account", value: i.funnel.account },
    { label: "Recorded a transaction", value: i.funnel.transaction },
    { label: "Recorded one this month", value: i.funnel.thisMonth },
  ]
  const top = Math.max(steps[0]?.value ?? 0, 1)
  const focus = hover ?? steps.length - 1
  const focused = steps[focus]

  return (
    <div className="grid items-center gap-8 sm:grid-cols-[minmax(0,240px)_1fr]" onPointerLeave={() => setHover(null)}>
      <div className="relative mx-auto aspect-square w-full max-w-[240px]">
        <svg viewBox="0 0 240 240" className="size-full -rotate-90" aria-hidden>
          {steps.map((s, k) => {
            const r = 108 - k * 22
            const dim = hover !== null && hover !== k
            return (
              <g key={s.label} onPointerEnter={() => setHover(k)} className="cursor-default">
                <circle cx="120" cy="120" r={r} fill="none" stroke="var(--genga-elevated)" strokeWidth="14" />
                <motion.circle
                  cx="120"
                  cy="120"
                  r={r}
                  fill="none"
                  stroke={STEP_TONES[k]}
                  strokeWidth="14"
                  strokeLinecap="round"
                  initial={{ pathLength: 0 }}
                  whileInView={{ pathLength: Math.max(s.value / top, 0.001) }}
                  animate={{ opacity: dim ? 0.3 : 1 }}
                  viewport={{ once: true }}
                  transition={{ pathLength: { ...springs.draw, delay: 0.15 + k * 0.12 }, opacity: springs.snappy }}
                />
              </g>
            )
          })}
        </svg>
        <div className="pointer-events-none absolute inset-0 grid place-items-center text-center">
          <AnimatePresence mode="popLayout" initial={false}>
            <motion.div
              key={focus}
              initial={{ opacity: 0, y: 6, filter: "blur(4px)" }}
              animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
              exit={{ opacity: 0, y: -6, filter: "blur(4px)" }}
              transition={springs.snappy}
            >
              <p className="text-3xl font-medium tracking-tight">
                {pct(focused?.value ?? 0, top)}
                <span className="text-lg text-muted-foreground">%</span>
              </p>
            </motion.div>
          </AnimatePresence>
        </div>
      </div>

      <ol className="flex flex-col">
        {steps.map((s, k) => {
          const prev = steps[k - 1]
          return (
            <li
              key={s.label}
              onPointerEnter={() => setHover(k)}
              className={cn("transition-opacity", hover !== null && hover !== k && "opacity-40")}
            >
              {prev && (
                <p className="tabular py-1.5 pl-[18px] text-xs text-muted-foreground">
                  <span className="mr-2 inline-block h-3 w-px translate-y-0.5 bg-border" />
                  {pct(s.value, prev.value)}% of them went on to
                </p>
              )}
              <div className="flex items-baseline justify-between gap-4 text-sm">
                <span className="flex items-center gap-2.5">
                  <span className="size-2.5 shrink-0 rounded-full" style={{ backgroundColor: STEP_TONES[k] }} />
                  {s.label}
                </span>
                <span className="tabular text-muted-foreground">{s.value.toLocaleString("en-US")}</span>
              </div>
            </li>
          )
        })}
      </ol>
    </div>
  )
}
