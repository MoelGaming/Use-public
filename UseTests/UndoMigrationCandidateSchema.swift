import Foundation
import SwiftData
@testable import Use

/// Test target only. The five candidate entities mirror the active V1 model
/// declarations; the sole persisted additions are optional history fields.
/// Entity identity/checksum compatibility across modules/namespaces must be
/// proved by the isolated migration test, not assumed from the source.
enum UndoMigrationCandidateV2: VersionedSchema {
    static var versionIdentifier: Schema.Version {
        Schema.Version(2, 0, 0)
    }

    static var models: [any PersistentModel.Type] {
        [StorageUnitRecord.self, CompartmentRecord.self, FoodItemRecord.self,
         FoodHistoryEventRecord.self, BarcodeCacheEntryRecord.self]
    }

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

    @Model
    final class FoodItemRecord {
        @Attribute(.unique) var id: UUID
        var genericName: String
        var normalizedCategoryID: String
        var brand: String?
        var barcode: String?
        var iconID: String

        var storageUnit: StorageUnitRecord?
        var compartment: CompartmentRecord?
        var placementOrder: Double

        var addedAt: Date
        var frozenAt: Date?
        var printedDate: Date?
        var printedDateKindRaw: String?
        var openedAt: Date?
        var manualRecommendationDate: Date?
        var computedRecommendationDate: Date?
        var recommendationBasisRaw: String
        var recommendationClassificationRaw: String
        var recommendationConfidenceRaw: String
        var calculationVersion: Int
        var ruleID: String?
        var needsReview: Bool
        var modifiedAt: Date

        var quantityKindRaw: String?
        var quantityValue: Decimal?
        var quantityUnitRaw: String?
        var remainingFraction: Decimal?

        var packageAmountText: String?
        var notes: String?
        var sourceProductName: String?

        init(
            id: UUID = UUID(),
            genericName: String,
            normalizedCategoryID: String = "unknown",
            brand: String? = nil,
            barcode: String? = nil,
            iconID: String = "unknown",
            storageUnit: StorageUnitRecord? = nil,
            compartment: CompartmentRecord? = nil,
            placementOrder: Double = 0,
            addedAt: Date = Date(),
            frozenAt: Date? = nil,
            printedDate: Date? = nil,
            printedDateKind: PrintedDateKind? = nil,
            openedAt: Date? = nil,
            manualRecommendationDate: Date? = nil,
            computedRecommendationDate: Date? = nil,
            recommendationBasis: RecommendationBasis = .requiresReview,
            recommendationClassification: RecommendationClassification = .unknown,
            recommendationConfidence: RecommendationConfidence = .low,
            calculationVersion: Int = 0,
            ruleID: String? = nil,
            needsReview: Bool = true,
            modifiedAt: Date? = nil,
            quantityKind: QuantityKind? = nil,
            quantityValue: Decimal? = nil,
            quantityUnitRaw: String? = nil,
            remainingFraction: Decimal? = nil,
            packageAmountText: String? = nil,
            notes: String? = nil,
            sourceProductName: String? = nil
        ) {
            self.id = id
            self.genericName = genericName
            self.normalizedCategoryID = normalizedCategoryID
            self.brand = brand
            self.barcode = barcode
            self.iconID = iconID
            self.storageUnit = storageUnit
            self.compartment = compartment
            self.placementOrder = placementOrder
            self.addedAt = addedAt
            self.frozenAt = frozenAt
            self.printedDate = printedDate
            self.printedDateKindRaw = printedDateKind?.rawValue
            self.openedAt = openedAt
            self.manualRecommendationDate = manualRecommendationDate
            self.computedRecommendationDate = computedRecommendationDate
            self.recommendationBasisRaw = recommendationBasis.rawValue
            self.recommendationClassificationRaw = recommendationClassification.rawValue
            self.recommendationConfidenceRaw = recommendationConfidence.rawValue
            self.calculationVersion = calculationVersion
            self.ruleID = ruleID
            self.needsReview = needsReview
            self.modifiedAt = modifiedAt ?? addedAt
            self.quantityKindRaw = quantityKind?.rawValue
            self.quantityValue = quantityValue
            self.quantityUnitRaw = quantityUnitRaw
            self.remainingFraction = remainingFraction
            self.packageAmountText = packageAmountText
            self.notes = notes
            self.sourceProductName = sourceProductName
        }

