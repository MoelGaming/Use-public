//
//  InsightsStatistics.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// A pure input for statistics, derived from a durable history record.
/// Statistics are computed only from local history (PRD-INS-001).
struct HistoryEventInput: Equatable, Sendable {
    let categoryID: String
    let removalReason: RemovalReason
    let removedAt: Date
}

/// A category with the number of times its items were wasted.
struct CategoryWasteCount: Equatable, Sendable {
    let categoryID: String
    let count: Int
}

/// Local removal statistics. No money or environmental-savings claims are
/// ever derived from these numbers (PRD-INS-003).
struct InsightsStatistics: Equatable, Sendable {
    let usedCount: Int
    let thrownAwayCount: Int
    let expiredCount: Int
    let donatedCount: Int
    /// Thrown away plus expired. Donated is not waste.
    let wastedCount: Int
    /// used / (used + wasted). Nil when there is nothing to compare.
    let usedFraction: Double?
    /// Frequently wasted categories once enough data exists; empty otherwise.
    let topWastedCategories: [CategoryWasteCount]
    /// Consecutive calendar days ending today with at least one used item.
    let usedStreakDays: Int
    /// Used events within the trailing 7-day window (inclusive of today).
    let usedThisWeek: Int
    /// Wasted events within the trailing 7-day window.
    let wastedThisWeek: Int
}

/// Deterministic, calendar-based aggregation over history events.
enum InsightsCalculator {
    /// Waste events needed before category trends are shown.
    static let minimumWasteEventsForCategories = 5
    /// Maximum number of categories shown.
    static let maximumWastedCategories = 3
    /// A category must have at least this many waste events to be shown.
    static let minimumEventsPerCategory = 2
    /// Trailing window for the weekly totals, in days, including today.
    static let weekWindowDays = 7

    static func calculate(
        events: [HistoryEventInput],
        now: Date,
        calendar: Calendar
    ) -> InsightsStatistics {
        var used = 0
        var thrownAway = 0
        var expired = 0
        var donated = 0
        var wastedByCategory: [String: Int] = [:]

        let today = calendar.startOfDay(for: now)
        let weekStart = calendar.date(byAdding: .day, value: -(weekWindowDays - 1), to: today) ?? today
        var usedThisWeek = 0
        var wastedThisWeek = 0

        for event in events {
            switch event.removalReason {
            case .used:
                used += 1
            case .thrownAway:
                thrownAway += 1
                wastedByCategory[event.categoryID, default: 0] += 1
            case .expired:
                expired += 1
                wastedByCategory[event.categoryID, default: 0] += 1
            case .donated:
                donated += 1
            }

            let eventDay = calendar.startOfDay(for: event.removedAt)
            if eventDay >= weekStart && eventDay <= today {
                switch event.removalReason {
                case .used:
                    usedThisWeek += 1
                case .thrownAway, .expired:
                    wastedThisWeek += 1
                case .donated:
                    break
                }
            }
        }

        let wasted = thrownAway + expired
        let usedFraction: Double?
        let comparable = used + wasted
        if comparable == 0 {
            usedFraction = nil
        } else {
            usedFraction = Double(used) / Double(comparable)
        }

        let categories = Self.topWastedCategories(
            wastedByCategory,
            totalWaste: wasted,
            calendar: calendar
        )

        return InsightsStatistics(
            usedCount: used,
            thrownAwayCount: thrownAway,
            expiredCount: expired,
            donatedCount: donated,
            wastedCount: wasted,
            usedFraction: usedFraction,
            topWastedCategories: categories,
            usedStreakDays: usedStreak(events: events, today: today, calendar: calendar),
            usedThisWeek: usedThisWeek,
            wastedThisWeek: wastedThisWeek
        )
    }

    /// Categories are shown only when enough waste data exists. Sorting is by
    /// count descending with a name tie-break so results stay deterministic.
    private static func topWastedCategories(
        _ byCategory: [String: Int],
        totalWaste: Int,
        calendar: Calendar
    ) -> [CategoryWasteCount] {
        guard totalWaste >= minimumWasteEventsForCategories else { return [] }

        return byCategory
            .filter { $0.value >= minimumEventsPerCategory }
            .map { CategoryWasteCount(categoryID: $0.key, count: $0.value) }
            .sorted { a, b in
                if a.count != b.count { return a.count > b.count }
                return a.categoryID.localizedCompare(b.categoryID) == .orderedAscending
            }
            .prefix(maximumWastedCategories)
            .map { $0 }
    }

    /// Days in a row ending today where at least one item was used. A day
    /// with no used event breaks the streak.
    private static func usedStreak(
        events: [HistoryEventInput],
        today: Date,
        calendar: Calendar
    ) -> Int {
        var streak = 0
        var day = today
        var usedDays: Set<Date> = []

        for event in events where event.removalReason == .used {
            usedDays.insert(calendar.startOfDay(for: event.removedAt))
        }

        while usedDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}
