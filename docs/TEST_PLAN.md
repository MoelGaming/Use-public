# Use — test plan

## 1. Test layers

### Domain tests

Use Swift Testing or the project's selected native unit-test framework for:

- Shelf-life calculations.
- Date parsing and precedence.
- Freshness projections.
- Recipe scoring.
- Statistics.
- Repository invariants.

### Persistence tests

Use isolated temporary SwiftData containers for:

- CRUD.
- relationships.
- transactional removal.
- undo.
- migrations.
- corrupted or missing compartment recovery.

### Service tests

Use fakes for:

- Product lookup.
- barcode cache.
- notifications.
- recipes.
- image cache.
- clock.

### UI tests

Use XCUITest for critical user flows. Every suite uses the shared test launch
helper with `-USE_UI_TEST_ISOLATED_STORE`: DEBUG simulator-only in-memory
SwiftData, a unique defaults suite, mocked scanner and notifications. Run the
full target twice, including the relaunch isolation check. Never uninstall or
wipe the user's real store.

Meal flow (Milestone 7): creating two items that collectively satisfy a
registered recipe shows the recipe card with a `1 of 3` match pill and an
explicit missing-ingredient line, and the ingredient detail sheet opens;
clearing the inventory restores the first-run empty state.

### Physical-device tests

Required for camera, haptics, actual package printing, notification timing, and
TestFlight behavior.

## 2. Required domain suites

### Shelf life

- Use-by only.
- Best-before only.
- Opened rule earlier.
- Printed date earlier.
- Frozen quality estimate.
- Manual override.
- Missing rule.
- Unknown date kind.
- DST boundary.
- ruleset update preserving override.

### Freshness

- Past.
- Due today.
- Use soon boundary.
- Fresh.
- Review-needed.
- Safety versus quality labels.

### Recipe matching

- Exact ingredient coverage.
- Unknown quantity.
- Confirmed insufficient quantity.
- Minor missing ingredient.
- Urgent-ingredient priority.
- Recently suggested penalty.
- Provider unavailable.
- Aggregation across multiple partial items.
- Mass and volume unit equivalences.
- Case/accent-folding and Danish alias normalization.
- Bundled JSON strict validation (unregistered ingredient, duplicate keys).
- Meals tab segments: required items available, required items insufficient,
  optional items missing, suggestion shown once per session, recency penalty
  re-ranks a just-suggested recipe, provider unavailable shows a retry, and
  empty inventory shows the empty state.
- Curated recipe catalog stays available offline.

### Statistics

- Used versus waste.
- Donated excluded from waste as product defines.
- Empty history.
- History reset.
- Undo removal.

### Notifications

- Daily summary projection: urgent states included, fresh excluded, empty
  inventory produces no content, urgency ordering, name cap and truncation.
- Scheduling: at most 14 future calendar occurrences, evaluate urgency at
  each fire date; skip empty days, chosen time and deep-link metadata.
- Cancellation: disabling removes only managed generation/legacy request IDs,
  including delayed adds after disable, without deleting unrelated requests.
- Rescheduling: every inventory/date mutation, launch, and foregrounding
  cancels and reschedules with fresh content; items used or edited away
  produce no later stale reminders.
- Next occurrence: a reminder time earlier than now fires tomorrow.
- Permission: explanation precedes the request; denial turns the preference
  off, schedules nothing, and leaves in-app behavior intact.
- Deep link: a tapped summary presents the Going Bad sheet.

### Scanning

- Barcode provider hit → prefill from Open Food Facts.
- Cache hit outranks provider.
- Unknown barcode → generic manual classification.
- Provider failure → retry recovers, manual path stays.
- Confirmed OCR date maps to a manual date choice.
- Inferred year surfaces to the user.
- Unrecognized text stays a suggestion only; no date is auto-applied.
- Language parsing for DA/EN/DE/SV numeric and word dates.
- Open Food Facts decode: found, not found, HTTP error, unmapped category.
- Barcode cache roundtrip, uniqueness, correction precedence, clear-keeps-inventory.
- Scanned item persists its barcode.

## 3. Persistence scenarios

- Create fridge and freezer.
- Create and reorder compartments.
- Add item to valid compartment.
- Prevent non-empty compartment deletion.
- Recover unassigned item.
- Mark opened atomically.
- Create history then remove active item.
- Undo after compartment still exists.
- Undo after compartment was removed.
- Barcode user correction outranks remote value.
- Migration from each released schema.

## 4. UI flows

- First launch onboarding.
- Skip and resume onboarding.
- Manual add.
- Barcode success.
- Unknown barcode.
- Camera denied.
- Date OCR success and correction.
- OCR failure and manual date.
- Mark opened.
- Drag to another compartment.
- Accessible move without drag.
- Mark used.
- Mark thrown away.
- Undo.
- Going Bad filter.
- Notification denied.
- Clear cache.
- Clear history.
- Delete all data.

