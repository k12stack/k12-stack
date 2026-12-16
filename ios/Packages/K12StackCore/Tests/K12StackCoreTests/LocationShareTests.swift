import XCTest
@testable import K12StackCore

/// Sharing where the phone is with the person's supervisors: never from home, not too often, and only what the server keeps.
final class LocationShareTests: XCTestCase {
    private let home = MileagePlace(kind: .home, lat: 29.6000, lon: -95.6000)
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func point(_ lat: Double, _ lon: Double, after seconds: TimeInterval = 0, accuracy: Double = 10) -> GeoPoint {
        GeoPoint(lat: lat, lon: lon, at: t0.addingTimeInterval(seconds), accuracy: accuracy)
    }

    func testTheFirstGoodReadingIsSentRounded() {
        let step = LocationSharePolicy.step(for: point(29.612345, -95.587654), home: home, last: nil)
        XCTAssertEqual(step, .send(lat: 29.6123, lon: -95.5877, accuracy: 10))
        XCTAssertEqual(LocationSharePolicy.args(step), json(#"{"p_lat": 29.6123, "p_lon": -95.5877, "p_accuracy": 10}"#))
    }

    func testHomeIsNeverSentAndTheLastPositionIsTakenBack() {
        let atHome = point(29.6001, -95.6001)
        XCTAssertEqual(LocationSharePolicy.step(for: atHome, home: home, last: nil), .clear)
        XCTAssertNil(LocationSharePolicy.args(.clear))
        // Once taken back, staying home sends nothing more.
        let cleared = LocationSharePolicy.Last(at: t0, cleared: true)
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.6002, -95.6, after: 600), home: home, last: cleared), .skip)
        // Leaving home sends the next good reading.
        if case .send = LocationSharePolicy.step(for: point(29.62, -95.58, after: 900), home: home, last: cleared) {} else {
            XCTFail("leaving home should send")
        }
    }

    func testAVagueReadingIsNotSent() {
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.62, -95.58, accuracy: 900), home: home, last: nil), .skip)
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.62, -95.58, accuracy: -1), home: home, last: nil), .skip)
    }

    func testItSendsOnAMoveOrAfterAWhileButNotTooOften() {
        let last = LocationSharePolicy.Last(lat: 29.62, lon: -95.58, at: t0)
        // A minute later and far away: too soon.
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.64, -95.58, after: 60), home: home, last: last), .skip)
        // Five minutes later and 2 km away: sent.
        if case .send = LocationSharePolicy.step(for: point(29.64, -95.58, after: 300), home: home, last: last) {} else {
            XCTFail("a move should send")
        }
        // Five minutes later, barely moved: not sent.
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.6201, -95.58, after: 300), home: home, last: last), .skip)
        // Twenty minutes later, same place: sent, so the map shows it is fresh.
        if case .send = LocationSharePolicy.step(for: point(29.6201, -95.58, after: 1200), home: home, last: last) {} else {
            XCTFail("a refresh should send")
        }
    }

    func testOutsideWorkHoursThePhoneWaits() {
        let quiet = t0.addingTimeInterval(LocationSharePolicy.quiet)
        XCTAssertEqual(LocationSharePolicy.step(for: point(29.62, -95.58, after: 60), home: home, last: nil, quietUntil: quiet), .skip)
        XCTAssertNotEqual(LocationSharePolicy.step(for: point(29.62, -95.58, after: 1900), home: home, last: nil, quietUntil: quiet), .skip)
    }

    func testWithNoHomeSetItStillSendsAtWork() {
        if case .send = LocationSharePolicy.step(for: point(29.6001, -95.6001), home: nil, last: nil) {} else {
            XCTFail("with no home set, a reading is sent")
        }
    }

    func testThePersonSeesWhoCanLook() {
        let sharing = LocationSharing(json: json(#"""
        {"allowed": true, "district_on": true, "on": false, "hours": {"start": 7, "end": 18, "weekends": false},
         "in_hours": true, "supervisor": "Mike Lowe", "sees_staff": false}
        """#))
        XCTAssertTrue(sharing.allowed)
        XCTAssertFalse(sharing.on)
        XCTAssertEqual(sharing.hours, "7 AM to 6 PM, weekdays")
        XCTAssertTrue(sharing.whoSees.contains("Mike Lowe and the people above them"))
        XCTAssertTrue(sharing.whoSees.contains("Never your home"))
        XCTAssertEqual(WorkHours.text(json(#"{"start": 0, "end": 24, "weekends": true}"#)), "midnight to midnight, every day")
        XCTAssertEqual(WorkHours.hour(12), "noon")
    }

    func testTheMapReadsTheServersList() {
        let map = StaffMap(json: json(#"""
        {"allowed": true, "in_hours": true, "hours": {"start": 7, "end": 18, "weekends": false}, "in_line": 3, "sharing": 1,
         "staff": [{"person": "p-1", "name": "Tom Reyes", "title": "Technician", "lat": 29.6123, "lon": -95.5877,
                    "accuracy": 12, "at": "2026-12-16T15:00:00Z", "minutes": 12}]}
        """#))
        XCTAssertEqual(map.inLine, 3)
        XCTAssertEqual(map.sharing, 1)
        XCTAssertEqual(map.people.first?.name, "Tom Reyes")
        XCTAssertEqual(map.people.first?.lat, 29.6123)
        XCTAssertEqual(StaffMap.ago(map.people.first?.minutes ?? 0), "12 minutes ago")
        XCTAssertEqual(StaffMap.ago(1), "Just now")
        XCTAssertEqual(StaffMap.ago(130), "2 hours ago")
        XCTAssertFalse(StaffMap(json: json(#"{"allowed": false, "reason": "No one reports to you in K12 Stack."}"#)).allowed)
    }
}
