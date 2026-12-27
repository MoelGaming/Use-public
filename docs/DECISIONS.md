# Use — architectural decision log

## 2026-08-04 — Native iPhone application

**Status:** Accepted

**Context:** The first release targets iPhone only and needs direct camera,
notification, drag, accessibility, and local persistence integration.

**Decision:** Use Swift and SwiftUI, targeting iOS 26.

**Consequences:** Best native integration and smaller architecture surface;
Android requires a separate later implementation.

---

## 2026-08-04 — Local-first SwiftData persistence

**Status:** Accepted

**Decision:** Keep core inventory in SwiftData on one device. Do not enable
CloudKit in v1.

**Consequences:** No account or server cost; no automatic device or household
sync in v1. Schema must remain migration-ready.

---

## 2026-08-04 — Manual fallback is mandatory

**Status:** Accepted

**Decision:** Barcode, product lookup, date OCR, recipe provider, camera, and
notifications cannot block the inventory workflow.

**Consequences:** Every intelligent feature needs an explicit fallback and
associated tests.

---

## 2026-08-04 — Date semantics remain distinct

**Status:** Accepted

**Decision:** Preserve use-by, best-before, opened estimate, freezer quality
estimate, manual recommendation, and unknown printed date as separate types.

**Consequences:** More model fields and copy rules, but safer and more honest
behavior.

---

## 2026-08-04 — Quantity remains optional

**Status:** Accepted

**Decision:** Unknown quantity is a supported state.

**Consequences:** Recipe matching must use uncertainty wording and cannot assume
sufficiency.

---

## 2026-08-04 — Visual map is approximate

**Status:** Accepted

**Decision:** Store compartment and ordering, not exact package dimensions.

**Consequences:** Simpler interaction and data; include list and accessible move
alternatives.

---

## 2026-08-04 — Recipe provider is abstracted

**Status:** Accepted

**Decision:** Build local matching and mock/bundled providers before any public
AI provider.

**Consequences:** The beta can work without paid infrastructure; public AI later
requires key protection and quotas.

---

## 2026-08-04 — OpenCode instructions load lazily

**Status:** Accepted

**Context:** Large always-loaded documentation increases context and cost.

**Decision:** Keep concise rules in root `AGENTS.md`. Larger files are loaded
only when relevant. Do not list every planning file in OpenCode's always-loaded
`instructions` setting.

**Consequences:** Agent prompts and commands must name relevant documents;
reduced repeated token use.

---

## 2026-08-04 — Milestone 1 foundation implementation

**Status:** Accepted

**Context:** The repository contained a single app target with no test targets
or schema. Milestone 1 requires a buildable shell, design tokens, SwiftData V1
container, app environment, typed navigation, and test targets.

**Decision:** Implement Milestone 1 using:

- Synchronized folder groups (`PBXFileSystemSynchronizedRootGroup`) for the
  app and both test targets so new files require no project-file edits.
- A shared `Use.xcscheme` so `xcodebuild test -scheme Use` runs without manual
  scheme setup.
- `UseSchemaV1: VersionedSchema` as the migration-ready V1 schema.
- Swift Testing for unit tests and XCUITest for the launch smoke test.
- `AppClock` protocol injection and MainActor default isolation matching the
  existing project settings.
- Centralized `UseColor`, `UseSpacing`, `UseMetrics`, and `UseTypography`
  tokens per the design system.

**Consequences:** New app and test files are auto-included in their targets;
the project file stays stable. Test targets mirror app build settings. The
bundle identifiers stay `Use.Use`, `Use.UseTests`, and `Use.UseUITests`.

**Affected files or features:** `Use.xcodeproj`, `Use/`, `UseTests/`,
`UseUITests/`.

---

## 2026-08-05 — Milestone 2 manual inventory implementation

**Status:** Accepted

**Context:** Milestone 2 delivers a usable manual inventory without camera
features. The V1 schema already contained every needed record, so no schema
change or migration was required.

**Decision:** Implement using:

- `StorageRepository` and `FoodRepository` owning multi-step mutations per
  `ARCHITECTURE.md` section 7; views never write directly.
- A removal transaction that persists the history snapshot before deleting
  the active record, returning a durable `undoToken` (PRD-REM-003/004).
