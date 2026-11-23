"use client"

import { ArrowExpand01Icon, ArrowShrink01Icon, RefreshIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import type { User } from "firebase/auth"
import { AnimatePresence, MotionConfig, motion, useAnimationControls } from "motion/react"
import { useEffect, useState } from "react"

import { AppSidebar, PAGE_IDS, type PageId, pageLabel } from "@/components/admin/app-sidebar"
import { DevicesSection } from "@/components/admin/devices-section"
import { AccountsSection } from "@/components/admin/accounts-section"
import { ActivitySection, FeaturesSection } from "@/components/admin/insight-sections"
import { SocialSection } from "@/components/admin/social-section"
import { FirstStepsSection } from "@/components/admin/first-steps-section"
import { GrowthSection } from "@/components/admin/growth-section"
import { HabitsSection } from "@/components/admin/habits-section"
import { MoneySection } from "@/components/admin/money-section"
import { PhonesSection } from "@/components/admin/phones-section"
import { OverviewPage } from "@/components/admin/overview-page"
import { springs } from "@/components/motion/springs"
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar"
import type { Insights } from "@/lib/insights"
import type { Overview } from "@/lib/queries"
import { timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

function useHashPage(): [PageId, (id: PageId) => void] {
  const read = (): PageId => {
    const id = window.location.hash.slice(1)
    return (PAGE_IDS as string[]).includes(id) ? (id as PageId) : "overview"
  }
  const [page, setPage] = useState<PageId>(read)

  useEffect(() => {
    const sync = () => {
      setPage(read())
      window.scrollTo({ top: 0 })
    }
    window.addEventListener("hashchange", sync)
    return () => window.removeEventListener("hashchange", sync)
  }, [])

  const go = (id: PageId) => {
    if (id !== page) window.history.pushState(null, "", `#${id}`)
    setPage(id)
    window.scrollTo({ top: 0 })
  }
  return [page, go]
}

const SUBTITLES: Record<Exclude<PageId, "overview" | "devices">, string> = {
  growth: "Who joins, who comes back, and where new people stall.",
  money: "What people record, how it gets in, and where it is kept.",
  spaces: "How people share money with family, teams and groups.",
  features: "What gets used, and whether it keeps getting used.",
  phones: "What to support and translate.",
}

function PageBody({ page, o, i }: { page: PageId; o: Overview; i: Insights }) {
  switch (page) {
    case "overview":
      return <OverviewPage o={o} />
    case "growth":
      return (
        <>
          <GrowthSection i={i} />
          <FirstStepsSection i={i} />
        </>
      )
    case "money":
      return (
        <>
          <ActivitySection o={o} />
          <MoneySection i={i} />
          <AccountsSection o={o} />
        </>
      )
    case "spaces":
      return <SocialSection o={o} />
    case "features":
      return (
        <>
          <FeaturesSection o={o} />
          <HabitsSection i={i} />
        </>
      )
    case "phones":
      return <PhonesSection i={i} />
    case "devices":
      return <DevicesSection />
  }
}

function subtitle(page: PageId, o: Overview): string {
  const n = (v: number) => v.toLocaleString("en-US")
  if (page === "overview") return `${n(o.devices)} devices · ${n(o.active7)} active this week · ${Math.round((o.ios / Math.max(o.devices, 1)) * 100)}% on iOS`
  if (page === "devices") return `${n(o.devices)} devices, most recently seen first.`
  return SUBTITLES[page]
}

function useNow(intervalMs: number) {
  const [now, setNow] = useState(() => Date.now())
  useEffect(() => {
    const t = setInterval(() => setNow(Date.now()), intervalMs)
    return () => clearInterval(t)
  }, [intervalMs])
  return now
}

const WIDE_KEY = "genga-admin-wide"

function useWideLayout(): [boolean, () => void] {
  const [wide, setWide] = useState(() => {
    try {
      return localStorage.getItem(WIDE_KEY) === "1"
    } catch {
      return false
    }
  })
  const toggle = () =>
    setWide((w) => {
      try {
        localStorage.setItem(WIDE_KEY, w ? "0" : "1")
      } catch {}
      return !w
    })
  return [wide, toggle]
}

const CHIP =
  "flex h-9 items-center gap-2 rounded-full border border-border bg-card px-3.5 text-sm text-muted-foreground transition-colors hover:text-foreground"

export function Dashboard({
  user,
  overview: o,
  insights: i,
  refreshedAt,
  onRefresh,
  onSignOut,
}: {
  user: User
  overview: Overview
  insights: Insights
  refreshedAt: Date
  onRefresh: () => void
  onSignOut: () => void
}) {
  const [page, go] = useHashPage()
  const now = useNow(30_000)
  const spin = useAnimationControls()
  const [wide, toggleWide] = useWideLayout()
  const gutter = wide ? "px-4 lg:px-6" : "px-6 lg:px-10"

  function refresh() {
    void spin.start({
      rotate: [0, 360],
      transition: { duration: 0.6, ease: [0.22, 1, 0.36, 1] },
    })
    onRefresh()
  }

  return (
    <MotionConfig reducedMotion="user">
      <SidebarProvider>
        <AppSidebar active={page} onNavigate={go} user={user} onSignOut={onSignOut} />
        <SidebarInset className="min-w-0 bg-background">
          <header className={`sticky top-0 z-20 flex items-center justify-between gap-3 bg-background/80 py-4 backdrop-blur-md ${gutter}`}>
            <div className="flex items-center gap-2">
              <SidebarTrigger className="size-9 rounded-full border border-border bg-card text-muted-foreground hover:text-foreground" />
              <div className="flex h-9 items-center gap-2 overflow-hidden rounded-full border border-border bg-card px-4 text-sm">
                <span className="text-muted-foreground">Admin</span>
                <span className="text-muted-foreground/50">/</span>
                <AnimatePresence mode="popLayout" initial={false}>
                  <motion.span
                    key={page}
                    initial={{ y: 14, opacity: 0, filter: "blur(4px)" }}
                    animate={{ y: 0, opacity: 1, filter: "blur(0px)" }}
                    exit={{ y: -14, opacity: 0, filter: "blur(4px)" }}
                    transition={springs.snappy}
                  >
                    {pageLabel(page)}
                  </motion.span>
                </AnimatePresence>
              </div>
            </div>
            <div className="flex items-center gap-2">
              <button
                onClick={toggleWide}
                aria-pressed={wide}
                aria-label={wide ? "Narrow layout" : "Wide layout"}
                title={wide ? "Narrow layout" : "Wide layout"}
                className={cn(CHIP, "w-9 shrink-0 justify-center px-0")}
              >
                <HugeiconsIcon icon={wide ? ArrowShrink01Icon : ArrowExpand01Icon} size={16} />
              </button>
              <button onClick={refresh} className={CHIP}>
                <motion.span animate={spin}>
                  <HugeiconsIcon icon={RefreshIcon} size={16} />
                </motion.span>
                Synced {timeAgo(refreshedAt, now).toLowerCase()}
              </button>
            </div>
          </header>

          <div className={`mx-auto w-full pb-24 ${gutter} ${wide ? "max-w-none" : "max-w-[1280px]"}`}>
            <AnimatePresence mode="wait" initial={false}>
              <motion.div
                key={page}
                initial={{ opacity: 0, y: 12, filter: "blur(6px)" }}
                animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
                exit={{ opacity: 0, y: -8, filter: "blur(6px)" }}
                transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
                className="flex flex-col gap-16"
              >
                <div className="mt-4">
                  <h1 className="text-5xl font-medium tracking-[-0.03em]">{pageLabel(page)}</h1>
                  <p className="mt-3 text-[15px] text-muted-foreground">{subtitle(page, o)}</p>
                </div>
                <PageBody page={page} o={o} i={i} />
              </motion.div>
            </AnimatePresence>
          </div>
        </SidebarInset>
      </SidebarProvider>
    </MotionConfig>
  )
}
