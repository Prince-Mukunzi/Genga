"use client"

import type { IconSvgElement } from "@hugeicons/react"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { useId } from "react"

import { springs } from "@/components/motion/springs"
import { cn } from "@/lib/utils"

export type SegmentOption<T extends string> = {
  value: T
  label: string
  icon?: IconSvgElement
}

export function Segmented<T extends string>({
  options,
  value,
  onChange,
  className,
}: {
  options: readonly SegmentOption<T>[]
  value: T
  onChange: (value: T) => void
  className?: string
}) {
  const id = useId()

  return (
    <div role="tablist" className={cn("inline-flex items-center rounded-full border border-border bg-card p-1", className)}>
      {options.map((o) => {
        const active = o.value === value
        return (
          <button
            key={o.value}
            role="tab"
            aria-selected={active}
            onClick={() => onChange(o.value)}
            className={cn(
              "relative flex h-8 items-center gap-1.5 rounded-full px-3.5 text-sm transition-colors",
              active ? "text-foreground" : "text-muted-foreground hover:text-foreground",
            )}
          >
            {active && (
              <motion.span
                layoutId={`seg-${id}`}
                className="absolute inset-0 rounded-full bg-genga-elevated shadow-[inset_0_1px_0_rgb(255_255_255/6%)]"
                transition={springs.snappy}
              />
            )}
            {o.icon && <HugeiconsIcon icon={o.icon} size={16} strokeWidth={1.8} className="relative" />}
            <span className="relative">{o.label}</span>
          </button>
        )
      })}
    </div>
  )
}
