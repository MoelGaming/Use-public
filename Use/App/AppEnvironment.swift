//
//  AppEnvironment.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import os
import SwiftData
import SwiftUI
import UserNotifications

/// Non-SwiftData settings keys. See `docs/DATA_MODEL.md` section 9.
enum UseSettingsKeys {
    /// The ruleset version currently persisted on record recommendations.
    static let shelfLifeRulesetVersion = "shelfLifeRulesetVersion"
    /// Opt-in online product lookup (default off, PRIVACY §3 and §8).
    static let onlineProductLookupEnabled = "onlineProductLookupEnabled"
}

/// Composition root for app dependencies. Injected through the SwiftUI
/// environment. See `docs/ARCHITECTURE.md` section 5.
@MainActor
struct AppEnvironment {
    let container: ModelContainer
    let defaults: UserDefaults
    let clock: any AppClock
    let storageRepository: StorageRepository
    let foodRepository: FoodRepository
    let recentFoods: any RecentFoodsProviding
    let ruleLoader: any ShelfLifeRuleLoading
    let shelfLifeEngine: any ShelfLifeEngine
    let ruleset: ShelfLifeRuleset
    let hapticFeedback: any HapticFeedback
    let barcodeCache: BarcodeCacheRepository
    let productLookup: ProductLookupService
    let barcodeScanner: any BarcodeScanning
    let dateTextParser: DateTextParser
    let notificationCoordinator: NotificationCoordinator
    /// Retains the notification-delegate bridge for the app lifetime.
    /// Nil in mock mode, where no `UNUserNotificationCenter` is touched.
    let notificationResponseHandler: NotificationResponseHandler?
    /// Local recipe matching. The beta ships bundled and mock content only;
    /// a network provider would replace this in a later milestone behind the
    /// same `RecipeProvider` seam (PRD-REC-004/005).
    let recipeService: RecipeService

    /// Production environment backed by the persistent store. Loads the
    /// bundled ruleset and recalculates estimate-driven items when the ruleset
    /// version changed since the last launch.
    static func live() -> AppEnvironment {
        let isolated = UseLaunchSettings.isolatedUITestStore
        let defaults: UserDefaults
        if isolated {
            // No reset or mutation of the real preferences. A fresh test
            // suite isolates the coordinator and Settings bindings per launch.
            guard let fixtureDefaults = UserDefaults(suiteName: "Use.UITest.\(UUID().uuidString)") else {
                fatalError("Unable to create isolated UI test preferences")
            }
            fixtureDefaults.set(false, forKey: UseSettingsKeys.onlineProductLookupEnabled)
            fixtureDefaults.set(false, forKey: NotificationSettingsKeys.dailyReminderEnabled)
            fixtureDefaults.set(NotificationSettingsKeys.defaultReminderTimeMinutes,
                                forKey: NotificationSettingsKeys.dailyReminderTimeMinutes)
            defaults = fixtureDefaults
        } else {
            defaults = .standard
        }
        let container: ModelContainer
        do {
            container = try ModelContainerFactory.make(inMemory: isolated)
        } catch {
            fatalError("Unable to create the Use model container: \(error)")
        }
        let clock = SystemClock()
        let ruleLoader = BundledShelfLifeRuleLoader()
        let ruleset = Self.loadRuleset(loader: ruleLoader)

        let environment = AppEnvironment.make(
            container: container,
            clock: clock,
            ruleLoader: ruleLoader,
            ruleset: ruleset,
            defaults: defaults,
            recipeProvider: BundledRecipeProvider()
        )
        // A fresh fixture has no existing records to recalculate.
        if !isolated {
            environment.applyRulesetChangeIfNeeded(ruleset: ruleset)
        }
        return environment
    }

    /// Preview environment seeded with deterministic fixtures.
    static func preview() -> AppEnvironment {
        AppEnvironment.make(
            container: PreviewStore.previewContainer,
            clock: SystemClock(),
            ruleLoader: BundledShelfLifeRuleLoader(),
            ruleset: .empty
        )
    }

    /// Test environment using an empty in-memory store.
    static func test() -> AppEnvironment {
        AppEnvironment.make(
            container: try! ModelContainerFactory.make(inMemory: true),
            clock: SystemClock(),
            ruleLoader: BundledShelfLifeRuleLoader(),
            ruleset: .empty
        )
    }

