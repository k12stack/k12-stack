import XCTest
@testable import K12StackCore

/// Everyday grading on the phone (0590 to 0593): chosen students, steps that wait, lowest scores, lateness, voice comments
/// and drawings, read from the server's answers, with every call compared whole.
final class EverydayGradingTests: XCTestCase {
    private func calls(_ form: Classroom.Form, _ values: [String: String] = [:]) -> [Classroom.Step]? {
        form.calls(SafetyScreens.values(form.fields).merging(values) { _, new in new })
    }

    private func step(_ call: ServerCall, _ args: String) -> Classroom.Step { Classroom.Step(call, json(args)) }

    // MARK: Steps and chosen students

    private var page: Classroom.Page {
        Classroom.Page(json: json(#"""
        {"allowed": true, "viewer": "teacher", "class": {"id": "m3", "name": "Math"},
         "top": [{"id": "h", "kind": "heading", "title": "Start", "open": true}],
         "units": [
           {"id": "u1", "title": "Fractions", "open": true, "items": [
             {"id": "i1", "kind": "page", "title": "What a fraction means", "unit": "u1", "open": true},
             {"id": "i2", "kind": "work", "title": "Fractions check", "unit": "u1", "open": true, "work": {"id": "a2", "kind": "quiz", "status": "published", "points": 17, "only_some": true}},
             {"id": "i3", "kind": "page", "title": "Greater than 1", "unit": "u1", "open": true, "after": {"item": "i2", "title": "Fractions check", "kind": "quiz", "percent": 70}}]},
           {"id": "u2", "title": "Shapes", "open": true, "items": [], "after": {"item": "i3", "title": "Greater than 1", "percent": null}}]}
        """#))
    }

    func testAPageSaysWhatItWaitsForAndWhoWorkIsFor() {
        let p = page
        XCTAssertEqual(p.item("i3")?.after?.words, "Opens after Fractions check, with at least 70%")
        XCTAssertEqual(p.units[1].after?.words, "Opens after Greater than 1")
        XCTAssertNil(p.item("i1")?.after)
        XCTAssertEqual(p.item("i2")?.work?.detailWords, "Quiz · No due date · 17 points · Some students")
    }

    func testChoosingTheStepBefore() throws {
        let p = page
        let form = Classroom.stepForm(p, item: p.item("i3"))
        guard case let .choice(options)? = form.fields.first?.kind else { return XCTFail("The step before is a choice") }
        XCTAssertEqual(options.map(\.value), ["i1", "i2"], "Neither a heading nor the page itself")
        XCTAssertEqual(calls(form), [step(.set_next_step, #"{"p_item": "i3", "p_unit": null, "p_after": "i2", "p_percent": 70}"#)], "It opens with what is set now")
        XCTAssertEqual(calls(form, ["a": "i1"]), [step(.set_next_step, #"{"p_item": "i3", "p_unit": null, "p_after": "i1", "p_percent": null}"#)], "A page has no score to ask for")
        XCTAssertEqual(calls(form, ["a": ""]), [step(.set_next_step, #"{"p_item": "i3", "p_unit": null, "p_after": null, "p_percent": null}"#)])
        XCTAssertNil(calls(form, ["p": "120"]))
        let unit = Classroom.stepForm(p, unit: p.units[0])
        guard case let .choice(outside)? = unit.fields.first?.kind else { return XCTFail("The step before is a choice") }
        XCTAssertEqual(outside, [], "A unit can't wait for something in it")
    }

    func testWhoStillWaits() {
        let w = Classroom.Waiting(json: json(#"{"allowed": true, "waiting": [{"id": "p1", "name": "Kim, Dean", "score": 55}], "let_on": [{"id": "p2", "name": "Foster, Talia"}]}"#))
        XCTAssertEqual(w.waiting.map(\.name), ["Kim, Dean"])
        XCTAssertEqual(w.letOn.map(\.id), ["p2"])
        XCTAssertEqual(Classroom.waitingArgs(item: page.item("i3")), json(#"{"p_item": "i3", "p_unit": null}"#))
        XCTAssertEqual(Classroom.waitingArgs(unit: page.units[1]), json(#"{"p_item": null, "p_unit": "u2"}"#))
        XCTAssertEqual(Classroom.letOnStep("i2", student: "p1", true), step(.let_student_on, #"{"p_item": "i2", "p_student": "p1", "p_yes": true}"#))
    }

    private var book: LearningScreens.Gradebook {
        LearningScreens.Gradebook(json: json(#"""
        {"allowed": true, "viewer": "teacher", "passing": 70, "class": {"id": "m3", "course": "Math"}, "letters": "A 90, B 80, F 0", "late_rule": {"per_day": 10, "most": 30},
         "categories": [{"id": "c1", "name": "Tests", "weight": 60, "drop": 0}, {"id": "c2", "name": "Daily work", "weight": 40, "drop": 1}],
         "assignments": [{"id": "a1", "title": "Practice", "points": 20, "status": "published", "submission_type": "online"},
                         {"id": "a2", "title": "Extra practice", "points": 10, "status": "published", "only_some": true, "for": ["p1"]}],
         "students": [{"id": "p1", "name": "Rivera, Mia", "average": 83.2, "letter": "B", "dropped": ["a1"],
                       "work": {"a1": {"state": "graded", "score": 12, "counts": 10, "late": true, "late_percent": 10}, "a2": {"state": "not_started"}}},
                      {"id": "p2", "name": "Kim, Dean", "average": 60, "work": {"a1": {"state": "not_open"}}}]}
        """#))
    }

    func testChosenStudentsAreSentByIdAndNobodyIsNotAChoice() {
        let all = book.students
        XCTAssertEqual(Classroom.whoStep("a2", only: ["p1"], of: all), step(.set_assignment_students, #"{"p_assignment": "a2", "p_students": ["p1"]}"#))
        XCTAssertEqual(Classroom.whoStep("a2", only: nil, of: all), step(.set_assignment_students, #"{"p_assignment": "a2", "p_students": null}"#))
        XCTAssertNil(Classroom.whoStep("a2", only: [], of: all))
    }

    // MARK: Lowest scores, lateness and letters

    func testTheGradebookShowsWhatCountsAndWhatIsLeftOut() {
        let g = book, mia = g.students[0], dean = g.students[1]
        XCTAssertEqual(mia.averageWords, "83.2% B")
        XCTAssertEqual(dean.averageWords, "60%")
        XCTAssertEqual(g.cell(mia, g.assignments[0]), LearningScreens.Cell(words: "50% · 10 of 20 · late, 10% off · left out of the average", tone: ""), "A score left out is never red")
        XCTAssertEqual(g.cell(dean, g.assignments[0]).words, "Not open yet")
        XCTAssertEqual(g.cell(dean, g.assignments[1]).words, "Not for them")
        XCTAssertTrue(g.assignments[1].isFor("p1"))
        XCTAssertFalse(g.assignments[1].isFor("p2"))
        XCTAssertEqual(g.ruleWords, "Left out of each average: the lowest 1 in Daily work. Late work turned in online loses 10% of the points a day, 30% at most, unless you take nothing off. Letters: A 90, B 80, F 0.")
    }

    func testOnlyTheCategoriesThatChangedAreSaved() {
        let form = LearningScreens.dropForm(book)
        XCTAssertNil(calls(form), "Nothing changed")
        XCTAssertEqual(calls(form, ["c0": "2"]), [step(.set_drop_lowest, #"{"p_category": "c1", "p_drop": 2}"#)])
        XCTAssertEqual(calls(form, ["c1": ""]), [step(.set_drop_lowest, #"{"p_category": "c2", "p_drop": 0}"#)])
    }

    func testTakingNothingOffIsItsOwnStepAfterTheGrade() {
        let g = book, form = LearningScreens.gradeForm(g, g.assignments[0], g.students[0])
        XCTAssertEqual(calls(form)?.map(\.call), [.grade_work], "The rule stays unless the teacher says so")
        let both = calls(form, ["lw": "Yes"])
        XCTAssertEqual(both?.map(\.call), [.grade_work, .waive_late])
        XCTAssertEqual(both?.last, step(.waive_late, #"{"p_assignment": "a1", "p_student": "p1", "p_waive": true}"#))
        XCTAssertEqual(form.done(json(#"{"allowed": true, "late_percent": 10, "counts": 10.8}"#)), "Saved. It counts 10.8, after 10% off for lateness.")
        XCTAssertNil(LearningScreens.gradeForm(g, g.assignments[0], g.students[1]).fields.first { $0.name == "lw" }, "Not asked of work that wasn't late")
    }

    func testAGradeSaysWhatLatenessTook() {
        let mine = FamilyApp.MyWork(json: json(#"""
        {"allowed": true, "assignment": {"id": "a1", "points": 20, "submission_type": "online"}, "work": {}, "grade": {"score": 16, "counts": 14, "late_percent": 10, "dropped": true}}
        """#))
        XCTAssertEqual(mine.gradeWords, "70%, 14 of 20")
        XCTAssertEqual(mine.gradeNotes, ["The work earned 16. It came in late, and the district's rule takes 10% of the points off.",
                                         "This is one of the lowest scores, so it is left out of the average."])
        XCTAssertEqual(mine.work.gradeWords, "14 of 20, after 10% off for lateness (16 before). Left out of the average.")
        let quiz = FamilyApp.MyQuiz(json: json(#"{"allowed": true, "id": "q", "grade": {"score": 10, "counts": 9, "late_percent": 10}}"#))
        XCTAssertEqual(quiz.score, 9)
        XCTAssertEqual(quiz.lateWords, "You earned 10. You started late, and the district's rule takes 10% of the points off.")
    }

    // MARK: Voice

    func testAVoiceCommentIsReadAndItsPlaceIsOneTheAppMayOpen() throws {
        let work = Classroom.StudentWork(json: json(#"""
        {"allowed": true, "comments": [{"id": "c1", "body": "Number 4 is missing.", "by": "Demo Teacher", "seconds": 10,
          "audio": {"id": "v1", "ext": "wav", "url": "/app/samples/class-voice-comment.wav", "name": "Voice comment.wav", "path": "demo/v.wav", "bytes": 216718}}, {"id": "c2", "body": "Good."}]}
        """#))
        XCTAssertEqual(work.comments[0].audio?.kindWords, "Sound")
        XCTAssertEqual(work.comments[0].seconds, 10)
        XCTAssertNil(work.comments[1].audio)
        let id = "a0000000-0000-0000-0000-000000000001", hash = String(repeating: "a", count: 64)
        XCTAssertTrue(ServerRequests.isClassFilePath("\(id)/\(id)/voice/\(id)/\(id)/\(hash).m4a"))
        XCTAssertFalse(ServerRequests.isClassFilePath("\(id)/\(id)/voice/\(id)/\(hash).m4a"))
        XCTAssertFalse(ServerRequests.isClassFilePath("\(id)/\(id)/other/\(id)/\(id)/\(hash).m4a"))
        XCTAssertEqual(Classroom.voiceArgs(assignment: "a1", student: "p1", path: "x", bytes: 5, seconds: 400, words: "Look at 4.", file: nil),
                       json(#"{"p_assignment": "a1", "p_student": "p1", "p_path": "x", "p_bytes": 5, "p_seconds": 180, "p_body": "Look at 4.", "p_file": null, "p_page": null, "p_x": null, "p_y": null}"#))
        XCTAssertNotNil(MadeUpFile(sha256: hash, file: "class-voice-comment.wav"))
        XCTAssertEqual(MadeUpFile.fits([try XCTUnwrap(MadeUpFile(sha256: hash, file: "class-voice-comment.wav"))], office: true), [], "It is never offered as a paper")
    }

    // MARK: Drawing

    func testADrawingIsReadAndSentAsTheWebsiteKeepsIt() throws {
        let work = Classroom.StudentWork(json: json(#"""
        {"allowed": true, "marks": [{"file": "f1", "page": 2, "strokes": [{"t": "light", "c": "yellow", "w": 0.032, "p": [0.1, 0.2, 0.5, 0.2]}]}]}
        """#))
        let line = try XCTUnwrap(work.strokes(on: "f1", page: 2).first)
        XCTAssertTrue(line.light)
        XCTAssertEqual(line.points, [Classroom.Spot(0.1, 0.2), Classroom.Spot(0.5, 0.2)])
        XCTAssertEqual(work.strokes(on: "f1", page: 1), [])
        XCTAssertEqual(Classroom.inkStep(assignment: "a1", student: "p1", file: "f1", page: 2, strokes: [line]),
                       step(.save_work_marks, #"{"p_assignment": "a1", "p_student": "p1", "p_file": "f1", "p_page": 2, "p_strokes": [{"t": "light", "c": "yellow", "w": 0.032, "p": [0.1, 0.2, 0.5, 0.2]}]}"#))
    }

    func testALineIsThinnedKeptOnThePageAndRubbedOutWhereItIsTouched() {
        let line = Classroom.Stroke(points: [Classroom.Spot(-0.2, 0.5), Classroom.Spot(0.0005, 0.5), Classroom.Spot(0.50004, 0.5), Classroom.Spot(1.4, 0.5)]).thin
        XCTAssertEqual(line.points, [Classroom.Spot(0, 0.5), Classroom.Spot(0.5, 0.5), Classroom.Spot(1, 0.5)])
        XCTAssertTrue(line.touches(Classroom.Spot(0.75, 0.51)), "Between two points is still the line")
        XCTAssertFalse(line.touches(Classroom.Spot(0.75, 0.6)))
    }
}
