import Foundation
import SwiftData
import Testing
@testable import Use

@MainActor
struct GroceryUndoRepositoryTests {
    private func add(_ name: String, in unit: StorageUnitRecord, harness: RepositoryHarness, sessionID: UUID? = nil) throws -> FoodItemRecord {
        try harness.food.addItem(genericName: name, categoryID: "dairy", brand: nil,
                                 storageUnit: unit, compartment: nil, quantity: nil,
                                 dateChoice: .reviewLater, addedAt: Date(), grocerySessionID: sessionID)
    }

    @Test func undoExactNewItemLeavesOtherItemsAndHistoryUntouched() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let unrelated = try add("Milk", in: unit, harness: harness)
        let historical = try add("Eggs", in: unit, harness: harness)
        _ = try harness.food.removeItem(historical, reason: .used)
        let priorHistory = harness.history.map(\.id)
        let sessionID = UUID()
        let added = try add("Milk", in: unit, harness: harness, sessionID: sessionID)
        let receipt = try #require(GroceryAddReceipt(record: added))
        var notifications = 0
        harness.food.onInventoryChange = { notifications += 1 }

        try harness.food.undoGroceryAdd(receipt, sessionID: sessionID)
        #expect(notifications == 1)
        let persisted = ModelContext(harness.container)
        let active = try persisted.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(active.map(\.id) == [unrelated.id])
        #expect(try persisted.fetch(FetchDescriptor<FoodHistoryEventRecord>()).map(\.id) == priorHistory)
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(receipt, sessionID: sessionID)
        }
        #expect(notifications == 1)
    }

    @Test func changedMetadataEvenWithoutTimestampChangeRejectsUndo() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let sessionID = UUID()
        let added = try add("Milk", in: unit, harness: harness, sessionID: sessionID)
        let receipt = try #require(GroceryAddReceipt(record: added))
        added.notes = "Keep this"
        try harness.context.save()
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(receipt, sessionID: sessionID)
        }
        #expect(harness.items.first?.notes == "Keep this")
        #expect(harness.history.isEmpty)
    }

    @Test func permitOnlyAppliesToExactLatestSessionAdd() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let sessionID = UUID()
        let unrelated = try add("Old milk", in: unit, harness: harness)
        let unrelatedReceipt = try #require(GroceryAddReceipt(record: unrelated))
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(unrelatedReceipt, sessionID: sessionID)
        }
        let first = try add("First", in: unit, harness: harness, sessionID: sessionID)
        let firstReceipt = try #require(GroceryAddReceipt(record: first))
        let second = try add("Second", in: unit, harness: harness, sessionID: sessionID)
        let secondReceipt = try #require(GroceryAddReceipt(record: second))
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(firstReceipt, sessionID: sessionID)
        }
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(secondReceipt, sessionID: UUID())
        }
        harness.food.finishGrocerySession(sessionID)
        #expect(throws: UseError.undoUnavailable) {
            try harness.food.undoGroceryAdd(secondReceipt, sessionID: sessionID)
        }
        #expect(harness.items.count == 3)
        #expect(harness.history.isEmpty)
    }

    @Test func failingUndoSaveRollsBackWithoutHistoryOrNotification() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let sessionID = UUID()
        var shouldFail = false
        let repository = FoodRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            if shouldFail { throw NSError(domain: "InjectedSaveFailure", code: 10) }
            try harness.context.save()
        })
        let added = try repository.addItem(genericName: "Milk", categoryID: "dairy", brand: nil,
                                           storageUnit: unit, compartment: nil, quantity: nil,
                                           dateChoice: .reviewLater, addedAt: Date(), grocerySessionID: sessionID)
        let receipt = try #require(GroceryAddReceipt(record: added))
        shouldFail = true
        var notified = false
        repository.onInventoryChange = { notified = true }
        #expect(throws: UseError.self) {
            try repository.undoGroceryAdd(receipt, sessionID: sessionID)
        }
        let persisted = ModelContext(harness.container)
        let active = try persisted.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(active.map(\.id) == [receipt.itemID])
        #expect(try persisted.fetch(FetchDescriptor<FoodHistoryEventRecord>()).isEmpty)
        #expect(!notified)
    }
}
