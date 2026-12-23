import XCTest
@testable import K12StackCore

/// The Planning and Funding and Public Information screens on the phone (0300): one answer shape for nineteen
/// screens, and each step built into the arguments the website's own function takes.
final class PlanningPublicScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let plan = #"""
    {"allowed": true, "title": "Riverbend Elementary campus improvement plan, 2026-27", "intro": "Submitted. Sample data.",
     "screen": "Plans", "stack": "planning_funding",
     "actions": [
       {"id": "approve", "label": "Approve and seal", "call": "pf_decide_plan", "args": {"p_id": "P1", "p_approve": true, "p_reason": null},
        "fields": [], "confirm": "Approve this plan?", "style": "primary", "done": "Approved and sealed."},
       {"id": "secret", "label": "Something the phone may not call", "call": "drop_everything", "args": {}},
       {"id": "addgoal", "label": "Add a goal", "call": "pf_save_goal", "args": {"p_plan": "P1", "p_id": null}, "group": "Add",
        "fields": [{"key": "p_fields.title", "label": "Goal", "kind": "text", "required": true, "value": null},
                   {"key": "p_fields.description", "label": "Description", "kind": "long", "value": null},
                   {"key": "p_fields.required_for_campuses", "label": "Required for every campus", "kind": "toggle", "value": false}]},
       {"id": "addneed", "label": "Add a finding", "call": "pf_save_need", "args": {"p_plan": "P1", "p_id": null}, "group": "Add", "fields": []},
       {"id": "committee", "label": "The committee", "open": {"screen": "Committees", "args": {"committee": "C1"}}}],
     "sections": [{"title": "Riverbend readers", "rows": [
       {"id": "O1", "title": "Raise grade 3 reading from 52 percent to 64 percent.", "status": "Behind", "tone": "bad",
        "detail": "Behind. 52% on Sep 18, 2026.", "facts": [["Baseline", "52%"], ["Target", "64%"], ["Responsible", "Maya Ellison (synthetic)"], ["Points at", null]],
        "lines": [{"title": "Sep 18, 2026", "value": "52%", "detail": "Beginning-of-year benchmark"}],
        "actions": [{"id": "measure:O1", "label": "Record a measurement", "call": "pf_record_measurement", "args": {"p_objective": "O1"},
                     "fields": [{"key": "p_value", "label": "Value (%)", "kind": "number", "required": true},
                                {"key": "p_on_date", "label": "Measured on", "kind": "date", "required": true, "value": "2026-12-22"},
                                {"key": "p_note", "label": "Where the number comes from", "kind": "text"}]}]}]}, null]}
    """#

    func testAScreenReadsItsSectionsRowsAndSteps() {
        let s = PlanningPublicScreens.Screen(json: json(plan))
        XCTAssertTrue(s.allowed)
        XCTAssertEqual(s.title, "Riverbend Elementary campus improvement plan, 2026-27")
        XCTAssertEqual(s.sections.count, 1, "A section the server left empty is not drawn")
        let row = s.sections[0].rows[0]
        XCTAssertEqual(row.tone, .bad)
        XCTAssertEqual(row.facts.map(\.label), ["Baseline", "Target", "Responsible"], "A fact with no value is left out")
        XCTAssertEqual(row.facts[2].value, "Maya Ellison", "The demo marker is not shown")
        XCTAssertEqual(row.lines.map(\.title), ["Sep 18, 2026"])
        XCTAssertEqual(row.actions.map(\.call), [.pf_record_measurement])
        XCTAssertTrue(row.hasMore)
    }

    func testAStepNamingAFunctionThePhoneMayNotCallIsLeftOff() {
        let s = PlanningPublicScreens.Screen(json: json(plan))
        XCTAssertEqual(s.actions.map(\.id), ["approve", "addgoal", "addneed", "committee"])
        XCTAssertNil(PlanningPublicScreens.Action(json: json(#"{"id": "x", "label": "Run", "call": "pg_terminate_backend"}"#)))
        XCTAssertNil(PlanningPublicScreens.Action(json: json(#"{"id": "x", "label": "Nothing to do"}"#)), "A step that calls nothing and opens nothing")
    }

    func testStepsAreGroupedAndLinksKeptApart() {
        let s = PlanningPublicScreens.Screen(json: json(plan))
        let groups = s.groupedActions
        XCTAssertEqual(groups.map { $0.group }, [nil, "Add"])
        XCTAssertEqual(groups[1].actions.map { $0.id }, ["addgoal", "addneed"])
        XCTAssertEqual(s.links.map(\.id), ["committee"])
        XCTAssertEqual(s.links[0].open, PlanningPublicScreens.Open(screen: "Committees", args: ["committee": .string("C1")]))
    }

    func testAStepWithNoFormSendsItsOwnArguments() {
        let approve = PlanningPublicScreens.Screen(json: json(plan)).actions[0]
        XCTAssertEqual(approve.arguments([:]), json(#"{"p_id": "P1", "p_approve": true, "p_reason": null}"#))
        XCTAssertEqual(approve.confirm, "Approve this plan?")
        XCTAssertEqual(PlanningPublicScreens.said(approve, reply: json(#"{"allowed": true}"#)), "Approved and sealed.")
    }

    func testAFormsFieldsGoToTheirPlacesAsTheWebsiteSendsThem() {
        let goal = PlanningPublicScreens.Screen(json: json(plan)).actions[1]
        XCTAssertEqual(goal.problem(goal.startingValues), "Fill in “Goal”.")
        var values = goal.startingValues
        values["p_fields.title"] = .string("Every reader")
        XCTAssertNil(goal.problem(values))
        XCTAssertEqual(goal.arguments(values),
                       json(#"{"p_plan": "P1", "p_id": null, "p_fields": {"title": "Every reader", "description": "", "required_for_campuses": false}}"#),
                       "An empty field in a list of fields is sent as empty words, as the website's form sends it")
    }

    func testANumberIsReadAndAnEmptyArgumentIsSentAsNothing() {
        let measure = PlanningPublicScreens.Screen(json: json(plan)).sections[0].rows[0].actions[0]
        var values = measure.startingValues
        XCTAssertEqual(measure.problem(values), "Fill in “Value (%)”.")
        values["p_value"] = .string("61.5")
        XCTAssertNil(measure.problem(values))
        XCTAssertEqual(measure.arguments(values), json(#"{"p_objective": "O1", "p_value": 61.5, "p_on_date": "2026-12-22", "p_note": null}"#))
        values["p_value"] = .string("sixty")
        XCTAssertEqual(measure.problem(values), "Fill in “Value (%)”.", "Words that are not a number are not a value")
    }

    func testAChoiceCanSetSeveralArgumentsAtOnce() {
        let start = PlanningPublicScreens.Action(json: json(#"""
        {"id": "start", "label": "Start a plan", "call": "pf_create_plan", "args": {"p_title": null, "p_owner": null},
         "opens": {"screen": "Plans", "key": "plan", "from": "id"},
         "fields": [{"key": "", "label": "Plan for", "kind": "select", "required": true, "merge": true,
                     "value": {"p_kind": "Campus", "p_unit": "campus_rbe"},
                     "options": [{"value": {"p_kind": "District", "p_unit": null}, "label": "The district"},
                                 {"value": {"p_kind": "Campus", "p_unit": "campus_rbe"}, "label": "Riverbend Elementary (campus)"}]},
                    {"key": "p_school_year", "label": "School year", "kind": "text", "required": true, "value": "2026-27"}]}
        """#))!
        XCTAssertEqual(start.arguments(start.startingValues),
                       json(#"{"p_title": null, "p_owner": null, "p_kind": "Campus", "p_unit": "campus_rbe", "p_school_year": "2026-27"}"#))
        XCTAssertEqual(start.opens?.open(json(#"{"id": "NEW", "allowed": true}"#)), PlanningPublicScreens.Open(screen: "Plans", args: ["plan": .string("NEW")]),
                       "The new plan opens once it is made")
    }

    func testCertifyingASearchNeedsTheStatementTicked() {
        let certify = PlanningPublicScreens.Action(json: json(#"""
        {"id": "certify", "label": "Certify your search", "call": "pir_certify", "args": {"p_id": "A1"},
         "fields": [{"key": "p.places", "label": "Where you searched", "kind": "long", "required": true},
                    {"key": "p.found", "label": "What you found", "kind": "select", "required": true, "value": "",
                     "options": [{"value": "", "label": "Choose"}, {"value": "Records found", "label": "Records found"}]},
                    {"key": "p.record_count", "label": "How many records", "kind": "number", "blank": "null"},
                    {"key": "p.agree", "label": "I searched as described.", "kind": "toggle", "required": true, "value": false}]}
        """#))!
        var values = certify.startingValues
        values["p.places"] = .string("The HR shared drive")
        XCTAssertEqual(certify.problem(values), "Choose what you found.")
        values["p.found"] = .string("Records found")
        XCTAssertEqual(certify.problem(values), "Turn on “I searched as described.” to go on.")
        values["p.agree"] = .bool(true)
        XCTAssertNil(certify.problem(values))
        XCTAssertEqual(certify.arguments(values),
                       json(#"{"p_id": "A1", "p": {"places": "The HR shared drive", "found": "Records found", "record_count": null, "agree": true}}"#))
    }

    func testMailboxesAreSentAsAListAndAConnectorsSearchRunsAfterItIsAsked() {
        let search = PlanningPublicScreens.Action(json: json(#"""
        {"id": "conn:1", "label": "Search", "call": "pir_queue_search", "args": {"p_request": "R1", "p_connector": "K1", "p_part": "mail"},
         "service": {"name": "pir-discovery/run", "after": true, "id_key": "search"},
         "fields": [{"key": "p_terms", "label": "Words to search for", "kind": "text", "required": true},
                    {"key": "p_custodians", "label": "Mailboxes to search", "kind": "list", "required": true, "value": []}]}
        """#))!
        var values = search.startingValues
        values["p_terms"] = .string("bus contract")
        XCTAssertEqual(search.problem(values), "Fill in “Mailboxes to search”.")
        values["p_custodians"] = .string("a@district.example\nb@district.example, ")
        XCTAssertEqual(search.arguments(values)["p_custodians"], json(#"["a@district.example", "b@district.example"]"#))
        XCTAssertEqual(search.service?.function, .pirDiscoveryRun)
        XCTAssertEqual(search.service?.body(after: json(#"{"id": "S9"}"#)), json(#"{"search": "S9"}"#), "The search the step asked for is the one run")
    }

    func testAConnectorsSettingLeftEmptyIsNotSentAndNoSecretIsAsked() {
        let set = PlanningPublicScreens.Action(json: json(#"""
        {"id": "set:m365", "label": "Change", "call": "pir_save_connector", "args": {"p_kind": "microsoft_365", "p_on": true},
         "fields": [{"key": "p_mode", "label": "Connect to", "kind": "select", "required": true, "value": "live",
                     "options": [{"value": "simulator", "label": "The simulator"}, {"value": "live", "label": "The district's own tenant"}]},
                    {"key": "p_config.tenant_id", "label": "tenant id", "kind": "text", "value": "T-1", "blank": "omit"},
                    {"key": "p_config.region", "label": "region", "kind": "text", "value": null, "blank": "omit"}]}
        """#))!
        XCTAssertEqual(set.arguments(set.startingValues), json(#"{"p_kind": "microsoft_365", "p_on": true, "p_mode": "live", "p_config": {"tenant_id": "T-1"}}"#))
        XCTAssertFalse(set.fields.contains { $0.label.lowercased().contains("secret") })
    }

    func testAServiceAskedFirstAndAFileToStore() {
        let suggest = PlanningPublicScreens.Action(json: json(#"""
        {"id": "rdask", "label": "Suggest a reading", "call": "pir_suggest", "args": {"p_request": "R1", "p_kind": "reading", "p_note": null},
         "service": {"name": "pir-assist/suggest", "body": {"request": "R1", "kind": "reading"}, "first": true}}
        """#))!
        XCTAssertEqual(suggest.service?.function, .pirAssistSuggest)
        XCTAssertTrue(suggest.service?.first ?? false)
        XCTAssertEqual(suggest.service?.body(after: nil), json(#"{"request": "R1", "kind": "reading"}"#))
        let check = PlanningPublicScreens.Action(json: json(#"{"id": "check", "label": "Check now", "service": {"name": "pir-discovery/check", "body": {"connector": "K1"}}}"#))
        XCTAssertEqual(check?.service?.function, .pirDiscoveryCheck)
        XCTAssertNil(check?.call)
        let attach = PlanningPublicScreens.Action(json: json(#"""
        {"id": "orig", "label": "Attach the original", "call": "pir_attach_upload", "args": {"p_id": "R1"},
         "fields": [{"key": "p_doc", "label": "The letter", "kind": "file", "required": true}]}
        """#))!
        XCTAssertEqual(attach.fileField?.key, "p_doc")
        XCTAssertEqual(attach.problem(attach.startingValues), "Choose a file first.")
        var values = attach.startingValues
        values["p_doc"] = json(#"{"sha256": "ab", "ext": "pdf"}"#)
        XCTAssertEqual(attach.arguments(values), json(#"{"p_id": "R1", "p_doc": {"sha256": "ab", "ext": "pdf"}}"#))
    }

    func testTabsAndSearchAndTheReader() {
        let s = PlanningPublicScreens.Screen(json: json(#"""
        {"allowed": true, "title": "Requests", "sensitive": true,
         "choices": {"key": "s", "value": "open", "options": [{"value": "open", "label": "Open"}, {"value": "all", "label": "All"}]},
         "search": {"key": "q", "value": null, "prompt": "Search the number, the words or the name"},
         "sections": [{"title": "Requests", "empty": "No request is open.", "rows": [
           {"id": "R1", "title": "PIR-2026-0004", "due": "2026-12-30", "badge": "Sample data", "open": {"screen": "Requests", "args": {"r": "R1"}}}]}]}
        """#))
        XCTAssertTrue(s.sensitive)
        XCTAssertEqual(s.choices?.key, "s")
        XCTAssertEqual(s.choices?.options.map(\.label), ["Open", "All"])
        XCTAssertEqual(s.search?.prompt, "Search the number, the words or the name")
        XCTAssertEqual(s.sections[0].rows[0].due, "2026-12-30")
        XCTAssertFalse(s.sections[0].rows[0].hasMore, "A row with only a screen to open opens it straight away")
        XCTAssertEqual(PlanningPublicScreens.reader("planning_funding"), .planning_app_screen)
        XCTAssertEqual(PlanningPublicScreens.reader("public_information"), .pir_app_screen)
        XCTAssertNil(PlanningPublicScreens.reader("business_office"))
        XCTAssertEqual(PlanningPublicScreens.readArgs(screen: "Requests", args: ["r": .string("R1")]),
                       json(#"{"p_screen": "Requests", "p_args": {"r": "R1"}}"#))
    }

    func testARecordToReleaseListsTheFilesThePersonMayRead() throws {
        let row = try XCTUnwrap(PlanningPublicScreens.row(json(#"""
        {"id": "F1", "title": "Bus stop change notes", "status": "Goes out as pictures, marked parts blacked out", "tone": "ok", "facts": [],
         "files": [{"id": "f1", "which": "released", "label": "Open what goes out"}, {"id": "f1", "which": "original", "label": "Open the original"}, {"id": "f1", "which": "mark", "label": "Mark what to take out", "request": "R1"},
                   {"id": "f1", "which": "everything", "label": "Not a file the phone knows"}]}
        """#)))
        XCTAssertEqual(row.files.map(\.which), [.released, .original, .mark])
        XCTAssertEqual(row.files[2].request, "R1")
        XCTAssertTrue(row.hasMore)
        XCTAssertTrue(PlanningPublicScreens.publicInformation.contains("Release"))
        let approve = try XCTUnwrap(PlanningPublicScreens.Action(json: json(#"{"id": "approve", "label": "Approve this set", "call": "pir_set_decide", "args": {"p_set": "S1", "p_approve": true}, "fields": []}"#)))
        XCTAssertEqual(approve.arguments([:]), json(#"{"p_set": "S1", "p_approve": true}"#))
    }

    func testAReleaseFileIsAskedForByItsIdOnly() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        let id = "11111111-2222-3333-4444-555555555555"
        let made = try XCTUnwrap(requests.releaseFile(id, which: "released", accessToken: "t"))
        XCTAssertEqual(made.url?.path, "/functions/v1/pir-release/staff")
        XCTAssertEqual(made.httpMethod, "POST")
        XCTAssertNil(requests.releaseFile("not-an-id", which: "released", accessToken: "t"))
        XCTAssertNil(requests.releaseFile(id, which: "everything", accessToken: "t"))
    }

    func testARefusalKeepsItsReason() {
        let s = PlanningPublicScreens.Screen(json: json(#"{"allowed": false, "reason": "This screen is for the Public Information Office."}"#))
        XCTAssertFalse(s.allowed)
        XCTAssertEqual(s.reason, "This screen is for the Public Information Office.")
        XCTAssertTrue(s.sections.isEmpty)
    }
}
