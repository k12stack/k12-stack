import Foundation

// What Apple Intelligence is asked on the phone, and what the app does when it can't be used. Everything in this
// file stays on the phone: the words of the prompt, the work order and the note never go to the server for it.
// When Apple Intelligence isn't on the phone, or the district says no, each job has a plain way to do it instead,
// written here, so the app keeps working on every iPhone.

/// Small helpers shared by the jobs below.
public enum PhoneAI {
    /// The line that tells the model which language to answer in.
    public static func answerIn(_ language: AppLanguage) -> String {
        switch language {
        case .english: return "Answer in English."
        case .spanish: return "Responde en español."
        }
    }

    /// The model's reply as plain text: no list marks, no bold, no line like "Here is the note:".
    public static func plain(_ text: String) -> String {
        var lines = text.split(whereSeparator: \.isNewline).map { String($0).trimmingCharacters(in: .whitespaces) }
        while let first = lines.first, Pattern.test("^(here is|here's|aquí (está|tienes)|sure[,!])", first) || first.isEmpty {
            lines.removeFirst()
        }
        var joined = lines.joined(separator: "\n")
        joined = joined.replacingOccurrences(of: "**", with: "")
        joined = Pattern.replace("^(note|nota|summary|resumen|english|inglés)\\s*:\\s*", in: joined, with: "")
        joined = joined.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”").union(.whitespacesAndNewlines))
        return joined
    }

    /// Every number written in a text, so a tidied or translated note can be checked against the original.
    public static func numbers(in text: String) -> [String] {
        Pattern.all("\\d+(?:[.,]\\d+)?", text).compactMap { $0.first ?? nil }
            .map { $0.replacingOccurrences(of: ",", with: ".") }
            .sorted()
    }

    /// True when the new text keeps every number the original had and adds none, and isn't far longer. The model
    /// may reword a note; it may not change a count, a room or a measurement, or make things up.
    public static func keepsFacts(_ new: String, of original: String) -> Bool {
        let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard trimmed.count <= max(original.count * 2, original.count + 160) else { return false }
        return numbers(in: trimmed) == numbers(in: original)
    }

    /// The work order's own facts for a prompt. Never who asked for it or who has it.
    static func facts(of order: WorkOrder) -> [String] {
        var lines = ["Work order \(order.id): \(order.title)"]
        if !order.detail.isEmpty { lines.append("What the requester said: \(order.detail)") }
        if !order.place.isEmpty { lines.append("Where: \(order.place)") }
        if !order.category.isEmpty { lines.append("Category: \(order.category)") }
        if !order.kind.isEmpty { lines.append("Kind: \(order.kind)") }
        if let asset = order.assetName, !asset.isEmpty { lines.append("Equipment: \(asset)") }
        if !order.priority.isEmpty { lines.append("Priority: \(order.priority)") }
        if !order.status.isEmpty { lines.append("Status: \(order.status)") }
        if !order.deadline.isEmpty { lines.append("Deadline: \(order.deadline)") }
        if !order.note.isEmpty { lines.append("Notes so far: \(NoteText.english(of: order.note))") }
        return lines
    }
}

/// The first answer in a work order's Help chat, written on the phone. ChatGPT or Claude answer when the person
/// asks for them, when a photo goes with the question, or when Apple Intelligence can't be used.
public enum PhoneHelp {
    public static func instructions(_ language: AppLanguage) -> String {
        """
        You help a school district maintenance or technology technician with one work order. They are at the job, reading on a phone.
        Answer their latest message in three to six short plain sentences, or up to five short numbered steps.
        When the work touches electrical power, gas, refrigerant, moving parts, water near electricity or heights, start with making it safe: lock out and tag out, ladder, gloves.
        When the problem could hurt someone, say to stop and call a supervisor.
        Don't guess part numbers, error codes or settings for a brand. Say to check the label or the manual.
        If you are not sure, say so in one sentence and suggest the Ask ChatGPT or Claude button.
        Your answers are only ideas. The technician decides what is safe and right.
        \(PhoneAI.answerIn(language))
        """
    }