- Undo that reconstructs the item from the snapshot, restores the original
  unit and compartment when they still exist, falls back to the unit's
  unassigned area otherwise, and deletes the history event on success so
  statistics never double count. A second undo is a no-op.
- A transient `RemovalUndoCenter` banner (10 seconds) for the undo affordance;
  the token remains durable on the history record.
- `AddItemDraft` as a plain value type: no partial persistent record exists
  before confirmation.
- `ItemDateChoice` (`reviewLater` or `manual(date, kind)`) as the bounded
  milestone-2 date input. Use-by, best-before, and unknown printed dates keep
  distinct semantics and map to `printedUseBy`, `printedBestBefore`, and a
  review state; the full shelf-life engine is milestone 3.
- `ItemQuantity` with a validation rule that rejects zero and negative
  values, keeping unknown quantity (`nil`) distinct from zero.
- `LocalRecentFoods` deriving suggestions from active items and history
  snapshots, plus a static `FoodCatalog` of generic categories with an
  "unknown" fallback. No new storage is introduced.
- Compartment "simple initial layouts" as deterministic full-width stacked
  rows (`LayoutTemplates`); free-form layout editing is milestone 4.

**Alternatives considered:** Undo via a persistent activity list (deferred);
requiring a date before save (rejected as slower than the review-later
state); a separate recent-foods table (unnecessary duplication).

**Consequences:** Undo after a storage unit was deleted recreates a unit with
the same name and kind; items are never silently detached. Deleting units or
compartments is blocked while items remain. New files are auto-included via
the synchronized folder groups.

**Affected files or features:** `Use/Persistence/Repositories/`,
`Use/Domain/`, `Use/Features/Storage/`, `Use/Features/AddItem/`,
`Use/Features/ItemDetails/`, `Use/Features/Removal/`, `Use/Features/Home/`,
`Use/App/`, `UseTests/`, `UseUITests/`.

---

## 2026-08-05 — Versioned sourced shelf-life rules with a pure engine

**Status:** Accepted

**Context:** Milestone 3 introduces dated recommendations. Guidance must be
deterministic, updateable without a schema migration, and never presented as a
safety guarantee.

**Decision:** Ship a bundled, versioned ruleset
(`Use/Resources/ShelfLifeRules/shelf_life_rules_v1.json`, schema version 1,
ruleset version `2026.08.1`) containing 12 sourced rules with publisher, title,
URL, and retrieval date. A pure, deterministic `ShelfLifeEngine` computes the
recommendation from injected inputs (clock and calendar); SwiftData and
SwiftUI layers never compute shelf life. Precedence: manual date > freezer
quality estimate (frozen date) > fridge earlier-of printed/opened > category
estimate > review. Opening preserves the printed date; recalculation never
writes it. `manualRecommendationDate` outranks every automated path and is
immune to rule updates. The ruleset version is stored in `UserDefaults`
(`shelfLifeRulesetVersion`); on change, `recalculateEstimateDrivenItems()`
recomputes only non-manual items once.

**Alternatives considered:** Remote rule updates (deferred, needs a backend);
storing the version in the schema (rejected — no migration needed); estimating
from the added date when opening (rejected — dishonest guidance).

**Consequences:** Every rule must carry source metadata; engine behavior is
unit-tested including DST transitions; rule changes require a JSON update plus
recalculation, not a schema change.

**Affected files or features:** `Use/Domain/ShelfLife/`,
`Use/Persistence/Repositories/FoodRepository.swift`,
`Use/Persistence/Models/FoodItemRecord+ShelfLife.swift`,
`Use/App/AppEnvironment.swift`, `UseTests/`.

---

## 2026-08-05 — Freshness projection and Going Bad are presentation layers

**Status:** Accepted

**Context:** PRD-GOB requires urgency sorting, filters, and review states
without conflating "due" with "unsafe".

**Decision:** `FreshnessProjector` derives five states (fresh, use soon, due
today, past, requires review) from the persisted recommendation using local
calendar days (`UseConstants.useSoonDays = 3`), never elapsed hours.
`GoingBadSorter` orders deterministically: requires review, then past
(earliest first), due today, use soon, fresh, with name tie-breaks. Going Bad
is pushed from the Home "Needs attention" entry via `NavigationLink` — no new
tab, no router change.

