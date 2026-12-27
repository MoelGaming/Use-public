//
//  DateTextParserTests.swift
//  UseTests
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation
import Testing
@testable import Use

/// Deterministic printed-date parsing from `docs/PRD_V1.md` section 8 and
/// `docs/TEST_PLAN.md` section 8: European numeric and textual formats, kind
/// inference, missing/2-digit years, batch-code rejection, and confidence.
@MainActor
struct DateTextParserTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    /// "Today" used for year inference.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 8, day: 6, hour: 12))!
    }

    private var parser: DateTextParser {
        DateTextParser(calendar: calendar)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.startOfDay(for: calendar.date(from: DateComponents(year: year, month: month, day: day))!)
    }

    // MARK: Numeric European formats

    @Test func parsesDotsDayFirst() {
        let candidate = parser.bestCandidate(in: "Use by 31.08.2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .useBy)
        #expect(candidate?.confidence == .high)
        #expect(candidate?.yearWasInferred == false)
    }

    @Test func parsesSlashDayFirst() {
        let candidate = parser.bestCandidate(in: "Best before 27/08/2026", now: now)
        #expect(candidate?.date == date(2026, 8, 27))
        #expect(candidate?.kind == .bestBefore)
        #expect(candidate?.confidence == .high)
    }

    @Test func parsesHyphenDayFirst() {
        let candidate = parser.bestCandidate(in: "holdbar til 31-08-2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .useBy)
    }

    @Test func parsesISOYearFirst() {
        let candidate = parser.bestCandidate(in: "BBD 2026-08-31", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .bestBefore)
    }

    @Test func parsesISOYearFirstWithDots() {
        let candidate = parser.bestCandidate(in: "2026.08.31", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
    }

    @Test func rejectsInvalidCalendarDates() {
        #expect(parser.bestCandidate(in: "31.02.2026", now: now) == nil)
        #expect(parser.bestCandidate(in: "30.13.2026", now: now) == nil)
    }

    // MARK: Textual word-month formats (DA, EN, DE, SV)

    @Test func parsesDanishWordMonth() {
        let candidate = parser.bestCandidate(in: "Mindst holdbar: 31. august 2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .bestBefore)
        #expect(candidate?.confidence == .high)
    }

    @Test func parsesGermanWordMonth() {
        let candidate = parser.bestCandidate(in: "Mindestens haltbar bis: 31. August 2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .bestBefore)
    }

    @Test func parsesSwedishWordMonth() {
        let candidate = parser.bestCandidate(in: "Bäst före: 31 augusti 2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .bestBefore)
    }

    @Test func parsesEnglishWordMonth() {
        let candidate = parser.bestCandidate(in: "Best before end: 31st August 2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .bestBefore)
    }

    // MARK: Kind inference

    @Test func useByKeywordsMapToUseBy() {
        #expect(parser.bestCandidate(in: "Zu verbrauchen bis 31.08.2026", now: now)?.kind == .useBy)
        #expect(parser.bestCandidate(in: "À consommer avant le 31.08.2026", now: now)?.kind == .useBy)
        #expect(parser.bestCandidate(in: "Sista förbrukningsdag 31.08.2026", now: now)?.kind == .useBy)
        #expect(parser.bestCandidate(in: "Sidste anvendelsesdag 31.08.2026", now: now)?.kind == .useBy)
        #expect(parser.bestCandidate(in: "EXP 31.08.2026", now: now)?.kind == .useBy)
    }

    @Test func bestBeforeKeywordsMapToBestBefore() {
        #expect(parser.bestCandidate(in: "Best before 31.08.2026", now: now)?.kind == .bestBefore)
        #expect(parser.bestCandidate(in: "Bäst före 31.08.2026", now: now)?.kind == .bestBefore)
        #expect(parser.bestCandidate(in: "BBD 31.08.2026", now: now)?.kind == .bestBefore)
    }

    @Test func longestPhraseWinsForNestedWording() {
        // "mindst holdbar til" contains "holdbar til"; best-before must win.
        let candidate = parser.bestCandidate(in: "Mindst holdbar til: 31.08.2026", now: now)
        #expect(candidate?.kind == .bestBefore)
    }

    @Test func unknownWordingStaysUnknown() {
        let candidate = parser.bestCandidate(in: "31.08.2026", now: now)
        #expect(candidate?.kind == .unknown)
        #expect(candidate?.confidence == .medium)
    }

    // MARK: Missing and ambiguous years

    @Test func missingYearInfersCurrentYearWhenOnOrAfterToday() {
        let candidate = parser.bestCandidate(in: "31.10", now: now)
        #expect(candidate?.date == date(2026, 10, 31))
        #expect(candidate?.yearWasInferred == true)
    }

    @Test func missingYearMovesToNextYearWhenPast() {
        // June 1 has already happened in 2026 -> next year.
        let candidate = parser.bestCandidate(in: "01.06", now: now)
        #expect(candidate?.date == date(2027, 6, 1))
        #expect(candidate?.yearWasInferred == true)
    }

    @Test func twoDigitYearIsInferredAndLowConfidence() {
        let candidate = parser.bestCandidate(in: "31.08.26", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.yearWasInferred == true)
        #expect(candidate?.confidence == .low)
    }

    @Test func twoDigitYearWithKeywordIsMediumConfidence() {
        let candidate = parser.bestCandidate(in: "Use by 31.08.26", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.yearWasInferred == true)
        #expect(candidate?.confidence == .medium)
    }

    @Test func implausibleYearsAreRejected() {
        #expect(parser.bestCandidate(in: "31.08.1999", now: now) == nil)
        #expect(parser.bestCandidate(in: "31.08.2037", now: now) == nil)
    }

    // MARK: Ambiguity and batch codes

    @Test func spaceSeparatedNumericIsAmbiguousAndLowConfidence() {
        let candidate = parser.bestCandidate(in: "31 08 2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.confidence == .low)
    }

    @Test func batchCodesAreRejected() {
        #expect(parser.bestCandidate(in: "LOT 123", now: now) == nil)
        #expect(parser.bestCandidate(in: "P2026 12", now: now) == nil)
        #expect(parser.bestCandidate(in: "7", now: now) == nil)
        #expect(parser.bestCandidate(in: "batch 2026", now: now) == nil)
    }

    @Test func batchCodeNextToDateIsIgnored() {
        let candidate = parser.bestCandidate(in: "Use by 31.08.2026 LOT 7", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .useBy)
    }

    /// Regression: a keyword at the very start of the text used to trap in
    /// `index(before:)` on the string's start index.
    @Test func keywordAtTextStartDoesNotTrap() {
        let candidate = parser.bestCandidate(in: "Use by 31.08.2026", now: now)
        #expect(candidate?.date == date(2026, 8, 31))
        #expect(candidate?.kind == .useBy)

        let bestBefore = parser.bestCandidate(in: "Best before 15.08.2026", now: now)
        #expect(bestBefore?.date == date(2026, 8, 15))
        #expect(bestBefore?.kind == .bestBefore)
    }

    // MARK: Ranking and multiple dates

    @Test func ranksByConfidenceThenKind() {
        let results = parser.parseAll([
            "31.02.2026",          // invalid, ignored
            "31.08.2026",          // unknown kind, medium
            "Use by 31.08.2026",   // high
            "holdbar til 31.08.26",
        ], now: now)
        #expect(results.isEmpty == false)
        #expect(results[0].kind == .useBy)
        #expect(results[0].confidence == .high)
        #expect(results[1].confidence == .medium)
    }

    @Test func multipleDistinctDatesAreReturned() {
        let results = parser.parseAll(
            ["Use by 31.08.2026", "Best before 27.08.2026"],
            now: now
        )
        #expect(results.count == 2)
    }

    @Test func duplicatesAreDeduplicated() {
        let results = parser.parseAll(
            ["31.08.2026", "31/08/2026"],
            now: now
        )
        #expect(results.count == 1)
    }

    @Test func emptyAndGarbageInputYieldsNothing() {
        #expect(parser.parseAll([], now: now).isEmpty)
        #expect(parser.bestCandidate(in: "   ", now: now) == nil)
        #expect(parser.bestCandidate(in: "Fresh milk", now: now) == nil)
    }

    // MARK: Determinism

    @Test func parsingIsDeterministic() {
        let texts = ["holdbar til 31.08.26", "Best before 27.08.2026", "31.08.2026"]
        let first = parser.parseAll(texts, now: now)
        let second = parser.parseAll(texts, now: now)
        #expect(first == second)
    }
}