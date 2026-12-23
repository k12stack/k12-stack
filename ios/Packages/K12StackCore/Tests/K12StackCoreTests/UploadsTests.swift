import XCTest
@testable import K12StackCore

final class UploadsTests: XCTestCase {
    private let org = "11111111-2222-3333-4444-555555555555"
    private var sha: String { String(repeating: "cd", count: 32) }

    func testOnlyDocumentPathsTheServerHandsOutAreUsed() {
        XCTAssertTrue(ServerRequests.isDocumentPath("\(org)/\(sha).pdf"))
        XCTAssertTrue(ServerRequests.isDocumentPath("\(org)/\(sha).heic"))
        XCTAssertFalse(ServerRequests.isDocumentPath("\(org)/\(sha).exe"))
        XCTAssertFalse(ServerRequests.isDocumentPath("\(org)/\(sha)"), "no extension")
        XCTAssertFalse(ServerRequests.isDocumentPath("\(org)/x/\(sha).pdf"))
        XCTAssertTrue(ServerRequests.isDocumentPath("\(org)/\(org)/\(sha).pdf"), "a contractor's own folder")
        XCTAssertTrue(ServerRequests.isBidPath("sealed-bids/\(org)/\(org)/\(sha).pdf"))
        XCTAssertFalse(ServerRequests.isBidPath("sealed-bids/\(org)/x/\(sha).pdf"))
        XCTAssertFalse(ServerRequests.isBidPath("\(org)/\(sha).pdf"))
        XCTAssertFalse(ServerRequests.isDocumentPath("\(org)/\(sha.uppercased()).pdf"))
        XCTAssertFalse(ServerRequests.isDocumentPath("elsewhere/\(sha).pdf"))
        XCTAssertNil(UploadedDocument(sha256: "abc", ext: "pdf"))
        XCTAssertNil(UploadedDocument(sha256: sha, ext: "zip"))
        XCTAssertEqual(UploadedDocument(sha256: sha.uppercased(), ext: "PDF")?.json,
                       .object(["sha256": .string(sha), "ext": .string("pdf")]))
        XCTAssertEqual(UploadedDocument.mimeType("pdf"), "application/pdf")
    }

    func testTheDocumentGoesToTheDistrictBucketAsThePerson() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        let made = try XCTUnwrap(requests.uploadDocument(Data([1, 2]), path: "\(org)/\(sha).pdf", accessToken: "t"))
        XCTAssertEqual(made.url?.path, "/storage/v1/object/district-documents/\(org)/\(sha).pdf")
        XCTAssertEqual(made.value(forHTTPHeaderField: "Content-Type"), "application/pdf")
        XCTAssertEqual(made.value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertNil(requests.uploadDocument(Data(), path: "../\(sha).pdf", accessToken: "t"))
    }

