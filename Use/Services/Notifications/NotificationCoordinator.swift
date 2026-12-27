//
//  NotificationCoordinator.swift
//  Use
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import Observation
import UserNotifications

/// Non-SwiftData settings keys for the daily summary (DATA_MODEL §9).
/// The reminder time is stored as minutes since midnight for stable
/// `AppStorage` persistence.
enum NotificationSettingsKeys {
    static let dailyReminderEnabled = "dailyReminderEnabled"
    static let dailyReminderTimeMinutes = "dailyReminderTimeMinutes"
    static let defaultReminderTimeMinutes = 18 * 60

    static func reminderTimeComponents(minutes: Int) -> DateComponents {
        var components = DateComponents()
        components.hour = (minutes / 60) % 24
        components.minute = minutes % 60
        return components
    }
}

/// Owns authorization, scheduling, rescheduling, and notification taps.
/// The app schedules a finite 14-occurrence horizon and replenishes it after
/// inventory changes, launch, or foregrounding (PRD-NOT-004).
@MainActor
@Observable
final class NotificationCoordinator {
    /// Legacy notification ID remains recognized for migration and taps.
    static let dailySummaryID = DailySummaryPlan.legacyID

    let scheduler: any NotificationScheduling
    let clock: any AppClock
    let calendar: Calendar
    private let defaults: UserDefaults
    private let itemProvider: () -> [DailySummaryInput]
    private var refreshGeneration = UUID()
    private var refreshTask: Task<Void, Never>?
    private var permissionIntent = UUID()
    private var permissionRequestWanted = false
    private var permissionFlightID: UUID?
    private var permissionTask: Task<NotificationAuthorizationStatus, Never>?
    private var statusReadID = UUID()

    private(set) var authorizationStatus: NotificationAuthorizationStatus = .notDetermined

    /// Set when the user taps a notification carrying the summary route.
    /// RootView presents it and clears it again.
    var pendingRoute: AppRoute?

    init(
        scheduler: any NotificationScheduling,
        clock: any AppClock,
        calendar: Calendar = .current,
        defaults: UserDefaults = .standard,
        itemProvider: @escaping () -> [DailySummaryInput]
    ) {
        self.scheduler = scheduler
        self.clock = clock
        self.calendar = calendar
        self.defaults = defaults
        self.itemProvider = itemProvider
    }

    /// Rebuild the managed horizon from the latest inventory snapshot.
    func refreshAfterInventoryChange() async {
        await queueRefresh()
    }

    /// Refreshes the cached authorization status for the settings screen.
    func refreshStatus() async {
        let readID = UUID()
        statusReadID = readID
        let status = await scheduler.authorizationStatus()
        guard statusReadID == readID else { return }
        authorizationStatus = status
    }

    /// Only an explicit enable action may request permission. Concurrent
    /// enable actions share a single permission flight; a later disable
    /// invalidates all older consent promises.
    func enableDailySummary(minutes: Int) async {
        let intent = UUID()
        permissionIntent = intent
        permissionRequestWanted = true
        storeReminderTime(minutes)
        let status = await authorizationForEnable()
        guard permissionIntent == intent else { return }
        permissionRequestWanted = false
        statusReadID = UUID()
        authorizationStatus = status
        defaults.set(status == .authorized || status == .provisional,
                     forKey: NotificationSettingsKeys.dailyReminderEnabled)
        await queueRefresh()
    }

    private func authorizationForEnable() async -> NotificationAuthorizationStatus {
        if let permissionTask {
            return await permissionTask.value
        }
        let flight = UUID()
        permissionFlightID = flight
        let task = Task { @MainActor [weak self, scheduler] in
            let status = await scheduler.authorizationStatus()
            if status == .notDetermined, self?.permissionRequestWanted == true {
                return await scheduler.requestAuthorization()
            }
            return status
        }
        permissionTask = task
        let status = await task.value
        if permissionFlightID == flight {
            permissionTask = nil
            permissionFlightID = nil
        }
        return status
    }

