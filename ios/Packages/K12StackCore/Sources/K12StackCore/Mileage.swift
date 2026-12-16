import Foundation

// Mileage the phone tracks for work driving (docs/work-orders/2026-12-15-app-mileage.md).
//
// Each person chooses it in Settings, and it is off until they do. They set their own home and base. The route stays
// on this phone: the server gets one line per day, the date, the miles and a short description, and only after the
// person approves that day on the decision card (log_tracked_mileage, Core 0230). Nothing here holds a district rule:
// the rate, the account and whether the commute counts come from the server (my_mileage).

/// One reading of where the phone is. Kept only while a trip is open, then thrown away.
public struct GeoPoint: Codable, Sendable, Equatable {
    public var lat: Double
    public var lon: Double
    public var at: Date
    /// How far off the reading may be, in meters. Negative: the phone does not know.
    public var accuracy: Double
    /// Meters a second. Negative: the phone does not know.
    public var speed: Double

    public init(lat: Double, lon: Double, at: Date, accuracy: Double = 10, speed: Double = -1) {
        self.lat = lat
        self.lon = lon
        self.at = at
        self.accuracy = accuracy
        self.speed = speed
    }
}

/// Home or the person's base (the campus or building they report to). Set by the person on this phone.
public struct MileagePlace: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case home, base

        public var label: String {
            switch self {
            case .home: return "Home"
            case .base: return "Base"
            }
        }
    }

    public var kind: Kind
    public var lat: Double
    public var lon: Double
    /// Meters. A reading this close counts as being there.
    public var radius: Double

    public init(kind: Kind, lat: Double, lon: Double, radius: Double = 200) {
        self.kind = kind
        self.lat = lat
        self.lon = lon
        self.radius = radius
    }

    public func contains(_ point: GeoPoint) -> Bool {
        MileageMath.meters(lat, lon, point.lat, point.lon) <= radius + max(0, min(point.accuracy, 65))
    }

    public static func at(_ point: GeoPoint, in places: [MileagePlace]) -> Kind? {
        places.first { $0.contains(point) }?.kind
    }
}

/// One drive: when it started and ended, how far, and whether it began or ended at home or base. No route.
public struct Trip: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var miles: Double
    public var from: MileagePlace.Kind?
    public var to: MileagePlace.Kind?
    /// The person marked it personal. It stays on the phone and is not claimed.
    public var leftOut: Bool

    public init(id: UUID = UUID(), start: Date, end: Date, miles: Double, from: MileagePlace.Kind?, to: MileagePlace.Kind?, leftOut: Bool = false) {
        self.id = id
        self.start = start
        self.end = end
        self.miles = miles
        self.from = from
        self.to = to
        self.leftOut = leftOut
    }

    /// Straight between home and base, either way: the commute.
    public var isCommute: Bool {
        (from == .home && to == .base) || (from == .base && to == .home)
    }
}

/// One day's trips and what the person did with them.
public struct MileageDay: Codable, Sendable, Equatable, Identifiable {
    public enum Status: String, Codable, Sendable {
        /// Waiting on the person's decision.
        case open
        /// Approved and sent to the server.
        case approved
    }

    /// The day, as 2026-12-15, in the phone's time zone.
    public var day: String
    public var trips: [Trip]
    public var status: Status
    /// The miles sent when it was approved.
    public var sentMiles: Double?
    /// The expense report the miles went on (ER-12).
    public var report: String?

    public var id: String { day }

    public init(day: String, trips: [Trip] = [], status: Status = .open, sentMiles: Double? = nil, report: String? = nil) {
        self.day = day
        self.trips = trips
        self.status = status
        self.sentMiles = sentMiles
        self.report = report
    }

    /// The trips that are claimed: not left out by the person, and not the commute unless the district counts it.
    public func claimed(countsCommute: Bool) -> [Trip] {
        trips.filter { !$0.leftOut && (countsCommute || !$0.isCommute) }
    }

    /// Claimed miles to a tenth, as the server keeps them.
    public func claimedMiles(countsCommute: Bool) -> Double {
        MileageMath.tenth(claimed(countsCommute: countsCommute).reduce(0) { $0 + $1.miles })
    }

