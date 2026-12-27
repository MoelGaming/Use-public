//
//  UseSchemaV1.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// Versioned V1 schema. Future schema changes add new `VersionedSchema`
/// versions and a migration plan instead of mutating this one.
/// See `docs/DATA_MODEL.md` section 12.
enum UseSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [
            StorageUnitRecord.self,
            CompartmentRecord.self,
            FoodItemRecord.self,
            FoodHistoryEventRecord.self,
            BarcodeCacheEntryRecord.self,
        ]
    }
}
