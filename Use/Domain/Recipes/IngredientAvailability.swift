//
//  IngredientAvailability.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// A pure input for recipe matching, mapped from a persisted record so the
/// matcher stays free of SwiftData. See `docs/ARCHITECTURE.md` section 12.
struct InventoryItemInput: Equatable, Sendable {
    let id: UUID
    let name: String
    let quantity: ItemQuantity?
    /// Fraction of the package considered still usable for cooking (nil = all).
    let remainingFraction: Decimal?
    let recommendation: StoredRecommendation
}

/// How well inventory covers one recipe ingredient. Unknown quantities are a
/// first-class state (PRD-QTY-003): matching never claims "enough" for an
/// item whose quantity was never recorded.
enum IngredientAvailability: Equatable, Sendable {
    /// Enough is present (or the recipe needs no specific amount).
    case satisfied
    /// The ingredient is present but its quantity cannot be confirmed —
    /// wording stays cautious instead of claiming sufficiency.
    case uncertainQuantity
    /// Present but confirmed insufficient for the recipe.
    case insufficient
    /// Nothing usable matches this ingredient.
    case missing
}

/// The outcome of matching one recipe ingredient against inventory.
struct MatchedIngredient: Identifiable, Equatable, Sendable {
    var id: String { ingredient.canonicalKey }

    let ingredient: RecipeIngredient
    let availability: IngredientAvailability
    /// Names of the inventory items contributing to this ingredient.
    let matchedItemNames: [String]
    /// True when a matched item currently needs attention (past, due today,
    /// or use soon) — the urgency signal used for ranking.
    let usesUrgentItem: Bool
    /// Earliest recommendation date across the urgent matched items.
    let urgentItemDate: Date?
}

/// The full matching analysis for one recipe against current inventory.
struct RecipeAnalysis: Equatable, Sendable {
    let recipe: Recipe
    let ingredientMatches: [MatchedIngredient]

    /// Ingredients that can be covered as-is: satisfied or uncertain.
    var presentCount: Int {
        ingredientMatches.filter {
            $0.availability == .satisfied || $0.availability == .uncertainQuantity
        }.count
    }

    var uncertainCount: Int {
        ingredientMatches.filter { $0.availability == .uncertainQuantity }.count
    }

    var insufficientCount: Int {
        ingredientMatches.filter { $0.availability == .insufficient }.count
    }

    var missingCount: Int {
        ingredientMatches.filter { $0.availability == .missing }.count
    }

    var totalIngredientCount: Int { ingredientMatches.count }

    /// Count of ingredients whose matched item is urgent today. The primary
    /// ranking signal: recipes using soon-expiring food rank above others.
    var urgentIngredientCount: Int {
        ingredientMatches.filter { $0.usesUrgentItem }.count
    }

    /// Earliest urgent item date, used as a tie-break.
    var earliestUrgentDate: Date? {
        ingredientMatches.compactMap { $0.urgentItemDate }.min()
    }

    /// True when nothing blocks the recipe right now: no confirmed
    /// insufficiency and no missing ingredient.
    var canMakeNow: Bool {
        insufficientCount == 0 && missingCount == 0 && !ingredientMatches.isEmpty
    }

    /// True when at least one ingredient is present (satisfied or uncertain).
    var hasAnyConnection: Bool { presentCount > 0 }
}

/// Deterministic quantity comparison between an inventory item and a recipe
/// requirement. Unknown units, cross-kind values, or missing amounts never claim
/// sufficiency; they resolve to "uncertain" so wording stays cautious.
enum QuantityCompat {

    enum CompatibleStatus: Equatable, Sendable {
        case satisfied
        case uncertainQuantity
        case insufficient
    }

    static func status(
        itemQuantity: ItemQuantity?,
        itemRemainingFraction: Decimal?,
        requiredAmount: RecipeAmount?
    ) -> CompatibleStatus {
        // A confirmed empty package never contributes ingredients.
        if itemRemainingFraction == 0 { return .insufficient }
        if let fraction = itemRemainingFraction,
           fraction.isNaN || fraction < 0 || fraction > 1 { return .uncertainQuantity }
        // A recipe that lists no amount is satisfied by presence alone.
        guard let required = requiredAmount else { return .satisfied }

        guard let quantity = itemQuantity, quantity.value > 0 else { return .uncertainQuantity }

        guard let effective = effectiveRemaining(quantity, remainingFraction: itemRemainingFraction) else {
            return .uncertainQuantity
        }

        let requiredValue = required.value
        guard requiredValue > 0 else { return .satisfied }

        let difference = comparableDifference(
            itemKind: quantity.kind,
            itemUnit: quantity.unit,
            requiredKind: required.kind,
            requiredUnit: required.unit,
            itemValue: effective,
            requiredValue: requiredValue
        )

        guard let difference else { return .uncertainQuantity }

        return difference >= 0 ? .satisfied : .insufficient
    }

    /// True when both amounts can be compared: same kind, and the units are
    /// equal, both absent, or a documented conversion pair (g/kg, ml/l/dl/cl).
    private static func comparableDifference(
        itemKind: QuantityKind,
        itemUnit: String?,
        requiredKind: QuantityKind,
        requiredUnit: String?,
        itemValue: Decimal,
        requiredValue: Decimal
    ) -> Decimal? {
        guard itemKind == requiredKind else { return nil }

        let itemUnitNormalized = normalized(itemUnit)
        let requiredUnitNormalized = normalized(requiredUnit)

        if itemUnitNormalized == requiredUnitNormalized {
            return itemValue - requiredValue
        }

        if itemUnitNormalized == nil && requiredUnitNormalized == nil {
            return itemValue - requiredValue
        }

        if itemKind == .mass,
           let itemGrams = massUnits(itemUnitNormalized),
           let requiredGrams = massUnits(requiredUnitNormalized) {
            return (itemValue * itemGrams) - (requiredValue * requiredGrams)
        }

        if itemKind == .volume,
           let itemML = volumeFactor(itemUnitNormalized),
           let requiredML = volumeFactor(requiredUnitNormalized) {
            return (itemValue * itemML) - (requiredValue * requiredML)
        }

        return nil
    }

    /// Applies the remaining-fraction to the recorded quantity when present.
    private static func effectiveRemaining(
        _ quantity: ItemQuantity,
        remainingFraction: Decimal?
    ) -> Decimal? {
        guard let remainingFraction else { return quantity.value }
        guard !remainingFraction.isNaN, remainingFraction >= 0, remainingFraction <= 1 else { return nil }
        return quantity.value * remainingFraction
    }

    private static func normalized(_ unit: String?) -> String? {
        guard let unit else { return nil }
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func massUnits(_ unit: String?) -> Decimal? {
        guard let unit else { return nil }
        switch unit {
        case "g", "gram", "grams": return 1
        case "kg", "kilo", "kilogram", "kilograms": return 1000
        default: return nil
        }
    }

    private static func volumeFactor(_ unit: String?) -> Decimal? {
        guard let unit else { return nil }
        switch unit {
        case "ml", "milliliter", "millilitre": return 1
        case "l", "liter", "litre": return 1000
        case "dl", "deciliter", "decilitre": return 100
        case "cl", "centiliter", "centilitre": return 10
        default: return nil
        }
    }
}