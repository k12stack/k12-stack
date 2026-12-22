import Compression
import Foundation

// The words in a Word, Excel or PowerPoint file, read on the phone (0310). An Office file is a zip of XML parts. This
// reads only the parts that hold the document's words, inside fixed limits, and nothing else in the file is opened.
//
// The file came from someone else, so nothing in it is trusted: sizes it declares are checked before anything is
// unpacked, a part never unpacks past its declared size, a password-protected file or one with macros is refused, and
// the XML is read as data with no outside references and no document type declaration.

/// What an Office file says.
public struct OfficeText: Sendable, Equatable {
    public var text: String
    /// Slides or sheets. A Word file does not carry a page count that can be trusted, so it is 1.
    public var pages: Int
    /// Changes in a Word file nobody has accepted or rejected yet.
    public var tracked: Int
    /// Comments left in a Word file.
    public var comments: Int

    public init(text: String, pages: Int = 1, tracked: Int = 0, comments: Int = 0) {
        self.text = text
        self.pages = pages
        self.tracked = tracked
        self.comments = comments
    }

    /// The kinds of file this reads. The older binary formats and files with macros are not taken.
    public static let extensions: Set<String> = ["docx", "xlsx", "pptx"]

    public enum Problem: Error, Equatable, Sendable {
        case notOffice, locked, macros, tooLarge, damaged

        /// What to tell the person.
        public var words: String {
            switch self {
            case .notOffice: return "That is not a Word, Excel or PowerPoint file K12 Stack can read. Save it as a PDF and send that."
            case .locked: return "That file has a password. Save a copy without one, or save it as a PDF."
            case .macros: return "That file has macros in it, so K12 Stack does not take it. Save it as a PDF and send that."
            case .tooLarge: return "That file unpacks to more than K12 Stack reads on a phone. Save it as a PDF and send that."
            case .damaged: return "That file could not be read. Open it, save it again, and try once more."
            }
        }
    }

    public static func read(_ data: Data, ext: String) throws -> OfficeText {
        // A password-protected Office file is not a zip at all: it is wrapped in the old compound format.
        if data.prefix(8).elementsEqual([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]) { throw Problem.locked }
        let zip = try ZipReader(data)
        guard !zip.names.contains(where: { $0.lowercased().hasSuffix("vbaproject.bin") }) else { throw Problem.macros }
        if let types = try zip.part("[Content_Types].xml"), String(decoding: types, as: UTF8.self).lowercased().contains("macroenabled") {
            throw Problem.macros
        }
        switch ext.lowercased() {
        case "docx": return try word(zip)
        case "xlsx": return try sheets(zip)
        case "pptx": return try slides(zip)
        default: throw Problem.notOffice
        }
    }

    // MARK: Word

    private static func word(_ zip: ZipReader) throws -> OfficeText {
        guard let part = try zip.part("word/document.xml") else { throw Problem.notOffice }
        let words = WordsReader()
        try words.read(part)
        var comments = 0
        if let part = try zip.part("word/comments.xml") {
            let counter = ElementCounter("comment")
            try counter.read(part)
            comments = counter.count
        }
        return OfficeText(text: words.text, tracked: words.tracked, comments: comments)
    }

    // MARK: PowerPoint

    private static func slides(_ zip: ZipReader) throws -> OfficeText {
        let names = zip.numbered("ppt/slides/slide")
        guard !names.isEmpty else { throw Problem.notOffice }
        var out: [String] = []
        for name in names {
            guard let part = try zip.part(name) else { continue }
            let words = WordsReader()
            try words.read(part)
            out.append(words.text)
        }
        return OfficeText(text: out.joined(separator: "\n"), pages: names.count)
    }

    // MARK: Excel

    private static func sheets(_ zip: ZipReader) throws -> OfficeText {
        let names = zip.numbered("xl/worksheets/sheet")
        guard !names.isEmpty else { throw Problem.notOffice }
        let shared = SharedStringsReader()
        if let part = try zip.part("xl/sharedStrings.xml") { try shared.read(part) }
        let styles = StylesReader()
        if let part = try zip.part("xl/styles.xml") { try styles.read(part) }
        var out: [String] = []
        for name in names {
            guard let part = try zip.part(name) else { continue }
            let sheet = SheetReader(shared: shared.strings, kinds: styles.kinds)
            try sheet.read(part)
            out.append(sheet.text)
        }
        return OfficeText(text: out.joined(separator: "\n"), pages: names.count)
    }
}

