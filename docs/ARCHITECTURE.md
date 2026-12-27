# Use — iOS architecture

## 1. Architecture goals

- Native iOS implementation with minimal dependencies.
- Local-first and offline-capable core.
- Deterministic, testable date logic.
- Clear separation between persistence, domain logic, services, and SwiftUI.
- Replaceable product and recipe providers.
- Migration-ready SwiftData schema.
- Efficient OpenCode implementation in bounded vertical slices.

## 2. Project targets

Recommended Xcode targets:

```text
Use                 iOS application
UseTests            Unit and domain tests
UseUITests          UI and end-to-end tests
```

Optional later target:

```text
UseWidgets          Home-screen widgets after the beta core is stable
```

Do not create extensions during foundation work unless a milestone requires
them.

## 3. Directory structure

```text
Use/
├── App/
│   ├── UseApp.swift
│   ├── AppEnvironment.swift
│   ├── AppRouter.swift
│   └── RootView.swift
├── Domain/
│   ├── Models/
│   ├── ValueTypes/
│   ├── ShelfLife/
│   ├── Recipes/
│   └── Errors/
├── Persistence/
│   ├── Models/
│   ├── ModelContainerFactory.swift
│   ├── Repositories/
│   ├── Migrations/
│   └── PreviewStore.swift
├── Services/
│   ├── ProductLookup/
│   ├── BarcodeScanning/
│   ├── DateScanning/
│   ├── Notifications/
│   ├── RecipeProviders/
│   ├── Images/
│   └── Export/
├── Features/
│   ├── Onboarding/
│   ├── Home/
│   ├── Storage/
│   ├── AddItem/
│   ├── ItemDetails/
│   ├── GoingBad/
│   ├── Meals/
│   ├── Insights/
│   └── Settings/
├── DesignSystem/
│   ├── Tokens/
│   ├── Components/
│   ├── Icons/
│   └── Illustrations/
├── Resources/
│   ├── ShelfLifeRules/
│   ├── SampleData/
│   └── Assets.xcassets
└── SupportingFiles/
```

Feature folders contain their views, state, and feature-specific components.
Cross-feature domain behavior belongs outside feature views.

## 4. Dependency direction

```text
SwiftUI Features
      ↓
Feature state / use cases
      ↓
Domain services and protocols
      ↓
Repositories and provider protocols
      ↓
SwiftData / VisionKit / URLSession / UserNotifications
```

Rules:

- Domain code does not import SwiftUI.
- Shelf-life calculations do not import SwiftData.
- Views do not make URLSession calls.
- Scanner views produce typed observations, not persistent writes.
- Repositories do not decide visual freshness colors.
- External providers cannot directly mutate inventory.

## 5. App environment

Create one composition root that constructs dependencies:

```swift
@MainActor
struct AppEnvironment {
    let storageRepository: StorageRepository
    let foodRepository: FoodRepository
    let historyRepository: HistoryRepository
    let barcodeCache: BarcodeCache
    let productLookup: ProductLookupService
    let shelfLifeEngine: ShelfLifeEngine
    let notificationScheduler: NotificationScheduling
    let recipeService: RecipeService
    let clock: AppClock
}
```

This is conceptual, not a required exact signature.

Provide:

- Live environment.
- Preview environment.
- Test environment.

Avoid a global mutable singleton. Inject dependencies through environment values,
initializers, or feature constructors using one consistent strategy.

## 6. Navigation

Use typed application destinations rather than string routes.

Primary tabs:

```text
home
storage
meals
insights
```

Modal routes:

```text
addItem
scanBarcode
scanDate
editItem
editLayout
removalReason
settings
```

The scan button initiates a modal flow and is not a fifth tab.

Navigation state must remain simple enough to restore after temporary
backgrounding, but full deep-link persistence is not required in v1.

## 7. Persistence boundary

SwiftData models are persistence representations. Domain value types may be
introduced where calculations need isolation from persistence.

Repositories own multi-step mutations such as:

- Add item and assign location.
- Move item.
- Mark opened and recalculate.
- Remove item and create history.
- Undo removal.
- Delete a storage unit safely.
- Apply a ruleset recalculation without overwriting user overrides.

Views should not perform these multi-step writes directly.

## 8. Shelf-life engine

The engine is a pure service with inputs such as:

- Food category.
- Storage type.
- Added/frozen date.
- Printed date and kind.
- Opened date.
- Manual override.
- Ruleset version.
- Current local calendar date.

It returns a typed result:

```text
recommendation date
basis
classification: safety | quality | unknown
confidence
explanation key
rule identifier
calculation version
needs review
```

The UI localizes explanation keys.

## 9. Scanning architecture

### Barcode

Wrap the native scanner in a small adapter that emits:

```text
barcode payload
symbology
timestamp
```

