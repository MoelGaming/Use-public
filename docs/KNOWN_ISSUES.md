# Known Issues

Tracked items to iron out in later slices. Each entry notes the milestone it
was first observed in, the symptom, the root cause when known, and the work
to fix it. Nothing here is a claim that a feature works — see
`docs/TEST_PLAN.md` for what is validated.

## Milestone 7 — Meals (2026-08-08)

### 1. The older UI test suites fail inside a full UI run

The whole `UseUITests` target is red with ~20 failures even though
`MealsFlowUITests` is green standalone.

Root cause observed (not caused by Milestone 7): the app is installed once
per test run and the runner never clears its container between suites, and
most older suites assume a fresh first-run store. A few concrete issues:

- `GoingBadFlowUITests`, `InsightsFlowUITests`, `ScanFlowUITests`,
  `ManualInventoryFlowTests`, `VisualStorageFlowTests`, and the notification
  suites all begin by creating a storage unit. They expect
  `add-first-unit-button` on a fresh install; once any prior suite has
  created units/items, that button no longer exists and every later suite
  fails its first wait.
- Several suites assume `add-compartment-button` appears immediately after
  saving the first unit. The current UI only shows that toolbar button on
  `UnitDetailView`, and the unit row must be opened first — the flows do not
  navigate there, so this step also times out even on a fresh install.
- `simctl uninstall` is a no-op on a **shutdown** simulator
  (`code=405 Unable to lookup in current state: Shutdown`); the device must
  be booted first, otherwise "clean" harness runs silently keep the previous
  app data.

Work to fix (outside Milestone 7):

- Standardize a per-test reset, e.g. a launch argument that wipes the store,
  or a harness that uninstalls the app between test classes on a booted
  simulator.
- Fix the unit-creation helper used by the older suites to open the unit row
  before waiting for `add-compartment-button` (see the working sequence in
  `UseUITests/MealsFlowUITests.swift`).
- Consider passing `-USE_NOTIFICATION_MODE mock` in every suite so fresh
  installs never pause on the system permission prompt.

### 2. Missing accessibility identifier on the recipe card button

In XCUITest the `recipe-card-<id>` identifier set on the card
(`RecipeCardView`, applied together with `.accessibilityElement(children:
.ignore)` and the combined label) is not exposed on the element the runner
sees — the card button appears with a correct combined label but without the
identifier. The flow test matches by label instead, which works. Worth
revisiting during the Milestone 8 accessibility pass: the identifier may
also be lost to real assistive tooling.

### 3. Physical-device checks not yet performed

Milestone 7 was validated on an iPhone 17 simulator only. Remaining checks
for the polish milestone:

- Recipe card and detail sheet at the smallest supported iPhone width
  (pill truncation, missing/uncertain lines, `16:9` artwork).
- VoiceOver reading order and Dynamic Type on cards and the detail sheet.
- First-launch performance when a large inventory exists (matching is O(
  items × ingredients) per recipe in pure memory; fine for v1, revisit if
  catalogs grow).

### 4. Bundled recipe artwork is placeholder-only

Every bundled recipe has `imageAsset: null`, so all cards render the
`fork.knife` gradient artwork. Decked image assets (or the remote thumbnail
service from `docs/ARCHITECTURE.md` section 13) are Milestone 8 work; the
card already degrades gracefully.

### 5. Session-only suggestion penalty

The "recently suggested" demotion lives in `MealsViewModel` and resets on
launch. Persisting a suggestion history (so tacos does not reappear on the
second day) requires a schema addition and was deliberately deferred from
Milestone 7 to keep the slice bounded (`docs/DECISIONS.md`, 2026-08-08
entry).

### 6. Remote recipe provider is a seam, not a feature

`RecipeProvider` is implemented only by the bundled (live) and mock
(preview/test) providers. The remote adapter, its DTO-to-domain validation,
and the privacy-preserving request minimalism in `docs/PRIVACY.md` still
need building behind the protocol — no network code or key ships in v1.

## Milestone 8 — December 2026 source audit

See [quality audit](QUALITY_AUDIT_2026-12-27.md) for reproduction, evidence and
verification boundaries, and [roadmap](ROADMAP.md) for prioritized slices.

Candidate changes address partial two-save removal / undo transactions, stale
scan and recent-food product identity, and successful recipe retry not
recomputing suggestions. Native tests are still required before closure.
Open: complete undo snapshot migration, legacy conflict review, scanner async
generation and root/nested sheet navigation, partial layout mutations and
template creation, offline reminder horizon and cancellation, missing onboarding,
export/restore and accessibility gaps. The earlier red full UI-suite report
is not closed by portable Linux testing.


Second slice candidate: initial-template creation and layout prevalidation,
scanner request and date-session ownership, provider fallback classification
and root/nested sheet routing addressed in source. Portable state/geometry
tests passed. Native persistence, UI and live camera evidence still pending.
Continue on full undo metadata and placement-order guarantees; native UI test
isolation, camera-start failure fallback, notifications, and onboarding/
export/accessibility remain open.


Third slice candidate: UI-test store/defaults isolation, mock scanner/notifications and correct navigation are implemented; the historical full-suite failure remains unclosed until two native passes. Camera start and runtime fallback, 14-day reminder horizon/latest-wins cancellation, accessible urgent-first Home and adaptive tabs are implemented in source. Portable 101/101 passed, but native camera, persistence, notification delivery, UI layout and physical acceptance remain open. Next: complete undo snapshot/placement guarantees, onboarding, profile, category correction, export/restore, inventory filters, recipe and grocery flow.


Fourth slice candidate: normalization of storage placement, guided offline setup/profile, category and remaining-amount editor, local search and filters, versioned backup with safe empty-store restore/explicit reset, adaptive recipes with original vector illustrations and bounded local recency. The remaining V1 history metadata gap is still a release blocker (see UNDO_MIGRATION_DESIGN.md). No native evidence yet for UI, store transactions, camera/reminders or migrations. Grocery workflow, performance device measurement, typed system routing and extension feasibility remain open.


Fifth slice: grocery mode, typed navigation, read-only snapshot boundary and synthetic performance fixture candidates implemented. Source/portable tests pass. Native cross-version migration and full metadata undo remain blocking release, and actual WidgetKit/Controls/LockedCameraCapture targets, signing and platform verification have not been activated. Consolidated acceptance checklist is present; no claim of TestFlight, native simulator or physical completion.


Final source follow-through: test-only V2 migration schema/proof and portable complete-undo planner plus dormant navigation-only widgets/Controls templates are available. The active V1 model still cannot roundtrip complete undo metadata until the native proof and V2 integration pass. Actual widget/control/locked-camera activation requires Apple SDK and capability/signing/physical validation. No Xcode environment currently connected.
