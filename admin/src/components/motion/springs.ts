import type { Transition } from "motion/react"

export const springs = {
  press: { type: "spring", stiffness: 700, damping: 40 },
  snappy: { type: "spring", stiffness: 500, damping: 38 },
  layout: { type: "spring", stiffness: 380, damping: 34, mass: 0.9 },
  bouncy: { type: "spring", stiffness: 260, damping: 16 },
  roll: { type: "spring", stiffness: 120, damping: 20, mass: 0.8 },
  draw: { duration: 1.1, ease: [0.22, 1, 0.36, 1] },
} satisfies Record<string, Transition>
