import XCTest

final class DemoAppUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func pause(_ s: Double = 0.6) { Thread.sleep(forTimeInterval: s) }

    func testOrderFlow() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.navigationBars["Roast"].waitForExistence(timeout: 20))
        pause(1.0)

        // Scroll the menu down and back up.
        let list = app.collectionViews.firstMatch
        list.swipeUp(velocity: .slow)
        pause(0.4)
        list.swipeDown(velocity: .slow)
        pause(0.4)

        // Search and open a drink.
        let search = app.searchFields["Search drinks"]
        search.tap()
        search.typeText("lat")
        pause(0.5)
        app.buttons["drink-latte"].firstMatch.tap()
        pause(0.6)

        app.segmentedControls["size"].buttons["L"].tap()
        pause(0.3)
        let inc = app.steppers["qty"].buttons.element(boundBy: 1)
        inc.tap(); pause(0.25); inc.tap()
        pause(0.4)
        app.buttons["add"].tap()
        pause(0.9)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        pause(0.5)

        // Second drink straight from the list.
        search.tap()
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
        pause(0.5)
        app.buttons["drink-matcha"].firstMatch.tap()
        pause(0.5)
        app.buttons["add"].tap()
        pause(0.9)

        app.tabBars.buttons["Order"].tap()
        XCTAssertTrue(app.staticTexts["3 x Oat Latte (L)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["$21.50"].exists)
        pause(1.5)
    }
}
