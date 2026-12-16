import XCTest
@testable import K12StackCore

/// The questions added in Core 0228, placed the way Siri and the ask bar place them. The phrases below are the ones
/// the answers publish; who is offered which answer is the server's, as each person below shows.
final class TopicsTests: XCTestCase {
    static func answer(_ key: String, _ say: [String]) -> Offer {
        Offer(kind: .answer, key: key, title: key, say: say)
    }

    static func process(_ key: String, _ say: [String]) -> Offer {
        Offer(kind: .process, key: key, title: key, say: say)
    }

    static let maintenanceWork = answer("facilities.work_orders",
        ["work orders", "maintenance work orders", "how many work orders", "open work orders", "in the system", "backlog", "maintenance"])
    static let technologyWork = answer("technology.tickets",
        ["work orders", "technology work orders", "tickets", "technology tickets", "help desk", "it tickets", "it work orders", "technology", "in the system", "backlog"])
    static let maintenanceTime = answer("facilities.close_time",
        ["mean time to resolution", "time to resolution", "resolution time", "resolve", "time to close", "average time", "how long", "close a work order", "turnaround", "mttr"])
    static let technologyTime = answer("technology.close_time",
        ["mean time to resolution", "time to resolution", "resolution time", "resolve", "time to close", "average time", "how long", "close a ticket", "turnaround", "mttr", "tickets", "technology"])
    static let shared: [Offer] = [
        answer("procurement.approvals", ["requisition", "requisitions", "approve", "approval", "my approval", "need my approval", "to approve", "purchase requests"]),
        answer("core.measures", ["kpi", "kpis", "my kpis", "measures", "my measures", "dashboard", "my numbers", "metrics", "scorecard", "how are we doing"]),
        answer("core.my_requests", ["my requests", "my work order", "my work orders", "my ticket", "my tickets", "status of my", "where is my", "what happened to my", "did anyone fix"]),
        answer("people.leave_balance", ["leave", "leave balance", "sick days", "sick leave", "personal days", "personal leave", "vacation days", "days off", "time off left"]),
        process("facilities.request", ["work order", "maintenance", "repair", "fix", "broken", "not working", "leak", "cold", "hot", "air conditioning", "heat", "lights", "toilet", "door"]),
        process("technology.request", ["technology", "technology work order", "it work order", "ticket", "help desk", "computer", "laptop", "chromebook", "printer", "projector", "wifi", "internet", "password", "log in", "email", "smart board"]),
        process("people.absence", ["time off", "day off", "absence", "leave", "be out", "out sick", "sick", "vacation", "personal day", "off on", "off tomorrow"]),
    ]
    static let leaders: [Offer] = [
        answer("finance.old_invoices", ["invoice", "invoices", "days old", "old invoices", "unpaid", "past due", "overdue", "aging", "over 40 days"]),
        answer("capital.contractor_pay", ["contractor", "contractors", "pay my contractors", "pay application", "pay applications", "pay apps", "time to pay", "prompt pay", "how long to pay"]),
        answer("facilities.cleanliness", ["clean", "cleanliness", "custodial", "custodians", "janitorial", "dirty", "walkthrough", "walkthroughs"]),
    ]

    let maintenance = [maintenanceWork, maintenanceTime] + shared
    let technology = [technologyWork, technologyTime] + shared
    let superintendent = [maintenanceWork, technologyWork, maintenanceTime, technologyTime] + shared + leaders

    func key(_ text: String, _ offers: [Offer]) -> String? {
        Understand.route(text, offers: offers)?.key
    }

    func testWorkOrderCountsGoToWhoeverIsAsking() {
        XCTAssertEqual(key("How many work orders are in the system", maintenance), "facilities.work_orders")
        XCTAssertEqual(key("How many work orders are in the system", technology), "technology.tickets")
        XCTAssertEqual(key("How many IT work orders are open", superintendent), "technology.tickets")
        XCTAssertEqual(key("What's our mean time to resolution", maintenance), "facilities.close_time")
        XCTAssertEqual(key("What's our mean time to resolution", technology), "technology.close_time")
        XCTAssertEqual(key("What's the average time to close a work order", superintendent), "facilities.close_time")
    }

    func testTheOtherQuestionsFindTheirAnswers() {
        XCTAssertEqual(key("How many requisitions need my approval", maintenance), "procurement.approvals")
        XCTAssertEqual(key("List my KPIs", technology), "core.measures")
        XCTAssertEqual(key("How clean are our campuses", superintendent), "facilities.cleanliness")
        XCTAssertEqual(key("What's the average time to pay my contractors", superintendent), "capital.contractor_pay")
        XCTAssertEqual(key("Are there any invoices over 40 days old", superintendent), "finance.old_invoices")
        XCTAssertEqual(key("How many sick days do I have", maintenance), "people.leave_balance")
        XCTAssertEqual(key("Where is my work order", maintenance), "core.my_requests")
    }

    func testRequestsStillStartRequests() {
        XCTAssertEqual(key("I need to submit a work order", superintendent), "facilities.request")
        XCTAssertEqual(key("My laptop won't turn on", superintendent), "technology.request")
        XCTAssertEqual(key("It's cold in my room", superintendent), "facilities.request")
        XCTAssertEqual(key("I need a day off tomorrow", superintendent), "people.absence")
    }

    func testATopicIsAnsweredOnlyByWhatThePersonIsOffered() {
        XCTAssertEqual(AskTopic.workOrders.offered(in: maintenance), ["facilities.work_orders"])
        XCTAssertEqual(AskTopic.workOrders.offered(in: technology), ["technology.tickets"])
        XCTAssertEqual(AskTopic.workOrders.offered(in: superintendent), ["facilities.work_orders", "technology.tickets"])
        XCTAssertEqual(AskTopic.closeTime.offered(in: technology), ["technology.close_time"])
        XCTAssertEqual(AskTopic.oldInvoices.offered(in: maintenance), [])
        XCTAssertEqual(AskTopic.cleanliness.offered(in: Self.shared), [])
        XCTAssertTrue(AskTopic.workOrders.notMine.contains("your own requests"))
        // A request with the same key is never taken for an answer.
        XCTAssertEqual(AskTopic.kpis.offered(in: [Self.process("core.measures", [])]), [])
    }

    func testEveryTopicNamesAnAnswer() {
        for topic in AskTopic.allCases {
            XCTAssertFalse(topic.keys.isEmpty, "\(topic) names no answer")
            XCTAssertFalse(topic.said.isEmpty)
        }
        XCTAssertEqual(WorkOrderKind.maintenance.processKey, "facilities.request")
        XCTAssertEqual(WorkOrderKind.technology.processKey, "technology.request")
    }
}
