import type { FeatureId } from "@/lib/detail"

export const FEATURES: Record<FeatureId, { label: string; use: string }> = {
  capture: { label: "MoMo capture", use: "transactions captured" },
  dial: { label: "Pay through Genga", use: "payments dialled" },
  budgets: { label: "Budgets", use: "spends against a budget" },
  recurring: { label: "Recurring bills", use: "bills paid" },
  debts: { label: "Lend and borrow", use: "debts added or settled" },
  savings: { label: "Savings groups", use: "contributions paid" },
  sharedSpaces: { label: "Shared spaces", use: "shared transactions" },
  customCategories: { label: "Own categories", use: "transactions in them" },
  launchpad: { label: "Launchpad", use: "shortcuts dialled" },
}
