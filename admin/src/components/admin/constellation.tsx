"use client"

import { useReducedMotion } from "motion/react"
import { useEffect, useRef } from "react"

type Tier = "today" | "week" | "month"

const COLORS: Record<Tier, [number, number, number]> = {
  today: [52, 199, 89],
  week: [237, 234, 228],
  month: [134, 134, 139],
}

type Star = {
  tier: Tier
  r: number
  orbit: number
  angle: number
  speed: number
  wobble: number
  x: number
  y: number
  vx: number
  vy: number
}

function makeStars(counts: Record<Tier, number>): Star[] {
  const stars: Star[] = []
  for (const tier of ["today", "week", "month"] as const) {
    for (let i = 0; i < counts[tier]; i++) {
      const inner = tier === "today" ? 0.15 : tier === "week" ? 0.35 : 0.55
      stars.push({
        tier,
        r: tier === "today" ? 2.6 + Math.random() * 3.4 : 1.6 + Math.random() * 3,
        orbit: inner + Math.random() * 0.4,
        angle: Math.random() * Math.PI * 2,
        speed: (0.04 + Math.random() * 0.08) * (Math.random() < 0.5 ? -1 : 1),
        wobble: Math.random() * Math.PI * 2,
        x: 0,
        y: 0,
        vx: 0,
        vy: 0,
      })
    }
  }
  return stars
}

// Scales real counts down to a drawable number of stars while keeping the
// proportions between today, this week and the rest of the month.
function sample(today: number, week: number, month: number, max = 70) {
  const total = Math.max(month, 1)
  const scale = Math.min(1, max / total)
  return {
    today: Math.max(today > 0 ? 1 : 0, Math.round(today * scale)),
    week: Math.round(Math.max(0, week - today) * scale),
    month: Math.round(Math.max(0, month - week) * scale),
  }
}

