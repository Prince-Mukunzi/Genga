"use client"

import type { QueryDocumentSnapshot } from "firebase/firestore"
import { useCallback, useEffect, useRef, useState } from "react"

import { type DeviceFilter, PAGE_SIZE, countDevices, fetchDevicePage } from "@/lib/queries"
import type { Device } from "@/lib/usage"

type State = {
  page: number
  devices: Device[]
  total: number
  loading: boolean
  error: string | null
}

const failure = (e: unknown) => (e instanceof Error ? e.message : "Couldn't load devices.")

export function useDevices(filter: DeviceFilter, search: string) {
  const [state, setState] = useState<State>({ page: 1, devices: [], total: 0, loading: true, error: null })
  const lastOfPage = useRef(new Map<number, QueryDocumentSnapshot>())
  const request = useRef(0)

  const load = useCallback(
    async (page: number) => {
      const id = ++request.current
      setState((s) => ({ ...s, page, loading: true, error: null }))

      let from = page - 1
      while (from > 0 && !lastOfPage.current.has(from)) from--
      try {
        const result = await fetchDevicePage(filter, search, lastOfPage.current.get(from) ?? null, page - 1 - from)
        if (id !== request.current) return
        if (result.last) lastOfPage.current.set(page, result.last)
        setState((s) => ({ ...s, devices: result.devices, loading: false }))
      } catch (e) {
        if (id === request.current) setState((s) => ({ ...s, loading: false, error: failure(e) }))
      }
    },
    [filter, search],
  )

  useEffect(() => {
    const t = setTimeout(() => {
      lastOfPage.current.clear()
      void load(1)
      countDevices(filter, search).then(
        (total) => setState((s) => ({ ...s, total })),
        (e: unknown) => setState((s) => ({ ...s, error: failure(e) })),
      )
    }, search ? 250 : 0)
    return () => clearTimeout(t)
  }, [load, filter, search])

  const pages = Math.max(1, Math.ceil(state.total / PAGE_SIZE))
  return { ...state, pages, goTo: load }
}
