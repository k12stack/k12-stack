import XCTest
@testable import K12StackCore

/// The Employee Stack on the phone (0291): My day, My HR, Absences, Subs, Staff, Access, Sub jobs, My schedule and
/// My profile, read from the server's answers, and the arguments for the website's own functions. Every name is made up.
final class CampusScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    /// Noon on a day, in UTC.
    private func day(_ iso: String) -> Date {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        return utc.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? Date()
    }

    // MARK: My day

    private let teacherDay = #"""
    {"allowed": true, "is_sub": false, "campus": "Riverbend Elementary", "campus_id": "c1",
     "person": {"id": "p1", "name": "Dr. Avery Lane", "title": "Teacher, Grade 3"},
     "supervisor": "Maya Ellison (synthetic)", "position": {"title": "Teacher, Grade 3", "campus": "Riverbend Elementary (demo)"},
     "roles": ["Teacher"], "caps": ["campus.staff.view"], "clock": false, "time": null, "leader": null,
     "calendar": {"next_pay": "2026-12-31"},
     "pay": {"numbers": {"contract_amount": 38795.16, "check_amount": 2041.85}},
     "employee": {"pay_type": "Salaried", "trs_service_years": 7.00, "years_here": 0.1},
     "stubs": [{"id": "s1", "pay_date": "2026-12-15", "gross": 2041.85, "net": 1452.23, "hours": null, "source": "Demo payroll",
                "earnings": [{"code": "REG", "name": "Regular salary", "hours": null, "amount": 2041.85}],
                "deductions": [{"code": "TRS", "name": "TRS member contribution (8.25%)", "amount": 168.45, "pretax": true},
                               {"code": "HLTH", "name": "TRS-ActiveCare health", "amount": 245.00, "pretax": true},
                               {"code": "FIT", "name": "Federal income tax", "amount": 146.56, "pretax": false},
                               {"code": "MED", "name": "Medicare", "amount": 29.61, "pretax": false},
                               {"code": "TRS-ER", "name": "District TRS contribution", "amount": 168.45, "employer": true}]}],
     "training": [{"id": "TITLE-IX", "title": "Title IX: sexual harassment", "due": "2026-11-01", "status": "Overdue", "completed_on": null},
                  {"id": "BBP", "title": "Bloodborne pathogens", "due": "2026-10-15", "status": "Complete", "completed_on": "2026-09-17"}],
     "credentials": [{"id": "cr1", "credential": "Standard Classroom Teacher certificate", "number": "3100448", "expires": "2030-10-26",
                      "status": "Active", "verified": true}],
     "absences": [{"id": "a1", "starts": "2027-01-14", "ends": "2027-01-14", "leave": "State personal leave", "status": "Requested",
                   "portion": "Full day", "workdays": 1.00, "unpaid_days": 0.00, "needs_sub": false, "sub": null},
                  {"id": "a2", "starts": "2026-12-11", "ends": "2026-12-11", "leave": "State personal leave", "status": "Approved",
                   "portion": "Full day", "workdays": 1.00, "unpaid_days": 0.00, "needs_sub": true,
                   "sub": {"sub": "Pat Okafor (synthetic)", "job_no": "SUB-1005", "status": "Filled"}}],
     "leave": {"balances": [{"id": "STPB", "name": "State personal leave", "balance": 3.00, "used_this_year": 0, "granted_this_year": 3.00}]},
     "favorites": [{"id": "sub1", "name": "Pat Okafor (synthetic)"}]}
    """#

    func testMyDaySaysWhoIsOnFirstForAnEmployee() {
        let d = CampusScreens.MyDay(json: json(teacherDay))
        XCTAssertTrue(d.allowed)
        XCTAssertEqual(d.firstName, "Avery")
        XCTAssertEqual(d.subtitle, "Teacher, Grade 3 · Riverbend Elementary · reports to Maya Ellison")
        XCTAssertEqual(d.nextWords(today: "2026-12-21"),
                       "Required training is overdue: Title IX: sexual harassment. Your leave on Jan 14, 2027 is waiting for Maya Ellison to approve it. Your next payday is Dec 31, 2026.")
        XCTAssertEqual(d.payWords, "$38,795 this year · $2,041.85 per check")
        XCTAssertEqual(d.trainingDone, 1)
        XCTAssertEqual(d.trainingOverdue.map(\.id), ["TITLE-IX"])
        XCTAssertTrue(d.renewals.isEmpty)
        XCTAssertEqual(d.credentials[0].tone, "ok")
        let ending = CampusScreens.MyDay(json: json(teacherDay.replacingOccurrences(of: "\"status\": \"Active\"", with: "\"status\": \"Expiring\"")))
        XCTAssertEqual(ending.credentials[0].tone, "warn", "a certificate inside its last 90 days isn't shown as fine")
        XCTAssertNil(d.leader)
        XCTAssertNil(d.time, "no time clock for a salaried teacher")
        XCTAssertEqual(d.favorites.first?.name, "Pat Okafor")
        XCTAssertEqual(d.balances.first?.words, "3 days left, 0 used this year")
    }

    func testAPaycheckSeparatesWhatTheDistrictPaid() {
        let stub = CampusScreens.MyDay(json: json(teacherDay)).stubs[0]
        XCTAssertEqual(stub.takenOut, 589.62, accuracy: 0.001)
        XCTAssertEqual(stub.mine.count, 4)
        XCTAssertEqual(stub.districtPaid.map(\.name), ["District TRS contribution"])
        XCTAssertEqual(stub.earnings.first?.name, "Regular salary")
    }

    func testAbsencesSayWhoCoversThem() {
        let d = CampusScreens.MyDay(json: json(teacherDay))
        XCTAssertEqual(d.absences[0].subWords(), "No sub needed.")
        XCTAssertEqual(d.absences[1].subWords(), "Sub: Pat Okafor")
        XCTAssertEqual(d.absences[1].subTone, "ok")
        XCTAssertEqual(d.upcoming(today: "2026-12-21").map(\.id), ["a1"])
        XCTAssertTrue(d.absences[0].canWithdraw(today: "2026-12-21"))
        XCTAssertFalse(d.absences[1].canWithdraw(today: "2026-12-21"), "an approved absence that has passed can't be withdrawn")
        XCTAssertEqual(d.absences[0].leaveWords, "State personal leave, 1 day")
    }

    func testTheCampusLeaderSeesWhoIsOutAndWhatWaits() {
        let leader = CampusScreens.Leader(json: json(#"""
        {"day": "2026-12-21", "campuses": ["Riverbend Elementary"], "staff": 12, "out": [],
         "pending": [{"id": "x1", "name": "Lena Ortiz (synthetic)", "title": "Teacher, Kindergarten", "starts": "2026-12-23", "ends": "2026-12-23",
                      "leave": "State personal leave", "status": "Requested", "portion": "Morning", "workdays": 0.5, "unpaid_days": 0,
                      "needs_sub": true, "note": "Doctor appointment", "sub": {"sub": null, "job_no": "SUB-1008", "status": "Open"}},
                     {"id": "x2", "name": "Sam Rivera", "starts": "2027-01-06", "ends": "2027-01-06", "leave": "Local sick leave",
                      "status": "Requested", "portion": "Full day", "workdays": 1, "needs_sub": false, "sub": null}],
         "patterns": [{"name": "Jordan Patel (synthetic)", "title": "Teacher, Grade 4", "days": 7.0, "absences": 6, "mon_fri": 4, "unpaid": 0}],
         "coverage": {"jobs": 0, "open": 0, "filled": 0, "unfilled": 0}, "may_approve": true, "open_next_2_weeks": 4}
        """#))
        XCTAssertNotNil(leader)
        guard let leader else { return }
        XCTAssertEqual(leader.heading, "Dec 21, 2026 at Riverbend Elementary")
        XCTAssertEqual(leader.nextWords,
                       "Everyone is in today. 2 leave requests wait for your approval. 4 sub jobs in the next two weeks are still open.")
        XCTAssertEqual(leader.pending[0].name, "Lena Ortiz")
        XCTAssertEqual(leader.pending[0].whenWords, "Dec 23, 2026, morning")
        XCTAssertEqual(leader.pending[0].leaveWords, "State personal leave, 0.5 days")
        XCTAssertEqual(leader.pending[0].subWords(), "Finding a sub (SUB-1008)")
        XCTAssertEqual(leader.pending[0].note, "Doctor appointment")
        XCTAssertEqual(leader.pending[1].subWords(), "No sub needed.")
        XCTAssertTrue(leader.patterns[0].weekendHeavy)
        XCTAssertEqual(leader.patterns[0].words, "6 absences, 7 days; 4 of 6 next to a weekend")
    }

    func testCampusAbsencesAreReadOrLeftOut() {
        let rows = CampusScreens.campusAbsences(json(#"{"allowed": true, "rows": [{"id": "r1", "name": "Sam Rivera", "starts": "2026-12-24", "ends": "2026-12-25", "leave": "State personal leave", "status": "Approved", "portion": "Full day", "workdays": 2, "needs_sub": true, "sub": {"job_no": "SUB-1009", "status": "Open"}}]}"#))
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].whenWords, "Dec 24, 2026 to Dec 25, 2026")
        XCTAssertTrue(CampusScreens.campusAbsences(json(#"{"allowed": false, "reason": "You don't see campus absences."}"#)).isEmpty)
    }

    // MARK: Time clock

    func testTheTimeClockReadsTheWeekAndWhatCanBeSigned() {
        let d = CampusScreens.MyDay(json: json(#"""
        {"allowed": true, "person": {"id": "p2", "name": "Rosa Mendez"}, "clock": true,
         "time": {"allowed": true, "tracked": true, "web_punch": true, "has_pin": true,
                  "week": {"on_clock": false, "hours": 12.5, "overtime_hours": 0, "exceptions": []},
                  "timesheets": [{"id": "t1", "week_start": "2026-12-13", "hours": 46.47, "overtime_hours": 6.47, "status": "Open"},
                                 {"id": "t2", "week_start": "2026-12-20", "hours": 0, "overtime_hours": 0, "status": "Open"},
                                 {"id": "t3", "week_start": "2026-12-06", "hours": 42.67, "overtime_hours": 2.67, "status": "Approved"}]}}
        """#))
        guard let clock = d.time else { return XCTFail("an hourly employee has the time clock") }
        XCTAssertEqual(d.mine?.webPunch, true)
        XCTAssertEqual(d.mine?.onClock, false)
        XCTAssertEqual(d.mine?.weekWords, "12.5 hours this week, overtime after 40")
        XCTAssertTrue(clock.timesheets[0].canSign(weekAgo: "2026-12-14"))
        XCTAssertFalse(clock.timesheets[1].canSign(weekAgo: "2026-12-14"), "this week isn't over")
        XCTAssertFalse(clock.timesheets[2].canSign(weekAgo: "2026-12-14"), "an approved week isn't signed again")
        XCTAssertEqual(clock.timesheets[0].hoursWords, "46.47 hours, 6.47 overtime")
        XCTAssertEqual(d.nextWords(today: "2026-12-21"), "Nothing waits for you today.")
    }

    func testAPunchSaysWhatHappened() {
        let ok = CampusScreens.punched(json(#"{"allowed": true, "message": "Clocked in at 7:02 AM."}"#))
        XCTAssertTrue(ok.ok)
        XCTAssertEqual(ok.words, "Clocked in at 7:02 AM.")
        let no = CampusScreens.punched(json(#"{"allowed": false, "reason": "Clock in at a kiosk; the district doesn't allow clocking in from My HR."}"#))
        XCTAssertFalse(no.ok)
        XCTAssertTrue(no.words.hasPrefix("Clock in at a kiosk"))
    }

    // MARK: Requesting leave

    func testALeaveRequestBuildsTheWebsitesArguments() {
        var request = CampusScreens.LeaveRequest()
        request.leaveType = "STPB"
        request.starts = day("2026-12-23")
        request.portion = "Morning"
        request.prearranged = "sub1"
        request.subNotes = "Plans on the desk"
        XCTAssertEqual(request.args(calendar: utc), .object([
            "p_person": .null, "p_leave_type": .string("STPB"), "p_starts": .string("2026-12-23"), "p_ends": .null,
            "p_portion": .string("Morning"), "p_note": .null, "p_needs_sub": .bool(true), "p_sub_notes": .string("Plans on the desk"),
            "p_prearranged": .string("sub1"), "p_event_date": .null,
        ]))
        XCTAssertEqual(request.readBack(leaveName: "State personal leave", personName: nil, calendar: utc),
                       "Ask for State personal leave on Dec 23, 2026, morning? The sub job goes out to subs right away. Your supervisor approves it.")

        request.ends = day("2026-12-24")
        XCTAssertTrue(request.problems(calendar: utc).contains("A half-day absence is one day. Enter longer absences as whole days."))
        XCTAssertNil(request.args(calendar: utc))
        request.portion = "Full day"
        request.ends = day("2026-12-22")
        XCTAssertEqual(request.problems(calendar: utc), ["The last day is before the first day."])
    }

    func testTheOfficeEntersAnAbsenceForStaff() {
        var request = CampusScreens.LeaveRequest(forStaff: true)
        request.leaveType = "LSL"
        request.starts = day("2027-01-05")
        request.ends = day("2027-01-06")
        request.needsSub = false
        request.prearranged = "sub1"
        XCTAssertEqual(request.problems(calendar: utc), ["Choose the staff member."])
        request.person = "p9"
        let args = request.args(calendar: utc)
        XCTAssertEqual(args?["p_person"], .string("p9"))
        XCTAssertEqual(args?["p_ends"], .string("2027-01-06"))
        XCTAssertEqual(args?["p_sub_notes"], .null)
        XCTAssertEqual(args?["p_prearranged"], .null, "the office never names a prearranged sub")
        XCTAssertEqual(request.readBack(leaveName: "Local sick leave", personName: "Sam Rivera", calendar: utc),
                       "Enter Local sick leave for Sam Rivera on Jan 5, 2027 to Jan 6, 2027? No sub is needed.")
    }

    func testARequestSaysWhatItCostsAndWhoCovers() {
        let covered = CampusScreens.requestSent(json(#"{"allowed": true, "workdays": 2, "unpaid_days": 0, "dock_amount": 0, "needs_sub": true, "sub_job": {"job_no": "SUB-1011", "status": "Open"}}"#))
        XCTAssertEqual(covered.words, "Sent: 2 days, covered by leave. Sub job SUB-1011 went out by email, and as a phone notice to subs who turned those on.")
        let booked = CampusScreens.requestSent(json(#"{"allowed": true, "workdays": 1, "unpaid_days": 0, "needs_sub": true, "sub_job": {"job_no": "SUB-1012", "status": "Filled", "sub": "Pat Okafor (synthetic)"}}"#))
        XCTAssertEqual(booked.words, "Sent: 1 day, covered by leave. Pat Okafor is booked (SUB-1012).")
        let docked = CampusScreens.requestSent(json(#"{"allowed": true, "workdays": 3, "unpaid_days": 2, "dock_amount": 686.64, "needs_sub": true}"#))
        XCTAssertEqual(docked.words, "Sent. 2 days aren't covered by leave and would be docked $686.64. The sub job goes out when it is approved.")
        let refused = CampusScreens.requestSent(json(#"{"allowed": false, "reason": "Pick full day, morning or afternoon."}"#))
        XCTAssertFalse(refused.ok)
        XCTAssertEqual(refused.words, "Pick full day, morning or afternoon.")
        XCTAssertEqual(CampusScreens.approved(json(#"{"allowed": true, "dock_amount": 0}"#)).words, "Approved.")
        XCTAssertEqual(CampusScreens.approved(json(#"{"allowed": true, "dock_amount": 50}"#)).words, "Approved. Payroll was told to dock $50.00.")
    }

    func testLeaveTypesAreRead() {
        let types = CampusScreens.leaveTypes(json(#"{"allowed": true, "types": [{"id": "LSL", "name": "Local sick leave", "paid": true, "protects_job": false}, {"id": "FML", "name": "Family and medical leave", "paid": false, "protects_job": true}]}"#))
        XCTAssertTrue(types.allowed)
        XCTAssertEqual(types.types.map(\.id), ["LSL", "FML"])
        XCTAssertTrue(types.types[1].protectsJob)
        let refused = CampusScreens.leaveTypes(json(#"{"allowed": false, "reason": "Leave is requested by district staff."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertTrue(refused.types.isEmpty)
    }

    // MARK: Work order and tech ticket

    func testMyDaysWorkOrderGoesToMaintenanceFromThePhone() {
        let options = CampusScreens.RequestOptions(json: json(#"{"allowed": true, "campuses": [{"id": "c1", "key": "RBE", "name": "Riverbend Elementary (demo)"}], "wo_categories": ["HVAC", "General"], "it_categories": ["Device"]}"#))
        XCTAssertEqual(options.key(forCampus: "c1"), "RBE")
        XCTAssertEqual(options.campuses.first?.name, "Riverbend Elementary")
        var order = CampusScreens.QuickRequest(kind: .workOrder)
        XCTAssertEqual(order.problems, ["Say what's wrong.", "Choose the campus.", "Say the room or area."])
        order.title = "Room 118 is too warm"
        order.campusKey = "RBE"
        order.room = "118"
        order.category = "HVAC"
        order.priority = "High"
        order.clientRef = "ref-1"
        XCTAssertEqual(order.args(requestedBy: "Avery Lane"), .object([
            "p_title": .string("Room 118 is too warm"), "p_detail": .null, "p_location_key": .string("RBE"), "p_asset_key": .null,
            "p_priority": .string("High"), "p_requested_by": .string("Avery Lane"), "p_channel": .string("iPhone app"),
            "p_assign_to": .null, "p_category": .string("HVAC"), "p_room": .string("118"), "p_client_ref": .string("ref-1"),
            "p_estimated_cost": .null,
        ]))
        XCTAssertEqual(order.readBack(campusName: "Riverbend Elementary"),
                       "Send to Maintenance: Room 118 is too warm at Riverbend Elementary, 118, high urgency?")
        XCTAssertEqual(CampusScreens.quickSent(json(#"{"allowed": true, "id": "WO-1070"}"#), kind: .workOrder).words,
                       "WO-1070 went to Maintenance. You'll see updates under Work orders.")

        var ticket = CampusScreens.QuickRequest(kind: .ticket)
        ticket.title = "Projector won't turn on"
        ticket.campusKey = "RBE"
        XCTAssertTrue(ticket.problems.isEmpty, "a ticket doesn't need a room")
        XCTAssertEqual(ticket.args(requestedBy: nil)?["p_category"], .string("Device"))
        XCTAssertEqual(ticket.args(requestedBy: nil)?["p_channel"], .string("iPhone app"))
        XCTAssertEqual(CampusScreens.quickSent(json(#"{"allowed": true, "id": "IT-2041"}"#), kind: .ticket).words, "IT-2041 opened with IT.")
    }

    // MARK: My HR

    func testMyHRSaysWhatIsTheEmployeesToDo() {
        let hr = CampusScreens.MyHR(
            hr: json(#"""
            {"allowed": true, "person": {"name": "Avery Lane"}, "position": {"title": "Teacher, Grade 3"}, "supervisor": "Maya Ellison",
             "pay": {"lines": ["Your position pays $64,200.00 for a full year.", "Your pay this year is $38,795.16."],
                     "numbers": {"check_amount": 2041.85}},
             "calendar": {"code": "187SEP", "next_pay": "2026-12-31", "days_worked": 89, "contract_days": 187,
                          "pay_dates": ["2026-12-15", "2026-12-31", "2027-01-15", "2027-01-31", "2027-02-15", "2027-02-28", "2027-03-15", "2027-03-31"]},
             "onboarding": [{"id": "o1", "label": "Read and acknowledge the employee handbook", "due": "2026-12-05", "done": false, "owner": "employee"},
                            {"id": "o2", "label": "Benefits enrollment confirmed", "due": "2026-12-30", "done": false, "owner": "hr"},
                            {"id": "o3", "label": "Form I-9 completed", "due": "2026-12-03", "done": true, "owner": "hr", "paper": "i9_2"}],
             "credentials": [], "clearance": "2026-11-20"}
            """#),
            leave: json(#"""
            {"balances": [{"id": "STPB", "name": "State personal leave", "balance": 3, "used_this_year": 0, "granted_this_year": 3}],
             "other_leave": [{"id": "FML", "name": "Family and medical leave", "remaining": 12, "counts": "workweeks"},
                             {"id": "TDL", "name": "Temporary disability leave", "remaining": null, "counts": "calendar_days"}],
             "absences": [{"id": "a1", "leave_type": "STPB", "starts": "2027-01-14", "ends": "2027-01-14", "workdays": 1, "dock_amount": 0, "status": "Requested"},
                          {"id": "a2", "leave_type": "FML", "starts": "2026-10-05", "ends": "2026-10-09", "workdays": 5, "dock_amount": 0, "status": "Approved"}]}
            """#),
            time: json(#"""
            {"allowed": true, "tracked": true, "web_punch": true, "has_pin": false, "week": {"on_clock": true, "hours": 3.25},
             "timesheets": [{"id": "t1", "week_start": "2026-12-06", "hours": 40, "overtime_hours": 0, "status": "Returned", "note": "Fix Tuesday"}]}
            """#),
            relations: json(#"""
            {"cases": [{"id": "e1", "case_no": "ER-2026-0011", "kind": "Discipline", "step_name": "Written warning", "category": "Attendance",
                        "title": "Late arrivals", "status": "Issued", "acknowledged_at": null, "notes": [{"kind": "Step", "at": "2026-12-10T15:00:00Z", "body": "Issued."}]},
                       {"id": "e2", "case_no": "ER-2026-0012", "kind": "Grievance", "title": "Duty schedule", "status": "Decided", "due": "2026-12-30", "notes": []},
                       {"id": "e3", "case_no": "ER-2026-0013", "kind": "Grievance", "title": "Room change", "status": "Decided", "due": "2026-12-01", "notes": []}]}
            """#))
        XCTAssertTrue(hr.allowed)
        XCTAssertEqual(hr.nextWords(today: "2026-12-21"),
                       "One thing is yours to do: Read and acknowledge the employee handbook. Human Resources has 1 onboarding step left. ER-2026-0011 waits for you to acknowledge receiving it. Your timesheet for the week of Dec 6, 2026 came back to fix. Your next payday is Dec 31, 2026.")
        XCTAssertEqual(hr.toDo.map(\.id), ["o1", "o2"])
        XCTAssertEqual(hr.onboarding.map(\.isPaper), [false, false, true], "A paper is signed on My papers, not checked off")
        XCTAssertEqual(hr.paydays(from: "2026-12-21"), ["2026-12-31", "2027-01-15", "2027-01-31", "2027-02-15", "2027-02-28", "2027-03-15"])
        XCTAssertEqual(hr.daysWords, "89 of 187 days, 187SEP calendar")
        XCTAssertEqual(hr.payLines.count, 2)
        XCTAssertEqual(hr.otherLeaveWords, "Family and medical leave: 12 workweeks left")
        XCTAssertEqual(hr.leave.map(\.leaveName), ["State personal leave", "Family and medical leave"])
        XCTAssertEqual(hr.leave[1].whenWords, "Oct 5, 2026 to Oct 9, 2026")
        XCTAssertEqual(hr.mine?.onClock, true)
        XCTAssertEqual(hr.cases[0].whatWords, "Written warning (Attendance)")
        XCTAssertTrue(hr.cases[0].canAcknowledge)
        XCTAssertTrue(hr.cases[1].canAppeal(today: "2026-12-21"))
        XCTAssertFalse(hr.cases[2].canAppeal(today: "2026-12-21"), "the time to appeal has passed")
        XCTAssertEqual(hr.cases[0].notes.first?.body, "Issued.")
    }

    func testMyHRWithoutTimekeepingLeavesTheClockOut() {
        let hr = CampusScreens.MyHR(hr: json(#"{"allowed": true, "person": {"name": "Avery Lane"}}"#), leave: nil,
                                    time: json(#"{"allowed": true, "tracked": false}"#), relations: nil)
        XCTAssertNil(hr.time)
        XCTAssertNil(hr.daysWords)
        XCTAssertEqual(hr.nextWords(today: "2026-12-21"), "Nothing waits for you.")
    }

    func testExplainersAndTheEmployeesOwnForms() {
        let lines = CampusScreens.explainer(json(#"{"allowed": true, "lines": ["State personal leave, Fri Dec 11, 2026.", "Status: approved."]}"#))
        XCTAssertTrue(lines.ok)
        XCTAssertEqual(lines.lines.count, 2)
        XCTAssertEqual(CampusScreens.explainer(json(#"{"allowed": false, "reason": "No such absence."}"#)).lines, ["No such absence."])

        var grievance = CampusScreens.GrievanceDraft()
        XCTAssertNil(grievance.args(calendar: utc))
        grievance.eventDate = day("2026-12-18")
        grievance.title = "Duty schedule"
        grievance.summary = "Bus duty three days in a row"
        grievance.relief = "Rotate bus duty"
        XCTAssertEqual(grievance.args(calendar: utc), .object([
            "p_event_date": .string("2026-12-18"), "p_title": .string("Duty schedule"),
            "p_summary": .string("Bus duty three days in a row"), "p_relief": .string("Rotate bus duty"),
        ]))
        XCTAssertEqual(CampusScreens.grievanceFiled(json(#"{"allowed": true, "due": "2027-01-08"}"#)).words, "Filed. Your supervisor decides by Jan 8, 2027.")

        XCTAssertNil(CampusScreens.accommodationArgs(basis: "Disability (ADA)", requested: "  "))
        XCTAssertNil(CampusScreens.accommodationArgs(basis: "Something else", requested: "A mat"))
        XCTAssertEqual(CampusScreens.accommodationArgs(basis: "Disability (ADA)", requested: "An anti-fatigue mat"),
                       .object(["p_basis": .string("Disability (ADA)"), "p_requested": .string("An anti-fatigue mat")]))

        XCTAssertNil(CampusScreens.pinProblem("1234"))
        XCTAssertNotNil(CampusScreens.pinProblem("12"))
        XCTAssertNotNil(CampusScreens.pinProblem("12a4"))
        XCTAssertNotNil(CampusScreens.pinProblem("123456789"))
    }

    // MARK: Staff

    func testTheStaffListFindsPeopleAndWhoIsOut() {
        let list = CampusScreens.StaffList(json: json(#"""
        {"allowed": true, "rows": [{"id": "s1", "name": "Carmen Ruiz (synthetic)", "title": "Assistant Principal, Riverbend", "campus": "Riverbend Elementary", "roles": ["Assistant Principal"], "out": false, "email": null},
                                   {"id": "s2", "name": "Lena Ortiz", "title": "Teacher, Kindergarten", "roles": [], "out": true, "email": "lena@demo.example"}]}
        """#))
        XCTAssertEqual(list.rows.map(\.name), ["Carmen Ruiz", "Lena Ortiz"])
        XCTAssertEqual(list.outToday.map(\.id), ["s2"])
        XCTAssertEqual(list.matching("kinder").map(\.id), ["s2"])
        XCTAssertEqual(list.matching("").count, 2)
        let refused = CampusScreens.StaffList(json: json(#"{"allowed": false, "reason": "You don't see the campus staff list."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "You don't see the campus staff list.")
    }

    // MARK: Subs

    private let board = #"""
    {"allowed": true, "contact": true,
     "jobs": [{"id": "j1", "job_no": "SUB-1007", "title": "Lead Custodian, Riverbend", "campus": "Riverbend Elementary", "starts": "2026-12-22",
               "ends": "2026-12-22", "start_time": "7:30 AM", "end_time": "3:30 PM", "portion": "Full day", "reason": "Absence",
               "absent": "Rosa Mendez (synthetic)", "status": "Open", "offers": 2, "opened": 0, "declined": 0, "stage": "Everyone", "pay": 100.00},
              {"id": "j2", "job_no": "SUB-1005", "title": "Teacher, Grade 3", "campus": "Riverbend Elementary", "starts": "2026-12-21",
               "ends": "2026-12-21", "start_time": "7:30 AM", "end_time": "3:30 PM", "portion": "Full day", "reason": "Absence",
               "absent": "Avery Lane", "status": "Filled", "sub": "Pat Okafor (synthetic)", "sub_phone": "281-555-0111", "via": "Office",
               "confirm_code": "K7Q2", "pay": 110},
              {"id": "j3", "job_no": "SUB-1001", "title": "Teacher, Grade 5", "campus": "Riverbend Elementary", "starts": "2026-12-18",
               "ends": "2026-12-18", "start_time": "7:30 AM", "end_time": "11:30 AM", "portion": "Morning", "reason": "Vacancy", "status": "Unfilled"}],
     "positions": [{"id": "pos1", "title": "Teacher, Grade 5", "campus": "Riverbend Elementary", "holder": null},
                   {"id": "pos2", "title": "Counselor, Riverbend", "campus": "Riverbend Elementary", "holder": "Dana Whitfield (synthetic)"}]}
    """#

    func testTheFillBoardSaysWhereEachJobStands() {
        let b = CampusScreens.FillBoard(json: json(board))
        XCTAssertTrue(b.allowed)
        XCTAssertEqual(b.openCount, 1)
        XCTAssertEqual(b.filledCount, 1)
        XCTAssertEqual(b.unfilledCount, 1)
        XCTAssertEqual(b.byDay.map(\.day), ["2026-12-18", "2026-12-21", "2026-12-22"])
        XCTAssertEqual(b.nextWords(today: "2026-12-21"),
                       "Today: 1 of 1 sub jobs filled. 1 sub job is still open. Subs get it by email and phone notice; call down the list if it's close to the day.")
        let open = b.jobs[0]
        XCTAssertEqual(open.forWords, "For Rosa Mendez")
        XCTAssertEqual(open.whenWords, "Dec 22, 2026 · 7:30 AM to 3:30 PM")
        XCTAssertEqual(open.progressWords, "Sent to 2 subs · 0 opened · 0 passed")
        XCTAssertEqual(open.payWords, "$100.00 a day")
        let waiting = CampusScreens.SubJob(json: json(#"{"id": "j9", "status": "Open", "offers": 12, "stage": "Everyone", "next_group": "9:15 AM", "all_told": false}"#))
        XCTAssertEqual(waiting?.progressWords, "Sent to 12 subs · 0 opened · 0 passed · next group is told 9:15 AM")
        let told = CampusScreens.SubJob(json: json(#"{"id": "j9", "status": "Open", "offers": 14, "stage": "Everyone", "next_group": null, "all_told": true}"#))
        XCTAssertEqual(told?.progressWords, "Sent to 14 subs · 0 opened · 0 passed · everyone who can take it has it")
        XCTAssertEqual(b.jobs[1].progressWords, "Pat Okafor has it, accepted by the office · confirmation K7Q2")
        XCTAssertEqual(b.jobs[2].whenWords, "Dec 18, 2026 · 7:30 AM to 11:30 AM (morning)")
        XCTAssertEqual(b.jobs[2].forWords, "Vacancy")
        XCTAssertEqual(b.positions[0].words, "Teacher, Grade 5 · Riverbend Elementary (vacant)")
        XCTAssertEqual(b.positions[1].words, "Counselor, Riverbend · Riverbend Elementary (Dana Whitfield)")
        XCTAssertEqual(CampusScreens.telephone(b.jobs[1].subPhone)?.absoluteString, "tel:2815550111")
        XCTAssertNil(CampusScreens.telephone(nil))
    }

    func testJobActionsBuildTheWebsitesArguments() {
        XCTAssertEqual(CampusScreens.jobActionArgs(job: "j1", action: "resend"),
                       .object(["p_job": .string("j1"), "p_action": .string("resend"), "p_note": .null]))
        XCTAssertNil(CampusScreens.jobActionArgs(job: "j2", action: "release", note: " "), "reopening says what happened")
        XCTAssertEqual(CampusScreens.jobActionArgs(job: "j2", action: "no_sub_needed", note: "Covered in house"),
                       .object(["p_job": .string("j2"), "p_action": .string("no_sub_needed"), "p_note": .string("Covered in house")]))
        XCTAssertNil(CampusScreens.jobActionArgs(job: "j2", action: "pay", note: "x"))
        XCTAssertEqual(CampusScreens.jobActionDone(json(#"{"allowed": true, "offered": 0}"#), action: "resend").words,
                       "Every eligible sub already has it. Call down the list instead.")
        XCTAssertEqual(CampusScreens.jobActionDone(json(#"{"allowed": true, "offered": 3}"#), action: "resend").words, "Sent to 3 more subs.")
        XCTAssertEqual(CampusScreens.jobActionDone(json(#"{"allowed": true, "offered": 1}"#), action: "release").words, "Reopened and sent to 1 sub.")
        XCTAssertFalse(CampusScreens.jobActionDone(json(#"{"allowed": false, "reason": "Say why."}"#), action: "cancel").ok)
    }

    func testCallingDownTheListAndBookingASub() {
        let subs = CampusScreens.JobSubs(json: json(#"""
        {"allowed": true, "contact": true,
         "subs": [{"id": "sub1", "name": "Pat Okafor (synthetic)", "phone": "281-555-0111", "kinds": ["Teacher"], "favorite": true, "certified": true,
                   "worked_here": 2, "offer": "Sent", "opened": "2026-12-21T13:00:00Z", "response": null, "why_not": null},
                  {"id": "sub2", "name": "Tom Whitaker", "phone": "281-555-0117", "kinds": ["Teacher"], "favorite": false, "certified": true,
                   "worked_here": 0, "offer": null, "opened": null, "response": null, "why_not": "Doesn't take custodian jobs."}]}
        """#))
        XCTAssertEqual(subs.eligible.map(\.id), ["sub1"])
        XCTAssertEqual(subs.cannot.map(\.id), ["sub2"])
        XCTAssertEqual(subs.eligible[0].offerWords, "Opened")
        XCTAssertEqual(subs.cannot[0].offerWords, "Not sent")
        XCTAssertNil(CampusScreens.keepAwayArgs(job: "j1", sub: "sub1", on: true, why: " no "), "stopping offers says why")
        XCTAssertEqual(CampusScreens.keepAwayArgs(job: "j1", sub: "sub1", on: true, why: "Left early twice"),
                       .object(["p_job": .string("j1"), "p_sub": .string("sub1"), "p_on": .bool(true), "p_why": .string("Left early twice")]))
        XCTAssertEqual(CampusScreens.keepAwayArgs(job: "j1", sub: "sub1", on: false, why: ""),
                       .object(["p_job": .string("j1"), "p_sub": .string("sub1"), "p_on": .bool(false), "p_why": .null]))
        let away = CampusScreens.JobSubs(json: json(#"{"allowed": true, "subs": [{"id": "s3", "name": "Sue Bell", "why_not": "This campus asked not to use this sub.", "kept_away": true, "kept_away_why": "Left early twice"}]}"#))
        XCTAssertTrue(away.cannot[0].keptAway)
        XCTAssertEqual(away.cannot[0].keptAwayWhy, "Left early twice")
        XCTAssertEqual(CampusScreens.assignArgs(job: "j1", sub: "sub1"),
                       .object(["p_job": .string("j1"), "p_sub": .string("sub1"), "p_note": .string("Confirmed by phone")]))
        XCTAssertEqual(CampusScreens.booked(json(#"{"allowed": true, "confirm_code": "K7Q2"}"#), name: "Pat Okafor").words,
                       "Pat Okafor is booked. Confirmation K7Q2.")
        XCTAssertEqual(CampusScreens.booked(json(#"{"allowed": true, "confirm_code": "K7Q2"}"#), name: nil).words,
                       "It's yours. Confirmation K7Q2. Check in at the front office.")
    }

    func testPostingASubJob() {
        var job = CampusScreens.PostJob()
        XCTAssertEqual(job.problems(calendar: utc), ["Choose the position."])
        job.position = "pos1"
        job.starts = day("2026-12-22")
        job.ends = day("2026-12-28")
        XCTAssertEqual(job.args(calendar: utc), .object([
            "p_position": .string("pos1"), "p_starts": .string("2026-12-22"), "p_ends": .string("2026-12-28"),
            "p_portion": .string("Full day"), "p_notes": .null, "p_reason": .string("Vacancy"),
        ]))
        XCTAssertEqual(CampusScreens.jobPosted(json(#"{"allowed": true, "job_no": "SUB-1013", "offered": 4}"#)).words,
                       "SUB-1013 posted and sent to 4 eligible subs.")
    }

    // MARK: Access

    func testTheCampusTeamAndOnePersonsAccess() {
        let team = CampusScreens.Team(json: json(#"""
        {"allowed": true, "can_manage": true, "can_add": true, "department": "campus_rbe", "department_name": "Riverbend Elementary",
         "team": [{"id": "p3", "name": "Dana Whitfield (synthetic)", "title": "Counselor, Riverbend", "roles": ["Counselor"]}],
         "candidates": [{"id": "p4", "name": "Jo Banks", "title": "Teacher"}], "roles": [{"name": "Teacher", "base": "Teacher"}]}
        """#))
        XCTAssertEqual(team.heading, "Riverbend Elementary's team")
        XCTAssertEqual(team.team.first?.name, "Dana Whitfield")
        XCTAssertEqual(team.roles.first?.words, "Teacher")
        XCTAssertEqual(CampusScreens.Team(json: json(#"{"allowed": true, "team": []}"#)).heading, "Every staff member")

        let matrix = CampusScreens.Matrix(json: json(#"""
        {"allowed": true, "roles": [{"department": "campus_rbe", "role": "Counselor", "base": "Counselor"}],
         "capabilities": [{"key": "campus.staff.view", "area": "Staff", "label": "See the campus staff list", "description": "Names and positions.",
                           "sensitive": false, "from_role": true, "override": null, "effective": true},
                          {"key": "campus.sub.contact", "area": "Subs", "label": "See sub phone numbers", "description": "", "sensitive": true,
                           "from_role": false, "override": "grant", "reason": "Covers the front office", "by": "Maya Ellison (synthetic)", "effective": true},
                          {"key": "campus.sub.fill", "area": "Subs", "label": "Fill sub jobs", "description": "", "sensitive": false,
                           "from_role": false, "override": "deny", "effective": false}]}
        """#))
        XCTAssertEqual(matrix.rolesWords, "Counselor in campus rbe")
        XCTAssertEqual(matrix.areas.map(\.area), ["Staff", "Subs"])
        XCTAssertEqual(matrix.areas[1].capabilities.count, 2)
        XCTAssertEqual(matrix.capabilities[1].overrideWords, "Allowed for this person by Maya Ellison: Covers the front office")
        let sensitive = matrix.capabilities[1]
        XCTAssertNil(CampusScreens.capabilityArgs(person: "p3", capability: sensitive, effect: "grant", reason: ""),
                     "a sensitive permission needs a reason")
        XCTAssertEqual(CampusScreens.capabilityArgs(person: "p3", capability: sensitive, effect: "grant", reason: "Front office"),
                       .object(["p_person": .string("p3"), "p_capability": .string("campus.sub.contact"), "p_effect": .string("grant"),
                                "p_reason": .string("Front office")]))
        XCTAssertEqual(CampusScreens.capabilityArgs(person: "p3", capability: matrix.capabilities[2], effect: nil, reason: "")?["p_effect"], .null)
        XCTAssertNil(CampusScreens.capabilityArgs(person: "p3", capability: matrix.capabilities[2], effect: "maybe", reason: ""))
        XCTAssertEqual(CampusScreens.capabilitySet(json(#"{"allowed": true, "effective": false}"#), label: "Fill sub jobs", effect: "deny").words,
                       "Fill sub jobs: blocked (can't).")
        XCTAssertEqual(CampusScreens.addToTeamArgs(person: "p4", department: "campus_rbe", role: "Teacher", supervisor: nil),
                       .object(["p_person": .string("p4"), "p_department": .string("campus_rbe"), "p_role": .string("Teacher"),
                                "p_supervisor": .null, "p_ends": .null]))
        XCTAssertNil(CampusScreens.addToTeamArgs(person: "p4", department: "campus_rbe", role: "", supervisor: nil))
    }

    func testEndingARoleSaysWhatIsLeftToChange() {
        XCTAssertEqual(CampusScreens.endRoleArgs(person: "p4", department: "campus_rbe"),
                       .object(["p_person": .string("p4"), "p_department": .string("campus_rbe")]))
        XCTAssertEqual(CampusScreens.roleEnded(json(#"{"allowed": true, "classes": 0, "note": null}"#)).words, "Ended. They are off the team.")
        let left = CampusScreens.roleEnded(json(#"{"allowed": true, "classes": 2, "note": "They are still on 2 classes at Riverbend Elementary. Change that in the schedule."}"#))
        XCTAssertTrue(left.ok)
        XCTAssertEqual(left.words, "They are still on 2 classes at Riverbend Elementary. Change that in the schedule.")
        XCTAssertFalse(CampusScreens.roleEnded(json(#"{"allowed": false, "reason": "They hold no role there."}"#)).ok)
    }

    // MARK: Substitutes

    private let subHome = #"""
    {"allowed": true, "month": "2026-12-01", "cancel_hours": 12, "earned_this_year": 260.00,
     "days": [{"day": "2026-12-01", "dow": 2, "off": false, "marked": false, "open": 0, "booked": []},
              {"day": "2026-12-22", "dow": 2, "off": false, "marked": false, "open": 1, "booked": []},
              {"day": "2026-12-23", "dow": 3, "off": false, "marked": false, "open": 2,
               "booked": [{"id": "j9", "job_no": "SUB-1009", "title": "Teacher, Special Education", "campus": "Riverbend Elementary", "time": "7:30–3:30 PM"}]},
              {"day": "2026-12-26", "dow": 6, "off": true, "marked": false, "open": 0, "booked": []}],
     "open_jobs": [{"id": "j1", "job_no": "SUB-1010", "title": "Teacher, Grade 5", "campus": "Riverbend Elementary", "starts": "2026-12-22",
                    "ends": "2026-12-28", "start_time": "7:30 AM", "end_time": "3:30 PM", "portion": "Full day", "pay": 130, "reason": "Vacancy"},
                   {"id": "j2", "job_no": "SUB-1008", "title": "Teacher, Kindergarten", "campus": "Riverbend Elementary", "starts": "2026-12-23",
                    "ends": "2026-12-23", "start_time": "7:30 AM", "end_time": "11:30 AM", "portion": "Morning", "pay": 65, "reason": "Absence"}],
     "upcoming": [],
     "history": [{"job_no": "SUB-1005", "title": "Teacher, Grade 3", "campus": "Riverbend Elementary", "starts": "2026-12-11", "ends": "2026-12-11", "pay": 130, "days": 1},
                 {"job_no": "SUB-1003", "title": "Teacher, Grade 4", "campus": "Riverbend Elementary", "starts": "2026-11-09", "ends": "2026-11-10", "pay": 130, "days": 2}],
     "profile": {"phone": "281-555-0111", "email": "sub1@demo.example", "sms_ok": true, "email_ok": true, "kinds": ["Teacher", "Instructional aide"],
                 "certified": true, "weekdays": [1, 2, 3, 4, 5], "campuses": []},
     "campuses": [{"id": "c1", "name": "Founders High"}, {"id": "c2", "name": "Lakeview Middle"}]}
    """#

    func testASubstitutesCalendarAndOpenJobs() {
        let h = CampusScreens.SubHome(json: json(subHome))
        XCTAssertTrue(h.allowed)
        XCTAssertEqual(h.monthWords, "December 2026")
        XCTAssertEqual(h.leadingBlanks, 1, "December 1, 2026 is a Tuesday, after one blank Monday")
        XCTAssertEqual(h.days[2].booked.first?.jobNo, "SUB-1009")
        XCTAssertEqual(h.days[2].dayNumber, 23)
        XCTAssertTrue(h.days[3].weekend)
        XCTAssertEqual(h.jobs(on: "2026-12-23").map(\.id), ["j1", "j2"])
        XCTAssertEqual(h.jobs(on: "2026-12-29").count, 0)
        XCTAssertEqual(h.jobs(on: nil).count, 2)
        XCTAssertEqual(h.nextWords, "Nothing is booked. 2 open jobs fit you. The first sub to accept gets each one.")
        XCTAssertEqual(h.workedDays, 3)
        XCTAssertEqual(h.history[1].earned, 260, accuracy: 0.001)
        XCTAssertEqual(CampusScreens.month("2026-12-01", plus: 1), "2027-01-01")
        XCTAssertEqual(CampusScreens.month("2026-12-01", plus: -12), "2025-12-01")
        XCTAssertEqual(CampusScreens.month("2027-01-01", plus: -1), "2026-12-01")
    }

    func testASubstituteIsToldWhyNoJobsCome() {
        let h = CampusScreens.SubHome(json: json(#"""
        {"allowed": true, "month": "2026-12-01", "hold": "No cleared fingerprint check is on file.",
         "history": [{"job_no": "S-1", "title": "Grade 3", "starts": "2026-12-01", "ends": "2026-12-03", "days": 3, "pay": 120, "amount": 300}]}
        """#))
        XCTAssertEqual(h.nextWords, "Nothing is booked. No jobs can come to you yet. No cleared fingerprint check is on file.")
        XCTAssertEqual(h.history[0].earned, 300, accuracy: 0.001)
    }

    func testASubstitutesAvailabilityProfileAndCancelling() {
        XCTAssertNil(CampusScreens.setDaysArgs([], available: false))
        XCTAssertEqual(CampusScreens.setDaysArgs(["2026-12-29", "2026-12-28"], available: false),
                       .object(["p_days": .array([.string("2026-12-28"), .string("2026-12-29")]), "p_available": .bool(false)]))
        XCTAssertNil(CampusScreens.dropArgs(job: "j9", reason: "  "))
        XCTAssertEqual(CampusScreens.dropArgs(job: "j9", reason: "Sick"), .object(["p_job": .string("j9"), "p_reason": .string("Sick")]))

        var profile = CampusScreens.SubHome(json: json(subHome)).profile
        XCTAssertEqual(profile.kindsWords, "Teacher, Instructional aide · certified teacher")
        profile.campuses.insert("c2")
        profile.weekdays.remove(5)
        XCTAssertEqual(profile.args, .object([
            "p_phone": .string("281-555-0111"), "p_email": .string("sub1@demo.example"), "p_sms_ok": .bool(true), "p_email_ok": .bool(true),
            "p_weekdays": .array([.number(1), .number(2), .number(3), .number(4)]), "p_campuses": .array([.string("c2")]),
        ]))
        profile.phone = "555"
        XCTAssertEqual(profile.problems, ["Enter a 10-digit mobile number to get texts."])
        XCTAssertNil(profile.args)
    }

    func testSomeoneWhoIsNotASubstituteIsToldSo() {
        let h = CampusScreens.SubHome(json: json(#"{"allowed": false, "reason": "You're not in the substitute pool yet. HR adds substitutes."}"#))
        XCTAssertFalse(h.allowed)
        XCTAssertEqual(h.reason, "You're not in the substitute pool yet. HR adds substitutes.")
        XCTAssertTrue(h.openJobs.isEmpty)
    }
}
