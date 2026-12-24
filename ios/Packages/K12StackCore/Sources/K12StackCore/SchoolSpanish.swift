import Foundation

/// The app's own words for students and families in Spanish (0683). Screens the server describes, and the short lines this
/// package builds, are written in English; this puts the Spanish in their place from the word list the website uses too
/// (app/spanish-words.js, copied here as SchoolSpanishWords by scripts/spanish-words.mjs). It follows app/spanish.js step by
/// step, and both answer the same list of cases. What isn't on the list stays in English, so a missing word is plain to see
/// and never a guess. What a person wrote is never changed: `body`, a name, a class.
public enum SchoolSpanish {
    /// For students and families, and the public pages.
    public static func say(_ words: String) -> String { families.say(words) }

    /// For staff in their classes: a campus is "plantel" here, and "escuela" to a family.
    public static func sayToStaff(_ words: String) -> String { staff.say(words) }

    private static let families = Speaker([SchoolSpanishWords.families])
    private static let staff = Speaker([SchoolSpanishWords.families, SchoolSpanishWords.staff])

    // MARK: A described screen

    /// The parts of an answer that hold the app's own words.
    private static let said: Set<String> = ["title", "intro", "note", "label", "detail", "value", "status", "empty", "footer", "text", "prompt", "none", "help",
                                            "submit", "confirm", "done", "done_else", "link_label", "disabled", "reason", "signin", "file_label"]
    /// What is sent back as it came, or decides where a press leads.
    private static let kept: Set<String> = ["args", "open", "when", "item"]
    /// Where a `value` is an answer to send, not words to read.
    private static let answers: Set<String> = ["option", "fields", "pick", "search"]

    /// A described screen's answer with its words in Spanish. Every reference, argument and choice stays as the server sent it.
    public static func screen(_ json: JSONValue, staff toStaff: Bool = false) -> JSONValue {
        let speaker = toStaff ? staff : families
        return walk(json, under: "") { speaker.say($0) }
    }

    private static func walk(_ json: JSONValue, under: String, _ say: (String) -> String) -> JSONValue {
        switch json {
        case let .array(list):
            if under == "options" {
                return .array(list.map { option in
                    if let words = option.string { return .object(["value": option, "label": .string(say(words))]) }
                    return walk(option, under: "option", say)
                })
            }
            if under == "facts" {
                return .array(list.map { pair in
                    guard let two = pair.array else { return pair }
                    return .array(two.map { half in half.string.map { JSONValue.string(say($0)) } ?? half })
                })
            }
            return .array(list.map { walk($0, under: under, say) })
        case let .object(members):
            var out: [String: JSONValue] = [:]
            for (key, value) in members {
                if kept.contains(key) {
                    out[key] = value
                } else if let words = value.string {
                    out[key] = said.contains(key) && !(key == "value" && answers.contains(under)) ? .string(say(words)) : value
                } else {
                    out[key] = walk(value, under: key, say)
                }
            }
            return .object(out)
        default:
            return json
        }
    }
}

// MARK: - The speaker

/// Looks words up in a list: each line is English, a tab and Spanish. A later list wins over an earlier one.
struct Speaker: Sendable {
    private struct Pattern: Sendable {
        var regex: NSRegularExpression
        var holes: [String]
        var spanish: String
        /// How many letters are its own: the line with the most is the best fit.
        var size: Int
        /// Its longest piece of its own words, looked for first because that is quick.
        var needle: String
    }

    private let exact: [String: String]
    private let patterns: [Pattern]

