"use client"

import { ArrowLeft01Icon, ArrowRight01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"

import { springs } from "@/components/motion/springs"
import { cn } from "@/lib/utils"

// First, last, and the current page with its neighbours; gaps become "…".
function pageList(page: number, pages: number): (number | "gap")[] {
  const keep = new Set([1, pages, page - 1, page, page + 1].filter((p) => p >= 1 && p <= pages))
  const sorted = [...keep].sort((a, b) => a - b)
  return sorted.flatMap((p, i) => {
    const prev = sorted[i - 1]
    return prev !== undefined && p - prev > 1 ? (["gap", p] as const) : [p]
  })
}

const STEP = "grid size-9 place-items-center rounded-full text-muted-foreground transition-colors hover:text-foreground disabled:opacity-30 disabled:hover:text-muted-foreground"

export function Pagination({ page, pages, onChange }: { page: number; pages: number; onChange: (page: number) => void }) {
  if (pages <= 1) return null

  return (
    <nav aria-label="Pages" className="flex items-center gap-1 rounded-full border border-border bg-card p-1">
      <button className={STEP} onClick={() => onChange(page - 1)} disabled={page === 1} aria-label="Previous page">
        <HugeiconsIcon icon={ArrowLeft01Icon} size={18} />
      </button>
      {pageList(page, pages).map((p, i) =>
        p === "gap" ? (
          <span key={`gap${i}`} className="w-6 text-center text-sm text-muted-foreground">
            …
          </span>
        ) : (
          <motion.button
            key={p}
            whileTap={{ scale: 0.9 }}
            transition={springs.press}
            onClick={() => onChange(p)}
            aria-current={p === page ? "page" : undefined}
            className={cn(
              "tabular relative h-9 min-w-9 rounded-full px-2 text-sm transition-colors",
              p === page ? "text-primary-foreground" : "text-muted-foreground hover:text-foreground",
            )}
          >
            {p === page && (
              <motion.span layoutId="page-active" transition={springs.snappy} className="absolute inset-0 rounded-full bg-primary" />
            )}
            <span className="relative">{p}</span>
          </motion.button>
        ),
      )}
      <button className={STEP} onClick={() => onChange(page + 1)} disabled={page === pages} aria-label="Next page">
        <HugeiconsIcon icon={ArrowRight01Icon} size={18} />
      </button>
    </nav>
  )
}
