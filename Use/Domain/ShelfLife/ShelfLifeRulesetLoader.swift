//
//  ShelfLifeRulesetLoader.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Loads the bundled, versioned shelf-life ruleset. A missing or invalid file
/// throws so callers can fall back to a safely empty ruleset.
protocol ShelfLifeRuleLoading: Sendable {
    func loadRuleset() throws -> ShelfLifeRuleset
}

/// Loads `shelf_life_rules_v1.json` from the app bundle.
struct BundledShelfLifeRuleLoader: ShelfLifeRuleLoading {
    let bundle: Bundle
    let fileName: String

    init(bundle: Bundle = .main, fileName: String = "shelf_life_rules_v1") {
        self.bundle = bundle
        self.fileName = fileName
    }

    func loadRuleset() throws -> ShelfLifeRuleset {
        guard let url = bundle.url(forResource: fileName, withExtension: "json") else {
            throw UseError.rulesetUnavailable("Shelf-life rules file \(fileName).json is missing from the bundle.")
        }
        do {
            let data = try Data(contentsOf: url)
            return try ShelfLifeRuleset.decode(data)
        } catch let error as UseError {
            throw error
        } catch {
            throw UseError.rulesetUnavailable("Shelf-life rules file could not be read: \(error.localizedDescription)")
        }
    }
}