    init(_ lists: [String]) {
        var exact: [String: String] = [:]
        var patterns: [Pattern] = []
        for line in lists.joined(separator: "\n").split(separator: "\n") {
            guard !line.hasPrefix("#"), let tab = line.firstIndex(of: "\t"), tab != line.startIndex else { continue }
            let english = String(line[..<tab]), spanish = String(line[line.index(after: tab)...])
            exact[english] = spanish
            guard english.contains("{") || english.contains("[") else { continue }
            var holes: [String] = [], source = "", size = 0, needle = ""
            for piece in Speaker.pieces(english) {
                if piece.count > 2, piece.hasPrefix("{"), piece.hasSuffix("}") {
                    let hole = String(piece.dropFirst().dropLast())
                    holes.append(hole)
                    source += Speaker.hole(hole)
                } else if piece.count > 2, piece.hasPrefix("["), piece.hasSuffix("]") {
                    source += "(?:" + NSRegularExpression.escapedPattern(for: String(piece.dropFirst().dropLast())) + ")?"
                } else {
                    source += NSRegularExpression.escapedPattern(for: piece)
                    size += piece.utf16.count
                    if piece.count > needle.count { needle = piece }
                }
            }
            guard let regex = try? NSRegularExpression(pattern: "^" + source + "$", options: [.dotMatchesLineSeparators]) else { continue }
            patterns.append(Pattern(regex: regex, holes: holes, spanish: spanish, size: size, needle: needle))
        }
        self.exact = exact
        // The first of two lines as good as each other stays first, as on the website
        self.patterns = patterns.enumerated().sorted { a, b in
            a.element.size == b.element.size ? a.offset < b.offset : a.element.size > b.element.size
        }.map(\.element)
    }

    // MARK: Dates

