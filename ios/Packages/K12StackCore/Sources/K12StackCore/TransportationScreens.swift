import Foundation

// Transportation's website screens on the phone (0286): Overview, Riders, Stops and routes, Map, Drivers, Fleet,
// Trips, Special transportation, Incidents and What the rules ask. Every screen reads the same server function the
// website reads (tr_overview, tr_riders, tr_routes, tr_map, tr_drivers, tr_fleet, tr_trips, tr_special, tr_incidents,
// tr_rules_overview and the rest), and every change is the stack's own function, which checks the person again.
// These are plain values parsed from the server's answers, and the pure helpers the screens and tests share: the
// words for each state, the groups a list falls into, and each action's form and arguments. No networking here.
//
// A rider's home, stop and plan needs open one rider at a time, with a reason the server keeps. Riders and Special
// transportation open student records, so the district's record notice comes first (record_notice, 0224).

// MARK: - Reading the server's answers

func trText(_ value: JSONValue?) -> String? {
    guard let value, !value.isBlank else { return nil }
    return value.text
}

func trInt(_ value: JSONValue?) -> Int {
    if let n = value?.number { return Int(n) }
    if let s = value?.string, let n = Double(s) { return Int(n) }
    return 0
}

func trDouble(_ value: JSONValue?) -> Double? {
    if let n = value?.number { return n }
    if let s = value?.string { return Double(s) }
    return nil
}

func trBool(_ value: JSONValue?) -> Bool { value?.bool ?? false }

func trChoices(_ value: JSONValue?, label: String = "name") -> [TRChoice] {
    (value?.array ?? []).compactMap { row in
        guard let id = trText(row["id"]) else { return nil }
        return TRChoice(id: id, label: row[label]?.string ?? "")
    }
}

func trStrings(_ value: JSONValue?) -> [String] {
    (value?.array ?? []).compactMap { $0.string }
}

/// "1 run" or "3 runs".
func trCount(_ n: Int, _ one: String, _ many: String) -> String {
    "\(n) \(n == 1 ? one : many)"
}

// MARK: - The record notice before a student record (0224)

/// The district's notice before a screen that opens a student record, as the website shows it (app/need-to-know.js).
/// The server logs the yes; the superintendent's reads stop at the record until it is given.
public struct TRRecordNotice: Sendable, Equatable {
    public var needsAck: Bool
    public var title: String
    public var text: String
    public var logged: String
    public var hours: Int

    public init(json: JSONValue) {
        needsAck = json["needs_ack"]?.bool ?? false
        title = json["title"]?.string ?? "Before you open a student education record"
        text = json["text"]?.string ?? ""
        logged = json["logged"]?.string ?? "Your acknowledgement is logged."
        hours = trInt(json["hours"])
    }

    /// The screens that show the notice first.
    public static let screens: Set<String> = ["Riders", "Special transportation"]

    public static let recordClass = "student"
    public static var args: JSONValue { .object(["p_class": .string(recordClass)]) }

    /// "Your acknowledgement is logged. You will be asked again after 12 hours."
    public var footer: String {
        hours > 0 ? "\(logged) You will be asked again after \(hours) hours." : logged
    }
}

// MARK: - One form for every action

/// A choice in a picker: the server's id and the words shown.
public struct TRChoice: Sendable, Hashable, Identifiable {
    public var id: String
    public var label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }

    /// The first choice of a picker that may be left empty.
    public static func none(_ label: String = "None") -> TRChoice { TRChoice(id: "", label: label) }
}

/// One field of an action's form. Its value is kept as text, as the website's form keeps it: a day is "2026-12-21",
/// a clock time "07:25", a moment an ISO time, a yes-or-no "Yes" or "No", and several choices their ids joined by ",".
public struct TRField: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case text
        case long
        case whole
        case decimal
        case day
        case clock
        case moment
        case pick([TRChoice])
        case many([TRChoice])
        case yesNo
    }

    public var id: String
    public var label: String
    public var kind: Kind
    public var value: String
    public var required: Bool
    public var help: String?

    public init(_ id: String, _ label: String, _ kind: Kind = .text, value: String = "", required: Bool = false, help: String? = nil) {
        self.id = id
        self.label = label
        self.kind = kind
        self.value = value
        self.required = required
        self.help = help
    }
}

/// An action's form: its fields, the server function it calls, the arguments it sends and what the person is told.
public struct TRForm: Sendable, Identifiable {
    public var title: String
    public var intro: String?
    public var fields: [TRField]
    public var submit: String
    public var call: ServerCall
    public var build: @Sendable ([String: String]) -> JSONValue
    public var said: @Sendable (JSONValue) -> String
    /// A check of its own beyond the required fields, such as an area's corners. Nil when it can go.
    public var check: (@Sendable ([String: String]) -> String?)?
    /// The form has a "lat" and a "lng" that an address or a corner can fill (tr_find_place).
    public var findsPlace = false

    public var id: String { title }

    public init(title: String, intro: String? = nil, fields: [TRField], submit: String, call: ServerCall,
                build: @escaping @Sendable ([String: String]) -> JSONValue,
                said: @escaping @Sendable (JSONValue) -> String = { _ in "Saved." },
                check: (@Sendable ([String: String]) -> String?)? = nil) {
        self.title = title
        self.intro = intro
        self.fields = fields
        self.submit = submit
        self.call = call
        self.build = build
        self.said = said
        self.check = check
    }

    /// The values the form opens with.
    public var start: [String: String] {
        Dictionary(uniqueKeysWithValues: fields.map { ($0.id, $0.value) })
    }

    /// What still stops it from being sent, first thing first. Nil when it can go.
    public func problem(_ values: [String: String]) -> String? {
        for field in fields {
            let value = (values[field.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty {
                if field.required { return "Fill in \(field.label.lowercased())." }
                continue
            }
            switch field.kind {
            case .whole:
                if Int(value.replacingOccurrences(of: ",", with: "")) == nil { return "\(field.label) is a whole number." }
            case .decimal:
                if Double(value.replacingOccurrences(of: ",", with: "")) == nil { return "\(field.label) is a number." }
            case .day:
                if TRForm.day(value) == nil { return "\(field.label) is a day." }
            default:
                break
            }
        }
        return check?(values)
    }

    /// The arguments, or nil while something is missing.
    public func args(_ values: [String: String]) -> JSONValue? {
        problem(values) == nil ? build(values) : nil
    }

    // Values as the server takes them.

    /// Trimmed text, or null when empty.
    public static func blank(_ value: String?) -> JSONValue {
        let text = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? .null : .string(text)
    }

    /// A number, or null when empty or not a number.
    public static func number(_ value: String?) -> JSONValue {
        let text = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "")
        guard let n = Double(text) else { return .null }
        return .number(n)
    }

    public static func yes(_ value: String?) -> JSONValue { .bool(value == "Yes") }

    /// "2026-12-21" as a day, or nil.
    public static func day(_ value: String) -> Date? {
        let reader = DateFormatter()
        reader.calendar = Calendar(identifier: .gregorian)
        reader.locale = Locale(identifier: "en_US_POSIX")
        reader.timeZone = TimeZone(identifier: "UTC")
        reader.dateFormat = "yyyy-MM-dd"
        guard value.count == 10, let date = reader.date(from: value) else { return nil }
        return date
    }

    /// The server's own refusal, or nil when it went through.
    public static func refusal(_ reply: JSONValue) -> String? {
        guard reply["allowed"]?.bool == false else { return nil }
        return reply["reason"]?.string ?? "K12 Stack did not do it. Nothing was changed."
    }
}

// MARK: - Overview (tr_overview)

public struct TROverview: Sendable, Equatable {
    /// One number on the dashboard, with the screen it opens.
    public struct Tile: Sendable, Equatable, Identifiable {
        public var title: String
        public var value: Int
        public var sub: String
        public var tone: String
        public var screen: String
        public var id: String { title }
    }

    public var allowed: Bool
    public var riders: Int
    public var assigned: Int
    public var unassigned: Int
    public var toReview: Int
    public var toConfirm: Int
    public var notAssessed: Int
    public var runs: Int
    public var runsOver: Int
    public var routes: Int
    public var routesNoDriver: Int
    public var routesNoVehicle: Int
    public var vehicles: Int
    public var vehiclesOut: Int
    public var beltsUnrecorded: Int
    public var drivers: Int
    public var stops: Int
    public var routesToCover: Int
    public var driversNotReady: Int
    public var failedToday: Int
    public var canConfirm: Bool
    public var sample: Bool
    public var capacityRule: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        riders = trInt(json["riders"])
        assigned = trInt(json["assigned"])
        unassigned = trInt(json["unassigned"])
        toReview = trInt(json["to_review"])
        toConfirm = trInt(json["to_confirm"])
        notAssessed = trInt(json["not_assessed"])
        runs = trInt(json["runs"])
        runsOver = trInt(json["runs_over"])
        routes = trInt(json["routes"])
        routesNoDriver = trInt(json["routes_no_driver"])
        routesNoVehicle = trInt(json["routes_no_vehicle"])
        vehicles = trInt(json["vehicles"])
        vehiclesOut = trInt(json["vehicles_out"])
        beltsUnrecorded = trInt(json["belts_unrecorded"])
        drivers = trInt(json["drivers"])
        stops = trInt(json["stops"])
        routesToCover = trInt(json["routes_to_cover"])
        driversNotReady = trInt(json["drivers_not_ready"])
        failedToday = trInt(json["inspections_failed_today"])
        canConfirm = trBool(json["can_confirm"])
        sample = trBool(json["sample"])
        capacityRule = json["capacity_rule"]?["asks"]?.string
    }

    public static let notYours = "Your role does not include the Transportation office screens."

    private static func tone(_ n: Int, _ bad: String) -> String { n > 0 ? bad : "ok" }

    /// The numbers, as the website's overview shows them.
    public var tiles: [Tile] {
        [
            Tile(title: "Riders with no run", value: unassigned, sub: "\(assigned) of \(riders) riders have a run",
                 tone: Self.tone(unassigned, "warn"), screen: "Riders"),
            Tile(title: "For a person to look at", value: toReview, sub: "A campus change or a reviewed court order",
                 tone: Self.tone(toReview, "bad"), screen: "Riders"),
            Tile(title: "Waiting to be confirmed", value: toConfirm, sub: "\(notAssessed) riders not assessed yet",
                 tone: Self.tone(toConfirm, "warn"), screen: "Riders"),
            Tile(title: "Runs over their seats", value: runsOver, sub: "Of \(runs) runs",
                 tone: Self.tone(runsOver, "bad"), screen: "Stops and routes"),
            Tile(title: "Routes with no driver", value: routesNoDriver, sub: "\(routesNoVehicle) with no vehicle, of \(routes) routes",
                 tone: Self.tone(routesNoDriver, "warn"), screen: "Stops and routes"),
            Tile(title: "Routes to cover today", value: routesToCover, sub: "\(driversNotReady) drivers not ready to drive",
                 tone: Self.tone(routesToCover, "bad"), screen: "Drivers"),
            Tile(title: "Vehicles in service", value: vehicles, sub: "\(vehiclesOut) out of service", tone: "", screen: "Fleet"),
            Tile(title: "Failed inspections today", value: failedToday, sub: "Each opens a repair in Work Order",
                 tone: Self.tone(failedToday, "bad"), screen: "Fleet"),
            Tile(title: "Seat belts not recorded", value: beltsUnrecorded, sub: "Vehicles with no answer on three-point belts",
                 tone: Self.tone(beltsUnrecorded, "warn"), screen: "Fleet"),
            Tile(title: "Active drivers", value: drivers, sub: "\(stops) stops in use", tone: "", screen: "Drivers"),
        ]
    }

    /// Who's on first: what to do next, most pressing first, in plain sentences.
    public var firstThings: [String] {
        var out: [String] = []
        if routesToCover > 0 {
            out.append("\(trCount(routesToCover, "route needs", "routes need")) a driver today. Cover \(routesToCover == 1 ? "it" : "them") on Drivers.")
        }
        if toReview > 0 {
            out.append("\(trCount(toReview, "rider is", "riders are")) listed to look at: a campus change or a court order. Open Riders.")
        }
        if runsOver > 0 {
            out.append("\(trCount(runsOver, "run has", "runs have")) more riders than seats. Open Stops and routes.")
        }
        if failedToday > 0 {
            out.append("\(trCount(failedToday, "inspection", "inspections")) failed today. Work Order has the repair.")
        }
        if toConfirm > 0 {
            out.append(canConfirm
                ? "\(trCount(toConfirm, "category waits", "categories wait")) for you to confirm, on Riders."
                : "\(trCount(toConfirm, "category waits", "categories wait")) for a Manager or above to confirm.")
        }
        if unassigned > 0 {
            out.append("\(trCount(unassigned, "rider has", "riders have")) no run yet. Assign them on Riders.")
        }
        if out.isEmpty { out.append("Nothing is waiting. Every rider has a run and every route has a driver.") }
        return out
    }
}

// MARK: - Riders (tr_riders)

public struct TRRider: Sendable, Equatable, Identifiable {
    public struct Ride: Sendable, Equatable {
        public var run: String
        public var runID: String
        public var assignment: String
    }

    public struct CategoryRecord: Sendable, Equatable {
        public var category: String
        public var state: String
        public var distance: Double?
        public var measuredHow: String?
        public var confirmedBy: String?
    }

    public var id: String
    public var name: String?
    public var grade: String
    public var campus: String
    public var campusName: String
    public var review: String?
    public var enrolled: Bool
    public var hasHome: Bool
    public var toSchool: Ride?
    public var fromSchool: Ride?
    public var category: CategoryRecord?

    init(json row: JSONValue) {
        id = trText(row["id"]) ?? ""
        name = row["name"]?.string
        grade = trText(row["grade"]) ?? ""
        campus = trText(row["campus"]) ?? ""
        campusName = row["campus_name"]?.string ?? ""
        review = row["review"]?.string
        enrolled = trBool(row["enrolled"])
        hasHome = trBool(row["has_home"])
        func ride(_ v: JSONValue?) -> Ride? {
            guard let v, let run = v["run"]?.string, let assignment = trText(v["assignment"]) else { return nil }
            return Ride(run: run, runID: trText(v["run_id"]) ?? "", assignment: assignment)
        }
        toSchool = ride(row["to_school"])
        fromSchool = ride(row["from_school"])
        if let e = row["eligibility"], let category = e["category"]?.string {
            self.category = CategoryRecord(category: category, state: e["state"]?.string ?? "", distance: trDouble(e["distance"]),
                                     measuredHow: e["measured_how"]?.string, confirmedBy: e["confirmed_by"]?.string)
        } else {
            category = nil
        }
    }

