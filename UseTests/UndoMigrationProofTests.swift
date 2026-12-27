import Foundation
import SwiftData
import Testing
@testable import Use

/// A positive migration gate, not a production migration path. Run alone
/// with Xcode parallel testing disabled. An entity/checksum mismatch must
/// fail this test; it must never be treated as permission to reset a store.
@MainActor
@Suite(.serialized)
struct UndoMigrationProofTests {
    private enum Field: Equatable {
        case uuid(UUID?)
        case text(String?)
        case date(Date?)
        case integer(Int?)
        case rank(Double?)
        case decimal(Decimal?)
        case boolean(Bool?)
        case links([UUID])
    }

    private typealias Snapshot = [String: [[String: Field]]]

    @Test func migratedCopyPreservesAllV1FieldsAndNewOptionalHistory() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("Use-Undo-Migration-\(UUID().uuidString)", isDirectory: true)
        let originalFolder = root.appendingPathComponent("original", isDirectory: true)
        let candidateFolder = root.appendingPathComponent("candidate", isDirectory: true)
        try files.createDirectory(at: originalFolder, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }

        let originalURL = originalFolder.appendingPathComponent("fixture.store")
        let candidateURL = candidateFolder.appendingPathComponent("fixture.store")

        // No default/user store is opened. Reopen V1 from disk before copying
        // all files (including SQLite sidecars), after the container is closed.
        let initial = try autoreleasepool { try createFixtureV1(at: originalURL) }
        let expected = try autoreleasepool { try readV1(at: originalURL) }
        #expect(expected == initial)
        #expect(expected.count == 5)
        for rows in expected.values { #expect(rows.count == 2) }
        try files.copyItem(at: originalFolder, to: candidateFolder)
        #expect(files.fileExists(atPath: candidateURL.path))

        let expectedNewFields = try autoreleasepool {
            try migrateAndProbeV2(at: candidateURL, expected: expected)
        }
        try autoreleasepool {
            try verifyReopenedV2(at: candidateURL, expected: expected, expectedNewFields: expectedNewFields)
        }

        // Reopening the original verifies the copied migration experiment
        // never touched its schema or data.
        let original = try autoreleasepool { try readV1(at: originalURL) }
        #expect(original == expected)
    }

    private func openV1(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: UseSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private func openV2(at url: URL) throws -> ModelContainer {
        let schema = Schema(versionedSchema: UndoMigrationCandidateV2.self)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: UndoMigrationCandidatePlan.self,
                                  configurations: [configuration])
    }

