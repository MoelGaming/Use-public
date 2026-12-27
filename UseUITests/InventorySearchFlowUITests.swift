import XCTest

final class InventorySearchFlowUITests: XCTestCase {
    @MainActor
    func testSearchLocatesSavedFoodAndOpensDetails() {
        let app = XCUIApplication()
        app.launchIsolated()
        app.buttons["tab-storage"].tap()
        let add = app.buttons["add-first-unit-button"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let name = app.textFields["unit-name-field"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Kitchen fridge")
        app.buttons["save-storage-button"].tap()
        app.buttons["storage-add-menu"].tap()
        app.buttons["Add item"].tap()
        let food = app.textFields["food-name-field"]
        XCTAssertTrue(food.waitForExistence(timeout: 5))
        food.tap()
        food.typeText("Milk")
        app.buttons["save-item-button"].tap()
        let search = app.buttons["inventory-search-button"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Milk")
        let match = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "inventory-result-")).firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 5))
        match.tap()
        XCTAssertTrue(app.buttons["remove-item-button"].waitForExistence(timeout: 5))
    }
}
