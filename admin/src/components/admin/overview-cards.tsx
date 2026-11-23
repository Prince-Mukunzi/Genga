"use client"

import { motion } from "motion/react"
import { useState } from "react"

import { Constellation } from "@/components/admin/constellation"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"
import { cn } from "@/lib/utils"

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)

function Tile({ className, children }: { className?: string; children: React.ReactNode }) {
  return <Spotlight className={cn("rounded-[22px] border border-border bg-card p-5", className)}>{children}</Spotlight>
}

function Label({ children }: { children: React.ReactNode }) {
  return <p className="text-sm text-muted-foreground">{children}</p>
}

export function HeroActive({ o }: { o: Overview }) {
  return (
    <Tile className="relative flex min-h-[300px] flex-col overflow-hidden lg:row-span-2">
      <div className="relative z-10 flex items-start justify-between">
        <Label>Active this month</Label>
        <span className="flex items-center gap-2 rounded-full border border-border bg-background/60 px-3 py-1 text-xs">
          <span className="relative flex size-2">
            <span className="absolute inline-flex size-full animate-ping rounded-full bg-genga-green opacity-60" />
            <span className="relative inline-flex size-2 rounded-full bg-genga-green" />
          </span>
          <RollingNumber value={o.activeToday} /> today
        </span>
      </div>

      <Constellation
        today={o.activeToday}
        week={o.active7}
        month={o.active30}
        className="absolute inset-0 size-full cursor-crosshair"
      />

      <div className="pointer-events-none relative z-10 mt-auto">
        <RollingNumber value={o.active30} className="text-7xl font-medium tracking-[-0.04em]" />
        <p className="mt-3 text-sm text-muted-foreground">
          {pct(o.active30, o.devices)}% of all devices · <RollingNumber value={o.active7} /> this week
        </p>
        <div className="mt-3 flex gap-4 text-xs text-muted-foreground">
          <span className="flex items-center gap-1.5"><span className="size-1.5 rounded-full bg-genga-green" />Today</span>
          <span className="flex items-center gap-1.5"><span className="size-1.5 rounded-full bg-genga-offwhite" />This week</span>
          <span className="flex items-center gap-1.5"><span className="size-1.5 rounded-full bg-muted-foreground" />This month</span>
        </div>
      </div>
    </Tile>
  )
}

type Bubble = { key: string; label: string; value: number; x: number; y: number; className: string }

export function SpaceBubbles({ o }: { o: Overview }) {
  const [hover, setHover] = useState<string | null>(null)
  const total = o.spacesPersonal + o.spacesFamily + o.spacesTeam
  const max = Math.max(o.spacesPersonal, o.spacesFamily, o.spacesTeam, 1)
  const size = (v: number) => 30 + Math.sqrt(v / max) * 26

  const bubbles: Bubble[] = [
    { key: "personal", label: "Personal", value: o.spacesPersonal, x: 34, y: 46, className: "bg-genga-offwhite text-primary-foreground" },
    { key: "family", label: "Family", value: o.spacesFamily, x: 74, y: 26, className: "bg-genga-green text-background" },
    { key: "team", label: "Team", value: o.spacesTeam, x: 70, y: 74, className: "bg-genga-blue text-background" },
  ]

  return (
    <Tile className="flex flex-col lg:row-span-2">
      <Label>Spaces by type</Label>
      <div className="relative mx-auto my-2 aspect-square w-full max-w-64" onPointerLeave={() => setHover(null)}>
        {bubbles.map((b, i) => {
          const d = size(b.value)
          const dim = hover !== null && hover !== b.key
          return (
            <motion.div
              key={b.key}
              className="absolute"
              style={{ left: `${b.x - d / 2}%`, top: `${b.y - d / 2}%`, width: `${d}%`, height: `${d}%` }}
              initial={{ scale: 0 }}
              animate={{ scale: hover === b.key ? 1.12 : dim ? 0.9 : 1, opacity: dim ? 0.55 : 1 }}
              transition={{ ...springs.bouncy, delay: hover === null ? 0.3 + i * 0.12 : 0 }}
              onPointerEnter={() => setHover(b.key)}
            >
              <motion.div
                className={cn(
                  "flex size-full cursor-default flex-col items-center justify-center rounded-full",
                  b.className,
                )}
                animate={{ y: [0, -5, 0, 4, 0] }}
                transition={{ duration: 6 + i * 1.3, repeat: Infinity, ease: "easeInOut" }}
              >
                <RollingNumber value={b.value} className="text-lg font-medium" delay={0.4} />
                <span className="mt-0.5 text-[11px] opacity-70">{b.label}</span>
              </motion.div>
            </motion.div>
          )
        })}
      </div>
      <p className="text-xs text-muted-foreground">
        Personal {pct(o.spacesPersonal, total)}% · Family {pct(o.spacesFamily, total)}% · Team {pct(o.spacesTeam, total)}%
      </p>
    </Tile>
  )
}