**Alternatives considered:** A new tab (rejected — the tab bar is frozen);
sorting by raw `Date` (rejected — DST breaks day semantics).

**Consequences:** Home and detail views show a non-color freshness badge with
icon + text, a frozen-context marker, and explanation copy; UI tests cover the
push and filter state.

**Affected files or features:** `Use/Domain/ShelfLife/FreshnessProjection.swift`,
`Use/Domain/ShelfLife/GoingBadSorter.swift`,
`Use/Features/GoingBad/`, `Use/Features/Home/HomeView.swift`,
`Use/DesignSystem/Components/FreshnessBadge.swift`, `UseTests/`.

---

## 2026-08-05 — Mark as Opened is a first-class editable event

**Status:** Accepted

**Context:** PRD-OPE-001..004: opening must be quick, its date editable, the
original printed date preserved, and the recommendation recalculated
immediately.

**Decision:** `OpenedDateSheet` presents a date picker (defaults to today),
"Save", and "Remove opening" when an opening exists. `FoodRepository`
`markOpened` / `updateOpenedDate` / `clearOpened` write `openedAt`, recalculate
via the engine, and never modify `printedDate` or `printedDateKind`. The
recommendation becomes the earlier of the printed date and the opened estimate.
Undo after removal restores the opening snapshot.

**Alternatives considered:** Opening as a storage-field edit (rejected — it is
an event with its own lifecycle); auto-selecting today with no picker
(rejected — the date must stay editable per PRD-OPE-002).

**Consequences:** Detail view and Going Bad rows offer "Mark as opened" only
for unopened fridge items; freezer items route through the frozen-date flow
instead.

**Affected files or features:** `Use/Features/ItemDetails/OpenedDateSheet.swift`,
`Use/Features/ItemDetails/ItemDetailView.swift`,
`Use/Features/GoingBad/GoingBadView.swift`,
`Use/Persistence/Repositories/FoodRepository.swift`, `UseTests/`.

---

## 2026-08-05 — Visual storage: one free-form layout with counted corridors

**Status:** Accepted

**Context:** Milestone 4 (PRD-MAP-001..005, PRD-STO-003/004) introduces a
visual map. The map must stay approximate (no package dimensions), support
drag movement, and never lose an item or strand it in an invalid zone.

**Decision:** Implement using:

- A zone selector (horizontal cards with count and non-color urgent marker)
  plus a per-zone item grid with a list-view alternative and accessible Move
  actions, so movement never depends on drag.
- Free-form layout editing as a distinct mode (PRD-STO-003): the canvas shows
  normalized zone rectangles that are dragged to reposition and resized with a
  corner handle, snapping to a 1/12 grid with a minimum extent; layouts that
  are zero-size, out of canvas, missing a zone, or contain a foreign zone
  cannot be saved with stored error copy (PRD-STO-004).
- Movement as a single repository path (`moveItem`) limited to one storage
  unit; a successful drop persists the new compartment and appends the item
  to the target's arrival order. Drops are non-optimistic: a failed drop
  returns failure so SwiftUI restores the original location, and a failed
  move surfaces an alert (e.g., cross-unit) rather than silently detaching.
- Occupied compartments cannot be deleted; the UI explains resolution via
  "Move or remove items first".
- Starting-layout templates (`empty`, `standardFridge`, `standardFreezer`)
  applied idempotently when a unit is created or applied to an empty unit;
  each zone keeps rendered corridor location in the existing normalized
  geometry fields — no schema change or migration.
- Bundled category illustrations with a fallback chain (category SF symbol →
  generic package illustration → initials), keeping identification possible
  when no image exists.

**Alternatives considered:** Numeric per-zone geometry tables with apply
buttons (rejected — slower than direct manipulation and without immediate
visual feedback); freehand unconstrained dragging (rejected — must snap and
stay in canvas); per-item custom layout (deferred — v1 is zone-level only).

**Consequences:** Both unit tests and UI tests cover movement persistence,
invalid destinations, occupied-zone deletion, layout save validation, and
accessible movement. Layout editing remains a distinct pushed mode in the
router; zones list management (rename, reorder) lives in a management sheet.
Haptics fire on successful/rejected movement and layout save. Drag haptics
and full drag feel require physical-device validation.

