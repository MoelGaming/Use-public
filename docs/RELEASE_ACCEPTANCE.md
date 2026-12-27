# Use — consolidated release acceptance

**Status: candidate-only checklist.** Source/portable checks do not prove
SwiftData migration, simulator UI, physical camera/notifications, signing or
TestFlight acceptance. Record exact commit, bundle marketing/build version,
device/iOS, Xcode version, test command/exit code, logs, timings and failures.
Do not uninstall the user's app or reset a real store to get a green result.

## 1. Native build and automated gates

- [ ] Discover actual scheme/destinations with `xcodebuild -list` and
  `xcodebuild -showdestinations -scheme Use`. Build Debug and Release for the
  supported iPhone/iOS target, review warnings and verify bundle version.
- [ ] Run full native UseTests (including SwiftData failure injection,
  persistence, archive restore and notification scheduler tests). Run the
  complete UseUITests target **twice** in a booted DEBUG simulator, using its
  isolated temporary fixture store. Record both runs; investigate every
  failure rather than relying on per-class passing runs.
- [ ] Confirm restore rejects unsupported/invalid/oversize formats, dangling
  references and duplicates; preview/cancel changes nothing; successful
  empty-target restore preserves every stored field and intended history.
  Nonempty target refuses restore; separate history/cache/deletion actions
  require their own confirmation and cannot delete unrelated records.
- [ ] Check the actual release bundle for expected permission descriptions,
  entitlements and extension targets. No automatic uploads, third-party
  analytics, provider keys, or network activity during offline core flows.
- [ ] Review rollback/recovery: a failed save does not alter durable data or
  publish stale notifications; duplicate callbacks/taps never save two foods.

## 2. Performance and migration evidence

- [ ] Run `PerformanceFixtureTests` and collect its USE-PERF medians/samples
  for 100 and 1,000 active-row projection/sort stress, 30-recipe batch
  matching, 1,000-row local search, and 900 history-event aggregation.
  Portable measurements are host/build baselines, not iPhone UI timings.
  Repeat on the same host/configuration before comparing numbers.
- [ ] Run native `PersistencePerformanceTests`: synthetic 100 active +
  900 history, four units/12 zones, crowded zone (60+ items), and 1,000 local
  cache rows. It creates a unique disposable V1 file, measures seed/save,
  V1 reopen/verify and fetch, and checks identifiers, relations, review state
  and corrected cache metadata. It tests same-schema file reopen only.
- [ ] Cross-version migration: currently only V1 is modeled. Before adding
  or releasing any new schema, produce the same synthetic archive/store with
  the previously shipped binary/schema, close its writer and keep a
  read-only untouched copy (including any SQLite sidecars). Open a *copy*
  with the new app/migration plan; measure first open, verify all old IDs,
  relations, raw enums, dates/metadata, history/undo and cache, then relaunch.
  Test interrupted/failed migration and recovery on disposable copies.
  Never migrate a real user's store merely to obtain timing evidence.
- [ ] On physical iPhone, compare cold launch to usable Home, crowded-zone
  scrolling, Going Bad filtering, Meals scrolling with artwork unavailable,
  rapid search/cancellation, camera dismissal and memory after repeated
  capture. Use the same synthetic counts; record durations/configuration
  (e.g. Instruments Time Profiler/Allocations, frame hitches) and any
  slow/frozen UI. A portable median is not a pass criterion for scrolling.

## 3. One consolidated physical-device test (synthetic/dummy inventory)

- [ ] Fresh offline onboarding: resume/skip, profile preference, empty and
  standard storage templates; create first manual item without account.
  Cancel creates nothing; confirm one save, then relaunch and verify.
- [ ] Manual/edit: optional quantity and brand, category correction,
  remaining fraction, printed use-by and best-before, unknown date,
  opening date and manual recommendation all retain their distinct meanings.
  Recalculations preserve confirmed dates; error is clear and retryable.
- [ ] Scanner: real curved/shiny/dark/dot-matrix package, damaged/unknown
  barcode; Danish/English/German/Swedish wording, date without year, multiple
  dates/batch number, OCR correction, manual fallback, camera denied.
  Verify root and nested scan, cancel halfway, background/foreground,
  repeated fast callbacks, explicit final confirmation and exactly one item.
