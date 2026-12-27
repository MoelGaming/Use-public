# Use — implementation roadmap

## Milestone 1 — Foundation

Deliver:

- Buildable SwiftUI app.
- Unit and UI test targets.
- Design tokens.
- SwiftData V1 container.
- App environment.
- Typed navigation.
- Preview and test fixtures.

Gate:

- Clean build and test execution.
- No network requirement.
- Documentation and OpenCode commands discovered.

### Progress

Status: implemented on 2026-08-04. Pending macOS validation (`xcodebuild
build` and `xcodebuild test -scheme Use` with an available simulator).

## Milestone 2 — Manual inventory

Deliver:

- Storage setup.
- Compartments.
- Manual item entry.
- Item details and edit.
- Optional quantity.
- Removal, history, and undo.

Gate:

The app is useful without camera features.

### Progress

Status: implemented on 2026-08-05. Covers storage units and compartments
(create, rename, reorder, safe delete), manual entry with generic categories
and recent items, optional brand and quantity, optional manual date or
review-needed state, item detail and edit, removal reasons with history-first
transaction, and transient undo. Pending macOS validation (`xcodebuild
build` and `xcodebuild test -scheme Use` with an available simulator).

## Milestone 3 — Date engine and Going Bad

Deliver:

- Sourced rule schema.
- Engine.
- Mark as Opened.
- Freshness states.
- Going Bad.
- Explanation copy.

Gate:

Every item has an explainable date or review state.

## Milestone 4 — Visual storage

Deliver:

- Zone selector.
- Grid.
- Layout editing.
- Drag movement.
- Accessible movement.
- List fallback.

Gate:

Visual and list views remain consistent.

### Progress

Status: implemented on 2026-08-05. Zone selector with counts and urgent
markers, per-zone grid and list views, drag-and-drop movement through a single
non-optimistic repository path (failed drops restore the original location),
an accessible Move action and Move sheet, a distinct free-form layout editor
with grid snapping and invalid-save blocking, starting-layout templates for
new units, and bundled category illustrations with a fallback chain. Pending
macOS validation (`xcodebuild build` and `xcodebuild test -scheme Use` with an
available simulator) plus physical-device checks for drag feel and haptics.

## Milestone 5 — Scanning

Deliver:

- Barcode scanner.
- Local cache and provider.
- Unknown classification.
- Date OCR and confirmation.
- Permission and offline fallback.

Gate:

Real packages can be added faster without sacrificing manual reliability.

### Progress

Status: implemented on 2026-08-06. Barcode scanning entry from Home and the
Add Item toolbar, Open Food Facts product lookup (keyless, off by default),
local corrected barcode cache with user-correction precedence, generic manual
classification for unknown barcodes, printed-date OCR (DA/EN/DE/SV) with
explicit confirmation and inferred-year warnings, permission and offline
fallbacks that always keep manual entry, and mock-based unit, service, and UI
tests for lookup order, cache behavior, date parsing, and ambiguity handling.
Pending macOS validation (`xcodebuild build` and `xcodebuild test -scheme Use`
with an available simulator). Live camera and OCR behavior is NOT validated
until the physical-device checklist in `docs/AI_INSTRUCTIONS.md` runs on an
iPhone.

## Milestone 6 — Notifications and insights

Deliver:

- Daily local summary.
- Correct rescheduling.
- History dashboard.
- Basic positive progress.

Gate:

No stale reminders; accurate statistics.

### Progress

Status: implemented on 2026-08-08. Optional local daily summary with a
user-chosen time (explanation before the permission request, denied state with
an Open Settings route, and a disable-all toggle), a single next-occurrence
schedule that is cancelled and rescheduled after every inventory/date
mutation, on launch, and on foregrounding so used or edited items never
produce stale reminders, and a notification tap that opens Going Bad as a
sheet. Insights derives used/thrown-away/past-date/given-away counts,
used-versus-wasted proportion, frequently wasted categories (only after
enough data), a 7-day window, and a used-streak — all from local history only,
with a clear-history action in Settings and empty states throughout. Pending
macOS validation (`xcodebuild build` and `xcodebuild test -scheme Use` with
an available simulator) plus physical-device checks for on-time delivery,
tap deep links, and timezone behavior.

## Milestone 7 — Meals prototype

Deliver:

- Recipe models.
- Ingredient normalization.
- Make Now.
- Almost Possible.
- Urgency ranking.
- Mock or bundled provider.
- Experimental remote boundary.

Gate:

Offline tests cover ranking and provider failure.

### Progress

Status: implemented on 2026-08-08. Canonical ingredient registry with EN/DA
aliases, pure local matching (satisfied / uncertain quantity / insufficient /
missing), Make Now and Almost Possible sections, urgency-first deterministic
ranking with an in-session recency penalty, unknown-quantity uncertainty
wording, bundled curated recipes (a strict-validated JSON library of 12
EN/DA dishes) plus a mock provider behind the `RecipeProvider` protocol,
wide recipe cards with match pill and explicit missing/uncertain lines, an
ingredient detail sheet, graceful provider-unavailable and empty states, and
domain tests for normalization, coverage, ranking, recency, and provider
failure. A network provider remains a documented seam only; no recipe request
or key ships in v1. Validated on the mac on 2026-08-08: `xcodebuild build`
clean, 239/239 unit tests passing serially, and `MealsFlowUITests` green
against a freshly uninstalled booted simulator (the older UI suites remain
order-dependent across runs because they never reset their own state — a
pre-existing issue outside this milestone).