        var printedDateKind: PrintedDateKind? {
            get { printedDateKindRaw.flatMap(PrintedDateKind.init(rawValue:)) }
            set { printedDateKindRaw = newValue?.rawValue }
        }

        var recommendationBasis: RecommendationBasis {
            get { RecommendationBasis(rawValue: recommendationBasisRaw) ?? .requiresReview }
            set { recommendationBasisRaw = newValue.rawValue }
        }

        var recommendationClassification: RecommendationClassification {
            get { RecommendationClassification(rawValue: recommendationClassificationRaw) ?? .unknown }
            set { recommendationClassificationRaw = newValue.rawValue }
        }

        var recommendationConfidence: RecommendationConfidence {
            get { RecommendationConfidence(rawValue: recommendationConfidenceRaw) ?? .low }
            set { recommendationConfidenceRaw = newValue.rawValue }
        }

        var quantityKind: QuantityKind? {
            get { quantityKindRaw.flatMap(QuantityKind.init(rawValue:)) }
            set { quantityKindRaw = newValue?.rawValue }
        }
    }

    @Model
    final class FoodHistoryEventRecord {
        @Attribute(.unique) var id: UUID
        var sourceFoodItemID: UUID
        var genericNameSnapshot: String
        var normalizedCategoryIDSnapshot: String
        var brandSnapshot: String?
        var storageKindRaw: String
        var storageUnitNameSnapshot: String
        var compartmentNameSnapshot: String?
        var addedAtSnapshot: Date
        var printedDateSnapshot: Date?
        var printedDateKindRawSnapshot: String?
        var recommendationDateSnapshot: Date?
        var recommendationBasisRawSnapshot: String
        var openedAtSnapshot: Date?
        var frozenAtSnapshot: Date?
        var manualRecommendationDateSnapshot: Date?
        var removedAt: Date
        var removalReasonRaw: String
        var quantityKindRawSnapshot: String?
        var quantityValueSnapshot: Decimal?
        var wasPastRecommendation: Bool
        var undoToken: UUID?

        // V2-only additive optional fields. A nil marker means legacy history.
        var snapshotVersion: Int? = nil
        var storageUnitIDSnapshot: UUID? = nil
        var compartmentIDSnapshot: UUID? = nil
        var placementOrderSnapshot: Double? = nil
        var barcodeSnapshot: String? = nil
        var iconIDSnapshot: String? = nil
        var quantityUnitRawSnapshot: String? = nil
        var remainingFractionSnapshot: Decimal? = nil
        var packageAmountTextSnapshot: String? = nil
        var notesSnapshot: String? = nil
        var sourceProductNameSnapshot: String? = nil
        var modifiedAtSnapshot: Date? = nil

