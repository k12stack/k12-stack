import Foundation

/// The one demo every visitor works in, as the server's demo_state says it (0730). It starts over each night.
public struct SharedDemo: Sendable, Equatable {
    /// Today's demo. Nil on a server with none, or in the minute before its first.
    public var org: String?
    public var openedAt: Date?
    /// Asked for, and not finished yet.
    public var startingOver: Bool
    /// This sign-in may start it over: its owner's own account, never a visitor's, whoever they play. The server decides.
    public var mayStartOver: Bool
    /// Why the last one didn't work. Visitors kept the demo they had.
    public var failed: String?

    public init?(_ json: JSONValue?) {
        guard let json, json["demo"]?.bool == true else { return nil }
        org = json["org"]?.string
        openedAt = GameTickets.date(json["opened_at"]?.string)
        startingOver = json["starting_over"]?.bool == true
        mayStartOver = json["may_start_over"]?.bool == true
        failed = json["last"]?["outcome"]?.string == "Failed" ? json["last"]?["says"]?.string ?? "" : nil
    }

    /// Which shared demo a visitor is in, from whoami. Nil for a person's own account, and in a practice district.
    public static func id(whoami: JSONValue) -> String? {
        guard whoami["signed_in"]?.bool != true, whoami["org"]?["shared"]?.bool == true else { return nil }
        return whoami["org"]?["id"]?.string
    }
}