    private func createFixtureV1(at url: URL) throws -> Snapshot {
        let container = try openV1(at: url)
        let context = container.mainContext
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        // Each entity has a filled record and an optional-nil peer. Explicit
        // raw-string sentinels detect unintended normalization during migration.
        for index in 0..<2 {
            let unit = StorageUnitRecord(name: "Fixture fridge", kind: .fridge)
            unit.name = "unit-name-\(index)"
            unit.kindRaw = "unit-kindRaw-\(index)"
            unit.createdAt = date.addingTimeInterval(Double(4 * 60 + index))
            unit.modifiedAt = date.addingTimeInterval(Double(5 * 60 + index))
            unit.sortIndex = index
            unit.layoutVersion = 7 + index
            context.insert(unit)
            let zone = CompartmentRecord(name: "Fixture shelf", kind: .shelf, storageUnit: unit)
            zone.name = "zone-name-\(index)"
            zone.kindRaw = "zone-kindRaw-\(index)"
            zone.createdAt = date.addingTimeInterval(Double(4 * 60 + index))
            zone.modifiedAt = date.addingTimeInterval(Double(5 * 60 + index))
            zone.sortIndex = index
            zone.normalizedX = 0.1
            zone.normalizedY = 0.2
            zone.normalizedWidth = 0.75
            zone.normalizedHeight = 0.6
            zone.temperatureZone = index == 0 ? "zone-temperatureZone-\(index)" : nil
            context.insert(zone)
            let item = FoodItemRecord(genericName: "Fixture food", storageUnit: unit,
                                      compartment: index == 0 ? zone : nil)
            item.genericName = "item-genericName-\(index)"
            item.normalizedCategoryID = "item-normalizedCategoryID-\(index)"
            item.brand = index == 0 ? "item-brand-\(index)" : nil
            item.barcode = index == 0 ? "item-barcode-\(index)" : nil
            item.iconID = "item-iconID-\(index)"
            item.placementOrder = Double(index) + 0.25
            item.addedAt = date.addingTimeInterval(Double(10 * 60 + index))
            item.frozenAt = index == 0 ? date.addingTimeInterval(Double(11 * 60 + index)) : nil
            item.printedDate = index == 0 ? date.addingTimeInterval(Double(12 * 60 + index)) : nil
            item.printedDateKindRaw = index == 0 ? "item-printedDateKindRaw-\(index)" : nil
            item.openedAt = index == 0 ? date.addingTimeInterval(Double(14 * 60 + index)) : nil
            item.manualRecommendationDate = index == 0 ? date.addingTimeInterval(Double(15 * 60 + index)) : nil
            item.computedRecommendationDate = index == 0 ? date.addingTimeInterval(Double(16 * 60 + index)) : nil
            item.recommendationBasisRaw = "item-recommendationBasisRaw-\(index)"
            item.recommendationClassificationRaw = "item-recommendationClassificationRaw-\(index)"
            item.recommendationConfidenceRaw = "item-recommendationConfidenceRaw-\(index)"
            item.calculationVersion = 20 + index
            item.ruleID = index == 0 ? "item-ruleID-\(index)" : nil
            item.needsReview = index == 0
            item.modifiedAt = date.addingTimeInterval(Double(23 * 60 + index))
            item.quantityKindRaw = index == 0 ? "item-quantityKindRaw-\(index)" : nil
            item.quantityValue = index == 0 ? Decimal(string: "2.5")! : nil
            item.quantityUnitRaw = index == 0 ? "item-quantityUnitRaw-\(index)" : nil
            item.remainingFraction = index == 0 ? Decimal(string: "0.375")! : nil
            item.packageAmountText = index == 0 ? "item-packageAmountText-\(index)" : nil
            item.notes = index == 0 ? "item-notes-\(index)" : nil
            item.sourceProductName = index == 0 ? "item-sourceProductName-\(index)" : nil
            context.insert(item)
            let history = FoodHistoryEventRecord(sourceFoodItemID: UUID(), genericNameSnapshot: "Fixture removed",
                                                 storageKind: .fridge, storageUnitNameSnapshot: unit.name,
                                                 addedAtSnapshot: date, removalReason: .used)
            history.sourceFoodItemID = UUID()
            history.genericNameSnapshot = "history-genericNameSnapshot-\(index)"
            history.normalizedCategoryIDSnapshot = "history-normalizedCategoryIDSnapshot-\(index)"
            history.brandSnapshot = index == 0 ? "history-brandSnapshot-\(index)" : nil
            history.storageKindRaw = "history-storageKindRaw-\(index)"
            history.storageUnitNameSnapshot = "history-storageUnitNameSnapshot-\(index)"
            history.compartmentNameSnapshot = index == 0 ? "history-compartmentNameSnapshot-\(index)" : nil
            history.addedAtSnapshot = date.addingTimeInterval(Double(9 * 60 + index))
            history.printedDateSnapshot = index == 0 ? date.addingTimeInterval(Double(10 * 60 + index)) : nil
            history.printedDateKindRawSnapshot = index == 0 ? "history-printedDateKindRawSnapshot-\(index)" : nil
            history.recommendationDateSnapshot = index == 0 ? date.addingTimeInterval(Double(12 * 60 + index)) : nil
            history.recommendationBasisRawSnapshot = "history-recommendationBasisRawSnapshot-\(index)"
            history.openedAtSnapshot = index == 0 ? date.addingTimeInterval(Double(14 * 60 + index)) : nil
            history.frozenAtSnapshot = index == 0 ? date.addingTimeInterval(Double(15 * 60 + index)) : nil
            history.manualRecommendationDateSnapshot = index == 0 ? date.addingTimeInterval(Double(16 * 60 + index)) : nil
            history.removedAt = date.addingTimeInterval(Double(17 * 60 + index))
            history.removalReasonRaw = "history-removalReasonRaw-\(index)"
            history.quantityKindRawSnapshot = index == 0 ? "history-quantityKindRawSnapshot-\(index)" : nil
            history.quantityValueSnapshot = index == 0 ? Decimal(string: "2.5")! : nil
            history.wasPastRecommendation = index == 0
            history.undoToken = index == 0 ? UUID() : nil
            context.insert(history)
            let cache = BarcodeCacheEntryRecord(barcode: "fixture-\(index)", genericName: "Fixture product")
            cache.genericName = "cache-genericName-\(index)"
            cache.normalizedCategoryID = "cache-normalizedCategoryID-\(index)"
            cache.brand = index == 0 ? "cache-brand-\(index)" : nil
            cache.packageAmountText = index == 0 ? "cache-packageAmountText-\(index)" : nil
            cache.thumbnailURLString = index == 0 ? "cache-thumbnailURLString-\(index)" : nil
            cache.sourceRaw = "cache-sourceRaw-\(index)"
            cache.isUserCorrected = index == 0
            cache.createdAt = date.addingTimeInterval(Double(9 * 60 + index))
            cache.lastUsedAt = date.addingTimeInterval(Double(10 * 60 + index))
            cache.lastFetchedAt = index == 0 ? date.addingTimeInterval(Double(11 * 60 + index)) : nil
            context.insert(cache)
        }
        try context.save()
        return try snapshotV1(context)
    }

