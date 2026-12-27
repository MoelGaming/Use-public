# Use — production plan

## 1. Release target

Build a polished personal TestFlight beta for iPhone running iOS 26. The first
release validates the daily inventory loop before public monetization,
household sync, pantry support, or a full AI meal service.

## 2. Included scope

- SwiftUI application.
- SwiftData local persistence.
- Fridge and freezer creation.
- Custom shelf and compartment names and layouts.
- Manual item creation.
- Barcode scanning and external lookup with local cache.
- Unknown-barcode generic classification.
- Expiry-date OCR with mandatory confirmation.
- Printed use-by and best-before semantics.
- Category-based freezer quality estimates.
- Explicit Mark as Opened.
- Optional quantity.
- Approximate drag-and-drop placement.
- Accessible list and move alternatives.
- Going Bad queue.
- Local notification summary.
- Removal reasons and undo.
- Basic history and statistics.
- Local or mock recipe matching.
- Experimental provider boundary for future Pro meals.
- Data export and destructive reset controls.

## 3. Postponed

- Android, iPad-specific, web, and Apple Watch apps.
- Accounts and authentication.
- CloudKit and family sharing.
- Pantry and cupboard storage.
- Receipt import.
- Nutrition and calorie tracking.
- Public subscriptions and production paywall.
- Unlimited AI use.
- Recipe chat.
- Exact physical package dimensions.
- Production analytics SDKs.

## 4. Technology choices

- Swift and SwiftUI.
- SwiftData.
- VisionKit and Vision for barcode and text capture.
- UserNotifications.
- URLSession for optional product and recipe providers.
- StoreKit 2 only when a public monetized release begins.
- CloudKit only in a later multi-device phase.
- Apple frameworks preferred over third-party packages.

## 5. Production phases

### Phase 0 — Documentation and project foundation

Deliver:

- Repository documentation.
- Xcode project and targets.
- Buildable app shell.
- Design tokens.
- SwiftData container.
- Unit and UI test targets.
- Sample and preview environments.

Exit gate:

- Clean build.
- Tests run.
- Agent instructions discovered.
- No feature code depends on a network.

### Phase 1 — Manual inventory

Deliver:

- Storage-unit and compartment management.
- Manual food search and entry.
- Item detail and edit.
- Optional quantity.
- Removal with history and undo.

Exit gate:

The app provides real value without the camera.

### Phase 2 — Shelf-life behavior

Deliver:

- Rule schema and loader.
- Deterministic recommendation engine.
- Date-source explanations.
- Mark as Opened.
- Freshness states.
- Going Bad ordering.

Exit gate:

Every item has a transparent recommendation or a review-needed state.

### Phase 3 — Visual storage

Deliver:

- Layout editor.
- Zone selector.
- Two- or three-column item grid.
- Drag-and-drop.
- Accessible movement action.
- List view.
- Crowded-zone handling.

Exit gate:

The visual and list views reflect the same persistent inventory.

### Phase 4 — Scanning

Deliver:

- Barcode capture.
- Local cache.
- Product provider.
- Unknown-product flow.
- Date OCR.
- Date confirmation.
- Permission and offline fallbacks.
- Rapid-scan foundation.

Exit gate:

Camera workflows are faster than manual entry for common products but never
required.

### Phase 5 — Notifications and insights

Deliver:

- Daily local summary.
- Rescheduling after inventory changes.
- History dashboard.
- Used-versus-wasted statistics.
- Positive streak or progress.

Exit gate:

No stale reminders and no unsupported impact claims.

### Phase 6 — Meal prototype

Deliver:

- Recipe models.
- Ingredient normalization.
- Make Now and Almost Possible.
- Expiring-ingredient ranking.
- Mock/local provider.
- Experimental network-provider interface.
- Structured response validation.

Exit gate:

Meals remains useful or gracefully empty without a network provider.

### Phase 7 — Visual polish and beta hardening

Deliver:

