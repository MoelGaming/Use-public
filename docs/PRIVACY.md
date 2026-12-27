# Use — privacy and data handling

## 1. Privacy position

Use is local-first. The inventory, layouts, dates, opening state, history,
statistics, corrections, and preferences remain on the device in v1.

No account is required.

## 2. Local data

Stored locally:

- Storage units and layouts.
- Active food records.
- Printed and estimated dates.
- Opening dates.
- Quantities.
- Removal history.
- Barcode corrections.
- Notification preferences.
- Local profile initials and meal preferences.
- Cached product metadata and optional thumbnails.

## 3. Network features

### Product lookup

May send:

- Scanned barcode.
- App-level request metadata necessary for networking.

Should retain only:

- Generic product name.
- Category.
- Optional brand.
- Optional package amount.
- Optional thumbnail reference.

Must not send local inventory or profile data.

### Recipe or AI provider

The Milestone 7 beta ships no network recipe or AI provider. Matching is local
against the bundled curated catalog. The provider seam exists strictly as a
protocol; once a remote implementation lands it may send only the minimum:

```text
normalized ingredient names
approximate or unknown quantity state
urgent-priority marker
serving count
dietary constraints
allowed number of missing ingredients
```

Must not send:

- User name or initials.
- Device advertising identifier.
- Storage coordinates.
- Full history.
- Notes.
- Barcode history.
- Exact home location.
- Unrelated inventory fields.

## 4. Permission prompts

### Camera

Explain barcode and date scanning. Manual entry remains available.

### Notifications

Explain the daily use-soon summary. In-app Going Bad remains available.

### Photos

Do not request broad photo-library access in v1 unless a later feature requires
it. Bundled and remote recipe imagery does not need photo-library permission.

## 5. Secrets

- No unrestricted paid-service key in the app bundle.
- No secrets in Git.
- No secret in documentation, previews, or test fixtures.
- Developer-only configuration remains untracked.
- A public AI feature needs a protected proxy and quota enforcement.

## 6. Logging

Do not log complete inventory, notes, API keys, or full payloads.

Diagnostic logging may include:

- Hashed or redacted barcode.
- Provider status code.
- Rule identifier.
- Non-personal error category.
- Build and schema version.

Use Apple's privacy-aware logging.

## 7. Analytics

No third-party behavioral analytics SDK is required for the personal beta.

For future analytics:

- Prefer privacy-preserving aggregate events.
- Document each event.
- Do not include food names by default.
- Provide an opt-out where appropriate.
- Update privacy disclosures before release.

## 8. Data controls

Settings must provide:

- Export active inventory and history.
- Clear barcode cache.
- Clear image cache.
- Clear history without deleting active inventory.
- Delete all local data.
- Disable online product lookup.
- Disable experimental recipe requests.
- Privacy explanation.

## 9. Export

Use a documented, user-readable format such as JSON plus optional CSV summary.

Export should include:

- Schema version.
- Export timestamp.
- Active items.
- Storage units and compartments.
- History, when selected.
- No provider secrets or internal cache files.

## 10. Future CloudKit

CloudKit is out of scope for v1.

Before enabling it:

- Define conflict behavior.
- Add migration and sync testing.
- Explain iCloud storage.
- Add opt-in or clear onboarding.
- Design household sharing permissions.
- Revisit deletion and retention.


### December local data controls

Local backup explicitly includes active inventory and storage and optionally removal history; user chooses the Files destination, which may be on-device or a provider the user selects. Use never uploads automatically. Backup omits preferences, barcode cache and provider credentials. Import is preview-only until a second confirmation, and only into an empty target, preserving existing cache/settings. Delete-all requires typed confirmation and a second confirmation; it does not erase previously exported files or alter OS permissions. Local recipe recency stores only bounded recipe IDs/timestamps; local profile initials remain on-device.


Grocery mode stores only up to five recent storage/compartment UUID pairs in local preferences after confirmed saves; session undo proof is memory-only. Aggregate widget snapshot format is default-off, contains only bounded counts and generation/expiry, no individual food data. No widget group, extension, external scheme or locked camera activation is included.
