"use client"

import { ArrowRight01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { useEffect, useState } from "react"

import { DeviceAvatar, DeviceName } from "@/components/admin/device-parts"
import { EmptyState, GhostRows } from "@/components/admin/empty-state"
import { SectionHeader } from "@/components/admin/insight-sections"
import { useInspector } from "@/components/admin/inspector-context"
import { Reveal } from "@/components/motion/reveal"
import { springs } from "@/components/motion/springs"
import { Skeleton } from "@/components/ui/skeleton"
import { useNames } from "@/hooks/use-names"
import { fetchNewest } from "@/lib/queries"
import { type Device, brandName, timeAgo } from "@/lib/usage"

function useNewest(count: number) {
  const [devices, setDevices] = useState<Device[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  useEffect(() => {
    let live = true
    fetchNewest(count).then(
      (d) => live && setDevices(d),
      (e: unknown) => live && setError(e instanceof Error ? e.message : "Couldn't load new devices."),
    )
    return () => {
      live = false
    }
  }, [count])
  return { devices, error }
}

export function NewestDevices({ onSeeAll }: { onSeeAll: () => void }) {
  const { devices, error } = useNewest(5)
  const names = useNames(devices?.map((d) => d.id) ?? [])
  const { open } = useInspector()

  return (
    <Reveal>
      <SectionHeader title="Newest devices" hint="The last five phones to install Genga. Click one to see their accounts.">
        <motion.button
          whileTap={{ scale: 0.95 }}
          transition={springs.press}
          onClick={onSeeAll}
          className="flex h-9 items-center gap-1.5 rounded-full border border-border bg-card px-4 text-sm text-muted-foreground transition-colors hover:text-foreground"
        >
          See all devices
          <HugeiconsIcon icon={ArrowRight01Icon} size={16} />
        </motion.button>
      </SectionHeader>
      {error && <p className="rounded-2xl border border-genga-red/30 bg-genga-red/10 px-4 py-3 text-sm text-genga-red">{error}</p>}
      {devices?.length === 0 ? (
        <EmptyState title="No phones yet" text="The newest installs show up here as soon as they report." className="py-2">
          <GhostRows rows={5} />
        </EmptyState>
      ) : (
        <ul className="divide-y divide-border rounded-[22px] border border-border bg-card">
          {devices === null
            ? Array.from({ length: 5 }, (_, k) => (
                <li key={k} className="px-5 py-3.5">
                  <Skeleton className="h-9 rounded-xl bg-genga-elevated" />
                </li>
              ))
            : devices.map((d, k) => (
                <motion.li
                  key={d.id}
                  tabIndex={0}
                  onClick={() => open({ kind: "person", id: d.id })}
                  onKeyDown={(e) => (e.key === "Enter" || e.key === " ") && (e.preventDefault(), open({ kind: "person", id: d.id }))}
                  initial={{ opacity: 0, y: 8 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ ...springs.snappy, delay: k * 0.05 }}
                  className="grid cursor-pointer grid-cols-[minmax(0,1.4fr)_1fr_1fr] items-center gap-4 px-5 py-3.5 text-sm outline-none transition-colors first:rounded-t-[22px] last:rounded-b-[22px] hover:bg-genga-elevated/40 focus-visible:bg-genga-elevated/40 sm:grid-cols-[minmax(0,1.4fr)_1fr_1fr_1fr]"
                >
                  <span className="flex min-w-0 items-center gap-3">
                    <DeviceAvatar device={d} />
                    <DeviceName device={d} name={names[d.id]} />
                  </span>
                  <span className="text-muted-foreground">Joined {timeAgo(d.firstSeen).toLowerCase()}</span>
                  <span className="hidden truncate sm:block">{d.accounts > 0 ? brandName(d.mainBrand) : "No account yet"}</span>
                  <span className="tabular text-right text-muted-foreground">
                    {d.transactions.toLocaleString("en-US")} {d.transactions === 1 ? "transaction" : "transactions"}
                  </span>
                </motion.li>
              ))}
        </ul>
      )}
    </Reveal>
  )
}
