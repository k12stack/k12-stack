import XCTest
@testable import K12StackCore

/// Every request a person sent, where it stands, and the quick actions at the top of Home.
final class RequestTrackerTests: XCTestCase {
    private static let reply = ##"""
    {"allowed": true, "open": 2, "done_days": 14,
     "unavailable": [{"source": "technology.tickets", "label": "IT tickets"}],
     "items": [
      {"key": "WO-12", "kind": "Maintenance", "title": "Lights out", "detail": "Room 12, Demo Elementary",
       "steps": ["Sent", "Assigned", "In progress", "Done"], "at": 1, "who": "Maintenance office",
       "stage": "Waiting for someone to be assigned", "state": "open",
       "submitted": "2026-12-03T15:00:00+00:00", "updated": "2026-12-04T16:30:00.123456+00:00",
       "link": "#/campus/my-requests", "source": "facilities.requests", "stack": "facilities"},
      {"key": "IT-7", "kind": "Technology", "title": "Projector", "detail": null,
       "steps": ["Sent", "Assigned", "Done"], "at": 1, "who": null, "stage": "IT asked you a question", "state": "you",
       "submitted": "2026-12-02", "updated": null, "link": null, "source": "technology.tickets", "stack": "technology"},
      {"key": "TR-3", "kind": "Trip", "title": "Museum", "steps": ["Sent", "Approved", "Bus set"], "at": 1,
       "stage": "Not approved", "state": "stopped", "source": "transportation.trips", "stack": "transportation"},
      {"key": "WO-9", "kind": "Maintenance", "title": "Door", "steps": ["Sent", "Assigned", "Done"], "at": 3,
       "stage": "Done", "state": "done", "source": "facilities.requests", "stack": "facilities"},
      {"key": "AB-1", "kind": "Time off", "title": "Personal day", "steps": ["Sent", "Approved"], "at": 0,
       "stage": "You took it back", "state": "closed", "source": "people.absences", "stack": "people"}
     ]}
    """##

    private func tracker() -> RequestTracker { RequestTracker(json: json(Self.reply)) }

    private func item(_ text: String) throws -> RequestTracker.Item {
        try XCTUnwrap(RequestTracker.Item(json: json(text)))
    }

    func testTheServersAnswerIsReadInItsOwnOrder() {
        let found = tracker()
        XCTAssertTrue(found.allowed)
        XCTAssertEqual(found.open, 2)
        XCTAssertEqual(found.doneDays, 14)
        XCTAssertEqual(found.items.map(\.key), ["WO-12", "IT-7", "TR-3", "WO-9", "AB-1"])
        XCTAssertEqual(found.items[0].who, "Maintenance office")
        XCTAssertNil(found.items[1].detail)
        XCTAssertNil(found.items[1].who)
        XCTAssertNil(found.items[1].updated)
        XCTAssertNil(found.items[1].link)
        XCTAssertEqual(found.unavailableWords, "IT tickets")
    }

    func testARefusalCarriesTheServersReason() {
        let found = RequestTracker(json: json(#"{"allowed": false, "reason": "Requests are for district staff."}"#))
        XCTAssertFalse(found.allowed)
        XCTAssertEqual(found.reason, "Requests are for district staff.")
        XCTAssertTrue(found.items.isEmpty)
        XCTAssertNil(found.unavailableWords)
    }

    func testAStateThisAppDoesNotKnowReadsAsOpen() throws {
        XCTAssertEqual(try item(#"{"key": "A", "state": "paused", "steps": ["Sent", "Done"], "at": 0}"#).state, .open)
        XCTAssertEqual(try item(#"{"key": "A", "steps": ["Sent", "Done"], "at": 0}"#).state, .open)
        XCTAssertEqual(RequestTracker.State(server: nil), .open)
        for state in RequestTracker.State.allCases {
            XCTAssertEqual(RequestTracker.State(server: state.rawValue), state)
        }
    }

    func testAnOddAnswerNeverStopsTheApp() throws {
        XCTAssertNil(RequestTracker.Item(json: json(#"{"title": "No number"}"#)))
        XCTAssertEqual(try item(#"{"key": "A", "steps": ["Sent", "Done"], "at": 1e300}"#).at, 2)
        XCTAssertEqual(try item(#"{"key": "A", "steps": ["Sent", "Done"], "at": -4}"#).at, 0)
        let bare = try item(#"{"key": "A", "state": "stopped"}"#)
        XCTAssertNil(bare.progress)
        XCTAssertEqual(bare.mark(0), .ahead)
        XCTAssertEqual(bare.title, "A")
        XCTAssertFalse(RequestTracker(json: .null).allowed)
    }

    func testEachRequestIsGroupedByWhoActsNext() {
        let found = tracker()
        XCTAssertEqual(found.needsMe().map(\.key), ["IT-7"])
        XCTAssertEqual(found.waitingOnOthers.map(\.key), ["WO-12"])
        XCTAssertEqual(found.recentlyFinished.map(\.key), ["TR-3", "WO-9", "AB-1"])
    }

    func testARequestAlreadyInTheToDosIsNotShownTwice() {
        let work = WorkItem.list(from: json(#"{"allowed": true, "items": [{"source": "technology.mine", "key": "IT-7", "title": "Answer IT"}]}"#))
        XCTAssertTrue(tracker().needsMe(besides: work).isEmpty)
        let other = WorkItem.list(from: json(#"{"allowed": true, "items": [{"source": "technology.mine", "key": "IT-77", "title": "Answer IT"}]}"#))
        XCTAssertEqual(tracker().needsMe(besides: other).count, 1)
    }

    func testTheStepsShowWhatIsDoneWhereItIsAndWhatIsAhead() {
        let found = tracker().items
        XCTAssertEqual((0..<4).map { found[0].mark($0) }, [.done, .now, .ahead, .ahead])
        XCTAssertEqual(found[0].progress, .step(number: 2, name: "Assigned"))
        XCTAssertEqual((0..<3).map { found[2].mark($0) }, [.done, .stopped, .ahead])
        XCTAssertEqual(found[2].progress, .stopped(number: 2, name: "Approved"))
        XCTAssertEqual((0..<3).map { found[3].mark($0) }, [.done, .done, .done])
        XCTAssertEqual(found[3].progress, .finished)
        XCTAssertEqual((0..<2).map { found[4].mark($0) }, [.closed, .ahead])
        XCTAssertEqual(found[4].progress, .closed(number: 1, name: "Sent"))
    }

    func testEveryStateHasItsOwnWordAndShape() {
        let states = RequestTracker.State.allCases
        XCTAssertEqual(Set(states.map(\.word)).count, states.count)
        XCTAssertEqual(Set(states.map(\.symbol)).count, states.count)
    }

    func testDaysReadAsAPersonSaysThem() throws {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let west = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let found = tracker().items
        XCTAssertEqual(found[0].sentDay(zone: utc), "Dec 3")
        XCTAssertEqual(found[0].updatedDay(zone: utc), "Dec 4")
        XCTAssertEqual(found[1].sentDay(zone: west), "Dec 2", "a day alone is that day everywhere")
        XCTAssertNil(found[1].updatedDay(zone: utc))
        XCTAssertNil(try item(#"{"key": "A", "submitted": "soon"}"#).sentDay(zone: utc))
    }

    // MARK: Where a request opens

    private static let areas = AppArea.list(json("""
    [{"area": "Employee", "screens": [
       {"stack": "campus", "screen": "My day", "title": "My day", "symbol": "sun.max"},
       {"stack": "campus", "screen": "My HR", "title": "My HR", "symbol": "person"},
       {"stack": "campus", "screen": "My requests", "title": "My requests", "symbol": "tray"}]}]
    """))

    func testARequestOpensThePhonesOwnScreen() throws {
        XCTAssertEqual(Dashboard.screen(for: tracker().items[0].path, in: Self.areas)?.screen, "My requests")
        let named = try item(##"{"key": "WO-12", "link": "#/campus/my-requests?id=WO-12"}"##)
        XCTAssertEqual(Dashboard.screen(for: named.path, in: Self.areas)?.screen, "My requests")
        XCTAssertNil(tracker().items[1].path)
        XCTAssertEqual(tracker().items[1].ticket, "IT-7")
        XCTAssertNil(tracker().items[0].ticket)
    }

    // MARK: Quick actions

    func testAQuickActionShowsOnlyWhenThePersonMayDoIt() {
        let ready = QuickAction.ready(offers: Fixtures.offers(), areas: [])
        XCTAssertEqual(ready.map(\.action), [.timeOff, .fixRoom])
        XCTAssertEqual(ready.first?.target, .ask(Fixtures.offer("people.absence")))
        XCTAssertTrue(QuickAction.ready(offers: [], areas: []).isEmpty)
    }

    func testEveryRequestHasAChipAndAScreenHasNone() {
        for action in QuickAction.allCases { XCTAssertEqual(action.chip == nil, action.process == nil, action.rawValue) }
    }

    func testAnAnswerWithTheSameKeyIsNotARequest() {
        let answer = Offer(kind: .answer, key: "technology.request", title: "Something to read")
        XCTAssertTrue(QuickAction.ready(offers: [answer], areas: []).isEmpty)
    }

    func testLeaveAndPayOpensTheScreenThePersonHas() {
        let ready = QuickAction.ready(offers: [], areas: Self.areas)
        XCTAssertEqual(ready.map(\.action), [.leaveAndPay])
        guard case let .show(screen)? = ready.first?.target else { return XCTFail("it opens a screen") }
        XCTAssertEqual(screen.screen, "My HR")
    }
}