// MARK: - The zip

/// A small zip reader: the central directory, then one part at a time, stored or deflated. Everything it reads is
/// checked against the file's own length first.
struct ZipReader {
    static let mostEntries = 2000
    /// All the parts one file unpacks here, together.
    static let mostUnpacked = 40 * 1024 * 1024

    struct Entry {
        let method: Int
        let packed: Int
        let size: Int
        let offset: Int
    }

    private let bytes: [UInt8]
    private let entries: [String: Entry]
    private let budget: Budget

    /// What is left of the unpacking limit, shared by every part read from one file.
    private final class Budget {
        var left = ZipReader.mostUnpacked
    }

    var names: [String] { Array(entries.keys) }

    init(_ data: Data) throws {
        let bytes = [UInt8](data)
        self.bytes = bytes
        budget = Budget()
        guard bytes.count >= 22, bytes[0] == 0x50, bytes[1] == 0x4B else { throw OfficeText.Problem.notOffice }
        // The end record sits in the last 64 KB, before an optional comment.
        var end = bytes.count - 22
        let stop = max(0, bytes.count - 22 - 65_535)
        while end >= stop, ZipReader.u32(bytes, end) != 0x0605_4B50 { end -= 1 }
        guard end >= stop else { throw OfficeText.Problem.damaged }
        let count = ZipReader.u16(bytes, end + 10)
        let start = ZipReader.u32(bytes, end + 16)
        // 0xFFFF and 0xFFFFFFFF mean the larger zip format, which an Office file this size never needs.
        guard count > 0, count <= ZipReader.mostEntries, start >= 0, start < bytes.count else {
            throw count > ZipReader.mostEntries ? OfficeText.Problem.tooLarge : OfficeText.Problem.damaged
        }
        var found: [String: Entry] = [:]
        var at = start
        for _ in 0..<count {
            guard at + 46 <= bytes.count, ZipReader.u32(bytes, at) == 0x0201_4B50 else { throw OfficeText.Problem.damaged }
            guard ZipReader.u16(bytes, at + 8) & 1 == 0 else { throw OfficeText.Problem.locked }
            let nameLength = ZipReader.u16(bytes, at + 28)
            let next = at + 46 + nameLength + ZipReader.u16(bytes, at + 30) + ZipReader.u16(bytes, at + 32)
            guard next <= bytes.count else { throw OfficeText.Problem.damaged }
            let name = String(decoding: bytes[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self)
            found[name] = Entry(method: ZipReader.u16(bytes, at + 10), packed: ZipReader.u32(bytes, at + 20),
                                size: ZipReader.u32(bytes, at + 24), offset: ZipReader.u32(bytes, at + 42))
            at = next
        }
        entries = found
    }

    /// One part, unpacked. Nil when the file has no part by that name.
    func part(_ name: String) throws -> Data? {
        guard let entry = entries[name] else { return nil }
        guard entry.size >= 0, entry.packed >= 0, entry.offset >= 0 else { throw OfficeText.Problem.damaged }
        guard entry.size <= budget.left else { throw OfficeText.Problem.tooLarge }
        let at = entry.offset
        guard at + 30 <= bytes.count, ZipReader.u32(bytes, at) == 0x0403_4B50 else { throw OfficeText.Problem.damaged }
        let start = at + 30 + ZipReader.u16(bytes, at + 26) + ZipReader.u16(bytes, at + 28)
        guard entry.packed <= bytes.count, start <= bytes.count - entry.packed else { throw OfficeText.Problem.damaged }
        budget.left -= entry.size
        if entry.size == 0 { return Data() }
        let packed = Array(bytes[start..<(start + entry.packed)])
        switch entry.method {
        case 0:
            guard entry.packed == entry.size else { throw OfficeText.Problem.damaged }
            return Data(packed)
        case 8:
            guard !packed.isEmpty else { throw OfficeText.Problem.damaged }
            // The buffer is the size the file declared and no larger, so a part that lies about its size stops there.
            var out = [UInt8](repeating: 0, count: entry.size)
            let written = compression_decode_buffer(&out, entry.size, packed, packed.count, nil, COMPRESSION_ZLIB)
            guard written == entry.size else { throw OfficeText.Problem.damaged }
            return Data(out)
        default:
            throw OfficeText.Problem.damaged
        }
    }

    /// "ppt/slides/slide1.xml", "slide2.xml", … in number order.
    func numbered(_ prefix: String) -> [String] {
        entries.keys.compactMap { name -> (Int, String)? in
            guard name.hasPrefix(prefix), name.hasSuffix(".xml") else { return nil }
            guard let number = Int(name.dropFirst(prefix.count).dropLast(4)) else { return nil }
            return (number, name)
        }
        .sorted { $0.0 < $1.0 }
        .map { $0.1 }
    }

    static func u16(_ bytes: [UInt8], _ at: Int) -> Int {
        guard at >= 0, at + 2 <= bytes.count else { return 0 }
        return Int(bytes[at]) | Int(bytes[at + 1]) << 8
    }

    static func u32(_ bytes: [UInt8], _ at: Int) -> Int {
        u16(bytes, at) | u16(bytes, at + 2) << 16
    }
}

// MARK: - The XML

/// Reads one XML part as data: no outside references, and no document type declaration, which a real Office file never
/// has and a hostile one uses to unpack a few bytes into gigabytes. Element names are given without their prefix.
class PartReader: NSObject, XMLParserDelegate {
    final func read(_ data: Data) throws {
        // Office writes its parts as UTF-8. A zero byte means some other encoding, which could hide what the next line looks for.
        guard !data.contains(0) else { throw OfficeText.Problem.damaged }
        if data.range(of: Data("<!DOCTYPE".utf8)) != nil || data.range(of: Data("<!ENTITY".utf8)) != nil { throw OfficeText.Problem.damaged }
        let parser = XMLParser(data: data)
        parser.shouldResolveExternalEntities = false
        parser.delegate = self
        guard parser.parse() else { throw OfficeText.Problem.damaged }
    }

