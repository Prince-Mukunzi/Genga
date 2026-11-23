"use client"

import { AndroidIcon, Apple01Icon, ArrowDown01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon, type IconSvgElement } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { NoValue } from "@/components/admin/empty-state"
import { MixStrip, type MixSegment } from "@/components/admin/mix-strip"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
import { springs } from "@/components/motion/springs"
import { type Insights, LANGUAGES } from "@/lib/insights"
import { cn } from "@/lib/utils"

const LANGUAGE_NAMES: Record<(typeof LANGUAGES)[number] | "other", string> = {
  en: "English",
  rw: "Kinyarwanda",
  fr: "French",
  sw: "Swahili",
  other: "Other",
}

const pct = (part: number, whole: number) => (whole > 0 ? Math.round((part / whole) * 100) : 0)
const share = (part: number, whole: number) => (whole > 0 ? pct(part, whole) : null)

const tone = (k: number, n: number) => `color-mix(in oklab, var(--genga-brand) ${Math.round(100 - (k / Math.max(n - 1, 1)) * 75)}%, var(--genga-elevated))`

function Fact({ value, label, hint, delay }: { value: number | null; label: string; hint: string; delay: number }) {
  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-5">
      {value === null ? (
        <NoValue text="No phones yet" />
      ) : (
        <p>
          <RollingNumber value={value} delay={delay} className="text-4xl font-medium tracking-tight" />
          <span className="text-xl text-muted-foreground">%</span>
        </p>
      )}
      <p className="mt-3 text-sm">{label}</p>
      <p className="mt-0.5 text-xs text-muted-foreground">{hint}</p>
    </Spotlight>
  )
}

function Strip({ label, icon, segments }: { label: string; icon?: IconSvgElement; segments: MixSegment[] }) {
  const [hover, setHover] = useState<string | null>(null)
  const total = segments.reduce((s, x) => s + x.value, 0)

  return (
    <div>
      <MixStrip label={label} segments={segments} hover={hover} onHover={setHover} />
      <ul className="mt-3 flex flex-wrap gap-x-5 gap-y-2 text-sm">
        {segments
          .filter((s) => s.value > 0)
          .map((s) => (
            <li
              key={s.id}
              onPointerEnter={() => setHover(s.id)}
              onPointerLeave={() => setHover(null)}
              className={cn("flex items-center gap-2 transition-opacity", hover !== null && hover !== s.id && "opacity-40")}
            >
              <span className="size-2.5 rounded-full" style={{ backgroundColor: s.color }} />
              {icon && <HugeiconsIcon icon={icon} size={14} className="text-muted-foreground" />}
              {s.label}
              <span className="tabular text-muted-foreground">{pct(s.value, total)}%</span>
            </li>
          ))}
      </ul>
    </div>
  )
}

function versionSegments(counts: Record<number, number>, prefix: string): MixSegment[] {
  const list = Object.entries(counts)
    .map(([v, c]) => ({ v: Number(v), c }))
    .sort((a, b) => b.v - a.v)
  return list.map(({ v, c }, k) => ({ id: `${prefix}${v}`, label: `${prefix} ${v}`, value: c, color: tone(k, list.length) }))
}

// The four facts answer most support questions; the version breakdowns are
// there when a decision needs them.
export function PhoneFacts({ i, devices }: { i: Insights; devices: number }) {
  const [open, setOpen] = useState(false)
  if (devices === 0) return null
  const languages = [...LANGUAGES, "other" as const].map((l, k) => ({
    id: l,
    label: LANGUAGE_NAMES[l],
    value: i.languages[l],
    color: tone(k, LANGUAGES.length + 1),
  }))

  return (
    <div>
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Fact
          value={share(i.onLatest, devices)}
          label={i.latestVersion ? `On the newest app, v${i.latestVersion}` : "On the newest app"}
          hint="The rest have an update waiting"
          delay={0.05}
        />
        <Fact value={share(i.widgetIos + i.widgetAndroid, i.reporting)} label="Added the home screen widget" hint="See their balance without opening Genga" delay={0.1} />
        <Fact value={share(i.notifications, i.reporting)} label="Allow reminders" hint="Can be nudged to come back" delay={0.15} />
        <Fact value={share(i.languages.rw, i.reporting)} label="Phone is in Kinyarwanda" hint="Would read the app in Kinyarwanda" delay={0.2} />
      </div>

      <button
        onClick={() => setOpen((o) => !o)}
        aria-expanded={open}
        className="mt-3 flex items-center gap-1.5 text-sm text-muted-foreground transition-colors hover:text-foreground"
      >
        {open ? "Hide phone details" : "Phone details: language and system versions"}
        <motion.span animate={{ rotate: open ? 180 : 0 }} transition={springs.snappy}>
          <HugeiconsIcon icon={ArrowDown01Icon} size={16} />
        </motion.span>
      </button>
      <AnimatePresence initial={false}>
        {open && (
          <motion.div
            initial={{ opacity: 0, y: -8 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -8 }}
            transition={springs.snappy}
          >
            <div className="mt-3 grid gap-8 rounded-[22px] border border-border bg-card p-6 lg:grid-cols-3">
              <Strip label="Phone language" segments={languages} />
              <Strip label="iPhone system" icon={Apple01Icon} segments={versionSegments(i.os.ios, "iOS")} />
              <Strip label="Android system" icon={AndroidIcon} segments={versionSegments(i.os.android, "Android")} />
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  )
}
