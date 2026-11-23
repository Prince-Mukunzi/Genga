"use client"

import { FirebaseError } from "firebase/app"
import { GoogleIcon, Logout01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { useState } from "react"

import { GengaMark } from "@/components/admin/genga-mark"
import { springs } from "@/components/motion/springs"

function Shell({ children }: { children: React.ReactNode }) {
  return (
    <main className="relative grid min-h-dvh place-items-center overflow-hidden px-4">
      <div aria-hidden className="absolute inset-x-0 -bottom-1/3 mx-auto h-2/3 w-2/3 rounded-full bg-genga-brand/10 blur-3xl" />
      <motion.div
        initial={{ opacity: 0, y: 24, filter: "blur(12px)" }}
        animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
        transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1], delay: 0.4 }}
        className="relative w-full max-w-sm rounded-[28px] border border-border bg-card p-8 text-center"
      >
        <GengaMark className="mx-auto size-12" />
        {children}
      </motion.div>
    </main>
  )
}

function signInError(e: unknown): string {
  if (!(e instanceof FirebaseError)) return "Couldn't sign in. Try again."
  switch (e.code) {
    case "auth/operation-not-allowed":
      return "Google sign-in is turned off for this Firebase project. Turn it on under Authentication, Sign-in method."
    case "auth/unauthorized-domain":
      return `${window.location.hostname} isn't an authorized domain. Add it under Authentication, Settings.`
    case "auth/popup-blocked":
      return "The sign-in window was blocked. Allow pop-ups and try again."
    default:
      return `Couldn't sign in (${e.code}). Try again.`
  }
}

export function SignInScreen({ onSignIn }: { onSignIn: () => Promise<unknown> }) {
  const [error, setError] = useState<string | null>(null)

  async function signIn() {
    setError(null)
    try {
      await onSignIn()
    } catch (e) {
      if (e instanceof FirebaseError && e.code === "auth/popup-closed-by-user") return
      setError(signInError(e))
    }
  }

  return (
    <Shell>
      <h1 className="mt-6 text-2xl font-medium tracking-tight">Genga admin</h1>
      <p className="mt-2 text-sm text-muted-foreground">Anonymous usage across every device that shares stats.</p>
      <motion.button
        whileHover={{ scale: 1.02 }}
        whileTap={{ scale: 0.96 }}
        transition={springs.press}
        onClick={() => void signIn()}
        className="mt-8 flex h-11 w-full items-center justify-center gap-2 rounded-full bg-primary text-sm font-medium text-primary-foreground"
      >
        <HugeiconsIcon icon={GoogleIcon} size={18} />
        Continue with Google
      </motion.button>
      {error && <p className="mt-4 text-sm text-genga-red">{error}</p>}
    </Shell>
  )
}

export function MessageScreen({ title, body, onSignOut }: { title: string; body: string; onSignOut: () => void }) {
  return (
    <Shell>
      <h1 className="mt-6 text-xl font-medium tracking-tight">{title}</h1>
      <p className="mt-2 text-sm text-muted-foreground">{body}</p>
      <button
        onClick={onSignOut}
        className="mt-8 flex h-11 w-full items-center justify-center gap-2 rounded-full border border-border text-sm transition-colors hover:bg-genga-elevated"
      >
        <HugeiconsIcon icon={Logout01Icon} size={18} />
        Use another account
      </button>
    </Shell>
  )
}

export function LoadingScreen() {
  return (
    <main className="grid min-h-dvh place-items-center">
      <motion.div
        animate={{ scale: [1, 1.15, 1], opacity: [0.6, 1, 0.6] }}
        transition={{ duration: 1.4, repeat: Infinity, ease: "easeInOut" }}
      >
        <GengaMark className="size-12" />
      </motion.div>
    </main>
  )
}
