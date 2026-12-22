import XCTest

final class Taps: XCTestCase {
    @MainActor private func tapEnds(_ variant: String) {
        let app = XCUIApplication()
        app.launchEnvironment = ["LOOP": "1", "W": "402", "H": "874", "VARIANT": variant]
        app.launch()
        Thread.sleep(forTimeInterval: 6.5)
        let before = app.staticTexts["Skipped by a tap"].exists
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        let after = app.staticTexts["Skipped by a tap"].waitForExistence(timeout: 4)
        XCTAssertTrue(!before && after, "RESULT \(variant) before \(before) after \(after) frame \(app.windows.firstMatch.frame) texts \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
        app.terminate()
    }
    @MainActor func testPlain() { tapEnds("plain") }
    @MainActor func testOld() { tapEnds("old") }
    @MainActor func testNew() { tapEnds("new") }
}
