"use client"

import { createContext, useContext } from "react"

export type InspectorView =
  | { kind: "person"; id: string }
  | { kind: "space"; ownerId: string; name: string }
  | { kind: "group"; ownerId: string; name: string }

export type Inspector = {
  open: (view: InspectorView) => void
  push: (view: InspectorView) => void
  close: () => void
}

export const InspectorContext = createContext<Inspector | null>(null)

export function useInspector(): Inspector {
  const ctx = useContext(InspectorContext)
  if (!ctx) throw new Error("useInspector must be used inside InspectorProvider")
  return ctx
}
