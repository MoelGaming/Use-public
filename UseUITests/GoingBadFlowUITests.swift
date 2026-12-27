//
//  GoingBadFlowUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 05/08/2026.
//

import XCTest

/// End-to-end Going Bad and Mark as Opened flows from `docs/TEST_PLAN.md`
/// section 4. Uses the review-later date path so no DatePicker automation is
/// needed; the item surfaces as "requires review".
final class GoingBadFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGoingBadSurfacesReviewAndOpenedSheet() {
        let app = XCUIApplication()
        app.launchIsolated()

        // Create a fridge so the item has a valid storage location.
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
        compartmentNameField.typeText("Shelf")
        app.buttons["save-compartment-button"].tap()

        // Add a review-later item.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()
        let foodNameField = app.textFields["food-name-field"]
        XCTAssertTrue(foodNameField.waitForExistence(timeout: 5))
        foodNameField.tap()
        foodNameField.typeText("Milk")
        app.buttons["save-item-button"].tap()

        // Home surfaces the needs-attention entry and pushes Going Bad.
        app.buttons["tab-home"].tap()
        let goingBadLink = app.buttons["home-going-bad-link"]
        XCTAssertTrue(goingBadLink.waitForExistence(timeout: 10))
        goingBadLink.tap()

        let milkRow = app.staticTexts["Milk"]
        XCTAssertTrue(milkRow.waitForExistence(timeout: 5), "Going Bad list should show the item")
        XCTAssertTrue(app.staticTexts["Review needed"].waitForExistence(timeout: 5))

        // Detail offers Mark as opened for an unopened fridge item.
        milkRow.tap()
        let markOpened = app.buttons["mark-opened-button"]
        XCTAssertTrue(markOpened.waitForExistence(timeout: 5))
        markOpened.tap()
        let saveOpened = app.buttons["save-opened-date-button"]
        XCTAssertTrue(saveOpened.waitForExistence(timeout: 5), "Opened date sheet should appear")
        saveOpened.tap()
    }
}