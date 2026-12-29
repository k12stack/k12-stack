import Foundation

// IT tickets, read and worked on the phone the way the Technology Stack's own ticket screen does it (app/pages/it.js).
// Who may see, work, resolve, assign or use supplies is the server's call (my_it_tickets, it_ticket_card,
// update_it_ticket, start_it_timer, stop_it_timer, log_it_time, use_it_supply, Technology 0253). The app only shows
// what the server sends and offers what the server says this person may do.

public struct ITTicket: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var title: String
    public var detail: String
    public var room: String
    public var category: String
    public var priority: String
    public var status: String
    public var requester: String
    public var note: String
    public var resolution: String
    public var dueAt: Date?
    public var resolvedAt: Date?
    /// Met, Missed, On track, At risk, Breached, Paused (while it waits on the person who sent it, 0826) or Not tracked (it_ticket_sla).
    public var sla: String
    public var campus: Campus?
    public var device: String?
    public var assignee: String?
    public var assignedTo: String?
    public var mine: Bool

    public init(id: String, title: String, detail: String = "", room: String = "", category: String = "",
                priority: String = "Medium", status: String = "New", requester: String = "", note: String = "",
                resolution: String = "", dueAt: Date? = nil, resolvedAt: Date? = nil, sla: String = "",
                campus: Campus? = nil, device: String? = nil, assignee: String? = nil, assignedTo: String? = nil,
                mine: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.room = room
        self.category = category
        self.priority = priority
        self.status = status
        self.requester = requester
        self.note = note
        self.resolution = resolution
        self.dueAt = dueAt
        self.resolvedAt = resolvedAt
        self.sla = sla
        self.campus = campus
        self.device = device
        self.assignee = assignee
        self.assignedTo = assignedTo
        self.mine = mine
    }

    public init?(json: JSONValue) {
        guard let id = json["id"]?.text, !id.isEmpty else { return nil }
        self.id = id
        title = json["title"]?.string ?? id
        detail = json["detail"]?.string ?? ""
        room = json["room"]?.string ?? ""
        category = json["category"]?.string ?? ""
        priority = json["priority"]?.string ?? ""
        status = json["status"]?.string ?? ""
        requester = json["requester"]?.string ?? ""
        note = json["note"]?.string ?? ""
        resolution = json["resolution"]?.string ?? ""
        dueAt = WorkOrder.date(json["due_at"])
        resolvedAt = WorkOrder.date(json["resolved_at"])
        sla = json["sla"]?.string ?? ""
        campus = Campus(json: json["campus"])
        let device = json["device"]
        self.device = device?["name"]?.string ?? device?["key"]?.string
        assignee = json["assignee"]?.string
        assignedTo = json["assigned_to"]?.string
        mine = json["mine"]?.bool ?? false
    }

    public var isDone: Bool { status == "Resolved" || status == "Closed" }

    /// Past due, due soon (within 24 hours) or on track by its due time, for the colored edge of its row (Thomas,
    /// Dec 22). None once it is resolved, or with no due time.
    public func dueStatus(now: Date = Date()) -> DueStatus? {
        isDone || isPaused ? nil : DueStatus.of(deadline: dueAt, now: now)
    }
    public var isPaused: Bool { sla == "Paused" }
    public var isStarted: Bool { status == "In progress" }
    public var isWaiting: Bool { status.hasPrefix("Waiting on") }

    /// Where it is, in words: campus, then room.
    public var place: String {
        [campus?.name, room.isEmpty ? nil : room].compactMap { $0 }.joined(separator: ", ")
    }

    /// When it is due, as a person would say it. The clock runs in support hours until the ticket is fixed.
    public var deadline: String {
        switch sla {
        case "Breached": return "Past due"
        case "At risk": return "Due soon"
        case "On track": return "On track"
        case "Met": return "Fixed on time"
        case "Missed": return "Fixed late"
        case "Paused": return "Paused until they answer"
        default: return ""
        }
    }

    /// "bad", "warn" or "ok", the same tones the cards use.
    public var tone: String {
        if isDone { return "ok" }
        if sla == "Breached" || priority == "Critical" { return "bad" }
        if sla == "At risk" || priority == "High" { return "warn" }
        return "ok"
    }
}

