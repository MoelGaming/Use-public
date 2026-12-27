//
//  ModelContainerFactory.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// Creates the SwiftData container from the versioned V1 schema.
/// Tests and previews use `inMemory: true`; tests can pass a unique
/// on-disk `storeURL` instead so records stay isolated per test.
enum ModelContainerFactory {
    static func make(inMemory: Bool = false, storeURL: URL? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: UseSchemaV1.self)
        let configuration: ModelConfiguration
        if let storeURL {
            configuration = ModelConfiguration(schema: schema, url: storeURL)
        } else {
            configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory
            )
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
