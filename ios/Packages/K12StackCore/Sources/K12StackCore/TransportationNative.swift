import Foundation

// Trips and bus incidents on the phone. Transportation puts buses and drivers on a requested trip (tr_trip,
// tr_assign_trip), and a campus files a bus incident in Student Records or the office closes it (tr_incident,
// tr_file_referral, tr_close_incident). Each step runs the stack's own function, which checks again who may.

/// A trip as the scheduling screen shows it (tr_trip): the request, what the district's checks say, the buses and
/// drivers on it, and the choices Transportation picks from.
public struct TripSchedule: Sendable, Equatable {
    /// One bus on the trip, with its driver and how many ride it.
    public struct Seat: Sendable, Equatable, Identifiable {
        public var id = UUID()
        public var vehicle: String
        public var driver: String
        public var students: Int
        public var adults: Int

        public init(vehicle: String = "", driver: String = "", students: Int = 0, adults: Int = 0) {
            self.vehicle = vehicle
            self.driver = driver
            self.students = students
            self.adults = adults
        }

        public static func == (a: Seat, b: Seat) -> Bool {
            a.vehicle == b.vehicle && a.driver == b.driver && a.students == b.students && a.adults == b.adults
        }
    }

    /// A bus or a driver to pick.
    public struct Choice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var label: String
        public var note: String?