/// The person's tickets (my_it_tickets).
public struct ITTicketList: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var mayAssign: Bool
    /// Assigned to me: open ones first by due time, then the ones resolved this week.
    public var mine: [ITTicket]
    /// Open and nobody has them yet. Only someone who may assign gets these.
    public var waiting: [ITTicket]

    public init(allowed: Bool, reason: String? = nil, mayAssign: Bool = false, mine: [ITTicket] = [], waiting: [ITTicket] = []) {
        self.allowed = allowed
        self.reason = reason
        self.mayAssign = mayAssign
        self.mine = mine
        self.waiting = waiting
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        mayAssign = json["may_assign"]?.bool ?? false
        mine = (json["mine"]?.array ?? []).compactMap(ITTicket.init(json:))
        waiting = (json["waiting"]?.array ?? []).compactMap(ITTicket.init(json:))
    }

    public var open: [ITTicket] { mine.filter { !$0.isDone } }
    public var finished: [ITTicket] { mine.filter(\.isDone) }
    public var next: ITTicket? { open.first }
}

/// The department's tickets a page at a time, searched and counted on the server (it_tickets_page, 0786).
public struct ITTicketPage: Sendable, Equatable {
    public struct Campus: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
    }

    public var allowed: Bool
    public var reason: String?
    public var total: Int
    public var open: Int
    public var rows: [ITTicket]
    public var campuses: [Campus]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        total = Int(json["total"]?.number ?? 0)
        open = Int(json["open"]?.number ?? 0)
        rows = (json["rows"]?.array ?? []).compactMap(ITTicket.init(json:))
        campuses = (json["campuses"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Campus(id: id, name: TechnologyScreens.plain(row["name"]?.string ?? id))
        }
    }
}

/// The website's ticket lists, campus and search, as it_tickets_page takes them.
public struct ITTicketFilter: Sendable, Equatable {
    public var show = "Open"
    public var campus = ""
    public var search = ""
    public var page = 0

    public init() {}

    public static let lists = ["Open", "Not dispatched", "Past due", "Mine", "Resolved", "All"]
    public static let pageSize = 50

    public var args: JSONValue {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_show": .string(show), "p_campus": campus.isEmpty ? .null : .string(campus),
                        "p_q": words.isEmpty ? .null : .string(words), "p_limit": .number(Double(Self.pageSize)),
                        "p_offset": .number(Double(page * Self.pageSize))])
    }

    /// A key that changes whenever the list must be read again.
    public var key: String { [show, campus, search, String(page)].joined(separator: "|") }

    public func pages(_ total: Int) -> Int { max(1, Int((Double(total) / Double(Self.pageSize)).rounded(.up))) }
}

/// What happens next on a ticket and whose move it is, as the server says it.
public struct WhoIsNext: Sendable, Equatable {
    public var who: String
    public var mine: Bool
    public var text: String

    public init(who: String = "", mine: Bool = false, text: String = "") {
        self.who = who
        self.mine = mine
        self.text = text
    }

    init?(json: JSONValue?) {
        guard let json, let text = json["text"]?.string, !text.isEmpty else { return nil }
        who = json["who"]?.string ?? ""
        mine = json["mine"]?.bool ?? false
        self.text = text
    }
}

/// Time logged on a ticket.
public struct TimeEntry: Sendable, Equatable, Identifiable, Hashable {
    public var who: String
    public var mine: Bool
    public var startedAt: Date?
    public var minutes: Double?
    public var running: Bool
    public var note: String
    public var id: String { "\(who)|\(startedAt?.timeIntervalSince1970 ?? 0)" }
}

/// A supply taken from stock for a ticket.
public struct UsedSupply: Sendable, Equatable, Identifiable, Hashable {
    public var name: String
    public var quantity: Double
    public var cost: Double
    public var who: String
    public var at: Date?
    public var id: String { "\(name)|\(at?.timeIntervalSince1970 ?? 0)|\(quantity)" }
}

