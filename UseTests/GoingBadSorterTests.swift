//
//  GoingBadSorterTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Ordering and filters of the Going Bad list from `docs/PRD_V1.md`
/// section 13 and `docs/SHELF_LIFE_ENGINE.md` section 7.
@MainActor
struct GoingBadSorterTests {
    private func row(
        _ name: String,
        state: FreshnessState,
        date: Date? = nil
    ) -> GoingBadRow {
        GoingBadRow(
            itemID: UUID(),
            name: name,
            projection: FreshnessProjection(
                state: state,
                recommendationDate: date,
                basis: .printedUseBy,
                classification: .safety,
                explanationKey: .printedUseBy,
                isFrozenContext: false,
                countdownText: nil
            ),
            unitName: "Fridge",
            compartmentName: nil
        )
    }

    @Test func reviewStandsFirstThenPastEarliestDue() {
        let anchor = Date(timeIntervalSince1970: 1_752_681_600)
        let rows = [
            row("Milk", state: .pastRecommendation, date: anchor),
            row("Leftovers", state: .requiresReview),
            row("Yogurt", state: .pastRecommendation, date: anchor.addingTimeInterval(-86_400)),
        ]
        let sorted = GoingBadSorter.sorted(rows)
        #expect(sorted.map(\.name) == ["Leftovers", "Yogurt", "Milk"])
    }

    @Test func urgencyOrderIsReviewPastTodaySoonFresh() {
        let anchor = Date(timeIntervalSince1970: 1_752_681_600)
        let rows = [
            row("Fresh", state: .fresh, date: anchor.addingTimeInterval(10 * 86_400)),
            row("Soon", state: .useSoon, date: anchor.addingTimeInterval(2 * 86_400)),
            row("Today", state: .dueToday, date: anchor),
            row("Past", state: .pastRecommendation, date: anchor.addingTimeInterval(-86_400)),
            row("Review", state: .requiresReview),
        ]
        let sorted = GoingBadSorter.sorted(rows)
        #expect(sorted.map(\.name) == ["Review", "Past", "Today", "Soon", "Fresh"])
    }

    @Test func undatedRowsSortLastWithinTheirGroupByName() {
        let rows = [
            row("Beta", state: .pastRecommendation, date: nil),
            row("Alpha", state: .pastRecommendation, date: nil),
        ]
        let sorted = GoingBadSorter.sorted(rows)
        #expect(sorted.map(\.name) == ["Alpha", "Beta"])
    }

    @Test func equalDatesTieBreakByNameLocalized() {
        let anchor = Date(timeIntervalSince1970: 1_752_681_600)
        let rows = [
            row("Smøreost", state: .pastRecommendation, date: anchor),
            row("Bacon", state: .pastRecommendation, date: anchor),
        ]
        #expect(GoingBadSorter.sorted(rows).map(\.name) == ["Bacon", "Smøreost"])
    }

    @Test func filterShowsOnlyMatchingState() {
        let anchor = Date(timeIntervalSince1970: 1_752_681_600)
        let rows = [
            row("Past", state: .pastRecommendation, date: anchor),
            row("Today", state: .dueToday, date: anchor),
            row("Fresh", state: .fresh, date: anchor.addingTimeInterval(10 * 86_400)),
        ]
        let filtered = GoingBadSorter.filtered(rows, filter: .dueToday)
        #expect(filtered.count == 1)
        #expect(filtered.first?.name == "Today")
    }

    @Test func allFilterKeepsOrdering() {
        let anchor = Date(timeIntervalSince1970: 1_752_681_600)
        let rows = [
            row("Fresh", state: .fresh, date: anchor.addingTimeInterval(10 * 86_400)),
            row("Review", state: .requiresReview),
        ]
        let filtered = GoingBadSorter.filtered(rows, filter: .all)
        #expect(filtered.map(\.name) == ["Review", "Fresh"])
    }
}