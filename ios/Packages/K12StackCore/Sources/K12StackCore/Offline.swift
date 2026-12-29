import Foundation

// Working without a signal: a technician in a boiler room or a portable building can still read their work
// orders and record what they did. Two things are kept on the phone, and only while the person is signed in:
//
//   * a copy of the last lists the server sent (who they are, what's waiting on them, their work orders), shown
//     with the time it was read so nobody mistakes it for live;
//   * changes to work orders made while offline, sent in order as soon as the phone is back online.
//
// A job site has the same trouble, so a daily report and a site item may wait too (0460): each carries its own client
// reference, which the server uses to do it once. The report or item is never signed or closed while offline.
// An observer's walkthrough may wait the same way (0833), as a draft only they can see. Sharing it needs a signal.
//
// Of everything else, only work order changes may wait. Starting, holding, noting and closing a work order sets its status and note,
// and marking a step sets its answer (0820), so
// sending the same change twice leaves it the same; a new work order carries its own client reference, which the
// server uses to return the one already made (_open_work_order, 0004). Approvals, money and anything else never
// wait: they need a fresh look at the checks, so they say the phone is offline instead.

/// A change that is waiting for a signal.
public struct PendingChange: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var call: String
    public var args: JSONValue
    public var savedAt: Date

    public init(id: String = UUID().uuidString, call: ServerCall, args: JSONValue, savedAt: Date = Date()) {
        self.id = id
        self.call = call.rawValue
        self.args = args
        // Whole seconds, because the saved copy keeps whole seconds and a change read back must equal itself.
        self.savedAt = Date(timeIntervalSince1970: savedAt.timeIntervalSince1970.rounded(.down))
    }

    public var serverCall: ServerCall? { ServerCall(rawValue: call) }

    /// The work order it is about, when the server already numbered it.
    public var workOrder: String? { args["p_id"]?.text }
}

public enum Outbox {
    /// The most changes kept waiting. Past this the oldest is kept and the new one is refused, so nothing a person
    /// already saved is dropped without a word.
    public static let most = 100

    public static let savedWords = "Saved on this phone. It will send when you're back online."
    public static let notWhileOfflineWords = "You're offline. This needs a signal, because the checks have to be read fresh."

    /// True for the changes that may wait for a signal.
    public static func mayWait(_ call: ServerCall, _ args: JSONValue) -> Bool {
        switch call {
        case .update_work_order:
            guard let id = args["p_id"]?.text, !id.isEmpty else { return false }
            return true
        case .set_work_order_step:
            // Answering the same step the same way twice changes nothing (0820).
            guard let id = args["p_id"]?.text, !id.isEmpty, args["p_step"]?.number != nil else { return false }
            return true
        case .create_work_order:
            // Without its own reference a new work order could be made twice when it is sent again.
            guard let ref = args["p_client_ref"]?.text, !ref.isEmpty,
                  let title = args["p_title"]?.string, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else { return false }
            return true
        case .save_field_report, .save_field_item:
            guard let ref = args["p_client"]?.text, !ref.isEmpty else { return false }
            return true
        case .elevate_walk_save:
            // A walkthrough carries its own mark, and each note in it another, so the server keeps it once (0833)
            guard let ref = args["p_client"]?.text, ref.count >= 8 else { return false }
            return true
        default:
            return false
        }
    }

    /// True when the server was never reached, as opposed to the server saying no.
    public static func isOffline(_ error: Error) -> Bool {
        if case .transport = error as? ServerError { return true }
        return false
    }

    /// Adds a change at the end. Nil when the list is full.
    public static func adding(_ change: PendingChange, to list: [PendingChange]) -> [PendingChange]? {
        guard list.count < most else { return nil }
        return list + [change]
    }

    /// What to say about changes still waiting, or nil when none are.
    public static func waitingWords(_ count: Int) -> String? {
        switch count {
        case 0: return nil
        case 1: return "1 change will send when you're back online."
        default: return "\(count) changes will send when you're back online."
        }
    }

