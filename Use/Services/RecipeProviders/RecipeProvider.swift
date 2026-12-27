//
//  RecipeProvider.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Replaceable recipe source. The beta ships bundled and mock content only;
/// this seam is where a future network or AI provider would sit
/// (`docs/ARCHITECTURE.md` section 12).
///
/// Contract for any future remote implementation:
/// - The request payload may contain only normalized ingredient names,
///   unknown-quantity state, urgent-priority markers, serving count, and
///   dietary constraints (`docs/PRIVACY.md` section 3).
/// - It must never send inventory identifiers, storage coordinates, notes,
///   barcodes, or full history.
/// - Responses must decode into a strict DTO and be validated before any
///   `Recipe` is created; invalid fields reject the whole payload.
/// - Providers are read-only: they must never mutate inventory.
/// - No production API key may be bundled. A public service requires a
///   protected proxy with quotas (PRD-REC-006).
protocol RecipeProvider: Sendable {
    func fetchRecipes() async throws -> [Recipe]
}

/// A provider that always fails, used to exercise the graceful failure path.
struct FailingRecipeProvider: RecipeProvider {
    struct Unavailable: LocalizedError {
        var errorDescription: String? { "Recipe content is currently unavailable." }
    }

    func fetchRecipes() async throws -> [Recipe] {
        throw Unavailable()
    }
}