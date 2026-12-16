import XCTest
@testable import K12StackCore

/// Mileage the phone tracks: readings become trips, trips become one approved line a day, and the district decides
/// the rate, the account and whether the commute counts.
final class MileageTests: XCTestCase {
    private let home = MileagePlace(kind: .home, lat: 29.6000, lon: -95.6000)
    private let base = MileagePlace(kind: .base, lat: 29.6000, lon: -95.5000)
    private var places: [MileagePlace] { [home, base] }
    private let start = Fixtures.today

    private func at(_ seconds: TimeInterval, lat: Double, lon: Double, speed: Double = -1, accuracy: Double = 10) -> GeoPoint {
        GeoPoint(lat: lat, lon: lon, at: start.addingTimeInterval(seconds), accuracy: accuracy, speed: speed)
    }

    /// Drives east along a latitude from one longitude to another, one reading a minute, then parks.
    private func drive(_ builder: inout TripBuilder, from: Double, to: Double, lat: Double = 29.6, startingAt t0: TimeInterval) -> (Trip?, TimeInterval) {
        var trip: Trip?
        var t = t0
        trip = builder.add(at(t, lat: lat, lon: from), places: places) ?? trip
        let steps = 10
        for step in 1...steps {
            t += 60
            let lon = from + (to - from) * Double(step) / Double(steps)
            trip = builder.add(at(t, lat: lat, lon: lon, speed: 15), places: places) ?? trip
        }
        for _ in 1...6 {
            t += 60
            trip = builder.add(at(t, lat: lat, lon: to, speed: 0), places: places) ?? trip
        }
        return (trip, t)
    }

    func testDistanceIsMeasuredOnTheEarth() {
        // A tenth of a degree of longitude at 29.6 N is about 9.67 km.
        let meters = MileageMath.meters(29.6, -95.6, 29.6, -95.5)
        XCTAssertEqual(meters, 9_672, accuracy: 30)
        XCTAssertEqual(MileageMath.milesText(meters / MileageMath.metersPerMile), "6.0")
    }

    func testADriveFromHomeToBaseIsOneCommuteTrip() throws {
        var builder = TripBuilder()
        let (found, _) = drive(&builder, from: -95.6, to: -95.5, startingAt: 0)
        let trip = try XCTUnwrap(found)
        XCTAssertEqual(trip.from, .home)
        XCTAssertEqual(trip.to, .base)
        XCTAssertTrue(trip.isCommute)
        XCTAssertEqual(trip.miles, 6.0, accuracy: 0.1)
        XCTAssertFalse(builder.isDriving)
    }

    func testAVisitBetweenCampusesIsNotTheCommute() throws {
        var builder = TripBuilder()
        let (found, _) = drive(&builder, from: -95.5, to: -95.45, startingAt: 0)
        let trip = try XCTUnwrap(found)
        XCTAssertEqual(trip.from, .base)
        XCTAssertNil(trip.to)
        XCTAssertFalse(trip.isCommute)
    }

    func testRoughReadingsAndImpossibleJumpsAreLeftOut() throws {
        var builder = TripBuilder()
        XCTAssertNil(builder.add(at(0, lat: 29.6, lon: -95.6), places: places))
        XCTAssertNil(builder.add(at(60, lat: 29.6, lon: -95.59, speed: 15), places: places))
        XCTAssertTrue(builder.isDriving)
        // Five kilometers in one second, and a reading 500 m off: neither counts.
        XCTAssertNil(builder.add(at(61, lat: 29.6, lon: -95.54), places: places))
        XCTAssertNil(builder.add(at(120, lat: 29.6, lon: -95.58, accuracy: 500), places: places))
        XCTAssertNil(builder.add(at(180, lat: 29.6, lon: -95.58, speed: 15), places: places))
        var trip: Trip?
        for minute in 4...10 {
            trip = builder.add(at(Double(minute) * 60, lat: 29.6, lon: -95.58, speed: 0), places: places) ?? trip
        }
        let found = try XCTUnwrap(trip)
        XCTAssertEqual(found.miles * MileageMath.metersPerMile, MileageMath.meters(29.6, -95.6, 29.6, -95.58), accuracy: 5)
    }

    func testWalkingAroundACampusIsNotATrip() {
        var builder = TripBuilder()
        for minute in 0..<30 {
            let wiggle = Double(minute % 3) * 0.0005
            XCTAssertNil(builder.add(at(Double(minute) * 60, lat: 29.6 + wiggle, lon: -95.5, speed: 1.2), places: places))
        }
        XCTAssertFalse(builder.isDriving)
    }

