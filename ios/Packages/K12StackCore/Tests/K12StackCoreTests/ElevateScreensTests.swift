import XCTest
@testable import K12StackCore

/// The Elevate screens on the phone (0292): Overview, Command center, Visits, Calendar, Growth plan, Resources, Student
/// growth, Calibration, Instruction, Frameworks, Assignments, Incentive allotment, Reports and Rules, read from the
/// website's own answers, and the arguments the phone sends to the stack's own functions.
final class ElevateScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    // MARK: Overview

    private let teacherHome = #"""
    {"name": "Demo Teacher", "cycle": {"ends": "2027-06-15", "name": "2026-27", "starts": "2026-08-01"}, "roles": ["employee"],
     "allowed": true, "target_days": 5,
     "employee": {"steps": [{"due": "2027-05-06", "who": "Appraiser and employee", "what": "End-of-year conference", "status": "Open"}],
                  "coaches": ["Hollis Grant"], "plan_due": 2, "plan_open": 3,
                  "to_answer": [{"id": "e1e00000-0000-0000-0000-0000000000a5", "kind": "Coaching conversation", "observer": "Hollis Grant",
                                 "shared_at": "2026-12-16T15:40:00+00:00"}],
                  "evaluation": {"id": "e1e00000-0000-0000-0000-0000000000e1", "status": "In progress", "appraiser": "Maya Ellison",
                                 "framework": "T-TESS, version 2016"},
                  "goals_to_agree": 1, "to_acknowledge": null}}
    """#

    func testTheCoachingPromiseFollowsTheDistrictsSetting() {
        let kept = ElevateScreens.Overview(json: json(teacherHome))
        XCTAssertEqual(kept.coachWords, "What you discuss with your coach stays between you.")
        XCTAssertTrue(kept.coachingWords.hasSuffix("the appraiser does not see your visits."))
        let shared = ElevateScreens.Overview(json: json(teacherHome.replacingOccurrences(of: "\"target_days\": 5,", with: "\"target_days\": 5, \"coach_visits_to_appraiser\": true,")))
        XCTAssertEqual(shared.coachWords, "Your district lets your appraiser read your coach's visits.")
        XCTAssertFalse(shared.coachingWords.contains("stays between you"))
    }

    func testATeachersOverviewListsWhatIsTheirsToDo() {
        let o = ElevateScreens.Overview(json: json(teacherHome))
        XCTAssertTrue(o.allowed)
        XCTAssertEqual(o.roles, ["employee"])
        XCTAssertEqual(o.partWords, "being appraised")
        XCTAssertEqual(o.cycleWords, "Cycle 2026-27, Aug 1, 2026 to Jun 15, 2027.")
        let e = try! XCTUnwrap(o.employee)
        XCTAssertEqual(e.evaluationID, "e1e00000-0000-0000-0000-0000000000e1")
        XCTAssertEqual(e.coaches, ["Hollis Grant"])
        XCTAssertEqual(e.todo.map(\.what), ["Read and answer: coaching conversation by Hollis Grant", "Agree your goal with your appraiser", "End-of-year conference"])
        XCTAssertEqual(e.todo[0].observation, "e1e00000-0000-0000-0000-0000000000a5")
        XCTAssertEqual(e.todo[1].evaluation, "e1e00000-0000-0000-0000-0000000000e1")
        XCTAssertEqual(e.todo[2].evaluation, "e1e00000-0000-0000-0000-0000000000e1", "a step of their appraisal opens it")
        XCTAssertTrue(o.next.mine)
        XCTAssertEqual(o.next.text, "Next for you: Read and answer: coaching conversation by Hollis Grant.")
        XCTAssertNil(o.appraiser)
        XCTAssertNil(o.office)
    }

    func testAnOfficeOverviewIsCountsAndWhatWaits() {
        let o = ElevateScreens.Overview(json: json(#"""
        {"allowed": true, "roles": ["office"], "office": {"total": 11, "coaching": 2, "by_status": {"Assigned": 9, "In progress": 2},
          "overdue_steps": 11, "measures_waiting": 0, "second_appraisals": 0, "appraisals_overdue": 11, "calendar_not_given": 0,
          "frameworks_waiting": 1, "orientation_needed": 0}}
        """#))
        let f = try! XCTUnwrap(o.office)
        XCTAssertEqual(f.total, 11)
        XCTAssertEqual(ElevateScreens.Count.words(f.byStatus), "9 assigned, 2 in progress")
        XCTAssertEqual(f.needs.map(\.what), ["Frameworks waiting for approval"])
        XCTAssertEqual(f.needs.first?.screen, "Frameworks")
        XCTAssertEqual(o.next.text, "Waiting on the office: frameworks waiting for approval, 1.")
    }

    func testSomeoneWithNoPartIsPointedToResourcesAndRules() {
        let o = ElevateScreens.Overview(json: json(#"{"allowed": true, "roles": [], "cycle": null}"#))
        XCTAssertEqual(o.cycleWords, "No cycle is open.")
        XCTAssertTrue(o.next.text.contains("Resources and Rules are open to everyone"))
    }

    // MARK: Command center

    private let center = #"""
    {"allowed": true, "target_days": 5, "counts": {"people": 2, "no_goals": 1, "no_visit": 1, "feedback_late": 1, "goals_to_agree": 1,
      "ready_to_close": 0, "feedback_waiting": 1, "awaiting_acknowledgment": 0},
     "people": [{"id": "e1", "next": "Share feedback: a visit is past the district's target", "goals": 2, "rated": 0, "campus": "Riverbend Elementary",
                 "drafts": 1, "late_drafts": 1, "status": "In progress", "employee": "Demo Teacher", "dimensions": 16,
                 "last_visit": "2026-12-14T15:40:00+00:00", "role_label": "Teacher", "goals_to_agree": 1, "coaching_visits": 1, "appraisal_visits": 1},
                {"id": "e2", "next": "Write goals", "goals": 0, "rated": 0, "drafts": 0, "late_drafts": 0, "status": "Assigned",
                 "employee": "Jordan Patel", "dimensions": 16, "last_visit": null, "goals_to_agree": 0, "coaching_visits": 0, "appraisal_visits": 0}],
     "upcoming": [{"at": "2026-12-26T21:40:00+00:00", "kind": "Post-conference", "employee": "Demo Teacher", "evaluation": "e1"}],
     "workload": [{"people": 2, "appraiser": "Carmen Ruiz", "summative_shared": 0}]}
    """#

    func testTheCommandCenterFiltersAsTheWebsiteDoes() {
        let c = ElevateScreens.CommandCenter(json: json(center))
        XCTAssertTrue(c.allowed)
        XCTAssertEqual(c.filtered(.everyone).count, 2)
        XCTAssertEqual(c.filtered(.late).map(\.employee), ["Demo Teacher"])
        XCTAssertEqual(c.filtered(.novisit).map(\.employee), ["Jordan Patel"])
        XCTAssertEqual(c.filtered(.goals).count, 2, "a goal to agree, or no goal yet")
        XCTAssertEqual(c.count(.goals), 2)
        XCTAssertEqual(c.rows[0].visitWords, "1 appraisal, 1 coaching")
        XCTAssertEqual(c.next.text, "1 visit's feedback is past the district's 5-day target. Share it first.")
        XCTAssertEqual(c.upcoming.first?.evaluation, "e1")
        XCTAssertEqual(c.workload.first?.appraiser, "Carmen Ruiz")
    }

    func testNoCommandCenterForSomeoneWhoAppraisesNoOne() {
        let c = ElevateScreens.CommandCenter(json: .null)
        XCTAssertFalse(c.allowed)
        XCTAssertTrue(c.reason.contains("not assigned to appraise anyone"))
    }

    // MARK: Visits

    func testVisitsSayWhatIsLateAndBuildANewDraft() {
        let v = ElevateScreens.Visits(json: json(#"""
        {"allowed": true, "target_days": 5,
         "recorded": [{"id": "a3", "days": 7, "kind": "Walkthrough", "status": "Draft", "purpose": "Formative coaching", "employee": "Demo Teacher",
                       "evidence": 1, "shared_at": null, "started_at": "2026-12-14T15:40:00+00:00", "in_appraisal": false}],
         "may_visit": [{"id": "p1", "name": "Carmen Ruiz", "title": "Assistant Principal", "appraise": false}],
         "shared_with_me": []}
        """#))
        XCTAssertTrue(v.mayRecord)
        XCTAssertEqual(v.recorded[0].stateWords(target: 5), "Draft, 7 days old")
        XCTAssertTrue(v.recorded[0].late(target: 5))
        XCTAssertEqual(v.next.text, "Share your walkthrough of Demo Teacher: it is past the district's 5-day target.")
        XCTAssertEqual(v.mayVisit[0].label, "Carmen Ruiz, Assistant Principal")
        XCTAssertEqual(ElevateScreens.Visits.newProblem(employee: "", purpose: "", kind: "", minutes: ""), "Choose who the visit is for.")
        XCTAssertEqual(ElevateScreens.Visits.newProblem(employee: "p1", purpose: "Formative coaching", kind: "Walkthrough", minutes: "ten"),
                       "Minutes is a whole number, or leave it empty.")
        XCTAssertNil(ElevateScreens.Visits.newProblem(employee: "p1", purpose: "Formative coaching", kind: "Walkthrough", minutes: ""))
        let args = ElevateScreens.Visits.newArgs(employee: "p1", purpose: "Formative coaching", kind: "Walkthrough",
                                                 startedAt: Date(timeIntervalSince1970: 1_766_000_000), minutes: "15", setting: " Grade 3 math ")
        XCTAssertEqual(args["p_id"], .null)
        XCTAssertEqual(args["p_fields"]?["employee"]?.string, "p1")
        XCTAssertEqual(args["p_fields"]?["minutes"]?.number, 15)
        XCTAssertEqual(args["p_fields"]?["setting"]?.string, "Grade 3 math")
        XCTAssertNotNil(args["p_fields"]?["started_at"]?.string)
        XCTAssertEqual(ElevateScreens.Visits.answerArgs(visit: "a5", body: " Thanks ")["p_fields"]?["observation"]?.string, "a5")
    }

    func testAVisitSharedWithMeWaitsForMyAnswer() {
        let v = ElevateScreens.Visits(json: json(#"""
        {"allowed": true, "recorded": [], "may_visit": [], "shared_with_me": [{"id": "a5", "kind": "Coaching conversation", "observer": "Hollis Grant",
          "purpose": "Formative coaching", "answered": false, "in_appraisal": false}]}
        """#))
        XCTAssertFalse(v.mayRecord)
        XCTAssertEqual(v.toAnswer.map(\.id), ["a5"])
        XCTAssertEqual(v.next.text, "Read the coaching conversation Hollis Grant shared with you. You may answer it.")
        XCTAssertEqual(ElevateScreens.purposeWords(purpose: "Formative coaching", inAppraisal: true), "Coaching, marked as appraisal evidence")
    }

    // MARK: Calendar

    func testTheCalendarPutsWhatIsOverdueFirstAndReadsTheOfficesPart() {
        let c = ElevateScreens.AppraisalCalendar(json: json(#"""
        {"allowed": true, "office": true, "says": "Dates the rules set.",
         "due": [{"due": "2026-12-26", "who": "Appraiser", "what": "Post-conference", "status": "Due soon", "employee": "Demo Teacher",
                  "appraiser": "Maya Ellison", "evaluation": "e1", "mine": true},
                 {"due": "2026-10-01", "who": "Employee and appraiser", "what": "Goal-setting plan approved", "status": "Overdue", "employee": "Jordan Patel",
                  "appraiser": "Maya Ellison", "evaluation": "e2", "mine": false,
                  "rule": {"key": "tx.apr.gspd", "url": "https://tea.texas.gov/x", "says": "Six weeks.", "title": "Goal-setting plan", "citation": "19 TAC 150.1003"}}],
         "cycles": [{"id": "c2", "name": "2026-27", "starts": "2026-08-01", "ends": "2027-06-15", "calendar_due": "2026-09-03",
                     "calendar_late": false, "calendar_given_on": "2026-08-25",
                     "school_year": {"name": "2026-27", "first_instruction": "2026-08-13", "last_instruction": "2027-05-27", "instruction_days": 186}}],
         "orientation": [{"held_on": null, "employee": "Aaron Fisher", "framework": "T-TESS", "evaluation": "e3"}],
         "second_appraisals": [], "administrators": [{"id": "a1", "name": "Marcus Webb", "title": "Principal", "last_closed": null}]}
        """#))
        XCTAssertTrue(c.office)
        XCTAssertEqual(c.overdue.map(\.evaluation), ["e2"])
        XCTAssertEqual(c.next.text, "Goal-setting plan approved, for Jordan Patel. It is past its date.")
        XCTAssertEqual(c.due[1].rule?.url?.absoluteString, "https://tea.texas.gov/x")
        XCTAssertEqual(c.due[0].dateWords, "By Dec 26, 2026 · Due soon")
        XCTAssertEqual(c.cycles[0].givenWords, "Given Aug 25, 2026")
        XCTAssertEqual(c.cycles[0].instructionDays, 186)
        XCTAssertEqual(c.orientationMissing.map(\.employee), ["Aaron Fisher"])
        let utc = TimeZone(identifier: "UTC")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let day = calendar.date(from: DateComponents(year: 2026, month: 8, day: 26, hour: 12))!
        XCTAssertEqual(ElevateScreens.isoDay(day, calendar: calendar), "2026-08-26")
        XCTAssertEqual(ElevateScreens.AppraisalCalendar.assignArgs(second: "s1", appraiser: "p2"), .object(["p_id": .string("s1"), "p_appraiser": .string("p2")]))
        XCTAssertEqual(ElevateScreens.AppraisalCalendar.orientationArgs(employee: "t1", framework: "T-TESS", heldOn: day, how: "Online")["p_how"]?.string, "Online")
    }

    func testANonHttpsRuleLinkIsDropped() {
        let rule = ElevateScreens.Rule(json: json(#"{"title": "A rule", "says": "It says.", "citation": "X", "url": "javascript:alert(1)"}"#))
        XCTAssertNotNil(rule)
        XCTAssertNil(rule?.url)
    }

    // MARK: Growth plan

    private let plan = #"""
    {"allowed": true, "role": "self", "says": "A record of learning says the learning took place.",
     "plan": {"id": "b1", "opened_at": "2026-12-05T15:40:00+00:00"},
     "employee": {"id": "t1", "name": "Demo Teacher", "title": "Teacher, Grade 3"},
     "appraisal": {"id": "e1", "appraiser": "Maya Ellison", "framework": "T-TESS, version 2016"},
     "items": [{"id": "i1", "code": "2.4", "need": "A second first explanation", "action": "Co-teach Thursday", "due_on": "2026-12-24",
                "status": "Planned", "added_by": "Hollis Grant", "came_from": "Feedback on a visit", "dimension": "Differentiation",
                "observation": "a5", "learning": [], "resource": null,
                "suggested": [{"id": "r1", "url": null, "why": "Filed under 2.4", "kind": "PLC protocol", "title": "Looking at student work"}]},
               {"id": "i2", "need": "Check every table", "status": "Done", "came_from": "The educator", "suggested": [], "learning": [],
                "resource": {"id": "r2", "title": "Whiteboards", "url": "https://example.org/w", "kind": "Video"}}],
     "goals": [], "learning": [{"id": "l1", "kind": "Attended", "title": "Whiteboards", "hours": 0.5, "on_date": "2026-12-12"}],
     "closed": [], "people": [{"as": "coach", "id": "t2", "name": "Lena Ortiz", "open": 0}],
     "coaches": [{"name": "Hollis Grant", "focus": "Midpoint checks"}],
     "dimensions": [{"code": "1.1", "name": "Standards and Alignment"}, {"code": "2.4", "name": "Differentiation"}], "hours_this_year": 9.50}
    """#

    func testAGrowthPlanReadsItsLinesAndSaysWhatIsNext() {
        let p = ElevateScreens.GrowthPlan(json: json(plan))
        XCTAssertTrue(p.mine)
        XCTAssertTrue(p.mayClose)
        XCTAssertEqual(p.openItems.map(\.id), ["i1"])
        XCTAssertEqual(p.doneCount, 1)
        XCTAssertEqual(p.hoursWords, "9.5 hours")
        XCTAssertEqual(p.items[0].fromWords, "From feedback on a visit, added by Hollis Grant")
        XCTAssertEqual(p.items[1].resourceChoices.map(\.id), ["r2"])
        XCTAssertEqual(p.items[1].resource?.url?.absoluteString, "https://example.org/w")
        XCTAssertEqual(p.coaches.map(\.name), ["Hollis Grant"])
        XCTAssertEqual(p.people.first?.asWords, "Their coach")
        XCTAssertEqual(p.dimensions.map(\.label), ["1.1 Standards and Alignment", "2.4 Differentiation"])
    }

    func testGrowthPlanChangesAreBuiltAsTheWebsiteSendsThem() {
        XCTAssertEqual(ElevateScreens.GrowthPlan.needProblem("ok"), "Say the need in plain words.")
        let need = ElevateScreens.GrowthPlan.needArgs(employee: "t1", need: " Pace the close ", code: "2.4", action: "", dueOn: nil, goal: "g1")
        XCTAssertEqual(need["p_id"], .null)
        XCTAssertEqual(need["p_fields"]?["need"]?.string, "Pace the close")
        XCTAssertEqual(need["p_fields"]?["code"]?.string, "2.4")
        XCTAssertEqual(need["p_fields"]?["goal"]?.string, "g1")
        XCTAssertEqual(need["p_fields"]?["action"], .null)
        XCTAssertEqual(need["p_fields"]?["due_on"], .null)

        XCTAssertEqual(ElevateScreens.GrowthPlan.updateProblem(status: "Set aside", note: " "), "Say why it is set aside.")
        let coach = ElevateScreens.GrowthPlan.updateArgs(item: "i1", status: "In progress", note: "", action: "Co-teach", resource: "",
                                                          dueOn: nil, code: "", reflection: nil)
        XCTAssertNil(coach["p_fields"]?["reflection"], "only the educator writes their reflection")
        XCTAssertNil(coach["p_fields"]?["code"])
        XCTAssertEqual(coach["p_fields"]?["resource"], .null)
        let mine = ElevateScreens.GrowthPlan.updateArgs(item: "i1", status: "Done", note: "", action: "", resource: "0de7e07b-fd7b-43a7-a933-eedc9bb82ddf",
                                                         dueOn: nil, code: "", reflection: " It went well ")
        XCTAssertEqual(mine["p_fields"]?["reflection"]?.string, "It went well")
        XCTAssertEqual(mine["p_fields"]?["resource"]?.string, "0de7e07b-fd7b-43a7-a933-eedc9bb82ddf")

        XCTAssertEqual(ElevateScreens.GrowthPlan.learningProblem(resource: "", title: " ", hours: ""), "Choose it from the library, or name it.")
        let learning = ElevateScreens.GrowthPlan.learningArgs(resource: "", title: "A PLC", kind: "Attended", on: Date(), hours: "1.5", planItem: "", note: "")
        XCTAssertEqual(learning["p_fields"]?["hours"]?.number, 1.5)
        XCTAssertEqual(learning["p_fields"]?["resource"], .null)
        XCTAssertEqual(learning["p_fields"]?["plan_item"], .null)
        XCTAssertEqual(ElevateScreens.GrowthPlan.readArgs(employee: nil), .object([:]))
        XCTAssertEqual(ElevateScreens.GrowthPlan.readArgs(employee: "t2"), .object(["p_employee": .string("t2")]))
    }

    func testAPlanThatIsNotYoursSaysSo() {
        let p = ElevateScreens.GrowthPlan(json: json(#"{"allowed": false, "reason": "That growth plan is not available to you."}"#))
        XCTAssertFalse(p.allowed)
        XCTAssertEqual(p.reason, "That growth plan is not available to you.")
    }

    // MARK: Resources

    func testTheLibraryReadsAndFiles() {
        let r = ElevateScreens.Resources(json: json(#"""
        {"allowed": true, "can_manage": true, "min_group": 5,
         "resources": [{"id": "r1", "url": null, "kind": "Workshop", "owner": "Caleb Nguyen", "roles": ["Teacher"], "title": "Checks for understanding",
                        "source": "District curriculum office", "status": "Active", "in_plans": 0, "review_due": false,
                        "dimensions": [{"code": "1.2", "name": "Data and Assessment", "framework": "T-TESS"}], "priorities": [{"id": "p1", "name": "Every student shows their thinking"}]}],
         "frameworks": [{"label": "T-TESS, version 2016", "short": "T-TESS", "dimensions": [{"code": "1.1", "name": "Standards"}, {"code": "1.2", "name": "Data"}]}],
         "alignment": [{"code": "1.1", "name": "Standards", "needs": null, "hidden": true, "people": null, "framework": "T-TESS", "resources": 1}],
         "priority_list": [{"id": "p1", "name": "Every student shows their thinking"}]}
        """#))
        XCTAssertEqual(r.codes, ["1.1", "1.2"])
        XCTAssertEqual(r.resources[0].speaksTo, ["T-TESS 1.2 Data and Assessment", "Priority: Every student shows their thinking"])
        XCTAssertTrue(r.alignment[0].hidden)
        XCTAssertEqual(r.priorities.first?.name, "Every student shows their thinking")
        XCTAssertEqual(ElevateScreens.Resources.readArgs(search: " ", code: ""), .object(["p_search": .null, "p_code": .null]))
        XCTAssertEqual(ElevateScreens.Resources.fileArgs(resource: "r1", dimension: "T-TESS|1.1", priority: "")?["p_code"]?.string, "1.1")
        XCTAssertEqual(ElevateScreens.Resources.fileArgs(resource: "r1", dimension: "", priority: "p1")?["p_priority"]?.string, "p1")
        XCTAssertNil(ElevateScreens.Resources.fileArgs(resource: "r1", dimension: "", priority: ""))
        let add = ElevateScreens.Resources.addArgs(title: "Number talks", kind: "Article or guide", source: "Math office", url: "", description: "",
                                                   roles: "Teacher; Coach ;", licence: "", accessibility: "")
        XCTAssertEqual(add["p_fields"]?["roles"], .array([.string("Teacher"), .string("Coach")]))
        XCTAssertEqual(ElevateScreens.Resources.addProblem(title: "x", kind: "", source: "y"), "Choose the kind of resource.")
    }

    // MARK: Student growth

    func testStudentGrowthIsMeasuresAndCountsOnly() {
        let g = ElevateScreens.StudentGrowth(json: json(#"""
        {"allowed": true, "can_manage": true, "can_approve": true,
         "measures": [{"id": "m1", "kind": "District assessment", "mine": false, "name": "Unit assessments", "method": "Pre and post",
                       "status": "Active", "results": 2, "expected": "One band", "for_kind": "Teacher", "source": "Platform", "approved_by": "Imani Okoro"},
                      {"id": "m2", "kind": "Portfolio", "mine": true, "name": "Portfolios", "method": "Rubric", "status": "Draft", "results": 0,
                       "expected": "Two levels", "for_kind": "Teacher", "source": "Teachers", "drafted_by": "Imani Okoro"}],
         "terms": [{"rank": 5, "level": "Distinguished", "citation": "19 TAC 150.1002(g)(1)", "expectation": "Well above expectations"}],
         "rules": [{"key": "tx.apr.overall_score", "title": "If an overall score is calculated", "says": "...", "citation": "19 TAC 150.1002(f)"}]}
        """#))
        XCTAssertEqual(g.resultsEntered, 2)
        XCTAssertEqual(g.measures[0].statusWords, "Approved")
        XCTAssertTrue(g.mayRetire(g.measures[0]))
        XCTAssertFalse(g.mayApprove(g.measures[1]), "someone other than its author approves a measure")
        XCTAssertEqual(g.next.who, "another approver")
        XCTAssertEqual(g.terms.first?.expectation, "Well above expectations")
        XCTAssertEqual(g.rules.count, 1)
        XCTAssertNil(ElevateScreens.StudentGrowth.draftProblem(name: "Fluency", kind: "District assessment", method: "A fall and a spring check",
                                                               expected: "Ten words", source: "Platform"))
        XCTAssertEqual(ElevateScreens.StudentGrowth.idArgs("m1"), .object(["p_id": .string("m1")]))
        let refused = ElevateScreens.StudentGrowth(json: .null)
        XCTAssertFalse(refused.allowed)
        XCTAssertTrue(refused.reason.contains("Educator Effectiveness office"))
    }

    // MARK: Calibration

    private let calibration = #"""
    {"allowed": true, "can_manage": false, "can_open": false, "min_group": 5,
     "sets": [{"id": "s1", "url": null, "name": "Grade 4 fractions", "group": null, "rated": true, "expert": "Maya Ellison", "status": "Open",
               "levels": [{"name": "Proficient", "rank": 3}, {"name": "Distinguished", "rank": 5}, {"name": "Accomplished", "rank": 4}],
               "my_last": [{"code": "2.4", "name": "Differentiation", "mine": "Accomplished", "expert": "Proficient", "apart": "One level apart", "why": "Recall"}],
               "framework": "T-TESS, version 2016", "is_expert": false, "dimensions": [{"code": "2.4", "name": "Differentiation"}, {"code": "2.5", "name": "Monitor"}],
               "built_by_me": false, "description": "A lesson", "my_attempts": 1, "people_tried": 1}],
     "frameworks": []}
    """#

    func testCalibrationComparesAnAttemptWithTheExpert() {
        let c = ElevateScreens.Calibration(json: json(calibration))
        let s = c.sets[0]
        XCTAssertEqual(s.levels.map(\.rank), [5, 4, 3], "highest first")
        XCTAssertTrue(c.mayTry(s))
        XCTAssertFalse(c.mayOpen(s))
        XCTAssertEqual(s.myLast.first?.apart, "One level apart")
        XCTAssertEqual(ElevateScreens.Calibration.ratingsProblem(s, ranks: ["2.4": 3], reasons: nil), "Choose a level for 2.5 Monitor.")
        XCTAssertNil(ElevateScreens.Calibration.ratingsProblem(s, ranks: ["2.4": 3, "2.5": 4], reasons: nil))
        XCTAssertEqual(ElevateScreens.Calibration.ratingsProblem(s, ranks: ["2.4": 3, "2.5": 4], reasons: ["2.4": "Most questions asked for recall"]),
                       "Write why, for 2.5.")
        let attempt = ElevateScreens.Calibration.attemptArgs(set: "s1", ranks: ["2.4": 3, "2.5": 4])
        XCTAssertEqual(attempt["p_ratings"]?["2.5"]?.number, 4)
        XCTAssertEqual(ElevateScreens.Calibration.codes("2.4, 2.5\n3.1"), ["2.4", "2.5", "3.1"])
        let build = ElevateScreens.Calibration.buildArgs(framework: "f1", name: "Set", description: "A recorded lesson", url: "", codes: "2.4,2.5", expert: "")
        XCTAssertEqual(build["p_fields"]?["codes"], .array([.string("2.4"), .string("2.5")]))
        XCTAssertEqual(build["p_fields"]?["expert"], .null)
        XCTAssertEqual(ElevateScreens.Calibration.closeArgs("s1")["p_fields"]?["status"]?.string, "Closed")
    }

    // MARK: Instruction

    func testInstructionHidesSmallGroups() {
        let i = ElevateScreens.Instruction(json: json(#"""
        {"allowed": true, "office": true, "can_manage": true, "min_group": 5, "target_days": 5,
         "counts": {"visits": 3, "appraisals": 11, "not_started": 9, "coaching_visits": 2, "shared_in_target": 3, "summative_shared": 0},
         "campuses": [{"campus": "Founders High", "visits": 0, "appraisals": 3, "in_progress": 0, "not_started": 3, "coaching_visits": 0,
                       "appraisal_visits": 0, "shared_in_target": 0, "summative_shared": 0},
                      {"campus": "Riverbend Elementary", "visits": 3, "appraisals": 4, "in_progress": 2, "not_started": 0, "coaching_visits": 2,
                       "appraisal_visits": 1, "shared_in_target": 3, "summative_shared": 0}],
         "dimensions": [{"of": 11, "code": "1.1", "name": "Standards", "domain": "Planning", "people": 0, "ratings": {"n": null, "hidden": true},
                         "evidence": 0, "framework": "T-TESS", "priorities": ["Adopted materials"]},
                        {"of": 11, "code": "2.4", "name": "Differentiation", "domain": "Instruction", "people": 5, "evidence": 7, "framework": "T-TESS",
                         "ratings": {"levels": [{"level": "Proficient", "n": 4}, {"level": "Distinguished", "n": 0}, {"level": "Accomplished", "n": 2}]}}],
         "priorities": [{"id": "p1", "kind": "Instructional priority", "name": "Show thinking", "links": [{"label": "T-TESS 1.2"}], "active": true, "evidence": 5}],
         "frameworks": [{"id": "f1", "label": "T-TESS, version 2016", "dimensions": [{"code": "1.1", "name": "Standards"}]}],
         "campus_list": [{"id": "campus_fhs", "name": "Founders High"}]}
        """#))
        XCTAssertEqual(i.inTargetWords, "100%")
        XCTAssertEqual(i.notStartedCampuses.map(\.campus), ["Founders High"])
        XCTAssertNil(i.dimensions[0].ratings, "fewer than the smallest group: not shown")
        XCTAssertEqual(i.dimensions[1].ratings?.map(\.level), ["Proficient", "Accomplished"])
        XCTAssertEqual(i.priorities[0].links, ["T-TESS 1.2"])
        XCTAssertEqual(i.campusList.first?.id, "campus_fhs")
        XCTAssertEqual(ElevateScreens.Instruction.linkArgs(priority: "p1", at: "f1|1.1")?["p_framework"]?.string, "f1")
        XCTAssertNil(ElevateScreens.Instruction.linkArgs(priority: "p1", at: ""))
        XCTAssertEqual(ElevateScreens.Instruction.priorityArgs(name: "Show thinking", kind: "Instructional priority", campus: "", description: "")["p_fields"]?["campus"], .null)
    }

    // MARK: Frameworks

    func testFrameworksAndTheLibrary() {
        let f = ElevateScreens.Frameworks(json: json(#"""
        {"allowed": true, "can_draft": true, "can_approve": true,
         "frameworks": [{"id": "f1", "gaps": [], "kind": "Teacher", "name": "T-TESS", "short": "T-TESS", "origin": "State library", "status": "Active",
                         "domains": 4, "version": "2016", "appraisals": 12, "dimensions": 16, "indicators": 0, "effective_from": "2016-08-01"},
                        {"id": "f2", "gaps": ["Board action"], "kind": "Teacher", "name": "T-TESS 2", "short": "T-TESS 2", "origin": "State library",
                         "status": "Draft", "domains": 4, "version": "2026", "appraisals": 0, "dimensions": 13, "indicators": 0}],
         "library": [{"key": "ttess", "short": "T-TESS", "name": "T-TESS", "version": "2016", "status": "In effect", "adopted": true, "adoptable": true,
                      "url": "https://www.teachfortexas.org/", "structure": [{"code": "1", "name": "Planning", "dimensions": [{"code": "1.1", "name": "Standards"}]}]},
                     {"key": "other", "short": "X", "name": "X", "version": "1", "status": "Proposed", "adopted": false, "adoptable": true, "structure": []}]}
        """#))
        XCTAssertEqual(f.district[0].statusWords, "Approved")
        XCTAssertEqual(f.district[0].partsWords, "4 domains, 16 dimensions")
        XCTAssertFalse(f.mayAdopt(f.library[0]))
        XCTAssertTrue(f.mayAdopt(f.library[1]))
        XCTAssertEqual(f.library[0].structure.first?.dimensions.first?.code, "1.1")
        XCTAssertTrue(f.next.text.contains("1 thing to finish before approval"))
        XCTAssertEqual(ElevateScreens.Frameworks.adoptArgs("other"), .object(["p_library": .string("other")]))

        let one = ElevateScreens.Framework(json: json(#"""
        {"allowed": true, "short": "T-TESS", "version": "2016", "status": "Active", "levels": [{"name": "Distinguished", "rank": 5}],
         "governance": {"board_action": "MIN-2016-06-14 item 9", "policy_reference": "DNA(LOCAL)"},
         "structure": [{"code": "1", "name": "Planning", "dimensions": [{"code": "1.1", "name": "Standards", "indicators": [], "descriptors": {"5": "x"}}]}]}
        """#))
        XCTAssertEqual(one.governance.map(\.label), ["Adopted policy", "Board action"])
        XCTAssertEqual(one.levels, ["Distinguished"])
        XCTAssertEqual(one.structure[0].dimensions[0].descriptors, 1)
        XCTAssertFalse(one.isDraft)
    }

    // MARK: Assignments

    func testAssignmentsReadTheOfficeAndCoaching() {
        let a = ElevateScreens.Assignments(office: json(#"""
        {"allowed": true, "can_manage": true, "require_authorization": true,
         "cycles": [{"id": "c2", "name": "2026-27", "status": "Open", "appraisals": 11, "closed": 0}, {"id": "c1", "name": "2025-26", "status": "Closed"}],
         "people": [{"id": "p1", "name": "Aaron Fisher", "title": "Teacher, Chemistry", "campus": "Founders High"}],
         "appraisals": [{"id": "e1", "role": "Teacher", "cycle": "2026-27", "status": "Assigned", "employee": "Aaron Fisher", "appraiser": "Renee Castillo",
                         "framework": "T-TESS, version 2016"}],
         "appraisers": [{"id": "x1", "person": "Carmen Ruiz", "current": false, "assigned": 2, "framework": "T-TESS", "credential": "Certificate",
                         "expires_on": "2026-10-01", "certified_on": "2025-10-27"}],
         "frameworks": [{"id": "f1", "label": "T-TESS, version 2016", "short": "T-TESS", "status": "Active"},
                        {"id": "f2", "label": "T-TESS 2, version 2026", "short": "T-TESS 2", "status": "Draft"}]}
        """#), coaches: json(#"""
        {"allowed": true, "can_assign": true, "visits_to_appraiser": "no",
         "coaching": [{"id": "k1", "coach": "Hollis Grant", "employee": "Demo Teacher", "starts": "2026-11-11", "current": true, "visits": 1}]}
        """#))
        XCTAssertEqual(a.openCycles.map(\.id), ["c2"])
        XCTAssertEqual(a.activeFrameworks.map(\.id), ["f1"])
        XCTAssertEqual(a.frameworkShorts, ["T-TESS", "T-TESS 2"])
        XCTAssertEqual(a.people[0].label, "Aaron Fisher, Teacher, Chemistry (Founders High)")
        XCTAssertEqual(a.appraisers[0].currentWords, "Expired Oct 1, 2026")
        XCTAssertTrue(a.next.text.hasPrefix("Carmen Ruiz's authorization has expired"))
        XCTAssertEqual(a.coaching?.count, 1)
        XCTAssertTrue(a.canAssignCoach)
        XCTAssertFalse(a.coachVisitsToAppraiser)
        XCTAssertEqual(ElevateScreens.Assignments.assignProblem(cycle: "c2", employee: "p1", appraiser: "p1", framework: "f1"),
                       "Someone does not appraise themselves.")
        let change = ElevateScreens.Assignments.changeArgs(evaluation: "e1", appraiser: "p2", reason: " Moved campus ")
        XCTAssertEqual(change["p_evaluation"]?.string, "e1")
        XCTAssertEqual(change["p_cycle"], .null)
        XCTAssertEqual(change["p_reason"]?.string, "Moved campus")
        let start = Date(timeIntervalSince1970: 1_780_000_000)
        XCTAssertEqual(ElevateScreens.Assignments.cycleProblem(name: "2027-28", starts: start, ends: start), "The last day comes after the first.")
        XCTAssertEqual(ElevateScreens.Assignments.coachArgs(coach: "c", employee: "e", starts: start, ends: nil, focus: "")["p_ends"], .null)
        let noCoaching = ElevateScreens.Assignments(office: json(#"{"allowed": true}"#), coaches: .null)
        XCTAssertNil(noCoaching.coaching)
    }

    // MARK: Incentive allotment

    func testIncentiveRecordsAreShownAsCountsAndSayWhoHasThem() {
        let t = ElevateScreens.Incentive(json: json(#"""
        {"allowed": true, "standards": [{"designation": "Master", "domain_mean_min": 4.5, "growth_share_min": 70}],
         "records": [{"id": "r1", "status": "Draft", "attested": {"a": true, "b": true, "c": false, "d": false}, "employee": "Demo Teacher",
                      "appraisal": {"mean": 3.13, "cycle": "2025-26", "ratings": 8, "observed_minutes": 0}, "assignment": "Grade 3",
                      "growth_met": 17, "school_year": "2025-26", "growth_share": 77.3, "growth_measure": "Unit assessments", "growth_students": 22},
                     {"id": "r2", "status": "Designated", "designation": "Acknowledged", "expires_on": "2031-08-31", "employee": "Lena Ortiz",
                      "appraisal": null, "assignment": "Grade 2", "school_year": "2024-25", "attested": {}}]}
        """#))
        XCTAssertEqual(t.standards[0].domainMeanMin, "4.5")
        XCTAssertEqual(t.records[0].attested, 2)
        XCTAssertEqual(t.records[0].appraisalWords, "3.13 over 8 ratings, 2025-26; 0 minutes observed")
        XCTAssertEqual(t.records[0].growthWords, "77.3% (17 of 22 students), Unit assessments")
        XCTAssertEqual(t.records[1].growthWords, "Not entered")
        XCTAssertEqual(t.records[1].nextWords, "Acknowledged until Aug 31, 2031.")
        XCTAssertEqual(t.next.who, "the committee")
        XCTAssertTrue(ElevateScreens.incentiveOnWebsite.contains("website"))
        let off = ElevateScreens.Incentive(json: json(#"{"allowed": false, "reason": "The district's setting says it has no local designation system for the Teacher Incentive Allotment."}"#))
        XCTAssertFalse(off.allowed)
        XCTAssertTrue(off.reason.contains("no local designation system"))
    }

    // MARK: Reports

    func testReportsHideSmallGroupsAndOfferTheOfficesCycles() {
        let r = ElevateScreens.Reports(
            trends: json(#"""
            {"allowed": true, "min_group": 5, "series": [{"cycle": "2025-26", "hidden": true, "framework": "T-TESS"},
              {"cycle": "2026-27", "hidden": false, "framework": "T-TESS", "appraisals": 6,
               "dimensions": [{"code": "1.1", "name": "Standards", "levels": [{"level": "Proficient", "ratings": 4}, {"level": "Accomplished", "ratings": 2}]}]}]}
            """#),
            retention: json(#"{"allowed": true, "records": [{"what": "The appraisal record", "series": "SD3575-05a", "period": "PERMANENT.", "classified": 1}], "unscheduled": "A record no series describes."}"#),
            calendar: json(#"{"allowed": true, "office": true, "cycles": [{"id": "c2", "name": "2026-27"}]}"#),
            esc: json(#"{"allowed": true, "campuses": [{"kind": "Teacher", "campus": "Riverbend", "levels": [{"level": "Accomplished", "ratings": 3}], "appraisals": 1}]}"#))
        XCTAssertTrue(r.anything)
        XCTAssertTrue(r.series[0].hidden)
        XCTAssertEqual(r.series[1].dimensions[0].words, "Proficient 4, Accomplished 2")
        XCTAssertEqual(r.cycles.map(\.id), ["c2"])
        XCTAssertEqual(r.escCampuses[0].levels, "Accomplished: 3")
        XCTAssertEqual(r.kept[0].classified, 1)
        XCTAssertEqual(r.unscheduled, "A record no series describes.")
        let none = ElevateScreens.Reports(trends: .null, retention: .null, calendar: json(#"{"office": false, "cycles": null}"#), esc: nil)
        XCTAssertFalse(none.anything)
        XCTAssertTrue(none.cycles.isEmpty)
    }

    // MARK: Rules

    func testRulesAreSearchedByTitleWordsOrCitation() {
        let r = ElevateScreens.Rules(json: json(#"""
        {"allowed": true, "baseline": "TX-2026.12.1",
         "rules": [{"rule_id": "R-1", "title": "A district chooses T-TESS", "says": "Chooses.", "kind": "duty", "counted": false, "citation": "19 TAC 150.1001"},
                   {"rule_id": "R-2", "title": "Post-conference", "says": "Within ten working days.", "kind": "deadline", "counted": true, "citation": "19 TAC 150.1003(b)(5)"},
                   {"rule_id": "R-3", "title": "Pilot gate", "says": "Only a pilot.", "kind": "gate", "counted": false, "citation": "TAA"}],
         "sources": [{"id": "s1", "citation": "Educ. Code 21.351", "title": "Recommended appraisal", "status": "In effect", "kind": "Statute"}],
         "timeline": [{"what": "Pilot", "year": "2026-27", "status": "Under way"}]}
        """#))
        XCTAssertEqual(r.rules.map(\.use), ["Shown", "Counted", "Enforced"])
        XCTAssertEqual(r.rules(matching: "ten working").map(\.id), ["R-2"])
        XCTAssertEqual(r.rules(matching: "150.1001").map(\.id), ["R-1"])
        XCTAssertEqual(r.rules(matching: "").count, 3)
        XCTAssertEqual(r.timeline.first?.year, "2026-27")
        XCTAssertEqual(r.sources.first?.citation, "Educ. Code 21.351")
    }

    func testDaysReadPlainly() {
        XCTAssertEqual(ElevateScreens.dayWords("2026-12-15"), "Dec 15, 2026")
        XCTAssertEqual(ElevateScreens.dayWords(nil), "")
        XCTAssertEqual(ElevateScreens.plural(1, "day", "days"), "1 day")
        XCTAssertEqual(ElevateScreens.statusTone("Overdue"), "bad")
        XCTAssertEqual(ElevateScreens.stageTone("Closed"), "ok")
    }
}