    private static func make(
        container: ModelContainer,
        clock: any AppClock,
        ruleLoader: any ShelfLifeRuleLoading,
        ruleset: ShelfLifeRuleset,
        defaults: UserDefaults = .standard,
        recipeProvider: any RecipeProvider = MockRecipeProvider()
    ) -> AppEnvironment {
        let engine = ShelfLifeEngineImplementation()
        let cache = BarcodeCacheRepository(context: container.mainContext, clock: clock)
        let scanner: any BarcodeScanning = UseLaunchSettings.scanMode == .mock
            ? MockBarcodeScanner(denied: UseLaunchSettings.mockCameraDenied)
            : LiveBarcodeScanner()
        let onlineEnabled: () -> Bool = {
            UseLaunchSettings.scanMode == .mock
                || defaults.bool(forKey: UseSettingsKeys.onlineProductLookupEnabled)
        }

        let scheduler: any NotificationScheduling = UseLaunchSettings.notificationMode == .mock
            ? MockNotificationScheduler(
                authorizationStatusOverride: UseLaunchSettings.mockNotificationDenied ? .denied : .authorized,
                requestAuthorizationResult: UseLaunchSettings.mockNotificationDenied ? .denied : .authorized
            )
            : LocalNotificationScheduler()
        let coordinator = NotificationCoordinator(
            scheduler: scheduler,
            clock: clock,
            calendar: .current,
            defaults: defaults,
            itemProvider: {
                (try? container.mainContext.fetch(FetchDescriptor<FoodItemRecord>()))?.map(\.dailySummaryInput) ?? []
            }
        )
        let foodRepository = FoodRepository(
            context: container.mainContext,
            clock: clock,
            engine: engine,
            calendar: .current,
            ruleset: ruleset
        )
        foodRepository.onInventoryChange = { [weak coordinator] in
            Task { await coordinator?.refreshAfterInventoryChange() }
        }
        let responseHandler: NotificationResponseHandler?
        if UseLaunchSettings.notificationMode == .live {
            let handler = NotificationResponseHandler()
            handler.onDailySummaryTap = { [weak coordinator] in
                coordinator?.pendingRoute = .goingBad
            }
            UNUserNotificationCenter.current().delegate = handler
            responseHandler = handler
        } else {
            responseHandler = nil
        }
        if UseLaunchSettings.mockNotificationTap {
            coordinator.pendingRoute = .goingBad
        }

        return AppEnvironment(
            container: container,
            defaults: defaults,
            clock: clock,
            storageRepository: StorageRepository(context: container.mainContext, clock: clock),
            foodRepository: foodRepository,
            recentFoods: LocalRecentFoods(),
            ruleLoader: ruleLoader,
            shelfLifeEngine: engine,
            ruleset: ruleset,
            hapticFeedback: SystemHapticFeedback(),
            barcodeCache: cache,
            productLookup: ProductLookupService(
                cache: cache,
                provider: Self.lookupProvider(),
                onlineEnabled: onlineEnabled
            ),
            barcodeScanner: scanner,
            dateTextParser: DateTextParser(calendar: .current),
            notificationCoordinator: coordinator,
            notificationResponseHandler: responseHandler,
            recipeService: RecipeService(provider: recipeProvider)
        )
    }

    /// Provider selection: mock-mode UI tests inject a stub, a failing
    /// provider, or no provider (unknown barcode) via launch arguments; the
    /// app otherwise uses the optional Open Food Facts adapter, which is only
    /// reached when the online lookup toggle is enabled.
    private static func lookupProvider() -> (any ProductLookupProvider)? {
        if UseLaunchSettings.scanMode == .mock {
            if let name = UseLaunchSettings.mockLookupName {
                return StubProductLookupProvider(name: name, categoryID: UseLaunchSettings.mockLookupCategory)
            }
            if UseLaunchSettings.mockLookupUnavailable {
                return FailingProductLookupProvider()
            }
            return nil
        }
        return OpenFoodFactsProductLookupProvider()
    }

    /// PRD-SHE-006: when the bundled ruleset version changes, recalculate
    /// estimate-driven items while preserving manual overrides and printed
    /// dates. Records the version so the work runs once per update.
    private func applyRulesetChangeIfNeeded(ruleset: ShelfLifeRuleset) {
        guard defaults.string(forKey: UseSettingsKeys.shelfLifeRulesetVersion) != ruleset.rulesetVersion else {
            return
        }
        foodRepository.applyRuleset(ruleset)
        do {
            try foodRepository.recalculateEstimateDrivenItems()
            defaults.set(ruleset.rulesetVersion, forKey: UseSettingsKeys.shelfLifeRulesetVersion)
        } catch {
            defaults.removeObject(forKey: UseSettingsKeys.shelfLifeRulesetVersion)
        }
    }

    private static func loadRuleset(loader: any ShelfLifeRuleLoading) -> ShelfLifeRuleset {
        do {
            return try loader.loadRuleset()
        } catch {
            Logger.shelfLife.fault("Shelf-life ruleset could not be loaded: \(error.localizedDescription)")
            return .empty
        }
    }
}

private struct AppEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppEnvironment? = nil
}

extension EnvironmentValues {
    var appEnvironment: AppEnvironment? {
        get { self[AppEnvironmentKey.self] }
        set { self[AppEnvironmentKey.self] = newValue }
    }
}

/// Small subsystem loggers. See `docs/ARCHITECTURE.md` section 16.
enum Logger {
    static let shelfLife = Logger.subsystem("shelf-life")
    static let storage = Logger.subsystem("storage")
    static let scanning = Logger.subsystem("scanning")

    private static func subsystem(_ category: String) -> os.Logger {
        os.Logger(subsystem: "Use", category: category)
    }
}