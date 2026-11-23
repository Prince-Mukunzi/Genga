"use client"

import { motion } from "motion/react"

import { springs } from "@/components/motion/springs"
import { cn } from "@/lib/utils"

// Same fill the app uses for its empty transaction rows (white at 8%).
const FILL = "bg-foreground/[0.08]"
const STROKE = "color-mix(in oklab, var(--foreground) 8%, transparent)"

// The section's real layout drawn faintly, with a short message over it, so
// an empty dashboard still shows what will appear. Small tiles put the
// message underneath instead, so it doesn't cover the one shape they hold.
export function EmptyState({
  title,
  text,
  children,
  framed = true,
  below = false,
  className,
}: {
  title: string
  text?: string
  children: React.ReactNode
  framed?: boolean
  below?: boolean
  className?: string
}) {
  if (below)
    return (
      <div className={cn("flex flex-1 flex-col items-center justify-center gap-5 text-center", className)}>
        <motion.div aria-hidden initial={{ opacity: 0, scale: 0.96 }} animate={{ opacity: 1, scale: 1 }} transition={springs.snappy}>
          {children}
        </motion.div>
        <motion.div initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ ...springs.snappy, delay: 0.1 }}>
          <p className="text-[15px] font-medium text-foreground">{title}</p>
          {text && <p className="mx-auto mt-1 max-w-xs text-sm text-pretty text-muted-foreground">{text}</p>}
        </motion.div>
      </div>
    )

  return (
    <div className={cn("relative flex flex-1 flex-col", framed && "rounded-[22px] border border-border bg-card p-6", className)}>
      <motion.div
        aria-hidden
        initial={{ opacity: 0 }}
        animate={{ opacity: 1 }}
        transition={{ duration: 0.4 }}
        className="flex flex-1 flex-col [mask-image:radial-gradient(ellipse_at_center,transparent_10%,black_75%)]"
      >
        {children}
      </motion.div>
      <motion.div
        initial={{ opacity: 0, y: 6 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ ...springs.snappy, delay: 0.1 }}
        className="pointer-events-none absolute inset-0 grid place-items-center p-6 text-center"
      >
        <div>
          <p className="text-[15px] font-medium text-foreground">{title}</p>
          {text && <p className="mx-auto mt-1 max-w-xs text-sm text-pretty text-muted-foreground">{text}</p>}
        </div>
      </motion.div>
    </div>
  )
}

export function GhostTile({ className, children }: { className?: string; children?: React.ReactNode }) {
  return <div className={cn("flex flex-col rounded-[22px] border border-border bg-card p-5", className)}>{children}</div>
}

export function GhostBar({ className }: { className?: string }) {
  return <span className={cn("block h-2.5 rounded-full", FILL, className)} />
}

export function GhostStat() {
  return (
    <GhostTile>
      <GhostBar className="w-24" />
      <span className={cn("mt-6 block h-8 w-28 rounded-lg", FILL)} />
      <GhostBar className="mt-3 h-2 w-32" />
    </GhostTile>
  )
}

export function GhostRows({ rows = 3, className }: { rows?: number; className?: string }) {
  return (
    <div className={cn("flex flex-col divide-y divide-border", className)}>
      {Array.from({ length: rows }, (_, k) => (
        <div key={k} className="flex items-center gap-3.5 py-3">
          <span className={cn("size-9 shrink-0 rounded-full", FILL)} />
          <span className="flex flex-1 flex-col gap-2">
            <GhostBar className="w-36" />
            <GhostBar className="h-2 w-20" />
          </span>
          <GhostBar className="hidden w-24 sm:block" />
          <GhostBar className="w-16" />
        </div>
      ))}
    </div>
  )
}

// Heights fall away like the real "last opened" histogram.
const BAR_HEIGHTS = Array.from({ length: 30 }, (_, k) => Math.max(6, Math.round(92 * Math.exp(-k / 4.5) + (k % 3) * 3)))

export function GhostBars() {
  return (
    <div className="mt-auto flex h-36 items-end gap-[3px] pt-6">
      {BAR_HEIGHTS.map((h, k) => (
        <span key={k} className={cn("flex-1 rounded-[3px]", FILL)} style={{ height: `${h}%` }} />
      ))}
    </div>
  )
}

