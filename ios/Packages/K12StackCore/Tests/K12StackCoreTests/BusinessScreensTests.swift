import XCTest
@testable import K12StackCore

/// The Business and Finance screens on the phone (0297), to read: one answer shape for every screen, the next step on
/// each record, and the Face ID to-dos a record points to in Waiting on you.
final class BusinessScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let requisitions = #"""
    {"allowed": true, "screen": "Requisitions",
     "intro": "Requests to buy.",
     "next": "Approving a requisition is done in Waiting on you with Face ID. Coding, returning, denying and sending one again happen on the K12 Stack website.",
     "tiles": [{"label": "Waiting for approval", "value": "3", "tone": "warn"}, {"label": "Needs coding", "value": "1", "tone": ""}],
     "sections": [{"title": "Requisitions", "empty": "No requisitions you can see.", "rows": [
       {"id": "REQ-1", "title": "HVAC filters (demo)", "detail": "REQ-1 · Coastal HVAC Supply (demo)", "value": "$1,200.00",
        "status": "Pending approval", "tone": "warn", "next": "Waiting on you: approve it in Waiting on you.",
        "todo": "finance.needs_me|Approve a requisition:REQ-1",
        "facts": [["Amount", "$1,200.00"], ["Vendor", "Coastal HVAC Supply (demo)"], ["Contract", null], ["Sent to the vendor", "Sent to orders@coastal.example on Dec 21, 2026"]]},
       {"id": "REQ-2", "title": "Library books", "value": "$300.00", "status": "Needs coding", "tone": "warn",
        "next": "Next step: Accounts Payable chooses the account on the K12 Stack website. No coding rule covers it.",
        "facts": [["Amount", "$300.00"]]}]}]}
    """#

    func testAScreenReadsItsTilesSectionsAndRecords() {
        let s = BusinessScreens.Screen(json: json(requisitions))
        XCTAssertTrue(s.allowed)
        XCTAssertEqual(s.screen, "Requisitions")
        XCTAssertEqual(s.tiles.map(\.label), ["Waiting for approval", "Needs coding"])
        XCTAssertEqual(s.tiles[0].tone, .warn)
        XCTAssertEqual(s.tiles[1].tone, BusinessScreens.Tone.none)
        XCTAssertEqual(s.sections.count, 1)
        XCTAssertEqual(s.sections[0].rows.map(\.id), ["REQ-1", "REQ-2"])
        XCTAssertEqual(s.sections[0].rows[0].title, "HVAC filters", "The demo marker is not shown")
        XCTAssertEqual(s.sections[0].rows[0].detail, "REQ-1 · Coastal HVAC Supply")
    }

    func testAFactWithNoValueIsLeftOut() {
        let row = BusinessScreens.Screen(json: json(requisitions)).sections[0].rows[0]
        XCTAssertEqual(row.facts.map(\.label), ["Amount", "Vendor", "Sent to the vendor"])
        XCTAssertEqual(row.facts[2].value, "Sent to orders@coastal.example on Dec 21, 2026", "when the order went (0805); sending stays on the website")
        XCTAssertEqual(row.facts[1].value, "Coastal HVAC Supply")
    }

    func testARecordThatWaitsOnMePointsToWaitingOnYou() {
        let s = BusinessScreens.Screen(json: json(requisitions))
        let mine = s.sections[0].rows[0], theirs = s.sections[0].rows[1]
        XCTAssertTrue(mine.waitsOnMe)
        XCTAssertEqual(mine.todo, "finance.needs_me|Approve a requisition:REQ-1", "The id Waiting on you knows the to-do by")
        XCTAssertFalse(theirs.waitsOnMe)
        XCTAssertEqual(theirs.next, "Next step: Accounts Payable chooses the account on the K12 Stack website. No coding rule covers it.")
        XCTAssertEqual(s.waitingOnMe.map(\.id), ["REQ-1"])
    }

    func testAnOrderSaysWhereItIsReceived() {
        let s = BusinessScreens.Screen(json: json(#"{"allowed": true, "sections": [{"title": "Purchase orders", "rows": [{"id": "PO-1", "title": "Lab Co", "receive": "PO-1"}, {"id": "PO-2", "title": "Cable Co"}]}]}"#))
        XCTAssertEqual(s.sections[0].rows.map(\.receive), ["PO-1", nil])
    }

    func testARecordsOwnLinesAreRead() {
        let s = BusinessScreens.Screen(json: json(#"""
        {"allowed": true, "screen": "Cards and travel", "sections": [{"title": "Expense and mileage reports", "rows": [
          {"id": "ER-1", "title": "November 2026 mileage", "value": "$47.10", "status": "Submitted",
           "next": "Waiting on you: approve it in Waiting on you.", "todo": "finance.expense_reports|ER-1",
           "lines": [{"title": "Mileage, Nov 4, 2026", "detail": "Central office to the bank (demo)", "value": "$13.80"},
                     {"detail": "a line with no title is left out"},
                     {"title": "Mileage, Nov 11, 2026", "value": "$19.50"}]}]}]}
        """#))
        let row = s.sections[0].rows[0]
        XCTAssertEqual(row.lines.map(\.title), ["Mileage, Nov 4, 2026", "Mileage, Nov 11, 2026"])
        XCTAssertEqual(row.lines[0].detail, "Central office to the bank")
        XCTAssertEqual(row.todo, "finance.expense_reports|ER-1")
        XCTAssertTrue(row.hasMore)
    }

    func testAnEmptySectionKeepsItsOwnWords() {
        let s = BusinessScreens.Screen(json: json(#"{"allowed": true, "screen": "Grants", "tiles": [], "sections": [{"title": "Grants", "empty": "No grants you can see.", "rows": []}]}"#))
        XCTAssertEqual(s.sections[0].empty, "No grants you can see.")
        XCTAssertTrue(s.sections[0].rows.isEmpty)
        XCTAssertTrue(s.waitingOnMe.isEmpty)
    }

    func testARefusalSaysWhyInTheServersWords() {
        let s = BusinessScreens.Screen(json: json(#"{"allowed": false, "reason": "This screen is for Accounts Payable and Purchasing. Ask the Business Office if your work needs it."}"#))
        XCTAssertFalse(s.allowed)
        XCTAssertEqual(s.reason, "This screen is for Accounts Payable and Purchasing. Ask the Business Office if your work needs it.")
        XCTAssertTrue(s.sections.isEmpty)
    }

    func testARowWithNoIdOrTitleIsLeftOut() {
        let s = BusinessScreens.Screen(json: json(#"{"allowed": true, "sections": [{"title": "Vendors", "rows": [{"title": "No id"}, {"id": "V-1"}, {"id": "V-2", "title": "Kept"}]}]}"#))
        XCTAssertEqual(s.sections[0].rows.map(\.id), ["V-2"])
    }

    func testTheScreensAreTheWebsitesMenuInOrderAndTheArgumentsNameOne() {
        XCTAssertEqual(BusinessScreens.screens.count, 32)
        XCTAssertEqual(BusinessScreens.screens.first, "Overview")
        XCTAssertEqual(BusinessScreens.screens.last, "Bank and tax files")
        XCTAssertEqual(BusinessScreens.screens.firstIndex(of: "Contract review"), BusinessScreens.screens.firstIndex(of: "Contracts").map { $0 + 1 })
        XCTAssertFalse(BusinessScreens.screens.contains("Accounts payable"), "Accounts payable stays on the website")
        XCTAssertFalse(BusinessScreens.screens.contains("Payment runs"), "Payment runs stay on the website")
        XCTAssertFalse(BusinessScreens.screens.contains("Journal"), "The journal stays on the website")
        XCTAssertEqual(BusinessScreens.args("Next year's budget"), json(#"{"p_screen": "Next year's budget"}"#))
    }

    func testASearchAndASavedReportGoWithTheScreen() {
        XCTAssertEqual(BusinessScreens.args("Vendors", search: "  coastal "), json(#"{"p_screen": "Vendors", "p_q": "coastal"}"#))
        XCTAssertEqual(BusinessScreens.args("Reports", report: "r1"), json(#"{"p_screen": "Reports", "p_q": "report:r1"}"#))
        XCTAssertEqual(BusinessScreens.args("Reports", report: "r1", search: "paper"), json(#"{"p_screen": "Reports", "p_q": "report:r1 paper"}"#))
        let s = BusinessScreens.Screen(json: json(#"{"allowed": true, "sections": [{"title": "Reports", "share": false, "rows": [{"id": "r1", "title": "Open orders", "report": "r1"}]}, {"title": "More", "rows": []}]}"#))
        XCTAssertEqual(s.sections[0].rows[0].report, "r1")
        XCTAssertFalse(s.sections[0].shares, "A report about pay is not shared from the phone")
        XCTAssertTrue(s.sections[1].shares)
    }

    func testNumbersFromTheServerReadAsText() {
        let s = BusinessScreens.Screen(json: json(#"{"allowed": true, "tiles": [{"label": "Items", "value": 7}], "sections": [{"title": "Ledger", "rows": [{"id": 42, "title": "Maintenance supplies"}]}]}"#))
        XCTAssertEqual(s.tiles.first?.value, "7")
        XCTAssertEqual(s.sections[0].rows.first?.id, "42")
    }
}
