//
//  ShelfLifeRulesetLoaderTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Bundled ruleset decoding and validation from `docs/SHELF_LIFE_ENGINE.md`
/// section 8. The test bundle is hosted in Use.app, so `Bundle.main` exposes
/// the app resources.
@MainActor
struct ShelfLifeRulesetLoaderTests {
    @Test func bundledRulesetLoadsTwelveSourcedRules() throws {
        let loader = BundledShelfLifeRuleLoader(bundle: .main, fileName: "shelf_life_rules_v1")
        let ruleset = try loader.loadRuleset()
        #expect(ruleset.schemaVersion == 1)
        #expect(ruleset.rulesetVersion == "2026.08.1")
        #expect(ruleset.rules.count == 12)
        #expect(ruleset.rules.allSatisfy { !$0.source.publisher.isEmpty })
        #expect(ruleset.rules.allSatisfy { $0.source.url.hasPrefix("https://") })
        #expect(ruleset.rules.allSatisfy { $0.typicalDays > 0 })
    }

    @Test func rulesLookupByCategoryStorageAndCondition() throws {
        let loader = BundledShelfLifeRuleLoader(bundle: .main, fileName: "shelf_life_rules_v1")
        let ruleset = try loader.loadRuleset()
        let dairyOpened = ruleset.rule(categoryID: "dairy", storageKind: .fridge, condition: .opened)
        #expect(dairyOpened?.typicalDays == 3)
        let meatFrozen = ruleset.rule(categoryID: "meat", storageKind: .freezer, condition: .frozen)
        #expect(meatFrozen?.typicalDays == 120)
        #expect(ruleset.rule(categoryID: "fruit", storageKind: .fridge, condition: .frozen) == nil)
    }

    @Test func tolerantDecodeSkipsInvalidRowsButKeepsGoodOnes() throws {
        let json = """
        {
          "schemaVersion": 1,
          "rulesetVersion": "test",
          "generatedAt": "2026-08-05",
          "rules": [
            {
              "id": "ok",
              "categoryID": "dairy",
              "storageKind": "fridge",
              "condition": "opened",
              "typicalDays": 3,
              "minimumDays": 3,
              "maximumDays": 4,
              "classification": "quality",
              "source": { "publisher": "T", "title": "T", "url": "t://", "retrievedAt": "2026-08-05" },
              "notes": null
            },
            {
              "id": "bad-min-max",
              "categoryID": "dairy",
              "storageKind": "fridge",
              "condition": "opened",
              "typicalDays": 9,
              "minimumDays": 10,
              "maximumDays": 3,
              "classification": "quality",
              "source": { "publisher": "T", "title": "T", "url": "t://", "retrievedAt": "2026-08-05" },
              "notes": null
            },
            {
              "id": "bad-kind",
              "categoryID": "dairy",
              "storageKind": "garage",
              "condition": "opened",
              "typicalDays": 9,
              "minimumDays": 3,
              "maximumDays": 9,
              "classification": "quality",
              "source": { "publisher": "T", "title": "T", "url": "t://", "retrievedAt": "2026-08-05" },
              "notes": null
            }
          ]
        }
        """
        let ruleset = try ShelfLifeRuleset.decode(Data(json.utf8))
        #expect(ruleset.rules.count == 1)
        #expect(ruleset.rules.first?.id == "ok")
    }

    @Test func unsupportedSchemaThrows() {
        let json = """
        {
          "schemaVersion": 99,
          "rulesetVersion": "test",
          "generatedAt": "2026-08-05",
          "rules": []
        }
        """
        #expect(throws: UseError.self) {
            try ShelfLifeRuleset.decode(Data(json.utf8))
        }
    }

    @Test func missingFileThrowsRulesetUnavailable() {
        let loader = BundledShelfLifeRuleLoader(bundle: .main, fileName: "does_not_exist")
        #expect(throws: UseError.self) {
            try loader.loadRuleset()
        }
    }
}