//
//  RecentFoodsTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Recent and frequent food types from `docs/PRD_V1.md` PRD-ADD-004.
@MainActor
struct RecentFoodsTests {
    @Test func emptyStoreReturnsNoSuggestions() throws {
        let harness = try RepositoryHarness()
        let suggestions = LocalRecentFoods().suggestions(context: harness.context, limit: 8)
        #expect(suggestions.isEmpty)
    }

    @Test func activeItemsRankByMostRecentUse() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        _ = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date(timeIntervalSince1970: 1_752_681_600)
        )
        _ = try harness.food.addItem(
            genericName: "Yogurt",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date(timeIntervalSince1970: 1_752_700_000)
        )

        let suggestions = LocalRecentFoods().suggestions(context: harness.context, limit: 8)
        #expect(suggestions.map(\.genericName) == ["Yogurt", "Milk"])
    }

    @Test func duplicateNamesAreDeduplicatedByMostRecentUse() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        _ = try harness.food.addItem(
            genericName: "milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date(timeIntervalSince1970: 1_752_681_600)
        )
        let event = FoodHistoryEventRecord(
            sourceFoodItemID: UUID(),
            genericNameSnapshot: "Milk",
            storageKind: .fridge,
            storageUnitNameSnapshot: "Fridge",
            addedAtSnapshot: Date(timeIntervalSince1970: 1_752_681_600),
            removedAt: Date(timeIntervalSince1970: 1_752_760_000),
            removalReason: .used
        )
        harness.context.insert(event)
        try harness.context.save()

        let suggestions = LocalRecentFoods().suggestions(context: harness.context, limit: 8)
        #expect(suggestions.count == 1)
        #expect(suggestions.first?.genericName == "Milk")
        #expect(suggestions.first?.useCount == 2)
    }

    @Test func historySnapshotsAreIncludedAfterItemsAreRemoved() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let item = try harness.food.addItem(
            genericName: "Cheese",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date(timeIntervalSince1970: 1_752_681_600)
        )
        _ = try harness.food.removeItem(item, reason: .used)

        let suggestions = LocalRecentFoods().suggestions(context: harness.context, limit: 8)
        #expect(suggestions.map(\.genericName) == ["Cheese"])
    }

    @Test func limitIsRespected() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        for index in 0..<5 {
            _ = try harness.food.addItem(
                genericName: "Item \(index)",
                categoryID: "unknown",
                brand: nil,
                storageUnit: fridge,
                compartment: drawer,
                quantity: nil,
                dateChoice: .reviewLater,
                addedAt: Date(timeIntervalSince1970: 1_752_681_600 + Double(index))
            )
        }
        let suggestions = LocalRecentFoods().suggestions(context: harness.context, limit: 3)
        #expect(suggestions.count == 3)
        #expect(suggestions.first?.genericName == "Item 4")
    }
}