    public var shownName: String { name ?? "Name not shared" }

    public var hasRun: Bool { toSchool != nil || fromSchool != nil }

    /// "Grade 3, Riverbend Elementary (demo)".
    public var placeWords: String { grade.isEmpty ? campusName : "Grade \(grade), \(campusName)" }

    /// "District choice, confirmed by Lena Okafor." or "Not assessed".
    public var categoryWords: String {
        guard let c = category else { return "Not assessed yet." }
        var words = c.category
        if let d = c.distance, let how = c.measuredHow { words += ", \(String(format: "%.2f", d)) miles, \(how.lowercased())" }
        words += c.state == "Confirmed" ? ". Confirmed by \(c.confirmedBy ?? "a Manager")." : ". A Manager or above confirms it."
        return words
    }

    /// "To school: Riverbend north, morning. From school: none."
    public var rideWords: String {
        "To school: \(toSchool?.run ?? "none"). From school: \(fromSchool?.run ?? "none")."
    }

    /// Who's on first for this rider.
    public func next(canRoute: Bool, canConfirm: Bool) -> WhoIsNext {
        if let review { return WhoIsNext(who: "Transportation", mine: canRoute, text: review) }
        if !enrolled { return WhoIsNext(text: "Student Records no longer lists this rider as enrolled. Their runs have ended.") }
        if !hasRun {
            return WhoIsNext(who: "Transportation", mine: canRoute,
                             text: canRoute ? "Assign a run and a stop." : "Transportation assigns a run and a stop next.")
        }
        if category == nil { return WhoIsNext(who: "Transportation", mine: canRoute, text: "Record why this rider rides.") }
        if category?.state != "Confirmed" {
            return WhoIsNext(who: "a Manager or above", mine: canConfirm,
                             text: canConfirm ? "The category waits for you to confirm it." : "The category waits for a Manager or above to confirm it.")
        }
        return WhoIsNext(text: "Nothing is waiting on this rider.")
    }
}

public struct TRRidersHome: Sendable, Equatable {
    public struct Group: Sendable, Equatable, Identifiable {
        public var title: String
        public var riders: [TRRider]
        public var id: String { title }
    }

    public var allowed: Bool
    public var riders: [TRRider]
    public var campuses: [TRChoice]
    public var measures: [String]
    public var categories: [String]
    public var shareOn: Bool
    public var shareNote: String?
    public var canRoute: Bool
    public var canRecord: Bool
    public var canConfirm: Bool
    public var canReveal: Bool
    public var sample: Bool

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        riders = (json["riders"]?.array ?? []).map(TRRider.init(json:)).filter { !$0.id.isEmpty }
        campuses = trChoices(json["campuses"])
        measures = trStrings(json["measures"])
        categories = trStrings(json["categories"])
        shareOn = trBool(json["share_on"])
        shareNote = json["share_note"]?.string
        canRoute = trBool(json["can_route"])
        canRecord = trBool(json["can_record"])
        canConfirm = trBool(json["can_confirm"])
        canReveal = trBool(json["can_reveal"])
        sample = trBool(json["sample"])
    }

    public func rider(_ id: String) -> TRRider? { riders.first { $0.id == id } }

    /// The riders as a person works them: the ones to look at, those with no run, those riding, and those no longer
    /// enrolled. A search matches the name, campus or grade.
    public func groups(matching search: String = "") -> [Group] {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let shown = words.isEmpty ? riders : riders.filter {
            $0.shownName.lowercased().contains(words) || $0.campusName.lowercased().contains(words) || $0.grade.lowercased() == words
        }
        let sorted = shown.sorted { $0.shownName.localizedCaseInsensitiveCompare($1.shownName) == .orderedAscending }
        let groups = [
            Group(title: "Look at these first", riders: sorted.filter { $0.review != nil }),
            Group(title: "No run yet", riders: sorted.filter { $0.review == nil && $0.enrolled && !$0.hasRun }),
            Group(title: "Riding", riders: sorted.filter { $0.review == nil && $0.enrolled && $0.hasRun }),
            Group(title: "No longer enrolled", riders: sorted.filter { $0.review == nil && !$0.enrolled }),
        ]
        return groups.filter { !$0.riders.isEmpty }
    }

    public static func args(campus: String? = nil) -> JSONValue {
        .object(["p_campus": campus.map { JSONValue.string($0) } ?? .null])
    }

    /// What "Bring in enrolled students" says.
    public static func synced(_ reply: JSONValue) -> String {
        "\(trInt(reply["added"])) added, \(trInt(reply["ended"])) ended."
    }

    // The rider's actions.

    public static func assignForm(_ rider: TRRider, routes: TRRoutesHome) -> TRForm {
        let choices = routes.stopChoices(campus: rider.campus)
        let id = rider.id
        return TRForm(title: "Assign \(rider.shownName)",
                      intro: "Only runs that serve \(rider.campusName) are listed. Assigning again in the same direction moves the rider and keeps the earlier assignment on record.",
                      fields: [TRField("pick", "Run and stop", .pick(choices), required: true)],
                      submit: "Assign", call: .tr_assign_rider,
                      build: { v in
                          let parts = (v["pick"] ?? "").split(separator: "|").map(String.init)
                          return .object(["p_rider": .string(id), "p_run": .string(parts.first ?? ""),
                                          "p_stop": .string(parts.count > 1 ? parts[1] : ""), "p_starts_on": .null])
                      },
                      said: { _ in "Assigned." })
    }

    public static func endForm(_ ride: TRRider.Ride) -> TRForm {
        let id = ride.assignment
        return TRForm(title: "End \(ride.run)", intro: "The assignment ends today and stays on record.",
                      fields: [TRField("reason", "Why does it end?", .long, required: true)],
                      submit: "End it", call: .tr_end_assignment,
                      build: { v in .object(["p_id": .string(id), "p_on": .null, "p_reason": TRForm.blank(v["reason"])]) },
                      said: { _ in "Ended." })
    }

    public static func clearForm(_ rider: TRRider) -> TRForm {
        let id = rider.id
        return TRForm(title: "Say what you checked", intro: rider.review,
                      fields: [TRField("note", "What did you check?", .long, required: true)],
                      submit: "Clear the flag", call: .tr_clear_review,
                      build: { v in .object(["p_rider": .string(id), "p_note": TRForm.blank(v["note"])]) },
                      said: { _ in "Cleared." })
    }

    /// The reason a rider's home and stop open with: a few words someone could read later (ten letters or more, as
    /// the server asks). Nil when it can go.
    public static func reasonProblem(_ reason: String) -> String? {
        reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 10
            ? "Say why you are opening it, in a few words someone could read later." : nil
    }

    public static func revealArgs(rider: String, reason: String) -> JSONValue {
        .object(["p_rider": .string(rider), "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
    }

    public static func homePointForm(_ rider: String, lat: Double?, lng: Double?) -> TRForm {
        TRForm(title: "Set the home point",
               intro: "The point is entered by a person. An address lookup never replaces a point a person enters. Leave both blank to clear it.",
               fields: [TRField("lat", "Latitude", .decimal, value: lat.map { String($0) } ?? ""),
                        TRField("lng", "Longitude", .decimal, value: lng.map { String($0) } ?? "")],
               submit: "Save", call: .tr_set_home_point,
               build: { v in .object(["p_rider": .string(rider), "p_lat": TRForm.number(v["lat"]), "p_lng": TRForm.number(v["lng"]),
                                      "p_source": .string("Entered by a person")]) },
               said: { _ in "Home point saved." },
               check: { v in
                   let a = (v["lat"] ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                   let b = (v["lng"] ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                   return a == b ? nil : "Give both the latitude and the longitude, or neither."
               })
    }
}

/// One rider's home and stop, opened with a reason (tr_rider_reveal).
public struct TRRiderReveal: Sendable, Equatable {
    public struct Fact: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }
    }

    public var allowed: Bool
    public var reason: String?
    public var name: String
    public var homeLat: Double?
    public var homeLng: Double?
    public var facts: [Fact]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? (json["name"] != nil)
        reason = json["reason"]?.string
        name = json["name"]?.string ?? "Rider"
        homeLat = trDouble(json["home_lat"])
        homeLng = trDouble(json["home_lng"])
        var facts = [Fact(label: "Address on file in Student Records",
                          value: json["address"]?.string ?? json["address_note"]?.string ?? "None")]
        if let lat = homeLat, let lng = homeLng {
            facts.append(Fact(label: "Home point", value: "\(lat), \(lng) (\(json["home_source"]?.string ?? "on file"))"))
        } else {
            facts.append(Fact(label: "Home point", value: "No point yet"))
        }
        let adults = trStrings(json["pickup_adults"])
        facts.append(Fact(label: "Adults who may pick up", value: adults.isEmpty ? "None listed" : adults.joined(separator: ", ")))
        if let detail = json["review_detail"]?.string { facts.append(Fact(label: "Why this rider is listed to look at", value: detail)) }
        for stop in json["stops"]?.array ?? [] {
            let at = stop["at"]?.string.map { " at \($0)" } ?? ""
            facts.append(Fact(label: stop["direction"]?.string ?? "Stop",
                              value: "\(stop["run"]?.string ?? ""): \(stop["stop"]?.string ?? "")\(at)"))
        }
        self.facts = facts
    }
}

/// What the record shows for one rider, beside what was read (tr_eligibility_check). It decides nothing.
public struct TREligibility: Sendable, Equatable {
    public var allowed: Bool
    public var checks: [CheckReason]
    public var category: String?
    public var state: String?
    public var distance: Double?
    public var measuredHow: String?
    public var note: String?
    public var area: String?
    public var estimate: String?
    /// The campus to measure this home from on the road map, when that can be done and has not been (0761).
    public var measureCampus: String?
    public var canRecord: Bool
    public var canConfirm: Bool
    public var categories: [String]
    public var measures: [String]
    public var areas: [TRChoice]
    public var rules: [String]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        checks = (json["checks"]?.array ?? []).compactMap { row in
            if row["skipped"]?.bool == true { return nil }
            return CheckReason(name: row["name"]?.string ?? "", ok: row["ok"]?.bool, text: row["text"]?.string ?? "", fix: row["fix"]?.string)
        }
        let r = json["record"]
        category = r?["category"]?.string
        state = r?["state"]?.string
        distance = trDouble(r?["distance"])
        measuredHow = r?["measured_how"]?.string
        note = r?["note"]?.string
        area = trText(r?["area"]?["id"])
        if let e = json["estimate"], let miles = trDouble(e["miles"]) {
            let straight = trDouble(e["straight_miles"]).map { String(format: "%.2f", $0) } ?? "?"
            let factor = trDouble(e["factor"]).map { String($0) } ?? "?"
            estimate = "Built-in estimate: \(String(format: "%.2f", miles)) miles, from a straight line of \(straight) miles times \(factor). It is an estimate, not a measured road distance, and is never enough to confirm."
        } else {
            estimate = json["estimate_note"]?.string
        }
        canRecord = trBool(json["can_record"])
        canConfirm = trBool(json["can_confirm"])
        let road = json["road"]
        measureCampus = trBool(road?["can_measure"]) && trDouble(road?["miles"]) == nil ? trText(json["campus"]) : nil
        categories = trStrings(json["categories"])
        measures = trStrings(json["measures"])
        areas = (json["areas"]?.array ?? []).compactMap { row in
            guard let id = trText(row["id"]) else { return nil }
            let name = row["name"]?.string ?? ""
            return TRChoice(id: id, label: trBool(row["counts"]) ? name : "\(name) (cannot be confirmed today)")
        }
        rules = (json["rules"]?.array ?? []).compactMap { $0["asks"]?.string }
    }

    public var mayConfirmNow: Bool { canConfirm && state == "Pause and confirm" }

    public static let builtIn = "Built-in estimate"
    public static let onRoads = "Measured on the road map"
    /// Distances the server works out from the points on the map. No one types them.
    public static let workedOut: Set<String> = [builtIn, onRoads]

    public func recordForm(rider: String) -> TRForm {
        TRForm(title: "Record the category",
               intro: "Recording replaces the current answer and keeps the earlier ones. It waits for a Manager or above to confirm.",
               fields: [
                   TRField("category", "Category", .pick(categories.map { TRChoice(id: $0, label: $0) }), value: category ?? "", required: true),
                   TRField("how", "How it was measured", .pick([TRChoice.none("Not measured")] + measures.map { TRChoice(id: $0, label: $0) }),
                           value: measuredHow ?? "",
                           help: "With Measured on the road map or Built-in estimate, leave the distance blank: it is worked out from the points on the map. An estimate is never enough to confirm."),
                   TRField("distance", "Distance in miles", .decimal,
                           value: Self.workedOut.contains(measuredHow ?? "") ? "" : (distance.map { String($0) } ?? ""),
                           help: "Along the shortest route on public roads, as a person measured it."),
                   TRField("area", "Hazardous area", .pick([TRChoice.none()] + areas), value: area ?? "",
                           help: "Only with the Hazardous area category: the area in the board's adopted policy."),
                   TRField("note", "Note", .long, value: note ?? ""),
               ],
               submit: "Record", call: .tr_record_eligibility,
               build: { v in
                   let worked = TREligibility.workedOut.contains(v["how"] ?? "")
                   return .object(["p_rider": .string(rider), "p_category": TRForm.blank(v["category"]),
                                   "p_distance": worked ? .null : TRForm.number(v["distance"]),
                                   "p_measured_how": TRForm.blank(v["how"]), "p_note": TRForm.blank(v["note"]),
                                   "p_area": TRForm.blank(v["area"])])
               },
               said: { _ in "Recorded. It waits for a Manager or above to confirm." })
    }

    public func confirmForm(rider: String) -> TRForm {
        let what = [category, distance.map { String(format: "%.2f miles", $0) }, measuredHow?.lowercased()].compactMap { $0 }.joined(separator: ", ")
        return TRForm(title: "Confirm the category", intro: "\(what). Your name goes on it.",
                      fields: [TRField("basis", "What you relied on", .long, help: "Optional: the document or check you relied on.")],
                      submit: "Confirm", call: .tr_confirm_eligibility,
                      build: { v in .object(["p_rider": .string(rider), "p_basis": TRForm.blank(v["basis"])]) },
                      said: { _ in "Confirmed." })
    }

    public static func args(rider: String) -> JSONValue { .object(["p_rider": .string(rider)]) }
}

