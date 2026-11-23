"use client"

import { useEffect, useState } from "react"

import { fetchNames } from "@/lib/detail"

export function useNames(ids: string[]): Record<string, string> {
  const [names, setNames] = useState<Record<string, string>>({})
  const key = ids.join(",")

  useEffect(() => {
    if (!key) return
    let live = true
    fetchNames(key.split(",")).then(
      (found) => live && setNames((n) => ({ ...n, ...found })),
      () => {},
    )
    return () => {
      live = false
    }
  }, [key])

  return names
}
