import Foundation

// CarPlay (Transportation 0279, 0246; Facilities 0233, 0277).
//
// Thomas, 2026-12-20: "Car play should support routing and student ridership in Transportaion and anything else a
// bus driver would need. It should also support Maintenace and IT technicians. Offering route to the site, your
// calendar or list of tasks, and work order history. It should be able to talk to me about troubleshooting ideas and
// standard operating procedures related to the job."
//
// What the car's screen may show is decided here, so it can be tested without a car:
// - A school bus driver may not use a wireless device while the bus has a minor aboard unless the bus is stopped
//   (Texas Transportation Code 545.425(c)); use for the driver's duties in a manner like a two-way radio is allowed
//   (545.425(e-1)). While the bus moves, CarPlay shows one screen built only from counts: the next stop, its time and
//   how many riders it has, read aloud on one tap. Names, the stop list and reports appear only when it is stopped.
// - A technician drives a district truck (545.4251): today's work orders, where a tap opens Apple Maps, and safety
//   reminders read aloud. Work order history and a procedure's steps show only when stopped.
// - Apple's driving task category: at most 12 items in a list, 3 levels deep, data refreshed at most every 10 seconds
//   and places at most every 60 seconds. No message, mail or note text, and never "pick up the phone".
// - Safety and how-to help is the district's own procedure (facilities.procedure, 0277), read on the server with no AI.

/// Apple's limits for a driving task app, and the one way a list is cut to fit them.
public enum CarPlayLimits {
    /// Items in one list template, counting every section.
    public static let listItems = 12
    /// Rows on an information template.
    public static let informationItems = 10
    /// Templates deep, counting the first.
    public static let depth = 3
    /// The shortest wait between two reads of the same data.
    public static let dataEvery: TimeInterval = 10
    /// The shortest wait between two reads of places (stops and campuses).
    public static let placesEvery: TimeInterval = 60

    /// The first items that fit, leaving room for the fixed rows a list also shows.
    public static func cap<T>(_ items: [T], leaving fixed: Int = 0, limit: Int = listItems) -> [T] {
        let room = max(0, limit - max(0, fixed))
        return Array(items.prefix(room))
    }
}

// MARK: Moving or stopped

/// One reading of how fast the phone is moving. The reading itself never leaves the phone.
public struct MotionSample: Sendable, Equatable {
    /// Meters a second. Nil or negative: the phone does not know.
    public var speed: Double?
    /// The system says the phone has stopped moving.
    public var stationary: Bool
    public var at: Date

    public init(speed: Double?, stationary: Bool = false, at: Date) {
        self.speed = speed
        self.stationary = stationary
        self.at = at
    }
}

/// Moving is above about 2 meters a second, or not knowing: the safe side for a bus with children aboard.
public enum Motion {
    public static let movingAbove: Double = 2
    /// A reading older than this says nothing, so the vehicle counts as moving.
    public static let staleAfter: TimeInterval = 30
    /// How long the vehicle stays still before the stopped screens open, so they don't flicker at a light.
    public static let settleAfter: TimeInterval = 5

    public static func isMoving(speed: Double?) -> Bool {
        guard let speed, speed.isFinite, speed >= 0 else { return true }
        return speed > movingAbove
    }

    public static func isMoving(_ sample: MotionSample?, now: Date) -> Bool {
        guard let sample else { return true }
        if sample.stationary { return false }
        if now.timeIntervalSince(sample.at) > staleAfter { return true }
        return isMoving(speed: sample.speed)
    }
}

/// Moving takes effect at once. Stopped takes effect once the vehicle has been still for a few seconds, or at once
/// when the system says it is stationary. It starts as moving.
public struct MotionGate: Sendable, Equatable {
    public private(set) var moving: Bool = true
    private var stillSince: Date?

    public init() {}

    @discardableResult
    public mutating func update(_ sample: MotionSample?, now: Date) -> Bool {
        if Motion.isMoving(sample, now: now) {
            moving = true
            stillSince = nil
            return moving
        }
        let since: Date = stillSince ?? now
        stillSince = since
        if sample?.stationary == true || now.timeIntervalSince(since) >= Motion.settleAfter {
            moving = false
        }
        return moving
    }
}

// MARK: Times

public enum CarPlayClock {
    /// "07:05" → 425. Nil when it is not a time of day.
    public static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count >= 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        return hour * 60 + minute
    }

    public static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    /// 425 → "7:05 AM".
    public static func said(minutes: Int) -> String {
        let hour24: Int = ((minutes / 60) % 24 + 24) % 24
        let minute: Int = ((minutes % 60) + 60) % 60
        let half: String = hour24 < 12 ? "AM" : "PM"
        let hour12: Int = hour24 % 12 == 0 ? 12 : hour24 % 12
        let padded: String = minute < 10 ? "0\(minute)" : "\(minute)"
        return "\(hour12):\(padded) \(half)"
    }

    /// "07:05" → "7:05 AM". Anything else as it came.
    public static func said(_ text: String) -> String {
        if let value = minutes(text) { return said(minutes: value) }
        return text
    }
}

