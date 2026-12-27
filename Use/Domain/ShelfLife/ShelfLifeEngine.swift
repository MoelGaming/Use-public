//
//  ShelfLifeEngine.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// All inputs the engine needs to produce a recommendation. Pure and
/// deterministic; clock and calendar are injected.
/// See `docs/SHELF_LIFE_ENGINE.md` section 3.
struct ShelfLifeInput: Equatable, Sendable {
    let categoryID: String
    let storageKind: StorageKind
    let addedAt: Date
    let frozenAt: Date?
    let printedDate: Date?
    let printedDateKind: PrintedDateKind?
    let openedAt: Date?
    let manualRecommendationDate: Date?
    let ruleset: ShelfLifeRuleset
    let now: Date
    let calendar: Calendar
}

/// The typed engine result. Never a guarantee of safety.
/// See `docs/SHELF_LIFE_ENGINE.md` section 4.
struct ShelfLifeRecommendation: Equatable, Sendable {
    let date: Date?
    let basis: RecommendationBasis
    let classification: RecommendationClassification
    let confidence: RecommendationConfidence
    let ruleID: String?
    let calculationVersion: Int
    let needsReview: Bool
    let explanationKey: ExplanationKey
}

protocol ShelfLifeEngine: Sendable {
    var calculationVersion: Int { get }
    func recommendation(for input: ShelfLifeInput) -> ShelfLifeRecommendation
}

/// Deterministic shelf-life engine. Precedence follows
/// `docs/SHELF_LIFE_ENGINE.md` section 5:
///
/// 1. Manual recommendation date.
/// 2. Freezer: frozen date plus quality rule.
/// 3. Fridge: earlier of printed date and opened estimate.
/// 4. Fridge: category estimate, else review.
///
/// The engine NEVER writes the printed date; it only reads it.
struct ShelfLifeEngineImplementation: ShelfLifeEngine {
    let calculationVersion = 2

    func recommendation(for input: ShelfLifeInput) -> ShelfLifeRecommendation {
        if let manualDate = input.manualRecommendationDate {
            return ShelfLifeRecommendation(
                date: manualDate,
                basis: .manual,
                classification: .unknown,
                confidence: .manual,
                ruleID: nil,
                calculationVersion: calculationVersion,
                needsReview: false,
                explanationKey: .manual
            )
        }
        switch input.storageKind {
        case .freezer:
            return freezerRecommendation(for: input)
        case .fridge:
            return fridgeRecommendation(for: input)
        }
    }

    // MARK: Freezer

    /// Quality estimate from the frozen date. A printed date is preserved for
    /// reference but never reinterpreted as the freezer recommendation.
    private func freezerRecommendation(for input: ShelfLifeInput) -> ShelfLifeRecommendation {
        guard let frozenAt = input.frozenAt else {
            return review(.freezerNoFrozenDate)
        }
        guard let rule = input.ruleset.rule(
            categoryID: input.categoryID,
            storageKind: .freezer,
            condition: .frozen
        ), let date = addDays(rule.typicalDays, to: frozenAt, calendar: input.calendar) else {
            return review(.freezerNoRule)
        }
        return recommendation(
            date: date,
            basis: .freezerQualityEstimate,
            classification: .quality,
            confidence: confidence(for: rule),
            ruleID: rule.id,
            needsReview: false,
            explanationKey: .freezerQualityEstimate
        )
    }

    // MARK: Fridge

