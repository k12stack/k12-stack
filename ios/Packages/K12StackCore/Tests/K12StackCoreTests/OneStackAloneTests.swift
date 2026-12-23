import Foundation
import XCTest
@testable import K12StackCore

/// A stack used on its own (0520 to 0534). Every name here is made up.
final class OneStackAloneTests: XCTestCase {
    private let grades = """
    {"allowed": true, "can_manage": true, "can_setup": true, "gradebook": false, "open": {"id": "p1", "name": "First six weeks"}, "periods": [],
     "to_enter": [{"id": "c1", "name": "Math 7, 01", "teacher": "Lee Park", "posted": 1, "students": [{"id": "s1", "name": "Ruiz, Ana", "grade": 88}, {"id": "s2", "name": "Cole, Sam", "grade": null}]}],
     "courses": [{"id": "MATH7", "name": "MATH7 Math, Grade 7"}], "students": [{"id": "s1", "number": "100234", "name": "Ruiz, Ana"}]}
    """

    func testAClasssGradesAreTypedAndABlankIsNotAZero() throws {
        let g = StudentRecordsScreens.GradesScreen(json: json(grades))
        XCTAssertFalse(g.gradebook)
        let c = try XCTUnwrap(g.toEnter.first)
        XCTAssertEqual(c.enteredWords, "1 of 2")
        let form = try XCTUnwrap(StudentRecordsScreens.enterGradesForm(c, g))
        XCTAssertEqual(form.title, "Math 7, 01: First six weeks")
        var v = SafetyScreens.values(form.fields)
        XCTAssertEqual(v["s1"], "88")
        v["s1"] = "91.5"
        XCTAssertEqual(form.steps(v)?.first?.args, json(#"{"p_class": "c1", "p_period": "p1", "p_grades": {"s1": "91.5"}}"#))
        v["s1"] = ""
        XCTAssertNil(form.steps(v), "nothing typed, nothing to send")
    }

    func testOneGradeGoesByTheDistrictsOwnNumber() throws {
        let form = try XCTUnwrap(StudentRecordsScreens.enterOneGradeForm(StudentRecordsScreens.GradesScreen(json: json(grades))))
        let step = form.calls(["student": "100234", "course": "MATH7", "grade": "90", "comment": ""])?.first
        XCTAssertEqual(step?.call, .enter_period_grade)
        XCTAssertEqual(step?.args, json(#"{"p_student": "100234", "p_course": "MATH7", "p_period": "p1", "p_grade": 90, "p_comment": null}"#))
    }

    func testAnOlderServerStillHasAGradebook() {
        XCTAssertTrue(StudentRecordsScreens.GradesScreen(json: json(#"{"allowed": true}"#)).gradebook)
    }

    func testGradesArePostedFromTheGradebookOnlyWhereStudentRecordsIsOff() throws {
        XCTAssertNil(LearningScreens.postingPeriods(json(#"{"allowed": true, "here": false}"#)))
        let periods = try XCTUnwrap(LearningScreens.postingPeriods(json(#"{"allowed": true, "here": true, "periods": [{"id": "p1", "name": "First six weeks", "ends_on": "2026-10-02", "posted_at": null}]}"#)))
        let form = LearningScreens.postAloneForm("c1", periods)
        XCTAssertEqual(form.calls(["period": "p1"])?.first?.args, json(#"{"p_class": "c1", "p_period": "p1"}"#))
        XCTAssertEqual(form.done(json(#"{"posted": 21, "ungraded": 2}"#)), "21 posted, 2 with no grade yet.")
    }

    func testASupplyIsAddedWithItsCount() {
        let form = TechnologyScreens.addSupplyForm(finance: false)
        XCTAssertEqual(form.fields.first { $0.name == "vendor" }?.help, "Who you buy it from.")
        let args = form.calls(["key": "HDMI-6", "name": "HDMI cable", "place": "RBE", "on_hand": "12", "point": "4", "qty": "20", "cost": "7.5", "days": ""])?.first?.args
        XCTAssertEqual(args?["p_on_hand"], .number(12))
        XCTAssertEqual(args?["p_unit_cost"], .number(7.5))
        XCTAssertEqual(args?["p_lead_days"], .null)
        XCTAssertEqual(args?["p_vendor"], .null)
    }

    func testTheNewHireChecklistSaysWhenAndWho() throws {
        let list = try XCTUnwrap(HRScreens.HireChecklist(json: json(#"""
        {"allowed": true, "name": "New hire", "can_change": true, "steps": [{"key": "clearance", "title": "Fingerprints cleared", "who": "hr", "days": -1, "closes_itself": true},
          {"key": "badge", "title": "Pick up your badge", "who": "employee", "days": 5, "closes_itself": false}]}
        """#)))
        XCTAssertEqual(list.steps.map(\.dueWords), ["1 day before the first day", "5 days after the first day"])
        XCTAssertEqual(list.steps.map(\.whoWords), ["HR", "Employee"])
        XCTAssertEqual(HRScreens.checklistForm(nil).calls(["title": "Sign the handbook", "who": "employee", "days": "-2"])?.first?.args,
                       json(#"{"p_key": null, "p_title": "Sign the handbook", "p_who": "employee", "p_days": -2}"#))
        XCTAssertNil(HRScreens.checklistForm(nil).calls(["title": "Sign", "who": "hr", "days": "soon"]))
        XCTAssertNil(HRScreens.HireChecklist(json: json(#"{"allowed": false, "reason": "The checklist is for Human Resources."}"#)))
    }

    func testWithPayrollElsewhereNobodyIsSaidToHaveBeenTold() {
        XCTAssertEqual(HRScreens.payrollElsewhere("Approved. Payroll was told to dock $120.00."), "Approved. Tell your payroll office to dock $120.00.")
        XCTAssertEqual(HRScreens.payrollElsewhere("Reopened. Payroll was told to hold these hours."), "Reopened. Tell your payroll office to hold these hours.")
        XCTAssertEqual(HRScreens.payrollElsewhere("Cancelled. The days went back to the balance; payroll was told."), "Cancelled. The days went back to the balance. Tell your payroll office.")
        XCTAssertEqual(HRScreens.payrollElsewhere("Saved."), "Saved.")
    }

    func testPublishingMakesTheClassesWhereThereIsNoLearningStack() {
        let s = StudentRecordsScreens.ScheduleScreen(json: json(#"{"allowed": true, "alone": true, "can_add_course": true, "year": {"id": "y1", "name": "2026-27"}}"#))
        XCTAssertTrue(s.alone && s.canAddCourse)
        XCTAssertEqual(StudentRecordsScreens.publishForm(s).done(json(#"{"allowed": true, "alone": true, "sections": 40}"#)), "40 sections published. Teachers can take roll in them now.")
        XCTAssertEqual(StudentRecordsScreens.courseForm().calls(["code": "MATH7", "title": "Math, Grade 7"])?.first?.call, .save_course)
    }

    func testAnOrderGoesToTheDistrictsOwnOfficeWhereFinanceIsOff() throws {
        let p = TechnologyScreens.Purchasing(json: json(#"{"allowed": true, "outside": true, "requests": [{"id": "REQ-1", "title": "HDMI cables", "amount": 90, "stage": "order", "outside": true}]}"#))
        XCTAssertTrue(p.outside)
        let request = try XCTUnwrap(p.at("order").first)
        XCTAssertTrue(request.outside)
        XCTAssertNil(p.waitingWords(request))
    }
}
