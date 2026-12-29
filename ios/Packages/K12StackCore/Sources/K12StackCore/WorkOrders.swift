import Foundation

// Work orders, read and changed on the phone the way the Work Orders stack's own screens do it. Who may see,
// start, close, assign or issue parts is the server's call (my_work_orders, work_order_card, update_work_order,
// issue_part). The app only shows what the server sends and offers what the server says this person may do.

/// A campus or building, with where it is when the district recorded it.
public struct Campus: Sendable, Equatable, Hashable {
    public var key: String
    public var name: String
    public var latitude: Double?
    public var longitude: Double?
    /// The street address the district recorded (0233), shown wherever the app names the campus.
    public var address: String?

    public init(key: String, name: String, latitude: Double? = nil, longitude: Double? = nil, address: String? = nil) {
        self.key = key
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.address = Campus.tidy(address)
    }

    init?(json: JSONValue?) {
        guard let json, !json.isNull, let key = json["key"]?.text else { return nil }
        self.key = key
        name = json["name"]?.string ?? key
        latitude = json["lat"]?.number
        longitude = json["lng"]?.number
        address = Campus.tidy(json["address"]?.string)
    }

    static func tidy(_ text: String?) -> String? {
        let words = (text ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return words.isEmpty ? nil : words
    }

    /// True when the district recorded the campus's place on the map.
    public var hasMapPoint: Bool {
        guard let latitude, let longitude else { return false }
        return (-90...90).contains(latitude) && (-180...180).contains(longitude) && !(latitude == 0 && longitude == 0)
    }

    /// Apple Maps driving directions: to the map point when there is one, otherwise to the street address.
    public var mapsURL: URL? {
        var parts = URLComponents(string: "https://maps.apple.com/")
        if hasMapPoint, let latitude, let longitude {
            parts?.queryItems = [URLQueryItem(name: "daddr", value: "\(latitude),\(longitude)"),
                                 URLQueryItem(name: "q", value: name), URLQueryItem(name: "dirflg", value: "d")]
        } else if let address {
            parts?.queryItems = [URLQueryItem(name: "daddr", value: address), URLQueryItem(name: "dirflg", value: "d")]
        } else {
            return nil
        }
        return parts?.url
    }

    /// True when the phone can give directions to it.
    public var canGiveDirections: Bool { hasMapPoint || address != nil }
}

public struct WorkOrder: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var title: String
    public var detail: String
    public var room: String
    public var priority: String
    public var status: String
    public var kind: String
    public var category: String
    public var note: String
    public var dueAt: Date?
    public var completedAt: Date?
    /// Met, Missed, On track, At risk, Breached or Not tracked (work_order_sla).
    public var sla: String
    public var hoursLeft: Double?
    public var campus: Campus?
    public var assetName: String?
    public var assignee: String?
    public var assignedTo: String?
    public var mine: Bool
    public var mayUpdate: Bool
    public var mayAssign: Bool
    /// The others on the job, not the person who leads it (0828), and whether this person leads it.
    public var crew: [String] = []
    public var leads = true

    public init(id: String, title: String, detail: String = "", room: String = "", priority: String = "Medium",
                status: String = "Open", kind: String = "Corrective", category: String = "", note: String = "",
                dueAt: Date? = nil, completedAt: Date? = nil, sla: String = "", hoursLeft: Double? = nil,
                campus: Campus? = nil, assetName: String? = nil, assignee: String? = nil, assignedTo: String? = nil,
                mine: Bool = false, mayUpdate: Bool = false, mayAssign: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.room = room
        self.priority = priority
        self.status = status
        self.kind = kind
        self.category = category
        self.note = note
        self.dueAt = dueAt
        self.completedAt = completedAt
        self.sla = sla
        self.hoursLeft = hoursLeft
        self.campus = campus
        self.assetName = assetName
        self.assignee = assignee
        self.assignedTo = assignedTo
        self.mine = mine
        self.mayUpdate = mayUpdate
        self.mayAssign = mayAssign
    }

