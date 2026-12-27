//
//  TestSupport.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import SwiftData
@testable import Use

/// Fixed clock so date-dependent behavior is deterministic.
struct FixedClock: AppClock {
    let nowValue: Date
    init(_ now: Date = Date(timeIntervalSince1970: 1_752_681_600)) {
        self.nowValue = now
    }
    func now() -> Date { nowValue }
}

/// Builds repositories against a fresh store with a fixed clock.
/// Each harness gets its own on-disk store in a per-process temp directory.
///
/// Containers are kept alive for the whole process: Xcode 26's SwiftData
/// tears a store's SQLite sidecar files down asynchronously when a
/// `ModelContainer` deallocates, which races with fetches on other containers
/// and traps with a SIGILL inside GRDB metadata lookups. Retaining every
/// harness container keeps that teardown out of each test's lifetime.
@MainActor
struct RepositoryHarness {
    private static var keepAlive: [ModelContainer] = []

    let container: ModelContainer
    let context: ModelContext
    let storage: StorageRepository
    let food: FoodRepository

    init() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("UseHarness-\(ProcessInfo.processInfo.processIdentifier)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let storeURL = directory.appendingPathComponent("\(UUID().uuidString).store")
        let container = try ModelContainerFactory.make(storeURL: storeURL)
        RepositoryHarness.keepAlive.append(container)
        let clock = FixedClock()
        self.container = container
        self.context = container.mainContext
        self.storage = StorageRepository(context: container.mainContext, clock: clock)
        self.food = FoodRepository(context: container.mainContext, clock: clock)
    }

    var units: [StorageUnitRecord] {
        (try? context.fetch(FetchDescriptor<StorageUnitRecord>(sortBy: [SortDescriptor(\.sortIndex)]))) ?? []
    }

    var items: [FoodItemRecord] {
        (try? context.fetch(FetchDescriptor<FoodItemRecord>())) ?? []
    }

    var history: [FoodHistoryEventRecord] {
        (try? context.fetch(FetchDescriptor<FoodHistoryEventRecord>())) ?? []
    }
}