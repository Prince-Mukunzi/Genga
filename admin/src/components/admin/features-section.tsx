"use client"

import { motion } from "motion/react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { springs } from "@/components/motion/springs"
import { type Insights, SOURCES } from "@/lib/insights"
import type { Overview } from "@/lib/queries"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)
const n = (v: number) => v.toLocaleString("en-US")

type Row = { name: string; share: number; detail: string }

function rows(o: Overview, i: Insights): Row[] {
  const moved = SOURCES.reduce((s, k) => s + i.sources[k], 0)
  return [
    {
      name: "MoMo capture",
      share: pct(o.adoption.momoCapture, o.devices),
      detail: `${pct(i.sources.capture, moved)}% of last month's transactions came in this way`,
    },
    {
      name: "Budgets",
      share: pct(o.adoption.budgets, o.devices),
      detail: `${pct(i.budgetsOver, i.budgeters)}% of them have gone over a budget this month`,
    },
    {
      name: "Lend and borrow",
      share: pct(o.adoption.debts, o.devices),
      detail: `${pct(i.debtsSettled, i.debtsSettled + i.debtsOpen)}% of the debts they recorded are settled`,
    },
    {
      name: "Recurring bills",
      share: pct(o.adoption.recurring, o.devices),
      detail: `${n(i.sources.recurring)} bills marked paid in the last 30 days`,
    },
    {
      name: "Shared spaces",
      share: pct(o.adoption.sharedSpace, o.devices),
      detail: `${n(o.spaceMembers)} people in them altogether`,
    },
    {
      name: "Savings groups",
      share: pct(o.adoption.savingsGroups, o.devices),
      detail: `${n(i.savingsPayments)} contributions paid in the last 30 days`,
    },
    {
      name: "Launchpad",
      share: pct(i.launchpadUsers, i.reporting),
      detail: `${n(i.launchpadUses)} USSD shortcuts dialled in the last 30 days`,
    },
    {
      name: "Custom categories",
      share: pct(o.adoption.customCategories, o.devices),
      detail: `${n(o.customCategories)} categories made`,
    },
  ].sort((a, b) => b.share - a.share)
}

export function FeaturesSection({ o, i }: { o: Overview; i: Insights }) {
  return (
    <Reveal>
      <SectionHeader title="Who uses what" hint="Percent of everyone with Genga who uses each one, most used first." />
      <ol className="divide-y divide-border rounded-[22px] border border-border bg-card">
        {rows(o, i).map((r, k) => (
          <li key={r.name} className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-6 gap-y-3 px-6 py-5 sm:grid-cols-[minmax(0,1fr)_minmax(0,1.2fr)_auto]">
            <div className="min-w-0">
              <p className="text-[15px]">{r.name}</p>
              <p className="mt-0.5 text-sm text-muted-foreground">{r.detail}</p>
            </div>
            <div className="col-span-2 row-start-2 h-1.5 overflow-hidden rounded-full bg-genga-elevated sm:col-span-1 sm:row-start-auto">
              <motion.span
                className="block h-full origin-left rounded-full bg-genga-brand"
                style={{ width: `${r.share}%` }}
                initial={{ scaleX: 0 }}
                whileInView={{ scaleX: 1 }}
                viewport={{ once: true }}
                transition={{ ...springs.roll, delay: 0.1 + k * 0.05 }}
              />
            </div>
            <p className="w-16 text-right">
              <RollingNumber value={r.share} delay={k * 0.05} className="text-2xl font-medium tracking-tight" />
              <span className="text-sm text-muted-foreground">%</span>
            </p>
          </li>
        ))}
      </ol>
    </Reveal>
  )
}
