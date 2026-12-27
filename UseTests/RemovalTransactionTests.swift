//
//  RemovalTransactionTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Removal, history, and undo scenarios from `docs/TEST_PLAN.md` section 3
/// and `docs/DATA_MODEL.md` section 7.
@MainActor
struct RemovalTransactionTests {
    private func makeRemovableItem() throws -> (RepositoryHarness, StorageUnitRecord, CompartmentRecord, FoodItemRecord) {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: "Arla",
            storageUnit: fridge,
            compartment: drawer,
            quantity: try ItemQuantity.make(kind: .volume, valueText: "1", unit: "L", locale: Locale(identifier: "en_US")),
            dateChoice: .manual(date: Date(timeIntervalSince1970: 1_752_768_000), kind: .useBy),
            addedAt: Date(timeIntervalSince1970: 1_752_681_600)
        )
        return (harness, fridge, drawer, item)
    }

    @Test func removalPersistsHistoryBeforeActiveRecordDisappears() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)

        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
        #expect(harness.history.first?.undoToken == token)
    }

    @Test func removalRecordsAllFourReasons() throws {
        for reason in RemovalReason.allCases {
            let (harness, _, _, item) = try makeRemovableItem()
            try harness.food.removeItem(item, reason: reason)
            #expect(harness.history.first?.removalReason == reason)
            #expect(harness.items.isEmpty)
        }
    }

    @Test func historySnapshotIsDurableAndComplete() throws {
        let (harness, fridge, drawer, item) = try makeRemovableItem()
        let itemID = item.id
        _ = try harness.food.removeItem(item, reason: .thrownAway)

        let event = try #require(harness.history.first)
        #expect(event.sourceFoodItemID == itemID)
        #expect(event.genericNameSnapshot == "Milk")
        #expect(event.normalizedCategoryIDSnapshot == "dairy")
        #expect(event.brandSnapshot == "Arla")
        #expect(event.storageKind == .fridge)
        #expect(event.storageUnitNameSnapshot == "Fridge")
        #expect(event.compartmentNameSnapshot == "Drawer")
        #expect(event.printedDateKind == .useBy)
        #expect(event.removalReason == .thrownAway)
        #expect(event.quantityKind == .volume)
        #expect(event.quantityValueSnapshot == 1)
        #expect(event.wasPastRecommendation == false)
        #expect(fridge.items.isEmpty)
        #expect(drawer.items.isEmpty)
    }

    @Test func undoRestoresItemLocationAndMetadata() throws {
        let (harness, fridge, drawer, item) = try makeRemovableItem()
        let itemID = item.id
        let token = try harness.food.removeItem(item, reason: .used)

        let undid = try harness.food.undoRemoval(undoToken: token)
        #expect(undid)

        #expect(harness.items.count == 1)
        let restored = try #require(harness.items.first)
        #expect(restored.id == itemID)
        #expect(restored.genericName == "Milk")
        #expect(restored.brand == "Arla")
        #expect(restored.storageUnit?.id == fridge.id)
        #expect(restored.compartment?.id == drawer.id)
        #expect(restored.printedDateKind == .useBy)
        #expect(restored.quantityKind == .volume)
        #expect(fridge.items.count == 1)
        #expect(harness.history.isEmpty)
    }

    @Test func undoAfterCompartmentDeletedRestoresAsUnassignedOnUnit() throws {
        let (harness, fridge, drawer, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)
        try harness.storage.deleteCompartment(drawer)

        let undid = try harness.food.undoRemoval(undoToken: token)
        #expect(undid)
        let restored = try #require(harness.items.first)
        #expect(restored.storageUnit?.id == fridge.id)
        #expect(restored.compartment == nil)
    }

    @Test func undoWhenStorageUnitMissingKeepsItemAttachedToRecoveredUnit() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)

        for unit in harness.units {
            harness.context.delete(unit)
        }
        try harness.context.save()

        let undid = try harness.food.undoRemoval(undoToken: token)
        #expect(undid)
        let restored = try #require(harness.items.first)
        #expect(restored.storageUnit?.kind == .fridge)
        #expect(restored.storageUnit?.name == "Fridge")
        #expect(restored.compartment == nil)
    }

    @Test func secondUndoIsANoOpWithoutDuplicateHistory() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)

        _ = try harness.food.undoRemoval(undoToken: token)
        let second = try harness.food.undoRemoval(undoToken: token)

        #expect(second == false)
        #expect(harness.items.count == 1)
        #expect(harness.history.isEmpty)
    }

    @Test func undoOfUnknownTokenReturnsFalse() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        _ = try harness.food.removeItem(item, reason: .used)
        let result = try harness.food.undoRemoval(undoToken: UUID())
        #expect(result == false)
        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
    }

    @Test func removalAndUndoEachCommitExactlyOnce() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let itemID = item.id
        var saves = 0
        let repository = FoodRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            saves += 1
            try harness.context.save()
        })
        let token = try repository.removeItem(item, reason: .used)
        #expect(saves == 1)
        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
        #expect(try repository.undoRemoval(undoToken: token))
        #expect(saves == 2)
        #expect(harness.items.map(\.id) == [itemID])
        #expect(harness.history.isEmpty)
    }

    @Test func failedRemovalLeavesInventoryAndHistoryUnchanged() throws {
        let (harness, fridge, drawer, item) = try makeRemovableItem()
        let itemID = item.id
        var saves = 0
        var notifications = 0
        let repository = FoodRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            saves += 1
            throw NSError(domain: "InjectedSaveFailure", code: 1)
        })
        repository.onInventoryChange = { notifications += 1 }

        #expect(throws: UseError.self) {
            try repository.removeItem(item, reason: .used)
        }
        let reloaded = ModelContext(harness.container)
        let active = try reloaded.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(saves == 1)
        #expect(notifications == 0)
        #expect(active.map(\.id) == [itemID])
        #expect(active.first?.storageUnit?.id == fridge.id)
        #expect(active.first?.compartment?.id == drawer.id)
        #expect(try reloaded.fetch(FetchDescriptor<FoodHistoryEventRecord>()).isEmpty)
        #expect(harness.items.map(\.id) == [itemID])
        #expect(harness.history.isEmpty)
    }

    @Test func failedUndoLeavesHistoryAndInventoryUnchanged() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)
        let eventID = try #require(harness.history.first?.id)
        var notifications = 0
        let repository = FoodRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            throw NSError(domain: "InjectedSaveFailure", code: 2)
        })
        repository.onInventoryChange = { notifications += 1 }

        #expect(throws: UseError.self) {
            try repository.undoRemoval(undoToken: token)
        }
        let reloaded = ModelContext(harness.container)
        let events = try reloaded.fetch(FetchDescriptor<FoodHistoryEventRecord>())
        #expect(notifications == 0)
        #expect(try reloaded.fetch(FetchDescriptor<FoodItemRecord>()).isEmpty)
        #expect(events.map(\.id) == [eventID])
        #expect(events.first?.undoToken == token)
        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
    }

    @Test func duplicateRemovalOfStaleItemCannotAddHistory() throws {
        let (harness, _, _, item) = try makeRemovableItem()
        let token = try harness.food.removeItem(item, reason: .used)
        #expect(throws: UseError.notFound) {
            try harness.food.removeItem(item, reason: .used)
        }
        #expect(harness.items.isEmpty)
        #expect(harness.history.count == 1)
        #expect(harness.history.first?.undoToken == token)
    }

    @Test func legacyPartialTransactionCannotOverwriteEitherRecord() throws {
        let (harness, fridge, _, item) = try makeRemovableItem()
        let token = UUID()
        let itemID = item.id
        let event = FoodHistoryEventRecord(
            sourceFoodItemID: itemID,
            genericNameSnapshot: item.genericName,
            storageKind: fridge.kind,
            storageUnitNameSnapshot: fridge.name,
            addedAtSnapshot: item.addedAt,
            removalReason: .used,
            undoToken: token
        )
        harness.context.insert(event)
        try harness.context.save()
        let eventID = event.id

        #expect(throws: UseError.self) {
            try harness.food.removeItem(item, reason: .used)
        }
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoRemoval(undoToken: token)
        }
        #expect(harness.items.map(\.id) == [itemID])
        #expect(harness.history.map(\.id) == [eventID])
    }

}