        init(
            id: UUID = UUID(),
            sourceFoodItemID: UUID,
            genericNameSnapshot: String,
            normalizedCategoryIDSnapshot: String = "unknown",
            brandSnapshot: String? = nil,
            storageKind: StorageKind,
            storageUnitNameSnapshot: String,
            compartmentNameSnapshot: String? = nil,
            addedAtSnapshot: Date,
            printedDateSnapshot: Date? = nil,
            printedDateKind: PrintedDateKind? = nil,
            recommendationDateSnapshot: Date? = nil,
            recommendationBasis: RecommendationBasis = .requiresReview,
            openedAtSnapshot: Date? = nil,
            frozenAtSnapshot: Date? = nil,
            manualRecommendationDateSnapshot: Date? = nil,
            removedAt: Date = Date(),
            removalReason: RemovalReason,
            quantityKind: QuantityKind? = nil,
            quantityValueSnapshot: Decimal? = nil,
            wasPastRecommendation: Bool = false,
            undoToken: UUID? = nil
        ) {
            self.id = id
            self.sourceFoodItemID = sourceFoodItemID
            self.genericNameSnapshot = genericNameSnapshot
            self.normalizedCategoryIDSnapshot = normalizedCategoryIDSnapshot
            self.brandSnapshot = brandSnapshot
            self.storageKindRaw = storageKind.rawValue
            self.storageUnitNameSnapshot = storageUnitNameSnapshot
            self.compartmentNameSnapshot = compartmentNameSnapshot
            self.addedAtSnapshot = addedAtSnapshot
            self.printedDateSnapshot = printedDateSnapshot
            self.printedDateKindRawSnapshot = printedDateKind?.rawValue
            self.recommendationDateSnapshot = recommendationDateSnapshot
            self.recommendationBasisRawSnapshot = recommendationBasis.rawValue
            self.openedAtSnapshot = openedAtSnapshot
            self.frozenAtSnapshot = frozenAtSnapshot
            self.manualRecommendationDateSnapshot = manualRecommendationDateSnapshot
            self.removedAt = removedAt
            self.removalReasonRaw = removalReason.rawValue
            self.quantityKindRawSnapshot = quantityKind?.rawValue
            self.quantityValueSnapshot = quantityValueSnapshot
            self.wasPastRecommendation = wasPastRecommendation
            self.undoToken = undoToken
        }

        var storageKind: StorageKind {
            get { StorageKind(rawValue: storageKindRaw) ?? .fridge }
            set { storageKindRaw = newValue.rawValue }
        }

        var removalReason: RemovalReason {
            get { RemovalReason(rawValue: removalReasonRaw) ?? .used }
            set { removalReasonRaw = newValue.rawValue }
        }

        var printedDateKind: PrintedDateKind? {
            get { printedDateKindRawSnapshot.flatMap(PrintedDateKind.init(rawValue:)) }
            set { printedDateKindRawSnapshot = newValue?.rawValue }
        }

        var recommendationBasis: RecommendationBasis {
            get { RecommendationBasis(rawValue: recommendationBasisRawSnapshot) ?? .requiresReview }
            set { recommendationBasisRawSnapshot = newValue.rawValue }
        }

        var quantityKind: QuantityKind? {
            get { quantityKindRawSnapshot.flatMap(QuantityKind.init(rawValue:)) }
            set { quantityKindRawSnapshot = newValue?.rawValue }
        }
    }

    @Model
    final class BarcodeCacheEntryRecord {
        var barcode: String
        var genericName: String
        var normalizedCategoryID: String
        var brand: String?
        var packageAmountText: String?
        var thumbnailURLString: String?
        var sourceRaw: String
        var isUserCorrected: Bool
        var createdAt: Date
        var lastUsedAt: Date
        var lastFetchedAt: Date?

        init(
            barcode: String,
            genericName: String,
            normalizedCategoryID: String = "unknown",
            brand: String? = nil,
            packageAmountText: String? = nil,
            thumbnailURLString: String? = nil,
            sourceRaw: String = "manual",
            isUserCorrected: Bool = false,
            createdAt: Date = Date(),
            lastUsedAt: Date = Date(),
            lastFetchedAt: Date? = nil
        ) {
            self.barcode = barcode
            self.genericName = genericName
            self.normalizedCategoryID = normalizedCategoryID
            self.brand = brand
            self.packageAmountText = packageAmountText
            self.thumbnailURLString = thumbnailURLString
            self.sourceRaw = sourceRaw
            self.isUserCorrected = isUserCorrected
            self.createdAt = createdAt
            self.lastUsedAt = lastUsedAt
            self.lastFetchedAt = lastFetchedAt
        }
    }
}

enum UndoMigrationCandidatePlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        // This is the real shipped schema, not a reconstruction of V1.
        [UseSchemaV1.self, UndoMigrationCandidateV2.self]
    }

    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: UseSchemaV1.self, toVersion: UndoMigrationCandidateV2.self)]
    }
}
