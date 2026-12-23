import Foundation

// Start your district: any file a district already has, read on the phone and matched to our sheets by the names of its
// columns (0542). The file stays here. What goes to the server first is only the column names K12 Stack knows (0564) and the
// shape of what is under each ("a", "99/99/9999"), never a value and never a column name in the file's own words. When the person loads the sheet, the rows are built with our columns
// only, so a column nobody matched never leaves the phone.

/// A sheet read from a file: the names of its columns, its rows, and the line of the file each row came from.
public struct SetupTable: Sendable, Equatable {
    public var name: String
    public var headers: [String]
    public var rows: [[String]]
    /// The line of the file each row was on, counted as a spreadsheet counts them, so a problem can point at it.
    public var lines: [Int]

    public init(name: String = "", headers: [String], rows: [[String]], lines: [Int]? = nil) {
        self.name = name
        self.headers = headers
        self.rows = rows
        self.lines = lines ?? rows.indices.map { $0 + 2 }
    }
}

public enum SetupFiles {
    /// The kinds of file the phone can turn into a sheet.
    public static let extensions: Set<String> = ["csv", "tsv", "txt", "xlsx", "docx", "pdf"]

    public enum Problem: Error, Equatable, Sendable {
        case empty, noHeader, socialSecurity
        case office(OfficeText.Problem)

        /// What to tell the person.
        public var words: String {
            switch self {
            case .empty: return "There are no rows in that file."
            case .noHeader: return "That file has no line that names its columns. Add one at the top, such as Name, Email and School, then choose the file again."
            case .socialSecurity: return "This file has a column that looks like Social Security numbers. It stays on your phone."
            case let .office(problem): return problem.words
            }
        }
    }

    // MARK: Reading a file

    /// Every sheet or table in the file that has rows, in the file's order. A PDF's words are read by the app and come
    /// through `table(pdfText:)` or `table(words:)`.
    public static func tables(_ data: Data, ext: String) throws -> [SetupTable] {
        let grids: [(name: String, rows: [[String]])]
        switch ext.lowercased() {
        case "xlsx": grids = try office { try SetupWorkbook.sheets(data) }
        case "docx": grids = try office { try SetupWordTables.tables(data) }
        default: grids = [("", delimited(text(data)))]
        }
        var found: [SetupTable] = []
        var problem = Problem.empty
        for grid in grids {
            do {
                found.append(try table(name: grid.name, grid: grid.rows))
            } catch let why as Problem {
                if why == .noHeader { problem = why }
            }
        }
        guard !found.isEmpty else { throw problem }
        return found
    }

    /// The one to start with when a file has several: the one with the most in it.
    public static func largest(_ tables: [SetupTable]) -> SetupTable? {
        tables.max { $0.rows.count * $0.headers.count < $1.rows.count * $1.headers.count }
    }

    private static func office<T>(_ read: () throws -> T) throws -> T {
        do {
            return try read()
        } catch let problem as OfficeText.Problem {
            throw Problem.office(problem)
        }
    }

