import XCTest
@testable import K12StackCore

final class OpeningTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testAFirstLaunchPlaysTheOpening() {
        XCTAssertEqual(OpeningPlan.style(lastShown: nil, now: now, reduceMotion: false, cameForSomething: false), .animated)
    }

    func testReduceMotionGetsTheStillVersion() {
        XCTAssertEqual(OpeningPlan.style(lastShown: nil, now: now, reduceMotion: true, cameForSomething: false), .still)
    }

    func testAQuickRelaunchSkipsIt() {
        let fiveMinutesAgo = now.addingTimeInterval(-5 * 60)
        XCTAssertEqual(OpeningPlan.style(lastShown: fiveMinutesAgo, now: now, reduceMotion: false, cameForSomething: false), .skipped)
        XCTAssertEqual(OpeningPlan.style(lastShown: fiveMinutesAgo, now: now, reduceMotion: true, cameForSomething: false), .skipped)
        let anHourAgo = now.addingTimeInterval(-3600)
        XCTAssertEqual(OpeningPlan.style(lastShown: anHourAgo, now: now, reduceMotion: false, cameForSomething: false), .animated)
    }

    func testAClockSetBackwardsDoesNotHideItForever() {
        let tomorrow = now.addingTimeInterval(86_400)
        XCTAssertEqual(OpeningPlan.style(lastShown: tomorrow, now: now, reduceMotion: false, cameForSomething: false), .animated)
    }

    func testOpeningForALinkNotificationOrShortcutSkipsIt() {
        XCTAssertEqual(OpeningPlan.style(lastShown: nil, now: now, reduceMotion: false, cameForSomething: true), .skipped)
    }

    func testTheOpeningIsShort() {
        XCTAssertLessThanOrEqual(OpeningPlan.length(.animated), 2)
        XCTAssertLessThanOrEqual(OpeningPlan.length(.still), 1)
        XCTAssertEqual(OpeningPlan.length(.skipped), 0)
    }

    func testTheBeatsStartEmptyAndEndFinished() {
        let start = OpeningBeats.at(0, style: .animated)
        XCTAssertEqual(start.panes, [0, 0, 0])
        XCTAssertEqual(start.name, 0)
        XCTAssertEqual(start.dissolve, 0)
        XCTAssertEqual(start.turn, -24)

        let end = OpeningBeats.at(OpeningPlan.length(.animated), style: .animated)
        XCTAssertEqual(end.panes, [1, 1, 1])
        XCTAssertEqual(end.traces, 1)
        XCTAssertEqual(end.name, 1)
        XCTAssertEqual(end.dissolve, 1)
        XCTAssertEqual(end.turn, 0)
    }

    func testTheStackBuildsFromTheBottomUp() {
        let early = OpeningBeats.at(0.2, style: .animated)
        XCTAssertGreaterThan(early.panes[2], early.panes[1])
        XCTAssertGreaterThan(early.panes[1], early.panes[0])
    }

    func testTheStillVersionNeverMoves() {
        for t in stride(from: 0.0, through: OpeningPlan.length(.still), by: 0.05) {
            let beats = OpeningBeats.at(t, style: .still)
            XCTAssertEqual(beats.panes, [1, 1, 1])
            XCTAssertEqual(beats.turn, 0)
            XCTAssertEqual(beats.name, 1)
        }
        XCTAssertEqual(OpeningBeats.at(0, style: .still).dissolve, 0)
        XCTAssertEqual(OpeningBeats.at(OpeningPlan.length(.still), style: .still).dissolve, 1)
    }

    func testEveryBeatStaysInRange() {
        for t in stride(from: -0.5, through: 2.5, by: 0.01) {
            let beats = OpeningBeats.at(t, style: .animated)
            for value in [beats.traces, beats.name, beats.dissolve] {
                XCTAssert((0...1).contains(value), "\(value) at \(t)")
            }
            for pane in beats.panes {
                XCTAssert((0...1.2).contains(pane), "a pane may overshoot a little, not more: \(pane) at \(t)")
            }
        }
    }
}
