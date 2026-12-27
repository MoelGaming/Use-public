//
//  StorageMovementTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// PRD-MAP movement, layout editing (PRD-STO-003/004), and starting layout
/// templates (PRD-ONB-002) from `docs/TEST_PLAN.md` section 3.
@MainActor
struct StorageMovementTests {
    @Test func moveItemToCompartmentAppendsPlacementOrder() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        let one = try addItem(harness: harness, to: fridge, name: "Milk", compartment: shelf)
        let two = try addItem(harness: harness, to: fridge, name: "Eggs", compartment: shelf)

        #expect(one.placementOrder == 0)
        try harness.storage.moveItem(one, to: drawer)
        try harness.storage.moveItem(two, to: drawer)

        let persisted = try #require(harness.items.first { $0.id == one.id })
        #expect(persisted.compartment?.id == drawer.id)
        #expect(persisted.placementOrder == 0)
        #expect(harness.items.first { $0.id == two.id }?.placementOrder == 1)

        let ordered = drawer.items.sorted { $0.placementOrder < $1.placementOrder }
        #expect(ordered.map(\.id) == [one.id, two.id])
    }

    @Test func moveItemToUnassignedClearsCompartment() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let item = try addItem(harness: harness, to: fridge, name: "Milk")
        try harness.storage.moveItem(item, to: shelf)

        try harness.storage.moveItem(item, to: nil)

        let fetched = try #require(harness.items.first { $0.id == item.id })
        #expect(fetched.compartment == nil)
        #expect(fetched.placementOrder == 0)
    }

    @Test func moveItemRejectsCompartmentFromAnotherUnit() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)
        let freezerDrawer = try harness.storage.createCompartment(name: "Drawer", kind: .freezerDrawer, in: freezer)

        let item = try addItem(harness: harness, to: fridge, name: "Milk")
        let originalOrder = item.placementOrder

        #expect(throws: UseError.invalidMove("Items can only be moved within the same storage unit.")) {
            try harness.storage.moveItem(item, to: freezerDrawer)
        }
        let fetched = try #require(harness.items.first { $0.id == item.id })
        #expect(fetched.compartment == nil)
        #expect(fetched.placementOrder == originalOrder)
        #expect(fetched.storageUnit?.id == fridge.id)
    }

    @Test func moveItemIntoCurrentZoneIsANoOp() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let item = try addItem(harness: harness, to: fridge, name: "Milk")
        try harness.storage.moveItem(item, to: shelf)

        let order = item.placementOrder
        try harness.storage.moveItem(item, to: shelf)
        #expect(item.placementOrder == order)
        #expect(item.compartment?.id == shelf.id)
    }

    @Test func moveItemWithoutUnitIsRejected() throws {
        let harness = try RepositoryHarness()
        let orphan = FoodItemRecord(genericName: "Lost", storageUnit: nil)
        harness.context.insert(orphan)

        #expect(throws: UseError.invalidMove("This item is not attached to a storage unit.")) {
            try harness.storage.moveItem(orphan, to: nil)
        }
    }

    @Test func updateLayoutPersistsRectsAndBumpsVersion() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let version = fridge.layoutVersion

        try harness.storage.updateLayout(for: fridge, rects: [
            shelf.id: CompartmentRect(x: 0, y: 0, width: 0.5, height: 0.5),
            drawer.id: CompartmentRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
        ])

        #expect(shelf.normalizedWidth == 0.5)
        #expect(shelf.normalizedHeight == 0.5)
        #expect(drawer.normalizedX == 0.5)
        #expect(drawer.normalizedY == 0.5)
        #expect(fridge.layoutVersion == version + 1)
    }

    @Test func updateLayoutRejectsZeroSizedZoneAndKeepsState() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let version = fridge.layoutVersion

        #expect(throws: UseError.invalidMove("Layout zones cannot have zero size.")) {
            try harness.storage.updateLayout(for: fridge, rects: [
                shelf.id: CompartmentRect(x: 0, y: 0, width: 0, height: 1),
                drawer.id: CompartmentRect(x: 0, y: 0, width: 1, height: 1),
            ])
        }
        #expect(fridge.layoutVersion == version)
    }

    @Test func updateLayoutRejectsOutOfCanvasZone() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)

        #expect(throws: UseError.invalidMove("Layout must fit inside the storage canvas.")) {
            try harness.storage.updateLayout(for: fridge, rects: [
                shelf.id: CompartmentRect(x: 0.8, y: 0, width: 0.5, height: 0.5),
            ])
        }
    }

    @Test func updateLayoutRejectsMissingZone() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        _ = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        #expect(throws: UseError.invalidMove("Every zone must be placed in the layout.")) {
            try harness.storage.updateLayout(for: fridge, rects: [
                shelf.id: CompartmentRect(x: 0, y: 0, width: 1, height: 0.5),
            ])
        }
    }

    @Test func updateLayoutRejectsForeignZone() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let other = try harness.storage.createUnit(name: "Freezer", kind: .freezer)
        let foreignDrawer = try harness.storage.createCompartment(name: "Drawer", kind: .freezerDrawer, in: other)

        #expect(throws: UseError.invalidMove("The layout contains a zone that does not belong to this storage unit.")) {
            try harness.storage.updateLayout(for: fridge, rects: [
                shelf.id: CompartmentRect(x: 0, y: 0, width: 1, height: 1),
                foreignDrawer.id: CompartmentRect(x: 0, y: 0, width: 1, height: 1),
            ])
        }
    }

    @Test func applyStandardFridgeTemplateCreatesDeterministicZones() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let version = fridge.layoutVersion

        let applied = try harness.storage.applyStartingLayout(.standardFridge, to: fridge)
        #expect(applied)

        let compartments = fridge.compartments.sorted { $0.sortIndex < $1.sortIndex }
        #expect(compartments.map(\.name) == [
            "Top shelf", "Middle shelf", "Crisper drawer", "Door shelf", "Door shelf 2",
        ])
        #expect(compartments.map(\.sortIndex) == [0, 1, 2, 3, 4])
        #expect(compartments[0].normalizedWidth == 0.7)
        #expect(compartments[3].normalizedX == 0.7)
        #expect(compartments[3].kind == .doorShelf)
        #expect(fridge.layoutVersion == version + 1)
    }

    @Test func applyStartingFreezerTemplateCreatesThreeDrawers() throws {
        let harness = try RepositoryHarness()
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)

        try harness.storage.applyStartingLayout(.standardFreezer, to: freezer)

        #expect(freezer.compartments.count == 3)
        #expect(freezer.compartments.allSatisfy { $0.kind == .freezerDrawer })
    }

    @Test func applyStartingLayoutIsIdempotent() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        try harness.storage.applyStartingLayout(.standardFridge, to: fridge)

        let appliedAgain = try harness.storage.applyStartingLayout(.standardFridge, to: fridge)
        #expect(!appliedAgain)
        #expect(fridge.compartments.count == 5)
    }

    @Test func createUnitAppliesStartingLayoutInOneCall() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(
            name: "Fridge",
            kind: .fridge,
            startingLayout: .standardFridge
        )
        #expect(fridge.compartments.count == 5)
        #expect(fridge.compartments.allSatisfy { $0.storageUnit?.id == fridge.id })
    }

    @Test func deleteOccupiedZoneStaysBlockedAfterLayoutEditing() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        let item = try addItem(harness: harness, to: fridge, name: "Milk")
        try harness.storage.moveItem(item, to: drawer)
        try harness.storage.updateLayout(for: fridge, rects: [
            drawer.id: CompartmentRect(x: 0, y: 0.5, width: 1, height: 0.4),
        ])

        #expect(throws: UseError.compartmentNotEmpty(name: "Drawer")) {
            try harness.storage.deleteCompartment(drawer)
        }
        #expect(item.compartment?.id == drawer.id)
    }

    @Test func createStartingLayoutCommitsExactlyOnce() throws {
        let harness = try RepositoryHarness()
        var saves = 0
        let repository = StorageRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            saves += 1
            try harness.context.save()
        })

        let unit = try repository.createUnit(name: "Fridge", kind: .fridge, startingLayout: .standardFridge)
        let unitID = unit.id
        #expect(saves == 1)
        let persisted = ModelContext(harness.container)
        let units = try persisted.fetch(FetchDescriptor<StorageUnitRecord>())
        #expect(units.map(\.id) == [unitID])
        #expect(units.first?.compartments.count == 5)
    }

    @Test func failedStartingLayoutCreationLeavesNoPartialUnit() throws {
        let harness = try RepositoryHarness()
        let existing = try harness.storage.createUnit(name: "Existing", kind: .freezer)
        let existingID = existing.id
        let existingZone = try harness.storage.createCompartment(name: "Drawer", kind: .freezerDrawer, in: existing)
        let existingZoneID = existingZone.id
        var saves = 0
        let repository = StorageRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            saves += 1
            throw NSError(domain: "InjectedSaveFailure", code: 1)
        })

        #expect(throws: UseError.self) {
            try repository.createUnit(name: "Fridge", kind: .fridge, startingLayout: .standardFridge)
        }
        let persisted = ModelContext(harness.container)
        #expect(saves == 1)
        #expect(try persisted.fetch(FetchDescriptor<StorageUnitRecord>()).map(\.id) == [existingID])
        #expect(try persisted.fetch(FetchDescriptor<CompartmentRecord>()).map(\.id) == [existingZoneID])
        #expect(harness.units.map(\.id) == [existingID])
    }

    @Test func rejectedLayoutNeverChangesAnyZoneOrVersion() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        _ = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: unit)
        _ = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: unit)
        let first = try #require(unit.compartments.first)
        let last = try #require(unit.compartments.last)
        let valid = CompartmentRect(x: 0.1, y: 0, width: 0.8, height: 0.25)
        let invalid = CompartmentRect(x: 0, y: 0, width: 0, height: 1)
        let before = zoneSnapshots(unit)
        let modified = unit.modifiedAt
        let version = unit.layoutVersion

        let invalidInputs: [[UUID: CompartmentRect]] = [
            [first.id: valid, last.id: invalid],
            [first.id: valid],
            [first.id: valid, last.id: valid, UUID(): valid],
        ]
        for input in invalidInputs {
            #expect(throws: UseError.self) {
                try harness.storage.updateLayout(for: unit, rects: input)
            }
            #expect(zoneSnapshots(unit) == before)
            #expect(unit.layoutVersion == version)
            #expect(unit.modifiedAt == modified)
        }
        // A later unrelated save must not persist a rejected edit.
        try harness.context.save()
        let persisted = ModelContext(harness.container)
        let units = try persisted.fetch(FetchDescriptor<StorageUnitRecord>())
        let reloaded = try #require(units.first)
        #expect(zoneSnapshots(reloaded) == before)
        #expect(reloaded.layoutVersion == version)
        #expect(reloaded.modifiedAt == modified)
    }

    @Test func failedValidLayoutSaveRollsBackAllFields() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let zone = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: unit)
        let before = zoneSnapshots(unit)
        let modified = unit.modifiedAt
        let version = unit.layoutVersion
        let repository = StorageRepository(context: harness.context, clock: FixedClock(), saveChanges: {
            throw NSError(domain: "InjectedSaveFailure", code: 2)
        })

        #expect(throws: UseError.self) {
            try repository.updateLayout(for: unit, rects: [
                zone.id: CompartmentRect(x: 0, y: 0, width: 0.5, height: 0.5),
            ])
        }
        let persisted = ModelContext(harness.container)
        let units = try persisted.fetch(FetchDescriptor<StorageUnitRecord>())
        let reloaded = try #require(units.first)
        #expect(zoneSnapshots(reloaded) == before)
        #expect(reloaded.layoutVersion == version)
        #expect(reloaded.modifiedAt == modified)
        #expect(zoneSnapshots(unit) == before)
        #expect(unit.layoutVersion == version)
    }

    private struct ZoneSnapshot: Equatable {
        let id: UUID
        let rect: CompartmentRect
        let modifiedAt: Date
    }

    private func zoneSnapshots(_ unit: StorageUnitRecord) -> [ZoneSnapshot] {
        unit.compartments.sorted { $0.sortIndex < $1.sortIndex }.map {
            ZoneSnapshot(id: $0.id,
                         rect: CompartmentRect(x: $0.normalizedX, y: $0.normalizedY,
                                               width: $0.normalizedWidth, height: $0.normalizedHeight),
                         modifiedAt: $0.modifiedAt)
        }
    }

    @Test func addEditMoveRemoveUndoUseSameZoneArrivalOrder() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .freezerDrawer, in: freezer)
        let first = try addItem(harness: harness, to: fridge, name: "One", compartment: shelf)
        let second = try addItem(harness: harness, to: fridge, name: "Two", compartment: shelf)
        let third = try addItem(harness: harness, to: fridge, name: "Three", compartment: shelf)
        let unassigned = try addItem(harness: harness, to: fridge, name: "Unassigned")
        let frozen = try addItem(harness: harness, to: freezer, name: "Frozen", compartment: drawer)
        #expect([first.placementOrder, second.placementOrder, third.placementOrder] == [0, 1, 2])
        #expect(unassigned.placementOrder == 0)
        #expect(frozen.placementOrder == 0)

        let removedID = second.id
        let token = try harness.food.removeItem(second, reason: .used)
        let fourth = try addItem(harness: harness, to: fridge, name: "Four", compartment: shelf)
        #expect(fourth.placementOrder == 3)
        #expect(try harness.food.undoRemoval(undoToken: token))
        let restored = try #require(harness.items.first { $0.id == removedID })
        #expect(restored.placementOrder == 4)

        try harness.food.updateItem(third, genericName: "Three edited", categoryID: "dairy",
                                    brand: nil, storageUnit: fridge, compartment: shelf,
                                    quantity: nil, dateChoice: .reviewLater)
        #expect(third.placementOrder == 2)
        try harness.storage.moveItem(first, to: nil)
        #expect(first.placementOrder == 1)
        try harness.food.updateItem(first, genericName: "One moved", categoryID: "dairy",
                                    brand: nil, storageUnit: freezer, compartment: drawer,
                                    quantity: nil, dateChoice: .reviewLater)
        #expect(first.placementOrder == 1)
        #expect(first.storageUnit?.id == freezer.id)

        let persisted = ModelContext(harness.container)
        let all = try persisted.fetch(FetchDescriptor<FoodItemRecord>())
        let shelfIDs = all.filter { $0.compartment?.id == shelf.id }
            .sorted(by: FoodItemRecord.placementPrecedes).map(\.id)
        #expect(shelfIDs == [third.id, fourth.id, restored.id])
        let drawerIDs = all.filter { $0.compartment?.id == drawer.id }
            .sorted(by: FoodItemRecord.placementPrecedes).map(\.id)
        #expect(drawerIDs == [frozen.id, first.id])
    }

    @Test func legacyTiesStayStableAndNewArrivalDoesNotCollide() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let date = Date(timeIntervalSince1970: 100)
        let lowID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let highID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let first = FoodItemRecord(id: lowID, genericName: "First", storageUnit: unit,
                                   placementOrder: 5, addedAt: date)
        let second = FoodItemRecord(id: highID, genericName: "Second", storageUnit: unit,
                                    placementOrder: 5, addedAt: date)
        harness.context.insert(second)
        harness.context.insert(first)
        try harness.context.save()

        let arrival = try addItem(harness: harness, to: unit, name: "New")
        #expect(arrival.placementOrder == 6)
        #expect(first.placementOrder == 5)
        #expect(second.placementOrder == 5)
        #expect(unit.items.sorted(by: FoodItemRecord.placementPrecedes).map(\.id) == [lowID, highID, arrival.id])
    }

    // MARK: Helpers

    private func addItem(
        harness: RepositoryHarness,
        to unit: StorageUnitRecord,
        name: String,
        compartment: CompartmentRecord? = nil
    ) throws -> FoodItemRecord {
        try harness.food.addItem(
            genericName: name,
            categoryID: "dairy",
            brand: nil,
            storageUnit: unit,
            compartment: compartment,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )
    }
}