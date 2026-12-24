import XCTest
@testable import K12StackCore

/// The classroom on the phone (0400, 0401, 0403): Course pages, Grade work and Rubrics read from the server's answers,
/// and each form's arguments for the website's own functions. Every call is compared whole, so an argument that is
/// missing, extra or misnamed fails here.
final class ClassroomTests: XCTestCase {
    /// The one call a form makes with these answers.
    private func call(_ form: Classroom.Form, _ values: [String: String] = [:]) -> Classroom.Step? {
        form.calls(SafetyScreens.values(form.fields).merging(values) { _, new in new })?.first
    }

    private func step(_ call: ServerCall, _ args: String) -> Classroom.Step { Classroom.Step(call, json(args)) }

    // MARK: Course pages

    private let pageAnswer = #"""
    {"allowed": true, "viewer": "teacher",
     "class": {"id": "m3", "name": "Math, Grade 3 (period 1)", "intro": "Welcome.", "campus": "Riverbend Elementary (demo)", "course": "Math, Grade 3", "period": "1",
               "teacher": "Demo Teacher", "share_copy": true, "family_page": false},
     "top": [{"id": "i0", "kind": "heading", "title": "Start here", "body": null, "unit": null, "open": true, "published": true, "publish_at": null, "files": [], "links": []}],
     "units": [
       {"id": "u1", "title": "Fractions", "summary": "Parts of a whole", "open": true, "published": true, "publish_at": null, "items": [
         {"id": "i1", "kind": "page", "title": "What a fraction means", "body": "Equal **parts**.", "unit": "u1", "open": true, "published": true, "publish_at": null,
          "files": [{"id": "f1", "ext": "pdf", "url": "/app/samples/class-fractions-worksheet.pdf", "name": "Comparing fractions.pdf", "path": "demo/w.pdf", "bytes": 2052}],
          "links": [{"url": "https://example.org/fractions", "label": "Fractions", "from": "drive"}]},
         {"id": "i2", "kind": "work", "title": "Fractions check", "body": null, "unit": "u1", "open": true, "published": true, "publish_at": null, "files": [], "links": [],
          "work": {"id": "a2", "kind": "quiz", "status": "published", "due_at": null, "points": 17}},
         {"id": "i3", "kind": "work", "title": "Practice", "body": null, "unit": "u1", "open": true, "published": true, "publish_at": null, "files": [], "links": [],
          "work": {"id": "a3", "kind": "work", "status": "draft", "due_at": null, "points": 4}}]},
       {"id": "u2", "title": "Shapes", "summary": null, "open": false, "published": false, "publish_at": null, "items": []}],
     "updates": [{"id": "n1", "by": "Demo Teacher", "at": null, "body": "Bring a ruler.", "pinned": true, "files": [], "links": []}],
     "other_work": [{"id": "a9", "kind": "work", "title": "Paper quiz", "status": "draft", "due_at": null, "points": 10}]}
    """#

    private var page: Classroom.Page { Classroom.Page(json: json(pageAnswer)) }

    func testACoursePageReadsItsUnitsItemsAndWhatStudentsSee() {
        let p = page
        XCTAssertTrue(p.allowed)
        XCTAssertTrue(p.isTeacher)
        XCTAssertEqual(p.classID, "m3")
        XCTAssertEqual(p.headerWords, "Riverbend Elementary · Demo Teacher", "The demo marker is not shown")
        XCTAssertEqual(p.units.map(\.id), ["u1", "u2"])
        XCTAssertEqual(p.units[0].items.map(\.id), ["i1", "i2", "i3"])
        XCTAssertEqual(p.units[0].items[1].work?.detailWords, "Quiz · No due date · 17 points")
        XCTAssertNil(p.units[0].items[0].hiddenWords)
        XCTAssertEqual(p.units[0].items[2].hiddenWords, "Draft", "Work that is still a draft is not on students' screens, though its place on the page is open")
        XCTAssertEqual(p.units[1].hiddenWords, "Hidden from students")
        XCTAssertTrue(p.units[0].canPost, "A draft in it can still be posted")
        XCTAssertEqual(p.updates[0].byWords, "Pinned · Demo Teacher")
        XCTAssertEqual(p.otherWork.map(\.title), ["Paper quiz"])
        XCTAssertEqual(p.item("i2")?.title, "Fractions check")
        XCTAssertEqual(p.group(of: p.top[0]).map(\.id), ["i0"])
    }

    func testAMasterCoursePageSaysWhereItGoes() {
        XCTAssertFalse(page.isMaster)
        let master = Classroom.Page(json: json(#"{"allowed": true, "class": {"id": "m1", "name": "Math, Grade 3", "master": true}}"#))
        XCTAssertTrue(master.isMaster)
        XCTAssertTrue(master.familyWords.contains("Send the changes"), "It has no families: it says how classes get it")
    }

    func testAPageTheServerRefusesSaysWhyAndShowsNothing() {
        let p = Classroom.Page(json: json(#"{"allowed": false, "reason": "This class is at another campus."}"#))
        XCTAssertFalse(p.allowed)
        XCTAssertFalse(p.isTeacher)
        XCTAssertEqual(p.reason, "This class is at another campus.")
        XCTAssertTrue(p.top.isEmpty && p.units.isEmpty && p.updates.isEmpty && p.otherWork.isEmpty)
    }

    func testAFileSaysWhatItIsAndOnlyASampleOpensFromTheWebsite() {
        let f = page.units[0].items[0].files[0]
        XCTAssertTrue(f.isPDF)
        XCTAssertEqual(f.detailWords, "PDF · 2 KB")
        XCTAssertEqual(f.asked, json(#"{"id": "f1"}"#), "A save names a file by its id and nothing else")
        let web = URL(string: "https://demo.example.org/start?a=1")
        XCTAssertEqual(f.sampleURL(web: web)?.absoluteString, "https://demo.example.org/app/samples/class-fractions-worksheet.pdf")
        var other = f
        other.sample = "/app/samples/../../secret.pdf"
        XCTAssertNil(other.sampleURL(web: web))
        other.sample = "https://elsewhere.example.com/app/samples/x.pdf"
        XCTAssertNil(other.sampleURL(web: web))
        other.sample = nil
        XCTAssertNil(other.sampleURL(web: web), "A real file never opens from the website")
    }

    func testALinkMustBeHttpsAndKeepsTheMarksItCameWith() {
        XCTAssertEqual(Classroom.link(" https://example.org/page ", "")?.label, "example.org/page")
        XCTAssertEqual(Classroom.link("https://example.org/page", "Read this")?.label, "Read this")
        XCTAssertNil(Classroom.link("http://example.org/page", "Read this"))
        XCTAssertNil(Classroom.link("https://example.org/a page", nil))
        XCTAssertNil(Classroom.link("javascript:alert(1)", nil))
        XCTAssertNil(Classroom.link(nil, nil))
        XCTAssertNil(Classroom.ClassLink(url: "http://example.org", label: "x").address)
        XCTAssertEqual(page.units[0].items[0].links[0].asked, json(#"{"url": "https://example.org/fractions", "label": "Fractions", "from": "drive"}"#))
    }

    func testANewFileIsAskedAboutForItsClass() {
        XCTAssertEqual(Classroom.placeArgs(name: "Page 1.jpg", sha256: "ab12", bytes: 2048, classID: "m3"),
                       json(#"{"p_name": "Page 1.jpg", "p_sha256": "ab12", "p_bytes": 2048, "p_assignment": null, "p_class": "m3"}"#))
    }

    func testPageSettingsSendWhoMayReadAndCopy() {
        let form = Classroom.settingsForm(page)
        XCTAssertEqual(call(form), step(.save_class_page, #"{"p_class": "m3", "p_intro": "Welcome.", "p_family": false, "p_share": true}"#), "Saved unchanged, it sends what the page has")
        XCTAssertEqual(call(form, ["i": " ", "f": "Yes", "s": "No"]), step(.save_class_page, #"{"p_class": "m3", "p_intro": null, "p_family": true, "p_share": false}"#))
    }

    func testAUnitIsSavedWithWhoSeesIt() {
        XCTAssertEqual(call(Classroom.unitForm("m3"), ["t": "Decimals", "s": "Tenths", "open": "no"]),
                       step(.save_unit, #"{"p_class": "m3", "p_title": "Decimals", "p_summary": "Tenths", "p_id": null, "p_published": false, "p_publish_at": null}"#))
        XCTAssertEqual(call(Classroom.unitForm("m3", page.units[0])),
                       step(.save_unit, #"{"p_class": "m3", "p_title": "Fractions", "p_summary": "Parts of a whole", "p_id": "u1", "p_published": true, "p_publish_at": null}"#))
        XCTAssertEqual(call(Classroom.unitForm("m3", page.units[1]))?.args["p_published"]?.bool, false, "Editing a hidden unit leaves it hidden")
        XCTAssertNil(call(Classroom.unitForm("m3"), ["t": " "]), "A unit needs a title")
    }

    func testAPageThatOpensOnADateOpensAtSixInTheMorning() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
        let open = try XCTUnwrap(Classroom.openArgs(["open": "on", "on": "2027-01-05"], zone: zone))
        XCTAssertEqual(open["p_published"]?.bool, true)
        XCTAssertEqual(open["p_publish_at"]?.string.flatMap { SafetyScreens.date(timestamp: $0) }, SafetyScreens.date(timestamp: "2027-01-05T12:00:00Z"))
        XCTAssertNil(Classroom.openArgs(["open": "on"], zone: zone), "A day is still needed")
        XCTAssertNil(call(Classroom.unitForm("m3"), ["t": "Decimals", "open": "on"]))
    }

    func testPostingAUnitAsksAboutTheDraftsInIt() {
        let form = Classroom.postUnitForm(page.units[0])
        XCTAssertEqual(form.fields.map(\.label), ["Also post its 1 draft assignment"])
        XCTAssertEqual(call(form), step(.post_unit, #"{"p_id": "u1", "p_with_work": false}"#), "Drafts stay drafts unless the teacher says so")
        XCTAssertEqual(call(form, ["w": "Yes"]), step(.post_unit, #"{"p_id": "u1", "p_with_work": true}"#))
        XCTAssertEqual(form.done(json(#"{"work_waiting": 1}"#)), "Posted. 1 assignment still a draft.")
        XCTAssertTrue(Classroom.postUnitForm(page.units[1]).fields.isEmpty)
    }

    func testTakingThingsAwayAsksFirst() {
        let p = page
        XCTAssertEqual(call(Classroom.removeUnitForm(p.units[0])), step(.remove_unit, #"{"p_id": "u1"}"#))
        XCTAssertNotNil(Classroom.removeUnitForm(p.units[0]).confirm)
        XCTAssertEqual(call(Classroom.takeOffForm(p.units[0].items[1])), step(.remove_class_item, #"{"p_id": "i2"}"#))
        XCTAssertEqual(Classroom.takeOffForm(p.units[0].items[1]).intro, "The assignment, the work turned in and the grades stay in the gradebook.")
        XCTAssertNotNil(Classroom.takeOffForm(p.units[0].items[1]).confirm)
        XCTAssertEqual(call(Classroom.takeDownForm(p.updates[0])), step(.remove_class_update, #"{"p_id": "n1"}"#))
        XCTAssertNotNil(Classroom.takeDownForm(p.updates[0]).confirm)
    }

    func testAPageToReadKeepsItsFilesAndLinks() {
        let p = page
        let item = p.units[0].items[0]
        let values = SafetyScreens.values(Classroom.pageFields(p, item, unit: nil))
        XCTAssertEqual(Classroom.pageSteps(p, item, values, files: item.files, links: item.links), [step(.save_class_item, #"""
        {"p_class": "m3", "p_kind": "page", "p_title": "What a fraction means", "p_unit": "u1", "p_body": "Equal **parts**.", "p_files": [{"id": "f1"}],
         "p_links": [{"url": "https://example.org/fractions", "label": "Fractions", "from": "drive"}], "p_assignment": null, "p_material": null,
         "p_id": "i1", "p_published": true, "p_publish_at": null}
        """#)])
        XCTAssertNil(Classroom.pageSteps(p, nil, ["t": " ", "open": "yes"], files: [], links: []))
    }

    func testWorkFromTheGradebookGoesOnThePage() {
        let p = page
        XCTAssertEqual(call(Classroom.placeWorkForm(p, work: p.otherWork[0])), step(.save_class_item, #"""
        {"p_class": "m3", "p_kind": "work", "p_title": "Paper quiz", "p_unit": "u1", "p_body": null, "p_files": [], "p_links": [],
         "p_assignment": "a9", "p_material": null, "p_id": null, "p_published": true}
        """#))
        XCTAssertNil(call(Classroom.placeWorkForm(p)), "Nothing is placed until work is chosen")
    }

    func testAnUpdateGoesToOneClassOrEveryClassTheyTeach() {
        XCTAssertEqual(Classroom.updateFields(teaching: 1).map(\.name), ["b", "p"], "With one class there is nothing to choose")
        XCTAssertEqual(Classroom.updateSteps("m3", teaching: ["m3", "r3"], ["b": "Bring a ruler.", "to": "one", "p": "No"], files: [], links: []),
                       [step(.post_class_update, #"{"p_classes": ["m3"], "p_body": "Bring a ruler.", "p_links": [], "p_files": [], "p_pinned": false}"#)])
        XCTAssertEqual(Classroom.updateSteps("m3", teaching: ["m3", "r3"], ["b": "Bring a ruler.", "to": "all", "p": "Yes"], files: [], links: [])?.first?.args["p_classes"], json(#"["m3", "r3"]"#))
        XCTAssertNil(Classroom.updateSteps("m3", teaching: ["m3"], ["b": " "], files: [], links: []))
        XCTAssertEqual(Classroom.updateDone(json(#"{"posted": 2}"#)), "Posted to 2 classes.")
    }

    func testMovingAnItemSendsTheWholeOrder() {
        let p = page
        XCTAssertEqual(Classroom.move(p, unit: p.units[1], by: -1), step(.arrange_class_page, #"{"p_class": "m3", "p_units": ["u2", "u1"]}"#))
        XCTAssertNil(Classroom.move(p, unit: p.units[0], by: -1), "The first one can't go up")
        XCTAssertEqual(Classroom.move(p, item: p.units[0].items[0], by: 1),
                       step(.arrange_class_page, #"{"p_class": "m3", "p_items": [{"id": "i2", "unit": "u1"}, {"id": "i1", "unit": "u1"}, {"id": "i3", "unit": "u1"}]}"#))
        XCTAssertNil(Classroom.move(p, item: p.units[0].items[2], by: 1), "The last one can't go down")
    }

    func testCopyingAClassMovesDueDatesByTheDaysBetween() {
        let s = Classroom.Sources(json: json(#"""
        {"allowed": true, "sources": [{"id": "r3", "name": "Reading, Grade 3 (period 2)", "session": "2026-27", "starts_on": "2026-08-12", "units": 1, "pages": 1, "work": 6, "quizzes": 0}],
         "imports": [{"id": "c1", "at": null, "source": "Reading, Grade 3 (demo)", "counts": {}, "undone": false, "kind": "copy"}]}
        """#))
        XCTAssertEqual(call(Classroom.copyForm(s.sources[0], to: "m3"), ["b": "2027-01-06"]), step(.copy_class, #"{"p_from": "r3", "p_to": "m3", "p_shift_days": 147}"#))
        XCTAssertEqual(call(Classroom.copyForm(s.sources[0], to: "m3")), step(.copy_class, #"{"p_from": "r3", "p_to": "m3", "p_shift_days": null}"#), "With one day, work comes in with no due dates")
        XCTAssertTrue(s.brought[0].isCopy)
        XCTAssertEqual(s.brought[0].source, "Reading, Grade 3")
        let undo = Classroom.undoForm(s.brought[0])
        XCTAssertEqual(call(undo), step(.undo_course_import, #"{"p_import": "c1"}"#))
        XCTAssertNotNil(undo.confirm)
        XCTAssertEqual(undo.done(json(#"{"work_kept": 0}"#)), "Taken out.")
        XCTAssertTrue(undo.done(json(#"{"work_kept": 2}"#)).hasPrefix("Taken out. 2 assignments stayed"))
    }

    // MARK: Grade work

    private let assignment = #"""
    {"id": "a1", "class": "m3", "class_name": "Math, Grade 3 (period 1)", "kind": "work", "title": "Comparing fractions", "due_at": null, "points": 20, "instructions": null, "files": [], "links": [],
     "teks": [{"id": "s1", "code": "DM3.2", "statement": "Fractions on a number line"}, {"id": "s2", "code": "DM3.1", "statement": "Adds and subtracts"}],
     "rubric": [{"id": "r1", "title": "Number lines", "about": "In the right place", "standard": "s1", "levels": [{"points": 4, "label": "Got it", "about": "All placed."}, {"points": 2, "label": "Close", "about": ""}]},
                {"id": "r2", "title": "Explains", "about": "", "standard": null, "levels": [{"points": 4, "label": "Clear", "about": ""}, {"points": 1, "label": "Not yet", "about": ""}]},
                {"id": "r3", "title": "Labels", "about": "", "standard": null, "levels": [{"points": 2, "label": "All", "about": ""}, {"points": 1, "label": "Some", "about": ""}]}]}
    """#

    private var desk: Classroom.Desk {
        Classroom.Desk(json: json(#"""
        {"allowed": true, "viewer": "teacher", "levels": 4, "release": "manual", "assignment": \#(assignment),
         "students": [{"id": "p1", "name": "Bennett, Rhys", "state": "graded", "score": 18}, {"id": "p2", "name": "Foster, Talia", "state": "submitted_late", "score": null},
                      {"id": "p3", "name": "Meyer, Abel", "state": "not_started", "score": null}, {"id": "p4", "name": "Nguyen, Kira", "state": "submitted", "score": null}],
         "saved_comments": [{"id": "k1", "body": "Nice equal parts."}]}
        """#))
    }

    private func work(score: String = "18", levels: String = #"{"s1": 4}"#) -> Classroom.StudentWork {
        Classroom.StudentWork(json: json(#"""
        {"allowed": true, "viewer": "teacher", "state": "graded", "student": {"id": "p1", "name": "Bennett, Rhys"}, "assignment": \#(assignment),
         "work": {"attempt": 2, "submitted_at": null, "late": false, "note": "I used pizza.", "body": null, "links": [], "returned_note": null,
                  "files": [{"id": "g1", "ext": "jpg", "name": "Page 1.jpg", "path": "x/1.jpg", "bytes": 44554}]},
         "history": [{"attempt": 1, "submitted_at": null, "files": [], "links": []}, {"attempt": 2, "submitted_at": null, "files": [], "links": []}],
         "comments": [{"id": "c1", "body": "Nice equal parts.", "by": "Demo Teacher", "file": "g1", "page": 1, "x": 0.6, "y": 0.19}, {"id": "c2", "body": "Good.", "by": "Demo Teacher", "file": null}],
         "grade": {"score": \#(score), "feedback": "Clear thinking.", "excused": false, "missing": false, "levels": \#(levels),
                   "rubric": {"r1": {"points": 4}, "r2": {"points": 4}, "r3": {"points": 1, "note": "Label 0 and 1"}}}}
        """#))
    }

    func testTheGradingListPutsWhatWaitsFirst() {
        let q = Classroom.Queue(json: json(#"""
        {"allowed": true, "window_days": 7, "work": [
          {"id": "a1", "kind": "work", "title": "Comparing fractions", "class_name": "Math", "due_at": null, "graded": 1, "waiting": 5, "students": 12, "oldest_days": 1, "overdue": false},
          {"id": "a2", "kind": "quiz", "title": "Check", "class_name": "Math", "due_at": null, "graded": 0, "waiting": 1, "students": 12, "oldest_days": 9, "overdue": true},
          {"id": "a3", "kind": "work", "title": "Done", "class_name": "Math", "due_at": null, "graded": 12, "waiting": 0, "students": 12, "oldest_days": null, "overdue": false}]}
        """#))
        XCTAssertEqual(q.waiting.map(\.id), ["a1", "a2"])
        XCTAssertEqual(q.rest.map(\.id), ["a3"])
        XCTAssertEqual(q.work[0].detailWords, "5 waiting, oldest 1 day · 1 of 12 graded")
        XCTAssertEqual(q.work[1].placeWords, "Quiz · Math")
        XCTAssertEqual(q.work.map(\.tone), ["warn", "bad", ""])
    }

    func testTheDeskGoesToTheNextStudentWhoseWorkWaits() {
        let d = desk
        XCTAssertEqual(d.waiting.map(\.id), ["p2", "p4"])
        XCTAssertEqual(d.waitingWords, "2 students waiting")
        XCTAssertEqual(d.next(after: "p2")?.id, "p4")
        XCTAssertEqual(d.next(after: "p4")?.id, "p2", "After the last one it starts again from the top")
        XCTAssertEqual(d.students.map(\.detailWords), ["Graded · 18", "Turned in late", "Not started", "Turned in"])
        XCTAssertEqual(d.releaseWords, "Students and families see grades when you release them.")
    }

    func testAStudentsWorkReadsItsEarlierTriesCommentsAndMarks() {
        let w = work()
        XCTAssertEqual(w.earlier.map(\.attempt), [1], "The try being graded is not listed again")
        XCTAssertEqual(w.comments(on: "g1").map(\.id), ["c1"])
        XCTAssertEqual(w.comments(on: nil).map(\.id), ["c2"])
        XCTAssertEqual(w.marks, ["r1": 4, "r2": 4, "r3": 1])
        XCTAssertEqual(w.gradeWords, "18 of 20")
        XCTAssertEqual(w.work.files[0].detailWords, "Photo · 44 KB")
    }

    func testSavingAGradeUnchangedKeepsTheRubricItsNotesAndTheFeedback() {
        XCTAssertEqual(call(Classroom.gradeForm(desk, work())), step(.grade_work, #"""
        {"p_assignment": "a1", "p_student": "p1", "p_score": null, "p_feedback": "Clear thinking.", "p_levels": {}, "p_excused": false, "p_missing": false,
         "p_rubric": {"r1": {"points": 4}, "r2": {"points": 4}, "r3": {"points": 1, "note": "Label 0 and 1"}}}
        """#), "The rubric gives 18 by itself, so no score is sent over it")
    }

    func testAScoreOrALevelTheTeacherSetByHandIsKept() {
        let w = work(score: "17", levels: #"{"s1": 2, "s2": 3}"#)
        XCTAssertEqual(w.typedScore, 17)
        let args = call(Classroom.gradeForm(desk, w))?.args
        XCTAssertEqual(args?["p_score"]?.number, 17)
        XCTAssertEqual(args?["p_levels"], json(#"{"s1": 2, "s2": 3}"#))
    }

    func testMissingOrExcusedGoesInPlaceOfAScore() {
        let missing = call(Classroom.gradeForm(desk, work()), ["st": "missing", "sc": "12"])?.args
        XCTAssertEqual(missing?["p_missing"]?.bool, true)
        XCTAssertEqual(missing?["p_excused"]?.bool, false)
        XCTAssertEqual(missing?["p_score"]?.isNull, true)
        XCTAssertEqual(missing?["p_rubric"]?.isNull, true)
        XCTAssertEqual(call(Classroom.gradeForm(desk, work()), ["st": "excused"])?.args["p_excused"]?.bool, true)
    }

    func testAScoreThatIsNotANumberIsNotSent() {
        XCTAssertNil(call(Classroom.gradeForm(desk, work()), ["sc": "abc"]))
        XCTAssertNil(call(Classroom.gradeForm(desk, work()), ["sc": "-1"]))
        XCTAssertEqual(call(Classroom.gradeForm(desk, work()), ["sc": "17.5"])?.args["p_score"]?.number, 17.5)
    }

    func testSendingWorkBackNeedsWords() {
        let form = Classroom.sendBackForm(work())
        XCTAssertNil(call(form))
        XCTAssertEqual(call(form, ["n": "Label 0 and 1.", "d": "2027-01-08"]),
                       step(.return_work, #"{"p_assignment": "a1", "p_student": "p1", "p_note": "Label 0 and 1.", "p_due_date": "2027-01-08"}"#))
        XCTAssertEqual(call(form, ["n": "Label 0 and 1."])?.args["p_due_date"]?.isNull, true)
    }

    func testACommentPointsToASpotOrToTheWholePiece() {
        XCTAssertEqual(call(Classroom.commentForm(desk, work(), file: "g1", page: 2, x: 0.619999, y: 0.32), ["s": "Nice equal parts.", "b": "Well done.", "k": "Yes"]),
                       step(.add_work_comment, #"""
                       {"p_assignment": "a1", "p_student": "p1", "p_body": "Nice equal parts. Well done.", "p_file": "g1", "p_page": 2, "p_x": 0.62, "p_y": 0.32, "p_keep": true}
                       """#))
        XCTAssertEqual(call(Classroom.commentForm(desk, work()), ["b": "Good."]),
                       step(.add_work_comment, #"{"p_assignment": "a1", "p_student": "p1", "p_body": "Good.", "p_file": null, "p_page": null, "p_x": null, "p_y": null, "p_keep": false}"#))
        XCTAssertNil(call(Classroom.commentForm(desk, work())), "An empty comment is not sent")
    }

    func testScoresForWorkOnPaperSkipStudentsLeftEmpty() {
        let form = Classroom.scoresForm(desk)
        XCTAssertEqual(form.fields.map(\.label), ["Bennett, Rhys", "Foster, Talia", "Meyer, Abel", "Nguyen, Kira"])
        XCTAssertNil(call(form))
        XCTAssertEqual(call(form, ["p2": "15", "p4": "19.5"]), step(.enter_scores, #"{"p_assignment": "a1", "p_rows": [{"student": "p2", "score": 15}, {"student": "p4", "score": 19.5}]}"#))
        XCTAssertNil(call(form, ["p2": "15", "p4": "x"]), "One bad score stops the save, so none is lost without a word")
        XCTAssertEqual(form.done(json(#"{"saved": 1}"#)), "Saved 1 score.")
    }

    // MARK: Rubrics

    private var rubric: Classroom.Rubric {
        Classroom.Rubrics(json: json(#"""
        {"allowed": true, "rubrics": [{"id": "b1", "title": "Show your thinking", "points": 4, "mine": true, "shared": true, "used": 1, "owner": "Demo Teacher",
          "criteria": [{"id": "r1", "title": "Number lines", "about": "", "standard": "s1", "levels": [{"points": 4, "label": "Got it", "about": ""}, {"points": 2, "label": "Close", "about": ""}]}]}]}
        """#)).rubrics[0]
    }

    func testARubricIsSavedAsItWasReadAndACopyIsNew() {
        let r = rubric
        XCTAssertEqual(r.detailWords, "1 row · 4 points · Shared with every teacher in the district · on 1 assignment")
        XCTAssertNil(r.problem)
        XCTAssertEqual(r.saveArgs, json(#"""
        {"p_title": "Show your thinking", "p_shared": true, "p_id": "b1",
         "p_criteria": [{"id": "r1", "title": "Number lines", "about": "", "standard": "s1", "levels": [{"points": 4, "label": "Got it", "about": ""}, {"points": 2, "label": "Close", "about": ""}]}]}
        """#))
        XCTAssertEqual(r.copy.saveArgs["p_id"]?.isNull, true)
        XCTAssertEqual(r.copy.saveArgs["p_shared"]?.bool, false, "A copy is the teacher's own until they share it")
        XCTAssertEqual(r.copy.title, "Show your thinking (copy)")
    }

    func testARubricSaysWhatItStillNeeds() {
        var r = Classroom.Rubric()
        XCTAssertEqual(r.problem, "Give the rubric a name.")
        r.title = "New"
        XCTAssertEqual(r.problem, "Every row needs a name.")
        r.criteria[0].title = "Row"
        XCTAssertNil(r.problem)
        r.criteria[0].levels = [Classroom.Level(points: 1, label: "Only")]
        XCTAssertEqual(r.problem, "Every row needs at least two levels.")
        r.criteria = []
        XCTAssertEqual(r.problem, "Add a row.")
    }

    func testChoosingARubricForAnAssignment() {
        let form = Classroom.rubricChoiceForm(desk, [rubric])
        XCTAssertEqual(call(form)?.call, .grading_desk, "Keeping the one it has changes nothing")
        XCTAssertEqual(call(form, ["r": "b1"]), step(.set_assignment_rubric, #"{"p_assignment": "a1", "p_rubric": "b1"}"#))
        XCTAssertEqual(call(form, ["r": ""]), step(.set_assignment_rubric, #"{"p_assignment": "a1", "p_rubric": null}"#))
    }
}