    private var form: PayAppForm {
        PayAppForm(json: json(#"""
        {"allowed": true, "cc": "CC-100", "title": "Riverbend · BuildCo", "contractor": "BuildCo", "number": 3,
         "period_to": "2026-11-30", "retainage_pct": 5, "work_before": 100000, "previous_due": 95000,
         "lines": [
           {"id": 11, "line": 1, "description": "Site work", "scheduled": 50000, "billed": 50000, "left": 0, "stored": 0, "deduct": false},
           {"id": 12, "line": 2, "description": "Roofing", "scheduled": 80000, "billed": 50000, "left": 30000, "stored": 2000, "deduct": false},
           {"id": 13, "line": 3, "description": "Credit", "scheduled": -1000, "billed": 0, "left": 0, "stored": 0, "deduct": true}
         ]}
        """#))
    }

    func testThePayApplicationFormIsRead() {
        let form = self.form
        XCTAssertTrue(form.allowed)
        XCTAssertEqual(form.number, 3)
        XCTAssertEqual(form.billable.map(\.id), [11, 12], "a deduct line is never billed")
        XCTAssertEqual(form.lines[1].left, 30000)
        XCTAssertNil(form.stopped)
        let open = PayAppForm(json: json(#"{"allowed": true, "cc": "CC-100", "lines": [], "open": "Pay application PA-7 is still open."}"#))
        XCTAssertEqual(open.stopped, "Pay application PA-7 is still open.")
    }

    func testTheAmountDueIsWorkedOutAsTheStackDoes() {
        let math = PayAppMath(form: form, thisPeriod: [12: 10000], stored: [12: 2000])
        // Work 110,000 plus stored 2,000; 5% retainage 5,600; less 95,000 already due.
        XCTAssertEqual(math.workToDate, 110000)
        XCTAssertEqual(math.retainage, 5600)
        XCTAssertEqual(math.due, 11400)
        XCTAssertEqual(math.overBilled, [])
        XCTAssertNil(math.compare(withPage: 11400))
        XCTAssertNotNil(math.compare(withPage: 12000))
        XCTAssertEqual(PayAppMath(form: form, thisPeriod: [12: 31000], stored: [:]).overBilled, [2])
        let lines = PayAppMath.lines(form, thisPeriod: [12: 10000], stored: [12: 2000])
        XCTAssertEqual(lines.array?.count, 1, "only lines with something this period or stored")
        XCTAssertEqual(lines.array?.first?["sov_line"]?.number, 12)
        let args = PayAppMath.submitArgs(cc: "CC-100", periodTo: "2026-11-30", lines: lines,
                                         document: UploadedDocument(sha256: sha, ext: "pdf"))
        XCTAssertEqual(args["p_doc"]?["ext"]?.string, "pdf")
        XCTAssertEqual(args["p_period_to"]?.string, "2026-11-30")
    }

    func testAPayApplicationsPageIsRead() {
        let page = "APPLICATION AND CERTIFICATE FOR PAYMENT\nAPPLICATION NO: 3\nPERIOD TO: 11/30/2026\n"
            + "4. TOTAL COMPLETED & STORED TO DATE 112,000.00\n8. CURRENT PAYMENT DUE $11,400.00"
        let read = PayAppText.parse(page)
        XCTAssertEqual(read.number, 3)
        XCTAssertEqual(read.periodTo, "2026-11-30")
        XCTAssertEqual(read.due, Decimal(string: "11400.00"))
        XCTAssertEqual(PayAppText.isoDate("November 30, 2026"), "2026-11-30")
        XCTAssertNil(PayAppText.isoDate("13/40/2026"))
    }

    func testTheInvoiceFormShowsOrdersAndWhoEntersIt() {
        let form = InvoiceForm(json: json(#"""
        {"allowed": true, "may_enter": false, "vendors": [{"key": "V-COASTAL", "name": "Coastal HVAC Supply (demo)"}],
         "vendor_key": "V-COASTAL", "vendor": "Coastal HVAC Supply (demo)",
         "orders": [{"id": "PO-2304", "department": "Maintenance", "amount": 41000, "invoiced": 0, "left": 41000,
                     "received": false, "named": false, "fit": "matches", "note": "Not received yet."}],
         "best": "PO-2304", "duplicate": "Already has one.", "next": "Accounts Payable enters it: Demo AP Clerk."}
        """#))
        XCTAssertFalse(form.mayEnter)
        XCTAssertEqual(form.vendorKey, "V-COASTAL")
        XCTAssertEqual(form.orders.first?.left, 41000)
        XCTAssertEqual(form.best, "PO-2304")
        XCTAssertEqual(form.problems, ["Already has one."])
        XCTAssertEqual(InvoiceForm.fitWords(form.orders[0]), "Matches what is left")
        let args = InvoiceForm.args(vendor: "COASTAL HVAC\nInvoice", po: " ", invoiceNo: "CH-1", amount: 100, tax: nil)
        XCTAssertNil(args["p_po"], "a blank order number is not sent")
        XCTAssertEqual(args["p_amount"]?.number, 100)
        let upload = InvoiceForm.uploadArgs(vendorKey: "V-COASTAL", invoiceNo: " CH-1 ", invoiceDate: "2026-12-01", amount: 100,
                                            tax: 0, po: "PO-2304", document: nil)
        XCTAssertEqual(upload["p_invoice_no"]?.string, "CH-1")
        XCTAssertNil(upload["p_doc"])
    }

    func testTheVendorIsLookedForInThePagesFirstLines() {
        XCTAssertEqual(VendorText.header("Coastal HVAC Supply\n\n123 Main St\n#\nInvoice\n42.00\nTotal", lines: 3),
                       "Coastal HVAC Supply\n123 Main St\nInvoice")
    }

    func testAQuoteStartsARequisitionWithTheQuoteOnIt() {
        XCTAssertEqual(QuoteText.total("Quote\nSubtotal 900.00\nQuote Total $975.00"), Decimal(string: "975.00"))
        let quote = UploadedDocument(sha256: sha, ext: "pdf")
        let facts = QuoteForm.requisitionFacts(title: " Chiller parts ", amount: 975, vendorKey: "V-COASTAL", quote: quote)
        XCTAssertEqual(facts["title"]?.string, "Chiller parts")
        XCTAssertEqual(facts["vendor_key"]?.string, "V-COASTAL")
        XCTAssertEqual(facts["quote"]?["sha256"]?.string, sha)
        XCTAssertNil(QuoteForm.requisitionFacts(title: "", amount: nil, vendorKey: nil, quote: nil)["title"])
        let form = QuoteForm(json: json(#"{"allowed": true, "vendors": [], "next": "Ask Purchasing to add it first."}"#))
        XCTAssertNil(form.vendorKey)
        XCTAssertEqual(form.next, "Ask Purchasing to add it first.")
    }

    func testAnUploadSaysWhatHappenedAndWhoIsNext() {
        let sent = UploadResult(json: json(#"{"id": "IN-1", "status": "Sent to Accounts Payable", "say": "Sent IN-1.", "next": "Waiting on Demo AP Clerk."}"#))
        XCTAssertTrue(sent.allowed)
        XCTAssertEqual(sent.sentence, "Sent IN-1. Waiting on Demo AP Clerk.")
        let refused = UploadResult(json: json(#"{"allowed": false, "reason": "The file did not finish uploading. Try again."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.sentence, "The file did not finish uploading. Try again.")
        XCTAssertEqual(Money.parse("$1,234.50"), Decimal(string: "1234.50"))
        XCTAssertNil(Money.parse("12.345"))
        XCTAssertEqual(Money.text(41000), "$41,000.00")
    }

    func testAnInvoiceSentToAccountsPayableIsEnteredOnTheWebsite() {
        // Staff send invoices from the phone; Accounts Payable enters them on the website (Thomas, Dec 19).
        let item = WorkItem(source: "finance.invoice_inbox", stack: "finance", key: "Enter:IN-4", title: "Enter Coastal invoice",
                            detail: "", due: nil, link: nil)
        XCTAssertNil(Decision.make(for: item, tone: "ok", recommend: "approve"))
        XCTAssertEqual(ToDoReview.action(for: item), .web)
        XCTAssertEqual(OnTheWebsite.reason(for: item.source), OnTheWebsite.businessAndFinance)
    }

    func testEnteringAPayApplicationOpensTheUploadScreen() {
        func item(_ source: String, _ key: String) -> WorkItem {
            WorkItem(source: source, stack: "capital", key: key, title: "", detail: "", due: nil, link: nil)
        }
        XCTAssertEqual(ToDoReview.action(for: item("capital.pay_app_entry", "Enter:CC-100")), .payApp("CC-100"))
        XCTAssertEqual(ToDoReview.action(for: item("capital.pay_apps", "Nudge:CC-101:enter")), .payApp("CC-101"))
        XCTAssertEqual(ToDoReview.action(for: item("capital.pay_apps", "Nudge:CC-101:certify")), .web)
    }
}
