import XCTest
@testable import K12StackCore

/// A driver's inspection on the phone and a trip on the decision card (Transportation 0244, 0245, 0252).
final class TransportationTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let bus = "56b1e64e-fc1f-4185-8711-94acb17e8841"

    private var myBus: MyBus {
        MyBus(json: json(#"""
        {"allowed": true, "day": "2026-12-16", "school_day": true, "driver": true,
         "buses": [{"vehicle": "56b1e64e-fc1f-4185-8711-94acb17e8841", "number": "101", "route": "r1",
                    "route_name": "Route 1, Riverbend north", "status": "In service", "covering": false, "odometer": 59020,
                    "done": {"Pre-trip": "Passed"}}],
         "runs": [{"id": "run-1", "name": "Riverbend north, morning", "direction": "To school", "riders": 14, "needs": 0, "as_aide": false}],
         "checklist": {"Pre-trip": [{"id": "brakes", "label": "Brakes and air pressure", "critical": true},
                                    {"id": "mirrors", "label": "Mirrors", "critical": false}],
                       "Post-trip": [{"id": "sweep", "label": "Walked to the back: no child left on board", "critical": true}]}}
        """#))
    }

    func testMyBusReadsTheBusTheRunsAndTheChecklist() throws {
        let read = myBus
        XCTAssertTrue(read.allowed)
        XCTAssertTrue(read.isDriver)
        let today = try XCTUnwrap(read.bus(bus))
        XCTAssertEqual(today.number, "101")
        XCTAssertEqual(today.odometer, 59020)
        XCTAssertTrue(today.inService)
        XCTAssertEqual(today.nextKind, .postTrip, "the pre-trip is done, so the post-trip is next")
        XCTAssertEqual(read.runs.first?.riders, 14)
        XCTAssertEqual(read.checklist[.preTrip]?.map(\.id), ["brakes", "mirrors"])
        XCTAssertEqual(read.checklist[.postTrip]?.first?.critical, true)
    }

    func testARunsNeedsSayWhatToDoAndNeverWhichPlan() {
        XCTAssertEqual(myBus.runs.first?.words, "14 riders today")
        let run = MyBus.Run(id: "run-1", name: "Morning", direction: "To school", riders: 1, needs: 1, asAide: true)
        XCTAssertEqual(run.words, "1 rider today · 1 with needs from a plan · you are the aide")
        XCTAssertEqual(RunNeeds.args(run: "run-1")["p_run"]?.string, "run-1")
        let needs = RunNeeds(json: json(#"""
        {"allowed": true, "run": "run-1", "riders": [{"id": "n1", "rider": "r1", "name": "Abel Meyer", "wheelchair": true, "restraint": "Car seat",
          "aide": true, "door_to_door": false, "has_note": true, "plan_date": "2026-10-05", "starts_on": "2026-10-06"}]}
        """#))
        XCTAssertEqual(needs.riders.first?.need.words, "A wheelchair spot, a car seat and an aide on the bus.")
        XCTAssertEqual(needs.riders.first?.hasNote, true)
        XCTAssertNil(needs.riders.first?.need.plan)
        let refused = RunNeeds(json: json(#"{"allowed": false, "reason": "This opens for the driver and the aide of the run today."}"#))
        XCTAssertEqual(refused.reason, "This opens for the driver and the aide of the run today.")
        XCTAssertTrue(refused.riders.isEmpty)
    }

    func testAnInspectionGoesOnlyWhenEveryItemIsAnswered() throws {
        var form = Inspection(vehicle: bus, kind: .preTrip, items: myBus.checklist[.preTrip] ?? [])
        XCTAssertEqual(form.problem, "Pass or fail 2 more items.")
        XCTAssertNil(form.args)
        form.answers["brakes"] = .init(ok: true)
        XCTAssertEqual(form.problem, "Pass or fail the last item.")
        form.answers["mirrors"] = .init(ok: false, note: "x")
        XCTAssertEqual(form.problem, "Say what is wrong with mirrors.")
        form.answers["mirrors"] = .init(ok: false, note: " Left mirror cracked ")
        form.odometer = "59,0x0"
        XCTAssertEqual(form.problem, "The odometer is a whole number of miles.")
        form.odometer = "59,080"
        XCTAssertNil(form.problem)
        XCTAssertFalse(form.failedCritical)
        XCTAssertEqual(form.failed.map(\.id), ["mirrors"])
        XCTAssertEqual(form.args, json(#"""
        {"p_vehicle": "56b1e64e-fc1f-4185-8711-94acb17e8841", "p_kind": "Pre-trip", "p_odometer": 59080,
         "p_answers": [{"item": "brakes", "ok": true}, {"item": "mirrors", "ok": false, "note": "Left mirror cracked"}]}
        """#))
    }

    func testAFailedCriticalItemIsSaidPlainly() {
        var form = Inspection(vehicle: bus, kind: .preTrip, items: myBus.checklist[.preTrip] ?? [])
        form.answers["brakes"] = .init(ok: false, note: "Air pressure low")
        XCTAssertTrue(form.failedCritical)
        let out = Inspection.said(json(#"{"allowed": true, "failed": 1, "out_of_service": true}"#), bus: "101", kind: .preTrip)
        XCTAssertTrue(out.contains("out of service"))
        XCTAssertTrue(out.contains("Don't drive it"))
        XCTAssertEqual(Inspection.said(json(#"{"allowed": true, "failed": 0}"#), bus: "101", kind: .postTrip),
                       "Recorded. Bus 101 passed. That's today's inspections done.")
    }

    func testTheToDoKeysOpenTheRightScreen() {
        let found = Inspection.fromKey("tr-inspection:\(bus):2026-12-16:Post-trip")
        XCTAssertEqual(found?.vehicle, bus)
        XCTAssertEqual(found?.kind, .postTrip)
        XCTAssertNil(Inspection.fromKey("tr-inspection:not-a-bus:2026-12-16:Pre-trip"))
        XCTAssertNil(Inspection.fromKey("tr-inspection:\(bus):2026-12-16:Lunch"))
        XCTAssertEqual(FieldTrip.id(fromKey: "tr-trip:TRIP-6:approve"), "TRIP-6")
        XCTAssertEqual(FieldTrip.step(fromKey: "tr-trip:TRIP-6:schedule"), "schedule")
        XCTAssertNil(FieldTrip.id(fromKey: "tr-trip:TRIP-:approve"))
        XCTAssertNil(FieldTrip.id(fromKey: "Approve:PA-1003"))

        let item = WorkItem(source: "transportation.inspections", stack: "", key: "tr-inspection:\(bus):2026-12-16:Pre-trip",
                            title: "", detail: "", due: nil, link: nil)
        XCTAssertEqual(ToDoReview.action(for: item), .inspection(vehicle: bus, kind: .preTrip))
        let other = WorkItem(source: "transportation.inspections", stack: "", key: "odd", title: "", detail: "", due: nil, link: nil)
        XCTAssertEqual(ToDoReview.action(for: other), .web)
    }

    func testATripIsApprovedOrDeniedWithAReason() throws {
        let trip = WorkItem(source: "transportation.trips", stack: "", key: "tr-trip:TRIP-6:approve", title: "", detail: "", due: nil, link: nil)
        let card = try XCTUnwrap(Decision.make(for: trip, tone: "ok", recommend: nil))
        XCTAssertEqual(card.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(card.recommended, .approve)
        let yes = try XCTUnwrap(card.option(.approve))
        let no = try XCTUnwrap(card.option(.decline))
        XCTAssertNil(card.option(.hold)?.call)
        XCTAssertEqual(no.label, "Deny")
        XCTAssertTrue(no.needsReason)
        XCTAssertEqual(Decision.args(yes, item: trip, reason: ""), json(#"{"p_id": "TRIP-6", "p_approve": true}"#))
        XCTAssertEqual(Decision.args(no, item: trip, reason: " The bus is needed that day "),
                       json(#"{"p_id": "TRIP-6", "p_approve": false, "p_note": "The bus is needed that day"}"#))
        XCTAssertEqual(Decision.done(yes), "Approved. It goes to Transportation to schedule.")
        XCTAssertEqual(Decision.done(no), "Denied, with your reason. Whoever asked sees it.")

        let schedule = WorkItem(source: "transportation.trips", stack: "", key: "tr-trip:TRIP-3:schedule", title: "", detail: "", due: nil, link: nil)
        XCTAssertNil(Decision.make(for: schedule, tone: "ok", recommend: nil), "scheduling the bus stays on the website")
    }

    func testBusAndTripQuestionsNameTheirAnswers() {
        XCTAssertEqual(AskTopic.bus.keys, ["transportation.bus"])
        XCTAssertEqual(AskTopic.myTrips.keys, ["transportation.my_trips"])
        let offers = [Offer(kind: .answer, key: "transportation.my_trips", title: "", say: [])]
        XCTAssertEqual(AskTopic.myTrips.offered(in: offers), ["transportation.my_trips"])
        XCTAssertEqual(AskTopic.bus.offered(in: offers), [])
        XCTAssertTrue(AskTopic.bus.notMine.contains("Transportation"))
    }
}