// MARK: - Stops and routes (tr_routes, tr_run)

public struct TRRoutesHome: Sendable, Equatable {
    public struct RunStop: Sendable, Equatable, Identifiable {
        public var stop: String
        public var name: String
        public var at: String?
        public var id: String { stop }

        public init(stop: String, name: String, at: String?) {
            self.stop = stop
            self.name = name
            self.at = at
        }
    }

    public struct Run: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var direction: String
        public var campus: String
        public var campusName: String
        public var tier: String?
        public var tierName: String?
        public var active: Bool
        public var riders: Int
        public var seats: Int?
        public var over: Bool
        public var stops: [RunStop]

        /// "14 of 71 seats" or "14 riders, no vehicle".
        public var seatWords: String {
            guard let seats else { return "\(trCount(riders, "rider", "riders")), no vehicle" }
            return "\(riders) of \(seats) seats\(over ? ", over" : "")"
        }

        /// "07:20 Sample Quarry Road › 07:26 Sample Oak Street".
        public var stopWords: String {
            stops.isEmpty ? "No stops yet." : stops.map { stop in (stop.at.map { at in "\(at) " } ?? "") + stop.name }.joined(separator: " › ")
        }
    }

    public struct Route: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var active: Bool
        public var vehicle: String?
        public var vehicleNumber: String?
        public var driver: String?
        public var driverName: String?
        public var depot: String?
        public var depotName: String?
        public var runs: [Run]

        /// "Vehicle 102. Driver Devon Marsh. Depot Central bus barn."
        public var line: String {
            "Vehicle \(vehicleNumber ?? "none yet"). Driver \(driverName ?? "none yet"). Depot \(depotName ?? "none")."
        }

        public var who: WhoIsNext? {
            guard active else { return nil }
            if driver == nil { return WhoIsNext(who: "Transportation", text: "No driver is named for this route.") }
            if vehicle == nil { return WhoIsNext(who: "Transportation", text: "No vehicle is on this route.") }
            if let over = runs.first(where: { $0.over }) { return WhoIsNext(who: "Transportation", text: "\(over.name) has more riders than seats.") }
            return nil
        }
    }

    public struct Stop: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var description: String?
        public var lat: Double?
        public var lng: Double?
        public var active: Bool
        public var runs: Int
    }

    public struct Tier: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var morning: String?
        public var afternoon: String?
        public var campuses: [String]
        public var campusNames: [String]
        public var note: String?
    }

    public var allowed: Bool
    public var canRoute: Bool
    public var sample: Bool
    public var routes: [Route]
    public var stops: [Stop]
    public var tiers: [Tier]
    public var campuses: [TRChoice]
    public var vehicles: [TRChoice]
    public var drivers: [TRChoice]
    public var depots: [TRChoice]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canRoute = trBool(json["can_route"])
        sample = trBool(json["sample"])
        routes = (json["routes"]?.array ?? []).compactMap { r in
            guard let id = trText(r["id"]) else { return nil }
            let runs: [Run] = (r["runs"]?.array ?? []).compactMap { n in
                guard let id = trText(n["id"]) else { return nil }
                let stops: [RunStop] = (n["stops"]?.array ?? []).compactMap { s in
                    guard let stop = trText(s["stop"]) else { return nil }
                    return RunStop(stop: stop, name: s["name"]?.string ?? "", at: s["at"]?.string)
                }
                return Run(id: id, name: n["name"]?.string ?? "", direction: n["direction"]?.string ?? "",
                           campus: trText(n["campus"]) ?? "", campusName: n["campus_name"]?.string ?? "",
                           tier: trText(n["tier"]), tierName: n["tier_name"]?.string, active: trBool(n["active"]),
                           riders: trInt(n["riders"]), seats: n["seats"]?.number.map { Int($0) }, over: trBool(n["over"]), stops: stops)
            }
            return Route(id: id, name: r["name"]?.string ?? "", active: trBool(r["active"]),
                         vehicle: trText(r["vehicle"]), vehicleNumber: trText(r["vehicle_number"]),
                         driver: trText(r["driver"]), driverName: r["driver_name"]?.string,
                         depot: trText(r["depot"]), depotName: r["depot_name"]?.string, runs: runs)
        }
        stops = (json["stops"]?.array ?? []).compactMap { s in
            guard let id = trText(s["id"]) else { return nil }
            return Stop(id: id, name: s["name"]?.string ?? "", description: s["description"]?.string,
                        lat: trDouble(s["lat"]), lng: trDouble(s["lng"]), active: trBool(s["active"]), runs: trInt(s["runs"]))
        }
        tiers = (json["tiers"]?.array ?? []).compactMap { t in
            guard let id = trText(t["id"]) else { return nil }
            return Tier(id: id, name: t["name"]?.string ?? "", morning: t["morning_bell"]?.string, afternoon: t["afternoon_bell"]?.string,
                        campuses: trStrings(t["campuses"]), campusNames: trStrings(t["campus_names"]), note: t["note"]?.string)
        }
        campuses = trChoices(json["campuses"])
        vehicles = trChoices(json["vehicles"], label: "label")
        drivers = trChoices(json["drivers"])
        depots = trChoices(json["depots"])
    }

    public func run(_ id: String) -> Run? { routes.flatMap(\.runs).first { $0.id == id } }

    public func route(ofRun id: String) -> Route? { routes.first { $0.runs.contains { $0.id == id } } }

    /// The runs in use that serve a campus, each with the stops it makes: "run|stop" → "Run (To school): Stop at 07:20".
    public func stopChoices(campus: String) -> [TRChoice] {
        routes.filter(\.active).flatMap(\.runs).filter { $0.active && $0.campus == campus }.flatMap { run in
            run.stops.map { stop in
                TRChoice(id: "\(run.id)|\(stop.stop)", label: "\(run.name) (\(run.direction)): \(stop.name)\(stop.at.map { " at \($0)" } ?? "")")
            }
        }
    }

    private static func inUse(_ active: Bool?) -> String { active == false ? "No" : "Yes" }

    public func routeForm(_ route: Route?) -> TRForm {
        let id = route?.id
        return TRForm(title: route == nil ? "Add a route" : "Edit \(route?.name ?? "the route")",
                      intro: "A route is one vehicle's day. A vehicle drives one route in use, and a driver drives one.",
                      fields: [
                          TRField("name", "Name", value: route?.name ?? "", required: true),
                          TRField("vehicle", "Vehicle", .pick([TRChoice.none("None yet")] + vehicles), value: route?.vehicle ?? ""),
                          TRField("driver", "Driver", .pick([TRChoice.none("None yet")] + drivers), value: route?.driver ?? ""),
                          TRField("depot", "Depot", .pick([TRChoice.none()] + depots), value: route?.depot ?? ""),
                          TRField("active", "In use", .yesNo, value: Self.inUse(route?.active)),
                      ],
                      submit: "Save", call: .tr_save_route,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_name": TRForm.blank(v["name"]),
                                             "p_vehicle": TRForm.blank(v["vehicle"]), "p_driver": TRForm.blank(v["driver"]),
                                             "p_depot": TRForm.blank(v["depot"]), "p_active": TRForm.yes(v["active"])]) })
    }

    public func runForm(route: String, run: Run?) -> TRForm {
        let id = run?.id
        return TRForm(title: run == nil ? "Add a run" : "Edit \(run?.name ?? "the run")",
                      intro: "A run is one bus, one direction, one bell. The campus has to be in the tier.",
                      fields: [
                          TRField("name", "Name", value: run?.name ?? "", required: true),
                          TRField("direction", "Direction", .pick([TRChoice(id: "To school", label: "To school"), TRChoice(id: "From school", label: "From school")]),
                                  value: run?.direction ?? "To school", required: true),
                          TRField("campus", "Campus", .pick(campuses), value: run?.campus ?? "", required: true),
                          TRField("tier", "Tier", .pick([TRChoice.none()] + tiers.map { TRChoice(id: $0.id, label: $0.name) }), value: run?.tier ?? ""),
                          TRField("active", "In use", .yesNo, value: Self.inUse(run?.active)),
                      ],
                      submit: "Save", call: .tr_save_run,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_route": .string(route), "p_name": TRForm.blank(v["name"]),
                                             "p_direction": TRForm.blank(v["direction"]), "p_tier": TRForm.blank(v["tier"]),
                                             "p_campus": TRForm.blank(v["campus"]), "p_active": TRForm.yes(v["active"])]) })
    }

    public static func stopForm(_ stop: Stop?) -> TRForm {
        let id = stop?.id
        var form = TRForm(title: stop == nil ? "Add a stop" : "Edit \(stop?.name ?? "the stop")",
                      intro: "A stop's name and description never carry a student's name or a home address.",
                      fields: [
                          TRField("name", "Name", value: stop?.name ?? "", required: true, help: "What drivers and the office call it."),
                          TRField("description", "Where the bus stops", value: stop?.description ?? ""),
                          TRField("lat", "Latitude", .decimal, value: stop?.lat.map { String($0) } ?? ""),
                          TRField("lng", "Longitude", .decimal, value: stop?.lng.map { String($0) } ?? ""),
                          TRField("active", "In use", .yesNo, value: inUse(stop?.active)),
                      ],
                      submit: "Save", call: .tr_save_stop,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_name": TRForm.blank(v["name"]),
                                             "p_description": TRForm.blank(v["description"]), "p_lat": TRForm.number(v["lat"]),
                                             "p_lng": TRForm.number(v["lng"]), "p_active": TRForm.yes(v["active"])]) })
        form.findsPlace = true
        return form
    }

    public func tierForm(_ tier: Tier?) -> TRForm {
        let id = tier?.id
        return TRForm(title: tier == nil ? "Add a tier" : "Edit \(tier?.name ?? "the tier")",
                      intro: "A tier is a group of campuses that share bell times. Check the bells with each campus.",
                      fields: [
                          TRField("name", "Name", value: tier?.name ?? "", required: true),
                          TRField("morning", "Morning bell", .clock, value: tier?.morning ?? ""),
                          TRField("afternoon", "Afternoon bell", .clock, value: tier?.afternoon ?? ""),
                          TRField("campuses", "Campuses in this tier", .many(campuses), value: (tier?.campuses ?? []).joined(separator: ",")),
                          TRField("note", "Note", value: tier?.note ?? ""),
                      ],
                      submit: "Save", call: .tr_save_tier,
                      build: { v in
                          let picked = (v["campuses"] ?? "").split(separator: ",").map { JSONValue.string(String($0)) }
                          return .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_name": TRForm.blank(v["name"]),
                                          "p_morning": TRForm.blank(v["morning"]), "p_afternoon": TRForm.blank(v["afternoon"]),
                                          "p_campuses": .array(picked), "p_note": TRForm.blank(v["note"])])
                      })
    }

    /// The run's stops, in the order the bus makes them, each with its time: tr_set_run_stops.
    public static func runStopsArgs(run: String, stops: [RunStop]) -> JSONValue {
        .object(["p_run": .string(run), "p_stops": .array(stops.map { stop in
            JSONValue.object(["stop": .string(stop.stop), "at": TRForm.blank(stop.at)])
        })])
    }
}

/// One run, with how many board at each stop (tr_run). Which rider boards where opens one rider at a time on Riders.
public struct TRRunDetail: Sendable, Equatable {
    public struct Stop: Sendable, Equatable, Identifiable {
        public var stop: String
        public var seq: Int
        public var at: String?
        public var name: String
        public var description: String?
        public var riders: Int
        public var id: String { stop }
    }

    public var allowed: Bool
    public var name: String
    public var direction: String
    public var campusName: String
    public var vehicleNumber: String?
    public var seats: Int?
    public var driverName: String?
    public var riders: Int
    public var stops: [Stop]
    public var capacityRule: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? (json["name"] != nil)
        name = json["name"]?.string ?? ""
        direction = json["direction"]?.string ?? ""
        campusName = json["campus_name"]?.string ?? ""
        vehicleNumber = trText(json["vehicle_number"])
        seats = json["seats"]?.number.map { Int($0) }
        driverName = json["driver_name"]?.string
        riders = trInt(json["riders"])
        stops = (json["stops"]?.array ?? []).compactMap { s in
            guard let stop = trText(s["stop"]) else { return nil }
            return Stop(stop: stop, seq: trInt(s["seq"]), at: s["at"]?.string, name: s["name"]?.string ?? "",
                        description: s["description"]?.string, riders: trInt(s["riders"]))
        }
        capacityRule = json["capacity_rule"]?["asks"]?.string
    }

    public var over: Bool { seats.map { riders > $0 } ?? false }

    /// "To school, Riverbend Elementary (demo). Vehicle 101, 71 seats. Driver Ruth Castillo. 14 riders assigned."
    public var line: String {
        let seatWords = seats.map { n in ", \(n) seats" } ?? ""
        let bus = vehicleNumber.map { number in "Vehicle \(number)\(seatWords)" } ?? "No vehicle yet"
        return "\(direction), \(campusName). \(bus). Driver \(driverName ?? "none yet"). \(trCount(riders, "rider", "riders")) assigned."
    }

    public static func args(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
}

// MARK: - Map (tr_map, tr_hazards, tr_live)

public struct TRPoint: Sendable, Equatable, Hashable {
    public var lat: Double
    public var lng: Double

    public init(lat: Double, lng: Double) {
        self.lat = lat
        self.lng = lng
    }
}

public struct TRMapHome: Sendable, Equatable {
    public struct Stop: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var description: String?
        public var point: TRPoint?
        public var boarding: Int
        public var runs: Int