    func opened(_ name: String, _ attributes: [String: String]) {}
    func closed(_ name: String) {}
    func characters(_ text: String) {}

    static func local(_ name: String) -> String {
        guard let colon = name.lastIndex(of: ":") else { return name }
        return String(name[name.index(after: colon)...])
    }

    final func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                      qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        opened(PartReader.local(elementName), attributeDict)
    }

    final func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        closed(PartReader.local(elementName))
    }

    final func parser(_ parser: XMLParser, foundCharacters string: String) {
        characters(string)
    }
}

/// Counts one kind of element.
final class ElementCounter: PartReader {
    private let name: String
    private(set) var count = 0

    init(_ name: String) { self.name = name }

    override func opened(_ name: String, _ attributes: [String: String]) {
        if name == self.name { count += 1 }
    }
}

/// The words of a Word document or a slide: a line for each paragraph, and a table row on one line with its cells apart.
final class WordsReader: PartReader {
    private var out = ""
    private var reading = false
    private var cells = 0
    /// Word writes some boxes twice, once for older versions. The second copy is left out.
    private var fallback = 0
    private(set) var tracked = 0

    var text: String {
        out.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    override func opened(_ name: String, _ attributes: [String: String]) {
        switch name {
        case "Fallback": fallback += 1
        case "t": reading = true
        case "tab": out += "\t"
        case "br", "cr": out += cells > 0 ? " " : "\n"
        case "tc": cells += 1
        case "ins", "del", "moveFrom", "moveTo": if fallback == 0 { tracked += 1 }
        default: break
        }
    }

    override func closed(_ name: String) {
        switch name {
        case "Fallback": fallback -= 1
        case "t": reading = false
        case "p": out += cells > 0 ? " " : "\n"
        case "tc":
            cells -= 1
            out += "\t"
        case "tr": out += cells > 0 ? " " : "\n"
        default: break
        }
    }

    override func characters(_ text: String) {
        if reading, fallback == 0 { out += text }
    }
}

/// Excel keeps each different text once, and a cell names it by its number.
final class SharedStringsReader: PartReader {
    private(set) var strings: [String] = []
    private var current = ""
    private var reading = false
    private var phonetic = false

