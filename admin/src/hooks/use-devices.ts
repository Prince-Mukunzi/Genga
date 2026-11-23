"use client"

import type { QueryDocumentSnapshot } from "firebase/firestore"
import { useCallback, useEffect, useRef, useState } from "react"

import { type DeviceFilter, fetchDevices } from "@/lib/queries"
import type { Device } from "@/lib/usage"

type State = {
  devices: Device[]
  loading: boolean
  done: boolean
  error: string | null
}

export function useDevices(filter: DeviceFilter, search: string) {
  const [state, setState] = useState<State>({ devices: [], loading: true, done: false, error: null })
  const cursor = useRef<QueryDocumentSnapshot | null>(null)
  const request = useRef(0)

  const loadPage = useCallback(
    async (reset: boolean) => {
      const id = ++request.current
      if (reset) cursor.current = null
      setState((s) => ({ ...s, loading: true, error: null, ...(reset ? { devices: [], done: false } : {}) }))
      try {
        const page = await fetchDevices(filter, search, reset ? null : cursor.current)
        if (id !== request.current) return
        cursor.current = page.cursor
        setState((s) => ({
          devices: reset ? page.devices : [...s.devices, ...page.devices],
          loading: false,
          done: page.cursor === null,
          error: null,
        }))
      } catch (e) {
        if (id !== request.current) return
        setState((s) => ({ ...s, loading: false, error: e instanceof Error ? e.message : "Couldn't load devices." }))
      }
    },
    [filter, search],
  )

  useEffect(() => {
    const t = setTimeout(() => void loadPage(true), search ? 250 : 0)
    return () => clearTimeout(t)
  }, [loadPage, search])

  const loadMore = useCallback(() => {
    if (!state.loading && !state.done) void loadPage(false)
  }, [loadPage, state.loading, state.done])

  return { ...state, loadMore }
}
