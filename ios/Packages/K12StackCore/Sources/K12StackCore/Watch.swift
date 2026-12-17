import Foundation

// The Apple Watch app holds no sign-in and reaches no server. It asks the iPhone over WatchConnectivity, and the
// iPhone answers as the signed-in person, through the same server checks as the app:
// - quick approvals: only what the stack's own checks all pass, and only when the person turned Approve from
//   Apple Watch on in the iPhone's Settings (off until then);
// - urgent work orders assigned to the person: a tap starts one;
// - closing a work order with a spoken note (the watch's own dictation).

/// What the watch asks the iPhone. Sent as JSON in a WatchConnectivity message.
public enum WatchAsk: Codable, Sendable, Equatable {
    case look
    case approve(item: String)
    case start(workOrder: String)
    case close(workOrder: String, note: String)
}

/// A to-do the watch may approve.
public struct WatchApproval: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    /// The kind of ask, as a notification would say it ("Finance", "An invoice is waiting for your approval.").
    public var heading: String
    public var what: String
    /// The to-do's own words, shown on the unlocked watch so the person knows what they approve.
    public var title: String
    public var detail: String

    public init(id: String, heading: String, what: String, title: String, detail: String) {
        self.id = id
        self.heading = heading
        self.what = what
        self.title = title
        self.detail = detail
    }
}

/// An urgent work order assigned to the person.
public struct WatchJob: Codable, Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var title: String
    public var campus: String
    public var room: String
    public var priority: String
    public var status: String
    public var started: Bool

    public init(id: String, title: String, campus: String, room: String, priority: String, status: String, started: Bool) {
        self.id = id
        self.title = title
        self.campus = campus
        self.room = room
        self.priority = priority
        self.status = status
        self.started = started
    }
}

/// What the watch shows: read fresh on the iPhone each time the watch asks.
public struct WatchSnapshot: Codable, Sendable, Equatable {
    public var approvals: [WatchApproval]
    public var jobs: [WatchJob]
    /// False while Approve from Apple Watch is off on the iPhone: the watch then says where to turn it on.
    public var approvalsOn: Bool

    public init(approvals: [WatchApproval] = [], jobs: [WatchJob] = [], approvalsOn: Bool = false) {
        self.approvals = approvals
        self.jobs = jobs
        self.approvalsOn = approvalsOn
    }
}

/// The iPhone's answer.
public struct WatchReply: Codable, Sendable, Equatable {
    public var done: Bool
    /// One sentence for the wrist, or empty.
    public var message: String
    public var snapshot: WatchSnapshot?

    public init(done: Bool, message: String = "", snapshot: WatchSnapshot? = nil) {
        self.done = done
        self.message = message
        self.snapshot = snapshot
    }

    public static let noPhone = WatchReply(done: false, message: "Your iPhone isn't reachable. Keep it nearby with Bluetooth on, then try again.")
    public static let signedOut = WatchReply(done: false, message: "Sign in to K12 Stack on your iPhone first.")
    public static let unreadable = WatchReply(done: false, message: "That didn't come through. Try again.")
    public static let needsSignal = WatchReply(done: false, message: "Your iPhone has no signal right now. Try again when it does.")
    public static let approvalsOff = WatchReply(done: false, message: "Turn on Approve from Apple Watch in K12 Stack Settings on your iPhone.")
}

public enum WatchDesk {
    /// At most this many of each on the wrist; the rest wait in the app.
    public static let most = 8
    /// A spoken close note is cut to this many characters.
    public static let noteMost = 1000

    /// The to-dos the phone can decide, in the words a notification would use. Only when approvals are on, and only
    /// what the lock screen may approve: a plan or federal documentation is read first, on the phone.
    public static func approvals(from work: [WorkItem]) -> [WatchApproval] {
        work.filter { ApprovalAlerts.notifies($0) && Decision.make(for: $0, tone: nil, recommend: nil)?.option(.approve) != nil }
            .prefix(most)
            .map { item in
                let words = ApprovalAlerts.words(for: item)
                return WatchApproval(id: item.id, heading: words.title, what: words.body, title: item.title, detail: item.detail)
            }
    }

    /// Open work orders assigned to the person that are urgent: Emergency or High priority, or late or close to it.
    public static func jobs(from list: WorkOrderList?) -> [WatchJob] {
        guard let list, list.allowed else { return [] }
        return list.mine.filter { !$0.isDone && isUrgent($0) }
            .prefix(most)
            .map { order in
                WatchJob(id: order.id, title: order.title, campus: order.campus?.name ?? "", room: order.room,
                         priority: order.priority, status: order.status, started: order.isStarted)
            }
    }

    public static func isUrgent(_ order: WorkOrder) -> Bool {
        order.priority == "Emergency" || order.priority == "High" || order.sla == "Breached" || order.sla == "At risk"
    }

    /// A work order number as the server writes it (WO-1234). Anything else from the watch is refused.
    public static func isWorkOrderID(_ id: String) -> Bool {
        id.wholeMatch(of: #/WO-[0-9]{1,9}/#) != nil
    }

    /// A spoken note, trimmed and cut to length; nil when nothing was said.
    public static func cleanNote(_ note: String) -> String? {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return String(trimmed.prefix(noteMost))
    }

    /// The work order change a watch ask makes, or nil when the ask is not one or is not well formed.
    public static func change(for ask: WatchAsk) -> (call: ServerCall, args: JSONValue)? {
        switch ask {
        case let .start(id):
            guard isWorkOrderID(id) else { return nil }
            return (.update_work_order, WorkOrderArgs.start(id))
        case let .close(id, note):
            guard isWorkOrderID(id), let note = cleanNote(note) else { return nil }
            return (.update_work_order, WorkOrderArgs.complete(id, note: note))
        case .look, .approve:
            return nil
        }
    }

    // MARK: The wire

    public static func encode(_ ask: WatchAsk) -> Data? { try? JSONEncoder().encode(ask) }
    public static func encode(_ reply: WatchReply) -> Data { (try? JSONEncoder().encode(reply)) ?? Data() }
    public static func ask(from data: Data) -> WatchAsk? { try? JSONDecoder().decode(WatchAsk.self, from: data) }
    public static func reply(from data: Data) -> WatchReply? { try? JSONDecoder().decode(WatchReply.self, from: data) }
}
