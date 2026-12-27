//
//  NotificationScheduling.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import UserNotifications

/// Authorization state surfaced to the UI, mirroring `UNAuthorizationStatus`.
enum NotificationAuthorizationStatus: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
    case provisional
}

/// Thin adapter over `UNUserNotificationCenter` so the local scheduler can be
/// tested deterministically with a recording fake. `UNUserNotificationCenter`
/// itself cannot be subclassed or injected, and `UNNotificationSettings`
/// has no public initializer, so status is surfaced as `UNAuthorizationStatus`.
protocol UNUserNotificationCenterProtocol: AnyObject {
    var delegate: (any UNUserNotificationCenterDelegate)? { get set }
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func pendingNotificationRequests() async -> [UNNotificationRequest]
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
}

/// Production adapter backed by `UNUserNotificationCenter.current()`.
final class SystemUserNotificationCenter: UNUserNotificationCenterProtocol {
    private let center = UNUserNotificationCenter.current()

    var delegate: (any UNUserNotificationCenterDelegate)? {
        get { center.delegate }
        set { center.delegate = newValue }
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests()
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }
}

/// Schedules local daily summaries. One summary per day, never one per item.
/// The scheduler receives a projection, not raw persistent records
/// (`docs/ARCHITECTURE.md` section 11).
protocol NotificationScheduling: AnyObject {
    func authorizationStatus() async -> NotificationAuthorizationStatus
    func requestAuthorization() async -> NotificationAuthorizationStatus
    func scheduleDailySummary(id: String, content: DailySummaryContent, fireDate: Date) async
    func cancelDailySummary(id: String) async
    func cancelManagedDailySummaries() async
}
