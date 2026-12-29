import Foundation

/// The person's own notices, newest first, and how they want each kind (my_notifications, Core 0146): what the bell shows on
/// the website (app/notifications.js). Everything here is the signed-in person's own.
public struct Notices: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var body: String
        public var link: String?
        public var at: String
        public var isNew: Bool

        /// "Tue, Jan 6, 7:10 AM"
        public var whenWords: String { ElevateScreens.whenWords(at) }
    }

    /// One kind of notice, and the ways this person gets it.
    public struct Topic: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        /// Always in the app: the person can't turn that part off.
        public var always: Bool
        public var inApp: Bool
        public var email: Bool
        public var text: Bool
    }

    /// Where a notice opens on the phone.
    public enum Place: Sendable, Equatable {
        case ticket(String)
        case myTicket(String)
        case tickets
        case waiting
        case screen(AppArea.Screen)
        /// The phone has no screen for it: the website does.
        case web(String)
    }

    public var unread: Int
    public var items: [Item]
    public var topics: [Topic]
    private var quietStart: JSONValue
    private var quietEnd: JSONValue
    private var phone: JSONValue
    private var agreed: Bool

    public init(json: JSONValue) {
        unread = Int(json["unread"]?.number ?? 0)
        items = (json["items"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Item(id: id, title: row["title"]?.string ?? "", body: row["body"]?.string ?? "", link: row["link"]?.string,
                        at: row["created_at"]?.string ?? "", isNew: row["read_at"]?.string == nil)
        }
        let prefs: [JSONValue] = json["prefs"]?.array ?? []
        topics = (json["topics"]?.array ?? []).compactMap { row in
            guard let id = row["topic"]?.string else { return nil }
            let own = prefs.first { $0["topic"]?.string == id } ?? prefs.first { $0["topic"]?.string == "*" }
            let ways: [String] = ((own?["channels"] ?? row["default_channels"])?.array ?? []).compactMap { $0.string }
            let always = row["required"]?.bool ?? false
            return Topic(id: id, label: row["label"]?.string ?? id, always: always, inApp: always || ways.contains("inapp"),
                         email: ways.contains("email"), text: ways.contains("sms"))
        }
        // Quiet hours and the number for texts are one choice for every kind, set on the website. They go back as they came.
        let common = prefs.first { $0["sms_phone"]?.string != nil } ?? prefs.first
        quietStart = common?["quiet_start"] ?? .null
        quietEnd = common?["quiet_end"] ?? .null
        phone = common?["sms_phone"] ?? .null
        agreed = common?["sms_consent_at"]?.string != nil
    }

    /// "3 new" or "Nothing new".
    public var newWords: String { unread == 0 ? "Nothing new" : "\(unread) new" }

    /// The kinds whose name has these words, or all of them.
    public func topics(matching words: String) -> [Topic] {
        let find = words.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return find.isEmpty ? topics : topics.filter { $0.label.lowercased().contains(find) }
    }

    /// What save_notification_prefs is sent for one kind.
    public func saveArgs(_ topic: Topic) -> JSONValue {
        var ways: [JSONValue] = []
        if topic.inApp || topic.always { ways.append(.string("inapp")) }
        if topic.email { ways.append(.string("email")) }
        if topic.text { ways.append(.string("sms")) }
        return .object(["p_topic": .string(topic.id), "p_channels": .array(ways), "p_quiet_start": quietStart, "p_quiet_end": quietEnd,
                        "p_sms_phone": phone, "p_sms_consent": .bool(agreed)])
    }

    public static func readArgs(_ id: String?) -> JSONValue {
        .object(["p_id": id.map { JSONValue.string($0) } ?? .null])
    }

    /// The website names a screen "#/planning_funding/plans?plan=..."; the phone opens its own screen of the same name when the
    /// person has it. Nil: the notice has nothing to open.
    public static func place(for link: String?, in areas: [AppArea]) -> Place? {
        guard let link, !link.isEmpty else { return nil }
        let halves = link.split(separator: "?", maxSplits: 1).map(String.init)
        guard let path = halves.first else { return nil }
        let ticket = halves.count > 1 ? value("t", in: halves[1]) : nil
        switch path {
        case "#/me", "/me": return .waiting
        case "#/technology/my-work":
            if let ticket { return .ticket(ticket) }
            return .tickets
        case "#/technology/tickets": return .tickets
        case "#/campus/my-tickets":
            if let ticket { return .myTicket(ticket) }
        default: break
        }
        if let screen = Dashboard.screen(for: path, in: areas) { return .screen(screen) }
        return .web(link)
    }

    private static func value(_ name: String, in query: String) -> String? {
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2, parts[0] == name, !parts[1].isEmpty { return parts[1] }
        }
        return nil
    }
}