    public var trackedMiles: Double { MileageMath.tenth(trips.reduce(0) { $0 + $1.miles }) }
}

public enum MileageMath {
    public static let metersPerMile = 1609.344

    /// Distance on the earth's surface, in meters.
    public static func meters(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let radius = 6_371_008.8
        let p1 = lat1 * .pi / 180
        let p2 = lat2 * .pi / 180
        let dp = (lat2 - lat1) * .pi / 180
        let dl = (lon2 - lon1) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * radius * atan2(sqrt(a), sqrt(max(0, 1 - a)))
    }

    public static func meters(_ a: GeoPoint, _ b: GeoPoint) -> Double {
        meters(a.lat, a.lon, b.lat, b.lon)
    }

    public static func tenth(_ miles: Double) -> Double {
        (miles * 10).rounded() / 10
    }

    /// 24.6
    public static func milesText(_ miles: Double) -> String {
        String(format: "%.1f", tenth(miles))
    }

    /// $14.84
    public static func dollars(_ amount: Double) -> String {
        String(format: "$%.2f", (amount * 100).rounded() / 100)
    }

    /// 2026-12-15 in the calendar's time zone.
    public static func day(_ date: Date, calendar: Calendar = .current) -> String {
        PlainDates.iso(date, calendar)
    }

    /// Tuesday, December 15
    public static func dayTitle(_ day: String, calendar: Calendar = .current) -> String {
        guard let date = date(day, calendar: calendar) else { return day }
        let format = DateFormatter()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.locale = Locale(identifier: "en_US")
        format.dateFormat = "EEEE, MMMM d"
        return format.string(from: date)
    }

    /// The day's midnight, from 2026-12-15.
    public static func date(_ day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// 8:02 AM
    public static func time(_ date: Date, calendar: Calendar = .current) -> String {
        let format = DateFormatter()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.locale = Locale(identifier: "en_US")
        format.dateFormat = "h:mm a"
        return format.string(from: date)
    }
}

/// Turns readings into trips. A trip starts when the phone moves at driving speed or leaves where it was resting,
/// and ends when it has stayed put for a few minutes. Readings that are too rough, or jumps no car could make, are
/// left out. It keeps only the open trip's first and last reading and its running distance, never the route.
public struct TripBuilder: Codable, Sendable, Equatable {
    struct Open: Codable, Sendable, Equatable {
        var start: Date
        var from: MileagePlace.Kind?
        var last: GeoPoint
        var meters: Double
        var lastMoving: Date
    }

    /// Readings rougher than this are not used.
    public static let roughest = 65.0
    /// Driving speed, in meters a second (about 10 miles an hour).
    public static let drivingSpeed = 4.5
    /// Moved this far from where it rested: a trip has begun, even with no speed reading.
    public static let leftAfter = 400.0
    /// Faster than any car (about 155 miles an hour): a bad reading.
    public static let impossibleSpeed = 70.0
    /// Still for this long: the trip is over. Sooner at home or base.
    public static let stoppedAfter: TimeInterval = 5 * 60
    public static let stoppedAtPlaceAfter: TimeInterval = 2 * 60
    /// Trips shorter than this are dropped: moving the car in a parking lot.
    public static let shortest = 0.2

    var open: Open?
    var resting: GeoPoint?

    public init() {}

    public var isDriving: Bool { open != nil }