## Milestone 8 — Design polish and TestFlight

Deliver:

- Home hero.
- Glass navigation.
- Recipe presentation.
- Empty states and mascot.
- Accessibility.
- Performance.
- Migration tests.
- Device validation.
- TestFlight metadata and build.

Gate:

Regular personal use is stable.


---

## 2026-12-27 — Quality recovery and next development slices

Source baseline: `main` at `9c0992407928d0f716b096630aa2428615d6c10d`.
The August test counts under individual milestones are historical, not a
current green release gate. Milestone 8 is not complete. Prioritize a correct,
fast manual and camera inventory loop before system integrations. Preserve
native SwiftUI, local SwiftData, approved visual direction, offline fallback,
optional quantities, and distinct date semantics.

Priority: P0 integrity and release blockers; P1 core-use reliability/UX;
P2 polish and daily convenience; P3 later gated platform integrations.
“Candidate” means implemented in source with regression coverage; it does not
mean Xcode/SwiftData/device validation has passed. See
[quality audit](QUALITY_AUDIT_2026-12-27.md).

### M8A — Data integrity and state recovery (P0)

- [x] Candidate: atomic removal and undo, stale removal guard, fail closed on
  legacy history/active collisions. Stage history before delete in one save;
  roll back both on failure. No schema change.
- [x] Candidate: a different scanned product cannot inherit the prior product's
  date/quantity; recent food selection clears prior scan identity; preserve
  selected destination.
- [x] Candidate: successful recipe-provider retry immediately rematches the
  latest inventory; no duplicate concurrent load.
- [x] Source candidate: complete original-input undo snapshot and pure
  exact-ID destination/rank planner, plus test-only V2 history fields and a
  disposable on-disk proof comparing the five V1 entities before/after copy
  migration. Four portable planner regressions pass.
- [ ] Release blocker: run the isolated native V1→V2 migration proof, verify
  the actual previously shipped schema identity and all-field removal/undo
  roundtrip, integrate into the active model/factory and archive only after
  success. See [migration design and gates](UNDO_MIGRATION_DESIGN.md).
  No mutation to live V1 or deletion of legacy conflicts.
- [x] Candidate (M8A second slice): validate the entire proposed layout before
  any mutation; create unit + template in one save, validate all retile geometry
  before writing, preserve old geometry on rejection. Three pure geometry and
  four native persistence regressions added; native store tests pending.
- [x] Candidate: one arrival-order policy for add/edit/move/undo, retain gaps
  after removal and stable date/UUID tie-breaks for legacy ranks. Three pure
  placement tests pass; native repository tests remain pending.
- [x] Candidate (M8A second slice): explicit permission/lookup state and
  cancellation, first barcode wins, dated OCR session identity, manual
  classification on provider failure, parent-owned root/nested scanner
  navigation; selected storage preserved. Six deterministic portable race
  tests pass; native flow and two new UI scenarios remain pending.
- [x] Candidate: camera availability, start failure and runtime error return
  to manual entry/date, stop on transition and reject stale callbacks. Four
  additional portable camera-state tests passed; actual VisionKit start/stop,
  root/nested completion and one final saved item remain device gates.
- [x] Candidate: DEBUG simulator-only in-memory UI store, isolated defaults,
  mock notifications and scanner; correct unit-row navigation and test IDs.
- [ ] Run full native unit and UI targets twice with no personal data touched.
- [ ] Confirm candidate on Xcode and on a physical iPhone before merging; test
  injected SwiftData failures, fast repeated taps, detail-view navigation,
  relaunch and migration. No uninstall/reinitialization of the user's store
  as a migration strategy.

### M8B — Daily flow, accessibility and reliable reminders (P1)

- [x] Candidate: urgent-first Home, adaptive glass tabs and separate scan
  action, intrinsic text, safe-area inset and reduced-motion/transparency
  support. VoiceOver, compact width, landscape, dark/light, contrast and
  last-row/undo-banner reachability remain native layout gates.
- [x] Candidate: resumable offline setup with existing storage/item progress,
  fridge and freezer templates, local profile initials and category editing
  with recalculation preview, preserved printed/frozen/manual/opened dates.
  Native navigation, persistence and relaunch tests pending.
- [x] Candidate: versioned bounded JSON backup to user-selected Files, optional
  history, strict validation and immutable preview; explicitly confirmed
  restore only into empty inventory/storage/history, no merge or upload.
  Separate cache/history controls and typed double-confirm all-data reset.
  Eight portable archive tests pass; native atomic backup/reset failure
  and file-picker acceptance pending.