        public init(id: String, label: String, note: String? = nil) {
            self.id = id
            self.label = label
            self.note = note
        }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var destination: String
    public var purpose: String
    public var campusName: String
    public var kind: String
    public var status: String
    public var leavesAt: String?
    public var returnsAt: String?
    public var students: Int
    public var adults: Int
    public var wheelchair: Int
    public var requestedBy: String
    public var seated: Bool
    public var checks: [CheckReason]
    public var verdict: String
    public var tone: String
    public var estimate: Double?
    public var estimateBasis: String?
    public var assigned: [Seat]
    /// What each bus on it reads as ("Bus 101 (71 seats), Devon Marsh, 14 students and 3 adults").
    public var assignedLines: [String]
    public var vehicles: [Choice]
    public var drivers: [Choice]
    public var maySchedule: Bool
    public var mayDecide: Bool
    public var rule: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        let trip = json["trip"]
        id = trip?["id"]?.string ?? ""
        destination = trip?["destination"]?.string ?? ""
        purpose = trip?["purpose"]?.string ?? ""
        campusName = trip?["campus_name"]?.string ?? ""
        kind = trip?["kind"]?.string ?? ""
        status = trip?["status"]?.string ?? ""
        leavesAt = trip?["leaves_at"]?.string
        returnsAt = trip?["returns_at"]?.string
        students = Int(trip?["students"]?.number ?? 0)
        adults = Int(trip?["adults"]?.number ?? 0)
        wheelchair = Int(trip?["wheelchair"]?.number ?? 0)
        requestedBy = trip?["requested_by"]?.string ?? ""
        seated = trip?["seated"]?.bool ?? false
        // Checks the server skipped (nothing to check yet) are left out; the first failed one says why.
        checks = (json["rec"]?["reasons"]?.array ?? []).compactMap { row in
            if row["skipped"]?.bool == true { return nil }
            return CheckReason(name: row["name"]?.string ?? "", ok: row["ok"]?.bool, text: row["text"]?.string ?? "", fix: row["fix"]?.string)
        }
        verdict = json["rec"]?["verdict"]?.string ?? ""
        tone = json["rec"]?["tone"]?.string ?? "warn"
        estimate = json["estimate"]?["amount"]?.number
        estimateBasis = json["estimate"]?["basis"]?.string
        let rows = json["assigned"]?.array ?? []
        assigned = rows.map { row in
            Seat(vehicle: row["vehicle"]?.string ?? "", driver: row["driver"]?.string ?? "",
                 students: Int(row["students"]?.number ?? 0), adults: Int(row["adults"]?.number ?? 0))
        }
        assignedLines = rows.map { row in
            let bus = "Bus \(row["number"]?.string ?? "")"
            let driver = row["driver_name"]?.string ?? String(localized: "no driver yet")
            let riders = Int(row["students"]?.number ?? 0)
            let grown = Int(row["adults"]?.number ?? 0)
            return String(localized: "\(bus), \(driver), \(riders) students and \(grown) adults")
        }
        vehicles = (json["choices"]?["vehicles"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string, let label = row["label"]?.string else { return nil }
            let status = row["status"]?.string
            return Choice(id: id, label: label, note: status == "In service" ? nil : status)
        }
        drivers = (json["choices"]?["drivers"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string, let label = row["label"]?.string else { return nil }
            return Choice(id: id, label: label)
        }
        maySchedule = json["can"]?["schedule"]?.bool ?? false
        mayDecide = json["can"]?["decide"]?.bool ?? false
        rule = json["rule"]?["asks"]?.string
    }

    public static func cardArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    /// Where to start: the buses already on it, or one bus for everyone.
    public var startingSeats: [Seat] {
        assigned.isEmpty ? [Seat(students: students, adults: adults)] : assigned
    }

    /// Who's on first, from what the trip shows.
    public var next: WhoIsNext {
        if status == "Requested" && !seated {
            return WhoIsNext(who: maySchedule ? "" : "Transportation", mine: maySchedule,
                             text: maySchedule ? String(localized: "Put a bus and a driver on it. Then it goes to its approver.")
                                               : String(localized: "Transportation puts a bus and a driver on it first."))
        }
        if status == "Requested" {
            return WhoIsNext(who: mayDecide ? "" : "the approver", mine: mayDecide,
                             text: mayDecide ? String(localized: "Seats are set. The approval is yours.")
                                             : String(localized: "Seats are set. It waits for its approver now."))
        }
        return WhoIsNext(text: String(localized: "The trip is \(status.lowercased())."))
    }

    /// The seats add up and each names a bus. Nil when they can be saved; otherwise what to fix first.
    public func problem(_ seats: [Seat]) -> String? {
        if seats.isEmpty { return String(localized: "Add a bus.") }
        if seats.contains(where: { $0.vehicle.isEmpty }) { return String(localized: "Pick a bus for each row.") }
        if Set(seats.map(\.vehicle)).count < seats.count { return String(localized: "Each bus is listed once.") }
        let named = seats.map(\.driver).filter { !$0.isEmpty }
        if Set(named).count < named.count { return String(localized: "One driver drives one bus on a trip.") }
        // The trip counts as seated when the buses carry exactly the students and adults on the request.
        let riding = seats.reduce(0) { $0 + $1.students }
        if riding != students { return String(localized: "The buses carry \(riding) students; the trip has \(students).") }
        let grown = seats.reduce(0) { $0 + $1.adults }
        if grown != adults { return String(localized: "The buses carry \(grown) adults; the trip has \(adults).") }
        return nil
    }

    public static func assignArgs(_ id: String, seats: [Seat]) -> JSONValue {
        .object(["p_id": .string(id), "p_vehicles": .array(seats.map { seat in
            var row: [String: JSONValue] = ["vehicle": .string(seat.vehicle), "students": .number(Double(seat.students)),
                                            "adults": .number(Double(seat.adults))]
            if !seat.driver.isEmpty { row["driver"] = .string(seat.driver) }
            return .object(row)
        })])
    }
}

/// A bus incident as the campus or the Transportation office sees it (tr_incident). A campus that handles discipline
/// files it in Student Records with the behavior it picks; the office closes it with a note.
public struct BusIncident: Sendable, Equatable {
    public struct Referral: Sendable, Equatable, Identifiable {
        public var campus: String
        public var campusName: String
        public var filed: Bool
        public var filedBy: String?
        public var mine: Bool
        public var id: String { campus }
    }

