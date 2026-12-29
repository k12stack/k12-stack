import XCTest
@testable import K12StackCore

/// Closing out a rental and the district's own energy numbers (0373), transfers and teams (0374): what the server's answers
/// become on the phone, and the arguments each form sends.
final class CloseoutsTransfersTeamsTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func step(_ form: HRScreens.Form, _ values: [String: String]) -> SafetyScreens.Step? {
        var all = SafetyScreens.values(form.fields)
        for (k, v) in values { all[k] = v }
        return form.calls(all)?.first
    }

    // MARK: Rentals

    func testAnEventThatIsOverIsClosedOutWithWhatItCameTo() {
        let c = RentalsScreens.Closeouts(json: json(#"""
        {"allowed": true, "can_close": true, "conditions": ["Good", "Needs cleaning", "Damaged"],
         "waiting": [{"id": "RES-5015", "event": "Soccer awards night", "org": "o1", "org_name": "Demo Soccer Club", "org_status": "Verified", "rate_class": "Nonprofit",
                      "venue": "v1", "venue_name": "Main gym", "campus": "Riverbend Elementary", "capacity": 300, "attendance": 90, "layout": "As is", "series": false,
                      "slot": {"when": "Sun, Dec 20, 6:00 PM to 8:00 PM", "hours": 2}, "total": 320, "deposit": 100, "rent": 100, "custodial": 120, "waived": 0, "max_waive": 220,
                      "balance": 0, "paid": 320, "status": "Approved", "past": true,
                      "sum": {"fees": 220, "back": 100, "owed": 0, "paid": 320, "deposit": 100, "final_amount": 220, "extra_hour_rate": 90}}],
         "closed": [],
         "cancelled": [{"id": "RES-5020", "event": "Choir night", "org": "o1", "org_name": "Demo Choir", "org_status": "Verified", "rate_class": "Nonprofit",
                      "venue": "v1", "venue_name": "Main gym", "campus": "Riverbend Elementary", "capacity": 300, "attendance": 90, "layout": "As is", "series": false,
                      "slot": {"when": "Sun, Dec 20, 6:00 PM to 8:00 PM", "hours": 2}, "total": 320, "deposit": 100, "rent": 100, "custodial": 120, "waived": 0, "max_waive": 220,
                      "balance": 0, "paid": 320, "status": "Cancelled", "past": true, "kept": null, "why": "Moved online", "can_propose": true,
                      "sum": {"fees": 220, "back": 100, "owed": 0, "paid": 320, "deposit": 100, "final_amount": 220, "extra_hour_rate": 90}}]}
        """#))
        XCTAssertEqual(c.cancelled.first?.cancelledWords, "Nobody has decided what goes back")
        if let gone = c.cancelled.first {
            let back = step(RentalsScreens.goesBackForm(gone), ["amount": "250", "why": "Less the custodian"])
            XCTAssertEqual(back?.call, .propose_cancel_refund)
            XCTAssertEqual(back?.args["p_amount"]?.number, 250)
        }
        XCTAssertTrue(c.allowed && c.canClose)
        XCTAssertEqual(c.headline, "1 event is over and not closed out.")
        XCTAssertEqual(c.waiting.first?.outcomeWords, "$100.00 back")
        XCTAssertNil(c.waiting.first?.refundWords)
        guard let event = c.waiting.first else { return XCTFail("the event does not read") }
        let form = RentalsScreens.closeoutForm(event, conditions: c.conditions)
        let sent = step(form, ["condition": "Damaged", "hours": "0.5", "damage": "25", "note": "Scuffed floor"])
        XCTAssertEqual(sent?.call, .close_out_rental)
        XCTAssertEqual(sent?.args["p_id"]?.string, "RES-5015")
        XCTAssertEqual(sent?.args["p_extra_hours"]?.number, 0.5)
        XCTAssertEqual(sent?.args["p_damage"]?.number, 25)
        XCTAssertEqual(RentalsScreens.closedWords(json(#"{"allowed": true, "back": 30, "owed": 0}"#)), "Closed out. $30.00 back to the renter waits for Finance.")
        XCTAssertEqual(RentalsScreens.closedWords(json(#"{"allowed": true, "back": 0, "owed": 45}"#)), "Closed out. $45.00 is still owed.")
    }

    // MARK: Energy

    func testRealNumbersAreCountedApartFromSimulatedOnes() {
        let s = EnergyScreens.Sources(json: json(#"""
        {"allowed": true, "demo": false, "accounts": 1, "meters": 2, "meters_read": 0, "bills": 3, "sample_meters": 0, "sample_bills": 0, "last_reading": null, "last_bill": "2026-11-30",
         "can_enter": true, "next": "Load the meters' interval readings.", "meter_list": [{"number": "M-1", "name": "Main", "unit": "kWh", "sample": false}],
         "account_list": [{"number": "E-1", "provider": "Gulf Coast Electric"}]}
        """#))
        XCTAssertEqual(s?.headline, "Load the meters' interval readings.")
        XCTAssertEqual(s?.meterPicks.first?.label, "M-1, Main")
        guard let s else { return XCTFail("the answer does not read") }
        let bill = step(EnergyScreens.billForm(s, today: "2026-12-23"), ["account": "E-1", "amount": "1,250.50", "usage": "900", "estimated": "Yes"])
        XCTAssertEqual(bill?.call, .enter_utility_bill)
        XCTAssertEqual(bill?.args["p_amount"]?.number, 1250.5)
        XCTAssertEqual(bill?.args["p_estimated_read"]?.bool, true)
        let reading = step(EnergyScreens.readingForm(s), ["meter": "M-1", "at": "2026-12-22T14:00:00Z", "value": "182.5"])
        XCTAssertEqual(reading?.call, .load_meter_readings)
        XCTAssertEqual(reading?.args["p_rows"]?.array?.first?["value"]?.string, "182.5")
        XCTAssertNil(EnergyScreens.Sources(json: .null))
    }

    // MARK: Transfers

    func testATransferIsDecidedWithAReasonAndMovesNobodyByItself() {
        let t = StudentRecordsScreens.TransfersScreen(json: json(#"""
        {"allowed": true, "can_manage": true, "open": true, "rules_written": true, "years": [{"id": "y1", "name": "2027-28"}],
         "campuses": [{"id": "c1", "name": "Riverbend", "mine": true}, {"id": "c2", "name": "Cypress Creek", "mine": false}], "students": [],
         "seats": [{"campus": "c2", "campus_name": "Cypress Creek", "year_name": "2027-28", "grade": "3", "seats": 4, "taken": 1, "left": 3}],
         "requests": [{"id": "t1", "student": "Kira Nguyen", "grade": "3", "from": "Riverbend", "to": "Cypress Creek", "year": "2027-28", "by_family": true, "status": "Asked",
                       "room": {"seats": 4, "taken": 1, "left": 3}, "can_decide": true, "can_answer": false}]}
        """#))
        XCTAssertEqual(t.nextWords, "1 request waits for a decision.")
        XCTAssertEqual(t.mine.map(\.value), ["c1"])
        XCTAssertEqual(t.seats.first?.room.words, "3 of 4 seats left")
        guard let r = t.requests.first else { return XCTFail("the request does not read") }
        XCTAssertEqual(r.move, "Riverbend to Cypress Creek")
        XCTAssertNil(step(StudentRecordsScreens.decideTransferForm(r, today: "2026-12-23"), ["approve": "yes"]), "a decision needs its reason")
        let no = step(StudentRecordsScreens.decideTransferForm(r, today: "2026-12-23"), ["approve": "no", "why": "No seats.", "starts": "2027-08-12"])
        XCTAssertEqual(no?.args["p_approve"]?.bool, false)
        XCTAssertEqual(no?.args["p_starts"]?.isNull, true)
        XCTAssertEqual(StudentRecordsScreens.Room(json: json(#"{"seats": null, "taken": 0, "left": null}"#)).words, "No seats entered")
    }

    func testARefusedTransferShowsNoReason() {
        let d = StudentRecordsScreens.TransferDetail(json: json(#"{"allowed": false, "reason": "Reading a family's reason is for whoever decides."}"#))
        XCTAssertFalse(d.allowed)
        XCTAssertEqual(d.why, "")
        XCTAssertEqual(d.refused, "Reading a family's reason is for whoever decides.")
    }

    // MARK: Athletics

    func testATeamIsRenamedOrClosedAndAFormIsRetired() {
        let a = StudentRecordsScreens.AthleticsScreen(json: json(#"""
        {"allowed": true, "can_manage": true, "physical_days": 365, "campuses": [], "years": [],
         "forms": [{"key": "travel_card", "label": "Travel card", "days": 0, "active": true}, {"key": "old", "label": "Old form", "days": 30, "active": false}],
         "teams": [{"id": "t1", "name": "Runing club", "sport": "Running", "campus": "Riverbend", "campus_id": "c1", "year": "2026-27", "year_id": "y1", "status": "Active", "season_on": "2027-02-01", "coaches": [], "players": 3, "ready": 1}]}
        """#))
        guard let team = a.teams.first, let form = a.forms.first else { return XCTFail("the screen does not read") }
        let closed = step(StudentRecordsScreens.changeTeamForm(team), ["sport": "Running", "name": "Running club", "status": "Closed", "season": ""])
        XCTAssertEqual(closed?.call, .save_athletic_team)
        XCTAssertEqual(closed?.args["p_id"]?.string, "t1")
        XCTAssertEqual(closed?.args["p_campus"]?.string, "c1")
        XCTAssertEqual(closed?.args["p_year"]?.string, "y1")
        XCTAssertEqual(closed?.args["p_status"]?.string, "Closed")
        XCTAssertEqual(closed?.args["p_season"]?.string, "", "a day left empty is taken off the team")
        XCTAssertEqual(team.seasonOn, "2027-02-01")
        XCTAssertTrue(team.line.contains("season starts"))
        let moved = step(StudentRecordsScreens.changeTeamForm(team), ["sport": "Running", "name": "Running club", "status": "Active", "season": "2027-02-08"])
        XCTAssertEqual(moved?.args["p_season"]?.string, "2027-02-08")
        XCTAssertEqual(a.forms.map(\.line), ["No end set", "Counts for 30 days · no longer asked for"])
        let retired = step(StudentRecordsScreens.changeAthleticForm(form), ["label": "Travel card", "days": "0", "active": "No longer"])
        XCTAssertEqual(retired?.args["p_key"]?.string, "travel_card")
        XCTAssertEqual(retired?.args["p_active"]?.bool, false)
    }

    func testACoachSeesAChecklistWithoutDatesOrGrades() {
        let t = StudentRecordsScreens.TeamScreen(json: json(#"""
        {"allowed": true, "id": "t1", "name": "Running club", "sport": "Running", "campus": "Riverbend", "year": "2026-27", "can_manage": false, "coaches": [{"id": "p1", "name": "Demo Teacher"}],
         "roster": [{"id": "r1", "student": "s1", "name": "Abel Meyer", "grade": "3", "grades": "Yes", "ready": false,
                     "items": [{"item": "physical", "label": "Physical", "state": "Expired"}, {"item": "parent_permission", "label": "Parent permission", "state": "On file"}]}],
         "staff": [], "students": []}
        """#))
        XCTAssertEqual(t.nextWords, "1 checklist is not complete.")
        XCTAssertEqual(t.players.first?.items.first?.words, "Physical: expired")
        XCTAssertEqual(t.players.first?.passingWords, "Passing every class: yes")
        guard let p = t.players.first, let i = p.items.first else { return XCTFail("the roster does not read") }
        let on = step(StudentRecordsScreens.recordItemForm(p, i, today: "2026-12-23"), [:])
        XCTAssertEqual(on?.call, .record_athletic_item)
        XCTAssertEqual(on?.args["p_dated"]?.string, "2026-12-23")
        XCTAssertEqual(step(StudentRecordsScreens.clearItemForm(p, i), [:])?.args["p_dated"]?.isNull, true)
    }
}
