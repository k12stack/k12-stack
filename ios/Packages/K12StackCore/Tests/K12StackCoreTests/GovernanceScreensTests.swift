import XCTest
@testable import K12StackCore

/// The Board and Governance and Communications screens on the phone (0301): one answer shape for every screen, and each
/// of the website's steps built into the call the website makes, with the people counted before a send.
final class GovernanceScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let agendas = #"""
    {"allowed": true, "stack": "governance", "screen": "Agendas", "ref": "m-1", "title": "Agendas",
     "intro": "Build the agenda for a meeting.",
     "pick": {"label": "Meeting", "ref": "m-1", "options": [{"value": "m-1", "label": "Dec 31, 2026 · Regular · Planned"}, {"value": "m-2", "label": "Jan 28, 2027 · Regular · Planned"}]},
     "tiles": [{"label": "Post by", "value": "Dec 25, 2026", "tone": "warn"}, {"label": "Meeting", "value": "Regular", "open": {"screen": "Meetings", "ref": "m-1"}}],
     "lists": {"people": [{"value": "p-1", "label": "Devon Abara"}]},
     "actions": [
       {"id": "publish", "label": "Publish the agenda", "call": "publish_agenda", "args": {"p_meeting": "m-1"},
        "fields": [{"name": "note", "label": "Note for the record", "kind": "text", "required": false, "arg": "p_note"}],
        "confirm": "You are publishing the agenda for Dec 31, 2026 in your name.", "done": "Version {version} published. {next}",
        "disabled": "See what stands in the way below.", "style": "primary"},
       {"id": "bad", "label": "Not a website step", "call": "delete_everything", "args": {}},
       {"id": "bulletin", "label": "Confirm it is on the bulletin board", "call": "confirm_posting", "args": {"p_meeting": "m-1", "p_where": "bulletin"}, "fields": []}],
     "sections": [{"title": "Action items", "empty": "No items.", "rows": [
       {"id": "i-1", "title": "Chromebook refresh (demo)", "detail": "Board approval · Technology", "status": "Ready", "tone": "ok",
        "facts": [["Amount", "$640,000"], ["Funding source", null]],
        "actions": [{"id": "move", "label": "Move", "call": "place_agenda_item", "args": {"p_item": "i-1"},
          "fields": [{"name": "where", "label": "Where it goes", "kind": "choice", "required": false, "value": "m-1|s-1", "arg": "p_meeting,p_section", "as": "pair",
                      "none": "Take it off the agenda", "options": [{"value": "m-1|s-1", "label": "Action items"}, {"value": "m-2|", "label": "Jan 28"}]}]},
          {"id": "edit", "label": "Edit", "call": "save_agenda_item", "args": {"p_id": "i-1"},
           "fields": [{"name": "title", "label": "Title", "kind": "text", "required": true, "value": "Chromebook refresh (demo)", "arg": "p_fields.title", "blank": "empty"},
                      {"name": "amount", "label": "Amount ($)", "kind": "number", "required": false, "value": "640000", "arg": "p_fields.amount", "as": "number"},
                      {"name": "dept", "label": "Department", "kind": "text", "required": false, "arg": "p_fields.department", "blank": "empty"},
                      {"name": "legal", "label": "Legal review", "kind": "choice", "required": true, "value": "false", "arg": "p_fields.needs_legal_review", "as": "bool",
                       "options": [{"value": "false", "label": "Not needed"}, {"value": "true", "label": "Needed"}]}]}]}],
      "actions": [{"id": "owner", "label": "Owner", "call": "save_policy", "args": {"p_id": "x", "p_fields": {}},
                   "fields": [{"name": "who", "label": "Owner", "kind": "choice", "arg": "p_fields.owner", "blank": "empty", "list": "people"}]}]}]}
    """#

    func testAScreenReadsItsPickTilesStepsAndRecords() {
        let s = GovernanceScreens.Screen(json: json(agendas))
        XCTAssertTrue(s.allowed)
        XCTAssertEqual(s.stack, "governance")
        XCTAssertEqual(s.pick?.options.map(\.value), ["m-1", "m-2"])
        XCTAssertEqual(s.pick?.ref, "m-1")
        XCTAssertEqual(s.tiles[0].tone, .warn)
        XCTAssertEqual(s.tiles[1].open, GovernanceScreens.Open(screen: "Meetings", ref: "m-1"))
        XCTAssertEqual(s.actions.map(\.id), ["publish", "bulletin"], "A step that is not one of the website's functions is not shown")
        let row = s.sections[0].rows[0]
        XCTAssertEqual(row.title, "Chromebook refresh", "The demo marker is not shown")
        XCTAssertEqual(row.facts.map(\.label), ["Amount"], "A fact with no value is left out")
        XCTAssertEqual(row.actions.map(\.call), [.place_agenda_item, .save_agenda_item])
        XCTAssertTrue(row.hasMore)
        XCTAssertEqual(s.sections[0].actions[0].fields[0].options.map(\.label), ["Devon Abara"], "A long list of people comes once and is shared")
    }

    func testAStepWithNothingToAskRunsAtOnceAndOneThatPublishesAsksFirst() {
        let s = GovernanceScreens.Screen(json: json(agendas))
        XCTAssertTrue(s.actions[1].runsAtOnce)
        XCTAssertFalse(s.actions[0].runsAtOnce)
        XCTAssertEqual(s.actions[0].confirm, "You are publishing the agenda for Dec 31, 2026 in your name.")
        XCTAssertEqual(s.actions[0].disabled, "See what stands in the way below.")
    }

    func testEachAnswerGoesWhereItsFieldSays() throws {
        let edit = GovernanceScreens.Screen(json: json(agendas)).sections[0].rows[0].actions[1]
        var values = GovernanceScreens.values(edit.fields, today: "2026-12-22")
        values["amount"] = "$1,250.50"
        values["legal"] = "true"
        let args = try GovernanceScreens.arguments(edit, values)
        XCTAssertEqual(args["p_id"], .string("i-1"))
        XCTAssertEqual(args["p_fields"]?["title"], .string("Chromebook refresh (demo)"))
        XCTAssertEqual(args["p_fields"]?["amount"], .number(1250.5))
        XCTAssertEqual(args["p_fields"]?["department"], .string(""), "A blank the website sends as an empty word is sent the same way")
        XCTAssertEqual(args["p_fields"]?["needs_legal_review"], .bool(true))
    }

    // MARK: Papers, policy, grievances, records and holds (0362 to 0364)

    private let org = "11111111-2222-3333-4444-555555555555"
    private let sha = String(repeating: "ab", count: 32)

    func testEveryNewScreenIsDrawnAndTheStaffAndPublicOnesToo() {
        for screen in ["Closed papers", "Grievances", "Records", "Legal holds", "Limits to confirm", "District policies"] {
            XCTAssertTrue(GovernanceScreens.draws("governance", screen), screen)
        }
        XCTAssertTrue(GovernanceScreens.draws("portal", "Packet"))
        XCTAssertFalse(GovernanceScreens.draws("portal", "Records"), "The public has no records desk")
        XCTAssertEqual(GovernanceScreens.reader("portal"), .public_board_screen)
        XCTAssertEqual(GovernanceScreens.portalArgs(district: "demo", screen: "Policies", q: " bond "),
                       json(#"{"p_district": "demo", "p_screen": "Policies", "p_ref": null, "p_q": "bond"}"#))
    }

    func testAToDoOpensItsScreenAndItsRecord() {
        XCTAssertEqual(GovernanceScreens.desk("#/governance/records?r=request:abc"), GovernanceScreens.Open(screen: "Records", ref: "request:abc"))
        XCTAssertEqual(GovernanceScreens.desk("#/campus/legal-holds"), GovernanceScreens.Open(screen: "Legal holds"))
        XCTAssertNil(GovernanceScreens.desk("#/governance/agendas?m=1"), "Other links go where they went before")
        XCTAssertNil(GovernanceScreens.desk(nil))
    }

    func testCoresListsAreReadAndShared() {
        for screen in ["Org chart", "Job titles", "Approval paths", "Stacks"] {
            XCTAssertTrue(GovernanceScreens.draws("core", screen), screen)
            XCTAssertTrue(ListDownload.offered(stack: "core", screen: screen), screen)
        }
        XCTAssertFalse(GovernanceScreens.draws("core", "People"), "People carry email addresses and stay on the website")
        XCTAssertEqual(GovernanceScreens.reader("core"), .core_app_screen)
    }

    func testCounselConfirmsALimitFromTheServersOwnStep() throws {
        XCTAssertEqual(GovernanceScreens.desk("#/governance/limits-to-confirm"), GovernanceScreens.Open(screen: "Limits to confirm"))
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "governance", "screen": "Limits to confirm", "title": "Limits to confirm", "sections": [{"title": "Waiting to be confirmed", "rows": [
          {"id": "l-1", "title": "Any removal: no more than 3 days in the school year", "status": "Not in force", "tone": "warn", "link": "https://statutes.capitol.texas.gov/test", "link_label": "Open the official page",
           "actions": [{"id": "ok", "label": "Confirm", "call": "decide_student_limit", "args": {"p_id": "l-1", "p_decision": "Confirmed"}, "confirm": "Read it at its source first.",
                        "fields": [{"name": "c", "label": "Where your answer is kept", "kind": "text", "required": false, "arg": "p_counsel"}]}]}]}]}
        """#))
        let row = s.sections[0].rows[0]
        XCTAssertEqual(row.linkLabel, "Open the official page")
        XCTAssertEqual(row.actions.count, 1, "The step is one these screens may call")
        XCTAssertFalse(row.actions[0].runsAtOnce, "It asks before it is in force")
        XCTAssertEqual(try GovernanceScreens.arguments(row.actions[0], ["c": "Memo of June 1"]),
                       json(#"{"p_id": "l-1", "p_decision": "Confirmed", "p_counsel": "Memo of June 1"}"#))
    }

    func testAPaperIsOpenedFromWhereTheServerSaysAndNowhereElse() throws {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "portal", "screen": "Packet", "signin": "Sign in with your email.", "sections": [{"title": "Items", "rows": [{"id": "i-1", "title": "1. Study",
         "actions": [{"id": "p", "label": "Open Study", "call": "trustee_paper", "kind": "paper", "args": {"p_district": "demo", "p_packet": "k", "p_document": "d"}, "fields": []},
                     {"id": "u", "label": "Add a paper", "call": "add_grievance_file", "kind": "upload", "args": {}, "fields": []}]}]}]}
        """#))
        let steps = s.sections[0].rows[0].actions
        XCTAssertEqual(s.signIn, "Sign in with your email.")
        XCTAssertEqual(steps.map(\.kind), [.paper], "An upload with no place to go is not shown")
        XCTAssertTrue(steps[0].runsAtOnce)
        XCTAssertNotNil(StoredFile(json(#"{"bucket": "district-documents", "path": "sample:board-boundary-study.pdf"}"#))?.sampleName)
        XCTAssertNotNil(StoredFile(.object(["bucket": .string("board-files"), "path": .string("\(org)/closed/\(org)/\(sha).pdf")])))
        for (bucket, path) in [("board-files", "\(org)/other/\(org)/\(sha).pdf"), ("elsewhere", "\(org)/\(sha).pdf"), ("district-documents", "../\(sha).pdf"),
                               ("district-documents", "sample:../../config.js")] {
            XCTAssertNil(StoredFile(.object(["bucket": .string(bucket), "path": .string(path)])), path)
        }
        XCTAssertFalse(StoredFile(bucket: "district-documents", path: "\(org)/\(sha).pdf", sha256: sha).matches(String(repeating: "0", count: 64)))
    }

    func testAFileGoesWhereTheServerNamesForWhatItIsFor() throws {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "actions": [
          {"id": "a", "label": "Add a paper", "call": "add_my_grievance_file", "kind": "upload", "args": {"p_id": "g-1"}, "fields": [], "place": {"kind": "my_grievance", "ref": "g-1", "district": "demo"}},
          {"id": "b", "label": "File a paper", "call": "file_closed_paper", "kind": "upload", "args": {}, "fields": [], "place": {"kind": "closed", "ref": "i-1"}}]}
        """#))
        let mine = try XCTUnwrap(s.actions[0].place).asks(sha256: sha, ext: "pdf")
        XCTAssertEqual(mine.0, .my_grievance_file_path)
        XCTAssertEqual(mine.1["p_district"], .string("demo"))
        let closed = try XCTUnwrap(s.actions[1].place).asks(sha256: sha, ext: "pdf")
        XCTAssertEqual(closed.0, .board_file_path)
        XCTAssertEqual(closed.1["p_kind"], .string("closed"))
        XCTAssertFalse(s.actions[0].runsAtOnce, "A file is chosen first")
    }

    func testPeopleChosenOneAtATimeAreAddedToTheList() throws {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "actions": [{"id": "h", "label": "Tell more people", "call": "add_hold_custodians", "args": {"p_hold": "h-1", "p_people": []},
          "fields": [{"name": "a", "label": "Who", "kind": "choice", "arg": "p_people", "as": "add"}, {"name": "b", "label": "And", "kind": "choice", "arg": "p_people", "as": "add"}]}]}
        """#))
        XCTAssertEqual(try GovernanceScreens.arguments(s.actions[0], ["a": "p-1", "b": ""])["p_people"], .array([.string("p-1")]))
    }

    func testAPlaceIsAMeetingAndASection() throws {
        let move = GovernanceScreens.Screen(json: json(agendas)).sections[0].rows[0].actions[0]
        let here = try GovernanceScreens.arguments(move, ["where": "m-1|s-1"])
        XCTAssertEqual(here["p_meeting"], .string("m-1"))
        XCTAssertEqual(here["p_section"], .string("s-1"))
        let later = try GovernanceScreens.arguments(move, ["where": "m-2|"])
        XCTAssertEqual(later["p_section"], .null, "Another meeting: its usual section")
        let off = try GovernanceScreens.arguments(move, ["where": ""])
        XCTAssertEqual(off["p_meeting"], .null, "Blank takes it off the agenda")
    }

    func testVotesAndAttendanceAreListsOfTheTrusteesAnswered() throws {
        let a = GovernanceScreens.Action(json(#"""
        {"id": "motion", "label": "Record a motion", "call": "record_motion", "args": {"p_meeting": "m", "p_item": "i", "p_votes": []},
         "fields": [{"name": "v-a", "label": "How A voted", "kind": "choice", "required": true, "arg": "p_votes", "as": "push", "item": {"member": "a"}, "key": "vote"},
                    {"name": "v-b", "label": "How B voted", "kind": "choice", "required": true, "arg": "p_votes", "as": "push", "item": {"member": "b"}, "key": "vote"}]}
        """#), lists: [:])!
        let args = try GovernanceScreens.arguments(a, ["v-a": "Aye", "v-b": "No"])
        XCTAssertEqual(args["p_votes"], json(#"[{"member": "a", "vote": "Aye"}, {"member": "b", "vote": "No"}]"#))
        XCTAssertEqual(GovernanceScreens.missing(a.fields, ["v-a": "Aye"]), ["How B voted"])

        let present = GovernanceScreens.Action(json(#"""
        {"id": "attendance", "label": "Record who was present", "call": "hold_meeting", "args": {"p_meeting": "m", "p_present": []},
         "fields": [{"name": "p-a", "label": "A", "kind": "yesno", "required": true, "value": "Yes", "arg": "p_present", "as": "flag", "item": "a"},
                    {"name": "p-b", "label": "B", "kind": "yesno", "required": true, "value": "Yes", "arg": "p_present", "as": "flag", "item": "b"}]}
        """#), lists: [:])!
        XCTAssertEqual(try GovernanceScreens.arguments(present, ["p-a": "Yes", "p-b": "No"])["p_present"], json(#"["a"]"#))
    }

    func testATimeIsHoursMinutesAndSeconds() throws {
        XCTAssertEqual(GovernanceScreens.seconds("1:02:05"), 3725)
        XCTAssertEqual(GovernanceScreens.seconds("62:05"), 3725)
        XCTAssertEqual(GovernanceScreens.seconds("3725"), 3725)
        XCTAssertNil(GovernanceScreens.seconds("1:2"))
        XCTAssertEqual(GovernanceScreens.clock(3725), "1:02:05")
        XCTAssertEqual(GovernanceScreens.clock(65), "1:05")
        let mark = GovernanceScreens.Action(json(#"""
        {"id": "mark", "label": "Add a timestamp", "call": "save_mark", "args": {"p_recording": "r"},
         "fields": [{"name": "kind", "label": "What it marks", "kind": "choice", "required": true, "value": "Item", "arg": "p_kind"},
                    {"name": "at", "label": "Starts at", "kind": "text", "required": true, "arg": "p_at", "as": "seconds"},
                    {"name": "item", "label": "Which item", "kind": "choice", "arg": "p_item", "when": {"field": "kind", "is": "Item"}}]}
        """#), lists: [:])!
        XCTAssertEqual(try GovernanceScreens.arguments(mark, ["kind": "Item", "at": "1:02:05", "item": "i-1"])["p_item"], .string("i-1"))
        XCTAssertEqual(try GovernanceScreens.arguments(mark, ["kind": "Note", "at": "1:02:05", "item": "i-1"])["p_item"], .null,
                       "A field asked only for an item is not sent for a note")
        XCTAssertFalse(mark.fields[2].asked(["kind": "Note"]))
        XCTAssertThrowsError(try GovernanceScreens.arguments(mark, ["kind": "Note", "at": "noon"]))
    }

    func testListsBlanksAndOmittedAnswers() throws {
        let a = GovernanceScreens.Action(json(#"""
        {"id": "x", "label": "Record a change", "call": "save_law_change", "args": {"p_id": null},
         "fields": [{"name": "terms", "label": "Words", "kind": "text", "arg": "p_fields.match_terms", "as": "list"},
                    {"name": "note", "label": "Note", "kind": "text", "arg": "p_fields.note", "blank": "omit"},
                    {"name": "eff", "label": "Effective", "kind": "date", "arg": "p_fields.effective_on"}]}
        """#), lists: [:])!
        let args = try GovernanceScreens.arguments(a, ["terms": "551.043, Education Code 44.031\nagenda", "note": " ", "eff": ""])
        XCTAssertEqual(args["p_id"], .null, "A new record keeps its null id")
        XCTAssertEqual(args["p_fields"]?["match_terms"], json(#"["551.043", "Education Code 44.031", "agenda"]"#))
        XCTAssertNil(args["p_fields"]?["note"], "A blank left out stays out")
        XCTAssertEqual(args["p_fields"]?["effective_on"], .null)
    }

    func testASendCountsThePeopleAndNamesTheAudienceFirst() throws {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "communications", "screen": "Alerts", "sections": [{"title": "Alert templates", "rows": [
          {"id": "LOCKOUT", "title": "LOCKOUT · Lockout in effect", "actions": [
            {"id": "send", "label": "Send", "call": "send_alert", "args": {"p_template": "LOCKOUT", "p_practice": false},
             "fields": [{"name": "kind", "label": "To", "kind": "choice", "required": true, "value": "staff_all", "arg": "p_audience",
                         "options": [{"value": "staff_all", "label": "All staff"}, {"value": "staff_campus", "label": "A campus's staff"}]},
                        {"name": "ref", "label": "Which campus", "kind": "text", "arg": "p_ref"}],
             "check": {"call": "preview_audience", "args": {}, "from": {"p_kind": "kind", "p_ref": "ref"}},
             "confirm": "Send the LOCKOUT alert now to {=kind} {=ref}: {count} people. It can't be taken back.",
             "done": "Alert sent to {recipients} people.", "style": "destructive"}]}]}]}
        """#))
        let send = s.sections[0].rows[0].actions[0]
        XCTAssertFalse(send.runsAtOnce, "A send never runs at a single press")
        XCTAssertTrue(send.destructive)
        let check = try XCTUnwrap(send.check)
        XCTAssertEqual(check.call, .preview_audience)
        let values = ["kind": "staff_campus", "ref": "RBE"]
        XCTAssertEqual(GovernanceScreens.checkArguments(check, values), json(#"{"p_kind": "staff_campus", "p_ref": "RBE"}"#))
        XCTAssertEqual(GovernanceScreens.fill(send.confirm!, reply: json(#"{"allowed": true, "count": 48}"#), values: values, fields: send.fields),
                       "Send the LOCKOUT alert now to A campus's staff RBE: 48 people. It can't be taken back.")
        XCTAssertEqual(GovernanceScreens.doneWords(send, reply: json(#"{"allowed": true, "recipients": 48}"#)), "Alert sent to 48 people.")
        XCTAssertEqual(GovernanceScreens.refusal(json(#"{"allowed": false, "reason": "Only the people the district names can send an emergency alert."}"#)),
                       "Only the people the district names can send an emergency alert.")
    }

    /// 0818: who it goes to is one list from the server, and its answer fills in both the kind and which one.
    func testAnAudienceIsPickedFromTheServersListAndALanguageIsReadBeforeItIsApproved() throws {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "communications", "screen": "Messages",
         "actions": [{"id": "compose", "label": "New message", "call": "draft_message", "args": {},
           "fields": [{"name": "title", "label": "Title", "kind": "text", "required": true, "arg": "p_title"},
                      {"name": "to", "label": "Who it goes to", "kind": "choice", "required": true, "arg": "p_audience,p_ref", "as": "pair",
                       "options": [{"value": "staff_all|", "label": "All staff", "group": "Staff"},
                                   {"value": "guardians_campus|RBE", "label": "Families of Riverbend Elementary", "group": "Families of a campus"}]}]}],
         "sections": [{"title": "Messages", "rows": [{"id": "MSG-1", "title": "Reading night", "actions": [
           {"id": "approve_es", "label": "Approve the Spanish", "call": "approve_message_version", "args": {"p_message": "MSG-1", "p_language": "es"}, "fields": [],
            "intro": "The original\nReading night is Thursday.\n\nThe Spanish\nLa noche de lectura es el jueves.", "confirm": "Approve it only if you read both."}]}]}]}
        """#))
        let compose = s.actions[0]
        XCTAssertEqual(try GovernanceScreens.arguments(compose, ["title": "Hi", "to": "guardians_campus|RBE"]),
                       json(#"{"p_title": "Hi", "p_audience": "guardians_campus", "p_ref": "RBE"}"#))
        XCTAssertEqual(try GovernanceScreens.arguments(compose, ["title": "Hi", "to": "staff_all|"])["p_ref"], .null)
        XCTAssertFalse(compose.readsFirst)
        let approve = s.sections[0].rows[0].actions[0]
        XCTAssertEqual(approve.call, .approve_message_version)
        XCTAssertTrue(approve.readsFirst)
        XCTAssertFalse(approve.runsAtOnce, "Both texts are read before it is approved")
    }

    func testOnlyAnHttpsLinkOpens() {
        let row = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "sections": [{"title": "The recording", "rows": [
          {"id": "a", "title": "Video", "link": "https://example.com/demo/video", "link_label": "Open the recording"},
          {"id": "b", "title": "Other", "link": "javascript:alert(1)"}]}]}
        """#)).sections[0].rows
        XCTAssertEqual(row[0].link?.absoluteString, "https://example.com/demo/video")
        XCTAssertEqual(row[0].linkLabel, "Open the recording")
        XCTAssertNil(row[1].link)
    }

    func testAClosedSessionScreenIsPrivateAndAnOpenedRecordShowsItsFacts() {
        let s = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "screen": "Closed sessions", "private": true, "sections": [{"title": "Closed sections", "rows": [
          {"id": "s-1", "title": "Real property", "actions": [{"id": "open-r", "label": "Open the certified agenda", "call": "open_closed_record", "args": {"p_id": "r"},
            "kind": "reveal", "reveal": [["Where the original is kept", "kept_at"], ["Kept until", "kept_until"]],
            "fields": [{"name": "why", "label": "Why you are opening it", "kind": "long", "required": true, "arg": "p_purpose"}]}]}]}]}
        """#))
        XCTAssertTrue(s.isPrivate)
        let open = s.sections[0].rows[0].actions[0]
        XCTAssertEqual(open.kind, .reveal)
        XCTAssertEqual(open.reveal.map(\.key), ["kept_at", "kept_until"])
        XCTAssertEqual(GovernanceScreens.words(.string("2028-11-28")), "Nov 28, 2028")
    }

    func testTheReaderIsTheStacksOwn() {
        XCTAssertEqual(GovernanceScreens.reader("governance"), .governance_app_screen)
        XCTAssertEqual(GovernanceScreens.reader("communications"), .communications_app_screen)
        XCTAssertEqual(GovernanceScreens.reader("technology"), .shared_screen)
        XCTAssertNil(GovernanceScreens.reader("no_such_stack"))
        XCTAssertEqual(GovernanceScreens.args(screen: "Policies", q: "  purchase "), json(#"{"p_screen": "Policies", "p_ref": null, "p_q": "purchase"}"#))
        XCTAssertEqual(GovernanceScreens.governance.count, 21)
        XCTAssertEqual(GovernanceScreens.communications.count, 5)
    }

    func testAScreenDescribedOnceForTheWebsiteAndThePhoneNamesItsStack() {
        XCTAssertEqual(GovernanceScreens.reader("business_office"), .shared_screen)
        XCTAssertEqual(GovernanceScreens.args(screen: "Forecast", ref: "FP-1", stack: "business_office"),
                       json(#"{"p_stack": "business_office", "p_screen": "Forecast", "p_ref": "FP-1", "p_q": null}"#))
        XCTAssertEqual(GovernanceScreens.args(screen: "Policies", stack: "governance"), json(#"{"p_screen": "Policies", "p_ref": null, "p_q": null}"#),
                       "A stack with its own reader is not asked for its name")
        XCTAssertTrue(GovernanceScreens.draws("business_office", "Cash flow"))
        XCTAssertTrue(GovernanceScreens.draws("business_office", "Budget book"))
        XCTAssertTrue(GovernanceScreens.draws("business_office", "Monthly picture"))
        XCTAssertFalse(GovernanceScreens.draws("business_office", "Payment runs"))
        // Money is entered on the website: none of the forecast's steps is one the phone may take
        for call in ["publish_budget_book", "put_positions_in_budget", "decide_budget_lines", "set_forecast_assumption", "save_cash_month", "start_forecast", "decide_forecast_version"] {
            XCTAssertNil(ServerCall(rawValue: call))
        }
    }

    func testADrawingSheetCarriesItsMarksAndTheStepsForANewOne() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "projects", "screen": "Drawings", "drawing": {"id": "s1", "title": "A-101 Plan", "path": "sample/a-101.pdf",
          "pin": {"id": "pin", "label": "Pin something here", "call": "add_drawing_mark", "args": {"p_sheet": "s1"}, "fields": [{"name": "p_note", "label": "About", "required": true}]},
          "marks": [{"id": "m1", "page": 1, "kind": "pin", "points": [[0.25, 0.5]], "note": "Which way?", "about": "RFI-9", "status": "Open", "tone": "warn"},
                    {"id": "m2", "page": 1, "kind": "cloud", "points": [[0.1, 0.1], [2, 0.2]]}, {"id": "m3", "page": 1, "kind": "pin", "points": []}]}}
        """#))
        let sheet = try XCTUnwrap(made.drawing)
        XCTAssertEqual(sheet.marks.map(\.id), ["m1", "m2"])
        XCTAssertEqual(sheet.marks[0].words, "Which way?, RFI-9, Open")
        XCTAssertEqual(sheet.marks[1].points[1].x, 1, "A mark never leaves the page")
        XCTAssertNil(sheet.draw)
        let step = GovernanceScreens.Drawing.placed(try XCTUnwrap(sheet.pin), kind: "pin", points: [.init(x: 0.333333, y: 0.5)], page: 1)
        let args = try GovernanceScreens.arguments(step, ["p_note": "Here"])
        XCTAssertEqual(args, json(#"{"p_sheet": "s1", "p_points": [[0.3333, 0.5]], "p_page": 1, "p_kind": "pin", "p_note": "Here"}"#))
        XCTAssertNil(ServerRequests.sampleURL("sample/../secret.pdf"))
        XCTAssertEqual(ServerRequests.sampleURL("sample/a-101.pdf")?.absoluteString, "https://app.k12stack.org/app/samples/a-101.pdf")
    }

    func testAScheduleIsDrawnBetweenItsFirstAndLastDay() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "projects", "screen": "Schedule", "chart": {"kind": "timeline", "title": "Key dates", "from": "2027-01-01", "to": "2027-04-11", "today": "2027-02-20",
          "bars": [{"label": "Framing", "from": "2027-01-01", "to": "2027-04-11", "was": "2027-02-20", "done": 50, "tone": "warn"}, {"label": "Move in", "to": "2027-04-11", "point": true}, {"label": "No date"}]},
         "actions": [{"id": "load", "label": "Load a schedule", "call": "load_schedule", "kind": "textfile", "file_label": "Schedule file", "args": {"p_project": "CP-1"}, "fields": []}]}
        """#))
        let chart = try XCTUnwrap(made.chart)
        XCTAssertTrue(chart.isTimeline)
        XCTAssertEqual(chart.bars.map(\.label), ["Framing", "Move in"])
        XCTAssertEqual(chart.bars[0].done, 0.5)
        XCTAssertEqual(chart.place(try XCTUnwrap(chart.bars[0].was)), 0.5, accuracy: 0.001)
        XCTAssertEqual(chart.bars[1].from, chart.bars[1].to)
        let load = try XCTUnwrap(made.actions.first)
        XCTAssertEqual(load.kind, .textfile)
        XCTAssertEqual(load.textArg, "p_text")
        XCTAssertFalse(load.runsAtOnce, "A file is chosen first")
    }

    func testAttendanceAreasAreDrawnAndANewOneKeepsItsCorners() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "student_records", "screen": "Attendance areas", "map": {"areas": [{"id": "a1", "name": "Oak Park Middle (demo)", "color": 1, "shape": [[30.9, -97.1], [30.9, -97.0], [31.0, -97.0], [31.0, -97.1]]}, {"id": "a2", "name": "Bad", "shape": [[1, 2]]}],
          "campuses": [{"id": "c1", "name": "Oak Park Middle (demo)", "lat": 30.95, "lng": -97.05}, {"id": "c2", "name": "Nowhere"}],
          "draw": {"id": "draw", "label": "Draw an area", "call": "save_attendance_area", "args": {"p_map": "AM-1"}, "fields": [{"name": "p_campus", "label": "Campus", "required": true}]}}}
        """#))
        let map = try XCTUnwrap(made.map)
        XCTAssertEqual(map.areas.map(\.name), ["Oak Park Middle"])
        XCTAssertEqual(map.areas[0].middle.lat, 30.95, accuracy: 0.0001)
        XCTAssertEqual(map.campuses.map(\.id), ["c1"])
        let step = GovernanceScreens.AreaMap.outlined(try XCTUnwrap(map.draw), corners: [.init(lat: 30.1234567, lng: -97), .init(lat: 30.2, lng: -97), .init(lat: 30.2, lng: -96.9)])
        XCTAssertEqual(try GovernanceScreens.arguments(step, ["p_campus": "c1"]), json(#"{"p_map": "AM-1", "p_shape": [[30.123457, -97], [30.2, -97], [30.2, -96.9]], "p_campus": "c1"}"#))
        XCTAssertNil(GovernanceScreens.Screen(json: json(#"{"allowed": true, "map": {"areas": [], "campuses": []}}"#)).map)
    }

    func testAChartWithNothingInItIsNotDrawn() throws {
        let made = GovernanceScreens.Screen(json: json(#"{"allowed": true, "chart": {"kind": "bar", "title": "Money", "unit": "money", "x": ["FY 2028", "FY 2029"], "series": [{"name": "To spend", "values": [1500000, null]}, {"name": "Low", "values": [1, 2], "quiet": true}]}}"#))
        let chart = try XCTUnwrap(made.chart)
        XCTAssertTrue(chart.isMoney && chart.isBars && !chart.isTimeline)
        XCTAssertEqual(chart.series[0].values, [1_500_000, nil])
        XCTAssertTrue(chart.series[1].quiet)
        XCTAssertNil(GovernanceScreens.Screen(json: json(#"{"allowed": true, "chart": {"kind": "line", "title": "Empty", "x": ["A"], "series": [{"name": "S", "values": [null]}]}}"#)).chart)
    }

    func testAStepThatMayWaitForASignalCarriesItsOwnReference() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "offline": true, "actions": [{"id": "new", "label": "Add an item", "call": "save_field_item", "offline": true, "args": {"p_project": "CP-1", "p_client": "{new}"}, "fields": []}]}
        """#))
        XCTAssertTrue(made.offline)
        let step = try XCTUnwrap(made.actions.first)
        XCTAssertTrue(step.offline)
        let one = try GovernanceScreens.arguments(step, [:])["p_client"]?.string, two = try GovernanceScreens.arguments(step, [:])["p_client"]?.string
        XCTAssertNotNil(one.flatMap { UUID(uuidString: $0) })
        XCTAssertNotEqual(one, two)
        let opened = step.once()
        XCTAssertEqual(try GovernanceScreens.arguments(opened, [:]), try GovernanceScreens.arguments(opened, [:]), "one form, one reference, however many times it is sent")
        XCTAssertNotNil(opened.args["p_client"]?.string.flatMap { UUID(uuidString: $0) })
    }

    func testAPaperToPrintIsAStepAndMoneyStepsStayOnTheWebsite() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "actions": [
          {"id": "print-contract_paper", "kind": "print", "label": "Print my contract", "call": "contract_paper", "args": {"p_id": "c1"}, "fields": []},
          {"id": "sign", "label": "Sign my contract", "call": "answer_my_contract", "args": {"p_id": "c1"}, "fields": [{"name": "p_name", "label": "Your full name", "kind": "text", "required": true}]},
          {"id": "apply", "label": "Make the pay rates", "call": "apply_pay_plan", "args": {"p_plan": "p1"}, "fields": []}]}
        """#))
        XCTAssertEqual(made.actions.map(\.label), ["Print my contract", "Sign my contract"])
        let paper = try XCTUnwrap(made.actions.first)
        XCTAssertTrue(paper.kind == .print && paper.givesPaper && paper.runsAtOnce)
        XCTAssertFalse(made.actions[1].givesPaper)
        XCTAssertEqual(try GovernanceScreens.arguments(made.actions[1], ["p_name": "Demo Teacher"])["p_name"], .string("Demo Teacher"))
    }

    func testAFileTheServerWritesIsKeptOnlyWhileItIsOpen() throws {
        let made = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "sections": [{"title": "The file for the student system", "rows": [{"id": "grades", "title": "The averages", "actions": [
          {"id": "get-grades", "kind": "savefile", "label": "Get the file", "call": "grade_file", "args": {"p_send": "g1", "p_part": "grades"}, "fields": [], "done": "The file is ready."}]}]}]}
        """#))
        let step = try XCTUnwrap(made.sections.first?.rows.first?.actions.first)
        XCTAssertTrue(step.kind == .savefile && step.givesPaper && step.runsAtOnce)
        XCTAssertEqual(try GovernanceScreens.arguments(step, [:])["p_part"]?.string, "grades")
        let file = try XCTUnwrap(GovernanceScreens.Action.written(json(#"{"allowed": true, "name": "grades-math-2026-12-24.csv", "text": "Student number,Average\r\nS-1,88.5\r\n"}"#)))
        XCTAssertEqual(file.name, "grades-math-2026-12-24.csv")
        XCTAssertEqual(file.words, "Student number,Average\r\nS-1,88.5\r\n")
        XCTAssertEqual(GovernanceScreens.Action.written(json(#"{"name": "../../else", "text": "x"}"#))?.name, "file.csv")
        XCTAssertNil(GovernanceScreens.Action.written(json(#"{"allowed": true}"#)))
    }

    func testACaptionFileIsReadIntoCaptions() {
        let vtt = Captions.parse("WEBVTT\n\n00:00:05.000 --> 00:00:09.500\n<v Elena Whitfield>The meeting is called to order.\n\nNOTE a note\n\n00:01:02.000 --> 00:01:04.000\nA quorum is present &amp; ready.")
        XCTAssertEqual(vtt.format, "WebVTT")
        XCTAssertEqual(vtt.cues.count, 2)
        XCTAssertEqual(vtt.skipped, 2, "The header and the note were not captions")
        XCTAssertEqual(vtt.cues[0].start, 5)
        XCTAssertEqual(vtt.cues[0].end, 9.5)
        XCTAssertEqual(vtt.cues[0].speaker, "Elena Whitfield")
        XCTAssertEqual(vtt.cues[0].text, "The meeting is called to order.")
        XCTAssertEqual(vtt.cues[1].text, "A quorum is present & ready.")
        let srt = Captions.parse("1\n00:00:01,000 --> 00:00:02,000\nHello\n")
        XCTAssertEqual(srt.format, "SubRip")
        let plain = Captions.parse("[00:12:05] Marcus Oyelaran: I move we approve.\n00:12:30 Second.")
        XCTAssertEqual(plain.format, "Timed text")
        XCTAssertEqual(plain.cues.map(\.start), [725, 750])
        XCTAssertEqual(plain.cues[0].speaker, "Marcus Oyelaran")
        XCTAssertEqual(plain.cues[0].end, 750)
        XCTAssertEqual(Captions.parse("no captions here").cues.count, 0)
        XCTAssertEqual(Captions.args(vtt)["p_format"], .string("WebVTT"))
    }
}