The coordinator debounces duplicate observations and stops after a confirmed
scan.

### Date OCR

The date scanner emits candidate strings and bounding regions. A parser creates
ranked date candidates but does not save them.

The user confirms:

- Date.
- Date kind.
- Inferred year.
- Product association.

### Workflow state

The Add Item feature owns a draft object independent of SwiftData until final
confirmation.

Suggested states:

```text
choose method
scan barcode
resolve product
scan date
confirm date
choose storage
choose compartment
optional details
review
saving
completed
error
```

No partial persistent food item is required before confirmation.

## 10. Product lookup

Protocol:

```swift
protocol ProductLookupService: Sendable {
    func lookup(barcode: String) async throws -> ProductLookupResult?
}
```

Composite behavior:

1. Local cache.
2. Remote provider when enabled and online.
3. Nil result to trigger manual classification.

The remote DTO remains isolated from domain models. Map only the needed fields.

## 11. Notifications

The notification scheduler receives a summary projection, not raw persistent
objects.

Responsibilities:

- Request authorization when asked.
- Schedule at most 14 future daily summaries, only for nonempty projected days.
- Cancel stale pending requests.
- Open the Going Bad route through notification metadata.
- Respect settings and privacy.

Do not schedule one notification per active item in v1.

Concrete shape (Implementation 6):

- `DailySummaryBuilder` is a pure domain function projecting which items need
  attention for a given local date, returning `nil` when nothing does.
- `NotificationScheduling` (protocol) is implemented by
  `LocalNotificationScheduler` over a thin `UNUserNotificationCenterProtocol`
  adapter (the real center cannot be subclassed) and by
  `MockNotificationScheduler` for previews and deterministic tests.
- `NotificationCoordinator` (@MainActor, observable) owns authorization
  status, the disable-all preference, rescheduling, and the notification-tap
  deep link (`pendingRoute`). It projects up to 14 future calendar occurrences,
  each at its actual local fire date. Every inventory/date mutation, app launch,
  foregrounding and preference/time change replaces only the app's managed
  generation (`use.daily-summary.v2.<UUID>.<slot>` and legacy ID). Stale
  async requests and permission results are checked against latest intent;
  the finite offline horizon is disclosed. `FoodRepository` exposes a post-commit `onInventoryChange`
  hook so views never have to remember to reschedule.
- `NotificationResponseHandler` (NSObject) bridges
  `UNUserNotificationCenter` delegate callbacks to the coordinator so the
  observable coordinator stays free of `NSObject`.
- The deep link lands in `AppRoute.goingBad` (a modal sheet), leaving Home's
  in-app push path untouched.
- Mock mode is selected by launch arguments
  (`-USE_NOTIFICATION_MODE mock`, `-USE_MOCK_NOTIFICATION_DENIED`,
  `-USE_MOCK_NOTIFICATION_TAP`) so UI tests never touch the system
  notification center.

## 12. Recipe architecture

Separate:

- Ingredient normalization.
- Inventory availability projection.
- Match scoring.
- Recipe provider.
- UI presentation.

Providers:

```text
BundledRecipeProvider
MockRecipeProvider
FutureRemoteRecipeProvider
```

The local matcher ranks recipes even if the provider itself is remote.

Remote output must decode into a strict DTO and be validated before use.

### Implemented shapes (Milestone 7)

- `Domain/Recipes/RecipeModels.swift` defines `Recipe` (bundled image name),
  `RecipeIngredient` (canonical key, display name, optional `RecipeAmount`
  with kind + Decimal value), and `RecipeAnalysis` (connection, plan states,
  per-ingredient matches, urgency window).
- `IngredientNormalizer` folds case/accents and matches against a curated
  EN + DA alias registry; unregistered names never match and are never
  guessed.
- `RecipeMatcher` visits each recipe ingredient: satisfied, uncertain
  quantity, insufficient confirmed, or missing. Unknown quantity forces
  `uncertainQuantity`; only a confirmed insufficiency blocks Make Now, so a
  recipe lands in Almost Possible rather than claiming safety on a guess.
- Deterministic ranking: urgent ingredient count, then earliest urgent date,
  then section-specific closeness, then an bounded local recency penalty, then title/ID. `RecipeRecency` stores at most
  32 known recipe identifiers and local times for 14 days in the injected
  preferences store (no inventory or network).
- `RecipeProvider` protocol (current recipes + cached suggestions); the live
  app uses `BundledRecipeProvider` (strict JSON in `Resources/Recipes/`,
  package-version validation, throws `UseError.recipeUnavailable`); previews
  and tests use `MockRecipeProvider`; `FailingRecipeProvider` is a test
  double only.
- `RecipeService` turns provider content into sorting-ready recipe inputs;
  `MealsViewModel` owns the section queries, the suggested-now set, and the
  categorical date math (today..3) for the UI.