    /// Selects the earlier applicable date among printed and opened candidates.
    private func fridgeRecommendation(for input: ShelfLifeInput) -> ShelfLifeRecommendation {
        var candidates: [Candidate] = []

        if let printed = input.printedDate, let kind = input.printedDateKind {
            switch kind {
            case .useBy:
                candidates.append(Candidate(
                    date: printed,
                    basis: .printedUseBy,
                    classification: .safety,
                    confidence: .high,
                    ruleID: nil,
                    needsReview: false,
                    explanationKey: .printedUseBy,
                    precedence: 0
                ))
            case .bestBefore:
                candidates.append(Candidate(
                    date: printed,
                    basis: .printedBestBefore,
                    classification: .quality,
                    confidence: .high,
                    ruleID: nil,
                    needsReview: false,
                    explanationKey: .printedBestBefore,
                    precedence: 1
                ))
            case .unknown:
                // Kept as a conservative candidate but the unknown label
                // requires review.
                candidates.append(Candidate(
                    date: printed,
                    basis: .requiresReview,
                    classification: .unknown,
                    confidence: .low,
                    ruleID: nil,
                    needsReview: true,
                    explanationKey: .printedUnknownKind,
                    precedence: 3
                ))
            }
        }

        if let openedAt = input.openedAt,
           let rule = input.ruleset.rule(
               categoryID: input.categoryID,
               storageKind: .fridge,
               condition: .opened
           ),
           let date = addDays(rule.typicalDays, to: openedAt, calendar: input.calendar) {
            candidates.append(Candidate(
                date: date,
                basis: .openedEstimate,
                classification: .quality,
                confidence: confidence(for: rule),
                ruleID: rule.id,
                needsReview: false,
                explanationKey: .openedEstimate,
                precedence: 2
            ))
        }

        if let winner = candidates.min(by: better) {
            return recommendation(from: winner)
        }

        if input.openedAt != nil {
            // Opening rule missing: explain rather than estimate from addedAt.
            return review(.openedNoRule)
        }

        if let rule = input.ruleset.rule(
            categoryID: input.categoryID,
            storageKind: .fridge,
            condition: .stored
        ), let date = addDays(rule.typicalDays, to: input.addedAt, calendar: input.calendar) {
            return recommendation(
                date: date,
                basis: .categoryEstimate,
                classification: rule.classification,
                confidence: confidence(for: rule),
                ruleID: rule.id,
                needsReview: false,
                explanationKey: .categoryEstimate
            )
        }

        return review(.reviewMissingInputs)
    }

    // MARK: Helpers

    /// Deterministic tie-break: earlier date wins; on equal dates, printed
    /// use-by outranks best-before, then opened estimates, then unknown dates.
    private func better(_ a: Candidate, _ b: Candidate) -> Bool {
        if a.date != b.date { return a.date < b.date }
        return a.precedence < b.precedence
    }

    private func recommendation(from candidate: Candidate) -> ShelfLifeRecommendation {
        recommendation(
            date: candidate.date,
            basis: candidate.basis,
            classification: candidate.classification,
            confidence: candidate.confidence,
            ruleID: candidate.ruleID,
            needsReview: candidate.needsReview,
            explanationKey: candidate.explanationKey
        )
    }

    private func recommendation(
        date: Date?,
        basis: RecommendationBasis,
        classification: RecommendationClassification,
        confidence: RecommendationConfidence,
        ruleID: String?,
        needsReview: Bool,
        explanationKey: ExplanationKey
    ) -> ShelfLifeRecommendation {
        ShelfLifeRecommendation(
            date: date,
            basis: basis,
            classification: classification,
            confidence: confidence,
            ruleID: ruleID,
            calculationVersion: calculationVersion,
            needsReview: needsReview,
            explanationKey: explanationKey
        )
    }

    private func review(_ key: ExplanationKey) -> ShelfLifeRecommendation {
        ShelfLifeRecommendation(
            date: nil,
            basis: .requiresReview,
            classification: .unknown,
            confidence: .low,
            ruleID: nil,
            calculationVersion: calculationVersion,
            needsReview: true,
            explanationKey: key
        )
    }

    /// Calendar-day arithmetic: adding days across daylight-saving transitions
    /// must land on the same local calendar date, not 24 elapsed hours.
    private func addDays(_ days: Int, to date: Date, calendar: Calendar) -> Date? {
        calendar.date(byAdding: .day, value: days, to: date)
    }

    private func confidence(for rule: ShelfLifeRule) -> RecommendationConfidence {
        if let minimum = rule.minimumDays,
           let maximum = rule.maximumDays,
           minimum == maximum,
           rule.typicalDays == minimum {
            return .high
        }
        if rule.minimumDays != nil, rule.maximumDays != nil {
            return .medium
        }
        return .low
    }
}

private struct Candidate {
    let date: Date
    let basis: RecommendationBasis
    let classification: RecommendationClassification
    let confidence: RecommendationConfidence
    let ruleID: String?
    let needsReview: Bool
    let explanationKey: ExplanationKey
    let precedence: Int
}