    public struct Behavior: Sendable, Equatable, Identifiable, Hashable {
        public var code: String
        public var label: String
        public var id: String { code }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var number: String
    public var at: String?
    public var kind: String
    public var status: String
    public var what: String
    public var place: String?
    public var run: String?
    public var bus: String?
    public var campusName: String
    public var reportedBy: String
    public var students: [String]
    public var referrals: [Referral]
    public var behaviors: [Behavior]
    public var mayClose: Bool
    public var closedNote: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        number = json["number"]?.string ?? ""
        at = json["at"]?.string
        kind = json["kind"]?.string ?? ""
        status = json["status"]?.string ?? ""
        what = json["what"]?.string ?? ""
        place = json["where"]?.string
        run = json["run"]?.string
        bus = json["bus"]?.string
        campusName = json["campus_name"]?.string ?? ""
        reportedBy = json["reported_by"]?.string ?? ""
        students = (json["students"]?.array ?? []).compactMap { $0["name"]?.string }
        referrals = (json["referrals"]?.array ?? []).map { row in
            Referral(campus: row["campus"]?.string ?? "", campusName: row["campus_name"]?.string ?? "",
                     filed: row["filed"]?.bool ?? false, filedBy: row["filed_by"]?.string, mine: row["mine"]?.bool ?? false)
        }
        behaviors = (json["behaviors"]?.array ?? []).compactMap { row in
            guard let code = row["code"]?.string, let label = row["label"]?.string else { return nil }
            return Behavior(code: code, label: label)
        }
        mayClose = json["can"]?["close"]?.bool ?? false
        closedNote = json["closed_note"]?.string
    }

    /// "tr-incident:<incident>:<campus>", the to-do that asks a campus to file it (transportation.incidents).
    public static func id(fromKey key: String) -> String? {
        let parts = key.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 3, parts[0] == "tr-incident", UUID(uuidString: parts[1]) != nil else { return nil }
        return parts[1]
    }

    /// This person's campus still has it to file.
    public var mayFile: Bool { referrals.contains { $0.mine && !$0.filed } && !behaviors.isEmpty }

    /// Who's on first, from the referrals.
    public var next: WhoIsNext? {
        if mayFile { return WhoIsNext(mine: true, text: String(localized: "File it in Student Records with the behavior you pick.")) }
        let open = referrals.filter { !$0.filed }
        if let first = open.first {
            return WhoIsNext(who: first.campusName, text: String(localized: "\(first.campusName) files it in Student Records next."))
        }
        if status != "Closed" {
            return WhoIsNext(who: "Transportation", mine: mayClose,
                             text: mayClose ? String(localized: "Every campus has filed it. Close it with a note.")
                                            : String(localized: "Every campus has filed it. The Transportation office closes it."))
        }
        return nil
    }

    public static func cardArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func fileArgs(_ id: String, behavior: String) -> JSONValue {
        .object(["p_incident": .string(id), "p_behavior": .string(behavior)])
    }

    /// Closing needs a note someone could read later: ten characters or more, as the server asks.
    public static func closeProblem(_ note: String) -> String? {
        note.trimmingCharacters(in: .whitespacesAndNewlines).count < 10
            ? String(localized: "Say why it is closed, in a few words someone could read later.") : nil
    }

    public static func closeArgs(_ id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": .string(note.trimmingCharacters(in: .whitespacesAndNewlines))])
    }
}

public enum TransportTimes {
    /// "2026-12-18T21:45:00+00:00" → "Fri, Dec 18, 3:45 PM" in the phone's time zone. Nil when it doesn't read as a time.
    public static func shown(_ iso: String?, timeZone: TimeZone = .current) -> String? {
        guard let iso else { return nil }
        let reader = ISO8601DateFormatter()
        reader.formatOptions = [.withInternetDateTime]
        var date = reader.date(from: iso)
        if date == nil {
            reader.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            date = reader.date(from: iso)
        }
        guard let date else { return nil }
        var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
        style.timeZone = timeZone
        return date.formatted(style.weekday(.abbreviated))
    }
}
