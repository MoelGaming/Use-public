//
//  RecipeMatcher.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// The two recipe surfaces from `PRD-REC-001`.
enum MatchSection: Equatable, Sendable {
    /// Every ingredient is present and no quantity is confirmed insufficient.
    case makeNow
    /// At least one ingredient is present, but others are blocked.
    case almostPossible
    /// No usable connection to current inventory; not shown at all.
    case unrelated
}

/// Pure local matching and ranking (PRD-REC-001/002). No SwiftData, no
/// SwiftUI, no network: deterministic and unit testable offline.
enum RecipeMatcher {

    /// Analyzes one recipe against the current inventory. Writes nothing and
    /// never references storage locations or history (PRD-REC-005).
    static func analysis(
        recipe: Recipe,
        items: [InventoryItemInput],
        now: Date,
        calendar: Calendar
    ) -> RecipeAnalysis {
        analyses(recipes: [recipe], items: items, now: now, calendar: calendar)[0]
    }

    /// Build the canonical index once for a whole catalogue, not once for
    /// every recipe ingredient. Explicit zero-remaining packages are absent.
    static func analyses(
        recipes: [Recipe], items: [InventoryItemInput], now: Date, calendar: Calendar
    ) -> [RecipeAnalysis] {
        var index: [String: [IndexedItem]] = [:]
        for item in items where item.remainingFraction != 0 {
            if let key = IngredientNormalizer.canonicalKey(for: item.name) {
                index[key, default: []].append(IndexedItem(input: item, urgent: isUrgent(item, now: now, calendar: calendar)))
            }
        }
        return recipes.map { recipe in
            let matches = recipe.ingredients.map { ingredient in
                match(ingredient: ingredient, candidate: index[ingredient.canonicalKey] ?? [])
            }
            return RecipeAnalysis(recipe: recipe, ingredientMatches: matches)
        }
    }

    static func section(for analysis: RecipeAnalysis) -> MatchSection {
        if analysis.canMakeNow { return .makeNow }
        if analysis.hasAnyConnection { return .almostPossible }
        return .unrelated
    }

    // MARK: Ranking

    /// Recipes the user can make straight away, most urgent first.
    static func rankMakeNow(
        _ analyses: [RecipeAnalysis],
        recentlySuggested: Set<String> = []
    ) -> [RecipeAnalysis] {
        analyses
            .filter { section(for: $0) == .makeNow }
            .sorted { a, b in
                compare(a, b, recentlySuggested: recentlySuggested, makeNowSection: true)
            }
    }

    /// Almost-possible recipes, closest to complete first with urgency still
    /// acting as the primary signal.
    static func rankAlmostPossible(
        _ analyses: [RecipeAnalysis],
        recentlySuggested: Set<String> = []
    ) -> [RecipeAnalysis] {
        analyses
            .filter { section(for: $0) == .almostPossible }
            .sorted { a, b in
                compare(a, b, recentlySuggested: recentlySuggested, makeNowSection: false)
            }
    }

    /// Deterministic ordering inside each section:
    ///
    /// 1. More urgent ingredients first (PRD-REC-002). Using soon-expiring
    ///    food is the highest-value signal.
    /// 2. Earliest urgent date, so the most time-critical match wins ties.
    /// 3. Section-specific closeness: Make Now favours fewer uncertainties;
    ///    Almost Possible favours more present ingredients.
    /// 4. Recency penalty: recipes just suggested drop behind equally good
    ///    new ones (TEST_PLAN "recently suggested penalty").
    /// 5. Stable title tie-break for fully deterministic output.
    private static func compare(
        _ a: RecipeAnalysis,
        _ b: RecipeAnalysis,
        recentlySuggested: Set<String>,
        makeNowSection: Bool
    ) -> Bool {
        // 1. Urgency first (PRD-REC-002).
        if a.urgentIngredientCount != b.urgentIngredientCount {
            return a.urgentIngredientCount > b.urgentIngredientCount
        }

        // 2. Earliest urgent date.
        let dateA = a.earliestUrgentDate ?? .distantFuture
        let dateB = b.earliestUrgentDate ?? .distantFuture
        if dateA != dateB { return dateA < dateB }

        // 3. Section-specific closeness.
        if makeNowSection {
            if a.uncertainCount != b.uncertainCount {
                return a.uncertainCount < b.uncertainCount
            }
        } else {
            if a.presentCount != b.presentCount { return a.presentCount > b.presentCount }
            if a.missingCount != b.missingCount { return a.missingCount < b.missingCount }
        }

        // 4. Recently-suggested penalty (bounded local preference).
        let recentA = recentlySuggested.contains(a.recipe.id)
        let recentB = recentlySuggested.contains(b.recipe.id)
        if recentA != recentB { return !recentA }

        // 5. Deterministic title tie-break. `caseInsensitiveCompare` keeps the
        //    order independent of the user's locale (e.g. Danish collation
        //    treats "Aa" as "Å", which would reorder recipes at random).
        let title = a.recipe.title.caseInsensitiveCompare(b.recipe.title)
        if title != .orderedSame { return title == .orderedAscending }
        return a.recipe.id < b.recipe.id
    }

