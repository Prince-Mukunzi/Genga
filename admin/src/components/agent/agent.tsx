"use client"

import { ArrowDown01Icon, Clock01Icon, Delete02Icon, LayoutBottomIcon, PlusSignIcon, SidebarRight01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon, type IconSvgElement } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { useRef, useState } from "react"

import { Composer, type ComposerHandle } from "@/components/agent/composer"
import { Messages } from "@/components/agent/messages"
import { springs } from "@/components/motion/springs"
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu"
import { useAgent } from "@/hooks/use-agent"
import type { ToolContext } from "@/lib/agent/run-tool"
import { timeAgo } from "@/lib/usage"
import { cn } from "@/lib/utils"

export type AgentMode = "dock" | "panel"

const MODE_KEY = "genga-admin-agent-mode"

export function useAgentMode(): [AgentMode, (m: AgentMode) => void] {
  const [mode, setMode] = useState<AgentMode>(() => {
    try {
      return localStorage.getItem(MODE_KEY) === "panel" ? "panel" : "dock"
    } catch {
      return "dock"
    }
  })
  const set = (m: AgentMode) => {
    setMode(m)
    try {
      localStorage.setItem(MODE_KEY, m)
    } catch {}
  }
  return [mode, set]
}

const ICON_BUTTON =
  "grid size-9 shrink-0 place-items-center rounded-full text-muted-foreground transition-colors hover:bg-genga-elevated hover:text-foreground"

function IconButton({ icon, label, onClick }: { icon: IconSvgElement; label: string; onClick: () => void }) {
  return (
    <button onClick={onClick} aria-label={label} title={label} className={ICON_BUTTON}>
      <HugeiconsIcon icon={icon} size={16} />
    </button>
  )
}

type Agent = ReturnType<typeof useAgent>

function History({ agent }: { agent: Agent }) {
  return (
    <DropdownMenu>
      <DropdownMenuTrigger aria-label="Chats" title="Chats" className={ICON_BUTTON}>
        <HugeiconsIcon icon={Clock01Icon} size={16} />
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end" side="top" className="w-72">
        {agent.chats.length === 0 && <p className="px-2 py-1.5 text-sm text-muted-foreground">No chats yet</p>}
        {agent.chats.map((c) => (
          <DropdownMenuItem key={c.id} onClick={() => agent.selectChat(c.id)} className="group justify-between gap-3">
            <span className={cn("truncate", c.id === agent.chat?.id && "font-medium")}>{c.title || "Untitled"}</span>
            <span className="flex shrink-0 items-center gap-1 text-xs text-muted-foreground">
              <span className="group-hover:hidden">{timeAgo(new Date(c.updatedAt))}</span>
              <span
                role="button"
                aria-label="Delete chat"
                onClick={(e) => {
                  e.stopPropagation()
                  agent.deleteChat(c.id)
                }}
                className="hidden hover:text-genga-red group-hover:block"
              >
                <HugeiconsIcon icon={Delete02Icon} size={14} />
              </span>
            </span>
          </DropdownMenuItem>
        ))}
      </DropdownMenuContent>
    </DropdownMenu>
  )
}

export function Agent({ ctx, mode, onMode }: { ctx: ToolContext; mode: AgentMode; onMode: (m: AgentMode) => void }) {
  const agent = useAgent(ctx)
  const [expanded, setExpanded] = useState(false)
  const composer = useRef<ComposerHandle>(null)
  const messages = agent.chat?.messages ?? []

  const newChat = () => {
    agent.newChat()
    composer.current?.focus()
  }

  const composerProps = {
    ref: composer,
    busy: agent.busy,
    onStop: agent.stop,
    onSend: (...args: Parameters<Agent["send"]>) => {
      setExpanded(true)
      void agent.send(...args)
    },
  }

  const feed = (
    <Messages messages={messages} busy={agent.busy} pending={agent.pending} running={agent.running} error={agent.error} className="min-h-0 flex-1" />
  )

  if (mode === "panel") {
    return (
      <motion.aside
        initial={{ x: 24, opacity: 0 }}
        animate={{ x: 0, opacity: 1 }}
        transition={springs.layout}
        className="fixed inset-y-0 right-0 z-40 flex w-full flex-col border-l border-sidebar-border bg-sidebar shadow-2xl md:w-[400px] xl:shadow-none"
      >
        <header className="flex items-center justify-between gap-2 px-4 py-4">
          <p className="truncate text-sm font-medium">{agent.chat?.title || "New chat"}</p>
          <div className="flex items-center">
            <History agent={agent} />
            <IconButton icon={PlusSignIcon} label="New chat" onClick={newChat} />
            <IconButton icon={LayoutBottomIcon} label="Move to bottom" onClick={() => onMode("dock")} />
          </div>
        </header>
        {messages.length === 0 && !agent.busy ? (
          <p className="flex-1 px-5 pt-2 text-sm text-muted-foreground">Ask about people, money and spaces, or tell it what to do.</p>
        ) : (
          <div className="flex min-h-0 flex-1 flex-col px-4">{feed}</div>
        )}
        <div className="p-3">
          <Composer {...composerProps} />
        </div>
      </motion.aside>
    )
  }

  const showFeed = expanded && (messages.length > 0 || agent.busy)

  return (
    <div className="pointer-events-none sticky bottom-0 z-30 h-0">
      <div className="pointer-events-auto absolute inset-x-0 bottom-5 mx-auto flex w-[min(720px,calc(100%-2rem))] flex-col gap-2">
        <AnimatePresence>
          {showFeed && (
            <motion.div
              initial={{ opacity: 0, y: 12, scale: 0.98 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: 12, scale: 0.98 }}
              transition={springs.layout}
              className="flex max-h-[min(60vh,560px)] flex-col overflow-hidden rounded-3xl border border-border bg-popover/95 shadow-2xl backdrop-blur-xl"
            >
              <div className="flex items-center justify-between gap-2 py-2 pr-2 pl-5">
                <p className="truncate text-sm text-muted-foreground">{agent.chat?.title || "New chat"}</p>
                <IconButton icon={ArrowDown01Icon} label="Hide" onClick={() => setExpanded(false)} />
              </div>
              <div className="flex min-h-0 flex-1 flex-col px-5 pb-5">{feed}</div>
            </motion.div>
          )}
        </AnimatePresence>
        <Composer
          {...composerProps}
          onFocus={() => setExpanded(true)}
          onEscape={() => setExpanded(false)}
          actions={
            <div className="flex items-center">
              <History agent={agent} />
              <IconButton icon={PlusSignIcon} label="New chat" onClick={newChat} />
              <IconButton icon={SidebarRight01Icon} label="Open as side panel" onClick={() => onMode("panel")} />
            </div>
          }
        />
      </div>
    </div>
  )
}