    public init?(json: JSONValue) {
        guard let id = json["id"]?.text, !id.isEmpty else { return nil }
        self.id = id
        title = json["title"]?.string ?? id
        detail = json["detail"]?.string ?? ""
        room = json["room"]?.string ?? ""
        priority = json["priority"]?.string ?? ""
        status = json["status"]?.string ?? ""
        kind = json["kind"]?.string ?? ""
        category = json["category"]?.string ?? ""
        note = json["note"]?.string ?? ""
        dueAt = WorkOrder.date(json["due_at"])
        completedAt = WorkOrder.date(json["completed_at"])
        sla = json["sla"]?.string ?? ""
        hoursLeft = json["hours_left"]?.number
        campus = Campus(json: json["campus"])
        let asset = json["asset"]
        assetName = asset?["name"]?.string ?? asset?["key"]?.string
        assignee = json["assignee"]?.string
        assignedTo = json["assigned_to"]?.string
        mine = json["mine"]?.bool ?? false
        mayUpdate = json["may_update"]?.bool ?? false
        mayAssign = json["may_assign"]?.bool ?? false
        crew = (json["crew"]?.array ?? []).compactMap(\.string)
        leads = json["lead"]?.bool ?? mine
    }

    /// Who else is on it, in a line; nil when nobody is.
    public var crewWords: String? { crew.isEmpty ? nil : crew.joined(separator: ", ") }

    public var isDone: Bool { status == "Completed" }

    /// Past due, due soon (within 24 hours) or on track by its due time, for the colored edge of its row (Thomas,
    /// Dec 22). None once it is done, or with no due time.
    public func dueStatus(now: Date = Date()) -> DueStatus? {
        isDone ? nil : DueStatus.of(deadline: dueAt, now: now)
    }
    public var isStarted: Bool { status == "In progress" }
    public var isOnHold: Bool { status == "On hold" }

    /// Where it is, in words: campus, then room.
    public var place: String {
        // The server's rooms already read as places ("Room 118", "Gym"), so they are used as they are.
        [campus?.name, room.isEmpty ? nil : room].compactMap { $0 }.joined(separator: ", ")
    }

    /// The response deadline, as a person would say it.
    public var deadline: String {
        switch sla {
        case "Breached": return "Past its response deadline"
        case "At risk": return "Response deadline soon"
        case "On track": return "On track"
        case "Met": return "Finished on time"
        case "Missed": return "Finished late"
        default: return ""
        }
    }

    /// "bad", "warn" or "ok", the same tones the cards use.
    public var tone: String {
        if isDone { return "ok" }
        if sla == "Breached" || priority == "Emergency" { return "bad" }
        if sla == "At risk" || priority == "High" { return "warn" }
        return "ok"
    }

    static func date(_ value: JSONValue?) -> Date? {
        guard let text = value?.string, !text.isEmpty else { return nil }
        let full = ISO8601DateFormatter()
        full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = full.date(from: text) { return date }
        full.formatOptions = [.withInternetDateTime]
        if let date = full.date(from: text) { return date }
        // Postgres sends "2026-12-15T09:30:00.123456+00:00", with more fraction digits than the formatter takes.
        if let dot = text.firstIndex(of: "."), let end = text[dot...].firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
            return date(.string(String(text[..<dot]) + String(text[end...])))
        }
        return nil
    }
}

/// Someone on the maintenance team, for assigning.
public struct TeamMember: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var title: String
    public var open: Int

    public init(id: String, name: String, title: String = "", open: Int = 0) {
        self.id = id
        self.name = name
        self.title = title
        self.open = open
    }

    static func list(_ value: JSONValue?) -> [TeamMember] {
        (value?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return TeamMember(id: id, name: row["name"]?.string ?? "", title: row["title"]?.string ?? "",
                              open: Int(row["open"]?.number ?? 0))
        }
    }
}

