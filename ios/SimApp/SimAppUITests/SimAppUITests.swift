import XCTest

// The canary's UI-test smoke (canary.yml "UI test smoke"): the shape of a customer's UI test.
final class SimAppUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    // Launches the app and taps a button: must pass on every macos-ci version.
    func testLaunchAndTap() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.staticTexts["Count: 0"].waitForExistence(timeout: 60), "app did not show its first screen")
        app.buttons["Increment"].tap()
        XCTAssertTrue(app.staticTexts["Count: 1"].waitForExistence(timeout: 10), "tap did not register")
    }

    // Plays a system sound in the app and waits for it to finish: simulator audio output.
    func testPlaySystemSound() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Play sound"].waitForExistence(timeout: 60), "app did not show its first screen")
        app.buttons["Play sound"].tap()
        XCTAssertTrue(app.staticTexts["Sound: played"].waitForExistence(timeout: 15), "system sound did not finish within 15 s")
    }
}
