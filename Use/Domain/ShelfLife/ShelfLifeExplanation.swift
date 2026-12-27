//
//  ShelfLifeExplanation.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Machine-readable reason a recommendation was chosen. Views localize the
/// copy. See `docs/SHELF_LIFE_ENGINE.md` section 9 output.
enum ExplanationKey: String, CaseIterable, Sendable {
    case printedUseBy
    case printedBestBefore
    case printedUnknownKind
    case openedEstimate
    case openedNoRule
    case freezerQualityEstimate
    case freezerNoFrozenDate
    case freezerNoRule
    case categoryEstimate
    case manual
    case reviewMissingInputs
}

extension ExplanationKey {
    var title: String {
        switch self {
        case .printedUseBy: "Use by date"
        case .printedBestBefore: "Best before date"
        case .printedUnknownKind: "Unknown printed date"
        case .openedEstimate: "Opened estimate"
        case .openedNoRule: "Missing opening rule"
        case .freezerQualityEstimate: "Freezer quality estimate"
        case .freezerNoFrozenDate: "Missing frozen date"
        case .freezerNoRule: "No freezer rule"
        case .categoryEstimate: "Category estimate"
        case .manual: "Your date"
        case .reviewMissingInputs: "Review needed"
        }
    }

    /// Copy follows the safety-copy rules in `docs/SHELF_LIFE_ENGINE.md`
    /// section 12. These are user-local English strings localized later.
    var body: String {
        switch self {
        case .printedUseBy:
            "Uses the use-by date printed on the package. Check the package. This is not a safety guarantee."
        case .printedBestBefore:
            "Uses the best-before date printed on the package. Quality may drop after this date, but it is not automatically unsafe."
        case .printedUnknownKind:
            "The printed date could not be classified, so it is shown but kept for review."
        case .openedEstimate:
            "Estimated from when you opened it. This is a quality estimate, not an official date."
        case .openedNoRule:
            "We have no estimate for how long this food should stay after opening. Check the package and use your judgment."
        case .freezerQualityEstimate:
            "Estimated from when you froze it. This is a quality estimate, not an official expiration date."
        case .freezerNoFrozenDate:
            "Add when this item was frozen to estimate its freezer quality."
        case .freezerNoRule:
            "We have no sourced quality estimate for this food type in the freezer."
        case .categoryEstimate:
            "Estimated from when it was stored. This is an estimate."
        case .manual:
            "You set this date yourself. It overrides automatic calculations."
        case .reviewMissingInputs:
            "Not enough information for a recommendation yet."
        }
    }
}

extension ExplanationKey {
    /// Default key to describe a persisted recommendation basis.
    static func `for`(basis: RecommendationBasis) -> ExplanationKey {
        switch basis {
        case .printedUseBy: .printedUseBy
        case .printedBestBefore: .printedBestBefore
        case .openedEstimate: .openedEstimate
        case .freezerQualityEstimate: .freezerQualityEstimate
        case .manual: .manual
        case .categoryEstimate: .categoryEstimate
        case .requiresReview: .reviewMissingInputs
        }
    }
}

extension RecommendationBasis {
    /// Short human-readable basis label shown on rows and details.
    var title: String {
        switch self {
        case .printedUseBy: "Use by"
        case .printedBestBefore: "Best before"
        case .openedEstimate: "Opened estimate"
        case .freezerQualityEstimate: "Freezer quality estimate"
        case .manual: "Your date"
        case .categoryEstimate: "Category estimate"
        case .requiresReview: "Requires review"
        }
    }
}

extension RecommendationClassification {
    /// Wording that distinguishes safety-related dates from quality estimates.
    var title: String {
        switch self {
        case .safety: "Safety-related date"
        case .quality: "Quality estimate"
        case .unknown: "Date source unknown"
        }
    }
}