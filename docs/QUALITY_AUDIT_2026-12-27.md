# Use quality audit — 2026-12-27

Audited source: original private project baseline (historical commit IDs in this report refer to the prior development history, not to commits in this public snapshot).
Basis: actual repository tree and code, PRD, design system, test plan and
known-issues documents; the original Food Management planning conversation
adds the later Quick Scan/widget/grocery workflow. This is a source review,
not a device-screen inspection. No production data was accessed or changed.

## Candidate implemented

| Priority / finding | Evidence and reproduction | Correction and regression |
| --- | --- | --- |
| P0 removal/undo can partially commit (source-confirmed) | `FoodRepository.removeItem` and `undoRemoval` called save twice; a second-save failure could leave both active item and removal event, or restored active item with usable token. Repeated UI removal may retain deleted model. | Stage both changes, single save, rollback on failure; check same-context active identity before dereferencing; refuse legacy conflicts without deleting either record. Five SwiftData tests: one save per action, failed removal/undo verify current and fresh contexts, duplicate stale remove and legacy conflict. |
| P0 stale scan date/identity (source-confirmed) | `AddItemView.applyScanOutcome` only set manual date on success, so scan A with confirmed date → scan B with Skip could retain A's date. `apply(recent)` changed name/category but retained scanned barcode/provider, risking wrong cached correction. | `AddItemDraft.applyScan` resets date and quantity for a different scanned barcode; recent resets scan identity/date/quantity/brand, destination retained. Two portable draft regressions and native scan tests added. |
| P1 Meals retry (reproduced) | `MealsViewModel.retry` loaded recipes but did not rematch; initial provider failure then success left compatible recipe list empty until update. | Store latest input, avoid duplicate in-flight load, rematch after success. New regression fails on baseline (empty `makeNow`) and passes on candidate. |

No schema, project setting, entitlement, build version, network feature or
certificate changed. Full metadata undo is deliberately not labelled fixed.

## Remaining findings

| Severity/status | Evidence | Next acceptance |
| --- | --- | --- |
| P0 source-confirmed missing undo metadata | `FoodHistoryEventRecord` / `FoodRepository.undoRemoval` reconstruct from names and partial fields; barcode, unit, notes, remaining fraction, input/package/icon/source identity and original location UUID are not all represented. | Add versioned snapshot with explicit old-data fallback; roundtrip all fields, same-name/renamed/deleted storage, exact placement. No overwrite of active record. |
| P0 source-confirmed rejected/partial storage mutation paths | `StorageRepository.updateLayout` mutates compartments before all proposed rectangles/foreign IDs are validated; later invalid input can leave prior staged mutations eligible for autosave. `createUnit(startingLayout:)` uses two saves. Count-based arrival positions can tie after deletion. | Complete validation first; atomically stage layout and template; injected save failure; unchanged geometry after invalid edits; deterministic order after move/remove/undo. |
| P0 documented test-suite blocker | `docs/KNOWN_ISSUES.md` records ~20 earlier UI failures from persisted state and stale navigation, separate from standalone Meals. | Use test-only isolated store/mock notifications and correct navigation; run full native suites twice. Historical 239/239 unit results do not prove this candidate. |
| P1 source-confirmed scanner callback risk; native behavior unverified | `ScanFlowModel.handleScannedBarcode` lacks adequate state guard; async lookup can apply a stale result. `ScanFlowRootView` embeds the flow's own dismiss; root vs nested navigation may dismiss the wrong sheet. | Generation/step guard, cancellation, rapid A/B callbacks and manual fallback; verify root and nested paths produce one prefilled draft. |
| P1 source-confirmed category editing gap | `ItemEditView` exposes name but no category selector, even though its draft includes category. | Correct existing category without losing dates or location; deliberate recalculation and explanations. |
| P1 documented reminder horizon / potential race | `NotificationCoordinator.refreshIfEnabled` schedules only the next occurrence based on current urgency; app unopened afterwards does not automatically refresh. Async work may schedule after disable. | Finite rolling local schedule using projected fire date; clear and regenerate after mutation; generation guard, offline limit disclosed; device timezone/DST and permission/disable tests. |
| P1 source-confirmed required features incomplete | `RootView` / `SettingsView`: no dedicated resumable onboarding and export is a placeholder, local profile/avatar not interactive; privacy/data management scope incomplete. | PRD-ONB001–005, PRD-SET001: offline guided setup, resume/relaunch, versioned export/restore preview and safe destructive confirmation; local profile. |
| P1 source-confirmed design deviation / visual hypotheses | `FloatingTabBar` fixed 10 pt labels and 52 pt height, embedded scan; `RootView` uses safeAreaInset so overlap is NOT confirmed. `HomeView` half-height hero, static avatar and storage chips before urgent preview. | Adaptive targets and text, separate scan, urgent-first hero/status/action, no hidden last row; actual small iPhone, accessibility sizes, landscape, VoiceOver and contrast are required. |
| P2 documented recipe accessibility/polish | `RecipeCardView` identifier not exposed in historical UI suite. All bundled cards have placeholder artwork; fixed width can clip on small/large text (not confirmed visually). Recency currently scoped to transient view model and may reset on tab switch. | Responsive card or vertical accessibility fallback, stable identifier, licensed local artwork, explicitly scoped recency; no external provider added. |
| P2 proposed daily workflow | Current inventory and scan flow lacks rapid unload flow and persistent recent destinations; search/filter and speed targets unfinished. | Shared confirmed add workflow, recent location only after successful save, next scan, count/undo/Done, optional date/quantity; measure actual device timings. |
| P3 feature gap relative to prior plan | No widget, control or locked-camera target in audited project. | Typed routes, privacy-preserving read-only widget snapshots and App Intents, no destructive widgets; validate official platform APIs and entitlements; no locked inventory/network. Defer until core gate passes. |

