//
//  NotificationCoordinatorTests.swift
//  UseTests
//
//  Created by Use project contributors on 08/08/2026.
//

import Foundation
import SwiftData
import Testing
@testable import Use

/// Daily-summary coordinator behavior: enable/disable, rescheduling after
/// inventory changes, stale-reminder cancellation, denied permission, and
/// deep-link routing. Everything is deterministic via fakes and a fixed clock.
@MainActor
struct NotificationCoordinatorTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Copenhagen")!
        return calendar
    }()

    private func makeNow() -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 8, day: 8, hour: 10, minute: 0))!
    }

    private func makeEnvironment() throws -> (
        harness: RepositoryHarness,
        scheduler: MockNotificationScheduler,
        coordinator: NotificationCoordinator,
        defaults: UserDefaults
    ) {
        let harness = try RepositoryHarness()
        let defaults = try #require(UserDefaults(suiteName: "UseCoordinator-\(UUID().uuidString)"))
        let scheduler = MockNotificationScheduler()
        let coordinator = NotificationCoordinator(
            scheduler: scheduler,
            clock: FixedClock(makeNow()),
            calendar: calendar,
            defaults: defaults,
            itemProvider: {
                (try? harness.context.fetch(FetchDescriptor<FoodItemRecord>()))?.map(\.dailySummaryInput) ?? []
            }
        )
        return (harness, scheduler, coordinator, defaults)
    }

    private func addUrgentItem(to harness: RepositoryHarness) throws -> FoodItemRecord {
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        return try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: makeNow()
        )
    }

    @Test func refreshWithReminderDisabledSchedulesNothing() async throws {
        let (harness, scheduler, coordinator, _) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)

        await coordinator.refreshAfterInventoryChange()

        #expect(scheduler.scheduled.isEmpty)
    }

    @Test func enableSchedulesNextOccurrenceWithUrgentContent() async throws {
        let (harness, scheduler, coordinator, _) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)

        await coordinator.enableDailySummary(minutes: 18 * 60)

        let scheduled = try #require(scheduler.scheduled.first)
        #expect(scheduler.scheduled.count == DailySummaryPlan.horizonDays)
        #expect(DailySummaryPlan.ownsIdentifier(scheduled.id))
        #expect(Set(scheduler.scheduled.map(\.id)).count == DailySummaryPlan.horizonDays)
        #expect(scheduled.content.urgentCount == 1)
        #expect(scheduled.content.itemNames == ["Milk"])
        let expectedFire = calendar.date(from: DateComponents(year: 2026, month: 8, day: 8, hour: 18, minute: 0))!
        #expect(scheduled.fireDate == expectedFire)
    }

    @Test func enableRequestsAuthorizationOnceWhenNotDetermined() async throws {
        let (harness, scheduler, coordinator, defaults) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)
        scheduler.authorizationStatusOverride = .notDetermined
        scheduler.requestAuthorizationResult = .authorized

        await coordinator.enableDailySummary(minutes: 18 * 60)

        #expect(scheduler.scheduled.count == DailySummaryPlan.horizonDays)
        #expect(defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled))
        #expect(coordinator.authorizationStatus == .authorized)
        #expect(scheduler.authorizationRequests == 1)
    }

    @Test func denialTurnsPreferenceOffAndSchedulesNothing() async throws {
        let (harness, scheduler, coordinator, defaults) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)
        scheduler.authorizationStatusOverride = .denied

        await coordinator.enableDailySummary(minutes: 18 * 60)

        #expect(scheduler.scheduled.isEmpty)
        #expect(defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled) == false)
        #expect(coordinator.authorizationStatus == .denied)
    }

    @Test func disableCancelsPendingSummary() async throws {
        let (harness, scheduler, coordinator, _) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)
        await coordinator.enableDailySummary(minutes: 18 * 60)
        #expect(scheduler.scheduled.count == DailySummaryPlan.horizonDays)

        await coordinator.disableDailySummary()

        #expect(scheduler.cancelledIDs.contains(NotificationCoordinator.dailySummaryID))
        #expect(scheduler.scheduled.isEmpty)
    }

    @Test func inventoryChangeReschedulesWithFreshContent() async throws {
        let (harness, scheduler, coordinator, _) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)
        await coordinator.enableDailySummary(minutes: 18 * 60)

        // Editing so the item becomes fresh must remove the stale reminder.
        let item = try #require(harness.items.first)
        try harness.food.updateItem(
            item,
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: try #require(item.storageUnit),
            compartment: item.compartment,
            quantity: nil,
            dateChoice: .manual(date: calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!, kind: .useBy)
        )
        await coordinator.refreshAfterInventoryChange()

        #expect(scheduler.managedCancellationCount == 2)
        #expect(scheduler.scheduled.isEmpty, "Nothing urgent remains, so no stale reminder fires")

        // Removing the remaining urgent item also cancels.
        let urgent = try addUrgentItem(to: harness)
        await coordinator.refreshAfterInventoryChange()
        #expect(scheduler.scheduled.count == DailySummaryPlan.horizonDays)

        _ = try harness.food.removeItem(urgent, reason: .used)
        await coordinator.refreshAfterInventoryChange()
        #expect(scheduler.managedCancellationCount == 4)
        #expect(scheduler.scheduled.isEmpty)
    }

    @Test func reminderTimeChangeReschedulesAtNewTime() async throws {
        let (harness, scheduler, coordinator, _) = try makeEnvironment()
        _ = try addUrgentItem(to: harness)
        await coordinator.enableDailySummary(minutes: 18 * 60)

        await coordinator.setReminderTime(minutes: 8 * 60)

        let scheduled = try #require(scheduler.scheduled.first)
        // 08:00 already passed today (now is 10:00) -> tomorrow 08:00.
        let expectedFire = calendar.date(from: DateComponents(year: 2026, month: 8, day: 9, hour: 8, minute: 0))!
        #expect(scheduled.fireDate == expectedFire)
    }

    @Test func repositoryHookFiresAfterEveryUrgencyMutation() throws {
        let harness = try RepositoryHarness()
        var calls = 0
        harness.food.onInventoryChange = { calls += 1 }

        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: makeNow()
        )
        try harness.food.updateItem(
            item,
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater
        )
        try harness.food.markOpened(item, openedAt: makeNow())
        try harness.food.setManualRecommendation(item, date: makeNow())
        _ = try harness.food.removeItem(item, reason: .used)
        #expect(calls == 5)
    }

    @Test func repositoryHookDoesNotFireOnFailedCommit() throws {
        let harness = try RepositoryHarness()
        var calls = 0
        harness.food.onInventoryChange = { calls += 1 }

        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        #expect(throws: UseError.self) {
            try harness.food.addItem(
                genericName: "   ",
                categoryID: "dairy",
                brand: nil,
                storageUnit: fridge,
                compartment: nil,
                quantity: nil,
                dateChoice: .reviewLater,
                addedAt: makeNow()
            )
        }
        #expect(calls == 0)
    }

    @Test func pendingRouteIsConsumedExactlyOnce() {
        let (_, _, coordinator, _) = try! makeEnvironment()
        #expect(coordinator.consumePendingRoute() == nil)

        coordinator.pendingRoute = .goingBad
        #expect(coordinator.consumePendingRoute() == .goingBad)
        #expect(coordinator.consumePendingRoute() == nil)
    }

    @Test func clearHistoryKeepsActiveItemsAndBreaksUndo() throws {
        let harness = try RepositoryHarness()
        let fridge = try harness.storage.createUnit(name: "Fridge", kind: .fridge)
        let item = try harness.food.addItem(
            genericName: "Milk",
            categoryID: "dairy",
            brand: nil,
            storageUnit: fridge,
            compartment: nil,
            quantity: nil,
            dateChoice: .reviewLater,
            addedAt: makeNow()
        )
        let undoToken = try harness.food.removeItem(item, reason: .used)
        #expect(harness.history.count == 1)
        #expect(harness.items.isEmpty)

        try harness.food.clearHistory()
        #expect(harness.history.isEmpty)
        #expect(harness.items.isEmpty, "Active inventory is untouched")

        let undone = try harness.food.undoRemoval(undoToken: undoToken)
        #expect(undone == false, "Undo after history reset degrades to a no-op")
    }
}

