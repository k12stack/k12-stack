import XCTest
@testable import K12StackCore

/// The Information Technology Stack's screens on the phone (0298): each screen's answer read from the server, the
/// forms' arguments for the website's own functions, the IT Director's approval on the decision card with Face ID,
/// and that placing an order and a collector's setup code stay on the website.
final class TechnologyScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func call(_ form: TechnologyScreens.Form, _ values: [String: String]) -> [TechnologyScreens.Step]? {
        form.calls(values)
    }

    // MARK: Overview

    func testTheOverviewCountsAndListsWhatIsUrgent() {
        let o = TechnologyScreens.Overview(json: json(#"""
        {"allowed": true, "open": 13, "urgent": 3, "at_risk": 0, "resolved": 8, "not_dispatched": 7, "past_response": 13,
         "waiting_director": 1, "low_supplies": 2,
         "most_urgent": [{"id": "IT-1004", "sla": "Breached", "title": "Gym access point offline", "campus": "Founders High (demo)", "status": "In progress", "priority": "Critical"}],
         "by_campus": [{"open": 3, "campus": "Founders High (demo)"}],
         "purchases": [{"id": "REQ-1010", "stage": "department", "title": "Restock: Toner", "amount": 1068.00}],
         "ticket_form": {"categories": ["Device", "Network"], "priorities": ["Low", "Medium", "High", "Critical"],
                         "campuses": [{"key": "FHS", "name": "Founders High (demo)"}], "locations": [{"key": "IT-DEPOT", "name": "Technology depot (demo)"}],
                         "devices": [{"key": "CB-1", "name": "Chromebook"}], "can_request_for": true, "can_manage_devices": true,
                         "staff": [{"id": "p1", "name": "Demo Field Technician", "role": "Specialist"}]}}
        """#))
        XCTAssertEqual(o.open, 13)
        XCTAssertEqual(o.openWords, "7 not dispatched")
        XCTAssertEqual(o.mostUrgent.first?.campus, "Founders High")
        XCTAssertEqual(o.mostUrgent.first?.detailWords, "Founders High · Critical · past due")
        XCTAssertEqual(o.mostUrgent.first?.tone, "bad")
        XCTAssertEqual(o.byCampus.first?.campus, "Founders High")
        XCTAssertEqual(o.purchases.first?.stageWords, "Waiting for the IT Director")
        XCTAssertEqual(o.ticketForm.campuses.first?.label, "Founders High")
        XCTAssertEqual(o.ticketForm.devices.first?.label, "CB-1 · Chromebook")
        XCTAssertTrue(o.ticketForm.canManageDevices)

        let form = TechnologyScreens.newTicketForm(o.ticketForm)
        XCTAssertNil(call(form, ["priority": "Medium"]), "A ticket says what the problem is")
        let step = call(form, ["title": "Projector won't power on", "priority": "High", "campus": "FHS", "category": "Device", "to": "p1"])?.first
        XCTAssertEqual(step?.call, .create_it_ticket)
        XCTAssertEqual(step?.args["p_title"]?.string, "Projector won't power on")
        XCTAssertEqual(step?.args["p_priority"]?.string, "High")
        XCTAssertEqual(step?.args["p_location_key"]?.string, "FHS")
        XCTAssertEqual(step?.args["p_assign_to"]?.string, "p1")
        XCTAssertEqual(step?.args["p_channel"]?.string, "iPhone app")
        XCTAssertEqual(step?.args["p_requester"], .null, "Blank is for yourself")
        XCTAssertEqual(call(TechnologyScreens.newTicketForm(o.ticketForm, device: "CB-1"), ["title": "Cracked", "priority": "Low", "device": "CB-1"])?.first?.args["p_device_key"]?.string, "CB-1")
    }

    // MARK: Tickets and one device (0786)

    func testEveryTicketIsSearchedAndPagedOnTheServer() {
        var f = ITTicketFilter()
        XCTAssertEqual(f.args["p_show"]?.string, "Open")
        XCTAssertEqual(f.args["p_q"], .null)
        f.search = " fuser "
        f.page = 3
        XCTAssertEqual(f.args["p_q"]?.string, "fuser")
        XCTAssertEqual(f.args["p_offset"]?.number, 150)
        XCTAssertEqual(f.pages(151), 4)
        let page = ITTicketPage(json: json(#"""
        {"allowed": true, "total": 812, "open": 640, "campuses": [{"id": "c1", "name": "Founders High (demo)"}],
         "rows": [{"id": "IT-7", "title": "Gym speaker hums", "status": "Waiting on parts", "priority": "Low", "sla": "Breached", "device": {"key": "CB-1", "name": "Chromebook"}}]}
        """#))
        XCTAssertEqual(page.total, 812)
        XCTAssertEqual(page.rows.first?.deadline, "Past due")
        XCTAssertEqual(page.campuses.first?.name, "Founders High")
    }

    func testADeviceIsChangedMovedAndRetired() {
        let d = TechnologyScreens.Device(json: json(#"""
        {"allowed": true, "may_change": true, "tag": "CB-1", "name": "Chromebook", "category": "Chromebook", "location": "RBE", "site": "Riverbend Elementary (demo)", "assigned": "Cart 1",
         "serial": "SN-1", "purchased": "2026-08-01", "cost": 1250, "life_years": 4, "status": "In service", "checked_out": true, "open_tickets": 2,
         "locations": [{"key": "RBE", "name": "Riverbend Elementary (demo)"}, {"key": "FHS", "name": "Founders High (demo)"}]}
        """#))
        XCTAssertEqual(d.place, "Riverbend Elementary · Cart 1")
        XCTAssertEqual(d.statusWords, "In service, checked out to a student")
        let form = TechnologyScreens.changeDeviceForm(d)
        var v = SafetyScreens.values(form.fields)
        XCTAssertEqual(v["cost"], "1250", "Typed back as a number, with no comma")
        v["location"] = "FHS"
        v["assigned"] = ""
        let step = call(form, v)?.first
        XCTAssertEqual(step?.call, .change_device)
        XCTAssertEqual(step?.args["p_tag"]?.string, "CB-1")
        XCTAssertEqual(step?.args["p_changes"]?["location"]?.string, "FHS")
        XCTAssertEqual(step?.args["p_changes"]?["assigned"], .null, "A cleared answer is cleared on file")
        XCTAssertNil(call(TechnologyScreens.retireDeviceForm(d), [:]), "Retiring says why")
        XCTAssertEqual(call(TechnologyScreens.retireDeviceForm(d), ["why": "Broken"])?.first?.args["p_changes"]?["status"]?.string, "Retired")
        XCTAssertEqual(TechnologyScreens.findArgs(" ", show: "Retired")["p_q"], .null)
    }

    // MARK: Equipment

    func testEquipmentReadsTheSearchAndSendsTheFilters() {
        let page = TechnologyScreens.EquipmentPage(json: json(#"""
        {"allowed": true, "total": 2658,
         "rows": [{"age": 12.4, "ref": "n1", "tag": "ASP23-MDF-DS1", "name": "Catalyst 3850-12XS", "site": "Aspen Elementary (demo)", "model": "Catalyst 3850-12XS",
                   "score": 95, "due_fy": 2023, "serial": "DS8802700", "source": "network", "status": "Up", "repairs": 0, "assigned": "MDF",
                   "category": "Network", "purchased": "2014-08-15", "life_years": 8, "warranty_ends": "2019-08-15", "replacement_cost": 15000,
                   "flag": "Past expected life"}],
         "facets": {"flag": [{"n": 1344, "v": "Past expected life"}], "site": [{"n": 42, "v": "Aspen Elementary (demo)"}], "category": [{"n": 538, "v": "Network"}]},
         "summary": {"count": 2658, "value": 4865300, "due_next": 279, "past_life": 1344, "warranty_90": 63, "due_next_cost": 490070, "past_life_cost": 2790970, "warranty_expired": 1471}}
        """#))
        let r = page.rows[0]
        XCTAssertTrue(r.isNetwork)
        XCTAssertEqual(r.site, "Aspen Elementary")
        XCTAssertEqual(r.ageWords, "12.4 of 8 years")
        XCTAssertEqual(r.flagTone, "bad")
        XCTAssertEqual(r.warrantyWords(today: "2026-12-22"), "Expired")
        XCTAssertEqual(TechnologyScreens.big(page.value), "$4.9M")
        XCTAssertEqual(TechnologyScreens.big(page.dueNextCost), "$490K")
        XCTAssertEqual(TechnologyScreens.big(950), "$950")

        var f = TechnologyScreens.EquipmentFilter()
        XCTAssertEqual(f.args["p_q"], .null)
        XCTAssertEqual(f.args["p_sort"]?.string, "score")
        f.search = " ASP23 "
        f.flag = "Past expected life"
        f.page = 2
        XCTAssertEqual(f.args["p_q"]?.string, "ASP23")
        XCTAssertEqual(f.args["p_flag"]?.string, "Past expected life")
        XCTAssertEqual(f.args["p_offset"]?.number, 100)
        XCTAssertEqual(f.pages(2658), 54)
    }

    func testAddingADeviceSendsTheWebsitesFields() {
        let form = TechnologyScreens.addDeviceForm(locations: [TechnologyScreens.Option("RBE", "Riverbend Elementary")])
        XCTAssertNil(call(form, ["tag": "CB-9", "name": "Chromebook"]), "The purchase date is needed")
        let step = call(form, ["tag": "CB-9", "name": "Chromebook", "category": "Chromebook", "purchased": "2026-08-01", "location": "RBE",
                               "replacement": "320", "life": "5"])?.first
        XCTAssertEqual(step?.call, .save_device)
        XCTAssertEqual(step?.args["p_key"]?.string, "CB-9")
        XCTAssertEqual(step?.args["p_replacement_cost"]?.number, 320)
        XCTAssertEqual(step?.args["p_life_years"]?.number, 5)
        XCTAssertEqual(step?.args["p_status"]?.string, "In service")
        XCTAssertEqual(step?.args["p_cost"], .null)
    }

    // MARK: Supplies

    func testSuppliesOfferWhatTheWebsiteOffers() {
        let s = TechnologyScreens.Supplies(json: json(#"""
        {"allowed": true, "can_request": true, "can_adjust": false,
         "items": [{"key": "T-TONER", "name": "Toner, HP 58A", "on_hand": 5, "reorder_point": 6, "reorder_qty": 12, "used90": 9, "cover_days": 4,
                    "lead_days": 7, "unit_cost": 89, "open_req": null, "action": "restock", "suggested_reorder_point": 8,
                    "rec": {"tone": "bad", "verdict": "Reorder now", "summary": "Order 12.", "reasons": [{"ok": false, "text": "Cover: 4 days."}]}},
                   {"key": "T-CAT6", "name": "Cat6 patch cable", "on_hand": 176, "reorder_point": 60, "reorder_qty": 200, "used90": 24, "cover_days": 660,
                    "lead_days": 7, "unit_cost": 2.8, "open_req": null, "action": null, "rec": {"tone": "ok", "verdict": "Healthy", "reasons": []}}],
         "used": [{"ticket": "IT-1020", "supply": "Charger", "qty": 1, "unit_cost": 18.5, "by": "Demo Field Technician", "at": "2026-12-07T03:04:53+00:00"}]}
        """#))
        XCTAssertEqual(s.needAction.map(\.key), ["T-TONER"])
        XCTAssertEqual(s.reorderNow, 1)
        XCTAssertTrue(s.items[0].short)
        XCTAssertEqual(s.items[0].stockWords, "5 on hand · reorder at 6")
        XCTAssertTrue(s.mayRequest(s.items[0]))
        XCTAssertFalse(s.mayAdjust(s.items[0]), "Adjusting needs its own permission")
        XCTAssertEqual(s.used.first?.words, "1 used on IT-1020 · $18.50 · Field Technician, Dec 7, 2026")

        let restock = call(TechnologyScreens.restockForm(s.items[0]), ["qty": "12"])?.first
        XCTAssertEqual(restock?.call, .request_restock)
        XCTAssertEqual(restock?.args["p_item_key"]?.string, "T-TONER")
        XCTAssertEqual(restock?.args["p_qty"]?.number, 12)
        XCTAssertNil(call(TechnologyScreens.restockForm(s.items[0]), ["qty": "0"]))

        let adjust = call(TechnologyScreens.adjustForm(s.items[0]), ["on_hand": "4", "point": "8", "qty": "12"])?.first
        XCTAssertEqual(adjust?.call, .adjust_it_stock)
        XCTAssertEqual(adjust?.args["p_reorder_point"]?.number, 8)
        XCTAssertEqual(TechnologyScreens.adjustForm(s.items[0]).fields.first { $0.name == "point" }?.value, "8", "The suggested reorder point comes first")
    }

    // MARK: Replacement plan

    func testTheReplacementPlanFoldsCategoriesAndAsksWhyForAnUnderfundedPlan() {
        let r = TechnologyScreens.Replacement(json: json(#"""
        {"allowed": true, "can_build": true, "can_archive": true, "can_adopt": false,
         "forecast": {"current_fy": 2027, "backlog": {"cost": 2790970, "count": 1344, "critical": 71},
                      "backlog_by_category": {"Network": 1860500, "Server": 48000, "Chromebook": 310},
                      "years": [{"fy": 2027, "cost": 490070, "count": 279, "by_category": {"Wireless": 163800, "Laptop": 1100}},
                                {"fy": 2028, "cost": 404600, "count": 362, "by_category": {"Power": 35400}}],
                      "by_site": [{"site": "Founders High (demo)", "backlog": 40, "backlog_cost": 100000, "due_cost": 50000}], "top_risk": []},
         "plans": [{"id": "RP-101", "name": "Test", "status": "Draft", "start_fy": 2027, "strategy": "Risk first", "annual_budget": 500000, "horizon_years": 3,
                    "created_at": "2026-12-22T04:13:50+00:00",
                    "summary": {"items": 2469, "years": [{"fy": 2027, "count": 70, "budget": 500000, "planned": 499850}], "funded": 1499840,
                                "unfunded": 2696920, "unfunded_count": 2148, "needed_per_year": 1399000, "backlog_cleared_fy": null},
                    "recommendation": {"tone": "bad", "verdict": "Underfunded", "summary": "Raise the yearly budget.", "reasons": []}}]}
        """#))
        let f = r.forecast
        XCTAssertEqual(f.years.map(\.label), ["Backlog", "FY2027", "FY2028"])
        XCTAssertEqual(f.years[0].groups, [1860500, 0, 0, 48000, 310])
        XCTAssertEqual(f.years[1].groups, [0, 163800, 0, 0, 1100])
        XCTAssertEqual(f.due5, 894670)
        XCTAssertEqual(f.needPerYear, 738000)
        XCTAssertEqual(f.bySite.first?.site, "Founders High")
        let p = r.plans[0]
        XCTAssertEqual(p.budgetWords, "$500,000 a year for 3 years, starting FY2027")
        XCTAssertEqual(p.backlogWords, "Not in this plan")
        XCTAssertTrue(p.adoptNeedsReason)
        XCTAssertNil(call(TechnologyScreens.adoptForm(p), [:]), "Adopting against the recommendation needs a reason")
        let adopt = call(TechnologyScreens.adoptForm(p), ["note": "The board added funds."])?.first
        XCTAssertEqual(adopt?.call, .adopt_replacement_plan)
        XCTAssertEqual(adopt?.args["p_note"]?.string, "The board added funds.")
        XCTAssertEqual(call(TechnologyScreens.archiveForm(p), [:])?.first?.args["p_plan"]?.string, "RP-101")

        let build = call(TechnologyScreens.buildPlanForm(f), ["name": "FY2027 refresh", "budget": "738,000", "years": "5", "order": "Risk first"])?.first
        XCTAssertEqual(build?.call, .create_replacement_plan)
        XCTAssertEqual(build?.args["p_annual_budget"]?.number, 738000)
        XCTAssertEqual(build?.args["p_years"]?.number, 5)
    }

    // MARK: Purchasing

    func testPurchasingSaysWhoIsNextAndOpensTheDecisionCard() {
        let p = TechnologyScreens.Purchasing(json: json(#"""
        {"allowed": true, "can_approve": true, "finance": false, "can_place": false, "can_receive": true,
         "requests": [{"id": "REQ-1010", "title": "Restock: Toner", "amount": 1068, "status": "Awaiting department approval", "stage": "department",
                       "vendor": "Gulf Coast Print Supply (demo)", "account": "Technology supplies (demo)", "qty": 12, "unit_cost": 89,
                       "todo": "technology.requisitions|Approve a department purchase:REQ-1010",
                       "rec": {"tone": "ok", "verdict": "Approve", "summary": "Fits the budget.", "reasons": [{"ok": true, "text": "Budget: fine."}]}},
                      {"id": "REQ-1011", "title": "Restock: SFP+", "amount": 648, "status": "Pending approval", "stage": "finance"},
                      {"id": "REQ-1012", "title": "Restock: HDMI", "amount": 474, "status": "PO issued", "stage": "order", "po": "PO-2305"},
                      {"id": "REQ-1013", "title": "Restock: Mice", "amount": 90, "status": "PO issued", "stage": "ordered", "po": "PO-2306"}]}
        """#))
        let dept = p.at("department")[0]
        XCTAssertEqual(dept.detailWords, "Gulf Coast Print Supply · Technology supplies · 12 at $89.00")
        XCTAssertEqual(dept.stepsDone, 1)
        let item = try! XCTUnwrap(dept.workItem)
        XCTAssertEqual(item.source, "technology.requisitions")
        XCTAssertEqual(item.key, "Approve a department purchase:REQ-1010")
        XCTAssertEqual(Decision.record(item), "REQ-1010")
        XCTAssertNil(p.waitingWords(dept))
        XCTAssertEqual(p.waitingWords(p.at("finance")[0]), "Waiting for Purchasing in the Business Office.")
        XCTAssertEqual(p.waitingWords(p.at("order")[0]), "Waiting for someone with IT purchasing rights.")
        XCTAssertNil(p.at("order")[0].workItem, "Placing the order stays on the website")
        XCTAssertTrue(TechnologyScreens.orderOnWebsite.contains("website"))

        let receive = try! XCTUnwrap(TechnologyScreens.receiveForm(p.at("ordered")[0]))
        XCTAssertNotNil(receive.confirm)
        XCTAssertEqual(call(receive, [:])?.first?.call, .receive_po)
        XCTAssertEqual(call(receive, [:])?.first?.args["p_po"]?.string, "PO-2306")
        XCTAssertNil(TechnologyScreens.receiveForm(p.at("finance")[0]), "Nothing to receive without an order")
    }

    func testTheITDirectorApprovesADepartmentPurchaseWithFaceID() {
        let item = WorkItem(source: "technology.requisitions", stack: "technology", key: "Approve a department purchase:REQ-1010",
                            title: "Approve a department purchase: Restock: Toner", detail: "", due: nil, link: nil)
        let d = try! XCTUnwrap(Decision.make(for: item, tone: "ok", recommend: "approve"))
        let approve = try! XCTUnwrap(d.option(.approve))
        let hold = try! XCTUnwrap(d.option(.hold))
        let back = try! XCTUnwrap(d.option(.decline))
        XCTAssertTrue(approve.faceID, "A department's money approval takes Face ID (0273)")
        XCTAssertFalse(hold.faceID || back.faceID)
        XCTAssertEqual(approve.call, .approve_department_requisition)
        XCTAssertNil(hold.call)
        XCTAssertTrue(back.needsReason)
        XCTAssertEqual(Decision.args(approve, item: item, reason: ""), .object(["p_req": .string("REQ-1010")]))
        XCTAssertEqual(Decision.args(back, item: item, reason: "Wrong toner"), .object(["p_req": .string("REQ-1010"), "p_reason": .string("Wrong toner")]))
        XCTAssertEqual(d.recommended, .approve)
        XCTAssertNil(OnTheWebsite.reason(for: item.source, key: item.key), "It is decided on the phone")
    }

    // MARK: Network

    func testTheCommandCenterReadsAlertsCampusesAndPower() {
        let o = TechnologyScreens.NetOverview(json: json(#"""
        {"allowed": true, "demo": true, "can_manage": true, "health": 97.4, "availability": 99.991,
         "counts": {"up": 2621, "down": 4, "sites": 49, "total": 2638, "clients": 28496, "degraded": 1, "maintenance": 0, "unreachable": 12},
         "wan": {"mbps": 101565, "capacity": 282000}, "ups": {"low": 187, "total": 242, "on_battery": 1, "battery_due": 69},
         "incidents": [{"id": "e1", "kind": "Down", "node": "n1", "site": "Founders High (demo)", "closet": "IDF-3", "ticket": null, "message": "Switch stopped responding.",
                        "hostname": "FHS-IDF3-SW1", "severity": "Critical", "node_kind": "Access switch", "started_at": "2026-12-22T03:43:14+00:00", "suppressed": 12, "acknowledged": false}],
         "sites": [{"id": "s2", "key": "BBE", "name": "Bluebonnet Elementary (demo)", "nodes": 42, "down": 0, "degraded": 0, "on_battery": 0, "clients": 400, "lat": 29.5, "lng": -95.6},
                   {"id": "s1", "key": "ASP23", "name": "Aspen Elementary (demo)", "nodes": 42, "down": 1, "degraded": 0, "on_battery": 0, "clients": 466}],
         "top_links": [{"a": "DC-CORE-2", "b": "RID36-MDF-DS1", "id": "l1", "site": "Ridgemont High (demo)", "util": 93, "media": "WAN", "speed_mbps": 1000}],
         "ups_watch": []}
        """#))
        XCTAssertEqual(o.incidents.first?.placeWords, "Founders High · IDF-3 · Access switch")
        XCTAssertEqual(o.incidents.first?.foldedWords, "12 dependent alerts folded in")
        XCTAssertEqual(o.incidents.first?.tone, "bad")
        XCTAssertEqual(o.sitesProblemsFirst.map(\.key), ["ASP23", "BBE"])
        XCTAssertEqual(o.sites.first?.lat, 29.5)
        XCTAssertEqual(o.sitesProblemsFirst.first?.words, "42 devices · 466 clients · 1 down")
        XCTAssertEqual(o.topLinks.first?.tone, "bad")
        XCTAssertEqual(o.topLinks.first?.words, "DC-CORE-2 to RID36-MDF-DS1 · 1 Gbps WAN")
        XCTAssertEqual(o.upWords, "2621 of 2638 devices up")

        let ack = call(TechnologyScreens.ackForm("e1", hostname: "FHS-IDF3-SW1"), [:])?.first
        XCTAssertEqual(ack?.call, .net_ack)
        XCTAssertEqual(ack?.args["p_event"]?.string, "e1")
        XCTAssertEqual(call(TechnologyScreens.netTicketForm("e1", hostname: "FHS-IDF3-SW1"), [:])?.first?.call, .net_open_ticket)

        let args = TechnologyScreens.netSearchArgs(search: "", site: "s1", kind: "Access point", status: "", page: 1)
        XCTAssertEqual(args["p_q"], .null)
        XCTAssertEqual(args["p_site"]?.string, "s1")
        XCTAssertEqual(args["p_offset"]?.number, 50)
    }

    func testADeviceShowsWhatTheInspectorShowsAndGoesIntoMaintenance() {
        let n = TechnologyScreens.Node(json: json(#"""
        {"allowed": true, "can_manage": true,
         "node": {"id": "n1", "ip": "10.24.3.11", "mac": "9C811EE6906C", "kind": "Access switch", "rack": "R1", "role": "Access", "model": "CX 6300M", "vendor": "Aruba",
                  "closet": "IDF-3", "serial": "SW2214496", "status": "Down", "temp_c": 38.08, "firmware": "10.13.1010", "hostname": "FHS-IDF3-SW1",
                  "ports_up": 41, "ports_total": 52, "poe_used_w": 449.2, "poe_budget_w": 740, "latency_ms": 2.676, "cpu_pct": 8.9,
                  "status_since": "2026-12-22T03:43:14+00:00", "purchased": "2020-07-12", "warranty_ends": "2030-05-17", "replacement_cost": 4200, "notes": "kept off the phone"},
         "site": {"name": "Founders High (demo)"},
         "path": [{"id": "c1", "kind": "Core", "status": "Up", "hostname": "DC-CORE-1"}, {"id": "n1", "kind": "Access switch", "status": "Down", "hostname": "FHS-IDF3-SW1"}],
         "uptime": {"7 days": 99.775, "30 days": 99.947, "24 hours": 98.423},
         "children": {"UPS": 1, "Access point": 3},
         "ups": {"id": "u1", "hostname": "FHS-IDF3-UPS", "projected_min": 6, "rec": {"tone": "warn", "verdict": "Replace battery", "summary": "Under 10 minutes.", "reasons": []}},
         "ups_self": null, "protects": null,
         "lifecycle": {"tone": "ok", "verdict": "Keep", "summary": "Within its life.", "reasons": []},
         "links": [{"id": "l1", "port": "1/1/49", "util": 34, "media": "Fiber", "other": "FHS-MDF-DS1", "speed": 10000, "other_id": "d1", "other_port": "1/1/5", "carrier": null}],
         "events": [{"id": "e1", "kind": "Down", "message": "Switch stopped responding.", "ended_at": null, "hostname": "FHS-IDF3-SW1", "upstream": false, "started_at": "2026-12-22T03:43:14+00:00"},
                    {"id": "e0", "kind": "Config change", "message": "Saved.", "ended_at": null, "hostname": "FHS-IDF3-SW1", "upstream": false, "started_at": "2026-12-20T03:43:14+00:00"}]}
        """#))
        XCTAssertEqual(n.placeWords, "Access switch · Founders High · IDF-3 · rack R1")
        XCTAssertEqual(n.details.first { $0.label == "Ports up" }?.value, "41 of 52")
        XCTAssertEqual(n.details.first { $0.label == "PoE used" }?.value, "449 of 740 W")
        XCTAssertEqual(n.details.first { $0.label == "Behind it" }?.value, "3 access points, 1 ups")
        XCTAssertFalse(n.details.contains { $0.value.contains("kept off") }, "Notes the website doesn't show stay off the phone")
        XCTAssertEqual(n.openEvents.map(\.id), ["e1"], "A configuration change takes no ticket")
        XCTAssertEqual(n.upsHost, "FHS-IDF3-UPS")
        XCTAssertEqual(n.upsMinutes, 6)
        XCTAssertFalse(n.upsSelf)
        XCTAssertEqual(n.links.first?.words, "1/1/49 to 1/1/5 · Fiber · 10 Gbps · 34% used")
        XCTAssertEqual(n.uptimeWords(n.uptime24), "98.42%")

        let m = TechnologyScreens.maintenanceForm(n)
        XCTAssertNotNil(m.confirm)
        XCTAssertEqual(call(m, [:])?.first?.args, .object(["p_node": .string("n1"), "p_on": .bool(true)]))
    }

    func testARealDistrictsNetworkSaysItIsNotWatched() {
        let o = TechnologyScreens.NetOverview(json: json(#"""
        {"allowed": true, "demo": false, "watched": false, "health": null, "availability": null, "counts": {"total": 3, "not_checked": 3, "sites": 1},
         "sites": [{"id": "s1", "key": "NES", "name": "Northside Elementary", "nodes": 3}], "ups_watch": []}
        """#))
        XCTAssertFalse(o.watched)
        XCTAssertEqual(o.sites.first?.words, "3 devices")
        XCTAssertEqual(TechnologyScreens.statusTone("Not checked"), "")
        let u = TechnologyScreens.UPSList(json: json(#"""
        {"allowed": true, "summary": {"total": 1, "min_runtime": null},
         "rows": [{"id": "u1", "hostname": "NES-UPS1", "capacity_va": null, "load_pct": null, "battery_life_months": 48, "eval": {"protects": 0, "age_months": null, "projected_min": null,
                   "rec": {"verdict": "Add the battery date", "tone": "warn", "summary": "Enter when its battery was installed.", "reasons": []}}}]}
        """#))
        XCTAssertNil(u.minRuntime)
        XCTAssertEqual(u.rows.first?.detailWords, "runtime not reported")
        let n = TechnologyScreens.Node(json: json(#"""
        {"allowed": true, "can_manage": true, "node": {"id": "u1", "hostname": "NES-UPS1", "kind": "UPS", "status": "Not checked"}, "site": {"name": "Northside Elementary"},
         "ups_self": {"capacity_va": null, "battery_installed": null, "battery_life_months": 48}}
        """#))
        XCTAssertTrue(n.notChecked)
        let ups = call(TechnologyScreens.upsForm(n), ["va": "1500", "on": "2024-08-01", "life": "48"])?.first
        XCTAssertEqual(ups?.call, .net_save_ups)
        XCTAssertEqual(ups?.args["p_capacity_va"]?.number, 1500)
        let d = TechnologyScreens.Discovery(json: json(#"""
        {"allowed": true, "can_manage": true, "places": [{"id": "l1", "key": "NES", "name": "Northside Elementary", "on": false, "center": false},
                                                         {"id": "l2", "key": "ADM", "name": "Administration", "on": false, "center": false}], "sites": []}
        """#))
        let save = call(TechnologyScreens.placesForm(d), ["p_l1": "Yes", "p_l2": "No", "center": "l2"])?.first
        XCTAssertEqual(save?.call, .net_save_sites)
        XCTAssertEqual(save?.args["p_locations"], .array([.string("l1")]))
        XCTAssertEqual(save?.args["p_center"]?.string, "l2")
        XCTAssertEqual(TechnologyScreens.statusWords("Not entered"), "Nothing entered yet")
    }

    func testDiscoverySavesRangesAndAppliesOnlyWhatWasPicked() {
        let d = TechnologyScreens.Discovery(json: json(#"""
        {"allowed": true, "demo": true, "can_manage": true, "pending": 14,
         "config": {"ranges": ["10.20.0.0/16"], "exclude": null, "schedule": null, "snmp_version": null},
         "collectors": [{"id": "c1", "name": "Data center collector", "state": "Online", "host": "dc-01", "version": "1.2", "last_seen": "2026-12-21T10:00:00+00:00", "revoked": false}],
         "pending_codes": [{"name": "Annex collector", "expires_at": "2026-12-22T05:00:00+00:00"}],
         "last_run": {"id": "r1", "found": 2645, "new_count": 9, "changed_count": 3, "missing_count": 2, "source": "Sample", "finished_at": "2026-12-22T04:14:23+00:00"}}
        """#))
        XCTAssertEqual(d.schedule, "Daily")
        XCTAssertEqual(d.snmp, "v3")
        XCTAssertEqual(d.pendingCodes.first?.name, "Annex collector")
        XCTAssertEqual(d.lastRun, "r1")
        let save = call(TechnologyScreens.discoveryForm(d), ["ranges": "10.20.0.0/16\n10.30.12.0/24, 10.40.0.0/24", "exclude": "", "snmp": "v3", "schedule": "Weekly"])?.first
        XCTAssertEqual(save?.call, .net_save_discovery_config)
        XCTAssertEqual(save?.args["p_ranges"], .array([.string("10.20.0.0/16"), .string("10.30.12.0/24"), .string("10.40.0.0/24")]))
        XCTAssertEqual(save?.args["p_exclude"], .array([]))
        XCTAssertEqual(call(TechnologyScreens.revokeForm(d.collectors[0]), [:])?.first?.call, .net_revoke_collector)
        XCTAssertTrue(TechnologyScreens.collectorOnWebsite.contains("secret"))

        let found = TechnologyScreens.FoundList(json: json(#"""
        {"allowed": true, "counts": {"New": 1, "Changed": 1, "Missing": 0},
         "rows": [{"id": "f2", "ip": "10.19.2.13", "kind": "Access switch", "site": "Clear Springs High (demo)", "site_id": "s9", "change": "Changed",
                   "hostname": "CLE39-IDF2-SW3", "changes": {"firmware": ["10.13.1010", "10.13.1010-u2"]}},
                  {"id": "f1", "ip": "10.166.41.102", "kind": null, "site": null, "site_id": null, "change": "New", "hostname": "unknown-1", "parent": null, "changes": {}}]}
        """#))
        XCTAssertEqual(found.rows[0].meaning, "firmware: 10.13.1010 to 10.13.1010-u2")
        XCTAssertEqual(found.rows[1].needs, "Choose its campus and kind", "A new device is given what the collector couldn't tell")
        XCTAssertEqual(found.rows[0].needs, "")
        let place = call(TechnologyScreens.placeFoundForm(["f1"], sites: [TechnologyScreens.Option("s9", "Clear Springs High")]), ["site": "s9", "kind": "Server"])?.first
        XCTAssertEqual(place?.call, .net_place_discovered)
        XCTAssertEqual(place?.args["p_kind"]?.string, "Server")
        XCTAssertNil(call(TechnologyScreens.placeFoundForm(["f1"], sites: []), [:]))
        XCTAssertEqual(TechnologyScreens.applyArgs(["f2", "a0"], ignore: false),
                       .object(["p_ids": .array([.string("a0"), .string("f2")]), "p_action": .string("apply")]))
        XCTAssertEqual(TechnologyScreens.appliedWords(json(#"{"allowed": true, "added": 1, "updated": 2, "skipped": 0}"#), ignore: false), "Added 1, updated 2.")
    }

    // MARK: Cybersecurity

    private let cyber = #"""
    {"allowed": true, "can_manage": true,
     "live": {"score": 81.3, "required_met": 20, "required_total": 25, "best_met": 5, "best_total": 9,
              "results": [{"id": "q1", "title": "Coordinator designated", "status": "Met", "category": "Governance", "citation": "Tex. Educ. Code §11.175(d)",
                           "source": "Texas law", "required": true, "check": "coordinator", "applies": true, "evidence": []},
                          {"id": "q2", "title": "Cybersecurity policy", "status": "Not met", "category": "Governance", "citation": "§11.175(b)",
                           "source": "Texas law", "required": true, "check": "policy", "applies": true, "due": "2027-01-31", "fix": "Adopt it.", "evidence": []},
                          {"id": "q3", "title": "Backups tested", "status": "At risk", "category": "Technical safeguards", "citation": "CIS 11",
                           "source": "TEA guidance", "required": false, "check": "backups", "applies": true, "evidence": []}]},
     "history": [], "last_run": null,
     "incidents": [{"id": "i1", "ref": "CI-2026-04", "kind": "Phishing or account takeover", "title": "Mailbox takeover", "summary": "Records forwarded.",
                    "closed_at": null, "detected_at": "2026-10-27T14:10:00+00:00", "recovered_at": "2026-11-13T21:00:00+00:00", "student_data": true,
                    "txcc_final_at": null, "ag_notified_at": null, "tea_reported_at": "2026-10-28T20:30:00+00:00", "texans_affected": 38,
                    "txcc_reported_at": "2026-10-28T20:30:00+00:00", "parents_notified_at": "2026-11-04T18:00:00+00:00"}],
     "training": [{"name": "Demo IT Director", "group_kind": "Coordinator", "course_kind": "AI", "completed_on": "2026-03-02"},
                  {"name": "Trustee, Place 1: Ana (synthetic)", "group_kind": "Trustee", "course_kind": "Cybersecurity", "completed_on": "2026-10-01"}],
     "training_year": {"start": "2026-09-01", "end": "2027-08-31"},
     "staff_training": {"as_of": "2026-11-20", "source": "the district training system", "required": 6840, "completed": 6012},
     "settings": {"erate": true, "coordinator": "p14", "designated_on": "2024-08-01", "coordinator_name": "Demo IT Director", "staff_target_pct": 95, "staff_frequency_months": 12},
     "apps": [{"id": "a1", "name": "AI Writing Coach", "status": "Approved", "vendor": "Scribe Labs", "used_by": "Students", "student_data": true,
               "dpa_signed_on": null, "dpa_expires_on": null, "consent_on_file": false, "consent_required": true}],
     "metrics": {"mfa_pct": {"text": null, "as_of": "2026-11-21", "value": 96.4, "source": "email admin console"},
                 "restore_test_on": {"text": "SIS restored to a test server", "as_of": "2026-07-02", "value": null, "source": "backup console"}},
     "prohibited": [{"id": "x1", "app": "TikTok", "note": "Athletics", "found_on": "2026-11-18", "cleared_on": null, "device_count": 3}]}
    """#

    func testCybersecurityReadsTheChecklistAndTheIncidentClocks() {
        let c = TechnologyScreens.Cyber(json: json(cyber))
        XCTAssertEqual(c.scoreWords, "81.3")
        XCTAssertEqual(c.notMet, 1)
        XCTAssertEqual(c.fixFirst.map(\.id), ["q2", "q3"])
        XCTAssertEqual(c.comingDue(today: "2026-12-22").map(\.id), ["q2"])
        XCTAssertTrue(c.results[1].takesEvidence)
        XCTAssertEqual(c.results[0].workedIn, "Training")
        XCTAssertEqual(c.results[2].sourceWords, "CIS 11 · Best practice, recommended by TEA")
        XCTAssertEqual(c.staffPercent, 87.9)
        XCTAssertEqual(c.trustees, ["Trustee, Place 1: Ana"])
        XCTAssertEqual(c.yearLabel, "2026–27")
        XCTAssertEqual(c.lastYearStart, "2025-09-01")
        XCTAssertEqual(c.openFindings.count, 1)
        XCTAssertEqual(c.apps[0].agreement(today: "2026-12-22").words, "No agreement")
        XCTAssertEqual(c.apps[0].consentWords.words, "Missing")

        let i = c.incidents[0]
        XCTAssertEqual(i.clocks.map(\.step), ["txcc", "tea", "parents", "recovered", "final", "closed"], "Under 250 Texans, no Attorney General notice")
        XCTAssertEqual(i.clocks[0].state(), "done")
        XCTAssertEqual(i.detailWords, "Phishing or account takeover · discovered Oct 27, 2026 · student information involved · 38 people")
        let step = call(TechnologyScreens.incidentStepForm(i, i.clocks[4]), ["at": "2026-11-25T15:00:00Z"])?.first
        XCTAssertEqual(step?.call, .cyber_incident_step)
        XCTAssertEqual(step?.args["p_step"]?.string, "final")
    }

    func testCybersecurityFormsSendTheWebsitesArguments() {
        let c = TechnologyScreens.Cyber(json: json(cyber))
        let restore = TechnologyScreens.metricKinds.first { $0.key == "restore_test_on" }!
        let steps = call(TechnologyScreens.metricForm(restore, c, today: "2026-12-22"), ["text": "SIS restored", "offline": "Immutable cloud copy", "asof": "2026-12-20"])
        XCTAssertEqual(steps?.map(\.call), [.cyber_save_metric, .cyber_save_metric], "A restore test also records the offline copy")
        XCTAssertEqual(steps?.last?.args["p_key"]?.string, "offline_backup")
        XCTAssertEqual(TechnologyScreens.metricWords(restore, c.metrics["restore_test_on"], today: "2026-12-22"), "173 days ago")
        let mfa = TechnologyScreens.metricKinds.first { $0.key == "mfa_pct" }!
        XCTAssertEqual(TechnologyScreens.metricWords(mfa, c.metrics["mfa_pct"], today: "2026-12-22"), "96.4%")

        XCTAssertNil(call(TechnologyScreens.appliesForm(c.results[1]), [:]), "A legal requirement needs a reason not to apply")
        let applies = call(TechnologyScreens.appliesForm(c.results[2]), [:])?.first
        XCTAssertEqual(applies?.args["p_applies"], .bool(false))

        let incident = call(TechnologyScreens.logIncidentForm(), ["title": "Phishing", "kind": "Phishing or account takeover", "detected": "2026-12-22T10:00:00Z",
                                                                  "student": "Yes", "people": "3"])?.first
        XCTAssertEqual(incident?.call, .cyber_log_incident)
        XCTAssertEqual(incident?.args["p_student_data"], .bool(true))
        XCTAssertEqual(incident?.args["p_texans"]?.number, 3)
        XCTAssertNotNil(TechnologyScreens.logIncidentForm().confirm)

        let app = call(TechnologyScreens.appForm(c.apps[0]), ["name": "AI Writing Coach", "used": "Students", "student": "Yes", "consent": "Yes", "collected": "No", "status": "Blocked"])?.first
        XCTAssertEqual(app?.call, .cyber_save_app)
        XCTAssertEqual(app?.args["p_id"]?.string, "a1")
        XCTAssertEqual(app?.args["p_status"]?.string, "Blocked")

        let training = call(TechnologyScreens.trainingForm(c, today: "2026-12-22"), ["group": "Coordinator", "name": "Demo IT Director", "course": "AI", "completed": "2026-12-01"])?.first
        XCTAssertEqual(training?.args["p_person"]?.string, "p14", "The coordinator's own training is tied to the person")

        let settings = call(TechnologyScreens.settingsForm(c, people: []), ["target": "95", "every": "12", "erate": "No"])?.first
        XCTAssertEqual(settings?.args["p_coordinator"]?.string, "p14")
        XCTAssertEqual(settings?.args["p_erate"], .bool(false))
        XCTAssertEqual(call(TechnologyScreens.clearFindingForm(c.prohibited[0]), [:])?.first?.call, .cyber_clear_prohibited)
    }

    // MARK: Team and Automations

    func testTheTeamReadsTheDepartmentAndTheMap() {
        let home = TechnologyScreens.TeamHome(json: json(#"""
        {"allowed": true, "can_manage": false, "can_add": false, "self": true, "can_see_map": false, "department": "technology",
         "department_name": "Information Technology", "me": {"id": "p16", "name": "Demo Field Technician", "title": "Field Technician"},
         "team": [], "candidates": [], "roles": []}
        """#))
        XCTAssertTrue(home.selfOnly)
        XCTAssertEqual(home.me?.id, "p16")
        XCTAssertEqual(home.team.department, "technology")
        XCTAssertEqual(TechnologyScreens.teamMapArgs, .object(["p_app": .string("technology")]))

        let map = TechnologyScreens.TeamMap(json: json(#"""
        {"allowed": true, "campuses": [{"key": "CCE", "lat": 29.57, "lng": -95.6, "name": "Cypress Creek Elementary (demo)", "open": 3}],
         "team": [{"lat": null, "lng": null, "name": "Demo Field Technician", "open": 3, "role": "Specialist", "title": "Field Technician", "person": "p16",
                   "source": null, "sharing": false, "updated_at": null, "working_on": null}]}
        """#))
        XCTAssertEqual(map.team.first?.words, "Not sharing · 3 open")
        XCTAssertTrue(map.sharing.isEmpty)
        XCTAssertEqual(map.campuses.first?.name, "Cypress Creek Elementary")
    }

    func testAutomationsSayHowOftenEachRan() {
        let a = TechnologyScreens.Automations(json: json(#"""
        {"allowed": true, "counts": {"procurement.po.released": {"runs": 5, "last": "2026-12-21T04:04:53+00:00"}},
         "rules": [{"when": "Finance issues the purchase order", "does": "Set the money aside.", "event": "procurement.po.released", "person": true},
                   {"when": "A ticket is opened", "does": "Set the response deadline.", "event": "technology.ticket.opened", "person": false},
                   {"when": "A decision needs a person", "does": "Recommend.", "event": null, "person": true}]}
        """#))
        XCTAssertEqual(a.rules[0].countWords, "Ran 5 times · last Dec 21, 2026")
        XCTAssertEqual(a.rules[1].countWords, "Ran 0 times")
        XCTAssertEqual(a.rules[2].countWords, "")
        XCTAssertTrue(a.rules[0].person)
    }
}
