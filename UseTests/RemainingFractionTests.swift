import Foundation
import SwiftData
import Testing
@testable import Use

@MainActor
struct RemainingFractionTests {
    @Test func validatesAndPersistsOptionalFractionWithoutRemovingItem() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let item = try harness.food.addItem(genericName: "Milk", categoryID: "dairy", brand: nil,
                                            storageUnit: unit, compartment: nil, quantity: nil,
                                            dateChoice: .reviewLater, addedAt: Date())
        var notifications = 0
        harness.food.onInventoryChange = { notifications += 1 }
        for invalid in [Decimal(-1), Decimal(2), Decimal.nan] {
            #expect(throws: UseError.invalidRemainingFraction) {
                try harness.food.setRemainingFraction(item, fraction: invalid)
            }
        }
        #expect(item.remainingFraction == nil)
        #expect(notifications == 0)
        let values: [Decimal?] = [1, Decimal(string: "0.375")!, 0, nil]
        for (index, fraction) in values.enumerated() {
            try harness.food.setRemainingFraction(item, fraction: fraction)
            let persisted = ModelContext(harness.container)
            let records = try persisted.fetch(FetchDescriptor<FoodItemRecord>())
            #expect(records.count == 1)
            #expect(records.first?.remainingFraction == fraction)
            #expect(notifications == index + 1)
        }
        try harness.food.setRemainingFraction(item, fraction: nil)
        #expect(notifications == values.count)
        #expect(item.quantityValue == nil)
        #expect(harness.history.isEmpty)
    }

    @Test func failedFractionSaveRollsBackAndDoesNotNotify() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let item = try harness.food.addItem(genericName: "Milk", categoryID: "dairy", brand: nil,
                                            storageUnit: unit, compartment: nil, quantity: nil,
                                            dateChoice: .reviewLater, addedAt: Date())
        try harness.food.setRemainingFraction(item, fraction: Decimal(string: "0.5")!)
        let priorModified = item.modifiedAt
        let failing = FoodRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            throw NSError(domain: "InjectedSaveFailure", code: 9)
        })
        var notified = false
        failing.onInventoryChange = { notified = true }
        #expect(throws: UseError.self) {
            try failing.setRemainingFraction(item, fraction: 0)
        }
        let persisted = ModelContext(harness.container)
        let records = try persisted.fetch(FetchDescriptor<FoodItemRecord>())
        #expect(records.first?.remainingFraction == Decimal(string: "0.5"))
        #expect(records.first?.modifiedAt == priorModified)
        #expect(!notified)
    }
}
