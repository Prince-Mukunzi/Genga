"use client"

import { motion, useReducedMotion } from "motion/react"
import { useEffect, useState } from "react"

import { EmptyState, GhostFaces, GhostOrbit, GhostRing } from "@/components/admin/empty-state"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"

const FACES = ["var(--genga-brand)", "var(--genga-brand-2)", "var(--genga-neutral)", "var(--muted-foreground)", "var(--genga-faint)"]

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
            r={6}
            style={{ transformBox: "fill-box", transformOrigin: "center" }}
            initial={{ scale: 0 }}
            whileInView={{ scale: on ? 1.5 : 1 }}
            viewport={{ once: false }}
            transition={springs.bouncy}
            fill={on ? "var(--genga-brand)" : "var(--genga-neutral)"}
          />
        )
      })}
    </svg>
  )
}

// Two arcs sharing one ring, with a small gap at each join.
function DebtRing({ lent, borrowed }: { lent: number; borrowed: number }) {
  const total = lent + borrowed
  const gap = total > 0 && lent > 0 && borrowed > 0 ? 0.06 : 0
  const lentPart = total > 0 ? lent / total : 0
  const arcs = [
    { key: "lent", from: 0, size: Math.max(lentPart - gap, 0), color: "var(--genga-brand)" },
    { key: "borrowed", from: lentPart, size: Math.max(1 - lentPart - gap, 0), color: "var(--genga-red)" },
  ]

  return (
    <div className="relative mx-auto size-36">
      <svg viewBox="0 0 120 120" className="size-full -rotate-90" aria-hidden>
        <circle cx="60" cy="60" r="50" fill="none" stroke="var(--genga-elevated)" strokeWidth="10" />
        {total > 0 &&
          arcs.map((a, i) => (
            <motion.circle
              key={a.key}
              cx="60"
              cy="60"
              r="50"
              fill="none"
              stroke={a.color}
              strokeWidth="10"
              strokeLinecap="round"
              transform={`rotate(${(a.from + gap / 2) * 360} 60 60)`}
              initial={{ pathLength: 0 }}
              whileInView={{ pathLength: a.size }}
              viewport={{ once: true }}
              transition={{ ...springs.draw, delay: 0.3 + i * 0.25 }}
            />
          ))}
      </svg>
      <div className="absolute inset-0 grid place-items-center text-center">
        <div>
          <RollingNumber value={total} className="text-3xl font-medium tracking-tight" />
          <p className="mt-1 text-xs text-muted-foreground">open</p>
        </div>
      </div>
    </div>
  )
}

export function SocialSection({ o }: { o: Overview }) {
  const shared = o.spacesFamily + o.spacesTeam
  const debts = o.debtsLent + o.debtsBorrowed
  const lentShare = debts > 0 ? Math.round((o.debtsLent / debts) * 100) : 0
  const spaceSize = perGroup(o.spaceMembers, shared)

  return (
    <Reveal>
      <div className="grid gap-3 lg:grid-cols-3">
        <Card label="Shared spaces">
          {shared === 0 ? (
            <EmptyState below framed={false} title="No shared spaces yet" text="Family and team spaces show up once someone invites another person.">
              <GhostFaces count={5} />
            </EmptyState>
          ) : (
            <>
              <RollingNumber value={shared} className="mt-5 text-5xl font-medium tracking-tight" />
              <div className="mt-auto pt-6">
                <FaceStack count={spaceSize} />
                <p className="mt-4 text-sm text-muted-foreground">
                  {spaceSize} people each · {o.spacesFamily.toLocaleString("en-US")} family · {o.spacesTeam.toLocaleString("en-US")} team
                </p>
              </div>
            </>
          )}
        </Card>

        <Card label="Savings groups">
          {o.savingsGroups === 0 ? (
            <EmptyState below framed={false} title="No savings groups yet" text="Ibimina people run in Genga show up here.">
              <GhostOrbit />
            </EmptyState>
          ) : (
            <>
              <div className="my-auto pt-2">
                <Orbit groups={o.savingsGroups} members={perGroup(o.savingsMembers, o.savingsGroups)} />
              </div>
              <p className="text-sm text-muted-foreground">
                {perGroup(o.savingsMembers, o.savingsGroups)} members each · {o.savingsMembers.toLocaleString("en-US")} people
              </p>
            </>
          )}
        </Card>

        <Card label="Open debts">
          {debts === 0 ? (
            <EmptyState below framed={false} title="No open debts" text="Money people lend or borrow shows up here until it is paid back.">
              <GhostRing className="size-28" />
            </EmptyState>
          ) : (
            <>
              <div className="my-auto pt-2">
                <DebtRing lent={o.debtsLent} borrowed={o.debtsBorrowed} />
              </div>
              <div className="flex justify-between text-sm">
                <span className="flex items-center gap-2">
                  <span className="size-2 rounded-full bg-genga-brand" />
                  {o.debtsLent.toLocaleString("en-US")} lent
                </span>
                <span className="flex items-center gap-2 text-muted-foreground">
                  {o.debtsBorrowed.toLocaleString("en-US")} borrowed
                  <span className="size-2 rounded-full bg-genga-red" />
                </span>
              </div>
              <p className="mt-2 text-sm text-muted-foreground">{lentShare}% are money owed to Genga users</p>
            </>
          )}
        </Card>
      </div>
    </Reveal>
  )
}
