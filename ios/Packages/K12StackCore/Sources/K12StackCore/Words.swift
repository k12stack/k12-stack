import Foundation

/// Small pattern helpers. The web App's assistant (app/me/assistant.js) is written with JavaScript patterns;
/// these keep the same patterns readable here, so the phone and the web understand a sentence the same way.
enum Pattern {
    static func regex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    static func test(_ pattern: String, _ text: String) -> Bool {
        first(pattern, text) != nil
    }

    /// The first match: the whole match at 0, then each group (nil where a group took no part).
    static func first(_ pattern: String, _ text: String) -> [String?]? {
        guard let regex = regex(pattern) else { return nil }
        let whole = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: whole) else { return nil }
        return groups(of: match, in: text)
    }

    static func all(_ pattern: String, _ text: String) -> [[String?]] {
        guard let regex = regex(pattern) else { return [] }
        let whole = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, options: [], range: whole).map { groups(of: $0, in: text) }
    }

    static func replace(_ pattern: String, in text: String, with replacement: String) -> String {
        guard let regex = regex(pattern) else { return text }
        let whole = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: whole, withTemplate: replacement)
    }

    private static func groups(of match: NSTextCheckingResult, in text: String) -> [String?] {
        (0..<match.numberOfRanges).map { index in
            let range = match.range(at: index)
            guard range.location != NSNotFound, let swiftRange = Range(range, in: text) else { return nil }
            return String(text[swiftRange])
        }
    }
}

public enum Words {
    /// Whether a sentence holds a phrase as whole words: "cold" is in "it is cold", not in "scolded".
    public static func has(_ text: String, _ phrase: String) -> Bool {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let escaped = NSRegularExpression.escapedPattern(for: trimmed)
        return Pattern.test("(^|[^a-z])\(escaped)([^a-z]|$)", text)
    }

    /// Lower-case words of letters and digits.
    public static func split(_ text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    /// "batteries" and "battery" are one word, and so are "filters" and "filter".
    public static func stem(_ word: String) -> String {
        if word.hasSuffix("ies"), word.count > 3 { return String(word.dropLast(3)) + "y" }
        if word.hasSuffix("s"), word.count > 1 { return String(word.dropLast()) }
        return word
    }

    public static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}
