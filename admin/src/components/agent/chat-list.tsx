"use client"

import { Delete02Icon, Search01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { useMemo, useState } from "react"

import type { Chat } from "@/hooks/use-agent"
import { timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

const DAY = 86_400_000

function groupOf(updatedAt: number, now: number): string {
  const startOfToday = new Date(now).setHours(0, 0, 0, 0)
  if (updatedAt >= startOfToday) return "Today"
  if (updatedAt >= startOfToday - DAY) return "Yesterday"
  if (updatedAt >= startOfToday - 7 * DAY) return "Previous 7 days"
  return "Earlier"
}

// Plain text of what was said, so search finds chats by their content too.
function textOf(chat: Chat): string[] {
  return chat.messages.flatMap((m) => {
    if (m.role === "user") return [m.display ?? m.content]
    if (m.role === "assistant" && m.content) return [m.content.replace(/\[([^\]]+)\]\([^)]*\)/g, "$1").replace(/[*`]/g, "")]
    return []
  })
}

type Hit = { chat: Chat; snippet: string | null }

function search(chats: Chat[], query: string): Hit[] {
  const q = query.trim().toLowerCase()
  if (!q) return chats.map((chat) => ({ chat, snippet: null }))
  return chats.flatMap((chat): Hit[] => {
    if (chat.title.toLowerCase().includes(q)) return [{ chat, snippet: null }]
    const line = textOf(chat).find((t) => t.toLowerCase().includes(q))
    if (!line) return []
    const at = line.toLowerCase().indexOf(q)
    const start = Math.max(0, at - 24)
    return [{ chat, snippet: `${start > 0 ? "…" : ""}${line.slice(start, at + q.length + 48).replace(/\s+/g, " ")}` }]
  })
}

function Highlight({ text, query }: { text: string; query: string }) {
  const q = query.trim()
  const at = q ? text.toLowerCase().indexOf(q.toLowerCase()) : -1
  if (at < 0) return <>{text}</>
  return (
    <>
      {text.slice(0, at)}
      <mark className="rounded-sm bg-genga-brand/25 text-foreground">{text.slice(at, at + q.length)}</mark>
      {text.slice(at + q.length)}
    </>
  )
}

export function ChatList({
  chats,
  activeId,
  onSelect,
  onDelete,
  onClose,
}: {
  chats: Chat[]
  activeId: string | null
  onSelect: (id: string) => void
  onDelete: (id: string) => void
  onClose: () => void
}) {
  const [query, setQuery] = useState("")
  const [index, setIndex] = useState(0)
  const hits = useMemo(() => search(chats, query), [chats, query])
  const [now] = useState(() => Date.now())
  const active = Math.min(index, Math.max(0, hits.length - 1))

  function onKeyDown(e: React.KeyboardEvent<HTMLInputElement>) {
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault()
      if (hits.length) setIndex((active + (e.key === "ArrowDown" ? 1 : -1) + hits.length) % hits.length)
    } else if (e.key === "Enter") {
      const hit = hits[active]
      if (hit) onSelect(hit.chat.id)
    } else if (e.key === "Escape") {
      e.preventDefault()
      onClose()
    }
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col gap-3">
      <label className="flex h-10 shrink-0 items-center gap-2 rounded-full border border-border bg-card px-3.5 text-muted-foreground focus-within:text-foreground">
        <HugeiconsIcon icon={Search01Icon} size={15} />
        <input
          autoFocus
          value={query}
          onChange={(e) => {
            setQuery(e.target.value)
            setIndex(0)
          }}
          onKeyDown={onKeyDown}
          placeholder="Search chats"
          className="flex-1 bg-transparent text-sm text-foreground outline-none placeholder:text-muted-foreground"
        />
      </label>

      <div className="-mx-2 min-h-0 flex-1 overflow-y-auto">
        {hits.length === 0 && (
          <p className="px-2 py-6 text-center text-sm text-muted-foreground">{chats.length ? "No chats match" : "No chats yet"}</p>
        )}
        {hits.map((hit, i) => {
          const group = groupOf(hit.chat.updatedAt, now)
          const prev = hits[i - 1]
          const showGroup = !prev || groupOf(prev.chat.updatedAt, now) !== group
          return (
            <div key={hit.chat.id}>
              {showGroup && <p className="px-3 pt-3 pb-1 text-xs text-muted-foreground">{group}</p>}
              <div
                role="button"
                tabIndex={-1}
                onClick={() => onSelect(hit.chat.id)}
                onMouseEnter={() => setIndex(i)}
                className={cn("group flex cursor-pointer items-start gap-3 rounded-xl px-3 py-2", i === active && "bg-genga-elevated")}
              >
                <div className="min-w-0 flex-1">
                  <p className={cn("truncate text-sm", hit.chat.id === activeId && "font-medium")}>
                    <Highlight text={hit.chat.title || "Untitled"} query={query} />
                  </p>
                  {hit.snippet && (
                    <p className="truncate text-xs text-muted-foreground">
                      <Highlight text={hit.snippet} query={query} />
                    </p>
                  )}
                </div>
                <span className="shrink-0 pt-0.5 text-xs text-muted-foreground group-hover:hidden">{timeAgo(new Date(hit.chat.updatedAt), now)}</span>
                <button
                  aria-label="Delete chat"
                  title="Delete chat"
                  onClick={(e) => {
                    e.stopPropagation()
                    onDelete(hit.chat.id)
                  }}
                  className="hidden shrink-0 pt-0.5 text-muted-foreground hover:text-genga-red group-hover:block"
                >
                  <HugeiconsIcon icon={Delete02Icon} size={15} />
                </button>
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}
