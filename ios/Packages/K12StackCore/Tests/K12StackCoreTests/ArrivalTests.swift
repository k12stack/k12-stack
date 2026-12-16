import XCTest
@testable import K12StackCore

final class ArrivalTests: XCTestCase {
    func testWatchesOnlyMyOpenWorkOrdersWithAMapPoint() {
        let rbe = Campus(key: "RBE", name: "Roberts Elementary", latitude: 29.6, longitude: -95.6)
        let lms = Campus(key: "LMS", name: "Lake Middle", latitude: 29.5, longitude: -95.5)
        let noPoint = Campus(key: "FHS", name: "Fort High")
        let list = WorkOrderList(allowed: true, mine: [
            WorkOrder(id: "WO-1", title: "a", status: "Dispatched", campus: rbe, mine: true),
            WorkOrder(id: "WO-2", title: "b", status: "In progress", campus: rbe, mine: true),
            WorkOrder(id: "WO-3", title: "c", status: "On hold", campus: lms, mine: true),
            WorkOrder(id: "WO-4", title: "d", status: "Completed", campus: lms, mine: true),
            WorkOrder(id: "WO-5", title: "e", status: "Open", campus: noPoint, mine: true),
            WorkOrder(id: "WO-6", title: "f", status: "Open", campus: lms, mine: false),
        ])
        let plan = ArrivalPlan.campuses(from: list)
        XCTAssertEqual(plan.map(\.key), ["RBE"])
        XCTAssertEqual(plan.first?.workOrders, ["WO-1", "WO-2"])
    }

    func testSendsOnlyTheNumber() {
        XCTAssertEqual(ArrivalPlan.args("WO-1"), .object(["p_id": .string("WO-1")]))
    }
}
