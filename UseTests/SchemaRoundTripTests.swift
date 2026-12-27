//
//  SchemaRoundTripTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Persistence scenarios from `docs/TEST_PLAN.md` section 3 that belong to
/// the foundation milestone: CRUD, relationships, and record invariants.
@MainActor
struct SchemaRoundTripTests {
    @Test func storageUnitRoundTrip() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let unit = StorageUnitRecord(name: "Freezer", kind: .freezer, sortIndex: 1)
        context.insert(unit)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<StorageUnitRecord>())
        #expect(fetched.count == 1)
        #expect(fetched[0].name == "Freezer")
        #expect(fetched[0].kind == .freezer)
        #expect(fetched[0].compartments.isEmpty)
        #expect(fetched[0].items.isEmpty)
    }

    @Test func itemRelationshipRoundTrip() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let fridge = StorageUnitRecord(name: "Fridge", kind: .fridge)
        let drawer = CompartmentRecord(name: "Drawer", kind: .drawer, storageUnit: fridge)
        let milk = FoodItemRecord(
            genericName: "Milk",
            normalizedCategoryID: "dairy",
            storageUnit: fridge,
            compartment: drawer,
            printedDateKind: .useBy
        )
        context.insert(fridge)
        context.insert(drawer)
        context.insert(milk)
        try context.save()

        let items = try context.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(items.count == 1)
        #expect(items[0].storageUnit?.name == "Fridge")
        #expect(items[0].compartment?.name == "Drawer")
        #expect(items[0].printedDateKind == .useBy)
        #expect(fridge.items.count == 1)
        #expect(drawer.items.count == 1)
    }

    @Test func openingPreservesOriginalPrintedDate() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let fridge = StorageUnitRecord(name: "Fridge", kind: .fridge)
        let printed = Date(timeIntervalSince1970: 1_752_768_000)
        let milk = FoodItemRecord(
            genericName: "Milk",
            storageUnit: fridge,
            printedDate: printed,
            printedDateKind: .useBy
        )
        context.insert(fridge)
        context.insert(milk)
        try context.save()

        milk.openedAt = Date(timeIntervalSince1970: 1_752_768_000 + 86_400)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<FoodItemRecord>()).first
        #expect(fetched?.printedDate == printed)
        #expect(fetched?.printedDateKind == .useBy)
        #expect(fetched?.openedAt != nil)
    }

    @Test func historyEventStoresDurableSnapshot() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let sourceID = UUID()
        let event = FoodHistoryEventRecord(
            sourceFoodItemID: sourceID,
            genericNameSnapshot: "Milk",
            storageKind: .fridge,
            storageUnitNameSnapshot: "Fridge",
            compartmentNameSnapshot: "Drawer",
            addedAtSnapshot: Date(timeIntervalSince1970: 1_752_681_600),
            printedDateKind: .bestBefore,
            removalReason: .used
        )
        context.insert(event)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<FoodHistoryEventRecord>())
        #expect(fetched.count == 1)
        #expect(fetched[0].sourceFoodItemID == sourceID)
        #expect(fetched[0].removalReason == .used)
        #expect(fetched[0].storageKind == .fridge)
    }

    @Test func barcodeCacheUpsertDoesNotDuplicateRecords() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext
        let repo = BarcodeCacheRepository(context: context, clock: FixedClock())

        repo.upsert(
            lookup: ProductLookupResult(
                genericName: "Milk",
                normalizedCategoryID: "dairy",
                brand: nil,
                packageAmountText: nil,
                thumbnailURLString: nil,
                source: .provider
            ),
            barcode: "5701234567890",
            lastFetchedAt: nil
        )
        repo.upsert(
            lookup: ProductLookupResult(
                genericName: "Milk again",
                normalizedCategoryID: "dairy",
                brand: nil,
                packageAmountText: nil,
                thumbnailURLString: nil,
                source: .provider
            ),
            barcode: "5701234567890",
            lastFetchedAt: nil
        )

        let all = try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())
        #expect(all.count == 1)
        #expect(all[0].genericName == "Milk again")
        #expect(repo.lookup(barcode: "5701234567890")?.genericName == "Milk again")
    }

    @Test func unknownQuantityRemainsNil() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let item = FoodItemRecord(genericName: "Cheese")
        context.insert(item)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<FoodItemRecord>()).first
        #expect(fetched?.quantityKind == nil)
        #expect(fetched?.quantityValue == nil)
        #expect(fetched?.remainingFraction == nil)
    }
}
