import XCTest
@testable import K12StackCore

/// Scan or send any document (0310) and contract review (0311): what the server's answers mean, and exactly what goes back.
final class DocumentsTests: XCTestCase {
    private let sha = String(repeating: "ab", count: 32)
    private var file: UploadedDocument? { UploadedDocument(sha256: sha, ext: "pdf") }

    // MARK: Words

    func testNumbersThatIdentifyOrPayAreCoveredBeforeTheyLeaveThePhone() {
        let masked = DocumentText.masked("Tax ID 00-0000000\nSSN 000-00-0000\nCard 0000 0000 0000 0000\nAccount No: 000000000\nRouting number 000000000\nCall 512-555-0100 about PO-2304 for $41,000.00")
        XCTAssertFalse(masked.contains("00-0000000"))
        XCTAssertFalse(masked.contains("000-00-0000"))
        XCTAssertFalse(masked.contains("0000 0000"))
        XCTAssertFalse(masked.contains("000000000"))
        XCTAssertTrue(masked.contains("Account No: (covered)"))
        XCTAssertTrue(masked.contains("Call 512-555-0100 about PO-2304 for $41,000.00"), "a phone number, an order and a price stay")
        XCTAssertEqual(DocumentText.masked("Vendor\u{2019}s \u{201C}fee\u{201D}"), "Vendor's \"fee\"")
        XCTAssertEqual(DocumentText.masked(String(repeating: "a", count: DocumentText.most + 5)).count, DocumentText.most)
    }

    func testRecognizingSendsTheCoveredWordsAndNoFile() {
        let args = RecognizedDocument.args(text: "SSN 000-00-0000", name: "scan.pdf", sha256: sha, kind: nil)
        XCTAssertEqual(args["p_text"]?.string, "SSN (covered)")
        XCTAssertEqual(args["p_name"]?.string, "scan.pdf")
        XCTAssertEqual(args["p_sha256"]?.string, sha)
        XCTAssertNil(args["p_kind"])
        XCTAssertNil(args["p_doc"])
        XCTAssertEqual(RecognizedDocument.args(text: "", name: nil, sha256: nil, kind: "receipt"), .object(["p_text": .string(""), "p_kind": .string("receipt")]))
    }

    // MARK: What it is

