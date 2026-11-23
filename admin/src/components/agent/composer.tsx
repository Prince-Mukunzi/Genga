"use client"

import { ArrowUp02Icon, Cancel01Icon, StopIcon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { type ReactNode, forwardRef, useEffect, useImperativeHandle, useMemo, useRef, useState } from "react"

import { NAV } from "@/components/admin/app-sidebar"
import { springs } from "@/components/motion/springs"
import type { Mention } from "@/hooks/use-agent"
import { TOOLS, TOOL_NAMES, type ToolName } from "@/lib/agent/catalog"
import { type Detail, fetchAllDetail } from "@/lib/detail"
import { shortId } from "@/lib/usage"
import { cn } from "@/lib/utils"

type Option = { key: string; label: string; hint: string; pick: () => void }
type Trigger = { char: "@" | "/"; query: string; start: number }

const MAX_OPTIONS = 7

function findTrigger(text: string, caret: number): Trigger | null {
  const m = /(?:^|\s)([@/])([^\s@/]*)$/.exec(text.slice(0, caret))
  if (!m?.[1]) return null
  const query = m[2] ?? ""
  const start = caret - query.length - 1
  if (m[1] === "/" && text.slice(0, start).trim() !== "") return null
  return { char: m[1] === "@" ? "@" : "/", query, start }
}

function mentionables(details: Detail[]) {
  const pages = NAV.flatMap((g) => g.items).map((p) => ({ label: p.label, hint: "Page", token: `page:${p.id}` }))
  const people = details.map((d) => ({ label: d.userName, hint: `Person · ${shortId(d.id)}`, token: `person:${d.id}` }))
  const shared = details.flatMap((d) => [
    ...d.spaces.filter((s) => s.type !== "personal").map((s) => ({ label: s.name, hint: `Space · ${d.userName}`, token: `space:${d.id}/${s.name}` })),
    ...d.savingsGroups.map((g) => ({ label: g.name, hint: `Group · ${d.userName}`, token: `group:${d.id}/${g.name}` })),
  ])
  return [...people, ...shared, ...pages]
}

export type ComposerHandle = { focus: () => void }

export const Composer = forwardRef<
  ComposerHandle,
  {
    busy: boolean
    onSend: (text: string, mentions: Mention[], force: ToolName | null) => void
    onStop: () => void
    onFocus?: () => void
    onEscape?: () => void
    actions?: ReactNode
    className?: string
  }
>(function Composer({ busy, onSend, onStop, onFocus, onEscape, actions, className }, ref) {
  const [text, setText] = useState("")
  const [caret, setCaret] = useState(0)
  const [force, setForce] = useState<ToolName | null>(null)
  const [mentions, setMentions] = useState<Mention[]>([])
  const [details, setDetails] = useState<Detail[] | null>(null)
  const [index, setIndex] = useState(0)
  const [dismissed, setDismissed] = useState<number | null>(null)
  const area = useRef<HTMLTextAreaElement>(null)

  useImperativeHandle(ref, () => ({ focus: () => area.current?.focus() }), [])

  const trigger = findTrigger(text, caret)
  const open = trigger !== null && dismissed !== trigger.start

  useEffect(() => {
    if (open && trigger.char === "@" && details === null) fetchAllDetail().then(setDetails, () => setDetails([]))
  }, [open, trigger?.char, details])

  useEffect(() => {
    const el = area.current
    if (!el) return
    el.style.height = "auto"
    if (text) el.style.height = `${Math.min(el.scrollHeight, 160)}px`
  }, [text])

  function replaceToken(insert: string) {
    if (!trigger) return
    const next = text.slice(0, trigger.start) + insert + text.slice(caret)
    const pos = trigger.start + insert.length
    setText(next)
    setCaret(pos)
    requestAnimationFrame(() => area.current?.setSelectionRange(pos, pos))
  }

  const all = useMemo(() => mentionables(details ?? []), [details])

  function buildOptions(): Option[] {
    if (!open || !trigger) return []
    const q = trigger.query.toLowerCase()
    if (trigger.char === "/") {
      return TOOL_NAMES.filter((n) => n.includes(q) || TOOLS[n].label.toLowerCase().includes(q))
        .slice(0, MAX_OPTIONS + 3)
        .map((n) => ({
          key: n,
          label: `/${TOOLS[n].label}`,
          hint: TOOLS[n].hint,
          pick: () => {
            setForce(n)
            replaceToken("")
          },
        }))
    }
    return all
      .filter((m) => m.label.toLowerCase().includes(q))
      .slice(0, MAX_OPTIONS)
      .map((m) => ({
        key: m.token,
        label: `@${m.label}`,
        hint: m.hint,
        pick: () => {
          const label = `@${m.label}`
          setMentions((ms) => [...ms.filter((x) => x.label !== label), { label, token: `${label}(${m.token})` }])
          replaceToken(`${label} `)
        },
      }))
  }

  const options = buildOptions()

  const active = Math.min(index, Math.max(0, options.length - 1))

  function submit() {
    if (busy || !text.trim()) return
    onSend(text, mentions.filter((m) => text.includes(m.label)), force)
    setText("")
    setCaret(0)
    setMentions([])
    setForce(null)
  }

  function onKeyDown(e: React.KeyboardEvent<HTMLTextAreaElement>) {
    if (open && options.length > 0) {
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault()
        const step = e.key === "ArrowDown" ? 1 : -1
        setIndex((active + step + options.length) % options.length)
        return
      }
      if (e.key === "Enter" || e.key === "Tab") {
        e.preventDefault()
        options[active]?.pick()
        setIndex(0)
        return
      }
      if (e.key === "Escape") {
        e.preventDefault()
        setDismissed(trigger?.start ?? null)
        return
      }
    }
    if (e.key === "Escape") onEscape?.()
    if (e.key === "Backspace" && text === "" && force) setForce(null)
    if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
      e.preventDefault()
      submit()
    }
  }

  return (
    <div className={cn("relative", className)}>
      <AnimatePresence>
        {open && options.length > 0 && (
          <motion.ul
            initial={{ opacity: 0, y: 6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 6 }}
            transition={springs.snappy}
            role="listbox"
            className="absolute inset-x-0 bottom-full z-10 mb-2 overflow-hidden rounded-2xl border border-border bg-popover p-1.5 shadow-2xl"
          >
            {options.map((o, i) => (
              <li key={o.key} role="option" aria-selected={i === active}>
                <button
                  onMouseDown={(e) => e.preventDefault()}
                  onMouseEnter={() => setIndex(i)}
                  onClick={() => {
                    o.pick()
                    setIndex(0)
                  }}
                  className={cn(
                    "flex w-full items-baseline justify-between gap-4 rounded-xl px-3 py-2 text-left text-sm",
                    i === active && "bg-genga-elevated",
                  )}
                >
                  <span className="truncate">{o.label}</span>
                  <span className="shrink-0 truncate text-xs text-muted-foreground">{o.hint}</span>
                </button>
              </li>
            ))}
          </motion.ul>
        )}
      </AnimatePresence>

      <div className="flex items-end gap-1.5 rounded-[22px] border border-border bg-popover/95 p-1.5 pl-2 shadow-2xl backdrop-blur-xl">
        {force && (
          <button
            onClick={() => setForce(null)}
            className="mb-1 flex h-7 shrink-0 items-center gap-1 rounded-full bg-genga-brand/15 pr-2 pl-2.5 text-xs font-medium text-genga-brand"
            title="Remove tool"
          >
            /{TOOLS[force].label}
            <HugeiconsIcon icon={Cancel01Icon} size={12} />
          </button>
        )}
        <textarea
          ref={area}
          value={text}
          rows={1}
          onFocus={onFocus}
          onChange={(e) => {
            setText(e.target.value)
            setCaret(e.target.selectionStart)
            setIndex(0)
          }}
          onSelect={(e) => setCaret(e.currentTarget.selectionStart)}
          onKeyDown={onKeyDown}
          placeholder={force ? "Add details" : "Ask anything · @ to mention · / for tools"}
          className="min-h-9 flex-1 resize-none bg-transparent px-1.5 py-2 text-sm leading-5 outline-none placeholder:text-muted-foreground"
        />
        {actions}
        <motion.button
          whileTap={{ scale: 0.92 }}
          transition={springs.press}
          onClick={busy ? onStop : submit}
          disabled={!busy && !text.trim()}
          aria-label={busy ? "Stop" : "Send"}
          className="grid size-9 shrink-0 place-items-center rounded-full bg-primary text-primary-foreground transition-opacity disabled:opacity-30"
        >
          <HugeiconsIcon icon={busy ? StopIcon : ArrowUp02Icon} size={16} />
        </motion.button>
      </div>
    </div>
  )
})
