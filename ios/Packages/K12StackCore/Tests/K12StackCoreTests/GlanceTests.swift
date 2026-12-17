import XCTest
@testable import K12StackCore

final class GlanceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func item(_ key: String, _ title: String) -> WorkItem {
        WorkItem(source: "finance.needs_me", stack: "finance", key: key, title: title, detail: "$1,190.75", due: nil, link: nil)
    }

    private var orders: WorkOrderList {
        WorkOrderList(allowed: true, mine: [
            WorkOrder(id: "WO-1", title: "No cooling in room 104", status: "In progress", hoursLeft: 2,
                      campus: Campus(key: "RBE", name: "Roberts Elementary"), mine: true),
            WorkOrder(id: "WO-2", title: "Gym roof leak", status: "Open", hoursLeft: 30, mine: true),
            WorkOrder(id: "WO-3", title: "Broken door closer", status: "Open", hoursLeft: -5, mine: true),
            WorkOrder(id: "WO-4", title: "Done already", status: "Completed", mine: true),
        ])
    }

    func testTheWidgetGetsCountsOnly() throws {
        let glance = Glance(work: [item("41", "Acme Supply invoice INV-20931"), item("42", "Second approval")],
                            orders: orders, now: now)
        XCTAssertEqual(glance.waiting, 2)
        XCTAssertEqual(glance.openWorkOrders, 3)
        XCTAssertEqual(glance.dueSoon, 2, "one due in two hours and one already late")
        XCTAssertTrue(glance.hasWorkOrders)

        let text = String(decoding: glance.encoded(), as: UTF8.self)
        for private_ in ["Acme", "INV-20931", "1,190", "cooling", "Roberts", "WO-1", "104"] {
            XCTAssertFalse(text.contains(private_), "\(private_) must never reach the widget")
        }
        XCTAssertEqual(try XCTUnwrap(Glance.decode(glance.encoded())), glance)
    }

    func testSomeoneWithoutWorkOrdersSeesOnlyWhatIsWaiting() {
        let glance = Glance(work: [], orders: nil, now: now)
        XCTAssertFalse(glance.hasWorkOrders)
        XCTAssertEqual(glance.inline, "0 waiting")
        XCTAssertEqual(Glance(work: [], orders: orders, now: now).inline, "0 waiting · 3 work orders")
    }

    func testCountsNeverGoNegativeOrPastTheirWhole() {
        let glance = Glance(waiting: -2, openWorkOrders: 1, dueSoon: 9, hasWorkOrders: true, updated: now)
        XCTAssertEqual(glance.waiting, 0)
        XCTAssertEqual(glance.dueSoon, 1)
    }

    func testOldCountsAreMarkedOld() {
        let glance = Glance(waiting: 1, openWorkOrders: 0, dueSoon: 0, hasWorkOrders: false, updated: now)
        XCTAssertFalse(glance.isStale(at: now.addingTimeInterval(3600)))
        XCTAssertTrue(glance.isStale(at: now.addingTimeInterval(7 * 3600)))
    }

    func testTheLockScreenFollowsTheJobInProgressWithoutItsTitle() throws {
        let job = try XCTUnwrap(JobOnLockScreen.current(in: orders))
        XCTAssertEqual(job.id, "WO-1")
        XCTAssertEqual(job.campus, "Roberts Elementary")
        XCTAssertNil(JobOnLockScreen.current(in: nil))
        XCTAssertNil(JobOnLockScreen.current(in: WorkOrderList(allowed: true, mine: [
            WorkOrder(id: "WO-9", title: "x", status: "In progress", mine: false),
            WorkOrder(id: "WO-8", title: "y", status: "On hold", mine: true),
        ])), "only my own job, and only while it is in progress")
    }

    func testTheAppsOwnLinksOnlyMoveBetweenScreens() {
        XCTAssertEqual(AppLink(URL(string: "k12stack://waiting")!), .waiting)
        XCTAssertEqual(AppLink(URL(string: "k12stack://work-orders")!), .workOrders)
        XCTAssertEqual(AppLink(URL(string: "K12STACK://scan")!), .scan)
        XCTAssertEqual(AppLink(URL(string: "k12stack://work-order/WO-1047")!), .workOrder("WO-1047"))
        for bad in ["k12stack://setup?url=https://x.example&key=y", "https://example.com/waiting",
                    "k12stack://work-order/WO-1/close", "k12stack://work-order/..%2Fx", "k12stack://work-order",
                    "k12stack://approve/41"] {
            XCTAssertNil(AppLink(URL(string: bad)!), bad)
        }
        XCTAssertEqual(AppLink(URL(string: "k12stack://campus/RBE")!), .campus("RBE"))
        XCTAssertNil(AppLink(URL(string: "k12stack://campus/R%20BE")!))
        XCTAssertEqual(AppLink(URL(string: "k12stack://release/RUN-2026-031")!), .release("RUN-2026-031"))
        XCTAssertNil(AppLink(URL(string: "k12stack://release/RUN%202026")!))
        XCTAssertNil(AppLink(URL(string: "k12stack://release")!))
        for link in [AppLink.waiting, .workOrders, .scan, .workOrder("WO-7"), .campus("FHS"), .release("RUN-7")] {
            XCTAssertEqual(AppLink(link.url), link)
        }
    }
}