    func testARecognizedReceiptIsRead() {
        let found = RecognizedDocument(json: json(#"""
        {"allowed": true, "kind": "receipt", "name": "Receipt", "sure": "sure", "say": "This looks like a receipt.",
         "why": ["It says receipt", "It shows a card and a total"], "seen": "This exact file is already in K12 Stack, filed December 4, 2026. It is kept once.",
         "fields": {"merchant": "Hill Country Hardware", "date": "2026-12-03", "amount": 36.24, "tax": 2.76, "card_last4": "0000"},
         "kinds": [{"id": "invoice", "name": "Invoice"}, {"id": "receipt", "name": "Receipt"}, {"id": "other", "name": "Something else"}],
         "actions": [
           {"id": "file", "ask": "Would you like to keep this in K12 Stack?", "label": "Just keep it", "does": "It is filed once under your name.", "primary": false},
           {"id": "card", "ask": "Add it to CS-14?", "label": "Add it to my card statement", "does": "It is filed with the charge.", "primary": true, "statement": "CS-14", "line": 3},
           {"id": "teleport", "ask": "?", "label": "?", "does": "?", "primary": false}
         ]}
        """#))
        XCTAssertTrue(found.allowed)
        XCTAssertEqual(found.kind, "receipt")
        XCTAssertEqual(found.why.count, 2)
        XCTAssertNotNil(found.seen)
        XCTAssertEqual(found.kinds.map(\.id), ["invoice", "receipt", "other"])
        XCTAssertEqual(found.actions.map(\.id), ["card", "file"], "the recommended one is first, and one this app has no screen for is left out")
        XCTAssertEqual(found.actions.first?.statement, "CS-14")
        XCTAssertEqual(found.actions.first?.line, 3)
        XCTAssertEqual(found.field("merchant"), "Hill Country Hardware")
        XCTAssertEqual(found.amount("amount"), "36.24")
        XCTAssertNil(found.amount("merchant"))
        XCTAssertNil(found.field("po"))
    }

    func testAW9IsNeverTaken() {
        let found = RecognizedDocument(json: json(#"""
        {"allowed": true, "kind": "w9", "name": "W-9", "sure": "sure", "say": "This looks like a W-9.", "why": [], "fields": {}, "kinds": [],
         "actions": [{"id": "none", "primary": true, "label": "Do not upload it", "ask": "K12 Stack does not keep W-9s.", "does": "Hand it to Purchasing."}]}
        """#))
        XCTAssertEqual(found.actions.count, 1)
        XCTAssertEqual(found.actions.first?.neverSent, true)
    }

    func testTheDistrictsNoIsGivenInItsOwnWords() {
        let found = RecognizedDocument(json: json(#"{"allowed": false, "reason": "Only district staff can send in documents."}"#))
        XCTAssertFalse(found.allowed)
        XCTAssertEqual(found.reason, "Only district staff can send in documents.")
        XCTAssertTrue(found.actions.isEmpty)
    }

    // MARK: Receipts

    func testAReceiptIsSentAsTheServerReadsIt() {
        let form = ReceiptForm(json: json(#"""
        {"allowed": true, "accounts": [{"key": "SUP", "name": "Supplies"}], "kinds": ["Other", "Lodging", "Registration"],
         "reports": [{"id": "ER-7", "account": "SUP", "total": 12.5}], "duplicate": "ER-7 already has a line for $36.24 on this day.",
         "tax": "It includes $2.76 of sales tax.", "next": "Waiting on Demo Director to approve it once you send it."}
        """#))
        XCTAssertEqual(form.accounts, [KeyedName(key: "SUP", name: "Supplies")])
        XCTAssertEqual(form.reports.first?.total, Decimal(string: "12.5"))
        XCTAssertNotNil(form.duplicate)

        let fresh = ReceiptForm.submitArgs(merchant: " Hill Country Hardware ", date: "2026-12-03", amount: 36.24, tax: 2.76, kind: "Other", purpose: "Cord",
                                           account: "SUP", report: nil, duplicateOK: true, send: true, document: file)
        XCTAssertEqual(fresh["p_facts"]?["merchant"]?.string, "Hill Country Hardware")
        XCTAssertEqual(fresh["p_facts"]?["account_key"]?.string, "SUP")
        XCTAssertNil(fresh["p_facts"]?["report"])
        XCTAssertEqual(fresh["p_facts"]?["duplicate_ok"], .bool(true))
        XCTAssertEqual(fresh["p_facts"]?["send"], .bool(true))
        XCTAssertEqual(fresh["p_doc"]?["sha256"]?.string, sha)

        let added = ReceiptForm.submitArgs(merchant: "Depot", date: "2026-12-02", amount: 12.5, tax: nil, kind: "Other", purpose: "Tape",
                                           account: "SUP", report: "ER-7", duplicateOK: false, send: false, document: file)
        XCTAssertEqual(added["p_facts"]?["report"]?.string, "ER-7")
        XCTAssertNil(added["p_facts"]?["account_key"], "a report already has its account")
        XCTAssertNil(added["p_facts"]?["replace_ok"], "a line is replaced only when the person says so")
        let corrected = ReceiptForm.submitArgs(merchant: "Depot", date: "2026-12-02", amount: 12.5, tax: nil, kind: "Other", purpose: "Tape",
                                               account: "SUP", report: nil, duplicateOK: false, replaceOK: true, send: false, document: file)
        XCTAssertEqual(corrected["p_facts"]?["replace_ok"], .bool(true))

        XCTAssertEqual(ReceiptForm.cardArgs(statement: "CS-14", line: 3, document: file)["p_line"], .number(3))
        let refused = UploadResult(json: json(#"{"allowed": false, "needs": "duplicate_ok", "reason": "ER-7 already has a line."}"#))
        XCTAssertEqual(refused.needs, "duplicate_ok")
    }

    // MARK: Deliveries

    private var delivery: DeliveryForm {
        DeliveryForm(json: json(#"""
        {"allowed": true, "po": "PO-2305", "vendor": "Cable Co", "amount": 900, "next": "Count what is in the box.",
         "orders": [{"id": "PO-2305", "vendor": "Cable Co", "amount": 900, "what": "Cables"}, {"id": "PO-2306", "vendor": "Other Co", "amount": 50, "stop": "You asked for it, so someone else receives it."}],
         "lines": [{"line": 41, "item": "T-HDMI", "name": "HDMI cable", "location": "Tech room", "ordered": 60, "received": 0, "left": 60, "slip": 40},
                   {"line": 42, "item": "T-USB", "name": "USB cable", "ordered": 10, "received": 5, "left": 5}],
         "stock": [{"item": "PAPER", "name": "Copy paper", "location_key": "WH", "location": "Warehouse", "on_hand": 4, "slip": 10, "may": true},
                   {"item": "INK", "name": "Ink", "location_key": "WH", "location": "Warehouse", "on_hand": 1, "slip": 2, "may": false}]}
        """#))
    }

    func testADeliveryIsCountedLineByLine() {
        let form = delivery
        XCTAssertEqual(form.orders.last?.stop, "You asked for it, so someone else receives it.")
        var counts = form.startingCounts()
        XCTAssertEqual(counts["line:41"], "40", "the slip's shipped count, not what was ordered")
        XCTAssertEqual(counts["line:42"], "")
        XCTAssertEqual(counts["stock:PAPER|WH"], "", "stock outside the order is never filled in")
        XCTAssertNil(counts["stock:INK|WH"])
        counts["line:42"] = "6"
        XCTAssertEqual(form.over(counts).map(\.id), [42])
        counts["line:42"] = "0"
        counts["stock:PAPER|WH"] = "2.5"
        XCTAssertTrue(form.over(counts).isEmpty)
        XCTAssertTrue(form.counted(counts))
        XCTAssertEqual(form.lineArgs(counts), json(#"[{"line": 41, "qty": "40"}, {"item": "PAPER", "location": "WH", "qty": "2.5"}]"#))
        XCTAssertFalse(form.counted(["line:41": "", "line:42": "0"]))
    }

    func testAnOrderWithNothingToCountIsReceivedWhole() {
        let args = DeliveryForm.recordArgs(po: "PO-9", lines: .array([]), note: "  ", allHere: true, document: file)
        XCTAssertEqual(args["p_po"]?.string, "PO-9")
        XCTAssertEqual(args["p_all_here"], .bool(true))
        XCTAssertNil(args["p_note"])
        XCTAssertEqual(args["p_doc"]?["ext"]?.string, "pdf")
        XCTAssertEqual(DeliveryForm.recordArgs(po: nil, lines: .array([]), note: "", allHere: false, document: nil)["p_po"], .null)
        XCTAssertEqual(DeliveryForm.args(text: nil, po: "PO-9"), .object(["p_po": .string("PO-9")]))
    }

    func testADistrictThatMarksExtrasLetsTheWholeCountIn() {
        let form = DeliveryForm(json: json(#"{"allowed": true, "extra_ok": true, "po": "PO-1", "lines": [{"line": 1, "name": "Chair", "ordered": 5, "left": 5, "slip": 7}]}"#))
        XCTAssertEqual(form.startingCounts()["line:1"], "7")
        XCTAssertTrue(form.over(["line:1": "7"]).isEmpty)
    }

    func testACountIsAPlainNumber() {
        XCTAssertEqual(Quantity.parse(" 1,200 "), 1200)
        XCTAssertEqual(Quantity.parse("2.5"), Decimal(string: "2.5"))
        XCTAssertNil(Quantity.parse("-4"))
        XCTAssertNil(Quantity.parse("four"))
        XCTAssertNil(Quantity.parse(""))
        XCTAssertEqual(Quantity.text(40), "40")
    }

    // MARK: Vendor papers and keeping

    func testAVendorsPaperNamesTheVendorAndTheDayItEnds() {
        let found = VendorMatches(json: json(#"{"allowed": true, "fits": [{"key": "V-1", "name": "Coastal"}], "vendors": [{"key": "V-1", "name": "Coastal"}, {"key": "V-2", "name": "Hill"}]}"#))
        XCTAssertEqual(found.fits.map(\.key), ["V-1"])
        XCTAssertEqual(found.vendors.count, 2)
        let args = VendorMatches.fileArgs(vendor: "V-1", item: "insurance", expires: "2027-08-31", document: file)
        XCTAssertEqual(args["p_vendor_key"]?.string, "V-1")
        XCTAssertEqual(args["p_expires"]?.string, "2027-08-31")
        XCTAssertEqual(VendorMatches.fileArgs(vendor: "V-1", item: "interested_parties", expires: nil, document: file)["p_expires"], .null)
    }

    func testADocumentIsKeptWithItsOrderWhenItHasOne() {
        let kept = KeptDocument.args(document: file, kind: "statement", title: " December statement ", po: "PO-2304")
        XCTAssertEqual(kept["p_title"]?.string, "December statement")
        XCTAssertEqual(kept["p_po"]?.string, "PO-2304")
        XCTAssertNil(KeptDocument.args(document: file, kind: "other", title: "Notes", po: nil)["p_po"])
    }

    // MARK: Contracts

    private var contract: ContractForm {
        ContractForm(json: json(#"""
        {"allowed": true, "types": ["Services", "Goods"], "methods": ["Competitive proposals", "Not chosen yet"], "vendor_kinds": ["Company", "Not sure"],
         "vendors": [{"key": "V-1", "name": "Coastal"}], "contracts": [{"key": "K-1", "name": "Chiller service", "vendor": "V-1"}], "board_at": 50000,
         "guess": {"title": "Services Agreement", "vendor": "V-1", "amount": 60000, "starts": "2027-01-01", "ends": "2027-12-31", "type": "Services", "employees": "Not sure"},
         "next": "Purchasing reviews it.", "about": "K12 Stack looks for words and compares facts."}
        """#))
    }

    func testAContractFormSaysWhatIsStillMissing() {
        var facts = contract.guess
        XCTAssertEqual(contract.boardAt, 50000)
        XCTAssertEqual(facts.amount, "60000")
        XCTAssertEqual(facts.missing, "Say how the vendor was chosen. If that has not happened, choose Not chosen yet.")
        facts.method = "Not chosen yet"
        XCTAssertNil(facts.missing)
        facts.vendor = nil
        XCTAssertNotNil(facts.missing)
    }

    func testAContractGoesWithItsFactsItsCoveredWordsAndWhatCouldNotBeRead() {
        var facts = contract.guess
        facts.method = "Not chosen yet"
        let args = ContractForm.submitArgs(facts: facts.json(starts: "2027-01-01", ends: "2027-12-31"), text: "Tax ID 00-0000000",
                                           pages: DocumentPages(count: 4, unread: 1, tracked: 2, comments: 3), replacing: "CR-1", document: file)
        XCTAssertEqual(args["p_facts"]?["vendor"]?.string, "V-1")
        XCTAssertEqual(args["p_facts"]?["amount"]?.number, 60000)
        XCTAssertEqual(args["p_facts"]?["federal"]?.string, "Not sure")
        XCTAssertEqual(args["p_facts"]?["ends"]?.string, "2027-12-31")
        XCTAssertNil(args["p_facts"]?["board_action"])
        XCTAssertEqual(args["p_text"]?.string, "Tax ID (covered)")
        XCTAssertEqual(args["p_pages"], json(#"{"count": 4, "unread": 1, "tracked": 2, "comments": 3}"#))
        XCTAssertEqual(args["p_id"]?.string, "CR-1")
        XCTAssertNil(ContractForm.args(text: "x", name: nil, replacing: nil)["p_id"])
    }

    func testAReviewIsReadWithWhatWaitsFirst() {
        let review = ContractReview(json: json(#"""
        {"allowed": true, "id": "CR-1", "title": "Chiller service", "vendor": "Coastal", "status": "Sent back", "version": 2, "facts": {"amount": 60000, "type": "Services"},
         "sent_by": "Pat Lee", "mine": true, "note": "Add the insurance clause.", "open": 1, "may": {"answer": false, "replace": true},
         "why_not": "You sent this one in, so someone else in Purchasing reviews it.", "about": "It supports your counsel.",
         "findings": [
           {"id": "P-1", "area": "Purchasing rules", "name": "Insurance", "state": "Missing", "says": "No insurance clause.", "open": true},
           {"id": "T-1", "area": "Texas law", "name": "Prompt payment", "state": "Found", "says": "It is there.", "cite": "Gov't Code 2251.021",
            "source": "https://statutes.capitol.texas.gov/Docs/GV/htm/GV.2251.htm", "read_on": "2026-12-22", "open": false},
           {"id": "T-2", "area": "Texas law", "name": "Bonds", "state": "Does not apply", "says": "Not construction.", "open": false},
           {"id": "L-1", "area": "Your district", "name": "Local rule", "state": "Found", "says": "ok", "source": "https://elsewhere.example/x", "open": false}
         ]}
        """#))
        XCTAssertEqual(review.version, 2)
        XCTAssertEqual(review.amount, 60000)
        XCTAssertTrue(review.mayReplace)
        XCTAssertEqual(review.waiting.map(\.id), ["P-1"])
        XCTAssertEqual(review.areas.map(\.name), ["Texas law", "Your district"])
        XCTAssertEqual(review.doNotApply.map(\.id), ["T-2"])
        XCTAssertNotNil(review.findings.first { $0.id == "T-1" }?.source)
        XCTAssertNil(review.findings.first { $0.id == "L-1" }?.source, "only official pages are linked")
        XCTAssertEqual(ContractReview.args("CR-1"), .object(["p_id": .string("CR-1")]))
    }

    func testAContractToDoOpensTheReviewOrTheFix() {
        func item(_ key: String) -> WorkItem {
            WorkItem(source: "procurement.contract_review", stack: "procurement", key: key, title: "", detail: "", due: nil, link: "#/business_office/contract-review?r=CR-1")
        }
        XCTAssertEqual(ToDoReview.action(for: item("Contract:CR-1")), .contract(id: "CR-1", fix: false))
        XCTAssertEqual(ToDoReview.action(for: item("ContractFix:CR-1")), .contract(id: "CR-1", fix: true))
        XCTAssertEqual(ToDoReview.action(for: item("Contract:../x")), .web)
        XCTAssertEqual(OnTheWebsite.reason(for: "procurement.contract_review"), OnTheWebsite.contractReview)
    }

    // MARK: Files

    func testOfficeFilesGoToTheDistrictBucketUnderTheirOwnKind() {
        for (ext, words) in [("docx", "wordprocessingml.document"), ("xlsx", "spreadsheetml.sheet"), ("pptx", "presentationml.presentation")] {
            XCTAssertNotNil(UploadedDocument(sha256: sha, ext: ext))
            XCTAssertTrue(UploadedDocument.mimeType(ext).hasSuffix(words))
            XCTAssertTrue(ServerRequests.isDocumentPath("11111111-2222-3333-4444-555555555555/\(sha).\(ext)"))
        }
        XCTAssertNil(UploadedDocument(sha256: sha, ext: "docm"))
        XCTAssertNil(UploadedDocument(sha256: sha, ext: "doc"))
    }
}
