import XCTest
@testable import K12StackCore

/// The Project Management Stack's screens on the phone (0284): the readers' answers, the words each screen says, the
/// forms' arguments for the stack's own functions, and a pay application's row opening the Face ID card the phone
/// already has.
final class ProjectsScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testMoneyReadsTheSameInEveryRegion() {
        XCTAssertEqual(ProjectsScreens.dollars(28_219_500), "$28,219,500")
        XCTAssertEqual(ProjectsScreens.dollars(-62_000), "-$62,000")
        XCTAssertEqual(ProjectsScreens.dollars(999), "$999")
        XCTAssertEqual(ProjectsScreens.dollars(3_693_600.5, cents: true), "$3,693,600.50")
        XCTAssertEqual(ProjectsScreens.big(36_100_000), "$36.1M")
        XCTAssertEqual(ProjectsScreens.big(110_000_000), "$110M")
        XCTAssertEqual(ProjectsScreens.big(480_000), "$480K")
        XCTAssertEqual(ProjectsScreens.big(1_250_000_000), "$1.3B")
        XCTAssertEqual(ProjectsScreens.big(2_500), "$2,500")
        XCTAssertEqual(ProjectsScreens.percent(28_219_500, of: 36_100_000), 78)
        XCTAssertEqual(ProjectsScreens.percent(5, of: 0), 0)
        XCTAssertEqual(ProjectsScreens.dueWords(daysLeft: -3), "3 days past due")
        XCTAssertEqual(ProjectsScreens.dueWords(daysLeft: 0), "Due today")
        XCTAssertEqual(ProjectsScreens.dueWords(daysLeft: 24), "Due in 24 days")
    }

    func testTheOverviewAddsUpTheProgramAndSaysWhatIsWaiting() {
        let overview = ProjectsScreens.Overview(json: json(#"""
        {"allowed": true,
         "totals": {"authorized": 110000000, "sold": 79000000, "budgeted": 65880000, "committed": 32589500, "spent": 12633600, "projects": 1},
         "propositions": [{"id": "DEMO-A", "name": "Proposition A: schools and renovations", "authorized": 100000000, "sold": 75000000,
                           "budgeted": 62330000, "committed": 30069500, "spent": 10118600}],
         "projects": [{"id": "CP-DEMO1", "name": "Riverbend Elementary renovation", "phase": "Construction", "location": "Riverbend Elementary (demo)",
                       "delivery_method": "Construction manager at risk", "manager": "Demo Construction Director", "starts": "2026-06-04",
                       "substantial_completion": "2028-06-13", "budget": 36100000, "committed": 28219500, "spent": 9638600}],
         "waiting": {"change_orders": 2, "change_orders_board": 0, "pay_apps_certify": 1, "pay_apps_approve": 0,
                     "rfis_open": 3, "rfis_overdue": 1, "submittals_review": 2}}
        """#))
        XCTAssertTrue(overview.allowed)
        XCTAssertEqual(overview.soldPercent, 72)
        XCTAssertEqual(overview.propositions[0].spentOfAuthorized, 10)
        let project = overview.projects[0]
        XCTAssertEqual(project.location, "Riverbend Elementary")
        XCTAssertEqual(project.uncommitted, 7_880_500)
        XCTAssertEqual(project.line, "Construction · 78% committed · 27% spent")
        XCTAssertEqual(overview.waiting.sentences, [
            "2 change orders wait for approval.",
            "1 pay application waits to be certified.",
            "1 RFI is past due for an answer.",
            "2 submittals wait for review.",
        ])
    }

    func testARefusalSaysWhyAndHoldsNoRows() {
        let overview = ProjectsScreens.Overview(json: json(#"{"allowed": false, "reason": "Bond program records are open to Construction and Business and Finance staff. Ask the Director of Construction if your work needs them."}"#))
        XCTAssertFalse(overview.allowed)
        XCTAssertTrue(overview.reason?.hasPrefix("Bond program records") == true)
        XCTAssertTrue(overview.projects.isEmpty)
        XCTAssertEqual(overview.waiting.sentences, ["Nothing is waiting on the bond program right now."])
    }

    func testProjectsGroupByPhaseAndTheFormNeedsEveryChoice() {
        let list = ProjectsScreens.ProjectList(json: json(#"""
        {"allowed": true, "may_add": true,
         "projects": [{"id": "CP-2", "name": "Roof", "phase": "Procurement", "budget": 1, "committed": 0, "spent": 0},
                      {"id": "CP-1", "name": "Renovation", "phase": "Construction", "budget": 1, "committed": 0, "spent": 0},
                      {"id": "CP-3", "name": "Addition", "phase": "Design", "budget": 1, "committed": 0, "spent": 0}],
         "programs": [{"id": "DEMO-BOND", "name": "Demo Bond Program"}],
         "campuses": [{"key": "RBE", "name": "Riverbend Elementary (demo)"}],
         "delivery_methods": ["Competitive sealed proposals", "Construction manager at risk"]}
        """#))
        XCTAssertEqual(list.byPhase.map(\.phase), ["Design", "Procurement", "Construction"])
        XCTAssertEqual(list.campuses[0].label, "Riverbend Elementary")
        var draft = ProjectsScreens.ProjectDraft(list: list)
        XCTAssertEqual(draft.program, "DEMO-BOND", "One program is picked for the person")
        XCTAssertEqual(draft.problem, "Name the project.")
        XCTAssertNil(draft.args)
        draft.name = "  Playground shade "
        draft.campus = "RBE"
        XCTAssertEqual(draft.problem, "Pick the delivery method (Gov't Code 2269).")
        draft.deliveryMethod = "Competitive sealed proposals"
        draft.starts = "2027-03-01"
        draft.substantialCompletion = "2027-01-01"
        XCTAssertEqual(draft.problem, "Substantial completion comes after the start.")
        draft.substantialCompletion = "2027-08-01"
        XCTAssertEqual(draft.args, .object(["p_program": .string("DEMO-BOND"), "p_name": .string("Playground shade"),
                                            "p_location_key": .string("RBE"), "p_delivery_method": .string("Competitive sealed proposals"),
                                            "p_starts": .string("2027-03-01"), "p_substantial_completion": .string("2027-08-01")]))
        XCTAssertEqual(ProjectsScreens.phaseState("Design", current: "Construction"), "done")
        XCTAssertEqual(ProjectsScreens.phaseState("Construction", current: "Construction"), "now")
        XCTAssertEqual(ProjectsScreens.phaseState("Closeout", current: "Construction"), "later")
    }

    private let payApps = #"""
    {"allowed": true, "to_certify": 1, "to_approve": 0, "in_ap": 1, "in_ap_amount": 3800000, "past_due": 0,
     "retainage_held": 609400, "may_enter": true,
     "contracts": [{"id": "CC-100", "project": "CP-DEMO1", "vendor": "Gulf Coast Builders (demo)", "contract_key": "K-CMAR-1",
                    "kind": "Construction", "status": "Active", "original": 28000000, "approved_changes": 219500,
                    "pending_changes": 420000, "revised": 28219500, "change_pct": 0.8, "cap_applies": true, "billed": 12188000,
                    "pct_complete": 43.2, "retainage_pct": 5, "retainage_held": 609400, "paid": 7778600, "open": true, "lines": null},
                   {"id": "CC-101", "project": "CP-DEMO2", "vendor": "Design Partners", "contract_key": "K-AE-2", "kind": "Professional services",
                    "status": "Final accepted", "original": 900000, "approved_changes": 0, "pending_changes": 0, "revised": 900000,
                    "change_pct": 0, "cap_applies": false, "billed": 0, "pct_complete": 0, "retainage_pct": 0, "retainage_held": 0,
                    "paid": 0, "open": false}],
     "pay_apps": [{"id": "PA-502", "number": 3, "kind": "Progress", "cc": "CC-100", "project": "CP-DEMO1", "project_name": "Riverbend",
                   "vendor": "Gulf Coast Builders (demo)", "period_to": "2026-12-11", "work_to_date": 12188000, "stored_to_date": 0,
                   "retainage_pct": 5, "retainage_to_date": 609400, "amount_due": 3800000, "status": "Approved", "invoice": "AP-7109",
                   "invoice_status": "Ready for approval", "due_on": "2027-01-14", "days_left": 24, "paid": false,
                   "next": "Accounts Payable has it as invoice AP-7109 (ready for approval).", "decide": null},
                  {"id": "PA-504", "number": 1, "kind": "Progress", "cc": "CC-101", "project": "CP-DEMO2", "project_name": "Lakeview",
                   "vendor": "Design Partners", "status": "Submitted", "amount_due": 40000, "due_on": "2026-12-18", "days_left": -3,
                   "paid": false, "next": "Waiting on you to certify that the work billed is in place.",
                   "decide": {"source": "capital.pay_apps", "key": "Certify:PA-504", "title": "Certify pay application PA-504",
                              "detail": "Design Partners · Lakeview · $40,000.00"}}]}
    """#

    func testAPayApplicationTheStepIsMineOpensTheCardThePhoneAlreadyHas() {
        let board = ProjectsScreens.PayAppBoard(json: json(payApps))
        XCTAssertEqual(board.mineFirst.map(\.id), ["PA-504", "PA-502"])
        let mine = board.mineFirst[0]
        XCTAssertEqual(mine.decide?.source, "capital.pay_apps")
        XCTAssertEqual(mine.decide?.key, "Certify:PA-504")
        XCTAssertEqual(mine.decide?.id, "capital.pay_apps|Certify:PA-504", "the same id the to-do list gives it")
        XCTAssertEqual(mine.decideLabel, "Certify it")
        XCTAssertEqual(mine.promptPay, "3 days past due")
        XCTAssertEqual(mine.promptTone, "bad")
        let ap = board.mineFirst[1]
        XCTAssertNil(ap.decide)
        XCTAssertNil(ap.decideLabel)
        XCTAssertEqual(ap.promptPay, "Due in 24 days")
        XCTAssertEqual(ap.vendor, "Gulf Coast Builders")
        XCTAssertEqual(board.openContracts.map(\.id), ["CC-100"])
        XCTAssertTrue(board.mayEnter)
        XCTAssertNil(ProjectsScreens.workItem(json(#"{"source": "capital.pay_apps", "key": ""}"#)))
    }

    func testTheTwentyFivePercentRuleAppliesFromOneMillion() {
        let board = ProjectsScreens.PayAppBoard(json: json(payApps))
        XCTAssertEqual(board.contracts[0].capWords, "Changes add 0.8% of the 25% allowed (Tex. Educ. Code 44.0411).")
        XCTAssertEqual(board.contracts[0].capTone, "ok")
        XCTAssertEqual(board.contracts[1].capWords, "Under $1 million, so the 25 percent limit does not apply.")
    }

    func testChangeOrdersPutTheWaitingOnesFirstAndSayWhoHasThem() {
        let board = ProjectsScreens.ChangeOrderBoard(json: json(#"""
        {"allowed": true, "waiting": 1, "waiting_amount": 420000, "needs_board": 0, "approved": 1, "approved_amount": -62000,
         "contracts": [],
         "change_orders": [{"id": "CO-301", "number": 2, "cc": "CC-100", "project": "CP-DEMO1", "title": "Substitute LVT", "reason": "Value engineering",
                            "amount": -62000, "days": 0, "status": "Approved", "next": "Approved. The contract and the project budget carry it."},
                           {"id": "CO-303", "number": 4, "cc": "CC-100", "project": "CP-DEMO1", "title": "Added secure vestibule", "reason": "Owner request",
                            "amount": 420000, "days": 21, "status": "Pending approval",
                            "next": "Waiting on Demo Construction Director to approve it."}]}
        """#))
        XCTAssertEqual(board.waitingFirst.map(\.id), ["CO-303", "CO-301"])
        XCTAssertEqual(board.waitingFirst[0].amountWords, "+$420,000")
        XCTAssertEqual(board.waitingFirst[1].amountWords, "-$62,000 (a deduct)")
        XCTAssertEqual(board.waitingFirst[0].next, "Waiting on Demo Construction Director to approve it.")
        XCTAssertEqual(board.waitingFirst[0].tone, "warn")
    }

    private let rfis = #"""
    {"allowed": true, "may_log": true, "open_rfis": 2, "overdue_rfis": 1, "in_review": 1, "returned": 1,
     "projects": [{"id": "CP-DEMO1", "name": "Riverbend", "cc": "CC-100"}, {"id": "CP-DEMO3", "name": "Roof", "cc": null}],
     "balls": ["Architect", "Engineer", "District", "Contractor"],
     "reviews": ["Approved", "Approved as noted", "Revise and resubmit", "Rejected"],
     "rfis": [{"id": "RFI-104", "project": "CP-DEMO1", "subject": "Curb heights", "question": "Which governs?", "status": "Open",
               "ball_in_court": "Architect", "due_on": "2026-12-27", "overdue": false, "cost_impact": false, "schedule_impact": false},
              {"id": "RFI-101", "told": "Emailed marisol@builders.example on Dec 21", "project": "CP-DEMO1", "subject": "Storm drain", "question": "Lower storm?", "answer": "Lower it.",
               "status": "Answered", "ball_in_court": "Contractor", "cost_impact": true, "schedule_impact": true, "may_add": true,
               "files": [{"title": "Storm drain sketch", "path": "00000000-0000-0000-0000-000000000001/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.pdf"}]},
              {"id": "RFI-102", "project": "CP-DEMO1", "subject": "Flooring", "question": "Detail?", "status": "Open",
               "ball_in_court": "Architect", "due_on": "2026-12-15", "overdue": true}],
     "submittals": [{"id": "SUB-100", "project": "CP-DEMO1", "spec_section": "03 30 00", "title": "Concrete", "revision": 0, "status": "Approved",
                     "ball_in_court": "District"},
                    {"id": "SUB-103", "project": "CP-DEMO1", "spec_section": "08 71 00", "title": "Hardware", "revision": 1, "status": "Submitted",
                     "ball_in_court": "Architect", "due_on": "2026-12-28", "overdue": false}]}
    """#

    func testRFIsPutWhatIsLateFirstAndSayWhoOwesTheAnswer() {
        let board = ProjectsScreens.RFIBoard(json: json(rfis))
        XCTAssertEqual(board.rfisInOrder.map(\.id), ["RFI-102", "RFI-104", "RFI-101"])
        XCTAssertEqual(board.rfisInOrder[0].next, "Past due: the architect owes the answer by Dec 15, 2026.")
        XCTAssertEqual(board.rfisInOrder[2].next, "Answered. The contractor has it; close it once the answer is built.")
        XCTAssertEqual(board.rfisInOrder[2].impacts, "May change cost and schedule")
        XCTAssertEqual(board.submittalsInOrder.map(\.id), ["SUB-103", "SUB-100"])
        XCTAssertEqual(board.submittalsInOrder[0].next, "In review with the architect by Dec 28, 2026.")
        XCTAssertEqual(board.contract(for: "CP-DEMO1"), "CC-100")
        XCTAssertNil(board.contract(for: "CP-DEMO3"))
        // The newest email to the contractor (0806)
        XCTAssertEqual(board.rfisInOrder[2].told, "Emailed marisol@builders.example on Dec 21")
        XCTAssertNil(board.rfisInOrder[0].told)
        // Files on a question (0783)
        XCTAssertEqual(board.rfisInOrder[2].files.map(\.title), ["Storm drain sketch"])
        XCTAssertTrue(board.rfisInOrder[2].files[0].canOpen && board.rfisInOrder[2].mayAdd)
        XCTAssertTrue(board.rfisInOrder[0].files.isEmpty)
        let args = ProjectsScreens.fileArgs(about: "question", ref: "RFI-101", document: "d1", caption: " ")
        XCTAssertEqual(args["p_about"]?.string, "question")
        XCTAssertEqual(args["p_caption"], .null)
    }

    func testTheFormsBuildTheStacksOwnArguments() {
        var rfi = ProjectsScreens.RFIDraft()
        XCTAssertEqual(rfi.problem, "Pick the project.")
        rfi.project = "CP-DEMO1"
        rfi.subject = "Canopy base plate"
        XCTAssertEqual(rfi.problem, "Ask the question.")
        rfi.question = "Which bolt pattern?"
        rfi.ball = "Engineer"
        rfi.scheduleImpact = true
        XCTAssertEqual(rfi.args(cc: "CC-100"), .object(["p_project": .string("CP-DEMO1"), "p_subject": .string("Canopy base plate"),
                                                         "p_question": .string("Which bolt pattern?"), "p_ball": .string("Engineer"),
                                                         "p_cost": .bool(false), "p_schedule": .bool(true), "p_cc": .string("CC-100")]))
        var sub = ProjectsScreens.SubmittalDraft()
        sub.project = "CP-DEMO1"
        sub.title = "Signage"
        XCTAssertEqual(sub.problem, "Give the spec section, like 08 71 00.")
        sub.spec = "10 14 00"
        sub.dueOn = "2027-01-04"
        XCTAssertEqual(sub.args(cc: nil), .object(["p_project": .string("CP-DEMO1"), "p_spec": .string("10 14 00"),
                                                    "p_title": .string("Signage"), "p_due_on": .string("2027-01-04")]))
        XCTAssertNil(ProjectsScreens.answerArgs(id: "RFI-104", answer: "  ", close: false))
        XCTAssertEqual(ProjectsScreens.answerArgs(id: "RFI-104", answer: "18 in. governs", close: true),
                       .object(["p_id": .string("RFI-104"), "p_answer": .string("18 in. governs"), "p_close": .bool(true)]))
        XCTAssertNil(ProjectsScreens.reviewArgs(id: "SUB-103", status: "Rejected", note: ""), "A rejection says what to change")
        XCTAssertEqual(ProjectsScreens.reviewArgs(id: "SUB-103", status: "Approved", note: ""),
                       .object(["p_id": .string("SUB-103"), "p_status": .string("Approved"), "p_note": .null]))
    }

    func testAnsweringAnRFIRunsThroughTheDecisionCard() {
        let board = ProjectsScreens.RFIBoard(json: json(rfis))
        let storm = board.rfis[1]
        let blank = ProjectsScreens.answerCard(storm, answer: "", close: false)
        XCTAssertEqual(blank.tone, "bad")
        XCTAssertFalse(blank.ready)
        XCTAssertEqual(ProjectsScreens.answerDecision(ready: blank.ready, close: false).options.map(\.choice), [.decline])
        let card = ProjectsScreens.answerCard(storm, answer: "Lower the storm line.", close: true)
        XCTAssertEqual(card.tone, "warn", "A cost or schedule impact asks for a look")
        XCTAssertEqual(card.title, "Answer and close RFI-101?")
        let decision = ProjectsScreens.answerDecision(ready: card.ready, close: true)
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.call, .answer_rfi)
    }

    func testReviewingASubmittalRunsThroughTheDecisionCard() {
        let board = ProjectsScreens.RFIBoard(json: json(rfis))
        let hardware = board.submittals[1]
        let returning = ProjectsScreens.reviewCard(hardware, status: "Revise and resubmit", note: "")
        XCTAssertEqual(returning.tone, "bad")
        let approved = ProjectsScreens.reviewCard(hardware, status: "Approved", note: "")
        XCTAssertEqual(approved.tone, "ok")
        XCTAssertEqual(approved.summary, "All 2 checks passed.")
        XCTAssertEqual(ProjectsScreens.reviewDecision(ready: approved.ready, status: "Approved").option(.approve)?.call, .review_submittal)
    }

    func testTheBoardReportNamesItsMonthAndSections() {
        let report = ProjectsScreens.BoardReport(json: json(#"""
        {"allowed": true, "months": ["2026-12-01", "2026-11-01"], "month": "2026-11-01",
         "sections": [{"item": "Change order", "title": "Change orders", "total": 281500,
                       "items": [{"on": "2026-11-28", "project": "CP-DEMO1", "project_name": "Riverbend", "ref": "CO-302",
                                  "description": "Revise storm drain", "amount": 96500, "board_action": null}]}]}
        """#))
        XCTAssertEqual(report.title, "Construction change orders and project budget adjustments, November 2026")
        XCTAssertEqual(report.sections[0].items[0].ref, "CO-302")
        XCTAssertEqual(ProjectsScreens.BoardReport.monthWords("2026-12-01"), "December 2026")
        XCTAssertEqual(ProjectsScreens.boardReportArgs(month: "2026-11-01"), .object(["p_month": .string("2026-11-01")]))
        XCTAssertEqual(ProjectsScreens.boardReportArgs(month: nil), .object([:]))
    }

    func testFundingIsReadOnlyAndSendsTheSaleToTheWebsite() {
        let funding = ProjectsScreens.Funding(json: json(#"""
        {"allowed": true, "record_sale": "Recording a bond sale is a Business and Finance step. Open it on the website to do this.",
         "programs": [{"id": "DEMO-BOND", "name": "Demo Bond Program", "kind": "Bond", "election_date": "2024-11-05", "board_action": null}],
         "sources": [{"id": "DEMO-A", "name": "Proposition A", "kind": "Bond proposition", "authorized": 100000000, "sold": 75000000, "budgeted": 62330000}],
         "sales": [{"id": "DEMO-2026A", "funding_source": "DEMO-A", "sale_date": "2026-06-04", "par": 30000000, "note": null}]}
        """#))
        XCTAssertTrue(funding.recordSale.hasSuffix("Open it on the website to do this."))
        XCTAssertEqual(funding.sources[0].unsold, 25_000_000)
        XCTAssertEqual(funding.sales[0].par, 30_000_000)
        XCTAssertEqual(funding.programs[0].electionDate, "2024-11-05")
    }

    func testAProjectCardSaysWhatNeedsSomeone() {
        let card = ProjectsScreens.ProjectCard(json: json(#"""
        {"allowed": true, "project": {"id": "CP-DEMO1", "name": "Riverbend", "phase": "Construction", "budget": 10, "committed": 5, "spent": 1},
         "lines": [{"cost_code": "02-100", "code_name": "Construction contract", "category": "Construction", "funding_source": "DEMO-A",
                    "budget": 30000000, "committed": 28219500, "spent": 7778600, "uncommitted": 1780500}],
         "commitments": [{"cost_code": "02-100", "funding_source": "DEMO-A", "what": "K-CMAR-1", "note": null, "amount": 28000000, "on": "2026-06-04"}],
         "history": [], "spending": [],
         "contracts": [{"id": "CC-100", "vendor": "Gulf Coast Builders", "status": "Active", "open": true,
                        "lines": [{"line": 1, "description": "General conditions", "cost_code": "02-100", "scheduled": 2100000, "billed": 1050000, "change_order": null},
                                  {"line": 10, "description": "CO-301: LVT", "cost_code": "02-100", "scheduled": -62000, "billed": -62000, "change_order": "CO-301"}]}],
         "change_orders": [{"id": "CO-303", "status": "Pending approval", "amount": 420000}],
         "pay_apps": [], "rfis": [{"id": "RFI-102", "status": "Open", "overdue": true, "ball_in_court": "Architect"}],
         "submittals": []}
        """#))
        XCTAssertEqual(card.project?.name, "Riverbend")
        XCTAssertEqual(card.commitments[0].detail, "02-100 · DEMO-A")
        XCTAssertEqual(card.contracts[0].lines.map(\.billedPercent), [50, 0])
        XCTAssertEqual(card.contracts[0].lines[1].changeOrder, "CO-301")
        XCTAssertEqual(card.nextSteps, ["1 change order is waiting.", "1 RFI is past due."])
        XCTAssertEqual(ProjectsScreens.projectArgs("CP-DEMO1"), .object(["p_id": .string("CP-DEMO1")]))
    }

    func testASaveSaysWhatHappened() {
        let ok = ProjectsScreens.saved(json(#"{"allowed": true, "id": "RFI-105"}"#), done: "logged.")
        XCTAssertTrue(ok.ok)
        XCTAssertEqual(ok.words, "RFI-105: logged.")
        let no = ProjectsScreens.saved(json(#"{"allowed": false, "reason": "Only Construction staff log RFIs."}"#), done: "logged.")
        XCTAssertFalse(no.ok)
        XCTAssertEqual(no.words, "Only Construction staff log RFIs.")
    }
}