/// One ticket with what a technician needs at the job and a dispatcher needs to assign it (it_ticket_card).
public struct ITTicketCard: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var ticket: ITTicket?
    public var next: WhoIsNext?
    public var minutes: Double
    public var laborCost: Double
    public var supplyCost: Double
    public var time: [TimeEntry]
    public var timerRunning: Bool
    public var supplies: [UsedSupply]
    public var stock: [StockItem]
    /// The statuses update_it_ticket takes from this person.
    public var statuses: [String]
    public var priorities: [String]
    public var mayWork: Bool
    public var mayClose: Bool
    public var mayAssign: Bool
    public var mayUseSupplies: Bool
    /// A technician who may not assign can still take an unassigned ticket themselves.
    public var mayTake: Bool
    /// The person's own id, sent only when they may work tickets, for taking one themselves.
    public var myID: String?
    public var team: [TeamMember]
    /// The stack's recommended technician (recommend_assignee), with its reasons, when nobody has it yet.
    public var recommendation: CheckCard?
    public var recommendedPerson: String?
    /// What the person who sent it and IT said to each other (0358), and whether this person may add to it.
    public var replies: [StaffHelp.Reply]
    public var mayReply: Bool
    public var sentByMe: Bool
    /// The loaner on it (0825), in the server's own words, for the people who work tickets; nil when they may do nothing with one.
    public var loanerWords: String?
    public var loanerLate: Bool
    /// Said when a rule gave it to whoever has it (0827).
    public var ruleWords: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        ticket = allowed ? ITTicket(json: json) : nil
        next = WhoIsNext(json: json["next"])
        let cost = json["cost"]
        minutes = cost?["minutes"]?.number ?? 0
        laborCost = cost?["labor"]?.number ?? 0
        supplyCost = cost?["supplies"]?.number ?? 0
        time = (json["time"]?.array ?? []).map { row in
            TimeEntry(who: row["who"]?.string ?? "", mine: row["mine"]?.bool ?? false,
                      startedAt: WorkOrder.date(row["started_at"]), minutes: row["minutes"]?.number,
                      running: row["running"]?.bool ?? false, note: row["note"]?.string ?? "")
        }
        timerRunning = json["timer_running"]?.bool ?? false
        supplies = (json["supplies"]?.array ?? []).map { row in
            UsedSupply(name: row["name"]?.string ?? "", quantity: row["qty"]?.number ?? 0, cost: row["cost"]?.number ?? 0,
                       who: row["who"]?.string ?? "", at: WorkOrder.date(row["at"]))
        }
        stock = (json["stock"]?.array ?? []).compactMap { row in
            guard let key = row["item"]?.text else { return nil }
            return StockItem(key: key, name: row["name"]?.string ?? key, onHand: row["on_hand"]?.number ?? 0)
        }
        statuses = (json["statuses"]?.array ?? []).compactMap(\.string)
        priorities = (json["priorities"]?.array ?? []).compactMap(\.string)
        mayWork = json["may_work"]?.bool ?? false
        mayClose = json["may_close"]?.bool ?? false
        mayAssign = json["may_assign"]?.bool ?? false
        mayUseSupplies = json["may_use_supplies"]?.bool ?? false
        mayTake = json["may_take"]?.bool ?? false
        myID = json["my_id"]?.string
        team = TeamMember.list(json["team"])
        replies = StaffHelp.Reply.list(json["replies"])
        mayReply = json["may_reply"]?.bool ?? false
        sentByMe = json["sent_by_me"]?.bool ?? false
        ruleWords = json["rule"]?.string
        let loaner: JSONValue? = json["loaner"]
        loanerLate = loaner?["late"]?.bool ?? false
        if let words = loaner?["words"]?.string {
            loanerWords = words
        } else {
            loanerWords = loaner?["may_hand"]?.bool == true ? "None handed out" : nil
        }
        if let rec = json["recommendation"], !rec.isNull, let verdict = rec["verdict"]?.string {
            let reasons: [CheckReason] = (rec["reasons"]?.array ?? []).map { row in
                CheckReason(name: "", ok: row["ok"]?.bool, text: row["text"]?.string ?? "")
            }
            recommendation = CheckCard(title: "Who should take it?", lines: [], verdict: verdict,
                                       tone: rec["tone"]?.string ?? "ok", summary: rec["summary"]?.string ?? "", reasons: reasons)
            recommendedPerson = rec["person"]?.string
        } else {
            recommendation = nil
            recommendedPerson = nil
        }
    }

    /// The job's cost so far, labor and supplies, in dollars.
    public var jobCost: Double { laborCost + supplyCost }

    /// Statuses the person can move it to by hand. Resolved goes through the closing card, so it has its own button.
    public var otherStatuses: [String] {
        statuses.filter { $0 != ticket?.status && $0 != "Resolved" }
    }
}

/// The arguments for the stack's own functions. The server checks each one again.
public enum ITTicketArgs {
    public static func card(_ id: String) -> JSONValue {
        .object(["p_id": .string(id)])
    }

    public static func status(_ id: String, _ status: String, note: String? = nil) -> JSONValue {
        var args: [String: JSONValue] = ["p_id": .string(id), "p_status": .string(status)]
        if let note = clean(note) { args["p_note"] = .string(note) }
        return .object(args)
    }

    public static func note(_ id: String, _ note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": .string(note)])
    }

    /// Resolving it. The note says what fixed it, which update_it_ticket requires.
    public static func resolve(_ id: String, note: String) -> JSONValue {
        status(id, "Resolved", note: note)
    }

    public static func priority(_ id: String, _ level: String) -> JSONValue {
        .object(["p_id": .string(id), "p_priority": .string(level)])
    }

    public static func assign(_ id: String, to person: String) -> JSONValue {
        .object(["p_id": .string(id), "p_assign_to": .string(person)])
    }

    public static func timer(_ id: String) -> JSONValue {
        .object(["p_ticket": .string(id)])
    }

