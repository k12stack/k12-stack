import Foundation

// What helps someone who listens, can't hear, or reads on a small screen (0596). The server reads what a teacher writes and
// answers with what a machine can tell (check_class_words), in the same words the website shows. It is advice beside Save and
// never stops one. The words for a picture, a recording or a PDF are kept with the file, and everyone gets them.

public enum EasyForEveryone {
    /// One thing that would help, and how.
    public struct Finding: Sendable, Equatable, Identifiable {
        public var index: Int
        public var rule: String
        public var say: String
        public var how: String
        /// The file it is about, when it is a file.
        public var file: String?
        public var id: String { "\(index) \(rule) \(file ?? "")" }

        /// What to ask for its words. Nil when words beside a file aren't the answer.
        public var ask: String? {
            guard file != nil else { return nil }
            switch rule {
            case "picture": return "What does it show?"
            case "sound", "video", "pdf": return "What does it say?"
            default: return nil
            }
        }

        /// Only a picture can be decoration.
        public var mayBeDecoration: Bool { rule == "picture" }
        /// The server can put this right by itself, in the words as they are now.
        public var fixesItself: Bool { rule == "heading" || rule == "capitals" }
    }

    public struct Advice: Sendable, Equatable {
        public var findings: [Finding]
        /// PDFs nobody has opened yet to see whether they have words, by file.
        public var unread: [String]
        /// The same words with the headings in order and long capitals as sentences. Nil when there is nothing to fix.
        public var fixed: String?

        public init(json: JSONValue) {
            let all: [Finding] = (json["findings"]?.array ?? []).enumerated().compactMap { i, f in
                guard let rule = f["rule"]?.string, let say = f["say"]?.string else { return nil }
                return Finding(index: i, rule: rule, say: say, how: f["how"]?.string ?? "", file: f["file"]?.string)
            }
            findings = all.filter { $0.rule != "pdf_look" }
            unread = all.filter { $0.rule == "pdf_look" }.compactMap(\.file)
            fixed = json["fixed"]?.string
        }

        public var words: String {
            findings.count == 1 ? "1 thing here would help some students" : "\(findings.count) things here would help some students"
        }
    }

    public static func checkArgs(_ classID: String, text: String?, files: [Classroom.ClassFile], links: [Classroom.ClassLink]) -> JSONValue {
        .object(["p_class": .string(classID), "p_text": text.map { JSONValue.string($0) } ?? .null, "p_files": .array(files.map(\.asked)), "p_links": .array(links.map(\.asked))])
    }

    public static func wordsArgs(_ file: String, words: String?, decorative: Bool = false) -> JSONValue {
        .object(["p_id": .string(file), "p_words": words.map { JSONValue.string($0) } ?? .null, "p_decorative": .bool(decorative)])
    }

    public static func lookedArgs(_ file: String, hasText: Bool) -> JSONValue {
        .object(["p_id": .string(file), "p_has_text": .bool(hasText)])
    }

    /// The PDFs the "Easy for everyone" screen asks this phone to open and look at.
    public static func looks(_ reply: JSONValue) -> [Classroom.ClassFile] { Classroom.files(reply["look"]) }

    /// Twenty letters or more is a page with words; fewer is a picture of one, or a stamp.
    public static func hasWords(_ text: String) -> Bool { text.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.count >= 20 }
}

/// Reading a page, directions, a question or a comment out loud (0596): what to read, and in which language.
public enum SchoolReading {
    private static let es: Set<String> = ["el", "la", "los", "las", "de", "del", "que", "qué", "y", "en", "un", "una", "por", "para", "con", "se", "tu", "su", "es", "son", "está", "al", "como", "cómo", "más",
                                          "lee", "escribe", "cada", "tus", "sus", "muy", "pero", "este", "esta"]
    private static let en: Set<String> = ["the", "of", "and", "to", "is", "in", "you", "that", "it", "for", "on", "are", "with", "as", "your", "be", "this", "have", "from", "what", "how", "write", "read",
                                          "each", "or", "not", "we", "was", "will"]

    /// The language the words are written in, as far as they say. Nil when they don't.
    public static func language(_ text: String) -> AppLanguage? {
        let words = text.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        var spanish = words.filter { es.contains($0) }.count
        for letter in text.lowercased() {
            if "ñ¿¡".contains(letter) { spanish += 2 } else if "áéíóú".contains(letter) { spanish += 1 }
        }
        let english = words.filter { en.contains($0) }.count
        return spanish > english ? .spanish : english > spanish ? .english : nil
    }

    /// A page's words, one line for each paragraph, heading or item, without its marks.
    public static func lines(_ text: String?) -> [String] {
        RichText.blocks(text).map { block in
            block.runs.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// The language for each line: the one the person picked, or the line's own when it is long enough to tell, or the page's.
    public static func voices(_ lines: [String], picked: AppLanguage?, otherwise: AppLanguage) -> [AppLanguage] {
        if let picked { return lines.map { _ in picked } }
        let page = language(lines.joined(separator: " ")) ?? otherwise
        return lines.map { $0.count > 40 ? language($0) ?? page : page }
    }
}