## Validation actually performed

- Independently fetched all 140 tracked Swift app/unit/UI test files at the
  exact baseline, verified Git blob identities and parsed all with Swift
  6.4.4. Replaced only intended candidate files and parsed all 140 again.
- Downloaded official Debian 13 Swift 6.4.4 archive and matched previously
  signature-verified SHA-256
  `201f8c92f8e44b1553d0491f6a4eb411f92266c2ff6d875c6293342fdda9e767`.
- Compiled a temporary dependency-free Linux Swift package using Swift 5 mode
  and MainActor default isolation (matching relevant Xcode settings). Used
  actual recipe domain/provider/service/MealsViewModel and complete
  RecipeMatchingTests; separated the exact AddItemDraft and
  RecentFoodSuggestion value types and two new test methods from their
  platform-dependent files, retaining the original date/clock helpers.
  Ran `swift test -j 2 --disable-sandbox` inside the isolated package:
  **18 Swift Testing tests, 18 passed, 0 failed** (16 recipe tests including
  new retry, 2 draft tests). Initial compile identified a global actor test
  double mismatch; corrected it to a MainActor-isolated class before final
  run. No product files were changed to accommodate Linux.
- Negative regression: replaced only MealsViewModel in the temporary package
  with original version, ran the new retry test with
  `--filter successfulRetryMatchesInventoryWithoutAnotherUpdate`.
  Exit 1 and observed `makeNow == []`; restored candidate and reran all 18
  with exit 0. No assertions disabled.
- Native SwiftData tests (five newly added), SwiftUI layouts, VisionKit/camera,
  haptics, notifications and physical launch were **not** executed. Linux
  source parse is not an iOS SDK compile. No device/signing/profile operation,
  no app install, no GitHub Actions runner used.

## Native validation and release acceptance

Discover Xcode scheme and real simulator via `xcodebuild -list` and
`xcodebuild -showdestinations -scheme Use`; build then run targeted
RemovalTransactionTests / ScanFlowTests / RecipeMatchingTests and full
UseTests. Repair isolation of the previously red UseUITests, then run full
UI suite twice on a disposable simulator store. Do not delete the user's
existing installation to make tests pass. Complete one consolidated iPhone
check covering all core flows, camera including unreadable print, 44 pt
interaction/VoiceOver, storage, notifications, and recoverable undo. Maintain
beta candidate until native gate passes. See [roadmap](ROADMAP.md).


---

## M8A second slice — storage and scan-state hardening

Baseline for this slice: `7a38679fd5270eeda7ba2460a141a8f72f3e2f47`
on the same private development branch. Earlier results above remain
historical. No changes were made to main or the app's schema/entitlements.

### Changes and acceptance

