import XCTest
@testable import K12StackCore

final class MadeUpFilesTests: XCTestCase {
    private let sha = String(repeating: "a", count: 64)

    func testReadsTheServersListAndNothingOddlyNamed() throws {
        let json = try JSONValue.parse(Data(#"[{"sha256": "\#(sha)", "file": "sample-invoice.pdf"}, {"sha256": "\#(sha)", "file": "../secret.pdf"}, {"sha256": "x", "file": "a.pdf"}, {"sha256": "\#(sha)", "file": "sample-packing-slip.xlsx"}]"#.utf8))
        XCTAssertEqual(MadeUpFile.list(json).map(\.file), ["sample-invoice.pdf", "sample-packing-slip.xlsx"])
    }

    func testNamesAPersonReads() throws {
        func title(_ f: String) -> String? { MadeUpFile(sha256: sha, file: f)?.title }
        XCTAssertEqual(title("sample-invoice.pdf"), "Invoice")
        XCTAssertEqual(title("a-101-2.pdf"), "Drawing A-101, sheet 2")
        XCTAssertEqual(title("pir-bus-stop-notes.pdf"), "Records request bus stop notes")
    }

    func testOffersWhatThePlaceTakesWithItsOwnPapersFirst() {
        let all = ["a-101.pdf", "sample-packing-slip.xlsx", "sample-invoice.pdf"].compactMap { MadeUpFile(sha256: sha, file: $0) }
        XCTAssertEqual(MadeUpFile.fits(all, office: false).map(\.file), ["sample-invoice.pdf", "a-101.pdf"])
        XCTAssertEqual(MadeUpFile.fits(all, office: true).first?.file, "sample-invoice.pdf")
        XCTAssertEqual(MadeUpFile.fits(all, office: true).count, 3)
    }

    func testFindsTheFingerprintInAStoredPlace() {
        XCTAssertEqual(MadeUpFile.fingerprint(in: "org/work/\(sha).pdf"), sha)
        XCTAssertNil(MadeUpFile.fingerprint(in: "org/work/notes.pdf"))
        XCTAssertNil(MadeUpFile.fingerprint(in: ""))
    }

    func testRowsComeAsText() throws {
        XCTAssertEqual(MadeUpFile.rows(try JSONValue.parse(Data(#"[{"key": "OAK", "seats": 20}]"#.utf8))), [["key": "OAK", "seats": "20"]])
        XCTAssertNil(MadeUpFile.rows(.null))
    }
}
