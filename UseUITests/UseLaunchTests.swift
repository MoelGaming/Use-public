//
//  UseLaunchTests.swift
//  UseUITests
//
//  Created by Use project contributors on 04/08/2026.
//

import XCTest

final class UseLaunchTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testAppLaunchesAndShowsPrimaryTabs() {
        let app = XCUIApplication()
        app.launchIsolated()

        XCTAssertTrue(app.buttons["tab-home"].waitForExistence(timeout: 10), "Tab bar should appear after launch")
        XCTAssertTrue(app.buttons["tab-home"].exists)
        XCTAssertTrue(app.buttons["tab-storage"].exists)
        XCTAssertTrue(app.buttons["tab-meals"].exists)
        XCTAssertTrue(app.buttons["tab-insights"].exists)
        XCTAssertTrue(app.buttons["scan-fab"].exists, "Scan action must be reachable from every tab")
    }
    @MainActor
    func testRelaunchStartsFreshInventoryAndPreferences() {
        let app = XCUIApplication()
        app.launchIsolated()
        app.buttons["tab-storage"].tap()
        let addFirst = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirst.waitForExistence(timeout: 10))
        addFirst.tap()
        let name = app.textFields["unit-name-field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Isolated fixture")
        app.buttons["save-storage-button"].tap()
        XCTAssertTrue(app.staticTexts["Isolated fixture"].waitForExistence(timeout: 10))
        app.buttons["tab-home"].tap()
        app.buttons["settings-button"].tap()
        let lookup = app.switches["online-lookup-toggle"]
        XCTAssertTrue(lookup.waitForExistence(timeout: 5))
        XCTAssertEqual(lookup.value as? String, "0")
        lookup.tap()
        XCTAssertEqual(lookup.value as? String, "1")
        app.terminate()

        // Same launch arguments, new in-memory container and settings suite.
        app.launchIsolated()
        app.buttons["tab-storage"].tap()
        XCTAssertTrue(app.buttons["add-first-unit-button"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Isolated fixture"].exists)
        app.buttons["tab-home"].tap()
        app.buttons["settings-button"].tap()
        XCTAssertTrue(lookup.waitForExistence(timeout: 5))
        XCTAssertEqual(lookup.value as? String, "0")
    }
}

/// One launch path for every UI suite. No simulator uninstall, data wipe or
/// dependence on test order. This fixture is supported by DEBUG simulator builds.
@MainActor
extension XCUIApplication {
    func launchIsolated(_ extra: [String] = []) {
#if DEBUG && targetEnvironment(simulator)
        launchArguments = ["-USE_UI_TEST_ISOLATED_STORE", "-USE_NOTIFICATION_MODE", "mock"] + extra
        launch()
#else
        XCTFail("Isolated UI tests require a DEBUG simulator build; refusing to launch against a real store.")
#endif
    }

    /// The grid combines name and date status into one accessible label.
    func foodGridCard(named name: String) -> XCUIElement {
        descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "\(name), "))
            .firstMatch
    }
}