    private static let day = "(?:Mon|Tues?|Wed(?:nes)?|Thu(?:rs)?|Fri|Sat(?:ur)?|Sun)(?:day)?"
    private static let month = "(?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|Sep(?:t|tember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)"
    private static let time = #"\d{1,2}(?::\d\d)? ?[AP]M"#
    private static let date: String = ["(?:(?:", day, ",? )?", month, #" \d{1,2}(?:, \d{4})?(?:,? (?:at )?"#, time, ")?|", month, #" \d{4}|"#, time, ")"].joined()
    private static let days = ["mon": "lunes", "tue": "martes", "wed": "miércoles", "thu": "jueves", "fri": "viernes", "sat": "sábado", "sun": "domingo"]
    private static let months = ["jan": "enero", "feb": "febrero", "mar": "marzo", "apr": "abril", "may": "mayo", "jun": "junio", "jul": "julio", "aug": "agosto",
                                 "sep": "septiembre", "oct": "octubre", "nov": "noviembre", "dec": "diciembre"]

    private static let wholeDate = try? NSRegularExpression(pattern: "^" + date + "$")
    private static let dayOfMonth = try? NSRegularExpression(pattern: "(?:(" + day + "),? )?\\b(" + month + #") (\d{1,2})(?!\d)(?:, (\d{4}))?"#)
    private static let monthOfYear = try? NSRegularExpression(pattern: "\\b(" + month + #") (\d{4})\b"#)
    private static let onlyMonth = try? NSRegularExpression(pattern: "^(" + month + ")$")
    private static let onlyDay = try? NSRegularExpression(pattern: "^(" + day + ")$")
    private static let atTime = try? NSRegularExpression(pattern: #" at (?=\d)"#)
    private static let clock = try? NSRegularExpression(pattern: #"(\d) ?([AP])M\b"#)
    private static let countWords = try? NSRegularExpression(pattern: #"\[([^\]|]*)(?:\|([^\]]*))?\]"#)
    private static let anyHole = try? NSRegularExpression(pattern: #"\{(\w+)\}"#)
    private static let sentenceEnd = try? NSRegularExpression(pattern: #"[.?!] (?=[A-Z0-9¿¡"])"#)
    private static let shortName = try? NSRegularExpression(pattern: #"(?:^|[\s(])(?:Dr|Mrs?|Ms|St|Sr|Jr|No|Núm|Mt|Ft|[A-Z])$"#)
    private static let edges = try? NSRegularExpression(pattern: #"^([\s·×(“"←:,.—-]*)([\s\S]*?)([\s·×(“)"”:,.…—-]*)$"#)
    private static let doubleStop = try? NSRegularExpression(pattern: #"([ap]\. m\.)\.(?!\.)"#)

    /// "Mon, Dec 3, 3:00 PM" becomes "lun 3 de dic, 3:00 p. m." A long name stays long and a short one short.
    static func spanishDate(_ text: String) -> String {
        var out = replace(dayOfMonth, in: text) { g in
            let week = g[1].map { name(days, $0) + " " } ?? "", year = g[4].map { " de " + $0 } ?? ""
            let dayNumber = g[3] ?? "", monthName = name(months, g[2] ?? "")
            return "\(week)\(dayNumber) de \(monthName)\(year)"
        }
        out = replace(monthOfYear, in: out) { g in name(months, g[1] ?? "") + " de " + (g[2] ?? "") }
        out = replace(onlyMonth, in: out) { g in name(months, g[1] ?? "") }
        out = replace(onlyDay, in: out) { g in name(days, g[1] ?? "") }
        out = replace(atTime, in: out) { _ in ", " }
        return replace(clock, in: out) { g in
            let number = g[1] ?? "", half = (g[2] ?? "").lowercased()
            return "\(number) \(half). m."
        }
    }

    private static func name(_ list: [String: String], _ word: String) -> String {
        guard let full = list[word.prefix(3).lowercased()] else { return word }
        return word.count > 4 || ["June", "July", "May"].contains(word) ? full : String(full.prefix(3))
    }

    // MARK: Reading a line of the list

    /// "{n} item[s]" as "{n}", " item" and "[s]".
    private static func pieces(_ line: String) -> [String] {
        var out: [String] = [], plain = "", rest = Substring(line)
        while let first = rest.first {
            if first == "{" || first == "[", let end = rest.firstIndex(of: first == "{" ? "}" : "]") {
                let inside = rest[rest.index(after: rest.startIndex)..<end]
                if !inside.isEmpty, inside.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) {
                    if !plain.isEmpty { out.append(plain) }
                    plain = ""
                    out.append(String(rest[...end]))
                    rest = rest[rest.index(after: end)...]
                    continue
                }
            }
            plain.append(first)
            rest = rest.dropFirst()
        }
        if !plain.isEmpty { out.append(plain) }
        return out
    }

    /// A hole's kind is its letter, with at most one digit after it: n, d, c and g are looked at closely, any other takes anything.
    private static func kind(_ hole: String) -> Character? {
        guard let first = hole.first, hole.count == 1 || (hole.count == 2 && hole.last?.isNumber == true) else { return nil }
        return first
    }

    private static func strict(_ hole: String) -> Bool { kind(hole).map { "ndcg".contains($0) } ?? false }

    private static func hole(_ name: String) -> String {
        switch kind(name) {
        case "n"?: return #"(-?\$?\d[\d,]*(?:\.\d+)?%?)"#
        case "d"?: return "(" + date + "|" + month + "|" + day + ")"
        case "c"?: return #"(\d+:\d\d(?::\d\d)?)"#
        case "g"?: return #"(PK|EE|KG?|\d{1,2})"#
        default: return "(.+?)"
        }
    }

    // MARK: Saying it

    /// The Spanish, or the same words when the list doesn't have them.
    func say(_ words: String) -> String {
        guard !words.isEmpty, words.utf16.count <= 1500, words.contains(where: { $0.isASCII && $0.isLetter }) else { return words }
        let lead = words.prefix(while: { $0.isWhitespace })
        var middle = words.dropFirst(lead.count), tail = ""
        while let last = middle.last, last.isWhitespace {
            tail = String(last) + tail
            middle = middle.dropLast()
        }
        // Some dates come with a narrow space before AM and PM
        let line = String(middle).replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
        let spanish = work(line)
        guard spanish != line else { return words }
        let out = String(lead) + spanish + tail
        return Speaker.replace(Speaker.doubleStop, in: out) { $0[1] ?? "" }   // "3:00 p. m." already ends the sentence
    }

    private struct Found {
        var words: String?
        /// A line whose hole swallowed the start of another sentence, kept as a last resort.
        var loose: String?
    }

    private func look(_ words: String) -> Found {
        let plain = words.replacingOccurrences(of: "’", with: "'")
        if let known = exact[plain] { return Found(words: known) }
        if Speaker.matches(Speaker.wholeDate, plain) { return Found(words: Speaker.spanishDate(plain)) }
        var loose: String?
        for pattern in patterns {
            if !pattern.needle.isEmpty, !plain.contains(pattern.needle) { continue }
            guard let found = Speaker.groups(pattern.regex, plain) else { continue }
            let got = pattern.holes.indices.map { found[$0 + 1] ?? "" }
            let tidy = zip(pattern.holes, got).allSatisfy { hole, value in
                Speaker.strict(hole) || (Speaker.sentences(value).count < 2 && !value.contains(" · "))
            }
            if tidy { return Found(words: fill(pattern, got)) }
            if loose == nil { loose = fill(pattern, got) }
        }
        return Found(words: nil, loose: loose)
    }

    private func fill(_ pattern: Pattern, _ got: [String]) -> String {
        var values: [String: String] = [:]
        for (hole, value) in zip(pattern.holes, got) { values[hole] = value }
        let one = pattern.holes.first { Speaker.kind($0) == "n" }.map { values[$0] == "1" } ?? false
        let counted = Speaker.replace(Speaker.countWords, in: pattern.spanish) { g in
            guard let many = g[2] else { return one ? "" : g[1] ?? "" }
            return one ? g[1] ?? "" : many
        }
        return Speaker.replace(Speaker.anyHole, in: counted) { g in
            let hole = g[1] ?? "", number = String(hole.dropFirst())
            guard let value = values[hole] ?? values["x" + number] ?? values["d" + number] else { return g[0] ?? "" }
            switch Speaker.kind(hole) {
            case "d"?: return Speaker.spanishDate(value)
            case "t"?: return say(value)
            case "l"?: return value.replacingOccurrences(of: " and ", with: " y ").replacingOccurrences(of: " in ", with: " en ")
            default: return value
            }
        }
    }

    private func work(_ words: String) -> String {
        let whole = look(words)
        if let known = whole.words { return known }
        if let known = listed(words) { return known }
        let lines = words.split(separator: "\n").map(String.init)
        if let known = each(lines, "\n") ?? each(words.components(separatedBy: " · "), " · ") ?? each(runs(Speaker.sentences(words)), " ") { return known }
        // The marks around the words: "(Late)", "Due:"
        if let g = Speaker.groups(Speaker.edges, words), let middle = g[2], !middle.isEmpty, middle != words {
            let lead = g[1] ?? "", tail = g[3] ?? ""
            let withMark = middle + String(tail.prefix(1))   // "Done." is on the list with its mark, "Late" without
            if withMark != words, let known = look(withMark).words ?? listed(withMark) { return lead + known + String(tail.dropFirst()) }
            if let known = look(middle).words ?? listed(middle) { return lead + known + tail }
        }
        return whole.loose ?? words
    }

    /// "Grades, Attendance": only when every one is known.
    private func listed(_ words: String) -> String? {
        let list = words.components(separatedBy: ", "), all = list.compactMap { look($0).words }
        return list.count > 1 && all.count == list.count ? all.joined(separator: ", ") : nil
    }

    private func each(_ parts: [String], _ join: String) -> String? {
        guard parts.count > 1 else { return nil }
        let all = parts.map { say($0) }
        return all == parts ? nil : all.joined(separator: join)
    }

    /// Sentences the list knows together stay together.
    private func runs(_ parts: [String]) -> [String] {
        var n = parts.count - 1
        while n > 1 {
            for i in 0...(parts.count - n) {
                let one = parts[i..<(i + n)].joined(separator: " ")
                if exact[one] != nil { return runs(Array(parts[..<i])) + [one] + runs(Array(parts[(i + n)...])) }
            }
            n -= 1
        }
        return parts
    }

    /// "Taught by Ann Lee. Due Fri" is two sentences, "Dr. Lee" is not.
    private static func sentences(_ text: String) -> [String] {
        guard let sentenceEnd else { return [text] }
        let ns = text as NSString
        var out: [String] = [], from = 0
        for m in sentenceEnd.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let before = ns.substring(with: NSRange(location: from, length: m.range.location - from))
            if ns.substring(with: NSRange(location: m.range.location, length: 1)) == ".", matches(shortName, before) { continue }
            out.append(ns.substring(with: NSRange(location: from, length: m.range.location + 1 - from)))
            from = m.range.location + 2
        }
        out.append(ns.substring(from: from))
        return out
    }

    // MARK: Small tools

    private static func matches(_ regex: NSRegularExpression?, _ text: String) -> Bool {
        regex?.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }

    private static func groups(_ regex: NSRegularExpression?, _ text: String) -> [String?]? {
        let ns = text as NSString
        guard let m = regex?.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : ns.substring(with: m.range(at: $0)) }
    }

    /// Each place the pattern fits, with what `make` gives for its groups.
    private static func replace(_ regex: NSRegularExpression?, in text: String, _ make: ([String?]) -> String) -> String {
        guard let regex else { return text }
        let ns = text as NSString
        var out = "", from = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: from, length: m.range.location - from))
            out += make((0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : ns.substring(with: m.range(at: $0)) })
            from = m.range.location + m.range.length
        }
        return out + ns.substring(from: from)
    }
}
