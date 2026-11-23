"use client"

import { AndroidIcon, Apple01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon, type IconSvgElement } from "@hugeicons/react"
import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { MixStrip, type MixSegment } from "@/components/admin/mix-strip"
import { Reveal } from "@/components/motion/reveal"
import { RollingNumber } from "@/components/motion/rolling-number"
import { Spotlight } from "@/components/motion/spotlight"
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

// Newest first, fading toward the oldest so the long tail reads as one.
const tone = (k: number, n: number) => `color-mix(in oklab, var(--genga-brand) ${Math.round(100 - (k / Math.max(n - 1, 1)) * 75)}%, var(--genga-elevated))`

function StripCard({ label, icon, segments }: { label: string; icon?: IconSvgElement; segments: MixSegment[] }) {
  const [hover, setHover] = useState<string | null>(null)
  const total = segments.reduce((s, x) => s + x.value, 0)
  const shown = segments.filter((s) => s.value > 0)

  return (
    <Spotlight className="rounded-[22px] border border-border bg-card p-6">
      <MixStrip label={label} segments={segments} hover={hover} onHover={setHover} />
      <ul className="mt-4 flex flex-wrap gap-x-5 gap-y-2 text-sm">
        {shown.map((s) => (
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
    </Spotlight>
  )
}

function ShareTile({ label, value, hint, delay }: { label: string; value: number; hint: string; delay: number }) {
  return (
    <Spotlight className="flex flex-col rounded-[22px] border border-border bg-card p-6">
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="mt-auto pt-6">
        <RollingNumber value={value} delay={delay} className="text-5xl font-medium tracking-tight" />
        <span className="text-2xl text-muted-foreground">%</span>
      </p>
      <p className="mt-1 text-xs text-muted-foreground">{hint}</p>
    </Spotlight>
  )
}

function versionSegments(counts: Record<number, number>, prefix: string): MixSegment[] {
  const list = Object.entries(counts)
    .map(([v, c]) => ({ v: Number(v), c }))
    .sort((a, b) => b.v - a.v)
  return list.map(({ v, c }, k) => ({ id: `${prefix}${v}`, label: `${prefix} ${v}`, value: c, color: tone(k, list.length) }))
}

export function PhonesSection({ i }: { i: Insights }) {
  const reportingAndroid = Math.max(i.reporting - i.reportingIos, 0)
  const languages = [...LANGUAGES, "other" as const].map((l, k) => ({
    id: l,
    label: LANGUAGE_NAMES[l],
    value: i.languages[l],
    color: tone(k, LANGUAGES.length + 1),
  }))

  return (
    <Reveal>
      <SectionHeader title="Phones" hint="What to support and translate" />
      <div className="grid gap-3 lg:grid-cols-3">
        <ShareTile
          label="Home screen widget"
          value={pct(i.widgetIos + i.widgetAndroid, i.reporting)}
          hint={`${pct(i.widgetIos, i.reportingIos)}% on iOS · ${pct(i.widgetAndroid, reportingAndroid)}% on Android`}
          delay={0.1}
        />
        <ShareTile label="Notifications allowed" value={pct(i.notifications, i.reporting)} hint="Can be reminded to come back" delay={0.2} />
        <StripCard label="Phone language" segments={languages} />
      </div>
      <div className="mt-3 grid gap-3 lg:grid-cols-2">
        <StripCard label="iOS versions" icon={Apple01Icon} segments={versionSegments(i.os.ios, "iOS")} />
        <StripCard label="Android versions" icon={AndroidIcon} segments={versionSegments(i.os.android, "Android")} />
      </div>
    </Reveal>
  )
}
