import type { PageId } from "@/components/admin/app-sidebar"
import type { InspectorView } from "@/components/admin/inspector-context"

export type Route = { page: PageId; view: InspectorView | null }

const PAGES: readonly string[] = ["overview", "money", "spaces", "features", "devices"]

export function parentOf(view: InspectorView): PageId {
  return view.kind === "person" ? "devices" : "spaces"
}

export function hashOf(view: InspectorView): string {
  return view.kind === "person" ? `#person/${view.id}` : `#${view.kind}/${view.ownerId}/${encodeURIComponent(view.name)}`
}

export function parseHash(hash: string): Route {
  const [head = "", a, ...rest] = hash.replace(/^#/, "").split("/")
  if (head === "person" && a) return { page: "devices", view: { kind: "person", id: a } }
  if ((head === "space" || head === "group") && a && rest.length > 0) {
    const name = decodeURIComponent(rest.join("/"))
    return { page: "spaces", view: { kind: head, ownerId: a, name } }
  }
  return { page: PAGES.includes(head) ? (head as PageId) : "overview", view: null }
}

export const routeKey = (r: Route) => (r.view ? hashOf(r.view) : r.page)

export const viewLabel = (v: InspectorView) => (v.kind === "person" ? "Person" : v.kind === "space" ? "Space" : "Savings group")
