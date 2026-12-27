//
//  NotificationSettingsFlowUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 08/08/2026.
//

import XCTest

/// Daily-summary preference flow from `docs/TEST_PLAN.md` section 4. Runs in
/// mock notification mode so no real system permission prompt appears and no
/// `UNUserNotificationCenter` request is made in the simulator.
final class NotificationSettingsFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchNotificationMock(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchIsolated(extra)
        return app
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        let settingsButton = app.buttons["settings-button"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settingsButton.tap()
    }

    @MainActor
    func testEnableShowsExplanationThenTimePicker() {
        let app = launchNotificationMock()
        openSettings(app)

        let toggle = app.switches["daily-summary-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()

        // Explanation precedes any permission request (PRIVACY §4).
        let allow = app.buttons["Allow daily summary"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5), "Explanation should appear before enabling")
        allow.tap()

        let timePicker = app.datePickers["reminder-time-picker"]
        XCTAssertTrue(timePicker.waitForExistence(timeout: 10), "Time picker appears once the summary is on")
    }

    @MainActor
    func testDisableAllTurnsOffReminders() {
        let app = launchNotificationMock()
        openSettings(app)

        let toggle = app.switches["daily-summary-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let allow = app.buttons["Allow daily summary"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        allow.tap()

        let timePicker = app.datePickers["reminder-time-picker"]
        XCTAssertTrue(timePicker.waitForExistence(timeout: 10))

        toggle.tap()
        XCTAssertTrue(timePicker.waitForNonExistence(timeout: 5), "Disabling hides the reminder time")
    }

    @MainActor
    func testDeniedShowsOpenSettingsInsteadOfScheduling() {
        let app = launchNotificationMock(["-USE_MOCK_NOTIFICATION_DENIED"])
        openSettings(app)

        let toggle = app.switches["daily-summary-toggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let allow = app.buttons["Allow daily summary"]
        XCTAssertTrue(allow.waitForExistence(timeout: 5))
        allow.tap()

        // In-app behavior must not degrade: the denied state offers a route
        // to system settings instead of scheduling.
        let openSettingsButton = app.buttons["notification-open-settings-button"]
        XCTAssertTrue(openSettingsButton.waitForExistence(timeout: 10))
        XCTAssertFalse(app.datePickers["reminder-time-picker"].exists)
    }
}

private extension XCUIElement {
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
