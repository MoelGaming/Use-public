# Use — version-one product requirements

## 1. Product objective

Validate that one person will maintain a fridge and freezer inventory when
adding, locating, reviewing, and removing food is sufficiently fast.

## 2. Functional requirement notation

- `MUST`: required for the TestFlight beta.
- `SHOULD`: expected unless a documented technical reason defers it.
- `MAY`: optional enhancement.

## 3. Onboarding

### PRD-ONB-001

The app MUST explain the value proposition without requiring an account.

### PRD-ONB-002

The user MUST be able to create a fridge, a freezer, or both using starting
templates.

### PRD-ONB-003

The user MUST be able to rename compartments.

### PRD-ONB-004

Camera and notification permission requests MUST appear only when their purpose
is clear, and denial MUST not block onboarding.

### PRD-ONB-005

Onboarding SHOULD finish with a guided first item.

Acceptance:

- Completion state survives relaunch.
- Onboarding can be resumed.
- At least one usable storage layout can be created within one minute.

## 4. Home

### PRD-HOM-001

The home screen MUST show whether any item needs attention.

### PRD-HOM-002

It MUST show the highest-priority items, a compact storage overview, and one
contextual primary action.

### PRD-HOM-003

It MUST render without waiting for a network.

### PRD-HOM-004

It MUST follow `DESIGN_SYSTEM.md` for hero, sheet, controls, and bottom
navigation.

Acceptance:

- The initial viewport communicates the next useful action.
- State is not communicated only by color.
- The scan action is reachable from every primary tab.

## 5. Storage units and layouts

### PRD-STO-001

The user MUST be able to create named fridge and freezer storage units.

### PRD-STO-002

The user MUST be able to add, rename, reorder, and remove supported
compartments.

### PRD-STO-003

Layout editing MUST be a distinct mode from normal item movement.

### PRD-STO-004

Deleting a non-empty compartment MUST require item reassignment or cancellation.

Acceptance:

- No active item becomes silently orphaned.
- Invalid zero-sized layout elements cannot be saved.
- Layout persists after app termination.

## 6. Manual item entry

### PRD-ADD-001

Manual entry MUST work without camera or network access.

### PRD-ADD-002

The minimum required input is:

- Generic food type.
- Storage unit.
- Compartment or unassigned area.
- Confirmed date, accepted estimate, or review-needed state.

### PRD-ADD-003

Brand and quantity MUST be optional.

### PRD-ADD-004

The app SHOULD expose recent and frequent food types.

Acceptance:

- Unknown food types can be added.
- Omitted quantity is not treated as zero.
- New items appear immediately in all relevant views.

## 7. Barcode scanning

### PRD-BAR-001

The scan action MUST recognize native-supported retail barcodes.

### PRD-BAR-002

Lookup order MUST be:

1. Local corrected cache.
2. Configured external provider.
3. Manual generic classification.

### PRD-BAR-003

An unknown barcode MUST never block item creation.

### PRD-BAR-004

A user correction SHOULD be cached locally for the barcode.

Acceptance:

- Provider failure returns to a recoverable workflow.
- Manual entry remains available.
- The proposed category can be corrected before saving.

## 8. Date scanning

### PRD-DAT-001

The app MUST offer printed-date scanning after product identification.

### PRD-DAT-002

Every recognized date MUST be confirmed or corrected by the user.

### PRD-DAT-003

The user MUST classify a printed date as:

- Use by.
- Best before.
- Unknown printed date.

### PRD-DAT-004

The user MUST be able to skip scanning and enter a date manually.

### PRD-DAT-005

An inferred year MUST be shown explicitly.

Acceptance:

- Low-confidence OCR is never silently confirmed.
- Date source and date kind persist.
- Batch codes are not automatically treated as confirmed dates.

## 9. Shelf-life engine

### PRD-SHE-001

Every active item MUST have either a recommendation date or a review-needed
state.

### PRD-SHE-002

For refrigerated items, a relevant confirmed printed date MUST take precedence
unless an opening rule creates an earlier recommendation.

### PRD-SHE-003

For frozen items, a category rule SHOULD create a best-quality estimate.

### PRD-SHE-004

The engine MUST preserve the distinction among:

- Use-by safety date.
- Best-before quality date.
- Opened estimate.
- Freezer quality estimate.
- Manual recommendation.
- Unknown printed date.

### PRD-SHE-005

All estimates MUST be editable.

### PRD-SHE-006

Rule updates MUST NOT overwrite user overrides.

Acceptance:

- Calculations are deterministic and unit tested.
- Freezer guidance is not called an official expiration date.
- UI can explain why the visible recommendation was selected.

## 10. Mark as opened

### PRD-OPE-001

Eligible items MUST expose Mark as Opened.

### PRD-OPE-002

The default opened date is the current local calendar date and MUST be editable.

### PRD-OPE-003

Opening MUST preserve the printed date and recalculate the visible
recommendation.

### PRD-OPE-004

The user MUST be able to undo or edit the opening event.

Acceptance:

- Original date remains visible.
- Recalculation is immediate.
- Missing opening rule produces an explanation rather than an error.

## 11. Quantity

### PRD-QTY-001

Quantity MUST remain optional.

### PRD-QTY-002

