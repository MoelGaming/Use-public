//
//  CompartmentRecord.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// A named area inside a storage unit. Coordinates are normalized to the
/// layout canvas, not screen points. See `docs/DATA_MODEL.md` section 5.
@Model
final class CompartmentRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var kindRaw: String
    var createdAt: Date
    var modifiedAt: Date
    var sortIndex: Int
    var normalizedX: Double
    var normalizedY: Double
    var normalizedWidth: Double
    var normalizedHeight: Double
    var temperatureZone: String?

    var storageUnit: StorageUnitRecord?
    @Relationship(deleteRule: .nullify, inverse: \FoodItemRecord.compartment)
    var items: [FoodItemRecord]

    init(
        id: UUID = UUID(),
        name: String,
        kind: CompartmentKind,
        storageUnit: StorageUnitRecord? = nil,
        createdAt: Date = Date(),
        sortIndex: Int = 0,
        normalizedX: Double = 0,
        normalizedY: Double = 0,
        normalizedWidth: Double = 1,
        normalizedHeight: Double = 1,
        temperatureZone: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kindRaw = kind.rawValue
        self.createdAt = createdAt
        self.modifiedAt = createdAt
        self.sortIndex = sortIndex
        self.normalizedX = normalizedX
        self.normalizedY = normalizedY
        self.normalizedWidth = normalizedWidth
        self.normalizedHeight = normalizedHeight
        self.temperatureZone = temperatureZone
        self.storageUnit = storageUnit
        self.items = []
    }

    var kind: CompartmentKind {
        get { CompartmentKind(rawValue: kindRaw) ?? .custom }
        set {
            kindRaw = newValue.rawValue
            modifiedAt = Date()
        }
    }
}
