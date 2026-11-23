"use client"

import { AnimatePresence, motion } from "motion/react"
import { useId, useState } from "react"

import { springs } from "@/components/motion/springs"

export type TrendPoint = { at: Date; value: number }

const W = 1000
const H = 260
const PAD = 16

const shortDate = (d: Date) => d.toLocaleDateString("en-GB", { day: "numeric", month: "short" })

// The line is drawn on a stretched viewBox, so labels and the hover marker
// live in HTML on top of it and stay crisp at any width.
export function TrendChart({ points, format }: { points: TrendPoint[]; format: (v: number) => string }) {
  const id = useId()
  const [hover, setHover] = useState<number | null>(null)

  const start = points[0]?.at.getTime() ?? 0
  const span = Math.max((points.at(-1)?.at.getTime() ?? 0) - start, 1)
  const max = Math.max(...points.map((p) => p.value), 1) * 1.12
  const x = (p: TrendPoint) => ((p.at.getTime() - start) / span) * W
  const y = (p: TrendPoint) => PAD + (1 - p.value / max) * (H - PAD * 2)

  const line = points.map((p, i) => `${i === 0 ? "M" : "L"}${x(p).toFixed(1)},${y(p).toFixed(1)}`).join(" ")
  const area = `${line} L${W},${H} L0,${H} Z`
  const active = hover === null ? null : points[hover]
  const last = points.at(-1)

  function onMove(e: React.PointerEvent<HTMLDivElement>) {
    const box = e.currentTarget.getBoundingClientRect()
    const at = start + ((e.clientX - box.left) / box.width) * span
    let best = 0
    points.forEach((p, i) => {
      if (Math.abs(p.at.getTime() - at) < Math.abs((points[best]?.at.getTime() ?? 0) - at)) best = i
    })
    setHover(best)
  }

  const shown = active ?? last
  const mid = points[Math.floor(points.length / 2)]

  return (
    <div>
      <div className="mb-4 flex h-12 items-end justify-between">
        <AnimatePresence mode="popLayout" initial={false}>
          {shown && (
            <motion.div
              key={shown.at.getTime()}
              initial={{ opacity: 0, y: 6 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: -6 }}
              transition={springs.snappy}
            >
              <p className="tabular text-4xl font-medium tracking-tight">{format(shown.value)}</p>
            </motion.div>
          )}
        </AnimatePresence>
        <span className="text-sm text-muted-foreground">{shown ? (active ? shortDate(shown.at) : "Today") : ""}</span>
      </div>

      <div className="relative h-56 touch-none select-none" onPointerMove={onMove} onPointerLeave={() => setHover(null)}>
        {[0.25, 0.5, 0.75].map((f) => (
          <div key={f} className="absolute inset-x-0 border-t border-dashed border-border" style={{ top: `${f * 100}%` }} />
        ))}
        <svg viewBox={`0 0 ${W} ${H}`} preserveAspectRatio="none" className="absolute inset-0 size-full overflow-visible" aria-hidden>
          <defs>
            <linearGradient id={id} x1="0" x2="0" y1="0" y2="1">
              <stop offset="0" stopColor="var(--genga-brand)" stopOpacity="0.32" />
              <stop offset="1" stopColor="var(--genga-brand)" stopOpacity="0" />
            </linearGradient>
          </defs>
          <motion.path
            d={area}
            fill={`url(#${id})`}
            initial={{ opacity: 0 }}
            whileInView={{ opacity: 1 }}
            viewport={{ once: true }}
            transition={{ duration: 0.8, delay: 0.5 }}
          />
          <motion.path
            d={line}
            fill="none"
            stroke="var(--genga-brand)"
            strokeWidth="2.5"
            strokeLinejoin="round"
            strokeLinecap="round"
            vectorEffect="non-scaling-stroke"
            initial={{ pathLength: 0 }}
            whileInView={{ pathLength: 1 }}
            viewport={{ once: true }}
            transition={{ duration: 1.2, ease: [0.22, 1, 0.36, 1] }}
          />
        </svg>

        {active && (
          <>
            <motion.div
              className="pointer-events-none absolute inset-y-0 w-px bg-foreground/25"
              animate={{ left: `${(x(active) / W) * 100}%` }}
              transition={springs.snappy}
            />
            <motion.div
              className="pointer-events-none absolute size-3 -translate-x-1/2 -translate-y-1/2 rounded-full border-2 border-card bg-genga-brand"
              animate={{ left: `${(x(active) / W) * 100}%`, top: `${(y(active) / H) * 100}%` }}
              transition={springs.snappy}
            />
          </>
        )}
      </div>

      <div className="mt-3 flex justify-between text-xs text-muted-foreground">
        <span>{points[0] ? shortDate(points[0].at) : ""}</span>
        <span>{mid ? shortDate(mid.at) : ""}</span>
        <span>Today</span>
      </div>
    </div>
  )
}