        /// "16 riders board here, on 4 runs."
        public var line: String {
            let boards = boarding == 0 ? "No rider boards here" : "\(trCount(boarding, "rider boards", "riders board")) here"
            return "\(boards), on \(trCount(runs, "run", "runs"))."
        }
    }

    public struct Place: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var point: TRPoint
    }

    public struct Run: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var route: String
        public var direction: String
        public var campusName: String
        public var line: [TRPoint]
    }

    public struct Change: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var by: String
        public var at: String?
        public var undone: Bool
        public var canUndo: Bool
    }

    public var allowed: Bool
    public var canRoute: Bool
    public var sample: Bool
    public var lineNote: String
    public var withoutPoint: Int
    public var stops: [Stop]
    public var depots: [Place]
    public var runs: [Run]
    public var history: [Change]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canRoute = trBool(json["can_route"])
        sample = trBool(json["sample"])
        lineNote = json["line_note"]?.string ?? ""
        withoutPoint = trInt(json["stops_without_point"])
        stops = (json["stops"]?.array ?? []).compactMap { s in
            guard let id = trText(s["id"]) else { return nil }
            var point: TRPoint?
            if let lat = trDouble(s["lat"]), let lng = trDouble(s["lng"]) { point = TRPoint(lat: lat, lng: lng) }
            return Stop(id: id, name: s["name"]?.string ?? "", description: s["description"]?.string, point: point,
                        boarding: trInt(s["boarding"]), runs: trInt(s["runs"]))
        }
        depots = (json["depots"]?.array ?? []).compactMap { d in
            guard let id = trText(d["id"]), let lat = trDouble(d["lat"]), let lng = trDouble(d["lng"]) else { return nil }
            return Place(id: id, name: d["name"]?.string ?? "", point: TRPoint(lat: lat, lng: lng))
        }
        // The server draws a run's line as [longitude, latitude] pairs, the way map libraries take them.
        runs = (json["runs"]?.array ?? []).compactMap { n in
            guard let id = trText(n["id"]) else { return nil }
            let line: [TRPoint] = (n["line"]?.array ?? []).compactMap { pair in
                guard let p = pair.array, p.count == 2, let lng = trDouble(p[0]), let lat = trDouble(p[1]) else { return nil }
                return TRPoint(lat: lat, lng: lng)
            }
            return Run(id: id, name: n["name"]?.string ?? "", route: n["route"]?.string ?? "", direction: n["direction"]?.string ?? "",
                       campusName: n["campus_name"]?.string ?? "", line: line)
        }
        history = (json["history"]?.array ?? []).compactMap { h in
            guard let id = trText(h["id"]) else { return nil }
            return Change(id: id, label: h["label"]?.string ?? "", by: h["by"]?.string ?? "", at: h["at"]?.string,
                          undone: trBool(h["undone"]), canUndo: trBool(h["can_undo"]))
        }
    }

    /// "1 stop has no point yet and is not drawn."
    public var withoutPointWords: String? {
        guard withoutPoint > 0 else { return nil }
        return withoutPoint == 1 ? "1 stop has no point yet and is not drawn." : "\(withoutPoint) stops have no point yet and are not drawn."
    }

    public static func moveForm(_ stop: Stop) -> TRForm {
        let id = stop.id
        let boards = stop.boarding > 0 ? "\(trCount(stop.boarding, "rider boards", "riders board")) here, so this moves where they wait. " : ""
        return TRForm(title: "Move \(stop.name)",
                      intro: "\(boards)The move is kept in Recent changes and can be undone.",
                      fields: [TRField("lat", "Latitude", .decimal, value: stop.point.map { String($0.lat) } ?? "", required: true, help: "Decimal degrees."),
                               TRField("lng", "Longitude", .decimal, value: stop.point.map { String($0.lng) } ?? "", required: true)],
                      submit: "Save", call: .tr_move_stop,
                      build: { v in .object(["p_stop": .string(id), "p_lat": TRForm.number(v["lat"]), "p_lng": TRForm.number(v["lng"])]) },
                      said: { _ in "Moved." })
    }

    public static func undoArgs(_ version: String) -> JSONValue { .object(["p_version": .string(version)]) }
}

/// Hazardous areas and where distance is measured to (tr_hazards).
public struct TRHazards: Sendable, Equatable {
    public struct Policy: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var adoptedOn: String
        public var keptAt: String
        public var state: String
        public var endedOn: String?
        public var recordedBy: String
        public var confirmedBy: String?
        public var areas: Int
        public var mine: Bool

        public var line: String {
            var words = "Adopted \(PlainDay.words(adoptedOn)). Kept at \(keptAt). Entered by \(recordedBy)"
            if let confirmedBy { words += ", confirmed by \(confirmedBy)" }
            words += "."
            if let endedOn { words += " Ended \(PlainDay.words(endedOn))." }
            return words
        }
    }

    public struct Area: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var kind: String
        public var conditions: String
        public var policy: String
        public var policyTitle: String
        public var shape: [TRPoint]
        public var active: Bool
        public var counts: Bool
        public var whyNot: String?
        public var riders: Int
    }

    public struct Campus: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var point: TRPoint?
        public var landmark: String?
        public var source: String?
        public var setBy: String?

        public var line: String {
            guard let source else { return "No point on record." }
            let from = source == "Transportation" ? "Set by Transportation" : "The campus's own record"
            return "\(from)\(landmark.map { ": \($0)" } ?? "")\(setBy.map { ", \($0)" } ?? "")."
        }
    }

    public var allowed: Bool
    public var canWrite: Bool
    public var canConfirm: Bool
    public var canRoute: Bool
    public var toReview: Int
    public var kinds: [String]
    public var policies: [Policy]
    public var areas: [Area]
    public var campuses: [Campus]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canWrite = trBool(json["can_write"])
        canConfirm = trBool(json["can_confirm"])
        canRoute = trBool(json["can_route"])
        toReview = trInt(json["to_review"])
        kinds = trStrings(json["kinds"])
        policies = (json["policies"]?.array ?? []).compactMap { p in
            guard let id = trText(p["id"]) else { return nil }
            return Policy(id: id, title: p["title"]?.string ?? "", adoptedOn: p["adopted_on"]?.string ?? "",
                          keptAt: p["kept_at"]?.string ?? "", state: p["state"]?.string ?? "", endedOn: p["ended_on"]?.string,
                          recordedBy: p["recorded_by"]?.string ?? "", confirmedBy: p["confirmed_by"]?.string,
                          areas: trInt(p["areas"]), mine: trBool(p["mine"]))
        }
        // An area's corners come as [latitude, longitude] pairs, as a person types them.
        areas = (json["areas"]?.array ?? []).compactMap { a in
            guard let id = trText(a["id"]) else { return nil }
            let shape: [TRPoint] = (a["shape"]?.array ?? []).compactMap { pair in
                guard let p = pair.array, p.count == 2, let lat = trDouble(p[0]), let lng = trDouble(p[1]) else { return nil }
                return TRPoint(lat: lat, lng: lng)
            }
            return Area(id: id, name: a["name"]?.string ?? "", kind: a["kind"]?.string ?? "", conditions: a["conditions"]?.string ?? "",
                        policy: trText(a["policy"]) ?? "", policyTitle: a["policy_title"]?.string ?? "", shape: shape,
                        active: trBool(a["active"]), counts: trBool(a["counts"]), whyNot: a["why_not"]?.string, riders: trInt(a["riders"]))
        }
        campuses = (json["campuses"]?.array ?? []).compactMap { c in
            guard let id = trText(c["id"]) else { return nil }
            var point: TRPoint?
            if let lat = trDouble(c["lat"]), let lng = trDouble(c["lng"]) { point = TRPoint(lat: lat, lng: lng) }
            return Campus(id: id, name: c["name"]?.string ?? "", point: point, landmark: c["landmark"]?.string,
                          source: c["source"]?.string, setBy: c["set_by"]?.string)
        }
    }

    /// A second person confirms a policy: not the one who entered it.
    public func mayConfirm(_ policy: Policy) -> Bool { canConfirm && policy.state != "Confirmed" && !policy.mine }

    /// Corners typed one to a line, "29.6012, -95.6205": at least three. Nil when a line doesn't read.
    public static func corners(_ text: String) -> [TRPoint]? {
        var out: [TRPoint] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let parts = trimmed.split(whereSeparator: { $0 == "," || $0 == " " }).map(String.init).filter { !$0.isEmpty }
            guard parts.count == 2, let lat = Double(parts[0]), let lng = Double(parts[1]),
                  (-90...90).contains(lat), (-180...180).contains(lng) else { return nil }
            out.append(TRPoint(lat: lat, lng: lng))
        }
        return out.count >= 3 ? out : nil
    }

    public static func cornersText(_ shape: [TRPoint]) -> String {
        shape.map { "\($0.lat), \($0.lng)" }.joined(separator: "\n")
    }

    public static func policyForm(_ policy: Policy?) -> TRForm {
        let id = policy?.id
        return TRForm(title: policy == nil ? "Add a hazardous-area policy" : "Change the policy",
                      intro: policy == nil
                        ? "Enter it as the board adopted it. A Manager or above who did not enter it confirms it."
                        : "A change sends the policy back to wait for a second person. Until it is confirmed again, no rider is confirmed on its areas.",
                      fields: [TRField("title", "Title of the policy", value: policy?.title ?? "", required: true),
                               TRField("adopted", "Date the board adopted it", .day, value: policy?.adoptedOn ?? "", required: true),
                               TRField("kept", "Where the adopted document is kept", value: policy?.keptAt ?? "", required: true,
                                       help: "The meeting and agenda item, or the policy code.")],
                      submit: "Save", call: .tr_save_hazard_policy,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_title": TRForm.blank(v["title"]),
                                             "p_adopted_on": TRForm.blank(v["adopted"]), "p_kept_at": TRForm.blank(v["kept"])]) },
                      said: { _ in "Saved. It waits for a second person to confirm it against the board's record." })
    }

    public static func confirmArgs(_ policy: Policy) -> JSONValue { .object(["p_id": .string(policy.id)]) }

    public static func endForm(_ policy: Policy) -> TRForm {
        let id = policy.id
        return TRForm(title: "End \(policy.title)",
                      intro: "After that day no rider is confirmed on its areas. Riders already confirmed are counted to look at again.",
                      fields: [TRField("on", "Last day it is in effect", .day, required: true)],
                      submit: "End it", call: .tr_end_hazard_policy,
                      build: { v in .object(["p_id": .string(id), "p_ended_on": TRForm.blank(v["on"])]) },
                      said: { _ in "Ended." })
    }

    public static func unendArgs(_ policy: Policy) -> JSONValue { .object(["p_id": .string(policy.id), "p_ended_on": .null]) }

    public func areaForm(_ area: Area?) -> TRForm {
        let id = area?.id
        return TRForm(title: area == nil ? "Add a hazardous area" : "Change \(area?.name ?? "the area")",
                      intro: "Adding or changing an area sends its policy back to wait for a second person.",
                      fields: [TRField("policy", "Policy that names it", .pick(policies.map { TRChoice(id: $0.id, label: $0.title) }),
                                       value: area?.policy ?? "", required: true),
                               TRField("name", "Name of the area", value: area?.name ?? "", required: true),
                               TRField("kind", "Kind", .pick(kinds.map { TRChoice(id: $0, label: $0) }), value: area?.kind ?? "", required: true),
                               TRField("conditions", "What the board said makes it so", .long, value: area?.conditions ?? "", required: true),
                               TRField("corners", "Corners of the area", .long, value: Self.cornersText(area?.shape ?? []), required: true,
                                       help: "One corner to a line, latitude then longitude, in order around the area. At least three. Example: 29.6012, -95.6205")],
                      submit: "Save", call: .tr_save_hazard_area,
                      build: { v in
                          let shape = TRHazards.corners(v["corners"] ?? "") ?? []
                          return .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_policy": TRForm.blank(v["policy"]),
                                          "p_name": TRForm.blank(v["name"]), "p_kind": TRForm.blank(v["kind"]),
                                          "p_conditions": TRForm.blank(v["conditions"]),
                                          "p_shape": .array(shape.map { JSONValue.array([.number($0.lat), .number($0.lng)]) })])
                      },
                      check: { v in TRHazards.corners(v["corners"] ?? "") == nil
                          ? "Type at least three corners, one to a line, latitude then longitude." : nil })
    }

    public static func retireArgs(_ area: Area) -> JSONValue { .object(["p_id": .string(area.id), "p_active": .bool(!area.active)]) }

    public static func campusForm(_ campus: Campus) -> TRForm {
        let id = campus.id
        let set = campus.source == "Transportation"
        return TRForm(title: "Where \(campus.name) is measured to",
                      intro: "Every estimate for this campus is worked out to this point from now on. Distances already on record do not change. Leave both blank to use the point on the campus's own record.",
                      fields: [TRField("lat", "Latitude", .decimal, value: set ? (campus.point.map { String($0.lat) } ?? "") : ""),
                               TRField("lng", "Longitude", .decimal, value: set ? (campus.point.map { String($0.lng) } ?? "") : ""),
                               TRField("landmark", "The landmark the point stands for", value: campus.landmark ?? "",
                                       help: "For example: the flagpole at the front door.")],
                      submit: "Save", call: .tr_set_campus_point,
                      build: { v in .object(["p_campus": .string(id), "p_lat": TRForm.number(v["lat"]), "p_lng": TRForm.number(v["lng"]),
                                             "p_landmark": TRForm.blank(v["landmark"])]) })
    }
}

/// Where each bus is now (tr_live). Positions come from the district's GPS provider; none is made up here.
public struct TRLive: Sendable, Equatable {
    public struct Bus: Sendable, Equatable, Identifiable {
        public var vehicle: String
        public var number: String
        public var point: TRPoint
        public var at: String?
        public var id: String { vehicle }
    }

    public var allowed: Bool
    public var provider: String
    public var simulated: Bool
    public var schoolDay: Bool
    public var buses: [Bus]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        provider = json["provider"]?.string ?? ""
        simulated = trBool(json["simulated"])
        schoolDay = trBool(json["school_day"])
        buses = (json["buses"]?.array ?? []).compactMap { b in
            guard let vehicle = trText(b["vehicle"]), let lat = trDouble(b["lat"]), let lng = trDouble(b["lng"]) else { return nil }
            return Bus(vehicle: vehicle, number: trText(b["bus"]) ?? "", point: TRPoint(lat: lat, lng: lng), at: b["at"]?.string)
        }
    }

    public static var args: JSONValue { .object(["p_at": .null]) }

    /// What the map says about live buses, plainly, so an empty map never looks broken.
    public var words: String {
        if !buses.isEmpty {
            let n = trCount(buses.count, "bus has", "buses have")
            return "\(n) reported where \(buses.count == 1 ? "it is" : "they are") in the last ten minutes."
                + (simulated ? " These are simulated for the demo, not real buses." : "")
        }
        if simulated {
            return "No live position is reported right now. The demo has no GPS provider: its simulated buses show only on the website's Live buses tab, while a run is on the road on a school day."
        }
        if provider == "Simulator" || provider.isEmpty {
            return "No GPS provider is connected yet, so no bus reports where it is. A Manager connects one on the website's Map."
        }
        return "No bus has reported where it is in the last ten minutes."
    }
}