/// The person's work orders (my_work_orders).
public struct WorkOrderList: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var mayAssign: Bool
    /// Assigned to me: open ones first by due time, then the ones finished this week.
    public var mine: [WorkOrder]
    /// Open and nobody has them yet. Only a Facilities manager gets these.
    public var waiting: [WorkOrder]
    /// How many there are in all: the server sends the hundred due first (0360).
    public var waitingTotal: Int
    public var team: [TeamMember]

    public init(allowed: Bool, reason: String? = nil, mayAssign: Bool = false, mine: [WorkOrder] = [],
                waiting: [WorkOrder] = [], team: [TeamMember] = []) {
        self.allowed = allowed
        self.reason = reason
        self.mayAssign = mayAssign
        self.mine = mine
        self.waiting = waiting
        waitingTotal = waiting.count
        self.team = team
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        mayAssign = json["may_assign"]?.bool ?? false
        mine = (json["mine"]?.array ?? []).compactMap(WorkOrder.init(json:))
        let shown = (json["waiting"]?.array ?? []).compactMap(WorkOrder.init(json:))
        waiting = shown
        waitingTotal = max(shown.count, Int(json["waiting_total"]?.number ?? 0))
        team = TeamMember.list(json["team"])
    }

    public var open: [WorkOrder] { mine.filter { !$0.isDone } }
    public var finished: [WorkOrder] { mine.filter(\.isDone) }

    /// The one to do next: the server already orders them by due time.
    public var next: WorkOrder? { open.first }

    /// What may be said aloud. Work order titles name rooms and equipment, never students, so the next one is read.
    public var spoken: String {
        guard allowed else { return reason ?? "Work orders are not open to you." }
        let count = open.count
        var parts: [String] = []
        switch count {
        case 0: parts.append("You have no open work orders.")
        case 1: parts.append("You have one open work order.")
        default: parts.append("You have \(count) open work orders.")
        }
        if let next {
            var line = "Next is \(next.id), \(next.title)"
            if !next.place.isEmpty { line += ", at \(next.place)" }
            parts.append(line + ".")
            if !next.deadline.isEmpty, next.sla == "Breached" || next.sla == "At risk" { parts.append(next.deadline + ".") }
        }
        if mayAssign, !waiting.isEmpty {
            parts.append(waitingTotal == 1 ? "One new work order needs someone." : "\(waitingTotal) new work orders need someone.")
        }
        return parts.joined(separator: " ")
    }
}

/// A part used on a work order.
public struct UsedPart: Sendable, Equatable, Identifiable, Hashable {
    public var item: String
    public var name: String
    public var quantity: Double
    public var at: Date?
    public var id: String { "\(item)|\(at?.timeIntervalSince1970 ?? 0)|\(quantity)" }
}

/// A part in the warehouse that can be issued to the work order.
public struct StockItem: Sendable, Equatable, Identifiable, Hashable {
    public var key: String
    public var name: String
    public var onHand: Double
    public var id: String { key }

    public init(key: String, name: String, onHand: Double) {
        self.key = key
        self.name = name
        self.onHand = onHand
    }
}

/// One work order with what the technician needs at the job (work_order_card).
public struct WorkOrderCard: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var order: WorkOrder?
    public var parts: [UsedPart]
    public var stock: [StockItem]
    public var mayIssueParts: Bool
    public var team: [TeamMember]
    /// The steps it opened with, and who answered each (0820). Nil when it came with none.
    public var checklist: WorkOrderChecklist?
    /// The procedures that can put their steps on it.
    public var procedures: [ProcedureChoice]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        checklist = WorkOrderChecklist(json: json["checklist"])
        procedures = (json["procedures"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            return ProcedureChoice(id: id, title: row["title"]?.string ?? "Procedure")
        }
        order = allowed ? WorkOrder(json: json) : nil
        parts = (json["parts"]?.array ?? []).compactMap { row in
            guard let item = row["item"]?.text else { return nil }
            return UsedPart(item: item, name: row["name"]?.string ?? item, quantity: row["qty"]?.number ?? 0,
                            at: WorkOrder.date(row["at"]))
        }
        stock = (json["stock"]?.array ?? []).compactMap { row in
            guard let key = row["item"]?.text else { return nil }
            return StockItem(key: key, name: row["name"]?.string ?? key, onHand: row["on_hand"]?.number ?? 0)
        }
        mayIssueParts = json["may_issue_parts"]?.bool ?? false
        team = TeamMember.list(json["team"])
    }
}

/// A procedure whose steps can go on a work order.
public struct ProcedureChoice: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var title: String
}

