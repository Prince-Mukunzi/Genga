"use client"

import { ArrowExpand01Icon, ArrowShrink01Icon, RefreshIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import type { User } from "firebase/auth"
import { AnimatePresence, MotionConfig, motion, useAnimationControls } from "motion/react"
import { useEffect, useState } from "react"

import { AppSidebar, NAV, type SectionId, sectionLabel } from "@/components/admin/app-sidebar"
import { DevicesSection } from "@/components/admin/devices-section"
import { AccountsSection } from "@/components/admin/accounts-section"
import { ActivitySection, FeaturesSection } from "@/components/admin/insight-sections"
import { SocialSection } from "@/components/admin/social-section"
import { FirstStepsSection } from "@/components/admin/first-steps-section"
import { GrowthSection } from "@/components/admin/growth-section"
import { HabitsSection } from "@/components/admin/habits-section"
import { MilestoneSection } from "@/components/admin/milestone-section"
import { MoneySection } from "@/components/admin/money-section"
import { PhonesSection } from "@/components/admin/phones-section"
import { HeroActive, MomoTile, PlatformTile, SpaceBubbles } from "@/components/admin/overview-cards"
import { Reveal } from "@/components/motion/reveal"
import { springs } from "@/components/motion/springs"
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar"
import type { Insights } from "@/lib/insights"
import type { Overview } from "@/lib/queries"
import { timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

const IDS = NAV.flatMap((g) => g.items.map((i) => i.id))

function useScrollSpy(): [SectionId, (id: SectionId) => void] {
  const [active, setActive] = useState<SectionId>("users")

  useEffect(() => {
    const io = new IntersectionObserver(
      (entries) => {
        const visible = entries.filter((e) => e.isIntersecting).sort((a, b) => a.boundingClientRect.top - b.boundingClientRect.top)
        const id = visible[0]?.target.id
        if (id && (IDS as string[]).includes(id)) setActive(id as SectionId)
      },
      { rootMargin: "-20% 0px -65% 0px" },
    )
    for (const id of IDS) {
      const el = document.getElementById(id)
      if (el) io.observe(el)
    }
    return () => io.disconnect()
  }, [])

  const go = (id: SectionId) => {
    setActive(id)
    document.getElementById(id)?.scrollIntoView({ behavior: "smooth", block: "start" })
  }
  return [active, go]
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
  const [active, go] = useScrollSpy()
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
        <AppSidebar active={active} onNavigate={go} user={user} onSignOut={onSignOut} />
        <SidebarInset className="min-w-0 bg-background">
          <header className={`sticky top-0 z-20 flex items-center justify-between gap-3 bg-background/80 py-4 backdrop-blur-md ${gutter}`}>
            <div className="flex items-center gap-2">
              <SidebarTrigger className="size-9 rounded-full border border-border bg-card text-muted-foreground hover:text-foreground" />
              <div className="flex h-9 items-center gap-2 overflow-hidden rounded-full border border-border bg-card px-4 text-sm">
                <span className="text-muted-foreground">Admin</span>
                <span className="text-muted-foreground/50">/</span>
                <AnimatePresence mode="popLayout" initial={false}>
                  <motion.span
                    key={active}
                    initial={{ y: 14, opacity: 0, filter: "blur(4px)" }}
                    animate={{ y: 0, opacity: 1, filter: "blur(0px)" }}
                    exit={{ y: -14, opacity: 0, filter: "blur(4px)" }}
                    transition={springs.snappy}
                  >
                    {sectionLabel(active)}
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

          <div className={`mx-auto flex w-full flex-col gap-16 pb-24 ${gutter} ${wide ? "max-w-none" : "max-w-[1280px]"}`}>
            <section id="users" className="scroll-mt-24">
              <Reveal>
                <h1 className="mt-4 text-5xl font-medium tracking-[-0.03em]">Users</h1>
                <p className="mt-3 text-[15px] text-muted-foreground">
                  {o.devices.toLocaleString("en-US")} devices · {o.active7.toLocaleString("en-US")} active this week ·{" "}
                  {Math.round((o.ios / Math.max(o.devices, 1)) * 100)}% on iOS
                </p>
              </Reveal>
              <Reveal delay={0.1} className="mt-10">
                <div className="mb-4 flex items-baseline gap-3">
                  <h2 className="text-lg font-medium">Overview</h2>
                  <span className="text-sm text-muted-foreground">
                    {new Date().toLocaleDateString("en-US", {
                      month: "short",
                      year: "numeric",
                    })}{" "}
                    vs last month
                  </span>
                </div>
                <div className="grid gap-3 lg:grid-cols-[1.7fr_1fr_1fr] lg:grid-rows-2">
                  <HeroActive o={o} />
                  <SpaceBubbles o={o} />
                  <PlatformTile o={o} />
                  <MomoTile o={o} />
                </div>
              </Reveal>
            </section>

            <section id="growth" className="scroll-mt-24">
              <GrowthSection i={i} />
            </section>
            <section id="first-steps" className="scroll-mt-24">
              <FirstStepsSection i={i} />
            </section>
            <section id="accounts" className="scroll-mt-24">
              <AccountsSection o={o} />
            </section>
            <section id="activity" className="scroll-mt-24">
              <ActivitySection o={o} />
            </section>
            <section id="money" className="scroll-mt-24">
              <MoneySection i={i} />
            </section>
            <section id="spaces" className="scroll-mt-24">
              <SocialSection o={o} />
            </section>
            <section id="features" className="scroll-mt-24">
              <FeaturesSection o={o} />
            </section>
            <section id="habits" className="scroll-mt-24">
              <HabitsSection i={i} />
            </section>
            <section id="phones" className="scroll-mt-24">
              <PhonesSection i={i} />
            </section>
            <div id="devices" className="scroll-mt-24">
              <DevicesSection total={o.devices} />
            </div>
            <section id="milestone" className="scroll-mt-24">
              <MilestoneSection o={o} />
            </section>
          </div>
        </SidebarInset>
      </SidebarProvider>
    </MotionConfig>
  )
}