// MARK: - Drivers (tr_drivers, tr_coverage)

public struct TRDriversHome: Sendable, Equatable {
    public struct Credential: Sendable, Equatable, Identifiable {
        public var name: String
        public var state: String
        public var expires: String?
        public var id: String { name }

        /// "Medical examiner's certificate: expiring Jan 2, 2027".
        public var line: String {
            let when = expires.map { " \(PlainDay.words($0))" } ?? ""
            switch state {
            case "Missing": return "\(name): not on file"
            case "Expired": return "\(name): expired\(when)"
            case "Expiring": return "\(name): expiring\(when)"
            default: return "\(name): \(state.lowercased())\(when)"
            }
        }
    }

    public struct Driver: Sendable, Equatable, Identifiable {
        public var id: String
        public var person: String
        public var name: String
        public var title: String?
        public var depot: String?
        public var depotName: String?
        public var route: String?
        public var status: String
        public var note: String?
        public var ready: Bool
        public var inactive: Bool
        public var noneRequired: Bool
        public var cleared: Bool
        public var absence: String?
        public var credentials: [Credential]

        /// "Ready", "Ready, look ahead", "Not ready", "Inactive", with "off today" when the driver is.
        public var state: String {
            var words: String
            if inactive { words = "Inactive" }
            else if noneRequired { words = "Nothing checked" }
            else if !ready { words = "Not ready" }
            else { words = lookAhead.isEmpty ? "Ready" : "Ready, look ahead" }
            if let absence { words += absence == "Absent" ? ", off today" : ", asked off" }
            return words
        }

        public var tone: String {
            if inactive || noneRequired { return "" }
            if !ready || absence == "Absent" { return "bad" }
            return lookAhead.isEmpty && absence == nil ? "ok" : "warn"
        }

        /// The credentials not valid today, in words.
        public var lookAhead: [String] { credentials.filter { $0.state != "Valid" }.map(\.line) }

        public var clearedWords: String { cleared ? "Background check on file, cleared." : "No background check on file as cleared." }
    }

    public var allowed: Bool
    public var canDrivers: Bool
    public var canCover: Bool
    public var sample: Bool
    public var drivers: [Driver]
    public var required: [String]
    public var people: [TRChoice]
    public var depots: [TRChoice]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canDrivers = trBool(json["can_drivers"])
        canCover = trBool(json["can_cover"])
        sample = trBool(json["sample"])
        drivers = (json["drivers"]?.array ?? []).compactMap { d in
            guard let id = trText(d["id"]) else { return nil }
            let c = d["check"]
            let items: [Credential] = (c?["items"]?.array ?? []).map { i in
                Credential(name: i["name"]?.string ?? "", state: i["state"]?.string ?? "", expires: i["expires"]?.string)
            }
            return Driver(id: id, person: trText(d["person"]) ?? "", name: d["name"]?.string ?? "", title: d["title"]?.string,
                          depot: trText(d["depot"]), depotName: d["depot_name"]?.string, route: d["route"]?.string,
                          status: d["status"]?.string ?? "", note: d["note"]?.string, ready: trBool(c?["ready"]),
                          inactive: trBool(c?["inactive"]), noneRequired: trBool(c?["none_required"]), cleared: trBool(c?["cleared"]),
                          absence: c?["absence"]?.string, credentials: items)
        }
        required = (json["required"]?.array ?? []).compactMap { $0["name"]?.string }
        people = (json["people"]?.array ?? []).compactMap { p in
            guard let id = trText(p["id"]) else { return nil }
            let name = p["name"]?.string ?? ""
            return TRChoice(id: id, label: p["title"]?.string.map { "\(name), \($0)" } ?? name)
        }
        depots = trChoices(json["depots"])
    }

    /// What a driver needs, as the district names it in Settings.
    public var requiredWords: String {
        required.isEmpty
            ? "No credential is named in Settings, so nobody is checked."
            : "A driver needs: \(required.joined(separator: ", ")). A driver missing one, or holding one that has expired, is not put on a route or a day's coverage."
    }

    public func nameForm() -> TRForm {
        TRForm(title: "Name a driver", intro: "Only people who work in the Transportation department are listed.",
               fields: [TRField("person", "Person", .pick(people), required: true),
                        TRField("depot", "Depot", .pick([TRChoice.none()] + depots))],
               submit: "Name as a driver", call: .tr_save_driver,
               build: { v in .object(["p_id": .null, "p_person": TRForm.blank(v["person"]), "p_depot": TRForm.blank(v["depot"]),
                                      "p_status": .null, "p_note": .null]) },
               said: { _ in "Driver named." })
    }

    public func editForm(_ driver: Driver) -> TRForm {
        let id = driver.id
        let person = driver.person
        return TRForm(title: "Edit \(driver.name)",
                      fields: [TRField("depot", "Depot", .pick([TRChoice.none()] + depots), value: driver.depot ?? ""),
                               TRField("status", "Status", .pick([TRChoice(id: "Active", label: "Active"), TRChoice(id: "Inactive", label: "Inactive")]),
                                       value: driver.status, required: true),
                               TRField("note", "Note", .long, value: driver.note ?? "", help: "Nothing about health or credentials goes here.")],
                      submit: "Save", call: .tr_save_driver,
                      build: { v in .object(["p_id": .string(id), "p_person": .string(person), "p_depot": TRForm.blank(v["depot"]),
                                             "p_status": TRForm.blank(v["status"]), "p_note": TRForm.blank(v["note"])]) })
    }
}

/// Who drives each route on a day (tr_coverage), from Human Resource's absences. Why a driver is off is not shown.
public struct TRCoverage: Sendable, Equatable {
    public struct Route: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var driver: String?
        public var driverName: String?
        public var state: String
        public var coveringName: String?
        public var note: String?
        public var why: String?

        public var needsCover: Bool {
            ["Absent", "Not ready", "No driver", "Asked off", "Cover is off", "Cover not ready"].contains(state)
        }

        public var hasCover: Bool { ["Covered", "Cover is off", "Cover not ready"].contains(state) }

        public var tone: String {
            switch state {
            case "Driving", "Covered": return "ok"
            case "Asked off", "No driver": return "warn"
            default: return "bad"
            }
        }

        /// The day in words, as the website says it.
        public var words: String {
            switch state {
            case "Covered":
                return "\(coveringName ?? "A driver") covers\(driverName.map { " for \($0)" } ?? "")\(note.map { ": \($0)" } ?? "")."
            case "Cover is off": return "\(coveringName ?? "The covering driver") is off that day. Choose someone else."
            case "Cover not ready": return "\(coveringName ?? "The covering driver") is not ready to drive\(why.map { ": \($0)" } ?? "")."
            case "Absent": return "\(driverName ?? "The driver") is off. Choose who covers it."
            case "Not ready": return "\(driverName ?? "The driver") is not ready to drive\(why.map { ": \($0)" } ?? "")."
            case "Asked off": return "\(driverName ?? "The driver") asked to be off; it is not decided yet."
            case "No driver": return "No driver is named for this route."
            default: return "\(driverName ?? "The driver") drives it."
            }
        }
    }

    public struct Driver: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var ready: Bool
        public var route: String?
        public var absence: String?
        public var covering: String?
    }

    public var allowed: Bool
    public var reason: String?
    public var day: String
    public var schoolDay: Bool
    public var canCover: Bool
    public var routes: [Route]
    public var drivers: [Driver]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        day = json["day"]?.string ?? ""
        schoolDay = trBool(json["school_day"])
        canCover = trBool(json["can_cover"])
        routes = (json["routes"]?.array ?? []).compactMap { r in
            guard let id = trText(r["id"]) else { return nil }
            return Route(id: id, name: r["name"]?.string ?? "", driver: trText(r["driver"]), driverName: r["driver_name"]?.string,
                         state: r["state"]?.string ?? "", coveringName: r["covering_name"]?.string, note: r["note"]?.string,
                         why: r["why"]?.string)
        }
        drivers = (json["drivers"]?.array ?? []).compactMap { d in
            guard let id = trText(d["id"]) else { return nil }
            return Driver(id: id, name: d["name"]?.string ?? "", ready: trBool(d["ready"]), route: d["route"]?.string,
                          absence: d["absence"]?.string, covering: trText(d["covering"]))
        }
    }

    public static func args(day: String?) -> JSONValue { .object(["p_day": day.map { JSONValue.string($0) } ?? .null]) }

    public var toCover: [Route] { routes.filter(\.needsCover) }

    /// Who could cover a route that day: ready, not off, not already covering, and not the route's own driver.
    public func candidates(_ route: Route) -> [TRChoice] {
        drivers.filter { $0.ready && $0.absence != "Absent" && $0.covering == nil && $0.id != route.driver }.map { d in
            TRChoice(id: d.id, label: d.name + (d.route.map { " (drives \($0))" } ?? "") + (d.absence != nil ? ", asked off" : ""))
        }
    }

    public func coverForm(_ route: Route) -> TRForm {
        let id = route.id
        let day = self.day
        return TRForm(title: "Cover \(route.name)",
                      intro: "On \(PlainDay.words(day)). Only drivers who are ready and not off that day are listed.",
                      fields: [TRField("driver", "Driver", .pick(candidates(route)), required: true),
                               TRField("note", "Note", help: "Nothing about why a driver is off goes here.")],
                      submit: "Cover the route", call: .tr_cover_route,
                      build: { v in .object(["p_route": .string(id), "p_day": .string(day), "p_driver": TRForm.blank(v["driver"]),
                                             "p_note": TRForm.blank(v["note"])]) },
                      said: { _ in "Route covered." })
    }

    public func uncoverArgs(_ route: Route) -> JSONValue {
        .object(["p_route": .string(route.id), "p_day": .string(day), "p_driver": .null, "p_note": .null])
    }
}

// MARK: - Fleet (tr_fleet)

public struct TRFleetHome: Sendable, Equatable {
    public struct Vehicle: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: String
        public var kind: String
        public var capacity: Int
        public var wheelchair: Int
        public var belts: Bool?
        public var modelYear: String?
        public var make: String?
        public var plate: String?
        public var depot: String?
        public var depotName: String?
        public var route: String?
        public var status: String
        public var note: String?
        public var odometer: Int?
        public var odometerOn: String?
        public var yearStartOdometer: Int?
        public var gallons: Double
        public var today: [String: String]

        public var beltsWords: String {
            switch belts {
            case .some(true): return "Three-point belts: yes"
            case .some(false): return "Three-point belts: no"
            case .none: return "Three-point belts: not recorded"
            }
        }

        /// "104,320 miles, read Dec 20, 2026. 10,320 this school year."
        public var odometerWords: String {
            guard let odometer else { return "No odometer reading yet." }
            var words = "\(odometer.formatted()) miles"
            if let odometerOn { words += ", read \(PlainDay.words(odometerOn))" }
            words += "."
            if let start = yearStartOdometer, odometer >= start { words += " \((odometer - start).formatted()) this school year." }
            return words
        }

        /// "Pre-trip passed. Post-trip not done."
        public var todayWords: String {
            let pre = today["Pre-trip"].map { "Pre-trip \($0.lowercased())" } ?? "Pre-trip not done"
            let post = today["Post-trip"].map { "Post-trip \($0.lowercased())" } ?? "Post-trip not done"
            return "\(pre). \(post)."
        }

        public var nextKind: Inspection.Kind? {
            if today["Pre-trip"] == nil { return .preTrip }
            if today["Post-trip"] == nil { return .postTrip }
            return nil
        }

