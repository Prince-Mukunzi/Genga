"use client"

import { type ComponentProps, type PointerEvent, useRef } from "react"

import { cn } from "@/lib/utils"

// Writes the pointer position into CSS variables so the glow follows the
// cursor without a React render per mouse move.
export function Spotlight({ className, onPointerMove, ...props }: ComponentProps<"div">) {
  const ref = useRef<HTMLDivElement>(null)

  function track(e: PointerEvent<HTMLDivElement>) {
    const el = ref.current
    if (el) {
      const r = el.getBoundingClientRect()
      el.style.setProperty("--x", `${e.clientX - r.left}px`)
      el.style.setProperty("--y", `${e.clientY - r.top}px`)
    }
    onPointerMove?.(e)
  }

  return <div ref={ref} onPointerMove={track} className={cn("spotlight", className)} {...props} />
}
