"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Segmented } from "@/components/motion/segmented"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"
import { BRANDS } from "@/lib/usage"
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

type BrandMetric = "accounts" | "main"

export function AccountsSection({ o }: { o: Overview }) {
  const [metric, setMetric] = useState<BrandMetric>("accounts")
  const source = metric === "accounts" ? o.brandAccounts : o.brandMain
  const rows = BRANDS.map((b) => ({ ...b, value: source[b.id] })).filter((r) => r.value > 0).sort((a, b) => b.value - a.value)
  const total = rows.reduce((s, r) => s + r.value, 0)
  const max = rows[0]?.value ?? 1

  return (
    <Reveal>
      <SectionHeader title="Accounts" hint={`${o.accounts.toLocaleString("en-US")} accounts · ${(o.accounts / Math.max(o.devices, 1)).toFixed(1)} per device`}>
        <Segmented
          value={metric}
          onChange={setMetric}
          options={[
            { value: "accounts", label: "All accounts" },
            { value: "main", label: "Main account" },
          ]}
        />
      </SectionHeader>
      <Spotlight className="rounded-[22px] border border-border bg-card p-3">
        <motion.ul layout className="flex flex-col">
          {rows.map((r, i) => (
            <motion.li
              key={r.id}
              layout
              transition={springs.layout}
              className="grid grid-cols-[9rem_minmax(0,1fr)_4.5rem] items-center gap-4 rounded-xl px-3 py-2.5 hover:bg-genga-elevated/60"
            >
              <span className="truncate text-sm">{r.name}</span>
              <span className="h-2 overflow-hidden rounded-full bg-genga-elevated">
                <motion.span
                  className={cn("block h-full origin-left rounded-full", i === 0 ? "bg-genga-green" : "bg-genga-offwhite/80")}
                  initial={{ scaleX: 0 }}
                  whileInView={{ scaleX: r.value / max }}
                  viewport={{ once: false }}
                  transition={{ ...springs.roll, delay: i * 0.04 }}
                />
              </span>
              <span className="tabular text-right text-sm text-muted-foreground">{pct(r.value, total)}%</span>
            </motion.li>
          ))}
        </motion.ul>
      </Spotlight>
    </Reveal>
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

export function SocialSection({ o }: { o: Overview }) {
  const shared = o.spacesFamily + o.spacesTeam
  return (
    <Reveal>
      <SectionHeader title="Spaces and groups" hint="How people share money" />
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Stat label="Shared spaces" value={shared} hint={`${o.spacesFamily} family · ${o.spacesTeam} team`} />
        <Stat
          label="Members per space"
          value={shared > 0 ? Math.round((o.spaceMembers / shared) * 10) / 10 : 0}
          hint="Family and team"
          delay={0.1}
        />
        <Stat label="Savings groups" value={o.savingsGroups} hint={`${o.savingsMembers.toLocaleString("en-US")} members`} delay={0.2} />
        <Stat label="Open debts" value={o.debtsLent + o.debtsBorrowed} hint={`${o.debtsLent} lent · ${o.debtsBorrowed} borrowed`} delay={0.3} />
      </div>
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
                      className={cn("flex-1 origin-bottom rounded-full", k < share / 5 ? "bg-genga-green" : "bg-genga-elevated")}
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