        public var tone: String {
            switch status {
            case "In service": return "ok"
            case "Out of service": return "warn"
            default: return ""
            }
        }
    }

    public struct Failed: Sendable, Equatable, Identifiable {
        public var id: String
        public var day: String
        public var number: String
        public var kind: String
        public var items: String
        public var by: String
        public var critical: Bool
        public var workOrder: String?
        public var workOrderStatus: String?
    }

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var label: String
        public var critical: Bool
        public var sort: Int
        public var active: Bool
    }

    public struct Depot: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var address: String?
        public var lat: Double?
        public var lng: Double?
        public var active: Bool
        public var vehicles: Int
    }

    public var allowed: Bool
    public var canFleet: Bool
    public var sample: Bool
    public var kinds: [String]
    public var vehicles: [Vehicle]
    public var failed: [Failed]
    public var checklist: [Item]
    public var depots: [Depot]
    public var rules: [String]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canFleet = trBool(json["can_fleet"])
        sample = trBool(json["sample"])
        kinds = trStrings(json["kinds"])
        vehicles = (json["vehicles"]?.array ?? []).compactMap { v in
            guard let id = trText(v["id"]) else { return nil }
            var today: [String: String] = [:]
            for (kind, result) in v["today"]?.object ?? [:] { if let result = result.string { today[kind] = result } }
            return Vehicle(id: id, number: trText(v["number"]) ?? "", kind: v["kind"]?.string ?? "", capacity: trInt(v["capacity"]),
                           wheelchair: trInt(v["wheelchair_positions"]), belts: v["three_point_belts"]?.bool,
                           modelYear: trText(v["model_year"]), make: v["make"]?.string, plate: v["plate"]?.string,
                           depot: trText(v["depot"]), depotName: v["depot_name"]?.string, route: v["route"]?.string,
                           status: v["status"]?.string ?? "", note: v["note"]?.string,
                           odometer: v["odometer"]?.number.map { Int($0) }, odometerOn: v["odometer_on"]?.string,
                           yearStartOdometer: v["year_start_odometer"]?.number.map { Int($0) },
                           gallons: trDouble(v["gallons_this_year"]) ?? 0, today: today)
        }
        failed = (json["failed"]?.array ?? []).compactMap { f in
            guard let id = trText(f["id"]) else { return nil }
            return Failed(id: id, day: f["day"]?.string ?? "", number: trText(f["number"]) ?? "", kind: f["kind"]?.string ?? "",
                          items: f["items"]?.string ?? "", by: f["by"]?.string ?? "", critical: trBool(f["critical"]),
                          workOrder: f["work_order"]?.string, workOrderStatus: f["work_order_status"]?.string)
        }
        checklist = (json["checklist"]?.array ?? []).compactMap { i in
            guard let id = trText(i["id"]) else { return nil }
            return Item(id: id, kind: i["kind"]?.string ?? "", label: i["label"]?.string ?? "", critical: trBool(i["critical"]),
                        sort: trInt(i["sort"]), active: trBool(i["active"]))
        }
        depots = (json["depots"]?.array ?? []).compactMap { d in
            guard let id = trText(d["id"]) else { return nil }
            return Depot(id: id, name: d["name"]?.string ?? "", address: d["address"]?.string, lat: trDouble(d["lat"]),
                         lng: trDouble(d["lng"]), active: trBool(d["active"]), vehicles: trInt(d["vehicles"]))
        }
        rules = ["rule", "kinds_rule", "records_rule"].compactMap { json[$0]?["asks"]?.string }
    }

    /// Vehicles that need a look first: out of service, then the rest by number.
    public var vehiclesFirst: [Vehicle] {
        vehicles.sorted { a, b in
            if (a.status == "Out of service") != (b.status == "Out of service") { return a.status == "Out of service" }
            return a.number.localizedStandardCompare(b.number) == .orderedAscending
        }
    }

    /// An office staff member's inspection of any bus, with the district's checklist for the next one due today.
    public func inspection(_ vehicle: Vehicle) -> Inspection? {
        guard let kind = vehicle.nextKind else { return nil }
        let items = checklist.filter { $0.kind == kind.rawValue && $0.active }.sorted { $0.sort < $1.sort }
            .map { MyBus.Item(id: $0.id, label: $0.label, critical: $0.critical) }
        return Inspection(vehicle: vehicle.id, kind: kind, items: items)
    }

    private static func yn(_ value: Bool?) -> String {
        switch value {
        case .some(true): return "yes"
        case .some(false): return "no"
        case .none: return ""
        }
    }

    public func vehicleForm(_ vehicle: Vehicle?) -> TRForm {
        let id = vehicle?.id
        let depotChoices = [TRChoice.none()] + depots.map { TRChoice(id: $0.id, label: $0.name) }
        return TRForm(title: vehicle == nil ? "Add a vehicle" : "Edit vehicle \(vehicle?.number ?? "")",
                      fields: [
                          TRField("number", "Number", value: vehicle?.number ?? "", required: true),
                          TRField("kind", "Kind", .pick(kinds.map { TRChoice(id: $0, label: $0) }), value: vehicle?.kind ?? "School bus", required: true),
                          TRField("capacity", "Seats", .whole, value: vehicle.map { String($0.capacity) } ?? "", required: true,
                                  help: "Passengers the maker designed it for."),
                          TRField("wheelchair_positions", "Wheelchair positions", .whole, value: String(vehicle?.wheelchair ?? 0)),
                          TRField("three_point_belts", "Three-point seat belts",
                                  .pick([TRChoice.none("Not recorded"), TRChoice(id: "yes", label: "Yes"), TRChoice(id: "no", label: "No")]),
                                  value: Self.yn(vehicle?.belts), help: "Leave it as not recorded when you do not know."),
                          TRField("model_year", "Model year", .whole, value: vehicle?.modelYear ?? ""),
                          TRField("make", "Make", value: vehicle?.make ?? ""),
                          TRField("plate", "Plate", value: vehicle?.plate ?? ""),
                          TRField("depot", "Depot", .pick(depotChoices), value: vehicle?.depot ?? ""),
                          TRField("status", "Status", .pick(["In service", "Out of service", "Retired"].map { TRChoice(id: $0, label: $0) }),
                                  value: vehicle?.status ?? "In service", required: true),
                          TRField("note", "Note", .long, value: vehicle?.note ?? ""),
                      ],
                      submit: "Save", call: .tr_save_vehicle,
                      build: { v in
                          // The website sends the form's fields as typed; the server reads and checks each one.
                          let keys = ["number", "kind", "capacity", "wheelchair_positions", "three_point_belts", "model_year", "make", "plate",
                                      "depot", "status", "note"]
                          var fields: [String: JSONValue] = [:]
                          for key in keys { fields[key] = .string((v[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) }
                          return .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_fields": .object(fields)])
                      })
    }

    public static func depotForm(_ depot: Depot?) -> TRForm {
        let id = depot?.id
        return TRForm(title: depot == nil ? "Add a depot" : "Edit \(depot?.name ?? "the depot")",
                      fields: [TRField("name", "Name", value: depot?.name ?? "", required: true),
                               TRField("address", "Address", value: depot?.address ?? ""),
                               TRField("lat", "Latitude", .decimal, value: depot?.lat.map { String($0) } ?? ""),
                               TRField("lng", "Longitude", .decimal, value: depot?.lng.map { String($0) } ?? ""),
                               TRField("active", "In use", .yesNo, value: depot?.active == false ? "No" : "Yes")],
                      submit: "Save", call: .tr_save_depot,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_name": TRForm.blank(v["name"]),
                                             "p_address": TRForm.blank(v["address"]), "p_lat": TRForm.number(v["lat"]),
                                             "p_lng": TRForm.number(v["lng"]), "p_active": TRForm.yes(v["active"])]) })
    }

    public static func itemForm(_ item: Item?) -> TRForm {
        let id = item?.id
        return TRForm(title: item == nil ? "Add a checklist item" : "Edit checklist item",
                      intro: "A failed item opens a repair in Work Order; a failed critical item also takes the bus out of service.",
                      fields: [TRField("kind", "Inspection", .pick([TRChoice(id: "Pre-trip", label: "Pre-trip"), TRChoice(id: "Post-trip", label: "Post-trip")]),
                                       value: item?.kind ?? "Pre-trip", required: true),
                               TRField("label", "What is checked", value: item?.label ?? "", required: true),
                               TRField("critical", "Takes the bus out of service if it fails", .yesNo, value: item?.critical == true ? "Yes" : "No"),
                               TRField("sort", "Order", .whole, value: String(item?.sort ?? 100)),
                               TRField("active", "In use", .yesNo, value: item?.active == false ? "No" : "Yes")],
                      submit: "Save", call: .tr_save_inspection_item,
                      build: { v in .object(["p_id": id.map { JSONValue.string($0) } ?? .null, "p_kind": TRForm.blank(v["kind"]),
                                             "p_label": TRForm.blank(v["label"]), "p_critical": TRForm.yes(v["critical"]),
                                             "p_sort": TRForm.number(v["sort"]), "p_active": TRForm.yes(v["active"])]) })
    }

    public static func readingForm(_ vehicle: Vehicle) -> TRForm {
        let id = vehicle.id
        return TRForm(title: "Reading for bus \(vehicle.number)",
                      intro: vehicle.odometer.map { "Last read \($0.formatted())." } ?? "No reading yet.",
                      fields: [TRField("odometer", "Odometer", .whole),
                               TRField("gallons", "Fuel put in (gallons)", .decimal),
                               TRField("note", "Note", help: "Needed when the odometer reads less than the last reading, such as when it was replaced.")],
                      submit: "Save", call: .tr_record_reading,
                      build: { v in .object(["p_vehicle": .string(id), "p_odometer": TRForm.number(v["odometer"]),
                                             "p_gallons": TRForm.number(v["gallons"]), "p_note": TRForm.blank(v["note"])]) },
                      said: { _ in "Reading saved." },
                      check: { v in
                          let a = (v["odometer"] ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                          let b = (v["gallons"] ?? "").trimmingCharacters(in: .whitespaces).isEmpty
                          return a && b ? "Give the odometer, the fuel, or both." : nil
                      })
    }
}

// MARK: - Trips (tr_trips, tr_trip, tr_trip_rates)

public struct TRTripsHome: Sendable, Equatable {
    public struct Trip: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var purpose: String
        public var destination: String
        public var campusName: String
        public var status: String
        public var seated: Bool
        public var students: Int
        public var adults: Int
        public var wheelchair: Int
        public var leavesAt: String?
        public var returnsAt: String?
        public var estimate: Double?
        public var actualCost: Double?
        public var requestedBy: String
        public var decisionNote: String?
        public var mine: Bool
        public var sample: Bool

        /// "30 students, 2 adults, 1 needing a wheelchair spot".
        public var riderWords: String {
            var parts = [trCount(students, "student", "students"), trCount(adults, "adult", "adults")]
            if wheelchair > 0 { parts.append("\(wheelchair) needing a wheelchair spot") }
            return parts.joined(separator: ", ")
        }

        /// "Waiting for a bus", "Buses on it; waiting for approval", or the status.
        public var statusWords: String {
            if status == "Requested" { return seated ? "Buses on it; waiting for approval" : "Waiting for a bus" }
            return status
        }

        public var tone: String {
            switch status {
            case "Requested": return "warn"
            case "Approved", "Completed": return "ok"
            case "Denied", "Cancelled": return "bad"
            default: return ""
            }
        }

        public var cost: Double? { actualCost ?? estimate }
    }

    public var allowed: Bool
    public var reason: String?
    public var canSchedule: Bool
    public var canRates: Bool
    public var canOffice: Bool
    public var trips: [Trip]
    public var campuses: [TRChoice]
    public var accounts: [TRChoice]
    public var perMile: Double?
    public var perHour: Double?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        canSchedule = trBool(json["can"]?["schedule"])
        canRates = trBool(json["can"]?["rates"])
        canOffice = trBool(json["can"]?["office"])
        trips = (json["trips"]?.array ?? []).compactMap { TRTripsHome.trip($0) }
        campuses = trChoices(json["campuses"])
        accounts = (json["accounts"]?.array ?? []).compactMap { a in
            guard let id = trText(a["id"]) else { return nil }
            return TRChoice(id: id, label: a["name"]?.string ?? a["key"]?.string ?? "")
        }
        perMile = trDouble(json["rates"]?["per_mile"])
        perHour = trDouble(json["rates"]?["per_hour"])
    }

    static func trip(_ t: JSONValue) -> Trip? {
        guard let id = trText(t["id"]) else { return nil }
        return Trip(id: id, kind: t["kind"]?.string ?? "", purpose: t["purpose"]?.string ?? "", destination: t["destination"]?.string ?? "",
                    campusName: t["campus_name"]?.string ?? "", status: t["status"]?.string ?? "", seated: trBool(t["seated"]),
                    students: trInt(t["students"]), adults: trInt(t["adults"]), wheelchair: trInt(t["wheelchair"]),
                    leavesAt: t["leaves_at"]?.string, returnsAt: t["returns_at"]?.string, estimate: trDouble(t["estimate"]),
                    actualCost: trDouble(t["actual_cost"]), requestedBy: t["requested_by"]?.string ?? "",
                    decisionNote: t["decision_note"]?.string, mine: trBool(t["mine"]), sample: trBool(t["sample"]))
    }

    public static var args: JSONValue { .object(["p_status": .null]) }

    public var waiting: [Trip] { trips.filter { $0.status == "Requested" } }
    public var ahead: [Trip] { trips.filter { $0.status == "Approved" } }
    public var earlier: [Trip] { trips.filter { !["Requested", "Approved"].contains($0.status) } }

    public var says: String {
        canSchedule
            ? "Trips any campus asks a bus for. Put buses and drivers on each; then the requester's supervisor or principal, a chief or the superintendent approves it."
            : "Ask for a bus for a field trip or an activity. Transportation puts a bus and a driver on it, then your supervisor or principal approves it."
    }

    public func requestForm() -> TRForm {
        TRForm(title: "Ask for a bus",
               intro: "Transportation puts a bus and a driver on it, then your supervisor or principal approves it. Name no student.",
               fields: [
                   TRField("purpose", "What the trip is for", value: "", required: true, help: "A few words, such as \"Science museum, 5th grade\"."),
                   TRField("destination", "Where it goes", required: true),
                   TRField("campus", "Campus it leaves from", .pick(campuses), required: true),
                   TRField("kind", "Kind of trip", .pick([TRChoice(id: "Field trip", label: "Field trip"),
                                                          TRChoice(id: "Extracurricular", label: "Extracurricular activity")]),
                           value: "Field trip", required: true),
                   TRField("day", "Day", .day, required: true),
                   TRField("return_day", "Day it comes back", .day, help: "Only when it is not the same day."),
                   TRField("leaves", "Leaves at", .clock, required: true),
                   TRField("returns", "Back at", .clock, required: true),
                   TRField("students", "Students", .whole, required: true),
                   TRField("adults", "Adults", .whole, value: "0"),
                   TRField("wheelchair", "Riders needing a wheelchair spot", .whole, value: "0"),
                   TRField("miles", "Round-trip miles", .decimal, help: "There and back, about. It makes the estimate fuller."),
                   TRField("account", "Budget account that pays", .pick(accounts), required: true),
               ],
               submit: "Send to Transportation", call: .tr_request_trip,
               build: { v in
                   var fields: [String: JSONValue] = [:]
                   for (key, value) in v {
                       let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
                       if !text.isEmpty { fields[key] = .string(text) }
                   }
                   return .object(["p_fields": .object(fields)])
               },
               said: { reply in "Sent. \(reply["id"]?.string ?? "The trip") waits for a bus." })
    }

    /// "$1,234.50", or nil without an amount.
    public static func money(_ value: Double?) -> String? {
        guard let value else { return nil }
        return value.formatted(.currency(code: "USD"))
    }

    /// "Mon, Jan 25, 2027, 12:30 PM to 3:30 PM", in the phone's time zone; both days in full when it comes back another day.
    public static func when(_ trip: Trip, timeZone: TimeZone = .current) -> String {
        guard let leaves = TRTripsHome.moment(trip.leavesAt) else { return "" }
        var day = Date.FormatStyle(date: .abbreviated, time: .shortened).weekday(.abbreviated)
        day.timeZone = timeZone
        guard let back = TRTripsHome.moment(trip.returnsAt) else { return leaves.formatted(day) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        if calendar.isDate(leaves, inSameDayAs: back) {
            var clock = Date.FormatStyle(date: .omitted, time: .shortened)
            clock.timeZone = timeZone
            return "\(leaves.formatted(day)) to \(back.formatted(clock))"
        }
        return "\(leaves.formatted(day)) to \(back.formatted(day))"
    }

    static func moment(_ iso: String?) -> Date? {
        guard let iso else { return nil }
        let reader = ISO8601DateFormatter()
        reader.formatOptions = [.withInternetDateTime]
        if let date = reader.date(from: iso) { return date }
        reader.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return reader.date(from: iso)
    }
}

