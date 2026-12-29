import XCTest
@testable import K12StackCore

/// The Student Records screens on the phone (0294): each screen's answer read from the website's own server function,
/// the forms' arguments for the website's own changes, and that what leaves the district stays on the website.
final class StudentRecordsScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    /// The one call a form makes with these answers.
    private func call(_ form: StudentRecordsScreens.Form, _ values: [String: String]) -> StudentRecordsScreens.Step? {
        form.calls(values)?.first
    }

    // MARK: Students

    func testTheRosterCountsTheAdultsOnFileAndKeepsTheMasks() {
        let r = StudentRecordsScreens.Roster(json: json(#"""
        [{"id": "s1", "local_id": "S-1001", "first_name": "Mia", "last_name": "Lopez", "grade": "3", "born": "2017",
          "adults": [{"guardian": "g1", "name": "Ana Lopez", "is_primary": true, "identity_verified": true, "pickup": true, "phone": "•••• 0142", "email": "a•••"},
                     {"guardian": "g2", "name": "Sam Lopez", "is_primary": false, "identity_verified": false, "pickup": true, "phone": null}]},
         {"id": "s2", "local_id": "S-1002", "first_name": "Leo", "last_name": "Park", "grade": "K", "born": "2021",
          "adults": [{"guardian": "g2", "name": "Sam Lopez", "is_primary": true, "identity_verified": true, "pickup": true},
                     {"guardian": "g3", "name": "Jo Park", "is_primary": false, "identity_verified": false, "pickup": false}]}]
        """#))
        XCTAssertEqual(r.students.count, 2)
        XCTAssertEqual(r.students[0].name, "Mia Lopez")
        XCTAssertEqual(r.students[0].line, "S-1001 · Grade 3 · Born 2017")
        XCTAssertEqual(r.students[0].adults[0].marks, "Primary · Verified")
        XCTAssertEqual(r.students[0].adults[0].phone, "•••• 0142")
        XCTAssertEqual(r.students[1].adults[1].marks, "No pickup")
        XCTAssertEqual(r.adultsOnFile, 3)
        XCTAssertEqual(r.nextWords, "2 students, with 3 adults on file. 1 adult is not cleared for pickup.")
        XCTAssertEqual(StudentRecordsScreens.Roster(json: .null).nextWords,
                       "No students loaded yet. Bring them in from Import, or the SIS once it is connected.")
    }

    func testARevealAsksWhyAndShowsTheValueOnce() {
        let m = StudentRecordsScreens.Masked(table: "students", column: "birth_date", row: "s1", label: "date of birth")
        XCTAssertNil(StudentRecordsScreens.revealArgs(m, reason: "   "), "A reveal needs a reason")
        let args = StudentRecordsScreens.revealArgs(m, reason: " Field trip form ")
        XCTAssertEqual(args?["p_tbl"]?.string, "students")
        XCTAssertEqual(args?["p_col"]?.string, "birth_date")
        XCTAssertEqual(args?["p_row"]?.string, "s1")
        XCTAssertEqual(args?["p_reason"]?.string, "Field trip form")
        let shown = StudentRecordsScreens.Revealed(json: json(#"{"allowed": true, "value": "2017-03-04", "label": "Date of birth"}"#))
        XCTAssertTrue(shown.allowed)
        XCTAssertEqual(shown.value, "2017-03-04")
        XCTAssertNil(shown.reason)
        let refused = StudentRecordsScreens.Revealed(json: json(#"{"allowed": false, "reason": "Highly restricted records are opened on their own screen, by the people named for them."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Highly restricted records are opened on their own screen, by the people named for them.")
    }

    // MARK: Families

    func testFamiliesCountWhoHasRegisteredAndLeaveTheEmailsToTheWebsite() {
        let f = StudentRecordsScreens.FamiliesScreen(json: json(#"""
        {"allowed": true, "mode": "manual", "link": "https://demo.k12stack.org/family",
         "families": [{"guardian": "g1", "name": "Ana Lopez", "email": "ana@example.org", "students": "Mia Lopez", "campus": "RBE", "status": "Registered", "last_sent": null},
                      {"guardian": "g2", "name": "Sam Lopez", "email": "sam@example.org", "students": "Mia Lopez", "campus": "RBE", "status": "Not invited yet"},
                      {"guardian": "g3", "name": "Jo Park", "email": "jo@example.org", "students": "Leo Park", "campus": "RBE", "status": "Link expired", "last_sent": "2026-12-01T15:00:00Z"}]}
        """#))
        XCTAssertTrue(f.allowed)
        XCTAssertEqual(f.modeWords, "Sent by the office")
        XCTAssertEqual(f.count("Registered"), 1)
        XCTAssertEqual(f.nextWords, "1 family has registered for the family portal. 2 parents still need a welcome email, sent from the website.")
        let refused = StudentRecordsScreens.FamiliesScreen(json: json(#"{"allowed": false, "reason": "Only campus staff who verify families see this."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Only campus staff who verify families see this.")
    }

    // MARK: Enrollment

    private let enrollment = #"""
    {"allowed": true, "can_manage": true, "can_calendar": true, "registration_open": false, "not_enrolled": 2,
     "years": [{"id": "y1", "name": "2026-27", "starts_on": "2026-08-12", "ends_on": "2027-05-28", "status": "Current", "instruction_days": 175,
                "days_off": [{"day": "2026-12-23", "kind": "holiday", "note": "Winter break"}]}],
     "campuses": [{"id": "c1", "name": "Riverbend Elementary", "enrolled": 22}, {"id": "c2", "name": "Oak Middle", "enrolled": 48}],
     "by_grade": [{"grade": "K", "n": 4}],
     "registrations": [{"id": "r1", "kind": "new", "status": "Submitted", "name": "Ava Chen", "grade": "2", "campus": "Riverbend Elementary",
                        "born": "2018", "adult": "Lin Chen", "adult_phone": "•••• 0199", "mine": false, "by_family": true,
                        "documents": [{"requirement": "q1", "label": "Proof of residence", "required": true, "status": "Missing"}]}],
     "moves": [],
     "requests": [{"id": "o1", "student": "Mia Lopez", "direction": "outgoing", "other_school": "Lakeview ISD", "requested_on": "2026-12-01", "due_on": "2026-12-15", "status": "Open", "late": true},
                  {"id": "i1", "student": "Leo Park", "direction": "incoming", "other_school": "Pine Elementary", "requested_on": "2026-12-10", "due_on": "2026-12-24", "status": "Open", "late": false}],
     "requirements": [{"key": "residence", "label": "Proof of residence", "required": true, "applies_to": "new", "basis": "Board policy FD"}],
     "codes": [{"kind": "exit", "code": "W1", "label": "Moved out of district", "state_code": null}],
     "students": [{"id": "s1", "name": "Lopez, Mia", "grade": "3"}]}
    """#

    func testEnrollmentSaysWhatWaitsOnTheCampusOffice() {
        let e = StudentRecordsScreens.EnrollmentScreen(json: json(enrollment))
        XCTAssertEqual(e.current?.name, "2026-27")
        XCTAssertEqual(e.enrolled, 70)
        XCTAssertEqual(e.waiting.count, 1)
        XCTAssertEqual(e.registrations[0].kindWords, "New, from the family")
        XCTAssertEqual(e.registrations[0].line, "Grade 2 · born 2018 · Riverbend Elementary")
        XCTAssertEqual(e.requirements[0].forWords, "New students")
        XCTAssertEqual(e.codes[0].stateWords, "State code: pause and confirm")
        XCTAssertEqual(e.nextWords, "1 registration waits for the campus office to decide. 1 records request is past due. 2 students have no enrollment row.")
    }

    func testDecidingARegistrationCallsTheWebsitesDecideRegistration() {
        let r = StudentRecordsScreens.EnrollmentScreen(json: json(enrollment)).registrations[0]
        let form = StudentRecordsScreens.decideForm(r)
        XCTAssertNil(form.calls([:]), "A decision is required")
        let step = call(form, ["approve": "yes"])
        XCTAssertEqual(step?.call, .decide_registration)
        XCTAssertEqual(step?.args["p_id"]?.string, "r1")
        XCTAssertEqual(step?.args["p_approve"]?.bool, true)
        XCTAssertEqual(step?.args["p_note"], .null)
        XCTAssertEqual(form.done(json(#"{"allowed": true, "status": "Approved"}"#)), "Approved")
        let deny = call(form, ["approve": "no", "note": "Lives outside the attendance zone."])
        XCTAssertEqual(deny?.args["p_approve"]?.bool, false)
        XCTAssertEqual(deny?.args["p_note"]?.string, "Lives outside the attendance zone.")
    }

    func testOnlyARequestWeMadeIsMarkedDoneOnThePhone() {
        let e = StudentRecordsScreens.EnrollmentScreen(json: json(enrollment))
        XCTAssertNil(StudentRecordsScreens.completeRequestForm(e.requests[0]), "Records that left the district are marked on the website")
        let form = StudentRecordsScreens.completeRequestForm(e.requests[1])
        let step = form.flatMap { call($0, [:]) }
        XCTAssertEqual(step?.call, .complete_records_request)
        XCTAssertEqual(step?.args["p_id"]?.string, "i1")
    }

    func testRegisteringAStudentSendsTheWebsitesFields() {
        let e = StudentRecordsScreens.EnrollmentScreen(json: json(enrollment))
        let form = StudentRecordsScreens.registerForm(campuses: e.campusOptions)
        XCTAssertNil(form.calls(["last_name": "Chen", "birth_date": "2018-04-02", "campus": "c1"]), "A first name is required")
        let step = call(form, ["first_name": "Ava", "last_name": "Chen", "birth_date": "2018-04-02", "campus": "c1", "relationship": "parent"])
        XCTAssertEqual(step?.call, .start_registration)
        XCTAssertEqual(step?.args["p"]?["first_name"]?.string, "Ava")
        XCTAssertEqual(step?.args["p"]?["campus"]?.string, "c1")
        XCTAssertEqual(step?.args["p"]?["grade"], .null)
    }

    // MARK: Attendance

    private let attendance = #"""
    {"allowed": true, "day": "2026-12-18", "can_manage": true, "can_codes": false, "official_period": "2",
     "codes": [{"code": "A", "label": "Absent", "kind": "absent", "excused": false}, {"code": "T", "label": "Tardy", "kind": "tardy", "excused": false}],
     "my_classes": [{"id": "k1", "name": "Grade 3 Homeroom", "period": "1", "students": 22, "taken": false, "marked": 0}],
     "campuses": [{"id": "c1", "name": "Riverbend Elementary", "school_day": true, "enrolled": 40, "absent": 1, "tardy": 2, "rolls_due": 2}],
     "not_taken": [{"id": "k2", "name": "Grade 4 Homeroom", "period": "1", "campus": "Riverbend Elementary", "teacher": "Pat Doe"}],
     "exceptions": [{"student": "s1", "name": "Lopez, Mia", "grade": "3", "code": "A", "label": "Absent", "kind": "absent"},
                    {"student": "s2", "name": "Park, Leo", "grade": "K", "code": "AE", "label": "Excused", "kind": "absent_excused"},
                    {"student": "s3", "name": "Chen, Ava", "grade": "2", "code": "T", "label": "Tardy", "kind": "tardy"}],
     "notes": [{"id": "n1", "student": "Leo Park", "from": "2026-12-17", "to": "2026-12-17", "by": "Jo Park"}],
     "watch": [{"student": "s1", "name": "Lopez, Mia", "grade": "3", "unexcused": 3, "last": "2026-12-18"}],
     "watch_rule": {"absences": 3, "days": 28},
     "changes": [{"student": "Mia Lopez", "day": "2026-12-17", "old": "A", "new": "present", "reason": "Was at the nurse", "by": "Office", "at": "2026-12-17T20:00:00Z"}],
     "students": [{"id": "s1", "name": "Lopez, Mia"}]}
    """#

    func testAttendanceSaysWhichRollsAreOutAndWhoIsAbsent() {
        let a = StudentRecordsScreens.AttendanceScreen(json: json(attendance))
        XCTAssertEqual(a.presentWords, "97.5% present")
        XCTAssertEqual(a.exceptions.map(\.tone), ["bad", "", "warn"])
        XCTAssertEqual(a.watchAbsences, 3)
        XCTAssertEqual(a.markOptions.first?.label, "Present")
        XCTAssertEqual(a.markOptions.last?.label, "T Tardy")
        XCTAssertEqual(a.nextWords, "1 of your rolls is not taken. 2 rolls are not taken across your campuses. 1 absence note waits for a decision. 1 student is on the watch list.")
        XCTAssertEqual(a.officialWords, "The official record is the office's entry, or else the mark from period 2. The state's snapshot rule is not built in: pause and confirm.")
    }

    func testARollSendsOnlyTheStudentsMarkedAbsentOrLate() {
        let args = StudentRecordsScreens.rollArgs(classID: "k1", day: "2026-12-18", marks: ["s2": "A", "s1": "", "s3": "T"])
        XCTAssertEqual(args["p_class"]?.string, "k1")
        XCTAssertEqual(args["p_day"]?.string, "2026-12-18")
        let marks = args["p_marks"]?.array ?? []
        XCTAssertEqual(marks.count, 2)
        XCTAssertEqual(marks[0]["student"]?.string, "s2")
        XCTAssertEqual(marks[0]["code"]?.string, "A")
        XCTAssertEqual(marks[1]["student"]?.string, "s3")
        let roll = StudentRecordsScreens.Roll(json: json(#"""
        {"allowed": true, "class": "Grade 3 Homeroom", "period": "1", "day": "2026-12-18", "school_day": true, "taken": null,
         "codes": [{"code": "A", "label": "Absent", "kind": "absent"}],
         "students": [{"id": "s1", "name": "Lopez, Mia", "code": "A", "office": null}, {"id": "s2", "name": "Park, Leo", "code": null, "office": "AE"}]}
        """#))
        XCTAssertEqual(roll.marks, ["s1": "A", "s2": ""])
        XCTAssertEqual(roll.takenWords, "Mark only who is absent or late. Everyone else is present.")
    }

    func testACorrectionAsksWhyAndKeepsPresentAsBlank() {
        let a = StudentRecordsScreens.AttendanceScreen(json: json(attendance))
        let form = StudentRecordsScreens.correctForm(a, student: "s1", name: "Lopez, Mia")
        XCTAssertEqual(form.title, "Correct: Lopez, Mia")
        XCTAssertNil(form.calls(["code": "A"]), "A reason is required")
        let step = call(form, ["reason": "Was at the nurse"])
        XCTAssertEqual(step?.call, .correct_attendance)
        XCTAssertEqual(step?.args["p_student"]?.string, "s1")
        XCTAssertEqual(step?.args["p_day"]?.string, "2026-12-18")
        XCTAssertEqual(step?.args["p_code"]?.string, "")
        let daily = StudentRecordsScreens.correctForm(a)
        XCTAssertEqual(daily.title, "Enter daily attendance")
        XCTAssertNil(daily.calls(["reason": "Called in"]), "The student is required")
        XCTAssertEqual(call(daily, ["student": "s1", "code": "A", "reason": "Called in"])?.args["p_code"]?.string, "A")
    }

    // MARK: Scheduling

    func testSchedulingReadsTheMasterScheduleAndRunsTheWebsitesScheduler() {
        let s = StudentRecordsScreens.ScheduleScreen(json: json(#"""
        {"allowed": true, "year": {"id": "y2", "name": "2027-28"}, "years": [{"id": "y2", "name": "2027-28"}],
         "campuses": [{"id": "c2", "name": "Oak Middle", "draft": 2}],
         "sections": [{"id": "x1", "campus": "c2", "course": "Algebra I", "section": "01", "period": "2", "teacher": null, "room": "104", "seats": 25, "filled": 25, "status": "Draft"}],
         "demand": [{"course": "Algebra I", "requests": 30, "sections": 1, "seats": 25, "short": 5}],
         "unfilled": [{"student": "Park, Leo", "course": "Algebra I", "why": "Every section is full"}],
         "changes": [], "courses": [{"id": "co1", "name": "MTH1 Algebra I"}], "teachers": [], "students": [{"id": "s1", "name": "Lopez, Mia"}]}
        """#))
        XCTAssertEqual(s.sections[0].campus, "Oak Middle")
        XCTAssertTrue(s.sections[0].full)
        XCTAssertEqual(s.sections[0].label, "Algebra I · P2 · sec 01 (25/25)")
        XCTAssertEqual(s.nextWords, "1 request is unfilled. 1 course is short of seats. 1 section is not yet published to Teaching and Learning.")
        let step = call(StudentRecordsScreens.runSchedulerForm(s), ["campus": "c2"])
        XCTAssertEqual(step?.call, .run_scheduler)
        XCTAssertEqual(step?.args["p_year"]?.string, "y2")
        XCTAssertEqual(step?.args["p_campus"]?.string, "c2")
        let change = StudentRecordsScreens.changeScheduleForm(s)
        XCTAssertNil(change.calls(["student": "s1", "reason": "Level change"]), "Leave or join a section")
        XCTAssertEqual(call(change, ["student": "s1", "to": "x1", "reason": "Level change"])?.args["p_from"], .null)
        XCTAssertEqual(StudentRecordsScreens.ScheduleScreen(json: json(#"{"allowed": true, "year": null}"#)).nextWords,
                       "Set up the school year first, under Enrollment.")
    }

    // MARK: Report cards

    private let grades = #"""
    {"allowed": true, "can_manage": true, "can_setup": true, "passing": 70, "year": "y1", "year_name": "2026-27",
     "periods": [{"id": "p1", "seq": 1, "name": "First nine weeks", "starts_on": "2026-08-12", "ends_on": "2026-10-10", "status": "Closed", "posted": 40},
                 {"id": "p2", "seq": 2, "name": "Second nine weeks", "starts_on": "2026-10-13", "ends_on": "2026-12-18", "status": "Open", "posted": 12}],
     "open": {"id": "p2", "name": "Second nine weeks"},
     "my_classes": [{"id": "k1", "name": "Grade 3 Math", "students": 22, "posted": 0, "kids": [{"id": "s1", "name": "Lopez, Mia", "grade": 91, "comment": "Works hard."}]}],
     "weights": {"on": false, "courses": [{"id": "co1", "name": "MTH9 Algebra I", "extra": 5, "label": "Honors"}, {"id": "co2", "name": "MTH3 Math 3", "extra": 0, "label": null}]},
     "classes": [{"name": "Grade 3 Math", "campus": "Riverbend Elementary", "teacher": "Pat Doe", "students": 22, "posted": 12}],
     "failing": [{"id": "g1", "student_id": "s1", "student": "Lopez, Mia", "course": "Math 3", "teacher": "Pat Doe", "grade": 64.5}],
     "last_period": "Second nine weeks", "changes": [],
     "requirements": [{"plan": "Foundation", "subject": "Math", "credits": 3, "basis": null}, {"plan": "Foundation", "subject": "English", "credits": 4, "basis": null}],
     "campuses": [{"id": "c1", "name": "Riverbend Elementary"}], "students": [{"id": "s1", "name": "Lopez, Mia"}]}
    """#

    func testReportCardsSayWhatIsStillPosting() {
        let g = StudentRecordsScreens.GradesScreen(json: json(grades))
        XCTAssertEqual(g.openName, "Second nine weeks")
        XCTAssertEqual(g.plans, ["Foundation"])
        XCTAssertEqual(g.classes[0].postedWords, "12 of 22 posted")
        XCTAssertEqual(g.passingWords, "Passing is 70, from the district's grading policy.")
        XCTAssertEqual(g.nextWords, "1 of your classes has no grades posted for Second nine weeks. 1 class is still posting for Second nine weeks. 1 grade is below passing.")
    }

    func testPostingAndClosingGoThroughTheWebsitesFunctions() {
        let g = StudentRecordsScreens.GradesScreen(json: json(grades))
        let post = StudentRecordsScreens.postForm(g.myClasses[0], g).flatMap { call($0, [:]) }
        XCTAssertEqual(post?.call, .post_class_grades)
        XCTAssertEqual(post?.args["p_class"]?.string, "k1")
        XCTAssertEqual(post?.args["p_period"]?.string, "p2")
        XCTAssertEqual(post?.args["p_comments"]?["s1"]?.string, "", "A comment that was cleared is sent empty, so it comes off")
        let said = StudentRecordsScreens.postForm(g.myClasses[0], g).flatMap { call($0, ["s1": "Reads aloud with care."]) }
        XCTAssertEqual(said?.args["p_comments"]?["s1"]?.string, "Reads aloud with care.")
        XCTAssertEqual(StudentRecordsScreens.postForm(g.myClasses[0], g)?.fields[0].value, "Works hard.")
        XCTAssertEqual(g.weights?.weighted.map(\.name), ["MTH9 Algebra I"])
        let weight = g.weights.flatMap { call(StudentRecordsScreens.courseWeightForm($0), ["course": "co1", "extra": "5", "label": "Honors"]) }
        XCTAssertEqual(weight?.call, .set_course_weight)
        XCTAssertEqual(weight?.args["p_extra"]?.number, 5)
        XCTAssertEqual(StudentRecordsScreens.postForm(g.myClasses[0], g)?.done(json(#"{"allowed": true, "posted": 20, "ungraded": 2}"#)),
                       "20 posted, 2 with no grade yet.")
        let close = StudentRecordsScreens.periodForm(g.periods[1])
        XCTAssertEqual(close.title, "Close and send report cards: Second nine weeks")
        XCTAssertNotNil(close.confirm)
        XCTAssertEqual(call(close, [:])?.args["p_status"]?.string, "Closed")
        XCTAssertEqual(call(StudentRecordsScreens.periodForm(g.periods[0]), [:])?.args["p_status"]?.string, "Open")
        let change = StudentRecordsScreens.changeGradeForm(g.failing[0])
        XCTAssertEqual(change.fields[0].label, "New grade (was 64.5)")
        XCTAssertNil(change.calls(["grade": "seventy", "reason": "Late work"]), "The grade is a number")
        XCTAssertEqual(call(change, ["grade": "71", "reason": "Late work"])?.args["p_grade"]?.number, 71)
        let quiet = StudentRecordsScreens.GradesScreen(json: json(#"{"allowed": true, "periods": [{"id": "p1", "name": "First", "status": "Closed"}], "open": null}"#))
        XCTAssertNil(StudentRecordsScreens.postForm(StudentRecordsScreens.GradeClass(id: "k1", name: "Math", students: 1, posted: 0, teacher: nil, campus: nil), quiet))
    }

    func testATranscriptReadsItsYearsAndSummary() {
        let t = StudentRecordsScreens.Transcript(json: json(#"""
        {"allowed": true, "can_manage": true, "student": {"name": "Mia Lopez", "number": "S-1001", "grade": "9", "campus": "Oak High"},
         "years": [{"year": "2025-26", "entries": [{"title": "Algebra I", "grade": 88, "attempted": 1, "earned": 1, "source": "district"},
                                                   {"title": "Art I", "grade": 92, "attempted": 1, "earned": 1, "source": "transfer", "school": "Pine Middle"}]}],
         "gpa": {"average": 88.5, "weighted": null, "credits_attempted": 7, "credits_earned": 6}, "rank": null, "plan": null}
        """#))
        XCTAssertEqual(t.name, "Mia Lopez")
        XCTAssertEqual(t.years[0].entries[0].line, "88 · 1 of 1 credit")
        XCTAssertEqual(t.years[0].entries[1].line, "92 · 1 of 1 credit · from Pine Middle")
        XCTAssertEqual(t.summary, "Average 88.5 · 6 of 7 credits")
    }

    // MARK: Discipline

    private let discipline = #"""
    {"allowed": true, "can_manage": true, "can_codes": false, "watch_days": 5,
     "codes": [{"kind": "behavior", "code": "B01", "label": "Disruption", "removal": false}, {"kind": "action", "code": "ISS", "label": "In-school suspension", "removal": true}],
     "campuses": [{"id": "c1", "name": "Riverbend Elementary"}], "students": [{"id": "s1", "name": "Lopez, Mia", "campus": "c1"}, {"id": "s2", "name": "Park, Leo", "campus": "c1"}],
     "mine": [], "incidents": [{"id": "i1", "occurred_at": "2026-12-17T15:00:00Z", "campus": "Riverbend Elementary", "status": "Open", "behavior": "Disruption",
                                "students": 2, "actions": 1, "notice_due": 1, "reported_by": "Pat Doe"}],
     "by_behavior": [{"behavior": "Disruption", "n": 1}], "removals": [{"student": "Lopez, Mia", "grade": "3", "days": 5}],
     "restraints": [{"id": "rs1", "student": "Leo Park", "occurred_at": "2026-12-16T14:00:00Z", "kind": "time_out", "minutes": 10, "parent_notified_on": null, "written_notice_on": null}]}
    """#

    func testDisciplineSaysWhatWaitsOnAnAdministrator() {
        let d = StudentRecordsScreens.DisciplineScreen(json: json(discipline))
        XCTAssertEqual(d.behaviors.map(\.label), ["Disruption"])
        XCTAssertEqual(d.restraints[0].kindWords, "Time-out")
        XCTAssertEqual(d.nextWords, "1 incident is open. 1 action needs the parent's notice recorded. 1 restraint or time-out has no parent notice recorded.")
        let teacher = StudentRecordsScreens.DisciplineScreen(json: json(#"{"allowed": true, "can_manage": false, "mine": [{"occurred_at": "2026-12-17T15:00:00Z", "status": "Open", "filed": "2026-12-17T16:00:00Z"}]}"#))
        XCTAssertEqual(teacher.nextWords, "An administrator decides what happens next. You see the status of your referrals, not the decision.")
    }

    func testAReferralNamesEachStudentOnceAndIsEncryptedOnTheServer() {
        let d = StudentRecordsScreens.DisciplineScreen(json: json(discipline))
        let form = StudentRecordsScreens.referralForm(d)
        XCTAssertNil(form.calls(["campus": "c1", "at": "2026-12-17T15:00:00Z", "behavior": "B01", "narrative": "Threw a chair in class."]),
                     "A student is required")
        let step = call(form, ["campus": "c1", "at": "2026-12-17T15:00:00Z", "behavior": "B01", "s1": "s1", "s2": "s1", "s3": "s2",
                               "narrative": "Threw a chair in class."])
        XCTAssertEqual(step?.call, .report_incident)
        XCTAssertEqual(step?.args["p_students"]?.array?.count, 2)
        XCTAssertEqual(step?.args["p_students"]?.array?[1]["student"]?.string, "s2")
        XCTAssertEqual(step?.args["p_students"]?.array?[0]["role"]?.string, "involved")
        XCTAssertEqual(step?.args["p_occurred_at"]?.string, "2026-12-17T15:00:00Z")
        XCTAssertEqual(step?.args["p_location"], .null)
    }

    func testAnIncidentOpensForAnotherAdministratorToClose() {
        let i = StudentRecordsScreens.IncidentDetail(json: json(#"""
        {"allowed": true, "id": "i1", "status": "Open", "occurred_at": "2026-12-17T15:00:00Z", "location": "the library", "campus": "Riverbend Elementary",
         "behavior": "Disruption", "reported_by": "Pat Doe", "mine": false, "narrative": "Threw a chair in class.",
         "students": [{"student": "s1", "name": "Mia Lopez", "grade": "3", "role": "involved", "removed_days": 5}],
         "actions": [{"id": "a1", "student": "Mia Lopez", "action": "In-school suspension", "starts_on": "2026-12-18", "days": 1, "notes": null, "parent_notified_on": null}]}
        """#))
        XCTAssertEqual(i.line, "Riverbend Elementary · the library · filed by Pat Doe · this opening was logged")
        XCTAssertTrue(i.canDecide)
        XCTAssertEqual(i.students[0].roleWords, "Involved")
        let noticeForm = StudentRecordsScreens.disciplineNoticeForm(i.actions[0], today: "2026-12-18")
        XCTAssertNil(noticeForm.calls(["on": "2026-12-18"]), "Say how the parent was told")
        let notice = call(noticeForm, SafetyScreens.values(noticeForm.fields).merging(["how": "Phone call with the mother"]) { _, new in new })
        XCTAssertEqual(notice?.call, .record_discipline_notice)
        XCTAssertEqual(notice?.args["p_action"]?.string, "a1")
        XCTAssertEqual(notice?.args["p_on"]?.string, "2026-12-18")
        XCTAssertEqual(call(StudentRecordsScreens.closeIncidentForm(i), [:])?.call, .close_incident)
        let refused = StudentRecordsScreens.IncidentDetail(json: json(#"{"allowed": false, "reason": "Reading discipline records at that campus isn't part of your role."}"#))
        XCTAssertFalse(refused.allowed)
    }

    // MARK: Special programs

    private let caseDetail = #"""
    {"allowed": true, "id": "pc1", "can_write": true, "can_staff": true, "student": "Mia Lopez", "grade": "3", "program": "Section 504", "status": "Active",
     "opened_on": "2026-09-02", "referral_source": "Staff", "referral_reason": "Trouble reading the board.", "case_manager": "Dana Cruz",
     "team": [{"person": "p9", "name": "Dana Cruz", "role": "case manager"}],
     "deadlines": [{"label": "Annual review", "due": "2027-09-01", "late": false, "basis": null}],
     "events": [{"kind": "eligible", "on": "2026-10-01", "notes": null, "by": "Dana Cruz"}],
     "plans": [{"id": "pl2", "version": 2, "status": "Draft", "starts_on": "2027-01-05", "ends_on": "2028-01-04", "meeting_date": null, "present_levels": null, "meeting_notes": null,
                "goals": [], "services": [{"id": "sv1", "service": "Reading support", "provider": "Dana Cruz", "minutes": 30, "frequency": "weekly", "location": null}],
                "accommodations": [{"id": "ac1", "text": "Preferential seating", "applies_to": "All classes"}], "signatures": []},
               {"id": "pl1", "version": 1, "status": "Final", "starts_on": "2026-10-05", "ends_on": "2027-10-04", "meeting_date": "2026-10-05",
                "present_levels": "Reads at grade level with large print.", "meeting_notes": null,
                "goals": [{"id": "go1", "area": "Reading", "goal": "Reads grade 3 text at 90 words a minute.", "measure": "Running records", "baseline": "70 words",
                           "progress": {"status": "Progressing", "on": "2026-12-01", "note": null}}],
                "services": [], "accommodations": [], "signatures": [{"id": "sg1", "name": "Ana Lopez", "role": "Parent", "agreed": true, "on": "2026-10-05"}]}]}
    """#

    func testACaseReadsItsPlansAndWhatCanBeDoneNext() {
        let c = StudentRecordsScreens.CaseDetail(json: json(caseDetail))
        XCTAssertEqual(c.draft?.id, "pl2")
        XCTAssertEqual(c.inForce?.id, "pl1")
        XCTAssertEqual(c.planButton, "Edit the draft")
        XCTAssertTrue(c.canPlan)
        XCTAssertEqual(c.team, ["Dana Cruz (case manager)"])
        XCTAssertEqual(c.deadlines[0].words, "Annual review due Sep 1, 2027")
        XCTAssertEqual(c.draft?.services[0].words, "Reading support, 30 minutes, weekly, Dana Cruz")
        XCTAssertEqual(c.inForce?.goals[0].details, "Measured by: Running records. Baseline: 70 words.")
        XCTAssertEqual(c.inForce?.signatures[0].words, "Ana Lopez, Parent, Oct 5, 2026")
        XCTAssertEqual(c.line, "Grade 3 · Active · case manager Dana Cruz · opened Sep 2, 2026 · this opening was logged")
    }

    func testAClosedCaseKeepsItsLastPlanOnFileAndNotInForce() {
        let closed = caseDetail.replacingOccurrences(of: "\"status\": \"Active\"", with: "\"status\": \"Exited\"")
        let c = StudentRecordsScreens.CaseDetail(json: json(closed))
        XCTAssertNil(c.inForce)
        XCTAssertEqual(c.lastPlan?.id, "pl1")
        XCTAssertEqual(c.lastPlan?.heading, "Last plan, no longer in force · version 1 · Oct 5, 2026 to Oct 4, 2027 · meeting Oct 5, 2026")
    }

    func testThePlanWriterUsesTheWebsitesCalls() {
        let c = StudentRecordsScreens.CaseDetail(json: json(caseDetail))
        guard let draft = c.draft, let goal = c.inForce?.goals.first else { return XCTFail("The case has a draft and a goal") }
        let service = call(StudentRecordsScreens.itemForm(draft), ["kind": "service", "text": "Speech therapy", "a": "30", "b": "weekly", "c": "Ms. Ruiz"])
        XCTAssertEqual(service?.call, .add_plan_item)
        XCTAssertEqual(service?.args["p_kind"]?.string, "service")
        XCTAssertEqual(service?.args["p"]?["minutes"]?.number, 30)
        XCTAssertEqual(service?.args["p"]?["provider"]?.string, "Ms. Ruiz")
        XCTAssertEqual(service?.args["p"]?["location"]?.isNull, true)
        let room = call(StudentRecordsScreens.itemForm(draft), ["kind": "service", "text": "Speech therapy", "where": "Resource room"])
        XCTAssertEqual(room?.args["p"]?["location"]?.string, "Resource room")
        let parent = call(StudentRecordsScreens.itemForm(draft), ["kind": "signature", "text": "Ana Lopez", "a": "Parent", "agreed": "No"])
        XCTAssertEqual(parent?.args["p"]?["agreed"]?.bool, false, "A parent's disagreement is recorded")
        let staff = call(StudentRecordsScreens.itemForm(draft), ["kind": "signature", "text": "Dana Cruz"])
        XCTAssertEqual(staff?.args["p"]?["agreed"]?.bool, true)
        let remove = call(StudentRecordsScreens.removeItemForm(draft, draft.accommodations[0]), [:])
        XCTAssertEqual(remove?.args["p_kind"]?.string, "remove")
        XCTAssertEqual(remove?.args["p"]?["table"]?.string, "plan_accommodations")
        XCTAssertEqual(remove?.args["p"]?["id"]?.string, "ac1")
        XCTAssertNotNil(StudentRecordsScreens.finalizePlanForm(draft).confirm)
        XCTAssertEqual(call(StudentRecordsScreens.finalizePlanForm(draft), [:])?.args["p_plan"]?.string, "pl2")
        let progress = call(StudentRecordsScreens.progressForm(goal), ["status": "Mastered"])
        XCTAssertEqual(progress?.call, .record_goal_progress)
        XCTAssertEqual(progress?.args["p_goal"]?.string, "go1")
        let plan = call(StudentRecordsScreens.planForm(c, today: "2026-12-21"), StudentRecordsScreens.planForm(c, today: "2026-12-21").fields
            .reduce(into: [String: String]()) { $0[$1.name] = $1.value })
        XCTAssertEqual(plan?.call, .save_plan)
        XCTAssertEqual(plan?.args["p"]?["starts_on"]?.string, "2027-01-05")
        XCTAssertEqual(plan?.args["p"]?["present_levels"]?.string, "Reads at grade level with large print.",
                       "A draft with no present levels starts from the plan in force's, as on the website")
        XCTAssertEqual(plan?.args["p"]?["meeting_date"]?.string, "")
    }

    func testProgramsSayWhatIsPastDueAndAReferralGoesToTheProgramStaff() {
        let p = StudentRecordsScreens.ProgramsScreen(json: json(#"""
        {"allowed": true, "can_manage": true, "can_rules": false, "sees_cases": true,
         "cases": [{"id": "pc1", "student": "Lopez, Mia", "program": "Section 504", "status": "Evaluation", "case_manager": null, "next_due": "2026-12-01", "next_label": "Evaluation", "late": true, "review_due": null},
                   {"id": "pc2", "student": "Park, Leo", "program": "Special education", "status": "Referral", "case_manager": null, "late": false}],
         "by_program": [], "rules": [], "staff": [{"id": "p9", "name": "Dana Cruz"}], "students": [{"id": "s1", "name": "Lopez, Mia"}]}
        """#))
        XCTAssertEqual(p.cases[0].nextWords, "Evaluation Dec 1, 2026 · past due")
        XCTAssertEqual(p.nextWords, "1 case has a deadline past due. 1 referral waits for a case manager.")
        let refer = call(StudentRecordsScreens.referForm(p), ["student": "s1", "program": "section_504", "reason": "Trouble reading the board."])
        XCTAssertEqual(refer?.call, .refer_student)
        XCTAssertEqual(refer?.args["p_program"]?.string, "section_504")
        XCTAssertEqual(StudentRecordsScreens.ProgramsScreen(json: json(#"{"allowed": true, "sees_cases": false}"#)).nextWords,
                       "Refer a student when you see a need. You won't see the case afterwards unless you are put on it.")
        let acc = StudentRecordsScreens.accommodations(json(#"{"allowed": true, "students": [{"student": "Lopez, Mia", "class": "Grade 3 Math", "accommodations": [{"text": "Preferential seating", "applies_to": "All classes"}]}]}"#))
        XCTAssertEqual(acc.first?.items, ["Preferential seating · All classes"])
    }

    // MARK: Data protection

    func testDataProtectionKeepsExportsOnTheWebsiteAndConfirmsAccessOnThePhone() {
        let d = StudentRecordsScreens.ProtectionScreen(json: json(#"""
        {"allowed": true, "manager": true, "can_export": true, "can_approve": true,
         "fields": [{"tbl": "students", "col": "birth_date", "label": "Date of birth", "class": "restricted", "mask": "year"}],
         "kinds": [{"kind": "contacts", "label": "Contact list", "classes": ["directory"]}],
         "shares": [{"key": "transport_riders", "consumer": "transportation", "label": "Riders", "fields": ["first_name", "grade"], "classes": ["directory"], "enabled": true}],
         "exports": [{"id": "e1", "kind": "contacts", "purpose": "Field trip call list", "destination": "Printed", "count": 22, "classes": ["directory", "restricted"],
                      "status": "Waiting", "mine": false, "who": "Office", "at": "2026-12-21T14:00:00Z"}],
         "log": [{"at": "2026-12-21T14:05:00Z", "who": "Office", "student": "Mia Lopez", "action": "reveal", "field": "students.birth_date", "reason": "Trip form"}],
         "review": {"id": "rv1", "due": "2027-01-15", "items": [{"person": "p1", "name": "Pat Doe", "capability": "sis.reveal", "label": "Reveal a masked field", "confirmed": false}]}}
        """#))
        XCTAssertEqual(d.exports[0].what, "Contact list")
        XCTAssertEqual(d.exports[0].classes, ["Directory", "Restricted"])
        XCTAssertEqual(d.fields[0].maskWords, "Year only")
        XCTAssertEqual(d.log[0].actionWords, "Revealed")
        XCTAssertEqual(d.nextWords, "1 export waits for a second person, on the website. 1 permission waits to be confirmed in the access review, due Jan 15, 2027.")
        let confirm = call(StudentRecordsScreens.confirmAccessForm(reviewID: "rv1", d.reviewItems[0]), [:])
        XCTAssertEqual(confirm?.call, .confirm_sis_access)
        XCTAssertEqual(confirm?.args["p_capability"]?.string, "sis.reveal")
        XCTAssertEqual(call(StudentRecordsScreens.openReviewForm(), [:])?.call, .open_sis_access_review)
    }
}