    /// The work order and the last few lines of the chat, ending with the technician's question.
    public static func prompt(for order: WorkOrder, turns: [HelpTurn]) -> String {
        var lines = PhoneAI.facts(of: order)
        lines.append("")
        lines.append("Conversation:")
        for turn in turns.suffix(8) {
            let text = turn.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            lines.append("\(turn.role == .technician ? "Technician" : "Helper"): \(String(text.prefix(HelpChat.maxText)))")
        }
        lines.append("")
        lines.append("Answer the technician's last message.")
        return lines.joined(separator: "\n")
    }

    /// The chat to send to ChatGPT or Claude when the person asks for them after a phone answer: everything up to
    /// and with their last question. The phone's answers before it go too, so the service sees the whole chat.
    public static func forService(_ turns: [HelpTurn]) -> [HelpTurn] {
        guard let last = turns.lastIndex(where: { $0.role == .technician }) else { return [] }
        return Array(turns[...last])
    }
}

/// A note made tidy for the work order: what the technician said, in clean sentences. The person reads it and
/// changes it before saving or closing; nothing is saved by tidying.
public enum NoteTidy {
    public static func instructions(_ language: AppLanguage) -> String {
        """
        You tidy a note a school maintenance or technology technician spoke or typed for a work order.
        Fix grammar, punctuation and capitals, take out filler words and repeats, and put it in clear order: what was found, what was done, what is left.
        Keep every fact, number, room, part and measurement exactly. Add nothing that isn't in the note. Don't name people who aren't in it.
        The note is in \(language == .spanish ? "Spanish" : "English"). Keep it in that language. Reply with the note only, in a few short sentences.
        """
    }

    public static func prompt(_ note: String) -> String {
        "Note: \(note.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    /// The model's note, when it kept the facts; nil when it didn't, and the plain tidy is used instead.
    public static func accept(_ reply: String, for original: String) -> String? {
        let text = PhoneAI.plain(reply)
        return PhoneAI.keepsFacts(text, of: original) ? text : nil
    }

    /// A tidy that needs no Apple Intelligence: filler words and repeated words out, one space between words,
    /// a capital at the start of each sentence and a full stop at the end.
    public static func basic(_ note: String) -> String {
        var text = note.replacingOccurrences(of: "\n", with: " ")
        for _ in 0..<2 {
            // Twice, because a filler word next to another shares the space between them.
            text = Pattern.replace("(^|[\\s,])(um+|uh+|uhm+|erm+|hmm+|eh+)([\\s,.]|$)", in: text, with: "$1$3")
        }
        text = Pattern.replace("\\b(you know|I mean)\\b,?\\s*", in: text, with: "")
        text = Pattern.replace("\\b(\\p{L}+)(\\s+\\1\\b)+", in: text, with: "$1")
        text = Pattern.replace("\\s+([,.!?])", in: text, with: "$1")
        text = Pattern.replace(",\\s*,+", in: text, with: ",")
        text = Pattern.replace("\\s{2,}", in: text, with: " ")
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: " ,"))
        guard !text.isEmpty else { return "" }
        var out = ""
        var capital = true
        for character in text {
            if capital, character.isLetter {
                out += character.uppercased()
                capital = false
            } else {
                out.append(character)
                if ".!?".contains(character) { capital = true }
            }
        }
        if let last = out.last, !".!?".contains(last) { out += "." }
        return out
    }
}

/// A Spanish note put into English on the phone, when Apple's translation has no Spanish downloaded yet.
public enum PhoneTranslate {
    public static let instructions = """
    Translate a school maintenance or technology technician's work order note from Spanish into plain English.
    Keep every fact, number, room, part and measurement exactly. Add nothing and leave nothing out.
    Reply with the English only.
    """

    public static func prompt(_ spanish: String) -> String {
        "Spanish note: \(spanish.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    public static func accept(_ reply: String, for spanish: String) -> String? {
        let text = PhoneAI.plain(reply)
        return PhoneAI.keepsFacts(text, of: spanish) ? text : nil
    }
}

/// A short read-out of a work order, or of what is waiting on the person. What is said aloud never names what a
/// waiting item is, because titles can name students and staff; it says how many and from where.
public enum PhoneSummary {
    public static func workOrderInstructions(_ language: AppLanguage) -> String {
        """
        In two or three short sentences, say what this school work order is, where it is, how urgent it is and where it stands now.
        It will be read out loud to the technician or manager. Don't name any person. Plain sentences, no lists, no headings.
        \(PhoneAI.answerIn(language))
        """
    }

