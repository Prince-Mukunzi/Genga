"use client"

import { useEffect, useState } from "react"

import { DeviceAvatar } from "@/components/admin/device-parts"
import { Sheet, SheetContent, SheetDescription, SheetTitle } from "@/components/ui/sheet"
import { Skeleton } from "@/components/ui/skeleton"
import { type Detail, fetchDetail, rwf } from "@/lib/detail"
import { type Device, brandName, shortId, timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

function Block({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section>
      <h3 className="mb-2 text-xs tracking-wide text-muted-foreground uppercase">{title}</h3>
      <div className="divide-y divide-border rounded-2xl border border-border bg-card">{children}</div>
    </section>
  )
}

function Line({ left, sub, right, tone }: { left: string; sub?: string; right: string; tone?: "red" }) {
  return (
    <div className="flex items-center justify-between gap-4 px-4 py-3">
      <div className="min-w-0">
        <p className="truncate">{left}</p>
        {sub && <p className="truncate text-xs text-muted-foreground">{sub}</p>}
      </div>
      <p className={cn("tabular shrink-0", tone === "red" && "text-genga-red")}>{right}</p>
    </div>
  )
}

function Body({ device, detail }: { device: Device; detail: Detail }) {
  const shared = detail.spaces.filter((s) => s.type !== "personal")
  const open = detail.debts.filter((d) => !d.settled)

  return (
    <div className="flex flex-col gap-6">
      <div>
        <p className="text-xs text-muted-foreground">Across every account</p>
        <p className="mt-1 text-4xl font-medium tracking-tight">{rwf(detail.totalBalance)}</p>
        <p className="mt-1 text-xs text-muted-foreground">
          Joined {timeAgo(device.firstSeen).toLowerCase()} · last opened {timeAgo(device.lastSeen).toLowerCase()} ·{" "}
          {device.transactions.toLocaleString("en-US")} transactions
        </p>
      </div>

      <Block title="Accounts">
        {detail.accounts.map((a, k) => (
          <Line
            key={k}
            left={a.name}
            sub={`${brandName(a.brand)}${a.primary ? " · main" : ""}`}
            right={`${Math.round(a.balance).toLocaleString("en-US")} ${a.currency}`}
            {...(a.balance < 0 ? { tone: "red" as const } : {})}
          />
        ))}
      </Block>

      {shared.length > 0 && (
        <Block title="Shared spaces">
          {shared.map((s, k) => (
            <Line
              key={k}
              left={s.name}
              sub={`${s.type === "family" ? "Family" : "Team"} · ${s.members.map((m) => m.name).join(", ")}`}
              right={`${s.transactions30d} in 30 days`}
            />
          ))}
        </Block>
      )}

      {detail.savingsGroups.length > 0 && (
        <Block title="Savings groups">
          {detail.savingsGroups.map((g, k) => (
            <Line key={k} left={g.name} sub={`${g.members.length} members · ${g.frequency}`} right={rwf(g.contribution)} />
          ))}
        </Block>
      )}

      {open.length > 0 && (
        <Block title="Open debts">
          {open.map((d, k) => (
            <Line
              key={k}
              left={d.person}
              sub={d.direction === "lent" ? "Lent to" : "Borrowed from"}
              right={rwf(d.amount)}
              {...(d.direction === "borrowed" ? { tone: "red" as const } : {})}
            />
          ))}
        </Block>
      )}
    </div>
  )
}

export function PersonSheet({ device, onClose }: { device: Device | null; onClose: () => void }) {
  const [state, setState] = useState<{ id: string; detail: Detail | null } | null>(null)

  useEffect(() => {
    if (!device) return
    let live = true
    fetchDetail(device.id).then(
      (detail) => live && setState({ id: device.id, detail }),
      () => live && setState({ id: device.id, detail: null }),
    )
    return () => {
      live = false
    }
  }, [device])

  const loaded = device && state?.id === device.id ? state : null

  return (
    <Sheet open={device !== null} onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="w-full overflow-y-auto border-border p-6 sm:max-w-md">
        {device && (
          <>
            <div className="flex items-center gap-3 pr-8">
              <DeviceAvatar device={device} size={44} />
              <div className="min-w-0">
                <SheetTitle className="truncate text-lg font-medium">{loaded?.detail?.userName ?? shortId(device.id)}</SheetTitle>
                <SheetDescription className="text-xs">
                  {device.platform === "ios" ? "iPhone" : "Android"} · v{device.appVersion} · {shortId(device.id)}
                </SheetDescription>
              </div>
            </div>
            {!loaded ? (
              <div className="flex flex-col gap-3">
                <Skeleton className="h-16 rounded-2xl bg-card" />
                <Skeleton className="h-40 rounded-2xl bg-card" />
              </div>
            ) : loaded.detail ? (
              <Body device={device} detail={loaded.detail} />
            ) : (
              <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">
                This phone shares counts only. Names and balances appear once it updates the app and agrees to share them.
              </p>
            )}
          </>
        )}
      </SheetContent>
    </Sheet>
  )
}
