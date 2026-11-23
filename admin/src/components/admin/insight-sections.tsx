"use client"

import { motion } from "motion/react"

import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"
import { cn } from "@/lib/utils"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

export function SectionHeader({ title, hint, children }: { title: string; hint?: string; children?: React.ReactNode }) {
  return (
    <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
      <div className="flex items-baseline gap-3">
        <h2 className="text-lg font-medium">{title}</h2>
        {hint && <span className="text-sm text-muted-foreground">{hint}</span>}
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
  const parts = [
    { key: "Expenses", value: o.expenses, className: "bg-genga-red" },
    { key: "Income", value: o.incomes, className: "bg-genga-green" },
    { key: "Transfers", value: o.transfers, className: "bg-genga-blue" },
  ]

  return (
    <Reveal>
      <SectionHeader title="Activity" hint="What people record" />
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Stat label="Transactions" value={o.transactions} hint="All time" />
        <Stat label="Last 30 days" value={o.transactions30d} delay={0.1} />
        <Stat label="Per active device" value={o.active30 > 0 ? o.transactions30d / o.active30 : 0} hint="Last 30 days" delay={0.2} />
        <Stat label="Recurring" value={o.recurring} hint="Bills and salaries" delay={0.3} />
      </div>
      <Spotlight className="mt-3 rounded-[22px] border border-border bg-card p-5">
        <p className="mb-4 text-sm text-muted-foreground">Transaction mix</p>
        <div className="flex h-3 gap-[3px] overflow-hidden rounded-full">
          {parts.map((p, i) => (
            <motion.span
              key={p.key}
              className={cn("h-full rounded-full", p.className)}
              initial={{ flexGrow: 0.0001 }}
              whileInView={{ flexGrow: Math.max(p.value, 0.0001) }}
              viewport={{ once: true }}
              transition={{ ...springs.roll, delay: 0.2 + i * 0.12 }}
              style={{ flexBasis: 0 }}
            />
          ))}
        </div>
        <div className="mt-4 flex flex-wrap gap-6 text-sm">
          {parts.map((p) => (
            <span key={p.key} className="flex items-center gap-2">
              <span className={cn("size-2 rounded-full", p.className)} />
              {p.key}
              <span className="tabular text-muted-foreground">{pct(p.value, total)}%</span>
            </span>
          ))}
        </div>
      </Spotlight>
    </Reveal>
  )
}

export function FeaturesSection({ o }: { o: Overview }) {
  const rows = [
    { label: "MoMo capture", value: o.adoption.momoCapture },
    { label: "Shared space", value: o.adoption.sharedSpace },
    { label: "Budgets", value: o.adoption.budgets },
    { label: "Recurring bills", value: o.adoption.recurring },
    { label: "Custom categories", value: o.adoption.customCategories },
    { label: "Lend and borrow", value: o.adoption.debts },
    { label: "Savings groups", value: o.adoption.savingsGroups },
  ].sort((a, b) => b.value - a.value)

  return (
    <Reveal>
      <SectionHeader title="Features" hint="Share of devices using each" />
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {rows.map((r, i) => {
          const share = pct(r.value, o.devices)
          return (
            <Spotlight key={r.label} className="rounded-[22px] border border-border bg-card p-5">
              <div className="flex items-baseline justify-between">
                <p className="text-sm">{r.label}</p>
                <span className="tabular text-sm text-muted-foreground">{r.value.toLocaleString("en-US")}</span>
              </div>
              <div className="mt-5 flex items-end justify-between gap-4">
                <span className="text-3xl font-medium tracking-tight">
                  <RollingNumber value={share} delay={i * 0.05} />
                  <span className="text-xl text-muted-foreground">%</span>
                </span>
                <div className="flex h-8 flex-1 items-end gap-[3px]" aria-hidden>
                  {Array.from({ length: 20 }, (_, k) => (
                    <motion.span
                      key={k}
                      className={cn("flex-1 origin-bottom rounded-full", k < share / 5 ? "bg-genga-brand" : "bg-genga-elevated")}
                      initial={{ scaleY: 0.2 }}
                      whileInView={{ scaleY: k < share / 5 ? 1 : 0.35 }}
                      viewport={{ once: true }}
                      transition={{ ...springs.bouncy, delay: 0.1 + k * 0.025 }}
                      style={{ height: "100%" }}
                    />
                  ))}
                </div>
              </div>
            </Spotlight>
          )
        })}
      </div>
    </Reveal>
  )
}