## 5. Accessibility matrix

For major screens:

- Default text.
- Largest accessibility text.
- VoiceOver reading order.
- Reduce Motion.
- Increase Contrast.
- Bold Text.
- Color-blind-safe semantic labels.
- Landscape where supported.
- Smallest supported iPhone width.

## 6. Performance fixtures

Create deterministic fixtures:

```text
100 active items
1,000 combined active and historical records
large barcode cache
multiple storage units
crowded compartment
recipe list with images unavailable
```

Measure:

- Cold launch to usable local screen.
- Storage-grid scroll smoothness.
- Going Bad fetch and sort.
- History aggregation.
- Migration duration.
- Thumbnail cache behavior.
- Camera shutdown after dismissal.

## 7. Network and offline

Test:

- Airplane mode.
- Timeout.
- HTTP failure.
- Invalid JSON.
- Missing fields.
- Rate limit.
- Recipe provider unavailable.
- Image failure.
- Product cache hit without network.

External failures must not modify local data unless a validated result is
explicitly accepted.

## 8. Physical package test set

Collect:

- Shiny curved bottle.
- Small dot-matrix date.
- Dark packaging.
- Damaged barcode.
- Date without year.
- Multiple dates or batch numbers.
- Danish, English, German, and Swedish wording.
- Frozen item manually dated.
- Opened refrigerated product.

Record recognition outcome and correction time without retaining unnecessary
personal imagery.

## 9. Build gate

Every bounded implementation should run:

1. Xcode scheme discovery.
2. Relevant unit tests.
3. Full build.
4. UI tests when affected.
5. Warning review.
6. Documentation consistency check.

The final beta gate additionally requires a clean physical-device test pass and
a TestFlight install.


## 10. December quality-recovery regression gates

Candidate tests are explicitly distinct from native Xcode/SwiftData and
physical-device evidence.

- Removal/undo: exactly one save per action; injected save failure leaves
  active and history records unchanged in both the current and a fresh model
  context; no inventory notification on a failed save; stale duplicate
  removal creates no second history; legacy partial transaction fails closed
  with both records preserved. Add a complete metadata and original-location
  roundtrip when the versioned snapshot migration is implemented.
- Draft product switch: scan a dated known product, enter a quantity, select
  destination; then scan a different product and skip its date. Assert the new
  identity, empty quantity, review-needed date, original selected destination.
  Selecting a recent food similarly clears prior scanned brand, barcode,
  provider state and product-specific date/quantity while retaining location.
- Recipe retry: first provider call fails, second succeeds; a matching recipe
  becomes visible without an inventory edit or tab reopen. Validate most
  recent input while a load is suspended and no concurrent duplicate loads.
- Future scan: rapid different callbacks and cancellation while lookup is
  pending, root / nested scanner transitions, camera denial and manual
  confirmation; verify only one persisted item.
- Future layout: reject a mixed-valid/invalid, missing or foreign rectangle
  payload and compare all old coordinates; inject initial-template save
  failure and prove no partial unit; verify move/remove/undo ordering.
- Future notifications: due-in-four-days item becomes urgent within rolling
  horizon without reopening; mutate before send; delayed scheduler after
  disable must not create stale requests. Verify local limits/timezone/DST.
- Future UI harness: use a test-only isolated store and mock notification
  permission, navigate into the unit row before adding compartments; run full
  UseUITests twice. Do not delete the user's actual application store.
- Device matrix: compact/standard/large width, accessibility text, VoiceOver,
  Reduce Motion, contrast, keyboard and safe-area reachability. Verify first
  item, scan/save, review dates, move, use/discard/undo, local notification, and
  offline recovery; timing goals are measured on-device.

Linux portable recipe/draft tests do not exercise SwiftData, SwiftUI, VisionKit,
notifications or actual Xcode target configuration.


### M8A second-slice acceptance additions

- Pure layout: exact input-ID order (including empty), missing ID, foreign ID,
  invalid later rectangle. Native repository: one save for initial unit and
  zones, injected failure leaves existing unit/zone intact without partial
  records, rejected layout leaves every coordinate/timestamp/version unchanged
  even after a later save, valid layout save failure rolls back all fields.
- Scan model: late permission after cancellation; multiple payload callbacks
  during suspended lookup; duplicate resolution attempts; canceled old flow
  versus replacement flow; task cancellation even when provider ignores it;
  provider-failure fallback requires explicit classification; stale OCR
  session cannot write candidate state after navigating back.
- Scanner XCUITest: tap Skip before asserting prefill, root result owns outer
  flow; nested completion closes only nested scanner, nested cancellation
  preserves manual draft, mock notifications on these tests. Full test-only
  state isolation and physical camera start/denial remain pending.