/// The steps of one work order, as they were when it opened (0820).
public struct WorkOrderChecklist: Sendable, Equatable {
    public struct Step: Sendable, Equatable, Identifiable {
        public var number: Int
        public var words: String
        /// "Done", "Does not apply", or nil while nobody has answered it.
        public var state: String?
        public var by: String?
        public var id: Int { number }
        public var isDone: Bool { state == "Done" }
        public var isSkipped: Bool { state == "Does not apply" }
    }

    public var title: String
    public var safety: [String]
    public var steps: [Step]
    public var mayAnswer: Bool

    init?(json: JSONValue?) {
        guard let json, let rows = json["steps"]?.array, !rows.isEmpty else { return nil }
        title = json["title"]?.string ?? "Steps"
        safety = (json["safety"]?.array ?? []).compactMap { $0.string }
        mayAnswer = json["may_answer"]?.bool ?? false
        steps = rows.enumerated().map { index, row in
            Step(number: Int(row["n"]?.number ?? Double(index + 1)), words: row["text"]?.string ?? "", state: row["state"]?.string, by: row["by"]?.string)
        }
    }

    public var left: Int { steps.filter { $0.state == nil }.count }

    /// "2 of 5 steps left", or "Every step is answered".
    public var leftWords: String {
        left == 0 ? "Every step is answered" : "\(left) of \(steps.count) steps left"
    }
}

/// The arguments for the stack's own functions. The server checks each one again.
public enum WorkOrderArgs {
    /// One step answered. The time goes with it, so a step marked with no signal keeps when it was done.
    public static func step(_ id: String, _ number: Int, state: String, at: Date = Date()) -> JSONValue {
        .object(["p_id": .string(id), "p_step": .number(Double(number)), "p_state": .string(state),
                 "p_at": .string(ISO8601DateFormatter().string(from: at))])
    }

    public static func putSteps(_ id: String, procedure: String) -> JSONValue {
        .object(["p_id": .string(id), "p_procedure": .string(procedure)])
    }

    public static func card(_ id: String) -> JSONValue {
        .object(["p_id": .string(id)])
    }

    public static func start(_ id: String) -> JSONValue {
        .object(["p_id": .string(id), "p_status": .string("In progress")])
    }

    public static func hold(_ id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_status": .string("On hold"), "p_note": .string(note)])
    }

    public static func note(_ id: String, _ note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": .string(note)])
    }

    /// Closing it. The note says what was done, so the next person to read it knows.
    public static func complete(_ id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_status": .string("Completed"), "p_note": .string(note)])
    }

    public static func assign(_ id: String, to person: String) -> JSONValue {
        .object(["p_id": .string(id), "p_assign_to": .string(person)])
    }

    public static func issuePart(_ id: String, item: String, quantity: Double) -> JSONValue {
        .object(["p_work_order": .string(id), "p_item_key": .string(item), "p_qty": .number(quantity)])
    }
}

/// The walk-through from "on my way" to "closed". Each step names what the phone can help with; the server
/// still decides whether the person may take it.
public enum CloseOutStep: String, CaseIterable, Sendable, Identifiable {
    case getThere
    case start
    case troubleshoot
    case parts
    case note
    case complete

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .getThere: return "Get there"
        case .start: return "Start the work"
        case .troubleshoot: return "Find the cause"
        case .parts: return "Use parts"
        case .note: return "Say what you did"
        case .complete: return "Close it"
        }
    }

    public var help: String {
        switch self {
        case .getThere: return "Directions to the campus open in Maps."
        case .start: return "Marks it In progress, so the requester can see someone is on it."
        case .troubleshoot: return "Ideas to check first, written on this phone. They are only ideas: you decide."
        case .parts: return "Take parts from the warehouse. Each one is counted against this work order."
        case .note: return "Type or dictate what you found and what you fixed."
        case .complete: return "Closes the work order with your note. You see it once more before it closes."
        }
    }

    /// Which steps are done for this work order and note, and which one is next.
    public static func progress(for order: WorkOrder, partsUsed: Int, note: String) -> (done: Set<CloseOutStep>, next: CloseOutStep?) {
        var done: Set<CloseOutStep> = []
        let hasNote = !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if order.isDone { return (Set(allCases), nil) }
        if order.isStarted || order.isOnHold { done.formUnion([.getThere, .start]) }
        if partsUsed > 0 { done.formUnion([.getThere, .start, .troubleshoot, .parts]) }
        if hasNote { done.insert(.note) }
        let next = allCases.first { !done.contains($0) && $0 != .troubleshoot && $0 != .parts }
        return (done, next)
    }

    /// What closing needs before it is sent: a note the next person can read.
    public static func completeProblem(note: String) -> String? {
        let words = note.split(whereSeparator: { $0.isWhitespace }).count
        if words == 0 { return "Say what you did before you close it." }
        if words < 3 { return "Say a little more about what you did, so the next person knows." }
        return nil
    }
}