**Affected files or features:** `Use/Features/Storage/`,
`Use/DesignSystem/Components/CategoryIllustrationView.swift`,
`Use/Services/Haptics/`, `Use/Persistence/Repositories/StorageRepository.swift`,
`Use/App/`, `UseTests/`, `UseUITests/`.

---

## 2026-08-06 — Milestone 5 scanning architecture

**Status:** Accepted

**Context:** Milestone 5 adds barcode scanning, product lookup, printed-date
OCR, and permission/offline fallbacks. Camera APIs only work on a physical
device, so every lookup, parsing, and fallback decision must be representable
in tests without a camera.

**Decision:** Implement scanning with:

- Native Apple frameworks only — `DataScannerViewController` (VisionKit) for
  barcodes and date text, AVFoundation for permission/capability checks, no
  third-party SDKs.
- Scan entry points on Home (`home-scan-button`) and the Add Item toolbar
  (`scan-entry-button`); a per-tab floating glass button is deferred to
  Milestone 8.
- Open Food Facts as the keyless external provider behind a
  `ProductLookupProvider` protocol, enabled by default-off setting, with only
  the fields the app uses retained from its responses.
- Local `BarcodeCacheEntryRecord` reuse from V1 (no migration) for both lookup
  caching and user corrections; user corrections always win and are never
  overwritten by provider data. Clearing the barcode cache never touches
  inventory.
- Status handling: an unknown barcode leads to generic manual classification;
  provider failure and camera denial expose explicit fallback states with a
  settings deep link; manual entry is always reachable.
- OCR in DA/EN/DE/SV where the recognized date and kind are a ranked
  suggestion only; the user must confirm (or skip) before anything is saved.
  Inferred years (missing century) and inferred words are surfaced explicitly.
- `UseLaunchSettings` launch-argument mock mode drives the same UI in the
  simulator (mock barcode, mock OCR text, canned lookup results, simulated
  camera denial), so XCUITest covers the whole flow without a camera.
- Live camera and OCR correctness is validated on a physical device only.

**Alternatives considered:** External barcode SDKs (rejected — tracked
phishing/privacy and dependency); always-on online lookup (rejected — offline
core inventory is a locked scope); auto-apply of OCR dates without
confirmation (rejected — `PRD-DAT-002`, OCR is never trusted implicitly).

**Consequences:** Deterministic unit, service, and UI tests cover lookup order,
cache precedence, date parsing for four languages, year inference, and
ambiguity. The Add Item draft derives from a `ScanOutcome` capturing
barcode/name/category/date; persisted items keep their barcode. Screenshot
entry is a Milestone-8 enhancement.

**Affected files or features:** `Use/Services/BarcodeScanning/` (model,
protocol, camera/mock views, launch settings), `Use/Services/ProductLookup/`,
`Use/Services/DateScanning/`, `Use/Persistence/Repositories/BarcodeCacheRepository.swift`,
`Use/Domain/ValueTypes/` (`ScannedBarcode`, `ScannedDateConfirmation`,
`ProductLookupResult`, `ScanOutcome`), `Use/Features/AddItem/` (scan flow
views/model), `Use/App/`, `Use/Features/Home/HomeView.swift`,
`Use/Features/Settings/SettingsView.swift`, `UseTests/`, `UseUITests/`.

---

## 2026-08-08 — Milestone 6 notifications and insights implementation

**Status:** Accepted

**Context:** Milestone 6 requires a local daily summary with no stale
reminders (PRD-NOT-001..004), a history dashboard with accurate statistics
(PRD-INS-001..003), and settings for notification preferences and history
reset (PRD-SET-001/002). Notification content is fixed at scheduling time, the
app has no backend, and statistics must stay deterministic.

**Decision:** Implement using:

- **Single next-occurrence scheduling.** The app keeps at most one pending
  request (`use.daily-summary`) for the next reminder time. It is cancelled
  and rescheduled with fresh content after every inventory/date mutation, on
  launch, and on foregrounding. Because a request's content is fixed when it
  is added, this horizon is the smallest that can guarantee the pending
  notification is never stale while the app runs. A rolling multi-day window
  was rejected: it multiplies stale-content risk without any device-side
  refresh mechanism. Limitation (documented, no backend by design): if the
  app is not opened again, the single pending request cannot be refreshed.