export function GhostStrip({ parts = [5, 3, 2], legend = true }: { parts?: number[]; legend?: boolean }) {
  return (
    <div>
      <GhostBar className="mb-4 w-28" />
      <div className="flex h-11 gap-[3px] overflow-hidden rounded-xl">
        {parts.map((p, k) => (
          <span key={k} className={FILL} style={{ flexGrow: p }} />
        ))}
      </div>
      {legend && (
        <div className="mt-4 flex flex-wrap gap-6">
          {parts.map((_, k) => (
            <span key={k} className="flex items-center gap-2">
              <span className={cn("size-2.5 rounded-full", FILL)} />
              <GhostBar className="w-16" />
            </span>
          ))}
        </div>
      )}
    </div>
  )
}

export function GhostRing({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 120 120" className={cn("mx-auto size-36", className)}>
      <circle cx="60" cy="60" r="50" fill="none" stroke={STROKE} strokeWidth="10" />
    </svg>
  )
}

export function GhostBubbles() {
  const bubbles = [
    { x: 34, y: 46, d: 56 },
    { x: 74, y: 26, d: 40 },
    { x: 70, y: 74, d: 32 },
  ]
  return (
    <div className="relative mx-auto my-2 aspect-square w-full max-w-64">
      {bubbles.map((b, k) => (
        <span
          key={k}
          className={cn("absolute rounded-full", FILL)}
          style={{ left: `${b.x - b.d / 2}%`, top: `${b.y - b.d / 2}%`, width: `${b.d}%`, height: `${b.d}%` }}
        />
      ))}
    </div>
  )
}

export function GhostDots() {
  return (
    <div className="mt-5 grid grid-cols-20 gap-1.5">
      {Array.from({ length: 100 }, (_, k) => (
        <span key={k} className={cn("aspect-square rounded-full", FILL)} />
      ))}
    </div>
  )
}

export function GhostLine() {
  return (
    <svg viewBox="0 0 400 160" preserveAspectRatio="none" className="h-72 w-full">
      {[40, 80, 120].map((y) => (
        <line key={y} x1="0" x2="400" y1={y} y2={y} stroke={STROKE} strokeDasharray="2 6" />
      ))}
      <path d="M0 140 C 60 132, 90 120, 140 104 S 230 86, 270 62 S 350 34, 400 22" fill="none" stroke={STROKE} strokeWidth="3" />
    </svg>
  )
}

export function GhostOrbit() {
  return (
    <svg viewBox="0 0 160 160" className="mx-auto h-36 w-36">
      <circle cx="80" cy="80" r="56" fill="none" stroke={STROKE} strokeDasharray="2 5" />
      <circle cx="80" cy="80" r="30" fill={STROKE} />
      {Array.from({ length: 8 }, (_, k) => {
        const a = (k / 8) * Math.PI * 2 - Math.PI / 2
        return <circle key={k} cx={80 + Math.cos(a) * 56} cy={80 + Math.sin(a) * 56} r={6} fill={STROKE} />
      })}
    </svg>
  )
}

export function GhostFaces({ count = 4 }: { count?: number }) {
  return (
    <div className="flex">
      {Array.from({ length: count }, (_, k) => (
        <span key={k} className={cn("size-10 rounded-full border-[3px] border-card", FILL)} style={{ marginLeft: k === 0 ? 0 : -12 }} />
      ))}
    </div>
  )
}

const BAR_LIST = [100, 72, 55, 40, 28, 18]

export function GhostBarList({ rows = 5 }: { rows?: number }) {
  return (
    <div className="flex flex-col gap-4">
      {BAR_LIST.slice(0, rows).map((w, k) => (
        <div key={k}>
          <div className="flex justify-between">
            <GhostBar className="w-28" />
            <GhostBar className="w-12" />
          </div>
          <span className={cn("mt-2 block h-1.5 rounded-full", FILL)} style={{ width: `${w}%` }} />
        </div>
      ))}
    </div>
  )
}

export function NoValue({ text = "Not enough yet" }: { text?: string }) {
  return <span className="block py-1.5 text-sm text-muted-foreground">{text}</span>
}
