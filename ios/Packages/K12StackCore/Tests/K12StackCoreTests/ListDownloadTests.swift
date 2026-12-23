import XCTest
@testable import K12StackCore

/// Sharing a list as a spreadsheet file (0368), one search over three asset lists (0369), and full copies to read.
final class ListDownloadTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testACellASpreadsheetWouldRunIsMadePlainText() {
        for s in ["=1+1", "+SUM(A1)", "-2+3", "@cmd", " =1", "\t=1", "\r=1", "\u{FF1D}1+1"] { XCTAssertEqual(ListDownload.safeCell(s), "'" + s) }
        for s in ["-12.50", "100", "Oak = shade", "A-1", ""] { XCTAssertEqual(ListDownload.safeCell(s), s) }
    }

    func testTheFileIsTheSameAsTheWebsites() {
        XCTAssertEqual(ListDownload.csv(columns: ["A", "B"], rows: [["say \"hi\"", "=x"]]), "\u{FEFF}\"A\",\"B\"\r\n\"say \"\"hi\"\"\",\"'=x\"\r\n")
        XCTAssertEqual(ListDownload.fileName(screen: "Next year's budget", day: "2026-12-23"), "next-year-s-budget-2026-12-23.csv")
    }

    func testASectionBecomesATableWithAColumnForEachFact() {
        let t = ListDownload.table([
            .init(title: "Oak Supply", value: "$1,200.00", status: "Active", facts: [["Terms", "Net 30"], ["Status", "Verified"]]),
            .init(title: "Elm", facts: [["Terms", "Net 45"]]),
        ])
        XCTAssertEqual(t.columns, ["Name", "Amount", "Status", "Terms", "Status, detail"], "Details is empty for both, so it is left out")
        XCTAssertEqual(t.rows, [["Oak Supply", "1200.00", "Active", "Net 30", "Verified"], ["Elm", "", "", "Net 45", ""]])
    }

    func testAnAmountIsANumberASpreadsheetCanAdd() {
        XCTAssertEqual(ListDownload.plainAmount("$1,200.50"), "1200.50")
        XCTAssertEqual(ListDownload.plainAmount("-$3"), "-3")
        XCTAssertEqual(ListDownload.plainAmount("Net 30"), "Net 30")
        XCTAssertEqual(ListDownload.plainAmount(""), "")
    }

    func testAStacksOwnListIsSharedAsItsRowsShow() {
        let parts = MaintenanceScreens.Parts(json: json(#"{"allowed": true, "stock": [{"item": "FLT-20", "name": "Filter, 20 x 20", "on_hand": 2, "reorder_point": 4, "reorder": true}]}"#))
        let t = ListDownload.table(ListDownload.records(parts.stock))
        XCTAssertEqual(t.columns, ["Name", "Details", "Status", "Item"])
        XCTAssertEqual(t.rows, [["Filter, 20 x 20", "2 on hand, reorder at 4", "Reorder", "FLT-20"]])
    }

    func testEachListTheWebsiteDownloadsIsSharedFromThePhone() {
        let supplies = TechnologyScreens.Supplies(json: json(#"""
        {"allowed": true, "items": [{"key": "T-TONER", "name": "Toner", "on_hand": 5, "reorder_point": 6, "reorder_qty": 12, "used90": 9, "cover_days": 4, "lead_days": 7, "unit_cost": 89}]}
        """#))
        let supply = ListDownload.table(ListDownload.records(supplies.items))
        XCTAssertEqual(supply.columns, ["Name", "Status", "Item", "On hand", "Reorder at", "Order quantity", "Used, 90 days", "Days of stock", "Unit cost"])
        XCTAssertEqual(Array(supply.rows[0].prefix(4)), ["Toner", "Healthy", "T-TONER", "5"])

        let report = ProjectsScreens.BoardReport(json: json(#"""
        {"allowed": true, "month": "2026-11-01", "sections": [{"item": "co", "title": "Change orders", "total": 1200, "items": [{"on": "2026-11-28", "project": "CP-1", "project_name": "Riverbend", "ref": "CO-302", "description": "Added drain", "amount": 1200}]}]}
        """#))
        let lines = ListDownload.table(ListDownload.records(report.sections[0].items))
        XCTAssertEqual(lines.columns, ["Name", "Details", "Amount", "Project", "Date"])
        XCTAssertEqual(lines.rows, [["CO-302", "Added drain", "1200", "Riverbend", "Nov 28, 2026"]])

        let scorecard = Cleanliness.Scorecard(json: json(#"{"allowed": true, "campuses": []}"#))
        XCTAssertTrue(ListDownload.records(scorecard.campuses).isEmpty)
    }

    func testNoColumnIsOneTheServerStops() {
        let health = MaintenanceScreens.Health(json: json(#"{"allowed": true, "campuses": [{"id": "c1", "key": "RBE", "name": "Riverbend", "zone": "A", "health": 44, "baseline": 71}]}"#))
        let columns = ListDownload.table(ListDownload.records(health.campuses)).columns
        XCTAssertTrue(columns.contains("Score"))
        XCTAssertFalse(columns.contains("Health"), "The server stops a file with a health column")
    }

    func testTheServerIsToldWhichListAndHowManyRows() {
        let args = ListDownload.args(stack: "business_office", screen: "Vendors", table: .init(columns: ["Name"], rows: [["Oak"], ["Elm"]]))
        XCTAssertEqual(args, json(#"{"p_stack": "business_office", "p_screen": "Vendors", "p_columns": ["Name"], "p_rows": 2, "p_from": "phone"}"#))
    }

    func testListsThatCanNameStudentsAreNeverOffered() {
        XCTAssertFalse(ListDownload.offered(stack: "student_records", screen: "Students"))
        XCTAssertFalse(ListDownload.offered(stack: "transportation", screen: "My bus"))
        XCTAssertFalse(ListDownload.offered(stack: "governance", screen: "Closed sessions"))
        XCTAssertFalse(ListDownload.offered(stack: "governance", screen: "A screen added later"))
        XCTAssertTrue(ListDownload.offered(stack: "governance", screen: "Policies"))
        XCTAssertTrue(ListDownload.offered(stack: "business_office", screen: "Vendors"))
    }

    func testTheAssetSearchReadsEachThingOnceWithItsLists() {
        let s = AssetSearch(json: json(#"""
        {"allowed": true, "total": 1, "rows": [{"thing": "t1", "lists": [
          {"list": "Finance", "tag": "FA-3", "name": "AHU-2, gym", "place": "Lakeview Middle (demo)", "status": "Active", "serial": null, "cost": 64000},
          {"list": "Maintenance", "tag": "AHU-2", "name": "AHU-2, gym", "place": "Riverbend Elementary (demo)", "status": "In service", "serial": "X1"}]}]}
        """#))
        XCTAssertEqual(s.things.map(\.name), ["AHU-2, gym"])
        XCTAssertEqual(s.things[0].entries.map(\.detail), ["Lakeview Middle · Active", "Riverbend Elementary · serial X1 · In service"])
        XCTAssertEqual(AssetSearch.args("  ", page: 0), json(#"{"p_q": null, "p_limit": 50, "p_offset": 0}"#))
        XCTAssertEqual(AssetSearch.args("ahu", page: 2), json(#"{"p_q": "ahu", "p_limit": 50, "p_offset": 100}"#))
    }

    func testFullCopiesAreRead() {
        let o = CopiesOverview(json: json(#"""
        {"allowed": true, "copies": [{"id": "c1", "state": "Waiting", "requested_by": "Demo System Architect", "receiver": "Demo Technology Chief", "reason": "Moving (demo)", "rows": 459, "contents": [{"table": "people"}], "can_decide": true}]}
        """#))
        XCTAssertEqual(o.copies.first?.tables, 1)
        XCTAssertEqual(o.copies.first?.waitsOnMe, true)
        XCTAssertEqual(CopiesOverview.reporting(json(#"{"allowed": true, "on": false}"#)), "Off")
        XCTAssertNil(CopiesOverview.reporting(json(#"{"allowed": false}"#)))
    }
}
