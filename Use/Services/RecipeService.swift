//
//  RecipeService.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Composes a recipe provider with pure matching. The provider stays
/// read-only; nothing here can mutate inventory (PRD-REC-005).
@MainActor
final class RecipeService {
    private let provider: any RecipeProvider
    private var cachedRecipes: [Recipe]?

    init(provider: any RecipeProvider) {
        self.provider = provider
    }

    /// Loads recipes once per launch and caches them. A provider failure
    /// throws so the Meals tab can show a graceful unavailable state; the
    /// cache is not poisoned by a failed load.
    func fetchRecipes() async throws -> [Recipe] {
        if let cachedRecipes { return cachedRecipes }
        let recipes = try await provider.fetchRecipes()
        cachedRecipes = recipes
        return recipes
    }
}