/// One trip, opened from the list (tr_trip): what it is, the district's checks, the buses on it, and who may do what.
public struct TRTripCard: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var trip: TRTripsHome.Trip?
    public var checks: [CheckReason]
    public var estimate: String?
    public var buses: [String]
    public var maySchedule: Bool
    public var mayDecide: Bool
    public var mayComplete: Bool
    public var mayCancel: Bool
    public var rule: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        trip = json["trip"].flatMap { TRTripsHome.trip($0) }
        let reasons = json["rec"]?["reasons"]?.array ?? json["checks"]?.array ?? []
        checks = reasons.compactMap { row in
            if row["skipped"]?.bool == true { return nil }
            return CheckReason(name: row["name"]?.string ?? "", ok: row["ok"]?.bool, text: row["text"]?.string ?? "", fix: row["fix"]?.string)
        }
        if let amount = trDouble(json["estimate"]?["amount"]) {
            estimate = "About \(TRTripsHome.money(amount) ?? ""), \(json["estimate"]?["basis"]?.string?.lowercased() ?? "an estimate")."
        } else {
            estimate = nil
        }
        buses = (json["assigned"]?.array ?? []).map { row in
            "\(row["kind"]?.string ?? "Bus") \(trText(row["number"]) ?? ""), \(row["driver_name"]?.string ?? "no driver yet"), "
                + "\(trInt(row["students"])) students and \(trInt(row["adults"])) adults"
        }
        maySchedule = trBool(json["can"]?["schedule"])
        mayDecide = trBool(json["can"]?["decide"])
        mayComplete = trBool(json["can"]?["complete"])
        mayCancel = trBool(json["can"]?["cancel"])
        rule = json["rule"]?["asks"]?.string
    }

    public static func args(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    /// Who's on first.
    public var next: WhoIsNext {
        guard let trip else { return WhoIsNext() }
        switch trip.status {
        case "Requested" where !trip.seated:
            return WhoIsNext(who: maySchedule ? "" : "Transportation", mine: maySchedule,
                             text: maySchedule ? "Put a bus and a driver on it. Then it goes to its approver." : "Transportation puts a bus and a driver on it first.")
        case "Requested":
            return WhoIsNext(who: mayDecide ? "" : "the approver", mine: mayDecide,
                             text: mayDecide ? "Seats are set. The approval is yours, with Face ID." : "Seats are set. It waits for its approver now.")
        case "Approved":
            return WhoIsNext(who: mayComplete ? "" : "Transportation", mine: mayComplete,
                             text: mayComplete ? "After the trip, record the miles and the driver hours." : "Approved. Transportation records how it went afterwards.")
        default:
            return WhoIsNext(text: "The trip is \(trip.status.lowercased()).")
        }
    }

    /// The to-do the decision card opens for this trip's approval (transportation.trips, "tr-trip:<id>:approve"). The
    /// card asks Face ID, and the district checks again that this person may decide it.
    public static func approvalItem(_ trip: TRTripsHome.Trip) -> WorkItem {
        WorkItem(source: "transportation.trips", stack: "transportation", key: "tr-trip:\(trip.id):approve",
                 title: "Approve the trip: \(trip.purpose)", detail: "\(trip.destination), \(trip.riderWords)", due: nil, link: nil)
    }

    public static func cancelForm(_ trip: TRTripsHome.Trip) -> TRForm {
        let id = trip.id
        return TRForm(title: "Cancel \(id)", intro: "Whoever asked for it sees your reason.",
                      fields: [TRField("reason", "Why", .long, required: true)],
                      submit: "Cancel the trip", call: .tr_cancel_trip,
                      build: { v in .object(["p_id": .string(id), "p_reason": TRForm.blank(v["reason"])]) },
                      said: { _ in "Cancelled." })
    }

    public static func completeForm(_ trip: TRTripsHome.Trip) -> TRForm {
        let id = trip.id
        return TRForm(title: "How \(id) went",
                      fields: [TRField("miles", "Miles driven, all vehicles together", .decimal, required: true),
                               TRField("hours", "Driver hours, all drivers together", .decimal, required: true),
                               TRField("note", "Note")],
                      submit: "Save", call: .tr_complete_trip,
                      build: { v in .object(["p_id": .string(id), "p_miles": TRForm.number(v["miles"]), "p_hours": TRForm.number(v["hours"]),
                                             "p_note": TRForm.blank(v["note"])]) },
                      said: { reply in "Recorded. The trip cost \(TRTripsHome.money(trDouble(reply["cost"])) ?? "what the rates say")." })
    }
}

/// What a trip costs (tr_trip_rates): Transportation's planning rates. Nothing is paid from here.
public struct TRTripRates: Sendable, Equatable {
    public struct Rate: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var amount: Double
        public var startsOn: String
        public var note: String?
        public var confirmedBy: String?

        public var line: String {
            let amount = TRTripsHome.money(self.amount) ?? ""
            return "\(amount)\(kind == "Per mile" ? " a mile" : " an hour"), from \(PlainDay.words(startsOn))"
                + (confirmedBy.map { ". Confirmed by \($0)." } ?? ".")
        }
    }

    public var allowed: Bool
    public var canSet: Bool
    public var rates: [Rate]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canSet = trBool(json["can_set"])
        rates = (json["rates"]?.array ?? []).compactMap { r in
            guard let id = trText(r["id"]), let amount = trDouble(r["amount"]) else { return nil }
            return Rate(id: id, kind: r["kind"]?.string ?? "", amount: amount, startsOn: r["starts_on"]?.string ?? "",
                        note: r["note"]?.string, confirmedBy: r["confirmed_by"]?.string)
        }
    }

    public static func rateForm() -> TRForm {
        TRForm(title: "Set a trip rate", intro: "Trip estimates use the rates in force on the trip day. Nothing is paid from here.",
               fields: [TRField("kind", "Rate", .pick([TRChoice(id: "Per mile", label: "Per mile"), TRChoice(id: "Driver per hour", label: "Driver per hour")]),
                                value: "Per mile", required: true),
                        TRField("amount", "Amount in dollars", .decimal, required: true),
                        TRField("starts", "From", .day, required: true),
                        TRField("note", "Note", help: "Where the rate comes from, such as the board's fee schedule.")],
               submit: "Save", call: .tr_save_trip_rate,
               build: { v in .object(["p_kind": TRForm.blank(v["kind"]), "p_amount": TRForm.number(v["amount"]),
                                      "p_starts_on": TRForm.blank(v["starts"]), "p_note": TRForm.blank(v["note"])]) },
               said: { _ in "Rate saved." })
    }
}

// MARK: - Special transportation (tr_special, tr_drills, tr_need_reveal)

public struct TRSpecialHome: Sendable, Equatable {
    public struct NeedRider: Sendable, Equatable, Identifiable {
        public var rider: String
        public var name: String?
        public var campusName: String
        public var since: String?
        public var runs: [String]
        public var sample: Bool
        public var id: String { rider }

        public var shownName: String { name ?? "Name not shared" }

        public var line: String {
            "\(campusName). \(runs.isEmpty ? "Not on a run today" : "Today: " + runs.joined(separator: ", "))."
                + (since.map { " Since \(PlainDay.words($0))." } ?? "")
        }
    }

    public struct RunCheck: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var route: String?
        public var bus: String?
        public var aide: String?
        public var checks: [CheckReason]
    }

    public struct AideRun: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var aide: String?
    }

    public var allowed: Bool
    public var reason: String?
    public var day: String
    public var riders: [NeedRider]
    public var runs: [RunCheck]
    public var allRuns: [AideRun]
    public var people: [TRChoice]
    public var plans: [String]
    public var restraints: [String]

    private static let fixes = [
        "Wheelchair spots": "Put a bus with enough wheelchair spots on the route, on Fleet or Stops and routes.",
        "Aide": "Name an aide on this run.",
        "Restraints": "Ask the driver to check before the run.",
    ]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        day = json["day"]?.string ?? ""
        riders = (json["riders"]?.array ?? []).compactMap { r in
            guard let rider = trText(r["rider"]) else { return nil }
            return NeedRider(rider: rider, name: r["name"]?.string, campusName: r["campus_name"]?.string ?? "", since: r["since"]?.string,
                             runs: trStrings(r["runs"]), sample: trBool(r["sample"]))
        }
        runs = (json["runs"]?.array ?? []).compactMap { n in
            guard let id = trText(n["id"]) else { return nil }
            let checks: [CheckReason] = (n["checks"]?.array ?? []).map { c in
                let label = c["label"]?.string ?? ""
                let tone = c["tone"]?.string
                let ok: Bool? = tone == "ok" ? true : (tone == "bad" ? false : nil)
                return CheckReason(name: label, ok: ok, text: c["detail"]?.string ?? "", fix: ok == true ? nil : TRSpecialHome.fixes[label])
            }
            return RunCheck(id: id, name: n["name"]?.string ?? "", route: n["route"]?.string, bus: trText(n["bus"]),
                            aide: n["aide"]?.string, checks: checks)
        }
        allRuns = (json["all_runs"]?.array ?? []).compactMap { n in
            guard let id = trText(n["id"]) else { return nil }
            return AideRun(id: id, name: n["name"]?.string ?? "", aide: n["aide"]?.string)
        }
        people = (json["people"]?.array ?? []).compactMap { p in
            guard let id = trText(p["id"]) else { return nil }
            let name = p["name"]?.string ?? ""
            return TRChoice(id: id, label: p["title"]?.string.map { "\(name), \($0)" } ?? name)
        }
        plans = trStrings(json["plans"])
        restraints = trStrings(json["restraints"])
    }

    public static let says = "Riders whose plan in Student Records requires something of the ride, and what each run lacks, in counts for routing. What a rider needs opens one rider at a time, with a reason, and each opening is written down."

    public static func revealArgs(rider: String, reason: String) -> JSONValue {
        .object(["p_rider": .string(rider), "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
    }

    /// Record what a plan requires of a rider's ride. With no rider given, the form asks which one first.
    public func needForm(rider: String?, name: String?, riders: [TRChoice], current: TRNeed?) -> TRForm {
        var fields: [TRField] = []
        if rider == nil { fields.append(TRField("rider", "Rider", .pick(riders), required: true)) }
        fields += [
            TRField("plan", "The plan that requires it", .pick(plans.map { TRChoice(id: $0, label: $0) }), value: current?.plan ?? "", required: true,
                    help: "Student Records must show this plan in force for the student."),
            TRField("plan_date", "Date of the plan or meeting", .day, value: current?.planDate ?? ""),
            TRField("wheelchair", "Rides in a wheelchair", .yesNo, value: current?.wheelchair == true ? "Yes" : "No"),
            TRField("restraint", "Car seat, vest or other restraint", .pick([TRChoice.none()] + restraints.map { TRChoice(id: $0, label: $0) }),
                    value: current?.restraint ?? ""),
            TRField("aide", "An aide rides with them", .yesNo, value: current?.aide == true ? "Yes" : "No"),
            TRField("door_to_door", "Picked up and dropped off at home", .yesNo, value: current?.doorToDoor == true ? "Yes" : "No"),
            TRField("note", "Note for the driver and aide", .long, value: current?.note ?? "",
                    help: "Only what the people on the bus need to do. Write no diagnosis. It is kept locked and opens with a reason."),
        ]
        let fixed = rider
        return TRForm(title: name.map { "What \($0)'s ride needs" } ?? "Record what a plan requires",
                      intro: "Record only what the plan in Student Records requires of the ride. Saving again replaces the record, and the earlier one is kept.",
                      fields: fields, submit: "Save", call: .tr_record_need,
                      build: { v in
                          var p: [String: JSONValue] = ["plan": TRForm.blank(v["plan"]), "wheelchair": TRForm.yes(v["wheelchair"]),
                                                        "aide": TRForm.yes(v["aide"]), "door_to_door": TRForm.yes(v["door_to_door"])]
                          for key in ["plan_date", "restraint", "note"] {
                              let value = TRForm.blank(v[key])
                              if !value.isNull { p[key] = value }
                          }
                          return .object(["p_rider": .string(fixed ?? (v["rider"] ?? "")), "p": .object(p)])
                      })
    }

    public static func endNeedForm(rider: String) -> TRForm {
        TRForm(title: "End this record", intro: "The record is kept.",
               fields: [TRField("reason", "Why does it end?", .long, required: true, help: "Such as \"the plan of 1/12 no longer requires it\".")],
               submit: "End it", call: .tr_end_need,
               build: { v in .object(["p_rider": .string(rider), "p_reason": TRForm.blank(v["reason"])]) },
               said: { _ in "Ended." })
    }

    public func aideForm(_ run: AideRun) -> TRForm {
        let id = run.id
        return TRForm(title: "Aide on \(run.name)",
                      intro: "An aide sees this run on My bus, and what its riders need. Someone works in the Transportation department before they can be named.",
                      fields: [TRField("person", "Aide", .pick([TRChoice.none("No aide")] + people)),
                               TRField("from", "From", .day, help: "Today when left empty.")],
                      submit: "Save", call: .tr_set_run_aide,
                      build: { v in .object(["p_run": .string(id), "p_person": TRForm.blank(v["person"]), "p_from": TRForm.blank(v["from"])]) })
    }

    public func drillForm() -> TRForm {
        TRForm(title: "Record a drill",
               fields: [TRField("run", "Run", .pick(allRuns.map { TRChoice(id: $0.id, label: $0.name) }), required: true),
                        TRField("day", "Day", .day, required: true),
                        TRField("riders", "Riders on the bus", .whole, required: true),
                        TRField("note", "Note", help: "Such as which door was used, or how long it took.")],
               submit: "Save", call: .tr_record_drill,
               build: { v in .object(["p_day": TRForm.blank(v["day"]), "p_run": TRForm.blank(v["run"]),
                                      "p_riders": TRForm.number(v["riders"]), "p_note": TRForm.blank(v["note"])]) },
               said: { _ in "Drill recorded." })
    }
}

/// What one rider's ride needs, opened with a reason (tr_need_reveal).
public struct TRNeed: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var plan: String?
    public var planDate: String?
    public var startsOn: String?
    public var wheelchair: Bool
    public var restraint: String?
    public var aide: Bool
    public var doorToDoor: Bool
    public var note: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? (json["plan"] != nil)
        reason = json["reason"]?.string
        plan = json["plan"]?.string
        planDate = json["plan_date"]?.string
        startsOn = json["starts_on"]?.string
        wheelchair = trBool(json["wheelchair"])
        restraint = json["restraint"]?.string
        aide = trBool(json["aide"])
        doorToDoor = trBool(json["door_to_door"])
        note = json["note"]?.string
    }

    /// "A wheelchair spot, a car seat and an aide on the bus."
    public var words: String {
        var parts: [String] = []
        if wheelchair { parts.append("a wheelchair spot") }
        if let restraint { parts.append(restraint == "Other restraint" ? "a restraint" : "a \(restraint.lowercased())") }
        if aide { parts.append("an aide on the bus") }
        if doorToDoor { parts.append("pickup and drop-off at home") }
        guard !parts.isEmpty else { return "Nothing recorded." }
        let joined = parts.count == 1 ? parts[0] : parts.dropLast().joined(separator: ", ") + " and " + (parts.last ?? "")
        return joined.prefix(1).uppercased() + joined.dropFirst() + "."
    }
}

