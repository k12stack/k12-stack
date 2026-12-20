import XCTest
@testable import K12StackCore

final class WatchTests: XCTestCase {
    private let invoice = WorkItem(source: "finance.needs_me", stack: "finance", key: "Approve an invoice:41",
                                   title: "Acme Supply invoice INV-20931", detail: "$1,190.75", due: nil, link: nil)
    private let other = WorkItem(source: "planning.approve", stack: "planning", key: "9", title: "Campus plan", detail: "", due: nil, link: nil)
    private let leave = WorkItem(source: "people.absences", stack: "hr", key: "55", title: "Jane Doe, sick leave Dec 18", detail: "", due: nil, link: nil)
    private let requisition = WorkItem(source: "finance.needs_me", stack: "finance", key: "Approve a requisition:7",
                                       title: "Chromebook carts", detail: "", due: nil, link: nil)

    func testOnlyWhatThePhoneCanDecideGoesToTheWrist() {
        // An invoice is Business and Finance's (the website); a requisition takes Face ID in the app (0273).
        let list = WatchDesk.approvals(from: [invoice, requisition, other, leave])
        XCTAssertEqual(list.map(\.id), [leave.id])
        XCTAssertEqual(list.first?.heading, "Human Resource")
        XCTAssertEqual(list.first?.title, "Jane Doe, sick leave Dec 18")
    }

    func testUrgentMeansMineOpenAndPressing() {
        let list = WorkOrderList(allowed: true, mine: [
            WorkOrder(id: "WO-1", title: "Flooding", priority: "Emergency", status: "Dispatched", mine: true),
            WorkOrder(id: "WO-2", title: "Light out", priority: "Low", status: "Open", mine: true),
            WorkOrder(id: "WO-3", title: "Door", priority: "Medium", status: "In progress", sla: "At risk", mine: true),
            WorkOrder(id: "WO-4", title: "Roof", priority: "High", status: "Completed", mine: true),
        ])
        let jobs = WatchDesk.jobs(from: list)
        XCTAssertEqual(jobs.map(\.id), ["WO-1", "WO-3"])
        XCTAssertEqual(jobs.map(\.started), [false, true])
        XCTAssertEqual(WatchDesk.jobs(from: nil), [])
    }

    func testOnlyWellFormedChangesAreMade() {
        XCTAssertNil(WatchDesk.change(for: .start(workOrder: "WO-1; drop")))
        XCTAssertNil(WatchDesk.change(for: .close(workOrder: "WO-1", note: "   ")))
        XCTAssertNil(WatchDesk.change(for: .look))
        let start = WatchDesk.change(for: .start(workOrder: "WO-12"))
        XCTAssertEqual(start?.call, .update_work_order)
        XCTAssertEqual(start?.args, WorkOrderArgs.start("WO-12"))
        let close = WatchDesk.change(for: .close(workOrder: "WO-12", note: "  Replaced the ballast in room 104. "))
        XCTAssertEqual(close?.args, WorkOrderArgs.complete("WO-12", note: "Replaced the ballast in room 104."))
        XCTAssertEqual(WatchDesk.cleanNote(String(repeating: "a", count: 5000))?.count, WatchDesk.noteMost)
    }

    func testTheWireRoundTrips() throws {
        for ask in [WatchAsk.look, .approve(item: invoice.id), .start(workOrder: "WO-1"), .close(workOrder: "WO-1", note: "Done")] {
            XCTAssertEqual(WatchDesk.ask(from: try XCTUnwrap(WatchDesk.encode(ask))), ask)
        }
        let reply = WatchReply(done: true, message: "Approved.", snapshot: WatchSnapshot(approvals: [], jobs: [], approvalsOn: true))
        XCTAssertEqual(WatchDesk.reply(from: WatchDesk.encode(reply)), reply)
        XCTAssertNil(WatchDesk.ask(from: Data("{}".utf8)))
    }
}