The model SHOULD support count, mass, volume, fraction, and unknown.

### PRD-QTY-003

Recipe matching MUST distinguish unknown quantity from confirmed sufficiency.

Acceptance:

- No quantity prompt blocks item creation.
- Unknown quantity is not zero.
- Quantity can be added later.

## 12. Visual storage map

### PRD-MAP-001

Storage MUST offer a horizontal zone selector and a responsive item grid.

### PRD-MAP-002

The user MUST be able to move an item between valid compartments.

### PRD-MAP-003

Movement MUST update persistent location and ordering.

### PRD-MAP-004

A list alternative and accessible move action MUST exist.

### PRD-MAP-005

The map MUST communicate approximate location rather than exact package size.

Acceptance:

- Failed drops restore the prior state.
- VoiceOver can move items without drag.
- Crowded zones remain navigable.

## 13. Going Bad

### PRD-GOB-001

The app MUST compute:

- Fresh.
- Use soon.
- Due today.
- Past recommended date.
- Requires review.

Frozen is contextual and can coexist with these states.

### PRD-GOB-002

Going Bad MUST sort deterministically by urgency and date semantics.

### PRD-GOB-003

Each row or card MUST show name, relevant date, date source, location, and
available quick actions.

### PRD-GOB-004

The UI MUST distinguish a use-by date from an estimated quality date.

Acceptance:

- The user can explain why an item appears.
- Red does not automatically claim unsafe unless the underlying date kind
  supports that wording.
- Low-confidence items can be reviewed.

## 14. Removal and history

### PRD-REM-001

Removing an item MUST record one of:

- Used.
- Thrown away.
- Expired.
- Donated.

### PRD-REM-002

Used SHOULD be the fastest path.

### PRD-REM-003

A history event MUST be durable before the active record disappears.

### PRD-REM-004

Recent removal MUST support undo.

Acceptance:

- No duplicate history.
- Undo restores location and metadata.
- Statistics update correctly.

## 15. Notifications

### PRD-NOT-001

The app MUST support an optional daily local summary.

### PRD-NOT-002

The user MUST choose or accept a reminder time.

### PRD-NOT-003

The app MUST summarize urgent items rather than emit one notification per item.

### PRD-NOT-004

Inventory changes MUST reschedule or remove stale reminders.

Acceptance:

- Denial does not impair in-app behavior.
- Used items do not produce later stale reminders.
- Tapping a reminder opens relevant content.

## 16. Insights

### PRD-INS-001

Insights MUST show local counts for used, thrown away, expired, and donated.

### PRD-INS-002

It SHOULD show used-versus-wasted proportion and frequently wasted categories
after sufficient data exists.

### PRD-INS-003

It MUST NOT claim exact money or environmental savings without defensible data.

Acceptance:

- History can be cleared separately from active inventory.
- Calculations are tested.
- Empty states explain what will appear.

## 17. Meals

### PRD-REC-001

Meals MUST support Make Now and Almost Possible sections using a provider
abstraction.

### PRD-REC-002

Ranking MUST prioritize urgent ingredients.

### PRD-REC-003

Missing ingredients and quantity uncertainty MUST be explicit.

### PRD-REC-004

The first beta MUST work with mock or local recipe content.

### PRD-REC-005

A network provider MUST fail gracefully and MUST NOT modify inventory.

### PRD-REC-006

No unrestricted production AI key may be bundled.

Acceptance:

- Ranking is testable offline.
- Recipe cards remain usable without images.
- External payloads omit profile identity, storage coordinates, and full
  history.

## 18. Settings and data controls

### PRD-SET-001

Settings MUST include:

- Notification preferences.
- Local profile.
- Storage management.
- Export.
- Clear history.
- Clear barcode and image caches.
- Delete all data.
- Privacy explanation.
- Online-feature toggles.

### PRD-SET-002

Destructive actions MUST require confirmation.

Acceptance:

- Cache clearing does not delete inventory.
- Core inventory works with all networking disabled.
- Delete All removes local personal data.

## 19. Nonfunctional requirements

### Accessibility

- Dynamic Type.
- VoiceOver.
- Reduce Motion.
- Increased contrast.
- 44 pt targets.
- Non-color semantics.
- Accessible alternatives to drag.

### Performance

- Usable initial screen without network.
- Responsive with 1,000 combined active and historical records.
- Thumbnail-sized grid imagery.
- Camera work stops when scanner is inactive.

### Reliability

- Tested SwiftData migrations.
- User corrections survive ruleset changes.
- External-service errors never corrupt local state.
- Destructive actions support undo where practical.

### Privacy

- Core inventory is on-device.
- No account.
- Optional requests use minimized payloads.
- No third-party behavioral analytics required for beta.
- Secrets are excluded from source control.

## 20. Beta release gate

The beta is ready when:

- Manual inventory is complete.
- Unknown barcode and OCR failure have manual paths.
- Every item has an explainable recommendation or review state.
- Storage movement persists.
- Opened calculations work.
- History and undo are reliable.
- Reminders are current.
- Major UI matches the design specification.
- VoiceOver completes the core loop.
- Critical tests pass.
- A physical iPhone completes barcode, date, haptic, and notification checks.
- The build installs through TestFlight without a production secret.
