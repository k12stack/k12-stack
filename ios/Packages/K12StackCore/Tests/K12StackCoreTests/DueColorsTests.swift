import XCTest
@testable import K12StackCore

/// The colored edge of a to-do's card (0299). Thomas, Dec 22: "If a task is past due it should have a red hue to the
/// edge of the glass cards. Yellow if they are due within 24 hours and green if they have time to do."
final class DueColorsTests: XCTestCase {
    private let chicago = TimeZone(identifier: "America/Chicago")!
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }
    private func at(_ iso: String) -> Date {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: iso)!
    }

    func testNoDueDateHasNoColorAndNoWord() {
        XCTAssertNil(DueStatus.of(deadline: nil))
        XCTAssertNil(DueStatus.of(due: nil, in: chicago))
        XCTAssertNil(DueStatus.of(due: "", in: chicago))
        XCTAssertNil(DueStatus.of(due: "someday", in: chicago))
        XCTAssertNil(DueStatus.of(due: "2026-02-30", in: chicago), "a day that does not exist is no due")
        XCTAssertNil(DueStatus.label(nil, due: "2026-12-22"))
    }

    func testTheThreeColorsAndTheEdgeAtTwentyFourHours() {
        let now = at("2026-12-22T12:00:00Z")
        XCTAssertEqual(DueStatus.of(deadline: at("2026-12-22T11:59:00Z"), now: now), .pastDue)
        XCTAssertEqual(DueStatus.of(deadline: now, now: now), .pastDue, "a deadline that has come is past")
        XCTAssertEqual(DueStatus.of(deadline: at("2026-12-22T12:01:00Z"), now: now), .dueSoon)
        XCTAssertEqual(DueStatus.of(deadline: at("2026-12-23T12:00:00Z"), now: now), .dueSoon, "exactly 24 hours away is due soon")
        XCTAssertEqual(DueStatus.of(deadline: at("2026-12-23T12:00:01Z"), now: now), .onTrack, "a second more is on track")
        XCTAssertEqual(DueStatus.of(deadline: at("2027-01-05T12:00:00Z"), now: now), .onTrack)
        XCTAssertEqual(DueStatus.pastDue.colorName, "red")
        XCTAssertEqual(DueStatus.dueSoon.colorName, "yellow")
        XCTAssertEqual(DueStatus.onTrack.colorName, "green")
    }

    func testADayAloneLastsToTheEndOfThatDayInTheDistrict() {
        // Due December 22 in Chicago: it runs out at midnight there, 06:00 UTC on December 23.
        XCTAssertEqual(DueStatus.deadline(for: "2026-12-22", in: chicago), at("2026-12-23T06:00:00Z"))
        // 11 PM in Chicago on the day: an hour left, so due soon, not past.
        XCTAssertEqual(DueStatus.of(due: "2026-12-22", in: chicago, now: at("2026-12-23T05:00:00Z")), .dueSoon)
        // Midnight in Chicago: the day has ended.
        XCTAssertEqual(DueStatus.of(due: "2026-12-22", in: chicago, now: at("2026-12-23T06:00:00Z")), .pastDue)
        // Noon the day before: 36 hours left.
        XCTAssertEqual(DueStatus.of(due: "2026-12-22", in: chicago, now: at("2026-12-21T18:00:00Z")), .onTrack)
        // The same moment read in UTC would already be past the day's end: the district's zone is what counts.
        XCTAssertEqual(DueStatus.of(due: "2026-12-22", in: TimeZone(identifier: "UTC")!, now: at("2026-12-23T05:00:00Z")), .pastDue)
    }

    func testAFullTimeIsThatMoment() {
        XCTAssertEqual(DueStatus.deadline(for: "2026-12-22T15:00:00+00:00", in: chicago), at("2026-12-22T15:00:00Z"))
        XCTAssertEqual(DueStatus.deadline(for: "2026-12-22 15:00:00.123456+00", in: chicago), at("2026-12-22T15:00:00Z"))
    }

    func testTheWordsBesideTheColor() {
        XCTAssertEqual(DueStatus.label(.pastDue, due: "2026-12-20"), "Past due · Dec 20")
        XCTAssertEqual(DueStatus.label(.dueSoon, due: "2026-12-22"), "Due soon · Dec 22")
        XCTAssertEqual(DueStatus.label(.onTrack, due: "2027-01-05"), "On track · Jan 5")
        XCTAssertEqual(DueStatus.label(.onTrack, due: nil), "On track")
        XCTAssertEqual(Set(DueStatus.allCases.map(\.symbol)).count, 3, "each has its own shape as well as its color")
    }

    func testTheWorkListReadsItsDatesInTheDistrictsTimeZone() {
        let items = WorkItem.list(from: json(#"""
        {"allowed": true, "time_zone": "America/Chicago", "items": [
          {"source": "core.signatures", "stack": "core", "key": "sign:5a9e0000-0000-4000-8000-000000000003", "title": "Sign: Change order 3", "detail": "", "due": "2026-12-22", "link": "#/signatures?e=x"},
          {"source": "facilities.assign", "stack": "facilities", "key": "WO-1", "title": "Assign WO-1", "detail": "", "due": null, "link": null}]}
        """#))
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].deadline, at("2026-12-23T06:00:00Z"))
        XCTAssertEqual(items[0].dueStatus(now: at("2026-12-22T20:00:00Z")), .dueSoon)
        XCTAssertEqual(items[0].dueStatus(now: at("2026-12-23T06:30:00Z")), .pastDue)
        XCTAssertNil(items[1].deadline)
        XCTAssertNil(items[1].dueStatus(now: at("2026-12-22T20:00:00Z")), "no due date: a plain card")
    }

    func testWorkOrdersAndTicketsTakeTheSameColorsUntilTheyAreDone() {
        let now = at("2026-12-22T12:00:00Z")
        var order = WorkOrder(id: "WO-1", title: "Leak", dueAt: at("2026-12-22T18:00:00Z"))
        XCTAssertEqual(order.dueStatus(now: now), .dueSoon)
        order.dueAt = at("2026-12-22T08:00:00Z")
        XCTAssertEqual(order.dueStatus(now: now), .pastDue)
        order.status = "Completed"
        XCTAssertNil(order.dueStatus(now: now), "a finished work order has no color")
        XCTAssertNil(WorkOrder(id: "WO-2", title: "No deadline").dueStatus(now: now))
        var ticket = ITTicket(id: "IT-1", title: "Projector", dueAt: at("2026-12-26T12:00:00Z"))
        XCTAssertEqual(ticket.dueStatus(now: now), .onTrack)
        ticket.status = "Resolved"
        XCTAssertNil(ticket.dueStatus(now: now))
    }
}
