export type Period = { kind: "all" } | { kind: "range"; from: Date; to: Date }

export const ALL_TIME: Period = { kind: "all" }

export const startOfDay = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate())
export const addDays = (d: Date, n: number) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)
export const sameDay = (a: Date, b: Date) => startOfDay(a).getTime() === startOfDay(b).getTime()

export function monthPeriod(monthsAgo: number, now = new Date()): Period {
  return {
    kind: "range",
    from: new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1),
    to: new Date(now.getFullYear(), now.getMonth() - monthsAgo + 1, 1),
  }
}

export const monthName = (monthsAgo: number, now = new Date()) =>
  new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1).toLocaleDateString("en-US", { month: "short" })

const fmt = (d: Date, year: boolean) =>
  d.toLocaleDateString("en-US", { day: "numeric", month: "short", ...(year ? { year: "numeric" } : {}) })

export function periodLabel(p: Period, now = new Date()): string {
  if (p.kind === "all") return "all time"
  const last = addDays(p.to, -1)
  const wholeMonth = p.from.getDate() === 1 && p.to.getDate() === 1 && p.to.getMonth() === (p.from.getMonth() + 1) % 12
  if (wholeMonth) {
    const thisYear = p.from.getFullYear() === now.getFullYear()
    return p.from.toLocaleDateString("en-US", { month: "long", ...(thisYear ? {} : { year: "numeric" }) })
  }
  if (sameDay(p.from, last)) return fmt(p.from, p.from.getFullYear() !== now.getFullYear())
  const sameYear = p.from.getFullYear() === last.getFullYear()
  return `${fmt(p.from, !sameYear)} to ${fmt(last, last.getFullYear() !== now.getFullYear() || !sameYear)}`
}

export function samePeriod(a: Period, b: Period): boolean {
  if (a.kind === "all" || b.kind === "all") return a.kind === b.kind
  return a.from.getTime() === b.from.getTime() && a.to.getTime() === b.to.getTime()
}

export function periodPhrase(p: Period): string {
  const label = periodLabel(p)
  if (p.kind === "all") return label
  if (label.includes(" to ")) return `between ${label.replace(" to ", " and ")}`
  return sameDay(p.from, addDays(p.to, -1)) ? `on ${label}` : `in ${label}`
}
