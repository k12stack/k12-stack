import XCTest
@testable import K12StackCore

/// Business and Finance on the phone (0254): coding a requisition, resolving an invoice exception, and the three
/// finance asks decided on the card itself. Each choice runs Finance's own function; the phone holds no rule.
final class FinanceNativeTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private func item(_ key: String) -> WorkItem {
        WorkItem(source: "finance.needs_me", stack: "finance", key: key, title: "", detail: "", due: nil, link: nil)
    }

    private var coding: RequisitionCoding {
        RequisitionCoding(json: json(#"""
        {"allowed": true, "id": "REQ-1009", "title": "Library books, Riverbend (demo)", "amount": 1840.00,
         "vendor": "Lone Star School Supply (demo)", "category": "Library books", "organization": "RBE", "funding": "Local",
         "status": "Needs coding", "note": "No rule.", "requested_by": "Demo HVAC Technician", "may_make_rule": true,
         "suggested": null,
         "accounts": [
           {"key": "INSTR", "name": "199-11-6399.00-999 Instructional supplies (demo)", "status": "Pending approval",
            "note": "Under contract.", "goes_on": true, "suggested": false, "state_ok": true},
           {"key": "BONDP", "name": "616-00-7911.00-999 Issuance of bonds (demo)", "status": "Stopped: over budget",
            "note": "$0.00 available in this account.", "goes_on": false, "suggested": false, "state_ok": true}],
         "next": {"who": "Accounts Payable", "mine": true, "text": "Choose the account."},
         "review": {"facts": [["Requisition", "REQ-1009"], ["Amount", "$1,840.00"]],
                    "rec": {"tone": "warn", "verdict": "Choose the account", "summary": "2 of 3 checks need your review.",
                            "reasons": [{"name": "Coding rule", "ok": null, "text": "No rule yet."}]}}}
        """#))
    }

    private var mismatch: InvoiceException {
        InvoiceException(json: json(#"""
        {"allowed": true, "id": "AP-7101", "status": "Match exception", "vendor": "Coastal HVAC Supply (demo)",
         "invoice_no": "CH-88347", "amount": 5480.00, "po": "PO-2301", "po_amount": 5120.00, "note": "Over the PO.",
         "ways": [{"how": "pay_po_price", "label": "Pay the PO price", "amount": 5120.00, "effect": "Pays $5,120.00."},
                  {"how": "accept_variance", "label": "Pay the invoice amount", "amount": 5480.00, "effect": "Pays $5,480.00."}],
         "recommend": "pay_po_price",
         "next": {"who": "Accounts Payable", "mine": true, "text": "Decide what to pay."},
         "review": {"facts": [["Billed", "$5,480.00"]],
                    "rec": {"tone": "warn", "verdict": "Pay the PO price", "summary": "1 of 2 checks need your review.", "recommend": "approve",
                            "reasons": [{"name": "Three-way match", "ok": null, "text": "Over the PO."}]}}}
        """#))
    }

    func testTheCodingCardReadsEveryAccountAndWhatEachWouldDo() throws {
        let card = coding
        XCTAssertTrue(card.allowed)
        XCTAssertEqual(card.accounts.map(\.key), ["INSTR", "BONDP"])
        XCTAssertEqual(card.startingAccount?.key, "INSTR", "With no suggestion, the first account the checks let through")
        XCTAssertEqual(card.next?.text, "Choose the account.")
        XCTAssertEqual(card.review?.verdict, "Choose the account")
        let held = try XCTUnwrap(card.account("BONDP"))
        XCTAssertTrue(RequisitionCoding.outcome(held).hasPrefix("It will be held: stopped: over budget."))
    }

    func testCodingItRunsCodeRequisitionWithTheAccountAndTheRule() throws {
        let card = coding
        let decision = card.decision(account: card.startingAccount, makeRule: true)
        XCTAssertEqual(decision.options.map(\.choice), [.approve, .hold])
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.call, .code_requisition)
        XCTAssertTrue(decision.option(.approve)?.effect.contains("rule for Library books") ?? false)
        XCTAssertNil(decision.option(.hold)?.call, "Hold only keeps it on the list")
        XCTAssertEqual(RequisitionCoding.args(id: "REQ-1009", account: "INSTR", makeRule: true, note: " "),
                       json(#"{"p_req": "REQ-1009", "p_account_key": "INSTR", "p_make_rule": true}"#))
        XCTAssertEqual(card.decision(account: nil, makeRule: false).options.map(\.choice), [.hold])
    }

    func testAnInvoiceExceptionOffersTheServersWaysAndAHoldWithAReason() throws {
        let card = mismatch
        XCTAssertFalse(card.isDuplicate)
        XCTAssertEqual(card.startingWay?.how, "pay_po_price")
        let decision = card.decision(way: card.startingWay)
        XCTAssertEqual(decision.recommended, .approve)
        XCTAssertEqual(decision.option(.approve)?.label, "Pay the PO price")
        XCTAssertTrue(decision.option(.hold)?.needsReason ?? false)
        XCTAssertTrue(decision.option(.approve)?.needsReason ?? false, "whoever settles it says why")
        XCTAssertEqual(InvoiceException.args(id: "AP-7101", option: try XCTUnwrap(decision.option(.approve)), way: card.startingWay, reason: "The quote says so"),
                       json(#"{"p_invoice": "AP-7101", "p_how": "pay_po_price", "p_note": "The quote says so"}"#))
        XCTAssertEqual(InvoiceException.args(id: "AP-7101", option: try XCTUnwrap(decision.option(.hold)), way: card.startingWay, reason: "Waiting on a corrected invoice"),
                       json(#"{"p_invoice": "AP-7101", "p_how": "hold", "p_note": "Waiting on a corrected invoice"}"#))
    }

    func testALikelyDuplicateRecommendsHolding() {
        let card = InvoiceException(json: json(#"""
        {"allowed": true, "id": "AP-7104", "status": "Possible duplicate", "vendor": "Coastal HVAC Supply (demo)",
         "invoice_no": "CH88213", "amount": 2500.00, "ways": [{"how": "not_duplicate", "label": "It is not a duplicate", "effect": "Sends it through the match."}],
         "recommend": "hold", "review": {"facts": [], "rec": {"tone": "bad", "verdict": "Hold it as a duplicate", "summary": "", "reasons": []}}}
        """#))
        XCTAssertTrue(card.isDuplicate)
        let decision = card.decision(way: card.startingWay)
        XCTAssertEqual(decision.recommended, .hold)
        XCTAssertEqual(decision.option(.hold)?.label, "Hold as a duplicate")
    }

    func testARefusedCardSaysWhy() {
        let card = InvoiceException(json: json(#"{"allowed": false, "reason": "No invoice AP-1 that you can resolve."}"#))
        XCTAssertFalse(card.allowed)
        XCTAssertNil(card.review)
        XCTAssertEqual(card.reason, "No invoice AP-1 that you can resolve.")
    }

    func testFinanceStepsAreTakenOnTheWebsite() {
        // Thomas, Dec 19: "Once it hits business and finance it's got to be on the site". The cards above stay in the
        // app for when a district chooses otherwise, but no to-do opens them.
        for key in ["Code a requisition:REQ-1009", "Resolve an exception:AP-7101", "Release a payment run:RUN-1124", "Verify bank details:V-1",
                    "Decide a budget transfer:BT-1", "Post a journal entry:JE-7", "Pay before it is late:AP-1"] {
            XCTAssertEqual(ToDoReview.action(for: item(key)), .web, key)
            XCTAssertNil(Decision.make(for: item(key), tone: "ok", recommend: "approve"), key)
        }
        XCTAssertEqual(ApprovalAlerts.fresh(in: [item("Approve an invoice:AP-1"), item("Decide a budget transfer:BT-1"),
                                                 item("Pay before it is late:AP-2"), item("Post a journal entry:JE-1")], seen: []), [])
    }
}