/// Closing a work order is walked through the same decision card as every other to-do: the checks on what was done,
/// a recommendation, and Close it, Put on hold or Not yet. Built when the person asks to close, so the card holds
/// still while they read it.
public enum CloseOutReview {
    public static func card(for order: WorkOrder, partsUsed: Int, note: String) -> CheckCard {
        var reasons: [CheckReason] = []
        if order.isStarted || order.isOnHold {
            reasons.append(CheckReason(name: "Started", ok: true, text: "It is marked \(order.status), so the requester can see someone is on it."))
        } else {
            reasons.append(CheckReason(name: "Started", ok: nil, text: "It was never marked In progress.",
                                       fix: "Closing it now is fine if the work is done."))
        }
        if let problem = CloseOutStep.completeProblem(note: note) {
            reasons.append(CheckReason(name: "Your note", ok: false, text: problem, fix: "Type or dictate it under Say what you did."))
        } else {
            reasons.append(CheckReason(name: "Your note", ok: true, text: "It says what you found and what you did."))
        }
        if partsUsed > 0 {
            reasons.append(CheckReason(name: "Parts", ok: true,
                                       text: partsUsed == 1 ? "1 part is counted against this work order." : "\(partsUsed) parts are counted against this work order."))
        } else {
            reasons.append(CheckReason(name: "Parts", ok: nil, text: "No parts are recorded.",
                                       fix: "If you used any, take them first so the warehouse count stays right."))
        }
        if order.deadline.isEmpty {
            reasons.append(CheckReason(name: "Deadline", ok: true, text: "No response deadline applies."))
        } else {
            reasons.append(CheckReason(name: "Deadline", ok: (order.sla == "Breached" || order.sla == "At risk") ? nil : true, text: order.deadline + "."))
        }
        let stops = reasons.filter { $0.ok == false }.count
        let looks = reasons.filter { $0.ok == nil }.count
        let tone = stops > 0 ? "bad" : (looks > 0 ? "warn" : "ok")
        let summary = stops > 0 ? "\(stops) of \(reasons.count) checks stopped."
            : (looks > 0 ? "\(looks) of \(reasons.count) checks need a look." : "All \(reasons.count) checks passed.")
        var lines = [CheckLine(label: "Work order", value: order.id)]
        if !order.place.isEmpty { lines.append(CheckLine(label: "Where", value: order.place)) }
        return CheckCard(title: "Close \(order.id)?", lines: lines,
                         verdict: stops > 0 ? "Not ready to close" : "Ready to close", tone: tone, summary: summary, reasons: reasons)
    }

    public static func decision(for order: WorkOrder, partsUsed: Int, note: String) -> Decision {
        let noteReady = CloseOutStep.completeProblem(note: note) == nil
        var options: [Decision.Option] = []
        if noteReady {
            options.append(Decision.Option(choice: .approve, label: "Close it",
                                           effect: "Closes the work order with your note. The requester sees it is done.", call: .update_work_order))
        }
        if !order.isOnHold {
            options.append(Decision.Option(choice: .hold, label: "Hold",
                                           effect: "Puts it on hold with your note, for a part or a return visit.", call: .update_work_order))
        }
        options.append(Decision.Option(choice: .decline, label: "Not yet", effect: "Keeps working. Nothing changes.", call: nil))
        return Decision(options: options, recommended: noteReady ? .approve : .decline,
                        note: noteReady ? nil : "Say what you did under Say what you did, then close it.")
    }
}
