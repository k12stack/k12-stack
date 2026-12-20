import Foundation

/// A question the stacks' own phrases did not place, answered with Apple Intelligence on this phone. The model may
/// only look answers up, as the person, by the keys the server offered them; what it reads back is what the answer
/// shows on the screen, and a private answer gives it only the words that leave amounts out. The model writes one
/// lead sentence from that. The answers themselves are shown as the server sent them, so the model never adds a
/// row, a number or a name. Nothing is sent, changed or started this way.
public enum PhoneAsk {
    /// At most this many answers for one question, so one sentence can't walk through everything.
    public static let maxLookUps = 3
    /// At most this many answers are listed for the model to pick from.
    public static let maxListed = 60

    public static func instructions(_ offers: [Offer], language: AppLanguage) -> String {
        let list = offers.filter { $0.kind == .answer }.prefix(maxListed).map { offer -> String in
            let phrases = offer.say.prefix(3).joined(separator: "; ")
            return "- \(offer.key): \(offer.title)" + (phrases.isEmpty ? "" : " (\(phrases))")
        }
        return """
        You help a school district employee find answers in K12 Stack, the district's work app.
        Use the lookUpAnswer tool to look up the answers that fit their question, by key, from this list only:
        \(list.joined(separator: "\n"))
        Look up at most \(maxLookUps) answers. If none fits, don't look anything up and say in one sentence that you could not find it.
        After looking up, write one or two short plain sentences that answer the question from what the tool returned.
        Use only what the tool returned. Don't add numbers, names, dates or advice of your own. No lists, no headings.
        \(PhoneAI.answerIn(language))
        """
    }

    /// The key as the model wrote it, when the person was offered it.
    public static func key(_ written: String, among offers: [Offer]) -> String? {
        let key = written.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'`")))
        return offers.contains { $0.kind == .answer && $0.key == key } ? key : nil
    }

    public static let unknownKey = "That key is not on the list. Pick one from the list, or answer that you could not find it."
    public static let enough = "That is enough lookups. Answer from what you have."

    /// What the model reads back from one lookup: the screen's own words, never more.
    public static func toolText(_ turn: Turn) -> String {
        switch turn {
        case let .answer(reply, offer):
            if reply.isPrivate {
                return "\(offer.title): \(reply.quiet ?? "The answer is shown on the person's screen.")"
            }
            var lines = ["\(offer.title): \(reply.say)"]
            for row in reply.rows.prefix(8) {
                lines.append("- \(row.label): \(row.value)" + (row.detail.isEmpty ? "" : " (\(row.detail))"))
            }
            return lines.joined(separator: "\n")
        case let .ask(question, _):
            return "This answer needs one more thing from the person first: \(question.text)"
        case let .refused(text), let .unknown(text), let .dropped(text):
            return "Not available: \(text)"
        case .check, .sent, .measures:
            return "Not available."
        }
    }

    /// The model's lead, made plain. Dropped when it is empty or carries a number the answers didn't.
    public static func lead(_ written: String, from turns: [Turn]) -> String? {
        let text = PhoneAI.plain(written)
        guard !text.isEmpty else { return nil }
        let source = turns.map(toolText).joined(separator: "\n")
        let known = Set(numbers(in: source))
        return numbers(in: text).allSatisfy { known.contains($0) } ? text : nil
    }

    static func numbers(in text: String) -> [String] {
        Pattern.all("\\d+(?:[.,]\\d+)?", text).compactMap { $0.first ?? nil }
    }
}