- **Storage transaction integrity:** `StorageRepository` now validates
  a complete layout as values before touching any persistent model. It
  validates all proposed retile and starting-template geometry first, stages
  a unit and its template together and saves once, preserving the existing
  rollback path. Applying an empty template is a no-op. No destructive
  cleanup. `LayoutTemplates.validatedRects(_:for:)` rejects missing or
  foreign zones and invalid later rectangles, returning validated values in
  the original ID order. Three pure regression tests pass. Four SwiftData
  regression tests are authored (one save, no partial creation after injected
  failure, rejected layout unchanged after a later save including timestamps
  and version, and failed valid save rollback); native execution pending.
  Placement ordering and complete undo snapshot migration remain unmodified
  and open, pending scope and migration testing.
- **Scanner async state:** `ScanFlowModel` admits one barcode only in the
  scanning step; checks step, request identity, current barcode and task
  cancellation after suspended lookup; a late permission response cannot
  reopen a canceled flow. The parent view owns each resolving task and
  terminal callbacks. Returning from date confirmation creates a new OCR
  session identity; old callbacks cannot repopulate candidates. No OCR
  date is auto-saved. Provider failure now enters the explicit classification
  form instead of manufacturing an unknown product. Production product cache/
  provider order and opt-in online behavior remain unchanged; a small
  `ProductLookupResolving` interface allows deterministic no-store tests.
- **Scanner routing** (source candidate): root scan transitions to its
  prefilled Add Item form without dismissing the outer sheet. Nested scan
  closes just the child sheet, cancel leaves the manual draft unchanged;
  initial unit selection only applies when unset. Mock callbacks honor
  task cancellation; native VisionKit start/update failure reporting remains
  a separate follow-up. No saving from scanner; user confirms Add Item.
- **Tests:** six new pure race tests in `ScanStateRaceTests` (late permission,
  first barcode/one lookup, late result after cancel and replacement, canceled
  task without late result, explicit manual fallback, old date session).
  Existing ScanFlowTests now begin and confirm through legal transitions.
  Existing root UI regression now actually taps Skip; added nested completion
  and nested cancel scenarios; notification mock in scan UI tests. Full test
  suite store isolation is still a known issue; these native UI tests are
  **not** claimed green.

### Validation performed

Matched prior candidate's 140 Swift blob hashes against GitHub and copied
the exact changed blobs into the isolated candidate. Full Swift6.4.4 frontend
parse passed for all **141** tracked Swift files (including one new test file).
Used the prior Swift5/MainActor temporary package, adding the exact
LayoutTemplates, DateTextParser, ScanFlowModel, pure tests, and exact
platform-independent lookup/camera protocol declarations (the platform
implementations are excluded, not simulated as production). Existing portable
baseline with enlarged suite: 54/54 portable tests. Storage candidate:
57/57. Combined second slice: **63/63 tests in 5 suites passed**, including
the earlier recipe/draft tests, full layout and date parser tests, and all
six scanner races. Command: `swift test -j 2 --disable-sandbox` in the
temporary dependency-free package. No Apple SDK, SwiftData store, SwiftUI/XCUITest
or live camera execution. No CI or device install.

Native next gate: verify four added storage tests plus the previous five
removal tests on fresh native SwiftData contexts, all scan tests including
root/nested UI and physical manual fallback. Repair full-suite isolation and
perform two clean simulator runs. Never clear the user's actual installation.


## Third recovery slice — camera, reminders, UI-test isolation and Home

Base: `bb13bcd968179b74ad915ab060a275f5ad921224`.

