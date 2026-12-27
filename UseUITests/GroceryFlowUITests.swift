import XCTest

final class GroceryFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testManualAndMockScanSessionCountsAndUndoesOnlyLastAdd() {
        let app = XCUIApplication()
        app.launchIsolated([
            "-USE_SCAN_MODE", "mock",
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_NAME", "Yoghurt",
            "-USE_MOCK_LOOKUP_CATEGORY", "dairy",
        ])

        app.buttons["tab-storage"].tap()
        let addFirst = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirst.waitForExistence(timeout: 10))
        addFirst.tap()
        let unit = app.textFields["unit-name-field"]
        XCTAssertTrue(unit.waitForExistence(timeout: 5))
        unit.tap()
        unit.typeText("Fridge")
        app.buttons["save-storage-button"].tap()
        XCTAssertTrue(app.staticTexts["Fridge"].waitForExistence(timeout: 10))
        app.buttons["tab-home"].tap()

        let entry = app.buttons["grocery-mode-entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.tap()
        let manual = app.buttons["grocery-add-manual"]
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        manual.tap()
        let name = app.textFields["food-name-field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Milk")
        app.buttons["save-item-button"].tap()
        XCTAssertTrue(app.staticTexts["grocery-added-count"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["grocery-added-count"].label.contains("1 added"))

        // A cancelled fresh draft cannot increment the session.
        manual.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(manual.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["grocery-added-count"].label.contains("1 added"))

        app.buttons["grocery-scan-next"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))
        app.buttons["no-date-button"].tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "Yoghurt")
        app.buttons["save-item-button"].tap()
        XCTAssertTrue(app.buttons["grocery-undo-last"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["grocery-added-count"].label.contains("2 added"))

        app.buttons["grocery-undo-last"].tap()
        let confirm = app.buttons["Undo Yoghurt"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(app.staticTexts["grocery-added-count"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["grocery-added-count"].label.contains("1 added"))
        XCTAssertFalse(app.buttons["grocery-undo-last"].exists)
        app.buttons["grocery-done"].tap()

        app.buttons["tab-storage"].tap()
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Milk").waitForExistence(timeout: 10))
        XCTAssertFalse(app.foodGridCard(named: "Yoghurt").exists)
    }
}
