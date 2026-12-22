import XCTest
@testable import K12StackCore

final class OpeningTests: XCTestCase {
    func testEveryLaunchPlaysTheOpening() {
        XCTAssertEqual(OpeningPlan.style(reduceMotion: false, cameForSomething: false), .film)
    }

    func testWithoutTheFilmTheDrawnOpeningPlays() {
        XCTAssertEqual(OpeningPlan.style(reduceMotion: false, cameForSomething: false, film: false), .animated)
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 60, reduceMotion: false, cameForSomething: false, film: false), .animated)
        XCTAssertEqual(OpeningPlan.style(reduceMotion: true, cameForSomething: false, film: false), .still)
        XCTAssertEqual(OpeningPlan.style(reduceMotion: false, cameForSomething: true, film: false), .skipped)
    }

    func testTheFilmLastsFiveSeconds() {
        XCTAssertEqual(OpeningPlan.length(.film), 5, accuracy: 0.001)
        XCTAssertEqual(OpeningPlan.ends(.film, readyAt: 1), 5, accuracy: 0.001, "a quick load does not cut it short")
        XCTAssertEqual(OpeningPlan.ends(.film, readyAt: nil), 6, accuracy: 0.001, "a slow load holds the last picture one second, no more")
        XCTAssertEqual(OpeningBeats.at(4.4, style: .film).dissolve, 0)
        XCTAssertEqual(OpeningBeats.at(5, style: .film).dissolve, 1)
        XCTAssertLessThanOrEqual(OpeningPlan.filmPatience, 1.5, "a film that can't start gives way quickly")
    }

    func testTheFilmShowsTheWholeNameOnEveryScreen() {
        // Points: iPhone, small iPhone, iPhone on its side, iPad both ways, and narrow and wide iPad windows.
        let screens: [(Double, Double)] = [(402, 874), (440, 956), (375, 667), (874, 402), (1032, 1376), (1376, 1032), (320, 1000), (694, 1032), (600, 400)]
        for (width, height) in screens {
            let film = OpeningFilmFrame.fitting(width: width, height: height)
            XCTAssertEqual(film.width / film.height, 9.0 / 16.0, accuracy: 0.001)
            XCTAssertGreaterThanOrEqual(width / film.width, OpeningFilmFrame.mustShow - 0.001, "the name is cut off at \(width) by \(height)")
            XCTAssertLessThanOrEqual(film.height, height * OpeningFilmFrame.enlarge + 0.001)
            XCTAssertEqual(film.softSides, film.width < width - 0.5)
            XCTAssertEqual(film.softEnds, film.height < height - 0.5)
        }
        let phone = OpeningFilmFrame.fitting(width: 402, height: 874)
        XCTAssertFalse(phone.softSides || phone.softEnds, "a phone is filled edge to edge")
        XCTAssertEqual(OpeningFilmFrame.fitting(width: 0, height: 0).width, 0)
    }

    func testReduceMotionGetsTheStillVersion() {
        XCTAssertEqual(OpeningPlan.style(reduceMotion: true, cameForSomething: false), .still)
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 600, reduceMotion: true, cameForSomething: false), .still)
    }

    func testComingBackToTheAppPlaysItAgain() {
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 60, reduceMotion: false, cameForSomething: false), .film)
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 3 * 3600, reduceMotion: false, cameForSomething: false), .film)
    }

    func testAQuickSwitchAwayAndBackSkipsIt() {
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 4, reduceMotion: false, cameForSomething: false), .skipped)
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 4, reduceMotion: true, cameForSomething: false), .skipped)
    }

    func testAClockSetBackwardsDoesNotHideIt() {
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: -3600, reduceMotion: false, cameForSomething: false), .film)
    }

    func testOpeningForALinkNotificationOrShortcutSkipsIt() {
        XCTAssertEqual(OpeningPlan.style(reduceMotion: false, cameForSomething: true), .skipped)
        XCTAssertEqual(OpeningPlan.styleOnReturn(away: 600, reduceMotion: false, cameForSomething: true), .skipped)
    }

    func testTheDrawnOpeningStaysShort() {
        XCTAssertEqual(OpeningPlan.length(.animated), 2.4, accuracy: 0.001)
        XCTAssertGreaterThan(OpeningPlan.length(.animated), 1.6, "longer than the first version")
        XCTAssertLessThanOrEqual(OpeningPlan.length(.still), 1.5)
        XCTAssertEqual(OpeningPlan.length(.skipped), 0)
    }

    func testTheFinishedPictureWaitsForTheAppButNotForever() {
        let fade = OpeningPlan.fadeStarts(.animated)
        // Ready early: it fades on time.
        XCTAssertEqual(OpeningPlan.fadeStarts(.animated, readyAt: 0.5), fade)
        // Ready a little late: it waits for the app.
        XCTAssertEqual(OpeningPlan.fadeStarts(.animated, readyAt: fade + 0.8), fade + 0.8, accuracy: 0.001)
        // Still loading: it fades after the longest wait, never later.
        XCTAssertEqual(OpeningPlan.fadeStarts(.animated, readyAt: nil), fade + OpeningPlan.longestWait)
        XCTAssertEqual(OpeningPlan.fadeStarts(.animated, readyAt: 60), fade + OpeningPlan.longestWait)
        XCTAssertLessThanOrEqual(OpeningPlan.ends(.animated, readyAt: nil), 5, "it never covers the app for more than 5 seconds")
        XCTAssertEqual(OpeningPlan.ends(.skipped, readyAt: nil), 0)
    }

    func testWhileTheAppLoadsTheFinishedPictureStaysUp() {
        let waiting = OpeningBeats.at(OpeningPlan.length(.animated), style: .animated, readyAt: nil)
        XCTAssertEqual(waiting.panes, [1, 1, 1])
        XCTAssertEqual(waiting.name, 1)
        XCTAssertEqual(waiting.dissolve, 0)
        let gone = OpeningBeats.at(OpeningPlan.ends(.animated, readyAt: nil), style: .animated, readyAt: nil)
        XCTAssertEqual(gone.dissolve, 1)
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
        for readyAt in [nil, 0, 2.5] as [TimeInterval?] {
            for t in stride(from: -0.5, through: 6, by: 0.01) {
                let beats = OpeningBeats.at(t, style: .animated, readyAt: readyAt)
                for value in [beats.traces, beats.name, beats.dissolve] {
                    XCTAssert((0...1).contains(value), "\(value) at \(t)")
                }
                for pane in beats.panes {
                    XCTAssert((0...1.2).contains(pane), "a pane may overshoot a little, not more: \(pane) at \(t)")
                }
            }
        }
    }
}
