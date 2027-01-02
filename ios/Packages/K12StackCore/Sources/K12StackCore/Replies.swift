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

/// One step of a guided answer (Capital 0249): the thing it is about, the step it is on, who may take that step,
/// what comes after, and the one thing the person can do about it here. The server works out who owns the step each
/// time, by the same rule the step itself checks; the phone only shows it.
public struct GuidedStep: Sendable, Equatable, Identifiable {
    public var ref: String
    /// What it is about, like "Riverbend Elementary renovation · Gulf Coast Builders".
    public var title: String
    /// The step it is on, as a sentence.
    public var step: String
    /// Who may take the step: "You", or a name and title. Empty once nothing is waiting.
    public var who: String
    /// What comes after.
    public var next: String
    /// How long it has waited, and when payment is due.
    public var since: String
    public var tone: String
    public var mine: Bool
    /// The step is the person's own and the phone can decide it: the to-do that opens the decision card.
    public var decide: WorkItem?
    /// The step is someone else's: what to send to nudge_step to ask them.
    public var nudge: (source: String, ref: String)?

    public var id: String { ref }

    public init(ref: String, title: String, step: String, who: String = "", next: String = "", since: String = "",
                tone: String = "warn", mine: Bool = false, decide: WorkItem? = nil, nudge: (source: String, ref: String)? = nil) {
        self.ref = ref
        self.title = title
        self.step = step
        self.who = who
        self.next = next
        self.since = since
        self.tone = tone
        self.mine = mine
        self.decide = decide
        self.nudge = nudge
    }

    public init(json: JSONValue) {
        ref = json["ref"]?.text ?? ""
        title = json["title"]?.string ?? ""
        step = json["step"]?.string ?? ""
        who = json["who"]?.string ?? ""
        next = json["next"]?.string ?? ""
        since = json["since"]?.string ?? ""
        tone = json["tone"]?.string ?? "warn"
        mine = json["mine"]?.bool ?? false
        if let d = json["decide"], let source = d["source"]?.string, let key = d["key"]?.string {
            decide = WorkItem(source: source, stack: "", key: key, title: d["title"]?.string ?? "",
                              detail: d["detail"]?.string ?? "", due: nil, link: nil)
        } else {
            decide = nil
        }
        if let n = json["nudge"], let source = n["source"]?.string, let ref = n["ref"]?.text {
            nudge = (source, ref)
        } else {
            nudge = nil
        }
    }

    /// Nothing is waiting: the step is done.
    public var isDone: Bool { who.isEmpty }

    /// The arguments for nudge_step, or nil when there is no one to ask.
    public var nudgeArgs: JSONValue? {
        guard let nudge else { return nil }
        return .object(["p_source": .string(nudge.source), "p_ref": .string(nudge.ref)])
    }

    /// The confirmation before a nudge: who is asked, and that it stays inside K12 Stack.
    public var nudgeQuestion: String {
        "Ask \(who) about this step? It goes on their K12 Stack list and their phone. No email is sent."
    }

    /// What nudge_step said back, or why it could not.
    public static func nudged(_ reply: JSONValue) -> String {
        if reply["allowed"]?.bool == false { return reply["reason"]?.string ?? "K12 Stack did not allow that." }
        return reply["say"]?.string ?? "Asked."
    }

    public static func == (lhs: GuidedStep, rhs: GuidedStep) -> Bool {
        lhs.ref == rhs.ref && lhs.title == rhs.title && lhs.step == rhs.step && lhs.who == rhs.who && lhs.next == rhs.next
            && lhs.since == rhs.since && lhs.tone == rhs.tone && lhs.mine == rhs.mine && lhs.decide == rhs.decide
            && lhs.nudge?.source == rhs.nudge?.source && lhs.nudge?.ref == rhs.nudge?.ref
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
    /// Who is on first, for answers that walk a process (Capital 0249): each thing's step and its owner.
    public var steps: [GuidedStep]

    public init(say: String, quiet: String? = nil, isPrivate: Bool = false, rows: [AnswerRow] = [], count: Int? = nil,
                link: String? = nil, missing: [String] = [], facts: [String: JSONValue] = [:], steps: [GuidedStep] = []) {
        self.steps = steps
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
        steps = (json["steps"]?.array ?? []).map(GuidedStep.init(json:)).filter { !$0.step.isEmpty }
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
    /// The stack's own one question before it is sent (0770): "Would you like me to put in a work order for your room 204?"
    public var question: String?

    public init(title: String, lines: [CheckLine], verdict: String = "", tone: String = "ok", summary: String = "", reasons: [CheckReason] = [],
                question: String? = nil) {
        self.title = title
        self.lines = lines
        self.verdict = verdict
        self.tone = tone
        self.summary = summary
        self.reasons = reasons
        self.question = question
    }

    /// The stack's checks stop it when the verdict is bad. Nothing is sent then.
    public var ready: Bool { tone != "bad" }

    /// The card as sentences, for reading back before anything is sent. Where the stack asks its own one question, that is
    /// all that is said: it names the place and anything already open there, and the rest is on the card.
    public var readBack: String {
        if ready, let question { return question }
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
public struct WorkItem: Sendable, Hashable, Identifiable {
    public var source: String
    public var stack: String
    public var key: String
    public var title: String
    public var detail: String
    public var due: String?
    public var link: String?
    /// When the due runs out: the end of the due day in the district's time zone (my_work's time_zone, 0299).
    public var deadline: Date? = nil

    public var id: String { "\(source)|\(key)" }

    /// Past due, due soon or on track, for the colored edge of the item's card; nil when it has no due date.
    public func dueStatus(now: Date = Date()) -> DueStatus? {
        DueStatus.of(deadline: deadline ?? DueStatus.deadline(for: due, in: .current), now: now)
    }

    public static func list(from reply: JSONValue) -> [WorkItem] {
        guard reply["allowed"]?.bool != false else { return [] }
        let zone = reply["time_zone"]?.string.flatMap { TimeZone(identifier: $0) } ?? .current
        return (reply["items"]?.array ?? []).map { item in
            let due = item["due"]?.string
            return WorkItem(source: item["source"]?.string ?? "", stack: item["stack"]?.string ?? "",
                            key: item["key"]?.text ?? "", title: item["title"]?.string ?? "",
                            detail: item["detail"]?.string ?? "", due: due, link: item["link"]?.string,
                            deadline: DueStatus.deadline(for: due, in: zone))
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
