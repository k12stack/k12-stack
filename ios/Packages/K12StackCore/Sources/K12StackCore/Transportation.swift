import Foundation

// Transportation on the phone (Transportation 0244 to 0248, 0252).
//
// A driver does the pre-trip and post-trip inspection of their bus on the phone: My bus (tr_my_bus) gives today's
// bus and the district's own checklist; tr_submit_inspection records it, with every rule it already has (every item
// answered once, a reason for each item that failed, the odometer not below the last reading, the pre-trip before the
// post-trip). A failed critical item takes the bus out of service there, and Work Order opens the repair.
//
// A trip's approval is decided on the decision card (tr_decide_trip): the stack's own check card, then Approve, Hold
// or Deny with a reason. Who is next on a trip, and Nudge, come from the "Where my trips stand" answer.
//
// Trips and runs carry counts and name no rider. The one exception is RunNeeds, which the driver or aide of a run opens on
// purpose, on record: what each rider's plan requires of the ride, never which plan.

/// Today's bus for the person who drives it, and the checklist for it.
public struct MyBus: Sendable, Equatable {
    public struct Item: Sendable, Equatable, Identifiable {
        public let id: String
        public let label: String
        public let critical: Bool
    }

    public struct Bus: Sendable, Equatable, Identifiable {
        public let vehicle: String
        public let number: String
        public let routeName: String
        public let status: String
        public let covering: Bool
        public let odometer: Int?
        /// What is recorded today, by kind: "Pre-trip" → "Passed".
        public let done: [String: String]
        public var id: String { vehicle }

        public var inService: Bool { status == "In service" }

        /// The inspection due next today, or nil when both are done.
        public var nextKind: Inspection.Kind? {
            if done[Inspection.Kind.preTrip.rawValue] == nil { return .preTrip }
            if done[Inspection.Kind.postTrip.rawValue] == nil { return .postTrip }
            return nil
        }
    }

    public struct Run: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let direction: String
        public let riders: Int
        public let needs: Int
        public let asAide: Bool

        /// "14 riders today · 2 with needs from a plan · you are the aide".
        public var words: String {
            var out = [riders == 1 ? "1 rider today" : "\(riders) riders today"]
            if needs > 0 { out.append("\(needs) with needs from a plan") }
            if asAide { out.append("you are the aide") }
            return out.joined(separator: " · ")
        }
    }

    public let allowed: Bool
    public let schoolDay: Bool
    public let isDriver: Bool
    public let buses: [Bus]
    public let runs: [Run]
    public let checklist: [Inspection.Kind: [Item]]
    public let reason: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        schoolDay = json["school_day"]?.bool ?? false
        isDriver = json["driver"]?.bool ?? false
        reason = json["reason"]?.string
        buses = (json["buses"]?.array ?? []).compactMap { row in
            guard let vehicle = row["vehicle"]?.string else { return nil }
            var done: [String: String] = [:]
            for (kind, result) in row["done"]?.object ?? [:] { if let result = result.string { done[kind] = result } }
            return Bus(vehicle: vehicle, number: row["number"]?.string ?? "", routeName: row["route_name"]?.string ?? "",
                       status: row["status"]?.string ?? "", covering: row["covering"]?.bool ?? false,
                       odometer: row["odometer"]?.number.map { Int($0) }, done: done)
        }
        runs = (json["runs"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Run(id: id, name: row["name"]?.string ?? "", direction: row["direction"]?.string ?? "",
                       riders: Int(row["riders"]?.number ?? 0), needs: Int(row["needs"]?.number ?? 0), asAide: row["as_aide"]?.bool ?? false)
        }
        var lists: [Inspection.Kind: [Item]] = [:]
        for kind in Inspection.Kind.allCases {
            lists[kind] = (json["checklist"]?[kind.rawValue]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.string else { return nil }
                return Item(id: id, label: row["label"]?.string ?? "", critical: row["critical"]?.bool ?? false)
            }
        }
        checklist = lists
    }

    public func bus(_ vehicle: String) -> Bus? { buses.first { $0.vehicle == vehicle } }
}

/// What the riders of one run need today (tr_my_run_needs), for the run's driver and aide. The server says it to no one else.
public struct RunNeeds: Sendable, Equatable {
    public struct Rider: Sendable, Equatable, Identifiable {
        public var rider: String
        public var name: String
        public var need: TRNeed
        public var hasNote: Bool
        public var id: String { rider }
    }

    public var allowed: Bool
    public var reason: String?
    public var riders: [Rider]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = allowed ? nil : (json["reason"]?.string ?? "K12 Stack did not open it.")
        riders = (json["riders"]?.array ?? []).compactMap { row in
            guard let id = row["rider"]?.string else { return nil }
            return Rider(rider: id, name: row["name"]?.string ?? "Name not shared", need: TRNeed(json: row), hasNote: row["has_note"]?.bool ?? false)
        }
    }

    public static func args(run: String) -> JSONValue { .object(["p_run": .string(run)]) }
}

