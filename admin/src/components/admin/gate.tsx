"use client"

import { GoogleIcon, Logout01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { motion } from "motion/react"
import { useState } from "react"

import { GengaMark } from "@/components/admin/app-sidebar"
import { Constellation } from "@/components/admin/constellation"
import { springs } from "@/components/motion/springs"

function Shell({ children }: { children: React.ReactNode }) {
  return (
    <main className="relative grid min-h-dvh place-items-center overflow-hidden px-4">
      <Constellation today={14} week={40} month={90} className="absolute inset-0 size-full opacity-70" />
      <motion.div
        initial={{ opacity: 0, y: 24, filter: "blur(12px)" }}
        animate={{ opacity: 1, y: 0, filter: "blur(0px)" }}
        transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1], delay: 0.4 }}
        className="relative w-full max-w-sm rounded-[28px] border border-border bg-card/80 p-8 text-center backdrop-blur-xl"
      >
        <GengaMark className="mx-auto size-12" />
        {children}
      </motion.div>
    </main>
  )
}

export function SignInScreen({ onSignIn }: { onSignIn: () => Promise<unknown> }) {
  const [error, setError] = useState<string | null>(null)

  async function signIn() {
    setError(null)
    try {
      await onSignIn()
    } catch (e) {
      setError(e instanceof Error && e.message.includes("popup-closed") ? null : "Couldn't sign in. Try again.")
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