/// A controllable asynchronous boundary, with no sleeps or wall-clock
/// assumptions. Tests release it after observing the newer intent.
@MainActor
private final class NotificationTestGate {
    private var entered = false
    private var released = false
    private var enteredWaiters: [CheckedContinuation<Void, Never>] = []
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

    func suspend() async {
        entered = true
        for waiter in enteredWaiters { waiter.resume() }
        enteredWaiters.removeAll()
        if released { return }
        await withCheckedContinuation { releaseWaiters.append($0) }
    }

    func waitUntilEntered() async {
        if entered { return }
        await withCheckedContinuation { enteredWaiters.append($0) }
    }

    func release() {
        released = true
        for waiter in releaseWaiters { waiter.resume() }
        releaseWaiters.removeAll()
    }
}

@MainActor
private final class DelayedNotificationScheduler: NotificationScheduling {
    var status: NotificationAuthorizationStatus = .authorized
    var addGate: NotificationTestGate?
    var permissionGate: NotificationTestGate?
    var pending: [String: Date] = [:]
    var addCalls = 0

    func authorizationStatus() async -> NotificationAuthorizationStatus { status }

    func requestAuthorization() async -> NotificationAuthorizationStatus {
        if let gate = permissionGate { await gate.suspend() }
        status = .authorized
        return status
    }