    func testAParkedPhoneThatStopsReportingStillEndsTheTrip() throws {
        var builder = TripBuilder()
        _ = builder.add(at(0, lat: 29.6, lon: -95.45), places: places)
        _ = builder.add(at(60, lat: 29.6, lon: -95.44, speed: 15), places: places)
        _ = builder.add(at(120, lat: 29.6, lon: -95.43, speed: 15), places: places)
        XCTAssertNil(builder.idle(now: start.addingTimeInterval(200), places: places))
        let trip = try XCTUnwrap(builder.idle(now: start.addingTimeInterval(120 + 301), places: places))
        XCTAssertEqual(trip.end, start.addingTimeInterval(120))
        XCTAssertFalse(builder.isDriving)
    }

    func testTheBuilderSurvivesBeingSavedMidTrip() throws {
        var builder = TripBuilder()
        _ = builder.add(at(0, lat: 29.6, lon: -95.45), places: places)
        _ = builder.add(at(60, lat: 29.6, lon: -95.44, speed: 15), places: places)
        let saved = try JSONEncoder().encode(builder)
        let restored = try JSONDecoder().decode(TripBuilder.self, from: saved)
        XCTAssertEqual(restored, builder)
        XCTAssertTrue(restored.isDriving)
    }

    // MARK: The day's card

    private func day(_ trips: [Trip], on: String = "2026-12-12") -> MileageDay {
        MileageDay(day: on, trips: trips)
    }

    private func trip(_ miles: Double, _ from: MileagePlace.Kind?, _ to: MileagePlace.Kind?, leftOut: Bool = false) -> Trip {
        Trip(start: start, end: start.addingTimeInterval(900), miles: miles, from: from, to: to, leftOut: leftOut)
    }

