import XCTest
@testable import K12StackCore

/// Receiving an order by its lines (0379).
final class OrderLinesTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONDecoder().decode(JSONValue.self, from: Data(text.utf8)) }

    private var order: OrderLines {
        OrderLines(json: json(#"""
        {"allowed": true, "id": "PO-2310", "title": "Science lab restock", "vendor": "Lab Co", "status": "Issued", "amount": 1600,
         "lines": [{"line": 7, "line_no": 1, "name": "Beaker", "unit": "box", "qty": 10, "received": 4, "to_come": 6, "deliver_to": "Founders High"},
                   {"line": 8, "line_no": 2, "name": "Tubing", "unit": "foot", "qty": 2.5, "received": 0, "to_come": 2.5}],
         "deliveries": [{"id": "DL-1", "kind": "delivery", "on": "2026-12-20T15:04:00+00:00", "by": "Tom Ortiz", "lines": [{"line": 7, "name": "Beaker", "qty": 4}], "note": "Six to follow"},
                        {"id": "DL-2", "kind": "return", "on": "2026-12-21T15:04:00+00:00", "lines": [{"line": 7, "name": "Beaker", "qty": 1}], "note": "Broken"}],
         "can": {"receive": true, "return": true}}
        """#))
    }

    func testAnOrderSaysWhatIsStillToComeAndWhoCountedTheRest() {
        XCTAssertEqual(order.open.map(\.id), [7, 8])
        XCTAssertEqual(order.returnable.map(\.id), [7])
        XCTAssertEqual(order.lines[1].ordered, Decimal(string: "2.5"))
        XCTAssertEqual(order.deliveries.map(\.isReturn), [false, true])
        XCTAssertEqual(order.deliveries[0].what, "4 Beaker")
        XCTAssertEqual(order.deliveries[0].day, "2026-12-20")
        XCTAssertTrue(order.canReceive && order.canReturn && !order.extraAllowed)
    }

    func testCountsStopAtWhatCanComeInOrGoBack() {
        XCTAssertEqual(order.over([7: "7"], returning: false).map(\.id), [7])
        XCTAssertTrue(order.over([7: "6", 8: "2.5"], returning: false).isEmpty)
        XCTAssertEqual(order.over([7: "5"], returning: true).map(\.id), [7])
        XCTAssertFalse(OrderLines.counted([7: "", 8: "0"]))
        XCTAssertTrue(OrderLines.counted([7: "1"]))
    }

    func testWhatIsSentNamesTheOrderAndEachLine() {
        let args = order.receiveArgs([7: "6", 8: ""], note: " One box dented ", allHere: true)
        XCTAssertEqual(args["p_po"]?.string, "PO-2310")
        XCTAssertEqual(args["p_lines"], json(#"[{"line": 7, "qty": "6"}]"#))
        XCTAssertEqual(args["p_all_here"], .bool(false), "an order with lines is counted, not waved through")
        XCTAssertNil(args["p_doc"])
        XCTAssertEqual(order.returnArgs([7: "2"], reason: " Broken ")["p_reason"]?.string, "Broken")
        XCTAssertEqual(OrderLines.args("PO-1"), .object(["p_id": .string("PO-1")]))
    }

    func testAnOrderThePersonCannotSeeSaysWhy() {
        let none = OrderLines(json: json(#"{"allowed": false, "reason": "No order or request PO-9 that you can see."}"#))
        XCTAssertFalse(none.allowed)
        XCTAssertEqual(none.reason, "No order or request PO-9 that you can see.")
        XCTAssertTrue(none.lines.isEmpty)
    }
}
