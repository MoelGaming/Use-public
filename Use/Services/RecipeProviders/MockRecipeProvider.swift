//
//  MockRecipeProvider.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Deterministic curated recipes for previews and tests. Never touches the
/// network; content mirrors a subset of the bundled recipes.
struct MockRecipeProvider: RecipeProvider {
    func fetchRecipes() async throws -> [Recipe] {
        MockRecipeCatalog.recipes
    }
}

enum MockRecipeCatalog {

    static let recipes: [Recipe] = [
        Recipe(
            id: "mock-scrambled-eggs",
            title: "Scrambled eggs",
            summary: "A quick breakfast from eggs and butter.",
            servings: 1,
            ingredients: [
                ingredient("egg", "Eggs", kind: .count, value: 2),
                ingredient("butter", "Butter", kind: .mass, value: 10, unit: "g"),
                ingredient("salt", "Salt", amount: nil),
            ],
            steps: ["Whisk the eggs.", "Melt the butter.", "Scramble and season."]
        ),
        Recipe(
            id: "mock-tomato-pasta",
            title: "Tomato pasta",
            summary: "Simple pasta with a tomato pan sauce.",
            servings: 2,
            ingredients: [
                ingredient("pasta", "Pasta", kind: .mass, value: 200, unit: "g"),
                ingredient("tomato", "Tomatoes", kind: .count, value: 4),
                ingredient("onion", "Onion", kind: .count, value: 1),
                ingredient("garlic", "Garlic", kind: .count, value: 1),
                ingredient("olive oil", "Olive oil", kind: .volume, value: 2, unit: "tbsp"),
            ],
            steps: ["Boil the pasta.", "Cook the sauce.", "Combine and serve."]
        ),
    ]

    private static func ingredient(
        _ key: String,
        _ name: String,
        kind: QuantityKind? = nil,
        value: Double = 0,
        unit: String? = nil,
        amount: RecipeAmount? = nil
    ) -> RecipeIngredient {
        RecipeIngredient(
            canonicalKey: key,
            name: name,
            amount: amount ?? kind.map { RecipeAmount(kind: $0, value: value, unit: unit) }
        )
    }
}