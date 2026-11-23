"use client"

import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import { FIRST_TX, type Insights } from "@/lib/insights"
import { cn } from "@/lib/utils"

const FIRST_TX_LABELS: Record<(typeof FIRST_TX)[number], string> = {
  same_day: "Same day",
  first_week: "First week",
  later: "Later",
  never: "Not yet",
}
const FIRST_TX_TONES = ["var(--genga-brand)", "var(--genga-brand-2)", "var(--genga-neutral)", "var(--genga-red)"]

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

const STEP_TONES = [
  "var(--genga-neutral)",
  "color-mix(in oklab, var(--genga-brand) 55%, var(--genga-neutral))",
  "var(--genga-brand-2)",
  "var(--genga-brand)",
]

// Each ring is one step, its arc the share of installs that reached it, so
// the drop-off reads as the rings shortening toward the center.
function Rings({ i }: { i: Insights }) {
  const [hover, setHover] = useState<number | null>(null)
  const steps = [
    { label: "Installed", value: i.funnel.installed },
    { label: "Added an account", value: i.funnel.account },
    { label: "Recorded a transaction", value: i.funnel.transaction },
    { label: "Recorded this month", value: i.funnel.thisMonth },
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
                  {pct(s.value, prev.value)}% continue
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

export function FirstStepsSection({ i }: { i: Insights }) {
  const [hover, setHover] = useState<string | null>(null)
  const answered = FIRST_TX.reduce((s, k) => s + i.firstTx[k], 0)

  return (
    <Reveal>
      <SectionHeader title="First steps" hint="Each ring is a step, its arc the share of installs that got there." />
      <div className="grid gap-3 lg:grid-cols-[1.3fr_1fr]">
        <Spotlight className="rounded-[22px] border border-border bg-card p-6">
          <Rings i={i} />
        </Spotlight>
        <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
          <p className="text-sm text-muted-foreground">Recorded something on day one</p>
          <p className="mt-2 text-5xl font-medium tracking-tight">
            {pct(i.firstTx.same_day, answered)}
            <span className="text-2xl text-muted-foreground">%</span>
          </p>
          <div className="mt-auto pt-8">
            <MixStrip
              label="Time to first transaction"
              segments={FIRST_TX.map((k, n) => ({ id: k, label: FIRST_TX_LABELS[k], value: i.firstTx[k], color: FIRST_TX_TONES[n] ?? "" }))}
              hover={hover}
              onHover={setHover}
            />
            <ul className="mt-4 grid grid-cols-2 gap-x-6 gap-y-2 text-sm">
              {FIRST_TX.map((k, n) => (
                <li
                  key={k}
                  onPointerEnter={() => setHover(k)}
                  onPointerLeave={() => setHover(null)}
                  className={cn("flex items-center justify-between transition-opacity", hover !== null && hover !== k && "opacity-40")}
                >
                  <span className="flex items-center gap-2">
                    <span className="size-2.5 rounded-full" style={{ backgroundColor: FIRST_TX_TONES[n] }} />
                    {FIRST_TX_LABELS[k]}
                  </span>
                  <span className="tabular text-muted-foreground">{pct(i.firstTx[k], answered)}%</span>
                </li>
              ))}
            </ul>
          </div>
        </Spotlight>
      </div>
    </Reveal>
  )
}
