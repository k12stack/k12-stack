import XCTest
@testable import K12StackCore

/// The Dashboard (Core 0380): goals with their measures, one measure in full, and a leader's goals and targets.
final class DashboardTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let page = #"""
    {"allowed": true, "chosen": false, "max": 12, "tier": "staff", "unavailable": [{"source": "x", "label": "Tickets"}], "can_set_goals": false,
     "says": "My repairs finished on time is better than the four weeks before.", "private": "Only you see your own numbers here.",
     "focus": {"id": "facilities.work:my_past", "text": "Start with WO-1047 at Riverbend Elementary (demo).", "link": "#/work_orders/work-orders"},
     "goals": [{"key": "facilities.ready", "title": "Buildings are ready for class", "serves": "Every day counts", "suggested": false},
               {"key": "core.ready", "title": "Everyone is trained", "suggested": true}],
     "items": [
       {"id": "facilities.work:my_on_time", "label": "My repairs finished on time", "goal": "facilities.ready", "scope": "me", "has": true, "value": "83%", "tone": "ok", "move": "better",
        "change": "Better than the four weeks before: 73%.", "counts": "How it is counted.", "better": "up", "kind": "share", "shown": true, "link": "#/work_orders/work-orders"},
       {"id": "core.everyone:training", "label": "My required training done", "goal": "core.ready", "scope": "me", "has": true, "value": "2 of 3", "tone": "", "counts": "c", "better": "up", "kind": "share", "shown": true},
       {"id": "facilities.work:on_time", "label": "Repairs finished on time", "goal": "facilities.ready", "scope": "unit", "who": "Maintenance", "has": true, "value": "83%", "tone": "warn", "met": false, "move": "better",
        "target": "85%", "target_num": 85, "progress": 0.98, "counts": "c", "better": "up", "kind": "share", "shown": true},
       {"id": "facilities.work:past", "label": "Past deadline", "goal": "facilities.ready", "scope": "unit", "who": "Maintenance", "has": false, "value": "None yet", "tone": "", "waiting": "Nothing recorded yet.",
        "counts": "c", "better": "down", "kind": "count", "shown": false}]}
    """#

    func testMeasuresSitUnderTheirGoals() {
        let p = Dashboard.Page(json: json(page))
        XCTAssertTrue(p.allowed)
        XCTAssertEqual(p.groups.map(\.goal.title), ["Buildings are ready for class", "Everyone is trained"])
        XCTAssertEqual(p.groups[0].items.map(\.id), ["facilities.work:my_on_time", "facilities.work:on_time"])
        XCTAssertEqual(p.groups[0].goal.serves, "Every day counts")
        XCTAssertEqual(p.focus?.text, "Start with WO-1047 at Riverbend Elementary.")
        XCTAssertEqual(p.unavailable, ["Tickets"])
    }

    func testAColorAlwaysHasItsWord() {
        let items = Dashboard.Page(json: json(page)).items
        XCTAssertEqual(items[0].standing, .better)
        XCTAssertNil(items[1].standing, "a number with nothing to compare it with claims nothing")
        XCTAssertEqual(items[2].standing, .closer)
        XCTAssertNil(items[3].standing)
        XCTAssertEqual(items[3].note, "Nothing recorded yet.")
        XCTAssertEqual(items[0].whose, "Yours")
        XCTAssertEqual(items[2].spoken, "Repairs finished on time. Maintenance. 83%. Target 85%. Getting closer")
    }

    func testAChoiceKeepsItsOrderAndCanBeEmptied() {
        let p = Dashboard.Page(json: json(page))
        XCTAssertEqual(p.choice(toggling: "facilities.work:past"), ["facilities.work:my_on_time", "core.everyone:training", "facilities.work:on_time", "facilities.work:past"])
        XCTAssertEqual(p.choice(toggling: "core.everyone:training"), ["facilities.work:my_on_time", "facilities.work:on_time"])
        XCTAssertEqual(Dashboard.choiceArgs([])["p_ids"]?.array, [])
    }

    func testAMeasureInFull() throws {
        let d = try XCTUnwrap(Dashboard.Detail(json: json(#"""
        {"allowed": true, "item": {"id": "a:b", "label": "Repairs finished on time", "goal": "g", "scope": "unit", "who": "Maintenance", "has": true, "value": "83%", "counts": "c", "better": "up", "kind": "share", "target_num": 85},
         "points": [{"from": "2026-10-28", "to": "2026-11-24", "value": 73.3, "says": "73%"}, {"from": "2026-11-25", "to": "2026-12-22", "value": 83.3, "says": "83%"}, {"from": "2026-09-30", "to": "2026-10-27", "value": null, "says": "None"}],
         "goal": {"title": "Buildings are ready", "serves": "Every day counts", "owner": "Pat Lee (synthetic)"}, "feeds": null, "partly": null, "target_note": "Last year ended at 78%.",
         "published": {"says": "26.2 days", "basis": "Middle district.", "url": "https://example.org/report.pdf"}, "private": "It names no one."}
        """#)))
        XCTAssertTrue(d.drawn)
        XCTAssertEqual(d.points[1].short, "Nov 25")
        XCTAssertNil(d.points[2].value)
        XCTAssertEqual(d.targetLine, 85)
        XCTAssertEqual(d.owner, "Pat Lee")
        XCTAssertNil(d.feeds)
        XCTAssertEqual(d.publishedURL?.absoluteString, "https://example.org/report.pdf")
        XCTAssertNil(Dashboard.Detail(json: json(#"{"allowed": false, "reason": "no"}"#)))
    }

    func testALeadersGoalsComeFirstAndATargetIsANumberOrNothing() {
        let b = Dashboard.Board(json: json(#"""
        {"allowed": true, "priorities": [{"id": "p1", "name": "Every day counts"}], "people": [{"id": "u1", "name": "Pat Lee (synthetic)"}],
         "goals": [{"key": "core.ready", "title": "Everyone is trained", "stack": "Everyone", "suggested": true, "can_set": false, "measures": []},
                   {"key": "facilities.ready", "title": "Buildings are ready", "stack": "Facilities", "suggested": false, "can_set": true, "serves": "p1", "serves_name": "Every day counts",
                    "measures": [{"id": "a:b", "label": "On time", "scope": "unit", "better": "up", "kind": "share", "counts": "c", "used": true, "target": 85, "target_says": "85%", "note": "Last year was 78%"},
                                 {"id": "a:c", "label": "Open", "scope": "unit", "better": "none", "kind": "count", "counts": "c", "used": true},
                                 {"id": "a:d", "label": "Plan", "scope": "unit", "better": "up", "kind": "average", "counts": "c", "used": true, "plan_sets": true}]}]}
        """#))
        XCTAssertEqual(b.goals.map(\.key), ["facilities.ready", "core.ready"])
        XCTAssertEqual(b.goals[0].line, "Facilities · helps carry out Every day counts")
        XCTAssertEqual(b.goals[0].measures.map(\.takesTarget), [true, false, false])
        XCTAssertEqual(b.goals[0].measures[0].line, "Target 85%. Last year was 78%")
        XCTAssertEqual(b.people.first?.name, "Pat Lee")
        XCTAssertEqual(Dashboard.targetArgs("a:b", typed: " 90% ", note: "", used: true)?["p_target"]?.number, 90)
        XCTAssertEqual(Dashboard.targetArgs("a:b", typed: "", note: "", used: true)?["p_target"]?.isNull, true)
        XCTAssertNil(Dashboard.targetArgs("a:b", typed: "ninety", note: "", used: true))
    }

    func testAThankYouIsSignedAndNeedsAPersonAndASentence() {
        let t = Dashboard.Thanks(json: json(#"""
        {"allowed": true, "received": [{"id": "t1", "from": "Pat Lee (synthetic)", "title": "Director", "about": "You had the gym leak fixed before first bell.", "on": "2026-12-18"}],
         "people": [{"id": "u1", "name": "Sam Ortiz (demo)", "title": "HVAC Technician"}, {"id": "u2", "name": "Lee Park"}]}
        """#))
        XCTAssertEqual(t.received.first?.signed, "Pat Lee, Director")
        XCTAssertEqual(t.people.map(\.name), ["Sam Ortiz, HVAC Technician", "Lee Park"])
        XCTAssertNil(Dashboard.thanksArgs(to: "", about: "You had the leak fixed"))
        XCTAssertNil(Dashboard.thanksArgs(to: "u1", about: " Thanks "))
        XCTAssertEqual(Dashboard.thanksArgs(to: "u1", about: " You had the leak fixed ")?["p_about"]?.string, "You had the leak fixed")
        XCTAssertTrue(Dashboard.Thanks(json: json(#"{"allowed": false}"#)).people.isEmpty)
    }

    func testTheRecordsOpenOnThePhonesOwnScreen() {
        let areas = [AppArea(name: "Work Order", screens: [.init(stack: "work_orders", screen: "Cleanliness", title: "Cleanliness", symbol: "sparkles"),
                                                           .init(stack: "work_orders", screen: "Assets and PM", title: "Assets", symbol: "shippingbox")])]
        XCTAssertEqual(Dashboard.screen(for: "#/work_orders/cleanliness", in: areas)?.screen, "Cleanliness")
        XCTAssertEqual(Dashboard.screen(for: "#/work_orders/assets-and-pm", in: areas)?.screen, "Assets and PM")
        XCTAssertNil(Dashboard.screen(for: "#/hr/leave", in: areas), "a screen the person does not have has no button")
        XCTAssertNil(Dashboard.screen(for: "#/me", in: areas))
    }
}
