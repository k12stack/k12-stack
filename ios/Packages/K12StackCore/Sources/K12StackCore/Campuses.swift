import Foundation

/// The district's campuses and buildings with their street addresses (Facilities 0232), as my_campuses sends them.
public struct CampusList: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public var campus: Campus
        /// The server's own answer: a Facilities manager (or Technology for its own buildings) may change the address.
        public var mayEdit: Bool
        public var id: String { campus.key }
    }

    public var allowed: Bool
    public var reason: String?
    public var items: [Item]

    public init(allowed: Bool, reason: String? = nil, items: [Item] = []) {
        self.allowed = allowed
        self.reason = reason
        self.items = items
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        items = (json["items"]?.array ?? []).compactMap { row in
            guard let campus = Campus(json: row) else { return nil }
            return Item(campus: campus, mayEdit: row["may_edit"]?.bool ?? false)
        }
    }

    /// True when the server lets this person change at least one address.
    public var mayEditAny: Bool { items.contains(where: \.mayEdit) }

    /// The arguments for set_campus_address. An empty address clears it.
    public static func saveArgs(key: String, address: String) -> JSONValue {
        .object(["p_key": .string(key), "p_address": .string(Campus.tidy(address) ?? "")])
    }
}
