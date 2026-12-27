# Use — SwiftData model specification

## 1. Principles

- Stable UUID identity.
- Explicit raw-string enums.
- User corrections always outrank automated data.
- History snapshots survive deletion of active records.
- Relationships have intentional delete behavior.
- Derived calculations include a version and explanation basis.
- Optional values remain genuinely optional.

## 2. Schema versions

### V1

Initial beta schema:

- `StorageUnitRecord`
- `CompartmentRecord`
- `FoodItemRecord`
- `FoodHistoryEventRecord`
- `BarcodeCacheEntryRecord`

Settings that do not need relationships may use `AppStorage` or a small
Codable settings store rather than SwiftData.

Future schema versions may add recipe cache and synchronization metadata.

## 3. Enumerations

Persist stable raw strings.

```text
StorageKind: fridge | freezer
CompartmentKind: shelf | drawer | doorShelf | freezerDrawer | custom
PrintedDateKind: useBy | bestBefore | unknown
RecommendationBasis:
  printedUseBy
  printedBestBefore
  openedEstimate
  freezerQualityEstimate
  manual
  categoryEstimate
  requiresReview
RecommendationClassification: safety | quality | unknown
RemovalReason: used | thrownAway | expired | donated
QuantityKind: count | mass | volume | fraction
```

Never depend on enum ordinal position.

## 4. StorageUnitRecord

Fields:

```text
id: UUID
name: String
kindRaw: String
createdAt: Date
modifiedAt: Date
sortIndex: Int
layoutVersion: Int
```

Relationships:

```text
compartments: [CompartmentRecord]
items: [FoodItemRecord]
```

Delete policy:

A storage unit cannot be deleted while active items remain unless the user
moves or explicitly removes those items. Enforce this in repository logic even
if the underlying relationship allows nullification.

## 5. CompartmentRecord

Fields:

```text
id: UUID
name: String
kindRaw: String
createdAt: Date
modifiedAt: Date
sortIndex: Int
normalizedX: Double
normalizedY: Double
normalizedWidth: Double
normalizedHeight: Double
temperatureZone: String?
```

Relationships:

```text
storageUnit: StorageUnitRecord
items: [FoodItemRecord]
```

Coordinates are normalized to the layout canvas, not screen points.

Mutation contract: validate the entire incoming rectangle set against the
unit's exact compartment IDs and all bounds before writing any record. A
rejected layout must leave coordinates, timestamps and layoutVersion unchanged.
Create a new unit with its starting template in one save, after validating
all template rectangles; existing-zone retile also validates all proposed
geometry before staging. Save failure rolls back the staged mutations. No
schema change is required for these transaction rules.

Deletion:

- Repository blocks deletion while items remain.
- User must move items, choose an unassigned zone, or cancel.
- If corruption produces a missing compartment, item remains attached to its
  storage unit and is surfaced as unassigned.

## 6. FoodItemRecord

Identity and naming:

```text
id: UUID
genericName: String
normalizedCategoryID: String
brand: String?
barcode: String?
iconID: String
```

Location:

```text
storageUnit: StorageUnitRecord
compartment: CompartmentRecord?
placementOrder: Double
```

Dates and lifecycle:

```text
addedAt: Date
frozenAt: Date?
printedDate: Date?
printedDateKindRaw: String?
openedAt: Date?
manualRecommendationDate: Date?
computedRecommendationDate: Date?
recommendationBasisRaw: String
recommendationClassificationRaw: String
recommendationConfidenceRaw: String
calculationVersion: Int
ruleID: String?
needsReview: Bool
modifiedAt: Date
```

Quantity:

```text
quantityKindRaw: String?
quantityValue: Decimal?
quantityUnitRaw: String?
remainingFraction: Decimal?
```

Optional details:

```text
packageAmountText: String?
notes: String?
sourceProductName: String?
```

Rules:

- Unknown quantity is represented by nil, never zero.
- Original printed date remains after opening.
- Manual recommendation date is never overwritten by recalculation.
- `computedRecommendationDate` may be regenerated from source inputs.
- `frozenAt` is separate from `addedAt` so moving from fridge to freezer can be
  represented later.
- No full-resolution product image is stored on the item by default.

## 7. FoodHistoryEventRecord

Fields:

