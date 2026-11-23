"use client"

import { ArrowRight01Icon, SentIcon } from "@hugeicons/core-free-icons"
import type { IconSvgElement } from "@hugeicons/react"
import { HugeiconsIcon } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { springs } from "@/components/motion/springs"
import { cn } from "@/lib/utils"

export function Faces({ names, max = 4 }: { names: string[]; max?: number }) {
  return (
    <span className="flex -space-x-2">
      {names.slice(0, max).map((n, k) => (
        <span
          key={k}
          title={n}
          className="grid size-7 place-items-center rounded-full border-2 border-card bg-genga-elevated text-[11px] font-medium text-foreground"
        >
          {n.slice(0, 1).toUpperCase()}
        </span>
      ))}
      {names.length > max && (
        <span className="grid size-7 place-items-center rounded-full border-2 border-card bg-genga-faint text-[11px]">+{names.length - max}</span>
      )}
    </span>
  )
}

export function Block({ title, children, className }: { title?: string; children: React.ReactNode; className?: string }) {
  return (
    <section className={className}>
      {title && <h3 className="mb-2 px-1 text-xs text-muted-foreground">{title}</h3>}
      <div className="divide-y divide-border rounded-2xl border border-border bg-card">{children}</div>
    </section>
  )
}

export function Line({
  left,
  sub,
  right,
  tone,
  onClick,
  lead,
}: {
  left: string
  sub?: string
  right?: string
  tone?: "red" | "green"
  onClick?: () => void
  lead?: React.ReactNode
}) {
  const body = (
    <>
      {lead}
      <div className="min-w-0 flex-1">
        <p className="truncate">{left}</p>
        {sub && <p className="truncate text-xs text-muted-foreground">{sub}</p>}
      </div>
      {right && <p className={cn("tabular shrink-0", tone === "red" && "text-genga-red", tone === "green" && "text-genga-green")}>{right}</p>}
      {onClick && <HugeiconsIcon icon={ArrowRight01Icon} size={16} className="shrink-0 text-muted-foreground" />}
    </>
  )
  const base = "flex w-full items-center gap-3 px-4 py-3 text-left text-sm"
  return onClick ? (
    <button onClick={onClick} className={cn(base, "transition-colors first:rounded-t-2xl last:rounded-b-2xl hover:bg-genga-elevated/50")}>
      {body}
    </button>
  ) : (
    <div className={base}>{body}</div>
  )
}

export function Facts({ items, wide }: { items: { label: string; value: string }[]; wide?: boolean }) {
  return (
    <dl className={cn("grid grid-cols-2 gap-px overflow-hidden rounded-2xl border border-border bg-border", wide && "sm:grid-cols-4")}>
      {items.map((f) => (
        <div key={f.label} className="bg-card px-4 py-3">
          <dt className="text-xs text-muted-foreground">{f.label}</dt>
          <dd className="tabular mt-1 truncate text-[15px]">{f.value}</dd>
        </div>
      ))}
    </dl>
  )
}

export type Action = {
  id: string
  label: string
  icon: IconSvgElement
  onClick: () => void
  tone?: "red"
  active?: boolean
}

export function ActionBar({ actions, wrap }: { actions: Action[]; wrap?: boolean }) {
  return (
    <div className={cn("grid gap-2", wrap ? "grid-cols-3 gap-y-4" : "auto-cols-fr grid-flow-col")}>
      {actions.map((a) => (
        <motion.button
          key={a.id}
          whileTap={{ scale: 0.94 }}
          transition={springs.press}
          onClick={a.onClick}
          className="group flex flex-col items-center gap-1.5 text-xs text-muted-foreground"
        >
          <span
            className={cn(
              "grid size-11 place-items-center rounded-full border transition-colors",
              a.active
                ? "border-transparent bg-primary text-primary-foreground"
                : a.tone === "red"
                  ? "border-genga-red/30 bg-genga-red/10 text-genga-red group-hover:bg-genga-red/20"
                  : "border-border bg-card text-foreground group-hover:bg-genga-elevated",
            )}
          >
            <HugeiconsIcon icon={a.icon} size={18} strokeWidth={1.8} />
          </span>
          <span className={cn("transition-colors group-hover:text-foreground", a.tone === "red" && "text-genga-red/80")}>{a.label}</span>
        </motion.button>
      ))}
    </div>
  )
}

export function Reveal({ open, children }: { open: boolean; children: React.ReactNode }) {
  return (
    <AnimatePresence initial={false}>
      {open && (
        <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} exit={{ opacity: 0, y: -6 }} transition={springs.snappy}>
          {children}
        </motion.div>
      )}
    </AnimatePresence>
  )
}

const field =
  "w-full rounded-xl border border-border bg-genga-elevated/40 px-3.5 py-2.5 text-sm outline-none transition-colors placeholder:text-muted-foreground focus:border-genga-faint"