    /// A later disable wins even if an earlier system permission dialog or
    /// notification add is still in flight.
    func disableDailySummary() async {
        permissionIntent = UUID()
        permissionRequestWanted = false
        statusReadID = UUID()
        defaults.set(false, forKey: NotificationSettingsKeys.dailyReminderEnabled)
        await queueRefresh()
    }

    /// Adjusting the reminder time reschedules with fresh content.
    func setReminderTime(minutes: Int) async {
        storeReminderTime(minutes)
        await queueRefresh()
    }

    private func storeReminderTime(_ minutes: Int) {
        defaults.set(min(max(minutes, 0), 24 * 60 - 1),
                     forKey: NotificationSettingsKeys.dailyReminderTimeMinutes)
    }

    /// Consumes the pending deep link once. RootView calls this after routing.
    func consumePendingRoute() -> AppRoute? {
        guard let pendingRoute else { return nil }
        self.pendingRoute = nil
        return pendingRoute
    }

    /// Serialize side effects so an obsolete in-flight add finishes before
    /// a newer refresh cancels its generation's IDs. Requests superseded
    /// before execution skip their work entirely.
    private func queueRefresh() async {
        let generation = UUID()
        refreshGeneration = generation
        let previous = refreshTask
        let task = Task { @MainActor [weak self] in
            await previous?.value
            guard let self, self.refreshGeneration == generation else { return }
            await self.performRefresh(generation: generation)
        }
        refreshTask = task
        await task.value
        if refreshGeneration == generation {
            refreshTask = nil
        }
    }

    private func performRefresh(generation: UUID) async {
        await scheduler.cancelManagedDailySummaries()
        guard refreshGeneration == generation else { return }

        let readID = UUID()
        statusReadID = readID
        let status = await scheduler.authorizationStatus()
        guard refreshGeneration == generation else { return }
        if statusReadID == readID { authorizationStatus = status }
        guard defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled),
              status == .authorized || status == .provisional
        else { return }

        let now = clock.now()
        let key = NotificationSettingsKeys.dailyReminderTimeMinutes
        let minutes = defaults.object(forKey: key) == nil
            ? NotificationSettingsKeys.defaultReminderTimeMinutes
            : defaults.integer(forKey: key)
        let entries = DailySummaryPlan.entries(
            items: itemProvider(),
            now: now,
            calendar: calendar,
            reminderMinutes: minutes
        )
        for entry in entries {
            guard refreshGeneration == generation else { return }
            await scheduler.scheduleDailySummary(
                id: DailySummaryPlan.identifier(generation: generation, slot: entry.slot),
                content: entry.content,
                fireDate: entry.fireDate
            )
            // If superseded during the await, the queued latest generation
            // cancels this ID before adding any new ones.
            guard refreshGeneration == generation else { return }
        }
    }
}

extension FoodItemRecord {
    /// Maps a persisted record to the pure summary input. Mapping lives here
    /// so the domain builder stays free of SwiftData.
    var dailySummaryInput: DailySummaryInput {
        DailySummaryInput(
            name: genericName,
            recommendationDate: computedRecommendationDate,
            basis: recommendationBasis,
            classification: recommendationClassification,
            needsReview: needsReview
        )
    }
}

/// Bridges `UNUserNotificationCenterDelegate` callbacks to the coordinator.
/// Kept separate from the coordinator so the observable coordinator does not
/// inherit `NSObject`.
@MainActor
final class NotificationResponseHandler: NSObject, UNUserNotificationCenterDelegate {
    /// Called on the main actor after a daily-summary notification is tapped.
    var onDailySummaryTap: (() -> Void)?

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        await MainActor.run {
            guard DailySummaryPlan.ownsIdentifier(response.notification.request.identifier) else { return }
            self.onDailySummaryTap?()
        }
    }
}