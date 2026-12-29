import XCTest
@testable import K12StackCore

/// Planning, federal programs and governance on the phone (0255). Each choice runs the stack's own function, which
/// checks again who may; the phone holds no rule.
final class PlanningFederalTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func item(_ source: String, _ key: String) -> WorkItem {
        WorkItem(source: source, stack: "planning", key: key, title: "", detail: "", due: nil, link: nil)
    }

    private let org = "a0000000-0000-0000-0000-000000000001"
    private let sha = String(repeating: "ab", count: 32)
    private let plan = "26436e83-a044-4de4-94a8-c74e02db0235"
    private let objective = "a0016490-4835-4219-9ba3-45e8336adef8"
    private let window = "2b44cd31-3f23-448b-9ea5-dfe4209f445a"
    private let requirement = "d849c47f-9b37-4aaa-97ab-165be161d3c1"

    // MARK: Decided on the card

    func testApprovingOrReturningAPlanRunsPfDecidePlan() throws {
        let todo = item("planning.approve", plan)
        let decision = try XCTUnwrap(Decision.make(for: todo, tone: "warn", recommend: "approve"))
        XCTAssertEqual(decision.recommended, .approve)
        let approve = try XCTUnwrap(decision.option(.approve))
        XCTAssertEqual(Decision.args(approve, item: todo, reason: ""),
                       .object(["p_id": .string(plan), "p_approve": .bool(true)]))
        let back = try XCTUnwrap(decision.option(.decline))
        XCTAssertTrue(back.needsReason)
        XCTAssertEqual(Decision.args(back, item: todo, reason: " Add a measure for goal 2. "),
                       .object(["p_id": .string(plan), "p_approve": .bool(false), "p_reason": .string("Add a measure for goal 2.")]))
        XCTAssertNil(decision.option(.hold)?.call, "Planning has no hold step")
    }

    func testAnActionStepIsMarkedDoneWithAnOptionalNote() throws {
        let todo = item("planning.action", "30edb87e-a3dd-400e-8000-000000000001")
        let decision = try XCTUnwrap(Decision.make(for: todo, tone: "ok", recommend: "approve"))
        let done = try XCTUnwrap(decision.option(.approve))
        XCTAssertEqual(done.call, .pf_complete_action)
        XCTAssertFalse(done.needsReason)
        XCTAssertEqual(Decision.args(done, item: todo, reason: ""), .object(["p_id": .string(todo.key)]))
        XCTAssertEqual(Decision.args(done, item: todo, reason: "Regrouped all three grades."),
                       .object(["p_id": .string(todo.key), "p_note": .string("Regrouped all three grades.")]))
        XCTAssertNil(decision.option(.decline))
        XCTAssertEqual(Decision.done(try XCTUnwrap(decision.option(.hold))), "Not yet. It stays on your list.")
    }

    func testFederalDocumentationIsAcceptedTakenUnderReviewOrReturned() throws {
        let todo = item("federal_programs.review", requirement)
        let decision = try XCTUnwrap(Decision.make(for: todo, tone: "warn", recommend: "hold"))
        XCTAssertEqual(decision.recommended, .hold)
        let accept = try XCTUnwrap(decision.option(.approve))
        XCTAssertEqual(Decision.args(accept, item: todo, reason: ""),
                       .object(["p_requirement": .string(requirement), "p_accept": .bool(true)]))
        let hold = try XCTUnwrap(decision.option(.hold))
        XCTAssertEqual(Decision.args(hold, item: todo, reason: ""),
                       .object(["p_requirement": .string(requirement), "p_accept": .null]), "under review")
        XCTAssertEqual(Decision.done(hold), "Marked under review. Whoever submitted it sees that you have it.")
        let back = try XCTUnwrap(decision.option(.decline))
        XCTAssertTrue(back.needsReason)
        XCTAssertEqual(Decision.args(back, item: todo, reason: "The sign-in sheet is missing."),
                       .object(["p_requirement": .string(requirement), "p_accept": .bool(false), "p_note": .string("The sign-in sheet is missing.")]))
    }

    func testADirectiveOrPriorityIsClosedWithANote() throws {
        let id = "a675d0db-2000-4000-8000-000000000001"
        let directive = item("governance.owned", "directive:\(id)")
        let d = try XCTUnwrap(Decision.make(for: directive, tone: "warn", recommend: "hold"))
        XCTAssertEqual(d.recommended, .hold)
        let done = try XCTUnwrap(d.option(.approve))
        XCTAssertTrue(done.needsReason)
        XCTAssertEqual(done.call, .save_directive)
        XCTAssertEqual(Decision.args(done, item: directive, reason: "Reported at the December meeting."),
                       .object(["p_id": .string(id), "p_fields": .object(["status": .string("Done"), "note": .string("Reported at the December meeting.")])]))
        let priority = item("governance.owned", "priority:\(id)")
        let p = try XCTUnwrap(Decision.make(for: priority, tone: "ok", recommend: "hold"))
        let drop = try XCTUnwrap(p.option(.decline))
        XCTAssertEqual(drop.call, .save_priority)
        XCTAssertEqual(Decision.args(drop, item: priority, reason: "Folded into the reading plan."),
                       .object(["p_id": .string(id), "p_fields": .object(["status": .string("Dropped"), "note": .string("Folded into the reading plan.")])]))
        XCTAssertNil(Decision.make(for: item("governance.owned", "meeting:\(id)"), tone: nil, recommend: nil))
    }

    func testNoneOfTheseIsApprovedFromTheLockScreen() {
        let work = [item("planning.approve", plan), item("planning.action", plan), item("federal_programs.review", requirement),
                    item("governance.owned", "directive:\(plan)")]
        XCTAssertTrue(ApprovalAlerts.fresh(in: work, seen: []).isEmpty)
    }

    // MARK: The review card's files and who is next

    func testTheReviewCardListsItsFilesAndOnlyOpensStoredOnes() {
        let review = ToDoReview(json: json(#"""
        {"allowed": true, "item": {}, "review": {
          "facts": [["Requirement", "School-parent compact"]],
          "files": [{"title": "Compact, signed (sample)", "path": null, "dated_on": "2026-10-01"},
                    {"title": "Compact, Spanish", "path": "\#(org)/\#(sha).pdf"},
                    {"title": "Odd path", "path": "elsewhere/\#(sha).pdf"}],
          "rec": {"tone": "warn", "verdict": "Open the files, then decide", "summary": "", "reasons": [], "recommend": "hold"},
          "next": {"who": "You", "mine": true, "text": "Open the files."}}}
        """#), title: "Review")
        XCTAssertEqual(review.files.map(\.title), ["Compact, signed (sample)", "Compact, Spanish", "Odd path"])
        XCTAssertEqual(review.files.map(\.canOpen), [false, true, false], "a path the phone doesn't trust is not opened")
        XCTAssertEqual(review.files[1].ext, "pdf")
        XCTAssertEqual(review.next?.text, "Open the files.")
    }

    func testDocumentsAreReadOnlyFromTheDistrictBucket() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://example.org", key: "sb_publishable_test"))
        let made = try XCTUnwrap(requests.downloadDocument(path: "\(org)/\(sha).pdf", accessToken: "t"))
        XCTAssertEqual(made.httpMethod, "GET")
        XCTAssertEqual(made.url?.path, "/storage/v1/object/authenticated/district-documents/\(org)/\(sha).pdf")
        XCTAssertNil(requests.downloadDocument(path: "\(org)/../\(sha).pdf", accessToken: "t"))
        XCTAssertNil(requests.downloadDocument(path: "\(org)/\(sha).exe", accessToken: "t"))
    }

    // MARK: Screens of their own

    func testReviewsAndFederalDocumentationOpenTheirOwnScreens() {
        XCTAssertEqual(ToDoReview.action(for: item("planning.review", "\(objective):\(window)")),
                       .planningReview(objective: objective, window: window))
        XCTAssertEqual(ToDoReview.action(for: item("planning.review", "not-a-key")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("federal_programs.evidence", requirement)), .federalEvidence(requirement))
        XCTAssertEqual(ToDoReview.action(for: item("federal_programs.evidence", "")), .web)
    }

    func testTheReviewFormReadsWhereTheObjectiveStands() throws {
        let form = PlanningReviewForm(json: json(#"""
        {"allowed": true, "objective": "\#(objective)", "window": "\#(window)",
         "statement": "Raise the district attendance rate from 93.1 percent to 95 percent.",
         "plan_title": "District improvement plan, 2026-27", "unit_name": "District", "window_name": "Fall formative review",
         "kind": "Formative", "due_on": "2026-12-25", "baseline": 93.1, "target": 95, "unit": "%", "expected": 93.87,
         "actual": 93.3, "actual_on": "2026-10-02", "status": "Draft",
         "fields": {"implementation": "Under way", "evidence": "Six-weeks attendance report", "obstacles": null,
                    "corrective": null, "changes": null, "next_review_on": "2027-03-01"},
         "implementations": ["Not started", "Under way", "Done", "Stopped"], "may_write": true,
         "next": {"who": "You", "mine": true, "text": "File it by Dec 25."}}
        """#))
        XCTAssertTrue(form.allowed)
        XCTAssertEqual(form.fields.implementation, "Under way")
        XCTAssertEqual(form.fields.nextReviewOn, "2027-03-01")
        XCTAssertEqual(form.onTrack, "Behind: 93.3 % against 93.87 % expected by now.")
        XCTAssertNil(PlanningReviewForm.fileProblem(form.fields))
        var empty = form.fields
        empty.evidence = " "
        XCTAssertEqual(PlanningReviewForm.fileProblem(empty), "Name the evidence the review rests on before filing.")
        let args = PlanningReviewForm.saveArgs(objective: objective, window: window, fields: form.fields, file: true)
        XCTAssertEqual(args["p_file"], .bool(true))
        XCTAssertEqual(args["p_fields"]?["obstacles"], .null)
        XCTAssertEqual(args["p_fields"]?["evidence"], .string("Six-weeks attendance report"))
    }

    func testAReviewCarriesItsFilesAndTakesOneOffByItsOwnId() throws {
        let form = PlanningReviewForm(json: json(#"""
        {"allowed": true, "may_write": true, "files": [
          {"id": "33333333-3333-4333-8333-333333333333", "document": "11111111-1111-4111-8111-111111111111", "title": "Benchmark, fall",
           "path": "\#(org)/\#(sha).pdf", "added_by": "Theo Vance", "dated_on": "2026-12-01"},
          {"title": "No id, so it is left out"}]}
        """#))
        XCTAssertEqual(form.files.map(\.file.title), ["Benchmark, fall"])
        XCTAssertTrue(form.files[0].file.canOpen)
        XCTAssertEqual(PlanningReviewForm.removeArgs(form.files[0]), .object(["p_id": .string("33333333-3333-4333-8333-333333333333")]))
        let doc = try XCTUnwrap(UploadedDocument(sha256: sha, ext: "jpg"))
        XCTAssertEqual(PlanningReviewForm.uploadArgs(objective: objective, window: window, document: doc, title: " Sign-in sheet "),
                       .object(["p_objective": .string(objective), "p_window": .string(window), "p_doc": doc.json, "p_title": .string("Sign-in sheet")]))
    }

    func testTheFederalCardOffersOnlyFilesNotAlreadyFiled() throws {
        let card = FederalRequirement(json: json(#"""
        {"allowed": true, "id": "\#(requirement)", "name": "Notice: teacher not meeting certification",
         "asks": "Timely notice to parents.", "status": "Returned", "flag": "Overdue", "due_on": "2026-12-10",
         "grant_name": "Title I, Part A", "unit_name": "Riverbend Elementary", "responsible_name": "Maya Ellison (synthetic)",
         "evidence": [{"document": "11111111-1111-4111-8111-111111111111", "title": "Letter, English", "path": "\#(org)/\#(sha).pdf"}],
         "my_files": [{"document": "11111111-1111-4111-8111-111111111111", "title": "Letter, English"},
                      {"document": "22222222-2222-4222-8222-222222222222", "title": "Annual meeting sign-in"}],
         "may_attach": true, "may_submit": true, "return_note": "Add the Spanish letter.",
         "next": {"who": "Maya Ellison (synthetic)", "mine": true, "text": "Correct what the reviewer asked for."}}
        """#))
        XCTAssertEqual(card.evidence.count, 1)
        XCTAssertEqual(card.myFiles.map(\.title), ["Annual meeting sign-in"])
        XCTAssertEqual(card.returnNote, "Add the Spanish letter.")
        XCTAssertEqual(FederalRequirement.reuseArgs(card.id, file: card.myFiles[0]),
                       .object(["p_requirement": .string(requirement), "p_document": .string("22222222-2222-4222-8222-222222222222"),
                                "p_title": .string("Annual meeting sign-in")]))
        let doc = try XCTUnwrap(UploadedDocument(sha256: sha, ext: "pdf"))
        XCTAssertEqual(FederalRequirement.uploadArgs(card.id, document: doc, title: " Letter, Spanish "),
                       .object(["p_requirement": .string(requirement), "p_doc": doc.json, "p_title": .string("Letter, Spanish")]))
        XCTAssertEqual(FederalRequirement.submitArgs(card.id, note: ""), .object(["p_requirement": .string(requirement)]))
    }
}
