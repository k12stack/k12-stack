import XCTest
@testable import K12StackCore

final class ReleaseTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let facts = #"""
    {"run": "RUN-1124", "status": "Draft", "total": 175980, "total_text": "$175,980.00", "run_date": "2026-12-16",
     "made_by": "Demo AP Manager", "holds": [], "approvals_in_place": true, "ready": true, "reason": null,
     "invoices": [
       {"id": "AP-7105", "vendor": "Coastal Mechanical", "invoice_no": "CM-1", "amount_text": "$84,250.00",
        "entered": "Demo AP Clerk", "approved": "Demo AP Manager", "needs_second": true, "second": "Demo Operations Chief"},
       {"id": "AP-7106", "vendor": "Coastal Mechanical", "invoice_no": "CM-2", "amount_text": "$91,730.00",
        "entered": "Demo AP Clerk", "approved": "Demo AP Manager", "needs_second": false, "second": null}]}
    """#

    private func challenge(payload: String, facts: String? = nil, allowed: Bool = true) -> JSONValue {
        json(#"{"allowed": \#(allowed), "challenge": "6f1d7c2e-9a1b-4c3d-8e4f-0a1b2c3d4e5f", "payload": "\#(payload)", "#
             + #""expires_at": "2026-12-16T21:30:00.123456+00:00", "face_id": "Release RUN-1124: $175,980.00 to Coastal Mechanical", "facts": "#
             + (facts ?? self.facts) + "}")
    }

    private let payload = "k12stack-release-v1|a0000000-0000-0000-0000-000000000001|RUN-1124|175980.00|AP-7105,AP-7106|abc|1797000000"

    func testTheReleaseShowsEachInvoiceAndWhoApprovedIt() throws {
        let read = try XCTUnwrap(ReleaseFacts(json: json(facts)))
        XCTAssertTrue(read.ready)
        XCTAssertEqual(read.summary, "2 invoices, $175,980.00")
        XCTAssertEqual(read.invoices[0].approvals, "Entered by Demo AP Clerk · Approved by Demo AP Manager · Second approval by Demo Operations Chief")
        XCTAssertEqual(read.invoices[1].approvals, "Entered by Demo AP Clerk · Approved by Demo AP Manager")
    }

    func testAnInvoiceWithoutItsApprovalsKeepsFaceIDAway() throws {
        let missing = facts.replacingOccurrences(of: #""second": "Demo Operations Chief""#, with: #""second": null"#)
        let read = try XCTUnwrap(ReleaseFacts(json: json(missing)))
        XCTAssertFalse(read.ready, "the phone does not offer Face ID even if the district said ready")
        XCTAssertEqual(read.invoices[0].approvals.hasSuffix("Waiting on a second approval"), true)
        let held = facts.replacingOccurrences(of: #""holds": []"#, with: #""holds": ["Coastal Mechanical: bank details changed"]"#)
        XCTAssertFalse(try XCTUnwrap(ReleaseFacts(json: json(held))).ready)
    }

    func testTheChallengeMustBeForThisRunAndItsInvoices() throws {
        let ok = try XCTUnwrap(ReleaseChallenge(json: challenge(payload: payload), run: "RUN-1124"))
        XCTAssertEqual(ok.message, Data(payload.utf8))
        XCTAssertEqual(ok.faceIDReason, "Release RUN-1124: $175,980.00 to Coastal Mechanical")
        XCTAssertNotNil(ok.expiresAt)
        XCTAssertTrue(ok.isExpired(at: Date(timeIntervalSince1970: 1_900_000_000)))
        XCTAssertNil(ReleaseChallenge(json: challenge(payload: payload), run: "RUN-9999"), "another run")
        XCTAssertNil(ReleaseChallenge(json: challenge(payload: payload.replacingOccurrences(of: "AP-7105,AP-7106", with: "AP-7105")), run: "RUN-1124"),
                     "the invoices it names must be the ones shown")
        XCTAssertNil(ReleaseChallenge(json: challenge(payload: "something else|x|RUN-1124|1|AP-7105,AP-7106|n|1"), run: "RUN-1124"))
        XCTAssertNil(ReleaseChallenge(json: challenge(payload: payload, allowed: false), run: "RUN-1124"))
    }

    func testOnlyAKeyAndASignatureOfTheRightShapeAreSent() throws {
        let key = Data([0x04] + Array(repeating: 1, count: 64))
        let args = try XCTUnwrap(PaymentRelease.registerArgs(publicKey: key, device: "Thomas's iPhone", replaces: nil))
        XCTAssertEqual(args["p_public_key"]?.string, key.base64EncodedString())
        XCTAssertNil(args["p_replaces"])
        XCTAssertNil(PaymentRelease.registerArgs(publicKey: Data(repeating: 4, count: 33), device: "x", replaces: nil), "a compressed key is not sent")
        let body = try XCTUnwrap(PaymentRelease.body(challenge: "c-1", signature: Data(repeating: 7, count: 64)))
        XCTAssertEqual(body.object?.keys.sorted(), ["challenge", "signature"])
        XCTAssertNil(PaymentRelease.body(challenge: "c-1", signature: Data(repeating: 7, count: 70)), "a DER signature is not what the service checks")
    }

    func testAReleaseOnTheToDoListIsTakenOnTheWebsite() {
        func item(_ source: String, _ key: String) -> WorkItem {
            WorkItem(source: source, stack: "finance", key: key, title: "", detail: "", due: nil, link: nil)
        }
        // Thomas, Dec 19: "Releasing the payment should be done on the website."
        XCTAssertEqual(ToDoReview.action(for: item("finance.payment_release", "Release:RUN-1124")), .web)
        XCTAssertEqual(OnTheWebsite.reason(for: "finance.payment_release"), OnTheWebsite.businessAndFinance)
        XCTAssertEqual(PaymentRelease.run(fromKey: "Approve:RUN-1"), nil)
    }

    func testThisPhonesKeyIsFoundOnThePersonsList() {
        let status = ReleaseKeyStatus(json: json(#"""
        {"may_release": true, "wait_hours": 24, "keys": [
          {"id": "k-1", "device": "Old iPhone", "usable_from": "2026-12-01T10:00:00+00:00", "ready": true},
          {"id": "k-2", "device": "Thomas's iPhone", "usable_from": "2026-12-17T21:00:00.5+00:00", "ready": false}]}
        """#))
        XCTAssertTrue(status.mayRelease)
        XCTAssertEqual(status.phone("k-2")?.ready, false)
        XCTAssertNotNil(status.phone("k-2")?.usableFrom)
        XCTAssertNil(status.phone("k-3"))
        XCTAssertNil(status.phone(nil))
    }

    // MARK: A newly added phone's wait, on the phone (2026-12-17)

    func testTheReminderIsSetForTheEndOfTheWait() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let later = now.addingTimeInterval(6 * 3600)
        XCTAssertEqual(PaymentRelease.reminderDate(until: later, now: now), later)
        XCTAssertNil(PaymentRelease.reminderDate(until: now.addingTimeInterval(30), now: now))
        XCTAssertNil(PaymentRelease.reminderDate(until: now.addingTimeInterval(-60), now: now))
        XCTAssertNil(PaymentRelease.reminderDate(until: nil, now: now))
        XCTAssertEqual(PaymentRelease.reminderID(run: "RUN-7"), "k12.release.RUN-7")
    }

    func testTheScreenLooksAgainWhenTheWaitEnds() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(PaymentRelease.recheckAfter(until: now.addingTimeInterval(120), now: now), 125)
        XCTAssertEqual(PaymentRelease.recheckAfter(until: now.addingTimeInterval(20 * 3600), now: now), 3600)
        XCTAssertEqual(PaymentRelease.recheckAfter(until: now.addingTimeInterval(-600), now: now), 5)
        XCTAssertNil(PaymentRelease.recheckAfter(until: nil, now: now))
    }
}
