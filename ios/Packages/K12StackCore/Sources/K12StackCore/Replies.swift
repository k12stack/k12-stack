import Foundation

/// One line of an answer's card: a label, its value, and a little more.
public struct AnswerRow: Sendable, Equatable, Identifiable {
    public var label: String
    public var value: String
    public var detail: String
    public var tone: String

    public var id: String { "\(label)|\(value)|\(detail)" }

    public init(label: String, value: String, detail: String = "", tone: String = "ok") {
        self.label = label
        self.value = value
        self.detail = detail
        self.tone = tone
    }
}

/// What a stack answered (answer_step, Core 0226). The sentence is the stack's own; the app adds nothing to it.
public struct AnswerReply: Sendable, Equatable {
    /// The whole answer in one or two sentences.
    public var say: String
    /// The same answer with no amounts in it, for saying aloud where others may hear.
    public var quiet: String?
    public var isPrivate: Bool
    public var rows: [AnswerRow]
    public var count: Int?
    /// Where the records behind the answer are, as a path inside K12 Stack.
    public var link: String?
    /// Facts the stack still needs before it can answer.
    public var missing: [String]
    public var facts: [String: JSONValue]

    public init(say: String, quiet: String? = nil, isPrivate: Bool = false, rows: [AnswerRow] = [], count: Int? = nil,
                link: String? = nil, missing: [String] = [], facts: [String: JSONValue] = [:]) {
        self.say = say
        self.quiet = quiet
        self.isPrivate = isPrivate
        self.rows = rows
        self.count = count
        self.link = link
        self.missing = missing
        self.facts = facts
    }

    public init(json: JSONValue) {
        say = json["say"]?.string ?? ""
        quiet = json["quiet"]?.string
        isPrivate = json["private"]?.bool ?? false
        rows = (json["rows"]?.array ?? []).map { row in
            AnswerRow(label: row["label"]?.text ?? "", value: row["value"]?.text ?? "",
                      detail: row["detail"]?.text ?? "", tone: row["tone"]?.string ?? "ok")
        }
        count = json["count"]?.number.map { Int($0) }
        link = json["link"]?.string
        missing = (json["missing"]?.array ?? []).compactMap(\.string)
        facts = json["facts"]?.object ?? [:]
    }

    /// What may be said aloud. A private answer's amounts stay on the screen unless the person chose to hear them.
    public func spoken(sayAmounts: Bool) -> String {
        if isPrivate && !sayAmounts {
            if let quiet, !quiet.isEmpty { return quiet }
            return "The answer is on your screen."
        }
        return say.isEmpty ? "The answer is on your screen." : say
    }
}

public struct CheckLine: Sendable, Equatable, Identifiable {
    public var label: String
    public var value: String
    public var id: String { label }

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}

public struct CheckReason: Sendable, Equatable, Identifiable {
    public var name: String
    /// true passed, false stopped it, nil is something to look at before sending.
    public var ok: Bool?
    public var text: String
    public var fix: String?
    public var id: String { name }

    public init(name: String, ok: Bool?, text: String, fix: String? = nil) {
        self.name = name
        self.ok = ok
        self.text = text
        self.fix = fix
    }
}

/// The check card: what will be sent and what the stack's own checks say about it (process_step preview).
public struct CheckCard: Sendable, Equatable {
    public var title: String
    public var lines: [CheckLine]
    public var verdict: String
    public var tone: String
    public var summary: String
    public var reasons: [CheckReason]

    public init(title: String, lines: [CheckLine], verdict: String = "", tone: String = "ok", summary: String = "", reasons: [CheckReason] = []) {
        self.title = title
        self.lines = lines
        self.verdict = verdict
        self.tone = tone
        self.summary = summary
        self.reasons = reasons
    }

    /// The stack's checks stop it when the verdict is bad. Nothing is sent then.
    public var ready: Bool { tone != "bad" }

    /// The card as sentences, for reading back before anything is sent.
    public var readBack: String {
        var parts = ["Here is what I have."]
        for line in lines where !line.value.isEmpty {
            parts.append("\(line.label): \(Self.closed(line.value))")
        }
        for reason in reasons where reason.ok != true {
            parts.append(Self.closed(reason.text))
            if let fix = reason.fix, !fix.isEmpty { parts.append(Self.closed(fix)) }
        }
        parts.append(ready ? "Should I send it?" : "It cannot be sent as it is.")
        return parts.joined(separator: " ")
    }

    static func closed(_ sentence: String) -> String {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return trimmed }
        return ".!?".contains(last) ? trimmed : trimmed + "."
    }
}

/// What came back after the person said send.
public struct SentResult: Sendable, Equatable {
    public var sent: Bool
    public var sentence: String
    public var app: String

    public init(sent: Bool, sentence: String, app: String = "") {
        self.sent = sent
        self.sentence = sentence
        self.app = app
    }
}

/// One thing waiting on the person (my_work, Core 0208).
public struct WorkItem: Sendable, Equatable, Identifiable {
    public var source: String
    public var stack: String
    public var key: String
    public var title: String
    public var detail: String
    public var due: String?
    public var link: String?

    public var id: String { "\(source)|\(key)" }

    public static func list(from reply: JSONValue) -> [WorkItem] {
        guard reply["allowed"]?.bool != false else { return [] }
        return (reply["items"]?.array ?? []).map { item in
            WorkItem(source: item["source"]?.string ?? "", stack: item["stack"]?.string ?? "",
                     key: item["key"]?.text ?? "", title: item["title"]?.string ?? "",
                     detail: item["detail"]?.string ?? "", due: item["due"]?.string, link: item["link"]?.string)
        }
    }

    /// What may be said aloud about a list of work: how many, never what. Titles can name students and staff.
    public static func spokenCount(_ count: Int) -> String {
        switch count {
        case 0: return "Nothing is waiting on you."
        case 1: return "One thing is waiting on you. It is on your screen."
        default: return "\(count) things are waiting on you. They are on your screen."
        }
    }
}
