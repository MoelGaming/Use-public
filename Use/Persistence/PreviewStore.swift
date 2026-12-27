//
//  PreviewStore.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// Deterministic in-memory fixtures for previews and tests.
/// See `docs/DATA_MODEL.md` section 13 and `docs/TEST_PLAN.md` section 6.
@MainActor
enum PreviewStore {
    static func emptyContainer() throws -> ModelContainer {
        try ModelContainerFactory.make(inMemory: true)
    }

    /// One fridge and one freezer with default compartments and one sample item.
    static func fixtureContainer() throws -> ModelContainer {
        let container = try ModelContainerFactory.make(inMemory: true)
        let context = container.mainContext

        let fridge = StorageUnitRecord(name: "Fridge", kind: .fridge, sortIndex: 0)
        let fridgeShelf = CompartmentRecord(
            name: "Shelf",
            kind: .shelf,
            storageUnit: fridge,
            sortIndex: 0,
            normalizedX: 0,
            normalizedY: 0,
            normalizedWidth: 1,
            normalizedHeight: 0.5
        )
        let fridgeDrawer = CompartmentRecord(
            name: "Drawer",
            kind: .drawer,
            storageUnit: fridge,
            sortIndex: 1,
            normalizedX: 0,
            normalizedY: 0.5,
            normalizedWidth: 1,
            normalizedHeight: 0.5
        )

        let freezer = StorageUnitRecord(name: "Freezer", kind: .freezer, sortIndex: 1)
        let freezerDrawer = CompartmentRecord(
            name: "Drawer",
            kind: .freezerDrawer,
            storageUnit: freezer,
            sortIndex: 0,
            normalizedX: 0,
            normalizedY: 0,
            normalizedWidth: 1,
            normalizedHeight: 1
        )

        let addedAt = Date(timeIntervalSince1970: 1_752_681_600)
        let milk = FoodItemRecord(
            genericName: "Milk",
            normalizedCategoryID: "dairy",
            iconID: "milk",
            storageUnit: fridge,
            compartment: fridgeDrawer,
            addedAt: addedAt,
            printedDate: addedAt.addingTimeInterval(7 * 86_400),
            printedDateKind: .useBy,
            recommendationBasis: .printedUseBy,
            recommendationClassification: .safety,
            calculationVersion: 1,
            needsReview: false
        )

        context.insert(fridge)
        context.insert(freezer)
        context.insert(fridgeShelf)
        context.insert(fridgeDrawer)
        context.insert(freezerDrawer)
        context.insert(milk)
        try context.save()

        return container
    }

    static let emptyPreviewContainer: ModelContainer = {
        try! emptyContainer()
    }()

    static let previewContainer: ModelContainer = {
        try! fixtureContainer()
    }()
}