- **A `NotificationCoordinator` owning authorization, rescheduling, and taps.**
  `FoodRepository` gains a post-commit `onInventoryChange` closure so no view
  has to remember to reschedule; scheduling failure can never roll back an
  inventory mutation because it always runs after the successful commit. The
  coordinator (never one notification per item) projects urgency through the
  existing `FreshnessProjector`.
- **Explanation before permission.** The Settings toggle shows a
  confirmation dialog before the first `requestAuthorization`. A denial turns
  the preference back off and shows an inline denied state with an
  Open Settings link; in-app Going Bad is unaffected (PRD-NOT-004 acceptance).
- **Deep link via sheet.** `AppRoute.goingBad` presents `GoingBadView` as a
  modal sheet from the notification delegate (`NotificationResponseHandler`
  bridges `UNUserNotificationCenter` callbacks to the observable coordinator),
  leaving Home's push path untouched.
- **Insights from history snapshots only.** `InsightsCalculator` is a pure
  function over `HistoryEventInput`; donated is never waste. "Frequently
  wasted categories" appears only at or above 5 total waste events, showing
  at most 3 categories with at least 2 events each. The used "streak" counts
  consecutive calendar days ending today with a used event (a day without one
  resets it). Copy never claims money or environmental savings.
- **`dailyReminderTimeMinutes` as minutes-since-midnight `Int`** in
  `AppStorage` (`DATA_MODEL.md` §9 already names the pair of keys); a
  `MockNotificationScheduler` + launch-argument mock mode keeps every
  notification test off the real `UNUserNotificationCenter`, which cannot be
  subclassed and whose settings cannot be constructed in tests.

**Alternatives considered:** Rolling 7-day scheduling horizon (rejected —
stale risk and no refresh mechanism); deep link as a push on Home's stack
(rejected — requires lifting Home's navigation path into the router for the
whole app); per-item notifications (rejected — PRD-NOT-003); Counting
donated as waste (rejected — test plan defines waste as thrown away plus
expired).

**Consequences:** Unit and service tests cover the summary projection,
scheduling, cancellation, rescheduling, denial, statistics, thresholds,
streak, and history reset deterministically through fakes and a fixed clock.
Denied permissions never block the app. Setting the toggle or the time
reschedules immediately. Physical-device checks are required for real
delivery timing, tap deep links, and timezone/DST behavior.

**Affected files or features:** `Use/Domain/Notifications/`,
`Use/Domain/Insights/`, `Use/Services/Notifications/`,
`Use/Persistence/Repositories/FoodRepository.swift`, `Use/App/`,
`Use/Features/Settings/`, `Use/Features/Insights/`, `UseTests/`,
`UseUITests/`.

---

## 2026-08-06 — Barcode cache uniqueness enforced at repository level

SwiftData's `@Attribute(.unique)` does not reliably throw on raw duplicate
inserts during `save()` in the iOS 26 SDK; duplicates are silently remapped
instead. Relying on the attribute alone therefore cannot be tested.

**Decision:** `BarcodeCacheRepository` enforces uniqueness with a
`lookup(barcode:)` followed by insert-or-update, and a test asserts the
repository never creates a duplicate record. The `.unique` attribute was
removed entirely because SwiftData's store traps with a SIGILL during fetch
when a unique constraint coexists with several on-disk containers in one
process; the repository flow is the only source of truth.

---

## 2026-08-08 — Milestone 7 Meals prototype implementation

**Status:** Accepted

**Context:** PRD-REC-001..006 requires on-device recipe matching against the
current inventory with Make Now and Almost Possible sections, urgency
ranking, explicit missing/uncertain states, and a provider abstraction that
can later carry a network implementation. The beta ships no network recipe
service and no bundled key (PRODUCTION_PLAN §9, PRIVACY §3).

**Decision:** Implement using:

- **Structured domain models.** `Recipe`, `RecipeIngredient`
  (canonical key + display name + optional `RecipeAmount`), and
  `RecipeAnalysis` live in `Domain/Recipes/`; `InventoryItemInput`
  (name, quantity, remaining fraction, stored recommendation) is the pure
  input mapped from persisted records. No SwiftData or SwiftUI touches the
  matcher.