- Home hero.
- Floating Liquid Glass-style navigation.
- Recipe cards.
- Empty states and limited mascot use.
- Accessibility audit.
- Migration tests.
- 1,000-record performance fixture.
- Physical-device camera and notification tests.
- TestFlight build.

## 6. Home and navigation direction

The authoritative UI is defined in `DESIGN_SYSTEM.md`.

Key locked decisions:

- Full-bleed photographic hero taking roughly half of the initial viewport.
- Dark upper scrim and background-colored lower transition.
- Condensed uppercase hero headline.
- Overlapping white content sheet.
- Four-tab floating glass navigation.
- Separate circular scan action.
- Contextual black pill CTA.
- Saturated freshness colors.
- Rounded cards, pills, and icons.
- Mascot limited to onboarding, tips, and empty states.

## 7. Shelf-life data strategy

Do not invent authoritative durations in code.

The bundled ruleset must:

- Store a source and retrieval date for every rule.
- Separate safety-oriented guidance from quality guidance.
- Prefer Danish and EU official guidance where applicable.
- Use other official sources only when local guidance lacks coverage.
- Support rule versioning and corrections.
- Preserve user overrides.

Potential official research inputs include the Danish Veterinary and Food
Administration, European Commission date-marking guidance, and FoodKeeper or
official cold-storage charts. The app must still communicate that conditions,
temperature, packaging, and handling affect real shelf life.

## 8. Product-data strategy

Product lookup is an aid, not a dependency.

Lookup order:

1. Local corrected cache.
2. Configured public product database.
3. Generic manual type.
4. Save the correction locally.

Retain only fields needed by Use:

- Barcode.
- Generic name.
- Normalized category.
- Optional brand.
- Optional package quantity.
- Optional compact image reference.

## 9. Recipe strategy

The core matching process should be local:

1. Normalize current inventory.
2. Determine urgent ingredients.
3. Compare against recipes.
4. Rank exact matches above almost-possible matches.
5. Mark quantity uncertainty.

A future network or AI provider receives only minimal normalized ingredient
data. It never receives visual storage coordinates, full history, or local
profile identity.

## 10. Future monetization

### Free core

- Unlimited basic inventory.
- Barcode and manual entry.
- Date scanning and estimates.
- One main fridge and freezer.
- Basic layout.
- Going Bad.
- Local reminders.
- Basic insights.

### Candidate Pro value

- Meal recommendations.
- Multiple storage units.
- Advanced layout templates.
- Bulk and recurring-item workflows.
- Detailed trends.
- Widgets and App Intents.
- Cloud sync and household sharing.
- Advanced notification rules.
- Export formats.

A paid AI feature needs quotas or fair-use limits and a protected server-side
key before public release. The personal beta should use mocks or a developer
configuration, not a production subscription system.

## 11. Main risks

### Entry fatigue

Mitigation:

- Generic type instead of required brand.
- Optional quantity.
- Recents and frequent items.
- Local barcode corrections.
- Rapid removal and undo.
- Later rapid-scan mode.

### Incorrect date guidance

Mitigation:

- Preserve source and date type.
- Mandatory OCR confirmation.
- User override.
- Versioned sourced rules.
- Quality wording for freezer estimates.
- No absolute safety guarantee.

### Visual clutter

Mitigation:

- Category illustrations.
- Grouping and count badges.
- Approximate order rather than exact dimensions.
- List fallback.
- Expand crowded zones.

### AI cost and key leakage

Mitigation:

- Keep AI outside the core.
- Mock provider for beta.
- Minimal payloads.
- Protected proxy before public launch.
- Fair-use limits.

## 12. Beta success measures

- Known product addition usually below 15 seconds.
- Unknown product addition usually below 30 seconds.
- Manual entry always works.
- Dates clearly show whether printed, opened, estimated, or manual.
- Inventory survives updates and relaunches.
- Visual placement helps locate actual food.
- Reminder summary remains current.
- VoiceOver can complete the core loop.
- App remains responsive with 1,000 combined active and historical records.
- No inventory data leaves the device except through a clearly activated
  optional online feature.
