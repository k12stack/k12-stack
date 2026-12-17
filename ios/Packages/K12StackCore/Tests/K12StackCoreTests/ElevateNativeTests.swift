import XCTest
@testable import K12StackCore

/// Elevate appraisal steps on the phone (0191). Each step runs Elevate's own function, which checks again who may and
/// holds the Texas rules; the phone holds no rule and calculates no rating.
final class ElevateNativeTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func item(_ key: String) -> WorkItem {
        WorkItem(source: "elevate.appraisal", stack: "elevate", key: key, title: "", detail: "", due: nil, link: "#/elevate/command-center")
    }

    private let evaluation = "e1e00000-0000-0000-0000-0000000000e1"
    private let visit = "e1e00000-0000-0000-0000-0000000000a1"
    private let draft = "e1e00000-0000-0000-0000-0000000000a3"
    private let conference = "336e97a1-23a3-4333-82ac-0e622d87c13d"

    // MARK: Where each to-do goes

    func testEachAppraisalStepOpensOnThePhone() {
        XCTAssertEqual(ToDoReview.action(for: item("step:End-of-year conference")), .elevate(.mine(nil)))
        XCTAssertEqual(ToDoReview.action(for: item("acknowledge:\(evaluation)")), .elevate(.mine(evaluation)))
        XCTAssertEqual(ToDoReview.action(for: item("\(evaluation):Post-conference for the formal observation of 2026-11-26")), .elevate(.appraisal(evaluation)))
        XCTAssertEqual(ToDoReview.action(for: item("\(draft):feedback")), .elevate(.visit(draft)))
        XCTAssertEqual(ToDoReview.action(for: item("\(conference):conference")), .elevate(.conference(conference)))
    }

    func testAKeyWithoutAnIdStaysOnTheWebsite() {
        XCTAssertEqual(ToDoReview.action(for: item("acknowledge:nope")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("nope:feedback")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("\(evaluation):")), .web)
        XCTAssertEqual(ToDoReview.action(for: item("nothing")), .web)
    }

    func testNoAppraisalStepIsApprovedFromTheLockScreen() {
        let steps = [item("\(draft):feedback"), item("\(conference):conference"), item("acknowledge:\(evaluation)")]
        XCTAssertTrue(ApprovalAlerts.fresh(in: steps, seen: []).isEmpty)
    }

    // MARK: Reading an appraisal

    private var appraisal: JSONValue {
        json("""
        {"allowed": true, "id": "\(evaluation)", "role": "appraiser", "kind": "Teacher", "employee": "Demo Teacher",
         "appraiser": "Maya Ellison (synthetic)", "campus": "Riverbend Elementary", "cycle": "2026-27", "status": "In progress",
         "framework": {"short": "T-TESS", "version": "2016", "levels": [{"name": "Distinguished", "rank": 5}, {"name": "Proficient", "rank": 3}]},
         "steps": [{"step": "Goals written and agreed", "who": "Employee and appraiser", "done": true, "detail": "1 agreed, 1 in draft"}],
         "deadlines": {"items": [
           {"what": "Goal-setting and professional development plan approved", "due": "2026-09-24", "who": "Employee and appraiser", "status": "Met", "done": "2026-09-12"},
           {"what": "Post-conference for the formal observation of 2026-11-26", "due": "2026-12-11", "who": "Appraiser", "status": "Overdue",
            "observation": "\(visit)", "rule": {"title": "Post-conference within 10 working days", "says": "Held within 10 working days.", "citation": "19 TAC §150.1003(b)(5)"}},
           {"what": "End-of-year conference", "due": "2027-05-06", "who": "Appraiser and employee", "status": "Open"}]},
         "goals": [{"id": "g1", "kind": "Student growth", "statement": "Students grow.", "status": "Draft", "measure": null}],
         "conferences": [{"id": "c1", "kind": "Goal setting", "notes": "Agreed.", "held_at": "2026-09-12T15:40:00+00:00", "scheduled_at": null}],
         "visits": [{"id": "\(visit)", "kind": "Formal observation", "purpose": "Formal appraisal", "status": "Shared", "in_appraisal": true, "mine": true}],
         "domains": [{"name": "Planning", "dimensions": [
           {"code": "1.1", "name": "Standards and Alignment", "rating": null, "evidence": [], "applies_note": null},
           {"code": "1.2", "name": "Data and Assessment", "rating": {"rank": 3, "level": "Proficient", "rationale": "Checks at the door, acted on.", "not_applicable": false},
            "evidence": [{"counts": true}, {"counts": false}], "applies_note": null}]}],
         "growth": {"code": "SP", "label": "Student performance", "rating": null, "results": [{"id": "r1"}]},
         "responses": [{"at": "2026-11-30T15:40:00+00:00", "body": "Thank you.", "visit": "\(visit)"}],
         "second_appraisals": [], "summative_shared_at": null, "acknowledged_at": null}
        """)
    }

    func testAnAppraisalReadsItsStepsDatesAndRatings() {
        let card = Appraisal(json: appraisal)
        XCTAssertTrue(card.allowed)
        XCTAssertTrue(card.isAppraiser)
        XCTAssertTrue(card.open)
        XCTAssertEqual(card.framework, "T-TESS, 2016")
        XCTAssertEqual(card.levels.map(\.rank), [5, 3])
        XCTAssertEqual(card.openDeadlines.count, 2)
        XCTAssertEqual(card.deadlines[1].citation, "19 TAC §150.1003(b)(5)")
        XCTAssertEqual(card.dimensions.map(\.code), ["1.1", "1.2", "SP"])
        XCTAssertEqual(card.dimensions[1].evidence, 1)
        XCTAssertEqual(card.dimensions[2].evidence, 1)
        XCTAssertEqual(card.unrated.map(\.code), ["1.1", "SP"])
        XCTAssertEqual(card.answers.first?.visit, visit)
        XCTAssertEqual(card.goalKinds, ["Professional growth", "Student growth"])
    }

    func testTheOverduePostConferenceIsTheAppraisersNextStep() {
        let card = Appraisal(json: appraisal)
        XCTAssertTrue(card.next.mine)
        XCTAssertTrue(card.next.text.hasPrefix("Post-conference for the formal observation of 2026-11-26"))
        XCTAssertEqual(card.postConferenceDue?.observation, visit)
    }

    func testOnceItIsScheduledThePostConferenceIsNotAskedForAgain() {
        guard case var .object(members) = appraisal else { return XCTFail() }
        members["conferences"] = json("""
        [{"id": "c2", "kind": "Post-conference", "notes": null, "held_at": null, "scheduled_at": "2026-12-21T21:40:00+00:00"}]
        """)
        XCTAssertNil(Appraisal(json: .object(members)).postConferenceDue)
    }

    func testTheEmployeeSeesTheAppraiserOnFirstAndActsOnASharedSummative() {
        guard case var .object(members) = appraisal else { return XCTFail() }
        members["role"] = .string("employee")
        let waiting = Appraisal(json: .object(members))
        XCTAssertFalse(waiting.next.mine)
        XCTAssertEqual(waiting.next.who, "Maya Ellison (synthetic)")
        members["status"] = .string("Summative shared")
        let shared = Appraisal(json: .object(members))
        XCTAssertFalse(shared.open)
        XCTAssertTrue(shared.next.mine)
    }

    func testAPrincipalWritesPracticeAndCampusGoals() {
        guard case var .object(members) = appraisal else { return XCTFail() }
        members["kind"] = .string("Principal")
        XCTAssertEqual(Appraisal(json: .object(members)).goalKinds, ["Principal practice", "Campus goal"])
    }

    func testTheEmployeesCurrentAppraisalIsTheOpenOne() {
        let my = json("""
        {"appraisals": [{"id": "old", "current": false}, {"id": "\(evaluation)", "current": true}]}
        """)
        XCTAssertEqual(MyAppraisals.current(my), evaluation)
        XCTAssertNil(MyAppraisals.current(json("{\"appraisals\": []}")))
    }

    // MARK: What each step sends

    func testARatingNeedsALevelAndAReason() {
        let card = Appraisal(json: appraisal)
        let dimension = card.dimensions[0]
        XCTAssertNotNil(Appraisal.rateProblem(dimension, rank: nil, rationale: String(repeating: "x", count: 30)))
        XCTAssertNotNil(Appraisal.rateProblem(dimension, rank: 3, rationale: "Too short"))
        XCTAssertNil(Appraisal.rateProblem(dimension, rank: 3, rationale: "Six practice sheets at the door, acted on."))
        var optional = dimension
        optional.appliesNote = "Applies where the teacher teaches a tested subject."
        XCTAssertNil(Appraisal.rateProblem(optional, rank: nil, rationale: "Does not teach a tested subject this year."))
    }

    func testRatingArgumentsAreTheAppraisersOwnWords() {
        let args = Appraisal.rateArgs(evaluation: evaluation, code: "1.2", rank: 3, rationale: "  Checks at the door, acted on.  ")
        XCTAssertEqual(args["p_code"]?.string, "1.2")
        XCTAssertEqual(args["p_rank"]?.number, 3)
        XCTAssertEqual(args["p_rationale"]?.string, "Checks at the door, acted on.")
        XCTAssertEqual(args["p_not_applicable"]?.bool, false)
        let na = Appraisal.rateArgs(evaluation: evaluation, code: "1.1", rank: nil, rationale: "Does not apply this year.")
        XCTAssertEqual(na["p_not_applicable"]?.bool, true)
        XCTAssertTrue(na["p_rank"]?.isNull ?? false)
    }

    func testAgreeingAGoalAndWritingOne() {
        XCTAssertEqual(Appraisal.agreeArgs(goal: "g1")["p_fields"]?["status"]?.string, "Agreed")
        XCTAssertNotNil(Appraisal.goalProblem("Short"))
        let args = Appraisal.newGoalArgs(evaluation: evaluation, kind: "Professional growth", statement: " Plan a check for understanding. ", measure: " ")
        XCTAssertTrue(args["p_id"]?.isNull ?? false)
        XCTAssertEqual(args["p_fields"]?["statement"]?.string, "Plan a check for understanding.")
        XCTAssertTrue(args["p_fields"]?["measure"]?.isNull ?? false)
    }

    func testConferencesAreScheduledAndRecordedNeverInTheFuture() {
        let when = Date(timeIntervalSince1970: 1_800_000_000)
        let post = Appraisal.scheduleArgs(evaluation: evaluation, kind: "Post-conference", at: when, observation: visit)
        XCTAssertEqual(post["p_fields"]?["observation"]?.string, visit)
        XCTAssertEqual(post["p_fields"]?["scheduled_at"]?.string, ElevateTime.iso(when))
        let mid = Appraisal.scheduleArgs(evaluation: evaluation, kind: "Mid-year", at: when, observation: visit)
        XCTAssertNil(mid["p_fields"]?["observation"])
        let now = Date()
        XCTAssertNotNil(Appraisal.heldProblem(now.addingTimeInterval(3600), now: now))
        XCTAssertNil(Appraisal.heldProblem(now, now: now))
        let held = Appraisal.heldArgs(conference: conference, at: now, notes: "  ")
        XCTAssertTrue(held["p_fields"]?["notes"]?.isNull ?? false)
        XCTAssertEqual(Appraisal.moveArgs(conference: conference, to: when)["p_fields"]?["scheduled_at"]?.string, ElevateTime.iso(when))
    }

    func testTheEmployeeAnswersAVisitOrTheAppraisalAndAsksForASecondAppraisal() {
        XCTAssertNotNil(Appraisal.answerProblem(" "))
        XCTAssertEqual(Appraisal.answerArgs(evaluation: evaluation, visit: visit, body: "Thanks")["p_fields"]?["observation"]?.string, visit)
        XCTAssertEqual(Appraisal.answerArgs(evaluation: evaluation, visit: nil, body: "Thanks")["p_fields"]?["evaluation"]?.string, evaluation)
        XCTAssertNotNil(Appraisal.secondProblem("No"))
        XCTAssertTrue(Appraisal.secondArgs(evaluation: evaluation, visit: nil, reason: "The rating of 2.1")["p_observation"]?.isNull ?? false)
        XCTAssertEqual(Appraisal.secondArgs(evaluation: evaluation, visit: visit, reason: "The rating of 2.1")["p_observation"]?.string, visit)
    }

    // MARK: A visit's feedback

    func testAVisitDraftIsFinishedAndSharedByItsObserver() {
        let card = VisitFeedback(json: json("""
        {"allowed": true, "id": "\(draft)", "kind": "Walkthrough", "purpose": "Formative coaching", "employee": "Demo Teacher",
         "role": "observer", "status": "Draft", "target_days": 5, "notes": ["Nothing is named as working well."], "evidence": [],
         "feedback": {"observed": "Students labelled parts of a plant.", "working": null}}
        """))
        XCTAssertTrue(card.mayShare)
        XCTAssertTrue(card.next.mine)
        XCTAssertEqual(card.targetDays, 5)
        XCTAssertNil(card.shareProblem(observed: card.observed))
        XCTAssertNotNil(card.shareProblem(observed: "Short"))
        let args = VisitFeedback.saveArgs(draft, observed: "Seen.", working: "", improve: "Wait time.", matters: "")
        XCTAssertEqual(args["p_fields"]?["feedback"]?["improve"]?.string, "Wait time.")
        XCTAssertTrue(args["p_fields"]?["feedback"]?["working"]?.isNull ?? false)
    }

    func testASharedVisitIsNotEditedFromThePhone() {
        let card = VisitFeedback(json: json("""
        {"allowed": true, "id": "\(visit)", "role": "observer", "status": "Shared", "employee": "Demo Teacher", "feedback": {}}
        """))
        XCTAssertFalse(card.mayShare)
        XCTAssertFalse(card.next.mine)
    }
}
