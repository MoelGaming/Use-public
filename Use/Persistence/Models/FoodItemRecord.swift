//
//  FoodItemRecord.swift
//  Use
//
//  Created by Use project contributors on 04/08/2026.
//

import Foundation
import SwiftData

/// An active food item. Date kinds remain distinct; the original printed date
/// survives opening. See `docs/DATA_MODEL.md` section 6.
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


extension FoodItemRecord {
    static func nextPlacementOrder(in unit: StorageUnitRecord, compartment: CompartmentRecord?) throws -> Double {
        let siblings = unit.items.filter { $0.compartment?.id == compartment?.id }
        return try PlacementOrder.next(after: siblings.map(\.placementOrder))
    }

    static func placementPrecedes(_ lhs: FoodItemRecord, _ rhs: FoodItemRecord) -> Bool {
        PlacementOrder.precedes(
            order: lhs.placementOrder, addedAt: lhs.addedAt, id: lhs.id,
            order: rhs.placementOrder, addedAt: rhs.addedAt, id: rhs.id
        )
    }
}