// MARK: Words

/// One row on a CarPlay screen.
public struct CarPlayLine: Sendable, Equatable {
    public let title: String
    public let detail: String

    public init(title: String, detail: String = "") {
        self.title = title
        self.detail = detail
    }
}

/// A screen's words: a title, its rows, and what is read aloud.
public struct CarPlayScreen: Sendable, Equatable {
    public let title: String
    public let lines: [CarPlayLine]
    public let spoken: String
}

public enum CarPlayWords {
    public static let nothingTitle = "Nothing today"
    public static let nothingToday = "CarPlay shows bus runs and work orders, and nothing is assigned today."
    public static let problemTitle = "K12 Stack"
    /// A driver's report while stopped: there is no server step for it on the phone, so it goes by radio.
    public static let reportByRadio = "To report a problem, call dispatch on the radio."
    public static let noDirections = "No map point or address is on record for this place."

    public static func riders(_ count: Int) -> String {
        switch count {
        case ..<1: return "No riders"
        case 1: return "1 rider"
        default: return "\(count) riders"
        }
    }

    /// Why CarPlay has nothing to show. It never asks anyone to pick up the phone.
    public static func problem(_ error: ServerError) -> String {
        switch error {
        case .notSetUp: return "K12 Stack is not set up on this iPhone yet."
        case .signedOut: return "K12 Stack is not signed in on this iPhone."
        case .transport: return "K12 Stack could not be reached. It tries again in a minute."
        case .rejected, .unreadable: return "K12 Stack could not load this just now. It tries again in a minute."
        }
    }
}

// MARK: A bus driver

/// One stop of a run (tr_my_run_stops, 0279): when, where and how many riders. Never who.
public struct RunStop: Sendable, Equatable, Identifiable {
    public let seq: Int
    public let id: String
    public let name: String
    /// "HH:MM", the district's own clock.
    public let at: String
    public let latitude: Double?
    public let longitude: Double?
    public let riders: Int

    public init(seq: Int, id: String, name: String, at: String, latitude: Double? = nil, longitude: Double? = nil, riders: Int = 0) {
        self.seq = seq
        self.id = id
        self.name = name
        self.at = at
        self.latitude = latitude
        self.longitude = longitude
        self.riders = riders
    }

    public var minutes: Int? { CarPlayClock.minutes(at) }
    public var time: String { CarPlayClock.said(at) }

    /// The stop's name, or its place in the run when it has none.
    public var label: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Stop \(seq)" : trimmed
    }

    /// Apple Maps driving directions to the stop's map point. Only the point goes to Maps, not the stop's name,
    /// because a stop can be a rider's own address.
    public var mapsURL: URL? {
        Campus(key: id, name: "Bus stop", latitude: latitude, longitude: longitude).mapsURL
    }
}

/// The stops of one run today, in order (tr_my_run_stops, 0279).
public struct RunStops: Sendable, Equatable, Identifiable {
    public let allowed: Bool
    public let reason: String?
    public let id: String
    public let day: String
    public let name: String
    public let direction: String
    public let stops: [RunStop]

    public init(json: JSONValue, run: String = "") {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["run"]?.text ?? run
        day = json["day"]?.text ?? ""
        name = json["name"]?.string ?? ""
        direction = json["direction"]?.string ?? ""
        let rows: [JSONValue] = json["stops"]?.array ?? []
        let read: [RunStop] = rows.compactMap { row in
            guard let stop = row["stop"]?.text, !stop.isEmpty else { return nil }
            return RunStop(seq: Int(row["seq"]?.number ?? 0), id: stop, name: row["name"]?.string ?? "",
                           at: row["at"]?.string ?? "", latitude: row["lat"]?.number, longitude: row["lng"]?.number,
                           riders: Int(row["riders"]?.number ?? 0))
        }
        stops = read.sorted { $0.seq < $1.seq }
    }

    public static func args(_ run: String) -> JSONValue {
        .object(["p_run": .string(run)])
    }

    /// Riders get on going to school and off coming home.
    public var pickingUp: Bool { direction != "From school" }
    public var ridersHeading: String { pickingUp ? "Getting on" : "Getting off" }
    public var ridersVerb: String { pickingUp ? "getting on" : "getting off" }
    public var totalRiders: Int { stops.reduce(0) { $0 + $1.riders } }

    /// The next stop by the clock: the first one at or after this minute. Nil once the last stop's time has passed.
    public func next(at minute: Int) -> RunStop? {
        stops.first { stop in (stop.minutes ?? -1) >= minute }
    }

