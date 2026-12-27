import Foundation

extension GroceryAddReceipt {
    /// Any change to a record, not just a user-visible timestamp, invalidates
    /// the in-memory undo receipt. No new persisted fields are introduced.
    init?(record: FoodItemRecord) {
        guard let unitID = record.storageUnit?.id else { return nil }
        self.init(
            itemID: record.id,
            name: record.genericName,
            destination: GroceryDestination(unitID: unitID, compartmentID: record.compartment?.id),
            addedAt: record.addedAt,
            modifiedAt: record.modifiedAt,
            fields: [
                .text(record.normalizedCategoryID), .text(record.brand), .text(record.barcode),
                .text(record.iconID), .rank(record.placementOrder), .date(record.frozenAt),
                .date(record.printedDate), .text(record.printedDateKindRaw), .date(record.openedAt),
                .date(record.manualRecommendationDate), .date(record.computedRecommendationDate),
                .text(record.recommendationBasisRaw), .text(record.recommendationClassificationRaw),
                .text(record.recommendationConfidenceRaw), .integer(record.calculationVersion),
                .text(record.ruleID), .boolean(record.needsReview), .text(record.quantityKindRaw),
                .decimal(record.quantityValue), .text(record.quantityUnitRaw),
                .decimal(record.remainingFraction), .text(record.packageAmountText),
                .text(record.notes), .text(record.sourceProductName),
            ]
        )
    }
}
