import XCTest
@testable import K12StackCore

/// Transportation's website screens on the phone (0286): each screen's answer read as the phone shows it, the words
/// for each state, and each action's arguments as the stack's own function takes them.
final class TransportationScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    // MARK: Record notice and the shared form

    func testTheRecordNoticeComesBeforeRidersAndSpecialTransportation() {
        let notice = TRRecordNotice(json: json(#"{"needs_ack": true, "title": "Before you open a student education record", "text": "Pause and confirm.", "logged": "Your acknowledgement is logged.", "hours": 12}"#))
        XCTAssertTrue(notice.needsAck)
        XCTAssertEqual(notice.footer, "Your acknowledgement is logged. You will be asked again after 12 hours.")
        XCTAssertEqual(TRRecordNotice.screens, ["Riders", "Special transportation"])
        XCTAssertEqual(TRRecordNotice.args, .object(["p_class": .string("student")]))
        XCTAssertFalse(TRRecordNotice(json: .null).needsAck)
    }

    func testAFormSaysWhatIsMissingFirst() {
        let form = TRTripRates.rateForm()
        var values = form.start
        XCTAssertEqual(form.problem(values), "Fill in amount in dollars.")
        values["amount"] = "two"
        XCTAssertEqual(form.problem(values), "Amount in dollars is a number.")
        values["amount"] = "2.85"
        values["starts"] = "July 1"
        XCTAssertEqual(form.problem(values), "From is a day.")
        values["starts"] = "2026-07-01"
        XCTAssertNil(form.problem(values))
        XCTAssertEqual(form.args(values), .object(["p_kind": .string("Per mile"), "p_amount": .number(2.85),
                                                   "p_starts_on": .string("2026-07-01"), "p_note": .null]))
        XCTAssertEqual(TRForm.refusal(json(#"{"allowed": false, "reason": "Only managers set rates."}"#)), "Only managers set rates.")
        XCTAssertNil(TRForm.refusal(json(#"{"allowed": true}"#)))
    }

    // MARK: Overview

    private let overview = #"""
    {"allowed": true, "riders": 70, "assigned": 51, "unassigned": 19, "to_review": 1, "to_confirm": 29, "not_assessed": 16,
     "runs": 8, "runs_over": 2, "routes": 4, "routes_no_driver": 1, "routes_no_vehicle": 0, "vehicles": 5, "vehicles_out": 1,
     "belts_unrecorded": 1, "drivers": 3, "stops": 9, "routes_to_cover": 1, "drivers_not_ready": 0, "inspections_failed_today": 0,
     "can_confirm": true, "sample": true, "capacity_rule": {"asks": "No standing."}}
    """#

    func testTheOverviewSaysWhatIsWaitingMostPressingFirst() {
        let o = TROverview(json: json(overview))
        XCTAssertTrue(o.allowed)
        XCTAssertEqual(o.tiles.count, 10)
        XCTAssertEqual(o.tiles.first?.screen, "Riders")
        XCTAssertEqual(o.tiles.first { $0.title == "Runs over their seats" }?.tone, "bad")
        XCTAssertEqual(o.firstThings.first, "1 route needs a driver today. Cover it on Drivers.")
        XCTAssertTrue(o.firstThings.contains("29 categories wait for you to confirm, on Riders."))
        XCTAssertEqual(o.firstThings.last, "19 riders have no run yet. Assign them on Riders.")
        XCTAssertFalse(TROverview(json: .null).allowed)
        XCTAssertEqual(TROverview(json: json(#"{"allowed": true}"#)).firstThings,
                       ["Nothing is waiting. Every rider has a run and every route has a driver."])
    }

    // MARK: Riders

    private let riders = #"""
    {"allowed": true, "share_on": true, "can_route": true, "can_record": true, "can_confirm": true, "can_reveal": true, "sample": true,
     "categories": ["Two or more miles", "District choice"], "measures": ["Measured on a map by a person", "Built-in estimate"],
     "campuses": [{"id": "c1", "name": "Riverbend Elementary (demo)"}],
     "riders": [
       {"id": "r1", "name": "Sofia Yamada", "grade": "6", "campus": "c1", "campus_name": "Riverbend Elementary (demo)", "enrolled": true,
        "has_home": true, "review": "Student Records moved this rider to another campus.", "to_school": null, "from_school": null, "eligibility": null},
       {"id": "r2", "name": "Abel Meyer", "grade": "3", "campus": "c1", "campus_name": "Riverbend Elementary (demo)", "enrolled": true,
        "has_home": true, "review": null,
        "to_school": {"run": "Riverbend north, morning", "run_id": "n1", "assignment": "a1"}, "from_school": null,
        "eligibility": {"category": "District choice", "state": "Confirmed", "distance": 1.3, "measured_how": "Measured on a map by a person", "confirmed_by": "Lena Okafor"}},
       {"id": "r3", "name": null, "grade": "K", "campus": "c1", "campus_name": "Riverbend Elementary (demo)", "enrolled": true,
        "has_home": false, "review": null, "to_school": null, "from_school": null, "eligibility": null},
       {"id": "r4", "name": "Ana Patel", "grade": "12", "campus": "c1", "campus_name": "Riverbend Elementary (demo)", "enrolled": false,
        "has_home": true, "review": null, "to_school": null, "from_school": null, "eligibility": null}]}
    """#

    private let routes = #"""
    {"allowed": true, "can_route": true, "sample": true,
     "campuses": [{"id": "c1", "name": "Riverbend Elementary (demo)"}],
     "vehicles": [{"id": "v1", "label": "101, School bus, 71 seats"}], "drivers": [{"id": "d1", "name": "Ruth Castillo"}],
     "depots": [{"id": "p1", "name": "Central bus barn"}],
     "tiers": [{"id": "t1", "name": "Tier 2", "morning_bell": "08:05", "afternoon_bell": "15:20", "campuses": ["c1"], "campus_names": ["Riverbend Elementary (demo)"]}],
     "stops": [{"id": "s1", "name": "Sample Oak Street at 1st", "lat": 31.02, "lng": -97.03, "active": true, "runs": 2}],
     "routes": [{"id": "rt1", "name": "Route 1", "active": true, "vehicle": "v1", "vehicle_number": "101", "driver": null, "driver_name": null,
                 "depot": "p1", "depot_name": "Central bus barn",
                 "runs": [{"id": "n1", "name": "Riverbend north, morning", "direction": "To school", "campus": "c1",
                           "campus_name": "Riverbend Elementary (demo)", "tier": "t1", "tier_name": "Tier 2", "active": true,
                           "riders": 72, "seats": 71, "over": true,
                           "stops": [{"stop": "s1", "name": "Sample Oak Street at 1st", "at": "07:26"}]},
                          {"id": "n2", "name": "Old run", "direction": "From school", "campus": "c1", "active": false, "riders": 0,
                           "seats": null, "over": false, "stops": []}]}]}
    """#

    func testRidersAreGroupedTheWayTheOfficeWorksThem() {
        let home = TRRidersHome(json: json(riders))
        XCTAssertEqual(home.groups().map(\.title), ["Look at these first", "No run yet", "Riding", "No longer enrolled"])
        XCTAssertEqual(home.groups().first?.riders.map(\.id), ["r1"])
        XCTAssertEqual(home.groups(matching: "abel").map(\.title), ["Riding"])
        let abel = home.rider("r2")
        XCTAssertEqual(abel?.categoryWords, "District choice, 1.30 miles, measured on a map by a person. Confirmed by Lena Okafor.")
        XCTAssertEqual(abel?.rideWords, "To school: Riverbend north, morning. From school: none.")
        XCTAssertEqual(home.rider("r3")?.shownName, "Name not shared")
        XCTAssertEqual(home.rider("r3")?.next(canRoute: true, canConfirm: true).text, "Assign a run and a stop.")
        XCTAssertEqual(home.rider("r1")?.next(canRoute: true, canConfirm: true).text, "Student Records moved this rider to another campus.")
    }

    func testAssigningOffersOnlyRunsInUseForTheRidersCampus() throws {
        let home = TRRidersHome(json: json(riders))
        let routes = TRRoutesHome(json: json(self.routes))
        XCTAssertEqual(routes.stopChoices(campus: "c1").map(\.label), ["Riverbend north, morning (To school): Sample Oak Street at 1st at 07:26"])
        let rider = try XCTUnwrap(home.rider("r3"))
        let form = TRRidersHome.assignForm(rider, routes: routes)
        XCTAssertEqual(form.args(["pick": "n1|s1"]), .object(["p_rider": .string("r3"), "p_run": .string("n1"), "p_stop": .string("s1"), "p_starts_on": .null]))
        XCTAssertNotNil(form.problem([:]))
    }

    func testOpeningAHomeNeedsAReasonSomeoneCouldReadLater() {
        XCTAssertNotNil(TRRidersHome.reasonProblem("route"))
        XCTAssertNil(TRRidersHome.reasonProblem("Checking the stop for the new run"))
        XCTAssertEqual(TRRidersHome.revealArgs(rider: "r1", reason: "  Checking the stop  "),
                       .object(["p_rider": .string("r1"), "p_reason": .string("Checking the stop")]))
        let opened = TRRiderReveal(json: json(#"{"name": "Abel Meyer", "address": "1 Sample Lane", "home_lat": 31.0, "home_lng": -97.0, "home_source": "Entered by a person", "pickup_adults": ["Pat Meyer"], "stops": [{"direction": "To school", "run": "Riverbend north, morning", "stop": "Oak at 1st", "at": "07:26"}]}"#))
        XCTAssertTrue(opened.allowed)
        XCTAssertEqual(opened.facts.map(\.label), ["Address on file in Student Records", "Home point", "Adults who may pick up", "To school"])
        XCTAssertEqual(opened.facts.last?.value, "Riverbend north, morning: Oak at 1st at 07:26")
        let refused = TRRiderReveal(json: json(#"{"allowed": false, "reason": "Say why."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(TRRidersHome.homePointForm("r1", lat: nil, lng: nil).problem(["lat": "31.0", "lng": ""]),
                       "Give both the latitude and the longitude, or neither.")
    }

    func testABuiltInEstimateIsNeverSentAsADistance() {
        let check = TREligibility(json: json(#"""
        {"allowed": true, "can_record": true, "can_confirm": true, "categories": ["Two or more miles"], "measures": ["Built-in estimate"],
         "checks": [{"name": "Home point", "ok": true, "text": "On record."}, {"name": "Distance", "skipped": true, "text": "No."}],
         "record": {"category": "Two or more miles", "state": "Pause and confirm", "distance": 2.4, "measured_how": "Built-in estimate"},
         "estimate": {"miles": 2.41, "straight_miles": 1.85, "factor": 1.3},
         "areas": [{"id": "h1", "name": "Depot Street crossing", "counts": false}]}
        """#))
        XCTAssertEqual(check.checks.map(\.name), ["Home point"])
        XCTAssertTrue(check.mayConfirmNow)
        XCTAssertEqual(check.areas.first?.label, "Depot Street crossing (cannot be confirmed today)")
        let form = check.recordForm(rider: "r1")
        XCTAssertEqual(form.start["distance"], "")
        let args = form.args(["category": "Two or more miles", "how": "Built-in estimate", "distance": "3", "area": "", "note": ""])
        XCTAssertEqual(args?["p_distance"], .null)
        XCTAssertEqual(args?["p_measured_how"], .string("Built-in estimate"))
        XCTAssertEqual(check.confirmForm(rider: "r1").args([:])?["p_basis"], .null)
    }

    // MARK: Stops and routes

    func testRoutesSayWhatTheyLack() throws {
        let home = TRRoutesHome(json: json(routes))
        let route = try XCTUnwrap(home.routes.first)
        XCTAssertEqual(route.line, "Vehicle 101. Driver none yet. Depot Central bus barn.")
        XCTAssertEqual(route.who?.text, "No driver is named for this route.")
        XCTAssertEqual(route.runs[0].seatWords, "72 of 71 seats, over")
        XCTAssertEqual(route.runs[1].seatWords, "0 riders, no vehicle")
        XCTAssertEqual(route.runs[0].stopWords, "07:26 Sample Oak Street at 1st")
        XCTAssertEqual(home.route(ofRun: "n2")?.id, "rt1")
        let save = home.routeForm(route).args(["name": "Route 1", "vehicle": "v1", "driver": "", "depot": "p1", "active": "Yes"])
        XCTAssertEqual(save, .object(["p_id": .string("rt1"), "p_name": .string("Route 1"), "p_vehicle": .string("v1"), "p_driver": .null,
                                      "p_depot": .string("p1"), "p_active": .bool(true)]))
        let tier = home.tierForm(home.tiers.first).args(["name": "Tier 2", "morning": "08:05", "afternoon": "", "campuses": "c1", "note": ""])
        XCTAssertEqual(tier?["p_campuses"], .array([.string("c1")]))
        XCTAssertEqual(TRRoutesHome.runStopsArgs(run: "n1", stops: route.runs[0].stops),
                       .object(["p_run": .string("n1"), "p_stops": .array([.object(["stop": .string("s1"), "at": .string("07:26")])])]))
        let run = TRRunDetail(json: json(#"{"allowed": true, "name": "Riverbend north, morning", "direction": "To school", "campus_name": "Riverbend Elementary (demo)", "vehicle_number": "101", "seats": 71, "driver_name": "Ruth Castillo", "riders": 14, "stops": [{"stop": "s1", "seq": 1, "at": "07:20", "name": "Quarry Road", "riders": 3}]}"#))
        XCTAssertEqual(run.line, "To school, Riverbend Elementary (demo). Vehicle 101, 71 seats. Driver Ruth Castillo. 14 riders assigned.")
        XCTAssertFalse(run.over)
    }

    // MARK: Map

    func testTheMapTurnsTheServersLinesIntoPointsAndSaysWhenNoBusReports() {
        let map = TRMapHome(json: json(#"""
        {"allowed": true, "can_route": true, "stops_without_point": 1, "line_note": "Straight lines.",
         "stops": [{"id": "s1", "name": "Oak at 1st", "lat": 31.02, "lng": -97.03, "boarding": 1, "runs": 2},
                   {"id": "s2", "name": "No point yet", "lat": null, "lng": null, "boarding": 0, "runs": 0}],
         "depots": [{"id": "p1", "name": "Central bus barn", "lat": 30.988, "lng": -97.02}],
         "runs": [{"id": "n1", "name": "Riverbend north, morning", "line": [[-97.044, 31.058], [-97.031, 31.024]]}],
         "history": [{"id": "h1", "label": "Moved Oak at 1st", "by": "Sam Whitfield", "undone": false, "can_undo": true}]}
        """#))
        XCTAssertEqual(map.runs.first?.line.first, TRPoint(lat: 31.058, lng: -97.044))
        XCTAssertNil(map.stops[1].point)
        XCTAssertEqual(map.stops[0].line, "1 rider boards here, on 2 runs.")
        XCTAssertEqual(map.withoutPointWords, "1 stop has no point yet and is not drawn.")
        XCTAssertEqual(TRMapHome.moveForm(map.stops[0]).args(["lat": "31.1", "lng": "-97.1"]),
                       .object(["p_stop": .string("s1"), "p_lat": .number(31.1), "p_lng": .number(-97.1)]))

        let none = TRLive(json: json(#"{"allowed": true, "provider": "Simulator", "simulated": false, "buses": []}"#))
        XCTAssertTrue(none.buses.isEmpty)
        XCTAssertTrue(none.words.hasPrefix("No GPS provider is connected yet"))
        let demo = TRLive(json: json(#"{"allowed": true, "provider": "Simulator", "simulated": true, "buses": []}"#))
        XCTAssertTrue(demo.words.hasPrefix("No live position is reported right now."))
        let two = TRLive(json: json(#"{"allowed": true, "provider": "Zonar", "simulated": false, "buses": [{"vehicle": "v1", "bus": "101", "lat": 31.0, "lng": -97.0}, {"vehicle": "v2", "bus": "102", "lat": 31.1, "lng": -97.1}]}"#))
        XCTAssertEqual(two.words, "2 buses have reported where they are in the last ten minutes.")
    }

    func testAHazardousAreaIsTypedAsItsCorners() {
        XCTAssertEqual(TRHazards.corners("29.6012, -95.6205\n29.6, -95.62\n\n29.61 -95.61"),
                       [TRPoint(lat: 29.6012, lng: -95.6205), TRPoint(lat: 29.6, lng: -95.62), TRPoint(lat: 29.61, lng: -95.61)])
        XCTAssertNil(TRHazards.corners("29.6, -95.6\n29.7, -95.7"))
        XCTAssertNil(TRHazards.corners("29.6, -95.6\nnorth\n29.7, -95.7"))
        let hazards = TRHazards(json: json(#"""
        {"allowed": true, "can_write": true, "can_confirm": true, "kinds": ["Hazardous traffic conditions"],
         "policies": [{"id": "p1", "title": "Hazard areas", "adopted_on": "2026-06-04", "kept_at": "Item 7", "state": "Pause and confirm",
                       "recorded_by": "Sam Whitfield", "areas": 1, "mine": true}],
         "areas": [{"id": "a1", "name": "Depot Street", "kind": "Hazardous traffic conditions", "conditions": "Four lanes", "policy": "p1",
                    "shape": [[30.953, -97.019], [30.953, -97.007], [30.964, -97.007]], "active": true, "counts": false, "riders": 7}],
         "campuses": [{"id": "c1", "name": "Founders High (demo)", "lat": 30.97, "lng": -97.02, "landmark": "Flagpole", "source": "Transportation", "set_by": "Sam Whitfield"}]}
        """#))
        XCTAssertFalse(hazards.mayConfirm(hazards.policies[0]), "The person who entered a policy does not confirm it")
        XCTAssertEqual(hazards.areas[0].shape.first, TRPoint(lat: 30.953, lng: -97.019))
        XCTAssertEqual(hazards.campuses[0].line, "Set by Transportation: Flagpole, Sam Whitfield.")
        let form = hazards.areaForm(hazards.areas[0])
        XCTAssertEqual(form.start["corners"], "30.953, -97.019\n30.953, -97.007\n30.964, -97.007")
        XCTAssertNotNil(form.problem(form.start.merging(["corners": "1, 2"]) { $1 }))
        XCTAssertEqual(form.args(form.start)?["p_shape"],
                       .array([.array([.number(30.953), .number(-97.019)]), .array([.number(30.953), .number(-97.007)]),
                               .array([.number(30.964), .number(-97.007)])]))
        XCTAssertEqual(TRHazards.retireArgs(hazards.areas[0]), .object(["p_id": .string("a1"), "p_active": .bool(false)]))
    }

    // MARK: Drivers

    func testCoverageOffersOnlyDriversWhoAreReadyAndFree() {
        let cov = TRCoverage(json: json(#"""
        {"allowed": true, "day": "2026-12-21", "school_day": true, "can_cover": true,
         "routes": [{"id": "rt3", "name": "Route 3", "driver": "d2", "driver_name": "Hana Kowalski", "state": "Absent"},
                    {"id": "rt1", "name": "Route 1", "driver": "d3", "driver_name": "Ruth Castillo", "state": "Driving"}],
         "drivers": [{"id": "d1", "name": "Devon Marsh", "ready": true, "route": "Route 2", "absence": null, "covering": null},
                     {"id": "d2", "name": "Hana Kowalski", "ready": true, "route": "Route 3", "absence": "Absent", "covering": null},
                     {"id": "d4", "name": "Otis Bell", "ready": false, "route": null, "absence": null, "covering": null}]}
        """#))
        XCTAssertEqual(cov.toCover.map(\.id), ["rt3"])
        XCTAssertEqual(cov.routes[0].words, "Hana Kowalski is off. Choose who covers it.")
        XCTAssertEqual(cov.candidates(cov.routes[0]).map(\.label), ["Devon Marsh (drives Route 2)"])
        XCTAssertEqual(cov.coverForm(cov.routes[0]).args(["driver": "d1", "note": ""]),
                       .object(["p_route": .string("rt3"), "p_day": .string("2026-12-21"), "p_driver": .string("d1"), "p_note": .null]))
        XCTAssertEqual(cov.uncoverArgs(cov.routes[0])["p_driver"], .null)
        XCTAssertEqual(TRCoverage.args(day: nil), .object(["p_day": .null]))

        let drivers = TRDriversHome(json: json(#"""
        {"allowed": true, "can_drivers": true, "required": [{"name": "School bus certificate"}],
         "drivers": [{"id": "d1", "person": "e1", "name": "Devon Marsh", "status": "Active",
                      "check": {"ready": true, "cleared": true, "absence": null, "inactive": false, "none_required": false,
                                "items": [{"name": "Medical certificate", "state": "Expiring", "expires": "2027-01-02"}]}}],
         "people": [{"id": "e9", "name": "Lena Okafor", "title": "Director of Transportation"}]}
        """#))
        XCTAssertEqual(drivers.drivers[0].state, "Ready, look ahead")
        XCTAssertEqual(drivers.drivers[0].tone, "warn")
        XCTAssertEqual(drivers.drivers[0].lookAhead, ["Medical certificate: expiring Jan 2, 2027"])
        XCTAssertEqual(drivers.people.first?.label, "Lena Okafor, Director of Transportation")
        XCTAssertEqual(drivers.editForm(drivers.drivers[0]).args(["depot": "", "status": "Inactive", "note": ""])?["p_person"], .string("e1"))
    }

    // MARK: Fleet

    func testFleetInspectsAnyBusWithTheDistrictsChecklist() throws {
        let fleet = TRFleetHome(json: json(#"""
        {"allowed": true, "can_fleet": true, "kinds": ["School bus"],
         "vehicles": [{"id": "v1", "number": "101", "kind": "School bus", "capacity": 71, "status": "In service", "three_point_belts": null,
                       "odometer": 104320, "year_start_odometer": 94000, "today": {"Pre-trip": "Passed"}},
                      {"id": "v3", "number": "103", "kind": "School bus", "capacity": 71, "status": "Out of service", "today": {}}],
         "checklist": [{"id": "i2", "kind": "Post-trip", "label": "Walk the aisle", "critical": false, "sort": 20, "active": true},
                       {"id": "i1", "kind": "Pre-trip", "label": "Brakes", "critical": true, "sort": 10, "active": true},
                       {"id": "i3", "kind": "Post-trip", "label": "Old item", "critical": false, "sort": 5, "active": false}],
         "depots": [{"id": "p1", "name": "Central bus barn", "active": true, "vehicles": 4}],
         "rule": {"asks": "Three-point belts."}}
        """#))
        XCTAssertEqual(fleet.vehiclesFirst.map(\.number), ["103", "101"])
        let bus = fleet.vehicles[0]
        XCTAssertEqual(bus.beltsWords, "Three-point belts: not recorded")
        XCTAssertEqual(bus.todayWords, "Pre-trip passed. Post-trip not done.")
        let inspection = try XCTUnwrap(fleet.inspection(bus))
        XCTAssertEqual(inspection.kind, .postTrip)
        XCTAssertEqual(inspection.items.map(\.label), ["Walk the aisle"])
        XCTAssertEqual(fleet.rules, ["Three-point belts."])
        let save = fleet.vehicleForm(bus).args(fleet.vehicleForm(bus).start)
        XCTAssertEqual(save?["p_fields"]?["three_point_belts"], .string(""))
        XCTAssertEqual(save?["p_fields"]?["capacity"], .string("71"))
        XCTAssertNotNil(TRFleetHome.readingForm(bus).problem([:]))
        XCTAssertEqual(TRFleetHome.readingForm(bus).args(["odometer": "104,400", "gallons": "", "note": ""])?["p_odometer"], .number(104400))
    }

    // MARK: Trips

    private let trips = #"""
    {"allowed": true, "can": {"schedule": true, "rates": true, "office": true},
     "campuses": [{"id": "c1", "name": "Lakeview Middle (demo)"}], "accounts": [{"id": "ac1", "key": "199-6412", "name": "Student travel"}],
     "rates": {"per_mile": 2.85, "per_hour": 24.5},
     "trips": [{"id": "TRIP-2", "kind": "Field trip", "purpose": "Science museum", "destination": "Museum", "status": "Requested", "seated": true,
                "students": 50, "adults": 6, "wheelchair": 1, "estimate": 412.5, "requested_by": "Tyrell Brooks"},
               {"id": "TRIP-3", "kind": "Field trip", "purpose": "Zoo", "destination": "Zoo", "status": "Approved", "seated": true, "students": 20, "adults": 2},
               {"id": "TRIP-8", "kind": "Extracurricular", "purpose": "Climbing gym", "destination": "Gym", "status": "Denied", "students": 30, "adults": 2,
                "decision_note": "Too few adults."}]}
    """#

    func testTripsSplitAsAPersonLooksForThem() throws {
        let home = TRTripsHome(json: json(trips))
        XCTAssertEqual(home.waiting.map(\.id), ["TRIP-2"])
        XCTAssertEqual(home.ahead.map(\.id), ["TRIP-3"])
        XCTAssertEqual(home.earlier.map(\.id), ["TRIP-8"])
        let trip = home.waiting[0]
        XCTAssertEqual(trip.riderWords, "50 students, 6 adults, 1 needing a wheelchair spot")
        XCTAssertEqual(trip.statusWords, "Buses on it; waiting for approval")
        let form = home.requestForm()
        var values = form.start
        values.merge(["purpose": "Science museum", "destination": "Museum", "campus": "c1", "day": "2027-02-03", "leaves": "09:00",
                      "returns": "14:00", "students": "50", "account": "ac1"]) { $1 }
        let args = try XCTUnwrap(form.args(values))
        XCTAssertEqual(args["p_fields"]?["students"], .string("50"))
        XCTAssertEqual(args["p_fields"]?["kind"], .string("Field trip"))
        XCTAssertNil(args["p_fields"]?["miles"], "A field left empty is not sent")
        let item = TRTripCard.approvalItem(trip)
        XCTAssertEqual(item.source, "transportation.trips")
        XCTAssertEqual(item.key, "tr-trip:TRIP-2:approve")
        XCTAssertEqual(FieldTrip.step(fromKey: item.key), "approve")
    }

    func testATripCardSaysWhoIsNext() {
        let card = TRTripCard(json: json(#"""
        {"allowed": true, "can": {"schedule": false, "decide": true, "complete": false, "cancel": true},
         "trip": {"id": "TRIP-2", "purpose": "Science museum", "status": "Requested", "seated": true, "students": 50, "adults": 6},
         "checks": [{"name": "Seats for everyone", "ok": true, "text": "Every rider has a seat."}, {"name": "Cost", "skipped": true, "text": ""}],
         "estimate": {"amount": 412.5, "basis": "From the buses on it"},
         "assigned": [{"kind": "School bus", "number": "101", "driver_name": "Devon Marsh", "students": 50, "adults": 6}]}
        """#))
        XCTAssertEqual(card.checks.map(\.name), ["Seats for everyone"])
        XCTAssertEqual(card.next.text, "Seats are set. The approval is yours, with Face ID.")
        XCTAssertTrue(card.next.mine)
        XCTAssertEqual(card.buses, ["School bus 101, Devon Marsh, 50 students and 6 adults"])
        XCTAssertNotNil(card.trip.map { TRTripCard.cancelForm($0).problem([:]) } ?? nil)
    }

    // MARK: Special transportation

    func testANeedIsSaidPlainlyAndRecordedAsThePlanRequires() {
        let need = TRNeed(json: json(#"{"plan": "Special education", "wheelchair": true, "restraint": "Safety vest", "aide": true, "door_to_door": false, "note": "Help with the vest."}"#))
        XCTAssertTrue(need.allowed)
        XCTAssertEqual(need.words, "A wheelchair spot, a safety vest and an aide on the bus.")
        XCTAssertEqual(TRNeed(json: json(#"{"plan": "Section 504"}"#)).words, "Nothing recorded.")
        let home = TRSpecialHome(json: json(#"""
        {"allowed": true, "day": "2026-12-21", "plans": ["Special education", "Section 504"], "restraints": ["Car seat", "Safety vest"],
         "riders": [{"rider": "r1", "name": "Silas Walsh", "campus_name": "Riverbend Elementary (demo)", "since": "2026-12-01", "runs": []}],
         "runs": [{"id": "n1", "name": "Riverbend north, morning", "checks": [{"label": "Aide", "tone": "bad", "detail": "No aide is named."}]}],
         "all_runs": [{"id": "n1", "name": "Riverbend north, morning", "aide": "Mia Torres"}],
         "people": [{"id": "e1", "name": "Mia Torres", "title": "Bus aide"}]}
        """#))
        XCTAssertEqual(home.riders[0].line, "Riverbend Elementary (demo). Not on a run today. Since Dec 1, 2026.")
        XCTAssertEqual(home.runs[0].checks.first?.fix, "Name an aide on this run.")
        let form = home.needForm(rider: "r1", name: "Silas Walsh", riders: [], current: need)
        let args = form.args(form.start)
        XCTAssertEqual(args?["p_rider"], .string("r1"))
        XCTAssertEqual(args?["p"]?["wheelchair"], .bool(true))
        XCTAssertEqual(args?["p"]?["restraint"], .string("Safety vest"))
        XCTAssertNil(args?["p"]?["plan_date"])
        let picking = home.needForm(rider: nil, name: nil, riders: [TRChoice(id: "r9", label: "Ana Patel")], current: nil)
        XCTAssertEqual(picking.fields.first?.id, "rider")
        XCTAssertEqual(picking.args(["rider": "r9", "plan": "Section 504"])?["p_rider"], .string("r9"))
        let drills = TRDrills(json: json(#"{"allowed": true, "drills": [], "runs_without": ["Founders north, morning"]}"#))
        XCTAssertEqual(drills.withoutWords, "1 run has no drill this school year: Founders north, morning.")
    }

    // MARK: Incidents

    func testAnIncidentIsReportedOnARunOrABusAlone() throws {
        let home = TRIncidentsHome(json: json(#"""
        {"allowed": true, "office": true, "kinds": ["Student behavior", "Collision"],
         "runs": [{"id": "n1", "name": "Riverbend north, afternoon", "bus": "101"}], "buses": [{"id": "v6", "number": "A1"}],
         "incidents": [{"id": "i1", "number": "TI-1", "kind": "Student behavior", "run": "Riverbend north, afternoon", "bus": "101",
                        "students": 1, "status": "Referred", "to_file": 1},
                       {"id": "i2", "number": "TI-2", "kind": "Collision", "bus": "102", "status": "Closed", "collision": "Complete"}]}
        """#))
        XCTAssertEqual(home.places.map(\.id), ["run|n1", "bus|v6"])
        XCTAssertEqual(home.open.first?.statusWords, "Sent to the campus, 1 to file")
        XCTAssertEqual(home.open.first?.place, "Riverbend north, afternoon, bus 101")
        XCTAssertEqual(home.closed.map(\.number), ["TI-2"])
        XCTAssertEqual(TRIncidentsHome.run(of: "run|n1"), "n1")
        XCTAssertNil(TRIncidentsHome.run(of: "bus|v6"))

        let riders = TRIncidentsHome.riders(json(#"{"riders": [{"student": "s1", "name": "Abel Meyer"}, {"student": "s2", "name": "Cole Brooks"}]}"#))
        let form = home.reportForm(place: "run|n1", riders: riders, now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(form.fields.filter { $0.id.hasPrefix("student_") }.count, 3)
        let args = try XCTUnwrap(form.args(["kind": "Student behavior", "at": "1970-01-01T00:00:00Z", "where": "", "what": "Shoving in the aisle.",
                                            "student_1": "s1", "student_2": "s1", "student_3": "s2"]))
        XCTAssertEqual(args["p"]?["run"], .string("n1"))
        XCTAssertNil(args["p"]?["vehicle"])
        XCTAssertNil(args["p"]?["where"])
        XCTAssertEqual(args["p"]?["students"], .array([.string("s1"), .string("s2")]))
        let onBus = home.reportForm(place: "bus|v6", riders: []).args(["kind": "Collision", "at": "1970-01-01T00:00:00Z", "what": "Backed into a post."])
        XCTAssertEqual(onBus?["p"]?["vehicle"], .string("v6"))
        XCTAssertEqual(onBus?["p"]?["students"], .array([]))
    }

    func testCollisionInjuriesAreTypedWithoutNames() {
        XCTAssertEqual(TRIncidentsHome.injuries("Student, bruised arm, yes\n\nadult, cut hand, not known")?.count, 2)
        XCTAssertNil(TRIncidentsHome.injuries("Abel, bruised arm, yes"))
        XCTAssertEqual(TRIncidentsHome.injuries(""), [])
        let form = TRIncidentsHome.collisionForm(incident: "i2", current: json(#"{"belts": "Lap only", "students": 3, "adults": 1, "injuries": [{"who": "Student", "injury": "bruise", "belt": "Yes"}]}"#))
        XCTAssertEqual(form.start["injuries"], "Student, bruise, Yes")
        XCTAssertEqual(form.args(form.start)?["p"]?["students"], .number(3))
        XCTAssertNotNil(form.problem(form.start.merging(["injuries": "Abel hurt"]) { $1 }))
    }

    // MARK: What the rules ask

    func testTheRulesNameWhereEachWasRead() {
        XCTAssertEqual(TRRules.citeText(citation: "Tex. Educ. Code 48.151", cite: "48.151(b)(1)"), "Tex. Educ. Code 48.151, 48.151(b)(1)")
        XCTAssertEqual(TRRules.citeText(citation: "Tex. Transp. Code 545.2535 and 545.426", cite: "545.426"), "Tex. Transp. Code 545.2535 and 545.426")
        XCTAssertEqual(TRRules.citeText(citation: "Tex. Educ. Code ch. 34", cite: "34.003"), "Tex. Educ. Code ch. 34, 34.003")
        XCTAssertEqual(TRRules.citeText(citation: nil, cite: "34.003"), "34.003")
        let rules = TRRules(json: json(#"""
        {"allowed": true, "not_read": 1, "topics": ["Drivers", "On the road"],
         "requirements": [{"code": "d1", "topic": "Drivers", "label": "Certificate", "asks": "A driver holds one.", "citation": "19 TAC 14", "cite": ""}],
         "sources": [{"id": "s1", "citation": "Tex. Educ. Code ch. 34", "title": "Transportation", "kind": "Statute", "read_on": "2026-12-13"},
                     {"id": "s2", "citation": "TxDPS manual", "title": "Bus safety", "kind": "Agency guidance", "read_on": null}]}
        """#))
        XCTAssertEqual(rules.topics.map(\.requirements.count), [1, 0])
        XCTAssertEqual(rules.topics[0].requirements[0].whereRead, "19 TAC 14")
        XCTAssertEqual(rules.notReadWords, "1 of 2 sources could not be read at the source. Each says Not read below. Nothing in the system rests on them.")
    }

    // MARK: Homes and distance, roads and turn by turn (0761 to 0763)

    private let homes = #"""
    {"allowed": true, "riders": 48, "can_place": true, "can_measure": true, "can_confirm": true, "close_miles": 0.1, "note": "Homes stay in the district.",
     "rule": {"asks": "Measure by the shortest route.", "cite": "Handbook, section 6.1", "citation": "TEA School Transportation Allotment Handbook"},
     "road_maps": [{"id": "m1", "source": "Made up for the demo", "made_on": "2026-11-24", "state": "In use", "roads": 1637, "miles": 1294.6, "used_by": "Sam Whitfield", "sample": true, "credit": "These roads do not exist"}],
     "address_books": [{"id": "b1", "source": "County points", "made_on": null, "state": "Ready", "addresses": 1, "streets": 7}],
     "campuses": [
       {"id": "c1", "name": "Lakeview Middle (demo)", "landmark": "Bus loop entrance", "has_point": true, "riders": 24, "homes": 22, "measured": 20, "two_plus": 19,
        "close": 1, "look": 0, "not_found": 0, "no_address": 0, "problems": 2, "differs": 0, "to_record": 7, "to_confirm": 3, "yours": 1},
       {"id": "c2", "name": "Founders High (demo)", "landmark": null, "has_point": false, "riders": 24, "homes": 24, "measured": 0, "two_plus": 0,
        "close": 0, "look": 0, "not_found": 0, "no_address": 0, "problems": 0, "differs": 0, "to_record": 0, "to_confirm": 0, "yours": 0}]}
    """#

    func testHomesSayWhatEachCampusStillNeeds() throws {
        let home = TRHomes(json: json(homes))
        let lakeview = try XCTUnwrap(home.campuses.first)
        XCTAssertEqual(lakeview.needs, ["2 riders have no home point", "2 homes are not measured", "3 riders need a person to look",
                                        "7 riders are two miles or more and not recorded", "3 records wait to be confirmed"])
        XCTAssertEqual(home.campuses[1].needs, ["No campus point to measure from. Set its landmark on the Map."])
        XCTAssertFalse(home.mayPlace(lakeview), "No address book is in use yet")
        XCTAssertTrue(home.mayMeasure(lakeview))
        XCTAssertFalse(home.mayMeasure(home.campuses[1]), "Nothing to measure from")
        XCTAssertTrue(home.mayConfirm(lakeview))
        XCTAssertEqual(lakeview.confirmForm.submit, "Confirm 2")
        XCTAssertEqual(lakeview.recordForm.args([:]), .object(["p_campus": .string("c1")]))
        XCTAssertEqual(home.missing, "No address book is in use yet, so homes are placed one at a time or from a file. Look under Roads and addresses on the Map.")
        XCTAssertEqual(home.rule, "TEA School Transportation Allotment Handbook, Handbook, section 6.1. Measure by the shortest route.")
        XCTAssertFalse(TRHomes(json: .null).allowed)
    }

    func testALargeDistrictOpensOneCampusAtATime() {
        var home = TRHomes(json: json(homes))
        XCTAssertNil(home.campus(picked: nil))
        XCTAssertEqual(home.campus(picked: "c2"), "c2")
        XCTAssertNil(home.campus(picked: "gone"))
        home.riders = 30000
        XCTAssertEqual(home.campus(picked: nil), "c1")
    }

    func testARoadMapAndAnAddressBookArePutInUseByAPerson() throws {
        let home = TRHomes(json: json(homes))
        let map = try XCTUnwrap(home.roadMap)
        XCTAssertEqual(map.title, "Made up for the demo, as of Nov 24, 2026")
        XCTAssertEqual(map.holds, "1637 stretches of road, 1295 miles")
        XCTAssertFalse(map.canBeUsed)
        XCTAssertEqual(map.removeForm.args([:]), .object(["p_map": .string("m1")]))
        let book = try XCTUnwrap(home.addressBooks.first)
        XCTAssertEqual(book.holds, "1 address on 7 streets")
        XCTAssertEqual(book.useForm.call, .tr_use_address_file)
        XCTAssertEqual(book.useForm.args([:]), .object(["p_book": .string("b1")]))
        XCTAssertEqual(book.useForm.said(json(#"{"campuses_outside": 2}"#)), "In use. 2 campuses are outside the area it covers.")
    }

    func testSeveralCallsOfOneStepAddUp() {
        var total: [String: Int] = [:]
        total = TRHomes.add(json(#"{"placed": 20, "look": 1, "left": 4}"#), to: total, keys: TRHomes.placeKeys)
        XCTAssertTrue(TRHomes.someLeft(json(#"{"left": 4}"#)))
        total = TRHomes.add(json(#"{"placed": 3, "look": 0, "not_found": 1, "left": 0}"#), to: total, keys: TRHomes.placeKeys)
        XCTAssertFalse(TRHomes.someLeft(json(#"{"left": 0}"#)))
        XCTAssertEqual(TRHomes.placedWords(total), "24 homes placed. 1 to look at. 1 not found.")
    }

    func testAPlaceFillsAStopsPointAndSaysHowItWasFound() {
        XCTAssertTrue(TRRoutesHome.stopForm(nil).findsPlace)
        let one = TRPlaces(json: json(#"{"allowed": true, "places": [{"lat": 31.02, "lng": -97.03, "label": "Oak St and 1st St", "how": "Corner on the road map"}]}"#))
        XCTAssertEqual(one.says, "Found: Oak St and 1st St (corner on the road map)")
        XCTAssertEqual(one.places.first?.lat, 31.02)
        XCTAssertEqual(TRPlaces(json: json(#"{"allowed": false, "reason": "Those two streets do not meet on the road map."}"#)).says,
                       "Those two streets do not meet on the road map.")
        let look = TRHomesToLook(json: json(#"{"allowed": true, "campus_name": "Lakeview", "riders": [{"rider": "r1", "name": null, "grade": "7", "what": "Home point", "why": "Placed between its neighbors."}]}"#))
        XCTAssertEqual(look.riders.first?.shownName, "Name not shared")
        XCTAssertEqual(look.riders.first?.pointToCheck, true)
    }

    func testADistanceTheServerWorksOutIsNeverSent() {
        let check = TREligibility(json: json(#"""
        {"allowed": true, "can_record": true, "can_confirm": true, "campus": "c1", "categories": ["Two or more miles"],
         "measures": ["Measured on the road map", "Measured on a map by a person"], "road": {"miles": null, "can_measure": true}, "checks": []}
        """#))
        XCTAssertEqual(check.measureCampus, "c1")
        let args = check.recordForm(rider: "r1").args(["category": "Two or more miles", "how": "Measured on the road map", "distance": "2.4"])
        XCTAssertEqual(args?["p_distance"], JSONValue.null)
        let typed = check.recordForm(rider: "r1").args(["category": "Two or more miles", "how": "Measured on a map by a person", "distance": "2.4"])
        XCTAssertEqual(typed?["p_distance"], .number(2.4))
        let done = TREligibility(json: json(#"{"allowed": true, "campus": "c1", "road": {"miles": 2.31, "can_measure": true}}"#))
        XCTAssertNil(done.measureCampus)
    }

    func testTurnByTurnReadsAsThePaperDoes() throws {
        let list = TRTurnsHome(json: json(#"""
        {"allowed": true, "can_write": true, "has_map": true, "routes": [
          {"route": "rt1", "name": "Route 1", "miles": "44.5", "daily_miles": 24.5, "state": "Waits to be checked", "whole": true},
          {"route": "rt2", "name": "Route 2", "miles": null, "daily_miles": null, "state": "None yet", "whole": null}]}
        """#))
        XCTAssertEqual(list.routes.map(\.written), [true, false])
        XCTAssertEqual(list.routes.first?.line, "44.5 miles a day. The State worksheet has 24.5.")
        XCTAssertEqual(list.routes.map(\.canBeWritten), [false, true])
        let turns = TRTurns(json: json(#"""
        {"allowed": true, "can_check": true, "has_depot": true, "untimed": 0, "note": "A person checks it.",
         "versions": [{"id": "d1", "name": "Route 1, description 1", "miles": "40.0", "replaced_on": "2026-12-01"}, {"id": "d2", "name": "Route 1, description 2", "miles": "44.5", "replaced_on": null}],
         "description": {"id": "d2", "name": "Route 1, description 2", "state": "Current", "miles": "44.5", "minutes": 99, "fresh": true, "whole": true,
           "source": "Made up for the demo", "credit": "These roads do not exist", "built_at": "2026-12-14T19:15:41+00:00", "built_by": "Sam Whitfield",
           "legs": [{"from": "Central bus barn", "to": "Oak at 1st", "at": "07:20", "run": null, "direction": null, "note": null, "line": [30988000, -97018000, 30990000, -97018000],
                     "steps": [{"say": "Go north on Sample 29th Street", "tenths": "2.2", "so_far": "2.2"}]}]}}
        """#))
        XCTAssertEqual(turns.legs.first?.title, "1. Central bus barn to Oak at 1st, 07:20")
        XCTAssertEqual(turns.legs.first?.runWords, "No riders on board")
        XCTAssertEqual(turns.legs.first?.line, [TRPoint(lat: 30.988, lng: -97.018), TRPoint(lat: 30.99, lng: -97.018)])
        XCTAssertEqual(turns.others.map(\.line), ["40.0 miles, replaced Dec 1, 2026"])
        XCTAssertEqual(turns.warnings, [])
        XCTAssertTrue(turns.mayAccept)
        XCTAssertTrue(turns.paper.contains("Go north on Sample 29th Street: 2.2 (2.2 so far)"))
        XCTAssertEqual(turns.writtenWords, "Written Dec 14, 2026 by Sam Whitfield.")
        let form = try XCTUnwrap(turns.acceptForm)
        XCTAssertNil(form.args(["how": " "]))
        XCTAssertEqual(form.args(["how": "Driven on December 3"]), .object(["p_id": .string("d2"), "p_how": .string("Driven on December 3")]))
        XCTAssertNil(TRTurns(json: json(#"{"allowed": true, "description": null}"#)).id)
    }
}