- **Curated canonical normalization.** `IngredientNormalizer` folds
  case/accents and matches against a curated EN + DA alias registry;
  unregistered inventory names never match (and are never guessed).
- **Cautious quantity verification.** `QuantityCompat` compares same-kind
  units with documented conversions (g/kg, ml/l/dl/cl). Aggregated partial
  items count only when every contributor is quantified; any unknown item
  forces `.uncertainQuantity` — confirmed insufficiencies are required before
  the matcher claims "not enough" (PRD-QTY-003).
- **Two sections + urgency-first ranking.** Make Now = nothing blocked
  (uncertain quantities allowed, marked); Almost Possible = present plus at
  least one blocker; zero-overlap recipes hidden. Ranking uses urgent
  ingredient count, then earliest urgent date, then section-specific
  closeness, then an in-session recency penalty (the session set lives in
  `MealsViewModel`; nothing is persisted), then title.
- **Read-only providers.** `RecipeProvider` protocol; `BundledRecipeProvider`
  (strict JSON validation, throws `UseError.recipeUnavailable`) and
  `MockRecipeProvider` (previews/tests). `FailingRecipeProvider` exists only
  as a test double. The protocol documents the future remote contract:
  minimal normalized payload, no identifiers/coordinates/history, strict DTO
  validation, never mutates inventory, no bundled key (PRD-REC-005/006).
- **Graceful UI.** Loading, empty-inventory, no-connection, and
  provider-unavailable states with a retry; recipe cards degrade to bundled
  artwork when an image is absent; detail sheet lists each ingredient's
  status with cautious wording.

**Alternatives considered:** Persisted suggestion history for the recency
penalty (deferred — no schema change in this slice; session-only satisfies
TEST_PLAN); per-recipe-can text matching against free-form item names
(rejected — unbounded and fragile); remote thumbnails now (rejected — no
image service exists until Milestone 8).

**Consequences:** Matching is fully offline and deterministic; UI tests only
exercise the bundled path. Physical-device check: none specific beyond the
beta device pass for card layout at small widths.

**Follow-up rulings (same slice, 2026-08-08):**
- A recipe line without an amount is satisfied by plain presence, even when
  the inventory item's own quantity is unknown — the marker stays reserved for
  recipe lines that actually require a quantity.
- Alias matching folds multi-word phrases as contiguous token runs
  ("Minced beef" → `minced`, not `beef`), and the ranking tie-break uses
  `caseInsensitiveCompare` so the output is stable across locales (Danish
  collation would otherwise sort "Aa" as "Å" and reorder recipes at random).
- Meals UI tests use `-USE_NOTIFICATION_MODE mock` and run against a freshly
  uninstalled app; the app-side `-USE_RESET_STATE` hook added during
  debugging was removed again since the harness no longer needs it.

**Affected files or features:** `Use/Domain/Recipes/`,
`Use/Services/RecipeProviders/`, `Use/Resources/Recipes/`,
`Use/Features/Meals/`, `Use/Persistence/Models/FoodItemRecord+Recipe.swift`,
`Use/App/AppEnvironment.swift`, `UseTests/`, `UseUITests/`, `docs/`.

---

## Template

```text
## YYYY-MM-DD — Decision title

Status:
Context:
Decision:
Alternatives considered:
Consequences:
Affected files or features:
```


---

## 2026-12-27 — Quality recovery before release features

**Status:** Candidate; native validation pending.

**Decision:** Replace the two durable writes in removal / undo with a single
SwiftData save after staging both mutations; failed commit rolls back both.
Refuse legacy active/history conflicts without overwriting either record.
This preserves the original history-first intent without leaving contradictory
durable state between saves. Full metadata snapshots and original location
identity require a separate versioned schema migration. No schema change
now.

A scan outcome replaces product-specific identity, printed-date choice, and
quantity for a different barcode; destination remains selected. Selecting a
recent food starts a manual product rather than editing the preceding scanned
barcode. Meals retry matches the latest inventory input after recovery; one
provider load may be in flight.

**Validation:** Add targeted regression coverage; native Xcode/SwiftData/UI
device gates remain open. Linux checks only cover portable source and logic.

**Affected:** FoodRepository, AddItemDraft/AddItemView, MealsViewModel and
their tests. Keep main, product scope, permissions and personal data unchanged.