export function Composer({ to, onSend, onCancel }: { to: string; onSend: (title: string, body: string) => Promise<void>; onCancel: () => void }) {
  const [title, setTitle] = useState("")
  const [body, setBody] = useState("")
  const [busy, setBusy] = useState(false)
  const ready = title.trim() !== "" && body.trim() !== "" && !busy

  const send = async () => {
    setBusy(true)
    try {
      await onSend(title.trim(), body.trim())
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="flex flex-col gap-2 rounded-2xl border border-border bg-card p-3">
      <p className="px-1 text-xs text-muted-foreground">Shows as a notification on {to}&apos;s phone the next time they open Genga.</p>
      <input value={title} onChange={(e) => setTitle(e.target.value)} placeholder="Title" maxLength={60} className={field} />
      <textarea
        value={body}
        onChange={(e) => setBody(e.target.value)}
        placeholder="Message"
        rows={3}
        maxLength={240}
        className={cn(field, "resize-none")}
      />
      <div className="flex justify-end gap-2">
        <button onClick={onCancel} className="h-9 rounded-full px-4 text-sm text-muted-foreground transition-colors hover:text-foreground">
          Cancel
        </button>
        <motion.button
          whileTap={{ scale: 0.95 }}
          transition={springs.press}
          disabled={!ready}
          onClick={() => void send()}
          className="flex h-9 items-center gap-1.5 rounded-full bg-primary px-4 text-sm font-medium text-primary-foreground transition-opacity disabled:opacity-40"
        >
          <HugeiconsIcon icon={SentIcon} size={16} />
          {busy ? "Sending" : "Send"}
        </motion.button>
      </div>
    </div>
  )
}

export function Confirm({
  text,
  action,
  onConfirm,
  onCancel,
}: {
  text: string
  action: string
  onConfirm: () => Promise<void>
  onCancel: () => void
}) {
  const [busy, setBusy] = useState(false)
  return (
    <div className="flex flex-col gap-3 rounded-2xl border border-genga-red/30 bg-genga-red/10 p-4">
      <p className="text-sm text-pretty">{text}</p>
      <div className="flex justify-end gap-2">
        <button onClick={onCancel} className="h-9 rounded-full px-4 text-sm text-muted-foreground transition-colors hover:text-foreground">
          Keep it
        </button>
        <motion.button
          whileTap={{ scale: 0.95 }}
          transition={springs.press}
          disabled={busy}
          onClick={() => {
            setBusy(true)
            void onConfirm().finally(() => setBusy(false))
          }}
          className="h-9 rounded-full bg-genga-red px-4 text-sm font-medium text-white transition-opacity disabled:opacity-50"
        >
          {busy ? "Working" : action}
        </motion.button>
      </div>
    </div>
  )
}

export function useFlash() {
  const [flash, setFlash] = useState<{ text: string; tone: "ok" | "error"; key: number } | null>(null)
  const show = (text: string, tone: "ok" | "error" = "ok") => {
    const key = Date.now()
    setFlash({ text, tone, key })
    setTimeout(() => setFlash((f) => (f?.key === key ? null : f)), 2600)
  }
  const node = (
    <AnimatePresence>
      {flash && (
        <motion.p
          key={flash.key}
          initial={{ opacity: 0, y: 6 }}
          animate={{ opacity: 1, y: 0 }}
          exit={{ opacity: 0 }}
          transition={springs.snappy}
          className={cn(
            "rounded-xl px-3.5 py-2 text-sm",
            flash.tone === "ok" ? "bg-genga-green/10 text-genga-green" : "bg-genga-red/10 text-genga-red",
          )}
        >
          {flash.text}
        </motion.p>
      )}
    </AnimatePresence>
  )
  return { show, node }
}

export const errorText = (e: unknown) => (e instanceof Error ? e.message : "Something went wrong.")

export function RailLayout({ rail, children }: { rail: React.ReactNode; children: React.ReactNode }) {
  return (
    <div className="grid gap-10 lg:grid-cols-[300px_minmax(0,1fr)] lg:gap-12">
      <aside className="flex flex-col gap-5 lg:sticky lg:top-24 lg:self-start">{rail}</aside>
      <div className="flex min-w-0 flex-col gap-10">{children}</div>
    </div>
  )
}

export function PageSection({ title, hint, children }: { title: string; hint?: string; children: React.ReactNode }) {
  return (
    <section>
      <div className="mb-4 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
        <h2 className="text-base font-medium">{title}</h2>
        {hint && <p className="text-xs text-muted-foreground">{hint}</p>}
      </div>
      {children}
    </section>
  )
}

export function RailList({
  title,
  items,
  more,
  children,
}: {
  title?: string
  items: { label: string; value: string }[]
  more?: { label: string; value: string }[]
  children?: React.ReactNode
}) {
  const [open, setOpen] = useState(false)
  const shown = open && more ? [...items, ...more] : items
  return (
    <section className="border-t border-border pt-4">
      {title && <h3 className="mb-3 text-xs text-muted-foreground">{title}</h3>}
      <dl className="flex flex-col gap-2.5 text-sm">
        {shown.map((f) => (
          <div key={f.label} className="flex items-baseline justify-between gap-4">
            <dt className="text-muted-foreground">{f.label}</dt>
            <dd className="tabular truncate text-right">{f.value}</dd>
          </div>
        ))}
      </dl>
      {more && more.length > 0 && (
        <button onClick={() => setOpen((o) => !o)} className="mt-3 text-xs text-muted-foreground transition-colors hover:text-foreground">
          {open ? "Fewer details" : `${more.length} more details`}
        </button>
      )}
      {children}
    </section>
  )
}

export function Headline({
  label,
  value,
  note,
  stats,
}: {
  label: string
  value: string
  note?: React.ReactNode
  stats: { label: string; value: string }[]
}) {
  return (
    <div className="flex flex-col gap-7 border-b border-border pb-8">
      <div>
        <p className="text-sm text-muted-foreground">{label}</p>
        <p className="tabular mt-1 text-4xl font-medium tracking-tight">{value}</p>
        {note && <div className="mt-1.5 text-sm text-muted-foreground">{note}</div>}
      </div>
      {stats.length > 0 && (
        <dl className="grid grid-cols-2 gap-x-8 gap-y-5 sm:grid-cols-4">
          {stats.map((s) => (
            <div key={s.label} className="min-w-0">
              <dt className="text-xs text-muted-foreground">{s.label}</dt>
              <dd className="tabular mt-1 truncate text-lg">{s.value}</dd>
            </div>
          ))}
        </dl>
      )}
    </div>
  )
}
