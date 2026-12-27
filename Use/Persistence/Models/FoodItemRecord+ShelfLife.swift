//
//  FoodItemRecord+ShelfLife.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

extension FoodItemRecord {
    /// The persisted recommendation fields used by the freshness projection.
    var storedRecommendation: StoredRecommendation {
        StoredRecommendation(
            date: computedRecommendationDate,
            basis: recommendationBasis,
            classification: recommendationClassification,
            needsReview: needsReview
        )
    }

    /// Builds a deterministic engine input from the persisted fields.
    /// The printed date is passed through untouched.
    func shelfLifeInput(
        ruleset: ShelfLifeRuleset,
        now: Date,
        calendar: Calendar
    ) -> ShelfLifeInput {
        ShelfLifeInput(
            categoryID: normalizedCategoryID,
            storageKind: storageUnit?.kind ?? .fridge,
            addedAt: addedAt,
            frozenAt: frozenAt,
            printedDate: printedDate,
            printedDateKind: printedDateKind,
            openedAt: openedAt,
            manualRecommendationDate: manualRecommendationDate,
            ruleset: ruleset,
            now: now,
            calendar: calendar
        )
    }
}