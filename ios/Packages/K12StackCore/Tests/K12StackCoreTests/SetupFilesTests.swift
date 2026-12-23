import Foundation
import XCTest
@testable import K12StackCore

/// Files read on the phone and matched to our sheets (0542). Every name and number here is made up.
final class SetupFilesTests: XCTestCase {
    private func only(_ text: String, ext: String = "csv") throws -> SetupTable {
        let tables = try SetupFiles.tables(Data(text.utf8), ext: ext)
        XCTAssertEqual(tables.count, 1)
        return tables[0]
    }

    private func problem(_ text: String) -> SetupFiles.Problem? {
        do {
            _ = try SetupFiles.tables(Data(text.utf8), ext: "csv")
            return nil
        } catch {
            return error as? SetupFiles.Problem
        }
    }

    // MARK: Text files

    func testTheLineThatNamesTheColumnsIsFoundUnderTitleLines() throws {
        let table = try only("""
        Sample ISD,,,
        Schools as of 12/01/2026,,,

        School Code,School Name,Street,Grades
        RBE,Riverbend Elementary,100 River Bend Dr,PK-5
        ,,,
        OHS,"Oakdale High, North",200 Oak Ln,9-12
        School Code,School Name,Street,Grades
        LMS,Lakeside Middle,300 Lake Rd,6-8
        Total,3,,
        """)
        XCTAssertEqual(table.headers, ["School Code", "School Name", "Street", "Grades"])
        XCTAssertEqual(table.rows.map { $0[0] }, ["RBE", "OHS", "LMS"], "blank lines, names said again and totals are left out")
        XCTAssertEqual(table.rows[1][1], "Oakdale High, North")
        XCTAssertEqual(table.lines, [5, 7, 9], "a problem can name the line of the file")
    }

    func testTabsAndSemicolonsAreReadToo() throws {
        XCTAssertEqual(try only("Name\tEmail\nAna Ruiz\tana@example.org\n", ext: "txt").headers, ["Name", "Email"])
        XCTAssertEqual(try only("Name;Title\nRuiz, Ana;Nurse\n").rows, [["Ruiz, Ana", "Nurse"]])
    }

    func testAGroupCalledTotalIsARowAndATotalLineIsNot() throws {
        let table = try only("Group,Contact,Phone\nTotal Fitness Club,Lee Park,555-0100\nGrand total,1,\nTotal: 1,,\n")
        XCTAssertEqual(table.rows.map { $0[0] }, ["Total Fitness Club"])
    }

    func testColumnsWithNoNameOrTheSameNameStayApart() throws {
        let table = try only("Name,Phone,Phone,,\nAna Ruiz,555-0100,555-0101,Room 4,\n")
        XCTAssertEqual(table.headers, ["Name", "Phone", "Phone 2", "Column 4"])
        XCTAssertEqual(table.rows, [["Ana Ruiz", "555-0100", "555-0101", "Room 4"]])
    }

    func testAFileWithNoNamesForItsColumnsIsNotGuessedAt() {
        // The first line would be sent as column names, and here it is a person
        XCTAssertEqual(problem("Ana Ruiz,ana@example.org,555-201-0100\nLee Park,lee@example.org,555-201-0101\nSam,Cole,Nurse\n"), .noHeader)
        XCTAssertEqual(problem("Ana Ruiz,Nurse,Riverbend\nLee Park,Clerk,Oakdale\nSam Cole,Nurse,Oakdale\n"), .noHeader, "the first line says what a later one says")
        XCTAssertNil(problem("Name,School\nOakdale High,School\nBus Barn,Other\n"))
        XCTAssertEqual(problem(""), .empty)
        XCTAssertEqual(problem("Name,Email\n"), .empty)
    }

    func testAnOlderFileInWindowsLettersIsRead() throws {
        var data = Data("Name,Title\nJos".utf8)
        data.append(0xE9)
        data.append(Data(" Ruiz,Nurse\n".utf8))
        XCTAssertEqual(try SetupFiles.tables(data, ext: "csv").first?.rows, [["José Ruiz", "Nurse"]])
    }

    // MARK: Shapes

