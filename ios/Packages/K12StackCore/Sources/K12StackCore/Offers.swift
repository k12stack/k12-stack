import Foundation

/// One choice a stack offers for a fact, such as a campus or a budget account.
public struct Choice: Sendable, Equatable, Hashable {
    /// What the server wants back. Kept as it came, because some are numbers and some are text.
    public var value: JSONValue
    public var label: String
    /// The person's own campus, where the stack marks it (0770).
    public var mine: Bool
    /// The campus a room is in, where the choice is a room (0770).
    public var locationKey: String?

    public init(value: JSONValue, label: String, mine: Bool = false, locationKey: String? = nil) {
        self.value = value
        self.label = label
        self.mine = mine
        self.locationKey = locationKey
    }

    public init(_ value: String, _ label: String) {
        self.init(value: .string(value), label: label)
    }

    public var valueText: String { value.text ?? "" }

    public static func list(from json: JSONValue?) -> [Choice] {
        (json?.array ?? []).compactMap { item in
            guard let value = item["value"], !value.isNull else { return nil }
            return Choice(value: value, label: item["label"]?.text ?? value.text ?? "",
                          mine: item["mine"]?.bool ?? false, locationKey: item["location_key"]?.string)
        }
    }
}

/// One thing a stack needs to know before it can answer or start: the problem, the campus, the account.
public struct Fact: Sendable, Equatable {
    public enum Kind: String, Sendable {
        case text, choice, number, date
    }

    public var key: String
    public var label: String
    public var ask: String
    public var kind: Kind
    public var optional: Bool
    /// The stack can say which are the person's own: their assigned room, from the directory and the class schedule (0770).
    public var mine: Bool

    public init(key: String, label: String, ask: String, kind: Kind, optional: Bool = false, mine: Bool = false) {
        self.key = key
        self.label = label
        self.ask = ask
        self.kind = kind
        self.optional = optional
        self.mine = mine
    }

    init?(json: JSONValue) {
        guard let key = json["key"]?.string, !key.isEmpty else { return nil }
        self.key = key
        label = json["label"]?.string ?? key
        ask = json["ask"]?.string ?? "\(json["label"]?.string ?? key)?"
        kind = Kind(rawValue: json["kind"]?.string ?? "text") ?? .text
        optional = json["optional"]?.bool ?? false
        mine = json["mine"]?.bool ?? false
    }
}

/// Something this person can ask or start, as their district's stacks published it for them.
/// An answer only reads (my_answers, Core 0226). A process changes something once the person says send
/// (my_processes, Core 0211).
public struct Offer: Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable {
        case answer, process
    }

    public var kind: Kind
    public var key: String
    public var title: String
    public var app: String
    /// The stack's own phrases. A sentence that uses them is about this offer.
    public var say: [String]
    public var facts: [Fact]
    /// A private answer's amounts are shown on screen and not said aloud unless the person chose that.
    public var isPrivate: Bool

    public var id: String { "\(kind.rawValue):\(key)" }

    public init(kind: Kind, key: String, title: String, app: String = "", say: [String] = [], facts: [Fact] = [], isPrivate: Bool = false) {
        self.kind = kind
        self.key = key
        self.title = title
        self.app = app
        self.say = say
        self.facts = facts
        self.isPrivate = isPrivate
    }

    init?(json: JSONValue, kind: Kind) {
        guard let key = json["key"]?.string, !key.isEmpty else { return nil }
        self.kind = kind
        self.key = key
        title = json["title"]?.string ?? key
        app = json["app"]?.string ?? ""
        say = (json["say"]?.array ?? []).compactMap(\.string)
        facts = (json["facts"]?.array ?? []).compactMap(Fact.init(json:))
        isPrivate = json["private"]?.bool ?? false
    }

    /// The list inside the server's reply `{allowed, items}`. A refusal is an empty list.
    public static func list(from reply: JSONValue, kind: Kind) -> [Offer] {
        guard reply["allowed"]?.bool != false else { return [] }
        return (reply["items"]?.array ?? []).compactMap { Offer(json: $0, kind: kind) }
    }

    public func fact(_ key: String) -> Fact? {
        facts.first { $0.key == key }
    }
}

/// The room the person typed in the app's settings, kept on the phone. It is used instead of the one the district has for
/// them (0770), so someone whose room is out of date in the directory can still say "my room".
public struct MyRoom: Codable, Sendable, Equatable {
    public var locationKey: String
    public var locationLabel: String
    public var room: String

    public init(locationKey: String, locationLabel: String, room: String) {
        self.locationKey = locationKey
        self.locationLabel = locationLabel
        self.room = room
    }

    /// Whether a sentence points at the person's own room without naming it: "it's cold in my room", "in here", or only that
    /// they are cold. "The hall outside my room" is somewhere else. The website's assistant has the same words.
    public static func mentioned(in text: String) -> Bool {
        let text = text.replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
        if Pattern.test("\\b(my (class)?room|my class|my office|in here)\\b", text),
           !Pattern.test("\\b(next to|across from|outside( of)?|near|by|beside|above|below|behind|under|over)\\s+my\\s+(classroom|room|class|office)\\b", text) {
            return true
        }
        return Pattern.test("^\\s*(it'?s|it is|it feels|i'?m|i am|we'?re|we are)\\s+"
            + "((so|too|really|very|way|getting|still|a bit|a little|kind of|pretty)\\s+)*(cold|freezing|chilly|hot|warm|stuffy)"
            + "(\\s+(today|again|right now|now|this morning|this afternoon))?\\s*[.!]*\\s*$", text)
    }
}
