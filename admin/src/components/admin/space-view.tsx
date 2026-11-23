"use client"

import { Copy01Icon, Download04Icon, Message01Icon, PiggyBankIcon, RefreshIcon, UserGroupIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { useEffect, useState } from "react"

import { type InspectorView, useInspector } from "@/components/admin/inspector-context"
import { ActionBar, Block, Composer, Facts, Line, Reveal, errorText, useFlash } from "@/components/admin/sheet-parts"
import { SheetDescription, SheetTitle } from "@/components/ui/sheet"
import { Skeleton } from "@/components/ui/skeleton"
import { downloadJson, requestRefresh, sendMessage } from "@/lib/actions"
import { type Detail, type SavingsGroup, type Space, fetchAllDetail, rwf } from "@/lib/detail"
import { timeAgo } from "@/lib/usage"

type View = Extract<InspectorView, { kind: "space" | "group" }>

type Found = { owner: Detail; space: Space; group: null } | { owner: Detail; space: null; group: SavingsGroup }

function find(all: Detail[], view: View): { found: Found | null; others: Detail[] } {
  const owner = all.find((d) => d.id === view.ownerId)
  if (!owner) return { found: null, others: [] }
  if (view.kind === "space") {
    const space = owner.spaces.find((s) => s.name === view.name)
    const names = new Set(space?.members.map((m) => m.name))
    const others = all.filter((d) => d.id !== owner.id && names.has(d.userName) && d.spaces.some((s) => s.name === view.name))
    return { found: space ? { owner, space, group: null } : null, others }
  }
  const group = owner.savingsGroups.find((g) => g.name === view.name)
  const names = new Set(group?.members.map((m) => m.name))
  const others = all.filter((d) => d.id !== owner.id && names.has(d.userName) && d.savingsGroups.some((g) => g.name === view.name))
  return { found: group ? { owner, space: null, group } : null, others }
}

function useFound(view: View) {
  const [all, setAll] = useState<Detail[] | null>(null)
  const [error, setError] = useState<string | null>(null)
  useEffect(() => {
    let live = true
    fetchAllDetail().then(
      (d) => live && setAll(d),
      (e: unknown) => live && setError(errorText(e)),
    )
    return () => {
      live = false
    }
  }, [])
  return { result: all ? find(all, view) : null, error }
}

function SpaceBody({ owner, space, others }: { owner: Detail; space: Space; others: Detail[] }) {
  const { push } = useInspector()
  return (
    <>
      <div>
        <p className="text-xs text-muted-foreground">Spent in the last 30 days</p>
        <p className="tabular mt-1 text-4xl font-medium tracking-tight">{rwf(space.spent30d)}</p>
        <p className="mt-1 text-sm text-muted-foreground">
          {rwf(space.income30d)} came in across {space.transactions30d} transactions
        </p>
      </div>
      <Facts
        items={[
          { label: "Kind", value: space.type === "family" ? "Family" : "Team" },
          { label: "Started", value: timeAgo(space.createdAt) },
          { label: "People", value: String(space.members.length) },
          { label: "Accounts in it", value: String(owner.accounts.filter((a) => a.space === space.name).length) },
        ]}
      />
      <Block title="People">
        {space.members.map((m, k) => (
          <Line
            key={k}
            left={m.name}
            {...(m.name === owner.userName
              ? { sub: "Made this space, on the phone you are viewing", onClick: () => push({ kind: "person", id: owner.id }) }
              : {})}
            right={m.role === "admin" ? "Admin" : m.role === "child" ? "Child" : "Member"}
          />
        ))}
      </Block>
      {owner.accounts.some((a) => a.space === space.name) && (
        <Block title="Accounts in this space">
          {owner.accounts
            .filter((a) => a.space === space.name)
            .map((a, k) => (
              <Line key={k} left={a.name} right={`${Math.round(a.balance).toLocaleString("en-US")} ${a.currency}`} />
            ))}
        </Block>
      )}
      <OtherPhones others={others} />
    </>
  )
}

function GroupBody({ owner, group, others }: { owner: Detail; group: SavingsGroup; others: Detail[] }) {
  const { push } = useInspector()
  const pot = group.contribution * group.members.length
  return (
    <>
      <div>
        <p className="text-xs text-muted-foreground">Each round&apos;s pot</p>
        <p className="tabular mt-1 text-4xl font-medium tracking-tight">{rwf(pot)}</p>
        <p className="mt-1 text-sm text-muted-foreground">
          {group.members.length} people paying {rwf(group.contribution)} {group.frequency === "weekly" ? "every week" : "every month"}
        </p>
      </div>
      <Facts
        items={[
          { label: "Payments recorded", value: String(group.payments) },
          { label: "Paid in so far", value: rwf(group.payments * group.contribution) },
        ]}
      />
      <Block title="Members">
        {group.members.map((m, k) => (
          <Line
            key={k}
            left={m.name}
            {...(m.me ? { sub: "Keeps this group in Genga", onClick: () => push({ kind: "person", id: owner.id }) } : {})}
          />
        ))}
      </Block>
      <OtherPhones others={others} />
    </>
  )
}

function OtherPhones({ others }: { others: Detail[] }) {
  const { push } = useInspector()
  if (others.length === 0) return null
  return (
    <Block title="Members with Genga">
      {others.map((d) => (
        <Line key={d.id} left={d.userName} sub={rwf(d.totalBalance)} onClick={() => push({ kind: "person", id: d.id })} />
      ))}
    </Block>
  )
}

export function SpaceView({ view }: { view: View }) {
  const { result, error } = useFound(view)
  const [composing, setComposing] = useState(false)
  const flash = useFlash()

  if (error) return <p className="rounded-2xl border border-genga-red/30 bg-genga-red/10 p-4 text-sm text-genga-red">{error}</p>
  if (!result) {
    return (
      <div className="flex flex-col gap-4">
        <SheetTitle className="sr-only">Loading</SheetTitle>
        <Skeleton className="h-12 w-2/3 rounded-2xl bg-card" />
        <Skeleton className="h-64 rounded-2xl bg-card" />
      </div>
    )
  }
  if (!result.found) {
    return (
      <>
        <SheetTitle className="text-xl font-medium">{view.name}</SheetTitle>
        <p className="rounded-2xl border border-border bg-card p-4 text-sm text-muted-foreground">This is gone from the latest report.</p>
      </>
    )
  }

  const { owner, space, group } = result.found
  const run = async (work: () => Promise<void>, ok: string) => {
    try {
      await work()
      flash.show(ok)
      setComposing(false)
    } catch (e) {
      flash.show(errorText(e), "error")
    }
  }
  const kind = space ? (space.type === "family" ? "Family space" : "Team space") : "Savings group"

  return (
    <>
      <div className="flex items-center gap-3 pr-8">
        <span className="grid size-12 shrink-0 place-items-center rounded-2xl bg-genga-elevated text-foreground">
          <HugeiconsIcon icon={space ? UserGroupIcon : PiggyBankIcon} size={22} strokeWidth={1.8} />
        </span>
        <div className="min-w-0">
          <SheetTitle className="truncate text-xl font-medium">{view.name}</SheetTitle>
          <SheetDescription className="text-xs">
            {kind} · {space ? "made" : "kept"} by {owner.userName}
          </SheetDescription>
        </div>
      </div>

      <ActionBar
        actions={[
          { id: "message", label: `Message ${owner.userName.split(" ")[0]}`, icon: Message01Icon, onClick: () => setComposing((c) => !c), active: composing },
          {
            id: "refresh",
            label: "Refresh",
            icon: RefreshIcon,
            onClick: () => void run(() => requestRefresh(owner.id), `Asked ${owner.userName}'s phone for a fresh report.`),
          },
          {
            id: "copy",
            label: "Copy",
            icon: Copy01Icon,
            onClick: () => {
              const members = (space?.members ?? group?.members ?? []).map((m) => m.name).join(", ")
              void navigator.clipboard.writeText(`${view.name} (${kind}): ${members}`).then(() => flash.show("Copied the name and members."))
            },
          },
          {
            id: "export",
            label: "Export",
            icon: Download04Icon,
            onClick: () => {
              downloadJson(`genga-${view.name.toLowerCase().replace(/\s+/g, "-")}`, { owner: { id: owner.id, name: owner.userName }, space, group })
              flash.show("Downloaded.")
            },
          },
        ]}
      />

      {flash.node}

      <Reveal open={composing}>
        <Composer
          to={owner.userName}
          onCancel={() => setComposing(false)}
          onSend={(t, b) => run(() => sendMessage(owner.id, t, b), `Message queued for ${owner.userName}.`)}
        />
      </Reveal>

      {space ? (
        <SpaceBody owner={owner} space={space} others={result.others} />
      ) : group ? (
        <GroupBody owner={owner} group={group} others={result.others} />
      ) : null}
    </>
  )
}
