import Foundation

/// A person in the made-up demo district (demo_people). Each one is listed once, with their own job title;
/// what they can see and do once chosen is set by their role on the server, as for anyone else.
public struct DemoPerson: Sendable, Equatable, Identifiable, Hashable {
    public var key: String
    public var name: String
    public var title: String
    public var area: String
    public var id: String { key }

    public init(key: String, name: String, title: String, area: String) {
        self.key = key
        self.name = name
        self.title = title
        self.area = area
    }

    public static func list(from reply: JSONValue) -> [DemoPerson] {
        var seen: Set<String> = []
        return (reply.array ?? []).compactMap { row in
            guard let key = row["key"]?.string, !key.isEmpty, seen.insert(key).inserted else { return nil }
            let name = row["name"]?.string ?? key
            return DemoPerson(key: key, name: name, title: row["title"]?.string ?? "", area: row["area"]?.string ?? "District staff")
        }
    }

    /// The people grouped by where they work, in the order the server sent them.
    public static func sections(_ people: [DemoPerson]) -> [(area: String, people: [DemoPerson])] {
        var order: [String] = []
        var groups: [String: [DemoPerson]] = [:]
        for person in people {
            if groups[person.area] == nil { order.append(person.area) }
            groups[person.area, default: []].append(person)
        }
        return order.map { ($0, groups[$0] ?? []) }
    }
}
