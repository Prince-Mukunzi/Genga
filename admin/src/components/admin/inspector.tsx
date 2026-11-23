"use client"

import { ArrowLeft01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"
import { AnimatePresence, motion } from "motion/react"
import { useState } from "react"

import { type Inspector, InspectorContext, type InspectorView } from "@/components/admin/inspector-context"
import { PersonView } from "@/components/admin/person-view"
import { SpaceView } from "@/components/admin/space-view"
import { springs } from "@/components/motion/springs"
import { Sheet, SheetContent } from "@/components/ui/sheet"

const keyOf = (v: InspectorView) => (v.kind === "person" ? `p-${v.id}` : `${v.kind}-${v.ownerId}-${v.name}`)

export function InspectorProvider({ children }: { children: React.ReactNode }) {
  const [stack, setStack] = useState<InspectorView[]>([])
  const [dir, setDir] = useState(1)
  const top = stack.at(-1)

  const api: Inspector = {
    open: (view) => {
      setDir(1)
      setStack([view])
    },
    push: (view) => {
      setDir(1)
      setStack((s) => [...s, view])
    },
    close: () => setStack([]),
  }
  const back = () => {
    setDir(-1)
    setStack((s) => s.slice(0, -1))
  }

  return (
    <InspectorContext.Provider value={api}>
      {children}
      <Sheet open={top !== undefined} onOpenChange={(o) => !o && setStack([])}>
        <SheetContent className="w-full gap-0 overflow-x-hidden overflow-y-auto border-border p-0 sm:max-w-lg">
          <AnimatePresence mode="popLayout" initial={false} custom={dir}>
            {top && (
              <motion.div
                key={keyOf(top)}
                custom={dir}
                variants={{
                  enter: (d: number) => ({ opacity: 0, x: d * 40 }),
                  center: { opacity: 1, x: 0 },
                  exit: (d: number) => ({ opacity: 0, x: d * -40 }),
                }}
                initial="enter"
                animate="center"
                exit="exit"
                transition={springs.layout}
                className="flex flex-col gap-6 p-6"
              >
                {stack.length > 1 && (
                  <button
                    onClick={back}
                    className="-mb-2 flex w-fit items-center gap-1 text-sm text-muted-foreground transition-colors hover:text-foreground"
                  >
                    <HugeiconsIcon icon={ArrowLeft01Icon} size={16} />
                    Back
                  </button>
                )}
                {top.kind === "person" ? <PersonView id={top.id} /> : <SpaceView view={top} />}
              </motion.div>
            )}
          </AnimatePresence>
        </SheetContent>
      </Sheet>
    </InspectorContext.Provider>
  )
}
