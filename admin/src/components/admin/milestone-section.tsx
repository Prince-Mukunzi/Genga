"use client"

import { motion, useInView } from "motion/react"
import { useRef } from "react"

import { GengaMark } from "@/components/admin/genga-mark"
import { RollingNumber } from "@/components/motion/rolling-number"
import { springs } from "@/components/motion/springs"
import type { Overview } from "@/lib/queries"

const STEPS = [1, 2.5, 5]

// 1k, 2.5k, 5k, 10k, 25k, 50k, 100k ... the next round number above `value`.
export function nextMilestone(value: number): number {
  for (let scale = 1000; ; scale *= 10) {
    for (const step of STEPS) {
      const target = step * scale
      if (target > value) return target
    }
  }
}

const full = (v: number) => Math.round(v).toLocaleString("en-US")

export function MilestoneSection({ o }: { o: Overview }) {
  const ref = useRef<HTMLDivElement>(null)
  const seen = useInView(ref, { once: true, amount: 0.4 })
  const target = nextMilestone(o.transactions)
  const progress = Math.min(o.transactions / target, 1)
  const today = new Date().toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric" })

  return (
    <div
      ref={ref}
      className="relative isolate overflow-hidden rounded-[36px] border border-border bg-card px-8 py-10 sm:px-14 sm:py-14"
    >
      <div
        aria-hidden
        className="absolute inset-x-0 -bottom-1/2 -z-10 mx-auto h-full w-3/4 rounded-full bg-genga-brand/10 blur-3xl"
      />
      <div
        aria-hidden
        className="absolute inset-0 -z-10 opacity-[0.35] [background-image:linear-gradient(to_right,rgb(255_255_255/4%)_1px,transparent_1px),linear-gradient(to_bottom,rgb(255_255_255/4%)_1px,transparent_1px)] [background-size:56px_56px] [mask-image:radial-gradient(ellipse_at_center,black_30%,transparent_75%)]"
      />

      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <GengaMark className="size-8" />
          <span className="text-[15px] font-medium">Genga</span>
        </div>
        <span className="text-sm text-muted-foreground">{today}</span>
      </div>

      <div className="py-16 text-center sm:py-24">
        <motion.p
          initial={{ opacity: 0, y: 10 }}
          animate={seen ? { opacity: 1, y: 0 } : {}}
          transition={{ duration: 0.6, ease: [0.22, 1, 0.36, 1] }}
          className="text-sm tracking-[0.2em] text-muted-foreground uppercase"
        >
          Transactions captured
        </motion.p>
        <div className="mt-6 flex justify-center">
          <RollingNumber
            value={seen ? o.transactions : 0}
            format={full}
            className="text-[clamp(72px,14vw,232px)] font-medium tracking-[-0.06em] text-genga-offwhite"
          />
        </div>
        <motion.p
          initial={{ opacity: 0 }}
          animate={seen ? { opacity: 1 } : {}}
          transition={{ duration: 0.6, delay: 1.2 }}
          className="mt-6 text-[15px] text-muted-foreground"
        >
          <span className="text-genga-brand">+{full(o.transactions30d)}</span> in the last 30 days · across{" "}
          {full(o.devices)} devices
        </motion.p>
      </div>

      <div className="mx-auto max-w-xl">
        <div className="mb-3 flex items-baseline justify-between text-sm">
          <span className="text-muted-foreground">Next milestone</span>
          <span className="tabular">
            {full(target)} <span className="text-muted-foreground">· {Math.floor(progress * 100)}%</span>
          </span>
        </div>
        <div className="h-1.5 overflow-hidden rounded-full bg-genga-elevated">
          <motion.div
            className="h-full origin-left rounded-full bg-genga-brand"
            initial={{ scaleX: 0 }}
            animate={seen ? { scaleX: progress } : {}}
            transition={{ ...springs.draw, delay: 0.9 }}
          />
        </div>
      </div>
    </div>
  )
}
