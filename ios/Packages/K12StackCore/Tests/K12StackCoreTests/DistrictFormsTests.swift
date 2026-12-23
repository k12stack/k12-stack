import XCTest
@testable import K12StackCore

/// Forms any department makes (0376): what the server's answers become on the phone, which questions show, and what each step
/// sends. The answers are the demo district's own.
final class DistrictFormsTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testTheFirstScreenSaysWhatWaitsAndWhatToFillIn() {
        let h = DistrictForms.Home(json: json(#"""
        {"fill": [{"by": "Demo Help Desk Clerk", "no": 1, "form": "f7600000-0000-0000-0000-000000000002", "many": true, "mine": null, "note": null, "unit": "technology", "state": "Open", "title": "Classroom equipment request", "consent": false, "version": "f7610000-0000-0000-0000-000000000002", "answered": null, "audience": "staff", "opens_on": null, "closes_on": null, "unit_name": "Information Technology"}], "sent": [], "build": [{"id": "campus_rbe", "kind": "campus", "name": "Riverbend Elementary"}], "forms": [{"by": "Demo Teacher", "no": 1, "form": "f7600000-0000-0000-0000-000000000001", "live": true, "many": false, "note": null, "unit": "campus_rbe", "state": "Open", "title": "Grade 3 science museum trip", "answers": 8, "consent": true, "version": "f7610000-0000-0000-0000-000000000001", "audience": "families", "opens_on": "2026-12-18", "closes_on": "2027-01-01", "unit_name": "Riverbend Elementary"}, {"by": "Gloria Pham (synthetic)", "no": 1, "form": "f7600000-0000-0000-0000-000000000003", "live": false, "many": false, "note": null, "unit": "campus_rbe", "state": "Waiting for approval", "title": "Helping at the spring open house", "answers": 0, "consent": false, "version": "f7610000-0000-0000-0000-000000000003", "audience": "staff", "opens_on": null, "closes_on": null, "unit_name": "Riverbend Elementary"}], "decide": [{"at": "2026-12-22T10:32:27.95196+00:00", "id": "2333601a-e529-4c86-bbb7-b845b3d4851d", "from": "Demo Teacher", "title": "Classroom equipment request"}], "allowed": true, "approve": [{"by": "Gloria Pham (synthetic)", "no": 1, "form": "f7600000-0000-0000-0000-000000000003", "many": false, "note": null, "unit": "campus_rbe", "flags": 0, "state": "Waiting for approval", "title": "Helping at the spring open house", "answers": 0, "consent": false, "version": "f7610000-0000-0000-0000-000000000003", "audience": "staff", "opens_on": null, "closes_on": null, "unit_name": "Riverbend Elementary"}]}
        """#))
        XCTAssertTrue(h.allowed)
        XCTAssertEqual(h.build.first?.id, "campus_rbe")
        XCTAssertEqual(h.fill.first?.mineWords, "When you need it")
        XCTAssertEqual(h.decide.first?.from, "Demo Teacher")
        XCTAssertEqual(h.approve.first?.state, "Waiting for approval")
        XCTAssertFalse(DistrictForms.Home(json: json(#"{"allowed": false, "reason": "Forms are for district staff."}"#)).allowed)
    }

    func testAQuestionShowsOnlyWhenItsAnswerIsGivenAndAHiddenOneIsNotSent() {
        let f = DistrictForms.ToFill(json: json(#"""
        {"no": 1, "form": "f7600000-0000-0000-0000-000000000002", "last": null, "many": true, "open": true, "unit": "Information Technology", "intro": "Ask Technology for small classroom equipment. Your supervisor approves first, then Technology.", "route": ["supervisor", "department_head"], "title": "Classroom equipment request", "allowed": true, "consent": null, "private": false, "version": "f7610000-0000-0000-0000-000000000002", "opens_on": null, "sections": [{"title": "What you need", "questions": [{"id": "item", "kind": "choice", "label": "What do you need?", "choices": ["Document camera", "Headphones", "Extra charger", "Something else"], "required": true}, {"id": "other", "kind": "short", "label": "What is it?", "show_if": {"q": "item", "is": "Something else"}, "required": true}, {"id": "how_many", "kind": "number", "label": "How many?", "required": true}, {"id": "needed_by", "kind": "date", "label": "When do you need it?", "required": false}, {"id": "why", "help": "One or two sentences.", "kind": "long", "label": "How will students or staff use it?", "required": true}, {"id": "photo", "kind": "file", "label": "A photo or a quote, if you have one", "required": false}]}], "closes_on": null}
        """#))
        XCTAssertTrue(f.allowed && f.open && f.many)
        XCTAssertFalse(DistrictForms.showing(f.parts, [:]).contains("other"))
        XCTAssertTrue(DistrictForms.showing(f.parts, ["item": "Something else"]).contains("other"))
        XCTAssertEqual(DistrictForms.missing(f.parts, ["item": "Something else"]), "Answer \"What is it?\".")
        XCTAssertNil(DistrictForms.missing(f.parts, ["item": "Headphones", "how_many": "2", "why": "Reading"]))
        XCTAssertEqual(f.routeWords, "After you send it: your supervisor, then the head of the department that sent the form.")
        let sent = f.args(["item": "Headphones", "other": "left over", "how_many": "2", "why": " Reading "], says: nil, replaces: "a1")
        XCTAssertNil(sent["p_answers"]?["other"])
        XCTAssertEqual(sent["p_answers"]?["why"]?.string, "Reading")
        XCTAssertEqual(sent["p_says"]?.isNull, true)
        XCTAssertEqual(sent["p_replaces"]?.string, "a1")
        XCTAssertEqual(DistrictForms.sentWords(json(#"{"allowed": true, "goes_to": "Maya Ellison (synthetic)"}"#)), "Sent. Maya Ellison looks at it next.")
    }

    func testANoAsksNothingMore() {
        let f = DistrictForms.ToFill(json: json(#"""
        {"allowed": true, "open": true, "form": "f", "title": "Trip", "unit": "Riverbend Elementary", "consent": "My student may go.", "many": false,
         "sections": [{"title": "", "questions": [{"id": "lunch", "kind": "yesno", "label": "School lunch?", "required": true}]}], "route": []}
        """#))
        let no = f.args(["lunch": "Yes"], says: false)
        XCTAssertEqual(no["p_says"]?.bool, false)
        XCTAssertEqual(no["p_answers"]?.object?.count, 0)
        XCTAssertEqual(f.args(["lunch": "Yes"], says: true)["p_answers"]?["lunch"]?.string, "Yes")
    }

    func testTheApproverReadsThePrivateQuestionsFirst() {
        let v = DistrictForms.Version(json: json(#"""
        {"by": "Demo Teacher", "no": 1, "form": "f7600000-0000-0000-0000-000000000001", "many": false, "note": null, "unit": "campus_rbe", "flags": [{"id": "medicine", "why": "Health", "label": "Does your student need medicine during the trip?"}, {"id": "medicine_what", "why": "Health", "label": "What medicine, and when?"}], "intro": "Our class is going to a science museum by school bus, and back before the end of the school day. (Demo)", "route": [], "state": "Open", "title": "Grade 3 science museum trip", "sha256": "e302563a1d5ec1c663265a632ab6305cd3c0ec299fd87a23057774e621034cd5", "status": "Approved", "allowed": true, "answers": 8, "consent": true, "version": "f7610000-0000-0000-0000-000000000001", "audience": "families", "opens_on": "2026-12-18", "sections": [{"title": "The day", "questions": [{"id": "lunch", "kind": "choice", "label": "What will your student eat?", "choices": ["School lunch", "Lunch from home"], "required": true}]}, {"title": "Keeping your student well", "questions": [{"id": "medicine", "kind": "yesno", "label": "Does your student need medicine during the trip?", "required": true}, {"id": "medicine_what", "help": "The teacher and the principal read this.", "kind": "long", "label": "What medicine, and when?", "show_if": {"q": "medicine", "is": "Yes"}, "required": true}, {"id": "ride", "kind": "short", "label": "A phone number for the day of the trip"}]}], "staff_to": {}, "to_words": "Families: Riverbend Elementary; Math, Grade 3 (period 1)", "closes_on": "2027-01-01", "family_to": {"classes": ["e48ccfe0-2d49-4f66-94a6-f90ccefd3b2a"], "campuses": ["campus_rbe"]}, "unit_name": "Riverbend Elementary", "may_change": true, "may_decide": false, "approved_at": "2026-12-18T10:32:27.95196+00:00", "approved_by": "Maya Ellison (synthetic)", "consent_text": "My student may go on this trip."}
        """#))
        XCTAssertEqual(v.flags["medicine"], "Health")
        XCTAssertNil(v.decideArgs(approve: true, note: "", readFlags: false))
        XCTAssertEqual(v.decideArgs(approve: true, note: "", readFlags: true)?["p_read_flags"]?.bool, true)
        XCTAssertNil(v.decideArgs(approve: false, note: " ", readFlags: true))
        XCTAssertTrue(DistrictForms.submittedWords(json(#"{"allowed": true, "told": 0}"#)).contains("nobody else here can approve it"))
        XCTAssertEqual(v.decideArgs(approve: false, note: "Shorter", readFlags: false)?["p_note"]?.string, "Shorter")
        XCTAssertEqual(v.toWords, "Families: Riverbend Elementary; Math, Grade 3 (period 1)")
    }

    func testWhoAnsweredKeepsAChangeOfMind() {
        let r = DistrictForms.Results(json: json(#"""
        {"by": "Demo Teacher", "no": 1, "no_": 2, "yes": 5, "form": "f7600000-0000-0000-0000-000000000001", "many": false, "note": null, "unit": "campus_rbe", "asked": 12, "mixed": 0, "staff": [], "state": "Open", "title": "Grade 3 science museum trip", "allowed": true, "answers": 8, "consent": true, "may_run": true, "told_at": "2026-12-18T10:32:27.95196+00:00", "version": "f7610000-0000-0000-0000-000000000001", "answered": 7, "audience": "families", "opens_on": "2026-12-18", "students": [{"id": "d5100000-0000-0000-0000-000000000086", "name": "Morales, Opal", "said": [{"at": "2026-12-22T14:32:27.95196+00:00", "by": "Finn Morales", "id": "1fef8f2b-903b-484e-a262-7d24584af1ca", "no": 1, "how": "In the family portal", "says": false, "status": "Received", "replaced": false}, {"at": "2026-12-21T11:32:27.95196+00:00", "by": "Finn Morales", "id": "6c8300d5-7b20-4a8b-97a7-e22d36a8d156", "no": 1, "how": "In the family portal", "says": true, "status": "Received", "replaced": true}], "grade": "3", "state": "No", "campus": "Riverbend Elementary"}, {"id": "d5100000-0000-0000-0000-000000000083", "name": "Meyer, Abel", "said": [{"at": "2026-12-21T02:32:27.95196+00:00", "by": "Maya Meyer", "id": "7669b535-30dc-4bf3-81df-8eedb66ae3d0", "no": 1, "how": "In the family portal", "says": false, "status": "Received", "replaced": false}], "grade": "3", "state": "No", "campus": "Riverbend Elementary"}, {"id": "d5100000-0000-0000-0000-000000000084", "name": "Nguyen, Kira", "said": [], "grade": "3", "state": "No answer", "campus": "Riverbend Elementary"}], "closes_on": "2027-01-01", "unit_name": "Riverbend Elementary", "small_group": 5, "staff_asked": 0, "hidden_names": 0, "counts_hidden": false, "staff_answered": 0}
        """#))
        XCTAssertEqual(r.asked, 12)
        XCTAssertEqual(r.yes, 5)
        XCTAssertEqual(r.no, 2)
        XCTAssertEqual(r.students("asked").count, 3)
        XCTAssertEqual(r.students("No answer").count, 1)
        XCTAssertTrue(r.students.contains { $0.state == "No" && $0.said.count == 2 && $0.said.contains { $0.words.hasSuffix("(changed since)") } })
        XCTAssertNil(DistrictForms.paperArgs(form: "f", student: "s", adult: "g", says: true, how: " "))
        XCTAssertEqual(DistrictForms.paperArgs(form: "f", student: "s", adult: "g", says: false, how: "Slip")?["p_says"]?.bool, false)
    }

    func testAnAnswerWithItsSteps() {
        let a = DistrictForms.Answer(json: json(#"""
        {"at": "2026-12-22T10:32:27.95196+00:00", "id": "2333601a-e529-4c86-bbb7-b845b3d4851d", "no": 1, "how": "Signed in", "form": "f7600000-0000-0000-0000-000000000002", "from": "Demo Teacher", "says": null, "steps": [{"at": null, "note": null, "role": "supervisor", "step": 1, "person": "Maya Ellison (synthetic)", "status": "Waiting"}, {"at": null, "note": null, "role": "department_head", "step": 2, "person": "Demo IT Director", "status": "Waiting"}], "title": "Classroom equipment request", "before": [], "status": "Waiting", "allowed": true, "answers": [{"kind": "choice", "path": null, "label": "What do you need?", "value": "Document camera", "private": false, "section": "What you need"}, {"kind": "number", "path": null, "label": "How many?", "value": "1", "private": false, "section": "What you need"}, {"kind": "long", "path": null, "label": "How will students or staff use it?", "value": "Showing worked problems to the whole class.", "private": false, "section": "What you need"}], "consent": null, "student": null, "entered_by": null, "may_decide": true}
        """#))
        XCTAssertTrue(a.mayDecide)
        XCTAssertEqual(a.steps.map(\.role), ["Their supervisor", "The head of the department that sent the form"])
        XCTAssertEqual(a.lines.first?.value, "Document camera")
        XCTAssertNil(DistrictForms.decideAnswerArgs(a.id, approve: false, note: ""))
        XCTAssertEqual(DistrictForms.decideAnswerArgs(a.id, approve: true, note: "")?["p_note"]?.isNull, true)
    }

    func testMakingAFormOnThePhone() {
        let c = DistrictForms.Choices(json: json(#"""
        {"allowed": true, "families_on": true, "own_classes_only": true, "units": [{"id": "campus_rbe", "name": "Riverbend Elementary", "kind": "campus"}], "jobs": ["Teacher"],
         "campuses": [{"id": "campus_rbe", "name": "Riverbend Elementary"}], "grades": ["3", "K"], "classes": [{"id": "c1", "name": "Math"}]}
        """#))
        var d = DistrictForms.Draft(unit: "campus_rbe", choices: c)
        XCTAssertNil(d.args)
        XCTAssertEqual(d.campuses, ["campus_rbe"])
        d.title = "Lost keys"
        d.parts[0].questions[0].label = "Which door?"
        d.parts[0].questions[0].kind = "choice"
        d.parts[0].questions[0].choices = ["Front", "", " Back "]
        d.addQuestion(to: 0)
        XCTAssertEqual(d.parts[0].questions[1].id, "q2")
        d.parts[0].questions[1].after = "q1"
        d.parts[0].questions[1].equals = "Back"
        XCTAssertEqual(d.before("q2").map(\.id), ["q1"])
        d.first = "principal"
        d.second = "principal"
        let p = d.args?["p"]
        XCTAssertEqual(p?["route"]?.array?.count, 1)
        XCTAssertEqual(p?["staff_to"]?["everyone"]?.bool, true)
        XCTAssertEqual(p?["sections"]?.array?.first?["questions"]?.array?.first?["choices"]?.array?.count, 2)
        d.remove("q1")
        XCTAssertEqual(d.parts[0].questions.first?.after, "")
        d.remove("q2")
        XCTAssertTrue(d.parts.isEmpty)
    }

    func testAToDoOpensTheRightScreen() {
        let id = "f7600000-0000-0000-0000-000000000001"
        XCTAssertEqual(DistrictForms.Open(key: "answer:\(id)"), .fill(id))
        XCTAssertEqual(DistrictForms.Open(key: "step:\(id)"), .answer(id))
        XCTAssertEqual(DistrictForms.Open(key: "version:\(id)"), .version(id))
        XCTAssertNil(DistrictForms.Open(key: "answer:nothing"))
        XCTAssertEqual(PlainDay.words(CampusScreens.isoDay(DistrictForms.date("2026-12-21") ?? .distantPast)), "Dec 21, 2026")
    }
}
