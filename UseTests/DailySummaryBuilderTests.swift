//
//  DailySummaryBuilderTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Deterministic projection of the daily use-soon summary (PRD-NOT-003/004).
@MainActor
struct DailySummaryBuilderTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return calendar
    }()

    private let now = Date(timeIntervalSince1970: 1_752_681_600)

    private func input(
        name: String,
        date: Date? = nil,
        basis: RecommendationBasis = .categoryEstimate,
        needsReview: Bool = false
    ) -> DailySummaryInput {
        DailySummaryInput(
            name: name,
            recommendationDate: date,
            basis: basis,
            classification: .unknown,
            needsReview: needsReview
        )
    }

    private func item(on dayOffset: Int, name: String, basis: RecommendationBasis = .categoryEstimate) -> DailySummaryInput {
        let calendar = self.calendar
        let date = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now))!
        return input(name: name, date: date, basis: basis)
    }

    @Test func freshItemsProduceNoSummary() {
        let content = DailySummaryBuilder.build(
            items: [item(on: 10, name: "Milk")],
            now: now,
            calendar: calendar
        )
        #expect(content == nil)
    }

    @Test func emptyInventoryProducesNoSummary() {
        let content = DailySummaryBuilder.build(items: [], now: now, calendar: calendar)
        #expect(content == nil)
    }

    @Test func reviewNeededItemsAreSummarized() throws {
        let content = DailySummaryBuilder.build(
            items: [input(name: "Eggs", needsReview: true)],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.urgentCount == 1)
        #expect(projection.itemNames == ["Eggs"])
    }

    @Test func urgentStatesAreAllIncluded() throws {
        let past = try #require(calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: now)))
        let due = calendar.startOfDay(for: now)
        let soon = try #require(calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)))
        let content = DailySummaryBuilder.build(
            items: [
                input(name: "Milk", date: past),
                input(name: "Bread", date: due),
                input(name: "Yoghurt", date: soon),
            ],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.urgentCount == 3)
        #expect(projection.itemNames == ["Milk", "Bread", "Yoghurt"])
    }

    @Test func freshItemsAreExcludedWhileOthersRemain() throws {
        let content = DailySummaryBuilder.build(
            items: [
                item(on: 30, name: "Apples"),
                item(on: -2, name: "Milk"),
            ],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.urgentCount == 1)
        #expect(projection.itemNames == ["Milk"])
    }

    @Test func singleItemBodyIsSingular() throws {
        let content = DailySummaryBuilder.build(
            items: [item(on: -1, name: "Milk")],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.body.contains("1 item needs attention"))
        #expect(projection.title == "Use soon")
    }

    @Test func namesAreCappedWithMoreCount() throws {
        let content = DailySummaryBuilder.build(
            items: [
                item(on: -1, name: "A"),
                item(on: 0, name: "B"),
                item(on: 1, name: "C"),
                item(on: 2, name: "D"),
                item(on: 3, name: "E"),
            ],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.itemNames == ["A", "B", "C"])
        #expect(projection.body.contains("and 2 more"))
        #expect(projection.urgentCount == 5)
    }

    @Test func orderingFollowsUrgencyRankThenDateThenName() throws {
        let soon = item(on: 1, name: "Use soon item")
        let past = item(on: -2, name: "Past item")
        let review = input(name: "Review item", needsReview: true)
        let content = DailySummaryBuilder.build(
            items: [soon, past, review],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        #expect(projection.itemNames == ["Review item", "Past item", "Use soon item"])
    }

    @Test func longNamesAreTruncated() throws {
        let longName = String(repeating: "x", count: 40)
        let content = DailySummaryBuilder.build(
            items: [item(on: -1, name: longName)],
            now: now,
            calendar: calendar
        )
        let projection = try #require(content)
        let name = try #require(projection.itemNames.first)
        #expect(name.hasSuffix("…"))
        #expect(name.count == DailySummaryBuilder.maxItemNameLength)
    }

    @Test func otherDayCanBeScheduledByChangingNow() {
        let contentToday = DailySummaryBuilder.build(
            items: [item(on: 1, name: "Milk")],
            now: now,
            calendar: calendar
        )
        #expect(contentToday?.urgentCount == 1)

        // Ten days earlier the same item lies far beyond the use-soon window
        // from that day's perspective, so nothing is scheduled.
        let earlier = calendar.date(byAdding: .day, value: -10, to: calendar.startOfDay(for: now))!
        let fresh = DailySummaryBuilder.build(
            items: [item(on: 1, name: "Milk")],
            now: earlier,
            calendar: calendar
        )
        #expect(fresh == nil)
    }

    @Test func rollingPlanSchedulesFreshItemsWhenTheyBecomeUrgent() throws {
        let plan = DailySummaryPlan.entries(
            items: [item(on: 6, name: "Milk")], now: now, calendar: calendar, reminderMinutes: 23 * 60
        )
        let first = try #require(plan.first)
        let firstUrgent = try #require(calendar.date(byAdding: .day, value: 3, to: calendar.startOfDay(for: now)))
        #expect(calendar.isDate(first.fireDate, inSameDayAs: firstUrgent))
        #expect(first.slot == 3)
        #expect(first.content.itemNames == ["Milk"])
        #expect(plan.count == DailySummaryPlan.horizonDays - 3)
    }

    @Test func rollingPlanProjectsContentSeparatelyForEachFireDate() throws {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 8, hour: 10)))
        let due = try #require(calendar.date(byAdding: .day, value: 5, to: start))
        let plan = DailySummaryPlan.entries(items: [
            input(name: "Today", date: start), input(name: "Later", date: due),
        ], now: start, calendar: calendar, reminderMinutes: 18 * 60)
        #expect(plan.count == DailySummaryPlan.horizonDays)
        #expect(plan[0].content.itemNames == ["Today"])
        #expect(plan[1].content.itemNames == ["Today"])
        #expect(plan[2].content.itemNames == ["Today", "Later"])
        #expect(Set(plan.map { calendar.startOfDay(for: $0.fireDate) }).count == plan.count)
        #expect(plan.allSatisfy { calendar.component(.hour, from: $0.fireDate) == 18 })
    }

    @Test func rollingPlanSkipsElapsedTimeAndBoundsHorizon() throws {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 8, hour: 10)))
        let plan = DailySummaryPlan.entries(items: [input(name: "Review", needsReview: true)],
                                             now: start, calendar: calendar, reminderMinutes: 8 * 60)
        let first = try #require(plan.first)
        let last = try #require(plan.last)
        #expect(plan.count == DailySummaryPlan.horizonDays)
        #expect(calendar.component(.day, from: first.fireDate) == 9)
        #expect(calendar.component(.day, from: last.fireDate) == 22)
        #expect(plan.allSatisfy { $0.fireDate > start })
        #expect(DailySummaryPlan.entries(items: [], now: start, calendar: calendar, reminderMinutes: 480).isEmpty)
    }

    @Test func rollingPlanHandlesDaylightSavingTransitionsWithoutDuplicateDays() throws {
        // Copenhagen advances at 02:00 March 29 and falls back October 25.
        for month in [3, 10] {
            let start = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: month == 3 ? 28 : 24, hour: 0)))
            let plan = DailySummaryPlan.entries(items: [input(name: "Review", needsReview: true)],
                                                 now: start, calendar: calendar, reminderMinutes: 2 * 60 + 30)
            #expect(plan.count == DailySummaryPlan.horizonDays)
            #expect(Set(plan.map { calendar.startOfDay(for: $0.fireDate) }).count == DailySummaryPlan.horizonDays)
            let transition = try #require(plan.dropFirst().first)
            #expect(calendar.component(.day, from: transition.fireDate) == (month == 3 ? 29 : 25))
            // A nonexistent spring time advances to the next valid instant.
            #expect(calendar.component(.hour, from: transition.fireDate) == (month == 3 ? 3 : 2))
            #expect(calendar.component(.minute, from: transition.fireDate) == (month == 3 ? 0 : 30))
        }
    }

    @Test func rollingIdentifierOwnershipIsStrictAndGenerationScoped() {
        let generation = UUID()
        let next = UUID()
        let id = DailySummaryPlan.identifier(generation: generation, slot: 0)
        #expect(DailySummaryPlan.ownsIdentifier(DailySummaryPlan.legacyID))
        #expect(DailySummaryPlan.ownsIdentifier(id))
        #expect(id != DailySummaryPlan.identifier(generation: next, slot: 0))
        #expect(!DailySummaryPlan.ownsIdentifier(id + ".extra"))
        #expect(!DailySummaryPlan.ownsIdentifier(DailySummaryPlan.identifier(generation: generation, slot: 14)))
        #expect(!DailySummaryPlan.ownsIdentifier("use.daily-summary.v2.other.0"))
        #expect(!DailySummaryPlan.ownsIdentifier("unrelated"))
    }

}