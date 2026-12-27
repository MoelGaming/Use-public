//
//  DailySummaryBuilder.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// A pure input for the daily summary, mapped from persisted records so the
/// builder stays free of SwiftData. See `docs/ARCHITECTURE.md` section 11.
struct DailySummaryInput: Equatable, Sendable {
    let name: String
    let recommendationDate: Date?
    let basis: RecommendationBasis
    let classification: RecommendationClassification
    let needsReview: Bool
}

/// The content for one daily local notification. A summary of urgent items,
/// never one notification per item (PRD-NOT-003).
struct DailySummaryContent: Equatable, Sendable {
    let title: String
    let body: String
    let urgentCount: Int
    let itemNames: [String]
}

/// Deterministically projects the daily use-soon summary for a given local
/// date. Nothing here is a safety verdict; wording stays review-oriented.
enum DailySummaryBuilder {
    /// How many item names the body can list before collapsing to "+N more".
    static let maxNamedItems = 3
    /// Per-name truncation so the notification body stays short.
    static let maxItemNameLength = 24

    /// Builds the summary content for `now`. Returns `nil` when no active
    /// item needs attention, so no reminder is scheduled at all (PRD-NOT-004).
    static func build(
        items: [DailySummaryInput],
        now: Date,
        calendar: Calendar
    ) -> DailySummaryContent? {
        let urgent = items.compactMap { input -> (input: DailySummaryInput, state: FreshnessState)? in
            let projection = FreshnessProjector.project(
                StoredRecommendation(
                    date: input.recommendationDate,
                    basis: input.basis,
                    classification: input.classification,
                    needsReview: input.needsReview
                ),
                now: now,
                calendar: calendar
            )
            switch projection.state {
            case .fresh:
                return nil
            case .requiresReview, .pastRecommendation, .dueToday, .useSoon:
                return (input, projection.state)
            }
        }

        guard !urgent.isEmpty else { return nil }

        let sorted = urgent.sorted { a, b in
            let rankA = GoingBadSorter.urgencyRank(a.state)
            let rankB = GoingBadSorter.urgencyRank(b.state)
            if rankA != rankB { return rankA < rankB }

            let dateA = a.input.recommendationDate ?? .distantFuture
            let dateB = b.input.recommendationDate ?? .distantFuture
            if dateA != dateB { return dateA < dateB }

            return a.input.name.localizedCompare(b.input.name) == .orderedAscending
        }

        let names = sorted.map(\.input.name).prefix(maxNamedItems).map(truncated)
        let remaining = sorted.count - names.count
        let suffix = remaining > 0 ? " and \(remaining) more" : ""
        let body = "\(sorted.count) item\(sorted.count == 1 ? "" : "s") need\(sorted.count == 1 ? "s" : "") attention: \(names.joined(separator: ", "))\(suffix)"

        return DailySummaryContent(
            title: "Use soon",
            body: body,
            urgentCount: sorted.count,
            itemNames: names
        )
    }

    static func truncated(_ name: String) -> String {
        guard name.count > maxItemNameLength else { return name }
        return String(name.prefix(maxItemNameLength - 1)) + "…"
    }
}


/// A bounded local schedule; every entry gets its own projection for the
/// actual fire date. Refresh on launches, foregrounding and inventory edits.
enum DailySummaryPlan {
    static let horizonDays = 14
    static let legacyID = "use.daily-summary"
    private static let prefix = legacyID + ".v2."

    struct Entry: Equatable, Sendable {
        let slot: Int
        let fireDate: Date
        let content: DailySummaryContent
    }

    static func identifier(generation: UUID, slot: Int) -> String {
        "\(prefix)\(generation.uuidString).\(slot)"
    }

    /// Recognize only the legacy single summary and IDs this planner creates.
    static func ownsIdentifier(_ id: String) -> Bool {
        if id == legacyID { return true }
        guard id.hasPrefix(prefix) else { return false }
        let parts = id.dropFirst(prefix.count).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let generation = UUID(uuidString: String(parts[0])),
              let slot = Int(parts[1]), (0..<horizonDays).contains(slot)
        else { return false }
        return identifier(generation: generation, slot: slot) == id
    }

    static func entries(
        items: [DailySummaryInput],
        now: Date,
        calendar: Calendar,
        reminderMinutes: Int
    ) -> [Entry] {
        let minutes = min(max(reminderMinutes, 0), 24 * 60 - 1)
        let components = DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0)
        let today = calendar.startOfDay(for: now)
        var entries: [Entry] = []
        var slot = 0

        // Include today if the reminder time is still ahead, otherwise begin
        // tomorrow. Iterate calendar days, not elapsed 24-hour intervals.
        for offset in 0...horizonDays {
            guard slot < horizonDays else { break }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fireDate = calendar.nextDate(
                    after: day.addingTimeInterval(-1),
                    matching: components,
                    matchingPolicy: .nextTime,
                    repeatedTimePolicy: .first,
                    direction: .forward
                  ),
                  calendar.isDate(fireDate, inSameDayAs: day),
                  fireDate > now
            else { continue }

            if let content = DailySummaryBuilder.build(items: items, now: fireDate, calendar: calendar) {
                entries.append(Entry(slot: slot, fireDate: fireDate, content: content))
            }
            slot += 1
        }
        return entries
    }
}
