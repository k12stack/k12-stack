import Foundation

/// What a class page, a piece of work or a quiz opens outside K12 Stack (0694, 0695): an outside learning tool, or a live
/// class. The server lists these doors and says why one is shut (_doors); a press asks it again, and only that answer holds
/// an address. The website's rules for the same are in app/outside.js and app/cloud.js.
public enum Outside {
    public struct Door: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var title: String
        public var line: String
        /// The button, "Open it" or "Join"; empty for someone who only reads when it is.
        public var label: String
        public var call: ServerCall?
        public var args: JSONValue
        /// Why it can't be opened now.
        public var why: String?
        public var isMeeting: Bool

        init?(_ json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]), let title = LearningScreens.text(json["title"]) else { return nil }
            self.id = id
            self.title = title
            line = LearningScreens.text(json["line"]) ?? ""
            label = LearningScreens.text(json["label"]) ?? ""
            call = json["call"]?.string.flatMap(ServerCall.init(rawValue:)).flatMap { Outside.mayOpen.contains($0) ? $0 : nil }
            args = json["args"]?.object != nil ? json["args"]! : .object([:])
            why = LearningScreens.text(json["why"])
            isMeeting = LearningScreens.flag(json["meeting"])
        }

        public var isOpen: Bool { call != nil && why == nil && !label.isEmpty }
    }

    /// The only functions a door may call, whatever an answer says.
    public static let mayOpen: Set<ServerCall> = [.lti_begin_launch, .join_class_meeting, .lti_begin_pick]

    public static func doors(_ json: JSONValue?) -> [Door] { (json?.array ?? []).compactMap { Door($0) } }

    /// Where a press leads.
    public struct Place: Sendable, Equatable, Identifiable {
        public var url: URL
        /// A live class opens in the service's own app or in the browser. A tool opens in a window over K12 Stack.
        public var away: Bool
        public var id: String { url.absoluteString }

        public init(url: URL, away: Bool) {
            self.url = url
            self.away = away
        }
    }

    public static let unsafeWords = "That isn't a secure address, so it was not opened."

    /// The address in a reply: a live class's own ("url"), or a tool's sign-in address with the launch's values. Only an https
    /// address opens. Nil when the reply holds none.
    public static func place(_ reply: JSONValue) -> Place? {
        guard reply["allowed"]?.bool != false else { return nil }
        if let raw = LearningScreens.text(reply["url"]) {
            guard let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host?.isEmpty == false else { return nil }
            return Place(url: url, away: reply["away"]?.bool ?? false)
        }
        guard let raw = LearningScreens.text(reply["login_url"]), var parts = URLComponents(string: raw),
              parts.scheme?.lowercased() == "https", parts.host?.isEmpty == false else { return nil }
        var items = parts.percentEncodedQueryItems ?? []
        for (key, value) in (reply["params"]?.object ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let v = LearningScreens.text(value) else { continue }
            let name = encoded(key)
            items.removeAll { $0.name == name }
            items.append(URLQueryItem(name: name, value: encoded(v)))
        }
        parts.percentEncodedQueryItems = items.isEmpty ? nil : items
        return parts.url.map { Place(url: $0, away: false) }
    }

    /// A value as the website writes it: a plus sign or an ampersand in it stays itself.
    static func encoded(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
    }

    private static let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
