import XCTest
@testable import K12StackCore

/// Changing, stopping and copying work, and a due date for one student (0830), as the website's app/class-change.js sends them.
final class ClassChangeTests: XCTestCase {
    private func json(_ s: String) -> JSONValue {
        (try? JSONDecoder().decode(JSONValue.self, from: Data(s.utf8))) ?? .null
    }

    private func step(_ call: ServerCall, _ args: String) -> LearningScreens.Step { LearningScreens.Step(call, json(args)) }

    private let begun = #"""
    {"allowed": true, "locked": null, "so_far": {"turned_in": 3, "graded": 2, "scored": 2, "started": 4}, "can_delete": false,
     "work": {"id": "a1", "class": "m3", "title": "Practice set 1", "instructions": "Do all six", "category": "Daily work", "points": 20, "due_at": "2026-12-01T22:00:00+00:00", "due_on": "2026-12-01",
              "standards": ["s1", "s2", "s3", "s4"], "submission_type": "online", "kind": "work", "status": "published", "stopped": false},
     "categories": [{"name": "Assessments", "weight": 60}, {"name": "Daily work", "weight": 40}], "classes": [{"id": "m3", "name": "Math, Grade 3 (period 1)"}, {"id": "m4", "name": "Math, Grade 3 (period 2) (demo)"}],
     "students": [{"id": "p1", "name": "Bennett, Rhys", "for": true, "due_on": "2026-12-08", "done": false}, {"id": "p2", "name": "Foster, Talia", "for": true, "due_on": null, "done": true}, {"id": "p3", "name": "Ibarra, Lena", "for": false, "due_on": null, "done": false}]}
    """#

    private var fresh: LearningScreens.WorkEditor {
        LearningScreens.WorkEditor(json: json(begun.replacingOccurrences(of: #""turned_in": 3, "graded": 2, "scored": 2, "started": 4}, "can_delete": false"#, with: #""turned_in": 0, "graded": 0, "scored": 0, "started": 0}, "can_delete": true"#)))
    }

    func testTheFormSaysWhatHappensToWorkAlreadyDone() {
        let e = LearningScreens.WorkEditor(json: json(begun))
        let form = LearningScreens.changeForm(e, standards: [LearningScreens.Standard(id: "s1", code: "DM3.1", statement: "Adds and subtracts within 1,000")])
        XCTAssertTrue(form.intro.hasPrefix("Students have started this. Turned in: 3 · Graded: 2. If you change the due date"))
        XCTAssertEqual(form.fields.map(\.name), ["t", "c", "p", "s", "d", "s1", "s2", "s3", "i"], "How it is turned in isn't asked once students have turned it in")
        XCTAssertEqual(form.fields.map(\.value), ["Practice set 1", "Daily work", "20", "keep", "2026-12-01", "s1", "s2", "s3", "Do all six"])
        let made = form.calls(["t": "Practice set 1", "c": "Daily work", "p": "40", "s": "percent", "d": "2026-12-08", "s1": "s1", "i": "Do all six"])
        XCTAssertEqual(made, [step(.change_assignment, #"{"p_id": "a1", "p_title": "Practice set 1", "p_instructions": "Do all six", "p_category": "Daily work", "p_points": 40, "p_due_date": "2026-12-08", "p_standards": ["s1", "s4"], "p_submission_type": "online", "p_scores": "percent"}"#)],
                       "The fourth TEKS, which the phone doesn't show, stays")
        XCTAssertEqual(form.done(json(#"{"allowed": true, "regraded": 2}"#)), "Saved. Worked out again for 2 students.")
        XCTAssertEqual(form.done(json(#"{"allowed": true, "regraded": 0}"#)), "Saved.")
    }

    func testBeforeAnyoneStartsItIsAPlainForm() {
        let form = LearningScreens.changeForm(fresh, standards: [])
        XCTAssertEqual(form.intro, "")
        XCTAssertEqual(form.fields.map(\.name), ["t", "c", "p", "d", "k", "s1", "s2", "s3", "i"])
        XCTAssertNil(form.calls(["t": "x", "k": "online", "p": "ten"]), "Points are a number")
    }

    func testWorkIsDeletedOnlyBeforeAnyoneStarts() {
        XCTAssertEqual(LearningScreens.takeBackForm(fresh)?.calls([:]), [step(.delete_assignment, #"{"p_id": "a1"}"#)])
        let stop = LearningScreens.takeBackForm(LearningScreens.WorkEditor(json: json(begun)))
        XCTAssertEqual(stop?.title, "Stop giving Practice set 1?")
        XCTAssertEqual(stop?.calls([:]), [step(.stop_assignment, #"{"p_id": "a1"}"#)])
        let stopped = LearningScreens.WorkEditor(json: json(begun.replacingOccurrences(of: #""status": "published", "stopped": false"#, with: #""status": "closed", "stopped": true"#)))
        XCTAssertNil(LearningScreens.takeBackForm(stopped))
        XCTAssertEqual(LearningScreens.giveAgainForm(stopped).calls([:]), [step(.stop_assignment, #"{"p_id": "a1", "p_stop": false}"#)])
    }

    func testOneStudentGetsADateOfTheirOwn() {
        let e = LearningScreens.WorkEditor(json: json(begun)), form = LearningScreens.studentDateForm(e)
        guard case let .choice(who)? = form.fields.first?.kind else { return XCTFail("The student is a choice") }
        XCTAssertEqual(who.map(\.value), ["p1", "p2"], "Only the students it is for")
        XCTAssertNil(form.calls(["s": "p2"]))
        XCTAssertEqual(form.calls(["s": "p2", "d": "2026-12-10"]), [step(.give_student_date, #"{"p_assignment": "a1", "p_student": "p2", "p_due_date": "2026-12-10"}"#)])
        XCTAssertEqual(e.ownDates.map(\.id), ["p1"])
        XCTAssertEqual(LearningScreens.dateBackForm(e, e.ownDates[0]).calls([:]), [step(.give_student_date, #"{"p_assignment": "a1", "p_student": "p1", "p_due_date": null}"#)])
    }

    func testACopyMovesTheDateByTheDaysPicked() {
        let form = LearningScreens.copyWorkForm(LearningScreens.WorkEditor(json: json(begun)))
        XCTAssertEqual(form.calls(["to": "m4", "n": "-7"]), [step(.copy_assignment, #"{"p_id": "a1", "p_to": "m4", "p_shift_days": -7}"#)])
        XCTAssertEqual(form.calls(["to": "m4", "n": ""]), [step(.copy_assignment, #"{"p_id": "a1", "p_to": "m4", "p_shift_days": null}"#)])
        XCTAssertNil(form.calls(["to": "m4", "n": "a week"]))
        XCTAssertEqual(form.done(json(#"{"allowed": true, "no_category": true, "off_days": [{"id": "x", "title": "Essay", "due_on": "2026-11-27"}]}"#)),
                       "Copied as a draft. That class has no category by the same name, so choose one. Check these dates, there is no school that day: Essay (Nov 27, 2026).")
    }

    func testStoppedWorkSaysSo() {
        let a = LearningScreens.Assignment(json: json(#"{"id": "a1", "title": "Set 1", "points": 20, "submission_type": "online", "status": "closed", "only_some": true, "for": ["p1"], "stopped": true}"#))
        XCTAssertEqual(a?.detailWords, "No category · 20 points · Online · Stopped")
    }

    // MARK: Categories and weights

    private let weights = #"""
    {"allowed": true, "locked": false, "same": false, "total": 100, "no_category": 0,
     "categories": [{"id": "g1", "name": "Tests", "weight": 60, "drop": 0, "work": 4}, {"id": "g2", "name": "Daily work", "weight": 40, "drop": 1, "work": 9}],
     "district": [{"name": "Tests", "weight": 70}, {"name": "Homework", "weight": 30}]}
    """#

    func testTheWholeSetIsSavedAtOnce() {
        let w = LearningScreens.Weights(json: json(weights)), form = LearningScreens.categoriesForm(w, classID: "m3")
        XCTAssertEqual(form.fields.map(\.name), ["n0", "w0", "n1", "w1", "n2", "w2", "n3", "w3", "to"])
        XCTAssertEqual(form.calls(["n0": "Tests", "w0": "50", "n1": "Daily work", "w1": "30", "n2": "Projects", "w2": "20"]),
                       [step(.save_categories, #"{"p_class": "m3", "p_categories": [{"id": "g1", "name": "Tests", "weight": 50, "drop": 0}, {"id": "g2", "name": "Daily work", "weight": 30, "drop": 1}, {"name": "Projects", "weight": 20}], "p_move_to": null}"#)])
        XCTAssertEqual(form.calls(["n0": "Tests", "w0": "100", "n1": "", "w1": "40", "to": "Tests"]),
                       [step(.save_categories, #"{"p_class": "m3", "p_categories": [{"id": "g1", "name": "Tests", "weight": 100, "drop": 0}], "p_move_to": "Tests"}"#)], "An empty name takes it out")
        XCTAssertNil(form.calls(["n0": "Tests", "w0": "half"]))
        XCTAssertEqual(form.done(json(#"{"allowed": true, "changed": 12}"#)), "Saved. 12 averages changed.")
        XCTAssertEqual(form.done(json(#"{"allowed": true, "changed": 0}"#)), "Saved. No average changed.")
    }

    func testTheDistrictsOwnSetSaysWhereOtherWorkGoes() {
        let w = LearningScreens.Weights(json: json(weights)), form = LearningScreens.districtCategoriesForm(w, classID: "m3")
        XCTAssertEqual(w.districtWords, "Tests 70%, Homework 30%")
        XCTAssertEqual(form.fields.map(\.label), ["Work in Daily work goes to"])
        XCTAssertNil(form.calls([:]))
        XCTAssertEqual(form.calls(["to": "Homework"]), [step(.save_categories, #"{"p_class": "m3", "p_categories": null, "p_move_to": "Homework"}"#)])
    }

    func testTheGradebooksFileKeepsItsName() {
        let file = GovernanceScreens.Action.written(json(#"{"allowed": true, "name": "gradebook-math-grade-3-2026-12-29.csv", "text": "Student,Average"}"#))
        XCTAssertEqual(file?.name, "gradebook-math-grade-3-2026-12-29.csv")
        XCTAssertEqual(file?.words, "Student,Average")
    }
}
