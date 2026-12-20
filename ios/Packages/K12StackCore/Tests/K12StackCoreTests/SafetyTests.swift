import XCTest
@testable import K12StackCore

/// Safety and Security on the phone, first part (0275): Today, the door walk, door and lock reports and the to-dos
/// that open them.
final class SafetyTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testTodayReadsEachCampusAndItsDoors() {
        let today = Safety.Today(json: json(#"""
        {"today": "2026-12-14", "year": "2026-27", "whole_district": false,
         "campuses": [{"campus": "c1", "name": "Riverbend Elementary", "principal": "Maya Patel",
           "calendar": {"overdue": 1, "due_soon": 2, "open": 9, "done": 3,
             "next": [{"id": "i1", "title": "Weekly door inspection", "due_on": "2026-12-18", "state": "Due soon", "owner_name": null}]},
           "doors": {"doors": 7, "not_numbered": 1, "week": {"state": "Due this week"}, "weeks_without": 0, "open_reports": 1, "to_recheck": 1, "recheck_late": 0},
           "drills": {"overdue": 0, "due_soon": 1, "next": {"id": "d1", "kind": "Fire", "day": "2026-12-16", "led_by": "Maya Patel"}, "to_log": 0, "followups": 0},
           "incidents": {"open": 0, "reports_due": 0, "reunifying": false}}]}
        """#))
        XCTAssertTrue(today.allowed)
        XCTAssertNil(today.district)
        XCTAssertEqual(today.campuses.count, 1)
        let rbe = today.campuses[0]
        XCTAssertEqual(rbe.overdue, 1)
        XCTAssertEqual(rbe.next.map(\.title), ["Weekly door inspection"])
        XCTAssertEqual(rbe.doorLine, "This week: due this week. 1 open report. 1 to re-check.")
        XCTAssertEqual(rbe.nextDrill, "Fire, Dec 16, 2026")
    }

    func testNoSafetyForSomeoneOutsideIt() {
        XCTAssertFalse(Safety.Today(json: .null).allowed)
        XCTAssertFalse(Safety.Walk(json: .null).allowed)
        XCTAssertEqual(Safety.walkCampuses(.null), [])
        XCTAssertFalse(Safety.ReportOptions(json: .null).allowed)
    }

    func testTheWalkIsRecordedOnlyOnceEveryDoorIsAnswered() {
        let walk = Safety.Walk(json: json(#"""
        {"campus": "c1", "name": "Riverbend Elementary", "today": "2026-12-14", "week": {"state": "Due this week"},
         "problems": ["Unlocked", "Does not latch"],
         "doors": [{"id": "d1", "number": "1", "location": "Front entrance", "primary_entrance": true, "open_report": null},
                   {"id": "d2", "number": "2", "location": "Bus loop", "primary_entrance": false, "open_report": "Does not latch"}]}
        """#))
        XCTAssertTrue(walk.allowed)
        XCTAssertEqual(walk.doors.map(\.number), ["1", "2"])
        XCTAssertEqual(walk.doors[1].openReport, "Does not latch")
        var answers: [String: Safety.DoorAnswer] = ["d1": .init(ok: true)]
        XCTAssertNil(Safety.walkArgs(walk, answers: answers, duringSchoolHours: true, note: ""), "Door 2 is not answered")
        answers["d2"] = .init(ok: false)
        XCTAssertNil(Safety.walkArgs(walk, answers: answers, duringSchoolHours: true, note: ""), "A problem needs what is wrong")
        answers["d2"]?.problem = "Does not latch"
        let args = Safety.walkArgs(walk, answers: answers, duringSchoolHours: true, note: "")
        XCTAssertEqual(args?["p_kind"]?.string, "Weekly exterior doors")
        XCTAssertEqual(args?["p_day"]?.string, "2026-12-14")
        XCTAssertEqual(args?["p_during_school_hours"]?.bool, true)
        let results = args?["p_results"]?.array ?? []
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[1]["ok"]?.bool, false)
        XCTAssertEqual(results[1]["problem"]?.string, "Does not latch")
        XCTAssertNil(results[0]["problem"])
    }

    func testWhatTheWalkSaysOnceRecorded() {
        XCTAssertEqual(Safety.walkRecorded(json(#"{"allowed": true, "checked": 7, "failed": 0, "counts_for_week": true}"#)),
                       "Recorded. All 7 doors were closed, latched and locked.")
        XCTAssertEqual(Safety.walkRecorded(json(#"{"allowed": true, "checked": 7, "failed": 2, "counts_for_week": false}"#)),
                       "Recorded. 2 of 7 doors had a problem, and each is now a report that goes to repair and then a re-check. A walk outside school hours doesn't count for the week.")
    }

    func testReportsAndTheirArguments() {
        let result = Safety.reports(json(#"""
        {"can": {"work": true}, "reports": [{"id": "r1", "campus_name": "Riverbend Elementary", "what": "Door 3", "problem": "Lock or hardware broken",
          "detail": "The bolt does not move.", "where": "Cafeteria", "status": "Fixed, awaiting re-check", "work_order": "WO-1100",
          "fixed_by": "Demo Technician", "fix_note": "Replaced the cylinder", "recheck_due": "2026-12-16", "recheck_late": false, "mine_to_recheck": true,
          "steps": [{"at": "2026-12-05T15:30:00Z", "by": "Demo Office", "step": "Reported", "note": null}]}]}
        """#))
        XCTAssertTrue(result.allowed)
        XCTAssertTrue(result.canWork)
        XCTAssertTrue(result.reports[0].awaitingRecheck)
        XCTAssertEqual(result.reports[0].workOrder, "WO-1100")
        XCTAssertEqual(Safety.recheckArgs(id: "r1", passed: true, note: " "), .object(["p_id": .string("r1"), "p_ok": .bool(true)]))
        XCTAssertNil(Safety.reportArgs(campus: "c1", problem: "Unlocked", detail: "Short", place: "Gym"))
        XCTAssertEqual(Safety.reportArgs(campus: "c1", problem: "Unlocked", detail: "The gym door was left unlocked after practice.", place: "Gym")?["p_where"]?.string, "Gym")
    }

    func testTheSafetyToDosOpenOnThePhone() {
        let campus = "11111111-1111-1111-1111-111111111111"
        func item(_ key: String) -> WorkItem { WorkItem(source: "safety.doors", stack: "", key: key, title: "", detail: "", due: nil, link: nil) }
        XCTAssertEqual(ToDoReview.action(for: item("ss-doors:" + campus)), .doorWalk(campus: campus))
        XCTAssertEqual(ToDoReview.action(for: item("ss-recheck:" + campus)), .recheck(campus))
        XCTAssertEqual(ToDoReview.action(for: item("ss-other:" + campus)), .web)
        XCTAssertEqual(ToDoReview.action(for: item("ss-doors:riverbend")), .web)
    }
}
