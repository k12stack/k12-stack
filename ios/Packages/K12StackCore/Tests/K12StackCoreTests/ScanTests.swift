import XCTest
@testable import K12StackCore

final class ScanTests: XCTestCase {
    func testATagIsReadFromWhatTheCodeHolds() {
        XCTAssertEqual(ScanCode.tag(from: "RTU-3"), "RTU-3")
        XCTAssertEqual(ScanCode.tag(from: "  RTU-3\n"), "RTU-3")
        XCTAssertEqual(ScanCode.tag(from: "ASSET: RTU-3"), "RTU-3")
        XCTAssertEqual(ScanCode.tag(from: "Asset No. RTU-3"), "RTU-3")
        XCTAssertEqual(ScanCode.tag(from: "TAG-55"), "TAG-55", "a tag that starts with a label word is kept whole")
        XCTAssertEqual(ScanCode.tag(from: "https://stack.example-district.org/asset/RTU-3"), "RTU-3")
        XCTAssertEqual(ScanCode.tag(from: "https://stack.example-district.org/scan?tag=RTU-3"), "RTU-3")
        XCTAssertNil(ScanCode.tag(from: "   "))
        XCTAssertNil(ScanCode.tag(from: String(repeating: "x", count: 121)))
        XCTAssertNil(ScanCode.tag(from: "two\nlines"))
    }

    func testAPlatesModelAndSerialAreRead() {
        let carrier = PlateText.parse("CARRIER\nMODEL NO. 48TCED06A2A5\nSERIAL NO.\n4471G20983\nVOLTS 208/230 PH 3")
        XCTAssertEqual(carrier, PlateText(model: "48TCED06A2A5", serial: "4471G20983"))
        let trane = PlateText.parse("Mfr: Trane\nM/N: YSC060\nS/N: 21385XYZ1")
        XCTAssertEqual(trane, PlateText(model: "YSC060", serial: "21385XYZ1"))
        XCTAssertEqual(trane.detail, "Model YSC060, Serial 21385XYZ1")
        XCTAssertTrue(PlateText.parse("Keep clear 36 inches").isEmpty)
        XCTAssertNil(PlateText.parse("SNOWBLOWER 2000").serial, "a word that only starts with SN is not a label")
    }

    func testAnInvoicesNumberOrderAndTotalAreRead() {
        let text = "ACME SUPPLY\nPO Box 4471\nInvoice Date: 12/01/2026\nInvoice #: INV-20931\nPO Number: PO-2026-118\nSubtotal 1,100.00\nTax 90.75\nTotal Due $1,190.75"
        let invoice = InvoiceText.parse(text)
        XCTAssertEqual(invoice.number, "INV-20931")
        XCTAssertEqual(invoice.purchaseOrder, "PO-2026-118", "the PO Box in the address is not the order")
        XCTAssertEqual(invoice.total, Decimal(string: "1190.75"))
        XCTAssertEqual(InvoiceText.parse("Thank you\n42.00\n1,500.00").total, Decimal(string: "1500.00"), "with no total line, the largest amount")
    }

    func testAnInvoiceIsMatchedOnlyWhenOneThingFits() {
        let items = [
            WorkItem(source: "finance.needs_me", stack: "finance", key: "41", title: "Acme Supply invoice INV-20931",
                     detail: "$1,190.75. The three-way match passed.", due: nil, link: nil),
            WorkItem(source: "finance.needs_me", stack: "finance", key: "42", title: "Acme Supply invoice INV-20932",
                     detail: "$310.00. The three-way match passed.", due: nil, link: nil),
            WorkItem(source: "absence", stack: "hr", key: "A-1", title: "Absence request", detail: "1,190.75", due: nil, link: nil),
        ]
        XCTAssertEqual(InvoiceText(number: "INV-20931").match(in: items)?.key, "41")
        XCTAssertEqual(InvoiceText(total: Decimal(string: "310.00")).match(in: items)?.key, "42")
        XCTAssertEqual(InvoiceText(total: Decimal(string: "1190.75")).match(in: items)?.key, "41", "only invoices are matched")
        XCTAssertNil(InvoiceText(number: "INV-2093").match(in: items), "part of a number is not a match")
        XCTAssertNil(InvoiceText(number: "Acme").match(in: items), "two fit, so neither is offered")
        XCTAssertNil(InvoiceText().match(in: items))
    }

    func testANewWorkOrderCarriesItsPlaceEquipmentAndOneReference() {
        let args = NewWorkOrder.args(title: "  No  cooling in 104 ", detail: "Model YSC060", campusKey: "RBE", assetKey: "RTU-3", clientRef: "ref-1")
        XCTAssertEqual(args["p_title"]?.string, "No cooling in 104")
        XCTAssertEqual(args["p_detail"]?.string, "Model YSC060")
        XCTAssertEqual(args["p_location_key"]?.string, "RBE")
        XCTAssertEqual(args["p_asset_key"]?.string, "RTU-3")
        XCTAssertEqual(args["p_channel"]?.string, "iPhone app")
        XCTAssertEqual(args["p_client_ref"]?.string, "ref-1")
        let bare = NewWorkOrder.args(title: "Leak", detail: "  ", campusKey: nil, assetKey: nil, clientRef: "ref-2")
        XCTAssertNil(bare["p_detail"])
        XCTAssertNil(bare["p_location_key"])
        XCTAssertNil(bare["p_asset_key"])
    }

    func testAScannedAssetIsReadFromTheServersAnswer() throws {
        let reply = try JSONDecoder().decode(JSONValue.self, from: Data(#"""
        {"allowed": true, "found": true,
         "asset": {"key": "RTU-3", "name": "RTU-3 rooftop unit", "model": "YSC060", "serial": "21385XYZ1", "next_pm": "2027-01-15", "warranty_ends": "2027-06-30", "retired_on": null}, "may_open": true,
         "campus": {"key": "RBE", "name": "Riverbend Elementary", "address": "1200 Riverbend Way", "lat": 29.6, "lng": -95.6},
         "open": 1,
         "history": [{"id": "WO-12", "title": "No cooling in 104", "status": "Open", "opened": "2026-12-15T14:02:00Z"}]}
        """#.utf8))
        let asset = try XCTUnwrap(ScannedAsset(json: reply))
        XCTAssertEqual(asset.name, "RTU-3 rooftop unit")
        XCTAssertEqual(asset.campus?.address, "1200 Riverbend Way")
        XCTAssertEqual(asset.openCount, 1)
        XCTAssertEqual(asset.warrantyEnds, "2027-06-30")
        XCTAssertNil(asset.retiredOn)
        XCTAssertTrue(asset.mayOpen)
        XCTAssertEqual(asset.history.first?.opened, "2026-12-15")
        XCTAssertNil(ScannedAsset(json: .object(["allowed": .bool(true), "found": .bool(false)])))
        XCTAssertEqual(ScannedAsset.refusal(.object(["allowed": .bool(false), "reason": .string("Sign in.")])), "Sign in.")
        XCTAssertNil(ScannedAsset.refusal(reply))
    }
}