    /// Takes one reading. Returns a trip when this reading finished one.
    public mutating func add(_ point: GeoPoint, places: [MileagePlace]) -> Trip? {
        guard point.accuracy >= 0, point.accuracy <= Self.roughest else { return nil }
        guard var trip = open else {
            guard let rest = resting, point.at > rest.at else {
                resting = point
                return nil
            }
            let moved = MileageMath.meters(rest, point)
            let fast = point.speed >= Self.drivingSpeed
            if fast || moved >= Self.leftAfter {
                let seconds = point.at.timeIntervalSince(rest.at)
                let jump = seconds > 0 && moved / seconds > Self.impossibleSpeed
                open = Open(start: rest.at, from: MileagePlace.at(rest, in: places), last: point,
                            meters: jump ? 0 : moved, lastMoving: point.at)
                if jump { open?.start = point.at }
            } else {
                resting = point
            }
            return nil
        }
        guard point.at > trip.last.at else { return nil }
        let step = MileageMath.meters(trip.last, point)
        let seconds = point.at.timeIntervalSince(trip.last.at)
        if step / seconds > Self.impossibleSpeed { return nil }
        trip.meters += step
        if point.speed >= 1.5 || step > 50 { trip.lastMoving = point.at }
        trip.last = point
        open = trip
        let still = point.at.timeIntervalSince(trip.lastMoving)
        let place = MileagePlace.at(point, in: places)
        if still >= Self.stoppedAfter || (place != nil && still >= Self.stoppedAtPlaceAfter) {
            return close(at: point, to: place)
        }
        return nil
    }

    /// No reading came for a while (the phone paused updates while parked). Ends an open trip that has been still.
    public mutating func idle(now: Date, places: [MileagePlace]) -> Trip? {
        guard let trip = open, now.timeIntervalSince(trip.lastMoving) >= Self.stoppedAfter else { return nil }
        return close(at: trip.last, to: MileagePlace.at(trip.last, in: places))
    }

    /// The person turned tracking off: whatever was open ends where it was last seen.
    public mutating func finish(places: [MileagePlace]) -> Trip? {
        guard let trip = open else { return nil }
        return close(at: trip.last, to: MileagePlace.at(trip.last, in: places))
    }

    private mutating func close(at point: GeoPoint, to place: MileagePlace.Kind?) -> Trip? {
        guard let trip = open else { return nil }
        open = nil
        resting = point
        let miles = trip.meters / MileageMath.metersPerMile
        guard miles >= Self.shortest else { return nil }
        return Trip(start: trip.start, end: max(trip.lastMoving, trip.start), miles: miles, from: trip.from, to: place)
    }
}

/// What the district says about mileage, from my_mileage. The phone decides nothing here.
public struct MileageDistrict: Sendable, Equatable {
    public var allowed: Bool
    public var ready: Bool
    public var reason: String?
    public var rate: Double?
    public var account: String?
    public var countsCommute: Bool
    public var today: String?
    public var openReport: OpenReport?
    /// Days already sent, so a day approved on another phone is not asked again.
    public var sentDays: [String: Double]
    /// The month's report goes for approval by itself after the month ends (Core 0232). False on an older server,
    /// where the person sends it.
    public var autoSend: Bool

    public struct OpenReport: Sendable, Equatable {
        public var id: String
        public var status: String
        public var month: String
        public var days: Int
        public var miles: Double
        public var amount: Double
        /// The day a draft goes to the supervisor by itself (2026-12-03), from the server (Core 0232). Nil once it
        /// is sent, and for a report that came back to the person, which waits for them to send it again.
        public var sendsOn: String?

        public var isDraft: Bool { status == "Draft" }
        public var isReturned: Bool { status == "Returned" }
        /// The person can send it now: a draft early, or a returned report again.
        public var canSend: Bool { (isDraft || isReturned) && days > 0 }
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        ready = json["ready"]?.bool ?? false
        reason = json["reason"]?.string
        rate = json["rate"]?.number
        account = json["account"]?.string
        countsCommute = json["counts_commute"]?.bool ?? false
        today = json["today"]?.string
        if let report = json["open_report"], let id = report["id"]?.string {
            openReport = OpenReport(id: id, status: report["status"]?.string ?? "Draft", month: report["month"]?.string ?? "",
                                    days: Int(report["days"]?.number ?? 0), miles: report["miles"]?.number ?? 0,
                                    amount: report["amount"]?.number ?? 0, sendsOn: report["sends_on"]?.string)
        }
        autoSend = json["auto_send"]?.bool ?? false
        var sent: [String: Double] = [:]
        for row in json["days"]?.array ?? [] {
            if let on = row["on"]?.string { sent[on] = row["miles"]?.number ?? 0 }
        }
        sentDays = sent
    }

