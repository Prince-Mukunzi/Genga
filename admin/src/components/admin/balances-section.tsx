"use client"

import { useEffect, useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber, compact } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { type Detail, fetchAllDetail } from "@/lib/detail"
import { BRANDS } from "@/lib/usage"
import { cn } from "@/lib/utils"

const KINDS = [
  { id: "mobile", label: "Mobile money", color: "var(--genga-brand)" },
  { id: "bank", label: "Banks", color: "var(--genga-brand-2)" },
  { id: "other", label: "Cash and cards", color: "var(--genga-neutral)" },
] as const

const kindOf = (brand: string) => BRANDS.find((b) => b.id === brand)?.kind ?? "other"

function median(values: number[]): number {
  const s = [...values].sort((a, b) => a - b)
  const mid = Math.floor(s.length / 2)
  return s.length === 0 ? 0 : s.length % 2 ? (s[mid] ?? 0) : ((s[mid - 1] ?? 0) + (s[mid] ?? 0)) / 2
}

function Stat({ label, value, hint }: { label: string; value: number; hint: string }) {
  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-5">
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="mt-5">
        <RollingNumber value={value} format={compact} className="text-3xl font-medium tracking-tight" />
        <span className="ml-1.5 text-sm text-muted-foreground">RWF</span>
      </p>
      <p className="mt-2 text-xs text-muted-foreground">{hint}</p>
    </Spotlight>
  )
}

export function BalancesSection() {
  const [details, setDetails] = useState<Detail[] | null>(null)
  const [hover, setHover] = useState<string | null>(null)

  useEffect(() => {
    let live = true
    fetchAllDetail().then(
      (d) => live && setDetails(d),
      () => live && setDetails([]),
    )
    return () => {
      live = false
    }
  }, [])

  if (!details || details.length === 0) return null

  const total = details.reduce((s, d) => s + d.totalBalance, 0)
  const byKind = Object.fromEntries(KINDS.map((k) => [k.id, 0])) as Record<(typeof KINDS)[number]["id"], number>
  for (const d of details) for (const a of d.accounts) if (a.currency === "RWF" && a.balance > 0) byKind[kindOf(a.brand)] += a.balance
  const positive = Object.values(byKind).reduce((s, v) => s + v, 0)

  return (
    <Reveal>
      <SectionHeader title="Money people keep" hint={`Account balances from the ${details.length.toLocaleString("en-US")} phones that share them.`} />
      <div className="grid gap-3 sm:grid-cols-3">
        <Stat label="All together" value={total} hint="Every account, minus card debt" />
        <Stat label="Typical person" value={median(details.map((d) => d.totalBalance))} hint="Half have more, half have less" />
        <Stat label="Average person" value={total / details.length} hint="Pulled up by the few with a lot" />
      </div>
      <Spotlight className="mt-3 rounded-[22px] border border-border bg-card p-6">
        <MixStrip
          label="Where it sits"
          segments={KINDS.map((k) => ({ id: k.id, label: k.label, value: byKind[k.id], color: k.color }))}
          hover={hover}
          onHover={setHover}
        />
        <div className="mt-4 flex flex-wrap gap-6 text-sm">
          {KINDS.map((k) => (
            <span
              key={k.id}
              onPointerEnter={() => setHover(k.id)}
              onPointerLeave={() => setHover(null)}
              className={cn("flex items-center gap-2 transition-opacity", hover !== null && hover !== k.id && "opacity-40")}
            >
              <span className="size-2.5 rounded-full" style={{ backgroundColor: k.color }} />
              {k.label}
              <span className="tabular text-muted-foreground">{positive > 0 ? Math.round((byKind[k.id] / positive) * 100) : 0}%</span>
            </span>
          ))}
        </div>
      </Spotlight>
    </Reveal>
  )
}
