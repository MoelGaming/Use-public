//
//  NotificationSchedulerTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Testing
import UserNotifications
@testable import Use

/// Recording fake for `UNUserNotificationCenter`. `UNNotificationSettings`
/// cannot be constructed in tests, so status is faked directly.
final class RecordingNotificationCenter: UNUserNotificationCenterProtocol {
    var delegate: (any UNUserNotificationCenterDelegate)?
    private(set) var addedRequests: [UNNotificationRequest] = []
    private(set) var removedIdentifiers: [String] = []
    var authorizationStatusValue: UNAuthorizationStatus = .authorized
    var grantedResult = true

    func add(_ request: UNNotificationRequest) async throws {
        addedRequests.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedIdentifiers.append(contentsOf: identifiers)
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        addedRequests
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        authorizationStatusValue
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        grantedResult
    }
}

/// Local daily-summary scheduling, cancellation, and authorization mapping.
@MainActor
struct NotificationSchedulerTests {
    private func makeScheduler(
        center: RecordingNotificationCenter,
        calendar: Calendar = .current
    ) -> LocalNotificationScheduler {
        LocalNotificationScheduler(center: center, calendar: calendar)
    }

    @Test func scheduleCreatesSingleSummaryRequestWithContentAndTrigger() async throws {
        let center = RecordingNotificationCenter()
        let calendar = Calendar(identifier: .gregorian)
        let fireDate = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 9, hour: 18, minute: 0)))
        let content = DailySummaryContent(title: "Use soon", body: "2 items need attention: Milk, Yoghurt", urgentCount: 2, itemNames: ["Milk", "Yoghurt"])

        let scheduler = makeScheduler(center: center, calendar: calendar)
        await scheduler.scheduleDailySummary(id: "use.daily-summary", content: content, fireDate: fireDate)

        let request = try #require(center.addedRequests.first)
        #expect(center.addedRequests.count == 1)
        #expect(request.identifier == "use.daily-summary")
        #expect(request.content.title == "Use soon")
        #expect(request.content.body == "2 items need attention: Milk, Yoghurt")
        #expect(request.content.userInfo["route"] as? String == "going-bad")

        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.hour == 18)
        #expect(trigger.dateComponents.minute == 0)
        #expect(trigger.repeats == false)
    }

    @Test func cancelRemovesThePendingIdentifier() async {
        let center = RecordingNotificationCenter()
        let scheduler = makeScheduler(center: center)

        await scheduler.cancelDailySummary(id: "use.daily-summary")

        #expect(center.removedIdentifiers == ["use.daily-summary"])
    }

    @Test func authorizationStatusMapsCenterStatus() async {
        let center = RecordingNotificationCenter()
        let scheduler = makeScheduler(center: center)

        center.authorizationStatusValue = .notDetermined
        #expect(await scheduler.authorizationStatus() == .notDetermined)

        center.authorizationStatusValue = .denied
        #expect(await scheduler.authorizationStatus() == .denied)

        center.authorizationStatusValue = .authorized
        #expect(await scheduler.authorizationStatus() == .authorized)

        center.authorizationStatusValue = .provisional
        #expect(await scheduler.authorizationStatus() == .provisional)
    }

    @Test func requestAuthorizationReturnsGrantedOrDenied() async {
        let center = RecordingNotificationCenter()
        let scheduler = makeScheduler(center: center)

        center.grantedResult = true
        #expect(await scheduler.requestAuthorization() == .authorized)

        center.grantedResult = false
        #expect(await scheduler.requestAuthorization() == .denied)
    }

    @Test func cancelManagedSummariesPreservesUnrelatedPendingRequests() async {
        let center = RecordingNotificationCenter()
        let scheduler = makeScheduler(center: center)
        let content = DailySummaryContent(title: "Use soon", body: "Test", urgentCount: 1, itemNames: ["Milk"])
        let first = DailySummaryPlan.identifier(generation: UUID(), slot: 0)
        let second = DailySummaryPlan.identifier(generation: UUID(), slot: 1)
        let unrelated = "use.daily-summary.v2.not-owned.3"
        for id in [first, second, unrelated, "other-reminder", DailySummaryPlan.legacyID] {
            await scheduler.scheduleDailySummary(id: id, content: content, fireDate: Date())
        }
        await scheduler.cancelManagedDailySummaries()
        #expect(Set(center.removedIdentifiers) == Set([first, second, DailySummaryPlan.legacyID]))
    }

}