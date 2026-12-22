import XCTest
@testable import K12StackCore

final class TimeScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue {
        (try? JSONValue.parse(Data(text.utf8))) ?? .null
    }

    private func call(_ form: HRScreens.Form, _ answers: [String: String]) -> HRScreens.Step? {
        var values = SafetyScreens.values(form.fields)
        for (k, v) in answers { values[k] = v }
        return form.calls(values)?.first
    }

    // MARK: The clock-in card

    private let mine = #"""
    {"allowed": true, "tracked": true, "web_punch": true, "has_pin": true, "week": {"on_clock": true, "hours": 41.5, "overtime_hours": 1.5, "exceptions": []},
     "jobs": [{"id": "j1", "title": "Saturday tutoring"}], "current": {"job": "j1", "title": "Saturday tutoring", "since": "2026-12-19T14:00:00Z"},
     "places": "Flag", "face_id": true, "overtime_as": "Comp time", "can_ask": true,
     "comp": {"balance": 12, "agreed_on": "2026-11-02", "limit": 240, "entries": [{"day": "2026-12-05", "kind": "Earned", "hours": 3, "note": null}]},
     "extra_duty": [{"id": "x1", "person": "p1", "name": "Rosa Mendez", "kind": "Extra duty", "title": "Family literacy night", "pay_as": "Hourly", "rate": null,
                     "planned_hours": 3, "estimate": 48, "starts": "2027-01-14", "ends": "2027-01-14", "status": "Requested", "requested_by": "Rosa Mendez", "can_cancel": true}],
     "grant_records": [{"id": "g1", "name": "Rosa Mendez", "period_start": "2026-12-06", "period_end": "2026-12-19", "basis": "Approved hours", "status": "To sign", "differs": false,
                        "lines": [{"account": "INST", "name": "Instruction", "grant": null, "percent": 60, "planned_percent": 60},
                                  {"account": "T1", "name": "Title I staff", "grant": "Title I, Part A", "percent": 40, "planned_percent": 50}]}]}
    """#

    func testTheClockOffersEveryJobButTheOneSomeoneIsOn() throws {
        let t = try XCTUnwrap(TimeScreens.MyTime(json: json(mine)))
        XCTAssertEqual(t.choices.map(\.id), [""], "on tutoring, the only change is back to regular work")
        XCTAssertEqual(t.weekWords, "41.5 hours this week, 1.5 of them overtime")
        XCTAssertEqual(t.readBack("Switch", job: ""), "Change to My regular work now? Your time carries on under it from this minute.")
        XCTAssertEqual(t.readBack("Out", job: ""), "Clock out now? Your time stops at this minute.")
        XCTAssertTrue(t.asksPlace)
        XCTAssertTrue(t.faceID)
        XCTAssertEqual(t.comp?.agreementWords, "Agreement of Nov 2, 2026, up to 240 hours")
        XCTAssertEqual(t.comp?.entries.first?.words, "Earned · +3 hours")
    }

    func testAPunchSaysItIsFromThePhoneAndSendsAPlaceOnlyWhenGivenOne() {
        let plain = TimeScreens.punchArgs(kind: "In", job: "", place: nil, face: false)
        XCTAssertEqual(plain["p_from"]?.string, "Phone")
        XCTAssertEqual(plain["p_job"], .null)
        XCTAssertEqual(plain["p_lat"], .null)
        XCTAssertEqual(plain["p_face"], .null)
        let full = TimeScreens.punchArgs(kind: "Switch", job: "j1", place: TimeScreens.Place(latitude: 29.5, longitude: -95.6, accuracy: 12), face: true)
        XCTAssertEqual(full["p_job"]?.string, "j1")
        XCTAssertEqual(full["p_lat"]?.number, 29.5)
        XCTAssertEqual(full["p_face"]?.bool, true)
        XCTAssertEqual(TimeScreens.punchArgs(kind: "Out", job: "j1", place: nil, face: false)["p_job"], .null, "clocking out names no job")
    }

    func testSomeoneWhoDoesNotClockInStillHasTheirOwnRecords() throws {
        let t = try XCTUnwrap(TimeScreens.MyTime(json: json(#"{"allowed": true, "tracked": false, "comp": null, "extra_duty": [], "grant_records": [], "can_ask": true}"#)))
        XCTAssertFalse(t.tracked)
        XCTAssertNil(t.comp)
        XCTAssertTrue(t.canAsk)
        XCTAssertNil(TimeScreens.MyTime(json: nil))
    }

    // MARK: Extra duty

    func testAskingForExtraDutyBuildsTheWebsitesOwnCall() throws {
        let mineForm = TimeScreens.askForm(people: [], person: "p1", accounts: [], hr: false, today: "2027-01-05")
        let step = try XCTUnwrap(call(mineForm, ["t": "Family literacy night", "h": "3"]))
        XCTAssertEqual(step.call, .request_extra_duty)
        XCTAssertEqual(step.args["p_person"]?.string, "p1")
        XCTAssertEqual(step.args["p_splits"], .null, "a blank account is the person's own")
        XCTAssertEqual(step.args["p_hours"]?.number, 3)
        XCTAssertEqual(step.args["p_pay_as"]?.string, "Hourly")
        XCTAssertNil(call(mineForm, [:]), "the work needs a name")

        let hr = TimeScreens.askForm(people: [HRScreens.Option("p2", "Ana Ruiz")], person: nil, accounts: [HRScreens.Option("INST", "Instruction"), HRScreens.Option("T1", "Title I staff")], hr: true, today: "2027-01-05")
        let flat = try XCTUnwrap(call(hr, ["p": "p2", "t": "Robotics club", "f": "300", "a": "INST 60, T1 40%"]))
        XCTAssertEqual(flat.args["p_pay_as"]?.string, "Flat")
        XCTAssertEqual(flat.args["p_flat"]?.number, 300)
        XCTAssertEqual(flat.args["p_splits"]?.array?.count, 2)
        XCTAssertEqual(flat.args["p_splits"]?.array?.last?["percent"]?.number, 40)
        XCTAssertEqual(TimeScreens.splits("T1").array?.first?["percent"]?.number, 100)
    }

    func testARequestReadsPlainlyAndOpensTheSameCardAsTheWorkList() throws {
        let t = try XCTUnwrap(TimeScreens.MyTime(json: json(mine)))
        let j = t.extraDuty[0]
        XCTAssertEqual(j.payWords, "about 3 hours")
        XCTAssertEqual(j.moreWords(mine: true), "Extra duty\nJan 14, 2027 · about 3 hours")
        XCTAssertEqual(j.stopWords, "Withdraw it")
        XCTAssertEqual(j.decideID, "people.extra_duty|decide:x1")
        XCTAssertEqual(call(TimeScreens.stopForm(j), [:])?.call, .cancel_extra_duty)
        XCTAssertEqual(call(TimeScreens.workDoneForm(j, today: "2027-01-20"), [:])?.args["p_worked_on"]?.string, "2027-01-14")
        XCTAssertNil(call(TimeScreens.workDoneForm(j, today: "2027-01-20"), ["h": ""]), "hourly work needs its hours")
    }

    // MARK: Grant time records

    func testAGrantRecordIsSignedOnlyWhenThePercentsAddUpTo100() throws {
        let g = try XCTUnwrap(TimeScreens.MyTime(json: json(mine))?.grantRecords.first)
        XCTAssertEqual(g.linesWords, "Instruction: 60%\nTitle I, Part A: 40%, charged 50%")
        var entries = g.startingEntries
        XCTAssertNil(g.problem(entries))
        entries["T1"] = "30"
        XCTAssertEqual(g.problem(entries), "The percents add up to 90. They have to add up to 100.")
        XCTAssertNil(g.challengeArgs(entries, phone: "k1"))
        entries["INST"] = "70"
        let args = try XCTUnwrap(g.challengeArgs(entries, phone: "k1"))
        XCTAssertEqual(args["p_percents"]?["T1"]?.string, "30")
        XCTAssertEqual(args["p_phone"]?.string, "k1")
        XCTAssertNil(ApprovalChallenge.verb(for: g.signItem), "Face ID says Sign:, not Approve: Sign:")
        XCTAssertEqual(g.signItem.key, "sign:g1")
    }

    // MARK: My team

    private let team = #"""
    {"allowed": true,
     "weeks": [{"id": "t1", "person": "p1", "name": "Rosa Mendez", "week_start": "2026-12-13", "week_end": "2026-12-19", "hours": 46.47, "overtime_hours": 6.47, "signed": true,
                "exceptions": [], "flags": [{"kind": "late", "text": "In 12 minutes late on Tue Dec 15."}], "waiting_on": []},
               {"id": "t2", "person": "p2", "name": "Luis Ortega", "week_start": "2026-12-13", "week_end": "2026-12-19", "hours": 30, "overtime_hours": 0, "signed": false,
                "exceptions": ["Clock-in on Thu Dec 17 at 7:29 AM has no clock-out."], "flags": [], "waiting_on": [{"job": "j1", "title": "Bus aide", "hours": 4, "supervisor": "Sam Lee"}]}],
     "job_hours": [{"timesheet": "t9", "job": "j9", "name": "Amy Cole", "title": "Game gate", "hours": 5, "week_start": "2026-12-13"}],
     "extra_duty": [], "grant_records": [],
     "now": [{"person": "p1", "name": "Rosa Mendez", "since": "2026-12-22T13:02:00Z", "job": "Regular work", "place_result": "Outside", "week_hours": 8.5}],
     "people": [{"id": "p1", "name": "Rosa Mendez", "clocks_in": true}, {"id": "p3", "name": "Demo Teacher", "clocks_in": false}], "accounts": []}
    """#

    func testMyTeamSaysWhatWaitsAndSendsApprovalsToTheFaceIDCard() {
        let t = TimeScreens.Team(json: json(team))
        XCTAssertEqual(t.nextWords, "2 weeks wait for you to approve. 1 second job has hours to confirm.")
        XCTAssertTrue(t.weeks[0].ready)
        XCTAssertEqual(t.weeks[0].approveID, "people.timesheets|approve:t1")
        XCTAssertEqual(t.weeks[0].hoursWords, "46.47 hours · 6.47 overtime · signed")
        XCTAssertFalse(t.weeks[1].ready)
        XCTAssertTrue(t.weeks[1].lookWords.contains("Sam Lee confirms 4 hours of Bus aide first."))
        XCTAssertEqual(t.jobHours[0].confirmID, "people.timesheets|job:t9:j9")
        XCTAssertTrue(t.now[0].away)
        XCTAssertEqual(t.clockers.map(\.value), ["p1"])
        XCTAssertEqual(call(TimeScreens.returnWeekForm(t.weeks[0]), ["n": "Fix Tuesday"])?.call, .return_timesheet)
    }

    func testDecidingTimeOnThePhoneTakesFaceIDAndRunsTheWebsitesFunctions() throws {
        func item(_ source: String, _ key: String) -> WorkItem {
            WorkItem(source: source, stack: "people", key: key, title: "A to-do", detail: "", due: nil, link: nil)
        }
        let week = item("people.timesheets", "approve:t1")
        let w = try XCTUnwrap(Decision.make(for: week, tone: "ok", recommend: nil))
        XCTAssertEqual(w.option(.approve)?.call, .approve_timesheet)
        XCTAssertEqual(w.option(.approve)?.faceID, true)
        let back = try XCTUnwrap(w.option(.decline))
        XCTAssertEqual(Decision.args(back, item: week, reason: "Fix Tuesday")?["p_note"]?.string, "Fix Tuesday")

        let hours = item("people.timesheets", "job:t9:j9")
        let h = try XCTUnwrap(Decision.make(for: hours, tone: "ok", recommend: nil)?.option(.approve))
        XCTAssertTrue(h.faceID)
        XCTAssertEqual(Decision.args(h, item: hours, reason: "")?["p_timesheet"]?.string, "t9")
        XCTAssertEqual(Decision.args(h, item: hours, reason: "")?["p_job"]?.string, "j9")

        let duty = item("people.extra_duty", "decide:x1")
        let no = try XCTUnwrap(Decision.make(for: duty, tone: "ok", recommend: nil)?.option(.decline))
        XCTAssertTrue(no.needsReason)
        XCTAssertEqual(Decision.args(no, item: duty, reason: "No budget")?["p_approve"]?.bool, false)
        XCTAssertNil(Decision.make(for: item("people.extra_duty", "confirm:x1"), tone: nil, recommend: nil), "the day it was finished is entered on My team")
        XCTAssertEqual(ToDoReview.action(for: item("people.extra_duty", "confirm:x1")), .myTeam)
        XCTAssertEqual(ToDoReview.action(for: item("employee.sub_days", "day:2026-12-18")), .subDays)

        let sign = try XCTUnwrap(Decision.make(for: item("people.grant_time_sign", "sign:g1"), tone: "ok", recommend: nil))
        XCTAssertEqual(sign.option(.approve)?.faceID, true)
        XCTAssertNil(sign.option(.decline))
        let confirm = item("people.grant_time_confirm", "confirm:g1")
        let ok = try XCTUnwrap(Decision.make(for: confirm, tone: "ok", recommend: nil)?.option(.approve))
        XCTAssertEqual(Decision.args(ok, item: confirm, reason: "")?["p_ok"]?.bool, true)
    }

    // MARK: Jobs and shifts

    func testJobsAndShiftsReadsAndEditsThroughTheWebsitesFunctions() throws {
        let s = TimeScreens.JobsScreen(json: json(#"""
        {"allowed": true, "may": {"jobs": true, "comp": true, "grants": false}, "jobs": [], "splits": [{"id": "s1", "person": "p1", "name": "Rosa Mendez", "starts": "2026-12-01", "accounts": "INST 60%, T1 40%"}],
         "shifts": [{"id": "w1", "who": "Luis Ortega", "weekdays": [7, 1, 2], "start": "10:00 PM", "end": "6:00 AM", "overnight": true, "starts": "2026-12-01", "ends": null}],
         "places": [{"id": "l1", "name": "Riverbend Elementary", "radius": 200}], "badges": [{"person": "p1", "name": "Rosa Mendez", "made_at": "2026-12-20T15:00:00Z"}],
         "comp": [{"person": "p2", "name": "Luis Ortega", "balance": 12, "agreed_on": "2026-11-02", "limit": 240}],
         "payouts": [{"id": "o1", "name": "Amy Cole", "reason": "Left the district", "hours": 6, "amount": 120, "status": "Draft"}], "grant_records": [],
         "settings": {"overtime_as": "Comp time", "places": "Flag", "face_id": false, "badge_pin": false},
         "people": [{"id": "p2", "name": "Luis Ortega", "employee_id": "DEMO-0020", "clocks_in": true}], "positions": [{"value": "CUST", "label": "Custodian (CUST)"}], "campuses": [], "accounts": []}
        """#))
        XCTAssertEqual(s.shifts[0].days, "Sun, Mon, Tue")
        XCTAssertEqual(s.shifts[0].hours, "10:00 PM to 6:00 AM the next day")
        XCTAssertEqual(s.compHeld, 12)
        XCTAssertEqual(s.payoutsWaiting[0].words, "6 hours · $120.00 · Left the district")
        XCTAssertTrue(s.placesWords.hasPrefix("Clocking in away from a listed place is taken, and shown to the supervisor."))
        XCTAssertFalse(s.mayGrants)

        let shift = TimeScreens.shiftForm(clockers: s.clockers, positions: s.positions, today: "2027-01-05")
        XCTAssertNil(call(shift, ["a": "07:00", "b": "15:30"]), "a person or a position")
        XCTAssertNil(call(shift, ["p": "p2", "c": "CUST", "a": "07:00", "b": "15:30"]), "not both")
        XCTAssertEqual(call(shift, ["p": "p2", "a": "07:00", "b": "15:30"])?.args["p_weekdays"]?.array?.count, 5)
        XCTAssertEqual(call(TimeScreens.correctCompForm(s.comp[0]), ["h": "-2", "n": "Counted twice"])?.args["p_hours"]?.number, -2)
        XCTAssertEqual(call(TimeScreens.placeForm(campuses: [], here: TimeScreens.Place(latitude: 29.5, longitude: -95.6, accuracy: 5)), ["n": "Bus barn"])?.args["p_lat"]?.number, 29.5)
        XCTAssertEqual(TimeScreens.NewBadge(json: json(#"{"allowed": true, "code": "7KQMW2RTYH4XPC", "name": "Rosa Mendez (demo)"}"#))?.name, "Rosa Mendez")
    }

    // MARK: A substitute's days

    func testASubstitutesDayIsConfirmedOrChanged() throws {
        let s = TimeScreens.SubDays(json: json(#"""
        {"allowed": true, "waiting": [{"job": "b1", "job_no": "SUB-1", "day": "2026-12-18", "name": "Jordan Patel", "title": "Grade 3", "campus": "Riverbend Elementary", "portion": "Full day", "rate": 110}],
         "confirmed": [{"id": "d1", "day": "2026-12-17", "name": "Jordan Patel", "worked": false, "portion": null, "amount": null}]}
        """#))
        let d = s.waiting[0]
        XCTAssertEqual(d.words, "Grade 3 · Riverbend Elementary · Full day · $110.00 a day")
        XCTAssertEqual(call(TimeScreens.workedForm(d), [:])?.args["p_worked"]?.bool, true)
        let half = try XCTUnwrap(call(TimeScreens.otherDayForm(d), ["k": "Half day", "n": "Left at noon"]))
        XCTAssertEqual(half.args["p_portion"]?.string, "Half day")
        let none = try XCTUnwrap(call(TimeScreens.otherDayForm(d), ["k": "Didn't work", "n": "Called out"]))
        XCTAssertEqual(none.args["p_worked"]?.bool, false)
        XCTAssertNil(none.args["p_portion"])
        XCTAssertEqual(s.confirmed[0].words, "Dec 17, 2026 · Not worked")
    }

    // MARK: The kiosk

    func testTheKioskTellsABadgeFromAnEmployeeID() {
        XCTAssertEqual(TimeScreens.Visitor(entry: " 7kqmw2rtyh4xpc ", pin: "")?.badge, "7KQMW2RTYH4XPC")
        XCTAssertNil(TimeScreens.Visitor(entry: "DEMO-0019", pin: ""), "an employee ID needs its PIN")
        XCTAssertEqual(TimeScreens.Visitor(entry: "DEMO-0019", pin: "2580")?.employeeID, "DEMO-0019")
        XCTAssertNil(TimeScreens.Visitor(entry: "DEMO-0019", pin: "25"))
        XCTAssertNil(TimeScreens.Visitor(entry: "DEMO-0019", pin: "25a0"))
    }

    func testTheKioskAsksWhichJobAndSendsTheChoice() throws {
        let who = try XCTUnwrap(TimeScreens.Visitor(entry: "DEMO-0019", pin: "2580"))
        XCTAssertNil(TimeScreens.kioskArgs(clock: "k1", key: " ", who: who))
        let args = try XCTUnwrap(TimeScreens.kioskArgs(clock: "k1", key: " KEY ", who: who))
        XCTAssertEqual(args["p_key"]?.string, "KEY")
        XCTAssertEqual(args["p_badge"], .null)
        XCTAssertNil(args["p_kind"])

        let on = TimeScreens.kioskAnswer(json(#"{"allowed": true, "choose": true, "name": "Rosa", "jobs": [{"id": "j1", "title": "Saturday tutoring"}], "on_clock": true, "current": null, "message": "Clock out, or change jobs?"}"#))
        guard case let .choose(words, choices) = on else { return XCTFail("it asks") }
        XCTAssertEqual(words, "Rosa: Clock out, or change jobs?")
        XCTAssertEqual(choices.map(\.label), ["Clock out", "Change to Saturday tutoring"])
        XCTAssertEqual(TimeScreens.kioskArgs(clock: "k1", key: "KEY", who: who, choice: choices[1])?["p_kind"]?.string, "Switch")

        let off = TimeScreens.kioskAnswer(json(#"{"allowed": true, "choose": true, "name": "Rosa", "jobs": [{"id": "j1", "title": "Saturday tutoring"}], "on_clock": false, "message": "Which job are you clocking in to?"}"#))
        guard case let .choose(_, jobs) = off else { return XCTFail("it asks") }
        XCTAssertEqual(jobs.map(\.job), ["regular", "j1"])
        XCTAssertEqual(TimeScreens.kioskAnswer(json(#"{"allowed": false, "needs_pin": true, "reason": "Now enter your PIN."}"#)), .needsPIN("Now enter your PIN."))
        XCTAssertEqual(TimeScreens.kioskAnswer(json(#"{"allowed": false, "reason": "Employee ID or PIN not recognized."}"#)), .refused("Employee ID or PIN not recognized."))
        XCTAssertEqual(TimeScreens.kioskAnswer(json(#"{"allowed": true, "name": "Rosa", "message": "Clocked in at 7:29 AM."}"#)), .done("Rosa: Clocked in at 7:29 AM."))
    }

    func testPunchesKeptWithNoConnectionAreSentOnceAndErasedWhenAnswered() throws {
        let who = try XCTUnwrap(TimeScreens.Visitor(entry: "DEMO-0019", pin: "2580"))
        let at = Date(timeIntervalSince1970: 1_797_940_000)
        let kept = [TimeScreens.KeptPunch(ref: "ref-0001", clock: "k1", at: at, kind: "In", who: who), TimeScreens.KeptPunch(ref: "ref-0002", clock: "other", at: at, kind: "In", who: who)]
        XCTAssertEqual(try JSONDecoder().decode([TimeScreens.KeptPunch].self, from: JSONEncoder().encode(kept)), kept)
        let args = try XCTUnwrap(TimeScreens.syncArgs(clock: "k1", key: "KEY", now: at.addingTimeInterval(600), punches: kept))
        XCTAssertEqual(args["p_punches"]?.array?.count, 1, "only this kiosk's own")
        XCTAssertEqual(args["p_punches"]?.array?.first?["ref"]?.string, "ref-0001")
        XCTAssertEqual(args["p_punches"]?.array?.first?["employee_id"]?.string, "DEMO-0019")
        XCTAssertNil(TimeScreens.syncArgs(clock: "k1", key: "", now: at, punches: kept))

        let answer = TimeScreens.synced(json(#"{"allowed": true, "results": [{"ref": "ref-0001", "taken": true}, {"ref": "ref-0003", "taken": false, "reason": "Employee ID or PIN not recognized."}]}"#))
        XCTAssertEqual(answer.answered, ["ref-0001", "ref-0003"])
        XCTAssertFalse(answer.ok)
        XCTAssertEqual(answer.words, "1 kept punch sent. 1 could not be taken: Employee ID or PIN not recognized. Tell HR.")
        XCTAssertTrue(TimeScreens.synced(json(#"{"allowed": false, "reason": "This clock isn't registered."}"#)).answered.isEmpty, "nothing is erased when the kiosk is refused")
        XCTAssertNil(TimeScreens.keptWords(0))
    }
}
