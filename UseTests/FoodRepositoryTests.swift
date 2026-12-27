//
//  FoodRepositoryTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Add and edit behavior from `docs/TEST_PLAN.md` section 3: relationships,
/// quantity invariants, and date-choice persistence.
@MainActor
struct FoodRepositoryTests {
    private func makeUnit(with drawer: Bool = true) throws -> (RepositoryHarness, StorageUnitRecord, CompartmentRecord?) {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let drawer = try harness.storage.createCompartment(name: "Drawer", kind: .drawer, in: fridge)
        return (harness, fridge, drawer)
    }

    @Test func addItemPersistsRelationshipsAndReviewState() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )

        #expect(harness.items.count == 1)
        #expect(item.storageUnit?.id == fridge.id)
        #expect(item.compartment?.id == drawer?.id)
        #expect(item.normalizedCategoryID == "dairy")
        #expect(item.needsReview)
        #expect(item.recommendationBasis == .requiresReview)
        #expect(item.printedDate == nil)
        #expect(fridge.items.count == 1)
        #expect(drawer?.items.count == 1)
    }

    @Test func addItemPersistsBarcodeForScannedItems() throws {
        let (harness, fridge, _) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Yoghurt",
            categoryID: "dairy",
            brand: "Arla",
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            barcode: "5701234567890",
            addedAt: Date()
        )
        #expect(item.barcode == "5701234567890")

        let reloaded = try #require(harness.items.first)
        #expect(reloaded.barcode == "5701234567890")
    }

    @Test func addItemWithoutCompartmentStaysOnUnitAsUnassigned() throws {
        let (harness, fridge, _) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )
        #expect(item.compartment == nil)
        #expect(fridge.items.count == 1)
    }

    @Test func manualUseByDateMapsToSafetyBasis() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let date = Date(timeIntervalSince1970: 1_752_768_000)
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .manual(date: date, kind: .useBy),
            addedAt: Date()
        )
        #expect(item.printedDate == date)
        #expect(item.printedDateKind == .useBy)
        #expect(item.recommendationBasis == .printedUseBy)
        #expect(item.recommendationClassification == .safety)
        #expect(!item.needsReview)
    }

    @Test func manualBestBeforeMapsToQualityBasis() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Yogurt",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .manual(date: Date(), kind: .bestBefore),
            addedAt: Date()
        )
        #expect(item.recommendationBasis == .printedBestBefore)
        #expect(item.recommendationClassification == .quality)
        #expect(!item.needsReview)
    }

    @Test func unknownPrintedDateKeepsReviewState() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let date = Date(timeIntervalSince1970: 1_752_768_000)
        let item = try harness.food.addItem(
            genericName: "Mystery",
            categoryID: "unknown",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .manual(date: date, kind: .unknown),
            addedAt: Date()
        )
        #expect(item.printedDate == date)
        #expect(item.printedDateKind == .unknown)
        #expect(item.needsReview)
        #expect(item.recommendationBasis == .requiresReview)
    }

    @Test func addItemRejectsEmptyName() throws {
        let (harness, fridge, drawer) = try makeUnit()
        #expect(throws: UseError.emptyName) {
            try harness.food.addItem(
                genericName: "  ",
                categoryID: "dairy",
                brand: nil,
                storageUnit: fridge,
                compartment: drawer,
                quantity: nil,
                dateChoice: .reviewLater,
                addedAt: Date()
            )
        }
        #expect(harness.items.isEmpty)
    }

    @Test func unknownQuantityRemainsNilAndIsDistinctFromZero() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Cheese",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )
        #expect(item.quantityKind == nil)
        #expect(item.quantityValue == nil)
        #expect(item.quantityUnitRaw == nil)
    }

    @Test func quantityZeroOrNegativeIsRejected() throws {
        #expect(throws: UseError.invalidQuantity) {
            try ItemQuantity.make(kind: .count, valueText: "0", unit: nil, locale: Locale(identifier: "en_US"))
        }
        #expect(throws: UseError.invalidQuantity) {
            try ItemQuantity.make(kind: .mass, valueText: "-3", unit: "g", locale: Locale(identifier: "en_US"))
        }
        #expect(throws: UseError.invalidQuantity) {
            try ItemQuantity.make(kind: .volume, valueText: "", unit: "ml", locale: Locale(identifier: "en_US"))
        }
    }

    @Test func validQuantityParsesAndTrimsUnit() throws {
        let quantity = try ItemQuantity.make(
            kind: .mass,
            valueText: " 2.5 ",
            unit: "  g  ",
            locale: Locale(identifier: "en_US")
        )
        #expect(quantity.kind == .mass)
        #expect(quantity.value == 2.5)
        #expect(quantity.unit == "g")
        #expect(quantity.displayText == "2.5 g")
    }

    @Test func updateItemChangesValuesAndKeepsIdentity() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: "Arla",
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )
        let originalID = item.id

        let shelf = try harness.storage.createCompartment(name: "Shelf", kind: .shelf, in: fridge)
        try harness.food.updateItem(
            item,
            genericName: "Skim milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: shelf,
            quantity: try ItemQuantity.make(kind: .volume, valueText: "1", unit: "L", locale: Locale(identifier: "en_US")),
            dateChoice: .manual(date: Date(), kind: .useBy)
        )

        #expect(item.id == originalID)
        #expect(item.genericName == "Skim milk")
        #expect(item.brand == nil)
        #expect(item.compartment?.id == shelf.id)
        #expect(item.quantityKind == .volume)
        #expect(item.quantityValue == 1)
        #expect(item.quantityUnitRaw == "L")
        #expect(item.printedDateKind == .useBy)
    }

    @Test func updateItemRejectsCompartmentFromAnotherUnit() throws {
        let (harness, fridge, drawer) = try makeUnit()
        let freezer = try harness.storage.createUnit(name: "Freezer", kind: .freezer)
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: drawer,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: Date()
        )

        #expect(throws: UseError.invalidMove("The selected compartment does not belong to the selected storage unit.")) {
            try harness.food.updateItem(
                item,
                genericName: "Milk",
                categoryID: "dairy",
                brand: nil,
                storageUnit: freezer,
                compartment: drawer,
                quantity: nil,
                dateChoice: .reviewLater
            )
        }
    }
}