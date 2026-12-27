//
//  AppRouterTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import Testing
@testable import Use

@MainActor
struct AppRouterTests {
    @Test func defaultTabIsHome() {
        let router = AppRouter()
        #expect(router.selectedTab == .home)
        #expect(router.presentedRoute == nil)
    }

    @Test func presentAndDismissRoute() {
        let router = AppRouter()
        router.present(.settings)
        #expect(router.presentedRoute == .settings)

        router.dismiss()
        #expect(router.presentedRoute == nil)
    }

    @Test func manualInventoryRoutesCarryTypedPayloads() {
        let router = AppRouter()
        let itemID = UUID()
        router.present(.addItem)
        #expect(router.presentedRoute == .addItem)

        router.present(.removalReason(itemID))
        #expect(router.presentedRoute == .removalReason(itemID))
    }

    @Test func primaryTabsMatchDocumentedDestinations() {
        #expect(AppTab.allCases.map(\.title) == ["Home", "Storage", "Meals", "Insights"])
    }

    @Test func notificationDeepLinkPresentsGoingBad() {
        let router = AppRouter()
        router.present(.goingBad)
        #expect(router.presentedRoute == .goingBad)

        router.dismiss()
        #expect(router.presentedRoute == nil)
    }
}