    func testAShapeHoldsNothingOfTheValue() {
        XCTAssertEqual(SetupFiles.shape("Ana Ruiz"), "a a")
        XCTAssertEqual(SetupFiles.shape("12/01/2026"), "99/99/9999")
        XCTAssertEqual(SetupFiles.shape("josé.ruiz@example.org"), "a.a@a.a")
        XCTAssertEqual(SetupFiles.shape("$1,250.00"), "$9,999.99")
        XCTAssertEqual(SetupFiles.shape("€5 ✓"), "?9 ?")
        XCTAssertLessThanOrEqual(SetupFiles.shape(String(repeating: "1", count: 500)).count, 40)
    }

    private let known = KnownHeaders(names: ["employee name", "first", "last", "e mail", "start", "room number", "name"], parts: ["room number", "last name"])

    func testAFileWithNoColumnNamesSendsNothingOfItsFirstRow() throws {
        let rows = ["Maria Lopez,mlopez@example.org,(281) 555-0142,4410 Oak St,03/14/2015,José Núñez", "Dev Patel,dpatel@example.org,281-555-0143,12 Elm,04/02/2014,Zoë Q"]
        let cells = rows.map { $0.components(separatedBy: ",") }
        let asked = SetupAsk(SetupTable(headers: cells[0], rows: cells), known: known)
        XCTAssertEqual(asked.names, ["column 1", "column 2", "column 3", "column 4", "column 5", "column 6"])
        let sent = String(decoding: SetupFiles.matchArgs(asked, kind: nil, app: nil).data, as: UTF8.self).lowercased()
        for word in rows.joined(separator: " ").lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }) where word.count > 1 {
            XCTAssertFalse(sent.contains(word), "\(word) left the phone")
        }
    }

    func testAColumnIsCalledByANameWeKnowPartOfOneOrItsNumber() {
        let table = SetupTable(headers: ["Room_Number", "ROOM NUMBER", "Student Last Name (Legal)", "Notes from Ms. Lopez", "Emp SSN", "Routing #"], rows: [["12", "", "a", "b", "c", "d"]])
        let asked = SetupAsk(table, known: known)
        XCTAssertEqual(asked.names, ["room number", "room number 2", "last name 3", "column 4"])
        XCTAssertEqual(asked.held, [SetupMatch.Refused(header: "Emp SSN", why: "identity numbers"), SetupMatch.Refused(header: "Routing #", why: "bank, card or sign-in numbers")])
        XCTAssertEqual(asked.lines, ["room number: 99", "room number 2: empty", "last name 3: a", "column 4: a"])
        let match = asked.read(json(#"{"allowed": true, "refused": [{"header": "column 4", "why": "x"}], "sheets": []}"#))
        XCTAssertEqual(match.refused.map(\.header), ["Emp SSN", "Routing #", "Notes from Ms. Lopez"], "the person sees their own names")
        XCTAssertNil(KnownHeaders(json: json("{}")), "with no list to go by, nothing is asked")
    }

    func testWhatIsSentToBeMatchedIsNamesAndShapesOnly() throws {
        let table = try only("Employee Name,Work Email,Start\nAna Ruiz,ana@example.org,08/01/2024\nLee Park,lee@example.org,08/15/2023\nSam Cole,,\n")
        let args = SetupFiles.matchArgs(SetupAsk(table, known: known), kind: nil, app: "hr")
        XCTAssertEqual(args["p_headers"], .array([.string("employee name"), .string("column 2"), .string("start")]))
        XCTAssertEqual(args["p_shapes"], .object(["employee name": .string("a a"), "column 2": .string("a@a.a"), "start": .string("99/99/9999")]))
        XCTAssertEqual(args["p_kind"], .null)
        let sent = String(decoding: args.data, as: UTF8.self)
        for value in ["Ruiz", "lee@", "2024", "Cole"] { XCTAssertFalse(sent.contains(value), "\(value) left the phone") }
    }

    func testSocialSecurityNumbersStopTheFileButAccountCodesDoNot() throws {
        let staff = try only("Name,Tax number\nAna Ruiz,\nLee Park,900-12-3456\n")
        XCTAssertThrowsError(try SetupFiles.check(staff)) { XCTAssertEqual($0 as? SetupFiles.Problem, .socialSecurity) }
        XCTAssertEqual(SetupFiles.Problem.socialSecurity.words, "This file has a column that looks like Social Security numbers. It stays on your phone.")
        XCTAssertNoThrow(try SetupFiles.check(try only("Account,Amount\n199-51-6319,100\n")))
        XCTAssertTrue(SetupFiles.hasSocialSecurity("Old number (900-12-3456)"))
        XCTAssertFalse(SetupFiles.hasSocialSecurity("1900-12-34567"))
        XCTAssertFalse(SetupFiles.hasSocialSecurity("2026-12-01"))
    }

    // MARK: Matching

    private let peopleReply = """
    {"allowed": true, "refused": [{"header": "Bank Account", "why": "bank, card or sign-in numbers"}],
     "sheets": [{"kind": "people", "title": "Staff and accounts", "who": "System Architect", "how": "guess", "score": 0.9,
       "map": {"full_name": {"from": ["First", "Last"], "how": "join", "sure": true}, "email": {"from": ["E-mail"], "sure": false}},
       "missing": ["department"], "left_out": ["Hair Color"],
       "columns": [{"name": "full_name", "required": true, "type": "text", "help": "", "example": "Ana Ruiz"},
                   {"name": "email", "required": true, "type": "email", "help": "", "example": "ana@example.org"},
                   {"name": "department", "required": true, "type": "org unit id", "help": "", "example": "maintenance"},
                   {"name": "title", "required": false, "type": "text", "help": "", "example": "Nurse"}]}]}
    """

    func testRowsHoldOnlyOurColumns() throws {
        let match = SetupMatch(json: json(peopleReply))
        XCTAssertNil(match.refusal)
        XCTAssertEqual(match.refused.map(\.header), ["Bank Account"])
        var sheet = try XCTUnwrap(match.sheets.first)
        XCTAssertEqual(sheet.missing.map(\.name), ["department"])
        XCTAssertEqual(sheet.map["email"]?.sure, false)
        sheet.map["department"] = SetupColumnMatch(from: [], how: .same, value: " maintenance ")
        XCTAssertTrue(sheet.missing.isEmpty)
        let table = try only("First,Last,E-mail,Hair Color,Bank Account\nAna,Ruiz,ana@example.org,Brown,000123\nLee,,lee@example.org,Red,000124\n,,,Black,\n")
        let built = sheet.rows(table)
        XCTAssertEqual(built.rows, [["full_name": "Ana Ruiz", "email": "ana@example.org", "department": "maintenance"],
                                    ["full_name": "Lee", "email": "lee@example.org", "department": "maintenance"]],
                       "a row with nothing of ours is not sent")
        XCTAssertEqual(built.lines, [2, 3])
        XCTAssertEqual(sheet.leftOut(table.headers), ["Hair Color", "Bank Account"])
        let sent = String(decoding: sheet.kind.loadArgs(rows: built.rows, commit: true, filename: "staff.csv").data, as: UTF8.self)
        for value in ["Brown", "000123", "Hair"] { XCTAssertFalse(sent.contains(value), "\(value) left the phone") }
        let asked = SetupAsk(table, known: known)
        XCTAssertEqual(sheet.saveArgs(asked)["p_headers"], .array(["first", "last", "e mail", "column 4"].map { .string($0) }))
        XCTAssertEqual(sheet.saveArgs(asked)["p_map"]?["full_name"], json(#"{"from": ["first", "last"], "how": "join", "sure": true}"#))
        XCTAssertEqual(sheet.saveArgs(asked)["p_map"]?["department"]?["from"], .array([]))
    }

    func testAFullNameIsSplitEitherWay() {
        XCTAssertEqual([SetupName("Ruiz, Ana M").last, SetupName("Ruiz, Ana M").first], ["Ruiz", "Ana M"])
        XCTAssertEqual([SetupName("Ana M Ruiz").last, SetupName("Ana M Ruiz").first], ["Ruiz", "Ana M"])
        XCTAssertEqual([SetupName("Lee Park Jr.").last, SetupName("Lee Park Jr.").first], ["Park Jr.", "Lee"])
        XCTAssertEqual([SetupName("Park, Jr., Lee").last, SetupName("Park, Jr., Lee").first], ["Park Jr.", "Lee"])
        XCTAssertEqual([SetupName("Ruiz").last, SetupName("Ruiz").first], ["Ruiz", ""])
        XCTAssertEqual([SetupName("").last, SetupName("").first], ["", ""])
        let at = ["Student": 0]
        XCTAssertEqual(SetupColumnMatch(from: ["Student"], how: .last).read(["Ruiz, Ana"], at), "Ruiz")
        XCTAssertEqual(SetupColumnMatch(from: ["Student"], how: .first).read(["Ruiz, Ana"], at), "Ana")
        XCTAssertNil(SetupColumnMatch(from: ["Gone"]).read(["Ruiz, Ana"], at))
    }

    func testARefusalIsKeptInTheServersWords() {
        XCTAssertEqual(SetupMatch(json: json(#"{"allowed": false, "reason": "Only district staff load files."}"#)).refusal, "Only district staff load files.")
    }

    // MARK: Excel and Word

    /// A zip with its parts stored, enough for the reader.
    private func zip(_ parts: [(String, String)]) -> Data {
        func u16(_ v: Int) -> [UInt8] { [UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)] }
        func u32(_ v: Int) -> [UInt8] { u16(v & 0xFFFF) + u16((v >> 16) & 0xFFFF) }
        var file: [UInt8] = []
        var directory: [UInt8] = []
        for (path, text) in parts {
            let name = [UInt8](path.utf8)
            let bytes = [UInt8](text.utf8)
            let offset = file.count
            var shared: [UInt8] = u16(20) + u16(0) + u16(0)
            shared += u32(0)
            shared += u32(0)
            shared += u32(bytes.count)
            shared += u32(bytes.count)
            shared += u16(name.count)
            shared += u16(0)
            file += u32(0x0403_4B50)
            file += shared
            file += name
            file += bytes
            directory += u32(0x0201_4B50)
            directory += u16(20)
            directory += shared
            directory += [UInt8](repeating: 0, count: 10)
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

    func testAWorkbookKeepsItsEmptyCellsItsDaysAndItsZeros() throws {
        let book = #"<workbook xmlns:r="r"><sheets><sheet name="Notes" sheetId="1" r:id="rId1"/><sheet name="Old" sheetId="3" state="hidden" r:id="rId3"/><sheet name="Buses" sheetId="2" r:id="rId2"/></sheets></workbook>"#
        let links = #"<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Target="/xl/worksheets/sheet2.xml"/><Relationship Id="rId3" Target="worksheets/sheet3.xml"/></Relationships>"#
        let strings = "<sst><si><t>Bus</t></si><si><t>In service</t></si><si><t>ZIP</t></si><si><t>Miles</t></si><si><t>Spare</t></si></sst>"
        let styles = #"<styleSheet><numFmts><numFmt numFmtId="164" formatCode="00000"/></numFmts><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/><xf numFmtId="164"/><xf numFmtId="22"/></cellXfs></styleSheet>"#
        let buses = #"""
        <worksheet><sheetData>
        <row r="1"><c r="A1" t="inlineStr"><is><t>Bus list</t></is></c></row>
        <row r="3"><c r="A3" t="s"><v>0</v></c><c r="B3" t="s"><v>1</v></c><c r="C3" t="s"><v>2</v></c><c r="D3" t="s"><v>3</v></c><c r="E3" t="s"><v>4</v></c></row>
        <row r="4"><c r="A4"><v>14</v></c><c r="B4" s="1"><v>46358</v></c><c r="D4"><v>1200.1000000000001</v></c><c r="E4" t="b"><v>1</v></c></row>
        <row r="5"><c r="A5"><v>15</v></c><c r="B5" s="3"><v>46358.5</v></c><c r="C5" s="2"><v>1234</v></c></row>
        </sheetData></worksheet>
        """#
        let file = zip([("xl/workbook.xml", book), ("xl/_rels/workbook.xml.rels", links), ("xl/sharedStrings.xml", strings), ("xl/styles.xml", styles),
                        ("xl/worksheets/sheet1.xml", "<worksheet><sheetData/></worksheet>"), ("xl/worksheets/sheet2.xml", buses),
                        ("xl/worksheets/sheet3.xml", buses)])
        let tables = try SetupFiles.tables(file, ext: "xlsx")
        XCTAssertEqual(tables.map(\.name), ["Buses"], "a tab with nothing on it and a hidden one are passed over")
        XCTAssertEqual(tables[0].headers, ["Bus", "In service", "ZIP", "Miles", "Spare"])
        XCTAssertEqual(tables[0].rows, [["14", "2026-12-02", "", "1200.1", "yes"], ["15", "2026-12-02 12:00", "01234", "", ""]])
        XCTAssertEqual(tables[0].lines, [4, 5])
    }

    func testACellsLetterIsItsColumn() {
        XCTAssertEqual(SetupWorkbook.CellsReader.column("A1"), 0)
        XCTAssertEqual(SetupWorkbook.CellsReader.column("AB12"), 27)
        XCTAssertNil(SetupWorkbook.CellsReader.column("12"))
    }

    func testAWordTableIsReadAsCells() throws {
        func cell(_ words: String) -> String { "<w:tc><w:p><w:r><w:t>\(words)</w:t></w:r></w:p></w:tc>" }
        func row(_ cells: [String]) -> String { "<w:tr>" + cells.map(cell).joined() + "</w:tr>" }
        let body = #"<w:document xmlns:w="w"><w:body><w:p><w:r><w:t>Our rooms</w:t></w:r></w:p><w:tbl>"#
            + row(["Room", "Seats", "Rate"]) + row(["Main gym", "", "$45.00"]) + row(["Library", "60", "$20.00"]) + "</w:tbl></w:body></w:document>"
        let tables = try SetupFiles.tables(zip([("word/document.xml", body)]), ext: "docx")
        XCTAssertEqual(tables.first?.headers, ["Room", "Seats", "Rate"])
        XCTAssertEqual(tables.first?.rows, [["Main gym", "", "$45.00"], ["Library", "60", "$20.00"]])
    }

    func testAFileThatIsNotOneOfTheseIsRefusedInWords() {
        XCTAssertThrowsError(try SetupFiles.tables(Data("just words".utf8), ext: "xlsx")) { XCTAssertEqual($0 as? SetupFiles.Problem, .office(.notOffice)) }
    }

    // MARK: PDF

    func testAPDFsWordsGoBackInTheirColumns() throws {
        func w(_ text: String, _ left: Double, _ middle: Double, page: Int = 0) -> SetupFiles.Word {
            SetupFiles.Word(text, page: page, left: left, right: left + Double(text.count) * 5, middle: middle, height: 10)
        }
        let table = try SetupFiles.table(words: [
            w("Sample", 50, 20), w("ISD", 84, 20),
            w("Name", 50, 50), w("Title", 200, 50), w("School", 300, 50),
            w("Ana", 50, 70), w("Ruiz", 68, 70), w("Nurse", 200, 71), w("Riverbend", 300, 70),
            w("Lee", 50, 90), w("Park", 68, 90), w("Oakdale", 300, 90),
            w("Page", 280, 200), w("1", 302, 200),
            w("Name", 50, 50, page: 1), w("Title", 200, 50, page: 1), w("School", 300, 50, page: 1),
            w("Sam", 50, 70, page: 1), w("Cole", 68, 70, page: 1), w("Clerk", 200, 70, page: 1), w("Lakeside", 300, 70, page: 1),
        ])
        XCTAssertEqual(table.headers, ["Name", "Title", "School"])
        XCTAssertEqual(table.rows, [["Ana Ruiz", "Nurse", "Riverbend"], ["Lee Park", "", "Oakdale"], ["Sam Cole", "Clerk", "Lakeside"]])
    }

    func testAPDFWithOnlyItsTextIsReadByItsGaps() throws {
        let table = try SetupFiles.table(pdfText: "Room rates\nRoom   Rate\nMain gym   $45.00\nLibrary\t$20.00\n")
        XCTAssertEqual(table.headers, ["Room", "Rate"])
        XCTAssertEqual(table.rows, [["Main gym", "$45.00"], ["Library", "$20.00"]])
    }
}
