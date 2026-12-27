//
//  ShelfLifeEngineTests.swift
//  UseTests
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Deterministic engine behavior from `docs/SHELF_LIFE_ENGINE.md` section 5:
/// precedence, calendar-day arithmetic, and safety-vs-quality semantics.
@MainActor
struct ShelfLifeEngineTests {
    private let engine = ShelfLifeEngineImplementation()

    private var calendar: Calendar {
        Calendar(identifier: .gregorian)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.date(from: components)!
    }

    private func ruleset(rule: ShelfLifeRule? = nil) -> ShelfLifeRuleset {
        let rules = rule.map { [$0] } ?? []
        return ShelfLifeRuleset(
            schemaVersion: 1,
            rulesetVersion: "test",
            generatedAt: "",
            rules: rules
        )
    }

    private func openedRule(category: String = "dairy", days: Int = 3) -> ShelfLifeRule {
        ShelfLifeRule(
            id: "test-opened",
            categoryID: category,
            storageKind: .fridge,
            condition: .opened,
            typicalDays: days,
            minimumDays: days,
            maximumDays: days,
            classification: .quality,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
    }

    // MARK: Manual override

    @Test func manualDateOverridesEverything() {
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: date(2026, 8, 20),
            printedDateKind: .useBy,
            openedAt: nil,
            manualRecommendationDate: date(2026, 9, 1),
            ruleset: .empty,
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.date == date(2026, 9, 1))
        #expect(result.basis == .manual)
        #expect(result.confidence == .manual)
        #expect(!result.needsReview)
        #expect(result.explanationKey == .manual)
    }

    // MARK: Fridge candidates

    @Test func printedUseByWinsWhenEarlierThanOpenedEstimate() {
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: date(2026, 8, 10),
            printedDateKind: .useBy,
            openedAt: date(2026, 8, 5),
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: openedRule(days: 30)),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.date == date(2026, 8, 10))
        #expect(result.basis == .printedUseBy)
        #expect(result.classification == .safety)
    }

    @Test func openedEstimateWinsWhenEarlierThanPrintedDate() {
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: date(2026, 9, 1),
            printedDateKind: .bestBefore,
            openedAt: date(2026, 8, 5),
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: openedRule(days: 3)),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.date == date(2026, 8, 8))
        #expect(result.basis == .openedEstimate)
        #expect(result.classification == .quality)
        #expect(result.ruleID == "test-opened")
    }

    @Test func equalDatesPreferPrintedUseByOverOpenedEstimate() {
        let opened = date(2026, 8, 5)
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: opened.addingTimeInterval(2 * 86_400),
            printedDateKind: .useBy,
            openedAt: opened,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: openedRule(days: 2)),
            now: opened,
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.basis == .printedUseBy)
    }

    @Test func unknownPrintedDateRequiresReviewEvenWithCandidateDate() {
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: date(2026, 8, 10),
            printedDateKind: .unknown,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: .empty,
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.needsReview)
        #expect(result.basis == .requiresReview)
        #expect(result.explanationKey == .printedUnknownKind)
        #expect(result.date == date(2026, 8, 10))
    }

    @Test func openedWithoutRuleExplainsRatherThanGuessing() {
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 1),
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: date(2026, 8, 5),
            manualRecommendationDate: nil,
            ruleset: .empty,
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.needsReview)
        #expect(result.explanationKey == .openedNoRule)
    }

    @Test func categoryEstimateFallsBackWhenNoPrintedOrOpenedDate() {
        let rule = ShelfLifeRule(
            id: "test-stored",
            categoryID: "leftovers",
            storageKind: .fridge,
            condition: .stored,
            typicalDays: 3,
            minimumDays: 3,
            maximumDays: 4,
            classification: .quality,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
        let input = ShelfLifeInput(
            categoryID: "leftovers",
            storageKind: .fridge,
            addedAt: date(2026, 8, 5),
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: rule),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.date == date(2026, 8, 8))
        #expect(result.basis == .categoryEstimate)
        #expect(result.confidence == .medium)
    }

    @Test func missingInputsReturnsReview() {
        let input = ShelfLifeInput(
            categoryID: "unknown",
            storageKind: .fridge,
            addedAt: date(2026, 8, 5),
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: .empty,
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.needsReview)
        #expect(result.basis == .requiresReview)
        #expect(result.explanationKey == .reviewMissingInputs)
        #expect(result.date == nil)
    }

    // MARK: Freezer

    @Test func freezerUsesFrozenDateQualityEstimate() {
        let rule = ShelfLifeRule(
            id: "test-frozen",
            categoryID: "dairy",
            storageKind: .freezer,
            condition: .frozen,
            typicalDays: 90,
            minimumDays: 90,
            maximumDays: 90,
            classification: .quality,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .freezer,
            addedAt: date(2026, 7, 1),
            frozenAt: date(2026, 8, 1),
            printedDate: date(2026, 8, 20),
            printedDateKind: .useBy,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: rule),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.basis == .freezerQualityEstimate)
        #expect(result.classification == .quality)
        #expect(result.date == date(2026, 10, 30))
        #expect(result.confidence == .high)
    }

    @Test func freezerWithoutFrozenDateRequiresReview() {
        let rule = ShelfLifeRule(
            id: "test-frozen",
            categoryID: "dairy",
            storageKind: .freezer,
            condition: .frozen,
            typicalDays: 90,
            minimumDays: nil,
            maximumDays: nil,
            classification: .quality,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .freezer,
            addedAt: date(2026, 7, 1),
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: rule),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.needsReview)
        #expect(result.explanationKey == .freezerNoFrozenDate)
    }

    // MARK: Calendar-day arithmetic (DST)

    @Test func addingDaysAcrossDSTSwitchLandsOnSameLocalCalendarDay() {
        var dstCalendar = Calendar(identifier: .gregorian)
        dstCalendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        let beforeSwitch = dstCalendar.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 12))!
        let after = dstCalendar.date(byAdding: .day, value: 3, to: beforeSwitch)!
        let components = dstCalendar.dateComponents([.year, .month, .day], from: after)
        #expect(components.year == 2026)
        #expect(components.month == 3)
        #expect(components.day == 31)

        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: beforeSwitch,
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: beforeSwitch,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: openedRule(days: 3)),
            now: beforeSwitch,
            calendar: dstCalendar
        )
        let result = engine.recommendation(for: input)
        let resultComponents = dstCalendar.dateComponents([.year, .month, .day], from: result.date!)
        #expect(resultComponents.day == 31)
    }

    // MARK: Confidence

    @Test func rangeRuleYieldsMediumConfidence() {
        let rule = ShelfLifeRule(
            id: "test-range",
            categoryID: "dairy",
            storageKind: .fridge,
            condition: .stored,
            typicalDays: 3,
            minimumDays: 3,
            maximumDays: 4,
            classification: .quality,
            source: RuleSource(publisher: "Test", title: "Test", url: "test://", retrievedAt: "2026-08-05"),
            notes: nil
        )
        let input = ShelfLifeInput(
            categoryID: "dairy",
            storageKind: .fridge,
            addedAt: date(2026, 8, 5),
            frozenAt: nil,
            printedDate: nil,
            printedDateKind: nil,
            openedAt: nil,
            manualRecommendationDate: nil,
            ruleset: ruleset(rule: rule),
            now: date(2026, 8, 5),
            calendar: calendar
        )
        let result = engine.recommendation(for: input)
        #expect(result.confidence == .medium)
    }
}