    /// When the server could not be asked: nothing is claimed until it can be.
    public static func unknown(_ reason: String) -> MileageDistrict {
        var district = MileageDistrict(json: .object(["allowed": .bool(false)]))
        district.reason = reason
        return district
    }

    /// December 2026
    public static func monthTitle(_ month: String) -> String {
        guard let date = MileageMath.date(String(month.prefix(10))) else { return month }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US")
        format.dateFormat = "MMMM yyyy"
        return format.string(from: date)
    }
}

/// The end-of-day card: what was tracked, what will be claimed and why, and Approve, Hold or Decline.
public enum MileageReview {
    public static func description(for trips: [Trip]) -> String {
        trips.count == 1 ? "Driving for work (1 trip, tracked on iPhone)" : "Driving for work (\(trips.count) trips, tracked on iPhone)"
    }

    public static func card(for day: MileageDay, district: MileageDistrict, today: String, calendar: Calendar = .current) -> CheckCard {
        let miles = day.claimedMiles(countsCommute: district.countsCommute)
        let commute = day.trips.filter { !$0.leftOut && $0.isCommute }
        let leftOut = day.trips.filter(\.leftOut)

        var lines = [
            CheckLine(label: "Day", value: MileageMath.dayTitle(day.day, calendar: calendar)),
            CheckLine(label: "Tracked", value: "\(day.trips.count == 1 ? "1 trip" : "\(day.trips.count) trips"), \(MileageMath.milesText(day.trackedMiles)) miles"),
            CheckLine(label: "To claim", value: "\(MileageMath.milesText(miles)) miles"),
        ]
        if let rate = district.rate {
            lines.append(CheckLine(label: "Rate", value: "\(MileageMath.dollars(rate)) a mile"))
            lines.append(CheckLine(label: "Amount", value: MileageMath.dollars(MileageMath.tenth(miles) * rate)))
        }
        if let report = district.openReport {
            lines.append(CheckLine(label: "Report", value: "\(report.id), \(MileageDistrict.monthTitle(report.month)), \(report.status.lowercased())"))
        }

        var reasons: [CheckReason] = []
        if let first = day.trips.map(\.start).min(), let last = day.trips.map(\.end).max() {
            reasons.append(CheckReason(name: "Tracked on this phone", ok: true,
                                       text: "\(day.trips.count == 1 ? "1 trip" : "\(day.trips.count) trips") between \(MileageMath.time(first, calendar: calendar)) and \(MileageMath.time(last, calendar: calendar)). The route stays on this phone."))
        }
        if !commute.isEmpty {
            reasons.append(CheckReason(name: "Commute", ok: district.countsCommute ? true : nil,
                                       text: district.countsCommute
                                           ? "Your district counts driving between home and base, so \(commute.count == 1 ? "that trip is" : "those \(commute.count) trips are") claimed."
                                           : "\(commute.count == 1 ? "1 trip" : "\(commute.count) trips") between home and your base \(commute.count == 1 ? "is" : "are") left out, as your district's travel policy does not count the commute.",
                                       fix: district.countsCommute ? nil : "Tap a trip to see it. Ask Finance if a trip should count."))
        }
        if !leftOut.isEmpty {
            reasons.append(CheckReason(name: "Left out by you", ok: true,
                                       text: "\(leftOut.count == 1 ? "1 trip" : "\(leftOut.count) trips") you marked personal stay on this phone."))
        }
        if day.day == today {
            reasons.append(CheckReason(name: "Day not over", ok: nil,
                                       text: "Today isn't over. Approving now sends the miles so far. If you drive again today, approving again replaces them."))
        }
        if let sent = district.sentDays[day.day] {
            reasons.append(CheckReason(name: "Sent before", ok: nil,
                                       text: "\(MileageMath.milesText(sent)) miles for this day are already on your report. Approving replaces them."))
        }
        if district.allowed {
            reasons.append(CheckReason(name: "District mileage rate", ok: district.rate != nil,
                                       text: district.rate.map { "\(MileageMath.dollars($0)) a mile, set by your district." } ?? "Your district has not set its mileage rate yet.",
                                       fix: district.rate == nil ? "Finance sets it in K12 Stack settings." : nil))
            reasons.append(CheckReason(name: "Account", ok: district.account != nil || district.ready,
                                       text: district.account.map { "Charged to \($0)." } ?? "Your district has not chosen the account that pays tracked mileage.",
                                       fix: district.ready ? nil : "Finance sets it in K12 Stack settings."))
        } else {
            reasons.append(CheckReason(name: "District", ok: false, text: district.reason ?? "K12 Stack could not be asked about mileage."))
        }
        if miles < 0.1 {
            reasons.append(CheckReason(name: "Miles", ok: false, text: "There are no miles to claim for this day."))
        }

        let blocked = !district.allowed || !district.ready || miles < 0.1
        let look = reasons.contains { $0.ok == nil }
        let tone = blocked ? "bad" : (look ? "warn" : "ok")
        let verdict = blocked ? "Can't be claimed yet" : (look ? "Check before approving" : "Ready to claim")
        let summary: String
        if blocked {
            summary = miles < 0.1 ? "Nothing on this day counts as work driving. You can clear it." : (district.reason ?? "Your district isn't ready for tracked mileage yet. Hold keeps the day here.")
        } else if let rate = district.rate {
            summary = "\(MileageMath.milesText(miles)) miles, \(MileageMath.dollars(MileageMath.tenth(miles) * rate)), on your mileage report. Nothing goes to your supervisor until you send the report."
        } else {
            summary = "\(MileageMath.milesText(miles)) miles on your mileage report."
        }
        return CheckCard(title: "Approve your mileage", lines: lines, verdict: verdict, tone: tone, summary: summary, reasons: reasons)
    }

