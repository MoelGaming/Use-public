//
//  MockNotificationScheduler.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation

/// Recording scheduler used in previews, UI tests, and deterministic unit
/// tests. It never touches `UNUserNotificationCenter`.
@MainActor
final class MockNotificationScheduler: NotificationScheduling {
    struct ScheduledSummary: Equatable, Sendable {
        let id: String
        let content: DailySummaryContent
        let fireDate: Date
    }

    /// Currently pending summaries in scheduling order.
    private(set) var scheduled: [ScheduledSummary] = []
    /// Every cancellation call in order.
    private(set) var cancelledIDs: [String] = []
    private(set) var managedCancellationCount = 0
    private(set) var authorizationRequests = 0
    /// What `authorizationStatus()` reports.
    var authorizationStatusOverride: NotificationAuthorizationStatus = .authorized
    /// What `requestAuthorization()` returns.
    var requestAuthorizationResult: NotificationAuthorizationStatus = .authorized

    init(
        authorizationStatusOverride: NotificationAuthorizationStatus = .authorized,
        requestAuthorizationResult: NotificationAuthorizationStatus = .authorized
    ) {
        self.authorizationStatusOverride = authorizationStatusOverride
        self.requestAuthorizationResult = requestAuthorizationResult
    }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        authorizationStatusOverride
    }

    func requestAuthorization() async -> NotificationAuthorizationStatus {
        authorizationRequests += 1
        authorizationStatusOverride = requestAuthorizationResult
        return requestAuthorizationResult
    }

    func scheduleDailySummary(id: String, content: DailySummaryContent, fireDate: Date) async {
        scheduled.removeAll { $0.id == id }
        scheduled.append(ScheduledSummary(id: id, content: content, fireDate: fireDate))
    }

    func cancelDailySummary(id: String) async {
        cancelledIDs.append(id)
        scheduled.removeAll { $0.id == id }
    }

    func cancelManagedDailySummaries() async {
        managedCancellationCount += 1
        let managed = scheduled.map(\.id).filter(DailySummaryPlan.ownsIdentifier)
        cancelledIDs.append(contentsOf: Set(managed + [DailySummaryPlan.legacyID]).sorted())
        scheduled.removeAll { DailySummaryPlan.ownsIdentifier($0.id) }
    }

}
