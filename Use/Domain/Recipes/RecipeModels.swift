//
//  RecipeModels.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// The amount an ingredient requires in a recipe. `nil` means "needed in some
/// amount": presence satisfies the ingredient and the quantity is not part of
/// the match (PRD-REC-003). Values stay deterministic `Decimal`s so matching
/// is unit testable.
struct RecipeAmount: Hashable, Sendable {
    var kind: QuantityKind
    var value: Decimal
    var unit: String?

    init(kind: QuantityKind, value: Decimal, unit: String? = nil) {
        self.kind = kind
        self.value = value
        self.unit = unit
    }

    init(kind: QuantityKind, value: Double, unit: String? = nil) {
        self.init(
            kind: kind,
            value: Decimal(string: String(value)) ?? .zero,
            unit: unit
        )
    }

    /// "200 g", "3", or "1 dl". Nil amounts render nothing; the UI falls back
    /// to plain presence.
    var displayText: String? {
        var text = DecimalFormatter.string(from: value)
        if let unit, !unit.isEmpty {
            text += " \(unit)"
        }
        return text
    }
}

/// One line item of a recipe. `canonicalKey` is the stable matching identity
/// registered in `IngredientNormalizer`; `name` is the human-readable line the
/// user sees on cards and the detail sheet.
struct RecipeIngredient: Identifiable, Hashable, Sendable {
    /// Stable within a recipe: the canonical key is unique per recipe because
    /// bundled content is validated against duplicates.
    var id: String { canonicalKey }

    let canonicalKey: String
    let name: String
    let amount: RecipeAmount?
}

/// A structured recipe returned by a `RecipeProvider`. Curated content is
/// authored directly on canonical keys; providers never expose inventory data.
struct Recipe: Identifiable, Hashable, Sendable {
    /// Stable content identifier (string UUID or slug), not a database ID.
    let id: String
    let title: String
    let summary: String?
    let servings: Int
    /// Optional bundled asset name. Remote imagery is a later milestone; a
    /// missing image must never make the recipe unusable (DESIGN_SYSTEM §11).
    let imageAsset: String?
    let ingredients: [RecipeIngredient]
    let steps: [String]

    init(
        id: String,
        title: String,
        summary: String? = nil,
        servings: Int = 2,
        imageAsset: String? = nil,
        ingredients: [RecipeIngredient],
        steps: [String] = []
    ) {
        self.id = id
        self.title = title
        self.summary = summary
        self.servings = servings
        self.imageAsset = imageAsset
        self.ingredients = ingredients
        self.steps = steps
    }
}