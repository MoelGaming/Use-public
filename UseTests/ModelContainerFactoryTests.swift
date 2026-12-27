//
//  ModelContainerFactoryTests.swift
//  UseTests
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

@MainActor
struct ModelContainerFactoryTests {
    @Test func createsInMemoryContainer() throws {
        let container = try ModelContainerFactory.make(inMemory: true)
        #expect(container.configurations.first?.isStoredInMemoryOnly == true)
    }

    @Test func createsPersistedContainerAtCustomURL() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("use-test-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }

        let schema = Schema(versionedSchema: UseSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, url: url)
        let container = try ModelContainer(for: schema, configurations: [configuration])

        let unit = StorageUnitRecord(name: "Fridge", kind: .fridge)
        container.mainContext.insert(unit)
        try container.mainContext.save()

        let fetched = try container.mainContext.fetch(FetchDescriptor<StorageUnitRecord>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.name == "Fridge")
    }

    @Test func versionedSchemaIsV1() {
        #expect(UseSchemaV1.versionIdentifier == Schema.Version(1, 0, 0))
        #expect(UseSchemaV1.models.count == 5)
    }
}
