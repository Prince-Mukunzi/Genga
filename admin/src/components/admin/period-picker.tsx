"use client"

import { ArrowLeft01Icon, ArrowRight01Icon, Calendar03Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { useEffect, useRef, useState } from "react"

import { Segmented } from "@/components/motion/segmented"
import { springs } from "@/components/motion/springs"
import { ALL_TIME, type Period, addDays, monthName, monthPeriod, periodLabel, samePeriod, sameDay, startOfDay } from "@/lib/period"
import { cn } from "@/lib/utils"

type Preset = "all" | "m0" | "m1" | "m2" | "m3" | "custom"

const MONTHS = [0, 1, 2, 3] as const

function presetOf(p: Period): Preset {
  if (p.kind === "all") return "all"
  const m = MONTHS.find((k) => samePeriod(p, monthPeriod(k)))
  return m === undefined ? "custom" : `m${m}`
}

const WEEKDAYS = ["M", "T", "W", "T", "F", "S", "S"]

function monthGrid(month: Date): (Date | null)[] {
  const first = new Date(month.getFullYear(), month.getMonth(), 1)
  const lead = (first.getDay() + 6) % 7
  const days = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()
  return [...Array.from({ length: lead }, () => null), ...Array.from({ length: days }, (_, i) => addDays(first, i))]
}

function RangeCalendar({ initial, onPick }: { initial: Period; onPick: (from: Date, to: Date) => void }) {
  const today = startOfDay(new Date())
  const [month, setMonth] = useState(() => (initial.kind === "range" ? initial.from : today))
  const [start, setStart] = useState<Date | null>(null)
  const [hover, setHover] = useState<Date | null>(null)
  const [dir, setDir] = useState(1)

  const shown = initial.kind === "range" && !start ? { a: initial.from, b: addDays(initial.to, -1) } : null
  const end = start && hover ? hover : null
  const [lo, hi] = start ? (end && end < start ? [end, start] : [start, end ?? start]) : shown ? [shown.a, shown.b] : [null, null]

  const step = (k: number) => {
    setDir(k)
    setMonth((m) => new Date(m.getFullYear(), m.getMonth() + k, 1))
  }
  const atLatest = month.getFullYear() === today.getFullYear() && month.getMonth() === today.getMonth()

  function pick(d: Date) {
    if (!start) {
      setStart(d)
      return
    }
    const [a, b] = d < start ? [d, start] : [start, d]
    onPick(a, addDays(b, 1))
  }

  return (
    <div className="w-[296px] p-4" onPointerLeave={() => setHover(null)}>
      <div className="mb-3 flex items-center justify-between">
        <button onClick={() => step(-1)} aria-label="Previous month" className="grid size-8 place-items-center rounded-full text-muted-foreground hover:bg-genga-elevated hover:text-foreground">
          <HugeiconsIcon icon={ArrowLeft01Icon} size={16} />
        </button>
        <AnimatePresence mode="popLayout" initial={false} custom={dir}>
          <motion.span
            key={month.toISOString()}
            custom={dir}
            initial={{ opacity: 0, x: dir * 16 }}
            animate={{ opacity: 1, x: 0 }}
            exit={{ opacity: 0, x: dir * -16 }}
            transition={springs.snappy}
            className="text-sm font-medium"
          >
            {month.toLocaleDateString("en-US", { month: "long", year: "numeric" })}
          </motion.span>
        </AnimatePresence>
        <button
          onClick={() => step(1)}
          disabled={atLatest}
          aria-label="Next month"
          className="grid size-8 place-items-center rounded-full text-muted-foreground hover:bg-genga-elevated hover:text-foreground disabled:opacity-30 disabled:hover:bg-transparent"
        >
          <HugeiconsIcon icon={ArrowRight01Icon} size={16} />
        </button>
      </div>

      <div className="grid grid-cols-7 text-center text-[11px] text-muted-foreground">
        {WEEKDAYS.map((w, i) => (
          <span key={i} className="py-1">
            {w}
          </span>
        ))}
      </div>
      <div className="grid grid-cols-7 gap-y-1">
        {monthGrid(month).map((d, i) => {
          if (!d) return <span key={i} />
          const future = d > today
          const inside = lo && hi && d >= lo && d <= hi
          const edge = (lo && sameDay(d, lo)) || (hi && sameDay(d, hi))
          return (
            <span
              key={i}
              className={cn(
                "relative flex h-9 items-center justify-center",
                inside && !edge && "bg-genga-brand/12",
                inside && i % 7 === 0 && "rounded-l-full",
                inside && i % 7 === 6 && "rounded-r-full",
                inside && lo && sameDay(d, lo) && hi && !sameDay(lo, hi) && "bg-gradient-to-r from-transparent from-50% to-genga-brand/12 to-50%",
                inside && hi && sameDay(d, hi) && lo && !sameDay(lo, hi) && "bg-gradient-to-l from-transparent from-50% to-genga-brand/12 to-50%",
              )}
            >
              <button
                disabled={future}
                onClick={() => pick(d)}
                onPointerEnter={() => setHover(d)}
                className={cn(
                  "relative z-10 grid size-9 place-items-center rounded-full text-sm transition-colors",
                  edge ? "bg-genga-brand text-genga-brand-ink" : "hover:bg-genga-elevated",
                  sameDay(d, today) && !edge && "ring-1 ring-border",
                  future && "pointer-events-none opacity-25",
                )}
              >
                {d.getDate()}
              </button>
            </span>
          )
        })}
      </div>
      <p className="mt-3 text-center text-xs text-muted-foreground">{start ? "Now pick the last day" : "Pick the first day"}</p>
    </div>
  )
}

export function PeriodPicker({ value, onChange }: { value: Period; onChange: (p: Period) => void }) {
  const [open, setOpen] = useState(false)
  const box = useRef<HTMLDivElement>(null)
  const preset = presetOf(value)

  useEffect(() => {
    if (!open) return
    const close = (e: PointerEvent) => {
      if (!box.current?.contains(e.target as Node)) setOpen(false)
    }
    const esc = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false)
    document.addEventListener("pointerdown", close)
    document.addEventListener("keydown", esc)
    return () => {
      document.removeEventListener("pointerdown", close)
      document.removeEventListener("keydown", esc)
    }
  }, [open])

  const options = [
    { value: "all" as const, label: "All time" },
    ...MONTHS.map((k) => ({ value: `m${k}` as const, label: k === 0 ? "This month" : monthName(k) })),
    { value: "custom" as const, label: preset === "custom" ? periodLabel(value) : "Custom", icon: Calendar03Icon },
  ]

  function choose(p: Preset) {
    if (p === "custom") return setOpen((o) => !o)
    setOpen(false)
    onChange(p === "all" ? ALL_TIME : monthPeriod(Number(p.slice(1))))
  }

  return (
    <div ref={box} className="relative">
      <Segmented value={preset} onChange={choose} options={options} className="max-w-full overflow-x-auto" />
      <AnimatePresence>
        {open && (
          <motion.div
            initial={{ opacity: 0, y: -6, scale: 0.97 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -6, scale: 0.97 }}
            transition={springs.snappy}
            className="absolute right-0 z-30 mt-2 origin-top-right rounded-[22px] border border-border bg-popover shadow-2xl shadow-black/40"
          >
            <RangeCalendar
              initial={value}
              onPick={(from, to) => {
                setOpen(false)
                onChange({ kind: "range", from, to })
              }}
            />
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  )
}