public struct TRDrills: Sendable, Equatable {
    public struct Drill: Sendable, Equatable, Identifiable {
        public var id: String
        public var day: String
        public var run: String
        public var bus: String?
        public var riders: Int
        public var note: String?
        public var by: String
        public var sample: Bool
    }

    public var allowed: Bool
    public var rule: String?
    public var drills: [Drill]
    public var runsWithout: [String]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        rule = json["rule"]?.string
        drills = (json["drills"]?.array ?? []).compactMap { d in
            guard let id = trText(d["id"]) else { return nil }
            return Drill(id: id, day: d["day"]?.string ?? "", run: d["run"]?.string ?? "", bus: trText(d["bus"]), riders: trInt(d["riders"]),
                         note: d["note"]?.string, by: d["by"]?.string ?? "", sample: trBool(d["sample"]))
        }
        runsWithout = trStrings(json["runs_without"])
    }

    public var withoutWords: String? {
        guard !runsWithout.isEmpty else { return nil }
        return "\(trCount(runsWithout.count, "run has", "runs have")) no drill this school year: \(runsWithout.joined(separator: ", "))."
    }
}

// MARK: - Incidents (tr_incidents, tr_collision_report)

public struct TRIncidentsHome: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: String
        public var kind: String
        public var at: String?
        public var run: String?
        public var bus: String?
        public var students: Int
        public var status: String
        public var toFile: Int
        public var collision: String?
        public var sample: Bool

        /// "Riverbend north, afternoon, bus 101".
        public var place: String {
            [run, bus.map { "bus \($0)" }].compactMap { $0 }.joined(separator: ", ")
        }

        public var statusWords: String {
            var words = status == "Referred" ? "Sent to the campus" : status
            if toFile > 0 { words += ", \(toFile) to file" }
            if collision == "To complete" { words += ", collision facts to record" }
            return words
        }

        public var tone: String {
            if toFile > 0 || collision == "To complete" { return "bad" }
            return status == "Closed" ? "" : "warn"
        }
    }

    public var allowed: Bool
    public var office: Bool
    public var incidents: [Row]
    public var kinds: [String]
    /// "run|<id>" or "bus|<id>": where the incident happened.
    public var places: [TRChoice]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        office = trBool(json["office"])
        incidents = (json["incidents"]?.array ?? []).compactMap { i in
            guard let id = trText(i["id"]) else { return nil }
            return Row(id: id, number: i["number"]?.string ?? "", kind: i["kind"]?.string ?? "", at: i["at"]?.string,
                       run: i["run"]?.string, bus: trText(i["bus"]), students: trInt(i["students"]), status: i["status"]?.string ?? "",
                       toFile: trInt(i["to_file"]), collision: i["collision"]?.string, sample: trBool(i["sample"]))
        }
        kinds = trStrings(json["kinds"])
        let runs: [TRChoice] = (json["runs"]?.array ?? []).compactMap { n in
            guard let id = trText(n["id"]) else { return nil }
            return TRChoice(id: "run|\(id)", label: (n["name"]?.string ?? "") + (trText(n["bus"]).map { ", bus \($0)" } ?? ""))
        }
        let buses: [TRChoice] = (json["buses"]?.array ?? []).compactMap { b in
            guard let id = trText(b["id"]) else { return nil }
            return TRChoice(id: "bus|\(id)", label: "Bus \(trText(b["number"]) ?? ""), not on a run")
        }
        places = runs + buses
    }

    public var open: [Row] { incidents.filter { $0.status != "Closed" } }
    public var closed: [Row] { incidents.filter { $0.status == "Closed" } }

    public var says: String {
        office
            ? "Every incident on a bus or route, for the Transportation office. What happened and who opens one incident at a time, and each opening is written down."
            : "Incidents you reported, and those sent to your campus for discipline. What happened and who opens one at a time, and each opening is written down."
    }

    /// The run a place names, to list its riders (tr_run_riders); nil for a bus alone.
    public static func run(of place: String) -> String? {
        place.hasPrefix("run|") ? String(place.dropFirst(4)) : nil
    }

    public static func ridersArgs(run: String) -> JSONValue { .object(["p_run": .string(run)]) }

    /// The riders of a run, to name up to three students (tr_run_riders).
    public static func riders(_ reply: JSONValue) -> [TRChoice] {
        (reply["riders"]?.array ?? []).compactMap { r in
            guard let id = trText(r["student"]) else { return nil }
            return TRChoice(id: id, label: r["name"]?.string ?? "")
        }
    }

    public func reportForm(place: String, riders: [TRChoice], now: Date = Date()) -> TRForm {
        var fields = [
            TRField("kind", "Kind", .pick(kinds.map { TRChoice(id: $0, label: $0) }), required: true),
            TRField("at", "When", .moment, value: ISO8601DateFormatter().string(from: now), required: true),
            TRField("where", "Where on the bus or route", help: "Such as \"back seats\" or \"Elm and 5th stop\"."),
            TRField("what", "What happened", .long, required: true,
                    help: "What you saw and did, in a few sentences. It is kept locked. Name a student below, not here."),
        ]
        if !riders.isEmpty {
            for i in 1...3 {
                fields.append(TRField("student_\(i)", i == 1 ? "Student involved" : "Student involved \(i)", .pick([TRChoice.none()] + riders)))
            }
        }
        return TRForm(title: "Report an incident",
                      intro: "Write what happened here and nowhere else: it is kept locked. A behavior incident goes to the students' campus, where an administrator decides.",
                      fields: fields, submit: "Report", call: .tr_report_incident,
                      build: { v in TRIncidentsHome.reportArgs(place: place, values: v) },
                      said: { reply in "Reported as \(reply["number"]?.string ?? "an incident")." })
    }

    static func reportArgs(place: String, values v: [String: String]) -> JSONValue {
        var p: [String: JSONValue] = [:]
        let parts = place.split(separator: "|").map(String.init)
        if parts.count == 2 { p[parts[0] == "run" ? "run" : "vehicle"] = .string(parts[1]) }
        p["kind"] = TRForm.blank(v["kind"])
        p["at"] = TRForm.blank(v["at"])
        let whereOn = TRForm.blank(v["where"])
        if !whereOn.isNull { p["where"] = whereOn }
        p["what"] = TRForm.blank(v["what"])
        var students: [String] = []
        for i in 1...3 {
            if let s = v["student_\(i)"], !s.isEmpty, !students.contains(s) { students.append(s) }
        }
        p["students"] = .array(students.map { JSONValue.string($0) })
        return .object(["p": .object(p)])
    }

    // Collision facts, from tr_incident's collision.

    public static let beltKinds = ["Lap and shoulder (three-point)", "Lap only", "None"]

    /// Injuries typed one a line as "who, injury, belt worn": "Student, bruised arm, yes". No names. Nil when a line
    /// doesn't read.
    public static func injuries(_ text: String) -> [JSONValue]? {
        var out: [JSONValue] = []
        let who = ["student": "Student", "adult": "Adult"]
        let belt = ["yes": "Yes", "no": "No", "not known": "Not known"]
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let parts = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 3, let w = who[parts[0].lowercased()], !parts[1].isEmpty, let b = belt[parts[2].lowercased()] else { return nil }
            out.append(.object(["who": .string(w), "injury": .string(parts[1]), "belt": .string(b)]))
        }
        return out
    }

    public static func collisionForm(incident: String, current: JSONValue?) -> TRForm {
        let injuriesNow = (current?["injuries"]?.array ?? []).map { j in
            "\(j["who"]?.string ?? ""), \(j["injury"]?.string ?? ""), \(j["belt"]?.string ?? "")"
        }.joined(separator: "\n")
        return TRForm(title: "Collision facts",
                      intro: "What Education Code 34.015 asks after a school bus collision, as read. Name no one.",
                      fields: [TRField("belts", "Seat belts on the bus", .pick(beltKinds.map { TRChoice(id: $0, label: $0) }),
                                       value: current?["belts"]?.string ?? "", required: true),
                               TRField("students", "Students involved", .whole, value: trText(current?["students"]) ?? "", required: true),
                               TRField("adults", "Adults involved", .whole, value: trText(current?["adults"]) ?? "", required: true),
                               TRField("injuries", "Injuries, one a line", .long, value: injuriesNow,
                                       help: "Student or adult, the injury, and whether a belt was worn: \"Student, bruised arm, yes\". Leave empty when no one was hurt.")],
                      submit: "Save", call: .tr_record_collision,
                      build: { v in .object(["p_incident": .string(incident), "p": .object([
                          "belts": TRForm.blank(v["belts"]), "students": TRForm.number(v["students"]), "adults": TRForm.number(v["adults"]),
                          "injuries": .array(TRIncidentsHome.injuries(v["injuries"] ?? "") ?? []),
                      ])]) },
                      check: { v in TRIncidentsHome.injuries(v["injuries"] ?? "") == nil
                          ? "Write each injury like \"Student, bruised arm, yes\": student or adult, the injury, and yes, no or not known for a belt." : nil })
    }

    public static func incidentArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
}

/// The yearly collision worksheet (tr_collision_report): for a person to check, never filed from here.
public struct TRCollisionReport: Sendable, Equatable {
    public struct Collision: Sendable, Equatable, Identifiable {
        public var number: String
        public var day: String
        public var bus: String?
        public var busType: String?
        public var belts: String?
        public var students: Int
        public var adults: Int
        public var injuries: String
        public var id: String { number }
    }

    public var allowed: Bool
    public var reason: String?
    public var state: String
    public var note: String
    public var asks: String?
    public var collisions: [Collision]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        state = json["state"]?.string ?? ""
        note = json["note"]?.string ?? ""
        asks = json["asks"]?.string
        collisions = (json["collisions"]?.array ?? []).map { c in
            let injuries = (c["injuries"]?.array ?? []).map { j in
                "\(j["who"]?.string ?? ""), \(j["injury"]?.string ?? ""), belt \((j["belt"]?.string ?? "").lowercased())"
            }
            return Collision(number: c["number"]?.string ?? "", day: c["day"]?.string ?? "", bus: trText(c["bus"]), busType: c["bus_type"]?.string,
                             belts: c["belts"]?.string, students: trInt(c["students"]), adults: trInt(c["adults"]),
                             injuries: injuries.isEmpty ? "No injuries" : injuries.joined(separator: "; "))
        }
    }

    public static func args(from: String, to: String) -> JSONValue { .object(["p_from": .string(from), "p_to": .string(to)]) }
}

// MARK: - What the rules ask (tr_rules_overview)

public struct TRRules: Sendable, Equatable {
    public struct Requirement: Sendable, Equatable, Identifiable {
        public var code: String
        public var topic: String
        public var label: String
        public var asks: String
        public var confirm: String?
        public var whereRead: String
        public var id: String { code }
    }

    public struct Source: Sendable, Equatable, Identifiable {
        public var id: String
        public var citation: String
        public var title: String
        public var kind: String
        public var readOn: String?
        public var read: String?
        public var says: String?
        public var url: String?
    }

    public struct Topic: Sendable, Equatable, Identifiable {
        public var title: String
        public var requirements: [Requirement]
        public var id: String { title }
    }

    public var allowed: Bool
    public var notRead: Int
    public var topics: [Topic]
    public var sources: [Source]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        notRead = trInt(json["not_read"])
        let all: [Requirement] = (json["requirements"]?.array ?? []).map { r in
            Requirement(code: r["code"]?.string ?? UUID().uuidString, topic: r["topic"]?.string ?? "", label: r["label"]?.string ?? "",
                        asks: r["asks"]?.string ?? "", confirm: r["confirm"]?.string,
                        whereRead: TRRules.citeText(citation: r["citation"]?.string, cite: r["cite"]?.string))
        }
        topics = trStrings(json["topics"]).map { t in Topic(title: t, requirements: all.filter { $0.topic == t }) }
        sources = (json["sources"]?.array ?? []).compactMap { s in
            guard let id = trText(s["id"]) else { return nil }
            return Source(id: id, citation: s["citation"]?.string ?? "", title: s["title"]?.string ?? "", kind: s["kind"]?.string ?? "",
                          readOn: s["read_on"]?.string, read: s["read"]?.string, says: s["says"]?.string, url: s["url"]?.string)
        }
    }

    /// "Tex. Educ. Code 48.151, 48.151(b)(1)": the citation, with the section added when it doesn't already hold it.
    public static func citeText(citation: String?, cite: String?) -> String {
        let c = citation ?? ""
        guard let s = cite, !s.isEmpty else { return c }
        if c.isEmpty { return s }
        // The citation already holds the section when it appears there not followed by another digit.
        var held = false
        var search = c.startIndex..<c.endIndex
        while let found = c.range(of: s, range: search) {
            let before: Character? = found.lowerBound == c.startIndex ? nil : c[c.index(before: found.lowerBound)]
            let after: Character? = found.upperBound == c.endIndex ? nil : c[found.upperBound]
            let cleanBefore = before.map { !($0.isNumber || $0 == ".") } ?? true
            let cleanAfter = after.map { !$0.isNumber } ?? true
            if cleanBefore && cleanAfter { held = true; break }
            search = found.upperBound..<c.endIndex
        }
        return held ? c : "\(c), \(s)"
    }

    public static let says = "What Texas and federal sources ask of student transportation, as read at the source. This is a reading aid, not a finding: it never says the district meets a rule or that a rider counts for funding. No attorney has reviewed these readings and they are not legal advice. Pause and confirm with your board policy and counsel."

    public var notReadWords: String? {
        guard notRead > 0 else { return nil }
        return "\(notRead) of \(sources.count) sources could not be read at the source. Each says Not read below. Nothing in the system rests on them."
    }
}
