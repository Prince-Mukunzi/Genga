# Genga

Flutter (Cupertino-only) personal finance app. Riverpod for state, go_router for navigation, Drift (SQLite) for storage. Dark theme only.

The global house rules in `~/.claude/CLAUDE.md` still apply. This file adds rules specific to this app.

## Reuse before you create

Before writing any new widget, search `lib/shared/` for an existing one. Only create a new widget when nothing fits, and if it will be used on more than one screen, put it in `lib/shared/widgets/`, not as a private `_Widget` inside a feature file.

| Need | Use |
| --- | --- |
| Primary / secondary / destructive button | `GengaButton` (`.secondary`, `.danger`) |
| Circular icon button (close, back, more, edit) | `GengaIconButton` |
| Toggle | `GengaSwitch` |
| Anything tappable | `Pressable` (never a bare `GestureDetector` for taps) |
| Selectable chip or filter | `GengaFilterChip` (`leading:` for a dot or avatar) |
| Caption above a grouped list | `SectionLabel` |
| Category list row | `CategoryRow` |
| Text input | `GengaTextField` |
| Bottom sheet | `showGengaBottomSheet` + `SheetTitle` / `SheetOption` |
| Amount prompt | `showGengaAmountPrompt` |
| Plain grouped list (settings-style rows) | `GroupedList` + `GroupedRow` |
| Person avatar from a name | `InitialsAvatar` |
| Thin used-of-limit or goal bar | `ProgressLine` |
| A group's members around a center circle | `MemberOrbit` |
| A few overlapping member faces | `FaceStack` |
| Categories grouped, as rows or grid (+ toggle) | `CategoryCollection` / `CategoryLayoutToggle` |
| Scrollable month picker with spend bars | `MonthTimeline` |
| Action sheet / confirm dialog | `showGengaActionSheet` / `showGengaConfirm` |
| Toast | `showGengaToast` (`tone: ToastTone.error` for failures) / `showGengaUndoToast` |
| Swipe a screen or sheet away | `SwipeDismiss` |
| Transaction row | `TransactionTile` |
| Amount display | `AmountText` / `AnimatedAmount` |
| Category icon | `CategoryIcon` |
| Account card terrain (ridgelines / survey map / clay relief, per Settings) | `HillsArt` (`shared/brands/hills_art.dart`) |
| Icons | `AppIcon` + `AppIcons` (Hugeicons) |
| Screen scaffold | `GengaScaffold` |
| Entrance motion | `EntranceAnimation` |
| Lend, borrow, split or start a circle (full screen) | `showPeopleEntry` (`features/people/people_entry_screen.dart`) |
| Quick actions panel from a header button (USSD shortcuts) | `showLaunchpad` (`features/launchpad/launchpad.dart`); dial one with `runShortcut` |
| Mode switch: active option as a labelled pill, rest as icons | `PillSwitcher` + `SwitcherOption` (`features/transactions/widgets/type_switcher.dart`) |

If you add a new shared widget, add it to this table.

## Theme tokens are mandatory

- **Colors:** only `GengaColors.*` (`lib/app/theme/colors.dart`). No `Color(0x...)`, no `CupertinoColors.*`, no `Colors.*` in feature code. If a color is missing, add a named token to `GengaColors` first. Brand colors for banks/telcos live in `lib/shared/brands/account_brand.dart` and nowhere else; illustration palettes (wallet leather, iOS replica) are named sections in `GengaColors`.
- **Typography:** only `GengaTypography.*` (`lib/app/theme/typography.dart`). Never construct a raw `TextStyle(...)` or pass a literal `fontSize:` in feature code. `copyWith` is allowed for color and weight only. If you need a new size, add a named style.
- **Radii:** use `GengaRadii` (`lib/app/theme/radii.dart`) for corner radii. Never invent a new radius for a one-off; a few tiny radii on bars and logos (2-11) are the only literals left.
- **Shapes:** buttons are full-pill (`GengaButton`). Do not hand-roll pill containers; reuse the shared chip or button.

## Motion

- All durations and curves come from `GengaSprings` (`lib/shared/animations/springs.dart`). No `Duration(milliseconds: ...)` literals or raw `Curves.*` in feature code. The only exceptions are tuned choreography (the wallet card shuffle, splash phases, onboarding), which keep named local constants. Non-animation delays (timers, debounce) are not motion and should not borrow motion tokens.
- Motion should feel fast and physical: press feedback under 100 ms, micro-interactions around 200 ms, screen transitions 300-350 ms. Nothing the user waits on should exceed 400 ms.
- Animate only `transform` and `opacity` (`Transform`, `FadeTransition`, `ScaleTransition`, `SlideTransition`). Prefer `FadeTransition` over `Opacity`/`AnimatedOpacity` inside animations; it avoids a rebuild per frame.
- Entrance staggers play once per screen, not every time a tab regains focus. Tab screens are wrapped in `EntranceScope` in the router for this; wrap any new tab the same way.
- Respect reduced motion via `GengaMotion.reduced(context)`.

## Startup

- The splash is: logo alone 0.5 s, then the logo rises as the name fades in at the center for 1 s, then into the app (1.5 s total). Fades only, no slides. Do not lengthen it.
- Nothing slow runs before `runApp`. Services that are not needed for the first frame (notifications, timezone data, analytics, widget sync) initialize after the first frame.

## Performance

- Long or unbounded lists use `ListView.builder` / `SliverList.builder`, never a `Column` of every item or `ListView(children: [...])` over data.
- Watch the narrowest provider you need; use `ref.watch(provider.select(...))` when only one field matters.
- Aggregates (balances, monthly totals, analytics) are computed in SQL or in one shared derived provider, not by re-scanning every transaction per account per build.
- Queries that filter or sort on a column need an index (via a Drift migration).
- Use `MediaQuery.paddingOf` / `viewInsetsOf` / `sizeOf`, not `MediaQuery.of`, so widgets rebuild only on what they read.
- `BackdropFilter` is expensive: one per screen at most, never inside a list item, and wrap animated regions in `RepaintBoundary`.
- `const` constructors wherever possible.

## Navigation

- Top-level destinations go through go_router (`context.go` / `context.push`). Screens that edit a specific object (a transaction, account, category) are pushed with `CupertinoPageRoute` so the object can be passed directly; follow that existing pattern rather than adding a route.

## Design taste

- Purposeful minimalism: cards, icons and grouping where they aid scanning, whitespace and type hierarchy instead of clutter.
- No boxed containers or pill chips where plain rows work. No dead buttons.
- The Home screen leather wallet stays as is unless asked.
- Before a big layout change, show 2-3 mockups and let the owner pick.

## What's new

Data lives in `lib/features/settings/whats_new.dart`. Update it whenever a user-facing feature ships, in the same commit.

- **Shipped timeline** (`shippedFeatures`, shown under "View all"): every user-facing feature gets an entry, newest first, with the date it shipped. One plain-language line per feature, written for users, not commit-speak. Skip refactors, fixes and internal work.
- **What's new sheet** (`whatsNewTips`): at most five bullets. Only hidden, time-saving features that people would not find on their own (gestures, shortcuts, automations, recoveries), each saying how to use it. Visible headline features do not go here; they belong only in the timeline. When adding a tip pushes past five, drop the least useful one.

## Verifying UI

- Run it in the iOS simulator and look at the screen before claiming a UI change works.
- Never tap Save/Pay or contact rows during tests; they record real transactions.
