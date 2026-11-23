"use client"

import {
  Analytics01Icon,
  ArrowDataTransferHorizontalIcon,
  Logout01Icon,
  SmartPhone01Icon,
  SparklesIcon,
  UserGroupIcon,
  UserMultipleIcon,
  Wallet01Icon,
} from "@hugeicons/core-free-icons"
import { HugeiconsIcon, type IconSvgElement } from "@hugeicons/react"
import type { User } from "firebase/auth"
import { motion } from "motion/react"

import { springs } from "@/components/motion/springs"
import {
  Sidebar,
  SidebarContent,
  SidebarFooter,
  SidebarGroup,
  SidebarGroupLabel,
  SidebarHeader,
  SidebarMenu,
  SidebarMenuItem,
} from "@/components/ui/sidebar"
import { cn } from "@/lib/utils"

export type SectionId = "users" | "accounts" | "activity" | "spaces" | "features" | "devices"

type Item = { id: SectionId; label: string; icon: IconSvgElement }

export const NAV: { group: string; items: Item[] }[] = [
  {
    group: "Insights",
    items: [
      { id: "users", label: "Users", icon: UserMultipleIcon },
      { id: "accounts", label: "Accounts", icon: Wallet01Icon },
      { id: "activity", label: "Activity", icon: ArrowDataTransferHorizontalIcon },
    ],
  },
  { group: "Social", items: [{ id: "spaces", label: "Spaces and groups", icon: UserGroupIcon }] },
  {
    group: "Product",
    items: [
      { id: "features", label: "Features", icon: SparklesIcon },
      { id: "devices", label: "Devices", icon: SmartPhone01Icon },
    ],
  },
]

export function sectionLabel(id: SectionId): string {
  return NAV.flatMap((g) => g.items).find((i) => i.id === id)?.label ?? ""
}

export function GengaMark({ className }: { className?: string }) {
  return (
    <span className={cn("grid size-9 place-items-center rounded-full bg-genga-green text-background", className)}>
      <HugeiconsIcon icon={Analytics01Icon} size={18} strokeWidth={2} />
    </span>
  )
}

export function AppSidebar({
  active,
  onNavigate,
  user,
  onSignOut,
}: {
  active: SectionId
  onNavigate: (id: SectionId) => void
  user: User
  onSignOut: () => void
}) {
  return (
    <Sidebar className="border-r border-sidebar-border">
      <SidebarHeader className="px-4 pt-5 pb-2">
        <div className="flex items-center gap-3">
          <GengaMark />
          <div className="leading-tight">
            <p className="text-[15px] font-medium text-foreground">Genga</p>
            <p className="text-xs text-muted-foreground">Admin</p>
          </div>
        </div>
      </SidebarHeader>

      <SidebarContent className="px-2">
        {NAV.map((g) => (
          <SidebarGroup key={g.group}>
            <SidebarGroupLabel className="text-[11px] tracking-wide text-muted-foreground uppercase">{g.group}</SidebarGroupLabel>
            <SidebarMenu>
              {g.items.map((item) => {
                const on = item.id === active
                return (
                  <SidebarMenuItem key={item.id}>
                    <motion.button
                      onClick={() => onNavigate(item.id)}
                      whileHover="hover"
                      whileTap={{ scale: 0.97 }}
                      className={cn(
                        "relative flex h-10 w-full items-center gap-3 rounded-xl px-3 text-sm transition-colors",
                        on ? "text-foreground" : "text-sidebar-foreground hover:text-foreground",
                      )}
                    >
                      {on && (
                        <motion.span
                          layoutId="nav-active"
                          transition={springs.snappy}
                          className="absolute inset-0 rounded-xl bg-sidebar-accent shadow-[inset_0_1px_0_rgb(255_255_255/5%)]"
                        />
                      )}
                      <motion.span
                        className="relative"
                        variants={{ hover: { rotate: [0, -12, 10, 0], scale: 1.12 } }}
                        transition={{ duration: 0.4 }}
                      >
                        <HugeiconsIcon icon={item.icon} size={20} strokeWidth={1.7} />
                      </motion.span>
                      <span className="relative">{item.label}</span>
                    </motion.button>
                  </SidebarMenuItem>
                )
              })}
            </SidebarMenu>
          </SidebarGroup>
        ))}
      </SidebarContent>

      <SidebarFooter className="p-3">
        <div className="flex items-center gap-3 rounded-2xl border border-sidebar-border bg-card p-3">
          <div className="min-w-0 flex-1">
            <p className="truncate text-sm text-foreground">{user.displayName ?? "Admin"}</p>
            <p className="truncate text-xs text-muted-foreground">{user.email}</p>
          </div>
          <button
            onClick={onSignOut}
            aria-label="Sign out"
            className="grid size-8 place-items-center rounded-full text-muted-foreground transition-colors hover:bg-genga-elevated hover:text-foreground"
          >
            <HugeiconsIcon icon={Logout01Icon} size={18} />
          </button>
        </div>
      </SidebarFooter>
    </Sidebar>
  )
}
