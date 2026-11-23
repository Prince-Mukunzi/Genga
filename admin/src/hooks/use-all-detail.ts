"use client"

import { useEffect, useState } from "react"

import { type Detail, fetchAllDetail } from "@/lib/detail"

export function useAllDetail() {
  const [state, setState] = useState<{ details: Detail[] | null; error: string | null }>({ details: null, error: null })
  useEffect(() => {
    let live = true
    fetchAllDetail().then(
      (details) => live && setState({ details, error: null }),
      (e: unknown) => live && setState({ details: [], error: e instanceof Error ? e.message : "Couldn't load names." }),
    )
    return () => {
      live = false
    }
  }, [])
  return state
}