    public static func stopTimer(_ id: String, note: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_ticket": .string(id)]
        if let note = clean(note) { args["p_note"] = .string(note) }
        return .object(args)
    }

    public static func logTime(_ id: String, minutes: Int, note: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_ticket": .string(id), "p_minutes": .number(Double(minutes))]
        if let note = clean(note) { args["p_note"] = .string(note) }
        return .object(args)
    }

    public static func useSupply(_ id: String, item: String, quantity: Double) -> JSONValue {
        .object(["p_ticket": .string(id), "p_item_key": .string(item), "p_qty": .number(quantity)])
    }

    static func clean(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// Resolving a ticket goes through the same decision card as every other to-do: the checks on what was done, a
/// recommendation, and Resolve it, Wait or Not yet. Built when the person asks to resolve, so it holds still.
public enum ResolveReview {
    public static func card(for ticket: ITTicket, card: ITTicketCard, note: String) -> CheckCard {
        var reasons: [CheckReason] = []
        if ticket.isStarted || ticket.isWaiting || card.minutes > 0 {
            reasons.append(CheckReason(name: "Worked", ok: true,
                                       text: card.minutes > 0 ? "\(Int(card.minutes)) minutes are logged." : "It is marked \(ticket.status)."))
        } else {
            reasons.append(CheckReason(name: "Worked", ok: nil, text: "No time is logged.",
                                       fix: "Log your minutes first, so the job cost is right."))
        }
        if card.timerRunning {
            reasons.append(CheckReason(name: "Timer", ok: nil, text: "Your timer is still running. Resolving stops it.",
                                       fix: "That's fine if you're done."))
        }
        if let problem = CloseOutStep.completeProblem(note: note) {
            reasons.append(CheckReason(name: "Your note", ok: false,
                                       text: problem.replacingOccurrences(of: "close it", with: "resolve it"),
                                       fix: "Say what fixed it under Say what fixed it."))
        } else {
            reasons.append(CheckReason(name: "Your note", ok: true, text: "It says what fixed it."))
        }
        if card.supplies.isEmpty {
            reasons.append(CheckReason(name: "Supplies", ok: nil, text: "No supplies are recorded.",
                                       fix: "If you used any, take them first so the stock count stays right."))
        } else {
            reasons.append(CheckReason(name: "Supplies", ok: true,
                                       text: card.supplies.count == 1 ? "1 supply is counted against this ticket." : "\(card.supplies.count) supplies are counted against this ticket."))
        }
        if !ticket.deadline.isEmpty {
            reasons.append(CheckReason(name: "Deadline", ok: (ticket.sla == "Breached" || ticket.sla == "At risk") ? nil : true,
                                       text: ticket.deadline + "."))
        }
        let stops = reasons.filter { $0.ok == false }.count
        let looks = reasons.filter { $0.ok == nil }.count
        let tone = stops > 0 ? "bad" : (looks > 0 ? "warn" : "ok")
        let summary = stops > 0 ? "\(stops) of \(reasons.count) checks stopped."
            : (looks > 0 ? "\(looks) of \(reasons.count) checks need a look." : "All \(reasons.count) checks passed.")
        var lines = [CheckLine(label: "Ticket", value: ticket.id)]
        if !ticket.place.isEmpty { lines.append(CheckLine(label: "Where", value: ticket.place)) }
        if !ticket.requester.isEmpty { lines.append(CheckLine(label: "Asked by", value: ticket.requester)) }
        return CheckCard(title: "Resolve \(ticket.id)?", lines: lines,
                         verdict: stops > 0 ? "Not ready to resolve" : "Ready to resolve", tone: tone, summary: summary, reasons: reasons)
    }

    public static func decision(for ticket: ITTicket, card: ITTicketCard, note: String) -> Decision {
        let noteReady = CloseOutStep.completeProblem(note: note) == nil
        var options: [Decision.Option] = []
        if noteReady, card.mayClose {
            options.append(Decision.Option(choice: .approve, label: "Resolve it",
                                           effect: "Marks it Resolved with your note and stops your timer. The requester sees what fixed it.",
                                           call: .update_it_ticket))
        }
        if card.mayWork, ticket.status != "Waiting on parts" {
            options.append(Decision.Option(choice: .hold, label: "Waiting on parts",
                                           effect: "Keeps it open as Waiting on parts, with your note.", call: .update_it_ticket))
        }
        options.append(Decision.Option(choice: .decline, label: "Not yet", effect: "Keeps working. Nothing changes.", call: nil))
        let why: String? = !card.mayClose ? "Resolving needs \"Resolve and close tickets\". Your note can still be saved."
            : (noteReady ? nil : "Say what fixed it, then resolve it.")
        return Decision(options: options, recommended: noteReady && card.mayClose ? .approve : .decline, note: why)
    }
}
