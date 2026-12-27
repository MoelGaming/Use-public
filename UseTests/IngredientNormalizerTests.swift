//
//  IngredientNormalizerTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Canonical ingredient normalization from free-text inventory names
/// (PRD-REC-001). Matching must be deterministic across case, accents, and
/// the EN/DA aliases users actually type.
struct IngredientNormalizerTests {

    @Test func danishNamesResolveToCanonicalKeys() {
        #expect(IngredientNormalizer.canonicalKey(for: "Skummetmælk") == "milk")
        #expect(IngredientNormalizer.canonicalKey(for: "Hvedemel") == "flour")
        #expect(IngredientNormalizer.canonicalKey(for: "løg") == "onion")
        #expect(IngredientNormalizer.canonicalKey(for: "Kartofler") == "potato")
        #expect(IngredientNormalizer.canonicalKey(for: "Kyllingebryst") == "chicken")
    }

    @Test func englishNamesResolveToCanonicalKeys() {
        #expect(IngredientNormalizer.canonicalKey(for: "Milk") == "milk")
        #expect(IngredientNormalizer.canonicalKey(for: "onions") == "onion")
        #expect(IngredientNormalizer.canonicalKey(for: "Eggs") == "egg")
        #expect(IngredientNormalizer.canonicalKey(for: "Pasta") == "pasta")
        #expect(IngredientNormalizer.canonicalKey(for: "Minced beef") == "minced")
    }

    @Test func multiWordAndBrandedNamesResolve() {
        #expect(IngredientNormalizer.canonicalKey(for: "Arla Letmælk 1L") == "milk")
        #expect(IngredientNormalizer.canonicalKey(for: "Fresh garlic 3pk") == "garlic")
        #expect(IngredientNormalizer.canonicalKey(for: "Basmati Rice") == "rice")
    }

    @Test func caseAndDiacriticsDoNotMatter() {
        #expect(IngredientNormalizer.canonicalKey(for: "SKUMMETMÆLK") == "milk")
        #expect(IngredientNormalizer.canonicalKey(for: "Yoghurt") == "yogurt")
    }

    @Test func unregisteredNamesReturnNil() {
        #expect(IngredientNormalizer.canonicalKey(for: "Energy drink") == nil)
        #expect(IngredientNormalizer.canonicalKey(for: "Frosties") == nil)
        #expect(IngredientNormalizer.canonicalKey(for: "") == nil)
        #expect(IngredientNormalizer.canonicalKey(for: "123") == nil)
    }

    @Test func everyRegisteredKeyHasADisplayName() {
        for entry in IngredientRegistry.entries {
            #expect(!entry.displayName.isEmpty, "Key \(entry.key) is missing a display name")
            #expect(!entry.aliases.isEmpty, "Key \(entry.key) is missing aliases")
        }
    }
}