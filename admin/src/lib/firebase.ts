import { getApps, initializeApp } from "firebase/app"
import { connectAuthEmulator, getAuth } from "firebase/auth"
import { connectFirestoreEmulator, getFirestore } from "firebase/firestore"

import { env } from "@/lib/env"

const app =
  getApps()[0] ??
  initializeApp({
    apiKey: env.NEXT_PUBLIC_FIREBASE_API_KEY,
    authDomain: env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
    projectId: env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
    appId: env.NEXT_PUBLIC_FIREBASE_APP_ID,
  })

export const auth = getAuth(app)
export const db = getFirestore(app)

const useEmulators = env.NEXT_PUBLIC_USE_EMULATORS === "true"
const globalFlag = globalThis as { __gengaEmulators?: boolean }

if (useEmulators && !globalFlag.__gengaEmulators) {
  globalFlag.__gengaEmulators = true
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true })
  connectFirestoreEmulator(db, "127.0.0.1", 8080)
}
