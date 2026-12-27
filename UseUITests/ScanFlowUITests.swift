//
//  ScanFlowUITests.swift
//  UseUITests
//
//  Created by Use project contributors on 06/08/2026.
//

import XCTest

/// Barcode scanning + printed-date OCR flows from `docs/TEST_PLAN.md` 5.1,
/// driven entirely through launch-argument mock mode so the simulator never
/// needs a camera. Live camera/OCR behavior is validated on a physical device
/// only (see docs/AI_INSTRUCTIONS.md camera checklist).
final class ScanFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Creates the storage unit used by every scan flow so saved items have a
    /// destination, then returns to Home.
    @MainActor
    private func createUnitAndReturnHome(_ app: XCUIApplication) {
        app.buttons["tab-storage"].tap()
        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirstUnit.waitForExistence(timeout: 10))
        addFirstUnit.tap()

        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText("Fridge")
        app.buttons["save-storage-button"].tap()

        let fridgeRow = app.staticTexts["Fridge"]
        XCTAssertTrue(fridgeRow.waitForExistence(timeout: 10))
        app.buttons["tab-home"].tap()
    }

    @MainActor
    private func launchWithScanMock(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchIsolated(["-USE_SCAN_MODE", "mock"] + args)
        return app
    }

    @MainActor
    func testScanFoundPrefillsAndSaves() {
        let app = launchWithScanMock([
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_NAME", "Yoghurt",
            "-USE_MOCK_LOOKUP_CATEGORY", "dairy",
        ])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))
        app.buttons["no-date-button"].tap()

        let nameField = app.textFields["food-name-field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        XCTAssertEqual(nameField.value as? String, "Yoghurt")
        app.buttons["save-item-button"].tap()

        app.buttons["tab-storage"].tap()
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Yoghurt").waitForExistence(timeout: 10))
    }

    @MainActor
    func testUnknownBarcodeClassifiesThenSaves() {
        let app = launchWithScanMock(["-USE_MOCK_BARCODE", "9990001"])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()

        // Mock barcode is not found, so classify it before continuing.
        let nameField = app.textFields["scan-classify-name-field"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.tap()
        nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12))
        nameField.typeText("Smoked Salmon")
        app.buttons["save-classification-button"].tap()

        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))
        app.buttons["no-date-button"].tap()

        let foodName = app.textFields["food-name-field"]
        XCTAssertTrue(foodName.waitForExistence(timeout: 5))
        XCTAssertEqual(foodName.value as? String, "Smoked Salmon")
        app.buttons["save-item-button"].tap()

        app.buttons["tab-storage"].tap()
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Smoked Salmon").waitForExistence(timeout: 10))
    }

    @MainActor
    func testScannedDateMustBeConfirmedBeforeSave() {
        let app = launchWithScanMock([
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_NAME", "Yoghurt",
            "-USE_MOCK_LOOKUP_CATEGORY", "dairy",
            "-USE_MOCK_DATE_TEXT", "Use by 31.08.2026",
        ])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))

        // OCR candidate surfaced, but is only applied after confirmation.
        app.buttons["date-candidate"].firstMatch.tap()
        XCTAssertTrue(app.buttons["confirm-scanned-date-button"].waitForExistence(timeout: 5))
        app.buttons["confirm-scanned-date-button"].tap()

        let foodName = app.textFields["food-name-field"]
        XCTAssertTrue(foodName.waitForExistence(timeout: 5))
        XCTAssertEqual(foodName.value as? String, "Yoghurt")
        app.buttons["save-item-button"].tap()

        app.buttons["tab-storage"].tap()
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Yoghurt").waitForExistence(timeout: 10))
    }

    @MainActor
    func testUnrecognizedDateFallsBackToManualDate() {
        let app = launchWithScanMock([
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_NAME", "Yoghurt",
            "-USE_MOCK_LOOKUP_CATEGORY", "dairy",
            "-USE_MOCK_DATE_TEXT", "LOT 123",
        ])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))

        // No candidate is suggested: enter a date by hand instead.
        app.buttons["enter-date-manually"].tap()
        XCTAssertTrue(app.buttons["confirm-scanned-date-button"].waitForExistence(timeout: 5))
        app.buttons["confirm-scanned-date-button"].tap()

        XCTAssertTrue(app.textFields["food-name-field"].waitForExistence(timeout: 5))
        app.buttons["save-item-button"].tap()
    }

    @MainActor
    func testCameraDeniedFallsBackToManualEntry() {
        let app = launchWithScanMock(["-USE_MOCK_CAMERA_DENIED"])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()
        XCTAssertTrue(app.buttons["scan-fallback-primary"].waitForExistence(timeout: 10))
        app.buttons["scan-fallback-primary"].tap()

        let foodName = app.textFields["food-name-field"]
        XCTAssertTrue(foodName.waitForExistence(timeout: 5))
        foodName.tap()
        foodName.typeText("Milk")
        app.buttons["save-item-button"].tap()

        app.buttons["tab-storage"].tap()
        app.staticTexts["Fridge"].tap()
        XCTAssertTrue(app.foodGridCard(named: "Milk").waitForExistence(timeout: 10))
    }

    @MainActor
    func testProviderUnavailableAddsManually() {
        let app = launchWithScanMock([
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_UNAVAILABLE",
        ])
        createUnitAndReturnHome(app)

        app.buttons["scan-fab"].tap()
        XCTAssertTrue(app.buttons["scan-fallback-primary"].waitForExistence(timeout: 10))
        app.buttons["scan-fallback-secondary"].tap()

        app.buttons["save-classification-button"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))
        app.buttons["no-date-button"].tap()

        XCTAssertTrue(app.textFields["food-name-field"].waitForExistence(timeout: 5))
        app.buttons["save-item-button"].tap()
    }

    @MainActor
    func testNestedScanCompletesWithoutDismissalOfAddForm() {
        let app = launchWithScanMock([
            "-USE_MOCK_BARCODE", "5701234567890",
            "-USE_MOCK_LOOKUP_NAME", "Yoghurt",
            "-USE_MOCK_LOOKUP_CATEGORY", "dairy",
        ])

        app.buttons["tab-storage"].tap()
        let addMenu = app.buttons["storage-add-menu"]
        XCTAssertTrue(addMenu.waitForExistence(timeout: 10))
        addMenu.tap()
        app.buttons["Add item"].tap()
        XCTAssertTrue(app.buttons["scan-entry-button"].waitForExistence(timeout: 5))
        app.buttons["scan-entry-button"].tap()
        XCTAssertTrue(app.buttons["no-date-button"].waitForExistence(timeout: 10))
        app.buttons["no-date-button"].tap()
        let field = app.textFields["food-name-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Yoghurt")
        XCTAssertTrue(app.buttons["save-item-button"].exists)
        XCTAssertFalse(app.buttons["scan-cancel-button"].exists)
        app.buttons["Cancel"].tap()
    }

    @MainActor
    func testNestedScanCancelLeavesManualDraftIntact() {
        let app = launchWithScanMock([])
        app.buttons["tab-storage"].tap()
        let addMenu = app.buttons["storage-add-menu"]
        XCTAssertTrue(addMenu.waitForExistence(timeout: 10))
        addMenu.tap()
        app.buttons["Add item"].tap()

        let field = app.textFields["food-name-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Manual draft")
        app.buttons["scan-entry-button"].tap()
        XCTAssertTrue(app.buttons["scan-cancel-button"].waitForExistence(timeout: 5))
        app.buttons["scan-cancel-button"].tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, "Manual draft")
        XCTAssertTrue(app.buttons["save-item-button"].exists)
        app.buttons["Cancel"].tap()
    }
}