- `/Domain/Recipes/` and `.content` never import SwiftUI or SwiftData.

## 13. Image handling

- Bundled category illustrations through asset catalogs.
- Optional remote thumbnails through an actor-isolated cache.
- Thumbnail decoding sized for display.
- Disk cache with configurable byte cap.
- No original packaging image saved by default.
- Placeholder and text fallback always available.

## 14. Concurrency

- UI-facing state and SwiftData context use the appropriate main actor.
- Networking, image decoding, and rule-file parsing use structured concurrency.
- Services intended across tasks conform to `Sendable` where valid.
- Avoid unstructured detached tasks unless a documented need exists.
- Cancellation should follow scanner and view lifecycles.
- Inject a clock for date-dependent tests.

## 15. Error model

Domain errors should be typed and mapped to user-facing messages.

Categories:

- Permission denied.
- No recognition.
- Provider unavailable.
- Invalid date.
- Persistence failure.
- Invalid move.
- Ruleset unavailable.
- Notification scheduling failure.
- Recipe unavailable.

Expected states such as unknown barcode and no OCR result are not fatal errors.

## 16. Logging

Use Apple's logging facilities with subsystem and category boundaries.

Do not log:

- Full inventory.
- Notes.
- API keys.
- Authentication headers.
- Complete recipe payloads.
- Product history.

Use privacy annotations and log identifiers only when diagnostically necessary.

## 17. Dependency policy

Initial target: zero third-party runtime dependencies.

A dependency proposal must document:

- Native limitation.
- License.
- Maintenance.
- binary size.
- privacy.
- migration/removal plan.

## 18. Migration strategy

- Use an explicit versioned SwiftData schema from the first committed model.
- Keep enums persisted as stable raw strings.
- Add optional properties before making anything required.
- Test migration from every released TestFlight schema.
- Preserve manual fields and stable UUIDs.
- Never use app deletion as the normal migration solution.

See `DATA_MODEL.md`.

## 19. Build configurations

Recommended:

```text
Debug
Release
```

Optional later:

```text
Beta
```

Configuration values:

- Provider base URLs.
- Feature flags.
- Image-cache limit.
- Debug sample-data switch.

No secret belongs in `.xcconfig` committed to Git. Developer-only secrets must
remain outside source control and must not be required for the core app.

## 20. OpenCode and Xcode workflow

OpenCode operates as an ACP subprocess started by Xcode.

Architecture implications:

- Keep the repository root discoverable.
- Keep `AGENTS.md` concise.
- Use modular files so the agent can load task-specific context.
- Prefer Xcode build and test feedback after each bounded slice.
- Do not ask the agent to infer build schemes; it must inspect them.
- Do not load every planning document on every turn.

See `OPENCODE_XCODE_WORKFLOW.md`.


### Isolated native UI test configuration (December 2026)

The exact `-USE_UI_TEST_ISOLATED_STORE` launch switch is accepted only in DEBUG simulator builds. Use a fresh in-memory container and independently named default suite, mock scanner and notifications, no production-store migration marker or deletion. Release and physical-device builds do not enable the fixture path. Camera adapter checks availability/start and forwards runtime unavailability to the current session's explicit manual fallback.


### Daily flow and local backup (December 2026)

Setup and profile are non-blocking local preferences; durable units/items determine setup progress. Category edits retain confirmed independent date inputs; remaining fraction is a separate atomic operation. Inventory search uses a read-only value projection and exact location/category IDs.

The local archive codec uses explicit versioning and conservative size/field/relationship validation. A selected file becomes an immutable preview; restore refuses any nonempty inventory, storage or history and writes once only after confirmation, rolling back failures. Cache/preferences omitted. Separate permanently destructive reset requires exact confirmation and a second UI confirmation; database transaction precedes resetting known preferences and managed reminders.

Recipe analysis indexes canonical item names once per catalogue, excludes confirmed empty packages and compares aggregate amounts in the required unit. Original bundled-style vector artwork is generated locally by SwiftUI Canvas, with neutral plate fallback. No network expansion.


### Grocery and system navigation (December 2026)

Grocery mode uses the existing confirmed draft/save path; each scan/draft has identity and callback guards. Recent validated destinations are local UUID pairs (five max) written post-save. Undo uses an in-memory repository-issued current session permit and exact record comparison; no ordinary removal history or arbitrary deletion.

Pure UseQuickRoute/QuickRouteQueue represent bounded navigation, resolve live IDs only in the active app; RootView gates existing modals and uses explicit picker fallback for stale destination. No app-wide external intent, scheme or extension configured yet. UseWidgetSnapshot is aggregate-only, default off and expiry/lock/privacy-redaction safe by construction; publication, app-group, signing and actual widgets/controls are separate native gates. Locked capture must use OS-managed camera session and authenticated continuation, no inventory or network.
