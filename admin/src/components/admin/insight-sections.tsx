"use client"

import { useState } from "react"

import { EmptyState, GhostStat, GhostStrip, GhostTile } from "@/components/admin/empty-state"
import { MixStrip, type MixSegment } from "@/components/admin/mix-strip"

import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import type { Overview } from "@/lib/queries"
import { cn } from "@/lib/utils"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

export function SectionHeader({ title, hint, children }: { title: string; hint?: string; children?: React.ReactNode }) {
  return (
    <div className="mb-5 flex flex-wrap items-end justify-between gap-x-6 gap-y-3">
      <div className="flex max-w-2xl flex-col gap-1">
        <h2 className="text-lg font-medium">{title}</h2>
        {hint && <p className="text-sm text-pretty text-muted-foreground">{hint}</p>}
      </div>
      {children}
    </div>
  )
}

function Stat({ label, value, hint, delay = 0 }: { label: string; value: number; hint?: string; delay?: number }) {
  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <RollingNumber value={value} format={compact} className="mt-6 text-3xl font-medium tracking-tight" delay={delay} />
      {hint && <p className="mt-2 text-xs text-muted-foreground">{hint}</p>}
    </Spotlight>
  )
}

export function ActivitySection({ o }: { o: Overview }) {
  const total = o.expenses + o.incomes + o.transfers
  const [hover, setHover] = useState<string | null>(null)
  const parts: MixSegment[] = [
    { id: "expenses", label: "Expenses", value: o.expenses, color: "var(--genga-red)" },
    { id: "income", label: "Income", value: o.incomes, color: "var(--genga-brand)" },
    { id: "transfers", label: "Transfers", value: o.transfers, color: "var(--genga-brand-2)" },
  ]

  if (o.transactions === 0)
    return (
      <Reveal>
        <SectionHeader title="What people record" hint="Every transaction logged in Genga, and what kind it is." />
        <EmptyState
          title="No transactions recorded yet"
          text="Expenses, income and transfers show up here once people start logging them."
          framed={false}
        >
          <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
            {[0, 1, 2, 3].map((k) => (
              <GhostStat key={k} />
            ))}
          </div>
          <GhostTile className="mt-3 p-6">
            <GhostStrip />
          </GhostTile>
        </EmptyState>
      </Reveal>
    )

  return (
    <Reveal>
      <SectionHeader title="What people record" hint="Every transaction logged in Genga, and what kind it is." />
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Stat label="Transactions, ever" value={o.transactions} hint="Since each phone installed Genga" />
        <Stat label="In the last 30 days" value={o.transactions30d} delay={0.1} />
        <Stat label="Per active person" value={o.active30 > 0 ? o.transactions30d / o.active30 : 0} hint="Transactions each, last 30 days" delay={0.2} />
        <Stat label="Repeating bills set up" value={o.recurring} hint="Rent, salaries, subscriptions" delay={0.3} />
      </div>
      <Spotlight className="mt-3 rounded-[22px] border border-border bg-card p-6">
        <MixStrip label="Kind of transaction" segments={parts} hover={hover} onHover={setHover} />
        <div className="mt-4 flex flex-wrap gap-6 text-sm">
          {parts.map((p) => (
            <span
              key={p.id}
              onPointerEnter={() => setHover(p.id)}
              onPointerLeave={() => setHover(null)}
              className={cn("flex items-center gap-2 transition-opacity", hover !== null && hover !== p.id && "opacity-40")}
            >
              <span className="size-2.5 rounded-full" style={{ backgroundColor: p.color }} />
              {p.label}
              <span className="tabular text-muted-foreground">{pct(p.value, total)}%</span>
            </span>
          ))}
        </div>
      </Spotlight>
    </Reveal>
  )
}