- Portable Linux package: 63/63 source/domain/state-machine tests passed;
  full 141 Swift files parsed. This does not replace native Xcode validation.


### Third-slice acceptance additions

- Four portable camera fallback tests: unavailable or failed barcode/date scanner, preserve resolved product/destination, stale callback rejected. Native VisionKit permission, start/stop, navigation, background and physical capture remain required.
- Five planner and three coordinator race tests: future urgency, local day/horizon including DST, ownership IDs, newer time, delayed add/permission after disable. Native scheduler cancellation, OS limits and actual delivery/permission behavior still require Apple validation.
- All native UI flows use the isolated launcher. Verify two full passes and relaunch with no inventory/defaults carryover. Inspect Home and tab bar on compact/landscape/accessibility text, VoiceOver, contrast, reduced transparency/motion, last-row and undo-banner reachability.
- Portable suite: `python3 tools/check_portable_swift.py --swift /path/to/swift` (option `--disable-swiftpm-sandbox` only inside another isolated environment). Actual 101/101 passed across nine suites, 141 Swift files parsed. This does not replace Xcode build or Apple-framework tests.


### Fourth-slice acceptance additions

- Placement: max-rank append, deterministic legacy ties/nonfinite ranks, overflow fails closed; native add/move/undo and remaining amount rollback tests. Full undo metadata migration remains blocked on exact V1 disk fixture and V2 schema verification (see UNDO_MIGRATION_DESIGN.md).
- Guided setup: cancel/resume first item, one template per kind, existing data unaffected; local profile and correction category preserve printed/opened/frozen/manual dates, no cache rewrite. Remaining percentage nil/zero, decimal locale and out-of-range validation.
- Inventory search: multi-word/case/accent, exact IDs despite duplicate names, unassigned, stable ties, large synthetic fixture; native result opens exact item and check keyboard/large text.
- Backup: validate UTF-8, strict version/shape/duplicate fields, referential integrity, range/date limits, max file/record limits, preservation roundtrip. Restore preview cancel/no-write, nonempty/busy target refusal, injected save failure, full roundtrip/cache unchanged. Reset exact text then explicit confirmation; injected save failure preserves all collections, fresh context verifies success. Use only disposable data store.
- Recipe: original local artwork coverage, invalid recency/version and expiry/size, full/empty/invalid fractions, aggregate mixed kg/g, one catalogue index vs individual analysis for 1,000 deterministic synthetic inputs. Native card identifiers, compact/large width and uncertainty layout must be checked.
- Portable harness: 128/128 passed in 14 suites; 165 Swift files parsed, no Apple framework execution.


### Fifth-slice acceptance additions

- Grocery session portable tests: only committed destinations persisted, bounds/dedup/invalid destination filters, duplicate save callback cannot change count, exact latest receipt only. Native repository tests cover successful undo, stale/changed/old/other-session receipt, history preservation; isolated UI scenario. Real user known <15s / unknown <30s goals measured only on device.
- Typed quick route parser rejects malformed, wrong scheme/host, queries, escaped path, destructive action, invalid UUID. Resolver rejects moved/deleted locations; queue never interrupts active/root/local edit; late receipt cannot clear newer. Native scene delivery, local sheet transition, system link/authentication and location selection after stale route must be tested.
- Widget snapshot tests: opt-in disabled, field minimization, strict limits/keys, local day/expiry/future guard, generic Lock/uncertain/redacted. No actual widget/extension shared file publication or signing; device redaction needs validation before any live count.
- Four portable synthetic performance regressions and host-only measured medians. Native disposable V1 same-schema reopen fixture is not a V2 migration test. Consolidated gates in RELEASE_ACCEPTANCE.md.
- Final portable result 142/142 in 17 suites, full 176 Swift files parsed; actual Xcode/Apple-framework execution remains pending.


### Final source gates

- Four additional portable tests exercise complete V2 undo snapshot values, exact original UUID location, missing/moved zone, explicit recovery when unit deleted, conflict refusal, original vacant rank and zero vs nil. Native test-only V2 schema/migration proof must execute independently on a disposable V1 copy; tests preserve all 85 existing properties and verify optional additions before active migration integration.
- NativeIntegrationCandidates samples are outside current app targets and disabled by compile flags. Generic Home/Lock navigation, authenticated intent scene delivery, system URL registration/native redaction, extension signing and locked-camera handoff are native-only proof tasks, not simulated here.
- Final portable gate 146/146 in 18 suites; full 180 app/test Swift sources syntax-parsed; two dormant sample sources also parsed with compile flags. No active V2 model, shared app group, entitlement, target or actual phone mutation.
