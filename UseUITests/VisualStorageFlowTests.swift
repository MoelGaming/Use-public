//
//  VisualStorageFlowTests.swift
//  UseUITests
//
//  Created by Use project contributors on 05/08/2026.
//

import XCTest

/// End-to-end visual storage flows from `docs/TEST_PLAN.md` section 4:
/// zone selector, accessible move without drag, list alternative, occupied
/// deletion guard, layout editor mode, and drag movement.
final class VisualStorageFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testListMoveUpdatesZoneAndPersists() {
        let app = XCUIApplication()
        app.launchIsolated()

        let unitName = "Fridge"
        createUnitWithTwoZonesAndUnassignedItem(app: app, unitName: unitName)

        // The unassigned area is selected by default and shows the item grid.
        let milk = app.foodGridCard(named: "Milk")
        XCTAssertTrue(milk.waitForExistence(timeout: 10), "New item should appear in the unassigned zone grid")

        // Switch to the list alternative and move without dragging.
        let listSegment = app.buttons["List"]
        XCTAssertTrue(listSegment.waitForExistence(timeout: 5))
        listSegment.tap()

        let moveButton = app.buttons["move-item-button"]
        XCTAssertTrue(moveButton.waitForExistence(timeout: 5), "List rows must offer a Move button")
        moveButton.tap()

        let shelfChoice = app.buttons["move-to-zone-shelf"]
        XCTAssertTrue(shelfChoice.waitForExistence(timeout: 5), "Move sheet should list every zone")
        shelfChoice.tap()

        // Movement is persisted: the item now appears under Shelf.
        let shelfCard = app.buttons["zone-card-shelf"]
        XCTAssertTrue(shelfCard.waitForExistence(timeout: 10))
        shelfCard.tap()
        XCTAssertTrue(app.staticTexts["Milk"].waitForExistence(timeout: 10), "Moved item should appear under Shelf")

