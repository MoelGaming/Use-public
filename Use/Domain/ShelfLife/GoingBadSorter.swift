//
//  GoingBadSorter.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Filters for the Going Bad list. See `docs/PRD_V1.md` section 13.
enum GoingBadFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case needsReview
    case past
    case dueToday
    case useSoon
    case fresh

    var id: Self { self }

    var title: String {
        switch self {
        case .all: "All"
        case .needsReview: "Review needed"
        case .past: "Past"
        case .dueToday: "Due today"
        case .useSoon: "Use soon"
        case .fresh: "Fresh"
        }
    }

    var state: FreshnessState? {
        switch self {
        case .all: nil
        case .needsReview: .requiresReview
        case .past: .pastRecommendation
        case .dueToday: .dueToday
        case .useSoon: .useSoon
        case .fresh: .fresh
        }
    }
}

/// A projected Going Bad row. Domain-pure; views map records to rows.
struct GoingBadRow: Identifiable, Equatable, Sendable {
    let itemID: UUID
    let name: String
    let projection: FreshnessProjection
    let unitName: String
    let compartmentName: String?

    var id: UUID { itemID }
}

/// Deterministic urgency ordering. PRD-GOB-002: sort by urgency and date
/// semantics, with stable tie-breaks.
enum GoingBadSorter {
    static func urgencyRank(_ state: FreshnessState) -> Int {
        switch state {
        case .requiresReview: 0
        case .pastRecommendation: 1
        case .dueToday: 2
        case .useSoon: 3
        case .fresh: 4
        }
    }

    /// Review first, then past (earliest first), due today, use soon, fresh.
    /// Within a group: recommendation date ascending (undated last), then name.
    static func sorted(_ rows: [GoingBadRow]) -> [GoingBadRow] {
        rows.sorted { a, b in
            let rankA = urgencyRank(a.projection.state)
            let rankB = urgencyRank(b.projection.state)
            if rankA != rankB { return rankA < rankB }

            let dateA = a.projection.recommendationDate ?? .distantFuture
            let dateB = b.projection.recommendationDate ?? .distantFuture
            if dateA != dateB { return dateA < dateB }

            return a.name.localizedCompare(b.name) == .orderedAscending
        }
    }

    static func filtered(_ rows: [GoingBadRow], filter: GoingBadFilter) -> [GoingBadRow] {
        guard let state = filter.state else { return sorted(rows) }
        return sorted(rows).filter { $0.projection.state == state }
    }
}