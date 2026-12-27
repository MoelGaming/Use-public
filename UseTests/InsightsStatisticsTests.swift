//
//  InsightsStatisticsTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Local removal statistics (PRD-INS-001..003). Donated is never counted as
/// waste; calculations are deterministic and calendar-day based.
@MainActor
struct InsightsStatisticsTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return calendar
    }()

    private let now = Date(timeIntervalSince1970: 1_752_681_600)

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    private func event(
        category: String = "dairy",
        reason: RemovalReason,
        dayOffset: Int = 0
    ) -> HistoryEventInput {
        HistoryEventInput(
            categoryID: category,
            removalReason: reason,
            removedAt: day(dayOffset)
        )
    }

    @Test func countsEveryReasonSeparately() {
        let stats = InsightsCalculator.calculate(
            events: [
                event(reason: .used),
                event(reason: .used),
                event(reason: .thrownAway),
                event(reason: .expired),
                event(reason: .donated),
            ],
            now: now,
            calendar: calendar
        )
        #expect(stats.usedCount == 2)
        #expect(stats.thrownAwayCount == 1)
        #expect(stats.expiredCount == 1)
        #expect(stats.donatedCount == 1)
        #expect(stats.wastedCount == 2)
    }

    @Test func emptyHistoryProducesZeroStatistics() {
        let stats = InsightsCalculator.calculate(events: [], now: now, calendar: calendar)
        #expect(stats.usedCount == 0)
        #expect(stats.thrownAwayCount == 0)
        #expect(stats.expiredCount == 0)
        #expect(stats.donatedCount == 0)
        #expect(stats.wastedCount == 0)
        #expect(stats.usedFraction == nil)
        #expect(stats.topWastedCategories.isEmpty)
        #expect(stats.usedStreakDays == 0)
        #expect(stats.usedThisWeek == 0)
        #expect(stats.wastedThisWeek == 0)
    }

    @Test func usedFractionIsUsedOverUsedPlusWaste() throws {
        let stats = InsightsCalculator.calculate(
            events: [
                event(reason: .used),
                event(reason: .used),
                event(reason: .used),
                event(reason: .thrownAway),
                event(reason: .expired),
            ],
            now: now,
            calendar: calendar
        )
        let fraction = try #require(stats.usedFraction)
        #expect(abs(fraction - 0.6) < 0.0001)
    }

    @Test func donatedOnlyProducesNilFraction() {
        let stats = InsightsCalculator.calculate(
            events: [event(reason: .donated), event(reason: .donated)],
            now: now,
            calendar: calendar
        )
        #expect(stats.usedFraction == nil)
        #expect(stats.wastedCount == 0)
    }

    @Test func categoriesRequireEnoughWasteData() {
        let small = InsightsCalculator.calculate(
            events: [
                event(category: "dairy", reason: .thrownAway),
                event(category: "dairy", reason: .thrownAway),
                event(category: "dairy", reason: .expired),
                event(category: "dairy", reason: .expired),
            ],
            now: now,
            calendar: calendar
        )
        #expect(small.topWastedCategories.isEmpty)

        let enough = InsightsCalculator.calculate(
            events: [
                event(category: "dairy", reason: .thrownAway),
                event(category: "dairy", reason: .thrownAway),
                event(category: "dairy", reason: .expired),
                event(category: "dairy", reason: .expired),
                event(category: "bread", reason: .thrownAway),
            ],
            now: now,
            calendar: calendar
        )
        #expect(enough.topWastedCategories.count == 1)
        #expect(enough.topWastedCategories.first?.categoryID == "dairy")
        #expect(enough.topWastedCategories.first?.count == 4)
    }

    @Test func categoriesSortByCountWithNameTieBreak() {
        let events = [
            event(category: "dairy", reason: .expired),
            event(category: "dairy", reason: .expired),
            event(category: "dairy", reason: .expired),
            event(category: "bread", reason: .thrownAway),
            event(category: "bread", reason: .thrownAway),
            event(category: "eggs", reason: .expired),
            event(category: "eggs", reason: .expired),
            event(category: "eggs", reason: .expired),
            event(category: "eggs", reason: .expired),
        ]
        let stats = InsightsCalculator.calculate(events: events, now: now, calendar: calendar)
        #expect(stats.topWastedCategories.map(\.categoryID) == ["eggs", "dairy", "bread"])
    }

    @Test func streakCountsConsecutiveUsedDaysEndingToday() {
        let events = [
            event(reason: .used, dayOffset: 0),
            event(reason: .used, dayOffset: -1),
            event(reason: .used, dayOffset: -2),
            event(reason: .thrownAway, dayOffset: -1),
        ]
        let stats = InsightsCalculator.calculate(events: events, now: now, calendar: calendar)
        #expect(stats.usedStreakDays == 3)
    }

    @Test func streakBreaksOnMissingDay() {
        let events = [
            event(reason: .used, dayOffset: 0),
            event(reason: .used, dayOffset: -2),
        ]
        let stats = InsightsCalculator.calculate(events: events, now: now, calendar: calendar)
        #expect(stats.usedStreakDays == 1)
    }

    @Test func streakIsZeroWhenTodayHasNoUsedEvent() {
        let events = [
            event(reason: .used, dayOffset: -1),
            event(reason: .used, dayOffset: -2),
        ]
        let stats = InsightsCalculator.calculate(events: events, now: now, calendar: calendar)
        #expect(stats.usedStreakDays == 0)
    }

    @Test func weeklyWindowCoversSevenDaysEndingToday() {
        let events = [
            event(reason: .used, dayOffset: 0),
            event(reason: .used, dayOffset: -6),
            event(reason: .thrownAway, dayOffset: -3),
            event(reason: .used, dayOffset: -7),
            event(reason: .thrownAway, dayOffset: -7),
        ]
        let stats = InsightsCalculator.calculate(events: events, now: now, calendar: calendar)
        #expect(stats.usedThisWeek == 2)
        #expect(stats.wastedThisWeek == 1)
    }
}