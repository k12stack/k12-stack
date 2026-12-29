import XCTest
@testable import K12StackCore

/// The Maintenance screens on the phone (Work Order Stack, 0282): Overview, Assets and PM, Inspections, Campus health
/// and Parts, read from the server's answers, and the arguments for a new asset and a recorded inspection.
final class MaintenanceScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    // MARK: Overview

    private let overview = #"""
    {"allowed": true, "scope": "district", "open": 22, "not_corrective": 11, "urgent_count": 7, "breached": 6, "at_risk": 3,
     "completed": 3, "unassigned": 11, "inspections_overdue": 6, "pm_overdue": 3,
     "by_category": [{"category": "Custodial", "open": 10}, {"category": "HVAC", "open": 2}],
     "urgent": [{"id": "WO-1043", "title": "Chiller tripping", "priority": "Emergency", "status": "In progress", "sla": "Breached",
                 "campus": "Lakeview Middle", "assignee": "Demo HVAC Technician"},
                {"id": "WO-1042", "title": "Gym lights flickering", "priority": "Low", "status": "Open", "sla": "Breached",
                 "campus": "Founders High", "assignee": null}],
     "campuses": [{"id": "e224", "key": "LMS", "name": "Lakeview Middle", "health": 44, "tone": "bad", "fci": 0.1859, "emergency": 1, "late": 1}]}
    """#

    func testTheOverviewSaysWhoIsOnFirst() {
        let o = MaintenanceScreens.Overview(json: json(overview))
        XCTAssertTrue(o.allowed)
        XCTAssertFalse(o.isMine)
        XCTAssertEqual(o.open, 22)
        XCTAssertEqual(o.inspectionsOverdue, 6)
        XCTAssertEqual(o.pmOverdue, 3)
        XCTAssertEqual(o.nextWords,
                       "6 work orders are past their deadline. 3 more are close to it. 11 aren't dispatched yet: the Maintenance dispatcher assigns them next.")
        XCTAssertEqual(o.byCategory.map(\.category), ["Custodial", "HVAC"])
        XCTAssertEqual(o.share(o.byCategory[0]), 10.0 / 22.0, accuracy: 0.0001)
        XCTAssertEqual(o.urgent.count, 2)
        XCTAssertEqual(o.urgent[0].whoWords, "Demo HVAC Technician has it.")
        XCTAssertEqual(o.urgent[1].whoWords, "Not dispatched yet: the Maintenance dispatcher assigns it.")
        XCTAssertEqual(o.urgent[0].stateWords, "Emergency · In progress · Past deadline")
        XCTAssertEqual(o.campuses.first?.health, 44)
        XCTAssertEqual(MaintenanceScreens.fciWords(o.campuses.first?.fci), "18.6%")
    }

    func testSomeoneWhoSeesOnlyTheirOwnIsToldSo() {
        let o = MaintenanceScreens.Overview(json: json(#"{"allowed": true, "scope": "mine", "open": 0, "completed": 1, "inspections_overdue": null, "campuses": []}"#))
        XCTAssertTrue(o.isMine)
        XCTAssertNil(o.inspectionsOverdue)
        XCTAssertNil(o.pmOverdue)
        XCTAssertEqual(o.nextWords, "No work order is open.")
        XCTAssertTrue(o.purpose.contains("you asked for or are assigned"))
    }

    func testARefusedOverviewSaysWhy() {
        let o = MaintenanceScreens.Overview(json: json(#"{"allowed": false, "reason": "The Maintenance overview is for Maintenance staff and the cabinet. Your own work orders are under Work orders."}"#))
        XCTAssertFalse(o.allowed)
        XCTAssertEqual(o.reason, "The Maintenance overview is for Maintenance staff and the cabinet. Your own work orders are under Work orders.")
        XCTAssertTrue(o.urgent.isEmpty)
    }

    // MARK: Assets and PM

    private let assets = #"""
    {"allowed": true, "can_add": true, "count": 2, "pm_overdue": 1, "pm_due_soon": 0, "past_life": 1, "replacement_value": 46000.0,
     "categories": ["HVAC", "Electrical"], "campuses": [{"key": "CCE", "name": "Cypress Creek Elementary (demo)"}],
     "assets": [{"key": "RTU-7", "name": "RTU-7 rooftop unit", "make": "Lennox", "model": "Energence", "campus": "Cypress Creek Elementary",
                 "campus_key": "CCE", "category": "HVAC", "cost": 29000.0, "acquired": "2008-01-30", "life_years": 15, "life_used_pct": 126,
                 "pm_interval_days": 90, "next_pm": "2026-12-10", "pm_state": "PM overdue", "open_work": 1, "replacement_cost": 38000.0,
                 "open_orders": [{"id": "WO-1060", "title": "PM: RTU-7", "priority": "Medium", "status": "Open"}]},
                {"key": "PUMP-2", "name": "Booster pump", "make": null, "model": null, "pm_state": "No schedule", "open_work": 0,
                 "life_used_pct": null, "replacement_cost": 8000, "open_orders": []}]}
    """#

    func testAssetsReadTheirPMAndLife() {
        let a = MaintenanceScreens.Assets(json: json(assets))
        XCTAssertTrue(a.canAdd)
        XCTAssertEqual(a.assets.count, 2)
        XCTAssertEqual(MaintenanceScreens.dollars(a.replacementValue), "$46,000")
        let rtu = a.assets[0]
        XCTAssertEqual(rtu.makeModel, "Lennox Energence")
        XCTAssertEqual(rtu.lifeWords, "126% of 15 years used")
        XCTAssertTrue(rtu.pastLife)
        XCTAssertEqual(rtu.pmWords, "PM overdue since Dec 10, 2026")
        XCTAssertEqual(rtu.pmTone, "bad")
        XCTAssertEqual(rtu.nextWords, "1 work order is open on it.")
        XCTAssertEqual(rtu.openOrders.map(\.id), ["WO-1060"])
        let pump = a.assets[1]
        XCTAssertNil(pump.makeModel)
        XCTAssertNil(pump.lifeWords)
        XCTAssertEqual(pump.pmWords, "No PM schedule")
        XCTAssertTrue(pump.nextWords.hasPrefix("It has no PM schedule"))
        XCTAssertEqual(a.shown("PM overdue").map(\.key), ["RTU-7"])
        XCTAssertEqual(a.shown("All").count, 2)
    }

    func testANewAssetNeedsATagAndAName() {
        var draft = MaintenanceScreens.AssetDraft()
        XCTAssertNil(draft.args())
        XCTAssertEqual(draft.problems, ["Give it an asset tag.", "Give it a name."])
        draft.key = " RTU-9 "
        draft.name = "Rooftop unit"
        draft.cost = "twelve"
        XCTAssertEqual(draft.problems, ["The cost should be an amount in dollars."])
        draft.cost = "$12,500"
        draft.campusKey = "FHS"
        draft.category = "HVAC"
        draft.lifeYears = "15"
        draft.nextPM = utc.date(from: DateComponents(year: 2027, month: 1, day: 5))
        guard let args = draft.args(calendar: utc) else { return XCTFail("It should be ready to save") }
        XCTAssertEqual(args["p_key"]?.string, "RTU-9")
        XCTAssertEqual(args["p_location_key"]?.string, "FHS")
        XCTAssertEqual(args["p_cost"]?.number, 12500)
        XCTAssertEqual(args["p_life_years"]?.number, 15)
        XCTAssertEqual(args["p_pm_interval_days"]?.number, 90)
        XCTAssertEqual(args["p_next_pm"]?.string, "2027-01-05")
        XCTAssertEqual(args["p_source"]?.string, "Entered")
        XCTAssertEqual(args["p_make"], JSONValue.null)
        XCTAssertEqual(args["p_acquired"], JSONValue.null)
        XCTAssertEqual(draft.readBack(campusName: "Founders High"),
                       "Save RTU-9, Rooftop unit, at Founders High? A PM work order opens every 90 days.")
    }

    func testSavingAnAssetSaysWhatHappened() {
        XCTAssertTrue(MaintenanceScreens.assetSaved(json(#"{"allowed": true, "id": "x"}"#)).ok)
        let refused = MaintenanceScreens.assetSaved(json(#"{"allowed": false, "reason": "You need a department role to enter records."}"#))
        XCTAssertFalse(refused.ok)
        XCTAssertEqual(refused.words, "You need a department role to enter records.")
    }

    // MARK: Inspections

    private let inspections = #"""
    {"allowed": true, "can_record": true, "counts": {"Overdue": 1, "Never inspected": 0, "Due this week": 1, "Current": 0},
     "due": [{"point": "p1", "template": "fire_ext", "name": "Fire extinguisher", "category": "Life safety", "basis": "NFPA 10 monthly check",
              "frequency_days": 30, "campus": "Riverbend Elementary", "area": "Gym", "last_done": "2026-11-06T18:18:59.386808+00:00",
              "last_status": "Pass", "due_on": "2026-12-06", "state": "Overdue",
              "items": [{"id": "fe1", "type": "pass_fail", "label": "Accessible"}, {"id": "fe2", "type": "pass_fail", "label": "Gauge green"},
                        {"id": "fe7", "type": "text", "label": "Notes / deficiencies"}]},
             {"point": "p2", "template": "aed", "name": "AED", "frequency_days": 30, "campus": "Founders High", "area": "Office",
              "last_done": null, "due_on": "2026-12-21", "state": "Due this week", "items": [{"id": "a1", "type": "pass_fail", "label": "Ready"}]}],
     "recent": [{"id": "r1", "performed_at": "2026-12-21T18:18:59+00:00", "name": "Custodial walkthrough", "area": "Whole campus",
                 "campus": "Lakeview Middle", "inspector": "Demo HVAC Technician", "status": "Fail", "follow_up": "WO-1055",
                 "notes": null, "failed": ["Restrooms clean"]}]}
    """#

    func testInspectionsGroupTheMostPressingFirst() {
        let i = MaintenanceScreens.Inspections(json: json(inspections))
        XCTAssertTrue(i.canRecord)
        XCTAssertEqual(i.count("Overdue"), 1)
        XCTAssertEqual(i.count("Never inspected"), 0)
        XCTAssertEqual(i.groups.map { $0.state }, ["Overdue", "Due this week"])
        let fire = i.due[0]
        XCTAssertEqual(fire.placeWords, "Riverbend Elementary, Gym")
        XCTAssertEqual(fire.tone, "bad")
        XCTAssertEqual(i.due[1].lastWords, "Never inspected. Due Dec 21, 2026.")
        XCTAssertEqual(i.due[1].tone, "warn")
        XCTAssertEqual(i.recent.first?.followUp, "WO-1055")
        XCTAssertEqual(i.recent.first?.failed, ["Restrooms clean"])
        XCTAssertFalse(i.recent.first?.passed ?? true)
        XCTAssertEqual(i.checklist("p2")?.name, "AED")
    }

    func testRecordingAnInspectionAsksForTheTextItemsAndSendsEveryAnswer() {
        let fire = MaintenanceScreens.Inspections(json: json(inspections)).due[0]
        var draft = MaintenanceScreens.InspectionDraft(fire)
        // Every item starts with no answer, and none can be left that way (0821)
        XCTAssertEqual(draft.answers, [:])
        XCTAssertNil(draft.args(fire))
        XCTAssertEqual(draft.problems(fire).first, "2 items still need Pass or Fail.")
        XCTAssertEqual(draft.problems(fire).count, 2)
        draft.answers["fe1"] = true
        draft.texts["fe7"] = "None"
        XCTAssertEqual(draft.problems(fire), ["1 item still needs Pass or Fail."])
        XCTAssertNil(draft.args(fire))
        draft.answers["fe2"] = true
        XCTAssertEqual(draft.readBack(fire), "Record Fire extinguisher at Riverbend Elementary, Gym: every item passes?")
        draft.answers["fe2"] = false
        draft.notes = "  Gauge in the red  "
        XCTAssertEqual(draft.failed(fire), ["Gauge green"])
        XCTAssertEqual(draft.readBack(fire),
                       "Record Fire extinguisher at Riverbend Elementary, Gym: 1 item fails? A failed item opens a follow-up work order for Maintenance.")
        guard let args = draft.args(fire) else { return XCTFail("It should be ready to record") }
        XCTAssertEqual(args["p_point"]?.string, "p1")
        XCTAssertEqual(args["p_results"]?["fe1"]?.string, "pass")
        XCTAssertEqual(args["p_results"]?["fe2"]?.string, "fail")
        XCTAssertEqual(args["p_results"]?["fe7"]?.string, "None")
        XCTAssertEqual(args["p_notes"]?.string, "Gauge in the red")
    }

    func testADistrictCanStartEachItemAtPass() {
        let old = json(#"{"allowed": true, "can_record": true, "start_blank": false, "counts": {}, "due": [], "recent": []}"#)
        XCTAssertFalse(MaintenanceScreens.Inspections(json: old).startBlank)
        let read = MaintenanceScreens.Inspections(json: json(inspections))
        XCTAssertTrue(read.startBlank)
        XCTAssertEqual(MaintenanceScreens.InspectionDraft(read.due[0], startBlank: false).answers, ["fe1": true, "fe2": true])
    }

    func testARecordedInspectionSaysWhatItOpened() {
        XCTAssertEqual(MaintenanceScreens.inspectionRecorded(json(#"{"allowed": true, "status": "Fail", "follow_up": "WO-1061"}"#)).words,
                       "Recorded. Failed items opened WO-1061, which Maintenance dispatches next.")
        XCTAssertEqual(MaintenanceScreens.inspectionRecorded(json(#"{"allowed": true, "status": "Pass", "follow_up": null}"#)).words,
                       "Inspection recorded. Every item passed.")
        let refused = MaintenanceScreens.inspectionRecorded(json(#"{"allowed": false, "reason": "Only Facilities staff record inspections."}"#))
        XCTAssertFalse(refused.ok)
        XCTAssertEqual(refused.words, "Only Facilities staff record inspections.")
    }

    // MARK: Campus health

    func testCampusHealthSaysWhereThePointsWent() {
        let h = MaintenanceScreens.Health(json: json(#"""
        {"allowed": true, "campuses": [
          {"id": "b", "key": "PGE", "name": "Pecan Grove Elementary", "zone": "3", "baseline": 91, "health": 82, "tone": "ok", "emergency": 0,
           "high": 0, "medium": 1, "late": 1, "failing_inspections": 0, "pm_overdue": 0, "fci": 0, "fci_band": "Good", "open_orders": [], "failing": []},
          {"id": "a", "key": "LMS", "name": "Lakeview Middle", "zone": "2", "baseline": 71, "health": 44, "tone": "bad", "emergency": 1,
           "high": 0, "medium": 2, "late": 1, "failing_inspections": 1, "pm_overdue": 1, "fci": 0.1859, "fci_band": "Poor",
           "open_orders": [{"id": "WO-1043", "title": "Chiller", "priority": "Emergency", "status": "In progress", "sla": "Breached"}],
           "failing": ["Custodial walkthrough: Whole campus"]}]}
        """#))
        XCTAssertEqual(h.lowestFirst.map(\.key), ["LMS", "PGE"])
        let lms = h.lowestFirst[0]
        XCTAssertEqual(lms.healthWords, "Starts at 71 for its condition, now 44.")
        XCTAssertEqual(lms.losses, ["1 open emergency: 10 points each", "2 open medium-priority work orders: 1.5 points each",
                                    "1 failing inspection: 6 points each", "1 overdue PM: 3 points each",
                                    "1 work order past its deadline: 5 points each"])
        XCTAssertEqual(lms.nextWords, "Closing the open emergency lifts the score most.")
        XCTAssertEqual(lms.fciBand, "Poor")
        XCTAssertEqual(lms.openOrders.first?.id, "WO-1043")
        XCTAssertEqual(h.lowestFirst[1].nextWords, "Finishing the work past its deadline lifts the score next.")
        XCTAssertEqual(MaintenanceScreens.healthTone(80), "ok")
        XCTAssertEqual(MaintenanceScreens.healthTone(65), "warn")
        XCTAssertEqual(MaintenanceScreens.healthTone(64), "bad")
        XCTAssertEqual(MaintenanceScreens.fciBand(0.06), "Fair")
        XCTAssertEqual(MaintenanceScreens.fciWords(nil), "Not known")
    }

    // MARK: Parts

    func testPartsMarkWhatToReorderAndWhereItWent() {
        let p = MaintenanceScreens.Parts(json: json(#"""
        {"allowed": true,
         "stock": [{"item": "P-MOTOR", "name": "Condenser fan motor", "place": "Central warehouse", "on_hand": 2.0, "reorder_point": 2.0,
                    "reorder_qty": 4.0, "unit_cost": 1280.0, "reorder": true},
                   {"item": "P-CAP", "name": "Run capacitor", "place": "Central warehouse", "on_hand": 140.0, "reorder_point": 60.0, "reorder": false}],
         "used": [{"id": 1, "work_order": "WO-1040", "title": "Room too warm", "item": "P-CAP", "name": "Run capacitor", "qty": 1.0,
                   "unit_cost": 22.0, "cost": 22.0, "issued_at": "2026-12-21T18:18:59+00:00", "issued_by": "Demo HVAC Technician"}]}
        """#))
        XCTAssertEqual(p.reorderCount, 1)
        XCTAssertEqual(p.stock[0].stockWords, "2 on hand, reorder at 2")
        XCTAssertTrue(p.stock[0].nextWords.contains("Purchasing"))
        XCTAssertEqual(p.issues(of: "P-CAP").map(\.workOrder), ["WO-1040"])
        XCTAssertTrue(p.issues(of: "P-MOTOR").isEmpty)
        XCTAssertEqual(p.used[0].lineWords, "1 to WO-1040, $22.00")
        XCTAssertEqual(MaintenanceScreens.quantity(2.5), "2.5")
    }

    func testDaysReadAsWords() {
        XCTAssertEqual(MaintenanceScreens.dayWords("2026-12-10"), "Dec 10, 2026")
        XCTAssertEqual(MaintenanceScreens.dayWords(nil), "Never")
        XCTAssertEqual(MaintenanceScreens.isoDay(utc.date(from: DateComponents(year: 2026, month: 3, day: 4)) ?? Date(), calendar: utc), "2026-03-04")
    }
}
