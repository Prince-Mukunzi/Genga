"use client"

import { FirebaseError } from "firebase/app"
import {
  GoogleAuthProvider,
  type User,
  onAuthStateChanged,
  signInWithCredential,
  signInWithPopup,
  signInWithRedirect,
  signOut,
} from "firebase/auth"
import { useCallback, useEffect, useRef, useState } from "react"

import { env } from "@/lib/env"
import { auth } from "@/lib/firebase"
import { type Insights, fetchInsights, recordToday } from "@/lib/insights"
import { type Overview, fetchOverview } from "@/lib/queries"

export type AdminState =
  | { kind: "loading" }
  | { kind: "signedOut" }
  | { kind: "denied"; user: User }
  | { kind: "error"; user: User; message: string }
  | { kind: "ready"; user: User; overview: Overview; insights: Insights; refreshedAt: Date }

// The Auth emulator accepts an unsigned JSON id token, so local runs sign in
// as the admin the seed script listed without a Google window.
function signInAsSeededAdmin() {
  const email = env.NEXT_PUBLIC_EMULATOR_ADMIN_EMAIL
  const token = JSON.stringify({ sub: email, email, email_verified: true, name: "Local admin" })
  return signInWithCredential(auth, GoogleAuthProvider.credential(token))
}

// Reading the overview doubles as the admin check: the security rules
// refuse every query on `usage` unless the email is listed in config/admins.
// Embedded browsers often block pop-ups, so fall back to a full-page redirect.
async function signInWithGoogle() {
  const provider = new GoogleAuthProvider()
  try {
    return await signInWithPopup(auth, provider)
  } catch (e) {
    if (e instanceof FirebaseError && e.code === "auth/popup-blocked") return signInWithRedirect(auth, provider)
    throw e
  }
}

export function useAdmin() {
  const [state, setState] = useState<AdminState>({ kind: "loading" })
  const user = useRef<User | null>(null)

  const load = useCallback(async (u: User) => {
    try {
      const overview = await fetchOverview()
      await recordToday(overview)
      const insights = await fetchInsights(overview.devices)
      setState({ kind: "ready", user: u, overview, insights, refreshedAt: new Date() })
    } catch (e) {
      if (e instanceof FirebaseError && e.code === "permission-denied") {
        setState({ kind: "denied", user: u })
        return
      }
      setState({ kind: "error", user: u, message: e instanceof Error ? e.message : "Couldn't load stats." })
    }
  }, [])

  useEffect(
    () =>
      onAuthStateChanged(auth, (u) => {
        user.current = u
        if (u) void load(u)
        else setState({ kind: "signedOut" })
      }),
    [load],
  )

  const refresh = useCallback(() => {
    if (user.current) void load(user.current)
  }, [load])

  return {
    state,
    refresh,
    signIn: () =>
      env.NEXT_PUBLIC_USE_EMULATORS === "true"
        ? signInAsSeededAdmin()
        : signInWithGoogle(),
    signOut: () => signOut(auth),
  }
}
