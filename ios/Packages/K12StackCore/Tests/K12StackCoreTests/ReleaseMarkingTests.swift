import CryptoKit
import XCTest
@testable import K12StackCore

/// Marking and the redacted copy on the phone (0371): the same bytes as the website's, the same patterns, and what is sent.
final class ReleaseMarkingTests: XCTestCase {
    /// A made-up picture, 16 by 8 dots, with a comment in it.
    private let picture = Data(base64Encoded: "/9j/4AAQSkZJRgABAQAAAQABAAD//gAJbWFkZSB1cP/bAEMADQkKCwoIDQsKCw4ODQ8TIBUTEhITJxweFyAuKTEwLiktLDM6Sj4zNkY3LC1AV0FGTE5SU1IyPlphWlBgSlFST//bAEMBDg4OExETJhUVJk81LTVPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT//AABEIAAgAEAMBIgACEQEDEQH/xAAfAAABBQEBAQEBAQAAAAAAAAAAAQIDBAUGBwgJCgv/xAC1EAACAQMDAgQDBQUEBAAAAX0BAgMABBEFEiExQQYTUWEHInEUMoGRoQgjQrHBFVLR8CQzYnKCCQoWFxgZGiUmJygpKjQ1Njc4OTpDREVGR0hJSlNUVVZXWFlaY2RlZmdoaWpzdHV2d3h5eoOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4eLj5OXm5+jp6vHy8/T19vf4+fr/xAAfAQADAQEBAQEBAQEBAAAAAAAAAQIDBAUGBwgJCgv/xAC1EQACAQIEBAMEBwUEBAABAncAAQIDEQQFITEGEkFRB2FxEyIygQgUQpGhscEJIzNS8BVictEKFiQ04SXxFxgZGiYnKCkqNTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqCg4SFhoeIiYqSk5SVlpeYmZqio6Slpqeoqaqys7S1tre4ubrCw8TFxsfIycrS09TV1tfY2dri4+Tl5ufo6ery8/T19vf4+fr/2gAMAwEAAhEDEQA/AMKiiivOPsT/2Q==")!

