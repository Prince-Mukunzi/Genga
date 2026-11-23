"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { EmptyState, GhostRows } from "@/components/admin/empty-state"
import { type InspectorView, useInspector } from "@/components/admin/inspector-context"
import { SectionHeader } from "@/components/admin/insight-sections"
import { Faces } from "@/components/admin/detail-parts"
import { Reveal } from "@/components/motion/reveal"
import { springs } from "@/components/motion/springs"
import { Skeleton } from "@/components/ui/skeleton"
import { useAllDetail } from "@/hooks/use-all-detail"
import { rwf } from "@/lib/detail"

const SHOWN = 8

type Item = { view: InspectorView; key: string; title: string; sub: string; faces: string[]; value: string; hint: string }

function List({ items, empty, emptyText }: { items: Item[] | null; empty: string; emptyText: string }) {
  const [all, setAll] = useState(false)
  const { open } = useInspector()
  if (items === null) return <Skeleton className="h-64 rounded-[22px] bg-card" />
  if (items.length === 0)
    return (
      <EmptyState title={empty} text={emptyText} className="py-2">
        <GhostRows rows={4} />
      </EmptyState>
    )
  const shown = all ? items : items.slice(0, SHOWN)

  return (
    <div>
      <ul className="divide-y divide-border rounded-[22px] border border-border bg-card">
        {shown.map((it, k) => (
          <motion.li
            key={it.key}
            tabIndex={0}
            onClick={() => open(it.view)}
            onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && (e.preventDefault(), open(it.view))}
            initial={{ opacity: 0, y: 6 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ ...springs.snappy, delay: Math.min(k, 10) * 0.03 }}
            className="grid cursor-pointer grid-cols-[minmax(0,1fr)_auto] items-center gap-4 px-5 py-3.5 text-sm outline-none transition-colors first:rounded-t-[22px] last:rounded-b-[22px] hover:bg-genga-elevated/40 focus-visible:bg-genga-elevated/40 sm:grid-cols-[minmax(0,1fr)_auto_13rem]"
          >
            <div className="min-w-0">
              <p className="truncate">{it.title}</p>
              <p className="truncate text-xs text-muted-foreground">{it.sub}</p>
            </div>
            <span className="hidden sm:block">
              <Faces names={it.faces} />
            </span>
            <div className="text-right">
              <p className="tabular">{it.value}</p>
              <p className="text-xs text-muted-foreground">{it.hint}</p>
            </div>
          </motion.li>
        ))}
      </ul>
      {items.length > SHOWN && (
        <button onClick={() => setAll((a) => !a)} className="mt-3 text-sm text-muted-foreground transition-colors hover:text-foreground">
          {all ? "Show fewer" : `Show all ${items.length}`}
        </button>
      )}
    </div>
  )
}

export function NamedSpaces() {
  const { details, error } = useAllDetail()

  const spaces: Item[] | null =
    details &&
    details
      .flatMap((d) => d.spaces.filter((s) => s.type !== "personal").map((s, k) => ({ d, s, k })))
      .sort((a, b) => b.s.transactions30d - a.s.transactions30d)
      .map(({ d, s, k }) => ({
        view: { kind: "space" as const, ownerId: d.id, name: s.name },
        key: `${d.id}-${k}`,
        title: s.name,
        sub: `${s.type === "family" ? "Family" : "Team"} · made by ${d.userName} · ${s.members.length} people`,
        faces: s.members.map((m) => m.name),
        value: `${s.transactions30d} transactions in 30 days`,
        hint: `${rwf(s.spent30d)} spent`,
      }))

  const groups: Item[] | null =
    details &&
    details
      .flatMap((d) => d.savingsGroups.map((g, k) => ({ d, g, k })))
      .sort((a, b) => b.g.contribution * b.g.members.length - a.g.contribution * a.g.members.length)
      .map(({ d, g, k }) => ({
        view: { kind: "group" as const, ownerId: d.id, name: g.name },
        key: `${d.id}-${k}`,
        title: g.name,
        sub: `Kept by ${d.userName} · ${g.members.length} members · ${g.payments} payments so far`,
        faces: g.members.map((m) => m.name),
        value: rwf(g.contribution),
        hint: g.frequency === "weekly" ? "each, every week" : "each, every month",
      }))

  return (
    <div className="flex flex-col gap-16">
      {error && <p className="rounded-2xl border border-genga-red/30 bg-genga-red/10 px-4 py-3 text-sm text-genga-red">{error}</p>}
      <Reveal>
        <SectionHeader title="Every shared space" hint="Busiest first. Click one to see who is in it and to reach the person who made it." />
        <List items={spaces} empty="No shared spaces to show" emptyText="Family and team spaces appear here, with their names, once phones share details." />
      </Reveal>
      <Reveal>
        <SectionHeader title="Every savings group" hint="Largest pot first: the contribution times the number of members." />
        <List items={groups} empty="No savings groups to show" emptyText="Each group, its members and its pot appear here once phones share details." />
      </Reveal>
    </div>
  )
}
