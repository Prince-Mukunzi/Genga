"use client"

import { AndroidIcon, Apple01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { useState } from "react"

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

function dayLabel(day: number): string {
  if (day === 0) return "in the last 24 hours"
  if (day === 1) return "1 day ago"
  return `${day} days ago`
}

function barTone(day: number): string {
  if (day === 0) return "bg-genga-brand"
  if (day < 7) return "bg-genga-neutral"
  return "bg-genga-faint"
}

export function HeroActive({ o }: { o: Overview }) {
  const [hover, setHover] = useState<number | null>(null)
  const max = Math.max(...o.lastOpened, 1)
  const daily = pct(o.activeToday, o.active30)
  const focus = hover === null ? null : { day: hover, count: o.lastOpened[hover] ?? 0 }

  return (
    <Tile className="flex min-h-[320px] flex-col lg:row-span-2">
      <div className="flex items-start justify-between gap-4">
        <Label>Active this month</Label>
        <span className="rounded-full bg-genga-brand/12 px-2.5 py-1 text-xs text-genga-brand">{daily}% open daily</span>
      </div>

      <div className="mt-4 flex items-end justify-between gap-6">
        <RollingNumber value={o.active30} className="text-7xl font-medium tracking-[-0.04em]" />
        <div className="h-10 text-right text-sm" aria-live="polite">
          {focus ? (
            <motion.div key={focus.day} initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={springs.snappy}>
              <p className="tabular text-foreground">{focus.count.toLocaleString("en-US")} devices</p>
              <p className="text-muted-foreground">last opened {dayLabel(focus.day)}</p>
            </motion.div>
          ) : (
            <p className="text-muted-foreground">{pct(o.active30, o.devices)}% of all devices</p>
          )}
        </div>
      </div>

      <div
        className="mt-auto flex h-36 items-end gap-[3px] pt-6"
        onPointerLeave={() => setHover(null)}
        role="img"
        aria-label="Devices by how many days ago they last opened Genga"
      >
        {o.lastOpened.map((count, day) => (
          <motion.button
            key={day}
            type="button"
            aria-label={`${count} devices last opened ${dayLabel(day)}`}
            onPointerEnter={() => setHover(day)}
            onFocus={() => setHover(day)}
            className="group relative flex h-full flex-1 items-end"
            animate={{ opacity: hover === null || hover === day ? 1 : 0.35 }}
            transition={springs.snappy}
          >
            <motion.span
              className={cn("block w-full origin-bottom rounded-[3px]", barTone(day))}
              style={{ height: `${Math.max(3, (count / max) * 100)}%` }}
              initial={{ scaleY: 0 }}
              animate={{ scaleY: hover === day ? 1.04 : 1 }}
              transition={{ ...springs.bouncy, delay: hover === null ? 0.25 + day * 0.018 : 0 }}
            />
          </motion.button>
        ))}
      </div>
      <div className="mt-2 flex justify-between text-xs text-muted-foreground">
        <span>Today</span>
        <span>1 week</span>
        <span>2 weeks</span>
        <span>3 weeks</span>
        <span>30 days</span>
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
    { key: "personal", label: "Personal", value: o.spacesPersonal, x: 34, y: 46, className: "bg-genga-neutral text-genga-neutral-ink" },
    { key: "family", label: "Family", value: o.spacesFamily, x: 74, y: 26, className: "bg-genga-brand text-genga-brand-ink" },
    { key: "team", label: "Team", value: o.spacesTeam, x: 70, y: 74, className: "bg-genga-brand-2 text-genga-brand-ink" },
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

export function PlatformTile({ o }: { o: Overview }) {
  const android = Math.max(o.devices - o.ios, 0)
  const sides = [
    { key: "ios", label: "iOS", icon: Apple01Icon, value: o.ios, color: "var(--genga-brand)" },
    { key: "android", label: "Android", icon: AndroidIcon, value: android, color: "var(--genga-brand-2)" },
  ]

  return (
    <Tile className="flex flex-col">
      <Label>iOS vs Android</Label>
      <div className="mt-auto grid grid-cols-2 gap-4 pt-5">
        {sides.map((s, i) => (
          <div key={s.key} className={cn(i === 1 && "text-right")}>
            <span className={cn("flex items-center gap-1.5 text-xs text-muted-foreground", i === 1 && "justify-end")}>
              <HugeiconsIcon icon={s.icon} size={14} strokeWidth={1.8} />
              {s.label}
            </span>
            <span className="mt-1 block">
              <RollingNumber value={pct(s.value, o.devices)} delay={0.3 + i * 0.1} className="text-3xl font-medium tracking-tight" />
              <span className="text-lg text-muted-foreground">%</span>
            </span>
          </div>
        ))}
      </div>
      <div className="mt-3 flex h-2 gap-[3px]">
        {sides.map((s, i) => (
          <motion.span
            key={s.key}
            className="h-full rounded-full"
            style={{ backgroundColor: s.color, flexBasis: 0 }}
            initial={{ flexGrow: 1 }}
            animate={{ flexGrow: Math.max(s.value, 0.0001) }}
            transition={{ ...springs.roll, delay: 0.5 + i * 0.05 }}
          />
        ))}
      </div>
      <div className="mt-2 flex justify-between text-xs text-muted-foreground tabular">
        <span>{o.ios.toLocaleString("en-US")} devices</span>
        <span>{android.toLocaleString("en-US")} devices</span>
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
            stroke="var(--genga-brand)"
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
