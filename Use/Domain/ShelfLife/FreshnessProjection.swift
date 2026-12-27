//
//  FreshnessProjection.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Deterministic freshness states. A presentation projection, never a stored
/// safety verdict. See `docs/SHELF_LIFE_ENGINE.md` section 7.
enum FreshnessState: String, CaseIterable, Identifiable, Sendable {
    case fresh
    case useSoon
    case dueToday
    case pastRecommendation
    case requiresReview

    var id: Self { self }

    var title: String {
        switch self {
        case .fresh: "Fresh"
        case .useSoon: "Use soon"
        case .dueToday: "Due today"
        case .pastRecommendation: "Past recommended date"
        case .requiresReview: "Requires review"
        }
    }
}

/// Product-level settings for the freshness projection.
enum UseConstants {
    /// UI window before the recommendation date that counts as "use soon".
    /// Calendar-day based; see `docs/SHELF_LIFE_ENGINE.md` section 7.
    static let useSoonDays = 3
}

/// The persisted recommendation fields a projection needs. Kept free of
/// SwiftData so projection code stays in the domain layer.
struct StoredRecommendation: Equatable, Sendable {
    let date: Date?
    let basis: RecommendationBasis
    let classification: RecommendationClassification
    let needsReview: Bool
}

/// The projected freshness presentation for one item.
struct FreshnessProjection: Equatable, Sendable {
    let state: FreshnessState
    let recommendationDate: Date?
    let basis: RecommendationBasis
    let classification: RecommendationClassification
    let explanationKey: ExplanationKey
    /// True when the recommendation is a freezer quality estimate.
    let isFrozenContext: Bool
    let countdownText: String?
}

enum FreshnessProjector {
    /// Projects freshness using local calendar days, not elapsed 24-hour
    /// periods. See `docs/SHELF_LIFE_ENGINE.md` section 6.
    static func project(
        _ stored: StoredRecommendation,
        now: Date,
        calendar: Calendar
    ) -> FreshnessProjection {
        guard let date = stored.date else {
            return FreshnessProjection(
                state: .requiresReview,
                recommendationDate: stored.date,
                basis: stored.basis,
                classification: stored.classification,
                explanationKey: .reviewMissingInputs,
                isFrozenContext: false,
                countdownText: "Review needed"
            )
        }

        let recommendationDay = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)

        let state: FreshnessState
        if recommendationDay < today {
            state = .pastRecommendation
        } else if recommendationDay == today {
            state = .dueToday
        } else if let days = calendar.dateComponents([.day], from: today, to: recommendationDay).day,
                  days <= UseConstants.useSoonDays {
            state = .useSoon
        } else {
            state = .fresh
        }

        return FreshnessProjection(
            state: state,
            recommendationDate: date,
            basis: stored.basis,
            classification: stored.classification,
            explanationKey: .for(basis: stored.basis),
            isFrozenContext: stored.basis == .freezerQualityEstimate,
            countdownText: countdown(state: state, recommendationDay: recommendationDay, today: today, calendar: calendar)
        )
    }

    private static func countdown(
        state: FreshnessState,
        recommendationDay: Date,
        today: Date,
        calendar: Calendar
    ) -> String? {
        switch state {
        case .requiresReview:
            return "Review needed"
        case .dueToday:
            return "Due today"
        case .pastRecommendation:
            let days = calendar.dateComponents([.day], from: recommendationDay, to: today).day ?? 0
            return days == 1 ? "1 day ago" : "\(days) days ago"
        case .useSoon, .fresh:
            let days = calendar.dateComponents([.day], from: today, to: recommendationDay).day ?? 0
            return days == 1 ? "In 1 day" : "In \(days) days"
        }
    }
}