    func scheduleDailySummary(id: String, content: DailySummaryContent, fireDate: Date) async {
        addCalls += 1
        if let gate = addGate {
            addGate = nil
            await gate.suspend()
        }
        pending[id] = fireDate
    }

    func cancelDailySummary(id: String) async { pending.removeValue(forKey: id) }

    func cancelManagedDailySummaries() async {
        pending = pending.filter { !DailySummaryPlan.ownsIdentifier($0.key) }
    }
}

/// Pure scheduler/coordinate tests: no SwiftData, system permissions or
/// actual UN notifications are needed to reproduce these ordering races.
@MainActor
struct NotificationQueueRaceTests {
    private func setup(_ scheduler: DelayedNotificationScheduler) throws -> (NotificationCoordinator, UserDefaults) {
        let defaults = try #require(UserDefaults(suiteName: "UseQueue-\(UUID().uuidString)"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Copenhagen"))
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 8, day: 8, hour: 10)))
        let coordinator = NotificationCoordinator(scheduler: scheduler, clock: FixedClock(now),
                                                  calendar: calendar, defaults: defaults, itemProvider: {
            [DailySummaryInput(name: "Milk", recommendationDate: nil, basis: .requiresReview,
                               classification: .unknown, needsReview: true)]
        })
        return (coordinator, defaults)
    }

    @Test func disableAfterInFlightAddCancelsStaleGeneration() async throws {
        let scheduler = DelayedNotificationScheduler()
        let gate = NotificationTestGate()
        scheduler.addGate = gate
        let (coordinator, defaults) = try setup(scheduler)
        let enable = Task { await coordinator.enableDailySummary(minutes: 18 * 60) }
        await gate.waitUntilEntered()
        let disable = Task { await coordinator.disableDailySummary() }
        for _ in 0..<1000 {
            if !defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled) { break }
            await Task.yield()
        }
        #expect(!defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled))
        gate.release()
        await enable.value
        await disable.value
        #expect(scheduler.pending.isEmpty)
        #expect(scheduler.addCalls == 1, "The old generation stops after its in-flight add")
    }

    @Test func lateAuthorizationCannotReenableAfterDisable() async throws {
        let scheduler = DelayedNotificationScheduler()
        scheduler.status = .notDetermined
        let gate = NotificationTestGate()
        scheduler.permissionGate = gate
        let (coordinator, defaults) = try setup(scheduler)
        let enable = Task { await coordinator.enableDailySummary(minutes: 18 * 60) }
        await gate.waitUntilEntered()
        await coordinator.disableDailySummary()
        gate.release()
        await enable.value
        #expect(!defaults.bool(forKey: NotificationSettingsKeys.dailyReminderEnabled))
        #expect(scheduler.pending.isEmpty)
        #expect(scheduler.addCalls == 0)
    }

    @Test func newerTimeChangeReplacesOnlyManagedGeneration() async throws {
        let scheduler = DelayedNotificationScheduler()
        let gate = NotificationTestGate()
        scheduler.addGate = gate
        scheduler.pending["unrelated"] = Date()
        let (coordinator, defaults) = try setup(scheduler)
        let enable = Task { await coordinator.enableDailySummary(minutes: 18 * 60) }
        await gate.waitUntilEntered()
        let newer = Task { await coordinator.setReminderTime(minutes: 12 * 60) }
        for _ in 0..<1000 {
            if defaults.integer(forKey: NotificationSettingsKeys.dailyReminderTimeMinutes) == 12 * 60 { break }
            await Task.yield()
        }
        #expect(defaults.integer(forKey: NotificationSettingsKeys.dailyReminderTimeMinutes) == 12 * 60)
        gate.release()
        await enable.value
        await newer.value
        let managed = scheduler.pending.filter { DailySummaryPlan.ownsIdentifier($0.key) }
        #expect(managed.count == DailySummaryPlan.horizonDays)
        #expect(managed.values.allSatisfy { coordinator.calendar.component(.hour, from: $0) == 12 })
        #expect(scheduler.pending["unrelated"] != nil)
        #expect(scheduler.addCalls == DailySummaryPlan.horizonDays + 1)
    }
}
