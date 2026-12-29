import XCTest
@testable import K12StackCore

/// The Teaching and Learning screens on the phone (0293): each screen's answer read from the server, the forms'
/// arguments for the website's own functions, and that sending a progress notice stays on the website.
final class LearningScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    /// The one call a form makes with these answers.
    private func call(_ form: LearningScreens.Form, _ values: [String: String]) -> LearningScreens.Step? {
        form.calls(values)?.first
    }

    // MARK: My classes

    private let classes = #"""
    {"allowed": true, "campus": [{"id": "k1", "name": "Kindergarten (period AM)", "campus": "Riverbend Elementary (demo)", "period": "AM", "teacher": "Lena Ortiz (synthetic)"},
                                 {"id": "m3", "name": "Math, Grade 3 (period 1)", "campus": "Riverbend Elementary (demo)", "period": "1", "teacher": "Demo Teacher"}],
     "teaching": [{"id": "m3", "name": "Math, Grade 3 (period 1)", "campus": "Riverbend Elementary (demo)", "period": "1", "students": 12, "to_grade": 4},
                  {"id": "r3", "name": "Reading, Grade 3 (period 2)", "campus": "Riverbend Elementary (demo)", "period": "2", "students": 1, "to_grade": 0}]}
    """#

    func testMyClassesReadsTheTeachersClassesAndTheBanner() {
        let alerts = json(#"{"allowed": true, "window_days": 7, "items": [{"assignment": "a1", "class": "m3", "severity": "high"}, {"assignment": "a2", "class": "r3", "severity": "high"}, {"assignment": "a3", "class": "r3", "severity": "low"}]}"#)
        let m = LearningScreens.MyClasses(json: json(classes), alerts: alerts)
        XCTAssertEqual(m.teaching.map(\.id), ["m3", "r3"])
        XCTAssertEqual(m.teaching[0].campus, "Riverbend Elementary")
        XCTAssertEqual(m.teaching[0].placeWords, "Riverbend Elementary · Period 1")
        XCTAssertEqual(m.teaching[0].countWords, "12 students · 4 to grade")
        XCTAssertEqual(m.teaching[1].countWords, "1 student")
        XCTAssertEqual(m.campus[0].teacher, "Lena Ortiz")
        XCTAssertEqual(m.all.map(\.id), ["m3", "r3", "k1"], "Their own classes first, then the rest of the campus, each once")
        XCTAssertEqual(m.alertWords, "2 assignments past the 7-day grading window. Families and students are waiting.")
    }

    func testNoClassesAndNoAlertsSayNothingIsWaiting() {
        let m = LearningScreens.MyClasses(json: json(#"{"allowed": true, "campus": null, "teaching": []}"#))
        XCTAssertTrue(m.teaching.isEmpty)
        XCTAssertTrue(m.campus.isEmpty)
        XCTAssertNil(m.alertWords)
    }

    // MARK: Grading alerts

    func testGradingAlertsSayHowLongWorkHasWaited() {
        let r = LearningScreens.Alerts(json: json(#"""
        {"allowed": true, "window_days": 7, "basis": "District practice.",
         "items": [{"assignment": "a1", "class": "m3", "class_name": "Math, Grade 3 (period 1)", "title": "Paper quiz", "severity": "high", "students": 12, "oldest_days": 9}]}
        """#))
        XCTAssertEqual(r.items.first?.stateWords, "Overdue")
        XCTAssertEqual(r.items.first?.detailWords, "12 students waiting · oldest 9 days")
        XCTAssertEqual(r.items.first?.classID, "m3")
        XCTAssertEqual(r.purpose, "Work waiting more than 7 days for a grade. It doesn't count against students, but they and their families are waiting.")
    }

    // MARK: Gradebook

    private let book = #"""
    {"allowed": true, "viewer": "teacher", "passing": 70, "window_days": 7,
     "class": {"id": "m3", "name": "Math, Grade 3 (period 1)", "campus": "Riverbend Elementary (demo)", "course": "Math, Grade 3", "period": "1"},
     "categories": [{"id": "c1", "name": "Assessments", "weight": 60.00}, {"id": "c2", "name": "Daily work", "weight": 40.00}],
     "assignments": [
       {"id": "a1", "title": "Practice set 1", "teks": ["DM3.1", "DM3.2"], "standards": ["s1", "s2"], "points": 20.00, "status": "published",
        "overdue": false, "category": "Daily work", "released": false, "due_at": "2026-12-01T16:00:00+00:00", "submission_type": "online"},
       {"id": "a2", "title": "Paper quiz", "teks": ["DM3.1"], "standards": ["s1"], "points": 30.00, "status": "published",
        "overdue": true, "category": "Assessments", "released": false, "due_at": "2026-12-12T16:00:00+00:00", "submission_type": "in_class"},
       {"id": "a3", "title": "Project check-in", "teks": [], "standards": [], "points": null, "status": "draft",
        "overdue": false, "category": null, "released": false, "due_at": null, "submission_type": "none"}],
     "students": [
       {"id": "p1", "name": "Bennett, Rhys", "local_id": "DEMO-S1087", "average": 62.2, "missing": 1,
        "work": {"a1": {"state": "graded", "score": 12.50, "late": true, "excused": false, "overdue": false, "override": false},
                 "a2": {"state": "not_graded", "score": null, "late": null, "excused": null, "overdue": true, "override": false},
                 "a3": {"state": "missing", "score": null}},
        "mastery": [{"code": "DM3.1", "level": 2, "evidence": 3}]},
       {"id": "p2", "name": "Foster, Talia", "local_id": "DEMO-S1088", "average": 83.2, "missing": 0,
        "work": {"a1": {"state": "graded", "score": 17, "late": false},
                 "a2": {"state": "not_started", "override": true}},
        "mastery": []}]}
    """#

    func testTheGradebookReadsTheClassAndItsStudents() {
        let g = LearningScreens.Gradebook(json: json(book))
        XCTAssertTrue(g.isTeacher)
        XCTAssertEqual(g.classID, "m3")
        XCTAssertEqual(g.headerWords, "Math, Grade 3 · Riverbend Elementary · Period 1")
        XCTAssertEqual(g.assignments.count, 3)
        XCTAssertEqual(g.students.count, 2)
        XCTAssertEqual(g.belowPassing.map(\.id), ["p1"])
        XCTAssertEqual(g.missingCount, 1)
        XCTAssertEqual(g.overdueWords, "1 assignment with work waiting more than 7 days for a grade. Ungraded work isn't in any average.")
        XCTAssertEqual(g.students[0].averageWords, "62.2%")
        XCTAssertEqual(g.students[0].mastery.first?.words, "DM3.1: 2 Approaching (3 pieces of evidence)")
        XCTAssertEqual(g.missingWork.first?.assignment, "Project check-in")
        XCTAssertEqual(g.assignments[0].detailWords, "Daily work · 20 points · Online")
        XCTAssertEqual(g.assignments[2].detailWords, "No category · Not scored · Nothing to turn in · Draft")
        XCTAssertEqual(g.assignments[0].dueWords, "Due Dec 1, 2026")
        XCTAssertEqual(g.assignments[2].dueWords, "No due date")
    }

    func testACampusLeaderReadsItReadOnly() {
        let g = LearningScreens.Gradebook(json: json(book.replacingOccurrences(of: #""viewer": "teacher""#, with: #""viewer": "campus""#)))
        XCTAssertFalse(g.isTeacher)
        XCTAssertEqual(g.headerWords, "Math, Grade 3 · Riverbend Elementary · Period 1 · read-only, logged")
    }

    func testACellShowsThePercentAndNeverAZeroForUngradedWork() {
        let g = LearningScreens.Gradebook(json: json(book))
        let rhys = g.students[0], talia = g.students[1]
        let set1 = g.assignments[0], quiz = g.assignments[1], checkIn = g.assignments[2]
        XCTAssertEqual(g.cell(talia, set1), LearningScreens.Cell(words: "85% · 17 of 20", tone: ""))
        XCTAssertEqual(g.cell(rhys, set1), LearningScreens.Cell(words: "62.5% · 12.5 of 20 · late", tone: "bad"))
        XCTAssertEqual(g.cell(rhys, quiz), LearningScreens.Cell(words: "Not graded yet · past the grading window, not counted in the average", tone: "bad"))
        XCTAssertEqual(g.cell(rhys, checkIn), LearningScreens.Cell(words: "Missing", tone: "bad"))
        XCTAssertEqual(g.cell(talia, quiz), LearningScreens.Cell(words: "Not turned in yet · extra time or a new due date", tone: ""))
        XCTAssertEqual(g.cell(talia, checkIn), LearningScreens.Cell(words: "Not assigned", tone: ""))
    }

    func testGradingCallsTheWebsitesGradeWork() {
        let g = LearningScreens.Gradebook(json: json(book))
        let form = LearningScreens.gradeForm(g, g.assignments[0], g.students[1])
        XCTAssertEqual(form.title, "Foster, Talia: Practice set 1")
        XCTAssertEqual(form.fields.map(\.name), ["sc", "st", "m_s1", "m_s2", "fb"])
        XCTAssertEqual(form.fields[0].value, "17")
        let step = call(form, ["sc": "17.5", "st": "", "m_s1": "3", "fb": "Nice regrouping."])
        XCTAssertEqual(step?.call, .grade_work)
        XCTAssertEqual(step?.args["p_assignment"]?.string, "a1")
        XCTAssertEqual(step?.args["p_student"]?.string, "p2")
        XCTAssertEqual(step?.args["p_score"]?.number, 17.5)
        XCTAssertEqual(step?.args["p_levels"]?["s1"]?.number, 3)
        XCTAssertNil(step?.args["p_levels"]?["s2"])
        XCTAssertEqual(step?.args["p_feedback"]?.string, "Nice regrouping.")
        XCTAssertEqual(step?.args["p_missing"]?.bool, false)
        XCTAssertEqual(step?.args["p_excused"]?.bool, false)
    }

    func testTheDistrictsMasteryLevelsAndItsRuleOnMissingWorkAreSaid() {
        let usual = LearningScreens.Gradebook(json: json(book))
        XCTAssertTrue(usual.footer.hasPrefix("Averages count only grades entered."))
        XCTAssertEqual(LearningScreens.levelOptions(usual.levels).map(\.label), ["1 Beginning", "2 Approaching", "3 Meets", "4 Masters"])
        let own = LearningScreens.Gradebook(json: json(book.replacingOccurrences(of: "\"passing\": 70,", with: "\"passing\": 70, \"missing_zero\": true, \"levels\": 5,")))
        XCTAssertTrue(own.footer.hasPrefix("Averages count the grades entered, and missing work counts as zero."))
        let form = LearningScreens.gradeForm(own, own.assignments[0], own.students[1])
        guard case let .choice(levels)? = form.fields.first(where: { $0.name == "m_s1" })?.kind else { return XCTFail("Mastery is a choice") }
        XCTAssertEqual(levels.map(\.label), ["1 Lowest", "2", "3", "4", "5 Highest"])
    }

    func testMarkingMissingSendsNoScoreAndANonNumberIsRefused() {
        let g = LearningScreens.Gradebook(json: json(book))
        let form = LearningScreens.gradeForm(g, g.assignments[1], g.students[0])
        XCTAssertEqual(form.intro, "Now: Not graded yet, past the grading window.")
        let missing = call(form, ["sc": "20", "st": "missing"])
        XCTAssertEqual(missing?.args["p_score"], .null)
        XCTAssertEqual(missing?.args["p_missing"]?.bool, true)
        XCTAssertNil(form.calls(["sc": "twenty"]), "A score that isn't a number is not sent")
    }

    func testANewAssignmentCallsTheWebsitesSaveAssignment() {
        let g = LearningScreens.Gradebook(json: json(book))
        let teks = [LearningScreens.Standard(id: "s1", code: "DM3.1", statement: "Adds and subtracts within 1,000"),
                    LearningScreens.Standard(id: "s9", code: "OLD.1", statement: "Retired", active: false)]
        let form = LearningScreens.newAssignmentForm(g, standards: teks)
        XCTAssertNil(form.calls(["k": "online", "pub": "yes"]), "A title is required")
        guard case let .choice(options)? = form.fields.first(where: { $0.name == "s1" })?.kind else { return XCTFail("TEKS is a choice") }
        XCTAssertEqual(options.map(\.value), ["s1"], "Only active standards are offered")
        guard case let .choice(categories)? = form.fields.first(where: { $0.name == "c" })?.kind else { return XCTFail("Category is a choice") }
        XCTAssertEqual(categories.map(\.label), ["Assessments (60%)", "Daily work (40%)"])
        let step = call(form, ["t": "Exit ticket", "c": "Daily work", "p": "", "d": "2027-01-08", "k": "in_class",
                               "s1": "s1", "s2": "s1", "s3": "", "i": "", "pub": "no"])
        XCTAssertEqual(step?.call, .save_assignment)
        XCTAssertEqual(step?.args["p_class"]?.string, "m3")
        XCTAssertEqual(step?.args["p_points"], .null)
        XCTAssertEqual(step?.args["p_due_date"]?.string, "2027-01-08")
        XCTAssertEqual(step?.args["p_standards"]?.array?.compactMap(\.string), ["s1"])
        XCTAssertEqual(step?.args["p_publish"]?.bool, false)
        XCTAssertEqual(step?.args["p_submission_type"]?.string, "in_class")
        XCTAssertEqual(step?.args["p_instructions"], .null)
    }

    func testPostingAndReleasingAreConfirmedFirst() {
        let g = LearningScreens.Gradebook(json: json(book))
        let release = LearningScreens.releaseForm(g.assignments[0])
        XCTAssertEqual(release.confirm, "Release the grades for Practice set 1 to students and families?")
        XCTAssertEqual(call(release, [:])?.call, .release_grades)
        XCTAssertEqual(call(release, [:])?.args["p_assignment"]?.string, "a1")
        let post = LearningScreens.publishForm(g.assignments[2])
        XCTAssertEqual(call(post, [:])?.call, .publish_assignment)
        XCTAssertEqual(call(post, [:])?.args["p_id"]?.string, "a3")
    }

    // MARK: Progress notices

    private let notices = #"""
    {"allowed": true, "threshold": 70, "return_days": 5, "schedule": "every_3_weeks",
     "needed": [{"class": "m3", "class_name": "Math, Grade 3 (period 1)", "student": "Bennett, Rhys", "average": 62.2},
                {"class": "m3", "class_name": "Math, Grade 3 (period 1)", "student": "Ibarra, Lena", "average": 68}],
     "notices": [{"id": "n2", "no": 2, "student": "Bennett, Rhys", "class_name": "Math, Grade 3 (period 1)", "average": 64.0, "status": "sent",
                  "overdue": true, "sent_at": "2026-11-29T20:21:11.826067+00:00", "ack_at": null, "conference": false, "comment": "Math lab Thursdays."},
                 {"id": "n3", "no": 3, "student": "Ibarra, Lena", "class_name": "Math, Grade 3 (period 1)", "average": 68, "status": "draft", "overdue": false}]}
    """#

    func testProgressNoticesReadWhoNeedsOneAndWhereEachStands() {
        let r = LearningScreens.ProgressNotices(json: json(notices))
        XCTAssertEqual(r.purpose, "Students below 70 in a foundation subject get a notice for a parent to sign, at least every three weeks (TEC 28.022(a)(3)). Only grades you've entered count.")
        XCTAssertEqual(r.neededByClass.count, 1)
        XCTAssertEqual(r.neededByClass.first?.students, "Bennett, Rhys (62.2), Ibarra, Lena (68)")
        XCTAssertEqual(r.notices[0].statusWords, "Signature overdue")
        XCTAssertEqual(r.notices[0].tone, "bad")
        XCTAssertEqual(r.notices[0].detailWords, "No. 2 · Math, Grade 3 (period 1) · average 64")
        XCTAssertEqual(r.notices[0].historyWords, "Sent Nov 29, 2026")
        XCTAssertEqual(r.notices[1].statusWords, "Draft")
        XCTAssertEqual(r.drafts.map(\.id), ["n3"])
        XCTAssertEqual(r.footer, "Parents sign in the family portal (TEC 28.022(e)) or on paper (28.022(b)). After 5 days an unsigned notice shows as overdue.")
    }

    func testNoticeFormsUseTheWebsitesOwnCallsAndNeverSend() {
        let r = LearningScreens.ProgressNotices(json: json(notices))
        let draft = call(LearningScreens.draftNoticesForm(classID: "m3", className: "Math, Grade 3 (period 1)"), [:])
        XCTAssertEqual(draft?.call, .draft_progress_notices)
        XCTAssertEqual(draft?.args["p_class"]?.string, "m3")
        XCTAssertEqual(LearningScreens.draftNoticesForm(classID: "m3", className: "Math 3").done(json(#"{"allowed": true, "drafted": 2}"#)),
                       "Drafted 2 notices for Math 3.")
        let comment = call(LearningScreens.commentForm(r.notices[1]), ["c": "Let's talk at conferences."])
        XCTAssertEqual(comment?.call, .update_progress_notice)
        XCTAssertEqual(comment?.args["p_comment"]?.string, "Let's talk at conferences.")
        let paper = LearningScreens.paperForm(r.notices[0])
        XCTAssertNil(paper.calls(["k": "no"]), "The parent who signed is required")
        let step = call(paper, ["s": "Maria Bennett", "k": "yes"])
        XCTAssertEqual(step?.call, .record_handwritten_notice)
        XCTAssertEqual(step?.args["p_signer"]?.string, "Maria Bennett")
        XCTAssertEqual(step?.args["p_conference"]?.bool, true)
        let exempt = call(LearningScreens.exemptForm(r.notices[0]), ["r": "married"])
        XCTAssertEqual(exempt?.call, .exempt_progress_notice)
        XCTAssertEqual(exempt?.args["p_reason"]?.string, "married")
        XCTAssertEqual(LearningScreens.sendOnWebsite,
                       "Sending a notice emails each parent outside K12 Stack, so notices are sent from the website. Drafts, comments, paper notices and exemptions are done here.")
    }

    // MARK: Campus and the notice tracker

    func testCampusGradingAddsUpTheLateTeachers() {
        let c = LearningScreens.Campus(json: json(#"""
        {"allowed": true, "window_days": 7, "teachers": [
          {"person": "t1", "teacher": "Demo Teacher", "classes": 2, "overdue_items": 2, "overdue_students": 24, "oldest_days": 9,
           "items": [{"assignment": "a1", "class": "m3", "class_name": "Math, Grade 3 (period 1)", "title": "Paper quiz", "days": 9}]},
          {"person": "t2", "teacher": "Lena Ortiz (synthetic)", "classes": 1, "overdue_items": 0, "overdue_students": 0, "oldest_days": 0, "items": []}]}
        """#))
        XCTAssertEqual(c.late.map(\.id), ["t1"])
        XCTAssertEqual(c.overdueItems, 2)
        XCTAssertEqual(c.studentsWaiting, 24)
        XCTAssertEqual(c.teachers[0].detailWords, "2 classes · 2 overdue · 24 students waiting · oldest 9 days")
        XCTAssertEqual(c.teachers[1].teacher, "Lena Ortiz")
        XCTAssertEqual(c.teachers[1].detailWords, "1 class · 0 overdue")
    }

    func testTheTrackerCountsAndDraftsTwelveWeekNotices() {
        let t = LearningScreens.Tracker(json: json(#"""
        {"allowed": true, "campuses": [{"key": "RBE", "name": "Riverbend Elementary (demo)"}],
         "teachers": [{"person": "t1", "teacher": "Demo Teacher", "needed": 1, "draft": 0, "sent": 1, "overdue": 1, "signed": 0, "items": []},
                      {"person": "t2", "teacher": "Lena Ortiz", "needed": 0, "draft": 2, "sent": 0, "overdue": 0, "signed": 3, "items": []}],
         "twelve_week": [{"id": "n3", "no": 3, "student": "Foster, Talia", "status": "sent", "overdue": false, "sent_at": "2026-12-19T20:00:00+00:00"}]}
        """#))
        XCTAssertEqual(t.total(\.needed), 1)
        XCTAssertEqual(t.total(\.signed), 3)
        XCTAssertEqual(t.teachers[0].detailWords, "1 needs a notice · 0 drafts · 1 waiting · 1 overdue · 0 signed")
        XCTAssertEqual(t.twelveWeek.first?.statusWords, "Waiting for signature")
        let step = call(LearningScreens.twelveWeekForm(t.campuses[0]), [:])
        XCTAssertEqual(step?.call, .draft_twelve_week_notices)
        XCTAssertEqual(step?.args["p_campus_key"]?.string, "RBE")
        XCTAssertEqual(LearningScreens.twelveWeekForm(t.campuses[0]).title, "Draft 12-week notices: Riverbend Elementary")
    }

    // MARK: Eligibility

    func testEligibilityIsAWatchUntilThePeriodEnds() {
        let text = #"""
        {"allowed": true, "basis": "TEC 33.081(c).",
         "period": {"id": "g4", "name": "Six weeks 4", "ended": false, "starts_on": "2026-12-16", "ends_on": "2027-01-26"},
         "periods": [{"id": "g3", "name": "Six weeks 3", "ends_on": "2026-12-15"}, {"id": "g4", "name": "Six weeks 4", "ends_on": "2027-01-26"}],
         "students": [{"student": "p1", "name": "Bennett, Rhys", "grade": "3", "local_id": "DEMO-S1087",
                       "classes": [{"class": "Math, Grade 3 (period 1)", "average": 62.2}], "decision": null}]}
        """#
        let r = LearningScreens.Eligibility(json: json(text))
        XCTAssertFalse(r.mayDecide)
        XCTAssertEqual(r.periodWords, "Six weeks 4: Dec 16, 2026 to Jan 26, 2027. In progress: this is a watch list. Decisions come after the period ends.")
        XCTAssertEqual(r.periods.map(\.id), ["g3", "g4"])
        XCTAssertEqual(r.students[0].below, ["Math, Grade 3 (period 1): 62.2"])
        XCTAssertEqual(r.students[0].detailWords, "DEMO-S1087 · grade 3")
        XCTAssertNil(r.students[0].decisionWords)

        let ended = LearningScreens.Eligibility(json: json(text.replacingOccurrences(of: #""ended": false"#, with: #""ended": true"#)))
        XCTAssertTrue(ended.mayDecide)
        let form = LearningScreens.eligibilityForm(ended.students[0], period: ended.period!)
        XCTAssertNil(form.calls(["s": "ineligible"]), "The basis is required")
        let step = call(form, ["s": "ineligible", "n": "Math average 62 at the end of Six weeks 4."])
        XCTAssertEqual(step?.call, .decide_eligibility)
        XCTAssertEqual(step?.args["p_student"]?.string, "p1")
        XCTAssertEqual(step?.args["p_session"]?.string, "g4")
        XCTAssertEqual(step?.args["p_status"]?.string, "ineligible")
    }

    // MARK: Library

    func testTheLibraryAsksForTheTabAndSearch() {
        XCTAssertEqual(LearningScreens.libraryArgs(tab: "All", search: "  "), .object(["p_q": .null, "p_tier": .null]))
        XCTAssertEqual(LearningScreens.libraryArgs(tab: "Mine", search: "DM3"), .object(["p_q": .string("DM3"), "p_tier": .string("personal")]))
        XCTAssertEqual(LearningScreens.libraryArgs(tab: "District Approved", search: "")["p_tier"]?.string, "district")
    }

    func testTheLibraryReadsMaterialsAgreementsAndApprovals() {
        let lib = LearningScreens.Library(json: json(#"""
        {"allowed": true, "can_write": true, "can_approve": false, "can_manage": false,
         "items": [{"id": "i1", "title": "Unit 2: Proportional relationships", "kind": "unit", "tier": "district", "status": "active",
                    "owner": "Grace Kim (synthetic)", "course": "DEMO-MATH7", "course_title": "Math, Grade 7", "teks": ["DM7.1"], "forks": 1,
                    "sboe_approved": true, "mine": false, "links": [{"url": "https://drive.demo.example/unit-2", "label": "Open"}, {"url": "http://plain.example", "label": "Old"}]},
                   {"id": "i2", "title": "Regrouping", "kind": "scope_and_sequence", "tier": "personal", "status": "pending", "requested_tier": "campus",
                    "owner": "Demo Teacher", "mine": true, "teks": []}],
         "agreements": [{"id": "g1", "mine": true, "status": "offered", "scope": ["initial_lesson_design"], "courses": ["DEMO-MATH3"],
                         "starts_on": "2027-01-10", "ends_on": "2027-01-30", "offered_by": "Dr. Alicia Grant (synthetic)",
                         "description": "Write the Unit 4 lessons.", "compensation": "$35 an hour"}],
         "my_classes": [{"id": "m3", "name": "Math, Grade 3 (period 1)"}], "to_approve": [], "mine_pending": [], "requests": []}
        """#))
        XCTAssertEqual(lib.items[0].tierWords, "District Approved")
        XCTAssertEqual(lib.items[0].detailWords, "unit · Math, Grade 7 · Grace Kim")
        XCTAssertEqual(lib.items[0].teksWords, "DM7.1 · 1 fork")
        XCTAssertNotNil(lib.items[0].links[0].address)
        XCTAssertNil(lib.items[0].links[1].address, "Only an https link opens from the phone")
        XCTAssertEqual(lib.items[1].tierWords, "Waiting for campus approval")
        XCTAssertEqual(lib.items[1].detailWords, "scope and sequence · Demo Teacher")
        XCTAssertFalse(lib.items[1].mayEdit, "A material waiting for approval isn't edited")
        XCTAssertEqual(lib.toSign.map(\.id), ["g1"])
        XCTAssertEqual(lib.toSign[0].detailWords,
                       "initial lesson design · DEMO-MATH3 · Jan 10, 2027 to Jan 30, 2027 · $35 an hour · offered by Dr. Alicia Grant")
        XCTAssertEqual(lib.myClasses.map(\.value), ["m3"])
    }

    func testLibraryFormsUseTheWebsitesOwnCalls() {
        let lib = LearningScreens.Library(json: json(#"{"allowed": true, "items": [{"id": "i1", "title": "Unit 2", "kind": "unit", "tier": "district", "status": "active", "owner": "Grace Kim"}], "agreements": [{"id": "g1", "mine": true, "status": "offered", "description": "Write lessons.", "offered_by": "Dr. Grant", "can_end": true}, {"id": "g2", "mine": false, "status": "active", "description": "Choose books.", "teacher": "Lena Ortiz", "offered_by": "Dr. Grant", "can_end": true}]}"#))
        let i = lib.items[0]
        XCTAssertEqual(call(LearningScreens.forkForm(i), [:])?.call, .fork_curriculum_item)
        let use = call(LearningScreens.useForm(i, classes: [LearningScreens.Option("m3", "Math 3")]), ["c": "m3"])
        XCTAssertEqual(use?.call, .use_curriculum_item)
        XCTAssertEqual(use?.args["p_item"]?.string, "i1")
        XCTAssertEqual(use?.args["p_class"]?.string, "m3")
        XCTAssertEqual(call(LearningScreens.submitForm(i, tier: "district"), [:])?.args["p_tier"]?.string, "district")
        let ret = call(LearningScreens.returnForm(i), ["n": "Add a lab."])
        XCTAssertEqual(ret?.call, .decide_curriculum_item)
        XCTAssertEqual(ret?.args["p_decision"]?.string, "return")
        let retire = call(LearningScreens.retireForm(i), ["n": "Replaced by the new unit."])
        XCTAssertEqual(retire?.call, .retire_curriculum_item)
        XCTAssertEqual(retire?.args["p_note"]?.string, "Replaced by the new unit.")
        XCTAssertFalse(i.canRetire, "The server says who may take a material off the list")
        let end = call(LearningScreens.endAgreementForm(lib.agreements[0]), [:])
        XCTAssertEqual(end?.call, .end_supplemental_agreement)
        XCTAssertEqual(end?.args["p_id"]?.string, "g1")
        XCTAssertEqual(lib.running.map(\.id), ["g2"], "One still to sign is answered, not ended")
        let sign = call(LearningScreens.signForm(lib.agreements[0]), ["n": "Demo Teacher"])
        XCTAssertEqual(sign?.call, .respond_supplemental_agreement)
        XCTAssertEqual(sign?.args["p_accept"]?.bool, true)
        XCTAssertEqual(sign?.args["p_typed_name"]?.string, "Demo Teacher")
        XCTAssertEqual(call(LearningScreens.declineForm(lib.agreements[0]), [:])?.args["p_accept"]?.bool, false)
    }

    func testANewMaterialTakesOnlyAnHttpsLink() {
        let form = LearningScreens.itemForm(nil)
        XCTAssertNil(form.calls(["t": "Fractions", "k": "lesson", "v": "no", "u": "http://example.org/x"]))
        let step = call(form, ["t": "Fractions", "k": "lesson", "v": "yes", "u": "https://example.org/x", "ul": "", "x": "DM3.2, DM3.1 ,", "o": "4"])
        XCTAssertEqual(step?.call, .save_curriculum_item)
        XCTAssertEqual(step?.args["p_id"], .null)
        XCTAssertEqual(step?.args["p_links"]?.array?.first?["label"]?.string, "Open")
        XCTAssertEqual(step?.args["p_teks"]?.array?.compactMap(\.string), ["DM3.2", "DM3.1"])
        XCTAssertEqual(step?.args["p_unit_order"]?.number, 4)
        XCTAssertEqual(step?.args["p_parent_visible"]?.bool, true)
    }

    func testOfferingAnAgreementSendsBothKindsOfWork() {
        let step = call(LearningScreens.offerAgreementForm(), ["e": "teacher@demo.example", "s": "both", "d": "Unit 4 lessons", "a": "2027-01-10",
                                                               "b": "2027-01-30", "c": "DEMO-MATH3, DEMO-READ3"])
        XCTAssertEqual(step?.call, .offer_supplemental_agreement)
        XCTAssertEqual(step?.args["p_scope"]?.array?.compactMap(\.string), ["initial_lesson_design", "material_selection"])
        XCTAssertEqual(step?.args["p_courses"]?.array?.compactMap(\.string), ["DEMO-MATH3", "DEMO-READ3"])
        XCTAssertEqual(step?.args["p_compensation"], .null)
    }

    // MARK: TEKS coverage and material reviews

    func testCoverageCountsWhatIsAndIsntCovered() {
        let c = LearningScreens.Coverage(json: json(#"""
        {"allowed": true, "basis": "TEC 31.1011.", "school_year": "2026-27", "certifications": [],
         "courses": [{"course": "DEMO-MATH7", "title": "Math, Grade 7", "subject": "Mathematics", "foundation": true, "standards": 2, "covered": 1,
                      "missing": [{"code": "DM7.2", "statement": "Writes and solves equations"}], "materials": [{"title": "Unit 2", "sboe_approved": true}]},
                     {"course": "DEMO-BIO", "title": "Biology", "subject": "Science", "foundation": true, "standards": 1, "covered": 1, "missing": [], "materials": []}]}
        """#))
        XCTAssertEqual(c.fullyCovered, 1)
        XCTAssertEqual(c.notCovered, 1)
        XCTAssertEqual(c.courses[0].coveredWords, "1 of 2 covered")
        XCTAssertEqual(c.courses[0].detailWords, "DEMO-MATH7 · Mathematics · foundation")
        XCTAssertEqual(c.courses[0].materials, ["Unit 2 (SBOE)"])
        let step = call(LearningScreens.certificationForm(c), ["s": "Mathematics", "g": "6-8", "c": "no"])
        XCTAssertEqual(step?.call, .record_materials_certification)
        XCTAssertEqual(step?.args["p_covers_all"]?.bool, false)
        XCTAssertEqual(step?.args["p_board_meeting"], .null)
    }

    func testReviewsReadTheRequestsAndRecordAPetition() {
        let r = LearningScreens.Reviews(json: json(#"""
        {"allowed": true, "can_decide": true, "basis": "TEC 26.0061.", "campuses": [{"key": "FHS", "name": "Founders High (demo)"}],
         "requests": [{"id": "q1", "no": 1, "source": "petition", "percent": 30, "campus": "Founders High (demo)", "subject": "Science", "grade": "10",
                       "status": "granted", "required": true, "reviewed_this_year": false}]}
        """#))
        XCTAssertEqual(r.requests[0].fromWords, "Petition · 30%")
        XCTAssertEqual(r.requests[0].detailWords, "Founders High · Science, grade 10")
        XCTAssertEqual(r.requests[0].statusWords, "Review granted")
        XCTAssertEqual(r.requests[0].notes, ["Required by petition"])
        let form = LearningScreens.petitionForm(r)
        XCTAssertNil(form.calls(["c": "FHS", "s": "Science", "g": "10", "p": "lots", "d": "no"]), "The share is a number")
        let step = call(form, ["c": "FHS", "s": "Science", "g": "10", "p": "27.5", "d": "no"])
        XCTAssertEqual(step?.call, .record_review_petition)
        XCTAssertEqual(step?.args["p_percent"]?.number, 27.5)
        XCTAssertEqual(step?.args["p_board_denied"]?.bool, false)
        XCTAssertEqual(form.done(json(#"{"allowed": true, "required": true}"#)), "Recorded. The review is required (TEC 26.0061(c)).")
    }

    // MARK: Class tools

    private let tools = #"""
    {"allowed": true, "teacher": true,
     "links": [{"id": "l1", "tool": "Fluency Lab (synthetic)", "title": "Fluency check", "points": 20.00, "assignment": "a7", "students": true,
                "pending": [{"id": "s1", "given": 9, "maximum": 10, "student": "Rivera, Mia", "comment": "Read 92 words a minute.", "received_at": "2026-12-20T20:06:23+00:00"}]}],
     "available": [{"id": "t1", "name": "Fluency Lab (synthetic)", "scores": true}]}
    """#

    func testClassToolsReadsScoresWaitingForTheTeacher() {
        let t = LearningScreens.ClassTools(json: json(tools))
        XCTAssertEqual(t.links[0].detailWords, "Fluency Lab · 20 points · students can open it")
        XCTAssertEqual(t.pending.count, 1)
        XCTAssertEqual(t.pending[0].scoreWords, "9 of 10")
        XCTAssertEqual(t.pending[0].gradebookWords, "18 of 20 in the gradebook")
        let accept = call(LearningScreens.scoresForm(t, accept: true), [:])
        XCTAssertEqual(accept?.call, .decide_lti_scores)
        XCTAssertEqual(accept?.args["p_ids"]?.array?.compactMap(\.string), ["s1"])
        XCTAssertEqual(accept?.args["p_accept"]?.bool, true)
        let add = call(LearningScreens.addToolForm(t, classID: "r3"), ["t": "t1", "n": "Fluency check 2", "p": "", "d": "2027-01-08"])
        XCTAssertEqual(add?.call, .add_lti_link)
        XCTAssertEqual(add?.args["p_due"]?.string, "2027-01-08T16:00:00")
        XCTAssertEqual(add?.args["p_points"], .null)
        XCTAssertEqual(call(LearningScreens.removeToolForm(t.links[0]), [:])?.call, .remove_lti_link)
    }

    func testALaunchOpensOnlyTheToolsHttpsAddress() {
        let reply = json(#"{"allowed": true, "login_url": "https://tool.example/login?x=1", "params": {"iss": "https://k12.example.org/functions/v1/lti", "login_hint": "o.l", "client_id": "c1", "lti_deployment_id": ""}}"#)
        let url = LearningScreens.launchAddress(reply)
        let items = URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(url?.host, "tool.example")
        XCTAssertEqual(items.first { $0.name == "client_id" }?.value, "c1")
        XCTAssertEqual(items.first { $0.name == "x" }?.value, "1")
        XCTAssertNil(items.first { $0.name == "lti_deployment_id" }, "An empty value is left out, as the website leaves it out")
        XCTAssertNil(LearningScreens.launchAddress(json(#"{"allowed": true, "login_url": "http://tool.example/login"}"#)))
        XCTAssertNil(LearningScreens.launchAddress(json(#"{"allowed": false, "reason": "This tool has been turned off."}"#)))
    }

    // MARK: Rosters

    func testRostersSendOnlyTheOneRosterFiles() {
        let files = ["users.csv": [["sourcedId": "u1", "role": "teacher"]], "notes.csv": [["a": "b"]], "orgs.csv": [["sourcedId": "o1"], ["sourcedId": "o2"]]]
        let args = LearningScreens.rosterArgs(files, preview: true)
        XCTAssertEqual(args["p_dry_run"]?.bool, true)
        XCTAssertEqual(args["p_files"]?.object?.keys.sorted(), ["orgs.csv", "users.csv"])
        XCTAssertEqual(args["p_files"]?["users.csv"]?.array?.first?["role"]?.string, "teacher")
        XCTAssertEqual(LearningScreens.rosterFilesWords(files), "orgs.csv: 2 rows · users.csv: 1 row")
        let report = LearningScreens.RosterReport(json: json(#"{"allowed": true, "dry_run": true, "loaded": {"classes": 3, "campuses_matched": 1}, "problems": [{"file": "users.csv", "id": "u9", "problem": "No staff member matches"}]}"#))
        XCTAssertEqual(report.title, "Preview: nothing has changed yet")
        XCTAssertEqual(report.loadedWords, "campuses matched: 1 · classes: 3")
        XCTAssertEqual(report.problems.first?.problem, "No staff member matches")
    }

    // MARK: Connections, TEKS and Courses

    func testConnectionsListEveryKindInTheWebsitesOrder() {
        let c = LearningScreens.Connections(json: json(#"""
        {"allowed": true, "connections": {"claude_mcp": {"open": true, "reasons": []},
                                          "microsoft_files": {"open": false, "reasons": ["The System Architect hasn't turned this connection on."]}}}
        """#))
        XCTAssertEqual(c.connections.map(\.kind), ["microsoft_files", "google_files", "canva", "live_class", "class_video", "lti", "claude_mcp"])
        XCTAssertEqual(c.connections[0].statusWords, "Not available. The System Architect hasn't turned this connection on.")
        XCTAssertEqual(c.connections[1].statusWords, "Not available")
        XCTAssertTrue(c.claudeOpen)
        XCTAssertEqual(LearningScreens.mcpAddress(URL(string: "https://k12.example.org/")!), "https://k12.example.org/functions/v1/mcp")
    }

    func testTeksReadTheStandardsAsTheWebsiteShowsThem() {
        let t = LearningScreens.Teks(json: json(#"""
        {"allowed": true, "standards": [{"id": "s1", "framework": "TEKS", "code": "111.5.b.3.A", "statement": "Solve one-step and two-step problems.",
                                         "tac_section": "111.5", "knowledge_skill": "(b)(3)", "student_expectation": "(A)", "breakout": null,
                                         "course_title": "Mathematics, Grade 3", "staar_designation": "readiness", "source_url": "https://teks.example/111.5", "active": true},
                                        {"id": "s2", "framework": "Demo standards", "code": "DM3.1", "statement": "Demo: adds within 1,000", "subject": "Mathematics", "grade": "3"}]}
        """#))
        XCTAssertEqual(t.standards[0].detailWords, "19 TAC 111.5(b)(3)(A) · Mathematics, Grade 3 · STAAR readiness")
        XCTAssertEqual(t.standards[1].detailWords, "Demo standards · Mathematics, Grade 3")
        XCTAssertNotNil(t.standards[0].source)
        XCTAssertEqual(t.standards.filter { $0.matches("adds") }.map(\.id), ["s2"])
        XCTAssertEqual(t.standards[1].pickerWords, "DM3.1 · Demo: adds within 1,000")
    }

    func testCoursesReadTheCatalog() {
        let c = LearningScreens.Courses(json: json(#"""
        {"allowed": true, "courses": [{"id": "c1", "code": "DEMO-MATH3", "title": "Math, Grade 3", "subject": "Mathematics", "grade_levels": ["3"], "credit": null, "active": true},
                                      {"id": "c2", "code": "DEMO-BIO", "title": "Biology", "subject": "Science", "grade_levels": ["9", "10"], "credit": 1, "active": false}]}
        """#))
        XCTAssertEqual(c.courses[0].detailWords, "Mathematics · grade 3")
        XCTAssertEqual(c.courses[1].detailWords, "Science · grades 9, 10 · 1 credit · not offered")
        XCTAssertEqual(c.courses.filter { $0.matches("bio") }.map(\.code), ["DEMO-BIO"])
        let refused = LearningScreens.Courses(json: json(#"{"allowed": false, "reason": "Sign in to see the course catalog."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Sign in to see the course catalog.")
    }
}