        app.buttons["zone-card-unassigned"].tap()
        XCTAssertFalse(app.staticTexts["Milk"].exists, "Unassigned zone should be empty after the move")
    }

    @MainActor
    func testDeletingOccupiedZoneIsBlocked() {
        let app = XCUIApplication()
        app.launchIsolated()

        let unitName = "Fridge"
        createUnitWithTwoZonesAndUnassignedItem(app: app, unitName: unitName)

        // Occupy the Shelf zone through the accessible move path.
        app.buttons["List"].tap()
        let moveButton = app.buttons["move-item-button"]
        XCTAssertTrue(moveButton.waitForExistence(timeout: 5))
        moveButton.tap()
        let shelfChoice = app.buttons["move-to-zone-shelf"]
        XCTAssertTrue(shelfChoice.waitForExistence(timeout: 5))
        shelfChoice.tap()

        // Attempt deletion from the zone card context menu.
        let shelfCard = app.buttons["zone-card-shelf"]
        XCTAssertTrue(shelfCard.waitForExistence(timeout: 10))
        shelfCard.press(forDuration: 1.2)
        let deleteMenu = app.buttons["Delete"]
        XCTAssertTrue(deleteMenu.waitForExistence(timeout: 5), "Context menu should offer Delete")
        deleteMenu.tap()

        let confirmDelete = app.buttons["Delete"]
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5), "Confirmation dialog should require confirmation")
        confirmDelete.tap()

        let alert = app.alerts["Could not delete"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "Occupied zones cannot be deleted")
        XCTAssertTrue(alert.staticTexts["\"Shelf\" still contains items. Move or remove them first."].exists)
        alert.buttons["OK"].tap()

        // The item stays in place.
        shelfCard.tap()
        XCTAssertTrue(app.staticTexts["Milk"].waitForExistence(timeout: 10), "Item must remain after blocked deletion")
    }

    @MainActor
    func testLayoutEditorIsASeparateModeAndSaves() {
        let app = XCUIApplication()
        app.launchIsolated()

        let unitName = "Fridge"
        createUnitWithTwoZonesAndUnassignedItem(app: app, unitName: unitName)

        // Layout editing opens as its own sheet with save and cancel.
        let editLayout = app.buttons["edit-layout-button"]
        XCTAssertTrue(editLayout.waitForExistence(timeout: 10))
        editLayout.tap()
        XCTAssertTrue(app.navigationBars["Edit layout"].waitForExistence(timeout: 5), "Layout editing must be a distinct mode")

        app.buttons["save-layout-button"].tap()
        XCTAssertTrue(app.buttons["zone-card-shelf"].waitForExistence(timeout: 10), "Saving returns to the zone map")
    }

    /// Coordinate-based drag; known to be sensitive to timing and layout,
    /// so it is the only flaky-prone gesture test. The accessible move tests
    /// above cover the same repository path deterministically.
    @MainActor
    func testDragMovesItemBetweenZones() {
        let app = XCUIApplication()
        app.launchIsolated()

        let unitName = "Fridge"
        createUnitWithTwoZonesAndUnassignedItem(app: app, unitName: unitName)

        let milk = app.foodGridCard(named: "Milk")
        XCTAssertTrue(milk.waitForExistence(timeout: 10))

        let drawerCard = app.buttons["zone-card-drawer"]
        XCTAssertTrue(drawerCard.waitForExistence(timeout: 5))

        let start = milk.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = drawerCard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 1.0, thenDragTo: end)

        drawerCard.tap()
        XCTAssertTrue(app.foodGridCard(named: "Milk").waitForExistence(timeout: 10), "Dragged item should land in Drawer")
        app.buttons["zone-card-unassigned"].tap()
        XCTAssertFalse(app.foodGridCard(named: "Milk").exists, "Dragging must leave the source zone")
    }

    // MARK: Setup

    /// Creates a unit with two zones ("Shelf", "Drawer") and one unassigned
    /// item ("Milk"), leaving the unit detail screen open. The isolated
    /// fixture and empty starting layout keep zone ordering deterministic.
    @MainActor
    private func createUnitWithTwoZonesAndUnassignedItem(app: XCUIApplication, unitName: String) {
        app.buttons["tab-storage"].tap()

        let addFirstUnit = app.buttons["add-first-unit-button"]
        XCTAssertTrue(addFirstUnit.waitForExistence(timeout: 10))
        addFirstUnit.tap()

        let unitNameField = app.textFields["unit-name-field"]
        XCTAssertTrue(unitNameField.waitForExistence(timeout: 5))
        unitNameField.tap()
        unitNameField.typeText(unitName)
        let layout = app.buttons["starting-layout-picker"]
        XCTAssertTrue(layout.waitForExistence(timeout: 5))
        layout.tap()
        let empty = app.buttons["Empty"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        empty.tap()
        app.buttons["save-storage-button"].tap()
        let createdUnitRow = app.staticTexts[unitName]
        XCTAssertTrue(createdUnitRow.waitForExistence(timeout: 10))
        createdUnitRow.tap()

        addZone(app: app, name: "Shelf")
        addZone(app: app, name: "Drawer")

        // Back to the unit list and add an unassigned item.
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()
        let foodNameField = app.textFields["food-name-field"]
        XCTAssertTrue(foodNameField.waitForExistence(timeout: 5))
        foodNameField.tap()
        foodNameField.typeText("Milk")
        app.buttons["save-item-button"].tap()

        // Reopen the unit.
        let unitRow = app.staticTexts[unitName]
        XCTAssertTrue(unitRow.waitForExistence(timeout: 10))
        unitRow.tap()
    }

    @MainActor
    private func addZone(app: XCUIApplication, name: String) {
        let addCompartment = app.buttons["add-compartment-button"]
        XCTAssertTrue(addCompartment.waitForExistence(timeout: 10))
        addCompartment.tap()

        let compartmentNameField = app.textFields["compartment-name-field"]
        XCTAssertTrue(compartmentNameField.waitForExistence(timeout: 5))
        compartmentNameField.tap()
        compartmentNameField.typeText(name)
        app.buttons["save-compartment-button"].tap()
    }
}
