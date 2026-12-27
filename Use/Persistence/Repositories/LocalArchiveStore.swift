import Foundation
import SwiftData

/// Persistence boundary for local export and confirmed restore. The archive
/// contains no credentials, preference/settings or barcode cache data.
/// No automatic import, merge, delete, network or signing operation.
@MainActor
struct LocalArchiveStore {
    let container: ModelContainer
    private let commit: (ModelContext) throws -> Void

    init(container: ModelContainer, commit: @escaping (ModelContext) throws -> Void = { try $0.save() }) {
        self.container = container
        self.commit = commit
    }

    /// The caller receives a local JSON document; history is opt-in.
    func export(includeHistory: Bool, now: Date = Date()) throws -> Data {
        let context = container.mainContext
        guard !context.hasChanges else { throw LocalArchiveError.unsavedChanges }
        let count = try context.fetchCount(FetchDescriptor<StorageUnitRecord>())
            + context.fetchCount(FetchDescriptor<CompartmentRecord>())
            + context.fetchCount(FetchDescriptor<FoodItemRecord>())
            + (includeHistory ? context.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) : 0)
        guard count <= LocalArchiveCodec.maximumRecords else { throw LocalArchiveError.tooManyRecords }
        let units = try context.fetch(FetchDescriptor<StorageUnitRecord>()).map(Self.snapshot)
        let compartments = try context.fetch(FetchDescriptor<CompartmentRecord>()).map(Self.snapshot)
        let items = try context.fetch(FetchDescriptor<FoodItemRecord>()).map(Self.snapshot)
        let history: [LocalArchiveHistory]? = includeHistory
            ? try context.fetch(FetchDescriptor<FoodHistoryEventRecord>()).map(Self.snapshot)
            : nil
        let archive = LocalArchive(
            exportedAt: now,
            units: units.sorted { $0.id.uuidString < $1.id.uuidString },
            compartments: compartments.sorted { $0.id.uuidString < $1.id.uuidString },
            activeItems: items.sorted { $0.id.uuidString < $1.id.uuidString },
            history: history?.sorted { $0.id.uuidString < $1.id.uuidString }
        )
        return try LocalArchiveCodec.encode(archive)
    }

    /// For an explicitly selected local file from the document picker.
    /// Access is scoped to the selection, and a growing file is still capped.
    static func previewFile(_ url: URL) throws -> LocalArchivePreview {
        guard url.isFileURL else { throw LocalArchiveError.invalidFormat }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard info.isRegularFile == true else { throw LocalArchiveError.invalidFormat }
        if let size = info.fileSize, size > LocalArchiveCodec.maximumFileBytes {
            throw LocalArchiveError.fileTooLarge
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var data = Data()
        while let chunk = try handle.read(upToCount: 64 * 1024), !chunk.isEmpty {
            guard data.count <= LocalArchiveCodec.maximumFileBytes - chunk.count else {
                throw LocalArchiveError.fileTooLarge
            }
            data.append(chunk)
        }
        return try LocalArchiveCodec.preview(data)
    }

    /// Check for preview display only; restore checks again after consent.
    /// A target containing any inventory, locations or history is not merged.
    func canRestoreIntoCurrentStore() throws -> Bool {
        let context = container.mainContext
        guard !context.hasChanges else { return false }
        return try isEmpty(context)
    }

    /// Restore the exact immutable preview only following a separate explicit
    /// confirmation. Cancellation and errors leave the target untouched.
    /// We use the main context for SwiftUI observation but refuse any pending
    /// edits first, suppress autosave and perform exactly one synchronous save.
    @discardableResult
    func restore(_ preview: LocalArchivePreview, decision: LocalArchiveDecision) throws -> LocalArchiveSummary? {
        guard case .restoreIntoEmptyStore = decision else { return nil }
        try LocalArchiveCodec.validate(preview.archive)
        let context = container.mainContext
        guard !context.hasChanges else { throw LocalArchiveError.unsavedChanges }
        guard try isEmpty(context) else { throw LocalArchiveError.targetNotEmpty }
        let oldAutosave = context.autosaveEnabled
        context.autosaveEnabled = false
        defer { context.autosaveEnabled = oldAutosave }

        do {
            try insert(preview.archive, into: context)
            try commit(context)
        } catch {
            context.rollback()
            throw LocalArchiveError.writeFailed
        }
        return preview.summary
    }

    private func isEmpty(_ context: ModelContext) throws -> Bool {
        try context.fetchCount(FetchDescriptor<StorageUnitRecord>()) == 0
            && context.fetchCount(FetchDescriptor<CompartmentRecord>()) == 0
            && context.fetchCount(FetchDescriptor<FoodItemRecord>()) == 0
            && context.fetchCount(FetchDescriptor<FoodHistoryEventRecord>()) == 0
    }

    private func insert(_ archive: LocalArchive, into context: ModelContext) throws {
        var units: [UUID: StorageUnitRecord] = [:]
        var compartments: [UUID: CompartmentRecord] = [:]
        for dto in archive.units {
            guard let kind = StorageKind(rawValue: dto.kindRaw) else {
                throw LocalArchiveError.invalidRecord("storage kind")
            }
            let record = StorageUnitRecord(
                id: dto.id, name: dto.name, kind: kind, createdAt: dto.createdAt,
                sortIndex: dto.sortIndex, layoutVersion: dto.layoutVersion
            )
            record.modifiedAt = dto.modifiedAt
            context.insert(record)
            units[dto.id] = record
        }
        for dto in archive.compartments {
            guard let kind = CompartmentKind(rawValue: dto.kindRaw),
                  let parentID = dto.storageUnitID, let parent = units[parentID] else {
                throw LocalArchiveError.invalidRecord("compartment relationship")
            }
            let record = CompartmentRecord(
                id: dto.id, name: dto.name, kind: kind, storageUnit: parent,
                createdAt: dto.createdAt, sortIndex: dto.sortIndex, normalizedX: dto.normalizedX,
                normalizedY: dto.normalizedY, normalizedWidth: dto.normalizedWidth,
                normalizedHeight: dto.normalizedHeight, temperatureZone: dto.temperatureZone
            )
            record.modifiedAt = dto.modifiedAt
            context.insert(record)
            compartments[dto.id] = record
        }
        for dto in archive.activeItems {
            guard let basis = RecommendationBasis(rawValue: dto.recommendationBasisRaw),
                  let classification = RecommendationClassification(rawValue: dto.recommendationClassificationRaw),
                  let confidence = RecommendationConfidence(rawValue: dto.recommendationConfidenceRaw) else {
                throw LocalArchiveError.invalidRecord("item recommendation")
            }
            let record = FoodItemRecord(
                id: dto.id, genericName: dto.genericName, normalizedCategoryID: dto.normalizedCategoryID,
                brand: dto.brand, barcode: dto.barcode, iconID: dto.iconID,
                storageUnit: dto.storageUnitID.flatMap { units[$0] },
                compartment: dto.compartmentID.flatMap { compartments[$0] },
                placementOrder: dto.placementOrder, addedAt: dto.addedAt, frozenAt: dto.frozenAt,
                printedDate: dto.printedDate,
                printedDateKind: dto.printedDateKindRaw.flatMap(PrintedDateKind.init(rawValue:)),
                openedAt: dto.openedAt, manualRecommendationDate: dto.manualRecommendationDate,
                computedRecommendationDate: dto.computedRecommendationDate, recommendationBasis: basis,
                recommendationClassification: classification, recommendationConfidence: confidence,
                calculationVersion: dto.calculationVersion, ruleID: dto.ruleID, needsReview: dto.needsReview,
                modifiedAt: dto.modifiedAt, quantityKind: dto.quantityKindRaw.flatMap(QuantityKind.init(rawValue:)),
                quantityValue: dto.quantityValue, quantityUnitRaw: dto.quantityUnitRaw,
                remainingFraction: dto.remainingFraction, packageAmountText: dto.packageAmountText,
                notes: dto.notes, sourceProductName: dto.sourceProductName
            )
            context.insert(record)
        }
        for dto in archive.history ?? [] {
            guard let kind = StorageKind(rawValue: dto.storageKindRaw),
                  let basis = RecommendationBasis(rawValue: dto.recommendationBasisRawSnapshot),
                  let reason = RemovalReason(rawValue: dto.removalReasonRaw) else {
                throw LocalArchiveError.invalidRecord("history metadata")
            }
            let record = FoodHistoryEventRecord(
                id: dto.id, sourceFoodItemID: dto.sourceFoodItemID,
                genericNameSnapshot: dto.genericNameSnapshot,
                normalizedCategoryIDSnapshot: dto.normalizedCategoryIDSnapshot,
                brandSnapshot: dto.brandSnapshot, storageKind: kind,
                storageUnitNameSnapshot: dto.storageUnitNameSnapshot,
                compartmentNameSnapshot: dto.compartmentNameSnapshot,
                addedAtSnapshot: dto.addedAtSnapshot, printedDateSnapshot: dto.printedDateSnapshot,
                printedDateKind: dto.printedDateKindRawSnapshot.flatMap(PrintedDateKind.init(rawValue:)),
                recommendationDateSnapshot: dto.recommendationDateSnapshot,
                recommendationBasis: basis, openedAtSnapshot: dto.openedAtSnapshot,
                frozenAtSnapshot: dto.frozenAtSnapshot,
                manualRecommendationDateSnapshot: dto.manualRecommendationDateSnapshot,
                removedAt: dto.removedAt, removalReason: reason,
                quantityKind: dto.quantityKindRawSnapshot.flatMap(QuantityKind.init(rawValue:)),
                quantityValueSnapshot: dto.quantityValueSnapshot,
                wasPastRecommendation: dto.wasPastRecommendation, undoToken: dto.undoToken
            )
            context.insert(record)
        }
    }

    private static func snapshot(_ record: StorageUnitRecord) -> LocalArchiveUnit {
        LocalArchiveUnit(
            id: record.id,
            name: record.name,
            kindRaw: record.kindRaw,
            createdAt: record.createdAt,
            modifiedAt: record.modifiedAt,
            sortIndex: record.sortIndex,
            layoutVersion: record.layoutVersion
        )
    }

    private static func snapshot(_ record: CompartmentRecord) -> LocalArchiveCompartment {
        LocalArchiveCompartment(
            id: record.id,
            name: record.name,
            kindRaw: record.kindRaw,
            createdAt: record.createdAt,
            modifiedAt: record.modifiedAt,
            sortIndex: record.sortIndex,
            normalizedX: record.normalizedX,
            normalizedY: record.normalizedY,
            normalizedWidth: record.normalizedWidth,
            normalizedHeight: record.normalizedHeight,
            temperatureZone: record.temperatureZone,
            storageUnitID: record.storageUnit?.id
        )
    }

    private static func snapshot(_ record: FoodItemRecord) -> LocalArchiveItem {
        LocalArchiveItem(
            id: record.id,
            genericName: record.genericName,
            normalizedCategoryID: record.normalizedCategoryID,
            brand: record.brand,
            barcode: record.barcode,
            iconID: record.iconID,
            storageUnitID: record.storageUnit?.id,
            compartmentID: record.compartment?.id,
            placementOrder: record.placementOrder,
            addedAt: record.addedAt,
            frozenAt: record.frozenAt,
            printedDate: record.printedDate,
            printedDateKindRaw: record.printedDateKindRaw,
            openedAt: record.openedAt,
            manualRecommendationDate: record.manualRecommendationDate,
            computedRecommendationDate: record.computedRecommendationDate,
            recommendationBasisRaw: record.recommendationBasisRaw,
            recommendationClassificationRaw: record.recommendationClassificationRaw,
            recommendationConfidenceRaw: record.recommendationConfidenceRaw,
            calculationVersion: record.calculationVersion,
            ruleID: record.ruleID,
            needsReview: record.needsReview,
            modifiedAt: record.modifiedAt,
            quantityKindRaw: record.quantityKindRaw,
            quantityValue: record.quantityValue,
            quantityUnitRaw: record.quantityUnitRaw,
            remainingFraction: record.remainingFraction,
            packageAmountText: record.packageAmountText,
            notes: record.notes,
            sourceProductName: record.sourceProductName
        )
    }

    private static func snapshot(_ record: FoodHistoryEventRecord) -> LocalArchiveHistory {
        LocalArchiveHistory(
            id: record.id,
            sourceFoodItemID: record.sourceFoodItemID,
            genericNameSnapshot: record.genericNameSnapshot,
            normalizedCategoryIDSnapshot: record.normalizedCategoryIDSnapshot,
            brandSnapshot: record.brandSnapshot,
            storageKindRaw: record.storageKindRaw,
            storageUnitNameSnapshot: record.storageUnitNameSnapshot,
            compartmentNameSnapshot: record.compartmentNameSnapshot,
            addedAtSnapshot: record.addedAtSnapshot,
            printedDateSnapshot: record.printedDateSnapshot,
            printedDateKindRawSnapshot: record.printedDateKindRawSnapshot,
            recommendationDateSnapshot: record.recommendationDateSnapshot,
            recommendationBasisRawSnapshot: record.recommendationBasisRawSnapshot,
            openedAtSnapshot: record.openedAtSnapshot,
            frozenAtSnapshot: record.frozenAtSnapshot,
            manualRecommendationDateSnapshot: record.manualRecommendationDateSnapshot,
            removedAt: record.removedAt,
            removalReasonRaw: record.removalReasonRaw,
            quantityKindRawSnapshot: record.quantityKindRawSnapshot,
            quantityValueSnapshot: record.quantityValueSnapshot,
            wasPastRecommendation: record.wasPastRecommendation,
            undoToken: record.undoToken
        )
    }
}
