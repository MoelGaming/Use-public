//
//  FoodHistoryEventRecord.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// Durable removal snapshot. Has no required relationship to the deleted
/// active item. See `docs/DATA_MODEL.md` section 7.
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