export function Constellation({
  today,
  week,
  month,
  className,
}: {
  today: number
  week: number
  month: number
  className?: string
}) {
  const canvasRef = useRef<HTMLCanvasElement>(null)
  const reduced = useReducedMotion()

  useEffect(() => {
    const canvas = canvasRef.current
    const ctx = canvas?.getContext("2d")
    if (!canvas || !ctx) return

    const stars = makeStars(sample(today, week, month))
    const pointer = { x: -9999, y: -9999, active: false }
    const shock = { x: 0, y: 0, t: -1 }
    let w = 0
    let h = 0
    let frame = 0
    const born = performance.now()

    function resize() {
      if (!canvas || !ctx) return
      const dpr = Math.min(window.devicePixelRatio || 1, 2)
      const rect = canvas.getBoundingClientRect()
      w = rect.width
      h = rect.height
      canvas.width = w * dpr
      canvas.height = h * dpr
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
    }

    function draw(now: number) {
      if (!ctx) return
      const t = (now - born) / 1000
      // Off-centre to the upper right so the headline number keeps clear sky.
      const cx = w * 0.62
      const cy = h * 0.42
      const R = Math.min(w * 0.42, h * 0.5)
      // The big bang: every star starts at the center and eases out to its orbit.
      const birth = reduced ? 1 : 1 - Math.pow(1 - Math.min(t / 1.6, 1), 4)

      ctx.clearRect(0, 0, w, h)

      for (const s of stars) {
        const a = s.angle + (reduced ? 0 : t * s.speed)
        const breathe = reduced ? 0 : Math.sin(t * 0.8 + s.wobble) * 0.04
        const tx = cx + Math.cos(a) * R * (s.orbit + breathe) * birth
        const ty = cy + Math.sin(a) * R * (s.orbit + breathe) * 0.78 * birth

        if (s.x === 0 && s.y === 0) {
          s.x = cx
          s.y = cy
        }

        let fx = (tx - s.x) * 0.06
        let fy = (ty - s.y) * 0.06

        if (pointer.active && !reduced) {
          const dx = s.x - pointer.x
          const dy = s.y - pointer.y
          const d2 = dx * dx + dy * dy
          const reach = 110
          if (d2 < reach * reach) {
            const d = Math.sqrt(d2) || 1
            const push = (1 - d / reach) * 5.5
            fx += (dx / d) * push
            fy += (dy / d) * push
          }
        }

        if (shock.t >= 0 && !reduced) {
          const age = (now - shock.t) / 1000
          const front = age * 520
          const dx = s.x - shock.x
          const dy = s.y - shock.y
          const d = Math.sqrt(dx * dx + dy * dy) || 1
          const band = Math.abs(d - front)
          if (band < 40) {
            const kick = (1 - band / 40) * 9 * Math.max(0, 1 - age)
            fx += (dx / d) * kick
            fy += (dy / d) * kick
          }
        }

        s.vx = (s.vx + fx) * 0.82
        s.vy = (s.vy + fy) * 0.82
        s.x += s.vx
        s.y += s.vy
      }

      ctx.lineWidth = 1
      for (let i = 0; i < stars.length; i++) {
        const a = stars[i]
        if (!a) continue
        for (let j = i + 1; j < stars.length; j++) {
          const b = stars[j]
          if (!b) continue
          const dx = a.x - b.x
          const dy = a.y - b.y
          const d = Math.sqrt(dx * dx + dy * dy)
          if (d < 64) {
            ctx.strokeStyle = `rgba(237,234,228,${(1 - d / 64) * 0.12 * birth})`
            ctx.beginPath()
            ctx.moveTo(a.x, a.y)
            ctx.lineTo(b.x, b.y)
            ctx.stroke()
          }
        }
      }

      for (const s of stars) {
        const [r, g, b] = COLORS[s.tier]
        if (s.tier === "today") {
          const pulse = reduced ? 1 : 0.6 + Math.sin(t * 2.4 + s.wobble) * 0.4
          const glow = ctx.createRadialGradient(s.x, s.y, 0, s.x, s.y, s.r * 5)
          glow.addColorStop(0, `rgba(${r},${g},${b},${0.35 * pulse})`)
          glow.addColorStop(1, `rgba(${r},${g},${b},0)`)
          ctx.fillStyle = glow
          ctx.beginPath()
          ctx.arc(s.x, s.y, s.r * 5, 0, Math.PI * 2)
          ctx.fill()
        }
        ctx.fillStyle = `rgba(${r},${g},${b},${s.tier === "month" ? 0.55 : 0.95})`
        ctx.beginPath()
        ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2)
        ctx.fill()
      }

      if (shock.t >= 0) {
        const age = (now - shock.t) / 1000
        if (age < 1) {
          ctx.strokeStyle = `rgba(52,199,89,${0.35 * (1 - age)})`
          ctx.lineWidth = 1.5
          ctx.beginPath()
          ctx.arc(shock.x, shock.y, age * 520, 0, Math.PI * 2)
          ctx.stroke()
        } else {
          shock.t = -1
        }
      }

      frame = requestAnimationFrame(draw)
    }

    function move(e: PointerEvent) {
      if (!canvas) return
      const rect = canvas.getBoundingClientRect()
      pointer.x = e.clientX - rect.left
      pointer.y = e.clientY - rect.top
      pointer.active = true
    }
    function leave() {
      pointer.active = false
    }
    function click(e: PointerEvent) {
      if (!canvas) return
      const rect = canvas.getBoundingClientRect()
      shock.x = e.clientX - rect.left
      shock.y = e.clientY - rect.top
      shock.t = performance.now()
    }

    resize()
    const ro = new ResizeObserver(resize)
    ro.observe(canvas)
    canvas.addEventListener("pointermove", move)
    canvas.addEventListener("pointerleave", leave)
    canvas.addEventListener("pointerdown", click)

    // Stop drawing while the card is off screen.
    const io = new IntersectionObserver(([entry]) => {
      cancelAnimationFrame(frame)
      if (entry?.isIntersecting) frame = requestAnimationFrame(draw)
    })
    io.observe(canvas)

    return () => {
      cancelAnimationFrame(frame)
      ro.disconnect()
      io.disconnect()
      canvas.removeEventListener("pointermove", move)
      canvas.removeEventListener("pointerleave", leave)
      canvas.removeEventListener("pointerdown", click)
    }
  }, [today, week, month, reduced])

  return (
    <canvas
      ref={canvasRef}
      className={className}
      role="img"
      aria-label={`${today} devices active today, ${week} this week, ${month} this month`}
    />
  )
}