    /// A text file's words. Most are UTF-8; an older export is often in Windows' own letters.
    static func text(_ data: Data) -> String {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16) ?? ""
        }
        return String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1252) ?? String(decoding: data, as: UTF8.self)
    }

    /// Cells apart by commas, tabs or semicolons, whichever the file's first lines use most.
    static func delimited(_ text: String) -> [[String]] {
        var counts: [Character: Int] = [",": 0, "\t": 0, ";": 0]
        for line in text.prefix(4000).split(whereSeparator: \.isNewline).prefix(10) {
            for c in line where counts[c] != nil { counts[c, default: 0] += 1 }
        }
        let separators: [Character] = [",", "\t", ";"]
        let separator = separators.max { counts[$0, default: 0] < counts[$1, default: 0] } ?? ","
        return CSV.cells(text, separator: counts[separator] == 0 ? "," : separator, keepBlank: true).map { row in
            row.map { cell in
                // A spreadsheet's own way to keep "=1+1" as words
                if cell.hasPrefix("'"), let next = cell.dropFirst().first, "=+-@".contains(next) { return String(cell.dropFirst()) }
                return cell
            }
        }
    }

    // MARK: A PDF

    /// A PDF's words as lines of text, its cells apart by a tab or by two spaces or more.
    public static func table(pdfText text: String) throws -> SetupTable {
        let grid = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map { line in
            line.replacingOccurrences(of: #"\t| {2,}"#, with: "\u{1F}", options: .regularExpression)
                .components(separatedBy: "\u{1F}")
        }
        return try table(name: "", grid: grid)
    }

    /// One word of a PDF page and where it stands. `middle` counts down the page.
    public struct Word: Sendable, Equatable {
        public var text: String
        public var page: Int
        public var left: Double
        public var right: Double
        public var middle: Double
        public var height: Double

        public init(_ text: String, page: Int = 0, left: Double, right: Double, middle: Double, height: Double) {
            self.text = text
            self.page = page
            self.left = left
            self.right = right
            self.middle = middle
            self.height = height
        }
    }

    /// A PDF's words put back in their columns by where they stand, so an empty cell stays empty.
    public static func table(words: [Word]) throws -> SetupTable {
        struct Piece { var text: String; var left: Double; var right: Double }
        // Words on one line, top to bottom
        var lines: [[Word]] = []
        for word in words.sorted(by: { ($0.page, $0.middle, $0.left) < ($1.page, $1.middle, $1.left) }) {
            if let last = lines.last?.first, last.page == word.page, abs(last.middle - word.middle) < max(last.height, word.height) * 0.5 {
                lines[lines.count - 1].append(word)
            } else {
                lines.append([word])
            }
        }
        // Words that stand close together are one cell
        let pieces = lines.map { line -> [Piece] in
            var out: [Piece] = []
            for word in line.sorted(by: { $0.left < $1.left }) {
                if let last = out.last, word.left - last.right < word.height * 0.7 {
                    out[out.count - 1].text += " " + word.text
                    out[out.count - 1].right = max(last.right, word.right)
                } else {
                    out.append(Piece(text: word.text, left: word.left, right: word.right))
                }
            }
            return out
        }
        guard let at = headerRow(pieces.map { $0.map(\.text) }) else {
            throw pieces.contains { !$0.isEmpty } ? Problem.noHeader : Problem.empty
        }
        let columns = pieces[at]
        var grid = pieces[..<at].map { $0.map(\.text) }
        grid.append(columns.map(\.text))
        for line in pieces[(at + 1)...] {
            var row = [String](repeating: "", count: columns.count)
            for piece in line {
                // The column it stands under, or the nearest one
                func away(_ c: Piece) -> Double {
                    let overlap = min(c.right, piece.right) - max(c.left, piece.left)
                    return overlap > 0 ? -overlap : max(c.left - piece.right, piece.left - c.right)
                }
                guard let to = columns.indices.min(by: { away(columns[$0]) < away(columns[$1]) }) else { continue }
                row[to] = row[to].isEmpty ? piece.text : row[to] + " " + piece.text
            }
            grid.append(row)
        }
        return try table(name: "", grid: grid, header: at)
    }

    // MARK: From cells to a table

    /// The table in a grid of cells: the line that names the columns is found even when title lines come first, and blank
    /// lines, the names said again on the next page, and totals are left out.
    static func table(name: String, grid: [[String]], header: Int? = nil) throws -> SetupTable {
        let cells = grid.map { $0.map(clean) }
        guard cells.contains(where: { $0.contains { !$0.isEmpty } }) else { throw Problem.empty }
        guard let at = header ?? headerRow(cells) else { throw Problem.noHeader }
        let top = cells[at]
        let width = max(top.count, cells[(at + 1)...].map(\.count).max() ?? 0)
        // A column with no name and nothing under it is dropped. One with something under it is named by its place.
        var keep: [Int] = []
        var headers: [String] = []
        for i in 0..<width {
            var title = i < top.count ? top[i] : ""
            if title.isEmpty {
                guard cells[(at + 1)...].contains(where: { i < $0.count && !$0[i].isEmpty }) else { continue }
                title = "Column \(i + 1)"
            }
            var unique = title
            var n = 2
            while headers.contains(unique) {
                unique = "\(title) \(n)"
                n += 1
            }
            keep.append(i)
            headers.append(unique)
        }
        let named = keep.map { $0 < top.count ? top[$0].lowercased() : "" }
        var rows: [[String]] = []
        var lines: [Int] = []
        for (n, line) in cells.enumerated() where n > at {
            let row = keep.map { $0 < line.count ? line[$0] : "" }
            let filled = row.filter { !$0.isEmpty }
            if filled.isEmpty || isTotal(filled, of: headers.count) || isPageNumber(filled) { continue }
            // The names said again, as on each page of a report
            if row.map({ $0.lowercased() }) == named { continue }
            rows.append(row)
            lines.append(n + 1)
        }
        guard !rows.isEmpty else { throw Problem.empty }
        // The names are what is sent to be matched. A first line that says what the rows below it say ("Nurse", "Oakdale")
        // is a row too, so the file has no names and nothing of it is sent.
        for (i, title) in headers.enumerated() where !usualNames.contains(title.lowercased()) {
            guard !rows.contains(where: { $0[i].caseInsensitiveCompare(title) == .orderedSame }) else { throw Problem.noHeader }
        }
        return SetupTable(name: name, headers: headers, rows: rows, lines: lines)
    }

    /// Names a column often has that its rows may say too, such as a column School with the kind of place in it.
    private static let usualNames: Set<String> = [
        "school", "campus", "building", "location", "site", "office", "department", "name", "title", "position", "job", "kind", "type", "category",
        "status", "grade", "room", "date", "phone", "email", "address", "vendor", "student", "teacher", "staff", "employee", "other", "notes", "id",
    ]

    private static func clean(_ cell: String) -> String {
        cell.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The first line, near the top, that is about as wide as the rows below it and reads as names and not as values.
    static func headerRow(_ grid: [[String]]) -> Int? {
        let filled = grid.map { $0.map(clean).filter { !$0.isEmpty } }
        let widths = filled.map(\.count).filter { $0 >= 2 }.sorted()
        // One column only: the first line names it
        guard !widths.isEmpty else {
            return filled.firstIndex { !$0.isEmpty }.flatMap { looksLikeNames(filled[$0]) ? $0 : nil }
        }
        let usual = widths[widths.count / 2]
        let least = max(2, Int((Double(usual) * 0.6).rounded(.up)))
        for (n, line) in filled.enumerated().prefix(40) where line.count >= least {
            if looksLikeNames(line) { return n }
            // A line of values before any names: the file has no names, and its values are not taken for them, because
            // names are what is sent to be matched. "Printed: 12/20/2026" above the table is passed over.
            guard line[0].hasSuffix(":") || line[0].range(of: #"^(report|run|printed|date|page|as of|school year|fiscal year)\b"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        }
        return nil
    }

    /// Column names are words, most of them said once. An email, a date, a phone number or an amount is a value.
    static func looksLikeNames(_ line: [String]) -> Bool {
        guard Set(line.map { $0.lowercased() }).count >= Int((Double(line.count) * 0.6).rounded(.up)) else { return false }
        let numbers = line.filter { !$0.contains(where: \.isLetter) }
        guard numbers.count * 5 <= line.count else { return false }
        return !line.contains { cell in
            cell.contains("@") || cell.count > 80
                || cell.range(of: #"^\d{1,4}[/-]\d{1,2}[/-]\d{1,4}|^\(?\d{3}\)?[ .-]\d{3}[ .-]\d{4}$|^\$ ?\d|^\d{3}-\d{2}-\d{4}$"#, options: .regularExpression) != nil
        }
    }

    /// "Total", "Grand total: 412": a line that adds the others up. A group called Total Fitness is a row like any other.
    static func isTotal(_ filled: [String], of width: Int) -> Bool {
        guard let first = filled.first?.lowercased() else { return false }
        if first.range(of: #"^(grand |sub-?|sub )?totals?\s*:?\s*$"#, options: .regularExpression) != nil { return true }
        return filled.count * 2 <= width && first.range(of: #"^((grand |sub-?|sub )totals?|totals?( for| of|:| \$?\d))"#, options: .regularExpression) != nil
    }

    private static func isPageNumber(_ filled: [String]) -> Bool {
        filled.count == 1 && filled[0].range(of: #"^page \d+( of \d+)?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    // MARK: Shapes

    /// The shape of one value: every letter as a, with a run of them as one, and every digit as 9. Nothing of the value
    /// itself is left but its punctuation.
    public static func shape(_ value: String) -> String {
        var out = ""
        for c in value.prefix(200) {
            if c.isNumber {
                out.append("9")
            } else if c.isLetter {
                if out.last != "a" { out.append("a") }
            } else if c.isWhitespace {
                out.append(" ")
            } else {
                out.append(c.isASCII ? c : "?")
            }
            if out.count >= 40 { break }
        }
        return out
    }

    /// For each column, the shape most of its values have. A column with nothing in it has none.
    public static func shapes(_ table: SetupTable) -> [String: String] {
        var out: [String: String] = [:]
        for (i, header) in table.headers.enumerated() {
            var counts: [String: Int] = [:]
            for row in table.rows.prefix(1000) where i < row.count && !row[i].isEmpty { counts[shape(row[i]), default: 0] += 1 }
            // The same file always gives the same answer, so a tie goes to the first in order
            if let best = counts.sorted(by: { $0.key < $1.key }).max(by: { $0.value < $1.value }) { out[header] = best.key }
        }
        return out
    }

    /// Stops a file that holds what looks like Social Security numbers. An account code can look the same
    /// (199-51-6319), so a column named for accounts, budgets or codes is not read for this.
    public static func check(_ table: SetupTable) throws {
        for (i, header) in table.headers.enumerated() where !isAccount(header) {
            for row in table.rows where i < row.count {
                if hasSocialSecurity(row[i]) { throw Problem.socialSecurity }
            }
        }
    }

    /// 999-99-9999 standing alone, the same test the server makes on every row (_tidy, 0542).
    static func hasSocialSecurity(_ value: String) -> Bool {
        let bytes = Array(value.utf8)
        guard bytes.count >= 11 else { return false }
        let before = Set(" \t\n\r,;:(".utf8), after = Set(" \t\n\r,;:).".utf8)
        for start in 0...(bytes.count - 11) {
            if start > 0, !before.contains(bytes[start - 1]) { continue }
            if start + 11 < bytes.count, !after.contains(bytes[start + 11]) { continue }
            let fits = (0..<11).allSatisfy { i in
                let b = bytes[start + i]
                return i == 3 || i == 6 ? b == 0x2D : b >= 0x30 && b <= 0x39
            }
            if fits { return true }
        }
        return false
    }

    static func isAccount(_ header: String) -> Bool {
        header.lowercased().range(of: #"account|acct|budget|code|(^|[^a-z])gl([^a-z]|$)"#, options: .regularExpression) != nil
    }

    /// What match_file is asked: what each column is called, the shape under each, and which sheet, when that is known.
    public static func matchArgs(_ asked: SetupAsk, kind: String?, app: String?) -> JSONValue {
        .object([
            "p_headers": .array(asked.names.map { .string($0) }),
            "p_shapes": .object(asked.shapes.mapValues { .string($0) }),
            "p_kind": kind.map { .string($0) } ?? .null,
            "p_app": app.map { .string($0) } ?? .null,
        ])
    }
}

/// The column names K12 Stack knows, from its own sheets and other programs' exports (known_headers, 0564).
public struct KnownHeaders: Sendable, Equatable {
    public var names: Set<String>
    /// Our own columns' names, the longest first, looked for inside a longer one.
    public var parts: [String]

    public init(names: Set<String>, parts: [String]) {
        self.names = names
        self.parts = parts
    }

    public init?(json: JSONValue) {
        let names = (json["names"]?.array ?? []).compactMap(\.string)
        guard !names.isEmpty else { return nil }
        self.init(names: Set(names), parts: (json["parts"]?.array ?? []).compactMap(\.string))
    }
}

/// What the server is told about a file, and nothing else (0564, the same as sendable in app/setup-files.js). A column is
/// called by a name K12 Stack already knows, by part of one with the column's number, or "column 7". A file with no line of
/// column names has a person's row there, and none of it is sent.
public struct SetupAsk: Sendable, Equatable {
    /// The names sent, in the file's order.
    public private(set) var names: [String] = []
    /// The commonest shape under each of them.
    public private(set) var shapes: [String: String] = [:]
    /// Columns that stay here because their name says identity, bank, card or sign-in numbers.
    public private(set) var held: [SetupMatch.Refused] = []
    private var theirs: [String: String] = [:]
    private var sent: [String: String] = [:]

    public init(_ table: SetupTable, known: KnownHeaders) {
        let all = SetupFiles.shapes(table)
        for (i, header) in table.headers.enumerated() {
            let plain = SetupAsk.plain(header)
            let name: String
            if known.names.contains(plain), theirs[plain] == nil {
                name = plain
            } else if let why = SetupAsk.refused(plain) {
                held.append(SetupMatch.Refused(header: header, why: why))
                continue
            } else {
                let part = known.parts.first { " \(plain) ".contains(" \($0) ") }
                name = "\(part ?? "column") \(i + 1)"
            }
            names.append(name)
            theirs[name] = header
            sent[header] = name
            if let shape = all[header] { shapes[name] = shape }
        }
    }

    /// The server's answer, in the file's own column names again.
    public func read(_ json: JSONValue) -> SetupMatch {
        var match = SetupMatch(json: json)
        match.refused = held + match.refused.compactMap { r in theirs[r.header].map { SetupMatch.Refused(header: $0, why: r.why) } }
        match.sheets = match.sheets.map { sheet in
            var sheet = sheet
            sheet.map = sheet.map.mapValues { column in
                var column = column
                column.from = column.from.compactMap { theirs[$0] }
                return column
            }
            return sheet
        }
        return match
    }

    /// The names sent for these columns of the file, for the match a district keeps.
    func sentNames(_ headers: [String]) -> [String] { headers.compactMap { sent[$0] } }

    /// One line for each column, exactly as it was sent.
    public var lines: [String] { names.map { "\($0): \(shapes[$0] ?? "empty")" } }

    /// As _norm_header on the server: letters and digits, small, with nothing in square brackets.
    static func plain(_ header: String) -> String {
        header.lowercased().replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    /// As _header_refused on the server.
    static func refused(_ plain: String) -> String? {
        func says(_ words: String) -> Bool { plain.range(of: "(^| )(\(words))( |$)", options: .regularExpression) != nil }
        if says("ssn|ssn[0-9]*|soc sec.*|social security.*|social|itin|taxpayer id.*|tax id( number| no)?$|ein|fein|tin|passport.*|visa number|alien.*number") { return "identity numbers" }
        if says("routing.*|aba.*|iban|swift.*|bank account.*|direct deposit account.*|dd account.*|account no dd|card number|credit card.*|cvv|cvc|pin|password|passcode") { return "bank, card or sign-in numbers" }
        return nil
    }
}

// MARK: - The match

/// Where one of our columns comes from in the file.
public struct SetupColumnMatch: Sendable, Equatable {
    public enum How: String, Sendable {
        /// Two columns put together, such as a first name and a last name.
        case join
        /// The first or the last part of a full name.
        case first, last
        /// The same words on every row, typed by the person.
        case same
    }

    public var from: [String]
    public var how: How?
    public var value: String?
    public var sure: Bool

    public init(from: [String], how: How? = nil, value: String? = nil, sure: Bool = true) {
        self.from = from
        self.how = how
        self.value = value
        self.sure = sure
    }

    public init(json: JSONValue) {
        from = (json["from"]?.array ?? []).compactMap(\.string)
        how = json["how"]?.string.flatMap(How.init(rawValue:))
        value = json["value"]?.text
        sure = json["sure"]?.bool ?? false
    }

    public var json: JSONValue {
        var out: [String: JSONValue] = ["from": .array(from.map { .string($0) }), "sure": .bool(sure)]
        if let how { out["how"] = .string(how.rawValue) }
        if let value { out["value"] = .string(value) }
        return .object(out)
    }

    /// This column's value on one row of the file, or nil when there is none.
    func read(_ row: [String], _ at: [String: Int]) -> String? {
        func cell(_ header: String?) -> String {
            guard let header, let i = at[header], i < row.count else { return "" }
            return row[i]
        }
        let found: String
        switch how {
        case .same: found = value ?? ""
        case .join: found = from.map { cell($0) }.filter { !$0.isEmpty }.joined(separator: " ")
        case .first: found = SetupName(cell(from.first)).first
        case .last: found = SetupName(cell(from.first)).last
        case nil: found = cell(from.first)
        }
        let trimmed = found.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// A full name in one cell, "Last, First" or "First Last", in its two parts.
struct SetupName: Equatable {
    var first = ""
    var last = ""

    init(_ full: String) {
        let name = full.trimmingCharacters(in: .whitespaces)
        if let comma = name.firstIndex(of: ",") {
            last = name[..<comma].trimmingCharacters(in: .whitespaces)
            first = name[name.index(after: comma)...].trimmingCharacters(in: .whitespaces)
            // "Ruiz, Jr., Ana"
            if let next = first.firstIndex(of: ","), SetupName.isSuffix(String(first[..<next])) {
                last += " " + first[..<next].trimmingCharacters(in: .whitespaces)
                first = first[first.index(after: next)...].trimmingCharacters(in: .whitespaces)
            }
            return
        }
        var words = name.split(separator: " ").map(String.init)
        var ending: [String] = []
        if words.count > 2, let end = words.last, SetupName.isSuffix(end) {
            ending = [end]
            words.removeLast()
        }
        guard let end = words.popLast() else { return }
        last = ([end] + ending).joined(separator: " ")
        first = words.joined(separator: " ")
    }

    private static func isSuffix(_ word: String) -> Bool {
        ["jr", "sr", "ii", "iii", "iv"].contains(word.trimmingCharacters(in: CharacterSet(charactersIn: ". ")).lowercased())
    }
}

/// One of our sheets a file may be, and which of its columns goes where (match_file).
public struct SetupSheet: Sendable, Equatable, Identifiable {
    public var kind: ImportKind
    /// True when the district matched a file laid out like this one before.
    public var saved: Bool
    public var map: [String: SetupColumnMatch]
    public var id: String { kind.kind }

    public init?(json: JSONValue) {
        guard let kind = ImportKind(json: json) else { return nil }
        self.kind = kind
        saved = json["how"]?.string == "saved"
        map = (json["map"]?.object ?? [:]).mapValues(SetupColumnMatch.init(json:))
    }

    /// The columns this sheet must have that nothing in the file goes to yet, by their plain names.
    public var missing: [ImportKind.Column] {
        kind.columns.filter { $0.required && !isMatched($0.name) }
    }

    func isMatched(_ column: String) -> Bool {
        guard let match = map[column] else { return false }
        return match.how == .same ? !(match.value ?? "").trimmingCharacters(in: .whitespaces).isEmpty : !match.from.isEmpty
    }

    /// The file's columns that go nowhere, so they stay on the phone.
    public func leftOut(_ headers: [String]) -> [String] {
        let used = Set(map.values.flatMap(\.from))
        return headers.filter { !used.contains($0) }
    }

    /// The rows to send: our columns only, and only those with something in them.
    public func rows(_ table: SetupTable) -> (rows: [[String: String]], lines: [Int]) {
        let at = Dictionary(table.headers.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { a, _ in a })
        let ours = kind.columns.compactMap { column in map[column.name].map { (column.name, $0) } }
        var rows: [[String: String]] = []
        var lines: [Int] = []
        for (n, line) in table.rows.enumerated() {
            var row: [String: String] = [:]
            var fromFile = false
            for (name, match) in ours {
                guard let value = match.read(line, at) else { continue }
                row[name] = value
                if match.how != .same { fromFile = true }
            }
            // A row that holds only the words typed for every row says nothing
            guard fromFile else { continue }
            rows.append(row)
            lines.append(n < table.lines.count ? table.lines[n] : n + 1)
        }
        return (rows, lines)
    }

    public func saveArgs(_ asked: SetupAsk) -> JSONValue {
        .object([
            "p_kind": .string(kind.kind),
            "p_headers": .array(asked.names.map { .string($0) }),
            "p_map": .object(map.filter { isMatched($0.key) }.mapValues { match in
                var match = match
                match.from = asked.sentNames(match.from)
                return match.json
            }),
        ])
    }
}

/// What match_file said: the sheets a file may be, the likeliest first, and the columns that may never be loaded.
public struct SetupMatch: Sendable, Equatable {
    public struct Refused: Sendable, Equatable, Identifiable {
        public var header: String
        public var why: String
        public var id: String { header }
    }

    public var refusal: String?
    public var refused: [Refused]
    public var sheets: [SetupSheet]

    public init(json: JSONValue) {
        refusal = json["allowed"]?.bool == false ? json["reason"]?.string ?? "" : nil
        refused = (json["refused"]?.array ?? []).compactMap { r in
            guard let header = r["header"]?.string else { return nil }
            return Refused(header: header, why: r["why"]?.string ?? "")
        }
        sheets = (json["sheets"]?.array ?? []).compactMap(SetupSheet.init(json:))
    }
}

extension ImportKind.Column {
    /// The column's name as a person says it: "birth_date" is "Birth date".
    public var plain: String { SetupWords.plain(name) }
}

public enum SetupWords {
    public static func plain(_ name: String) -> String {
        let words = name.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// A moment as the server writes it: "2026-12-30T03:33:38.123402-06:00".
    public static func moment(_ text: String?) -> Date? {
        guard let text else { return nil }
        // The server's fractions of a second come in any length, and the parser takes only some of them
        let plain = text.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
        return ISO8601DateFormatter().date(from: plain)
    }

    /// The day in words, from a day or a moment, or nothing when there is none.
    public static func day(_ text: String?) -> String {
        guard let date = moment(text) ?? text.flatMap({ UploadDates.date(String($0.prefix(10))) }) else { return "" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}

// MARK: - Excel

/// A workbook's sheets as cells in their own columns, with days as YYYY-MM-DD and numbers without the signs a cell shows.
/// OfficeText reads the same parts as words; a sheet needs its empty cells too.
enum SetupWorkbook {
    static let mostColumns = 400

    static func sheets(_ data: Data) throws -> [(name: String, rows: [[String]])] {
        let zip = try open(data)
        let shared = SharedStringsReader()
        if let part = try zip.part("xl/sharedStrings.xml") { try shared.read(part) }
        let styles = NumberStyles()
        if let part = try zip.part("xl/styles.xml") { try styles.read(part) }
        let book = BookReader()
        if let part = try zip.part("xl/workbook.xml") { try book.read(part) }
        let links = LinksReader()
        if let part = try zip.part("xl/_rels/workbook.xml.rels") { try links.read(part) }
        // In the order of the tabs, without the hidden ones. A book that does not say is read by the parts' numbers.
        var parts = book.sheets.compactMap { sheet -> (String, String)? in
            guard let target = links.targets[sheet.link] else { return nil }
            return (sheet.name, target.hasPrefix("/") ? String(target.dropFirst()) : "xl/" + target)
        }
        if parts.isEmpty { parts = zip.numbered("xl/worksheets/sheet").map { ("", $0) } }
        guard !parts.isEmpty else { throw OfficeText.Problem.notOffice }
        var out: [(name: String, rows: [[String]])] = []
        for (name, path) in parts {
            guard let part = try zip.part(path) else { continue }
            let reader = CellsReader(shared: shared.strings, styles: styles, dayShift: book.from1904 ? 1462 : 0)
            try reader.read(part)
            out.append((name: name, rows: reader.rows))
        }
        return out
    }

    /// The same checks OfficeText makes before it opens a file.
    static func open(_ data: Data) throws -> ZipReader {
        if data.prefix(8).elementsEqual([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]) { throw OfficeText.Problem.locked }
        let zip = try ZipReader(data)
        guard !zip.names.contains(where: { $0.lowercased().hasSuffix("vbaproject.bin") }) else { throw OfficeText.Problem.macros }
        return zip
    }

    private final class BookReader: PartReader {
        var sheets: [(name: String, link: String)] = []
        var from1904 = false

        override func opened(_ name: String, _ attributes: [String: String]) {
            switch name {
            case "workbookPr": from1904 = ["1", "true"].contains(attributes["date1904"] ?? "")
            case "sheet":
                guard (attributes["state"] ?? "visible") == "visible" else { return }
                let link = attributes.first { PartReader.local($0.key) == "id" && $0.key.contains(":") }?.value ?? ""
                sheets.append((attributes["name"] ?? "", link))
            default: break
            }
        }
    }

    private final class LinksReader: PartReader {
        var targets: [String: String] = [:]

        override func opened(_ name: String, _ attributes: [String: String]) {
            guard name == "Relationship", let id = attributes["Id"], let target = attributes["Target"] else { return }
            targets[id] = target
        }
    }

    /// How each cell style shows its number: a day, or a code kept at a set length, such as 00000 for a ZIP code.
    final class NumberStyles: PartReader {
        struct Style { var day = false; var digits = 0 }

        private var formats: [Int: Style] = [:]
        private var inCells = false
        private(set) var styles: [Style] = []

        override func opened(_ name: String, _ attributes: [String: String]) {
            switch name {
            case "numFmt":
                guard let id = attributes["numFmtId"].flatMap({ Int($0) }), let code = attributes["formatCode"] else { return }
                let zeros = !code.isEmpty && code.count <= 20 && code.allSatisfy { $0 == "0" }
                formats[id] = Style(day: CellKind.of(format: code) == .day, digits: zeros ? code.count : 0)
            case "cellXfs": inCells = true
            case "xf":
                guard inCells else { return }
                let id = attributes["numFmtId"].flatMap { Int($0) } ?? 0
                styles.append(formats[id] ?? Style(day: CellKind.builtIn(id) == .day))
            default: break
            }
        }

        override func closed(_ name: String) {
            if name == "cellXfs" { inCells = false }
        }
    }

    final class CellsReader: PartReader {
        private let shared: [String]
        private let styles: NumberStyles
        private let dayShift: Double
        private(set) var rows: [[String]] = []
        private var row: [String] = []
        private var column = 0
        private var value = ""
        private var type = ""
        private var style = 0
        private var reading = false

        init(shared: [String], styles: NumberStyles, dayShift: Double) {
            self.shared = shared
            self.styles = styles
            self.dayShift = dayShift
        }

        override func opened(_ name: String, _ attributes: [String: String]) {
            switch name {
            case "row":
                row = []
                column = 0
                // Lines a sheet leaves out because they are empty still count, so a problem names the right line
                if let n = attributes["r"].flatMap({ Int($0) }), n > rows.count + 1, n - rows.count < 10_000 {
                    rows.append(contentsOf: [[String]](repeating: [], count: n - rows.count - 1))
                }
            case "c":
                value = ""
                type = attributes["t"] ?? ""
                style = attributes["s"].flatMap { Int($0) } ?? 0
                if let at = attributes["r"].flatMap(CellsReader.column) { column = at }
            case "v", "t": reading = true
            default: break
            }
        }

        override func closed(_ name: String) {
            switch name {
            case "v", "t": reading = false
            case "c":
                if column < SetupWorkbook.mostColumns {
                    let shown = self.shown()
                    if !shown.isEmpty {
                        while row.count <= column { row.append("") }
                        row[column] = shown
                    }
                }
                column += 1
            case "row": rows.append(row)
            default: break
            }
        }

        override func characters(_ text: String) {
            if reading { value += text }
        }

        /// "C5" is the third column, counted from 0.
        static func column(_ reference: String) -> Int? {
            var n = 0
            for c in reference.uppercased() {
                guard let code = c.asciiValue, code >= 65, code <= 90 else { break }
                n = n * 26 + Int(code) - 64
                if n > 20_000 { return nil }
            }
            return n == 0 ? nil : n - 1
        }

        private func shown() -> String {
            switch type {
            case "s":
                guard let index = Int(value), shared.indices.contains(index) else { return "" }
                return shared[index]
            case "b": return value == "1" ? "yes" : "no"
            case "e": return ""
            case "str", "inlineStr": return value
            case "d": return String(value.prefix(10))
            default:
                guard let number = Double(value), number.isFinite else { return value }
                let kind = styles.styles.indices.contains(style) ? styles.styles[style] : .init()
                if kind.day, let day = SheetReader.day(number + dayShift) {
                    let minutes = Int(((number - number.rounded(.down)) * 1440).rounded())
                    guard minutes > 0, minutes < 1440 else { return day }
                    let hour = minutes / 60, minute = minutes % 60
                    return "\(day) \(hour < 10 ? "0" : "")\(hour):\(minute < 10 ? "0" : "")\(minute)"
                }
                let plain = CellsReader.plain(number)
                return plain.count < kind.digits ? String(repeating: "0", count: kind.digits - plain.count) + plain : plain
            }
        }

        /// 0.1 and not 0.10000000000000001, and a whole number without a point.
        static func plain(_ number: Double) -> String {
            let tidy = abs(number) < 1e9 ? (number * 1e6).rounded() / 1e6 : number
            if tidy == tidy.rounded(), abs(tidy) < 1e15 { return String(Int64(tidy)) }
            return String(tidy)
        }
    }
}

// MARK: - Word

/// The tables of a Word file, each as cells. A table inside a cell is read as that cell's words.
enum SetupWordTables {
    static func tables(_ data: Data) throws -> [(name: String, rows: [[String]])] {
        let zip = try SetupWorkbook.open(data)
        guard let part = try zip.part("word/document.xml") else { throw OfficeText.Problem.notOffice }
        let reader = Reader()
        try reader.read(part)
        return reader.tables.map { ("", $0) }
    }

    private final class Reader: PartReader {
        private(set) var tables: [[[String]]] = []
        private var depth = 0
        private var fallback = 0
        private var reading = false
        private var cell = ""

        override func opened(_ name: String, _ attributes: [String: String]) {
            switch name {
            case "Fallback": fallback += 1
            case "tbl":
                depth += 1
                if depth == 1 { tables.append([]) }
            case "tr": if depth == 1 { tables[tables.count - 1].append([]) }
            case "tc": if depth == 1 { cell = "" }
            case "t": reading = depth > 0
            case "tab", "br", "cr": if depth > 0 { cell += " " }
            default: break
            }
        }

        override func closed(_ name: String) {
            switch name {
            case "Fallback": fallback -= 1
            case "tbl": depth -= 1
            case "tc":
                guard depth == 1, let table = tables.indices.last, let row = tables[table].indices.last else { return }
                tables[table][row].append(cell)
            case "t": reading = false
            case "p": if depth > 0 { cell += " " }
            default: break
            }
        }

        override func characters(_ text: String) {
            if reading, fallback == 0 { cell += text }
        }
    }
}
