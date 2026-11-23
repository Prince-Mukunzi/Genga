"use client"

import { ArrowExpand01Icon, ArrowShrink01Icon, RefreshIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import type { User } from "firebase/auth"
import { AnimatePresence, MotionConfig, motion, useAnimationControls } from "motion/react"
import { useEffect, useState } from "react"

import { Agent, useAgentMode } from "@/components/agent/agent"
import { AppSidebar, type PageId, pageLabel } from "@/components/admin/app-sidebar"
import { DevicesSection } from "@/components/admin/devices-section"
import { AccountsSection } from "@/components/admin/accounts-section"
import { BalancesSection } from "@/components/admin/balances-section"
import { ActivitySection } from "@/components/admin/insight-sections"
import { FeaturesSection } from "@/components/admin/features-section"
import { DetailPage } from "@/components/admin/detail-page"
import { type Inspector, InspectorContext } from "@/components/admin/inspector-context"
import { NamedSpaces } from "@/components/admin/named-spaces"
import { SocialSection } from "@/components/admin/social-section"
import { MoneySection } from "@/components/admin/money-section"
import { PhoneFacts } from "@/components/admin/phones-section"
import { OverviewPage } from "@/components/admin/overview-page"
import { springs } from "@/components/motion/springs"
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar"
import { forgetAllDetail } from "@/lib/detail"
import { type Route, hashOf, parseHash, routeKey, viewLabel } from "@/lib/route"
import type { Insights } from "@/lib/insights"
import type { Overview } from "@/lib/queries"
import { timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

function useHashRoute() {
  const [route, setRoute] = useState<Route>(() => parseHash(window.location.hash))

  useEffect(() => {
    const sync = () => {
      setRoute(parseHash(window.location.hash))
      window.scrollTo({ top: 0 })
    }
    window.addEventListener("hashchange", sync)
    window.addEventListener("popstate", sync)
    return () => {
      window.removeEventListener("hashchange", sync)
      window.removeEventListener("popstate", sync)
    }
  }, [])

  const visit = (hash: string) => {
    if (hash !== window.location.hash) window.history.pushState({ inApp: true }, "", hash)
    setRoute(parseHash(hash))
    window.scrollTo({ top: 0 })
  }

  const inspector: Inspector = {
    open: (view) => visit(hashOf(view)),
    push: (view) => visit(hashOf(view)),
    close: () => visit(`#${parseHash(window.location.hash).page}`),
  }
  return { route, go: (id: PageId) => visit(`#${id}`), inspector }
}

const SUBTITLES: Record<Exclude<PageId, "overview">, string> = {
  money: "What people record, how it gets in, and where they keep it.",
  spaces: "How people share money with family, teams and groups.",
  features: "What people use, and what they do with it.",
  devices: "Every phone with Genga, and what those phones are like.",
}

function PageBody({ page, o, i, go }: { page: PageId; o: Overview; i: Insights; go: (id: PageId) => void }) {
  switch (page) {
    case "overview":
      return <OverviewPage o={o} i={i} onSeeAll={() => go("devices")} />
    case "money":
      return (
        <>
          <ActivitySection o={o} />
          <MoneySection i={i} />
          <BalancesSection />
          <AccountsSection o={o} />
        </>
      )
    case "spaces":
      return (
        <>
          <SocialSection o={o} />
          <NamedSpaces />
        </>
      )
    case "features":
      return <FeaturesSection />
    case "devices":
      return (
        <>
          <PhoneFacts i={i} devices={o.devices} />
          <DevicesSection />
        </>
      )
  }
}

function subtitle(page: PageId, o: Overview): string {
  const n = (v: number) => v.toLocaleString("en-US")
  if (page === "overview" && o.devices === 0) return "Waiting for the first phone to report."
  if (page === "overview") return `${n(o.devices)} people have Genga · ${n(o.active7)} opened it this week`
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
  const { route, go, inspector } = useHashRoute()
  const page = route.page
  const now = useNow(30_000)
  const spin = useAnimationControls()
  const [wide, toggleWide] = useWideLayout()
  const [agentMode, setAgentMode] = useAgentMode()
  const gutter = wide ? "px-4 lg:px-6" : "px-6 lg:px-10"

  function refresh() {
    void spin.start({
      rotate: [0, 360],
      transition: { duration: 0.6, ease: [0.22, 1, 0.36, 1] },
    })
    forgetAllDetail()
    onRefresh()
  }

  return (
    <MotionConfig reducedMotion="user">
      <InspectorContext.Provider value={inspector}>
        <SidebarProvider>
          <AppSidebar active={page} onNavigate={go} user={user} onSignOut={onSignOut} />
          <SidebarInset className={cn("min-w-0 bg-background", agentMode === "panel" && "xl:mr-[400px]")}>
            <header className={`sticky top-0 z-20 flex items-center justify-between gap-3 bg-background/80 py-4 backdrop-blur-md ${gutter}`}>
              <div className="flex items-center gap-2">
                <SidebarTrigger className="size-9 rounded-full border border-border bg-card text-muted-foreground hover:text-foreground" />
                <div className="flex h-9 items-center gap-2 overflow-hidden rounded-full border border-border bg-card px-4 text-sm">
                  <span className="text-muted-foreground">Admin</span>
                  <span className="text-muted-foreground/50">/</span>
                  <AnimatePresence mode="popLayout" initial={false}>
                    <motion.button
                      key={routeKey(route)}
                      onClick={() => go(page)}
                      disabled={route.view === null}
                      initial={{ y: 14, opacity: 0, filter: "blur(4px)" }}
                      animate={{ y: 0, opacity: 1, filter: "blur(0px)" }}
                      exit={{ y: -14, opacity: 0, filter: "blur(4px)" }}
                      transition={springs.snappy}
                    >
                      {route.view ? (
                        <>
                          <span className="text-muted-foreground transition-colors hover:text-foreground">{pageLabel(page)}</span>
                          <span className="px-2 text-muted-foreground/50">/</span>
                          {viewLabel(route.view)}
                        </>
                      ) : (
                        pageLabel(page)
                      )}
                    </motion.button>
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
                  key={routeKey(route)}
                  initial={{ opacity: 0, y: 12, filter: "blur(6px)" }}
                  animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
                  exit={{ opacity: 0, y: -8, filter: "blur(6px)" }}
                  transition={{ duration: 0.28, ease: [0.22, 1, 0.36, 1] }}
                  className="flex flex-col gap-16"
                >
                  {route.view ? (
                    <DetailPage view={route.view} />
                  ) : (
                    <>
                      <div className="mt-4">
                        <h1 className="text-5xl font-medium tracking-[-0.03em]">{pageLabel(page)}</h1>
                        <p className="mt-3 text-[15px] text-muted-foreground">{subtitle(page, o)}</p>
                      </div>
                      <PageBody page={page} o={o} i={i} go={go} />
                    </>
                  )}
                </motion.div>
              </AnimatePresence>
            </div>
            <Agent ctx={{ overview: o, insights: i, go, open: inspector.open }} mode={agentMode} onMode={setAgentMode} />
          </SidebarInset>
        </SidebarProvider>
      </InspectorContext.Provider>
    </MotionConfig>
  )
}
