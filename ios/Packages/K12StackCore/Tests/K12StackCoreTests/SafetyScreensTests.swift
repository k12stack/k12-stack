import XCTest
@testable import K12StackCore

/// Safety and Security on the phone, the rest of the website's menu (0287): each screen reads the stack's own reply,
/// and each form builds exactly what the website's dialog sends.
final class SafetyScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func args(_ steps: [SafetyScreens.Step]?, _ index: Int = 0) -> JSONValue? {
        guard let steps, steps.indices.contains(index) else { return nil }
        return steps[index].args
    }

    // MARK: Shared pieces

    func testNothingOpensForSomeoneOutsideSafety() {
        XCTAssertFalse(SafetyScreens.CalendarScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.DrillsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.PlansScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.CommitteeScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.AuditsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.FindingsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.PeopleScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.EquipmentScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.TeamsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.ThreatLog(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.EventsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.IncidentsScreen(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.Roster(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.Binder(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.ReportList(json: .null).allowed)
        XCTAssertFalse(SafetyScreens.RulesScreen(json: .null).allowed)
        XCTAssertEqual(SafetyScreens.people(json(#"{"allowed": false, "reason": "No."}"#)), [])
    }

    func testARefusalIsShownInTheServersWords() {
        XCTAssertNil(SafetyScreens.refusal(json(#"{"allowed": true, "id": "x"}"#)))
        XCTAssertEqual(SafetyScreens.refusal(json(#"{"allowed": false, "reason": "Say what proves it."}"#)), "Say what proves it.")
        XCTAssertNotNil(SafetyScreens.refusal(.null))
    }

    func testChoicesReadEveryShapeTheServerSends() {
        let o = SafetyScreens.options(json(#"["Fire", {"value": "v1", "label": "One"}, {"campus": "c1", "name": "Riverbend"}, {"code": "plan.eop", "label": "Plan"}]"#))
        XCTAssertEqual(o.map(\.value), ["Fire", "v1", "c1", "plan.eop"])
        XCTAssertEqual(o.map(\.label), ["Fire", "One", "Riverbend", "Plan"])
        let people = SafetyScreens.people(json(#"{"allowed": true, "people": [{"id": "p1", "name": "Ana Ruiz (synthetic)"}]}"#))
        XCTAssertEqual(people, [SafetyScreens.Option("p1", "Ana Ruiz (synthetic)")])
    }

    func testAFormStartsOnTodayForARequiredDayAndSendsBlanksAsNull() {
        let fields = [SafetyScreens.Field("on", "Day", .date, required: true),
                      SafetyScreens.Field("later", "Later", .date),
                      SafetyScreens.Field("note", "Note", value: "  hi  ")]
        let now = SafetyScreens.date(day: "2026-12-21") ?? Date()
        let v = SafetyScreens.values(fields, now: now)
        XCTAssertEqual(v["on"], "2026-12-21")
        XCTAssertEqual(v["later"], "")
        XCTAssertEqual(SafetyScreens.missing(fields, ["on": " "]), ["Day"])
        XCTAssertEqual(SafetyScreens.fieldsObject(fields, v), .object(["on": .string("2026-12-21"), "later": .null, "note": .string("hi")]))
        XCTAssertEqual(SafetyScreens.fieldsObject(fields, v, skip: ["note", "later"]), .object(["on": .string("2026-12-21")]))
    }

    func testDaysAndTimesRoundTrip() {
        let zone = TimeZone(identifier: "America/Chicago") ?? .current
        let d = SafetyScreens.date(day: "2027-01-14", in: zone)
        XCTAssertEqual(d.map { SafetyScreens.day($0, in: zone) }, "2027-01-14")
        let t = SafetyScreens.date(time: "14:05", in: zone)
        XCTAssertEqual(t.map { SafetyScreens.time($0, in: zone) }, "14:05")
        let stamp = SafetyScreens.date(timestamp: "2026-12-19T18:15:06.970234+00:00")
        XCTAssertNotNil(stamp)
        XCTAssertEqual(stamp.map { SafetyScreens.timestamp($0) }, "2026-12-19T18:15:06Z")
        XCTAssertEqual(SafetyScreens.monthWords("2026-12"), "December 2026")
        XCTAssertEqual(SafetyScreens.monthWords(""), "No due day")
    }

    // MARK: Calendar

    private var calendar: SafetyScreens.CalendarScreen {
        SafetyScreens.CalendarScreen(json: json(#"""
        {"year": "2026-27", "today": "2026-12-21", "can_manage": true, "can_complete_district": false,
         "items": [
          {"id": "i1", "title": "Fire drill (2 of 2)", "campus": "c1", "campus_name": "Founders High", "period": "Fall",
           "due_on": "2026-12-31", "state": "Due soon", "status": "Open", "owner": "p1", "owner_name": "Renee Castillo",
           "rule": {"code": "drill.fire", "label": "Fire drill", "asks": "Four a year.", "citation": "19 TAC 103.1209", "cite": "103.1209", "standing": "Rule"}},
          {"id": "i2", "title": "The plan is reviewed each year", "campus": null, "campus_name": "District", "period": "Year",
           "due_on": "2027-07-31", "state": "Open", "status": "Open", "owner": null, "owner_name": null},
          {"id": "i3", "title": "Maintenance checks", "campus": "c1", "campus_name": "Founders High", "period": "First half",
           "due_on": "2027-01-31", "state": "Open", "status": "Open"}]}
        """#))
    }

    func testTheCalendarGroupsDutiesByTheMonthTheyAreDue() {
        let c = calendar
        XCTAssertTrue(c.allowed)
        XCTAssertEqual(c.byMonth.map(\.month), ["December 2026", "January 2027", "July 2027"])
        XCTAssertEqual(c.items[0].rule?.source, "19 TAC 103.1209. Rule.", "a section already in the citation is not said twice")
        XCTAssertTrue(c.canComplete(c.items[0]), "a campus duty is marked done by anyone who sees it")
        XCTAssertFalse(c.canComplete(c.items[1]), "a district duty needs the district's own right")
    }

    func testMarkingADutyDoneNeedsWhatProvesIt() {
        let duty = calendar.items[0]
        XCTAssertNil(SafetyScreens.doneSteps(duty, ["done_on": "2026-12-20", "evidence": " "]))
        let steps = SafetyScreens.doneSteps(duty, ["done_on": "2026-12-20", "evidence": "Fire log, binder 2", "note": ""])
        XCTAssertEqual(steps?.first?.call, .ss_complete_item)
        XCTAssertEqual(args(steps), .object(["p_id": .string("i1"), "p_done_on": .string("2026-12-20"),
                                             "p_evidence": .string("Fire log, binder 2"), "p_note": .null]))
    }

    func testMovingADueDayNeedsAReasonAndKeepsTheOwner() {
        let duty = calendar.items[0]
        XCTAssertNil(SafetyScreens.changeDutySteps(duty, ["due_on": "2027-01-15", "status": "Open", "note": ""]))
        XCTAssertNil(SafetyScreens.changeDutySteps(duty, ["due_on": "2026-12-31", "status": "Not applicable"]))
        let steps = SafetyScreens.changeDutySteps(duty, ["due_on": "2027-01-15", "status": "Open", "note": "Fire marshal's visit"])
        XCTAssertEqual(steps?.first?.call, .ss_set_item)
        XCTAssertEqual(args(steps)?["p_fields"]?["owner"], .string("p1"))
        XCTAssertEqual(args(steps)?["p_fields"]?["due_on"], .string("2027-01-15"))
    }

    // MARK: Drills

    private var drills: SafetyScreens.DrillsScreen {
        SafetyScreens.DrillsScreen(json: json(#"""
        {"campus": "c1", "name": "Riverbend", "year": "2026-27", "today": "2026-12-21", "kinds": ["Secure", "Fire"],
         "followup_kinds": ["Building", "Training"], "can": {"record": true, "take_back": false},
         "asks": [{"kind": "Secure", "asked": 1, "held": 0, "overdue": 0,
                   "items": [{"title": "Secure drill", "status": "Open", "due_on": "2027-07-31", "planned": {"id": "d1", "day": "2026-12-28"}}]}],
         "drills": [{"id": "d1", "kind": "Secure", "status": "Planned", "planned_on": "2026-12-28", "led_by": "p9", "led_by_name": "Carmen Ruiz", "followups": []},
                    {"id": "d2", "kind": "Fire", "status": "Held", "day": "2026-11-11", "started_at": "14:00", "minutes": 6, "participants": 640,
                     "announced": false, "counted_for": "Fire drill (2 of 3)",
                     "followups": [{"id": "f1", "kind": "Training", "issue": "Hall monitors unsure", "open": true, "report": null}]}]}
        """#))
    }

    func testDrillsReadWhatIsAskedPlannedAndHeld() {
        let x = drills
        XCTAssertEqual(x.asks.first?.line, "0 of 1 held this year.")
        XCTAssertEqual(x.asks.first?.next, "Planned for Dec 28, 2026")
        XCTAssertEqual(x.planned.map(\.id), ["d1"])
        XCTAssertEqual(x.logged.first?.when, "Held Nov 11, 2026 at 14:00")
        XCTAssertEqual(x.logged.first?.followups.first?.open, true)
    }

    func testLoggingAPlannedDrillSendsCountsOnlyAndItsLeader() {
        let x = drills
        let planned = x.planned[0]
        XCTAssertFalse(SafetyScreens.logDrillFields(x, planned: planned).contains { $0.name == "kind" })
        XCTAssertNil(SafetyScreens.logDrillSteps(x, planned: planned, ["day": "2026-12-28", "minutes": "x", "announced": "Yes"]))
        let steps = SafetyScreens.logDrillSteps(x, planned: planned, ["day": "2026-12-28", "minutes": "7", "announced": "No",
                                                                      "accommodations_reviewed": "Yes", "accommodations_count": "4",
                                                                      "issue_kind": "Building", "issue": "Door 4 sticks", "issue_where": "Gym"])
        XCTAssertEqual(steps?.first?.call, .ss_log_drill)
        let a = args(steps)
        XCTAssertEqual(a?["p_id"], .string("d1"))
        XCTAssertEqual(a?["p_kind"], .string("Secure"))
        XCTAssertEqual(a?["p_fields"]?["announced"], .bool(false))
        XCTAssertEqual(a?["p_fields"]?["led_by"], .string("p9"))
        XCTAssertEqual(a?["p_fields"]?["issues"], .array([.object(["kind": .string("Building"), "issue": .string("Door 4 sticks"),
                                                                    "item": .string("Door 4 sticks"), "where": .string("Gym")])]))
        XCTAssertEqual(SafetyScreens.drillLogged(json(#"{"allowed": true, "counted": true}"#)), "Logged. It counts for this year's duty, which is now done.")
    }

    func testCancellingADrillNeedsAReason() {
        XCTAssertNil(SafetyScreens.reasonSteps(.ss_cancel_drill, id: "d1", ["r": "  "]))
        XCTAssertEqual(args(SafetyScreens.reasonSteps(.ss_cancel_drill, id: "d1", ["r": "Storm"])),
                       .object(["p_id": .string("d1"), "p_reason": .string("Storm")]))
        XCTAssertEqual(args(SafetyScreens.reasonSteps(.ss_close_followup, id: "f1", reasonKey: "p_note", ["r": "Retrained"])),
                       .object(["p_id": .string("f1"), "p_note": .string("Retrained")]))
    }

    // MARK: Plans and committee

    func testAPlanCarriesWhatItCoversAndAnAnnexItsParent() {
        let x = SafetyScreens.PlansScreen(json: json(#"""
        {"today": "2026-12-21", "can": {"district": true, "requests": true, "restricted": true},
         "covers": [{"key": "rail", "label": "Train derailment"}, {"key": "polling", "label": "Polling place"}],
         "plans": [{"id": "p1", "kind": "District plan", "title": "District plan", "campus": null, "status": "Adopted",
                    "covers": {"rail": true, "polling": null}, "can": {"manage": true}, "restricted_hidden": 1,
                    "annexes": [{"id": "a1", "kind": "Annex", "title": "Annex R", "parent": "p1", "status": "Draft", "restricted": true}]}]}
        """#))
        XCTAssertTrue(x.canAdd)
        XCTAssertEqual(x.restrictedHidden, 1)
        let plan = x.plans[0]
        let fields = SafetyScreens.planFields(x, campuses: [], plan: plan, parent: nil)
        XCTAssertEqual(fields.first { $0.name == "c_rail" }?.value, "Yes")
        XCTAssertEqual(fields.first { $0.name == "c_polling" }?.value, "")
        var v = SafetyScreens.values(fields)
        v["c_polling"] = "No"
        let a = args(SafetyScreens.planSteps(x, campuses: [], plan: plan, parent: nil, v))
        XCTAssertEqual(a?["p_campus"], .null, "the district plan names no campus")
        XCTAssertEqual(a?["p_fields"]?["covers"], .object(["rail": .string("Yes"), "polling": .string("No")]))
        let annex = SafetyScreens.planFields(x, campuses: [], plan: nil, parent: plan)
        XCTAssertTrue(annex.contains { $0.name == "restricted" })
        XCTAssertFalse(annex.contains { $0.name.hasPrefix("c_") })
        var av = SafetyScreens.values(annex)
        av["title"] = "Annex S"
        XCTAssertEqual(args(SafetyScreens.planSteps(x, campuses: [], plan: nil, parent: plan, av))?["p_fields"]?["parent"], .string("p1"))
    }

    func testTheAgendaReadsClosedItemsAsTheWebsiteDoes() {
        let items = SafetyScreens.agenda("Review of the district plan\nClosed: Audit results | Security matters\n\nOpen: Drill schedule")
        XCTAssertEqual(items, [
            .object(["title": .string("Review of the district plan"), "session": .string("Open")]),
            .object(["title": .string("Audit results"), "session": .string("Closed"), "closed_basis": .string("Security matters")]),
            .object(["title": .string("Drill schedule"), "session": .string("Open")]),
        ])
        let back = SafetyScreens.agendaText([SafetyScreens.AgendaItem(id: "1", title: "Audit results", session: "Closed", closedBasis: "Security matters", outcome: nil)])
        XCTAssertEqual(back, "Closed: Audit results | Security matters")
    }

    func testASeatLeftOutEndsAndAHolderKeptKeepsThePerson() {
        let c = SafetyScreens.CommitteeScreen(json: json(#"""
        {"today": "2026-12-21", "can": {"manage": true}, "seat_kinds": ["Board president", "Parent"],
         "seats": [{"id": "s1", "seat": "Board president", "holder": "Pat Lee", "person": "p1"}], "vacant": ["Parent"], "meetings": [], "terms": []}
        """#))
        XCTAssertEqual(SafetyScreens.seatRows(c).count, 4)
        var v = SafetyScreens.values(SafetyScreens.seatFields(c))
        v["h1"] = "Jo Kim"
        let seats = args(SafetyScreens.seatSteps(c, v))?["p_seats"]
        XCTAssertEqual(seats, .array([.object(["seat": .string("Board president"), "holder": .string("Pat Lee"), "person": .string("p1")]),
                                      .object(["seat": .string("Parent"), "holder": .string("Jo Kim"), "person": .null])]))
    }

    // MARK: Audits, findings, equipment

    func testAFindingSaysHowLongIsLeftAndItsSteps() {
        let x = SafetyScreens.FindingsScreen(json: json(#"""
        {"today": "2026-12-21", "can": {"work": true},
         "findings": [{"id": "f1", "area": "Access control", "summary": "A visitor reached a hallway", "campus_name": "Lakeview",
                       "audit_kind": "Intruder detection audit", "found_on": "2026-12-01", "due_on": "2027-01-30", "status": "Open",
                       "days_left": 40, "late": false, "state_finding": true,
                       "steps": {"staff_trained": "2026-12-13", "board_item": null}, "open_steps": ["Put it on a board agenda"],
                       "actions": [{"id": "a1", "what": "Retrain front office", "due_on": "2027-01-10", "done_on": null}]}]}
        """#))
        let f = x.findings[0]
        XCTAssertEqual(f.when, "40 days left")
        XCTAssertEqual(f.doneSteps.map(\.key), ["staff_trained"])
        XCTAssertEqual(SafetyScreens.stepWords("staff_trained"), "Staff trained")
        XCTAssertEqual(f.actions.first?.what, "Retrain front office")
        XCTAssertEqual(args(SafetyScreens.findingStepSteps(finding: "f1", ["step": "board_item", "on": "2026-12-21"])),
                       .object(["p_id": .string("f1"), "p_step": .string("board_item"), "p_on": .string("2026-12-21")]))
        XCTAssertNil(SafetyScreens.actionSteps(finding: "f1", ["what": ""]))
    }

    func testTheYearlyCertificationStaysOnTheWebsite() {
        XCTAssertTrue(SafetyScreens.certifyOnWebsite.contains("Open it on the website"))
        let a = SafetyScreens.AuditsScreen(json: json(#"""
        {"today": "2026-12-21", "can": {"manage": true, "work": true}, "kinds": ["Intruder detection audit"], "areas": ["Doors"],
         "audits": [{"id": "x1", "kind": "Intruder detection audit", "campus": "c1", "campus_name": "Lakeview", "report_on": "2026-12-01", "findings": []}],
         "certifications": [{"year": "2025-26", "certified_on": "2026-06-01", "certified_by": "Superintendent", "allotment_used_as_allowed": true}],
         "certified_this_year": false}
        """#))
        XCTAssertEqual(a.certifications.first?.certifiedBy, "Superintendent")
        XCTAssertEqual(a.audits.first?.on("report_on"), "2026-12-01")
        let fields = SafetyScreens.findingFields(a, campuses: [], people: [], audit: a.audits[0])
        XCTAssertEqual(fields.first { $0.name == "found_on" }?.value, "2026-12-01")
    }

    func testAFailedTestNeedsANote() {
        XCTAssertNil(SafetyScreens.testSteps(item: "e1", ["on": "2026-12-21", "passed": "No", "note": ""]))
        XCTAssertEqual(args(SafetyScreens.testSteps(item: "e1", ["on": "2026-12-21", "passed": "Yes"]))?["p_passed"], .bool(true))
        let e = SafetyScreens.EquipmentScreen(json: json(#"""
        {"today": "2026-12-21", "kinds": ["Radio"], "test_days": 90,
         "campuses": [{"campus": "c1", "name": "Founders", "can": {"test": true, "manage": true}, "classrooms": 3, "panic_alerts": 2, "items": []},
                      {"campus": "c2", "name": "Lakeview", "can": {"test": true, "manage": false}, "items": []}]}
        """#))
        XCTAssertEqual(e.manageable.map(\.value), ["c1"])
        let a = args(SafetyScreens.equipmentSteps(e, item: nil, ["campus": "c1", "kind": "Radio", "status": "In service"]))
        XCTAssertEqual(a?["p_campus"], .string("c1"))
        XCTAssertNil(a?["p_fields"]?["campus"], "the campus goes once, as its own argument")
    }

    // MARK: Threat teams, incidents, reunification

    func testTheProcessLogHoldsDaysOnlyAndAsksForTheNoticeFirst() {
        let notice = SafetyScreens.ThreatLog(json: json(#"{"needs_notice": "student", "says": "Acknowledge the student-record notice first."}"#))
        XCTAssertTrue(notice.needsNotice)
        XCTAssertFalse(notice.allowed)
        let x = SafetyScreens.ThreatLog(json: json(#"""
        {"today": "2026-12-21", "can_record": true, "step_days": 5, "says": "The case is in Sentinel.",
         "entries": [{"id": "b1", "opened_on": "2026-12-12", "sentinel_ref": "SAMPLE-1002", "closed_on": null, "late": 2, "open_steps": 4,
                      "steps": [{"step": "assessed_on", "label": "Assessment held", "needed": true, "done_on": null, "state": "Late"}]}]}
        """#))
        let e = x.entries[0]
        XCTAssertEqual(e.line, "Opened Dec 12, 2026. 4 steps open, 2 late.")
        XCTAssertNil(SafetyScreens.outcomeSteps(e, [:]))
        let steps = SafetyScreens.outcomeSteps(e, ["outcome": "Serious risk", "threat_to_campus": "Yes"])
        XCTAssertEqual(steps?.map(\.call), [.ss_threat_step, .ss_threat_step])
        XCTAssertEqual(args(steps, 0)?["p_step"], .string("threat_to_campus"))
        XCTAssertEqual(args(steps, 1)?["p_value"], .string("Serious risk"))
    }

    func testANoticeToFamiliesSaysWhoGetsItAndThatK12StackSendsNothing() {
        let x = SafetyScreens.IncidentsScreen(json: json(#"""
        {"today": "2026-12-21", "can": {"record": true, "send": false}, "kinds": ["Bomb threat"], "notice_kinds": ["Parent notice"],
         "incidents": [{"id": "i1", "kind": "Bomb threat", "what": "Phoned threat", "state": "Reports due", "campus": "c1", "campus_name": "Lakeview",
                        "occurred_at": "2026-12-19T18:15:06+00:00", "closed_on": null,
                        "notices": [{"id": "n1", "kind": "Parent notice", "drafted": true, "required": false, "done_at": null},
                                    {"id": "n2", "kind": "Law enforcement report", "required": true, "done_at": null}]}],
         "reunifications": []}
        """#))
        let i = x.incidents[0]
        XCTAssertFalse(x.canRecordNotice(i.notices[0], in: i), "a parent notice needs the right to send one")
        XCTAssertTrue(x.canRecordNotice(i.notices[1], in: i))
        let who = SafetyScreens.noticeWho(i.notices[0], campus: i.campusName)
        XCTAssertTrue(who.contains("families of Lakeview students"))
        XCTAssertTrue(who.contains("K12 Stack sends nothing"))
        XCTAssertEqual(args(SafetyScreens.noticeDoneSteps(i.notices[1], ["at": "2026-12-19T18:30:00Z", "how": "Called the police"])),
                       .object(["p_id": .string("n2"), "p_done_at": .string("2026-12-19T18:30:00Z"), "p_how": .string("Called the police")]))
        XCTAssertEqual(SafetyScreens.incidentLogged(json(#"{"allowed": true, "required": ["Law enforcement report"]}"#)),
                       "Logged. Required: Law enforcement report.")
    }

    func testAReleaseToSomeoneNotListedNeedsTheirNameAndAReason() {
        let r = SafetyScreens.Roster(json: json(#"""
        {"id": "r1", "site": "Church lot", "campus_name": "Riverbend", "released": 0, "ended_at": null, "can_release": true,
         "roster": [{"student": "s1", "name": "Sample Student", "grade": 3, "pickup_adults": ["Sample Parent"]}]}
        """#))
        XCTAssertEqual(r.students?.first?.grade, "3")
        XCTAssertFalse(r.ended)
        let s = r.students?.first ?? SafetyScreens.RosterStudent(id: "", name: "", grade: "", pickupAdults: [], releasedTo: nil, releasedAt: nil, releasedBy: nil)
        XCTAssertNil(SafetyScreens.releaseSteps(reunification: "r1", s, ["adult": SafetyScreens.someoneElse, "other": "Aunt", "id_checked": "Yes"]))
        XCTAssertNotNil(SafetyScreens.releaseSteps(reunification: "r1", s, ["adult": SafetyScreens.someoneElse, "other": "Aunt", "id_checked": "Yes", "reason": "Parent called"]))
        let a = args(SafetyScreens.releaseSteps(reunification: "r1", s, ["adult": "Sample Parent", "id_checked": "No"]))
        XCTAssertEqual(a?["p_released_to"], .string("Sample Parent"))
        XCTAssertEqual(a?["p_id_checked"], .bool(false), "the server refuses a release without the identification checked")
        let held = SafetyScreens.Roster(json: json(#"""
        {"id": "r1", "site": "Lot", "can_release": true, "roster": [{"student": "s1", "name": "Sample Student", "grade": 3, "pickup_adults": [],
         "pickup_ask_first": ["Sample Aunt"], "pickup_not_allowed": ["Sample Parent"]}]}
        """#)).students?.first
        XCTAssertEqual(held?.notAllowed, ["Sample Parent"])
        if let held {
            XCTAssertNil(SafetyScreens.releaseSteps(reunification: "r1", held, ["adult": "Sample Aunt", "id_checked": "Yes"]), "the office clears it first")
            XCTAssertNotNil(SafetyScreens.releaseSteps(reunification: "r1", held, ["adult": "Sample Aunt", "id_checked": "Yes", "reason": "Cleared by the principal"]))
        }
        let closed = SafetyScreens.Roster(json: json(#"{"id": "r1", "site": "Lot", "roster": null, "share_says": "The roster share is off."}"#))
        XCTAssertNil(closed.students)
        XCTAssertEqual(closed.says, "The roster share is off.")
    }

    // MARK: Evidence and reports

    func testAnyReportReadsAsSectionsAPersonReadsDown() {
        let body = json(#"""
        {"doors": {"weeks": 21, "missed": 13, "inspected": 8},
         "drills": [{"kind": "Secure", "held": 0, "asked": 1}, {"kind": "Fire", "held": 2, "asked": 4}],
         "duties": [{"topic": "Plans", "tally": {"due": 2}, "lines": [{"title": "The plan is reviewed each year", "state": "Due", "due_on": "2027-07-31"}]}],
         "tags": ["a", "b"]}
        """#)
        let sections = SafetyScreens.reportSections(body)
        XCTAssertEqual(sections.map(\.title), ["Doors", "Drills", "Duties: Plans", "Tags"])
        XCTAssertEqual(sections[0].lines.map(\.label), ["Inspected", "Missed", "Weeks"])
        XCTAssertEqual(sections[1].lines.first, SafetyScreens.ReportLine(label: "Secure", value: "Asked: 1. Held: 0"))
        XCTAssertEqual(sections[2].lines.last?.value, "Due on: Jul 31, 2027. State: Due")
        XCTAssertEqual(sections[3].lines.first?.value, "a, b")
        XCTAssertEqual(SafetyScreens.humanize("open_deficiencies"), "Open deficiencies")
    }

    func testFilingAPaperNeedsADutyOrATopicAndIsConfidentialByDefault() {
        let b = SafetyScreens.Binder(json: json(#"""
        {"today": "2026-12-21", "campus_name": "District", "can_file": true, "topics": ["Plans"],
         "duties": [{"code": "plan.review", "label": "The plan is reviewed", "topic": "Plans"}], "lines": []}
        """#))
        XCTAssertEqual(b.duties.first?.label, "Plans: The plan is reviewed")
        var v = SafetyScreens.values(SafetyScreens.fileFields(b))
        v["title"] = "Committee minutes"
        XCTAssertNil(SafetyScreens.fileSteps(b, campus: nil, v))
        v["requirement"] = "plan.review"
        let a = args(SafetyScreens.fileSteps(b, campus: nil, v))
        XCTAssertEqual(a?["p_fields"]?["confidential"], .bool(true))
        XCTAssertEqual(a?["p_fields"]?["document"], .null)
        XCTAssertEqual(a?["p_campus"], .null)
    }
}
