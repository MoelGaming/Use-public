//
//  MealsFlowUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 08/08/2026.
//

import XCTest

/// End-to-end Meals flows from `docs/TEST_PLAN.md` section 4. The bundled
/// content is deterministic, so after seeding tomatoes and onions the
/// matching is stable and the pill values are assertable.
final class MealsFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEmptyInventoryShowsGuidance() {
        let app = freshApp()
        app.buttons["tab-meals"].tap()
        XCTAssertTrue(
            waitExistence(app.staticTexts["Add food to get ideas"]),
            "Empty Meals should explain how recipes appear"
        )
    }

    @MainActor
    func testAlmostPossibleSurfacesMissingIngredients() {
        let app = freshApp()

        // Create a storage unit so items can be added.
        app.buttons["tab-storage"].tap()
        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(waitExistence(addFirstUnit))
        addFirstUnit.tap()
        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText("Fridge")
        app.buttons["save-storage-button"].tap()

        // Open the new unit so the compartment toolbar appears.
        let unitRow = app.staticTexts["Fridge"]
        XCTAssertTrue(unitRow.waitForExistence(timeout: 10))
        unitRow.tap()
        let addCompartment = app.buttons["add-compartment-button"]
        XCTAssertTrue(waitExistence(addCompartment))
        addCompartment.tap()
        let compartmentNameField = app.textFields["compartment-name-field"]
        XCTAssertTrue(compartmentNameField.waitForExistence(timeout: 5))
        compartmentNameField.tap()
        compartmentNameField.typeText("Shelf")
        app.buttons["save-compartment-button"].tap()

        // Back on the unit list before opening the add menu.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["storage-add-menu"].waitForExistence(timeout: 10))
        addItem(named: "Eggs", app: app)
        addItem(named: "Løg", app: app)

        // Meals matches against inventory and shows an Almost Possible row.
        app.buttons["tab-meals"].tap()
        XCTAssertTrue(
            waitExistence(app.staticTexts["Almost Possible"], firstTimeout: 15),
            "Almost Possible section should appear"
        )
        // Scrambled eggs needs eggs (present) and butter+salt (missing).
        let card = app.buttons
            .matching(NSPredicate(format: "label CONTAINS %@", "Røræg, 1 of 3"))
            .firstMatch
        XCTAssertTrue(waitExistence(card, firstTimeout: 5), "recipe card never appeared")
        XCTAssertTrue(card.label.contains("1 of 3"), "Card label should expose the 1/3 coverage")

        // Missing and uncertain lines are explicit on the combined label.
        XCTAssertTrue(card.label.contains("Missing: Butter, Salt"), "Card must list missing ingredients")

        card.tap()
        XCTAssertTrue(
            app.buttons["recipe-detail-done-button"].waitForExistence(timeout: 5),
            "Ingredient detail sheet should open"
        )
    }

    /// Every launch starts with an empty fixture and mock notifications.
    private func freshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchIsolated()
        return app
    }

    /// Cold simulators launch the first app slowly; give every awaited
    /// element a generous second chance before failing.
    private func waitExistence(
        _ element: XCUIElement,
        firstTimeout: TimeInterval = 12,
        retryTimeout: TimeInterval = 25
    ) -> Bool {
        if element.waitForExistence(timeout: firstTimeout) { return true }
        return element.waitForExistence(timeout: retryTimeout)
    }

    @MainActor
    private func addItem(named name: String, app: XCUIApplication) {
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()
        let field = app.textFields["food-name-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(name)
        app.buttons["save-item-button"].tap()
    }
}