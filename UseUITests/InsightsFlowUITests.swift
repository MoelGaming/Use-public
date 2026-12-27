//
//  InsightsFlowUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 08/08/2026.
//

import XCTest

/// Insights dashboard flows from `docs/TEST_PLAN.md` section 4: removal
/// counts, donated-not-waste, empty state, and history reset. Notification
/// mock mode keeps the run free of `UNUserNotificationCenter` activity.
final class InsightsFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testInsightsCountsRemovalsAndShowEmptyState() {
        let app = XCUIApplication()
        app.launchIsolated()

        // Empty state explains what will appear.
        app.buttons["tab-insights"].tap()
        XCTAssertTrue(
            element(app, "insights-empty-state").waitForExistence(timeout: 10),
            "Fresh installs show the insights empty state"
        )

        // Storage setup.
        app.buttons["tab-storage"].tap()
        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirstUnit.waitForExistence(timeout: 10))
        addFirstUnit.tap()
        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText("Fridge")
        app.buttons["save-storage-button"].tap()
        let createdUnitRow = app.staticTexts["Fridge"]
        XCTAssertTrue(createdUnitRow.waitForExistence(timeout: 10))
        createdUnitRow.tap()
        let addCompartment = app.buttons["add-compartment-button"]
        XCTAssertTrue(addCompartment.waitForExistence(timeout: 10))
        addCompartment.tap()
        let compartmentNameField = app.textFields["compartment-name-field"]
        XCTAssertTrue(compartmentNameField.waitForExistence(timeout: 5))
        compartmentNameField.tap()
        compartmentNameField.typeText("Shelf")
        app.buttons["save-compartment-button"].tap()
        app.navigationBars.buttons.firstMatch.tap()

        // Used once, thrown away once, donated once.
        addItem(app, name: "Milk")
        removeItem(app, name: "Milk", reason: "reason-used")

        addItem(app, name: "Cheese")
        removeItem(app, name: "Cheese", reason: "reason-thrownAway")

        addItem(app, name: "Eggs")
        removeItem(app, name: "Eggs", reason: "reason-donated")

        // Statistics derive from local history only.
        app.buttons["tab-insights"].tap()
        assertCount(app, "insights-used-count", label: "Used, 1")
        assertCount(app, "insights-thrown-away-count", label: "Thrown away, 1")
        assertCount(app, "insights-donated-count", label: "Given away, 1")
        assertCount(app, "insights-expired-count", label: "Past its date, 0")

        // Donated is not waste: used 1 of 2 comparable removals.
        let bar = element(app, "insights-waste-bar")
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue(bar.value as? String == "Used 1 of 2 tracked removals")
    }

    @MainActor
    func testClearHistoryResetsInsightsAndKeepsInventory() {
        let app = XCUIApplication()
        app.launchIsolated()

        // Create storage and one item, then remove it.
        app.buttons["tab-storage"].tap()
        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirstUnit.waitForExistence(timeout: 10))
        addFirstUnit.tap()
        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText("Fridge")
        app.buttons["save-storage-button"].tap()
        XCTAssertTrue(app.staticTexts["Fridge"].waitForExistence(timeout: 10))
        addItem(app, name: "Milk")
        removeItem(app, name: "Milk", reason: "reason-used")
        addItem(app, name: "Cheese")

        app.buttons["tab-insights"].tap()
        assertCount(app, "insights-used-count", label: "Used, 1")

        // Clear history from Settings with confirmation.
        app.buttons["tab-home"].tap()
        let settings = app.buttons["settings-button"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let clearHistory = app.buttons["clear-history-button"]
        XCTAssertTrue(clearHistory.waitForExistence(timeout: 5))
        clearHistory.tap()
        let confirm = app.buttons["Clear history"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Destructive action requires confirmation")
        confirm.tap()
        XCTAssertTrue(app.buttons["OK"].waitForExistence(timeout: 5))
        app.buttons["OK"].tap()
        app.buttons["Done"].tap()

        // The dashboard is empty again; active inventory is untouched.
        app.buttons["tab-insights"].tap()
        XCTAssertTrue(element(app, "insights-empty-state").waitForExistence(timeout: 10))
        app.buttons["tab-storage"].tap()
        XCTAssertTrue(app.staticTexts["Fridge"].waitForExistence(timeout: 10))
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Cheese").waitForExistence(timeout: 10), "Active inventory survives history reset")
    }

    @MainActor
    private func addItem(_ app: XCUIApplication, name: String) {
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()
        let foodNameField = app.textFields["food-name-field"]
        XCTAssertTrue(foodNameField.waitForExistence(timeout: 5))
        foodNameField.tap()
        foodNameField.typeText(name)
        app.buttons["save-item-button"].tap()
        XCTAssertTrue(app.buttons["storage-add-menu"].waitForExistence(timeout: 10), "Back at the unit list after adding")
    }

    @MainActor
    private func removeItem(_ app: XCUIApplication, name: String, reason: String) {
        let unitRow = app.staticTexts["Fridge"]
        XCTAssertTrue(unitRow.waitForExistence(timeout: 10))
        unitRow.tap()
        let itemRow = app.foodGridCard(named: name)
        XCTAssertTrue(itemRow.waitForExistence(timeout: 10))
        itemRow.tap()
        let removeButton = app.buttons["remove-item-button"]
        XCTAssertTrue(removeButton.waitForExistence(timeout: 5))
        removeButton.tap()
        let reasonButton = app.buttons[reason]
        XCTAssertTrue(reasonButton.waitForExistence(timeout: 5))
        reasonButton.tap()
        app.navigationBars.buttons.firstMatch.tap()
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    @MainActor
    private func assertCount(_ app: XCUIApplication, _ identifier: String, label: String) {
        let countElement = element(app, identifier)
        XCTAssertTrue(countElement.waitForExistence(timeout: 10), "Missing \(identifier)")
        XCTAssertEqual(countElement.label, label)
    }
}
