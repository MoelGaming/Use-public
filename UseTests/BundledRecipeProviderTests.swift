//
//  BundledRecipeProviderTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Curated recipe content loading and strict validation, plus provider-failure
/// handling (PRD-REC-004/005, TEST_PLAN "provider unavailable").
@MainActor
struct BundledRecipeProviderTests {

    @Test func bundledLibraryLoadsAndValidates() async throws {
        let recipes = try await BundledRecipeProvider(bundle: .main).fetchRecipes()

        #expect(!recipes.isEmpty)
        #expect(Set(recipes.map(\.id)).count == recipes.count, "Recipe ids must be unique")
        #expect(recipes.allSatisfy { !$0.title.isEmpty })
        #expect(recipes.allSatisfy { !$0.ingredients.isEmpty })
        #expect(recipes.allSatisfy { $0.servings > 0 })

        // Every canonical key in the shipped content must be registered.
        for recipe in recipes {
            for ingredient in recipe.ingredients {
                #expect(
                    IngredientNormalizer.isRegistered(ingredient.canonicalKey),
                    "\(recipe.title) uses unregistered key \(ingredient.canonicalKey)"
                )
            }
        }
    }

    @Test func malformedContentIsRejected() async throws {
        let json = """
        {
          "recipeVersion": "t",
          "recipes": [
            {
              "id": "r1",
              "title": "Broken",
              "ingredients": [
                { "key": "not-a-real-key", "name": "X", "kind": "count", "value": 1 }
              ]
            }
          ]
        }
        """

        let provider = try provider(from: json)
        await #expect(throws: UseError.self) {
            _ = try await provider.fetchRecipes()
        }
    }

    @Test func duplicateIngredientKeysAreRejected() async throws {
        let json = """
        {
          "recipeVersion": "t",
          "recipes": [
            {
              "id": "r1",
              "title": "Dup",
              "ingredients": [
                { "key": "milk", "name": "Milk", "kind": "count", "value": 1 },
                { "key": "milk", "name": "Milk again", "kind": "count", "value": 2 }
              ]
            }
          ]
        }
        """

        let provider = try provider(from: json)
        await #expect(throws: UseError.self) {
            _ = try await provider.fetchRecipes()
        }
    }

    @Test func invalidAmountsAreRejected() async throws {
        let json = """
        {
          "recipeVersion": "t",
          "recipes": [
            {
              "id": "r1",
              "title": "Zero amount",
              "ingredients": [
                { "key": "milk", "name": "Milk", "kind": "count", "value": 0 }
              ]
            }
          ]
        }
        """

        let provider = try provider(from: json)
        await #expect(throws: UseError.self) {
            _ = try await provider.fetchRecipes()
        }
    }

    @Test func validatingDuplicateRecipeIDsIsRejected() async throws {
        let json = """
        {
          "recipeVersion": "t",
          "recipes": [
            { "id": "same", "title": "One", "ingredients": [ { "key": "milk", "name": "Milk" } ] },
            { "id": "same", "title": "Two", "ingredients": [ { "key": "egg", "name": "Eggs" } ] }
          ]
        }
        """

        let provider = try provider(from: json)
        await #expect(throws: UseError.self) {
            _ = try await provider.fetchRecipes()
        }
    }

    @Test func failingProviderThrowsForGracefulHandling() async {
        let provider = FailingRecipeProvider()
        await #expect(throws: (any Error).self) {
            _ = try await provider.fetchRecipes()
        }
    }

    // MARK: Helpers

    /// Writes JSON to a temporary bundle directory so the real decode +
    /// validation path is exercised without network access.
    private func provider(from json: String) throws -> (any RecipeProvider) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("UseRecipeTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: directory.appendingPathComponent("curated_recipes.json"))
        return BundledRecipeProvider(bundle: Bundle(url: directory)!)
    }
}