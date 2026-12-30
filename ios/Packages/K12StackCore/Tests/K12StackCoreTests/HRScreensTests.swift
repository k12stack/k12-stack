import XCTest
@testable import K12StackCore

/// The Human Resources screens on the phone (0290): each screen's answer read from the server, the forms' arguments
/// for the website's own functions, and that a pay change stays on the website.
final class HRScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    /// The one call a form makes with these answers.
    private func call(_ form: HRScreens.Form, _ values: [String: String]) -> HRScreens.Step? {
        form.calls(values)?.first
    }

    // MARK: Overview

    func testTheOverviewSaysWhoIsOnFirst() {
        let o = HRScreens.Overview(json: json(#"""
        {"allowed": true, "scope": "district", "employees": 22, "no_contract": 3, "positions": 32, "vacant": 5,
         "missing_credential": 2, "not_allowed": 1, "expiring": 7, "critical": 3, "expired": 3, "pay_rates_waiting": 2,
         "onboarding_open": 9, "leave_waiting": 1,
         "attention": [{"id": "c1", "name": "Elena Vasquez", "credential": "CPR", "expires": "2026-12-01", "days_left": -20, "status": "Expired"}],
         "calendars": [{"code": "187SEP", "name": "Teachers, 187 days", "school_year": "2026-2027", "contract_days": 187, "checks": 24, "next_pay": "2026-12-31"}]}
        """#))
        XCTAssertTrue(o.allowed)
        XCTAssertFalse(o.isMine)
        XCTAssertEqual(o.employees, 22)
        XCTAssertEqual(o.attention.first?.daysLeft, -20)
        XCTAssertEqual(o.calendars.first?.checks, 24)
        XCTAssertEqual(o.nextWords,
                       "1 leave request waits for a decision by the supervisor or HR. 3 credentials have expired: HR follows up with the employee. 1 teacher is missing a certificate the law requires (TEC 21.0032). 2 pay rates wait for approval on the website. 9 onboarding items are still open.")
    }

    func testARefusedOverviewSaysWhyAndNothingWaitingIsSaid() {
        let refused = HRScreens.Overview(json: json(#"{"allowed": false, "reason": "The Human Resources overview is for Human Resources staff and the cabinet."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "The Human Resources overview is for Human Resources staff and the cabinet.")
        let quiet = HRScreens.Overview(json: json(#"{"allowed": true, "scope": "mine"}"#))
        XCTAssertTrue(quiet.isMine)
        XCTAssertEqual(quiet.nextWords, "Nothing is waiting on Human Resources.")
    }

    // MARK: People

    private let people = #"""
    {"allowed": true, "can_edit": true, "contract_types": ["Probationary", "Term", "Continuing", "Non-Chapter 21", "At-will"],
     "people": [{"person": "p1", "name": "Ana Ruiz", "employee_id": "DEMO-1001", "position_code": "T-104", "position_title": "Teacher, Grade 4",
                 "campus": "Riverbend Elementary", "supervisor": "Renee Castillo", "hire_date": "2026-08-10", "status": "Active",
                 "contract_type": null, "cleared_on": "2026-07-30", "credentials_due": 1, "onboarding_open": 0,
                 "credentials": [{"credential": "CPR", "expires": "2027-01-04", "status": "Critical", "verified": false}],
                 "clearances": [{"kind": "Fingerprint (FAST)", "checked_on": "2026-07-30", "result": "Cleared"}], "registry": [],
                 "contracts": [], "pay": [{"id": "r1", "effective": "2026-08-10", "contract_amount": 58000, "check_amount": 2416.67, "checks": 24, "status": "Approved"}]}]}
    """#

    func testPeopleReadsEachRecordAndWhatNeedsAttention() {
        let p = HRScreens.PeopleScreen(json: json(people))
        XCTAssertTrue(p.canEdit)
        let e = p.people[0]
        XCTAssertEqual(e.positionWords, "Teacher, Grade 4 (T-104) · Riverbend Elementary")
        XCTAssertEqual(e.nextWords, "No contract is recorded. HR records it here. 1 credential is due within 90 days.")
        XCTAssertEqual(e.pay.first?.words, "$58,000.00 this year · $2,416.67 × 24")
        XCTAssertEqual(e.credentials.first?.status, "Critical")
    }

    func testRecordingAContractCallsTheWebsitesSaveContract() {
        let e = HRScreens.PeopleScreen(json: json(people)).people[0]
        let form = HRScreens.contractForm(e, types: ["Probationary", "Term"])
        XCTAssertNil(form.calls(["t": "Term"]), "A start date is required")
        let step = call(form, ["t": "Term", "s": "2026-08-10", "e": "2027-06-30"])
        XCTAssertEqual(step?.call, .save_contract)
        XCTAssertEqual(step?.args["p_person"]?.string, "p1")
        XCTAssertEqual(step?.args["p_type"]?.string, "Term")
        XCTAssertEqual(step?.args["p_ends"]?.string, "2027-06-30")
        XCTAssertEqual(step?.args["p_board_date"], .null)
    }

    // MARK: Positions

    private let positions = #"""
    {"allowed": true, "can_edit": true, "count": 2, "filled": 1, "vacant": 1, "missing_credential": 1,
     "positions": [{"id": "x1", "code": "T-104", "title": "Teacher, Grade 4", "status": "Filled", "campus": "Riverbend Elementary",
                    "credential": "Core subjects EC-6", "subject_area": "Mathematics", "grade_band": "K-5", "holder": "p1", "holder_name": "Ana Ruiz",
                    "holder_since": "2026-08-10", "missing_credential": true, "cert_status": "Not allowed", "cert_reason": "K-5 math"},
                   {"id": "x2", "code": "T-105", "title": "Teacher, Grade 5", "status": "Vacant", "missing_credential": false}],
     "subjects": ["Mathematics", "Other"], "grade_bands": ["K-5"], "exceptions": ["Commissioner waiver (TEC 7.056)"],
     "campuses": [{"value": "RBE", "label": "Riverbend Elementary"}], "accounts": [], "calendars": ["187SEP"],
     "credential_types": [{"value": "EC6", "label": "Core subjects EC-6"}], "people": [{"id": "p9", "name": "Sam Lee", "employee_id": "DEMO-1009"}]}
    """#

    func testPositionsSayWhoHoldsEachAndWhetherTheCertificateIsMissing() {
        let s = HRScreens.PositionsScreen(json: json(positions))
        XCTAssertEqual(s.positions[0].stateWords, "Missing certificate: not allowed")
        XCTAssertEqual(s.positions[0].tone, "bad")
        XCTAssertEqual(s.positions[0].heldWords, "Ana Ruiz, since Aug 10, 2026")
        XCTAssertTrue(s.positions[1].isVacant)
        XCTAssertEqual(s.positions[1].heldWords, "Vacant")
        XCTAssertEqual(s.people.first?.label, "Sam Lee · DEMO-1009")
    }

    func testHiringIntoAVacantPositionUsesTheWebsitesFunction() {
        let s = HRScreens.PositionsScreen(json: json(positions))
        let hire = HRScreens.hireForm(s)
        guard case let .choice(vacant)? = hire.fields.first(where: { $0.name == "c" })?.kind else { return XCTFail("No position choice") }
        XCTAssertEqual(vacant.map(\.value), ["T-105"], "Only vacant positions are offered")
        let step = call(hire, ["p": "p9", "c": "T-105", "s": "2027-01-04", "e": "Full time", "t": "Salaried", "x": "Exempt"])
        XCTAssertEqual(step?.call, .hire_employee)
        XCTAssertEqual(step?.args["p_position_code"]?.string, "T-105")
        XCTAssertNotNil(hire.confirm)
    }

    // MARK: People leaving (0350)

    private let leaving = #"""
    {"allowed": true, "can_act": true, "today": "2026-12-22", "ends_hour": 24, "reasons": ["Resignation", "Retirement", "Termination"],
     "leaving": [{"person": "p1", "name": "Ana Ruiz (demo)", "title": "Teacher", "notice_date": "2026-12-01", "last_day": "2027-01-12", "days_left": 21,
                  "access_ends_text": "at midnight on January 12, 2027", "reason": "Resignation", "flags": ["6 people report to them."]}],
     "paused": [{"person": "p2", "name": "Bo Diaz", "title": "Aide", "since": "2026-12-20T15:00:00+00:00", "reason": "Under review", "paused_by": "Pat Hill (demo)"}],
     "left": [{"person": "p3", "name": "Cy Webb", "title": "Coach", "last_day": "2026-11-01", "access_ended_text": "November 1, 2026", "how": "Before 0350", "reason": "Other"}]}
    """#

    func testPeopleLeavingSaysWhenAccessEndsAndWhatNobodyHasTakenOver() {
        let s = HRScreens.LeavingScreen(json: json(leaving))
        XCTAssertTrue(s.canAct)
        XCTAssertEqual(s.leaving.first?.name, "Ana Ruiz")
        XCTAssertEqual(s.leaving.first?.whenWords, "Last day Jan 12, 2027, in 21 days")
        XCTAssertEqual(s.leaving.first?.flags, ["6 people report to them."])
        XCTAssertEqual(s.paused.first?.pausedBy, "Pat Hill")
        XCTAssertEqual(s.left.first?.wasStillOn, true)
        XCTAssertEqual(s.lastDay(of: "p1"), "2027-01-12")
        XCTAssertNil(s.lastDay(of: "p9"))
        XCTAssertEqual(s.endsWords, "at midnight at the end of that day")
        XCTAssertEqual(HRScreens.LeavingScreen(json: json(#"{"allowed": true, "ends_hour": 17}"#)).endsWords, "at 5:00 PM that day")
        XCTAssertFalse(HRScreens.LeavingScreen(json: json(#"{"allowed": false, "reason": "No"}"#)).allowed)
    }

    func testTheLeaversChecklistIsTickedALineAtATime() throws {
        let s = HRScreens.LeavingScreen(json: json(#"""
        {"allowed": true, "can_act": true, "left": [{"person": "p9", "name": "Nina Cole (demo)", "access_ended_text": "December 15 at midnight", "how": "Last day",
          "checklist": {"id": "c1", "complete": false, "items": [{"item": "Return district records", "done": true, "done_by": "Hana Diaz (demo)"}, {"item": "Close accounts", "done": false}]}}]}
        """#))
        let list = try XCTUnwrap(s.left.first?.checklist)
        XCTAssertEqual(list.doneWords, "1 of 2 done")
        XCTAssertEqual(list.lines[0].more, "Done by Hana Diaz")
        let step = try XCTUnwrap(call(HRScreens.tickForm(list.lines[1], list, name: "Nina Cole"), [:]))
        XCTAssertEqual(step.call, .tick_departure_item)
        XCTAssertEqual(step.args["p_done"]?.bool, true)
        XCTAssertEqual(step.args["p_item"]?.number, 1)
    }

    func testLeavingEndingAndPausingUseTheWebsitesFunctions() throws {
        let s = HRScreens.LeavingScreen(json: json(leaving))
        let held = HRScreens.PositionsScreen(json: json(positions)).positions
        let notice = try XCTUnwrap(HRScreens.leavingForm(held[0], s))
        XCTAssertNotNil(notice.confirm, "Someone's last day is read back first")
        XCTAssertEqual(notice.fields.first(where: { $0.name == "d" })?.value, "2027-01-12", "The day on record is offered again")
        XCTAssertNil(notice.calls(["g": "2026-12-01", "r": "Resignation"]), "A last day is required")
        let step = call(notice, ["g": "2026-12-01", "d": "2027-01-15", "r": "Resignation"])
        XCTAssertEqual(step?.call, .record_departure_notice)
        XCTAssertEqual(step?.args["p_person"]?.string, "p1")
        XCTAssertEqual(step?.args["p_last_day"]?.string, "2027-01-15")
        XCTAssertNil(HRScreens.leavingForm(held[1], s), "A vacant position has nobody to leave it")

        let change = call(HRScreens.changeLastDayForm(s.leaving[0]), ["d": "2027-02-01"])
        XCTAssertEqual(change?.call, .change_last_day)
        XCTAssertEqual(call(HRScreens.stayingForm(s.leaving[0]), [:])?.call, .cancel_notice)
        XCTAssertEqual(call(HRScreens.resumeAccessForm(s.paused[0]), [:])?.args["p_person"]?.string, "p2")

        let now = HRScreens.endAccessNowForm(person: "p1", name: "Ana Ruiz", s)
        XCTAssertNotNil(now.confirm, "Signing someone out everywhere is read back first")
        XCTAssertEqual(call(now, ["r": "Termination"])?.call, .end_access_now)
        let pause = HRScreens.pauseAccessForm(person: "p1", name: "Ana Ruiz")
        XCTAssertNil(pause.calls([:]), "A pause needs its reason")
        XCTAssertEqual(call(pause, ["r": "Under review"])?.args["p_reason"]?.string, "Under review")
    }

    func testMyHRSaysTheLastDayUntilItComes() {
        let on = HRScreens.MyHR(hr: json(#"{"allowed": true, "employee": {"status": "Active", "last_day": "2027-01-12"}}"#), leave: nil, time: nil, relations: nil)
        XCTAssertEqual(on.lastDay, "2027-01-12")
        let gone = HRScreens.MyHR(hr: json(#"{"allowed": true, "employee": {"status": "Terminated", "last_day": "2026-11-01"}}"#), leave: nil, time: nil, relations: nil)
        XCTAssertNil(gone.lastDay)
    }

    func testThePositionsSubjectAndAPermitUseTheWebsitesFunctions() {
        let s = HRScreens.PositionsScreen(json: json(positions))
        let subject = call(HRScreens.subjectForm(s.positions[0], s), ["s": "Mathematics", "g": ""])
        XCTAssertEqual(subject?.call, .set_position_subject)
        XCTAssertEqual(subject?.args["p_grade_band"], .null)
        let permit = call(HRScreens.exceptionForm(s.positions[0], s), ["x": "Commissioner waiver (TEC 7.056)", "u": "2027-06-30"])
        XCTAssertEqual(permit?.call, .record_cert_exception)
        XCTAssertEqual(permit?.args["p_position_code"]?.string, "T-104")
    }

    // MARK: Hiring

    func testHiringReadsPostingsApplicantsAndDescriptions() {
        let h = HRScreens.HiringScreen(json: json(#"""
        {"allowed": true, "can_approve": true, "open_postings": 3, "new_applications": 2, "affidavits_to_review": 1,
         "postings": [{"id": "j1", "job_no": "J-2026-0001", "title": "Teacher, Grade 5", "status": "Open", "visibility": "Both", "applicants": 4,
                       "hiring_manager": "Renee Castillo", "closes_on": null}],
         "applicants": [{"id": "a1", "app_no": "A-1", "name": "Jordan Park", "job": "Teacher, Grade 5", "status": "Manager review", "internal": true,
                         "meets_minimum": false, "knockout": false}],
         "job_descriptions": [{"id": "d1", "code": "TCH", "title": "Teacher", "version": 2, "status": "Draft", "positions": 3}]}
        """#))
        XCTAssertEqual(h.affidavitsToReview, 1)
        XCTAssertEqual(h.postings[0].whoMayApply, "Employees and public")
        XCTAssertEqual(h.postings[0].closesWords, "Open until filled")
        XCTAssertEqual(h.applicants[0].flagWords, "Employee · Below minimum")
        XCTAssertEqual(h.applicants[0].nextWords, "The hiring manager reviews it next.")
        let approve = HRScreens.approveDescriptionForm(h.jobDescriptions[0])
        XCTAssertNotNil(approve.confirm)
        XCTAssertEqual(call(approve, [:])?.call, .approve_job_description)
        XCTAssertEqual(call(approve, [:])?.args["p_id"]?.string, "d1")
    }

    // MARK: Credentials and clearances

    func testCredentialsTabsAndChanges() {
        let s = HRScreens.CredentialsScreen(json: json(#"""
        {"allowed": true, "can_edit": true, "kinds": ["Certificate", "Training"],
         "credentials": [{"id": "c1", "person": "p1", "name": "Ana Ruiz", "credential": "CPR", "expires": "2027-01-04", "days_left": 14, "status": "Critical", "verified": false},
                         {"id": "c2", "person": "p2", "name": "Sam Lee", "credential": "Teaching certificate", "expires": null, "status": "No expiration", "verified": true}],
         "types": [{"id": "CPR", "name": "CPR", "kind": "Training", "renew_years": 2, "basis": "District policy", "sbec": false, "active": true},
                   {"id": "SBEC-CLASS", "name": "Classroom teacher", "kind": "Certificate", "sbec": true, "active": true}],
         "people": [{"id": "p1", "name": "Ana Ruiz"}]}
        """#))
        XCTAssertEqual(s.shown("Needs attention").map(\.id), ["c1"])
        XCTAssertEqual(s.shown("Not verified").map(\.id), ["c1"])
        XCTAssertEqual(s.shown("All").count, 2)
        XCTAssertEqual(s.credentials[0].expiresWords, "Expires Jan 4, 2027 (14 days)")
        XCTAssertEqual(s.credentials[1].expiresWords, "Does not expire")
        XCTAssertEqual(call(HRScreens.verifyForm(s.credentials[0]), [:])?.call, .verify_credential)
        let sbec = call(HRScreens.sbecForm(s.types[1]), [:])
        XCTAssertEqual(sbec?.call, .mark_sbec_certificate)
        XCTAssertEqual(sbec?.args["p_sbec"], .bool(false), "A certificate marked SBEC is unmarked")
        let add = call(HRScreens.addCredentialForm(s), ["p": "p1", "t": "CPR", "x": "2028-01-04", "h": "2.5"])
        XCTAssertEqual(add?.call, .save_credential)
        XCTAssertEqual(add?.args["p_cpe_hours"], .number(2.5))
        let type = call(HRScreens.addCredentialTypeForm(s), ["id": "first-aid", "n": "First aid", "k": "Training", "b": "District policy", "r": "3"])
        XCTAssertEqual(type?.call, .save_credential_type)
        XCTAssertEqual(type?.args["p_id"]?.string, "FIRST-AID")
        XCTAssertEqual(type?.args["p_renew_years"], .number(3))
    }

    func testClearancesRecordThroughTheWebsitesFunctions() {
        let s = HRScreens.ClearancesScreen(json: json(#"""
        {"allowed": true, "can_edit": true, "checks": [{"id": "b1", "name": "Ana Ruiz", "kind": "Fingerprint (FAST)", "checked_on": "2026-07-30", "result": "Cleared"}],
         "registry": [{"id": "g1", "name": "Ana Ruiz", "checked_on": "2026-07-29", "result": "Listed"}], "people": [{"id": "p1", "name": "Ana Ruiz"}]}
        """#))
        XCTAssertTrue(s.checks[0].good)
        XCTAssertFalse(s.registry[0].good)
        let reg = call(HRScreens.registryForm(s), ["p": "p1", "d": "2026-12-21", "r": "Not listed"])
        XCTAssertEqual(reg?.call, .record_registry_check)
        let bg = call(HRScreens.clearanceForm(s), ["p": "p1", "d": "2026-12-21", "r": "Cleared", "k": "Fingerprint (FAST)"])
        XCTAssertEqual(bg?.call, .record_background_check)
        XCTAssertEqual(bg?.args["p_kind"]?.string, "Fingerprint (FAST)")
    }

    // MARK: Calendars and pay rates (to read)

    func testCalendarsReadTheirPaydaysAndMonths() {
        let s = HRScreens.CalendarsScreen(json: json(#"""
        {"allowed": true, "calendars": [{"id": "k1", "code": "187SEP", "name": "Teachers", "school_year": "2026-2027", "first_day": "2026-08-10",
          "last_day": "2027-05-27", "contract_days": 187, "checks": 24, "pay_dates": ["2026-09-15", "2026-09-30"],
          "months": [{"month": "2026-08", "workdays": 16}]}]}
        """#))
        let c = s.calendars[0]
        XCTAssertEqual(c.spanWords, "Aug 10, 2026 to May 27, 2027")
        XCTAssertEqual(c.payDates.count, 2)
        XCTAssertEqual(HRScreens.monthWords(c.months[0].month), "August 2026")
        XCTAssertTrue(HRScreens.calendarOnWebsite.contains("website"))
    }

    func testPayRatesAreShownOnlyAndExplained() {
        let s = HRScreens.PayRatesScreen(json: json(#"""
        {"allowed": true, "waiting": 1, "approved": 1,
         "rates": [{"id": "r1", "name": "Ana Ruiz", "basis": "Teacher pay scale, step 5", "calendar": "187SEP", "effective": "2026-10-01", "pay_type": "Salaried",
                    "annual_rate": 58000, "days_paid": 150, "contract_days": 187, "contract_amount": 46524.06, "check_amount": 2326.20, "checks": 20,
                    "first_check": "2026-10-15", "status": "Pending"},
                   {"id": "r2", "name": "Sam Lee", "pay_type": "Hourly", "hourly_rate": 16.5, "days_paid": 187, "contract_days": 187, "status": "Approved"}]}
        """#))
        XCTAssertEqual(s.shown("Waiting for approval").map(\.id), ["r1"])
        XCTAssertEqual(s.rates[0].rateWords, "$58,000 a year")
        XCTAssertEqual(s.rates[1].rateWords, "$16.50 an hour")
        XCTAssertTrue(s.rates[0].midYear)
        XCTAssertEqual(s.rates[0].checkWords, "$2,326.20 × 20 checks, first Oct 15, 2026")
        XCTAssertEqual(HRScreens.payExplainerArgs("r1")["p_id"]?.string, "r1")
        XCTAssertEqual(HRScreens.explained(json(#"{"allowed": true, "lines": ["You are paid $16.50 an hour."]}"#)), ["You are paid $16.50 an hour."])
        XCTAssertEqual(HRScreens.explained(json(#"{"allowed": false, "reason": "Not yours."}"#)), ["Not yours."])
        XCTAssertTrue(HRScreens.payOnWebsite.contains("website"))
    }

    // MARK: Leave

    private let leave = #"""
    {"allowed": true, "can_edit": true, "today": "2026-12-21", "waiting": 1, "out_today": 0, "days_used": 3, "docked": 132, "docked_count": 1,
     "absences": [{"id": "a1", "person": "p1", "name": "Ana Ruiz", "leave_type": "LSL", "leave_name": "Local sick leave", "counts": "workdays",
                   "starts": "2026-12-18", "ends": "2026-12-18", "workdays": 1, "charged": {"LSL": 1}, "unpaid_days": 0, "dock_amount": 0, "status": "Requested"},
                  {"id": "a2", "person": "p2", "name": "Sam Lee", "leave_type": "FML", "leave_name": "Family and medical leave", "counts": "workweeks",
                   "starts": "2026-12-01", "ends": "2026-12-12", "workdays": 10, "charged": {}, "unpaid_days": 1, "dock_amount": 132, "status": "Approved",
                   "fml_eligible": true, "fml_basis": ["12 months of service."], "fml_notice_due": "2026-12-08", "fml_notice_sent": null}],
     "balances": [{"person": "p1", "name": "Ana Ruiz", "leave_type": "LSL", "leave_name": "Local sick leave", "added": 5, "used": 1, "balance": 4}],
     "types": [{"id": "LSL", "name": "Local sick leave", "counts": "workdays", "balance": true, "paid": false, "active": true},
               {"id": "FML", "name": "Family and medical leave", "counts": "workweeks", "balance": false, "protects_job": true, "limit_amount": 12,
                "limit_period": "rolling_12_months", "active": true}],
     "school_years": ["2026-2027"], "people": [{"id": "p1", "name": "Ana Ruiz"}]}
    """#

    func testLeaveReadsAbsencesWithWhatTheyCost() {
        let s = HRScreens.LeaveScreen(json: json(leave))
        XCTAssertEqual(s.shown("Waiting for a decision").map(\.id), ["a1"])
        let a = s.absences[0]
        XCTAssertEqual(a.whenWords, "Dec 18, 2026")
        XCTAssertEqual(a.countWords, "1 day")
        XCTAssertEqual(a.chargedWords, "LSL 1")
        XCTAssertNil(a.dockWords)
        let f = s.absences[1]
        XCTAssertEqual(f.dockWords, "1 day past every balance: payroll docks $132.00.")
        XCTAssertEqual(f.fmlaWords, "Eligible. Eligibility notice due Dec 8, 2026.")
        XCTAssertEqual(f.fmlaNoticeNext, "Eligibility")
        XCTAssertEqual(s.types[1].limitWords, "12 workweeks in 12 months")
        XCTAssertEqual(s.balances[0].balance, 4)
    }

    func testLeaveDecisionsUseTheWebsitesFunctions() {
        let s = HRScreens.LeaveScreen(json: json(leave))
        let a = s.absences[0]
        let approve = HRScreens.approveAbsenceForm(a)
        XCTAssertNotNil(approve.confirm)
        XCTAssertEqual(call(approve, [:])?.call, .approve_absence)
        XCTAssertEqual(HRScreens.absenceApproved(json(#"{"dock_amount": 132, "unpaid_days": 1}"#)), "Approved. 1 day unpaid: payroll will dock $132.00.")
        XCTAssertEqual(HRScreens.absenceApproved(json(#"{"dock_amount": 0}"#)), "Approved. Payroll was told.")
        XCTAssertNil(HRScreens.denyAbsenceForm(a).calls([:]), "A denial needs a reason the employee sees")
        XCTAssertEqual(call(HRScreens.denyAbsenceForm(a), ["n": "Coverage"])?.call, .deny_absence)
        XCTAssertEqual(call(HRScreens.cancelAbsenceForm(s.absences[1]), ["n": "Came in"])?.call, .withdraw_absence)
        let notice = HRScreens.fmlaNoticeForm(s.absences[1], today: s.today)
        let step = notice.flatMap { call($0, ["e": "Yes", "d": "2026-12-03"]) }
        XCTAssertEqual(step?.call, .record_fmla_notice)
        XCTAssertEqual(step?.args["p_kind"]?.string, "Eligibility")
        XCTAssertEqual(step?.args["p_eligible"], .bool(true))
        XCTAssertNil(HRScreens.fmlaNoticeForm(a, today: s.today), "Only family and medical leave has notices")
    }

    func testRecordingRequestingGrantingAndAdjustingLeave() {
        let s = HRScreens.LeaveScreen(json: json(leave))
        let record = call(HRScreens.requestAbsenceForm(types: s.types, people: s.people, me: nil), ["p": "p1", "t": "LSL", "s": "2027-01-05", "h": "0.5"])
        XCTAssertEqual(record?.call, .request_absence)
        XCTAssertEqual(record?.args["p_person"]?.string, "p1")
        XCTAssertEqual(record?.args["p_partial_days"], .number(0.5))
        XCTAssertEqual(record?.args["p_ends"], .null)
        let mine = HRScreens.requestAbsenceForm(types: s.types, people: [], me: "me1")
        XCTAssertFalse(mine.fields.contains { $0.name == "p" }, "Asking for yourself names nobody else")
        XCTAssertEqual(call(mine, ["t": "LSL", "s": "2027-01-05"])?.args["p_person"]?.string, "me1")
        XCTAssertEqual(HRScreens.absenceRequested(json(#"{"workdays": 2, "unpaid_days": 0}"#)), "Sent: 2 days, covered by leave.")
        let grant = call(HRScreens.grantLeaveForm(years: s.schoolYears), ["y": "2026-2027"])
        XCTAssertEqual(grant?.call, .grant_annual_leave)
        let adjust = call(HRScreens.adjustLeaveForm(types: s.types, people: s.people), ["p": "p1", "t": "LSL", "k": "Adjustment", "d": "-1.5", "n": "Entered twice"])
        XCTAssertEqual(adjust?.call, .adjust_leave)
        XCTAssertEqual(adjust?.args["p_days"], .number(-1.5))
        XCTAssertNil(HRScreens.adjustLeaveForm(types: s.types, people: s.people).calls(["p": "p1", "t": "LSL", "k": "Adjustment", "d": "a lot", "n": "x"]))
    }

    // MARK: Substitutes

    func testSubstitutesReadHrSubsAndSaveThroughSaveSubstitute() {
        let s = HRScreens.SubsScreen(json: json(#"""
        {"allowed": true, "fill_rate": {"jobs": 12, "filled": 11},
         "subs": [{"id": "s1", "name": "Ana Delgado (synthetic)", "email": "sub8@demo.k12stack.org", "phone": "281-555-0118", "kinds": ["Cafeteria", "Office"],
                   "certified": false, "cleared_on": null, "status": "Active", "jobs_this_year": 3, "booked": 2, "sms_ok": true}]}
        """#))
        XCTAssertEqual(s.fillRate, 92)
        XCTAssertEqual(s.bookedAhead, 2)
        XCTAssertEqual(s.subs[0].name, "Ana Delgado")
        XCTAssertEqual(s.subs[0].tone, "warn", "An active sub with no clearance on file stands out")
        let form = HRScreens.subForm(s.subs[0])
        let step = call(form, SafetyScreens.values(form.fields))
        XCTAssertEqual(step?.call, .save_substitute)
        XCTAssertEqual(step?.args["p_kinds"], .array([.string("Cafeteria"), .string("Office")]))
        XCTAssertEqual(step?.args["p_certified"], .bool(false))
    }

    func testASubstituteWithoutAClearanceSaysNoOffersYet() {
        let s = HRScreens.SubsScreen(json: json(#"""
        {"allowed": true, "subs": [{"id": "s1", "name": "Sue Bell", "kinds": ["Teacher"], "status": "Active", "hold": "No cleared fingerprint check is on file."}]}
        """#))
        XCTAssertEqual(s.subs[0].tone, "bad")
        XCTAssertTrue(s.subs[0].moreWords.hasPrefix("No offers yet. No cleared fingerprint check is on file."))
        XCTAssertEqual(HRScreens.subForm(nil).done(json(#"{"allowed": true, "note": "Saved, but no job is offered yet."}"#)), "Saved, but no job is offered yet.")
        XCTAssertEqual(HRScreens.subForm(nil).done(json(#"{"allowed": true}"#)), "Saved.")
    }

    func testACourseSaysWhoHasNotStarted() {
        let reply = json(#"{"allowed": true, "not_started": 1, "people": [{"person": "p1", "name": "Otto Other", "title": "Custodian", "status": "Not started", "tries": 0}]}"#)
        XCTAssertEqual(StaffCourses.notStartedWords(reply), "1 person still has to start it.")
        XCTAssertEqual(StaffCourses.takers(reply)[0].detail, "Custodian")
        XCTAssertEqual(StaffCourses.takers(reply)[0].tone, "")
    }

    // MARK: Time and kiosk

    private let time = #"""
    {"allowed": true, "can_edit": true, "on_clock": 1, "waiting": 1, "needs_fix": 1, "overtime_waiting": 0.08, "kiosks": 2,
     "timesheets": [{"id": "t1", "person": "p1", "name": "Ana Ruiz", "week_start": "2026-12-06", "week_end": "2026-12-12", "ended": true, "status": "Open",
                     "hours": 40.08, "regular_hours": 40, "overtime_hours": 0.08, "problems": 0, "exceptions": []},
                    {"id": "t2", "person": "p1", "name": "Ana Ruiz", "week_start": "2026-12-13", "week_end": "2026-12-19", "ended": true, "status": "Open",
                     "hours": 32.13, "problems": 1, "exceptions": ["Clock-in on Thu Dec 17 at 7:29 AM has no clock-out."]}],
     "punches": [{"id": "u1", "person": "p1", "name": "Ana Ruiz", "punched_at": "2026-12-17T13:29:00+00:00", "kind": "In", "source": "Kiosk", "clock": "Front office"}],
     "clocks": [{"id": "k1", "name": "Front office (demo)", "campus": "Riverbend Elementary", "active": true}],
     "campuses": [{"value": "RBE", "label": "Riverbend Elementary"}], "people": [{"id": "p1", "name": "Ana Ruiz"}]}
    """#

    func testTimeSortsWeeksAndApprovesThroughTheWebsitesFunctions() {
        let s = HRScreens.TimeScreen(json: json(time))
        XCTAssertEqual(s.shown("Waiting for approval").map(\.id), ["t1"])
        XCTAssertEqual(s.shown("Needs a fix").map(\.id), ["t2"])
        XCTAssertEqual(s.timesheets[0].hoursWords, "40.08 hours · 0.08 overtime")
        XCTAssertEqual(call(HRScreens.approveWeekForm(s.timesheets[0]), [:])?.call, .approve_timesheet)
        XCTAssertEqual(HRScreens.weekApproved(json(#"{"regular_hours": 40, "overtime_hours": 0.08}"#)),
                       "Approved: 40 regular and 0.08 overtime hours. Payroll was told.")
        XCTAssertEqual(call(HRScreens.returnWeekForm(s.timesheets[0]), ["n": "Fix Thursday"])?.call, .return_timesheet)
        XCTAssertEqual(call(HRScreens.reopenWeekForm(s.timesheets[0]), ["n": "Wrong day"])?.args["p_reason"]?.string, "Wrong day")
        XCTAssertEqual(call(HRScreens.voidPunchForm(s.punches[0]), ["n": "Duplicate"])?.call, .void_punch)
        XCTAssertEqual(call(HRScreens.retireClockForm(s.clocks[0]), [:])?.call, .retire_time_clock)
        XCTAssertEqual(call(HRScreens.registerClockForm(campuses: s.campuses), ["n": "Gym door", "c": "RBE"])?.call, .register_time_clock)
        XCTAssertEqual(HRScreens.registerClockForm(campuses: s.campuses).done(json(#"{"key": "K-123"}"#)),
                       "Registered. Enter this key on the kiosk once; it is shown only now: K-123")
    }

    func testAMissingPunchIsSentAsAMomentInThePhonesTimeZone() {
        let s = HRScreens.TimeScreen(json: json(time))
        XCTAssertEqual(HRScreens.moment(day: "2026-12-17", time: "15:30", in: TimeZone(identifier: "UTC")!), "2026-12-17T15:30:00Z")
        let form = HRScreens.addPunchForm(people: s.people, person: "p1", today: "2026-12-21")
        XCTAssertEqual(form.fields.first { $0.name == "p" }?.value, "p1")
        let step = call(form, ["p": "p1", "k": "Out", "d": "2026-12-17", "t": "15:30", "r": "Forgot to clock out"])
        XCTAssertEqual(step?.call, .correct_punch)
        XCTAssertNotNil(step?.args["p_at"]?.string)
    }

    func testTheKioskScreenReadsItsKiosks() {
        let k = HRScreens.KioskScreen(json: json(#"{"allowed": true, "clocks": [{"id": "k1", "name": "Front office (demo)", "demo_hint": "Demo: the key is shown on the website."}]}"#))
        XCTAssertNotNil(k.clocks.first?.demoHint)
    }

    // MARK: Relations

    private let relations = #"""
    {"allowed": true, "can_act": true, "reports_due": 1, "reports_overdue": 0,
     "cases": [{"id": "e1", "case_no": "ER-2026-0001", "kind": "Investigation", "person": "p1", "name": "Ana Ruiz", "title": "Texts to a student",
                "status": "New", "opened_on": "2026-12-20", "allegation": "Educator misconduct", "involves_student": true,
                "report_track": "48 hours", "report_to": "SBEC", "report_due_at": "2026-12-22T18:00:00+00:00", "reported_at": null, "report_overdue": false,
                "notes": [{"kind": "Note", "body": "Opened.", "at": "2026-12-20T18:00:00+00:00", "by": "Demo HR Director", "visible_to_employee": false}]},
               {"id": "e2", "case_no": "ER-2026-0004", "kind": "Discipline", "person": "p2", "name": "Sam Lee", "title": "Two absences",
                "status": "Issued", "step": 1, "step_name": "Documented verbal warning", "category": "Attendance", "notes": []},
               {"id": "e3", "case_no": "ER-2026-0009", "kind": "Grievance", "person": "p2", "name": "Sam Lee", "title": "Duty schedule",
                "status": "Level One", "level": 1, "due": "2027-01-04", "notes": []}],
     "people": [{"id": "p9", "name": "Pat Investigator"}]}
    """#

    func testRelationsReadEachCaseAndWhoHasItNext() {
        let s = HRScreens.RelationsScreen(json: json(relations))
        XCTAssertEqual(s.shown("Investigations").map(\.id), ["e1"])
        XCTAssertEqual(s.shown("Discipline").map(\.id), ["e2"])
        let inv = s.cases[0]
        XCTAssertEqual(inv.whatWords, "Educator misconduct. A student is involved (not named here).")
        XCTAssertTrue(inv.nextWords.hasPrefix("Report to SBEC by"))
        XCTAssertTrue(inv.nextWords.hasSuffix("The superintendent files it."))
        XCTAssertEqual(s.cases[1].whatWords, "1. Documented verbal warning (Attendance)")
        XCTAssertEqual(s.cases[1].nextWords, "Waiting for the employee to acknowledge it.")
        XCTAssertEqual(s.cases[2].nextWords, "Level 1 decides in writing by Jan 4, 2027 (DGBA(LOCAL)).")
        XCTAssertEqual(inv.notes.first?.metaWords, "Dec 20, 2026 · Demo HR Director")
    }

    func testEachCaseOffersTheWebsitesOwnChanges() {
        let s = HRScreens.RelationsScreen(json: json(relations))
        let inv = HRScreens.caseForms(s.cases[0], people: s.people)
        XCTAssertEqual(inv.map(\.title), ["Record the filing", "Assign an investigator", "Add a note, interview or evidence"],
                       "A 48-hour report already started offers no second one")
        XCTAssertEqual(call(inv[0], ["n": "TEA confirmation 1234"])?.call, .record_misconduct_report)
        XCTAssertEqual(call(inv[1], ["i": "p9"])?.call, .assign_investigation)
        XCTAssertFalse(inv[2].fields.contains { $0.name == "v" }, "Nothing in an investigation is shown to the employee")
        let disc = HRScreens.caseForms(s.cases[1], people: s.people)
        XCTAssertEqual(disc.map(\.title), ["Rescind this action", "Add a note, interview or evidence"])
        let rescind = call(disc[0], ["n": "Entered by mistake"])
        XCTAssertEqual(rescind?.call, .resolve_discipline)
        XCTAssertEqual(rescind?.args["p_outcome"]?.string, "Rescinded")
        let note = call(disc[1], ["k": "Note", "b": "Talked it through.", "v": "Yes"])
        XCTAssertEqual(note?.args["p_visible_to_employee"], .bool(true))
        let gr = HRScreens.caseForms(s.cases[2], people: s.people)
        XCTAssertEqual(call(gr[0], ["o": "Denied", "d": "The schedule rotates."])?.call, .decide_grievance)
    }

    func testOpeningCasesUsesTheWebsitesFunctions() {
        let people = [HRScreens.Option("p1", "Ana Ruiz")]
        let disc = call(HRScreens.issueDisciplineForm(people: people), ["p": "p1", "c": "Attendance", "s": "2", "t": "Late", "d": "Late three times", "x": "On time"])
        XCTAssertEqual(disc?.call, .issue_discipline)
        XCTAssertEqual(disc?.args["p_step"], .number(2))
        let inv = call(HRScreens.openInvestigationForm(people: people),
                       ["p": "p1", "a": "Other", "t": "Report", "s": "What was said", "k": "No", "h": "No", "w": "2026-12-20T18:00:00Z"])
        XCTAssertEqual(inv?.call, .open_investigation)
        XCTAssertEqual(inv?.args["p_aware_at"], .null, "The 48-hour clock starts only with evidence of harm")
        let mine = call(HRScreens.grievanceForm(people: nil), ["e": "2026-12-18", "t": "Duty", "s": "Every day", "r": "Rotate it"])
        XCTAssertEqual(mine?.call, .file_grievance)
        XCTAssertNil(mine?.args["p_person"], "Filing your own names nobody else")
        let theirs = call(HRScreens.accommodationForm(people: people), ["p": "p1", "b": "Religious practice", "r": "Prayer time"])
        XCTAssertEqual(theirs?.args["p_person"]?.string, "p1")
    }

    // MARK: Onboarding and My HR

    func testOnboardingMarksOnlyHRsOwnItems() {
        let s = HRScreens.OnboardingScreen(json: json(#"""
        {"allowed": true, "can_edit": true, "people": [{"person": "p1", "name": "Elena Vasquez", "done": 1, "total": 3, "items": [
          {"id": "o1", "label": "Fingerprint clearance", "owner": "hr", "item_key": "clearance", "closes_itself": true, "done_at": null},
          {"id": "o2", "label": "Badge photo", "owner": "hr", "item_key": "badge", "closes_itself": false, "done_at": null},
          {"id": "o3", "label": "Direct deposit form", "owner": "employee", "item_key": "deposit", "closes_itself": false, "done_at": null},
          {"id": "o4", "label": "Form I-9, section 2", "owner": "hr", "item_key": "i9_2", "closes_itself": true, "paper": "i9_2", "done_at": null}]}]}
        """#))
        let items = s.people[0].items
        XCTAssertEqual(items.filter(\.hrMarks).map(\.id), ["o2"])
        XCTAssertEqual(items.map(\.openWords), ["Closes itself when HR records it", "Open", "Open", "Closes itself when it is signed"])
        XCTAssertEqual(call(HRScreens.completeItemForm(items[1]), [:])?.call, .complete_onboarding_item)
    }

    func testMyHRReadsTheWebsitesOwnAnswers() {
        let m = HRScreens.MyHR(
            hr: json(#"""
            {"allowed": true, "person": {"id": "me1", "name": "Demo Instructional Aide", "employee_id": "DEMO-0019"}, "position": {"title": "Instructional Aide"},
             "supervisor": "Renee Castillo", "calendar": {"code": "187SEP", "next_pay": "2026-12-31", "days_worked": 89, "contract_days": 187,
             "pay_dates": ["2026-12-15", "2026-12-31", "2027-01-15"]}, "pay": {"numbers": {"check_amount": 1028.5}, "lines": ["You are paid $16.50 an hour."]},
             "onboarding": [{"id": "o3", "label": "Direct deposit form", "owner": "employee", "done": false}], "credentials": []}
            """#),
            leave: json(#"""
            {"balances": [{"id": "LSL", "name": "Local sick leave", "balance": 4, "used_this_year": 1, "granted_this_year": 5, "counts": "workdays"}],
             "other_leave": [{"id": "FML", "name": "Family and medical leave", "remaining": 12, "counts": "workweeks"}],
             "absences": [{"id": "a1", "leave_type": "LSL", "starts": "2027-01-05", "ends": "2027-01-05", "workdays": 1, "dock_amount": 0, "status": "Requested"}]}
            """#),
            time: json(#"""
            {"tracked": true, "web_punch": true, "has_pin": true, "week": {"on_clock": false, "hours": 0},
             "timesheets": [{"id": "t2", "week_start": "2026-12-06", "hours": 32.13, "status": "Open", "exceptions": []},
                            {"id": "t3", "week_start": "2026-12-20", "hours": 0, "status": "Open", "exceptions": []}]}
            """#),
            relations: json(#"{"cases": [{"id": "e2", "case_no": "ER-2026-0004", "kind": "Discipline", "title": "Two absences", "status": "Issued", "step_name": "Documented verbal warning", "category": "Attendance", "acknowledged_at": null, "notes": []}]}"#))
        XCTAssertTrue(m.allowed)
        XCTAssertEqual(m.me, "me1")
        XCTAssertEqual(m.headWords, "Demo Instructional Aide · Instructional Aide · reports to Renee Castillo")
        XCTAssertEqual(m.nextPaydays(today: "2026-12-21"), ["2026-12-31", "2027-01-15"])
        XCTAssertEqual(m.otherLeave, ["Family and medical leave: 12 workweeks left"])
        XCTAssertEqual(m.leaveName("LSL"), "Local sick leave")
        XCTAssertTrue(m.canSign(m.weeks[0], today: "2026-12-21"))
        XCTAssertFalse(m.canSign(m.weeks[1], today: "2026-12-21"), "This week isn't over")
        XCTAssertEqual(m.nextWords(today: "2026-12-21"),
                       "1 onboarding item is yours to finish. 1 notice waits for you to acknowledge. 1 week waits for you to sign. 1 leave request is with your supervisor.")
        XCTAssertEqual(call(HRScreens.signWeekForm(m.weeks[0]), [:])?.args["p_week"]?.string, "2026-12-06")
        XCTAssertEqual(call(HRScreens.acknowledgeForm(m.cases[0]), [:])?.call, .acknowledge_discipline)
        XCTAssertEqual(call(HRScreens.withdrawMyLeaveForm(m.absences[0], name: "Local sick leave"), [:])?.call, .withdraw_absence)
        XCTAssertNil(HRScreens.pinArgs("12"))
        XCTAssertEqual(HRScreens.pinArgs("2580")?["p_pin"]?.string, "2580")
    }

    func testMyHRWithoutLeaveOrTimeSetUpStillOpens() {
        let m = HRScreens.MyHR(hr: json(#"{"allowed": true, "person": {"id": "me1", "name": "Demo Teacher"}}"#), leave: nil, time: nil, relations: nil)
        XCTAssertTrue(m.allowed)
        XCTAssertFalse(m.tracked)
        XCTAssertEqual(m.nextWords(today: "2026-12-21"), "Nothing is waiting on you.")
    }

    // MARK: Jobs and My hiring

    func testJobsAndMyHiringRead() {
        let jobs = HRScreens.jobs(json(#"[{"job_no": "J-2026-0005", "title": "Custodian (evening shift)", "category": "Auxiliary", "campus": "Founders High", "employment_type": "Full time", "pay": "$16 to $18", "visibility": "Internal", "applied": false}]"#))
        XCTAssertEqual(jobs[0].detailWords, "J-2026-0005 · Auxiliary · Employees only")
        XCTAssertEqual(jobs[0].lineWords, "Founders High · Full time · $16 to $18")
        let h = HRScreens.MyHiringScreen(json: json(#"""
        {"allowed": true, "jobs_open": 1, "to_review": 2, "recommended": 0,
         "interviews": [{"id": "i1", "starts_at": "2026-12-22T20:30:00+00:00", "minutes": 30, "mode": "In person", "location": "Main office", "candidate": "Jordan Park", "job": "Teacher, Grade 5"},
                        {"id": "i2", "starts_at": "2026-12-01T20:30:00+00:00", "minutes": 30, "mode": "Phone", "candidate": "Ana Sample", "past": true}],
         "applicants": [{"id": "a1", "app_no": "A-1", "name": "Jordan Park", "status": "Interview"}], "jobs": []}
        """#))
        XCTAssertEqual(h.nextWords, "2 applicants wait for your review. 1 interview is on your calendar.")
        XCTAssertEqual(h.interviews[0].moreWords, "Teacher, Grade 5 · In person · Main office")
        XCTAssertEqual(h.interviews[1].moreWords, "Over, and not marked completed yet · Phone")
    }

    // MARK: Words

    func testDaysAndHoursReadAsTheWebsiteWritesThem() {
        XCTAssertEqual(HRScreens.days(1), "1 day")
        XCTAssertEqual(HRScreens.days(2.5), "2.5 days")
        XCTAssertEqual(HRScreens.days(0.25), "0.25 days")
        XCTAssertEqual(HRScreens.hours(39.9), "39.9")
        XCTAssertEqual(HRScreens.hours(40), "40")
        XCTAssertEqual(HRScreens.credentialTone("Critical"), "bad")
        XCTAssertEqual(HRScreens.credentialTone("Expiring"), "warn")
    }
}
