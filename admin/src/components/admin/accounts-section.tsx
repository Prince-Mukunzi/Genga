"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { EmptyState, GhostBar, GhostStrip } from "@/components/admin/empty-state"
import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Segmented } from "@/components/motion/segmented"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"
import { BRANDS, type BrandId, type BrandKind } from "@/lib/usage"
import { cn } from "@/lib/utils"

type Metric = "accounts" | "main"

const GROUPS: { kind: BrandKind; label: string }[] = [
  { kind: "mobile", label: "Mobile money" },
  { kind: "bank", label: "Banks" },
  { kind: "other", label: "Cash and cards" },
]

const share = (part: number, whole: number) => (whole > 0 ? (part / whole) * 100 : 0)
const fmt = (v: number) => `${Math.round(v)}%`

export function AccountsSection({ o }: { o: Overview }) {
  const [metric, setMetric] = useState<Metric>("accounts")
  const [hover, setHover] = useState<BrandId | null>(null)

  const source = metric === "accounts" ? o.brandAccounts : o.brandMain
  const total = BRANDS.reduce((s, b) => s + source[b.id], 0)
  const brands = BRANDS.map((b) => ({ ...b, value: source[b.id] }))
  const groups = GROUPS.map((g) => {
    const members = brands.filter((b) => b.kind === g.kind && b.value > 0).sort((a, b) => b.value - a.value)
    return { ...g, members, value: members.reduce((s, b) => s + b.value, 0) }
  })

  if (o.accounts === 0)
    return (
      <Reveal>
        <SectionHeader title="Accounts" hint="Where people keep their money: mobile money, banks, cash and cards." />
        <EmptyState title="No accounts added yet" text="Each MoMo wallet, bank and card people add shows up here.">
          <GhostStrip parts={[4, 3, 2, 1, 1]} legend={false} />
          <div className="mt-8 grid gap-8 md:grid-cols-3">
            {[0, 1, 2].map((k) => (
              <div key={k}>
                <GhostBar className="w-24" />
                <span className="mt-3 block h-9 w-20 rounded-lg bg-foreground/[0.08]" />
                <div className="mt-5 flex flex-col gap-3">
                  <GhostBar className="w-full" />
                  <GhostBar className="w-4/5" />
                </div>
              </div>
            ))}
          </div>
        </EmptyState>
      </Reveal>
    )

  return (
    <Reveal>
      <SectionHeader
        title="Accounts"
        hint={`${o.accounts.toLocaleString("en-US")} accounts · ${(o.accounts / Math.max(o.devices, 1)).toFixed(1)} per device`}
      >
        <Segmented
          value={metric}
          onChange={setMetric}
          options={[
            { value: "accounts", label: "All accounts" },
            { value: "main", label: "Main account" },
          ]}
        />
      </SectionHeader>

      <Spotlight className="rounded-[22px] border border-border bg-card p-6">
        <MixStrip
          label={metric === "accounts" ? "Every account people added" : "The account people use most"}
          segments={groups.flatMap((g) => g.members.map((b) => ({ id: b.id, label: b.name, value: b.value, color: b.color })))}
          hover={hover}
          onHover={(id) => setHover(id as BrandId | null)}
        />

        <div className="mt-8 grid gap-8 md:grid-cols-3">
          {groups.map((g, gi) => (
            <div key={g.kind}>
              <p className="text-sm text-muted-foreground">{g.label}</p>
              <RollingNumber
                value={share(g.value, total)}
                format={fmt}
                delay={0.2 + gi * 0.1}
                className="mt-2 text-4xl font-medium tracking-tight"
              />
              <ul className="mt-4 flex flex-col">
                {g.members.map((b) => (
                  <motion.li
                    key={b.id}
                    layout
                    transition={springs.layout}
                    onPointerEnter={() => setHover(b.id)}
                    onPointerLeave={() => setHover(null)}
                    className={cn(
                      "flex items-center justify-between rounded-lg py-1.5 text-sm transition-opacity",
                      hover !== null && hover !== b.id && "opacity-40",
                    )}
                  >
                    <span className="flex items-center gap-2.5">
                      <span className="size-2.5 rounded-full" style={{ backgroundColor: b.color }} />
                      {b.name}
                    </span>
                    <span className="tabular text-muted-foreground">{fmt(share(b.value, total))}</span>
                  </motion.li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      </Spotlight>
    </Reveal>
  )
}
