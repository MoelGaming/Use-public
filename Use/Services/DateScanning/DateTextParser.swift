//
//  DateTextParser.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// Confidence of a parsed printed-date candidate. Low-confidence results are
/// never silently confirmed. See `docs/PRD_V1.md` PRD-DAT-005.
enum DateCandidateConfidence: String, Equatable, Sendable {
    case high
    case medium
    case low
}

/// One recognized printed date. The date kind and the inferred-year flag stay
/// explicit so the user always confirms before anything is saved
/// (PRD-DAT-002, PRD-DAT-005).
struct ParsedDateCandidate: Equatable, Hashable, Sendable {
    let date: Date
    let kind: PrintedDateKind
    let yearWasInferred: Bool
    let confidence: DateCandidateConfidence
    let pattern: String
    let sourceText: String
}

/// Deterministic parser for European printed dates: numeric day-first formats
/// (DD.MM.YYYY, DD/MM/YYYY, DD-MM-YYYY, DD MM YYYY, YYYY-MM-DD, YYYY.MM.DD)
/// and word-month formats in Danish, English, German, and Swedish. Kind
/// keywords map to use-by / best-before; anything else stays an unknown
/// printed date. Batch codes and implausible years are rejected.
///
/// OCR output is always a suggestion: this parser never saves anything.
struct DateTextParser {
    let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    /// Returns the best-ranked candidates across all recognized texts,
    /// highest confidence first, then texts with an explicit kind, then the
    /// original order. Deterministic for a fixed input.
    func parseAll(_ texts: [String], now: Date) -> [ParsedDateCandidate] {
        var ranked: [ParsedDateCandidate] = []
        var seen: Set<CandidateKey> = []

        for text in texts {
            guard let best = bestCandidate(in: text, now: now) else { continue }
            let key = CandidateKey(date: best.date, kind: best.kind)
            if seen.contains(key) { continue }
            seen.insert(key)
            ranked.append(best)
        }

        return ranked.sorted(by: rank)
    }

    /// Best candidate for a single text, or nil when nothing recognizable.
    func bestCandidate(in text: String, now: Date) -> ParsedDateCandidate? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let kind = Self.detectKind(in: trimmed)