- [ ] Unload Groceries: known and unknown grocery paths, recent destination
  only after successful save, next scan, editable date/destination every
  time, added count, last-add undo and Done. Measure known item <15 s and
  unknown <30 s targets from start of scan to confirmed save; report actual
  seconds, not assumed targets.
- [ ] Storage: drag and accessible list move, crowded zones, reorder,
  compartment deletion guard, layout edit/cancel, mark opened, used/waste/
  donated, undo after original location remains or disappears. Check no
  duplicate history, no lost notes/quantities/confirmed dates. Confirm
  navigation after removed detail and app restart.
- [ ] Going Bad and Home: empty/fresh/urgent/review-needed states, freezer
  quality is not a safety date, accessibility labels and filters.
  Notification consent only after explanation; denied/disable, edit/remove
  before delivery, no duplicate/stale notifications, local 14-day horizon
  and real deep-link tap, timezone/DST/foreground refresh behavior.
- [ ] Meals/Insights: offline recipe coverage and uncertain/insufficient/
  missing ingredient distinctions, no empty package treated as present,
  artwork unavailable, retry recovery, donated is not waste, clear history
  while current inventory remains. Search by name/category/location and
  unassigned zone; verify deterministic results without network.
- [ ] File transfer: export with and without history, inspect preview without
  data writes, cancel, restore into empty dummy target, verify counts/fields.
  With nonempty dummy target confirm refusal. Never delete existing user
  data to run this test. If testing separate delete-all, use an explicitly
  disposable fixture with owner approval, not current personal inventory.
- [ ] Accessibility: compact/standard/large width, largest Dynamic Type,
  VoiceOver focus/order/action labels, Reduce Motion, reduced transparency,
  Increase Contrast, Bold Text, dark/light, non-color status, keyboard
  dismissal and last-row/undo-banner reachability. Landscape where supported.
  Report issues rather than treating simulator layout as physical proof.

## 4. Optional Quick Scan integration gate (only if built)

- [ ] On authenticated app deep-link/intent open scan/manual add/Going Bad,
  item and validated compartment; invalid/deleted destination falls back
  to picker, no duplicate sheets or silent saves. Check widget privacy and
  stale/unavailable snapshot fallback without exposing inventory by default.
- [ ] Widget/Control/Action-button availability and signing on real supported
  OS; no destructive widget action. Locked camera stage, if implemented,
  must not access inventory/network and must authenticate before lookup/save.
  Unsupported hardware/OS uses normal authenticated scanner. Record the
  actual tested features; unbuilt extensions are not marked passed.

## 5. TestFlight / promotion

- [ ] Owner approves signing/installation/release scope. Confirm provisioning
  and capabilities using an authorized development/test identity; no
  credential sharing, automatic account/profile mutation or production
  submission as part of a source-only check.
- [ ] Archive and validate candidate in Xcode; verify bundle versions,
  release entitlements, privacy declarations and exact artifact/commit.
  TestFlight upload and install require an available authorized distribution
  account/approval; if not possible, keep that gate explicitly pending.
- [ ] Install the accepted TestFlight candidate in place, not via uninstall,
  on a designated test device with a synthetic previous-version fixture.
  Verify launch, data conservation, accessibility, offline core, camera and
  notifications again. Record actual installed build/version and any issue.
- [ ] Only after required native/physical/distribution gates pass, recommend
  merge/release; preserve known-good rollback artifacts. Update ROADMAP,
  KNOWN_ISSUES and TEST_PLAN with measured evidence and still-open limitations.


## 6. Prepared V2 and dormant extension candidates

- [ ] Run test-only `UndoMigrationProofTests` isolated against the actual native SDK, then independently compare previously shipped V1 fixture identity. Do not enable active V2 until all existing fields/relationships, legacy nil and new marker/zero survive copy migration and both reopens; complete all-field atomic remove/undo, explicit recovery and backup version integration afterward.
- [ ] If desired, separately add and build the dormant navigation-only Widget/Control candidates (see NativeIntegrationCandidates/README.md). Verify actual extension membership, scheme registration, authenticated scene handoff, no dirty edit interruption and no real data in Lock Screen previews. Shared aggregate publishing and LockedCameraCapture remain gated behind approved capability/signing/native tests.
