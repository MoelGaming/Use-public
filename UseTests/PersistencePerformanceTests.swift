import Foundation
import SwiftData
import Testing
@testable import Use

/// Creates a new synthetic store under the test runner's temporary directory.
/// This checks V1 file persistence/reopen and records timing; it cannot claim
/// cross-version migration because no second VersionedSchema has shipped.
@MainActor
struct PersistencePerformanceTests {
    @Test func createsAndReopens1000RecordFixtureWithLargeCache() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Use-PerformanceFixture-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("synthetic-v1.store")
        let schema = UseSchemaV1.versionIdentifier
        print("USE-PERF native fixture schema: \(schema)")
        let clock = ContinuousClock()
        let seedStart = clock.now
        try seed(url)
        print("USE-PERF native synthetic seed+save: \(seedStart.duration(to: clock.now))")
        let openStart = clock.now
        try reopenAndVerify(url)
        print("USE-PERF native V1 reopen+verify: \(openStart.duration(to: clock.now))")
    }

    /// Keep the first container scoped to this function. Do not retain both
    /// on-disk SwiftData containers simultaneously (known framework issue).
    private func seed(_ url: URL) throws {
        let container = try ModelContainerFactory.make(storeURL: url)
        let context = container.mainContext
        context.autosaveEnabled = false
        let now = PerformanceFixture.now
        var units: [StorageUnitRecord] = []
        var zones: [[CompartmentRecord]] = []
        for i in 0..<4 {
            let unit = StorageUnitRecord(
                id: PerformanceFixture.id(10 + i), name: PerformanceFixture.unitName(i),
                kind: i.isMultiple(of: 2) ? .fridge : .freezer, createdAt: now,
                sortIndex: i, layoutVersion: 1
            )
            context.insert(unit)
            units.append(unit)
            var unitZones: [CompartmentRecord] = []
            for j in 0..<3 {
                let zone = CompartmentRecord(
                    id: PerformanceFixture.id(100 + i * 10 + j),
                    name: PerformanceFixture.zoneName(j), kind: .shelf, storageUnit: unit,
                    createdAt: now, sortIndex: j, normalizedX: 0,
                    normalizedY: Double(j) / 3, normalizedWidth: 1, normalizedHeight: 1.0 / 3
                )
                context.insert(zone)
                unitZones.append(zone)
            }
            zones.append(unitZones)
        }
        let recipeItems = PerformanceFixture.recipeItems(count: 100)
        for i in 0..<100 {
            let item = recipeItems[i]
            let unitIndex = PerformanceFixture.unitIndex(i)
            let zone = PerformanceFixture.zoneIndex(i).map { zones[unitIndex][$0] }
            let recommendation = item.recommendation
            let record = FoodItemRecord(
                id: item.id, genericName: item.name, normalizedCategoryID: PerformanceFixture.categories[i % 4],
                iconID: "unknown", storageUnit: units[unitIndex], compartment: zone,
                placementOrder: Double(i), addedAt: PerformanceFixture.day(-4),
                manualRecommendationDate: recommendation.date, computedRecommendationDate: recommendation.date,
                recommendationBasis: recommendation.basis, recommendationClassification: recommendation.classification,
                recommendationConfidence: recommendation.date == nil ? .low : .manual,
                calculationVersion: 1, needsReview: recommendation.needsReview, modifiedAt: now,
                quantityKind: item.quantity?.kind, quantityValue: item.quantity?.value,
                quantityUnitRaw: item.quantity?.unit, remainingFraction: item.remainingFraction,
                notes: i == 0 ? "Synthetic persistence sentinel" : nil
            )
            context.insert(record)
        }
        for (i, event) in PerformanceFixture.historical(count: 900).enumerated() {
            let record = FoodHistoryEventRecord(
                id: PerformanceFixture.id(10_000 + i), sourceFoodItemID: PerformanceFixture.id(20_000 + i),
                genericNameSnapshot: PerformanceFixture.itemName(i),
                normalizedCategoryIDSnapshot: event.categoryID, storageKind: .fridge,
                storageUnitNameSnapshot: "Former synthetic fridge", addedAtSnapshot: PerformanceFixture.day(-60),
                removedAt: event.removedAt, removalReason: event.removalReason
            )
            context.insert(record)
        }
        for i in 0..<1_000 {
            // Synthetic IDs are never submitted to a product service.
            let record = BarcodeCacheEntryRecord(
                barcode: "fixture-\(i)", genericName: "Synthetic cache \(i)",
                sourceRaw: i == 0 ? "user" : "manual", isUserCorrected: i == 0,
                createdAt: now, lastUsedAt: now
            )
            context.insert(record)
        }
        try context.save()
    }

    private func reopenAndVerify(_ url: URL) throws {
        let container = try ModelContainerFactory.make(storeURL: url)
        let context = container.mainContext
        let clock = ContinuousClock()
        let fetchStart = clock.now
        let items = try context.fetch(FetchDescriptor<FoodItemRecord>())
        let units = try context.fetch(FetchDescriptor<StorageUnitRecord>())
        let zones = try context.fetch(FetchDescriptor<CompartmentRecord>())
        let events = try context.fetch(FetchDescriptor<FoodHistoryEventRecord>())
        let cache = try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>())
        print("USE-PERF native fixture fetch: \(fetchStart.duration(to: clock.now))")
        #expect(items.count == 100)
        #expect(events.count == 900)
        #expect(items.count + events.count == 1_000)
        #expect(units.count == 4)
        #expect(zones.count == 12)
        #expect(cache.count == 1_000)
        #expect(Set(items.map(\.id)) == Set((0..<100).map { PerformanceFixture.id(1_000 + $0) }))
        #expect(Set(events.map(\.id)) == Set((0..<900).map { PerformanceFixture.id(10_000 + $0) }))
        let sentinel = try #require(items.first { $0.id == PerformanceFixture.id(1_000) })
        #expect(sentinel.notes == "Synthetic persistence sentinel")
        #expect(sentinel.storageUnit?.id == PerformanceFixture.id(10))
        #expect(sentinel.compartment?.id == PerformanceFixture.id(100))
        #expect((sentinel.compartment?.items.count ?? 0) >= 60)
        #expect(sentinel.printedDate == nil)
        #expect(sentinel.manualRecommendationDate == nil)
        #expect(sentinel.needsReview)
        let corrected = try #require(cache.first { $0.barcode == "fixture-0" })
        #expect(corrected.isUserCorrected)
        #expect(corrected.sourceRaw == "user")
    }
}
