import Foundation

// A paper the server writes as a list of blocks (0365): an approved plan to print or share, or the requirement list of a
// grant with its files. The website draws the same blocks (app/paper.js). The phone turns them into a page of HTML, which
// iOS prints to a PDF, and puts a grant's files beside the list in one zip.

public struct Paper: Sendable, Equatable {
    /// A block: a heading, a paragraph, a note, labeled facts, or a list.
    public enum Block: Sendable, Equatable {
        case heading(Int, String)
        case words(String)
        case note(String)
        case facts([[String]])
        case list([String])
        /// Class badges (0692). The phone draws them itself, because each has a square code.
        case badges([Badge])

        init?(_ json: JSONValue) {
            let words = (json["x"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            switch json["k"]?.string ?? "" {
            case "h1": self = .heading(1, words)
            case "h2": self = .heading(2, words)
            case "h3": self = .heading(3, words)
            case "h4": self = .heading(4, words)
            case "note": self = .note(words)
            case "facts":
                let rows = (json["x"]?.array ?? []).compactMap { pair -> [String]? in
                    guard let items = pair.array, items.count == 2, let label = items[0].string, let value = items[1].string else { return nil }
                    return [label, value]
                }
                self = .facts(rows)
            case "badges": self = .badges((json["x"]?.array ?? []).compactMap { Badge(json: $0) })
            case "list": self = .list((json["x"]?.array ?? []).compactMap(\.string))
            default:
                guard !words.isEmpty else { return nil }
                self = .words(words)
            }
        }
    }

    /// One file of a grant's documentation: its place in the zip, where it is stored, and its fingerprint.
    public struct File: Sendable, Equatable {
        public var name: String
        public var document: String
        public var path: String?
        public var sha256: String
    }

    public var allowed: Bool
    public var reason: String?
    public var title: String
    /// The name for the zip and the folder in it, when the paper has files.
    public var name: String?
    public var foot: String?
    public var blocks: [Block]
    public var files: [File]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        title = json["title"]?.string ?? "Paper"
        name = json["name"]?.string
        foot = json["foot"]?.string
        blocks = (json["blocks"]?.array ?? []).compactMap(Block.init)
        files = (json["files"]?.array ?? []).compactMap { f in
            guard let name = f["name"]?.string, let document = f["document"]?.string, let sha = f["sha256"]?.string else { return nil }
            return File(name: name, document: document, path: f["path"]?.string, sha256: sha)
        }
    }

    /// The most a phone puts in one zip. Past this, one campus at a time, or the website.
    public static let limit = 150 * 1024 * 1024

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// The paper as one page of HTML, with nothing in it but its own words. Problems are the files someone should look at.
    public func html(problems: [String] = []) -> String {
        var out = blocks.map { block -> String in
            switch block {
            case .heading(let level, let words): return "<h\(level)>\(Paper.escape(words))</h\(level)>"
            case .words(let words): return "<p>\(Paper.escape(words))</p>"
            case .note(let words): return "<p class=\"n\">\(Paper.escape(words))</p>"
            case .facts(let rows):
                return "<table>" + rows.map { "<tr><th>\(Paper.escape($0[0]))</th><td>\(Paper.escape($0[1]))</td></tr>" }.joined() + "</table>"
            case .badges(let items): return "<ul>" + items.map { "<li>\(Paper.escape($0.icon)) \(Paper.escape($0.name ?? $0.word))</li>" }.joined() + "</ul>"
            case .list(let items): return "<ul>" + items.map { "<li>\(Paper.escape($0))</li>" }.joined() + "</ul>"
            }
        }
        if !problems.isEmpty {
            out.append("<h2>Files to look at</h2><ul>" + problems.map { "<li>\(Paper.escape($0))</li>" }.joined() + "</ul>")
        }
        if let foot { out.append("<p>\(Paper.escape(foot))</p>") }
        return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><title>\(Paper.escape(title))</title><style>"
            + "body{font:11pt/1.45 -apple-system,sans-serif}h1{font-size:18pt}h2{font-size:14pt;margin-top:18pt}h3{font-size:12pt}h4{font-size:11pt}"
            + "th{text-align:left;vertical-align:top;padding-right:10pt;width:130pt}.n{border-left:3px solid gray;padding-left:8pt}"
            + "</style></head><body>" + out.joined() + "</body></html>"
    }

    /// A file name any app takes, from the paper's title.
    public var fileName: String {
        let kept = title.map { $0.isLetter || $0.isNumber || $0 == " " || $0 == "-" || $0 == "," ? $0 : " " }
        let name = String(kept).split(separator: " ").joined(separator: " ")
        return name.isEmpty ? "Paper" : String(name.prefix(80))
    }
}

/// A zip with its files stored as they are.
public enum Zip {
    private static let table: [UInt32] = (0..<256).map { n in
        (0..<8).reduce(UInt32(n)) { c, _ in c & 1 == 1 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
    }

    public static func crc32(_ data: Data) -> UInt32 {
        ~data.reduce(~UInt32(0)) { c, byte in table[Int((c ^ UInt32(byte)) & 0xFF)] ^ (c >> 8) }
    }

    /// Names use "/" for folders. The caller keeps the whole under 4 GB (Paper.limit does).
    public static func store(_ files: [(name: String, data: Data)]) -> Data {
        var out = Data(), directory = Data()
        for file in files {
            let name = Data(file.name.utf8), crc = crc32(file.data), size = UInt32(file.data.count), at = UInt32(out.count)
            // version 2.0, names in UTF-8, stored; the date is January 1, 1980, the format's first day
            var shared = Data()
            shared.put16(20); shared.put16(0x0800); shared.put16(0); shared.put16(0); shared.put16(0x0021)
            shared.put32(crc); shared.put32(size); shared.put32(size)
            shared.put16(UInt16(name.count)); shared.put16(0)
            out.put32(0x0403_4B50); out.append(shared); out.append(name); out.append(file.data)
            directory.put32(0x0201_4B50); directory.put16(20); directory.append(shared)
            directory.put16(0); directory.put16(0); directory.put16(0); directory.put32(0); directory.put32(at)
            directory.append(name)
        }
        let start = UInt32(out.count)
        out.append(directory)
        out.put32(0x0605_4B50); out.put16(0); out.put16(0)
        out.put16(UInt16(files.count)); out.put16(UInt16(files.count))
        out.put32(UInt32(directory.count)); out.put32(start); out.put16(0)
        return out
    }
}

private extension Data {
    mutating func put16(_ n: UInt16) {
        append(UInt8(n & 0xFF))
        append(UInt8(n >> 8))
    }

    mutating func put32(_ n: UInt32) {
        put16(UInt16(n & 0xFFFF))
        put16(UInt16(n >> 16))
    }
}