    public static func workOrderPrompt(_ order: WorkOrder, partsUsed: Int = 0) -> String {
        var lines = PhoneAI.facts(of: order)
        if partsUsed > 0 { lines.append("Parts used so far: \(partsUsed)") }
        return lines.joined(separator: "\n")
    }

    /// The read-out without Apple Intelligence, from the work order's own fields.
    public static func plain(_ order: WorkOrder) -> String {
        var first = "\(order.id): \(order.title)"
        if !order.place.isEmpty { first += ", at \(order.place)" }
        var parts = [first + "."]
        let state = [order.priority.isEmpty ? nil : "\(order.priority) priority", order.status.isEmpty ? nil : order.status.lowercased()]
            .compactMap { $0 }
        if !state.isEmpty { parts.append(state.joined(separator: ", ").capitalizedFirst + ".") }
        if !order.isDone, !order.deadline.isEmpty { parts.append(order.deadline + ".") }
        let note = NoteText.english(of: order.note).trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { parts.append("Last note: " + String(note.prefix(160)) + (note.count > 160 ? "…" : "")) }
        return parts.joined(separator: " ")
    }

    public static func waitingInstructions(_ language: AppLanguage) -> String {
        """
        In two or three short sentences, tell a school district employee what is waiting on them and what looks most urgent.
        Don't read every item out. Don't name any student. Plain sentences, no lists, no headings.
        \(PhoneAI.answerIn(language))
        """
    }

    public static func waitingPrompt(_ items: [WorkItem], mileageDays: Int = 0) -> String {
        var lines = ["Waiting on me:"]
        for item in items.prefix(20) {
            var line = "- \(item.title) (\(area(item.stack)))"
            if let due = item.due, !due.isEmpty { line += ", due \(due)" }
            lines.append(line)
        }
        if mileageDays > 0 { lines.append("- My mileage to approve for \(mileageDays) \(mileageDays == 1 ? "day" : "days")") }
        return lines.joined(separator: "\n")
    }

    /// What is said aloud about the waiting list: how many, and from which parts of the district. Never what.
    public static func waitingSpoken(_ items: [WorkItem], mileageDays: Int = 0) -> String {
        var parts: [String] = []
        switch items.count {
        case 0: break
        case 1: parts.append("One thing is waiting on you, from \(area(items[0].stack)).")
        default:
            var counts: [(String, Int)] = []
            for item in items {
                let name = area(item.stack)
                if let index = counts.firstIndex(where: { $0.0 == name }) { counts[index].1 += 1 } else { counts.append((name, 1)) }
            }
            counts.sort { $0.1 > $1.1 }
            let from = counts.map { "\($0.1) from \($0.0)" }
            let list = from.count == 1 ? from[0] : from.dropLast().joined(separator: ", ") + " and " + from.last!
            parts.append("\(items.count) things are waiting on you: \(list).")
        }
        if mileageDays > 0 {
            parts.append(mileageDays == 1 ? "Your mileage for one day is ready to approve." : "Your mileage for \(mileageDays) days is ready to approve.")
        }
        if items.isEmpty, mileageDays == 0 { return "Nothing is waiting on you." }
        return parts.joined(separator: " ")
    }

    /// The part of the district a waiting item comes from, in plain words.
    public static func area(_ stack: String) -> String {
        switch stack.lowercased() {
        case "facilities": return "Facilities"
        case "finance": return "Finance"
        case "procurement": return "Purchasing"
        case "people", "employee": return "Human Resources"
        case "payroll": return "Payroll"
        case "technology": return "Technology"
        case "capital", "planning": return "Planning"
        case "communications", "public_information": return "Communications"
        case "student", "learning", "elevate": return "Teaching and Learning"
        case "governance": return "Governance"
        case "energy": return "Energy"
        case "rentals": return "Facility Rentals"
        case "core", "": return "your tasks"
        default: return stack.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

extension String {
    var capitalizedFirst: String {
        guard let first else { return self }
        return first.uppercased() + dropFirst()
    }
}