/// One inspection as the driver fills it in. The server checks it all again.
public struct Inspection: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable, Hashable {
        case preTrip = "Pre-trip"
        case postTrip = "Post-trip"

        public var title: String { self == .preTrip ? "Pre-trip inspection" : "Post-trip inspection" }
    }

    public struct Answer: Sendable, Equatable {
        public var ok: Bool?
        public var note: String = ""
        public init(ok: Bool? = nil, note: String = "") { self.ok = ok; self.note = note }
    }

    public let vehicle: String
    public let kind: Kind
    public let items: [MyBus.Item]
    public var answers: [String: Answer]
    public var odometer: String = ""
    public var note: String = ""

    public init(vehicle: String, kind: Kind, items: [MyBus.Item]) {
        self.vehicle = vehicle
        self.kind = kind
        self.items = items
        answers = Dictionary(uniqueKeysWithValues: items.map { ($0.id, Answer()) })
    }

    /// A failed item needs at least this much said about it (the server's own rule).
    public static let shortestNote = 3

    public var failed: [MyBus.Item] { items.filter { answers[$0.id]?.ok == false } }
    public var failedCritical: Bool { failed.contains { $0.critical } }

    /// What still stops the inspection from being sent, in the order a driver fixes it. Nil when it can go.
    public var problem: String? {
        let open = items.filter { answers[$0.id]?.ok == nil }.count
        if items.isEmpty { return "There is no checklist yet. Transportation office staff add its items." }
        if open > 0 { return open == 1 ? "Pass or fail the last item." : "Pass or fail \(open) more items." }
        if let item = failed.first(where: { (answers[$0.id]?.note.trimmingCharacters(in: .whitespacesAndNewlines).count ?? 0) < Self.shortestNote }) {
            return "Say what is wrong with \(item.label.lowercased())."
        }
        let miles = odometer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !miles.isEmpty, Int(miles.replacingOccurrences(of: ",", with: "")) == nil { return "The odometer is a whole number of miles." }
        return nil
    }

    /// The arguments for tr_submit_inspection. Nil while something is still missing.
    public var args: JSONValue? {
        guard problem == nil else { return nil }
        let answers: [JSONValue] = items.map { item in
            let answer = self.answers[item.id] ?? Answer()
            var row: [String: JSONValue] = ["item": .string(item.id), "ok": .bool(answer.ok ?? false)]
            let note = answer.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !note.isEmpty { row["note"] = .string(note) }
            return .object(row)
        }
        var args: [String: JSONValue] = ["p_vehicle": .string(vehicle), "p_kind": .string(kind.rawValue), "p_answers": .array(answers)]
        let miles = odometer.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        if let miles = Int(miles) { args["p_odometer"] = .number(Double(miles)) }
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { args["p_note"] = .string(note) }
        return .object(args)
    }

    /// What the driver is told once it is recorded.
    public static func said(_ reply: JSONValue, bus: String, kind: Kind) -> String {
        let failed = Int(reply["failed"]?.number ?? 0)
        if reply["out_of_service"]?.bool == true {
            return "Recorded. Bus \(bus) failed a critical item, so it is out of service and a repair is open. Don't drive it; call the Transportation office."
        }
        if failed > 0 {
            return "Recorded. \(failed == 1 ? "One item" : "\(failed) items") failed, and a repair is open. The Transportation office can see it."
        }
        return kind == .preTrip ? "Recorded. Bus \(bus) passed. The post-trip follows your last run." : "Recorded. Bus \(bus) passed. That's today's inspections done."
    }

    /// "tr-inspection:<vehicle>:<day>:<kind>", the to-do that asks for it (transportation.inspections).
    public static func fromKey(_ key: String) -> (vehicle: String, kind: Kind)? {
        let parts = key.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, parts[0] == "tr-inspection", UUID(uuidString: parts[1]) != nil, let kind = Kind(rawValue: parts[3]) else { return nil }
        return (parts[1], kind)
    }
}

/// A field or extracurricular trip, as the decision card and the guided steps name it.
public enum FieldTrip {
    /// "tr-trip:TRIP-2:approve" → "TRIP-2". Nil for any other key.
    public static func id(fromKey key: String) -> String? {
        let parts = key.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 3, parts[0] == "tr-trip", parts[1].hasPrefix("TRIP-"), parts[1].count > 5 else { return nil }
        return parts[1]
    }

    /// The step the key is for: "approve" or "schedule".
    public static func step(fromKey key: String) -> String? {
        guard id(fromKey: key) != nil else { return nil }
        return key.split(separator: ":").last.map(String.init)
    }
}