export function NewUsersTile({ o }: { o: Overview }) {
  const max = Math.max(...o.newByWeek, 1)
  const delta = o.newLastMonth > 0 ? Math.round(((o.newThisMonth - o.newLastMonth) / o.newLastMonth) * 100) : null

  return (
    <Tile className="flex flex-col">
      <div className="flex items-start justify-between">
        <Label>New this month</Label>
        {delta !== null && (
          <motion.span
            initial={{ scale: 0, rotate: -12 }}
            animate={{ scale: 1, rotate: 0 }}
            transition={{ ...springs.bouncy, delay: 0.9 }}
            className={cn(
              "rounded-full px-2 py-0.5 text-xs",
              delta >= 0 ? "bg-genga-green/12 text-genga-green" : "bg-genga-red/12 text-genga-red",
            )}
          >
            {delta >= 0 ? "+" : ""}
            {delta}% vs last
          </motion.span>
        )}
      </div>
      <div className="mt-auto flex items-end justify-between gap-4 pt-6">
        <RollingNumber value={o.newThisMonth} className="text-4xl font-medium tracking-tight" />
        <div className="flex h-12 items-end gap-1" aria-label="New devices per week, last 8 weeks">
          {o.newByWeek.map((v, i) => (
            <motion.span
              key={i}
              className={cn("w-2 origin-bottom rounded-full", i === o.newByWeek.length - 1 ? "bg-genga-green" : "bg-genga-faint")}
              style={{ height: `${Math.max(8, (v / max) * 100)}%` }}
              initial={{ scaleY: 0 }}
              animate={{ scaleY: 1 }}
              transition={{ ...springs.bouncy, delay: 0.5 + i * 0.05 }}
            />
          ))}
        </div>
      </div>
    </Tile>
  )
}

export function MomoTile({ o }: { o: Overview }) {
  const share = pct(o.adoption.momoCapture, o.devices)
  const r = 22
  const c = 2 * Math.PI * r

  return (
    <Tile className="flex flex-col">
      <Label>MoMo capture on</Label>
      <div className="mt-auto flex items-end justify-between pt-6">
        <span className="text-4xl font-medium tracking-tight">
          <RollingNumber value={share} />
          <span className="text-2xl text-muted-foreground">%</span>
        </span>
        <svg viewBox="0 0 56 56" className="size-14 -rotate-90" aria-hidden>
          <circle cx="28" cy="28" r={r} fill="none" stroke="var(--genga-faint)" strokeWidth="5" />
          <motion.circle
            cx="28"
            cy="28"
            r={r}
            fill="none"
            stroke="var(--genga-green)"
            strokeWidth="5"
            strokeLinecap="round"
            strokeDasharray={c}
            initial={{ strokeDashoffset: c }}
            animate={{ strokeDashoffset: c * (1 - share / 100) }}
            transition={{ ...springs.draw, delay: 0.5 }}
          />
        </svg>
      </div>
    </Tile>
  )
}