- [x] Candidate: finite rolling 14-day local summaries projected at each
  fire date, replace managed generations on mutation/settings/foreground,
  explicit consent and latest-wins cancellation, finite horizon disclosed.
  Eight portable regression tests passed; native OS limit, delivery,
  permission, time-zone and cancellation acceptance remain open.
- [x] Candidate: searchable active inventory by name/category/location or
  brand with ID-based filters and stable projection, results open exact item;
  optional remaining fraction read/edit as independent atomic action. Five
  portable search tests and three setup/remaining-input tests pass; native
  keyboard, list layout, edit and persistence acceptance pending. Full undo
  of remaining fraction requires the separate V2 snapshot migration.

### M8C — More useful recipes and faster restocking (P2)

- [x] Candidate: responsive horizontal/larger-text vertical lazy cards,
  original local vector illustrations for 12 curated recipes with neutral
  unknown fallback, explicit uncertainty and accessible labels/identifier.
  Versioned bounded local 14-day recency preference. Fix empty packages
  treated as full and double conversion of mixed-unit sums; canonical
  inventory index once per recipe catalogue. Native visual/identifier and
  real-device performance acceptance remains pending.
- [x] Candidate: Unload Groceries on Home, shared scan/manual draft with
  editable date/destination, explicit save, next scan/manual, count/Done,
  five successful recent destinations, last-add undo guarded by current
  repository-issued session permit and exact record snapshot. Three portable
  tests pass; four native persistence tests and a UI flow pending. Known
  <15 s / unknown <30 s are device measurement targets, not claims.
- [x] Candidate: deterministic 100/1,000 record fixtures, portable host
  benchmarks, cached search keys and catalogue index, same-schema V1
  disposable persistence timing fixture. Real scrolling/startup/camera and
  cross-version migration timings remain native gates.
- [x] Candidate: [consolidated release checklist](RELEASE_ACCEPTANCE.md)
  and bundle version/build display.
- [ ] Execute native full build, full UI tests twice and consolidated physical
  acceptance; TestFlight only after passing.

### M9 — Quick Scan system integration (P3; after the core flow is stable)

The October project discussion requested Home/Lock Screen widgets, Controls,
Action button and a compact fast-add route. No such extension target is in
the audited tree. Implement in bounded steps:

- [x] Candidate: centralized typed quick routes for scan, manual add, Going Bad,
  item details, validated scan-to-compartment and grocery mode. Strict proposed
  app URL parsing, bounded queue, active scene and local/root modal gates,
  missing destination requires explicit storage selection and save-time
  revalidation. No destructive routes. Native transitions remain pending.
- [x] Candidate: read-only aggregate widget value model, strict bounded
  snapshot and default-off privacy policy (generic Lock Screen and uncertain
  surface). Seven portable routing/privacy tests pass. No shared container,
  scheme registration, actual widget/control target or entitlement activated.
- [x] Investigated LockedCameraCapture and Apple App Intents/WidgetKit
  requirements: [platform design and native gates](SYSTEM_INTEGRATION_M9.md).
  Camera-only session, OS-authenticated continuation, no inventory/network
  or ordinary group access when locked; use authenticated scanner fallback.
- [x] Dormant source samples: static navigation-only Home/Lock widgets and
  authenticated fixed-enum Controls/intent scene handler, excluded from current
  targets and compile-gated; no inventory or app-group access.
  See [native setup](../NativeIntegrationCandidates/README.md).
- [ ] Native extension/Control/WidgetKit activation and signing capability:
  requires actual Xcode/SDK, approved app-group/capability/profile if needed,
  and physical redaction, launch and authentication verification. No account,
  CloudKit, pantry, backend or external AI provider expansion.

Promotion gate: full native build, relevant unit/persistence/UI tests,
migration and data preservation, physical iPhone acceptance (camera, date
confirmation, accessibility, notifications, storage, undo), before TestFlight
or main merge. 

Third slice: all 141 Swift source files parsed and 101 portable Swift Testing tests in nine suites passed. Run `python3 tools/check_portable_swift.py --swift /path/to/swift` for the portable subset; native gates remain mandatory. The December rolling schedule supersedes Milestone 6's historical single-occurrence description.

Fourth slice: 165 Swift files parsed; 128/128 portable tests in 14 suites passed. New standalone backup, reset, storage-order and remaining-fraction native tests are not executed. The full undo V2 schema and native migration gate remain open. No TestFlight or main merge.

Fifth slice: 176 Swift app/test files parsed, 142/142 portable tests in 17 suites passed. Host benchmark medians recorded in the quality audit. Native SwiftData migration, WidgetKit/Control/LockedCameraCapture activation, full native tests and physical/TestFlight gate are still outstanding.

Final source batch: 180 app/test Swift files parsed; 146/146 portable tests in 18 suites passed, plus syntax parsing of both dormant widget/control files with compile guards enabled. All feasible standalone/source recovery slices are now present. Native full tests, V1→V2 proof/integration, enabled system-extension build/signing/physical acceptance and TestFlight remain explicit blockers; there is no release promotion or user-store migration.
