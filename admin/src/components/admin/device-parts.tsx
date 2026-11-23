"use client"

import { AndroidIcon, Apple01Icon, Copy01Icon, MoreHorizontalIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"

import { springs } from "@/components/motion/springs"
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu"
import { type Device, type DeviceStatus, shortId, spaceKindOf, statusOf } from "@/lib/usage"
import { cn } from "@/lib/utils"

const ORB = ["var(--genga-brand)", "var(--genga-brand-2)", "var(--genga-neutral)", "var(--genga-faint)", "var(--muted-foreground)"]

function hash(s: string): number {
  let h = 2166136261
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619)
  return h >>> 0
}

// A face for an anonymous device: two colours and an angle from its id, so
// the same device always looks the same and no two neighbours look alike.
export function DeviceAvatar({ device, size = 36 }: { device: Device; size?: number }) {
  const h = hash(device.id)
  const a = ORB[h % ORB.length]
  const b = ORB[(h >>> 8) % ORB.length]
  const angle = (h >>> 16) % 360

  return (
    <motion.span
      layoutId={`${device.id}-avatar`}
      transition={springs.layout}
      className="relative grid shrink-0 place-items-center rounded-full ring-1 ring-white/10"
      style={{ width: size, height: size, background: `conic-gradient(from ${angle}deg, ${a}, ${b}, ${a})` }}
    >
      <span className="grid size-[62%] place-items-center rounded-full bg-background/85 text-foreground">
        <HugeiconsIcon icon={device.platform === "ios" ? Apple01Icon : AndroidIcon} size={size * 0.32} strokeWidth={1.8} />
      </span>
    </motion.span>
  )
}

export function DeviceName({ device, name }: { device: Device; name?: string | undefined }) {
  return (
    <motion.span layoutId={`${device.id}-name`} transition={springs.layout} className="flex min-w-0 flex-col">
      {name ? (
        <span className="truncate text-sm">{name}</span>
      ) : (
        <span className="truncate font-mono text-sm tracking-tight">{shortId(device.id)}</span>
      )}
      <span className="truncate text-xs text-muted-foreground">
        {device.platform === "ios" ? "iOS" : "Android"} · v{device.appVersion}
      </span>
    </motion.span>
  )
}

const STATUS: Record<DeviceStatus, { label: string; dot: string }> = {
  active: { label: "Active", dot: "bg-genga-brand" },
  new: { label: "New", dot: "bg-genga-brand-2" },
  idle: { label: "Idle", dot: "bg-genga-neutral/70" },
  dormant: { label: "Dormant", dot: "bg-genga-faint" },
}

export function DeviceStatusLabel({ device }: { device: Device }) {
  const s = STATUS[statusOf(device)]
  return (
    <motion.span
      layoutId={`${device.id}-status`}
      transition={springs.layout}
      className={cn("flex items-center gap-2 text-sm", statusOf(device) === "dormant" && "text-muted-foreground")}
    >
      <span className={cn("size-1.5 rounded-full", s.dot)} />
      {s.label}
    </motion.span>
  )
}

export function SpaceBadge({ device }: { device: Device }) {
  const kind = spaceKindOf(device)
  return (
    <motion.span
      layoutId={`${device.id}-space`}
      transition={springs.layout}
      className={cn(
        "inline-flex w-fit items-center rounded-full px-2.5 py-1 text-xs capitalize",
        kind === "team" ? "bg-genga-neutral text-genga-neutral-ink" : "bg-genga-elevated text-foreground",
      )}
    >
      {kind}
    </motion.span>
  )
}

export function UsageBar({ device, max, className }: { device: Device; max: number; className?: string }) {
  const share = max > 0 ? device.transactions30d / max : 0
  return (
    <motion.span
      layoutId={`${device.id}-usage`}
      transition={springs.layout}
      className={cn("block h-1 overflow-hidden rounded-full bg-genga-elevated", className)}
    >
      <motion.span
        className={cn("block h-full origin-left rounded-full", share > 0.05 ? "bg-genga-neutral" : "bg-genga-faint")}
        initial={{ scaleX: 0 }}
        animate={{ scaleX: Math.max(share, 0.02) }}
        transition={{ ...springs.roll, delay: 0.15 }}
      />
    </motion.span>
  )
}

export function DeviceMenu({ device }: { device: Device }) {
  return (
    <DropdownMenu>
      <DropdownMenuTrigger
        aria-label="Device actions"
        className="grid size-8 place-items-center rounded-full text-muted-foreground transition-colors hover:bg-genga-elevated hover:text-foreground"
      >
        <HugeiconsIcon icon={MoreHorizontalIcon} size={18} />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" className="w-44">
        <DropdownMenuItem onClick={() => void navigator.clipboard.writeText(device.id)}>
          <HugeiconsIcon icon={Copy01Icon} size={16} />
          Copy device ID
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  )
}
