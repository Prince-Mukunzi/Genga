"use client"

import { useSyncExternalStore } from "react"

export const THEMES = [
  { id: "twilight", label: "Twilight" },
  { id: "midnight", label: "Midnight" },
  { id: "daylight", label: "Daylight" },
  { id: "volt", label: "Volt" },
  { id: "ocean", label: "Ocean" },
] as const

export type ThemeId = (typeof THEMES)[number]["id"]

const KEY = "genga-admin-theme"
const EVENT = "genga-theme"

function isTheme(v: unknown): v is ThemeId {
  return THEMES.some((t) => t.id === v)
}

function current(): ThemeId {
  const v = document.documentElement.dataset.theme
  return isTheme(v) ? v : "twilight"
}

function subscribe(onChange: () => void) {
  window.addEventListener(EVENT, onChange)
  return () => window.removeEventListener(EVENT, onChange)
}

export function setTheme(id: ThemeId) {
  document.documentElement.dataset.theme = id
  try {
    localStorage.setItem(KEY, id)
  } catch {}
  window.dispatchEvent(new Event(EVENT))
}

export function useTheme(): ThemeId {
  return useSyncExternalStore(subscribe, current, () => "twilight")
}

// Runs before first paint so a saved theme never flashes the default.
export const themeBootScript = `try{var t=localStorage.getItem("${KEY}");if(t)document.documentElement.dataset.theme=t}catch(e){}`
