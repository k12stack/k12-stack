import XCTest
@testable import K12StackCore

/// Trips and bus incidents on the phone (Transportation 0245, 0246). Each step runs the stack's own function, which
/// checks again who may; the phone holds no rule.
final class TransportationNativeTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func item(_ source: String, _ key: String) -> WorkItem {
        WorkItem(source: source, stack: "transportation", key: key, title: "", detail: "", due: nil, link: nil)
    }

    private let incident = "aea4af14-176a-446b-8dac-db69b520c526"
    private let campus = "8d776d8a-2292-4281-bd56-ad503712cecf"
    private let bus = "56b1e64e-fc1f-4185-8711-94acb17e8841"
    private let driver = "0d480519-6563-4d08-ae70-b51cc73da28b"

    // MARK: Where each to-do goes

    func testSeatingATripOpensOnThePhoneAndApprovingStaysOnTheCard() {
        XCTAssertEqual(ToDoReview.action(for: item("transportation.trips", "tr-trip:TRIP-4:schedule")), .tripSchedule("TRIP-4"))
        XCTAssertEqual(ToDoReview.action(for: item("transportation.trips", "tr-trip:TRIP-4:approve")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("transportation.trips", "tr-trip:nope:schedule")), .web)
    }

    func testABusIncidentOpensOnThePhone() {
        XCTAssertEqual(ToDoReview.action(for: item("transportation.incidents", "tr-incident:\(incident):\(campus)")), .busIncident(incident))
        XCTAssertEqual(ToDoReview.action(for: item("transportation.incidents", "tr-incident:not-an-id:\(campus)")), .web)
    }

    func testAStateReportStaysOnTheWebsite() {
        XCTAssertEqual(ToDoReview.action(for: item("transportation.reports", "tr-report:\(incident)")), .web)
    }

    func testNeitherIsApprovedFromTheLockScreen() {
        let seat = item("transportation.trips", "tr-trip:TRIP-4:schedule")
        let file = item("transportation.incidents", "tr-incident:\(incident):\(campus)")
        XCTAssertTrue(ApprovalAlerts.fresh(in: [seat, file], seen: []).isEmpty)
    }

    // MARK: Seating a trip

    private var trip: TripSchedule {
        TripSchedule(json: json("""
        {"allowed": true,
         "trip": {"id": "TRIP-4", "kind": "Extracurricular", "status": "Requested", "seated": false, "students": 14, "adults": 3,
                  "wheelchair": 0, "destination": "Northgate High gym (made up)", "purpose": "Varsity volleyball away game",
                  "campus_name": "Founders High (demo)", "requested_by": "Hannah Lee (synthetic)",
                  "leaves_at": "2026-12-18T21:45:00+00:00", "returns_at": "2026-12-19T03:30:00+00:00"},
         "rec": {"tone": "bad", "verdict": "Not ready: something stops it",
                 "reasons": [{"ok": false, "name": "Seats for everyone", "text": "No vehicle is on the trip yet.", "fix": "Transportation puts a bus and a driver on it."},
                             {"ok": null, "name": "Buses ready", "text": "Not checked: no vehicle is on the trip yet.", "skipped": true}]},
         "estimate": {"amount": 237.78, "basis": "Before buses are assigned"},
         "assigned": [],
         "can": {"schedule": true, "decide": false},
         "choices": {"vehicles": [{"id": "\(bus)", "label": "Bus 101 (71 seats)", "status": "In service"},
                                  {"id": "v2", "label": "Bus 104 (71 seats)", "status": "In the shop"}],
                     "drivers": [{"id": "\(driver)", "label": "Devon Marsh"}]},
         "rule": {"asks": "For a school activity, buses carry 15 or more students in one vehicle."}}
        """))
    }

    func testTheTripReadsWithItsChecksAndChoices() {
        let card = trip
        XCTAssertTrue(card.allowed)
        XCTAssertEqual(card.destination, "Northgate High gym (made up)")
        XCTAssertEqual(card.checks.map(\.name), ["Seats for everyone"], "Skipped checks are left out")
        XCTAssertEqual(card.checks.first?.ok, false)
        XCTAssertEqual(card.estimate, 237.78)
        XCTAssertEqual(card.vehicles.map(\.note), [nil, "In the shop"])
        XCTAssertEqual(card.drivers.map(\.label), ["Devon Marsh"])
        XCTAssertTrue(card.next.mine)
        XCTAssertEqual(card.startingSeats, [TripSchedule.Seat(students: 14, adults: 3)])
        XCTAssertNotNil(TransportTimes.shown(card.leavesAt, timeZone: TimeZone(identifier: "America/Chicago")!))
        XCTAssertNil(TransportTimes.shown("not a time"))
    }

    func testSeatsAreCheckedBeforeSaving() {
        let card = trip
        XCTAssertNotNil(card.problem([TripSchedule.Seat(students: 14)]), "A bus is picked for each row")
        XCTAssertNotNil(card.problem([TripSchedule.Seat(vehicle: bus, students: 10, adults: 3)]), "Every student has a seat")
        XCTAssertNotNil(card.problem([TripSchedule.Seat(vehicle: bus, students: 14, adults: 1)]), "Every adult has a seat")
        XCTAssertNotNil(card.problem([TripSchedule.Seat(vehicle: bus, driver: driver, students: 7, adults: 3),
                                      TripSchedule.Seat(vehicle: "v2", driver: driver, students: 7)]), "One driver per bus")
        XCTAssertNotNil(card.problem([TripSchedule.Seat(vehicle: bus, students: 7, adults: 3), TripSchedule.Seat(vehicle: bus, students: 7)]), "Each bus once")
        XCTAssertNil(card.problem([TripSchedule.Seat(vehicle: bus, driver: driver, students: 14, adults: 3)]))
    }

    func testSavingRunsTrAssignTrip() {
        let args = TripSchedule.assignArgs("TRIP-4", seats: [TripSchedule.Seat(vehicle: bus, driver: driver, students: 14, adults: 3),
                                                             TripSchedule.Seat(vehicle: "v2", students: 0, adults: 1)])
        XCTAssertEqual(args, .object(["p_id": .string("TRIP-4"), "p_vehicles": .array([
            .object(["vehicle": .string(bus), "driver": .string(driver), "students": .number(14), "adults": .number(3)]),
            .object(["vehicle": .string("v2"), "students": .number(0), "adults": .number(1)]),
        ])]))
        XCTAssertEqual(TripSchedule.cardArgs("TRIP-4"), .object(["p_id": .string("TRIP-4")]))
    }

    func testOnceSeatedTheTripWaitsForItsApprover() {
        let seated = TripSchedule(json: json("""
        {"allowed": true, "trip": {"id": "TRIP-4", "status": "Requested", "seated": true, "students": 14, "adults": 3},
         "assigned": [{"vehicle": "\(bus)", "number": "101", "driver": "\(driver)", "driver_name": "Devon Marsh", "students": 14, "adults": 3}],
         "can": {"schedule": true, "decide": false}}
        """))
        XCTAssertFalse(seated.next.mine)
        XCTAssertEqual(seated.assignedLines.count, 1)
        XCTAssertEqual(seated.startingSeats, [TripSchedule.Seat(vehicle: bus, driver: driver, students: 14, adults: 3)])
    }

    // MARK: A bus incident

    private var report: BusIncident {
        BusIncident(json: json("""
        {"allowed": true, "id": "\(incident)", "number": "TI-1", "kind": "Student behavior", "status": "Referred",
         "what": "Demo narrative: stood up while the bus was moving.", "where": "Middle seats", "bus": "101",
         "run": "Riverbend north, afternoon", "campus_name": "Riverbend Elementary (demo)", "reported_by": "Ruth Castillo",
         "at": "2026-12-15T21:40:00+00:00",
         "students": [{"student": "s1", "name": "Esme Harper"}],
         "referrals": [{"campus": "\(campus)", "campus_name": "Riverbend Elementary (demo)", "filed": false, "filed_by": null, "mine": true}],
         "behaviors": [{"code": "B01", "label": "Classroom disruption"}],
         "can": {"close": false, "collision": false}}
        """))
    }

    func testTheCampusFilesItInStudentRecords() {
        let card = report
        XCTAssertTrue(card.mayFile)
        XCTAssertFalse(card.mayClose)
        XCTAssertEqual(card.students, ["Esme Harper"])
        XCTAssertEqual(card.next?.mine, true)
        XCTAssertEqual(BusIncident.id(fromKey: "tr-incident:\(incident):\(campus)"), incident)
        XCTAssertEqual(BusIncident.fileArgs(incident, behavior: "B01"),
                       .object(["p_incident": .string(incident), "p_behavior": .string("B01")]))
    }

    func testOnceFiledTheOfficeClosesItWithANote() {
        let filed = BusIncident(json: json("""
        {"allowed": true, "id": "\(incident)", "number": "TI-1", "status": "Referred",
         "referrals": [{"campus": "\(campus)", "campus_name": "Riverbend Elementary (demo)", "filed": true, "filed_by": "Pat Lee", "mine": false}],
         "can": {"close": true}}
        """))
        XCTAssertFalse(filed.mayFile)
        XCTAssertEqual(filed.next?.mine, true)
        XCTAssertNotNil(BusIncident.closeProblem("done"))
        XCTAssertNil(BusIncident.closeProblem("Talked with the family and the driver."))
        XCTAssertEqual(BusIncident.closeArgs(incident, note: "  Talked with the family and the driver. "),
                       .object(["p_id": .string(incident), "p_note": .string("Talked with the family and the driver.")]))
    }

    func testAnIncidentThatIsNotTheirsSaysWhy() {
        let refused = BusIncident(json: json(#"{"allowed": false, "reason": "This incident opens for Transportation office staff."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertFalse(refused.mayFile)
        XCTAssertEqual(refused.reason, "This incident opens for Transportation office staff.")
    }
}