        var candidates: [ParsedDateCandidate] = []
        candidates.append(contentsOf: numericCandidates(in: trimmed, kind: kind, now: now))
        candidates.append(contentsOf: textualCandidates(in: trimmed, kind: kind, now: now))
        // `rank` returns "is ordered first", so the best candidate is the
        // sequence *min*, not max (max would return the worst).
        return candidates.min(by: rank)
    }

    // MARK: Candidate extraction

    /// Numeric day-first and ISO candidates.
    private func numericCandidates(in text: String, kind: PrintedDateKind, now: Date) -> [ParsedDateCandidate] {
        var candidates: [ParsedDateCandidate] = []
        for group in Self.numberGroups(in: text) {
            guard let candidate = candidate(for: group, kind: kind, now: now) else { continue }
            candidates.append(candidate)
        }
        return candidates
    }

    /// Word-month candidates in day-first order.
    private func textualCandidates(in text: String, kind: PrintedDateKind, now: Date) -> [ParsedDateCandidate] {
        var candidates: [ParsedDateCandidate] = []
        for month in Self.monthWords {
            guard let match = Self.dayMonthYearRange(in: text, monthWord: month.key) else { continue }
            let day = match.day
            let yearValue: Int? = match.year
            let yearDigits = match.yearDigits

            var components = DateComponents()
            components.day = day
            components.month = month.value

            var inferred = false
            let yearInfo = resolveYear(
                yearValue: yearValue,
                yearDigitCount: yearDigits,
                month: month.value,
                day: day,
                now: now
            )
            guard let resolved = yearInfo else { continue }
            components.year = resolved.year
            inferred = resolved.inferred

            guard let date = makeDate(components: components) else { continue }
            let ambiguous = false
            let confidence = confidence(
                kind: kind,
                hasExplicitYear: resolved.explicit,
                fourDigitYear: yearDigits == 4,
                yearWasInferred: inferred,
                ambiguous: ambiguous
            )
            candidates.append(ParsedDateCandidate(
                date: date,
                kind: kind,
                yearWasInferred: inferred,
                confidence: confidence,
                pattern: "word-month",
                sourceText: text
            ))
        }
        return candidates
    }

    private func candidate(
        for group: NumberGroup,
        kind: PrintedDateKind,
        now: Date
    ) -> ParsedDateCandidate? {
        let day: Int
        let month: Int
        var yearValue: Int?
        var yearDigits: Int?
        var iso = false

        switch group.values.count {
        case 2:
            day = group.values[0]
            month = group.values[1]
            guard isISOYear(group.values[0]) == false else { return nil }
        case 3:
            if isISOYear(group.values[0]) {
                iso = true
                yearValue = group.values[0]
                month = group.values[1]
                day = group.values[2]
                yearDigits = 4
            } else {
                day = group.values[0]
                month = group.values[1]
                yearValue = group.values[2]
                yearDigits = group.valueDigitCount(at: 2)
            }
        default:
            return nil
        }

        guard (1...31).contains(day), (1...12).contains(month) else { return nil }

        let yearInfo = resolveYear(
            yearValue: yearValue,
            yearDigitCount: yearDigits,
            month: month,
            day: day,
            now: now
        )
        guard let resolved = yearInfo else { return nil }

        var components = DateComponents()
        components.day = day
        components.month = month
        components.year = resolved.year
        guard let date = makeDate(components: components) else { return nil }

        let ambiguous = group.ambiguousSeparators
        let confidence = confidence(
            kind: kind,
            hasExplicitYear: resolved.explicit,
            fourDigitYear: yearDigits == 4,
            yearWasInferred: resolved.inferred,
            ambiguous: ambiguous
        )
        return ParsedDateCandidate(
            date: date,
            kind: kind,
            yearWasInferred: resolved.inferred,
            confidence: confidence,
            pattern: iso ? "iso" : "numeric-day-first",
            sourceText: ""
        )
    }

    // MARK: Year resolution

    /// Resolves a possibly-missing or two-digit year against "today".
    /// Deterministic rules:
    /// - Missing year: use the current year when the candidate is on or after
    ///   today, otherwise the next year. Marked as inferred.
    /// - Two-digit year: map to 20YY when that lands within nowYear-1 ...
    ///   nowYear+10, otherwise 19YY. The century is always inferred.
    /// - Four-digit year outside 2000 ... nowYear+10 is rejected.
    private func resolveYear(
        yearValue: Int?,
        yearDigitCount: Int?,
        month: Int,
        day: Int,
        now: Date
    ) -> (year: Int, explicit: Bool, inferred: Bool)? {
        let nowYear = calendar.component(.year, from: now)

        guard let yearValue else {
            var components = calendar.dateComponents([.year, .month, .day], from: now)
            components.day = day
            components.month = month
            var candidate = components.year ?? nowYear
            if let date = calendar.date(from: components),
               calendar.startOfDay(for: date) < calendar.startOfDay(for: now) {
                candidate += 1
            }
            guard candidate <= nowYear + 10 else { return nil }
            return (candidate, false, true)
        }

        if yearValue >= 100 {
            guard yearValue >= 2000, yearValue <= nowYear + 10 else { return nil }
            return (yearValue, true, false)
        }

        let twoDigit = yearValue
        let mapped = 2000 + twoDigit
        if (nowYear - 1)...(nowYear + 10) ~= mapped {
            return (mapped, true, true)
        }
        let mappedLegacy = 1900 + twoDigit
        guard mappedLegacy >= 2000 else { return nil }
        return (mappedLegacy, true, true)
    }

    // MARK: Confidence

    /// Deterministic confidence from the scoring rules:
    /// kind keyword +2, explicit year +1, four-digit year +1, inferred year -1,
    /// ambiguous separators -2. High >= 3, medium == 2, low <= 1.
    private func confidence(
        kind: PrintedDateKind,
        hasExplicitYear: Bool,
        fourDigitYear: Bool,
        yearWasInferred: Bool,
        ambiguous: Bool
    ) -> DateCandidateConfidence {
        var score = 0
        if kind != .unknown { score += 2 }
        if hasExplicitYear { score += 1 }
        if fourDigitYear { score += 1 }
        if yearWasInferred { score -= 1 }
        if ambiguous { score -= 2 }
        if score >= 3 { return .high }
        if score == 2 { return .medium }
        return .low
    }

    // MARK: Helpers

    private func isISOYear(_ value: Int) -> Bool {
        (1000...9999).contains(value)
    }

    /// Validates that the components represent a real calendar date (e.g.
    /// February 30 is rejected).
    private func makeDate(components: DateComponents) -> Date? {
        guard let date = calendar.date(from: components) else { return nil }
        let resolved = calendar.dateComponents([.year, .month, .day], from: date)
        return resolved.year == components.year
            && resolved.month == components.month
            && resolved.day == components.day
            ? date
            : nil
    }

    /// Ranking: confidence first, then explicit kind, then stable order.
    private func rank(_ a: ParsedDateCandidate, _ b: ParsedDateCandidate) -> Bool {
        let aOrder = confidenceOrder(a.confidence)
        let bOrder = confidenceOrder(b.confidence)
        if aOrder != bOrder { return aOrder < bOrder }
        let aKnown = a.kind != .unknown ? 0 : 1
        let bKnown = b.kind != .unknown ? 0 : 1
        if aKnown != bKnown { return aKnown < bKnown }
        return false
    }

    private func confidenceOrder(_ confidence: DateCandidateConfidence) -> Int {
        switch confidence {
        case .high: 0
        case .medium: 1
        case .low: 2
        }
    }

    // MARK: Kind keywords

    /// Maps printed-date wording to the safe kind. Unknown wording always
    /// stays `.unknown`. The longest matching phrase wins so phrases such as
    /// "mindst holdbar til" resolve to best-before rather than the contained
    /// "holdbar til".
    private static func detectKind(in text: String) -> PrintedDateKind {
        let lower = text.lowercased()
        var best: (phrase: String, kind: PrintedDateKind, length: Int)?

        for phrase in useByPhrases where containsPhrase(phrase, in: lower) {
            if best == nil || phrase.count > best!.length {
                best = (phrase, .useBy, phrase.count)
            }
        }
        for phrase in bestBeforePhrases where containsPhrase(phrase, in: lower) {
            if best == nil || phrase.count > best!.length {
                best = (phrase, .bestBefore, phrase.count)
            }
        }
        return best?.kind ?? .unknown
    }

    private static let useByPhrases: [String] = [
        "zu verbrauchen bis",
        "à consommer avant",
        "sista förbrukningsdag",
        "sidste anvendelsesdag",
        "verwendbar bis",
        "use by",
        "use-by",
        "holdbar til",
        "expiry",
        "expires",
        "u.b.",
        "acv",
        "exp",
    ]

    private static let bestBeforePhrases: [String] = [
        "à consommer de préférence avant",
        "at best before end",
        "mindestens haltbar bis",
        "best before",
        "best-before",
        "mindst holdbar",
        "minimum holdbar",
        "bedst før",
        "best før",
        "bäst före",
        "bbd",
        "b.b.",
    ]

    /// Word-boundary phrase match: "exp" must not match inside "experiment".
    private static func containsPhrase(_ phrase: String, in lower: String) -> Bool {
        guard let range = lower.range(of: phrase) else { return false }
        // `index(before:)` must never run against the start index: it traps.
        let isLetter: (String.Index) -> Bool = { index in
            lower[index].isLetter
        }
        let boundaryBefore = range.lowerBound == lower.startIndex
            || !isLetter(lower.index(before: range.lowerBound))
        let after = range.upperBound
        let boundaryAfter = after == lower.endIndex || !isLetter(after)
        return boundaryBefore && boundaryAfter
    }

    // MARK: Month words (DA, EN, DE, SV)

    private static let monthWords: [String: Int] = [
        "january": 1, "januar": 1, "januari": 1, "jan": 1,
        "february": 2, "februar": 2, "feb": 2,
        "march": 3, "marts": 3, "märz": 3, "mars": 3, "mar": 3,
        "april": 4, "apr": 4,
        "may": 5, "maj": 5, "mai": 5,
        "june": 6, "juni": 6, "jun": 6,
        "july": 7, "juli": 7, "jul": 7,
        "august": 8, "augusti": 8, "aug": 8,
        "september": 9, "sep": 9, "sept": 9,
        "october": 10, "oktober": 10, "okt": 10, "oct": 10,
        "november": 11, "nov": 11,
        "december": 12, "dezember": 12, "dez": 12, "dec": 12,
    ]

    /// Finds "day month [year]" in day-first order, tolerating "31.august",
    /// "31. august", "31st of august", and an optional 2- or 4-digit year.
    private static func dayMonthYearRange(
        in text: String,
        monthWord: String
    ) -> (day: Int, year: Int?, yearDigits: Int?)? {
        let pattern = #"(\d{1,2})(?:st|nd|rd|th)?\.?\s*(?:\bof\b\s*)?"#
            + NSRegularExpression.escapedPattern(for: monthWord)
            + #"(?:[\s.,]+(\d{2,4}))?"#
        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.caseInsensitive, .useUnicodeWordBoundaries]
        ) else { return nil }

        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let dayRange = Range(match.range(at: 1), in: text),
              let day = Int(text[dayRange]) else {
            return nil
        }

        var year: Int?
        var yearDigits: Int?
        if match.range(at: 2).location != NSNotFound,
           let yearRange = Range(match.range(at: 2), in: text) {
            year = Int(text[yearRange])
            yearDigits = text[yearRange].count
        }
        return (day, year, yearDigits)
    }

    // MARK: Numeric grouping

    /// A run of 2+ digit values separated by a consistent separators set.
    struct NumberGroup {
        let values: [Int]
        let valueDigitCounts: [Int]
        let ambiguousSeparators: Bool
        let separatorSet: Set<Character>
    }

    private static func numberGroups(in text: String) -> [NumberGroup] {
        let separators: Set<Character> = [".", "/", "-", " "]
        var groups: [NumberGroup] = []

        var current: [Int] = []
        var currentDigits: [Int] = []
        var separatorSet: Set<Character> = []
        var expectNewValue = false

        func flush() {
            if current.count >= 2 {
                groups.append(NumberGroup(
                    values: current,
                    valueDigitCounts: currentDigits,
                    ambiguousSeparators: separatorSet.count > 1
                        || (separatorSet.count == 1 && separatorSet.contains(" ")),
                    separatorSet: separatorSet
                ))
            }
            current = []
            currentDigits = []
            separatorSet = []
            expectNewValue = false
        }

        for character in text {
            if character.isNumber, let digit = Int(String(character)) {
                if expectNewValue || current.isEmpty {
                    current.append(digit)
                    currentDigits.append(1)
                } else {
                    current[current.count - 1] = current[current.count - 1] * 10 + digit
                    currentDigits[currentDigits.count - 1] += 1
                }
                expectNewValue = false
            } else if separators.contains(character), !current.isEmpty {
                separatorSet.insert(character)
                expectNewValue = true
            } else {
                flush()
            }
        }
        flush()
        return groups
    }
}

private struct CandidateKey: Hashable {
    let date: Date
    let kind: PrintedDateKind
}

private extension DateTextParser.NumberGroup {
    func valueDigitCount(at index: Int) -> Int {
        valueDigitCounts.indices.contains(index) ? valueDigitCounts[index] : 0
    }
}
