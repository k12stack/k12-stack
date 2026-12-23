import XCTest
@testable import K12StackCore

/// Attendance follow-up (0366) and discipline limits (0367) on the phone: the server's answers read as the website reads
/// them, each form's arguments, and that a letter nobody approved, or a confidential address, is never printed.
final class StudentFollowUpTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }
    private func call(_ form: StudentRecordsScreens.Form, _ values: [String: String]) -> StudentRecordsScreens.Step? {
        form.calls(values)?.first
    }

    func testTheListSaysWhoIsNextAndMarksWhatNobodyConfirmed() {
        let f = StudentRecordsScreens.FollowUpScreen(json: json(#"""
        {"allowed": true, "can_rules": false, "email_on": false, "in_force": 1,
         "list": [{"student": "s1", "name": "Walsh, Silas", "grade": "K", "unexcused": 5, "late": true, "next": "Notice", "next_on": "2026-12-17", "done": [],
                   "reached": [{"words": "4 unexcused absences in 30 days: notice", "step": "Notice", "on": "2026-12-16", "due": "2026-12-17", "answered_on": null}]}],
         "letters": [{"id": "l1", "title": "Attendance of Opal Morales", "student": "Opal Morales", "to": "Finn Morales", "status": "Draft", "by": "Ray Thompson"}], "packets": [{"id": "k1", "status": "Draft"}],
         "limits": [{"id": "m1", "words": "6 unexcused absences in 30 days: meeting", "source": "Law", "basis": "A section", "read_on": "2026-12-20", "status": "Not confirmed", "mine": false}],
         "templates": [], "students": [{"id": "s1", "name": "Walsh, Silas"}]}
        """#))
        XCTAssertTrue(f.allowed)
        XCTAssertEqual(f.nextWords, "1 student has a step past due.")
        XCTAssertEqual(f.list[0].nextWords, "Next: Notice, by Dec 17, 2026 (past due)")
        XCTAssertEqual(f.list[0].line, "Grade K · 5 unexcused absences · nothing done yet")
        XCTAssertEqual(f.letters[0].line, "Draft · Opal Morales · to Finn Morales · by Ray Thompson")
        XCTAssertEqual(f.packets[0].title, "Referral file")
        XCTAssertEqual(f.limits[0].statusWords, "Not in force. UNVERIFIED — LEGAL REVIEW REQUIRED")
        XCTAssertFalse(StudentRecordsScreens.FollowUpScreen(json: json(#"{"allowed": false}"#)).allowed)
        let none = StudentRecordsScreens.FollowUpScreen(json: json(#"{"allowed": true, "in_force": 0}"#))
        XCTAssertTrue(none.nextWords.contains("UNVERIFIED — LEGAL REVIEW REQUIRED"), "With no count in force the screen says why it is empty")
    }

    func testALimitFromTheLawNeedsCounselsAnswer() {
        let l = StudentRecordsScreens.Limit(json: json(#"{"id": "m1", "words": "w", "source": "Law", "basis": "b", "read_on": "2026-12-20", "status": "Not confirmed"}"#))!
        XCTAssertNil(call(StudentRecordsScreens.confirmLimitForm(l), [:]), "Counsel's answer is asked for")
        XCTAssertEqual(call(StudentRecordsScreens.confirmLimitForm(l), ["c": "Lee Counsel, Dec 20, letter file 4"])?.args["p_counsel"]?.string, "Lee Counsel, Dec 20, letter file 4")
        let own = StudentRecordsScreens.Limit(json: json(#"{"id": "m2", "words": "w", "source": "District policy", "basis": "b", "status": "Confirmed", "coming_out": true}"#))!
        XCTAssertEqual(own.statusWords, "In force. Someone asked to take it out")
        XCTAssertNotNil(StudentRecordsScreens.retireLimitForm(own).confirm, "Taking out one in force says that two people do it")
        XCTAssertEqual(call(StudentRecordsScreens.retireLimitForm(own), [:])?.args["p_decision"]?.string, "Retired")
    }

    func testEnteringALimitSendsTheWebsitesFields() {
        let form = StudentRecordsScreens.attendanceLimitForms(today: "2026-12-23")[0]
        let step = call(form, ["absences": "3", "within_days": "28", "step": "Notice", "due_days": "", "day_kind": "school", "source": "District policy", "basis": "Policy, page 2", "read_on": "2026-12-23"])
        XCTAssertEqual(step?.call, .save_student_limit)
        let p = step?.args["p"]
        XCTAssertEqual(p?["area"]?.string, "attendance")
        XCTAssertEqual(p?["kind"]?.string, "mark")
        XCTAssertEqual(p?["absences"]?.string, "3")
        XCTAssertNil(p?["day_kind"], "No days given, so nothing to count them in")
        let d = StudentRecordsScreens.LimitsScreen(json: json(#"{"allowed": true, "actions": [{"code": "A04", "label": "Out-of-school suspension"}], "behaviors": []}"#))
        let grades = StudentRecordsScreens.disciplineLimitForms(d, today: "2026-12-23")[1]
        let g = call(grades, ["label": "Youngest", "grades": "PK, K,1", "effect": "office", "office": "Principal", "a1": "A04", "source": "District policy", "basis": "Code", "read_on": "2026-12-23"])?.args["p"]
        XCTAssertEqual(g?["grades"], .array([.string("PK"), .string("K"), .string("1")]))
        XCTAssertEqual(g?["actions"], .array([.string("A04")]))
    }

    private let draft = #"""
    {"allowed": true, "id": "l1", "title": "Attendance of Opal Morales", "body": "Dear Finn Morales,", "status": "Draft", "parent": "Finn Morales", "district": "Demo ISD", "campus": "Riverbend", "address": "186 Demo Street",
     "unverified": true, "may_receive": true, "mine": false, "can_edit": true, "can_approve": true, "email_on": true, "drafted_by": "Ray Thompson"}
    """#

    func testALetterGoesOutOnlyOnceSomeoneApprovedIt() {
        let l = StudentRecordsScreens.Letter(json: json(draft))
        XCTAssertTrue(l.canApprove && l.isUnverified)
        XCTAssertFalse(l.canGoOut || l.canDeliver || l.canEmail)
        let ok = StudentRecordsScreens.Letter(json: json(draft.replacingOccurrences(of: #""Draft""#, with: #""Approved""#)))
        XCTAssertTrue(ok.canGoOut && ok.canDeliver && ok.canEmail)
        XCTAssertEqual(ok.printed, "Demo ISD\nRiverbend\n\nFinn Morales\n186 Demo Street\n\nAttendance of Opal Morales\n\nDear Finn Morales,")
        let step = call(StudentRecordsScreens.deliverLetterForm(ok, today: "2026-12-23"), ["h": "Certified mail", "o": "2026-12-23"])
        XCTAssertEqual(step?.call, .record_letter_delivery)
        XCTAssertEqual(step?.args["p_how"]?.string, "Certified mail")
    }

    func testAConfidentialAddressIsNeverPrintedAndACourtOrderStopsTheLetter() {
        let hidden = StudentRecordsScreens.Letter(json: json(#"{"allowed": true, "id": "l2", "title": "T", "body": "B", "status": "Approved", "parent": "Dan Sample", "may_receive": true, "address": null, "address_note": "This address is confidential by court order."}"#))
        XCTAssertNil(hidden.address)
        XCTAssertEqual(hidden.printed, "Dan Sample\n\nT\n\nB")
        let stopped = StudentRecordsScreens.Letter(json: json(#"{"allowed": true, "id": "l2", "title": "T", "body": "B", "status": "Approved", "parent": "Dan Sample", "may_receive": false, "email_on": true}"#))
        XCTAssertFalse(stopped.canGoOut || stopped.canDeliver || stopped.canEmail)
    }

    func testAReferralFileNamesWhatIsMissingAndSaysAPersonFilesIt() {
        let f = StudentRecordsScreens.ReferralFile(json: json(#"""
        {"allowed": true, "id": "k1", "status": "Draft", "warning": "K12 Stack does not file this.", "can_review": true, "mine": false, "prepared_by": "Ray Thompson",
         "content": {"student": "Abel Meyer", "grade": "3", "campus": "Riverbend", "as_of": "2026-12-23", "absences": ["2026-12-15", "2026-12-16"], "counts": [],
                     "steps": [{"kind": "Call", "on": "2026-12-14", "by": "Ray Thompson", "note": "Left a message."}], "letters": [], "papers": [{"limit": "p1", "label": "Attendance record", "dated": null, "kept_at": null}]}}
        """#))
        XCTAssertEqual(f.missing.map(\.label), ["Attendance record"])
        XCTAssertTrue(f.printed.contains("Unexcused absences this school year: 2") && f.printed.contains("Attendance record: Missing") && f.printed.contains("K12 Stack does not file this."))
        let step = call(StudentRecordsScreens.fileResultForm(f, today: "2026-12-23"), ["f": "no", "o": "2026-12-23", "n": "The plan is working."])
        XCTAssertEqual(step?.call, .record_packet_result)
        XCTAssertEqual(step?.args["p_filed"], .bool(false))
    }

    func testDecidingAnActionSendsThePapersALimitAsksFor() {
        let i = StudentRecordsScreens.IncidentDetail(json: json(#"""
        {"allowed": true, "id": "i1", "status": "Open", "mine": false, "students": [{"student": "s1", "name": "Willa Mensah", "role": "involved"}, {"student": "s2", "name": "Amara Santos", "role": "witness"}],
         "choices": [{"code": "A04", "label": "Out-of-school suspension", "removal": true}], "papers": [{"id": "p1", "label": "Conference with the student", "for": "Out-of-school suspension"}],
         "waiting": [{"id": "r1", "incident": "i1", "student": "Reid Pham", "action": "Out-of-school suspension", "days": 1, "starts_on": "2026-12-24", "why": "Limited.", "office": "Student Services", "status": "Waiting", "can_decide": true}],
         "due": [{"id": "d1", "incident": "i1", "student": "Willa Mensah", "label": "Conference with the parent", "due_on": null, "late": false}]}
        """#))
        XCTAssertEqual(i.choices.map(\.label), ["Out-of-school suspension (removal)"])
        XCTAssertEqual(i.waiting[0].asked, "Out-of-school suspension, 1 day from Dec 24, 2026")
        XCTAssertEqual(i.due[0].line, "Due when the school calendar reaches it")
        let form = StudentRecordsScreens.decideActionForm(i, today: "2026-12-23")
        XCTAssertEqual(form.fields.first?.kind, .choice([StudentRecordsScreens.Option("s1", "Willa Mensah")]), "An action is only for a student involved")
        let step = call(form, ["student": "s1", "action": "A04", "starts": "2026-12-23", "days": "2", "pd0": "2026-12-22", "pk0": "Front office"])
        XCTAssertEqual(step?.call, .assign_discipline_action)
        XCTAssertEqual(step?.args["p_days"], .number(2))
        XCTAssertEqual(step?.args["p_papers"], .array([.object(["limit": .string("p1"), "dated": .string("2026-12-22"), "kept_at": .string("Front office")])]))
        XCTAssertEqual(call(StudentRecordsScreens.answerRemovalForm(i.waiting[0]), ["a": "Refused", "n": "Use the lunch plan."])?.args["p_decision"]?.string, "Refused")
    }

    func testTheLimitsScreenSaysWhenNothingBoundsARemoval() {
        let d = StudentRecordsScreens.LimitsScreen(json: json(#"{"allowed": true, "bounded": false, "long_check": true, "watch_days": 5, "can_rules": false, "can_confirm": true}"#))
        XCTAssertTrue(d.canConfirm && !d.canRules)
        XCTAssertTrue(d.unboundedWords?.contains("more than 5 days") == true && d.unboundedWords?.contains("the district's choice, not the law") == true)
        XCTAssertNil(StudentRecordsScreens.LimitsScreen(json: json(#"{"allowed": true, "bounded": true}"#)).unboundedWords)
    }
}