    public static func encoded(_ list: [PendingChange]) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(list)
    }

    public static func decoded(_ data: Data?) -> [PendingChange] {
        guard let data else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return ((try? decoder.decode([PendingChange].self, from: data)) ?? []).filter {
            guard let call = $0.serverCall else { return false }
            return mayWait(call, $0.args)
        }
    }

    /// What happened to one change when it was sent again.
    public enum Sent: Equatable, Sendable {
        /// Done, or already done: it leaves the list.
        case done
        /// Saved, but for a part the server could not keep. It leaves the list, and the person is told which part.
        case partly(String)
        /// The server said no. It leaves the list, and the person is told why.
        case refused(String)
        /// Still no signal. It stays, with everything after it, so they go in the order they were made.
        case stillOffline
    }

    /// The reason with what the person wrote, for a report or an item that leaves the list unsaved: the words are not lost.
    public static func withWords(_ change: PendingChange, _ why: String) -> String {
        let wrote: String?
        switch change.serverCall {
        case .save_field_report: wrote = change.args["p_fields"]?["work"]?.string
        case .save_field_item: wrote = [change.args["p_title"]?.string, change.args["p_detail"]?.string].compactMap { $0 }.joined(separator: ". ")
        case .elevate_walk_save: wrote = Walkthrough.words(in: change.args)
        default: wrote = nil
        }
        guard let wrote, !wrote.isEmpty else { return why }
        return why + "\nWhat you wrote: " + wrote
    }

    /// Reads the server's answer to a change that was sent again.
    public static func sent(_ change: PendingChange, reply: JSONValue) -> Sent {
        guard reply["allowed"]?.bool == false else {
            let left = Walkthrough.problems(reply)
            if change.serverCall == .elevate_walk_save, !left.isEmpty { return .partly("Your walkthrough was saved, except: " + left.joined(separator: " ")) }
            return .done
        }
        let reason = reply["reason"]?.string ?? "K12 Stack did not allow it."
        // Closing a work order someone else closed first leaves it closed, which is what the person wanted.
        if change.args["p_status"]?.string == "Completed", reason.hasSuffix("is completed.") { return .done }
        let what: String
        switch change.serverCall {
        case .save_field_report: what = "Your daily report was not saved: "
        case .save_field_item: what = "Your site item was not saved: "
        case .elevate_walk_save: what = "Your walkthrough was not saved: "
        default: what = change.workOrder.map { "Your change to \($0) was not saved: " } ?? "Your new work order was not saved: "
        }
        return .refused(what + reason)
    }
}

/// The last lists the server sent, kept so the app still opens without a signal.
public struct OfflineCopy: Codable, Sendable, Equatable {
    public var savedAt: Date
    public var name: String
    public var roleLabel: String
    /// Whether Home starts with the everyday order, so it doesn't move when the signal goes. Nil in an older copy.
    public var everyday: Bool?
    public var district: String
    public var email: String?
    public var work: JSONValue?
    public var workOrders: JSONValue?
    /// Work orders the person opened, as work_order_card sent them, so they still open without a signal.
    public var cards: [String: JSONValue]?
    /// The person's Areas list as my_app_areas last sent it: which screens they may open, never what is in them.
    public var areas: JSONValue?
    /// Job site screens the person opened, as the server sent them, so they still open where there is no signal (0460).
    public var screens: [String: JSONValue]?
    /// When each of them was sent, so an old one says its own age.
    public var screenTimes: [String: Date]?
    /// Whose copy this is (the person's id from whoami). A copy with no person, kept by an earlier build, or with
    /// another person's id, is never shown.
    public var person: String?

    public init(savedAt: Date = Date(), name: String, roleLabel: String, district: String, email: String?,
                work: JSONValue? = nil, workOrders: JSONValue? = nil, cards: [String: JSONValue]? = nil, areas: JSONValue? = nil,
                person: String? = nil) {
        self.savedAt = Date(timeIntervalSince1970: savedAt.timeIntervalSince1970.rounded(.down))
        self.name = name
        self.roleLabel = roleLabel
        self.district = district
        self.email = email
        self.work = work
        self.workOrders = workOrders
        self.cards = cards
        self.areas = areas
        self.person = person
    }

    /// True when this copy was kept for the given person and may be shown to them.
    public func belongs(to person: String?) -> Bool {
        guard let person, let mine = self.person else { return false }
        return mine == person
    }

    /// The most work order cards kept.
    public static let mostCards = 40

    /// Keeps a card the server just sent, dropping the oldest kept ones past the limit.
    public mutating func keep(card: JSONValue, for id: String) {
        guard card["allowed"]?.bool == true else { return }
        var kept = cards ?? [:]
        kept[id] = card
        if kept.count > Self.mostCards, let list = workOrders {
            // Keep the cards of work orders still on the person's list first.
            let listed = Set(((list["mine"]?.array ?? []) + (list["waiting"]?.array ?? [])).compactMap { $0["id"]?.text })
            for key in kept.keys.sorted() where kept.count > Self.mostCards && !listed.contains(key) && key != id {
                kept[key] = nil
            }
        }
        while kept.count > Self.mostCards, let key = kept.keys.sorted().first(where: { $0 != id }) { kept[key] = nil }
        cards = kept
    }