    public static func decision(for day: MileageDay, district: MileageDistrict, today: String) -> Decision {
        let miles = day.claimedMiles(countsCommute: district.countsCommute)
        let amount = district.rate.map { " (\(MileageMath.dollars(MileageMath.tenth(miles) * $0)))" } ?? ""
        let canSend = district.allowed && district.ready && miles >= 0.1
        var options = [
            Decision.Option(choice: .hold, label: "Hold", effect: "Keeps the day on your list. Nothing is sent.", call: nil),
            Decision.Option(choice: .decline, label: "Decline",
                            effect: "Clears this day's trips from your phone. Nothing is sent, and nothing is claimed for the day.", call: nil),
        ]
        if canSend {
            options.insert(Decision.Option(choice: .approve, label: "Approve",
                                           effect: "Adds \(MileageMath.milesText(miles)) miles\(amount) to your mileage report for the month. Nothing goes to your supervisor until you send the report.",
                                           call: .log_tracked_mileage), at: 0)
        }
        let recommended: Decision.Choice
        if !canSend {
            recommended = miles < 0.1 && district.allowed ? .decline : .hold
        } else {
            recommended = day.day == today ? .hold : .approve
        }
        let note = canSend ? nil : "Approve shows once your district has set its mileage rate and account."
        return Decision(options: options, recommended: recommended, note: district.allowed && !district.ready ? note : nil)
    }

    public static func args(for day: MileageDay, district: MileageDistrict) -> JSONValue {
        let claimed = day.claimed(countsCommute: district.countsCommute)
        return .object([
            "p_on": .string(day.day),
            "p_miles": .number(day.claimedMiles(countsCommute: district.countsCommute)),
            "p_description": .string(description(for: claimed)),
        ])
    }

    public static func done(_ choice: Decision.Choice, report: String?) -> String {
        switch choice {
        case .approve: return report.map { "Approved. The miles are on \($0)." } ?? "Approved. The miles are on your mileage report."
        case .hold: return "Held. It stays on your list."
        case .decline: return "Cleared. Nothing was sent for this day."
        }
    }

    /// The days waiting on the person: open, with trips, and not today unless today is over for them.
    public static func waiting(_ days: [MileageDay]) -> [MileageDay] {
        days.filter { $0.status == .open && !$0.trips.isEmpty }.sorted { $0.day < $1.day }
    }
}