    /// The stops still ahead, from the next one; the last ones once the run is over.
    public func ahead(at minute: Int, limit: Int) -> [RunStop] {
        let room = max(0, limit)
        guard let upcoming = next(at: minute), let index = stops.firstIndex(of: upcoming) else {
            return Array(stops.suffix(room))
        }
        return Array(stops[index...].prefix(room))
    }
}

/// Who rides a run (tr_run_riders, 0246). CarPlay asks for it only while the bus is stopped.
public struct RunRiders: Sendable, Equatable {
    public struct Rider: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
    }

    public let allowed: Bool
    public let reason: String?
    public let run: String
    public let riders: [Rider]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        run = json["run"]?.text ?? ""
        let rows: [JSONValue] = json["riders"]?.array ?? []
        riders = rows.compactMap { row in
            guard let student = row["student"]?.text else { return nil }
            return Rider(id: student, name: row["name"]?.string ?? "Name not shared")
        }
    }

    /// "12 of 30 shown" when the list is cut, otherwise nil.
    public func shownNote(limit: Int = CarPlayLimits.listItems) -> String? {
        riders.count > limit ? "\(limit) of \(riders.count) shown" : nil
    }
}

/// What a bus driver sees. The moving screen is built from counts and stop names only: it has no way to reach a name.
public enum DriverDay {
    public static let movingTitle = "The bus is moving"

    /// The run to talk about now: the one whose next stop comes soonest.
    public static func current(_ runs: [RunStops], at minute: Int) -> RunStops? {
        let open = runs.filter { $0.allowed && $0.next(at: minute) != nil }
        return open.min { first, second in
            (first.next(at: minute)?.minutes ?? Int.max) < (second.next(at: minute)?.minutes ?? Int.max)
        }
    }

    /// The one screen a driver sees while the bus moves: the next stop, its time and its rider count.
    public static func moving(_ run: RunStops?, at minute: Int) -> CarPlayScreen {
        guard let run, let stop = run.next(at: minute) else {
            return CarPlayScreen(title: movingTitle,
                                 lines: [CarPlayLine(title: "Next stop", detail: "No more stops today")],
                                 spoken: "No more stops on today's runs.")
        }
        let count: String = CarPlayWords.riders(stop.riders)
        return CarPlayScreen(title: movingTitle,
                             lines: [CarPlayLine(title: "Next stop", detail: stop.label),
                                     CarPlayLine(title: "Time", detail: stop.time),
                                     CarPlayLine(title: run.ridersHeading, detail: count)],
                             spoken: spoken(stop, in: run))
    }

    /// Short, like a radio call: "Next stop, Oak and Main, at 7:05 AM. 3 riders getting on."
    public static func spoken(_ stop: RunStop, in run: RunStops) -> String {
        let count: String = CarPlayWords.riders(stop.riders)
        return "Next stop, \(stop.label), at \(stop.time). \(count) \(run.ridersVerb)."
    }

    /// A run on the stopped list: "Riverbend north, morning" / "To school, 14 riders".
    public static func runLine(_ run: RunStops) -> CarPlayLine {
        let title: String = run.name.isEmpty ? "Today's run" : run.name
        let count: String = CarPlayWords.riders(run.totalRiders)
        let detail: String = run.direction.isEmpty ? count : "\(run.direction), \(count.lowercased())"
        return CarPlayLine(title: title, detail: detail)
    }

    /// A stop on the stopped list: "7:05 AM, Oak and Main" / "3 riders getting on".
    public static func stopLine(_ stop: RunStop, in run: RunStops) -> CarPlayLine {
        let count: String = CarPlayWords.riders(stop.riders)
        return CarPlayLine(title: "\(stop.time), \(stop.label)", detail: "\(count) \(run.ridersVerb)")
    }

    /// One stop's own screen, while stopped.
    public static func stopScreen(_ stop: RunStop, in run: RunStops) -> CarPlayScreen {
        let count: String = CarPlayWords.riders(stop.riders)
        return CarPlayScreen(title: stop.label,
                             lines: [CarPlayLine(title: "Time", detail: stop.time),
                                     CarPlayLine(title: run.ridersHeading, detail: count),
                                     CarPlayLine(title: "Run", detail: runLine(run).title)],
                             spoken: spoken(stop, in: run))
    }
}

// MARK: A technician

/// A district procedure for a job (facilities.procedure through answer_step, 0277): safety reminders first, then
/// the steps. Read on the server from the district's own words; no AI is used.
public struct ProcedureHelp: Sendable, Equatable {
    public let found: Bool
    public let safety: [String]
    public let steps: [CarPlayLine]
    public let say: String

