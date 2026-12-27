# Undo snapshot migration — implementation and native acceptance plan

Status: test-only V2 migration proof and portable original-input reconstruction
planner added. Production schema/factory remain on V1; the on-disk migration
has not been executed. The existing atomic remove/undo
transaction protects history against partial saves but does not restore all
item metadata.

## Why this requires a native migration gate

`UseSchemaV1` currently references the five live top-level @Model types
rather than immutable historical copies. Adding optional fields directly to
`FoodHistoryEventRecord` would change the historical schema definition as
well as the current one. Copying V1 into a fresh namespace involves a
relationship-connected set; a convincing source diff is not proof that
SwiftData identifies the existing persistent entities and schema checksum.
Do not reset, reinitialize or uninstall the user's database to pass a test.

## Scope of V2

Freeze all five V1 definitions exactly (attributes, relationships, delete
rules, types, defaults and uniqueness), not only the history model. Confirm
a compiled V1 fixture is equivalent to the original production revision's
schema. Define V2 with the same stable entity identity and all existing
fields and one additive optional set on history records:

- snapshot format/version marker (distinguishes legacy missing metadata from
  intentionally nil values in complete snapshots);
- storage-unit UUID and compartment UUID;
- placement order, barcode, icon ID, quantity unit, remaining fraction,
  package amount text, notes and source product name;
- original modified timestamp if needed for exact non-derived restoration.

Keep history recommendation fields for existing statistics. Recalculate
derived recommendation date/basis/classification/confidence/rule/version
after reconstructing with current rules, preserving every original printed,
manual, opened and frozen date. Keep the existing source item UUID, original
added date and history/statistics semantics.

Use a documented explicit SchemaMigrationPlan from frozen V1 to V2. Prefer
a lightweight migration if SwiftData proves it preserves the store. A
failed migration must be a recoverable error, never a new empty database.

## Undo behavior

New complete snapshot: restore into the exact original storage unit by UUID
even after a rename. Restore only the exact compartment UUID in that unit;
if missing, restore the item unassigned in the surviving unit. If the
original unit is gone, leave the event available and request an explicit
recovery destination rather than silently attaching it to a same-named unit.
Append to the selected destination using the shared placement policy, or
restore original rank only when the exact original zone and unique free
rank still exist. Do not shift other items.

Legacy event: missing snapshot version means no metadata can be invented.
Name/kind and compartment matching must only be used for unambiguous exact
matches. Ambiguous or missing storage destinations require explicit
recovery selection, with the old history event preserved if cancelled.
An active item with the same UUID or duplicate legacy removal remains a
conflict, never automatically merged or deleted.

Restore through the existing single transaction: insert reconstructed
active item and delete precisely its history event in one commit; rollback
both on any failure. A successful undo is one active record, zero matching
history records and one post-commit inventory refresh. Old history events
remain readable for statistics.

## Required tests before enabling the V2 container

1. Build the actual original revision under the target iOS SDK; populate a
   disposable on-disk V1 fixture with all five entity types, all optional
   values populated and nil counterparts, multiple units and zones, cache
   entries, history and active records. Close the store.
2. Open that untouched fixture through the V1-to-V2 container. Check every
   old value, record UUID, relationship and history count; reopen twice.
3. Create and undo complete V2 snapshots; verify every original input field,
   including nil vs. explicit zero remaining fraction, barcode, quantity
   unit, notes, source, package/icon and date kinds. Derived recommendations
   may change only according to the current engine.
4. Rename storage and zones, create same-named siblings, remove original
   zones/units, and exercise ambiguous legacy undo. Verify correct UUID
   restoration or explicit recovery and no hidden data loss.
5. Inject save failures before removal and before undo; verify from an
   independent context that no active/history duplicate or metadata loss
   survives. Test stale actions and legacy conflicts.
6. Verify local export/restore remains compatible with both schemas and
   preserves each optional snapshot field. An old export must not be
   mistaken for a complete snapshot.
7. Native device acceptance using only disposable fixtures before touching
   a user store, plus a user-approved verified backup before promotion.

The current candidate deliberately leaves the existing V1 store untouched.
Adding remaining quantity to the interface does not remove its current undo
limitation; full persisted snapshot restoration is still a release gate.


## Prepared source proof (December 2026)

- `UseTests/UndoMigrationCandidateSchema.swift`: test-only candidate V2 mirrors all five linked V1 entity declarations, adding twelve optional history fields and explicit lightweight migration plan. No active product schema file changed.
- `UseTests/UndoMigrationProofTests.swift`: disposable UUID-named on-disk V1 fixture (10 records, 85 existing modeled properties plus relationships), close before copying entire store+sidecars, open only copy with V2 and CloudKit disabled, compare original fields, verify optional legacy fields nil, complete snapshot marker/zero vs nil, reopen V2, then verify untouched V1. This is a gate, not evidence that schema identity across namespaces works.
- `Use/Domain/Inventory/CompleteUndoSnapshot.swift` and portable tests implement original input values and exact UUID/rank reconstruction planning. Do not construct V2 history from this in production until native migration succeeds.
- Run in isolation with Apple SDK/simulator: `xcodebuild test -scheme Use -parallel-testing-enabled NO -only-testing:UseTests/UndoMigrationProofTests` and real destination discovered by Xcode. Also create an independent fixture using the actually shipped original binary. Only then integrate the production frozen V1/current V2 model, atomic write/undo mapping, explicit recovery UI, and both archive versions; never use reset/uninstall to get a green result.
