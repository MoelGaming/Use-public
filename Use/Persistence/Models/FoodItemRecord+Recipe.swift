//
//  FoodItemRecord+Recipe.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

extension FoodItemRecord {
    /// Maps the persisted record to the pure matching input. Unknown quantity
    /// stays `nil` (never zero), and only recommendation metadata is passed —
    /// no location or history ever travels into matching (PRD-REC-005).
    var recipeInput: InventoryItemInput {
        InventoryItemInput(
            id: id,
            name: genericName,
            quantity: recipeQuantity,
            remainingFraction: remainingFraction,
            recommendation: storedRecommendation
        )
    }

    private var recipeQuantity: ItemQuantity? {
        guard let kind = quantityKind, let value = quantityValue, value > 0 else { return nil }
        return ItemQuantity(kind: kind, value: value, unit: quantityUnitRaw)
    }
}