```text
id: UUID
sourceFoodItemID: UUID
genericNameSnapshot: String
normalizedCategoryIDSnapshot: String
brandSnapshot: String?
storageKindRaw: String
storageUnitNameSnapshot: String
compartmentNameSnapshot: String?
addedAtSnapshot: Date
printedDateSnapshot: Date?
printedDateKindRawSnapshot: String?
recommendationDateSnapshot: Date?
recommendationBasisRawSnapshot: String
openedAtSnapshot: Date?
removedAt: Date
removalReasonRaw: String
quantityKindRawSnapshot: String?
quantityValueSnapshot: Decimal?
wasPastRecommendation: Bool
undoToken: UUID?
```

The history event has no required relationship to the deleted active item.

Removal transaction:

1. Validate removal reason.
2. Create history snapshot.
3. Stage the history event in the context before deleting the active item.
4. Commit both changes in one save; neither change becomes durable alone.
5. Roll back both changes if the save fails; do not emit a notification update.
6. Schedule undo metadata and reschedule notifications after a successful save.

Undo:

- Reconstructs the active item from the durable history snapshot. The current schema does not yet retain all optional metadata or original location IDs; extending it requires an explicitly tested additive migration.
- Removes the corresponding history event in the same atomic save as restoring the active item.
- Refuses a stale duplicate removal or a legacy collision between an existing active item and removal event without changing either record.
- Restores location if still valid; otherwise uses the storage unit's
  unassigned zone.

## 8. BarcodeCacheEntryRecord

Fields:

```text
barcode: String
genericName: String
normalizedCategoryID: String
brand: String?
packageAmountText: String?
thumbnailURLString: String?
sourceRaw: String
isUserCorrected: Bool
createdAt: Date
lastUsedAt: Date
lastFetchedAt: Date?
```

Constraints:

- Barcode must be unique; enforced by the repository's `lookup(barcode:)`
  followed by insert-or-update. The `@Attribute(.unique)` attribute is not used
  because SwiftData's store traps during fetch when a unique constraint coexists
  with several on-disk containers in one process; uniqueness is guaranteed at the
  repository level, never by relying on a duplicate insert throwing.
- User-corrected entries outrank later remote responses unless explicitly reset.
- Cache clearing must not modify active items.

## 9. Non-SwiftData settings

Suitable for `AppStorage` or a Codable settings store:

```text
onboardingCompleted
localDisplayName
localInitials
dailyReminderEnabled
dailyReminderTime
onlineProductLookupEnabled
experimentalMealsEnabled
preferredServingCount
dietaryPreferenceIDs
imageCacheLimit
```

Do not use UserDefaults for active inventory.

## 10. Derived projections

Do not persist every UI state.

Compute or project:

- Freshness display state.
- Countdown text.
- Going Bad ordering.
- Storage item counts.
- Recipe ingredient availability.
- Insights aggregations.

Persist the recommendation result and basis for query performance and
explanation, but allow a deterministic recalculation.

## 11. Index and query considerations

Frequently queried properties:

- `computedRecommendationDate`
- `needsReview`
- `storageUnit`
- `compartment`
- `normalizedCategoryID`
- `removedAt`
- `removalReasonRaw`
- `barcode`

Use bounded fetches for history screens and avoid loading full history into
memory for every summary.

## 12. V1 migration plan

### Initial release

Create `UseSchemaV1`.

### First additive migration

Prefer:

- Add optional property.
- Populate lazily or in migration.
- Increment calculation version if derived behavior changed.

### Enum changes

- Never rename raw values without migration mapping.
- Unknown future raw values map to a safe fallback and review state.

### Relationship changes

Test:

- Item with deleted/missing compartment.
- Storage unit with many items.
- History records with no active item.
- Barcode cache uniqueness.

## 13. Fixtures

Maintain deterministic fixtures for:

- Empty store.
- One fridge and freezer.
- 1,000 combined records.
- Unknown barcode.
- Use-by and best-before.
- Opened item.
- Frozen estimate.
- Manual override.
- Missing compartment recovery.
- Undo removal.


## December candidate additions without schema mutation

Placement ranks are appended per unit/compartment; deletes leave gaps, unchanged destinations retain ranks and legacy ties resolve by addedAt then UUID. Optional remainingFraction is independently editable (nil unknown, 0 empty, 1 full). Confirmed empty packages do not satisfy recipe ingredients; invalid fractions are not treated as full. V1 history still lacks several fields, including remainingFraction; V2 migration design and physical on-disk validation remain mandatory before promotion.

The versioned local backup is separate from the SwiftData schema. It contains current persisted storage/compartment/active item fields and optionally history; no barcode cache or preferences. Restore is explicitly confirmed into an empty store only. Existing app preference keys for setup completion, initials and bounded recipe recency do not store inventory.