    public init(reply: JSONValue) {
        let answer: JSONValue = reply["answer"] ?? .null
        let rows: [JSONValue] = answer["rows"]?.array ?? []
        safety = rows.compactMap { row in
            guard row["label"]?.string == "Safety", let value = row["value"]?.string else { return nil }
            return value
        }
        steps = rows.compactMap { row in
            guard let label = row["label"]?.string, label != "Safety", let value = row["value"]?.string else { return nil }
            return CarPlayLine(title: label, detail: value)
        }
        say = answer["say"]?.string ?? reply["reason"]?.string ?? ""
        found = !rows.isEmpty
    }

    /// The arguments for answer_step: the job in a few words (the work order's title and trade).
    public static func args(words: String) -> JSONValue {
        let tidy: String = words.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return .object(["p_key": .string("facilities.procedure"), "p_op": .string("answer"),
                        "p_args": .object(["facts": .object(["procedure": .string(tidy)])])])
    }

    public static func args(for order: WorkOrder) -> JSONValue {
        args(words: "\(order.title) \(order.category)")
    }

    /// Read aloud while driving: the safety reminders only.
    public var spokenSafety: String {
        if !safety.isEmpty { return "Safety first: " + safety.joined(separator: " ") }
        if !found {
            let words = say.trimmingCharacters(in: .whitespacesAndNewlines)
            return words.isEmpty ? "Your district has no procedure for this job yet." : words
        }
        return "Your district's procedure for this job has no safety reminders."
    }

    /// Read aloud while stopped: the whole procedure, as the district wrote it.
    public var spokenAll: String {
        let words = say.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty ? spokenSafety : words
    }

    /// The rows of the stopped screen: each safety reminder, then each step, cut to fit.
    public var lines: [CarPlayLine] {
        let all: [CarPlayLine] = safety.map { CarPlayLine(title: "Safety", detail: $0) } + steps
        if all.isEmpty { return [CarPlayLine(title: "No procedure", detail: spokenSafety)] }
        return CarPlayLimits.cap(all, limit: CarPlayLimits.informationItems)
    }
}

/// What a Maintenance or IT technician sees.
public enum TechnicianDay {
    /// Today's list: open work orders in the server's order (by due time).
    public static func today(_ list: WorkOrderList) -> [WorkOrder] { list.open }

    /// Work order history: the ones finished this week.
    public static func history(_ list: WorkOrderList) -> [WorkOrder] { list.finished }

    /// A row while moving: the number and the campus. The title is read on a stopped screen.
    public static func movingLine(_ order: WorkOrder) -> CarPlayLine {
        let campus: String = order.campus?.name ?? "No campus on record"
        let detail: String = order.deadline.isEmpty ? order.priority : order.deadline
        return CarPlayLine(title: "\(order.id), \(campus)", detail: detail)
    }

    /// A row while stopped: the number and title, then where.
    public static func stoppedLine(_ order: WorkOrder) -> CarPlayLine {
        let place: String = order.place.isEmpty ? "No campus on record" : order.place
        let due: String = order.deadline
        let detail: String = due.isEmpty ? place : "\(place), \(due.lowercased())"
        return CarPlayLine(title: "\(order.id), \(order.title)", detail: detail)
    }

    /// A finished work order on the history list.
    public static func historyLine(_ order: WorkOrder, calendar: Calendar = .current) -> CarPlayLine {
        let place: String = order.place.isEmpty ? "No campus on record" : order.place
        var detail: String = place
        if let done = order.completedAt {
            let parts = calendar.dateComponents([.month, .day], from: done)
            if let month = parts.month, let day = parts.day { detail = "Finished \(month)/\(day), \(place)" }
        }
        return CarPlayLine(title: "\(order.id), \(order.title)", detail: detail)
    }

    /// Read aloud when directions open: which job, then its safety reminders.
    public static func spokenOnTheWay(_ order: WorkOrder, help: ProcedureHelp?) -> String {
        let campus: String = order.campus?.name ?? "a place with no campus on record"
        let opening: String = order.campus?.canGiveDirections == true
            ? "Directions to \(campus) are open in Maps."
            : "\(CarPlayWords.noDirections)"
        let safety: String = help?.spokenSafety ?? ""
        return [opening, "\(order.id), \(order.title).", safety].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

// MARK: Who sees what

/// Which tabs CarPlay offers, from what the server returned: a driver with runs today, a technician with work orders.
public struct CarPlayRoles: Sendable, Equatable {
    public let driver: Bool
    public let technician: Bool

    public init(driver: Bool, technician: Bool) {
        self.driver = driver
        self.technician = technician
    }

    public init(bus: MyBus?, workOrders: WorkOrderList?) {
        let runs: Int = bus?.runs.count ?? 0
        driver = (bus?.allowed ?? false) && runs > 0
        technician = workOrders?.allowed ?? false
    }

    public var none: Bool { !driver && !technician }
}
