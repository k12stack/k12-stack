import Foundation

// Sharing where the phone is with the person's own supervisors (Core 0232, docs/work-orders/2026-12-15-app-mileage.md).
//
// Thomas, Dec 15: "My maintenance and directors and supervisors should be able to see their staffs location on a map
// for those who have the location turned on." Each person chooses it for themselves, off until they do. The server
// decides everything that matters: whether the district allows it, the work hours, who above the person may look, and
// that only the last position is kept. The phone only decides when a new reading is worth sending, and never sends
// one from inside the person's home.

/// When the phone sends a reading while the person shares their location.
public enum LocationSharePolicy {
    /// What to do with a reading.
    public enum Step: Equatable, Sendable {
        /// Send it: rounded the same way the server keeps it.
        case send(lat: Double, lon: Double, accuracy: Double?)
        /// The phone is at home: take back the last position, so home never shows on a map.
        case clear
        /// Nothing worth sending.
        case skip
    }

    /// What the phone remembers between readings, only while the app runs.
    public struct Last: Equatable, Sendable {
        public var lat: Double?
        public var lon: Double?
        public var at: Date
        /// The last step taken was taking the position back.
        public var cleared: Bool

        public init(lat: Double? = nil, lon: Double? = nil, at: Date, cleared: Bool = false) {
            self.lat = lat
            self.lon = lon
            self.at = at
            self.cleared = cleared
        }
    }

    /// A reading less sure than this is not worth putting on a map.
    public static let worstAccuracy = 200.0
    /// A new position goes once the phone has moved this far, in meters...
    public static let moved = 250.0
    /// ...or once this long has passed, so the map shows the person is still where they were.
    public static let refresh: TimeInterval = 15 * 60
    /// And never more often than this.
    public static let soonest: TimeInterval = 2 * 60
    /// After the server says it is outside work hours, the phone waits this long before trying again.
    public static let quiet: TimeInterval = 30 * 60

    /// Rounded to four places, about 11 meters, as the server keeps it.
    public static func round4(_ value: Double) -> Double {
        (value * 10_000).rounded() / 10_000
    }

    public static func step(for point: GeoPoint, home: MileagePlace?, last: Last?, quietUntil: Date? = nil) -> Step {
        if let quietUntil, point.at < quietUntil { return .skip }
        if let home, home.contains(point) {
            return last?.cleared == true ? .skip : .clear
        }
        guard point.accuracy >= 0, point.accuracy <= worstAccuracy else { return .skip }
        guard let last, let lat = last.lat, let lon = last.lon, !last.cleared else {
            return send(point)
        }
        let since = point.at.timeIntervalSince(last.at)
        if since < soonest { return .skip }
        if MileageMath.meters(lat, lon, point.lat, point.lon) >= moved || since >= refresh { return send(point) }
        return .skip
    }

    private static func send(_ point: GeoPoint) -> Step {
        .send(lat: round4(point.lat), lon: round4(point.lon), accuracy: point.accuracy >= 0 ? point.accuracy.rounded() : nil)
    }

    public static func args(_ step: Step) -> JSONValue? {
        guard case let .send(lat, lon, accuracy) = step else { return nil }
        var args: [String: JSONValue] = ["p_lat": .number(lat), "p_lon": .number(lon)]
        if let accuracy { args["p_accuracy"] = .number(accuracy) }
        return .object(args)
    }
}

/// The district's work hours for sharing, as the server sends them: {"start": 7, "end": 18, "weekends": false}.
public enum WorkHours {
    /// "7 AM to 6 PM, weekdays"
    public static func text(_ json: JSONValue?) -> String? {
        guard let json, let start = json["start"]?.number, let end = json["end"]?.number else { return nil }
        let days = json["weekends"]?.bool == true ? "every day" : "weekdays"
        return "\(hour(Int(start))) to \(hour(Int(end))), \(days)"
    }

    /// 0 is midnight, 12 is noon, 24 is midnight at the end of the day.
    public static func hour(_ h: Int) -> String {
        switch h {
        case 0, 24: return "midnight"
        case 12: return "noon"
        case 1..<12: return "\(h) AM"
        default: return "\(h - 12) PM"
        }
    }
}

/// What the server says about the person's own sharing (my_location_sharing).
public struct LocationSharing: Sendable, Equatable {
    /// Staff may share. Students, families and trustees may not.
    public var allowed: Bool
    public var reason: String?
    /// The district has the feature on.
    public var districtOn: Bool
    /// The person chose to share.
    public var on: Bool
    /// Work hours, as the district set them ("7 AM to 6 PM, weekdays").
    public var hours: String?
    public var inHours: Bool
    /// The person's own supervisor, by name.
    public var supervisor: String?
    /// The person supervises someone, so the staff map is theirs to open.
    public var seesStaff: Bool

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        districtOn = json["district_on"]?.bool ?? false
        on = json["on"]?.bool ?? false
        hours = WorkHours.text(json["hours"])
        inHours = json["in_hours"]?.bool ?? false
        supervisor = json["supervisor"]?.string
        seesStaff = json["sees_staff"]?.bool ?? false
    }

    /// Who will see it, in one sentence for the switch.
    public var whoSees: String {
        let boss = supervisor.map { "\($0) and the people above them" } ?? "your supervisor and the people above them"
        return "When it's on, \(boss) can see where your phone was last, during work hours\(hours.map { " (\($0))" } ?? ""). Never your home. Turn it off any time."
    }
}

/// The supervisor's map: staff in their own reporting line who chose to share, last position only (staff_map).
public struct StaffMap: Sendable, Equatable {
    public struct Person: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var title: String?
        public var lat: Double
        public var lon: Double
        public var accuracy: Double?
        /// How long ago the phone sent it.
        public var minutes: Int
    }

    public var allowed: Bool
    public var reason: String?
    public var inLine: Int
    public var sharing: Int
    public var hours: String?
    public var inHours: Bool
    public var people: [Person]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        inLine = Int(json["in_line"]?.number ?? 0)
        sharing = Int(json["sharing"]?.number ?? 0)
        hours = WorkHours.text(json["hours"])
        inHours = json["in_hours"]?.bool ?? false
        people = (json["staff"]?.array ?? []).compactMap { row in
            guard let id = row["person"]?.string, let lat = row["lat"]?.number, let lon = row["lon"]?.number else { return nil }
            return Person(id: id, name: row["name"]?.string ?? "", title: row["title"]?.string, lat: lat, lon: lon,
                          accuracy: row["accuracy"]?.number, minutes: Int(row["minutes"]?.number ?? 0))
        }
    }

    /// "Just now", "12 minutes ago", "2 hours ago"
    public static func ago(_ minutes: Int) -> String {
        if minutes < 2 { return "Just now" }
        if minutes < 60 { return "\(minutes) minutes ago" }
        let hours = minutes / 60
        return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
    }
}
