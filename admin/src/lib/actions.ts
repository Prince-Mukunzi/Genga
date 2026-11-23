import { Timestamp, collection, deleteDoc, doc, getDoc, serverTimestamp, setDoc } from "firebase/firestore"
import { z } from "zod"

import { db } from "@/lib/firebase"

const when = z.instanceof(Timestamp).transform((t) => t.toDate())

const inboxSchema = z.object({
  message: z.object({ id: z.string(), title: z.string(), body: z.string(), sentAt: when }).optional(),
  refreshAt: when.optional(),
})

const noteSchema = z.object({ note: z.string(), updatedAt: when })

export type Inbox = z.infer<typeof inboxSchema>
export type Note = z.infer<typeof noteSchema>

export async function fetchInbox(id: string): Promise<Inbox> {
  const snap = await getDoc(doc(db, "inbox", id))
  const r = inboxSchema.safeParse(snap.data() ?? {})
  return r.success ? r.data : {}
}

export async function fetchNote(id: string): Promise<Note | null> {
  const snap = await getDoc(doc(db, "people", id))
  const r = noteSchema.safeParse(snap.data())
  return r.success ? r.data : null
}

// The phone shows a message once, the next time it opens Genga.
export async function sendMessage(id: string, title: string, body: string) {
  const message = { id: crypto.randomUUID(), title, body, sentAt: serverTimestamp() }
  await setDoc(doc(db, "inbox", id), { message }, { merge: true })
}

// The phone sends a fresh report the next time it opens, even on a day it already reported.
export async function requestRefresh(id: string) {
  await setDoc(doc(db, "inbox", id), { refreshAt: serverTimestamp() }, { merge: true })
}

export async function saveNote(id: string, note: string) {
  await setDoc(doc(db, "people", id), { note, updatedAt: serverTimestamp() })
}

export async function deletePhoneData(id: string) {
  await Promise.all(["usage", "detail", "inbox", "people"].map((c) => deleteDoc(doc(collection(db, c), id))))
}

export function downloadJson(name: string, data: unknown) {
  const url = URL.createObjectURL(new Blob([JSON.stringify(data, null, 2)], { type: "application/json" }))
  const a = Object.assign(document.createElement("a"), { href: url, download: `${name}.json` })
  a.click()
  URL.revokeObjectURL(url)
}
