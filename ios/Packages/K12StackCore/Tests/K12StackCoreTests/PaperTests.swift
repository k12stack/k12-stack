import XCTest
@testable import K12StackCore

/// A paper drawn from the server's blocks, and a zip any computer opens (0365).
final class PaperTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testAPaperKeepsItsOrderAndRunsNoMarkup() {
        let paper = Paper(json: json(#"""
        {"allowed": true, "title": "District plan: 2026-27, version 1", "foot": "Printed today.", "blocks": [
          {"k": "h1", "x": "Plan <b>"}, {"k": "facts", "x": [["Measure", "a & b"], ["Odd one"]]}, {"k": "list", "x": ["<script>"]}, {"k": "note", "x": "n"}, {"k": "p", "x": ""}]}
        """#))
        XCTAssertTrue(paper.allowed)
        XCTAssertEqual(paper.blocks, [.heading(1, "Plan <b>"), .facts([["Measure", "a & b"]]), .list(["<script>"]), .note("n")])
        let html = paper.html()
        XCTAssertTrue(html.contains("<h1>Plan &lt;b&gt;</h1><table><tr><th>Measure</th><td>a &amp; b</td></tr></table><ul><li>&lt;script&gt;</li></ul><p class=\"n\">n</p><p>Printed today.</p>"))
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertEqual(paper.fileName, "District plan 2026-27, version 1")
        XCTAssertNil(paper.name, "A plan has no files, so it is a PDF")
    }

    func testAGrantsListNamesItsFilesAndWhatIsWrong() {
        let paper = Paper(json: json(#"""
        {"allowed": true, "title": "Requirement list", "name": "Title I 2026-27", "blocks": [], "files": [
          {"name": "01 Meeting/01 Minutes.pdf", "document": "d1", "path": "org/d1.pdf", "sha256": "ab"}, {"name": "02 Policy/01 Policy", "document": "d2", "path": null, "sha256": "cd"}, {"name": "broken"}]}
        """#))
        XCTAssertEqual(paper.files.map(\.name), ["01 Meeting/01 Minutes.pdf", "02 Policy/01 Policy"])
        XCTAssertNil(paper.files[1].path)
        XCTAssertTrue(paper.html(problems: ["02 Policy/01 Policy: no file is stored for it."]).contains("<h2>Files to look at</h2><ul><li>02 Policy/01 Policy: no file is stored for it.</li></ul>"))
    }

    func testTheZipIsWrittenAsTheFormatSays() {
        XCTAssertEqual(Zip.crc32(Data("123456789".utf8)), 0xCBF4_3926)
        let zip = Zip.store([(name: "a/é.txt", data: Data("hi".utf8)), (name: "b", data: Data())])
        XCTAssertEqual([UInt8](zip.prefix(4)), [0x50, 0x4B, 0x03, 0x04])
        // 30 + 8 (the name) + 2, then 30 + 1; the directory is 46 + 8 and 46 + 1; the end is 22
        XCTAssertEqual(zip.count, 40 + 31 + 54 + 47 + 22)
        let end = [UInt8](zip.suffix(22))
        XCTAssertEqual(Array(end[0..<4]), [0x50, 0x4B, 0x05, 0x06])
        XCTAssertEqual(end[10], 2, "Two files")
        XCTAssertEqual(end[12], 101, "The directory's size")
        XCTAssertEqual(end[16], 71, "and where it starts")
    }

    func testAStepMayMakeAPaperOrOpenTheOtherStack() {
        let step = PlanningPublicScreens.Action(json: json(#"{"id": "print", "label": "Print or save as a PDF", "paper": {"call": "pf_plan_paper", "args": {"p_id": "P1"}}}"#))
        XCTAssertEqual(step?.paper, PlanningPublicScreens.PaperCall(call: .pf_plan_paper, args: ["p_id": .string("P1")]))
        XCTAssertEqual(step?.isLink, false)
        XCTAssertNil(PlanningPublicScreens.Action(json: json(#"{"id": "x", "label": "No", "paper": {"call": "drop_everything", "args": {}}}"#)))
        let row = BusinessScreens.row(json(#"{"id": "T1", "title": "Title I", "open": {"stack": "planning_funding", "screen": "Grants", "label": "Open the grant record", "args": {"grant": "G1"}}}"#))
        XCTAssertEqual(row?.open, PlanningPublicScreens.Open(screen: "Grants", args: ["grant": .string("G1")], stack: "planning_funding", label: "Open the grant record"))
    }
}
