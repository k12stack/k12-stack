import XCTest
@testable import K12StackCore

/// The decision card's choices: Approve, Hold or Decline, each running the stack's own function.
final class DecideTests: XCTestCase {
    private func item(_ source: String, _ key: String) -> WorkItem {
        WorkItem(source: source, stack: "", key: key, title: "", detail: "", due: nil, link: nil)
    }

    func testARequisitionHasAllThreeChoices() throws {
        let decision = try XCTUnwrap(Decision.make(for: item("finance.needs_me", "Approve a requisition:REQ-1004"), tone: "ok", recommend: "approve"))
        XCTAssertEqual(decision.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.call, .approve_requisition)
        XCTAssertEqual(decision.option(.hold)?.call, .decide_requisition)
        XCTAssertTrue(decision.option(.hold)?.needsReason ?? false)
        XCTAssertTrue(decision.option(.decline)?.needsReason ?? false)
    }

    func testEachChoiceSendsTheStacksOwnArguments() throws {
        let req = item("finance.needs_me", "Approve a requisition:REQ-1004")
        let decision = try XCTUnwrap(Decision.make(for: req, tone: "ok", recommend: nil))
        let approve = try XCTUnwrap(decision.option(.approve))
        let hold = try XCTUnwrap(decision.option(.hold))
        let decline = try XCTUnwrap(decision.option(.decline))
        XCTAssertEqual(Decision.args(approve, item: req, reason: ""), json(#"{"p_req": "REQ-1004"}"#))
        XCTAssertEqual(Decision.args(hold, item: req, reason: " Split it in two "),
                       json(#"{"p_req": "REQ-1004", "p_decision": "Returned", "p_reason": "Split it in two"}"#))
        XCTAssertEqual(Decision.args(decline, item: req, reason: "Already ordered"),
                       json(#"{"p_req": "REQ-1004", "p_decision": "Denied", "p_reason": "Already ordered"}"#))

        // A department's money approval takes Face ID (0273); returning or denying it does not.
        XCTAssertTrue(approve.faceID)
        XCTAssertFalse(hold.faceID || decline.faceID)
        // An invoice's approvals are Business and Finance's, taken on the website.
        XCTAssertNil(Decision.make(for: item("finance.needs_me", "Second approval:AP-7105"), tone: "ok", recommend: "approve"))

        let leave = item("people.absences", "6b1c9f1e-0000-0000-0000-000000000001")
        let absence = try XCTUnwrap(Decision.make(for: leave, tone: "warn", recommend: nil))
        let approveLeave = try XCTUnwrap(absence.option(.approve))
        let denyLeave = try XCTUnwrap(absence.option(.decline))
        XCTAssertEqual(Decision.args(approveLeave, item: leave, reason: ""), json(#"{"p_id": "6b1c9f1e-0000-0000-0000-000000000001"}"#))
        XCTAssertEqual(Decision.args(denyLeave, item: leave, reason: "Testing week"),
                       json(#"{"p_id": "6b1c9f1e-0000-0000-0000-000000000001", "p_note": "Testing week"}"#))
    }

    func testAStaffMilesReportIsApprovedOrReturnedWithAReason() throws {
        let report = item("finance.expense_reports", "ER-12")
        let decision = try XCTUnwrap(Decision.make(for: report, tone: "ok", recommend: nil))
        XCTAssertEqual(decision.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(decision.recommended, .approve)
        let approve = try XCTUnwrap(decision.option(.approve))
        let hold = try XCTUnwrap(decision.option(.hold))
        let back = try XCTUnwrap(decision.option(.decline))
        XCTAssertEqual(back.label, "Return")
        XCTAssertTrue(back.needsReason)
        XCTAssertNil(hold.call)
        XCTAssertEqual(Decision.args(approve, item: report, reason: ""), json(#"{"p_report": "ER-12", "p_approve": true}"#))
        XCTAssertEqual(Decision.args(back, item: report, reason: " Dec 4 was a personal trip "),
                       json(#"{"p_report": "ER-12", "p_approve": false, "p_note": "Dec 4 was a personal trip"}"#))
        XCTAssertEqual(Decision.done(back), "Sent back to the employee with your reason.")
    }

    func testAPayApplicationIsCertifiedApprovedOrReturnedWithAReason() throws {
        let certify = item("capital.pay_apps", "Certify:PA-1003")
        let card = try XCTUnwrap(Decision.make(for: certify, tone: "ok", recommend: "approve"))
        XCTAssertEqual(card.options.map(\.choice), [.approve, .hold, .decline])
        XCTAssertEqual(card.recommended, .approve)
        let yes = try XCTUnwrap(card.option(.approve))
        let back = try XCTUnwrap(card.option(.decline))
        XCTAssertEqual(yes.label, "Certify")
        XCTAssertEqual(yes.call, .certify_pay_app)
        XCTAssertNil(card.option(.hold)?.call)
        XCTAssertEqual(back.label, "Return")
        XCTAssertTrue(back.needsReason)
        XCTAssertEqual(Decision.args(yes, item: certify, reason: ""), json(#"{"p_id": "PA-1003"}"#))
        XCTAssertEqual(Decision.args(back, item: certify, reason: " Roofing is not in place yet "),
                       json(#"{"p_id": "PA-1003", "p_reason": "Roofing is not in place yet"}"#))
        XCTAssertEqual(Decision.done(yes), "Certified. It goes to the construction director next.")
        XCTAssertEqual(Decision.done(back), "Sent back to the project manager with your reason.")

        let approve = item("capital.pay_apps", "Approve:PA-1003")
        let second = try XCTUnwrap(Decision.make(for: approve, tone: "bad", recommend: "decline"))
        XCTAssertEqual(second.recommended, .decline)
        let ok = try XCTUnwrap(second.option(.approve))
        XCTAssertEqual(ok.call, .approve_pay_app)
        XCTAssertEqual(Decision.args(ok, item: approve, reason: ""), json(#"{"p_id": "PA-1003"}"#))
        XCTAssertEqual(Decision.done(ok), "Approved. Accounts Payable pays it next.")
        XCTAssertNil(Decision.make(for: item("capital.pay_apps", "Nudge:CC-101:enter"), tone: "ok", recommend: nil))
    }

    func testAHoldWithNoStepChangesNothingAndSaysSo() throws {
        let leave = try XCTUnwrap(Decision.make(for: item("people.absences", "A-1"), tone: "ok", recommend: nil))
        let hold = try XCTUnwrap(leave.option(.hold))
        XCTAssertNil(hold.call)
        XCTAssertNil(Decision.args(hold, item: item("people.absences", "A-1"), reason: ""))
        XCTAssertEqual(Decision.done(hold), "Held. It stays on your list.")
        XCTAssertNotNil(leave.note)
    }

    func testBusinessAndFinanceStepsAreOnTheWebsite() {
        for key in ["Approve an invoice:AP-1", "Second approval:AP-1", "Decide a budget transfer:BT-1", "Post a journal entry:JE-1",
                    "Pay before it is late:AP-1", "Code a requisition:REQ-1", "Resolve an exception:AP-1", "Release a payment run:RUN-1"] {
            XCTAssertNil(Decision.make(for: item("finance.needs_me", key), tone: "ok", recommend: "approve"), key)
            XCTAssertEqual(ToDoReview.action(for: item("finance.needs_me", key)), .web, key)
            XCTAssertEqual(OnTheWebsite.reason(for: "finance.needs_me", key: key), OnTheWebsite.businessAndFinance, key)
        }
        XCTAssertNil(OnTheWebsite.reason(for: "finance.needs_me", key: "Approve a requisition:REQ-1"))
        XCTAssertEqual(ToDoReview.action(for: item("finance.payment_release", "Release:RUN-1124")), .web)
        XCTAssertNil(Decision.make(for: item("finance.invoice_inbox", "Enter:IN-4"), tone: "ok", recommend: "approve"))
    }

    func testEachDepartmentMoneyApprovalTakesFaceID() throws {
        let pay = try XCTUnwrap(Decision.make(for: item("capital.pay_apps", "Certify:PA-1"), tone: "ok", recommend: "approve"))
        XCTAssertTrue(try XCTUnwrap(pay.option(.approve)).faceID)
        XCTAssertFalse(try XCTUnwrap(pay.option(.decline)).faceID)
        let report = try XCTUnwrap(Decision.make(for: item("finance.expense_reports", "ER-1"), tone: "ok", recommend: "approve"))
        XCTAssertTrue(try XCTUnwrap(report.option(.approve)).faceID)
        let leave = try XCTUnwrap(Decision.make(for: item("people.absences", "A-1"), tone: "ok", recommend: "approve"))
        XCTAssertFalse(try XCTUnwrap(leave.option(.approve)).faceID, "leave moves no money")
    }

    func testTheChecksDecideWhenTheStackGivesNoPick() {
        let all = Decision.make(for: item("finance.needs_me", "Approve a requisition:R"), tone: nil, recommend: nil)?.options ?? []
        XCTAssertEqual(Decision.pick(tone: "ok", recommend: nil, options: all), .approve)
        XCTAssertEqual(Decision.pick(tone: "warn", recommend: nil, options: all), .hold)
        XCTAssertEqual(Decision.pick(tone: "bad", recommend: nil, options: all), .decline)
        XCTAssertEqual(Decision.pick(tone: "ok", recommend: "decline", options: all), .decline)
        XCTAssertEqual(Decision.pick(tone: "ok", recommend: "something else", options: all), .approve)
    }

    func testOtherToDosAreNotDecidedOnThePhone() {
        XCTAssertNil(Decision.make(for: item("facilities.assign", "WO-1"), tone: "ok", recommend: nil))
        XCTAssertNil(Decision.make(for: item("transportation.reports", "tr-report:R-1"), tone: "ok", recommend: nil))
    }

    func testTheReviewCarriesTheStacksPick() {
        let review = ToDoReview(json: json(#"{"allowed": true, "review": {"facts": [], "rec": {"tone": "bad", "recommend": "decline", "reasons": []}}}"#), title: "R")
        XCTAssertEqual(review.recommend, "decline")
    }
}
