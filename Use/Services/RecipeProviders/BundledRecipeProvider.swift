//
//  BundledRecipeProvider.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Loads the curated recipe library bundled with the app. Content is authored
/// directly on canonical keys so matching works offline (PRD-REC-004).
///
/// The whole payload is validated before any `Recipe` is constructed: an
/// unknown canonical key, a duplicate ingredient, an invalid amount, or a
/// structurally broken file throws `UseError.recipeUnavailable` so the Meals
/// tab shows a graceful error instead of partial suggestions.
struct BundledRecipeProvider: RecipeProvider {
    let bundle: Bundle
    let fileName: String

    init(bundle: Bundle = .main, fileName: String = "curated_recipes") {
        self.bundle = bundle
        self.fileName = fileName
    }

    func fetchRecipes() async throws -> [Recipe] {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw UseError.recipeUnavailable("Recipe content file \(fileName).json is missing from the bundle.")
        }
        do {
            let data = try Data(contentsOf: url)
            let bundle = try JSONDecoder().decode(RecipeBundleDTO.self, from: data)
            return try Self.validate(bundle)
        } catch let error as UseError {
            throw error
        } catch {
            throw UseError.recipeUnavailable("Recipe content could not be read: \(error.localizedDescription)")
        }
    }

    // MARK: Validation

    private static func validate(_ bundle: RecipeBundleDTO) throws -> [Recipe] {
        guard !bundle.recipeVersion.isEmpty else {
            throw UseError.recipeUnavailable("Recipe content has no version.")
        }
        guard !bundle.recipes.isEmpty else {
            throw UseError.recipeUnavailable("Recipe content contains no recipes.")
        }

        var seenIDs: Set<String> = []
        return try bundle.recipes.map { recipe in
            let id = try validated(recipe.id, required: "recipe id")
            guard seenIDs.insert(id).inserted else {
                throw UseError.recipeUnavailable("Duplicate recipe id \"\(id)\".")
            }

            let title = try validated(recipe.title, required: "recipe title")
            let servings = max(1, recipe.servings ?? 2)

            guard !recipe.ingredients.isEmpty else {
                throw UseError.recipeUnavailable("Recipe \"\(title)\" has no ingredients.")
            }

            var seenKeys: Set<String> = []
            let ingredients: [RecipeIngredient] = try recipe.ingredients.map { dto in
                guard IngredientNormalizer.isRegistered(dto.key) else {
                    throw UseError.recipeUnavailable(
                        "Recipe \"\(title)\" uses unregistered ingredient key \"\(dto.key)\"."
                    )
                }
                guard seenKeys.insert(dto.key).inserted else {
                    throw UseError.recipeUnavailable(
                        "Recipe \"\(title)\" lists \"\(dto.key)\" more than once."
                    )
                }
                let name = try validated(dto.name, required: "ingredient name")
                return RecipeIngredient(
                    canonicalKey: dto.key,
                    name: name,
                    amount: try amount(from: dto, recipeTitle: title)
                )
            }

            return Recipe(
                id: id,
                title: title,
                summary: recipe.summary,
                servings: servings,
                imageAsset: recipe.imageAsset?.trimmingCharacters(in: .whitespacesAndNewlines),
                ingredients: ingredients,
                steps: recipe.steps ?? []
            )
        }
    }

    private static func amount(
        from dto: IngredientDTO,
        recipeTitle: String
    ) throws -> RecipeAmount? {
        guard
            let kindRaw = dto.kind,
            let kind = QuantityKind(rawValue: kindRaw)
        else {
            guard dto.kind == nil && dto.value == nil && dto.unit == nil else {
                throw UseError.recipeUnavailable(
                    "Recipe \"\(recipeTitle)\" has an unsupported quantity kind \"\(dto.kind ?? "nil")\"."
                )
            }
            return nil
        }
        guard let value = dto.value, value > 0 else {
            throw UseError.recipeUnavailable(
                "Recipe \"\(recipeTitle)\" has an invalid amount for \"\(dto.key)\"."
            )
        }
        return RecipeAmount(kind: kind, value: value, unit: dto.unit)
    }

    private static func validated(_ value: String?, required: String) throws -> String {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw UseError.recipeUnavailable("A \(required) is missing from the recipe content.")
        }
        return trimmed
    }
}

// MARK: - Strict DTOs

/// Bundle document. Strict decoding: unknown fields are dropped, but every
/// field the app relies on is required by type (`ingredients` arrays are
/// non-optional so a malformed file fails loudly).
private struct RecipeBundleDTO: Decodable {
    let recipeVersion: String
    let recipes: [RecipeDTO]
}

private struct RecipeDTO: Decodable {
    let id: String
    let title: String
    let summary: String?
    let servings: Int?
    let imageAsset: String?
    let steps: [String]?
    let ingredients: [IngredientDTO]
}

private struct IngredientDTO: Decodable {
    let key: String
    let name: String
    let kind: String?
    let value: Double?
    let unit: String?
}