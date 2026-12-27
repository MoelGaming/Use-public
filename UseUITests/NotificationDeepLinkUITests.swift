//
//  NotificationDeepLinkUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 08/08/2026.
//

import XCTest

/// PRD-NOT-004: tapping a daily summary notification opens relevant content
/// (Going Bad). A real local notification cannot be tapped in the simulator,
/// so the launch-argument mock tap seeds the same deep-link state the
/// notification delegate produces.
final class NotificationDeepLinkUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testNotificationTapOpensGoingBadSheet() {
        let app = XCUIApplication()
        app.launchIsolated(["-USE_MOCK_NOTIFICATION_TAP"])

        let goingBadBar = app.navigationBars["Going Bad"]
        XCTAssertTrue(
            goingBadBar.waitForExistence(timeout: 10),
            "Tapping the summary opens Going Bad"
        )
        XCTAssertTrue(app.staticTexts["Nothing here"].waitForExistence(timeout: 5))

        let done = app.buttons["going-bad-done-button"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(goingBadBar.waitForNonExistence(timeout: 5), "Done dismisses the sheet")
    }
}

private extension XCUIElement {
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}