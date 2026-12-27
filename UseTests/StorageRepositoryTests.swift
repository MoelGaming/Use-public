//
//  StorageRepositoryTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Scenarios for `docs/TEST_PLAN.md` section 3: storage unit and compartment
/// lifecycle, reordering, and safe-delete guards.
@MainActor
struct StorageRepositoryTests {
    @Test func createUnitTrimsNameAndOrdersBySortIndex() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "  Fridge  ", kind: .fridge)
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)

        #expect(fridge.name == "Fridge")
        #expect(harness.units.map(\.name) == ["Fridge", "Freezer"])
        #expect(harness.units.map(\.sortIndex) == [0, 1])
        #expect(freezer.kind == .freezer)
    }

    @Test func createUnitRejectsEmptyName() throws {
        let harness = try RepositoryHarness()
        #expect(throws: UseError.emptyName) {
            try harness.storage.createUnit(name: "   ", kind: .fridge)
        }
        #expect(harness.units.isEmpty)
    }

    @Test func renameUnitPersists() throws {
        let harness = try RepositoryHarness()
        let unit = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        try harness.storage.renameUnit(unit, name: "Counter fridge")
        let fetched = try #require(harness.units.first)
        #expect(fetched.name == "Counter fridge")
    }

    @Test func deleteEmptyUnitSucceedsAndReindexes() throws {
        let harness = try RepositoryHarness()
        let first = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let second = try harness.storage.createUnit(name: "Freezer", kind: .freezer)

        try harness.storage.deleteUnit(second)
        #expect(harness.units.map(\.name) == ["Fridge"])
        #expect(first.sortIndex == 0)
    }

    @Test func deleteNonEmptyUnitIsBlocked() throws {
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
            addedAt: Date()
        )

        #expect(throws: UseError.storageNotEmpty(name: "Fridge")) {
            try harness.storage.deleteUnit(fridge)
        }
        #expect(harness.units.count == 1)
    }

    @Test func reorderUnitsPersistsSortIndex() throws {
        let harness = try RepositoryHarness()
        let a = try harness.storage.createUnit(name: "A", kind: .fridge)
        let b = try harness.storage.createUnit(name: "B", kind: .fridge)
        let c = try harness.storage.createUnit(name: "C", kind: .fridge)

        try harness.storage.reorderUnits([c, a, b])
        #expect(harness.units.map(\.name) == ["C", "A", "B"])
        #expect(harness.units.map(\.sortIndex) == [0, 1, 2])
    }

    @Test func compartmentTemplatesTileTheCanvasDeterministically() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        #expect(shelf.normalizedY == 0)
        #expect(shelf.normalizedHeight == 0.5)
        #expect(drawer.normalizedY == 0.5)
        #expect(drawer.normalizedHeight == 0.5)
        #expect(shelf.normalizedWidth == 1)
        #expect(drawer.normalizedX + drawer.normalizedWidth == 1)
    }

    @Test func compartmentTemplatesRejectZeroSizeOrOutOfCanvasLayouts() throws {
        #expect(throws: UseError.invalidSelection) {
            try LayoutTemplates.rect(kind: .shelf, index: 0, count: 0)
        }
        #expect(throws: UseError.invalidSelection) {
            try LayoutTemplates.rect(kind: .shelf, index: 2, count: 2)
        }
        #expect(throws: UseError.invalidMove("Layout zones cannot have zero size.")) {
            try LayoutTemplates.validate(CompartmentRect(x: 0, y: 0, width: 0, height: 1))
        }
        #expect(throws: UseError.invalidMove("Layout must fit inside the storage canvas.")) {
            try LayoutTemplates.validate(CompartmentRect(x: 0, y: 0, width: 2, height: 1))
        }
    }

    @Test func deleteNonEmptyCompartmentIsBlocked() throws {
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
            addedAt: Date()
        )

        #expect(throws: UseError.compartmentNotEmpty(name: "Drawer")) {
            try harness.storage.deleteCompartment(drawer)
        }
        #expect(try harness.context.fetch(FetchDescriptor<CompartmentRecord>()).count == 1)
    }

    @Test func deleteEmptyCompartmentRemovesAndReindexes() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        _ = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        try harness.storage.deleteCompartment(drawer)
        let remaining = try harness.context.fetch(FetchDescriptor<CompartmentRecord>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.name == "Shelf")
        #expect(remaining.first?.sortIndex == 0)
    }

    @Test func reorderCompartmentsPersistsSortIndex() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)

        try harness.storage.reorderCompartments(in: fridge, ordered: [drawer, shelf])
        let ordered = fridge.compartments.sorted { $0.sortIndex < $1.sortIndex }
        #expect(ordered.map(\.name) == ["Drawer", "Shelf"])
    }
}