    override func opened(_ name: String, _ attributes: [String: String]) {
        switch name {
        case "si": current = ""
        case "rPh": phonetic = true
        case "t": reading = !phonetic
        default: break
        }
    }

    override func closed(_ name: String) {
        switch name {
        case "si": strings.append(current)
        case "rPh": phonetic = false
        case "t": reading = false
        default: break
        }
    }

    override func characters(_ text: String) {
        if reading { current += text }
    }
}

/// How a cell shows its number. A price and a day are both plain numbers in the file; its style tells them apart.
enum CellKind: Equatable {
    case plain, money, cents, day

    static func of(format code: String) -> CellKind {
        // What is in quotes or brackets is not the format itself, except a currency sign.
        let bare = code.lowercased().replacingOccurrences(of: #"\[\$([^\]-]*)[^\]]*\]"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
        if bare.contains("$") { return .money }
        let unquoted = bare.replacingOccurrences(of: #""[^"]*""#, with: "", options: .regularExpression)
        if unquoted.contains("yy") || (unquoted.contains("d") && unquoted.contains("m")) { return .day }
        if unquoted.contains("0.00"), !unquoted.contains("%"), !unquoted.contains("0.000") { return .cents }
        return .plain
    }

    static func builtIn(_ id: Int) -> CellKind {
        switch id {
        case 5, 6, 7, 8, 42, 44: return .money
        case 2, 4, 39, 40, 43: return .cents
        case 14, 15, 16, 17, 22: return .day
        default: return .plain
        }
    }
}

final class StylesReader: PartReader {
    private var formats: [Int: CellKind] = [:]
    private var inCells = false
    /// The kind of each cell style, by the number a cell names it by.
    private(set) var kinds: [CellKind] = []

    override func opened(_ name: String, _ attributes: [String: String]) {
        switch name {
        case "numFmt":
            if let id = attributes["numFmtId"].flatMap({ Int($0) }), let code = attributes["formatCode"] { formats[id] = CellKind.of(format: code) }
        case "cellXfs": inCells = true
        case "xf":
            guard inCells else { return }
            let id = attributes["numFmtId"].flatMap { Int($0) } ?? 0
            kinds.append(formats[id] ?? CellKind.builtIn(id))
        default: break
        }
    }

    override func closed(_ name: String) {
        if name == "cellXfs" { inCells = false }
    }
}

/// A sheet: each row on one line, its cells apart.
final class SheetReader: PartReader {
    private let shared: [String]
    private let kinds: [CellKind]
    private var lines: [String] = []
    private var row: [String] = []
    private var value = ""
    private var type = ""
    private var style = 0
    private var reading = false

    init(shared: [String], kinds: [CellKind]) {
        self.shared = shared
        self.kinds = kinds
    }

    var text: String { lines.joined(separator: "\n") }

    override func opened(_ name: String, _ attributes: [String: String]) {
        switch name {
        case "row": row = []
        case "c":
            value = ""
            type = attributes["t"] ?? ""
            style = attributes["s"].flatMap { Int($0) } ?? 0
        case "v", "t": reading = true
        default: break
        }
    }

    override func closed(_ name: String) {
        switch name {
        case "v", "t": reading = false
        case "c": row.append(shown())
        case "row":
            let line = row.joined(separator: "\t").trimmingCharacters(in: .whitespaces)
            if !line.isEmpty { lines.append(line) }
        default: break
        }
    }

    override func characters(_ text: String) {
        if reading { value += text }
    }

    private func shown() -> String {
        switch type {
        case "s":
            guard let index = Int(value), shared.indices.contains(index) else { return "" }
            return shared[index]
        case "str", "inlineStr", "b", "e": return value
        default:
            guard let number = Double(value), number.isFinite, abs(number) < 1e12 else { return value }
            switch kinds.indices.contains(style) ? kinds[style] : .plain {
            case .money: return Money.text(Decimal(number))
            case .cents: return String(Money.text(Decimal(number)).filter { $0 != "$" })
            case .day: return SheetReader.day(number) ?? value
            case .plain: return value
            }
        }
    }

    /// Excel counts days from December 30, 1899.
    static func day(_ number: Double) -> String? {
        guard number >= 1, number < 80_000 else { return nil }
        let date = Date(timeIntervalSince1970: (number.rounded(.down) - 25_569) * 86_400)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