- VisionKit adapter checks support/availability and surfaces start or runtime failures instead of blank view; stop on disappearance/error/first barcode. The current barcode or date session must own each callback. Manual fallback preserves the chosen destination and resolved product; explicit date confirmation/save remains required. Four new portable state tests pass. The documented native delegate is [DataScannerViewControllerDelegate](https://developer.apple.com/documentation/visionkit/datascannerviewcontrollerdelegate/datascanner%28_%3Abecameunavailablewitherror%3A%29); no physical camera execution.
- Optional daily summary now projects urgency separately at up to 14 future local calendar occurrences, only scheduling nonempty days. UUID generation IDs and managed-only cancellation leave unrelated notifications intact; serial latest intent and permission checks prevent stale requests after disable. Consent does not persist true prematurely; disclose that reopening replenishes the horizon. Five pure planner and three pure coordinator-race tests pass; native notification adapter tests and OS delivery remain pending. Pending cancellation is asynchronous, so no guarantee about an already-delivering request.
- Every UI suite explicitly opts into DEBUG simulator-only in-memory SwiftData and unique defaults, mocked scanner and notifications. No deletion/reset of personal stores. Corrected unit-detail navigation and stale accessibility queries and added relaunch isolation regression. Native full UI target must run twice.
- Home moves urgency and contextual action ahead of storage, adapts labels/rows with available width; tab bar has separate 44-point-minimum scan target, accessible labels, scroll fallback, reduced transparency/motion and existing safe-area layout. Native compact-width, landscape, VoiceOver and contrast inspection remains required.

Validation: full parse of 141 Swift files; actual Swift 6.4.4 Linux compilation of the selected real domain/state code and **101/101 Swift Testing tests in nine suites passed**. Reproducible dependency-free portable harness: `tools/check_portable_swift.py`. It extracts exact value/protocol declarations when an Apple-only file cannot compile on Linux, and does not claim Xcode, SwiftData, SwiftUI, VisionKit or UserNotifications execution. No new runtime permission, network route, app-group, signing, device, CI or production data action.


## Fourth recovery slice — daily setup, storage, backup and meals

Base: `2f6422e6808dbdc32556a9992b05f6ec4b56593d`.

- One per-location arrival-order policy; no global reindex, preserve legacy ties in deterministic date/UUID order, no overflow rank. Two new native ordering tests and three pure tests. Remaining fraction independently edited with exact 0...1 or nil, rollback and post-commit refresh; two native repository tests pending. Complete undo metadata still cannot be durably preserved by current V1 history. The frozen V1 / V2 on-disk migration design remains a release blocker, not claimed fixed.
- Resumable optional setup from Home/Settings; create each standard layout once, progress from actual local storage/items; no permissions/account. Profile initials local. Correct category, preserve existing printed/frozen/manual/opened dates and existing compartment when editing, explicit recomputed recommendation preview and invalid selection guard. Independent remaining-amount editor. Three portable input/preferences tests passed; native edit/rollback and guided UI acceptance pending.
- Find Food across all active inventory, multi-term accent/case-insensitive local matching, exact category/storage ID filters, unassigned-only, stable identity/order, quantity and remaining label, navigation to item. Five pure tests, including 1,000 deterministic entries, passed.
- Bounded local versioned JSON codec (16 MiB, 100,000 records, strict UTF-8/shape/duplicate keys, IDs, dates, enum values, relationship and quantity validation). Backup from local app with optional history; immutable preview and explicit empty-target-only single-transaction restore; cache/preferences excluded and unchanged. Separate all-data reset with exact typed DELETE and confirmation, one transaction over five tables, preferences and managed reminders reset only after durable commit. Eight portable codec regressions; four native archive and one reset regression await native execution. Actual user data untouched.
- Recipe cards adapt at accessibility size, show both urgency and uncertainty, bespoke original local Canvas artwork for twelve bundled recipes (neutral for unknown), title/identifier on button. Bounded versioned local recency (32 recipe IDs/14 days) only, no user inventory transfer. Empty packages now excluded even for no-amount recipe ingredients; invalid legacy fractions are uncertain for quantified requirements, and kg/l aggregation compares in actual recipe units. Catalogue index normalizes inventory names once; stable final ID tie-break. Four recency/art tests and four matching regressions passed, including large synthetic inventory.
- Settings now reports actual bundle version/build rather than a hard-coded value.

Validation: 165 Swift files parsed and **128/128 portable Swift Testing tests in 14 suites passed** on Swift 6.4.4. No native Xcode/SwiftData/SwiftUI/device/files picker validation; no signing, installation, production data operation, network provider or new entitlement. Source and tests remain on isolated feature branch.


## Fifth recovery slice — grocery sessions, performance and quick-route boundary

Base: `5ec1ce0e14393c7ee59257632f6a2a8d5c77f88d`.

- Dedicated Unload Groceries flow reachable from Home; existing scan/confirmed AddItem draft, fresh callback IDs, session count, editable date and destination, next scan/manual, Done. Persist five recent validated location UUID pairs only after successful save. Last-add undo uses an in-memory repository-issued exact latest session receipt checking all current record fields, timestamps/IDs and absence of collision history; explicit confirmation, one commit, no removal-history event. Revoked on Done. New portable and native regression suite plus isolated mock UI scenario. No actual user food modified.
- App-owned strict typed URL parsing and root queue for navigation-only scan/manual/Going Bad/item/scan-to/grocery. Active scene and cooperative local/editor blockers; freshly fetched exact IDs, stale item unavailable and invalid/deleted destination requires selection before save, no external command or write. No scheme registered, system opening/authentication or actual native UI proven. Notification route uses the same queue.
- Widget snapshot stores only bounded versioned aggregate counts and timestamps when explicitly opted in, expires at local midnight or 24h, generic Lock/uncertain/redacted views, no app-group/container/entitlement/extension target set up. Verified Apple requirements for native WidgetKit/Controls/App Intents and LockedCameraCapture in SYSTEM_INTEGRATION_M9.md. Locked camera capture is feasibility/design only and must transition via OS unlock, not inventory/network or custom bypass.
- Synthetic deterministic fixtures 100 and 1,000 records, 30-recipe catalogue, 900 history +100 active, 1,000 barcode-cache native fixture, crowded compartments. Portable benchmark baseline/optimized search key caching and urgency indexing; native V1 same-schema seed/reopen/verify tests written but not run. No cross-version migration proof yet.
- Swift Testing mutating receiver assertions initially failed to compile under Linux Swift 6.4.4 macros; evaluated each mutating operation before assertion, without removing assertions. Final suite **142/142 tests across 17 suites passed**, full 176 Swift app/test sources parsed. No native device/signing/CI/user store modification.

### Debug Linux benchmark evidence (same host and test harness)

Three measured runs after warm-up; medians, milliseconds. Before/after key-cache change, no brittle threshold and no physical iPhone claim:

| Fixture | Initial | Following change |
|---|---:|---:|
| Freshness projection/sort 100 | 2.219 | 2.169 |
| Freshness projection/sort 1,000 | 26.403 | 27.066 |
| Recipe batch 30 by 100 | 19.320 | 17.928 |
| Recipe batch 30 by 1,000 | 196.739 | 214.624 |
| Inventory sort 1,000 | 197.842 | 15.302 |
| Search "Milk" 1,000 | 10.344 | 11.239 |
| Insights 900 history | 1.345 | 1.425 |

Search sorting improved substantially in this run; recipe and other timing differences do not establish an overall speedup. Physical known/unknown item speed, scroll and memory/launch/migration timing are required; see RELEASE_ACCEPTANCE.md.


### Final source follow-through — V2 proof and dormant platform templates

The complete-undo value DTO holds all original non-derived inputs (including nil vs zero and exact unit/compartment UUIDs) and pure planner refuses duplicate active/history identities, handles missing/moved zone as unassigned, asks explicit recovery if original unit deleted, and preserves original rank only if free in the original zone. Four portable tests passed. This is intentionally not wired to V1 history. New UseTests-only V2 schema mechanically mirrors all five existing entities and adds 12 optional history fields; native proof builds disposable V1 store, checks 85 original properties and relationships across two records/entity and copies full store with sidecars, migrates only copy using explicit lightweight plan and CloudKit disabled, verifies legacy nil vs complete marker/zero, reopens V2 then untouched original. Native entity identity/checksum and original released store compatibility remain unverified. Run the proof before implementing the active V2 factory, native removal/undo and dual-schema backup gates.

Dormant NativeIntegrationCandidates sources provide generic two navigation-only Home/Lock widgets and authenticated fixed-enum Controls/intent handler with separate build gates; no group, scheme, target, signing or device configured. Both guarded source branches parsed syntax-only. Locked camera remains conditional feasibility behind OS authentication and native capability validation. No real data operations.

Final validation: **146/146 portable tests in 18 suites passed**, 180 app/test Swift sources parsed, both dormant platform examples syntax-parsed with flags. The only available computers were a Linux cloud environment and offline Windows desktop; no Mac/Xcode/Apple simulator accessible. No Apple-framework runtime tests, actual migration, native widget/control or device verification. Remain on private feature branch; main untouched.

### Public source copy

The public source snapshot retains application and test logic, with neutral app bundle/quick-route identifiers and no specific signing team. Local developer settings, private environment planning and Xcode workspace state are excluded. The 146 portable tests were run on the original source candidate; the public copy must be verified independently on Xcode.
