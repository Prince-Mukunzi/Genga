"use client"

import { motion } from "motion/react"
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

function Funnel({ i }: { i: Insights }) {
  const steps = [
    { label: "Installed", value: i.funnel.installed },
    { label: "Added an account", value: i.funnel.account },
    { label: "Recorded a transaction", value: i.funnel.transaction },
    { label: "Recorded this month", value: i.funnel.thisMonth },
  ]
  const top = Math.max(steps[0]?.value ?? 0, 1)

  return (
    <ol className="flex flex-col gap-2">
      {steps.map((s, k) => {
        const prev = steps[k - 1]
        return (
          <li key={s.label}>
            {prev && (
              <p className="mb-2 flex justify-center text-xs text-muted-foreground">
                <span className="tabular rounded-full bg-genga-elevated px-2 py-0.5">{pct(s.value, prev.value)}% continue</span>
              </p>
            )}
            <div className="mb-1.5 flex items-baseline justify-between text-sm">
              <span>{s.label}</span>
              <span className="tabular text-muted-foreground">
                {s.value.toLocaleString("en-US")} · {pct(s.value, top)}%
              </span>
            </div>
            <div className="flex h-9 justify-center rounded-xl bg-genga-elevated/50">
              <motion.span
                className="h-full rounded-xl"
                style={{
                  width: `${(s.value / top) * 100}%`,
                  backgroundColor: `color-mix(in oklab, var(--genga-brand) ${100 - k * 18}%, var(--genga-elevated))`,
                }}
                initial={{ scaleX: 0 }}
                whileInView={{ scaleX: 1 }}
                viewport={{ once: true }}
                transition={{ ...springs.roll, delay: 0.15 + k * 0.12 }}
              />
            </div>
          </li>
        )
      })}
    </ol>
  )
}

export function FirstStepsSection({ i }: { i: Insights }) {
  const [hover, setHover] = useState<string | null>(null)
  const answered = FIRST_TX.reduce((s, k) => s + i.firstTx[k], 0)

  return (
    <Reveal>
      <SectionHeader title="First steps" hint="Where new people stall" />
      <div className="grid gap-3 lg:grid-cols-[1.3fr_1fr]">
        <Spotlight className="rounded-[22px] border border-border bg-card p-6">
          <Funnel i={i} />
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
