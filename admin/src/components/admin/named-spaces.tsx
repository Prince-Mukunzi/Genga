"use client"

import { motion } from "motion/react"
import { useEffect, useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { Reveal } from "@/components/motion/reveal"
import { springs } from "@/components/motion/springs"
import { Skeleton } from "@/components/ui/skeleton"
import { type Detail, fetchAllDetail, rwf } from "@/lib/detail"

const SHOWN = 8

function useAllDetail() {
  const [state, setState] = useState<{ details: Detail[] | null; error: string | null }>({ details: null, error: null })
  useEffect(() => {
    let live = true
    fetchAllDetail().then(
      (details) => live && setState({ details, error: null }),
      (e: unknown) => live && setState({ details: [], error: e instanceof Error ? e.message : "Couldn't load names." }),
    )
    return () => {
      live = false
    }
  }, [])
  return state
}

function Faces({ names }: { names: string[] }) {
  return (
    <span className="flex -space-x-2">
      {names.slice(0, 4).map((n, k) => (
        <span
          key={k}
          title={n}
          className="grid size-7 place-items-center rounded-full border-2 border-card bg-genga-elevated text-[11px] font-medium text-foreground"
        >
          {n.slice(0, 1).toUpperCase()}
        </span>
      ))}
      {names.length > 4 && (
        <span className="grid size-7 place-items-center rounded-full border-2 border-card bg-genga-faint text-[11px]">+{names.length - 4}</span>
      )}
    </span>
  )
}

type Item = { key: string; title: string; sub: string; faces: string[]; value: string; hint: string }

function List({ items, empty }: { items: Item[] | null; empty: string }) {
  const [all, setAll] = useState(false)
  if (items === null) return <Skeleton className="h-64 rounded-[22px] bg-card" />
  if (items.length === 0) return <p className="rounded-[22px] border border-border bg-card p-6 text-sm text-muted-foreground">{empty}</p>
  const shown = all ? items : items.slice(0, SHOWN)

  return (
    <div>
      <ul className="divide-y divide-border rounded-[22px] border border-border bg-card">
        {shown.map((it, k) => (
          <motion.li
            key={it.key}
            initial={{ opacity: 0, y: 6 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ ...springs.snappy, delay: Math.min(k, 10) * 0.03 }}
            className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-4 px-5 py-3.5 text-sm sm:grid-cols-[minmax(0,1fr)_auto_13rem]"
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
        <SectionHeader title="Every shared space" hint="Busiest first, from phones that share names. The same space can show once per member's phone." />
        <List items={spaces} empty="No phone has shared a named space yet." />
      </Reveal>
      <Reveal>
        <SectionHeader title="Every savings group" hint="Largest pot first: the contribution times the number of members." />
        <List items={groups} empty="No phone has shared a savings group yet." />
      </Reveal>
    </div>
  )
}
