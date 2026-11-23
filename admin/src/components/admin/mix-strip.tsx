"use client"

import { AnimatePresence, motion } from "motion/react"

import { springs } from "@/components/motion/springs"

export type MixSegment = { id: string; label: string; value: number; color: string }

const pct = (part: number, whole: number) => `${whole > 0 ? Math.round((part / whole) * 100) : 0}%`

export function MixStrip({
  label,
  segments,
  hover,
  onHover,
}: {
  label: string
  segments: MixSegment[]
  hover: string | null
  onHover: (id: string | null) => void
}) {
  const total = segments.reduce((s, x) => s + x.value, 0)
  const focused = segments.find((x) => x.id === hover)

  return (
    <div>
      <div className="mb-3 flex h-5 items-center justify-between text-sm text-muted-foreground">
        <span>{label}</span>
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
              {focused.label} · {focused.value.toLocaleString("en-US")} · {pct(focused.value, total)}
            </motion.span>
          )}
        </AnimatePresence>
      </div>

      <div className="flex h-11 gap-[3px] overflow-hidden rounded-xl" onPointerLeave={() => onHover(null)}>
        {segments
          .filter((x) => x.value > 0)
          .map((x, i) => (
            <motion.span
              key={x.id}
              onPointerEnter={() => onHover(x.id)}
              className="h-full min-w-[3px] cursor-default first:rounded-l-xl last:rounded-r-xl"
              style={{ backgroundColor: x.color, flexBasis: 0 }}
              initial={{ flexGrow: 0.0001 }}
              whileInView={{ flexGrow: x.value, opacity: hover === null || hover === x.id ? 1 : 0.3 }}
              viewport={{ once: false }}
              transition={{ ...springs.roll, delay: hover === null ? 0.1 + i * 0.05 : 0 }}
            />
          ))}
      </div>
    </div>
  )
}
