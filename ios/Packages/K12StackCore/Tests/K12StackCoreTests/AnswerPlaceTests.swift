import XCTest
@testable import K12StackCore

/// Ask and Siri answers open on the phone's own screens (2026-12-17), and an answer with no such screen is whole on its
/// card, so nothing sends the person to the website.
final class AnswerPlaceTests: XCTestCase {
    private func reply(link: String?, rows: [AnswerRow] = []) -> AnswerReply {
        AnswerReply(say: "An answer.", rows: rows, link: link)
    }

    func testListsWithAPhoneScreen() {
        XCTAssertEqual(AnswerPlace.list(link: "#/technology/tickets"), .tickets)
        XCTAssertEqual(AnswerPlace.list(link: "#/work_orders/work-orders"), .workOrders)
        XCTAssertEqual(AnswerPlace.list(link: "#/business_office/requisitions"), .waiting)
        XCTAssertEqual(AnswerPlace.list(link: "#/work_orders/work-orders?status=open"), .workOrders)
    }

    func testListsWithNoPhoneScreenOfferNothing() {
        for link in ["#/business_office/budget", "#/hr/my-hr", "#/", "#/transportation/map", "#/business_office/accounts-payable", ""] {
            XCTAssertNil(AnswerPlace.list(link: link), link)
        }
        XCTAssertNil(AnswerPlace.list(link: nil))
    }

    func testARowNamingAWorkOrderOrTicketOpensIt() {
        XCTAssertEqual(AnswerPlace.row(AnswerRow(label: "WO-1042: Leak in the gym", value: "Assigned")), .workOrder("WO-1042"))
        XCTAssertEqual(AnswerPlace.row(AnswerRow(label: "IT-1843: Projector", value: "New")), .ticket("IT-1843"))
    }

    func testOtherRowsOpenNothing() {
        for label in ["Past their deadline", "REQ-1001: Chairs", "WO-: Leak", "WO-12a: Leak", "Bus 101", "IT 1843: Projector"] {
            XCTAssertNil(AnswerPlace.row(AnswerRow(label: label, value: "1")), label)
        }
    }

    func testRowsThatEachOpenNeedNoListButton() {
        // A teacher's own requests: every row opens, and the tickets list is only for the Technology department.
        let mine = reply(link: "#/technology/tickets", rows: [AnswerRow(label: "IT-1001: Laptop", value: "New")])
        XCTAssertNil(AnswerPlace.button(for: mine))
        let counts = reply(link: "#/technology/tickets", rows: [AnswerRow(label: "New", value: "3")])
        XCTAssertEqual(AnswerPlace.button(for: counts), .tickets)
        XCTAssertEqual(AnswerPlace.button(for: reply(link: "#/business_office/requisitions")), .waiting)
        XCTAssertNil(AnswerPlace.button(for: reply(link: "#/business_office/budget")))
    }

    func testLabels() {
        XCTAssertEqual(AnswerPlace.workOrder("WO-1042").label, "Open WO-1042")
        XCTAssertEqual(AnswerPlace.waiting.label, "Open what waits on me")
    }
}
