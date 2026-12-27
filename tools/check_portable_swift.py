#!/usr/bin/env python3
"""Run Use's portable logic tests without Xcode, on a disposable Swift package.

This never opens an app data store, modifies the checkout, or installs anything.
It is not a SwiftUI/SwiftData/iOS SDK compilation or a release gate. It copies
selected real sources and tests, extracting value/protocol declarations from
mixed platform files at explicit boundaries; extraction fails if they change.
Requires Python 3 and a Swift 6.4 toolchain already on PATH (or --swift).
"""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


SOURCES = (
    "Use/Domain/Inventory/CompleteUndoSnapshot.swift",
    "Use/Features/AddItem/GrocerySession.swift",
    "Use/Domain/SystemIntegration/UseQuickRoute.swift",
    "Use/Domain/SystemIntegration/UseWidgetSnapshot.swift",
    "Use/Domain/Insights/InsightsStatistics.swift",
    "Use/Domain/Export/LocalArchive.swift",
    "Use/Features/Settings/LocalSetupPreferences.swift",
    "Use/Features/ItemDetails/RemainingAmountInput.swift",
    "Use/Domain/ValueTypes/PlacementOrder.swift",
    "Use/Domain/Recipes/RecipeRecency.swift",
    "Use/Domain/Recipes/RecipeIllustrationKind.swift",
    "Use/Domain/Inventory/InventorySearch.swift",
    "Use/Domain/Recipes/IngredientAvailability.swift",
    "Use/Domain/Recipes/IngredientNormalizer.swift",
    "Use/Domain/Recipes/RecipeMatcher.swift",
    "Use/Domain/Recipes/RecipeModels.swift",
    "Use/Domain/ShelfLife/FreshnessProjection.swift",
    "Use/Domain/ShelfLife/GoingBadSorter.swift",
    "Use/Domain/ShelfLife/ShelfLifeExplanation.swift",
    "Use/Domain/Notifications/DailySummaryBuilder.swift",
    "Use/Domain/ValueTypes/UseEnums.swift",
    "Use/Domain/ValueTypes/ItemQuantity.swift",
    "Use/Domain/ValueTypes/ItemDateChoice.swift",
    "Use/Domain/ValueTypes/ProductLookupResult.swift",
    "Use/Domain/ValueTypes/ScannedBarcode.swift",
    "Use/Domain/Errors/UseError.swift",
    "Use/Domain/AppClock.swift",
    "Use/Services/RecipeProviders/RecipeProvider.swift",
    "Use/Services/RecipeProviders/MockRecipeProvider.swift",
    "Use/Services/RecipeService.swift",
    "Use/Features/Meals/MealsViewModel.swift",
    "Use/Features/AddItem/ScanOutcome.swift",
    "Use/Features/AddItem/ScanFlowModel.swift",
    "Use/Features/Storage/LayoutTemplates.swift",
    "Use/Services/DateScanning/DateTextParser.swift",
    "Use/Services/DateScanning/ScannedDateConfirmation.swift",
    "Use/Services/Notifications/MockNotificationScheduler.swift",
)
TESTS = (
    "CompleteUndoPlannerTests",
    "GrocerySessionTests",
    "PerformanceFixtureTests",
    "SystemIntegrationBoundaryTests",
    "LocalArchiveCodecTests",
    "LocalSetupAndRemainingTests",
    "PlacementOrderTests",
    "RecipeRecencyTests",
    "InventorySearchTests",
    "RecipeMatchingTests", "DateTextParserTests", "LayoutTemplateTests",
    "ScanStateRaceTests", "DailySummaryBuilderTests", "GoingBadSorterTests",
    "FreshnessProjectionTests",
)


def between(text: str, start: str, end: str) -> str:
    if text.count(start) != 1 or text.count(end) != 1:
        raise ValueError(f"Expected exactly one of each extraction marker: {start!r}, {end!r}")
    a, b = text.index(start), text.index(end)
    if a >= b:
        raise ValueError(f"Extraction markers out of order: {start!r}, {end!r}")
    return text[a:b].rstrip() + "\n"


