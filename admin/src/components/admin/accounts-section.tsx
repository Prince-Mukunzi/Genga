"use client"

import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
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
  const focused = brands.find((b) => b.id === hover)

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
        <div className="mb-3 flex h-5 items-center justify-between text-sm text-muted-foreground">
          <span>{metric === "accounts" ? "Every account people added" : "The account people use most"}</span>
          <AnimatePresence mode="popLayout" initial={false}>
            {focused && (
              <motion.span
                key={focused.id}
                initial={{ opacity: 0, y: 6 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -6 }}
                transition={springs.snappy}
                className="tabular text-foreground"
              >
                {focused.name} · {focused.value.toLocaleString("en-US")} · {fmt(share(focused.value, total))}
              </motion.span>
            )}
          </AnimatePresence>
        </div>

        <div className="flex h-11 gap-[3px] overflow-hidden rounded-xl" onPointerLeave={() => setHover(null)}>
          {groups.flatMap((g) =>
            g.members.map((b, i) => (
              <motion.span
                key={b.id}
                onPointerEnter={() => setHover(b.id)}
                className="h-full min-w-[3px] cursor-default first:rounded-l-xl last:rounded-r-xl"
                style={{ backgroundColor: b.color, flexBasis: 0 }}
                initial={{ flexGrow: 0.0001 }}
                whileInView={{ flexGrow: b.value, opacity: hover === null || hover === b.id ? 1 : 0.3 }}
                viewport={{ once: false }}
                transition={{ ...springs.roll, delay: hover === null ? 0.1 + i * 0.05 : 0 }}
              />
            )),
          )}
        </div>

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
