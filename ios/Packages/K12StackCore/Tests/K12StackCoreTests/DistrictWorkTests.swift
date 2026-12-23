import Foundation
import XCTest
@testable import K12StackCore

/// Work orders for a whole district (0360) and the building registers (0361), in the shapes the server answers.
final class DistrictWorkTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    static let job = """
    {"allowed": true, "id": "WO-1072", "title": "Smell of gas by the kitchen door", "status": "On hold", "priority": "Emergency",
     "place": "Riverbend Elementary", "room": "Kitchen", "note": "", "detail": "Stronger near the outside door.",
     "assignee": "Demo HVAC Technician", "waiting_on": "A part", "waits": ["A part", "A vendor"], "scheduled_for": null,
     "asked_by_me": false, "may_reply": true, "may_plan": true, "may_reopen": false, "reopen_until": null,
     "updates": [
       {"id": "u1", "at": "2026-12-23T05:07:06+00:00", "by": "Demo Maintenance Director", "kind": "Step", "mine": false, "body": "Assigned to Demo HVAC Technician"},
       {"id": "u2", "at": "2026-12-23T05:08:06+00:00", "by": "Demo Teacher", "kind": "Message", "mine": false, "body": "The kitchen is empty."},
       {"id": "u3", "at": "2026-12-23T05:09:06+00:00", "by": "Demo Teacher", "kind": "Reopened", "mine": false, "body": "It is back."}],
     "costs": {"labor": 57.5, "parts": 12, "vendor": 0, "total": 69.5, "minutes": 105, "unpriced_minutes": 30},
     "labor_about": "Hours here show what the job cost.",
     "labor": [
       {"id": "l1", "person": "Demo HVAC Technician", "worked_on": "2026-12-22", "minutes": 75, "rate": 46, "rate_from": "HVAC", "cost": 57.5, "note": "", "may_remove": true},
       {"id": "l2", "person": "Demo Custodial Supervisor", "worked_on": "2026-12-22", "minutes": 30, "rate": null, "rate_from": "", "cost": null, "note": "", "may_remove": false}],
     "may_log": true, "may_log_others": false, "team": [], "trades": [],
     "stock": [{"item": "P-FILTER", "mine": true, "name": "HVAC filter 20x25x2", "place": "Truck 7", "on_hand": 12, "place_key": "TRUCK-7"}],
     "vendor_jobs": [{"id": "v1", "po": null, "contract": "K-ELEC-3", "vendor": "Brightline Electrical", "what": "Replace the panel", "status": "Sent",
       "sheet": "Work order WO-1072", "may_close": true, "invoices": [],
       "unmatched": [{"id": "i1", "invoice": "AP-7102", "invoice_no": "INV-88", "amount": 640.5}]}],
     "may_send_vendor": true,
     "vendor_choices": {"orders": [{"po": "PO-2304", "vendor": "Coastal HVAC Supply", "amount": 41000}],
       "contracts": [{"key": "K-ELEC-3", "vendor": "Brightline Electrical", "what": "Electrical repair"}]},
     "building_notes": [{"kind": "Pest treatment", "words": "Keep out of Kitchen storeroom."}]}
    """

    func testAWorkOrderIsReadWithEverythingOnIt() throws {
        let job = DistrictWork.Job(json: json(Self.job))
        XCTAssertTrue(job.allowed)
        XCTAssertEqual(job.stateWords, "On hold, waiting on a part")
        XCTAssertEqual(job.updates.map(\.headline), ["Assigned to Demo HVAC Technician", "Demo Teacher", "Demo Teacher reopened it"])
        XCTAssertNil(job.updates[0].words)
        XCTAssertEqual(job.updates[1].words, "The kitchen is empty.")
        XCTAssertEqual(job.buildingNotes, ["Keep out of Kitchen storeroom."])
        XCTAssertEqual(job.costs?.total, 69.5)
        XCTAssertEqual(job.costs?.unpricedMinutes, 30)
        XCTAssertEqual(job.labor.map(\.costWords), ["1 h 15 min at $46.00, HVAC: $57.50", "30 min, no rate set yet"])
        XCTAssertEqual(job.stock.first?.words, "HVAC filter 20x25x2: Truck 7, 12 on hand")
        XCTAssertEqual(job.vendorJobs.first?.under, "Contract K-ELEC-3")
        XCTAssertEqual(job.vendorJobs.first?.unmatched.first?.number, "INV-88")
        XCTAssertEqual(job.vendorChoices.map(\.words), ["PO-2304: Coastal HVAC Supply, $41,000", "Contract K-ELEC-3: Brightline Electrical, Electrical repair"])
    }

    func testAPersonWhoOnlyAskedSeesNoCostOrLabor() {
        let job = DistrictWork.Job(json: json("""
        {"allowed": true, "id": "WO-1073", "title": "Ceiling fan rattles", "status": "Completed", "place": "Riverbend Elementary",
         "asked_by_me": true, "may_reply": true, "may_reopen": true, "reopen_until": "2027-01-06T05:07:06+00:00", "updates": []}
        """))
        XCTAssertNil(job.costs)
        XCTAssertTrue(job.labor.isEmpty)
        XCTAssertFalse(job.mayLog)
        XCTAssertTrue(job.mayReopen)
        XCTAssertEqual(job.stateWords, "Completed")
    }

    func testARefusalIsShownInTheServersWords() {
        let no = DistrictWork.outcome(json(#"{"allowed": false, "reason": "It is past the 14 days."}"#), said: "Open again.")
        XCTAssertFalse(no.ok)
        XCTAssertEqual(no.words, "It is past the 14 days.")
        let yes = DistrictWork.outcome(json(#"{"allowed": true}"#), said: "Open again.")
        XCTAssertTrue(yes.ok)
        XCTAssertEqual(yes.words, "Open again.")
    }

    func testNothingIsSentUntilItIsFilledIn() throws {
        XCTAssertNil(DistrictWork.replyArgs("WO-1", "  "))
        XCTAssertNil(DistrictWork.reopenArgs("WO-1", "no"))
        XCTAssertNil(DistrictWork.planArgs("WO-1", at: nil, waitingOn: ""))
        XCTAssertNil(DistrictWork.laborArgs("WO-1", minutes: 0, day: Date(), person: nil, note: "", ref: "r"))
        XCTAssertNil(DistrictWork.saveViewArgs(" ", DistrictWork.Filter()))
        let plan = try XCTUnwrap(DistrictWork.planArgs("WO-1", at: nil, waitingOn: "A part"))
        XCTAssertEqual(plan["p_waiting_on"]?.string, "A part")
        XCTAssertEqual(plan["p_scheduled_for"], JSONValue.null)
        let labor = try XCTUnwrap(DistrictWork.laborArgs("WO-1", minutes: 75, day: Date(), person: "", note: "", ref: "r"))
        XCTAssertEqual(labor["p_minutes"]?.number, 75)
        XCTAssertEqual(labor["p_person"], JSONValue.null)
        XCTAssertEqual(labor["p_client_ref"]?.string, "r")
    }

    func testAVendorIsSentUnderAnOrderOrAContractNeverBoth() throws {
        let choices = DistrictWork.Job(json: json(Self.job)).vendorChoices
        let order = try XCTUnwrap(DistrictWork.vendorArgs("WO-1", under: choices[0], what: "Fix the unit"))
        XCTAssertEqual(order["p_po"]?.string, "PO-2304")
        XCTAssertEqual(order["p_contract_key"], JSONValue.null)
        let contract = try XCTUnwrap(DistrictWork.vendorArgs("WO-1", under: choices[1], what: "Fix the unit"))
        XCTAssertEqual(contract["p_po"], JSONValue.null)
        XCTAssertEqual(contract["p_contract_key"]?.string, "K-ELEC-3")
        XCTAssertNil(DistrictWork.vendorArgs("WO-1", under: choices[0], what: " "))
    }

    /// A campus request marked Critical was refused by the database and no work order was made. The form now offers
    /// the words each stack takes; app/tests/work-orders-district.test.mjs holds this list to the database's own.
    func testAWorkOrderIsNeverMarkedCritical() {
        XCTAssertEqual(CampusScreens.QuickRequest(kind: .workOrder).urgencies, ["Low", "Medium", "High", "Emergency"])
        XCTAssertEqual(CampusScreens.QuickRequest(kind: .ticket).urgencies.last, "Critical")
    }

    func testMyRequestsAreSplitByWhetherTheyAreDone() {
        let mine = DistrictWork.Requests(json: json("""
        {"allowed": true, "reopen_days": 14, "requests": [
          {"id": "WO-1072", "title": "Smell of gas", "place": "Riverbend Elementary", "room": "Kitchen", "status": "On hold", "stage": "Waiting on a part"},
          {"id": "WO-1073", "title": "Fan rattles", "place": "Riverbend Elementary", "room": "", "status": "Completed", "stage": "Done"}]}
        """))
        XCTAssertEqual(mine.open.map(\.id), ["WO-1072"])
        XCTAssertEqual(mine.done.map(\.id), ["WO-1073"])
        XCTAssertEqual(mine.open.first?.whereWords, "Riverbend Elementary, Kitchen")
        XCTAssertEqual(mine.done.first?.whereWords, "Riverbend Elementary")
        XCTAssertEqual(mine.reopenDays, 14)
    }

    func testTheListIsReadAPageAtATimeAndAFilterComesBackAsItWasSaved() {
        var filter = DistrictWork.Filter()
        filter.campus = "RBE"
        filter.words = "fan"
        XCTAssertEqual(DistrictWork.Filter(json: filter.json), filter)
        let page = DistrictWork.Page(json: .object([
            "allowed": .bool(true), "page": .number(2), "pages": .number(3), "total": .number(120), "whole": .bool(true),
            "tabs": .array([.string("Open")]), "campuses": .array([]), "categories": .array([]), "priorities": .array([]),
            "rows": .array([.object(["id": .string("WO-1"), "title": .string("Fan"), "priority": .string("Low"), "status": .string("New"), "place": .string("Gym")])]),
            "views": .array([.object(["id": .string("v"), "name": .string("My fans"), "filter": filter.json])])
        ]))
        XCTAssertEqual(page.countWords, "120 work orders, page 2 of 3")
        XCTAssertEqual(page.rows.first?.whoWords, "Gym · Nobody has it")
        XCTAssertEqual(page.views.first?.filter, filter)
        let args = DistrictWork.listArgs(filter, page: 2)
        XCTAssertEqual(args["p_page"]?.number, 2)
        XCTAssertEqual(args["p_filter"]?["campus"]?.string, "RBE")
        XCTAssertNil(args["p_filter"]?["category"])
    }

    func testAManagerIsToldHowManyWaitInAll() {
        let list = WorkOrderList(json: json("""
        {"allowed": true, "may_assign": true, "mine": [], "waiting_total": 240, "team": [],
         "waiting": [{"id": "WO-1", "title": "Fan", "status": "New", "priority": "Low"}]}
        """))
        XCTAssertEqual(list.waiting.count, 1)
        XCTAssertEqual(list.waitingTotal, 240)
    }

    // MARK: Places

    func testPlacesMovesAndCountsAreRead() {
        let board = StockPlaces.Board(json: json("""
        {"allowed": true, "may_move": true, "may_count": true, "may_manage": true, "team": [], "campuses": [],
         "places": [{"key": "WH-MAIN", "kind": "Warehouse", "name": "Central warehouse", "parts": 7, "low": 3, "value": 6080.75, "active": true, "mine": false},
                    {"key": "TRUCK-7", "kind": "Truck", "name": "Truck 7", "parts": 1, "low": 0, "value": 100, "active": true, "mine": true, "holder": "p", "holder_name": "Demo HVAC Technician"}],
         "stock": [{"item": "P-FILTER", "name": "HVAC filter", "place": "Truck 7", "place_key": "TRUCK-7", "on_hand": 12, "low": false}],
         "moves": [{"id": "m", "at": "2026-12-23T05:07:06+00:00", "by": "Demo HVAC Technician", "from": "Central warehouse", "to": "Truck 7", "qty": 12, "name": "HVAC filter"}],
         "counts": [{"id": "c", "place": "Truck 7", "status": "Waiting", "by": "Demo HVAC Technician", "may_decide": true,
           "lines": [{"name": "HVAC filter", "expected": 12, "counted": 11}]},
           {"id": "d", "place": "Truck 7", "status": "Approved", "by": "Demo HVAC Technician", "may_decide": false, "lines": []}]}
        """))
        XCTAssertEqual(board.places.map(\.words), ["Warehouse · 7 parts · $6,081", "Truck · 1 part · $100 · yours"])
        XCTAssertEqual(board.at("TRUCK-7").map(\.item), ["P-FILTER"])
        XCTAssertTrue(board.at("WH-MAIN").isEmpty)
        XCTAssertEqual(board.moves.first?.words, "12 HVAC filter, Central warehouse to Truck 7")
        XCTAssertEqual(board.waiting.map(\.id), ["c"])
        XCTAssertEqual(board.waiting.first?.differences, ["HVAC filter: 12 on record, 11 counted"])
    }

    func testABlankBoxIsLeftOutAndAZeroIsACount() throws {
        XCTAssertNil(StockPlaces.moveArgs(from: "A", to: "A", boxes: ["P": "1"], note: ""))
        XCTAssertNil(StockPlaces.moveArgs(from: "A", to: "B", boxes: ["P": "0", "Q": ""], note: ""))
        XCTAssertNil(StockPlaces.moveArgs(from: "A", to: "B", boxes: ["P": "two"], note: ""))
        let move = try XCTUnwrap(StockPlaces.moveArgs(from: "A", to: "B", boxes: ["P": "2", "Q": ""], note: ""))
        XCTAssertEqual(move["p_lines"]?.array?.count, 1)
        XCTAssertEqual(move["p_lines"]?.array?.first?["qty"]?.number, 2)
        let count = try XCTUnwrap(StockPlaces.countArgs(place: "A", boxes: ["P": "0", "Q": ""], note: ""))
        XCTAssertEqual(count["p_lines"]?.array?.count, 1)
        XCTAssertEqual(count["p_lines"]?.array?.first?["counted"]?.number, 0)
        XCTAssertNil(StockPlaces.decideArgs("c", approve: false, why: " "))
        XCTAssertNotNil(StockPlaces.decideArgs("c", approve: true, why: ""))
    }

    // MARK: Registers

    func testTheRegistersSayWhatIsOnRecordAndMarkARuleNobodyConfirmed() {
        let r = BuildingRegisters(json: json("""
        {"allowed": true, "may_record": true, "may_manage": false, "campuses": [{"key": "CCE", "name": "Cypress Creek Elementary"}], "team": [],
         "yearly_notice": "The last yearly notice was in March.", "untrained": ["Demo Custodian"], "notices": [], "checks": [],
         "buildings": [{"campus": "CCE", "name": "Cypress Creek Elementary", "places": 2, "damaged": 1, "plan_on": "2025-12-05", "kept_at": "Front office",
           "contact": "", "next_check": "2026-12-05", "check_state": "Overdue", "next_reinspection": "2028-12-05", "reinspection_state": "On time"}],
         "places": [{"id": "p", "campus": "CCE", "campus_name": "Cypress Creek Elementary", "area": "Boiler room", "material": "Pipe insulation", "amount": "40 feet",
           "crumbles": true, "assumed": false, "condition": "Good", "status": "In place", "labeled": true, "changed_on": null, "note": ""}],
         "people": [{"id": "a", "name": "Avery Stone (synthetic)", "role": "Licensed applicator", "active": true, "number": "DEMO-1", "state": "On record", "company": ""},
                    {"id": "b", "name": "Old License (synthetic)", "role": "Licensed applicator", "active": false, "number": "DEMO-2", "state": "On record", "company": ""}],
         "treatments": [{"id": "t", "campus_name": "Riverbend Elementary", "area": "Kitchen storeroom", "indoors": true, "pest": "Roaches", "method": "Pesticide",
           "product": "Demo bait", "class": "Yellow", "applicator": "Avery Stone (synthetic)", "status": "Planned", "planned_for": "2026-12-27T23:00:00+00:00",
           "sign_state": "To give", "sign_by": "2026-12-25T23:00:00+00:00", "keep_out": false, "keep_out_until": "2026-12-28T03:00:00+00:00"}],
         "rules": [{"key": "asb.surveillance", "program": "Asbestos", "words": "Every 6 months.", "cite": "40 CFR 763.92(b)", "url": "https://www.ecfr.gov/", "confirmed": true},
                   {"key": "pest.stay_out", "program": "Pests", "words": "How long people stay out.", "cite": "UNVERIFIED — LEGAL REVIEW REQUIRED", "url": null, "confirmed": false}]}
        """))
        XCTAssertEqual(r.buildings.first?.checkWords, "Six-month check: overdue, due Dec 5, 2026")
        XCTAssertEqual(r.buildings.first?.isOverdue, true)
        XCTAssertEqual(r.places.first?.words, "Pipe insulation, 40 feet, condition good")
        XCTAssertEqual(r.applicators.map(\.id), ["a"])
        XCTAssertEqual(r.treatments.first?.needsSign, true)
        XCTAssertEqual(r.treatments.first?.whatWords, "Roaches: Demo bait, Yellow, by Avery Stone (synthetic)")
        XCTAssertEqual(r.rules.map(\.confirmed), [true, false])
        XCTAssertNil(r.rules.last?.url)
    }

    func testAReinspectionNeedsTheInspectorsNumber() {
        func args(_ kind: String, _ number: String, changed: Bool = false, _ changes: String = "") -> JSONValue? {
            BuildingRegisters.checkArgs(campus: "CCE", kind: kind, day: Date(), by: "Demo HVAC Technician", accreditation: number, changed: changed, changes: changes)
        }
        XCTAssertNotNil(args("Six-month check", ""))
        XCTAssertNil(args("Three-year reinspection", ""))
        XCTAssertNotNil(args("Three-year reinspection", "DEMO-AI-22"))
        XCTAssertNil(args("Six-month check", "", changed: true))
        XCTAssertNotNil(args("Six-month check", "", changed: true, "A tile is broken"))
    }

    func testAPesticideNeedsAnApplicatorAndAHarderOneNeedsApproval() throws {
        var draft = BuildingRegisters.TreatmentDraft()
        XCTAssertNil(draft.args())
        draft.campus = "RBE"
        draft.area = "Kitchen storeroom"
        draft.pest = "Roaches"
        XCTAssertEqual(try XCTUnwrap(draft.args())["p"]?["method"]?.string, "No pesticide")
        draft.usesPesticide = true
        draft.product = "Demo bait"
        draft.keepOutUntil = draft.plannedFor.addingTimeInterval(3600)
        XCTAssertEqual(draft.problems, ["Choose the licensed applicator."])
        draft.applicator = "a"
        XCTAssertNotNil(draft.args())
        draft.grade = "Yellow"
        XCTAssertNil(draft.args())
        draft.approvedBy = "Demo coordinator"
        draft.approvalReason = "Bait did not work"
        XCTAssertNotNil(draft.args())
        XCTAssertNil(BuildingRegisters.closeArgs("t", done: false, amountUsed: "", note: ""))
        XCTAssertNotNil(BuildingRegisters.closeArgs("t", done: true, amountUsed: "", note: ""))
    }
}
