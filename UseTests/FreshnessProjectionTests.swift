//
//  FreshnessProjectionTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Projection states and DST-safe calendar-day countdown from
/// `docs/SHELF_LIFE_ENGINE.md` section 7.
@MainActor
struct FreshnessProjectionTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func day(_ offset: Int, from anchor: Date = Date(timeIntervalSince1970: 1_752_681_600)) -> Date {
        calendar.date(byAdding: .day, value: offset, to: anchor)!
    }

    private func stored(date: Date?, needsReview: Bool = false, basis: RecommendationBasis = .printedUseBy) -> StoredRecommendation {
        StoredRecommendation(
            date: date,
            basis: basis,
            classification: .safety,
            needsReview: needsReview
        )
    }

    private func project(_ stored: StoredRecommendation, now: Date) -> FreshnessProjection {
        FreshnessProjector.project(stored, now: now, calendar: calendar)
    }

    @Test func freshWhenBeyondUseSoonWindow() {
        let projection = project(stored(date: day(10)), now: day(0))
        #expect(projection.state == .fresh)
        #expect(projection.countdownText == "In 10 days")
    }

    @Test func useSoonInsideWindow() {
        let projection = project(stored(date: day(3)), now: day(0))
        #expect(projection.state == .useSoon)
        #expect(projection.countdownText == "In 3 days")
    }

    @Test func useSoonBoundaryInclusive() {
        let projection = project(stored(date: day(3)), now: day(0))
        #expect(projection.state == .useSoon)
        let projectionAtBoundary = project(stored(date: day(0)), now: day(0))
        #expect(projectionAtBoundary.state == .dueToday)
    }

    @Test func dueTodayWhenDayEqual() {
        let projection = project(stored(date: day(0)), now: day(0))
        #expect(projection.state == .dueToday)
        #expect(projection.countdownText == "Due today")
    }

    @Test func pastRecommendationWhenDayIsEarlier() {
        let projection = project(stored(date: day(-1)), now: day(0))
        #expect(projection.state == .pastRecommendation)
        #expect(projection.countdownText == "1 day ago")
    }

    @Test func requiresReviewWithoutDate() {
        let projection = project(stored(date: nil, needsReview: true), now: day(0))
        #expect(projection.state == .requiresReview)
        #expect(projection.countdownText == "Review needed")
    }

    @Test func requiresReviewSkippedWhenDatePresent() {
        let projection = project(stored(date: day(1), needsReview: true), now: day(0))
        #expect(projection.state == .useSoon)
    }

    @Test func frozenContextFlagOnlyForFreezerQualityEstimate() {
        let frozen = project(stored(date: day(1), basis: .freezerQualityEstimate), now: day(0))
        #expect(frozen.isFrozenContext)
        let opened = project(stored(date: day(1), basis: .openedEstimate), now: day(0))
        #expect(!opened.isFrozenContext)
    }

    @Test func DSTSwitchKeepsCalendarDayArithmetic() {
        var dstCalendar = Calendar(identifier: .gregorian)
        dstCalendar.timeZone = TimeZone(identifier: "America/New_York")!
        let before = dstCalendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 23))!
        let after = dstCalendar.date(byAdding: .day, value: 1, to: before)!
        let projection = FreshnessProjector.project(
            stored(date: after),
            now: before,
            calendar: dstCalendar
        )
        #expect(projection.state == .useSoon)
        #expect(projection.countdownText == "In 1 day")
    }

    @Test func explanationKeyMapsFromBasis() {
        #expect(FreshnessProjector.project(stored(date: day(1), basis: .manual), now: day(0), calendar: calendar).explanationKey == .manual)
        #expect(FreshnessProjector.project(stored(date: day(1), basis: .printedBestBefore), now: day(0), calendar: calendar).explanationKey == .printedBestBefore)
    }
}