    // MARK: Ingredient matching

    private struct IndexedItem {
        let input: InventoryItemInput
        let urgent: Bool
    }

    private static func match(
        ingredient: RecipeIngredient,
        candidate: [IndexedItem]
    ) -> MatchedIngredient {
        guard !candidate.isEmpty else {
            return MatchedIngredient(
                ingredient: ingredient,
                availability: .missing,
                matchedItemNames: [],
                usesUrgentItem: false,
                urgentItemDate: nil
            )
        }

        let urgent = candidate.filter(\.urgent)
        let urgentDate = urgent.compactMap { $0.input.recommendation.date }.min()
        let matchingItems = candidate.map(\.input)

        return MatchedIngredient(
            ingredient: ingredient,
            availability: availability(for: ingredient, items: matchingItems),
            matchedItemNames: matchingItems.map(\.name),
            usesUrgentItem: !urgent.isEmpty,
            urgentItemDate: urgentDate
        )
    }

    /// Decides availability for one ingredient given all matching inventory
    /// items. Verification rules keep wording cautious (PRD-QTY-003):
    ///
    /// - Recipe amount nil → presence satisfies (or is uncertain when the
    ///   item itself has no recorded quantity).
    /// - A definitely-sufficient item wins outright.
    /// - Otherwise convertible items are summed in a common base unit; a
    ///   total that covers the requirement is satisfied.
    /// - Any unquantified or incomparable item forces `.uncertainQuantity`,
    ///   never insufficiency — that item may still cover the gap.
    /// - Only when every candidate is fully quantified and the total falls
    ///   short do we claim confirmed insufficiency.
    private static func availability(
        for ingredient: RecipeIngredient,
        items: [InventoryItemInput]
    ) -> IngredientAvailability {
        guard let required = ingredient.amount else {
            // The recipe needs the ingredient in some amount; unquantified
            // recipe lines are satisfied by plain presence.
            return .satisfied
        }

        // A single fully-sufficient item short-circuits aggregation.
        if items.contains(where: {
            QuantityCompat.status(
                itemQuantity: $0.quantity,
                itemRemainingFraction: $0.remainingFraction,
                requiredAmount: required
            ) == .satisfied
        }) {
            return .satisfied
        }

        var total = Decimal.zero
        var allQuantified = true

        for item in items {
            guard let quantity = item.quantity else {
                allQuantified = false
                continue
            }
            guard let base = baseAmount(
                quantity: quantity,
                remainingFraction: item.remainingFraction,
                matching: required
            ) else {
                allQuantified = false
                continue
            }
            total += base
        }

        // Each contribution is already represented in the recipe's unit;
        // converting only the requirement once more would double-scale kg/l.
        if total >= required.value { return .satisfied }
        return allQuantified ? .insufficient : .uncertainQuantity
    }

    /// Converts an item quantity to the recipe's actual unit (kg, g, l, ml,
    /// etc.). Nil means the
    /// pair cannot be compared and the verdict must stay uncertain.
    private static func baseAmount(
        quantity: ItemQuantity,
        remainingFraction: Decimal?,
        matching required: RecipeAmount
    ) -> Decimal? {
        guard quantity.kind == required.kind, quantity.value > 0,
              let value = effective(quantity.value, remainingFraction: remainingFraction) else { return nil }

        let itemUnit = normalized(quantity.unit)
        let requiredUnit = normalized(required.unit)

        if itemUnit == requiredUnit || (itemUnit == nil && requiredUnit == nil) {
            return value
        }

        switch quantity.kind {
        case .mass:
            guard let itemFactor = massFactor(itemUnit),
                  let requiredFactor = massFactor(requiredUnit) else { return nil }
            return value * itemFactor / requiredFactor
        case .volume:
            guard let itemFactor = volumeFactor(itemUnit),
                  let requiredFactor = volumeFactor(requiredUnit) else { return nil }
            return value * itemFactor / requiredFactor
        case .count, .fraction:
            return nil
        }
    }

    /// Freshness states that make a matched item "urgent" for ranking.
    /// Review-needed items are excluded: there is no date to cook against.
    private static func isUrgent(_ input: InventoryItemInput, now: Date, calendar: Calendar) -> Bool {
        let projection = FreshnessProjector.project(input.recommendation, now: now, calendar: calendar)
        switch projection.state {
        case .pastRecommendation, .dueToday, .useSoon: return true
        case .fresh, .requiresReview: return false
        }
    }

    private static func effective(_ value: Decimal, remainingFraction: Decimal?) -> Decimal? {
        guard !value.isNaN else { return nil }
        guard let remainingFraction else { return value }
        guard !remainingFraction.isNaN, remainingFraction >= 0, remainingFraction <= 1 else { return nil }
        return value * remainingFraction
    }

    private static func normalized(_ unit: String?) -> String? {
        guard let unit else { return nil }
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func massFactor(_ unit: String?) -> Decimal? {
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