    private func sha(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    func testACopyIsTheSameBytesTheWebsiteMakes() throws {
        let clean = try PicturePdf.clean(picture)
        XCTAssertEqual(picture.count, 643)
        XCTAssertEqual(clean.count, 614, "The comment is gone")
        let size = try PicturePdf.size(clean)
        XCTAssertEqual(size.width, 16)
        XCTAssertEqual(size.height, 8)
        let made = try PicturePdf.build([PicturePdf.Page(jpeg: clean, width: 612, height: 792), PicturePdf.Page(jpeg: clean, width: 792, height: 612.5)])
        XCTAssertEqual(made.count, 2343)
        // from app/picture-pdf.js, for the same two pages (app/tests/picture-pdf.test.mjs checks the same number)
        XCTAssertEqual(sha(made), "20e69bc553c53482e6e7cf1d32ab071a29d92800812b7af0371f01fe3d5bfa98")
    }

    func testAPictureThatCarriesMoreIsRefused() {
        XCTAssertThrowsError(try PicturePdf.size(picture))
        XCTAssertThrowsError(try PicturePdf.build([PicturePdf.Page(jpeg: picture, width: 612, height: 792)]))
        XCTAssertThrowsError(try PicturePdf.build([]))
        XCTAssertThrowsError(try PicturePdf.clean(Data("not a picture".utf8)))
    }

    func testLikelyDetailsAreFoundWhereTheyAre() {
        let line = "student Jamal Whitaker, student ID 4471902. The parent, Denise Whitaker, called from"
        let found = PersonalDetails.find(line).map { [$0.kind, (line as NSString).substring(with: $0.range)] }
        XCTAssertEqual(found, [["name", "student Jamal Whitaker"], ["id_number", "student ID 4471902"], ["name", "Denise Whitaker"]])
        XCTAssertEqual(PersonalDetails.find("The price holds for three years at Travis High School."), [])
        let two = "Nothing here\n(555) 010-0142 and denise.whitaker@example.com"
        XCTAssertEqual(PersonalDetails.findInLines(two).map { (two as NSString).substring(with: $0.range) }, ["(555) 010-0142", "denise.whitaker@example.com"])
    }

    func testAFileIsReadFromItsSetAndItsStepsSendOnlyBoxesAndReasons() throws {
        let answer = try JSONValue.parse(Data(#"""
        {"allowed": true, "can_manage": true, "request": {"id": "R1"}, "reasons": [{"key": "baseline:R-TX-PIA-005", "label": "Education record", "citation": "Tex. Gov't Code"}],
         "sets": [{"id": "S1", "status": "Draft", "files": [{"id": "F1", "title": "Email", "pages": [{"w": 612, "h": 792}], "treatment": "Pictures", "copy": "old", "marks_hash": "h1",
           "marks": [{"id": "M1", "page": 1, "x": 0.1, "y": 0.2, "w": 0.3, "h": 0.02, "state": "Marked", "reason": "baseline:R-TX-PIA-005", "by": "Isaac Mbeki"},
                     {"id": "M2", "page": 1, "x": 0.5, "y": 0.5, "w": 0.2, "h": 0.02, "state": "Set aside"}]}]}]}
        """#.utf8))
        let marking = try XCTUnwrap(ReleaseMarking(answer, file: "F1"))
        XCTAssertTrue(marking.canMark)
        XCTAssertEqual(marking.standing.map(\.id), ["M1"])
        XCTAssertNil(ReleaseMarking(answer, file: "F2"))
        let box = ReleaseMarking.Box(page: 1, x: 0.25, y: 0.5, width: 0.25, height: 0.125)
        XCTAssertEqual(marking.addArgs([(box: box, kind: nil)], reason: "baseline:R-TX-PIA-005"),
                       try JSONValue.parse(Data(#"{"p_file": "F1", "p_marks": [{"page": 1, "x": 0.25, "y": 0.5, "w": 0.25, "h": 0.125, "reason": "baseline:R-TX-PIA-005"}]}"#.utf8)))
        XCTAssertEqual(marking.addArgs([(box: box, kind: "phone")], reason: nil),
                       try JSONValue.parse(Data(#"{"p_file": "F1", "p_marks": [{"page": 1, "x": 0.25, "y": 0.5, "w": 0.25, "h": 0.125, "kind": "phone", "state": "Set aside"}]}"#.utf8)))
        XCTAssertEqual(marking.copyArgs(sha256: "ab", bytes: 9), try JSONValue.parse(Data(#"{"p_file": "F1", "p_fields": {"sha256": "ab", "bytes": 9, "marks": "h1"}}"#.utf8)))
        XCTAssertNil(ReleaseMarking.Box(page: 1, x: 0.5, y: 0.5, width: 0.001, height: 0.2).onThePage, "A tap is not a mark")
        XCTAssertEqual(ReleaseMarking.Box(page: 1, x: 0.75, y: -0.25, width: 0.5, height: 0.5).onThePage, ReleaseMarking.Box(page: 1, x: 0.75, y: 0, width: 0.25, height: 0.25))
    }

    func testARecordIsStoredOnlyWhereTheServerSaid() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        let id = "11111111-2222-3333-4444-555555555555"
        let path = "\(id)/\(id)/\(String(repeating: "a", count: 64)).pdf"
        XCTAssertEqual(try XCTUnwrap(requests.uploadRelease(Data([1]), path: path, accessToken: "t")).url?.path, "/storage/v1/object/public-records/\(path)")
        XCTAssertNil(requests.uploadRelease(Data([1]), path: "\(id)/../\(id).pdf", accessToken: "t"))
        XCTAssertNil(requests.uploadRelease(Data([1]), path: "district-documents/x.pdf", accessToken: "t"))
    }
}
