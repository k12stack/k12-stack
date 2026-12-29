import XCTest
@testable import K12StackCore

/// The Energy Management Stack's screens on the phone (Energy 0163-0166, 0285): reading each screen's function as the
/// website does, a missing answer read as "not part of your role", the decision card for an exception, the forms'
/// arguments, and the bill steps that stay on the website.
final class EnergyScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let center = #"""
    {"allowed": true, "can_work": true, "can_run": false, "sample": true,
     "use": [{"commodity": "electricity", "unit": "kWh", "last_30": 794039, "prior_30": 780000, "change_pct": 1.8},
             {"commodity": "water", "unit": "gal", "last_30": 132974, "change_pct": null}],
     "cost_12m": 947056.00, "cost_prior_12m": 501542.47,
     "cost_by_commodity": [{"commodity": "electricity", "cost": 916175}, {"commodity": "natural_gas", "cost": 24509}],
     "peak_demand": {"value": 1024, "at": "2026-12-17T14:00:00+00:00"},
     "meters": {"total": 7, "interval": 7, "reporting": 6},
     "est_monthly_at_risk": 18534,
     "exceptions": [
       {"id": "x1", "kind": "overnight", "title": "Overnight electricity use is up 163% at Founders High (demo)",
        "description": "Between midnight and 4 a.m. this meter averaged 2199.6 kWh a night.", "likely_cause": "Equipment left running overnight.",
        "recommended_action": "Check the building's overnight schedule.", "severity": "High", "est_monthly_cost": 4494, "confidence": 0.9,
        "priority": 67, "status": "Open", "sample": true, "first_seen": "2026-12-21T18:16:33.956957+00:00",
        "site": "Founders High (demo)", "meter": "E-FHS", "meter_id": "m1", "equipment": null, "assigned_to": null,
        "evidence": {"nights": 7, "unit": "kWh", "recent_nightly": 2199.6, "normal_nightly": 837.9}},
       {"id": "x2", "kind": "bill_late_fee", "title": "Late fee of $187.40", "description": "This bill carries a late fee.",
        "severity": "Low", "est_monthly_cost": 187, "confidence": 0.5, "priority": 12, "status": "Acknowledged", "sample": false,
        "site": "Lakeview Middle (demo)", "assigned_to": "Jordan Vale", "evidence": {"actual": 187.40}}],
     "sites": [{"id": "s1", "label": "Founders High (demo)", "open": 3, "worst": 67, "at_risk": 4980, "eui": 40.4, "cost_per_sqft": 1.13},
               {"id": "s2", "label": "Pecan Grove Elementary (demo)", "open": 0, "worst": null, "at_risk": 0, "eui": null, "eui_why": "Unit not known: dials (natural gas)"}]}
    """#

    func testTheCommandCenterReadsAsTheWebsiteDoes() {
        let home = EnergyScreens.CommandCenter(json: json(center))
        XCTAssertTrue(home.allowed)
        XCTAssertNil(home.reason)
        XCTAssertTrue(home.canWork)
        XCTAssertFalse(home.canRun)
        XCTAssertEqual(home.exceptions.count, 2)
        XCTAssertEqual(home.high, 1)
        XCTAssertEqual(home.yearWords, "Up 89% on the year before")
        XCTAssertEqual(home.electricity?.changeWords, "Up 1.8% on the 30 days before")
        XCTAssertEqual(home.use[1].changeWords, "Not enough history to compare")
        XCTAssertEqual(home.metersReporting, 6)
        XCTAssertEqual(home.metersInterval, 7)
        XCTAssertEqual(home.costByCommodity.map(\.label), ["Electricity", "Natural gas"])
        XCTAssertEqual(home.exceptions(at: "Lakeview Middle (demo)").map(\.id), ["x2"])
        XCTAssertEqual(home.exceptions(at: nil).count, 2)
        XCTAssertTrue(home.headline.hasPrefix("2 items need attention, most important first."))
        XCTAssertTrue(home.headline.contains("$18,534"))
    }

    func testAnExceptionSaysWhatItCostsAndWhoHasIt() {
        let home = EnergyScreens.CommandCenter(json: json(center))
        let first = home.exceptions[0]
        XCTAssertEqual(first.kindWords, "Overnight use")
        XCTAssertEqual(first.tone, "bad")
        XCTAssertEqual(first.costWords, "About $4,494 a month (an estimate)")
        XCTAssertEqual(first.placeWords, "Founders High (demo) · meter E-FHS")
        XCTAssertEqual(first.confidenceWords, "90%")
        XCTAssertEqual(first.meterID, "m1")
        XCTAssertTrue(first.whoWords.hasPrefix("Nobody has picked it up yet."))
        XCTAssertEqual(first.evidence.map(\.label), ["Nights", "Normal nightly", "Recent nightly", "Unit"])
        let fee = home.exceptions[1]
        XCTAssertTrue(fee.billed)
        XCTAssertEqual(fee.costWords, "$187 billed")
        XCTAssertEqual(fee.whoWords, "Jordan Vale has it. Status: Acknowledged.")
    }

    func testTheSitesSayWhatIsOpen() {
        let home = EnergyScreens.CommandCenter(json: json(center))
        XCTAssertEqual(home.sites[0].tone, "bad")
        XCTAssertEqual(home.sites[0].openWords, "3 open items · about $4,980 a month (estimate)")
        XCTAssertEqual(home.sites[0].useWords, "40.4 kBtu per sq ft a year · $1.13 per sq ft")
        XCTAssertEqual(home.sites[1].openWords, "Nothing open")
        XCTAssertEqual(home.sites[1].useWords, "Unit not known: dials (natural gas)")
        XCTAssertEqual(EnergyScreens.protocols(demo: false).map(\.value), ["bacnet_ip", "modbus_tcp", "mqtt"], "a real district is not offered the simulator")
        XCTAssertEqual(EnergyScreens.protocols(demo: true).last?.value, "simulator")
        XCTAssertEqual(home.sites[1].tone, "ok")
    }

    func testNoAnswerMeansEnergyIsNotPartOfTheRole() {
        let refused = EnergyScreens.CommandCenter(json: json(#"{"allowed": false}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, EnergyScreens.notYours)
        XCTAssertFalse(EnergyScreens.BillsHome(json: .null).allowed)
        XCTAssertEqual(EnergyScreens.BudgetHome(json: .null).reason, EnergyScreens.notYours)
        XCTAssertFalse(EnergyScreens.Profile(json: .null).found)
    }

    func testTheDecisionCardWorksAnException() {
        let x = EnergyScreens.CommandCenter(json: json(center)).exceptions[0]
        let card = EnergyScreens.card(for: x)
        XCTAssertEqual(card.title, x.title)
        XCTAssertEqual(card.tone, "bad")
        XCTAssertEqual(card.reasons.map(\.name), ["Found by", "Confidence", "Cost", "Sample data"])
        let decision = EnergyScreens.decision(for: x)
        XCTAssertEqual(decision.options.map(\.label), ["Resolved", "Acknowledge", "Dismiss"])
        XCTAssertEqual(decision.recommended, .hold)
        XCTAssertTrue(decision.options.allSatisfy { $0.call == .work_energy_exception })
        XCTAssertTrue(decision.option(.approve)?.needsReason ?? false)
        XCTAssertTrue(decision.option(.decline)?.needsReason ?? false)
        XCTAssertEqual(EnergyScreens.status(for: .hold, current: "Open"), "Acknowledged")
        XCTAssertEqual(EnergyScreens.status(for: .hold, current: "Acknowledged"), "In progress")
        XCTAssertEqual(EnergyScreens.status(for: .approve, current: "Open"), "Resolved")
        XCTAssertEqual(EnergyScreens.status(for: .decline, current: "Open"), "Dismissed")
        XCTAssertEqual(EnergyScreens.workArgs("x1", status: "Acknowledged", note: "  "),
                       .object(["p_id": .string("x1"), "p_status": .string("Acknowledged")]))
        XCTAssertEqual(EnergyScreens.workArgs("x1", status: "Resolved", note: " Reset the schedule. ")["p_note"], .string("Reset the schedule."))
        let later = EnergyScreens.decision(for: EnergyScreens.CommandCenter(json: json(center)).exceptions[1])
        XCTAssertEqual(later.option(.hold)?.label, "Still working")
    }

    func testRunningTheChecksSaysHowManyAndARefusalSaysWhy() {
        XCTAssertEqual(EnergyScreens.ranWords(json(#"{"allowed": true, "raised_or_refreshed": 1}"#)), "Checked. 1 item open or refreshed.")
        XCTAssertEqual(EnergyScreens.ranWords(json(#"{"allowed": false, "reason": "Your role can't run the checks."}"#)), "Your role can't run the checks.")
    }

    func testAProfileLeavesMissingHoursAsGaps() {
        let p = EnergyScreens.Profile(json: json(#"""
        {"allowed": true, "unit": "kWh", "meter": "E-FHS", "sample": true,
         "hours": [{"t": "2026-12-21T00:00:00+00:00", "v": 10.5}, {"t": "2026-12-21T01:00:00+00:00", "v": null},
                   {"t": "2026-12-21T02:00:00+00:00", "v": 12}]}
        """#))
        XCTAssertTrue(p.found)
        XCTAssertEqual(p.hours.count, 3)
        XCTAssertNil(p.hours[1].value)
        XCTAssertEqual(p.missing, 1)
        XCTAssertEqual(p.highest, 12)
        XCTAssertEqual(p.captionWords, "kWh an hour · 1 hour with no reading, left as a gap")
        XCTAssertEqual(EnergyScreens.profileArgs(meter: "m1", days: 90)["p_days"], .number(31))
        XCTAssertEqual(EnergyScreens.historyArgs(point: "p1", hours: 72)["p_hours"], .number(72))
    }

    private let equipment = #"""
    {"allowed": true, "can_manage": true, "can_setup": true, "read_only": true,
     "types": [{"value": "ahu", "label": "Air handling unit"}], "roles": [{"value": "run_status", "label": "Running (on or off)", "unit": "on/off"}],
     "sites": [{"id": "s1", "label": "Founders High (demo)", "name": "Main building", "location_key": "FHS"}],
     "gateways": [{"id": "g1", "name": "Founders mech room", "revoked": false, "online": true},
                  {"id": "g2", "name": "Old gateway", "revoked": true, "online": false}],
     "connections": [{"id": "c1", "name": "Demo simulator", "protocol": "simulator", "poll_seconds": 300, "status": "Connected",
                      "points": 14, "unmapped": 2, "sample": true}],
     "equipment": [{"id": "e1", "name": "AHU-1 (demo)", "type": "Air handling unit", "site": "Cypress Creek Elementary (demo)",
                    "serves": "Classroom wing", "open": 1, "sample": true,
                    "points": [{"id": "p1", "role": "Running (on or off)", "value": 1.0, "unit": "on/off"},
                               {"id": "p2", "role": "Supply air temperature", "value": 60.8, "unit": "degF"},
                               {"id": "p3", "role": "Heating valve", "value": null, "unit": "%"}]}],
     "unmapped": [{"id": "u1", "connection": "Demo simulator", "address": "sim/lms/ahu2/run", "name": "Lakeview AHU-2 fan status (demo)",
                   "unit": "on/off", "value": 1, "sample": true}]}
    """#

    func testEquipmentReadsPointsAndIsReadOnly() {
        let home = EnergyScreens.EquipmentHome(json: json(equipment))
        XCTAssertTrue(home.allowed)
        XCTAssertEqual(home.withFaults, 1)
        XCTAssertEqual(home.activeGateways.map(\.id), ["g1"])
        XCTAssertTrue(home.sample)
        let points = home.equipment[0].points
        XCTAssertEqual(points.map(\.valueWords), ["On", "60.8 degF", "No reading yet"])
        XCTAssertEqual(home.equipment[0].kindWords, "Air handling unit · Classroom wing")
        XCTAssertEqual(home.equipment[0].faultWords, "1 open fault")
        XCTAssertEqual(home.connections[0].readEveryWords, "Read every 5 min")
        XCTAssertEqual(home.places.map(\.id), ["Main building|FHS"])
        XCTAssertEqual(home.roleUnits["run_status"], "on/off")
        XCTAssertTrue(home.headline.contains("1 point waits to be named."))
        XCTAssertTrue(EnergyScreens.readOnly.contains("can change a setpoint"))
    }

    func testEquipmentFormsSendWhatTheWebsiteSends() {
        var draft = EnergyScreens.EquipmentDraft()
        XCTAssertNil(draft.args)
        draft.place = "Main building|FHS"
        draft.name = " RTU-3 "
        draft.type = "ahu"
        XCTAssertEqual(draft.args, .object(["p_location_key": .string("FHS"), "p_site": .string("Main building"),
                                            "p_name": .string("RTU-3"), "p_type": .string("ahu")]))
        draft.serves = "Gym"
        XCTAssertEqual(draft.args?["p_serves"], .string("Gym"))

        let home = EnergyScreens.EquipmentHome(json: json(equipment))
        var point = EnergyScreens.PointDraft(point: home.loose[0])
        XCTAssertEqual(point.unit, "on/off")
        XCTAssertEqual(point.problem, "Choose the equipment it belongs to.")
        point.equipment = "e1"
        point.role = "run_status"
        XCTAssertEqual(point.args, .object(["p_point": .string("u1"), "p_equipment": .string("e1"), "p_role": .string("run_status"),
                                            "p_unit": .string("on/off")]))

        var connection = EnergyScreens.ConnectionDraft()
        connection.name = "Founders BACnet"
        XCTAssertEqual(connection.problem, "Choose the gateway that reads it.")
        connection.protocolCode = "simulator"
        XCTAssertNotNil(connection.args)
        connection.poll = "10"
        XCTAssertNil(connection.args)
        XCTAssertEqual(EnergyScreens.revokeArgs("g1"), .object(["p_id": .string("g1")]))
    }

    private let accounts = #"""
    {"allowed": true, "can_setup": true, "can_enter": true,
     "providers": [{"id": "pr1", "name": "Texas Gridline Energy (demo)", "commodities": ["electricity"], "vendor_key": "V-POWER", "phone": null}],
     "sites": [{"id": "s1", "name": "Main building", "campus": "Founders High (demo)", "location_key": "FHS", "floor_area": 310000,
                "year_built": 2012, "students": 2400}],
     "locations": [{"key": "FHS", "name": "Founders High (demo)"}],
     "accounts": [{"id": "a1", "provider": "Texas Gridline Energy (demo)", "account_number": "TGE-102", "commodity": "electricity",
                   "rate": 0.11, "cycle_days": 30, "ledger_account": null, "status": "Active", "last_bill": "2026-12-16",
                   "meters": [{"id": "m1", "meter_number": "E-FHS", "unit": "kWh", "interval_minutes": 60, "source": "simulated",
                               "serves": [{"site": "Main building", "share": 1}], "last_reading": "2026-12-21T17:00:00+00:00"},
                              {"id": "m2", "meter_number": "E-FHS-2", "unit": "kWh", "interval_minutes": null, "source": "manual",
                               "under": "E-FHS", "serves": [{"site": "Main building", "share": 0.4}]}]}]}
    """#

    func testAccountsAndMetersRead() {
        let home = EnergyScreens.AccountsHome(json: json(accounts))
        XCTAssertTrue(home.allowed)
        XCTAssertEqual(home.meters.count, 2)
        XCTAssertTrue(home.sample)
        let account = home.accounts[0]
        XCTAssertEqual(account.rateWords, "$0.11 a unit")
        XCTAssertNil(account.ledgerAccount)
        XCTAssertEqual(account.meters[0].dataWords, "60-minute, simulated")
        XCTAssertTrue(account.meters[0].hasInterval)
        XCTAssertEqual(account.meters[1].dataWords, "Bills only")
        XCTAssertEqual(account.meters[1].serves, ["Main building 40%"])
        XCTAssertEqual(account.meters[1].under, "E-FHS")
        XCTAssertEqual(home.places.map(\.label), ["Founders High (demo) · Main building"])
        XCTAssertEqual(home.providers[0].suppliesWords, "Electricity")
        XCTAssertEqual(home.locations.map(\.value), ["FHS"])
    }

    func testSetupFormsCheckTheirFields() {
        var provider = EnergyScreens.ProviderDraft()
        XCTAssertNil(provider.args)
        provider.name = "Demo Gas"
        XCTAssertEqual(provider.args, .object(["p_name": .string("Demo Gas")]))

        var building = EnergyScreens.BuildingDraft()
        building.location = "FHS"
        building.floorArea = "12,000"
        building.yearBuilt = "1700"
        XCTAssertEqual(building.problem, "Write the year built, such as 1998.")
        building.yearBuilt = "1998"
        XCTAssertEqual(building.args?["p_floor_area_sqft"], .number(12000))
        XCTAssertEqual(building.args?["p_year_built"], .number(1998))
        XCTAssertNil(building.args?["p_students"])

        var account = EnergyScreens.AccountDraft()
        account.provider = "Demo Gas"
        account.number = "G-1"
        account.cycleDays = "3"
        XCTAssertNotNil(account.problem)
        account.cycleDays = "30"
        XCTAssertEqual(account.args?["p_commodity"], .string("electricity"))
        XCTAssertEqual(account.args?["p_cycle_days"], .number(30))

        var meter = EnergyScreens.MeterDraft()
        meter.account = "TGE-102"
        meter.number = "E-NEW"
        meter.interval = 15
        meter.place = "Main building|FHS"
        XCTAssertEqual(meter.args?["p_interval_minutes"], .number(15))
        XCTAssertEqual(meter.args?["p_source"], .string("file"))
        XCTAssertEqual(meter.args?["p_sites"], .array([.object(["site": .string("Main building"), "location": .string("FHS"), "share": .number(1)])]))
        meter.interval = 0
        meter.place = ""
        XCTAssertNil(meter.args?["p_interval_minutes"])
        XCTAssertEqual(meter.args?["p_source"], .string("manual"))
        XCTAssertEqual(meter.args?["p_sites"], .array([]))
        meter.multiplier = "0"
        XCTAssertNil(meter.args)
    }

    private let bills = #"""
    {"allowed": true, "can_enter": true, "can_review": true, "can_request": true, "me": "p1",
     "month": {"amount": 93773.90, "received": 7, "flagged": 3, "requested": 0},
     "intake": [{"id": "i1", "file_name": "Texas Gridline bill (demo).pdf", "document": "Texas Gridline bill (demo).pdf", "proposed": {},
                 "proposed_by": null, "received_at": "2026-12-20T18:16:33+00:00", "received_by": "Jordan Vale"}],
     "expected": [{"account_number": "LSG-404", "provider": "Lone Star Gas (demo)", "commodity": "natural_gas", "days_late": 20,
                   "cycle_days": 30, "expected_by": "2026-12-01", "last_bill_ends": "2026-10-22", "sample": true},
                  {"account_number": "TGE-102", "provider": "Texas Gridline Energy (demo)", "commodity": "electricity", "days_late": 0,
                   "cycle_days": 30, "expected_by": "2027-01-25", "last_bill_ends": "2026-12-16", "sample": true}],
     "bills": [{"id": "b1", "account_number": "TGE-102", "provider": "Texas Gridline Energy (demo)", "commodity": "electricity",
                "invoice_number": "TGE-FHS-18", "period_start": "2026-11-17", "period_end": "2026-12-16", "usage": 303458, "demand": 966,
                "amount": 33380.38, "due_on": "2027-01-06", "estimated_read": false, "source": "simulated", "status": "Flagged",
                "requisition": null, "ready": true,
                "lines": [{"kind": "late_fee", "description": "Late payment charge (demo)", "amount": 187.40}],
                "findings": [{"kind": "bill_late_fee", "title": "Late fee of $187.40", "description": "This bill carries a late fee.",
                              "status": "Open", "est": 187}]},
               {"id": "b2", "account_number": "DCW-2207", "provider": "Demo City Water (demo)", "commodity": "water",
                "period_start": "2026-11-13", "period_end": "2026-12-13", "amount": 512, "status": "Payment requested",
                "requisition": "REQ-0042", "ready": true, "lines": [], "findings": []},
               {"id": "b3", "account_number": "LSG-404", "provider": "Lone Star Gas (demo)", "commodity": "natural_gas",
                "period_start": "2026-09-22", "period_end": "2026-10-22", "amount": 1200, "status": "Entered", "ready": false,
                "lines": [], "findings": [{"title": "Done", "description": "", "status": "Resolved"}]}]}
    """#

    func testBillsReadAndEveryPaymentStepStaysOnTheWebsite() {
        let home = EnergyScreens.BillsHome(json: json(bills))
        XCTAssertTrue(home.allowed)
        XCTAssertTrue(home.canEnter)
        XCTAssertEqual(home.late.map(\.accountNumber), ["LSG-404"])
        XCTAssertEqual(home.late[0].stateWords, "20 days late")
        XCTAssertEqual(home.expected[1].stateWords, "On time")
        XCTAssertEqual(home.count("Flagged"), 1)
        XCTAssertEqual(home.bills(status: "Payment requested").map(\.id), ["b2"])
        XCTAssertEqual(home.bills(status: nil).count, 3)
        XCTAssertTrue(home.headline.contains("1 document waits to be keyed."))
        XCTAssertTrue(home.headline.contains("Nothing is paid from here."))

        let flagged = home.bills[0]
        XCTAssertEqual(flagged.periodWords, "Nov 17, 2026 to Dec 16, 2026")
        XCTAssertEqual(flagged.amountWords, "$33,380.38")
        XCTAssertEqual(flagged.checksWords, "1 to look at")
        XCTAssertTrue(flagged.nextWords.hasSuffix(EnergyScreens.onWebsite))
        XCTAssertTrue(home.bills[1].nextWords.contains("REQ-0042"))
        XCTAssertFalse(home.bills[1].nextWords.contains(EnergyScreens.onWebsite))
        XCTAssertTrue(home.bills[2].nextWords.hasPrefix("It needs the provider's vendor and an account code"))
        XCTAssertEqual(home.bills[2].checksWords, "Reviewed")
        XCTAssertEqual(home.intake[0].fieldsWords, "Not started.")
    }

    func testABillPhotoAndARejectionSendOnlyWhatTheyShould() {
        XCTAssertNil(EnergyScreens.rejectArgs(intake: "i1", note: "no"))
        XCTAssertEqual(EnergyScreens.rejectArgs(intake: "i1", note: " A water notice, not a bill. "),
                       .object(["p_intake": .string("i1"), "p_note": .string("A water notice, not a bill.")]))
        let sha = String(repeating: "a", count: 64)
        guard let doc = UploadedDocument(sha256: sha, ext: "pdf") else { return XCTFail("the document is not read") }
        XCTAssertEqual(EnergyScreens.uploadArgs(doc, name: "Bill.pdf"),
                       .object(["p_doc": .object(["sha256": .string(sha), "ext": .string("pdf")]), "p_file_name": .string("Bill.pdf")]))
        XCTAssertTrue(EnergyScreens.uploadedWords(json(#"{"allowed": true, "id": "i9"}"#)).hasPrefix("Received."))
        XCTAssertEqual(EnergyScreens.uploadedWords(json(#"{"allowed": false, "reason": "This exact file was already received on Dec 20."}"#)),
                       "This exact file was already received on Dec 20.")
    }

    private let budget = #"""
    {"allowed": true, "can_set": true, "fiscal_year_starts": "2026-09-01",
     "totals": {"actual": 270436, "budget_year": 1039200, "budget_to_date": 259800},
     "weather": {"days": 561, "latest": "2026-12-21", "sample": true, "stations": 1},
     "forecast_total": {"low": 75379, "high": 84972, "without": 5, "accounts": 6, "expected": 78659},
     "sites": [{"id": "s1", "label": "Riverbend Elementary (demo)", "name": "Main building", "location_key": "RBE", "actual": 28535,
                "budget_to_date": 26100, "budget_year": 104400, "variance_pct": 9.3, "sample": true, "weather_station": null},
               {"id": "s2", "label": "Pecan Grove Elementary (demo)", "name": "Main building", "location_key": "PGE", "actual": 20000,
                "budget_to_date": 20400, "variance_pct": -2, "sample": true, "weather_station": "DEMO-SIM"}],
     "forecast": [{"account_number": "TGE-102", "provider": "Texas Gridline Energy (demo)", "commodity": "electricity",
                   "expected": 29487, "low": 28886, "high": 30594, "basis": "The bill for the same month last year."},
                  {"account_number": "DCW-2207", "provider": "Demo City Water (demo)", "commodity": "water", "expected": null}]}
    """#

    func testTheBudgetReadsAgainstEachBuilding() {
        let home = EnergyScreens.BudgetHome(json: json(budget))
        XCTAssertTrue(home.allowed)
        XCTAssertEqual(home.over.map(\.id), ["s1"])
        XCTAssertEqual(home.sites[0].varianceWords, "Over by 9.3%")
        XCTAssertEqual(home.sites[0].tone, "bad")
        XCTAssertEqual(home.sites[1].varianceWords, "Under by 2%")
        XCTAssertEqual(home.sites[1].tone, "ok")
        XCTAssertEqual(home.againstWords, "Over by $10,636")
        XCTAssertTrue(home.headline.contains("Sep 1, 2026"))
        XCTAssertEqual(home.forecast[0].rangeWords, "$28,886 to $30,594")
        XCTAssertEqual(home.forecast[1].rangeWords, "No forecast")
        XCTAssertTrue(home.forecast[1].basisWords.hasPrefix("Fewer than 15 months"))
        XCTAssertEqual(home.forecastWithout, 5)
        XCTAssertEqual(home.sites[0].place.id, "Main building|RBE")
    }

    func testSettingABudgetAndAWeatherStation() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let day = GameTickets.date("2027-01-20T18:00:00+00:00")!
        var draft = EnergyScreens.BudgetDraft(month: day)
        draft.place = "Main building|RBE"
        draft.amount = "abc"
        XCTAssertNil(draft.args(calendar: calendar))
        draft.amount = "$8,200"
        XCTAssertEqual(draft.args(calendar: calendar), .object(["p_location_key": .string("RBE"), "p_site": .string("Main building"),
                                                               "p_commodity": .string("electricity"), "p_month": .string("2027-01-01"),
                                                               "p_amount": .number(8200)]))
        var weather = EnergyScreens.WeatherDraft()
        XCTAssertNil(weather.args)
        weather.place = "Main building|PGE"
        weather.station = " KSGR "
        XCTAssertEqual(weather.args, .object(["p_location_key": .string("PGE"), "p_site": .string("Main building"), "p_station": .string("KSGR")]))
    }

    func testWords() {
        XCTAssertEqual(EnergyScreens.money(1234.6), "$1,235")
        XCTAssertEqual(EnergyScreens.money(1234.5, cents: true), "$1,234.50")
        XCTAssertEqual(EnergyScreens.trim(794039), "794,039")
        XCTAssertEqual(EnergyScreens.shortDay("2026-12-01"), "Dec 1, 2026")
        XCTAssertEqual(EnergyScreens.shortDay("soon"), "soon")
        XCTAssertEqual(EnergyScreens.commodityWords("chilled_water"), "Chilled water")
        XCTAssertEqual(EnergyScreens.kindWords("simultaneous_heat_cool"), "Heating and cooling")
        XCTAssertEqual(EnergyScreens.kindWords("new_rule"), "New rule")
        XCTAssertEqual(EnergyScreens.readingWords(0, unit: "on/off"), "Off")
        XCTAssertEqual(EnergyScreens.number(.string("12.5")), 12.5)
        XCTAssertNil(EnergyScreens.number(.null))
        XCTAssertEqual(EnergyScreens.savedWords(.object(["allowed": .bool(true)]), done: "Saved.").words, "Saved.")
        XCTAssertFalse(EnergyScreens.savedWords(.object(["allowed": .bool(false), "reason": .string("No.")]), done: "Saved.").ok)
    }
}
