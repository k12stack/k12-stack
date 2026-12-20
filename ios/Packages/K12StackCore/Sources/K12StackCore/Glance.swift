import Foundation

/// What the Home Screen widget shows: counts only. The app writes it after each reload into the app group the
/// widget can read, and the widget never reaches the server. No title, name, amount or campus is in it, because a
/// widget shows on the Home Screen and the Lock Screen, where anyone holding the phone can see it.
public struct Glance: Codable, Sendable, Equatable {
    /// Things waiting on the person (approvals, invoices, steps), as my_work lists them.
    public var waiting: Int
    /// The person's own open work orders.
    public var openWorkOrders: Int
    /// Of those, the ones past due or due within the next four hours.
    public var dueSoon: Int
    /// Whether work orders are part of this person's job at all (otherwise the widget says nothing about them).
    public var hasWorkOrders: Bool
    public var updated: Date

    public static let fileName = "glance.json"

    public init(waiting: Int, openWorkOrders: Int, dueSoon: Int, hasWorkOrders: Bool, updated: Date) {
        self.waiting = max(0, waiting)
        self.openWorkOrders = max(0, openWorkOrders)
        self.dueSoon = max(0, min(dueSoon, openWorkOrders))
        self.hasWorkOrders = hasWorkOrders
        self.updated = updated
    }

    public init(work: [WorkItem], orders: WorkOrderList?, now: Date = .now) {
        let open = orders?.open ?? []
        let soon = open.filter { order in
            if let hours = order.hoursLeft { return hours <= 4 }
            if let due = order.dueAt { return due.timeIntervalSince(now) <= 4 * 3600 }
            return false
        }
        self.init(waiting: work.count, openWorkOrders: open.count, dueSoon: soon.count,
                  hasWorkOrders: orders != nil, updated: now)
    }

    public func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(self)) ?? Data()
    }

    public static func decode(_ data: Data) -> Glance? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Glance.self, from: data)
    }

    /// Counts older than this are shown as old rather than as now: the app has not been opened for a while.
    public static let staleAfter: TimeInterval = 6 * 3600

    public func isStale(at now: Date) -> Bool { now.timeIntervalSince(updated) > Self.staleAfter }

    /// One line for a small space (the Lock Screen's inline widget).
    public var inline: String {
        var parts = ["\(waiting) waiting"]
        if hasWorkOrders { parts.append(openWorkOrders == 1 ? "1 work order" : "\(openWorkOrders) work orders") }
        return parts.joined(separator: " · ")
    }
}

/// The work order a technician's Lock Screen follows: the first of their own that is In progress. One at a time,
/// because a Lock Screen with several jobs on it helps no one.
public enum JobOnLockScreen {
    public struct Job: Sendable, Equatable, Hashable {
        public var id: String
        /// The campus name only: never the title, which can name a room's problem in words someone else could read.
        public var campus: String?
        public var dueAt: Date?

        public init(id: String, campus: String?, dueAt: Date?) {
            self.id = id
            self.campus = campus
            self.dueAt = dueAt
        }
    }

    public static func current(in list: WorkOrderList?) -> Job? {
        guard let order = list?.mine.first(where: { $0.mine && $0.isStarted }) else { return nil }
        return Job(id: order.id, campus: order.campus?.name, dueAt: order.dueAt)
    }
}

/// The app's own links: k12stack://waiting, k12stack://work-orders, k12stack://work-order/WO-1234 and
/// k12stack://scan. The widget and the Lock Screen open the app with them. They only move between screens; they
/// never act, and anything else (a setup link included) is left to its own handler.
public enum AppLink: Sendable, Equatable {
    case waiting
    case workOrders
    case workOrder(String)
    case scan
    /// A campus, from Spotlight: the campus list with that campus first.
    case campus(String)
    /// A payment run's release screen, from the reminder that a newly added phone may now release (2026-12-17).
    case release(String)
    /// An IT ticket, from Spotlight or Siri: the ticket list with that ticket open.
    case itTicket(String)

    public init?(_ url: URL) {
        guard url.scheme?.lowercased() == ServerRequests.callbackScheme, let host = url.host?.lowercased() else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch (host, parts.count) {
        case ("waiting", 0): self = .waiting
        case ("work-orders", 0): self = .workOrders
        case ("scan", 0): self = .scan
        case ("work-order", 1):
            guard let id = Self.plainID(parts[0]) else { return nil }
            self = .workOrder(id)
        case ("campus", 1):
            guard let key = Self.plainID(parts[0]) else { return nil }
            self = .campus(key)
        case ("release", 1):
            guard let run = Self.plainID(parts[0]) else { return nil }
            self = .release(run)
        case ("it-ticket", 1):
            guard let id = Self.plainID(parts[0]) else { return nil }
            self = .itTicket(id)
        default: return nil
        }
    }

    public var url: URL {
        let scheme = ServerRequests.callbackScheme
        switch self {
        case .waiting: return URL(string: "\(scheme)://waiting")!
        case .workOrders: return URL(string: "\(scheme)://work-orders")!
        case .scan: return URL(string: "\(scheme)://scan")!
        case let .workOrder(id): return URL(string: "\(scheme)://work-order/\(id)")!
        case let .campus(key): return URL(string: "\(scheme)://campus/\(key)")!
        case let .release(run): return URL(string: "\(scheme)://release/\(run)")!
        case let .itTicket(id): return URL(string: "\(scheme)://it-ticket/\(id)")!
        }
    }

    /// A work order number or campus key: letters, digits and dashes, short. Anything else is not followed.
    static func plainID(_ text: String) -> String? {
        guard text.count <= 40, text.range(of: #"^[A-Za-z0-9][A-Za-z0-9-]*$"#, options: .regularExpression) != nil else { return nil }
        return text
    }
}
