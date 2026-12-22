import Compression
import XCTest
@testable import K12StackCore

/// Word, Excel and PowerPoint files read on the phone (0310). The files are built here, part by part, so nothing
/// binary is kept in the repository.
final class OfficeTextTests: XCTestCase {
    /// One part of a pretend Office file. `declares` is the size the file claims, when a test makes it lie.
    private struct Part {
        var name: String
        var data: Data
        var deflated = false
        var encrypted = false
        var declares: Int?

        init(_ name: String, _ text: String, deflated: Bool = false, encrypted: Bool = false, declares: Int? = nil) {
            self.name = name
            data = Data(text.utf8)
            self.deflated = deflated
            self.encrypted = encrypted
            self.declares = declares
        }
    }

    private func u16(_ value: Int) -> [UInt8] { [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF)] }
    private func u32(_ value: Int) -> [UInt8] { u16(value & 0xFFFF) + u16((value >> 16) & 0xFFFF) }

    private func deflate(_ data: Data) -> [UInt8] {
        let plain = [UInt8](data)
        var out = [UInt8](repeating: 0, count: plain.count + 1024)
        let room = out.count
        let written = compression_encode_buffer(&out, room, plain, plain.count, nil, COMPRESSION_ZLIB)
        return Array(out.prefix(written))
    }

    private func zip(_ parts: [Part]) -> Data {
        var file: [UInt8] = []
        var directory: [UInt8] = []
        for part in parts {
            let name = [UInt8](part.name.utf8)
            let packed = part.deflated ? deflate(part.data) : [UInt8](part.data)
            let size = part.declares ?? part.data.count
            let offset = file.count
            // What a part's own header and the directory both say about it.
            var shared: [UInt8] = u16(20)
            shared += u16(part.encrypted ? 1 : 0)
            shared += u16(part.deflated ? 8 : 0)
            shared += u32(0) // time and day
            shared += u32(0) // checksum, which the reader does not use
            shared += u32(packed.count)
            shared += u32(size)
            shared += u16(name.count)
            shared += u16(0)
            file += u32(0x0403_4B50)
            file += shared
            file += name
            file += packed
            directory += u32(0x0201_4B50)
            directory += u16(20)
            directory += shared
            directory += [UInt8](repeating: 0, count: 10) // comment, disk and attributes
            directory += u32(offset)
            directory += name
        }
        let start = file.count
        file += directory
        file += u32(0x0605_4B50)
        file += u32(0)
        file += u16(parts.count)
        file += u16(parts.count)
        file += u32(directory.count)
        file += u32(start)
        file += u16(0)
        return Data(file)
    }

    private func problem(_ data: Data, _ ext: String = "docx") -> OfficeText.Problem? {
        do {
            _ = try OfficeText.read(data, ext: ext)
            return nil
        } catch {
            return error as? OfficeText.Problem
        }
    }

    private let letter = """
    <?xml version="1.0" encoding="UTF-8"?><w:document xmlns:w="w"><w:body>
    <w:p><w:r><w:t>Services Agreement</w:t></w:r></w:p>
    <w:p><w:r><w:t xml:space="preserve">Not to exceed </w:t></w:r><w:ins><w:r><w:t>$9,000.00</w:t></w:r></w:ins><w:del><w:r><w:delText>$8,000.00</w:delText></w:r></w:del></w:p>
    <w:tbl><w:tr><w:tc><w:p><w:r><w:t>Qty</w:t></w:r></w:p></w:tc><w:tc><w:p><w:r><w:t>40 &amp; up</w:t></w:r></w:p></w:tc></w:tr></w:tbl>
    </w:body></w:document>
    """

    func testAWordFileIsReadStoredOrDeflated() throws {
        for deflated in [false, true] {
            let file = zip([Part("word/document.xml", letter, deflated: deflated),
                            Part("word/comments.xml", #"<w:comments xmlns:w="w"><w:comment w:id="1"><w:p/></w:comment></w:comments>"#, deflated: deflated)])
            let read = try OfficeText.read(file, ext: "docx")
            let lines = read.text.components(separatedBy: "\n")
            XCTAssertEqual(lines.first, "Services Agreement")
            XCTAssertTrue(lines.contains("Not to exceed $9,000.00"), "a deleted price is not read as the price")
            XCTAssertTrue(lines.contains { $0.contains("Qty") && $0.contains("40 & up") }, "a table row stays on one line")
            XCTAssertEqual(read.tracked, 2)
            XCTAssertEqual(read.comments, 1)
            XCTAssertEqual(read.pages, 1)
        }
    }

    func testAnExcelSheetReadsAsRowsWithItsMoneyAndDays() throws {
        let strings = #"<sst><si><t>Air filters</t></si><si><r><t>Total </t></r><r><t>due</t></r></si></sst>"#
        let styles = #"<styleSheet><numFmts><numFmt numFmtId="164" formatCode="&quot;$&quot;#,##0.00"/></numFmts><cellStyleXfs><xf numFmtId="0"/></cellStyleXfs><cellXfs><xf numFmtId="0"/><xf numFmtId="164"/><xf numFmtId="14"/></cellXfs></styleSheet>"#
        let sheet = #"<worksheet><sheetData><row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1"><v>12</v></c><c r="C1" s="2"><v>46358</v></c></row><row r="2"><c r="A2" t="s"><v>1</v></c><c r="B2" s="1"><v>1234.5</v></c><c r="C2" t="inlineStr"><is><t>USD</t></is></c></row></sheetData></worksheet>"#
        let read = try OfficeText.read(zip([Part("xl/sharedStrings.xml", strings), Part("xl/styles.xml", styles), Part("xl/worksheets/sheet1.xml", sheet, deflated: true)]), ext: "xlsx")
        XCTAssertEqual(read.text, "Air filters\t12\t2026-12-02\nTotal due\t$1,234.50\tUSD")
        XCTAssertEqual(read.pages, 1)
    }

    func testSlidesAreReadInTheirOwnOrder() throws {
        func slide(_ words: String) -> String { "<p:sld xmlns:p=\"p\" xmlns:a=\"a\"><a:p><a:r><a:t>\(words)</a:t></a:r></a:p></p:sld>" }
        let read = try OfficeText.read(zip([Part("ppt/slides/slide10.xml", slide("Last")), Part("ppt/slides/slide2.xml", slide("Second")),
                                            Part("ppt/slides/slide1.xml", slide("First"))]), ext: "pptx")
        XCTAssertEqual(read.text, "First\nSecond\nLast")
        XCTAssertEqual(read.pages, 3)
    }

    func testAFileThatIsNotSafeToReadIsRefused() {
        XCTAssertEqual(problem(zip([Part("word/document.xml", letter), Part("word/vbaProject.bin", "x")])), .macros)
        XCTAssertEqual(problem(zip([Part("[Content_Types].xml", #"<Types><Override ContentType="application/vnd.ms-word.document.macroEnabled.main+xml"/></Types>"#),
                                    Part("word/document.xml", letter)])), .macros)
        XCTAssertEqual(problem(zip([Part("word/document.xml", letter, encrypted: true)])), .locked)
        XCTAssertEqual(problem(Data([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1] + [UInt8](repeating: 0, count: 64))), .locked)
        XCTAssertEqual(problem(Data("Just some words, long enough to be a file.".utf8)), .notOffice)
        XCTAssertEqual(problem(zip([Part("other.xml", "<a/>")])), .notOffice)
        XCTAssertEqual(problem(Data([0x50, 0x4B, 0x03, 0x04] + [UInt8](repeating: 0, count: 60))), .damaged)
    }

    func testAFileCannotUnpackToMoreThanTheLimit() {
        XCTAssertEqual(problem(zip([Part("word/document.xml", letter, deflated: true, declares: ZipReader.mostUnpacked + 1)])), .tooLarge)
        XCTAssertEqual(problem(zip([Part("word/document.xml", letter, deflated: true, declares: 10)])), .damaged, "a part that lies about its size stops")
        XCTAssertEqual(problem(zip((0...ZipReader.mostEntries).map { Part("part\($0).xml", "") })), .tooLarge)
    }

    func testTheXMLCanNotPullInAnythingElse() {
        let entity = #"<!DOCTYPE d [<!ENTITY a "aaaaaaaaaa">]><w:document xmlns:w="w"><w:p><w:r><w:t>&a;</w:t></w:r></w:p></w:document>"#
        XCTAssertEqual(problem(zip([Part("word/document.xml", entity)])), .damaged)
        XCTAssertEqual(problem(zip([Part("word/document.xml", "<w:document>")])), .damaged)
    }
}
