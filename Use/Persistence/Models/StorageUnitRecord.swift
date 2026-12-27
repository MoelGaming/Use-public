//
//  StorageUnitRecord.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// A named fridge or freezer. See `docs/DATA_MODEL.md` section 4.
@Model
final class StorageUnitRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindRaw: String
    var createdAt: Date
    var modifiedAt: Date
    var sortIndex: Int
    var layoutVersion: Int

    @Relationship(deleteRule: .cascade, inverse: \CompartmentRecord.storageUnit)
    var compartments: [CompartmentRecord]

    @Relationship(deleteRule: .nullify, inverse: \FoodItemRecord.storageUnit)
    var items: [FoodItemRecord]

    init(
        id: UUID = UUID(),
        name: String,
        kind: StorageKind,
        createdAt: Date = Date(),
        sortIndex: Int = 0,
        layoutVersion: Int = 1
    ) {
        self.id = id
        self.name = name
        self.kindRaw = kind.rawValue
        self.createdAt = createdAt
        self.modifiedAt = createdAt
        self.sortIndex = sortIndex
        self.layoutVersion = layoutVersion
        self.compartments = []
        self.items = []
    }

    var kind: StorageKind {
        get { StorageKind(rawValue: kindRaw) ?? .fridge }
        set {
            kindRaw = newValue.rawValue
            modifiedAt = Date()
        }
    }
}