def make_package(repo: Path, package: Path) -> None:
    sources, tests = package / "Sources/Use", package / "Tests/UseTests"
    sources.mkdir(parents=True)
    tests.mkdir(parents=True)

    def read(name: str) -> str:
        return (repo / name).read_text(encoding="utf-8")

    def write(folder: Path, name: str, data: str) -> None:
        (folder / name).write_text(data, encoding="utf-8")

    for name in SOURCES:
        shutil.copyfile(repo / name, sources / Path(name).name)
    for name in TESTS:
        shutil.copyfile(repo / "UseTests" / f"{name}.swift", tests / f"{name}.swift")

    # These are exact source declarations, not reimplemented fakes.
    write(sources, "AddItemDraft.swift", "import Foundation\n" + between(
        read("Use/Features/AddItem/AddItemView.swift"), "struct AddItemDraft {", "/// Manual food entry:"))
    write(sources, "RecentFoodSuggestion.swift", "import Foundation\n" + between(
        read("Use/Features/AddItem/RecentFoods.swift"), "struct RecentFoodSuggestion:", "/// Source of recent"))
    write(sources, "ProductLookupBoundary.swift", "import Foundation\n" + between(
        read("Use/Services/ProductLookup/ProductLookupService.swift"), "enum ProductLookupOutcome:", "/// Composite lookup"))
    write(sources, "BarcodeScanningBoundary.swift", "import Foundation\n" + between(
        read("Use/Services/BarcodeScanning/BarcodeScanning.swift"), "enum CameraAuthorizationStatus:", "/// Live camera capability"))
    write(sources, "AppRoute.swift", "import Foundation\n" + between(
        read("Use/App/AppRouter.swift"), "enum AppRoute:", "/// Typed navigation state"))
    notification = read("Use/Services/Notifications/NotificationScheduling.swift")
    scheduling_start = "protocol NotificationScheduling:"
    if notification.count(scheduling_start) != 1:
        raise ValueError("NotificationScheduling boundary changed")
    write(sources, "NotificationSchedulingBoundary.swift", "import Foundation\n" + between(
        notification, "enum NotificationAuthorizationStatus:", "/// Thin adapter over") +
        notification[notification.index(scheduling_start):])
    write(sources, "NotificationCoordinator.swift", "import Foundation\nimport Observation\n" + between(
        read("Use/Services/Notifications/NotificationCoordinator.swift"), "enum NotificationSettingsKeys {", "extension FoodItemRecord {"))


    # Keep the draft regressions and their original fixed clock/date helper;
    # the remaining ScanFlowTests use SwiftData and run in the native target.
    scan = read("UseTests/ScanFlowTests.swift")
    start = "    @Test func replacingScannedProductCannotInheritDateOrQuantity()"
    if scan.count(start) != 1 or not scan.rstrip().endswith("}"):
        raise ValueError("Draft regression extraction boundary changed")
    cases = scan[scan.index(start):]
    helper = between(scan, "    private func date(", "    /// Fails")
    clock = between(read("UseTests/TestSupport.swift"), "struct FixedClock: AppClock {", "/// Builds repositories")
    write(tests, "DraftRegressionTests.swift", "import Foundation\nimport Testing\n@testable import Use\n" + clock +
          "@MainActor\nstruct DraftRegressionTests {\n    private let clock = FixedClock()\n"
          "    private let calendar = Calendar(identifier: .gregorian)\n" + helper + cases)
    notification_tests = read("UseTests/NotificationCoordinatorTests.swift")
    race_start = "/// A controllable asynchronous boundary"
    if notification_tests.count(race_start) != 1:
        raise ValueError("Notification race test boundary changed")
    write(tests, "NotificationQueueRaceTests.swift", "import Foundation\nimport Testing\n@testable import Use\n" +
          notification_tests[notification_tests.index(race_start):])
    write(package, "Package.swift", '''// swift-tools-version: 6.4
import PackageDescription
let package = Package(name: "UsePortableValidation", targets: [
    .target(name: "Use", swiftSettings: [.defaultIsolation(MainActor.self)]),
    .testTarget(name: "UseTests", dependencies: ["Use"], swiftSettings: [.defaultIsolation(MainActor.self)])
], swiftLanguageModes: [.v5])
''')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--swift", default="swift", help="Path to an existing Swift 6.4+ executable")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--disable-swiftpm-sandbox", action="store_true", help="Only if needed in an already isolated development sandbox")
    args = parser.parse_args()
    root = args.repo.resolve()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    swift = shutil.which(args.swift)
    if not swift:
        parser.error("Swift toolchain not found; install official Swift separately")
    swiftc = str(Path(swift).with_name("swiftc"))
    files = sorted(str(p) for directory in ("Use", "UseTests", "UseUITests") for p in (root / directory).rglob("*.swift"))
    if not files:
        parser.error("No Use Swift sources found")
    subprocess.run([swiftc, "-frontend", "-parse", *files], check=True, cwd=root)
    print(f"Parsed {len(files)} Swift files (syntax only; not an iOS build).", flush=True)
    with tempfile.TemporaryDirectory(prefix="UsePortableValidation-") as temporary:
        package = Path(temporary)
        make_package(root, package)
        env = os.environ.copy()
        for key, name in (("HOME", "home"), ("XDG_CACHE_HOME", "cache"), ("CLANG_MODULE_CACHE_PATH", "clang")):
            path = package / name
            path.mkdir()
            env[key] = str(path)
        command = [swift, "test", "-j", str(args.jobs)]
        if args.disable_swiftpm_sandbox:
            command.append("--disable-sandbox")
        subprocess.run(command, cwd=package, env=env, check=True)
    print("Portable suite completed. Native Xcode/SwiftData/UI/device validation is still required.")


if __name__ == "__main__":
    main()
