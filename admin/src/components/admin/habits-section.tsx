"use client"

import { motion } from "motion/react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Insights } from "@/lib/insights"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

function Ring({ share, color, delay }: { share: number; color: string; delay: number }) {
  return (
    <svg viewBox="0 0 56 56" className="size-14 -rotate-90" aria-hidden>
      <circle cx="28" cy="28" r="22" fill="none" stroke="var(--genga-elevated)" strokeWidth="5" />
      <motion.circle
        cx="28"
        cy="28"
        r="22"
        fill="none"
        stroke={color}
        strokeWidth="5"
        strokeLinecap="round"
        initial={{ pathLength: 0 }}
        whileInView={{ pathLength: share / 100 }}
        viewport={{ once: true }}
        transition={{ ...springs.draw, delay }}
      />
    </svg>
  )
}

function Tile({ label, hint, children }: { label: string; hint: string; children: React.ReactNode }) {
  return (
    <Spotlight className="flex min-h-[176px] flex-col rounded-[22px] border border-border bg-card p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <div className="mt-auto flex items-end justify-between gap-3 pt-6">{children}</div>
      <p className="mt-3 text-xs text-muted-foreground">{hint}</p>
    </Spotlight>
  )
}

function Percent({ value, delay }: { value: number; delay: number }) {
  return (
    <span>
      <RollingNumber value={value} delay={delay} className="text-4xl font-medium tracking-tight" />
      <span className="text-xl text-muted-foreground">%</span>
    </span>
  )
}

export function HabitsSection({ i }: { i: Insights }) {
  const over = pct(i.budgetsOver, i.budgeters)
  const repaid = pct(i.debtsSettled, i.debtsSettled + i.debtsOpen)

  return (
    <Reveal>
      <SectionHeader title="Habits" hint="Whether features keep getting used" />
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Tile label="Went over a budget" hint={`This month · ${i.budgeters.toLocaleString("en-US")} people budget`}>
          <Percent value={over} delay={0.1} />
          <Ring share={over} color="var(--genga-red)" delay={0.3} />
        </Tile>
        <Tile label="Debts repaid" hint={`${i.debtsSettled.toLocaleString("en-US")} settled · ${i.debtsOpen.toLocaleString("en-US")} still open`}>
          <Percent value={repaid} delay={0.2} />
          <Ring share={repaid} color="var(--genga-brand)" delay={0.4} />
        </Tile>
        <Tile label="Savings contributions" hint="Paid into groups, last 30 days">
          <RollingNumber value={i.savingsPayments} format={compact} delay={0.3} className="text-4xl font-medium tracking-tight" />
        </Tile>
        <Tile label="Launchpad dials" hint={`Last 30 days · by ${i.launchpadUsers.toLocaleString("en-US")} devices`}>
          <RollingNumber value={i.launchpadUses} format={compact} delay={0.4} className="text-4xl font-medium tracking-tight" />
        </Tile>
      </div>
    </Reveal>
  )
}
