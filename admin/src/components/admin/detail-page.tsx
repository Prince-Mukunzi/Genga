"use client"

import { ArrowLeft01Icon } from "@hugeicons/core-free-icons"
import { HugeiconsIcon } from "@hugeicons/react"

import { type InspectorView, useInspector } from "@/components/admin/inspector-context"
import { PersonView } from "@/components/admin/person-view"
import { SpaceView } from "@/components/admin/space-view"

export function DetailPage({ view }: { view: InspectorView }) {
  const { close } = useInspector()
  const back = () => {
    const state: unknown = window.history.state
    if (typeof state === "object" && state !== null && "inApp" in state) window.history.back()
    else close()
  }

  return (
    <div className="mt-2 flex flex-col gap-6">
      <button onClick={back} className="flex w-fit items-center gap-1 text-sm text-muted-foreground transition-colors hover:text-foreground">
        <HugeiconsIcon icon={ArrowLeft01Icon} size={16} />
        Back
      </button>
      {view.kind === "person" ? <PersonView id={view.id} /> : <SpaceView view={view} />}
    </div>
  )
}
