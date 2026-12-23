import Foundation

// Working as System Architect (0354), with the website's own calls (app/architect.js). A district keeps at least two;
// the superintendent is the third person, from Settings. The server decides who may, for how long, and what they may
// change; the phone only asks and shows.

/// What Settings needs to offer it. Nothing is drawn for anyone the server doesn't name.
public struct ArchitectOffer: Sendable, Equatable {
    public var may: Bool
    /// The superintendent, who steps in as the backup and says why. False: one of the district's own two.
    public var backup: Bool
    public var on: Bool
    /// How many System Architects the district has who can sign in.
    public var have: Int

    public init(json: JSONValue) {
        may = json["may"]?.bool == true
        backup = json["kind"]?.string == "Backup"
        on = json["on"]?.bool == true
        have = Int(json["have"]?.number ?? 0)
    }

    /// When the turn the server just started ends: its own time, or an hour from now when that can't be read.
    public static func until(_ reply: JSONValue, now: Date = Date()) -> Date {
        WorkOrder.date(reply["until"]) ?? now.addingTimeInterval(3600)
    }

    /// What start_architect takes. Nil: the backup has not said why yet.
    public func startArgs(reason: String) -> JSONValue? {
        let why = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        if why.isEmpty { return backup ? nil : .object(["p_reason": .null]) }
        return .object(["p_reason": .string(String(why.prefix(300)))])
    }
}

public struct Architects: Sendable, Equatable {
    public struct Architect: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var email: String?
        /// They keep their own staff record and step in from Settings.
        public var onStaff: Bool
        public var you: Bool
        public var note: String?
    }

    public struct Use: Sendable, Equatable, Hashable {
        public var name: String
        public var at: Date?
        public var reason: String
    }

    public var allowed: Bool
    public var reason: String?
    public var have: Int
    public var canChange: Bool
    public var list: [Architect]
    public var backup: [String]
    public var used: [Use]

    /// A district keeps at least this many (Thomas, 2026-12-22). The server holds the rule.
    public static let least = 2

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool == true
        reason = json["reason"]?.string
        have = Int(json["have"]?.number ?? 0)
        canChange = json["can_change"]?.bool == true
        list = (json["architects"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string, let name = row["name"]?.string else { return nil }
            return Architect(id: id, name: name, email: row["email"]?.string, onStaff: row["on_staff"]?.bool == true,
                             you: row["you"]?.bool == true, note: row["note"]?.string)
        }
        backup = (json["backup"]?.array ?? []).compactMap { $0["name"]?.string }
        used = (json["used"]?.array ?? []).compactMap { row in
            guard let name = row["name"]?.string else { return nil }
            return Use(name: name, at: WorkOrder.date(row["at"]), reason: row["reason"]?.string ?? "")
        }
    }

    public var tooFew: Bool { have < Architects.least }

    /// Someone other than the person holding the phone may be ended here; no one ends their own.
    public func mayEnd(_ architect: Architect) -> Bool { canChange && !architect.you }

    /// What name_architect takes. Nil until there is an email. The name is only for someone with no account yet.
    public static func nameArgs(email: String, name: String) -> JSONValue? {
        let mail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let who = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard mail.contains("@") else { return nil }
        return .object(["p_email": .string(mail), "p_full_name": who.isEmpty ? .null : .string(who)])
    }

    public static func endArgs(_ architect: Architect) -> JSONValue { .object(["p_architect": .string(architect.id)]) }
}
