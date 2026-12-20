import XCTest
@testable import K12StackCore

final class SpotlightTests: XCTestCase {
    func testWorkOrdersAreFoundByNumberAndCampusOnly() {
        let list = WorkOrderList(allowed: true, mine: [
            WorkOrder(id: "WO-1047", title: "Leak over Ms. Garza's desk", detail: "Call Ana at 555-0100", status: "In progress",
                      campus: Campus(key: "RBE", name: "Roberts Elementary"), assignee: "Pat Rivera", mine: true),
            WorkOrder(id: "WO-1048", title: "Done", status: "Completed", mine: true),
        ])
        let entries = SpotlightEntry.entries(orders: list)
        XCTAssertEqual(entries.count, 1, "a closed work order leaves the index")
        let entry = entries[0]
        XCTAssertEqual(entry.title, "WO-1047")
        XCTAssertEqual(entry.detail, "Roberts Elementary · In progress")
        XCTAssertEqual(entry.link, .workOrder("WO-1047"))
        XCTAssertTrue(entry.keywords.contains("1047"))
        let everything = ([entry.title, entry.detail] + entry.keywords).joined(separator: " ")
        for secret in ["Garza", "Ana", "555", "Pat", "Leak"] {
            XCTAssertFalse(everything.contains(secret), "\(secret) must stay out of Spotlight")
        }
        XCTAssertEqual(SpotlightEntry.entries(orders: WorkOrderList(allowed: false)), [])
    }

    func testCampusesAreFoundByName() {
        let campuses = CampusList(allowed: true, items: [
            CampusList.Item(campus: Campus(key: "FHS", name: "Fairview High School", address: "100 Main St"), mayEdit: false),
        ])
        let entries = SpotlightEntry.entries(campuses: campuses)
        XCTAssertEqual(entries.map(\.title), ["Fairview High School"])
        XCTAssertEqual(entries.first?.link, .campus("FHS"))
        XCTAssertEqual(entries.first?.group, SpotlightEntry.campusGroup)
        XCTAssertEqual(entries.first?.id, "k12stack://campus/FHS")
    }

    func testITTicketsAreFoundByNumberAndCampusOnly() {
        let list = ITTicketList(allowed: true, mine: [
            ITTicket(id: "IT-2210", title: "Projector for Mr. Lee", status: "In progress", requester: "Dana Cruz",
                     campus: Campus(key: "FHS", name: "Fairview High School"), mine: true),
            ITTicket(id: "IT-2211", title: "Done", status: "Resolved", mine: true),
        ])
        let entries = SpotlightEntry.entries(tickets: list)
        XCTAssertEqual(entries.map(\.title), ["IT-2210"], "a resolved ticket leaves the index")
        XCTAssertEqual(entries.first?.detail, "Fairview High School · In progress")
        XCTAssertEqual(entries.first?.link, .itTicket("IT-2210"))
        XCTAssertEqual(entries.first?.group, SpotlightEntry.ticketGroup)
        XCTAssertEqual(entries.first?.id, "k12stack://it-ticket/IT-2210")
        let everything = entries.flatMap { [$0.title, $0.detail] + $0.keywords }.joined(separator: " ")
        for secret in ["Lee", "Dana", "Projector"] {
            XCTAssertFalse(everything.contains(secret), "\(secret) must stay out of Spotlight")
        }
        XCTAssertEqual(AppLink(URL(string: "k12stack://it-ticket/IT-2210")!), .itTicket("IT-2210"))
        XCTAssertNil(AppLink(URL(string: "k12stack://it-ticket/IT.2210")!))
    }
}