    private func readV1(at url: URL) throws -> Snapshot {
        let container = try openV1(at: url)
        return try snapshotV1(container.mainContext)
    }

    private func migrateAndProbeV2(at url: URL, expected: Snapshot) throws -> [UUID: [String: Field]] {
        let container = try openV2(at: url)
        let context = container.mainContext
        #expect(try snapshotV2(context) == expected)
        let events = try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.FoodHistoryEventRecord>())
        #expect(events.count == 2)
        for event in events {
            #expect(newFields(event).values.allSatisfy { field in
                switch field {
                case .uuid(nil), .text(nil), .date(nil), .integer(nil), .rank(nil), .decimal(nil): true
                default: false
                }
            })
        }
        let event = try #require(events.first { $0.undoToken != nil })
        event.snapshotVersion = 1
        event.storageUnitIDSnapshot = UUID()
        // Marker distinguishes a complete unassigned snapshot from legacy nil.
        event.compartmentIDSnapshot = nil
        event.placementOrderSnapshot = 7.25
        event.barcodeSnapshot = "new fixture barcode"
        event.iconIDSnapshot = "fixture icon"
        event.quantityUnitRawSnapshot = "g"
        event.remainingFractionSnapshot = 0
        event.packageAmountTextSnapshot = "125 g"
        event.notesSnapshot = "fixture notes"
        event.sourceProductNameSnapshot = "fixture source"
        event.modifiedAtSnapshot = Date(timeIntervalSince1970: 1_801_000_000)
        try context.save()
        #expect(try snapshotV2(context) == expected)
        return Dictionary(uniqueKeysWithValues: events.map { ($0.id, newFields($0)) })
    }

    private func verifyReopenedV2(at url: URL, expected: Snapshot, expectedNewFields: [UUID: [String: Field]]) throws {
        let container = try openV2(at: url)
        let context = container.mainContext
        #expect(try snapshotV2(context) == expected)
        let events = try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.FoodHistoryEventRecord>())
        #expect(Dictionary(uniqueKeysWithValues: events.map { ($0.id, newFields($0)) }) == expectedNewFields)
        #expect(events.filter { $0.snapshotVersion == nil }.count == 1)
        #expect(events.filter { $0.snapshotVersion == 1 && $0.compartmentIDSnapshot == nil && $0.remainingFractionSnapshot == 0 }.count == 1)
    }

    private func newFields(_ event: UndoMigrationCandidateV2.FoodHistoryEventRecord) -> [String: Field] {
        [
            "snapshotVersion": .integer(event.snapshotVersion),
            "storageUnitIDSnapshot": .uuid(event.storageUnitIDSnapshot),
            "compartmentIDSnapshot": .uuid(event.compartmentIDSnapshot),
            "placementOrderSnapshot": .rank(event.placementOrderSnapshot),
            "barcodeSnapshot": .text(event.barcodeSnapshot),
            "iconIDSnapshot": .text(event.iconIDSnapshot),
            "quantityUnitRawSnapshot": .text(event.quantityUnitRawSnapshot),
            "remainingFractionSnapshot": .decimal(event.remainingFractionSnapshot),
            "packageAmountTextSnapshot": .text(event.packageAmountTextSnapshot),
            "notesSnapshot": .text(event.notesSnapshot),
            "sourceProductNameSnapshot": .text(event.sourceProductNameSnapshot),
            "modifiedAtSnapshot": .date(event.modifiedAtSnapshot),
        ]
    }

    private func snapshotV1(_ context: ModelContext) throws -> Snapshot {
        [
            "StorageUnitRecord": try context.fetch(FetchDescriptor<StorageUnitRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "CompartmentRecord": try context.fetch(FetchDescriptor<CompartmentRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "FoodItemRecord": try context.fetch(FetchDescriptor<FoodItemRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "FoodHistoryEventRecord": try context.fetch(FetchDescriptor<FoodHistoryEventRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "BarcodeCacheEntryRecord": try context.fetch(FetchDescriptor<BarcodeCacheEntryRecord>()).sorted { $0.barcode < $1.barcode }.map { row($0) },
        ]
    }

    private func snapshotV2(_ context: ModelContext) throws -> Snapshot {
        [
            "StorageUnitRecord": try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.StorageUnitRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "CompartmentRecord": try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.CompartmentRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "FoodItemRecord": try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.FoodItemRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "FoodHistoryEventRecord": try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.FoodHistoryEventRecord>()).sorted { $0.id.uuidString < $1.id.uuidString }.map { row($0) },
            "BarcodeCacheEntryRecord": try context.fetch(FetchDescriptor<UndoMigrationCandidateV2.BarcodeCacheEntryRecord>()).sorted { $0.barcode < $1.barcode }.map { row($0) },
        ]
    }

    private func row(_ value: StorageUnitRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "name": .text(value.name),
            "kindRaw": .text(value.kindRaw),
            "createdAt": .date(value.createdAt),
            "modifiedAt": .date(value.modifiedAt),
            "sortIndex": .integer(value.sortIndex),
            "layoutVersion": .integer(value.layoutVersion),
            "compartments": .links(value.compartments.map(\.id).sorted { $0.uuidString < $1.uuidString }),
            "items": .links(value.items.map(\.id).sorted { $0.uuidString < $1.uuidString }),
        ]
    }

    private func row(_ value: CompartmentRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "name": .text(value.name),
            "kindRaw": .text(value.kindRaw),
            "createdAt": .date(value.createdAt),
            "modifiedAt": .date(value.modifiedAt),
            "sortIndex": .integer(value.sortIndex),
            "normalizedX": .rank(value.normalizedX),
            "normalizedY": .rank(value.normalizedY),
            "normalizedWidth": .rank(value.normalizedWidth),
            "normalizedHeight": .rank(value.normalizedHeight),
            "temperatureZone": .text(value.temperatureZone),
            "storageUnit": .uuid(value.storageUnit?.id),
            "items": .links(value.items.map(\.id).sorted { $0.uuidString < $1.uuidString }),
        ]
    }

    private func row(_ value: FoodItemRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "genericName": .text(value.genericName),
            "normalizedCategoryID": .text(value.normalizedCategoryID),
            "brand": .text(value.brand),
            "barcode": .text(value.barcode),
            "iconID": .text(value.iconID),
            "storageUnit": .uuid(value.storageUnit?.id),
            "compartment": .uuid(value.compartment?.id),
            "placementOrder": .rank(value.placementOrder),
            "addedAt": .date(value.addedAt),
            "frozenAt": .date(value.frozenAt),
            "printedDate": .date(value.printedDate),
            "printedDateKindRaw": .text(value.printedDateKindRaw),
            "openedAt": .date(value.openedAt),
            "manualRecommendationDate": .date(value.manualRecommendationDate),
            "computedRecommendationDate": .date(value.computedRecommendationDate),
            "recommendationBasisRaw": .text(value.recommendationBasisRaw),
            "recommendationClassificationRaw": .text(value.recommendationClassificationRaw),
            "recommendationConfidenceRaw": .text(value.recommendationConfidenceRaw),
            "calculationVersion": .integer(value.calculationVersion),
            "ruleID": .text(value.ruleID),
            "needsReview": .boolean(value.needsReview),
            "modifiedAt": .date(value.modifiedAt),
            "quantityKindRaw": .text(value.quantityKindRaw),
            "quantityValue": .decimal(value.quantityValue),
            "quantityUnitRaw": .text(value.quantityUnitRaw),
            "remainingFraction": .decimal(value.remainingFraction),
            "packageAmountText": .text(value.packageAmountText),
            "notes": .text(value.notes),
            "sourceProductName": .text(value.sourceProductName),
        ]
    }

    private func row(_ value: FoodHistoryEventRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "sourceFoodItemID": .uuid(value.sourceFoodItemID),
            "genericNameSnapshot": .text(value.genericNameSnapshot),
            "normalizedCategoryIDSnapshot": .text(value.normalizedCategoryIDSnapshot),
            "brandSnapshot": .text(value.brandSnapshot),
            "storageKindRaw": .text(value.storageKindRaw),
            "storageUnitNameSnapshot": .text(value.storageUnitNameSnapshot),
            "compartmentNameSnapshot": .text(value.compartmentNameSnapshot),
            "addedAtSnapshot": .date(value.addedAtSnapshot),
            "printedDateSnapshot": .date(value.printedDateSnapshot),
            "printedDateKindRawSnapshot": .text(value.printedDateKindRawSnapshot),
            "recommendationDateSnapshot": .date(value.recommendationDateSnapshot),
            "recommendationBasisRawSnapshot": .text(value.recommendationBasisRawSnapshot),
            "openedAtSnapshot": .date(value.openedAtSnapshot),
            "frozenAtSnapshot": .date(value.frozenAtSnapshot),
            "manualRecommendationDateSnapshot": .date(value.manualRecommendationDateSnapshot),
            "removedAt": .date(value.removedAt),
            "removalReasonRaw": .text(value.removalReasonRaw),
            "quantityKindRawSnapshot": .text(value.quantityKindRawSnapshot),
            "quantityValueSnapshot": .decimal(value.quantityValueSnapshot),
            "wasPastRecommendation": .boolean(value.wasPastRecommendation),
            "undoToken": .uuid(value.undoToken),
        ]
    }

    private func row(_ value: BarcodeCacheEntryRecord) -> [String: Field] {
        [
            "barcode": .text(value.barcode),
            "genericName": .text(value.genericName),
            "normalizedCategoryID": .text(value.normalizedCategoryID),
            "brand": .text(value.brand),
            "packageAmountText": .text(value.packageAmountText),
            "thumbnailURLString": .text(value.thumbnailURLString),
            "sourceRaw": .text(value.sourceRaw),
            "isUserCorrected": .boolean(value.isUserCorrected),
            "createdAt": .date(value.createdAt),
            "lastUsedAt": .date(value.lastUsedAt),
            "lastFetchedAt": .date(value.lastFetchedAt),
        ]
    }

    private func row(_ value: UndoMigrationCandidateV2.StorageUnitRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "name": .text(value.name),
            "kindRaw": .text(value.kindRaw),
            "createdAt": .date(value.createdAt),
            "modifiedAt": .date(value.modifiedAt),
            "sortIndex": .integer(value.sortIndex),
            "layoutVersion": .integer(value.layoutVersion),
            "compartments": .links(value.compartments.map(\.id).sorted { $0.uuidString < $1.uuidString }),
            "items": .links(value.items.map(\.id).sorted { $0.uuidString < $1.uuidString }),
        ]
    }

    private func row(_ value: UndoMigrationCandidateV2.CompartmentRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "name": .text(value.name),
            "kindRaw": .text(value.kindRaw),
            "createdAt": .date(value.createdAt),
            "modifiedAt": .date(value.modifiedAt),
            "sortIndex": .integer(value.sortIndex),
            "normalizedX": .rank(value.normalizedX),
            "normalizedY": .rank(value.normalizedY),
            "normalizedWidth": .rank(value.normalizedWidth),
            "normalizedHeight": .rank(value.normalizedHeight),
            "temperatureZone": .text(value.temperatureZone),
            "storageUnit": .uuid(value.storageUnit?.id),
            "items": .links(value.items.map(\.id).sorted { $0.uuidString < $1.uuidString }),
        ]
    }

    private func row(_ value: UndoMigrationCandidateV2.FoodItemRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "genericName": .text(value.genericName),
            "normalizedCategoryID": .text(value.normalizedCategoryID),
            "brand": .text(value.brand),
            "barcode": .text(value.barcode),
            "iconID": .text(value.iconID),
            "storageUnit": .uuid(value.storageUnit?.id),
            "compartment": .uuid(value.compartment?.id),
            "placementOrder": .rank(value.placementOrder),
            "addedAt": .date(value.addedAt),
            "frozenAt": .date(value.frozenAt),
            "printedDate": .date(value.printedDate),
            "printedDateKindRaw": .text(value.printedDateKindRaw),
            "openedAt": .date(value.openedAt),
            "manualRecommendationDate": .date(value.manualRecommendationDate),
            "computedRecommendationDate": .date(value.computedRecommendationDate),
            "recommendationBasisRaw": .text(value.recommendationBasisRaw),
            "recommendationClassificationRaw": .text(value.recommendationClassificationRaw),
            "recommendationConfidenceRaw": .text(value.recommendationConfidenceRaw),
            "calculationVersion": .integer(value.calculationVersion),
            "ruleID": .text(value.ruleID),
            "needsReview": .boolean(value.needsReview),
            "modifiedAt": .date(value.modifiedAt),
            "quantityKindRaw": .text(value.quantityKindRaw),
            "quantityValue": .decimal(value.quantityValue),
            "quantityUnitRaw": .text(value.quantityUnitRaw),
            "remainingFraction": .decimal(value.remainingFraction),
            "packageAmountText": .text(value.packageAmountText),
            "notes": .text(value.notes),
            "sourceProductName": .text(value.sourceProductName),
        ]
    }

    private func row(_ value: UndoMigrationCandidateV2.FoodHistoryEventRecord) -> [String: Field] {
        [
            "id": .uuid(value.id),
            "sourceFoodItemID": .uuid(value.sourceFoodItemID),
            "genericNameSnapshot": .text(value.genericNameSnapshot),
            "normalizedCategoryIDSnapshot": .text(value.normalizedCategoryIDSnapshot),
            "brandSnapshot": .text(value.brandSnapshot),
            "storageKindRaw": .text(value.storageKindRaw),
            "storageUnitNameSnapshot": .text(value.storageUnitNameSnapshot),
            "compartmentNameSnapshot": .text(value.compartmentNameSnapshot),
            "addedAtSnapshot": .date(value.addedAtSnapshot),
            "printedDateSnapshot": .date(value.printedDateSnapshot),
            "printedDateKindRawSnapshot": .text(value.printedDateKindRawSnapshot),
            "recommendationDateSnapshot": .date(value.recommendationDateSnapshot),
            "recommendationBasisRawSnapshot": .text(value.recommendationBasisRawSnapshot),
            "openedAtSnapshot": .date(value.openedAtSnapshot),
            "frozenAtSnapshot": .date(value.frozenAtSnapshot),
            "manualRecommendationDateSnapshot": .date(value.manualRecommendationDateSnapshot),
            "removedAt": .date(value.removedAt),
            "removalReasonRaw": .text(value.removalReasonRaw),
            "quantityKindRawSnapshot": .text(value.quantityKindRawSnapshot),
            "quantityValueSnapshot": .decimal(value.quantityValueSnapshot),
            "wasPastRecommendation": .boolean(value.wasPastRecommendation),
            "undoToken": .uuid(value.undoToken),
        ]
    }

    private func row(_ value: UndoMigrationCandidateV2.BarcodeCacheEntryRecord) -> [String: Field] {
        [
            "barcode": .text(value.barcode),
            "genericName": .text(value.genericName),
            "normalizedCategoryID": .text(value.normalizedCategoryID),
            "brand": .text(value.brand),
            "packageAmountText": .text(value.packageAmountText),
            "thumbnailURLString": .text(value.thumbnailURLString),
            "sourceRaw": .text(value.sourceRaw),
            "isUserCorrected": .boolean(value.isUserCorrected),
            "createdAt": .date(value.createdAt),
            "lastUsedAt": .date(value.lastUsedAt),
            "lastFetchedAt": .date(value.lastFetchedAt),
        ]
    }

}
