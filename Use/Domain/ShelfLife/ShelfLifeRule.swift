//
//  ShelfLifeRule.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// The condition under which a shelf-life rule applies.
/// See `docs/SHELF_LIFE_ENGINE.md` section 8.
enum ShelfLifeRuleCondition: String, Codable, Sendable {
    /// Estimate measured from the confirmed opening date.
    case opened
    /// Estimate measured from when the item was stored (added).
    case stored
    /// Freezer quality estimate measured from the frozen date.
    case frozen
}

/// Source metadata for a shelf-life rule. Every rule in a public build must
/// record publisher, title, URL, and retrieval date.
/// See `docs/SHELF_LIFE_ENGINE.md` section 8.
struct RuleSource: Codable, Equatable, Sendable {
    let publisher: String
    let title: String
    let url: String
    let retrievedAt: String
}

/// A validated shelf-life rule. Durations are QUALITY guidance, not a guarantee
/// of safety and never an official product expiration date.
struct ShelfLifeRule: Equatable, Sendable {
    let id: String
    let categoryID: String
    let storageKind: StorageKind
    let condition: ShelfLifeRuleCondition
    let typicalDays: Int
    let minimumDays: Int?
    let maximumDays: Int?
    let classification: RecommendationClassification
    let source: RuleSource
    let notes: String?
}

/// A versioned, validated collection of shelf-life rules.
struct ShelfLifeRuleset: Equatable, Sendable {
    let schemaVersion: Int
    let rulesetVersion: String
    let generatedAt: String
    let rules: [ShelfLifeRule]

    /// A safely empty ruleset for use when the bundled file is missing.
    static let empty = ShelfLifeRuleset(
        schemaVersion: 1,
        rulesetVersion: "none",
        generatedAt: "",
        rules: []
    )

    func rule(
        categoryID: String,
        storageKind: StorageKind,
        condition: ShelfLifeRuleCondition
    ) -> ShelfLifeRule? {
        rules.first {
            $0.categoryID == categoryID
                && $0.storageKind == storageKind
                && $0.condition == condition
        }
    }
}

extension ShelfLifeRuleset {
    /// Decodes a ruleset, tolerating individual invalid rules by skipping them.
    /// A malformed envelope or unsupported schema throws.
    static func decode(_ data: Data) throws -> ShelfLifeRuleset {
        let envelope = try JSONDecoder().decode(RulesetEnvelope.self, from: data)
        guard envelope.schemaVersion == 1 else {
            throw UseError.rulesetUnavailable("Unsupported ruleset schema version \(envelope.schemaVersion).")
        }
        let rules = envelope.rawRules.compactMap { ShelfLifeRule(raw: $0) }
        return ShelfLifeRuleset(
            schemaVersion: envelope.schemaVersion,
            rulesetVersion: envelope.rulesetVersion,
            generatedAt: envelope.generatedAt,
            rules: rules
        )
    }
}

private extension ShelfLifeRule {
    /// Builds a validated rule from a raw JSON row, or nil when invalid.
    init?(raw: RawRule) {
        guard let storageKind = StorageKind(rawValue: raw.storageKind),
              let condition = ShelfLifeRuleCondition(rawValue: raw.condition),
              let classification = RecommendationClassification(rawValue: raw.classification)
        else {
            return nil
        }
        guard raw.typicalDays > 0,
              (raw.minimumDays ?? 0) >= 0,
              (raw.maximumDays ?? 0) >= 0
        else {
            return nil
        }
        if let minimumDays = raw.minimumDays,
           let maximumDays = raw.maximumDays,
           minimumDays > maximumDays {
            return nil
        }

        self.id = raw.id
        self.categoryID = raw.categoryID
        self.storageKind = storageKind
        self.condition = condition
        self.typicalDays = raw.typicalDays
        self.minimumDays = raw.minimumDays
        self.maximumDays = raw.maximumDays
        self.classification = classification
        self.source = raw.source
        self.notes = raw.notes
    }
}

/// Loose envelope that keeps raw strings so invalid rows can be skipped
/// instead of failing the whole ruleset.
private struct RulesetEnvelope: Decodable {
    let schemaVersion: Int
    let rulesetVersion: String
    let generatedAt: String
    let rawRules: [RawRule]

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case rulesetVersion
        case generatedAt
        case rules
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        rulesetVersion = try container.decode(String.self, forKey: .rulesetVersion)
        generatedAt = try container.decode(String.self, forKey: .generatedAt)
        rawRules = try container.decodeIfPresent([RawRule].self, forKey: .rules) ?? []
    }
}

private struct RawRule: Decodable {
    let id: String
    let categoryID: String
    let storageKind: String
    let condition: String
    let typicalDays: Int
    let minimumDays: Int?
    let maximumDays: Int?
    let classification: String
    let source: RuleSource
    let notes: String?
}