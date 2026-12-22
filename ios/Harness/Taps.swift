import XCTest

final class Taps: XCTestCase {
    @MainActor private func tapEnds(_ variant: String) {
        let app = XCUIApplication()
        app.launchEnvironment = ["LOOP": "1", "W": "402", "H": "874", "VARIANT": variant]
        app.launch()
        Thread.sleep(forTimeInterval: 6.5)
        let before = app.staticTexts["Skipped by a tap"].exists
        let spot = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)), done = app.staticTexts["Skipped by a tap"]
        var how = "none"
        app.activate()
        spot.click(); if done.waitForExistence(timeout: 2) { how = "click" }
        if how == "none" { spot.press(forDuration: 0.08); if done.waitForExistence(timeout: 2) { how = "press" } }
        if how == "none" { app.windows.firstMatch.click(); if done.waitForExistence(timeout: 2) { how = "window click" } }
        let after = how != "none"
        if after { print("RESULT \(variant) ended by \(how)") }
        XCTAssertTrue(!before && after, "RESULT \(variant) state \(app.state.rawValue) before \(before) after \(after) frame \(app.windows.firstMatch.frame) texts \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
        app.terminate()
    }
    @MainActor func testPlain() { tapEnds("plain") }
    @MainActor func testOld() { tapEnds("old") }
    @MainActor func testNew() { tapEnds("new") }
}
