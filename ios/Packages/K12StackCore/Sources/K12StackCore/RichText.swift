import Foundation

/// The words on a class page (0401): plain text with a few marks, read here the way the website reads them
/// (app/rich-text.js). # to ### headings, **bold**, *italic*, - and 1. lists, [words](https://a.link), and lines.
/// Nothing in it can run: a link opens only when it starts with https://, and everything else is words.
public enum RichText {
    /// A few words with one look.
    public struct Run: Sendable, Equatable {
        public var text: String
        public var bold: Bool
        public var italic: Bool
        public var link: URL?

        public init(_ text: String, bold: Bool = false, italic: Bool = false, link: URL? = nil) {
            self.text = text
            self.bold = bold
            self.italic = italic
            self.link = link
        }
    }

    public struct Block: Sendable, Equatable {
        public enum Kind: Sendable, Equatable {
            case heading(Int)
            case paragraph
            case bullet
            case numbered(String)
        }

        public var kind: Kind
        public var runs: [Run]

        public init(_ kind: Kind, _ runs: [Run]) {
            self.kind = kind
            self.runs = runs
        }
    }

    private static let marks = try? NSRegularExpression(
        pattern: #"\[([^\]\n]{1,300})\]\((https://[^\s)]{1,2000})\)|\*\*([^*\n]+)\*\*|(?<![*\w])\*([^*\n]+)\*(?!\w)"#)
    private static let bulletLine = try? NSRegularExpression(pattern: #"^\s*[-*•]\s+(.+)$"#)
    private static let numberLine = try? NSRegularExpression(pattern: #"^\s*(\d{1,3})[.)]\s+(.+)$"#)
    private static let headingLine = try? NSRegularExpression(pattern: #"^(#{1,3})\s+(.+)$"#)

    private static func groups(_ pattern: NSRegularExpression?, _ line: String) -> [String]? {
        guard let pattern else { return nil }
        let whole = line as NSString
        guard let found = pattern.firstMatch(in: line, range: NSRange(location: 0, length: whole.length)) else { return nil }
        return (1..<found.numberOfRanges).map { i in
            let r = found.range(at: i)
            return r.location == NSNotFound ? "" : whole.substring(with: r)
        }
    }

    /// One line's words with their looks.
    public static func runs(_ line: String) -> [Run] {
        guard let marks else { return [Run(line)] }
        let whole = line as NSString
        var out: [Run] = []
        var at = 0
        for found in marks.matches(in: line, range: NSRange(location: 0, length: whole.length)) {
            if found.range.location > at {
                out.append(Run(whole.substring(with: NSRange(location: at, length: found.range.location - at))))
            }
            at = found.range.location + found.range.length
            if found.range(at: 1).location != NSNotFound {
                let words = whole.substring(with: found.range(at: 1))
                out.append(Run(words, link: URL(string: whole.substring(with: found.range(at: 2)))))
            } else if found.range(at: 3).location != NSNotFound {
                out.append(Run(whole.substring(with: found.range(at: 3)), bold: true))
            } else {
                out.append(Run(whole.substring(with: found.range(at: 4)), italic: true))
            }
        }
        if at < whole.length { out.append(Run(whole.substring(from: at))) }
        return out
    }

    /// The page as headings, paragraphs and list lines, in order.
    public static func blocks(_ text: String?) -> [Block] {
        var out: [Block] = []
        var paragraph: [String] = []
        func end() {
            if !paragraph.isEmpty { out.append(Block(.paragraph, runs(paragraph.joined(separator: "\n")))) }
            paragraph = []
        }
        for line in (text ?? "").replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n") {
            if let m = groups(headingLine, line) {
                end()
                out.append(Block(.heading(m[0].count), runs(m[1])))
            } else if let m = groups(bulletLine, line) {
                end()
                out.append(Block(.bullet, runs(m[0])))
            } else if let m = groups(numberLine, line) {
                end()
                out.append(Block(.numbered(m[0]), runs(m[1])))
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                end()
            } else {
                paragraph.append(line)
            }
        }
        end()
        return out
    }

    /// The first words, for a line in a list.
    public static func plain(_ text: String?, most: Int = 140) -> String {
        let words = blocks(text).map { $0.runs.map(\.text).joined() }.joined(separator: " ")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard words.count > most else { return words }
        let cut = words.prefix(most)
        let kept = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return String(kept) + "…"
    }
}
