"use client"

import { motion } from "motion/react"

import { springs } from "@/components/motion/springs"
import { cn } from "@/lib/utils"

const DIGITS = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]

export function compact(value: number): string {
  if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1).replace(/\.0$/, "")}m`
  if (value >= 10_000) return `${Math.round(value / 1000)}k`
  return value.toLocaleString("en-US", { maximumFractionDigits: 1 })
}

// Each digit is its own reel, keyed from the right so a change from 99 to
// 100 rolls the units instead of re-mounting the whole number.
export function RollingNumber({
  value,
  format = (v) => v.toLocaleString("en-US", { maximumFractionDigits: 1 }),
  className,
  delay = 0,
}: {
  value: number
  format?: (v: number) => string
  className?: string
  delay?: number
}) {
  const chars = format(value).split("")

  return (
    <span className={cn("tabular inline-flex leading-none", className)} aria-label={format(value)}>
      {chars.map((char, i) => {
        const fromRight = chars.length - i
        const digit = DIGITS.indexOf(char)
        if (digit === -1) {
          return (
            <span key={`s${fromRight}`} aria-hidden className="-my-[0.1em] h-[1.2em] leading-[1.2]">
              {char}
            </span>
          )
        }
        return (
          <span key={`d${fromRight}`} aria-hidden className="relative -my-[0.1em] inline-block h-[1.2em] overflow-hidden leading-[1.2]">
            <span className="invisible">0</span>
            <motion.span
              className="absolute inset-x-0 top-0 flex flex-col leading-[1.2]"
              initial={{ y: "0%" }}
              animate={{ y: `${-digit * 10}%` }}
              transition={{ ...springs.roll, delay: delay + i * 0.06 }}
            >
              {DIGITS.map((d) => (
                <span key={d} className="block h-[1.2em] leading-[1.2]">
                  {d}
                </span>
              ))}
            </motion.span>
          </span>
        )
      })}
    </span>
  )
}
