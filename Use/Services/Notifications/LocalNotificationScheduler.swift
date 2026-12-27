//
//  LocalNotificationScheduler.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import UserNotifications

/// Production scheduler backed by `UNUserNotificationCenter`. The app
/// schedules a bounded window of one-shot summaries and reschedules on
/// inventory changes to update their projected content
/// (PRD-NOT-004).
final class LocalNotificationScheduler: NotificationScheduling {
    private let center: any UNUserNotificationCenterProtocol
    private let calendar: Calendar

    init(
        center: any UNUserNotificationCenterProtocol = SystemUserNotificationCenter(),
        calendar: Calendar = .current
    ) {
        self.center = center
        self.calendar = calendar
    }

    func authorizationStatus() async -> NotificationAuthorizationStatus {
        let status = await center.authorizationStatus()
        return Self.map(status)
    }

    func requestAuthorization() async -> NotificationAuthorizationStatus {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        return granted ? .authorized : .denied
    }

    func scheduleDailySummary(id: String, content: DailySummaryContent, fireDate: Date) async {
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate),
            repeats: false
        )
        let notificationContent = UNMutableNotificationContent()
        notificationContent.title = content.title
        notificationContent.body = content.body
        notificationContent.sound = .default
        notificationContent.userInfo = ["route": "going-bad"]

        let request = UNNotificationRequest(
            identifier: id,
            content: notificationContent,
            trigger: trigger
        )
        try? await center.add(request)
    }

    func cancelDailySummary(id: String) async {
        center.removePendingNotificationRequests(withIdentifiers: [id])
    }

    func cancelManagedDailySummaries() async {
        let pending = await center.pendingNotificationRequests()
        let managed = pending.map(\.identifier).filter(DailySummaryPlan.ownsIdentifier)
        // The system removes these asynchronously. New generations use
        // different IDs, so a delayed removal cannot cancel newly added ones.
        let identifiers = Set(managed + [DailySummaryPlan.legacyID]).sorted()
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    static func map(_ status: UNAuthorizationStatus) -> NotificationAuthorizationStatus {
        switch status {
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .authorized: .authorized
        case .provisional: .provisional
        case .ephemeral: .authorized
        @unknown default: .notDetermined
        }
    }
}
