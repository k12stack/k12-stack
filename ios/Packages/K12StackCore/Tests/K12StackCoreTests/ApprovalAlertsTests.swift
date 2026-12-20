import XCTest
@testable import K12StackCore

final class ApprovalAlertsTests: XCTestCase {
    private let invoice = WorkItem(source: "finance.needs_me", stack: "finance", key: "Approve an invoice:41",
                                   title: "Acme Supply invoice INV-20931", detail: "$1,190.75", due: nil, link: nil)
    private let requisition = WorkItem(source: "finance.needs_me", stack: "finance", key: "Approve a requisition:7",
                                       title: "Chromebook carts, $18,400", detail: "", due: nil, link: nil)
    private let leave = WorkItem(source: "people.absences", stack: "hr", key: "55", title: "Jane Doe, sick leave Dec 18",
                                 detail: "", due: nil, link: nil)
    private let other = WorkItem(source: "planning.approve", stack: "planning", key: "9", title: "Campus plan", detail: "", due: nil, link: nil)

    private func review(recommend: String?, tone: String, checks: [Bool?]) -> ToDoReview {
        let reasons = checks.enumerated().map { index, ok in
            #"{"name": "Check \#(index)", "ok": \#(ok.map { $0 ? "true" : "false" } ?? "null"), "text": "x"}"#
        }.joined(separator: ",")
        let rec = recommend.map { #""recommend": "\#($0)","# } ?? ""
        return ToDoReview(json: json(#"{"allowed": true, "review": {"facts": [["Vendor", "Acme Supply"]], "rec": {\#(rec) "tone": "\#(tone)", "verdict": "v", "summary": "s", "reasons": [\#(reasons)]}}}"#),
                          title: "t")
    }

    func testOnlyWhatThePhoneCanDecideAndHasNotShownIsNew() {
        // An invoice is Business and Finance's step, taken on the website, so the phone never offers it (0273).
        let fresh = ApprovalAlerts.fresh(in: [invoice, requisition, leave, other], seen: [leave.id])
        XCTAssertEqual(fresh.map(\.id), [requisition.id])
    }

    func testTheNotificationNamesTheKindOfAskOnly() {
        for item in [invoice, requisition, leave] {
            let words = ApprovalAlerts.words(for: item)
            let text = words.title + " " + words.body
            for private_ in ["Acme", "INV", "1,190", "Chromebook", "18,400", "Jane", "Dec 18", "41", "55"] {
                XCTAssertFalse(text.contains(private_), "\(private_) must not be on the lock screen")
            }
        }
        XCTAssertEqual(ApprovalAlerts.words(for: requisition).body, "A requisition is waiting for your approval.")
    }

    func testApproveGoesAheadOnlyWhenEveryCheckPasses() {
        guard case let .approve(call, args) = ApprovalAlerts.outcome(item: leave, review: review(recommend: "approve", tone: "ok", checks: [true, true])) else {
            return XCTFail("a clean leave request is approved")
        }
        XCTAssertEqual(call, .approve_absence)
        XCTAssertEqual(args, .object(["p_id": .string("55")]))
        if case .approve = ApprovalAlerts.outcome(item: leave, review: review(recommend: nil, tone: "ok", checks: [true])) {} else {
            XCTFail("leave with its checks passed and no pick from the stack")
        }
    }

    func testADepartmentsMoneyApprovalTakesFaceIDInTheApp() {
        XCTAssertFalse(ApprovalAlerts.approvesWithoutTheApp(requisition))
        XCTAssertTrue(ApprovalAlerts.approvesWithoutTheApp(leave))
        XCTAssertFalse(ApprovalAlerts.approvesWithoutTheApp(invoice))
        guard case let .review(why) = ApprovalAlerts.outcome(item: requisition, review: review(recommend: "approve", tone: "ok", checks: [true])) else {
            return XCTFail("a requisition is approved with Face ID in the app")
        }
        XCTAssertEqual(why, "Approving this takes Face ID. Open K12 Stack to approve it.")
    }

    func testAnythingLessIsLeftForTheApp() {
        let cases: [(WorkItem?, ToDoReview?)] = [
            (leave, review(recommend: nil, tone: "ok", checks: [true, nil])),        // something to look at
            (leave, review(recommend: nil, tone: "ok", checks: [])),                 // no checks ran
            (leave, review(recommend: "hold", tone: "ok", checks: [true])),
            (requisition, review(recommend: "decline", tone: "bad", checks: [false])),
            (leave, review(recommend: "approve", tone: "bad", checks: [true])),
            (leave, review(recommend: nil, tone: "warn", checks: [true])),
            (leave, nil),
            (nil, review(recommend: "approve", tone: "ok", checks: [true])),         // no longer waiting
            (leave, ToDoReview(json: json(#"{"allowed": false, "reason": "Not yours."}"#), title: "t")),
            (invoice, review(recommend: "approve", tone: "ok", checks: [true])),    // Business and Finance: the website
            (other, review(recommend: "approve", tone: "ok", checks: [true])),      // not decided on the phone
        ]
        for (item, review) in cases {
            guard case .review = ApprovalAlerts.outcome(item: item, review: review) else {
                return XCTFail("\(String(describing: item?.id)) must not be approved from a notification")
            }
        }
    }
}
