import Foundation

// Elevate appraisal steps on the phone. An appraiser agrees goals, schedules and records conferences, finishes and
// shares a visit's feedback, rates each dimension with its reason and shares the summative; the employee answers a
// visit or the appraisal, asks for a second appraisal and acknowledges the summative. Each step runs Elevate's own
// function (elevate_goal_save, elevate_conference_save, elevate_observation_save, elevate_observation_share,
// elevate_rate, elevate_summative_share, elevate_respond, elevate_second_request, elevate_acknowledge), which checks
// again who may and holds the Texas rules. Nothing here suggests or calculates a rating.

/// Where an Elevate to-do opens, from its key (elevate_todo, 0191).
public enum ElevateStep: Sendable, Equatable {
    /// The employee's own appraisal: "step:<what>", or "acknowledge:<evaluation>" for a shared summative.
    case mine(String?)
    /// An appraisal the person appraises: "<evaluation>:<what>".
    case appraisal(String)
    /// A visit's draft feedback to finish and share: "<observation>:feedback".
    case visit(String)
    /// A scheduled conference to record as held: "<conference>:conference".
    case conference(String)

    public static func from(key: String) -> ElevateStep? {
        if key.hasPrefix("step:") { return .mine(nil) }
        if key.hasPrefix("acknowledge:") {
            let id = String(key.dropFirst("acknowledge:".count))
            return UUID(uuidString: id) == nil ? nil : .mine(id)
        }
        guard let colon = key.firstIndex(of: ":") else { return nil }
        let id = String(key[..<colon])
        let rest = String(key[key.index(after: colon)...])
        guard UUID(uuidString: id) != nil, !rest.isEmpty else { return nil }
        switch rest {
        case "feedback": return .visit(id)
        case "conference": return .conference(id)
        default: return .appraisal(id)
        }
    }
}

/// When Elevate's functions take a time: ISO 8601 with the offset.
enum ElevateTime {
    static func iso(_ date: Date) -> String {
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime]
        return format.string(from: date)
    }
}

/// One appraisal as elevate_evaluation reads it, for the appraiser or the employee.
public struct Appraisal: Sendable, Equatable {
    public struct Step: Sendable, Equatable, Identifiable {
        public var step: String
        public var who: String
        public var done: Bool
        public var detail: String
        public var id: String { step }
    }

    /// A date the rules set (the deadlines Elevate counts from the district's calendar).
    public struct Deadline: Sendable, Equatable, Identifiable {
        public var what: String
        public var due: String?
        public var who: String
        public var status: String
        public var done: String?
        public var ruleTitle: String?
        public var ruleSays: String?
        public var citation: String?
        public var observation: String?
        public var id: String { what }
        public var open: Bool { ["Overdue", "Due soon", "Open"].contains(status) }
    }

