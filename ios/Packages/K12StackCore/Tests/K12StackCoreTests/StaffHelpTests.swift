import XCTest
@testable import K12StackCore

/// My tickets, how-to guides, the directory and links to other systems (0358, 0359).
final class StaffHelpTests: XCTestCase {
    private func json(_ text: String) -> JSONValue {
        (try? JSONValue.parse(Data(text.utf8))) ?? .null
    }

    func testTheTicketsAPersonSentSayWhereTheyStand() {
        let sent = StaffHelp.SentTickets(json: json("""
        {"allowed": true, "mine": [], "waiting": [], "sent": [
          {"id": "IT-1030", "title": "Sound cuts out", "status": "Waiting on requester", "open": true, "waiting_on_me": true, "next": "IT is waiting on your answer.",
           "place": "Riverbend Elementary · 118", "created_at": "2026-12-22T09:30:00.123456+00:00", "may_reply": true, "may_close": true, "may_reopen": false,
           "replies": [{"id": "r1", "who": "Demo Field Technician (synthetic)", "mine": false, "body": "Only over wireless?", "at": "2026-12-23T09:30:00+00:00"}]},
          {"id": "IT-1031", "title": "Printer", "status": "Resolved", "open": false, "resolution": "New address", "may_reply": true, "may_reopen": true, "replies": []},
          {"title": "no number"}]}
        """))
        XCTAssertTrue(sent.allowed)
        XCTAssertEqual(sent.open.map(\.id), ["IT-1030"])
        XCTAssertEqual(sent.done.map(\.id), ["IT-1031"])
        XCTAssertEqual(sent.waitingOnMe.first?.replies.first?.who, "Demo Field Technician")
        XCTAssertNotNil(sent.open.first?.sent)
        XCTAssertNotNil(sent.open.first?.replies.first?.at)
        XCTAssertTrue(sent.done[0].mayReopen)
        XCTAssertEqual(StaffHelp.SentTickets(json: json(#"{"allowed": false, "reason": "Sign in."}"#)).reason, "Sign in.")
    }

    func testAReplyNeedsWordsAndSaysWhatItDoes() {
        XCTAssertNil(StaffHelp.replyArgs("IT-1", body: "  \n"))
        XCTAssertEqual(StaffHelp.replyArgs("IT-1", body: " Yes "), .object(["p_id": .string("IT-1"), "p_body": .string("Yes"), "p_then": .null]))
        XCTAssertEqual(StaffHelp.replyArgs("IT-1", body: "Still broken", then: .reopen)?["p_then"], .string("Reopen"))
        XCTAssertEqual(StaffHelp.replyArgs("IT-1", body: "Which one?", then: .wait)?["p_then"], .string("Wait"))
        XCTAssertEqual(StaffHelp.closeArgs("IT-1", note: ""), .object(["p_id": .string("IT-1"), "p_note": .null]))
    }

    func testAnITAnswerToDoOpensTheTicketOnThePhone() {
        func item(_ source: String, _ key: String) -> WorkItem {
            WorkItem(source: source, stack: "technology", key: key, title: "", detail: "", due: nil, link: "#/campus/my-tickets")
        }
        XCTAssertEqual(ToDoReview.action(for: item("technology.ticket_answer", "IT-1030")), .myTicket("IT-1030"))
        XCTAssertEqual(ToDoReview.action(for: item("technology.ticket_answer", "")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("employee.guides", "approve:technology")), .guideDesk)
    }

    func testGuides() {
        let found = StaffHelp.GuideResults(json: json("""
        {"allowed": true, "count": 1, "may_write": true, "departments": [{"id": "technology", "name": "Information Technology"}],
         "guides": [{"id": "g1", "version": "v1", "title": "Reset your own password", "department": "technology", "department_name": "Information Technology",
                     "summary": "1. On the sign-in page", "helped": 12, "link": "javascript:alert(1)"}, {"id": "g2"}]}
        """))
        XCTAssertEqual(found.guides.map(\.id), ["g1"], "a guide with no title is left out")
        XCTAssertNil(found.guides[0].link, "only https opens")
        XCTAssertEqual(found.guides[0].footWords, "Information Technology · Helped 12 people")
        XCTAssertEqual(StaffHelp.people(1), "1 person")

        let page = StaffHelp.GuidePage(json: json("""
        {"allowed": true, "id": "g1", "version": "v1", "title": "Reset your own password", "body": "1. Open the page.\\n\\n2. Choose Forgot.", "my_mark": true, "may_edit": true,
         "next": {"id": "g1", "version": "v2", "title": "Reset your password", "body": "1. Open the page.", "status": "Waiting", "by": "Sam"}}
        """))
        XCTAssertEqual(page.guide?.lines, ["1. Open the page.", "2. Choose Forgot."])
        XCTAssertEqual(page.myMark, true)
        XCTAssertEqual(page.next?.version, "v2")
        XCTAssertNil(StaffHelp.GuidePage(json: json(#"{"allowed": true, "id": "g1", "next": null}"#)).next)

        let desk = StaffHelp.GuideDesk(json: json("""
        {"allowed": true, "departments": [], "coming": [{"id": "a", "version": "1", "title": "One", "may_decide": true}, {"id": "b", "version": "2", "title": "Two", "status": "Sent back", "reason": "Say where"}]}
        """))
        XCTAssertEqual(desk.toDecide.map(\.version), ["1"])
        XCTAssertEqual(StaffHelp.decideArgs(desk.toDecide, approve: true), .object(["p_versions": .array([.string("1")]), "p_approve": .bool(true), "p_reason": .null]))
    }

    func testAGuideIsCheckedBeforeItIsSent() {
        var draft = StaffHelp.GuideDraft()
        XCTAssertEqual(draft.problems.count, 3)
        XCTAssertNil(draft.args(send: true))
        draft.department = "technology"
        draft.title = "Scan to email"
        draft.body = "1. Put the page on the glass."
        draft.link = "http://plain.example"
        XCTAssertEqual(draft.problems, ["The link has to start with https://."])
        draft.link = ""
        XCTAssertEqual(draft.args(send: false)?["p_send"], .bool(false))
        XCTAssertEqual(draft.args(send: true)?["p_department"], .string("technology"))
        XCTAssertEqual(draft.args(send: true)?["p_id"], .null)
    }

    func testGuidesAreOfferedOnceThereIsSomethingToLookFor() {
        XCTAssertNil(StaffHelp.offerArgs(title: "Hi", detail: "", workOrder: false))
        XCTAssertEqual(StaffHelp.offerArgs(title: " Projector ", detail: "no sound", workOrder: false),
                       .object(["p_words": .string("Projector no sound"), "p_stack": .string("technology")]))
        XCTAssertEqual(StaffHelp.offerArgs(title: "Too hot", detail: "", workOrder: true)?["p_stack"], .string("work_orders"))
        XCTAssertEqual(StaffHelp.offered(json(#"[{"id": "g", "title": "T", "body": "1. Do it."}]"#)).first?.lines, ["1. Do it."])
        XCTAssertEqual(StaffHelp.markArgs("g", helped: true, beforeTicket: true)["p_before_ticket"], .bool(true))
    }

    func testTheDirectoryShowsWorkDetailsAndCallsThem() {
        let found = StaffHelp.Directory(json: json("""
        {"allowed": true, "count": 2, "may_edit": false, "may_leave_out": false, "im_left_out": false, "left_out": null,
         "units": [{"id": "campus_rbe", "name": "Riverbend Elementary", "kind": "campus"}, {"id": "payroll", "name": "Payroll", "kind": "department"}],
         "people": [{"id": "p1", "name": "Dana Reyes", "title": "Counselor", "where": ["Riverbend Elementary"], "email": "dana@district.example", "phone": "(555) 555-0142", "extension": "4142", "room": "Front office"},
                    {"id": "p2", "name": "Lee Park", "title": "", "where": [], "email": null, "phone": null, "extension": "7"}]}
        """))
        XCTAssertEqual(found.campuses.map(\.id), ["campus_rbe"])
        XCTAssertEqual(found.departments.map(\.id), ["payroll"])
        XCTAssertTrue(found.leftOut.isEmpty)
        let dana = found.people[0]
        XCTAssertEqual(dana.phoneWords, "(555) 555-0142 ext. 4142")
        XCTAssertEqual(dana.call?.absoluteString, "tel:5555550142,4142")
        XCTAssertEqual(dana.mail?.absoluteString, "mailto:dana@district.example")
        XCTAssertEqual(dana.whereWords, "Riverbend Elementary · Front office")
        XCTAssertEqual(found.people[1].phoneWords, "ext. 7")
        XCTAssertNil(found.people[1].call)
        XCTAssertEqual(StaffHelp.directoryArgs(" dana ", from: 50), .object(["p_words": .string("dana"), "p_unit": .null, "p_from": .number(50)]))
        XCTAssertEqual(StaffHelp.contactArgs("p1", phone: "", ext: "12", room: " ")["p_phone"], .null)
        XCTAssertEqual(StaffHelp.leaveOutArgs("p1", out: true)["p_out"], .bool(true))
    }

    func testOnlyAPlainHttpsAddressOpens() {
        XCTAssertNotNil(StaffHelp.webAddress("https://library.district.example/start?x=1"))
        for bad in ["http://library.example", "javascript:alert(1)", "https://name:word@library.example", "tel:911", "https://", "", "library.example"] {
            XCTAssertNil(StaffHelp.webAddress(bad), bad)
        }
        XCTAssertNil(StaffHelp.webAddress(nil))
        let links = StaffHelp.SystemLink.list(json(#"[{"id": "1", "name": "Library", "address": "https://library.example/", "about": "Books"}, {"id": "2", "name": "Bad", "address": "http://x.example"}]"#))
        XCTAssertEqual(links.map(\.name), ["Library"])
        XCTAssertEqual(links.first?.isSample, true, "a made-up address is labeled, and never opened")
        XCTAssertEqual(StaffHelp.SystemLink.list(json(#"[{"id": "3", "name": "Library", "address": "https://example.edu/"}]"#)).first?.isSample, false)
        XCTAssertTrue(StaffHelp.SystemLink.list(json(#"{"allowed": false}"#)).isEmpty)
    }

    func testALinkTechnologyKeeps() {
        let kept = StaffHelp.LinksKept(json: json("""
        {"allowed": true, "may_edit": true, "departments": [{"id": "technology", "name": "Information Technology"}], "campuses": [], "jobs": ["Teacher"],
         "links": [{"id": "l1", "name": "Library", "address": "https://library.example/", "about": "", "departments": [], "campuses": ["campus_rbe"], "jobs": ["Teacher"], "sort": 10, "active": true, "who": "Riverbend Elementary; Teacher"}]}
        """))
        XCTAssertEqual(kept.links.first?.who, "Riverbend Elementary; Teacher")
        XCTAssertEqual(kept.links.first?.args?["p_campuses"], .array([.string("campus_rbe")]))
        var draft = StaffHelp.LinkDraft()
        XCTAssertNil(draft.args)
        draft.name = "Bus lookup"
        draft.address = "https://bus.example/"
        XCTAssertEqual(draft.args?["p_id"], .null)
        XCTAssertEqual(draft.args?["p_departments"], .array([]))
        XCTAssertEqual(draft.args?["p_active"], .bool(true))
    }
}
