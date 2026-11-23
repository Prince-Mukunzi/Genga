"use client"

import { useEffect, useState } from "react"

import { type Period, samePeriod } from "@/lib/period"
import { type CohortStats, fetchCohort } from "@/lib/queries"

type Result = { period: Period; stats: CohortStats | null; error: string | null }

// The last good numbers stay on screen while the next range loads, so the
// tiles roll from one value to the next instead of blanking.
export function useCohort(period: Period, everyone: CohortStats) {
  const [result, setResult] = useState<Result | null>(null)
  const [shown, setShown] = useState<CohortStats>(everyone)

  useEffect(() => {
    if (period.kind === "all") return
    let live = true
    fetchCohort(period.from, period.to).then(
      (stats) => {
        if (!live) return
        setResult({ period, stats, error: null })
        setShown(stats)
      },
      (e: unknown) => live && setResult({ period, stats: null, error: e instanceof Error ? e.message : "Couldn't load that range." }),
    )
    return () => {
      live = false
    }
  }, [period])

  if (period.kind === "all") return { stats: everyone, loading: false, error: null }
  const settled = result !== null && samePeriod(result.period, period)
  return { stats: shown, loading: !settled, error: settled ? result.error : null }
}
