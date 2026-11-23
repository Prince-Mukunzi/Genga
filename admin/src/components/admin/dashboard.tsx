"use client"

import { RefreshIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import type { User } from "firebase/auth"
import { AnimatePresence, MotionConfig, motion, useAnimationControls } from "motion/react"
import { useEffect, useState } from "react"

import { AppSidebar, NAV, type SectionId, sectionLabel } from "@/components/admin/app-sidebar"
import { DevicesSection } from "@/components/admin/devices-section"
import { AccountsSection } from "@/components/admin/accounts-section"
import { ActivitySection, FeaturesSection } from "@/components/admin/insight-sections"
import { SocialSection } from "@/components/admin/social-section"
import { MilestoneSection } from "@/components/admin/milestone-section"
import { HeroActive, MomoTile, NewUsersTile, SpaceBubbles } from "@/components/admin/overview-cards"
import { Reveal } from "@/components/motion/reveal"
import { springs } from "@/components/motion/springs"
import { SidebarInset, SidebarProvider, SidebarTrigger } from "@/components/ui/sidebar"
import type { Overview } from "@/lib/queries"
import { timeAgo } from "@/lib/usage"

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

export function Dashboard({
  user,
  overview: o,
  refreshedAt,
  onRefresh,
  onSignOut,
}: {
  user: User
  overview: Overview
  refreshedAt: Date
  onRefresh: () => void
  onSignOut: () => void
}) {
  const [active, go] = useScrollSpy()
  const now = useNow(30_000)
  const spin = useAnimationControls()

  function refresh() {
    void spin.start({ rotate: [0, 360], transition: { duration: 0.6, ease: [0.22, 1, 0.36, 1] } })
    onRefresh()
  }

  return (
    <MotionConfig reducedMotion="user">
      <SidebarProvider>
        <AppSidebar active={active} onNavigate={go} user={user} onSignOut={onSignOut} />
        <SidebarInset className="min-w-0 bg-background">
          <header className="sticky top-0 z-20 flex items-center justify-between gap-3 bg-background/80 px-6 py-4 backdrop-blur-md lg:px-10">
            <div className="flex items-center gap-2">
              <SidebarTrigger className="md:hidden" />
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
            <button
              onClick={refresh}
              className="flex h-9 items-center gap-2 rounded-full border border-border bg-card px-3.5 text-sm text-muted-foreground transition-colors hover:text-foreground"
            >
              <motion.span animate={spin}>
                <HugeiconsIcon icon={RefreshIcon} size={16} />
              </motion.span>
              Synced {timeAgo(refreshedAt, now).toLowerCase()}
            </button>
          </header>

          <div className="mx-auto flex w-full max-w-[1280px] flex-col gap-16 px-6 pb-24 lg:px-10">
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
                    {new Date().toLocaleDateString("en-US", { month: "short", year: "numeric" })} vs last month
                  </span>
                </div>
                <div className="grid gap-3 lg:grid-cols-[1.7fr_1fr_1fr] lg:grid-rows-2">
                  <HeroActive o={o} />
                  <SpaceBubbles o={o} />
                  <NewUsersTile o={o} />
                  <MomoTile o={o} />
                </div>
              </Reveal>
            </section>

            <section id="accounts" className="scroll-mt-24">
              <AccountsSection o={o} />
            </section>
            <section id="activity" className="scroll-mt-24">
              <ActivitySection o={o} />
            </section>
            <section id="spaces" className="scroll-mt-24">
              <SocialSection o={o} />
            </section>
            <section id="features" className="scroll-mt-24">
              <FeaturesSection o={o} />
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