---

## 2026-12-27 — Storage transaction and scanner ownership hardening

**Status:** Candidate; native validation pending.

Prevalidate full layout input against exact compartment IDs and rectangle
bounds before staging writes. Initial unit and starting template are staged
together in a single save, preserving rollback; empty template application
is a no-op. Existing layout behavior and schema remain unchanged.

A scan flow owns one barcode, one active lookup identity, and a distinct OCR
session per date-scanning phase. Use a typed lookup boundary for deterministic
test fakes; preserve production cache/provider order. Flow parent decides
whether completion/manual/cancel should transition within a root sheet or
close a child sheet; the scanner does not dismiss an unknown ancestor. Save
still happens only through the Add Item form.

Three geometry and six pure scan-race regressions passed on Linux; four
new native storage regressions and two UI scenarios await Xcode. No additional
permissions, network routes, app targets or schema changes.


## 2026-12-27 — Rolling local reminders, camera fallback and test isolation

**Status:** Candidate; native validation pending.

Supersede the historical single-next-occurrence rule with at most 14 local calendar occurrences projected at their fire dates, skipping empty summaries. Replenish on foreground, launch and changes; disclose offline limit. Unique managed generation IDs and serial latest-wins intent prevent late asynchronous actions from re-enabling disabled reminders. Request authorization only after explicit user consent; do not persist enabled before success. Never call remove-all.

Camera unavailability/start/runtime errors transition to manual entry or manual date; validate current session and preserve resolved product and destination. Native UI tests use only a DEBUG simulator opt-in memory store and isolated defaults with mocked scanner/notifications, replacing historical uninstall-based setup. Home prioritizes urgency and action, separate adaptive navigation/scan targets and existing safe-area mechanism. No new permissions or schema change. 101 portable tests passed, native acceptance remains open.


## 2026-12-27 — Local-first daily-use workflows and safe archives

**Status:** Candidate; native verification pending.

Use stable per-location arrival ordering with no bulk reindex, deterministic ties and fail-closed overflow. Remaining amount is separate explicit update (nil unknown, 0 empty, 1 full); it does not delete the item, and confirmed empty packages do not satisfy any recipe. Existing V1 history remains unchanged until frozen V1/additive V2 can be verified against a real on-disk fixture. Do not claim full undo or promote until migration is validated.

Guide is optional and resumable using durable storage/item progress; local profile contains only initials. Category correction previews the recomputed recommendation, preserves independently confirmed lifecycle/date inputs. Read-only search matches local generic name, category, brand and location with exact IDs for filters.

Versioned JSON backups include storage and active items, optional history; intentionally omit preferences and cache. Explicit file selection is not automatic sharing. Strict bounded codec, immutable preview, restore into empty storage/inventory/history only with separate confirmation; no silent merges or replacement. Reset is a distinct typed-confirmation action, one durable transaction, preferences/managed reminders only cleared afterward. Existing external backup files remain untouched.

Recipe cards use original local drawings, no network/third-party artwork. Recency stores at most 32 known recipe IDs over 14 days in local versioned preferences, no schema migration necessary and no external user tracking. Native acceptance remains required.


## 2026-12-27 — Grocery session and authenticated quick navigation

**Status:** Source candidate; native verification pending.

Grocery mode keeps a shared user-confirmed AddItem model, no automatic save. Persist only five recent valid destination UUID pairs after successful save. Last-add undo requires a repository-issued current-session permit and exact unchanged item/metadata; no history event, no arbitrary delete, explicit confirmation. Revoke on Done. Data reset clears preference only after successful durable deletion.

Typed route parser and in-memory queue support navigation only; no URLs/scripts/data-changing shortcut. Resolve against freshly read IDs while active, do not overwrite local or root sheets; stale destination forces explicit location picker before confirmed save. App route handler is source-only; external scheme not registered. Widget value snapshot is opt-in and aggregate-only, generic Lock Screen always, fail closed with stale/redacted/invalid data. App Groups, controls and locked camera are native capability/signing gates, not silently enabled. Locked camera uses OS authentication and camera-only payload; ordinary authenticated app remains fallback.

Performance host tests use deterministic fixtures, warm-up and medians; avoid assuming system-level UI or device speed from Linux.
