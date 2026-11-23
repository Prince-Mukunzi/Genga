"use client"

import { motion, useReducedMotion } from "motion/react"
import { useEffect, useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"

const FACES = ["var(--genga-brand)", "#5ac8fa", "#edeae4", "#ff9f0a", "#8e8e96", "#6a70b8"]

const perGroup = (people: number, groups: number) => (groups > 0 ? Math.round((people / groups) * 10) / 10 : 0)

function Card({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <Spotlight className="flex min-h-[240px] flex-col rounded-[22px] border border-border bg-card p-6">
      <p className="text-sm text-muted-foreground">{label}</p>
      {children}
    </Spotlight>
  )
}

function FaceStack({ count }: { count: number }) {
  const shown = Math.min(Math.round(count), 5)
  const extra = Math.max(0, Math.round(count) - shown)
  return (
    <div className="flex" aria-hidden>
      {Array.from({ length: shown }, (_, i) => (
        <motion.span
          key={i}
          className="size-10 rounded-full border-[3px] border-card"
          style={{ backgroundColor: FACES[i % FACES.length], marginLeft: i === 0 ? 0 : -12, zIndex: shown - i }}
          initial={{ x: -24 * i, opacity: 0, scale: 0.6 }}
          whileInView={{ x: 0, opacity: 1, scale: 1 }}
          viewport={{ once: true }}
          transition={{ ...springs.bouncy, delay: 0.2 + i * 0.07 }}
        />
      ))}
      {extra > 0 && (
        <span className="-ml-3 grid size-10 place-items-center rounded-full border-[3px] border-card bg-genga-elevated text-xs">
          +{extra}
        </span>
      )}
    </div>
  )
}

// A savings group pays one member each round, so a single seat lights up and
// the turn walks around the circle.
function Orbit({ groups, members }: { groups: number; members: number }) {
  const seats = Math.min(Math.max(Math.round(members), 3), 12)
  const reduced = useReducedMotion()
  const [turn, setTurn] = useState(0)

  useEffect(() => {
    if (reduced) return
    const t = setInterval(() => setTurn((v) => (v + 1) % seats), 1100)
    return () => clearInterval(t)
  }, [seats, reduced])

  return (
    <svg viewBox="0 0 160 160" className="mx-auto h-36 w-36" aria-hidden>
      <circle cx="80" cy="80" r="56" fill="none" stroke="var(--genga-elevated)" strokeDasharray="2 5" />
      <circle cx="80" cy="80" r="30" fill="var(--genga-elevated)" />
      <text x="80" y="78" textAnchor="middle" className="fill-foreground text-[15px] font-medium">
        {groups.toLocaleString("en-US")}
      </text>
      <text x="80" y="94" textAnchor="middle" className="fill-muted-foreground text-[9px]">
        groups
      </text>
      {Array.from({ length: seats }, (_, i) => {
        const a = (i / seats) * Math.PI * 2 - Math.PI / 2
        const on = i === turn
        return (
          <motion.circle
            key={i}
            cx={80 + Math.cos(a) * 56}
            cy={80 + Math.sin(a) * 56}
            initial={{ r: 0 }}
            whileInView={{ r: on ? 9 : 6 }}
            viewport={{ once: false }}
            transition={springs.bouncy}
            fill={on ? "var(--genga-brand)" : "var(--genga-offwhite)"}
          />
        )
      })}
    </svg>
  )
}

export function SocialSection({ o }: { o: Overview }) {
  const shared = o.spacesFamily + o.spacesTeam
  const debts = o.debtsLent + o.debtsBorrowed
  const lentShare = debts > 0 ? Math.round((o.debtsLent / debts) * 100) : 0
  const spaceSize = perGroup(o.spaceMembers, shared)

  return (
    <Reveal>
      <SectionHeader title="Spaces and groups" hint="How people share money" />
      <div className="grid gap-3 lg:grid-cols-3">
        <Card label="Shared spaces">
          <RollingNumber value={shared} className="mt-5 text-5xl font-medium tracking-tight" />
          <div className="mt-auto pt-6">
            <FaceStack count={spaceSize} />
            <p className="mt-4 text-sm text-muted-foreground">
              {spaceSize} people each · {o.spacesFamily.toLocaleString("en-US")} family · {o.spacesTeam.toLocaleString("en-US")} team
            </p>
          </div>
        </Card>

        <Card label="Savings groups">
          <div className="my-auto pt-2">
            <Orbit groups={o.savingsGroups} members={perGroup(o.savingsMembers, o.savingsGroups)} />
          </div>
          <p className="text-sm text-muted-foreground">
            {perGroup(o.savingsMembers, o.savingsGroups)} members each · {o.savingsMembers.toLocaleString("en-US")} people
          </p>
        </Card>

        <Card label="Open debts">
          <RollingNumber value={debts} className="mt-5 text-5xl font-medium tracking-tight" />
          <div className="mt-auto pt-6">
            <div className="flex h-3 gap-[3px] overflow-hidden rounded-full">
              <motion.span
                className="h-full rounded-full bg-genga-green"
                style={{ flexBasis: 0 }}
                initial={{ flexGrow: 1 }}
                whileInView={{ flexGrow: Math.max(o.debtsLent, 0.0001) }}
                viewport={{ once: true }}
                transition={{ ...springs.roll, delay: 0.3 }}
              />
              <motion.span
                className="h-full rounded-full bg-genga-red"
                style={{ flexBasis: 0 }}
                initial={{ flexGrow: 1 }}
                whileInView={{ flexGrow: Math.max(o.debtsBorrowed, 0.0001) }}
                viewport={{ once: true }}
                transition={{ ...springs.roll, delay: 0.3 }}
              />
            </div>
            <div className="mt-3 flex justify-between text-sm">
              <span className="flex items-center gap-2">
                <span className="size-2 rounded-full bg-genga-green" />
                {o.debtsLent.toLocaleString("en-US")} lent
              </span>
              <span className="flex items-center gap-2 text-muted-foreground">
                {o.debtsBorrowed.toLocaleString("en-US")} borrowed
                <span className="size-2 rounded-full bg-genga-red" />
              </span>
            </div>
            <p className="mt-3 text-sm text-muted-foreground">{lentShare}% are money owed to Genga users</p>
          </div>
        </Card>
      </div>
    </Reveal>
  )
}
