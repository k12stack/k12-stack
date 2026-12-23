import Foundation
import XCTest
@testable import K12StackCore

/// Start your district (0500, 0540 to 0545): what the phone reads and sends. Every name here is made up.
final class SetupDistrictTests: XCTestCase {
    private let board = """
    {"allowed": true, "lead": true, "district": "Sample ISD (practice)", "practice": true, "expires_at": "2026-12-30T03:33:38-06:00", "people": 0,
     "stacks": [{"app": "facility_rentals", "name": "Facility Rental Stack", "want": "Rent our gyms, fields and rooms to groups", "win": "A youth league asks for the main gym.", "opened_at": null,
       "items": [{"kind": "places", "title": "Schools and buildings", "need": "needs", "why": "Everything else points to one.", "who": "System Architect", "have": 4, "state": "To do", "assigned_to": null, "mine": null, "due": null, "note": null},
                 {"kind": "venues", "title": "Rental venues", "need": "needs", "why": "The spaces.", "who": "Facility Rentals (Manager+)", "have": 0, "state": "To do", "assigned_to": "Lee Park", "mine": true, "due": "2027-01-08", "note": "The gyms first"},
                 {"kind": "blackouts", "title": "Blocked days", "need": "better", "why": "Testing days.", "who": "", "have": 0, "state": "Skipped"}],
       "choices": [{"key": "rental_min_notice_days", "label": "Notice required (days)", "now": 7, "type": "number", "options": null, "owner": "department:rentals", "recommend": 7, "say": "Ask for a week's notice.", "source": "District practice", "decided": false, "by": null},
                   {"key": "rental_layout_rates", "label": "Setup fees", "now": {"table": 3, "chair": 1}, "type": "object", "options": null, "recommend": {"table": 3, "chair": 0.5}, "say": "Start with these.", "source": "", "decided": true, "by": "Ana Ruiz"},
                   {"key": "rental_revenue_account", "label": "Account", "now": null, "type": "text", "options": null, "recommend": null, "say": "Leave it empty.", "source": ""}],
       "edges": [{"when": "A booking is approved.", "needs": "Work Order Stack", "on": false, "out": "Event setup list", "back": "Setup status"}]}],
     "off": [{"app": "projects", "name": "Project Management Stack", "want": "Track bond projects", "was_on": true}],
     "helpers": [{"id": "p1", "name": "Lee Park", "title": "Rental coordinator"}]}
    """

    func testTheBoardSaysWhatIsNeededWhoHasItAndWhatIsThere() throws {
        let found = SetupBoard(json: json(board))
        XCTAssertTrue(found.allowed && found.lead && found.practice)
        let stack = try XCTUnwrap(found.stack("facility_rentals"))
        XCTAssertEqual(stack.items(.needs).map(\.title), ["Schools and buildings", "Rental venues"])
        XCTAssertEqual(stack.missing.map(\.kind), ["venues"])
        XCTAssertTrue(stack.items[1].mine)
        XCTAssertFalse(stack.items[0].mine)
        XCTAssertTrue(stack.items[2].skipped)
        XCTAssertFalse(stack.opened)
        XCTAssertEqual(stack.edges.first?.on, false)
        XCTAssertEqual(found.off.first?.wasOn, true)
        XCTAssertEqual(found.helpers.first?.name, "Lee Park")
    }

    func testAChoiceShowsWhatWeSuggestAndWhetherTheDistrictHasIt() throws {
        let choices = try XCTUnwrap(SetupBoard(json: json(board)).stacks.first).choices
        XCTAssertTrue(choices[0].agrees)
        XCTAssertEqual(choices[0].suggested, "7")
        XCTAssertFalse(choices[0].decided)
        XCTAssertFalse(choices[1].agrees)
        XCTAssertEqual(choices[1].suggested, "chair 0.5, table 3")
        XCTAssertEqual(choices[1].by, "Ana Ruiz")
        XCTAssertNil(choices[2].suggested, "only the district can say")
    }