    /// The most job site screens kept.
    public static let mostScreens = 12

    public static func screenKey(_ stack: String, _ screen: String, _ ref: String?) -> String { "\(stack)/\(screen)/\(ref ?? "")" }

    /// Keeps a screen the server just sent, when the server says it may be kept, dropping others past the limit.
    public mutating func keep(screen: JSONValue, for key: String, at time: Date = Date()) {
        guard screen["allowed"]?.bool == true, screen["offline"]?.bool == true else { return }
        var kept = screens ?? [:]
        var times = screenTimes ?? [:]
        kept[key] = screen
        times[key] = time
        // Past the limit, the one read longest ago goes first
        while kept.count > Self.mostScreens,
              let oldest = kept.keys.filter({ $0 != key }).min(by: { (times[$0] ?? .distantPast, $0) < (times[$1] ?? .distantPast, $1) }) {
            kept[oldest] = nil
            times[oldest] = nil
        }
        screens = kept
        screenTimes = times
    }

    /// The person's work orders as last read, with the changes still waiting shown on them.
    public func workOrderList(pending: [PendingChange]) -> WorkOrderList? {
        guard let workOrders else { return nil }
        let list = WorkOrderList(json: Self.applying(pending, toList: workOrders))
        return list.allowed ? list : nil
    }

    /// One work order as last read, with the changes still waiting shown on it.
    public func card(for id: String, pending: [PendingChange]) -> WorkOrderCard? {
        var row = cards?[id]
        if row == nil, let workOrders {
            let all = (workOrders["mine"]?.array ?? []) + (workOrders["waiting"]?.array ?? [])
            if let found = all.first(where: { $0["id"]?.text == id }), case var .object(fields) = found {
                fields["allowed"] = .bool(true)
                row = .object(fields)
            }
        }
        guard let row else { return nil }
        return WorkOrderCard(json: Self.applying(pending, to: row))
    }

    static func applying(_ pending: [PendingChange], to row: JSONValue) -> JSONValue {
        guard case var .object(fields) = row, let id = row["id"]?.text else { return row }
        for change in pending where change.serverCall == .update_work_order && change.workOrder == id {
            if let status = change.args["p_status"]?.string { fields["status"] = .string(status) }
            if let note = change.args["p_note"]?.string { fields["note"] = .string(note) }
        }
        for change in pending where change.serverCall == .set_work_order_step && change.workOrder == id {
            guard case var .object(checklist)? = fields["checklist"], var steps = checklist["steps"]?.array,
                  let number = change.args["p_step"]?.number, let state = change.args["p_state"]?.string,
                  let at = steps.firstIndex(where: { $0["n"]?.number == number }), case var .object(step) = steps[at] else { continue }
            step["state"] = state == "Not done" ? JSONValue.null : JSONValue.string(state)
            steps[at] = .object(step)
            checklist["steps"] = .array(steps)
            fields["checklist"] = .object(checklist)
        }
        return .object(fields)
    }

    static func applying(_ pending: [PendingChange], toList list: JSONValue) -> JSONValue {
        guard case var .object(fields) = list else { return list }
        for key in ["mine", "waiting"] {
            if let rows = fields[key]?.array { fields[key] = .array(rows.map { applying(pending, to: $0) }) }
        }
        return .object(fields)
    }

    /// A copy older than this is not shown: after a few days it would mislead more than it helps.
    public static let keptFor: TimeInterval = 3 * 24 * 3600

    public func isUsable(now: Date = Date()) -> Bool {
        !name.isEmpty && now.timeIntervalSince(savedAt) < Self.keptFor
    }

    public var encoded: Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(self)
    }

    public static func decoded(_ data: Data?) -> OfflineCopy? {
        guard let data else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(OfflineCopy.self, from: data)
    }

    /// The line at the top of the home screen while offline.
    public func offlineWords(now: Date = Date(), calendar: Calendar = .current) -> String {
        let time = savedAt.formatted(date: calendar.isDate(savedAt, inSameDayAs: now) ? .omitted : .abbreviated,
                                     time: .shortened)
        return "You're offline. This is what K12 Stack sent at \(time)."
    }
}
