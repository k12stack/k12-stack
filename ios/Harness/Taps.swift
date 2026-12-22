import XCTest

final class Taps: XCTestCase {
    @MainActor func testATapEndsTheFilm() {
        let app = XCUIApplication()
        app.launchEnvironment = ["LOOP": "1", "W": "402", "H": "874"]
        app.launch()
        Thread.sleep(forTimeInterval: 6.5)      // the harness starts the film after four seconds
        XCTAssertFalse(app.staticTexts["Skipped by a tap"].exists)
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Skipped by a tap"].waitForExistence(timeout: 4), "the tap did not end the film")
    }
}