    func testSomeoneElseIsToldWhy() {
        let found = SetupBoard(json: json(#"{"allowed": false, "reason": "Setup is for the System Architect."}"#))
        XCTAssertFalse(found.allowed)
        XCTAssertEqual(found.reason, "Setup is for the System Architect.")
        XCTAssertTrue(found.stacks.isEmpty)
    }

    func testWhatTheBoardSends() throws {
        let item = try XCTUnwrap(SetupBoard(json: json(board)).stacks.first?.items.first)
        XCTAssertEqual(SetupBoard.taskArgs(item, state: "Skipped"),
                       json(#"{"p_app": "facility_rentals", "p_kind": "places", "p_state": "Skipped", "p_person": null, "p_due": null, "p_note": null}"#))
        XCTAssertEqual(SetupBoard.taskArgs(item, person: "p1", due: "2027-01-08", note: " Please ")["p_note"], .string("Please"))
        XCTAssertEqual(SetupBoard.offArgs("projects", why: "  ", check: true), json(#"{"p_app": "projects", "p_why": null, "p_check": true}"#))
        let off = SetupOff(json: json(#"{"allowed": true, "check": true, "name": "Human Resource Stack", "people": 2, "say": "Its screens close for everyone.", "handed_over": ["Employee: Leave taken"]}"#))
        XCTAssertNil(off.refusal)
        XCTAssertEqual(off.handedOver, ["Employee: Leave taken"])
    }

    func testAPracticeDistrictNeedsANameAndSomethingToDo() {
        XCTAssertEqual(SetupWant.all.count, 17)
        XCTAssertEqual(Set(SetupWant.all.map(\.app)), Set(AppArea.stackNames.keys))
        XCTAssertNil(SetupWant.startArgs(name: "Sample ISD", apps: []))
        XCTAssertNil(SetupWant.startArgs(name: " A ", apps: ["hr"]))
        XCTAssertEqual(SetupWant.startArgs(name: " Sample ISD ", apps: ["hr", "work_orders"]),
                       json(#"{"p_name": "Sample ISD", "p_stacks": ["work_orders", "hr"]}"#))
    }

    func testAnEmptyScreenSaysWhatToLoad() {
        XCTAssertNil(SetupHint(json: .null))
        let hint = SetupHint(json: json(#"{"say": "No parts on the shelf yet.", "kind": "inventory", "title": "Parts on hand", "can_load": true}"#))
        XCTAssertEqual(hint?.title, "Parts on hand")
        XCTAssertEqual(hint?.canLoad, true)
    }

    func testALoadSaysWhetherItCanBeTakenBack() {
        let loads = RecentLoad.list(json(#"""
        [{"id": "b1", "kind": "venues", "title": "Rental venues", "file": "rooms.xlsx", "rows": 12, "at": "2026-12-23T03:33:38-06:00", "by": "Ana Ruiz", "why_not": null, "undone_at": null},
         {"id": "b2", "kind": "pay_rates", "title": "Pay rates", "file": "pay.csv", "rows": 3, "at": "2026-12-22T03:33:38-06:00", "by": "Ana Ruiz", "why_not": "It is money or pay.", "undone_at": null}]
        """#))
        XCTAssertNil(loads[0].whyNot)
        XCTAssertEqual(loads[1].whyNot, "It is money or pay.")
        XCTAssertEqual(loads[0].undoArgs(go: false), json(#"{"p_batch": "b1", "p_do": false}"#))
    }

    func testAListThatNamesPeopleSaysSoAndLeavesAsASafeSheet() throws {
        let lists = ExportList.list(json(#"""
        [{"feed": "staff", "app": "core", "title": "Staff list", "private": {"name": "who", "email": "contact"}},
         {"feed": "parts_to_buy", "app": "work_orders", "title": "Parts to buy", "private": {}}]
        """#))
        XCTAssertTrue(lists[0].namesPeople)
        XCTAssertFalse(lists[1].namesPeople)
        XCTAssertEqual(lists[1].fileName(day: "2026-12-23"), "parts-to-buy-2026-12-23.csv")
        XCTAssertEqual(lists[0].args(withPeople: false, reason: " ")["p_reason"], .null)
        let csv = ExportList.csv((json(#"[{"cost": 12.5, "number": 3, "title": "=SUM(A1)", "tags": ["a", "b"]}, {"number": 4, "title": "Leak, room 4", "cost": -2}]"#)).array ?? [])
        XCTAssertEqual(csv, "number,title,cost,tags\n3,'=SUM(A1),12.5,a; b\n4,\"Leak, room 4\",-2,\n")
    }

    func testWorkForAnotherProgramIsASheetWithOurNumberFirst() throws {
        let items = try XCTUnwrap(HandOver.list(json(#"""
        {"allowed": true, "items": [{"id": 104, "number": "K12-104", "what": "Booking approved", "to": "Work Order Stack", "to_app": "work_orders",
          "details": {"venue": "Main gym", "attendance": 80}, "at": "2026-12-23T03:33:38-06:00", "status": "To send", "their_reference": null, "their_status": null, "answered_on": null, "note": null, "back_on": false}]}
        """#)))
        XCTAssertEqual(HandOver.csv(items), "Number,What,For,Day,Attendance,Venue\nK12-104,Booking approved,Work Order Stack,2026-12-23,80,Main gym\n")
        XCTAssertEqual(HandOver.markArgs([104], status: "Sent"), json(#"{"p_ids": [104], "p_status": "Sent"}"#))
        XCTAssertEqual(items[0].answerArgs(reference: "WO-55121", status: "", on: "2027-01-12", note: ""),
                       json(#"{"p_number": "K12-104", "p_reference": "WO-55121", "p_status": null, "p_on": "2027-01-12", "p_note": null}"#))
        XCTAssertNil(HandOver.list(json(#"{"allowed": false, "reason": "This list is for the office that does this work."}"#)))
    }

    func testTheAPIShowsAPersonOnlyWhatConcernsThem() {
        let nobody = APIScreen(json: json(#"{"keys": [], "mine": null, "real": true, "staff": null, "people": null, "stacks": [], "allowed": true, "architect": false, "people_on": false, "district_on": false}"#))
        XCTAssertFalse(nobody.concernsMe)
        let head = APIScreen(json: json(#"""
        {"allowed": true, "architect": false, "real": true, "district_on": true, "people_on": true, "mine": {"mode": "read", "ends_on": "2027-06-30"},
         "stacks": [{"app": "work_orders", "name": "Work Order Stack", "mode": "read", "lists": [{"list": "assets", "title": "Buildings and equipment", "api": "yes", "private": {}}], "sheets": ["Work orders"]}],
         "keys": [{"id": "k1", "name": "Dashboard", "last4": "9f3c", "mine": false, "district": true, "person": null, "ends_on": "2027-06-30", "cancelled_at": null, "last_used_at": null, "today": 4,
                   "stacks": [{"app": "work_orders", "name": "Work Order Stack", "mode": "read", "lists": null, "agreed_by": null, "agreed_at": null, "declined_at": null, "asks_me": true}], "private": []}]}
        """#))
        XCTAssertTrue(head.concernsMe)
        XCTAssertEqual(head.waitingOnMe, 1)
        XCTAssertEqual(head.myMode, .read)
        XCTAssertEqual(head.stacks.first?.lists.first?.yes, true)
        XCTAssertEqual(APIScreen.keyArgs(name: " Dashboard ", mine: true, stacks: [("work_orders", .read)], endsOn: "2027-06-30"),
                       json(#"{"p_name": "Dashboard", "p_mine": true, "p_stacks": [{"app": "work_orders", "mode": "read"}], "p_ends_on": "2027-06-30"}"#))
        XCTAssertEqual(APIScreen.stackArgs("hr", nil), json(#"{"p_app": "hr", "p_mode": null}"#))
    }

    func testAKeysCallsSayWhatWasAskedForAndNotWhatWasInIt() {
        let calls = APICall.list(json(#"[{"at": "2026-12-23T03:33:38-06:00", "way": "read", "what": "Buildings and equipment", "rows": 40, "outcome": "Allowed", "private": []}]"#))
        XCTAssertEqual(calls.first?.rows, 40)
        XCTAssertEqual(calls.first?.what, "Buildings and equipment")
    }

    func testTheCFO() throws {
        let waiting = SetupBoard(json: json(#"{"allowed": true, "lead": true, "stacks": [], "cfo": {"name": null, "waits": true}}"#))
        XCTAssertEqual(waiting.cfo, SetupBoard.CFO(name: nil, waits: true))
        XCTAssertNil(SetupBoard(json: json(#"{"allowed": true, "stacks": [], "cfo": null}"#)).cfo, "A district that was here before names its chiefs on the org chart")
        XCTAssertNil(SetupBoard.cfoArgs(.new, name: "Rae Ortiz", email: "rae"))
        XCTAssertNil(SetupBoard.cfoArgs(.staff))
        XCTAssertEqual(SetupBoard.cfoArgs(.new, name: " Rae Ortiz ", email: "rae@one.example"), json(#"{"p_name": "Rae Ortiz", "p_email": "rae@one.example"}"#))
        XCTAssertEqual(SetupBoard.cfoArgs(.staff, person: "p1"), json(#"{"p_person": "p1"}"#))
        XCTAssertEqual(SetupBoard.cfoArgs(.me), json(#"{"p_me": true}"#))
    }
}
