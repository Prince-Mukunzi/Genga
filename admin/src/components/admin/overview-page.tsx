"use client"

import { useState } from "react"

import { SectionHeader } from "@/components/admin/insight-sections"
import { GrowthSection } from "@/components/admin/growth-section"
import { MilestoneSection } from "@/components/admin/milestone-section"
import { NewestDevices } from "@/components/admin/newest-devices"
import { HeroActive, MomoTile, PlatformTile, SpaceBubbles } from "@/components/admin/overview-cards"
import { PeriodPicker } from "@/components/admin/period-picker"
import { Reveal } from "@/components/motion/reveal"
import { useCohort } from "@/hooks/use-cohort"
import { ALL_TIME, type Period, periodPhrase } from "@/lib/period"
import type { Insights } from "@/lib/insights"
import type { Overview } from "@/lib/queries"
import { cn } from "@/lib/utils"

export function OverviewPage({ o, i, onSeeAll }: { o: Overview; i: Insights; onSeeAll: () => void }) {
  const [period, setPeriod] = useState<Period>(ALL_TIME)
  const { stats, loading, error } = useCohort(period, o)
  const all = period.kind === "all"
  const when = periodPhrase(period)

  return (
    <div className="flex flex-col gap-16">
      <Reveal>
        <SectionHeader
          title={all ? "Everyone using Genga" : `People who joined ${when}`}
          hint={
            all
              ? "Pick a month or a range to see only the people who installed Genga then."
              : `${stats.devices.toLocaleString("en-US")} devices first opened Genga ${when}. This is how they are doing today.`
          }
        >
          <PeriodPicker value={period} onChange={setPeriod} />
        </SectionHeader>
        {error && <p className="mb-4 rounded-2xl border border-genga-red/30 bg-genga-red/10 px-4 py-3 text-sm text-genga-red">{error}</p>}
        <div className={cn("grid gap-3 transition-opacity lg:grid-cols-[1.7fr_1fr_1fr] lg:grid-rows-2", loading && "opacity-50")}>
          <HeroActive o={stats} group={all ? "all devices" : "this group"} />
          <SpaceBubbles o={stats} />
          <PlatformTile o={stats} />
          <MomoTile o={stats} />
        </div>
      </Reveal>
      <GrowthSection i={i} />
      <NewestDevices onSeeAll={onSeeAll} />
      <MilestoneSection o={o} />
    </div>
  )
}