    public struct Goal: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var statement: String
        public var measure: String?
        public var status: String
        public var by: String?
    }

    public struct Conference: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var notes: String?
        public var heldAt: String?
        public var scheduledAt: String?
    }

    public struct Visit: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var purpose: String
        public var status: String
        public var startedAt: String?
        public var sharedAt: String?
        public var inAppraisal: Bool
        public var mine: Bool
    }

    public struct Level: Sendable, Equatable, Identifiable, Hashable {
        public var rank: Int
        public var name: String
        public var id: Int { rank }
    }

    /// A dimension of the framework, or student performance (SP) or campus growth (CG), and the appraiser's rating.
    public struct Dimension: Sendable, Equatable, Identifiable {
        public var code: String
        public var name: String
        public var domain: String
        public var rank: Int?
        public var level: String?
        public var rationale: String?
        public var notApplicable: Bool
        /// Pieces of appraisal evidence filed under it (for student performance, the growth results entered).
        public var evidence: Int
        /// Set when the framework lets the dimension not apply to this employee.
        public var appliesNote: String?
        public var id: String { code }
        public var rated: Bool { rank != nil || notApplicable }
    }

    public struct Answer: Sendable, Equatable, Identifiable {
        public var at: String?
        public var body: String
        public var visit: String?
        public var id: String { (at ?? "") + body }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    /// "appraiser", "employee", or another reader.
    public var role: String
    public var kind: String
    public var employee: String
    public var appraiser: String
    public var campus: String
    public var cycle: String
    public var framework: String
    public var status: String
    public var steps: [Step]
    public var deadlines: [Deadline]
    public var goals: [Goal]
    public var conferences: [Conference]
    public var visits: [Visit]
    public var levels: [Level]
    public var dimensions: [Dimension]
    public var answers: [Answer]
    public var secondAppraisals: Int
    public var summativeSharedAt: String?
    public var acknowledgedAt: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        role = json["role"]?.string ?? ""
        kind = json["kind"]?.string ?? ""
        employee = json["employee"]?.string ?? ""
        appraiser = json["appraiser"]?.string ?? ""
        campus = json["campus"]?.string ?? ""
        cycle = json["cycle"]?.string ?? ""
        let fw = json["framework"]
        framework = [fw?["short"]?.string, fw?["version"]?.string].compactMap { $0 }.joined(separator: ", ")
        status = json["status"]?.string ?? ""
        steps = (json["steps"]?.array ?? []).map { row in
            Step(step: row["step"]?.string ?? "", who: row["who"]?.string ?? "", done: row["done"]?.bool ?? false,
                 detail: row["detail"]?.string ?? "")
        }
        deadlines = (json["deadlines"]?["items"]?.array ?? []).map { row in
            Deadline(what: row["what"]?.string ?? "", due: row["due"]?.string, who: row["who"]?.string ?? "",
                     status: row["status"]?.string ?? "", done: row["done"]?.string,
                     ruleTitle: row["rule"]?["title"]?.string, ruleSays: row["rule"]?["says"]?.string,
                     citation: row["rule"]?["citation"]?.string, observation: row["observation"]?.string)
        }
        goals = (json["goals"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Goal(id: id, kind: row["kind"]?.string ?? "", statement: row["statement"]?.string ?? "",
                        measure: row["measure"]?.string, status: row["status"]?.string ?? "", by: row["by"]?.string)
        }
        conferences = (json["conferences"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Conference(id: id, kind: row["kind"]?.string ?? "", notes: row["notes"]?.string,
                              heldAt: row["held_at"]?.string, scheduledAt: row["scheduled_at"]?.string)
        }
        visits = (json["visits"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Visit(id: id, kind: row["kind"]?.string ?? "", purpose: row["purpose"]?.string ?? "",
                         status: row["status"]?.string ?? "", startedAt: row["started_at"]?.string,
                         sharedAt: row["shared_at"]?.string, inAppraisal: row["in_appraisal"]?.bool ?? false,
                         mine: row["mine"]?.bool ?? false)
        }
        levels = (fw?["levels"]?.array ?? []).compactMap { row in
            guard let rank = row["rank"]?.number, let name = row["name"]?.string else { return nil }
            return Level(rank: Int(rank), name: name)
        }
        var dims: [Dimension] = []
        for domain in json["domains"]?.array ?? [] {
            let domainName = domain["name"]?.string ?? ""
            for row in domain["dimensions"]?.array ?? [] {
                guard let code = row["code"]?.string else { continue }
                let rating = row["rating"]
                dims.append(Dimension(
                    code: code, name: row["name"]?.string ?? "", domain: domainName,
                    rank: rating?["rank"]?.number.map { Int($0) }, level: rating?["level"]?.string,
                    rationale: rating?["rationale"]?.string, notApplicable: rating?["not_applicable"]?.bool ?? false,
                    evidence: (row["evidence"]?.array ?? []).filter { $0["counts"]?.bool == true }.count,
                    appliesNote: row["applies_note"]?.string))
            }
        }
        if let growth = json["growth"], let code = growth["code"]?.string {
            let rating = growth["rating"]
            dims.append(Dimension(
                code: code, name: growth["label"]?.string ?? code, domain: "",
                rank: rating?["rank"]?.number.map { Int($0) }, level: rating?["level"]?.string,
                rationale: rating?["rationale"]?.string, notApplicable: false,
                evidence: growth["results"]?.array?.count ?? 0, appliesNote: nil))
        }
        dimensions = dims
        answers = (json["responses"]?.array ?? []).map { row in
            Answer(at: row["at"]?.string, body: row["body"]?.string ?? "", visit: row["visit"]?.string)
        }
        secondAppraisals = json["second_appraisals"]?.array?.count ?? 0
        summativeSharedAt = json["summative_shared_at"]?.string
        acknowledgedAt = json["acknowledged_at"]?.string
    }

    public var isAppraiser: Bool { role == "appraiser" }
    public var isEmployee: Bool { role == "employee" }
    /// Ratings and goals can still change: the summative has not been shared.
    public var open: Bool { ["Assigned", "In progress"].contains(status) }
    public var unrated: [Dimension] { dimensions.filter { !$0.rated } }
    public var openDeadlines: [Deadline] { deadlines.filter(\.open) }

    /// Kinds of goal this framework uses (19 TAC 150.1022(c) for a principal).
    public var goalKinds: [String] {
        kind == "Principal" ? ["Principal practice", "Campus goal"] : ["Professional growth", "Student growth"]
    }

    /// Conferences this framework holds.
    public static let conferenceKinds = ["Goal setting", "Pre-conference", "Pre-evaluation", "Post-conference", "Mid-year", "End of year", "Other"]

    /// The open post-conference date, with the formal observation it follows, when none is scheduled for it yet.
    public var postConferenceDue: Deadline? {
        let scheduled = conferences.contains { $0.kind == "Post-conference" && $0.heldAt == nil }
        guard !scheduled else { return nil }
        return openDeadlines.first { $0.what.hasPrefix("Post-conference") && $0.observation != nil }
    }

    /// Who is on first in this appraisal, and what they do next.
    public var next: WhoIsNext {
        if status == "Summative shared" {
            return isEmployee
                ? WhoIsNext(mine: true, text: String(localized: "Your summative is here. Acknowledge that you received it; you may also answer it."))
                : WhoIsNext(who: employee, text: String(localized: "\(employee) acknowledges receiving the summative next."))
        }
        if status == "Acknowledged" || status == "Closed" {
            return WhoIsNext(text: String(localized: "The appraisal is \(status.lowercased())."))
        }
        let ordered = openDeadlines.sorted { rank($0) < rank($1) }
        if let first = ordered.first {
            let byAppraiser = first.who.localizedCaseInsensitiveContains("appraiser")
            let byEmployee = first.who.localizedCaseInsensitiveContains("employee")
            let mine = (isAppraiser && byAppraiser) || (isEmployee && byEmployee)
            let who = mine ? "" : (byAppraiser ? appraiser : employee)
            let when = first.due.map { String(localized: ", due \($0)") } ?? ""
            let late = first.status == "Overdue" ? String(localized: " It is past its date.") : ""
            return WhoIsNext(who: who, mine: mine, text: "\(first.what)\(when).\(late)")
        }
        if isAppraiser, !unrated.isEmpty {
            return WhoIsNext(mine: true, text: String(localized: "\(unrated.count) ratings are still to write before the summative is shared."))
        }
        if isAppraiser {
            return WhoIsNext(mine: true, text: String(localized: "Every rating is written. Share the summative when it's ready."))
        }
        return WhoIsNext(who: appraiser, text: String(localized: "\(appraiser) writes the ratings and shares the summative next."))
    }

    private func rank(_ deadline: Deadline) -> String {
        (deadline.status == "Overdue" ? "0" : "1") + (deadline.due ?? "9999")
    }

    // MARK: Arguments for Elevate's functions

    public static func cardArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func agreeArgs(goal: String) -> JSONValue {
        .object(["p_id": .string(goal), "p_fields": .object(["status": .string("Agreed")])])
    }

    public static func goalProblem(_ statement: String) -> String? {
        statement.trimmingCharacters(in: .whitespacesAndNewlines).count < 10 ? String(localized: "Write the goal.") : nil
    }

    public static func newGoalArgs(evaluation: String, kind: String, statement: String, measure: String) -> JSONValue {
        let trimmed = measure.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_id": .null, "p_fields": .object([
            "evaluation": .string(evaluation), "kind": .string(kind),
            "statement": .string(statement.trimmingCharacters(in: .whitespacesAndNewlines)),
            "measure": trimmed.isEmpty ? .null : .string(trimmed)])])
    }

    public static func scheduleArgs(evaluation: String, kind: String, at: Date, observation: String?) -> JSONValue {
        var fields: [String: JSONValue] = ["evaluation": .string(evaluation), "kind": .string(kind),
                                           "scheduled_at": .string(ElevateTime.iso(at))]
        if kind == "Post-conference", let observation { fields["observation"] = .string(observation) }
        return .object(["p_id": .null, "p_fields": .object(fields)])
    }

    public static func heldProblem(_ at: Date, now: Date = Date()) -> String? {
        at > now.addingTimeInterval(300) ? String(localized: "A conference can't be recorded as held in the future. Move it instead.") : nil
    }

    public static func heldArgs(conference: String, at: Date, notes: String) -> JSONValue {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_id": .string(conference), "p_fields": .object([
            "held_at": .string(ElevateTime.iso(at)), "notes": trimmed.isEmpty ? .null : .string(trimmed)])])
    }

    public static func moveArgs(conference: String, to at: Date) -> JSONValue {
        .object(["p_id": .string(conference), "p_fields": .object(["scheduled_at": .string(ElevateTime.iso(at))])])
    }

    /// What stops a rating before it is sent: a level (unless the dimension may not apply) and a written reason.
    public static func rateProblem(_ dimension: Dimension, rank: Int?, rationale: String) -> String? {
        if rank == nil, dimension.appliesNote == nil { return String(localized: "Pick a performance level.") }
        if rationale.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 {
            return String(localized: "Write the reason for the rating, pointing at the evidence.")
        }
        return nil
    }

    public static func rateArgs(evaluation: String, code: String, rank: Int?, rationale: String) -> JSONValue {
        .object(["p_evaluation": .string(evaluation), "p_code": .string(code),
                 "p_rank": rank.map { .number(Double($0)) } ?? .null,
                 "p_rationale": .string(rationale.trimmingCharacters(in: .whitespacesAndNewlines)),
                 "p_not_applicable": .bool(rank == nil)])
    }

    public static func evaluationArgs(_ id: String) -> JSONValue { .object(["p_evaluation": .string(id)]) }

    public static func answerProblem(_ body: String) -> String? {
        body.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 ? String(localized: "Write your answer.") : nil
    }

    /// The employee's answer to a shared visit, or to the appraisal when there is no visit.
    public static func answerArgs(evaluation: String, visit: String?, body: String) -> JSONValue {
        var fields: [String: JSONValue] = ["body": .string(body.trimmingCharacters(in: .whitespacesAndNewlines))]
        if let visit { fields["observation"] = .string(visit) } else { fields["evaluation"] = .string(evaluation) }
        return .object(["p_fields": .object(fields)])
    }

    public static func secondProblem(_ reason: String) -> String? {
        reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 ? String(localized: "Say what you disagree with.") : nil
    }

    /// A second appraisal of a visit's summary, or of the summative when there is no visit.
    public static func secondArgs(evaluation: String, visit: String?, reason: String) -> JSONValue {
        .object(["p_evaluation": .string(evaluation), "p_observation": visit.map { JSONValue.string($0) } ?? .null,
                 "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
    }
}

/// The employee's own appraisals (elevate_my): which one is current.
public enum MyAppraisals {
    public static func current(_ json: JSONValue) -> String? {
        let rows = json["appraisals"]?.array ?? []
        return (rows.first { $0["current"]?.bool == true } ?? rows.first)?["id"]?.string
    }
}

/// A visit's feedback as its observer finishes and shares it (elevate_observation).
public struct VisitFeedback: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var kind: String
    public var purpose: String
    public var setting: String?
    public var employee: String
    public var startedAt: String?
    public var status: String
    public var mine: Bool
    public var evaluation: String?
    public var observed: String
    public var working: String
    public var improve: String
    public var matters: String
    public var notes: [String]
    public var evidence: Int
    public var targetDays: Int?
    /// What was written down, each under its dimensions (0833).
    public var seen: [Evidence]
    public var files: [VisitFile]
    /// The district's own form on this visit, and the ones it may still be given.
    public var form: Walkthrough.Form?
    public var forms: [Walkthrough.Form]
    public var dimensions: [Walkthrough.Dimension]

    public struct Evidence: Sendable, Equatable, Identifiable {
        public var id: String
        public var body: String
        public var source: String
        public var codes: [String]

        /// "2.1, 3.2 · Student work". What was seen in the room needs no source said.
        public var detail: String {
            let from = source == "Direct observation" ? "" : source
            return [codes.joined(separator: ", "), from].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct VisitFile: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var kind: String
        public var seconds: Int?
        /// Nil for a made-up one, which has no file stored.
        public var stored: StoredFile?
        public var isVoice: Bool { kind == "Voice note" }

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            name = json["name"]?.string ?? ""
            kind = json["kind"]?.string ?? ""
            seconds = json["seconds"]?.number.map { Int($0) }
            let sample = json["sample"]?.bool ?? false
            let place = StoredFile(bucket: StoredFile.visitBucket, path: json["path"]?.string ?? "", title: name)
            stored = !sample && place.isStored ? place : nil
        }
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        kind = json["kind"]?.string ?? ""
        purpose = json["purpose"]?.string ?? ""
        setting = json["setting"]?.string
        employee = json["employee"]?.string ?? ""
        startedAt = json["started_at"]?.string
        status = json["status"]?.string ?? ""
        mine = json["role"]?.string == "observer" || json["mine"]?.bool == true
        evaluation = json["evaluation"]?.string
        let feedback = json["feedback"]
        observed = feedback?["observed"]?.string ?? ""
        working = feedback?["working"]?.string ?? ""
        improve = feedback?["improve"]?.string ?? ""
        matters = feedback?["matters"]?.string ?? ""
        notes = (json["notes"]?.array ?? []).compactMap(\.string)
        evidence = json["evidence"]?.array?.count ?? 0
        targetDays = json["target_days"]?.number.map { Int($0) }
        seen = (json["evidence"]?.array ?? []).compactMap { e in
            guard let id = e["id"]?.text, let body = e["body"]?.string else { return nil }
            return Evidence(id: id, body: body, source: e["source"]?.string ?? "", codes: (e["codes"]?.array ?? []).compactMap(\.string))
        }
        files = (json["files"]?.array ?? []).compactMap(VisitFile.init(json:))
        form = Walkthrough.Form(json: json["form"])
        forms = (json["forms"]?.array ?? []).compactMap { Walkthrough.Form(json: $0) }
        dimensions = Walkthrough.dimensions(json["dimensions"])
    }

    public var isDraft: Bool { status == "Draft" }
    /// The form's answers that were given.
    public var answered: [Walkthrough.Question] {
        (form?.questions ?? []).filter { !$0.answer.isEmpty || !$0.words.isEmpty }
    }
    /// Notes and files may still be added after sharing. The form and the feedback may not.
    public var mayAdd: Bool { mine && status != "Discarded" }
    public static func removeFileArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
    public var mayShare: Bool { mine && isDraft }

    public var next: WhoIsNext {
        if mayShare {
            return WhoIsNext(mine: true, text: String(localized: "Finish the feedback and share it with \(employee)."))
        }
        if isDraft { return WhoIsNext(who: "the observer", text: String(localized: "The observer shares it next.")) }
        return WhoIsNext(who: employee, text: String(localized: "Shared. \(employee) may answer it."))
    }

    public static func cardArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func saveArgs(_ id: String, observed: String, working: String, improve: String, matters: String) -> JSONValue {
        func text(_ value: String) -> JSONValue {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? .null : .string(trimmed)
        }
        return .object(["p_id": .string(id), "p_fields": .object(["feedback": .object([
            "observed": text(observed), "working": text(working), "improve": text(improve), "matters": text(matters)])])])
    }

    /// Elevate shares a visit only when something was recorded: what was observed, evidence, or an answer on the form.
    public func shareProblem(observed: String) -> String? {
        observed.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 && evidence == 0 && answered.isEmpty
            ? String(localized: "There is nothing to share yet. Write what was observed.") : nil
    }
}