    private let ready = MileageDistrict(json: json(#"""
    {"allowed": true, "ready": true, "rate": 0.7, "account": "Staff travel and mileage", "counts_commute": false,
     "today": "2026-12-13", "open_report": {"id": "ER-12", "status": "Draft", "month": "2026-12-01", "days": 2, "miles": 31.4, "amount": 21.98},
     "days": [{"on": "2026-12-10", "miles": 12.5, "amount": 8.75, "report": "ER-12", "status": "Draft"}]}
    """#))

    func testTheCommuteAndPersonalTripsAreNotClaimed() {
        let trips = [trip(6.04, .home, .base), trip(8.26, .base, nil), trip(4.0, nil, .base), trip(3.0, nil, nil, leftOut: true), trip(6.0, .base, .home)]
        let d = day(trips)
        XCTAssertEqual(d.claimedMiles(countsCommute: false), 12.3)
        XCTAssertEqual(d.claimedMiles(countsCommute: true), 24.3)
        XCTAssertEqual(d.trackedMiles, 27.3)
    }

    func testAReadyDayIsRecommendedForApprovalAndSendsOnlyDateMilesAndDescription() throws {
        let d = day([trip(6.0, .home, .base), trip(8.26, .base, nil), trip(4.0, nil, .base)])
        let card = MileageReview.card(for: d, district: ready, today: "2026-12-13", calendar: Fixtures.utc)
        XCTAssertEqual(card.tone, "warn") // the commute was left out: something to look at
        XCTAssertTrue(card.lines.contains(CheckLine(label: "To claim", value: "12.3 miles")))
        XCTAssertTrue(card.lines.contains(CheckLine(label: "Amount", value: "$8.61")))
        XCTAssertTrue(card.lines.contains(CheckLine(label: "Report", value: "ER-12, December 2026, draft")))
        XCTAssertTrue(card.reasons.contains { $0.name == "Commute" && $0.ok == nil })

        let decision = MileageReview.decision(for: d, district: ready, today: "2026-12-13")
        XCTAssertEqual(decision.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.call, .log_tracked_mileage)
        XCTAssertNil(decision.option(.hold)?.call)
        XCTAssertNil(decision.option(.decline)?.call)

        XCTAssertEqual(MileageReview.args(for: d, district: ready), json(#"""
        {"p_on": "2026-12-12", "p_miles": 12.3, "p_description": "Driving for work (2 trips, tracked on iPhone)"}
        """#))
    }

    func testTodayIsHeldUntilItIsOver() {
        let d = day([trip(8.0, .base, nil)], on: "2026-12-13")
        XCTAssertEqual(MileageReview.decision(for: d, district: ready, today: "2026-12-13").recommended, .hold)
        XCTAssertTrue(MileageReview.card(for: d, district: ready, today: "2026-12-13", calendar: Fixtures.utc).reasons.contains { $0.name == "Day not over" })
    }

    func testADayAlreadySentSaysApprovingReplacesIt() {
        let d = day([trip(8.0, .base, nil)], on: "2026-12-10")
        let card = MileageReview.card(for: d, district: ready, today: "2026-12-13", calendar: Fixtures.utc)
        XCTAssertTrue(card.reasons.contains { $0.name == "Sent before" && $0.text.contains("12.5 miles") })
    }

    func testNothingCanBeApprovedUntilTheDistrictIsReady() {
        let notReady = MileageDistrict(json: json(#"""
        {"allowed": true, "ready": false, "reason": "Your district has not set its mileage rate or the account that pays tracked mileage yet.", "rate": null, "account": null, "days": []}
        """#))
        let d = day([trip(8.0, .base, nil)])
        let card = MileageReview.card(for: d, district: notReady, today: "2026-12-13", calendar: Fixtures.utc)
        XCTAssertEqual(card.tone, "bad")
        XCTAssertFalse(card.lines.contains { $0.label == "Amount" })
        let decision = MileageReview.decision(for: d, district: notReady, today: "2026-12-13")
        XCTAssertNil(decision.option(.approve))
        XCTAssertEqual(decision.recommended, .hold)
        XCTAssertNotNil(decision.note)
    }

    func testOnlyTheCommuteMeansThereIsNothingToClaim() {
        let d = day([trip(6.0, .home, .base), trip(6.0, .base, .home)])
        let card = MileageReview.card(for: d, district: ready, today: "2026-12-13", calendar: Fixtures.utc)
        XCTAssertEqual(card.tone, "bad")
        let decision = MileageReview.decision(for: d, district: ready, today: "2026-12-13")
        XCTAssertNil(decision.option(.approve))
        XCTAssertEqual(decision.recommended, .decline)
    }

    func testTheServerIsReadAsItAnswers() {
        XCTAssertTrue(ready.ready)
        XCTAssertEqual(ready.rate, 0.7)
        XCTAssertEqual(ready.openReport?.id, "ER-12")
        XCTAssertEqual(ready.sentDays["2026-12-10"], 12.5)
        XCTAssertFalse(MileageDistrict(json: json(#"{"allowed": false, "reason": "Only district staff claim mileage."}"#)).allowed)
    }

    func testTheMonthsReportGoesForApprovalByItself() throws {
        let auto = MileageDistrict(json: json(#"""
        {"allowed": true, "ready": true, "rate": 0.75, "auto_send": true, "days": [],
         "open_report": {"id": "ER-12", "status": "Draft", "month": "2026-12-01", "days": 2, "miles": 20, "amount": 15, "sends_on": "2027-01-03"}}
        """#))
        XCTAssertTrue(auto.autoSend)
        let report = try XCTUnwrap(auto.openReport)
        XCTAssertEqual(report.sendsOn, "2027-01-03")
        XCTAssertTrue(report.isDraft)
        XCTAssertTrue(report.canSend)

        let returned = MileageDistrict(json: json(#"""
        {"allowed": true, "ready": true, "auto_send": true, "days": [],
         "open_report": {"id": "ER-9", "status": "Returned", "month": "2026-11-01", "days": 3, "miles": 40, "amount": 30, "sends_on": null}}
        """#))
        XCTAssertNil(returned.openReport?.sendsOn)
        XCTAssertTrue(returned.openReport?.isReturned ?? false)
        XCTAssertTrue(returned.openReport?.canSend ?? false)

        // An older server says nothing about it: the person sends the report, as before.
        XCTAssertFalse(ready.autoSend)
        XCTAssertNil(ready.openReport?.sendsOn)
    }

    func testTheWaitingDaysAreOpenOnesWithTrips() {
        let days = [
            MileageDay(day: "2026-12-11", trips: [trip(4, nil, nil)]),
            MileageDay(day: "2026-12-09", trips: [trip(4, nil, nil)]),
            MileageDay(day: "2026-12-10", trips: []),
            MileageDay(day: "2026-12-08", trips: [trip(4, nil, nil)], status: .approved, sentMiles: 4),
        ]
        XCTAssertEqual(MileageReview.waiting(days).map(\.day), ["2026-12-09", "2026-12-11"])
    }

    func testMileageIsAPlaceASentenceCanOpen() {
        XCTAssertEqual(Destination.match("Show my mileage"), .mileage)
        XCTAssertEqual(Destination.match("How many miles did I drive today?"), .mileage)
        XCTAssertNil(Destination.match("Am I low on any stock"))
    }
}
