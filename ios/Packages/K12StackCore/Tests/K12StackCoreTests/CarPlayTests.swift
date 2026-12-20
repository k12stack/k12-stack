import XCTest
@testable import K12StackCore

/// CarPlay for a bus driver and a technician (Transportation 0279, 0246; Facilities 0277). Texas Transportation Code
/// 545.425(c): no rider's name while the bus moves.
final class CarPlayTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var morning: RunStops {
        RunStops(json: json(#"""
        {"allowed": true, "run": "run-1", "day": "2026-12-21", "name": "Riverbend north, morning", "direction": "To school",
         "stops": [{"seq": 2, "stop": "s2", "name": "Oak and Main", "at": "07:05", "lat": 29.6, "lng": -95.6, "riders": 3},
                   {"seq": 1, "stop": "s1", "name": "Elm and 5th", "at": "06:55", "lat": 29.61, "lng": -95.61, "riders": 1},
                   {"seq": 3, "stop": "s3", "name": "Riverbend Elementary", "at": "07:30", "lat": null, "lng": null, "riders": 0}]}
        """#))
    }

    private var riders: RunRiders {
        RunRiders(json: json(#"""
        {"allowed": true, "run": "run-1",
         "riders": [{"student": "a", "name": "Avery Lopez"}, {"student": "b", "name": "Jordan Smith"}]}
        """#))
    }

    // MARK: Reading the server

    func testTheStopsAreReadInOrderWithCounts() {
        let run = morning
        XCTAssertTrue(run.allowed)
        XCTAssertEqual(run.id, "run-1")
        XCTAssertEqual(run.stops.map(\.id), ["s1", "s2", "s3"])
        XCTAssertEqual(run.stops[1].riders, 3)
        XCTAssertEqual(run.totalRiders, 4)
        XCTAssertEqual(run.ridersHeading, "Getting on")
        XCTAssertEqual(RunStops.args("run-1"), .object(["p_run": .string("run-1")]))
    }

    func testARefusalIsRead() {
        let refused = RunStops(json: json(#"{"allowed": false, "reason": "Ask the Transportation office."}"#), run: "run-9")
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Ask the Transportation office.")
        XCTAssertEqual(refused.id, "run-9")
        XCTAssertTrue(refused.stops.isEmpty)
    }

    func testTheNextStopIsPickedByTheClock() {
        let run = morning
        XCTAssertEqual(run.next(at: 6 * 60 + 30)?.id, "s1")
        XCTAssertEqual(run.next(at: 6 * 60 + 55)?.id, "s1", "a stop due this minute is still next")
        XCTAssertEqual(run.next(at: 7 * 60)?.id, "s2")
        XCTAssertNil(run.next(at: 8 * 60), "the run is over")
        XCTAssertEqual(run.ahead(at: 7 * 60, limit: 12).map(\.id), ["s2", "s3"])
        XCTAssertEqual(run.ahead(at: 9 * 60, limit: 2).map(\.id), ["s2", "s3"], "the last stops once the run is over")
    }

    func testTheCurrentRunIsTheOneWithTheSoonestStop() {
        let afternoon = RunStops(json: json(#"""
        {"allowed": true, "run": "run-2", "name": "Riverbend north, afternoon", "direction": "From school",
         "stops": [{"seq": 1, "stop": "p1", "name": "Riverbend Elementary", "at": "15:10", "riders": 0}]}
        """#))
        XCTAssertEqual(DriverDay.current([afternoon, morning], at: 7 * 60)?.id, "run-1")
        XCTAssertEqual(DriverDay.current([afternoon, morning], at: 12 * 60)?.id, "run-2")
        XCTAssertNil(DriverDay.current([afternoon, morning], at: 16 * 60))
        XCTAssertEqual(afternoon.ridersHeading, "Getting off")
    }

    // MARK: The moving screen

    func testTheMovingScreenHasTheNextStopItsTimeAndItsCount() {
        let screen = DriverDay.moving(morning, at: 7 * 60)
        XCTAssertEqual(screen.title, "The bus is moving")
        XCTAssertEqual(screen.lines, [CarPlayLine(title: "Next stop", detail: "Oak and Main"),
                                      CarPlayLine(title: "Time", detail: "7:05 AM"),
                                      CarPlayLine(title: "Getting on", detail: "3 riders")])
        XCTAssertEqual(screen.spoken, "Next stop, Oak and Main, at 7:05 AM. 3 riders getting on.")
    }

    func testTheMovingScreenNeverContainsARiderName() {
        let names = riders.riders.map(\.name)
        XCTAssertFalse(names.isEmpty)
        for minute in stride(from: 6 * 60, through: 9 * 60, by: 5) {
            let screen = DriverDay.moving(morning, at: minute)
            let words = ([screen.title, screen.spoken] + screen.lines.flatMap { [$0.title, $0.detail] }).joined(separator: " ")
            for name in names {
                XCTAssertFalse(words.contains(name), "\(name) shown while moving at minute \(minute)")
                for part in name.split(separator: " ") { XCTAssertFalse(words.contains(String(part))) }
            }
            XCTAssertLessThanOrEqual(screen.lines.count, 3)
        }
    }

    func testTheMovingScreenSaysWhenNoStopIsLeft() {
        let screen = DriverDay.moving(morning, at: 9 * 60)
        XCTAssertEqual(screen.lines, [CarPlayLine(title: "Next stop", detail: "No more stops today")])
        XCTAssertEqual(DriverDay.moving(nil, at: 0).spoken, "No more stops on today's runs.")
    }

    // MARK: Moving or stopped

    func testUnknownSpeedCountsAsMoving() {
        XCTAssertTrue(Motion.isMoving(speed: nil))
        XCTAssertTrue(Motion.isMoving(speed: -1))
        XCTAssertTrue(Motion.isMoving(speed: .nan))
        XCTAssertTrue(Motion.isMoving(speed: 2.5))
        XCTAssertFalse(Motion.isMoving(speed: 2))
        XCTAssertFalse(Motion.isMoving(speed: 0))
        let now = Date()
        XCTAssertTrue(Motion.isMoving(nil, now: now), "no reading at all")
        XCTAssertTrue(Motion.isMoving(MotionSample(speed: 0, at: now.addingTimeInterval(-60)), now: now), "a reading that went quiet")
        XCTAssertFalse(Motion.isMoving(MotionSample(speed: nil, stationary: true, at: now.addingTimeInterval(-600)), now: now),
                       "the system says it stopped")
    }

    func testTheGateStartsMovingAndOpensOnlyAfterAFewStillSeconds() {
        var gate = MotionGate()
        let start = Date()
        XCTAssertTrue(gate.moving)
        XCTAssertTrue(gate.update(MotionSample(speed: 0, at: start), now: start))
        XCTAssertTrue(gate.update(MotionSample(speed: 0.5, at: start.addingTimeInterval(3)), now: start.addingTimeInterval(3)))
        XCTAssertFalse(gate.update(MotionSample(speed: 0, at: start.addingTimeInterval(6)), now: start.addingTimeInterval(6)))
        XCTAssertTrue(gate.update(MotionSample(speed: 4, at: start.addingTimeInterval(7)), now: start.addingTimeInterval(7)),
                      "moving takes effect at once")
        XCTAssertFalse(gate.update(MotionSample(speed: nil, stationary: true, at: start.addingTimeInterval(8)), now: start.addingTimeInterval(8)))
        XCTAssertTrue(gate.update(nil, now: start.addingTimeInterval(9)), "no reading counts as moving")
    }

    // MARK: Limits

    func testListsCapAtTwelve() {
        XCTAssertEqual(CarPlayLimits.listItems, 12)
        XCTAssertEqual(CarPlayLimits.cap(Array(0..<40)).count, 12)
        XCTAssertEqual(CarPlayLimits.cap(Array(0..<40), leaving: 3).count, 9)
        XCTAssertEqual(CarPlayLimits.cap(Array(0..<5)).count, 5)
        XCTAssertEqual(CarPlayLimits.cap(Array(0..<5), leaving: 20).count, 0)
        XCTAssertGreaterThanOrEqual(CarPlayLimits.dataEvery, 10)
        XCTAssertGreaterThanOrEqual(CarPlayLimits.placesEvery, 60)
        XCTAssertLessThanOrEqual(CarPlayLimits.depth, 3)
        let many = RunRiders(json: .object(["allowed": .bool(true), "riders": .array((0..<30).map { index -> JSONValue in
            .object(["student": .string("s\(index)"), "name": .string("Rider \(index)")])
        })]))
        XCTAssertEqual(many.shownNote(), "12 of 30 shown")
        XCTAssertNil(riders.shownNote())
    }

    func testTimesReadAsAPersonSaysThem() {
        XCTAssertEqual(CarPlayClock.said("07:05"), "7:05 AM")
        XCTAssertEqual(CarPlayClock.said("00:00"), "12:00 AM")
        XCTAssertEqual(CarPlayClock.said("12:30"), "12:30 PM")
        XCTAssertEqual(CarPlayClock.said("15:10"), "3:10 PM")
        XCTAssertEqual(CarPlayClock.said("soon"), "soon")
        XCTAssertNil(CarPlayClock.minutes("25:00"))
    }

    func testAStopsDirectionsCarryOnlyItsMapPoint() throws {
        let url = try XCTUnwrap(morning.stops[1].mapsURL?.absoluteString)
        XCTAssertTrue(url.hasPrefix("https://maps.apple.com/"))
        XCTAssertFalse(url.contains("Oak"), "a stop's name can be a rider's address")
        XCTAssertNil(morning.stops[2].mapsURL, "no map point, no directions")
    }

    // MARK: A technician

    private var procedureReply: JSONValue {
        json(#"""
        {"allowed": true, "answer": {"facts": {"procedure": "p1"}, "missing": [], "private": false, "count": 2,
         "rows": [{"label": "Safety", "value": "Walk slowly, roofs can be slick.", "detail": "", "tone": "warn"},
                  {"label": "Safety", "value": "Lock the roof hatch as you leave.", "detail": "", "tone": "warn"},
                  {"label": "Step 1", "value": "Find the leak from inside first.", "detail": "", "tone": ""},
                  {"label": "Step 2", "value": "Patch and photograph it.", "detail": "", "tone": ""}],
         "say": "Roof work. Safety first: Walk slowly, roofs can be slick. Lock the roof hatch as you leave. Then: Find the leak from inside first. Patch and photograph it."}}
        """#)
    }

    func testAProcedureReadsSafetyFirstThenSteps() {
        let help = ProcedureHelp(reply: procedureReply)
        XCTAssertTrue(help.found)
        XCTAssertEqual(help.safety, ["Walk slowly, roofs can be slick.", "Lock the roof hatch as you leave."])
        XCTAssertEqual(help.steps.map(\.title), ["Step 1", "Step 2"])
        XCTAssertEqual(help.spokenSafety, "Safety first: Walk slowly, roofs can be slick. Lock the roof hatch as you leave.")
        XCTAssertTrue(help.spokenAll.hasPrefix("Roof work."))
        XCTAssertEqual(help.lines.first, CarPlayLine(title: "Safety", detail: "Walk slowly, roofs can be slick."))
        XCTAssertLessThanOrEqual(help.lines.count, CarPlayLimits.informationItems)
    }

    func testNoProcedureSaysSo() {
        let none = ProcedureHelp(reply: json(#"{"allowed": true, "answer": {"rows": [], "say": "Your district has no procedure for that yet. Check with your supervisor before you start."}}"#))
        XCTAssertFalse(none.found)
        XCTAssertTrue(none.spokenSafety.hasPrefix("Your district has no procedure"))
        XCTAssertEqual(none.lines.count, 1)
        let closed = ProcedureHelp(reply: json(#"{"allowed": true, "answer": null}"#))
        XCTAssertEqual(closed.spokenSafety, "Your district has no procedure for this job yet.")
    }

    func testTheProcedureIsAskedForWithTheJobsOwnWords() {
        let order = WorkOrder(id: "WO-12", title: "Roof leak over the gym", category: "Roofing",
                              campus: Campus(key: "c1", name: "Clements High", address: "4200 Elkins Rd"))
        XCTAssertEqual(ProcedureHelp.args(for: order), .object([
            "p_key": .string("facilities.procedure"), "p_op": .string("answer"),
            "p_args": .object(["facts": .object(["procedure": .string("Roof leak over the gym Roofing")])]),
        ]))
        let help = ProcedureHelp(reply: procedureReply)
        let spoken = TechnicianDay.spokenOnTheWay(order, help: help)
        XCTAssertTrue(spoken.hasPrefix("Directions to Clements High are open in Maps."))
        XCTAssertTrue(spoken.contains("Lock the roof hatch as you leave."))
        XCTAssertFalse(spoken.contains("Then:"), "only the safety reminders are read while driving")
    }

    func testAWorkOrderWhileMovingShowsItsNumberAndCampusOnly() {
        let order = WorkOrder(id: "WO-12", title: "Roof leak over the gym", detail: "Water on the floor near the bleachers",
                              priority: "High", note: "Called the principal", campus: Campus(key: "c1", name: "Clements High"))
        let line = TechnicianDay.movingLine(order)
        XCTAssertEqual(line.title, "WO-12, Clements High")
        let words = line.title + " " + line.detail
        for text in [order.title, order.detail, order.note] { XCTAssertFalse(words.contains(text)) }
        let stopped = TechnicianDay.stoppedLine(order)
        XCTAssertEqual(stopped.title, "WO-12, Roof leak over the gym")
        XCTAssertFalse(stopped.detail.contains(order.note), "a note is never on the car's screen")
    }

    // MARK: Who sees what

    func testTheTabsComeFromWhatTheServerReturned() {
        let driver = MyBus(json: json(#"{"allowed": true, "runs": [{"id": "run-1", "name": "Morning", "direction": "To school", "riders": 4}]}"#))
        let noRuns = MyBus(json: json(#"{"allowed": true, "runs": []}"#))
        let tech = WorkOrderList(allowed: true)
        let closed = WorkOrderList(allowed: false, reason: "Work orders are not open to you.")
        XCTAssertEqual(CarPlayRoles(bus: driver, workOrders: closed), CarPlayRoles(driver: true, technician: false))
        XCTAssertEqual(CarPlayRoles(bus: noRuns, workOrders: tech), CarPlayRoles(driver: false, technician: true))
        XCTAssertEqual(CarPlayRoles(bus: driver, workOrders: tech), CarPlayRoles(driver: true, technician: true))
        XCTAssertTrue(CarPlayRoles(bus: nil, workOrders: nil).none)
        XCTAssertEqual(CarPlayWords.nothingToday, "CarPlay shows bus runs and work orders, and nothing is assigned today.")
    }

    func testNothingOnTheCarScreenAsksForThePhone() {
        let words = [CarPlayWords.nothingToday, CarPlayWords.reportByRadio, CarPlayWords.noDirections,
                     CarPlayWords.problem(.notSetUp), CarPlayWords.problem(.signedOut), CarPlayWords.problem(.transport("x")),
                     CarPlayWords.problem(.unreadable), CarPlayWords.problem(.rejected(status: 500, code: nil, message: "x"))]
        for line in words {
            XCTAssertNil(line.range(of: #"open k12 stack|pick up|on your phone|open the app"#, options: [.regularExpression, .caseInsensitive]), line)
            XCTAssertFalse(line.contains("!"))
        }
    }
}
