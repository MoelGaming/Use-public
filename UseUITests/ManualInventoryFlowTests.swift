//
//  ManualInventoryFlowTests.swift
//  UseUITests
//
//  Created by Use project contributors on 05/08/2026.
//

import XCTest

/// End-to-end manual inventory flows from `docs/TEST_PLAN.md` section 4:
/// add, location, removal, and undo. Uses the review-later date path so the
/// flow stays free of DatePicker automation flakiness.
final class ManualInventoryFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCreateUnitAddItemRemoveAndUndo() {
        let app = XCUIApplication()
        app.launchIsolated()

        // Storage tab, empty state -> create a unit.
        app.buttons["tab-storage"].tap()
        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirstUnit.waitForExistence(timeout: 10), "Empty storage state should offer a first unit")
        addFirstUnit.tap()

        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText("Fridge")
        app.buttons["save-storage-button"].tap()

        // Add a compartment from the unit detail.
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

        // Back on the unit list, add an item through the sheet.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()

        let foodNameField = app.textFields["food-name-field"]
        XCTAssertTrue(foodNameField.waitForExistence(timeout: 5))
        foodNameField.tap()
        foodNameField.typeText("Milk")
        app.buttons["save-item-button"].tap()

        // Open the unit again; the item appears in its items list.
        let unitRow = app.staticTexts["Fridge"]
        XCTAssertTrue(unitRow.waitForExistence(timeout: 10))
        unitRow.tap()
        let milkRow = app.foodGridCard(named: "Milk")
        XCTAssertTrue(milkRow.waitForExistence(timeout: 10), "Added item should appear in storage")

        // Open detail and remove with the quickest reason.
        milkRow.tap()
        let removeButton = app.buttons["remove-item-button"]
        XCTAssertTrue(removeButton.waitForExistence(timeout: 5))
        removeButton.tap()
        let usedReason = app.buttons["reason-used"]
        XCTAssertTrue(usedReason.waitForExistence(timeout: 5))
        usedReason.tap()

        // Undo banner appears and restores the item.
        let undoButton = app.buttons["Undo"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 5), "Undo banner should appear after removal")
        undoButton.tap()
        XCTAssertTrue(app.foodGridCard(named: "Milk").waitForExistence(timeout: 10), "Undo should restore the item")
    }

    @MainActor
    func testEmptyHomeSetupAndResumeReachManualEntry() {
        let app = XCUIApplication()
        app.launchIsolated()

        let addItem = app.buttons["home-primary-cta"]
        XCTAssertTrue(addItem.waitForExistence(timeout: 10))
        addItem.tap()
        let fridge = app.buttons["setup-create-fridge"]
        XCTAssertTrue(fridge.waitForExistence(timeout: 5))
        fridge.tap()
        let close = app.buttons["setup-close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()

        // Saved storage, but not a finished onboarding. Resume explicitly.
        let resume = app.buttons["home-continue-setup"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()
        XCTAssertFalse(app.buttons["setup-create-fridge"].exists,
                       "A saved fridge should not be offered for duplicate creation")

        let firstItem = app.buttons["setup-first-item"]
        for _ in 0..<4 where !firstItem.isHittable { app.swipeUp() }
        XCTAssertTrue(firstItem.isHittable)
        firstItem.tap()
        XCTAssertTrue(app.textFields["food-name-field"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()

        // Canceling the first item does not complete setup. Direct Home Add
        // remains available once storage exists.
        app.buttons["setup-close"].tap()
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        app.buttons["home-primary-cta"].tap()
        XCTAssertTrue(app.textFields["food-name-field"].waitForExistence(timeout: 5))
    }
}