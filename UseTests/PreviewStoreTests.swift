//
//  PreviewStoreTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Fixture determinism from `docs/DATA_MODEL.md` section 13.
@MainActor
struct PreviewStoreTests {
    @Test func emptyContainerHasNoRecords() throws {
        let container = try PreviewStore.emptyContainer()
        let context = container.mainContext
        #expect(try context.fetch(FetchDescriptor<StorageUnitRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<CompartmentRecord>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<FoodItemRecord>()).isEmpty)
    }

    @Test func fixtureContainerMatchesExpectedGraph() throws {
        let container = try PreviewStore.fixtureContainer()
        let context = container.mainContext

        let units = try context.fetch(
            FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)])
        )
        #expect(units.count == 2)
        #expect(units[0].kind == .fridge)
        #expect(units[1].kind == .freezer)
        #expect(units[0].compartments.count == 2)
        #expect(units[1].compartments.count == 1)

        let items = try context.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(items.count == 1)
        #expect(items[0].genericName == "Milk")
        #expect(items[0].printedDateKind == .useBy)
        #expect(items[0].recommendationBasis == .printedUseBy)
        #expect(items[0].needsReview == false)
    }
}
