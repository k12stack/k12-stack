import Foundation

// Homes and distance, road maps and address books, and turn by turn on the phone (0761 to 0763). Each screen reads the
// server function the website reads (tr_homes, tr_homes_to_look, tr_directions_list, tr_directions), and every change
// is the stack's own function, which checks the person again.
// What the screens hold to: roads and addresses are in the district's own database, so no home and no address is sent
// anywhere to be placed or measured; a list says which riders a person needs to look at and never where a home is; a
// distance never says a rider qualifies; and a turn-by-turn description is a proposal until a person says it was checked.
// Loading a road map or an address book is done from a computer in the district, set up on the website.

/// "2026-11-24" as "Nov 24, 2026". Nil when there is no day.
private func trShownDay(_ text: String?) -> String? { text.map { PlainDay.words($0) } }

private func trRuleWords(_ rule: JSONValue?) -> String? {
    guard let rule, let asks = rule["asks"]?.string else { return nil }
    let cite = [rule["citation"]?.string, rule["cite"]?.string].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    return cite.isEmpty ? asks : "\(cite). \(asks)"
}

// MARK: - Homes and distance (tr_homes)

/// A road map or an address book: whose it is, how much it holds, and whether it is the one in use.
public struct TRRoadFile: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable { case roads, addresses }

    public var id: String
    public var kind: Kind
    public var source: String
    public var madeOn: String?
    public var state: String
    public var credit: String?
    public var holds: String
    public var usedBy: String?
    public var usedAt: String?
    public var sample: Bool

    init?(json row: JSONValue, kind: Kind) {
        guard let id = trText(row["id"]) else { return nil }
        self.id = id
        self.kind = kind
        source = row["source"]?.string ?? ""
        madeOn = row["made_on"]?.string
        state = row["state"]?.string ?? ""
        credit = trText(row["credit"])
        switch kind {
        case .roads:
            holds = "\(trCount(trInt(row["roads"]), "stretch", "stretches")) of road, \(Int((trDouble(row["miles"]) ?? 0).rounded())) miles"
        case .addresses:
            holds = "\(trCount(trInt(row["addresses"]), "address", "addresses")) on \(trCount(trInt(row["streets"]), "street", "streets"))"
        }
        usedBy = row["used_by"]?.string
        usedAt = row["used_at"]?.string
        sample = trBool(row["sample"])
    }

    /// "Made up for the demo, as of Nov 24, 2026".
    public var title: String { trShownDay(madeOn).map { "\(source), as of \($0)" } ?? source }

    /// "In use", "Ready to use", "Still loading" or "Not in use".
    public var stateWords: String {
        switch state {
        case "In use": return usedBy.map { "In use. Put in use by \($0)." } ?? "In use"
        case "Ready": return "Ready to use"
        case "Loading": return "Still loading"
        default: return "Not in use"
        }
    }

    public var inUse: Bool { state == "In use" }
    public var canBeUsed: Bool { state == "Ready" || state == "Replaced" }

    public var useForm: TRForm {
        let id = self.id
        let roads = kind == .roads
        let key = roads ? "p_map" : "p_book"
        return TRForm(title: roads ? "Put this road map in use" : "Put this address book in use",
                      intro: roads
                          ? "It takes the place of the one in use. Distances measured on the earlier map are measured again before they are recorded or confirmed. Records already confirmed do not change."
                          : "It takes the place of the one in use. Home points already placed stay.",
                      fields: [], submit: "Put in use", call: roads ? .tr_use_road_map : .tr_use_address_file,
                      build: { _ in .object([key: .string(id)]) },
                      said: { reply in
                          let outside = trInt(reply["campuses_outside"])
                          return outside == 0 ? "In use." : "In use. \(trCount(outside, "campus is", "campuses are")) outside the area it covers."
                      })
    }

    public var removeForm: TRForm {
        let id = self.id
        let roads = kind == .roads
        let key = roads ? "p_map" : "p_book"
        return TRForm(title: roads ? "Remove this road map" : "Remove this address book",
                      intro: roads
                          ? "Its roads and the distances measured on it are deleted. Categories already recorded and descriptions already written stay."
                          : "Its addresses are deleted. Home points already placed stay.",
                      fields: [], submit: "Remove", call: roads ? .tr_remove_road_map : .tr_remove_address_file,
                      build: { _ in .object([key: .string(id)]) },
                      said: { _ in "Removed." })
    }
}

public struct TRHomes: Sendable, Equatable {
    /// Where a campus's homes and distances stand.
    public struct Campus: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var landmark: String?
        public var hasPoint: Bool
        public var riders: Int
        public var homes: Int
        public var measured: Int
        public var twoPlus: Int
        public var close: Int
        public var look: Int
        public var notFound: Int
        public var noAddress: Int
        public var problems: Int
        public var differs: Int
        public var toRecord: Int
        public var toConfirm: Int
        public var yours: Int

        init?(json row: JSONValue) {
            guard let id = trText(row["id"]) else { return nil }
            self.id = id
            name = row["name"]?.string ?? ""
            landmark = trText(row["landmark"])
            hasPoint = trBool(row["has_point"])
            riders = trInt(row["riders"])
            homes = trInt(row["homes"])
            measured = trInt(row["measured"])
            twoPlus = trInt(row["two_plus"])
            close = trInt(row["close"])
            look = trInt(row["look"])
            notFound = trInt(row["not_found"])
            noAddress = trInt(row["no_address"])
            problems = trInt(row["problems"])
            differs = trInt(row["differs"])
            toRecord = trInt(row["to_record"])
            toConfirm = trInt(row["to_confirm"])
            yours = trInt(row["yours"])
        }

        /// "24 riders, 24 home points, 24 measured, 19 at two miles or more."
        public var line: String {
            "\(trCount(riders, "rider", "riders")), \(trCount(homes, "home point", "home points")), \(measured) measured, \(twoPlus) at two miles or more."
        }

        /// How many riders a person needs to look at.
        public var needsPerson: Int { look + notFound + close + problems + differs }

        /// The ones a person looks at, and those with no address to place.
        public var canLook: Bool { needsPerson + noAddress > 0 }

        /// What this campus still needs, in words, most pressing first.
        public var needs: [String] {
            var out: [String] = []
            if !hasPoint { out.append("No campus point to measure from. Set its landmark on the Map.") }
            if riders > homes { out.append("\(trCount(riders - homes, "rider has", "riders have")) no home point") }
            if homes > measured && hasPoint { out.append("\(trCount(homes - measured, "home is", "homes are")) not measured") }
            if needsPerson > 0 { out.append("\(trCount(needsPerson, "rider needs", "riders need")) a person to look") }
            if toRecord > 0 { out.append("\(trCount(toRecord, "rider is", "riders are")) two miles or more and not recorded") }
            if toConfirm > 0 { out.append("\(trCount(toConfirm, "record waits", "records wait")) to be confirmed") }
            return out
        }

        public var recordForm: TRForm {
            let id = self.id
            return TRForm(title: "Record \(name)",
                          intro: "\(trCount(toRecord, "rider lives", "riders live")) two miles or more from the campus landmark on the road map, and \(toRecord == 1 ? "has" : "have") no category yet or only an estimate. Each is recorded as Two or more miles with its distance. Close calls, private roads and shorter distances are left for you. Nothing is confirmed by this.",
                          fields: [], submit: "Record \(toRecord)", call: .tr_record_measured,
                          build: { _ in .object(["p_campus": .string(id)]) },
                          said: { "\(trCount(trInt($0["recorded"]), "rider", "riders")) recorded. A second person confirms them." })
        }

        public var confirmForm: TRForm {
            let id = self.id
            return TRForm(title: "Confirm \(name)",
                          intro: "You are saying these road distances of two miles or more are right for \(name). Your name goes on each. Ones you recorded yourself are left for another person.",
                          fields: [TRField("basis", "What you relied on", .long, help: "Optional: such as the road map and its date, or the ones you checked by hand.")],
                          submit: "Confirm \(max(0, toConfirm - yours))", call: .tr_confirm_measured,
                          build: { v in .object(["p_campus": .string(id), "p_basis": TRForm.blank(v["basis"])]) },
                          said: { "\(trCount(trInt($0["confirmed"]), "rider", "riders")) confirmed." })
        }
    }

    public var allowed: Bool
    public var riders: Int
    public var campuses: [Campus]
    public var roadMaps: [TRRoadFile]
    public var addressBooks: [TRRoadFile]
    public var canPlace: Bool
    public var canMeasure: Bool
    public var canConfirm: Bool
    public var closeMiles: Double
    public var note: String
    public var rule: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        riders = trInt(json["riders"])
        campuses = (json["campuses"]?.array ?? []).compactMap(Campus.init(json:))
        roadMaps = (json["road_maps"]?.array ?? []).compactMap { TRRoadFile(json: $0, kind: .roads) }
        addressBooks = (json["address_books"]?.array ?? []).compactMap { TRRoadFile(json: $0, kind: .addresses) }
        canPlace = trBool(json["can_place"])
        canMeasure = trBool(json["can_measure"])
        canConfirm = trBool(json["can_confirm"])
        closeMiles = trDouble(json["close_miles"]) ?? 0.1
        note = json["note"]?.string ?? ""
        rule = trRuleWords(json["rule"])
    }

    /// More riders than this, and Riders opens one campus at a time, as on the website.
    public static let big = 3000
    public var isLarge: Bool { riders > Self.big }

    public var roadMap: TRRoadFile? { roadMaps.first(where: \.inUse) }
    public var addressBook: TRRoadFile? { addressBooks.first(where: \.inUse) }
    public var sample: Bool { roadMap?.sample == true || addressBook?.sample == true }

    /// The campus Riders opens on: all of them (nil) in a smaller district, the first one in a large one, or the one picked.
    public func campus(picked: String?) -> String? {
        if let picked, campuses.contains(where: { $0.id == picked }) { return picked }
        return isLarge ? campuses.first?.id : nil
    }

    /// The campuses as choices, each with how many riders it has.
    public var campusChoices: [TRChoice] { campuses.map { TRChoice(id: $0.id, label: "\($0.name) (\($0.riders))") } }

    /// What is not loaded yet. Nil when both are in use.
    public var missing: String? {
        switch (roadMap == nil, addressBook == nil) {
        case (true, true): return "No road map and no address book is in use yet. Both are under Roads and addresses on the Map."
        case (true, false): return "No road map is in use yet, so nothing can be measured. Look under Roads and addresses on the Map."
        case (false, true): return "No address book is in use yet, so homes are placed one at a time or from a file. Look under Roads and addresses on the Map."
        case (false, false): return nil
        }
    }

    // Which of a campus's steps this person can take now.
    public func mayPlace(_ c: Campus) -> Bool { canPlace && addressBook != nil && c.riders > c.homes }
    public func mayMeasure(_ c: Campus) -> Bool { canMeasure && roadMap != nil && c.hasPoint && c.homes > c.measured }
    public func mayRecord(_ c: Campus) -> Bool { canMeasure && c.toRecord > 0 }
    public func mayConfirm(_ c: Campus) -> Bool { canConfirm && c.toConfirm > c.yours }

    public static func campusArgs(_ campus: String) -> JSONValue { .object(["p_campus": .string(campus)]) }

    /// Measures one rider's home, from the check card.
    public static func measureArgs(campus: String, rider: String) -> JSONValue {
        .object(["p_campus": .string(campus), "p_rider": .string(rider)])
    }

    /// What several calls of one step add up to: each call stops itself well before the server's limit.
    public static func add(_ reply: JSONValue, to total: [String: Int], keys: [String]) -> [String: Int] {
        var out = total
        for key in keys { out[key, default: 0] += trInt(reply[key]) }
        return out
    }

    /// Whether the server says some are left for another call.
    public static func someLeft(_ reply: JSONValue) -> Bool { trInt(reply["left"]) > 0 }

    public static let placeKeys = ["placed", "look", "not_found", "no_address"]

    /// "21 homes placed. 2 to look at. 1 not found."
    public static func placedWords(_ total: [String: Int]) -> String {
        let look = total["look"] ?? 0, notFound = total["not_found"] ?? 0, none = total["no_address"] ?? 0
        var out = ["\(trCount((total["placed"] ?? 0) + look, "home", "homes")) placed."]
        if look > 0 { out.append("\(look) to look at.") }
        if notFound > 0 { out.append("\(notFound) not found.") }
        if none > 0 { out.append("\(none) with no address shared.") }
        return out.joined(separator: " ")
    }

    public static func measuredWords(_ total: [String: Int]) -> String {
        "\(trCount(total["measured"] ?? 0, "home", "homes")) measured by road."
    }
}

/// The riders of a campus a person needs to look at, and why (tr_homes_to_look). Never where a home is.
public struct TRHomesToLook: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public var rider: String
        public var name: String?
        public var grade: String?
        public var what: String
        public var why: String
        public var id: String { "\(rider)-\(what)-\(why)" }

        public var shownName: String { name ?? "Name not shared" }

        /// The address lookup placed this one and asks a person to say the point is right.
        public var pointToCheck: Bool { why.contains("its neighbors") || why.contains("another ZIP") }
    }

    public var allowed: Bool
    public var campusName: String
    public var riders: [Row]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        campusName = json["campus_name"]?.string ?? ""
        riders = (json["riders"]?.array ?? []).compactMap { row in
            guard let rider = trText(row["rider"]) else { return nil }
            return Row(rider: rider, name: row["name"]?.string, grade: trText(row["grade"]), what: row["what"]?.string ?? "", why: row["why"]?.string ?? "")
        }
    }

    public static func okArgs(_ rider: String) -> JSONValue { .object(["p_rider": .string(rider)]) }
}

/// An address or a corner turned into a point (tr_find_place), for a stop's form.
public struct TRPlaces: Sendable, Equatable {
    public struct Place: Sendable, Equatable {
        public var label: String
        public var how: String?
        public var note: String?
        public var lat: Double
        public var lng: Double

        /// "Sample Oak Street and Sample 26th Street (corner on the road map)".
        public var words: String { how.map { "\(label) (\($0.lowercased()))" } ?? label }
    }

    public var refused: String?
    public var places: [Place]

    public init(json: JSONValue) {
        refused = TRForm.refusal(json)
        places = (json["places"]?.array ?? []).compactMap { row in
            guard let lat = trDouble(row["lat"]), let lng = trDouble(row["lng"]) else { return nil }
            return Place(label: row["label"]?.string ?? "", how: row["how"]?.string, note: trText(row["note"]), lat: lat, lng: lng)
        }
    }

    public static func args(_ text: String) -> JSONValue { .object(["p_text": .string(text)]) }

    /// What the form says after a search.
    public var says: String {
        if let refused { return refused }
        guard let first = places.first else { return "Nothing was found." }
        if places.count > 1 { return "\(places.count) places match. The first is filled in: \(first.words). Check it on the map." }
        return first.note ?? "Found: \(first.words)"
    }
}

// MARK: - Turn by turn (tr_directions_list, tr_directions)

public struct TRTurnsHome: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var miles: String?
        public var dailyMiles: String?
        public var state: String
        public var whole: Bool

        public var written: Bool { state != "None yet" }
        public var canBeWritten: Bool { state == "None yet" || state == "Out of date" }

        /// "44.5 miles a day. The State worksheet has 24.5."
        public var line: String {
            var out: [String] = []
            if let miles { out.append("\(miles) miles a day.") }
            if let dailyMiles { out.append("The State worksheet has \(dailyMiles).") }
            if !whole { out.append("A part is missing.") }
            return out.joined(separator: " ")
        }

        public var tone: String { state == "Checked" ? "ok" : state == "None yet" ? "" : "warn" }
    }

    public var allowed: Bool
    public var canWrite: Bool
    public var hasMap: Bool
    public var routes: [Row]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canWrite = trBool(json["can_write"])
        hasMap = trBool(json["has_map"])
        routes = (json["routes"]?.array ?? []).compactMap { row in
            guard let id = trText(row["route"]) else { return nil }
            return Row(id: id, name: row["name"]?.string ?? "", miles: trText(row["miles"]), dailyMiles: trText(row["daily_miles"]),
                       state: row["state"]?.string ?? "None yet", whole: row["whole"]?.bool ?? true)
        }
    }

    public static func args(_ route: String) -> JSONValue { .object(["p_route": .string(route)]) }

    public static func wroteWords(_ reply: JSONValue) -> String {
        let miles = trText(reply["miles"]) ?? "0"
        return reply["whole"]?.bool == false ? "Written, \(miles) miles. A part has no way on the road map." : "Written, \(miles) miles a day."
    }
}

/// One route's description: every part of the bus's day, turn by turn with the miles.
public struct TRTurns: Sendable, Equatable {
    public struct Step: Sendable, Equatable {
        public var say: String
        public var tenths: String
        public var soFar: String
    }

    public struct Leg: Sendable, Equatable, Identifiable {
        public var id: Int
        public var from: String
        public var to: String
        public var at: String?
        public var run: String?
        public var direction: String?
        public var note: String?
        public var steps: [Step]
        public var line: [TRPoint]

        /// "2. Sample Quarry Road at Farm Road 7 to Sample Oak Street at 1st, 07:26".
        public var title: String { "\(id). \(from) to \(to)\(at.map { ", " + $0 } ?? "")" }
        public var runWords: String { run.map { r in "\(r)\(direction.map { ", " + $0.lowercased() } ?? "")" } ?? "No riders on board" }
    }

    public struct Version: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var miles: String
        public var replacedOn: String?
        public var line: String { "\(miles) miles\(trShownDay(replacedOn).map { ", replaced \($0)" } ?? "")" }
    }

    public var allowed: Bool
    public var canCheck: Bool
    public var hasDepot: Bool
    public var untimed: Int
    public var note: String
    public var rule: String?
    public var versions: [Version]
    /// The description's own id, or nil when the route has none yet.
    public var id: String?
    public var name: String
    public var miles: String
    public var minutes: Int
    public var current: Bool
    public var fresh: Bool
    public var whole: Bool
    public var sample: Bool
    public var source: String
    public var builtAt: String?
    public var builtBy: String?
    public var replacedOn: String?
    public var checkedHow: String?
    public var checkedBy: String?
    public var checkedAt: String?
    public var legs: [Leg]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        canCheck = trBool(json["can_check"])
        hasDepot = trBool(json["has_depot"])
        untimed = trInt(json["untimed"])
        note = json["note"]?.string ?? ""
        rule = trRuleWords(json["rule"])
        versions = (json["versions"]?.array ?? []).compactMap { row in
            guard let id = trText(row["id"]) else { return nil }
            return Version(id: id, name: row["name"]?.string ?? "", miles: trText(row["miles"]) ?? "0", replacedOn: row["replaced_on"]?.string)
        }
        let d = json["description"]
        id = trText(d?["id"])
        name = d?["name"]?.string ?? ""
        miles = trText(d?["miles"]) ?? "0"
        minutes = trInt(d?["minutes"])
        current = d?["state"]?.string == "Current"
        fresh = trBool(d?["fresh"])
        whole = trBool(d?["whole"])
        sample = trBool(d?["sample"])
        source = [d?["source"]?.string, d?["credit"]?.string].compactMap { $0 }.joined(separator: ". ")
        builtAt = d?["built_at"]?.string
        builtBy = d?["built_by"]?.string
        replacedOn = d?["replaced_on"]?.string
        checkedHow = d?["checked_how"]?.string
        checkedBy = d?["checked_by"]?.string
        checkedAt = d?["checked_at"]?.string
        legs = (d?["legs"]?.array ?? []).enumerated().map { item in
            let row = item.element
            // The line is latitude and longitude in turn, in millionths of a degree.
            let flat = (row["line"]?.array ?? []).compactMap { $0.number }
            let line = stride(from: 0, to: flat.count - 1, by: 2).map { TRPoint(lat: flat[$0] / 1_000_000, lng: flat[$0 + 1] / 1_000_000) }
            let steps = (row["steps"]?.array ?? []).map { s in
                Step(say: s["say"]?.string ?? "", tenths: trText(s["tenths"]) ?? "", soFar: trText(s["so_far"]) ?? "")
            }
            return Leg(id: item.offset + 1, from: row["from"]?.string ?? "", to: row["to"]?.string ?? "", at: trText(row["at"]),
                       run: trText(row["run"]), direction: trText(row["direction"]), note: trText(row["note"]), steps: steps, line: line)
        }
    }

    public static func args(route: String, version: String? = nil) -> JSONValue {
        .object(["p_route": .string(route), "p_id": version.map { JSONValue.string($0) } ?? .null])
    }

    public var headline: String {
        "\(miles) miles in a day, about \(trCount(minutes, "minute", "minutes")) of driving without the time at stops."
    }

    public var writtenWords: String {
        var out = "Written \(trShownDay(builtAt) ?? "earlier")\(builtBy.map { " by \($0)" } ?? "")."
        if let on = trShownDay(replacedOn) { out += " Replaced \(on)." }
        return out
    }

    public var checkedWords: String {
        guard let how = checkedHow else { return "Not checked by a person yet." }
        let who = [checkedBy, trShownDay(checkedAt)].compactMap { $0 }.joined(separator: ", ")
        return who.isEmpty ? "Checked: \(how)." : "Checked: \(how), \(who)."
    }

    /// What to know before relying on it, most pressing first.
    public var warnings: [String] {
        var out: [String] = []
        if current && !fresh { out.append("The route or the road map changed since this was written. Write it again.") }
        if !hasDepot { out.append("This route has no depot with a point, so the way from where the bus is parked is left out. The handbook asks for it.") }
        if untimed > 0 { out.append("\(trCount(untimed, "run has", "runs have")) a stop with no time, so the order of the runs may be wrong.") }
        return out
    }

    public var others: [Version] { versions.filter { $0.id != id } }
    public var mayAccept: Bool { canCheck && current && fresh && whole && checkedHow == nil && id != nil }

    public var acceptForm: TRForm? {
        guard let id else { return nil }
        return TRForm(title: "Say it was checked",
                      intro: "This puts \(miles) miles a day on the route's line of the Route Services worksheet, with your name and how it was checked.",
                      fields: [TRField("how", "How it was checked", .long, required: true, help: "Such as \"Driven on December 3 and read from the odometer\".")],
                      submit: "Use its miles", call: .tr_accept_directions,
                      build: { v in .object(["p_id": .string(id), "p_how": TRForm.blank(v["how"])]) },
                      said: { "\(trText($0["daily_miles"]) ?? "0") daily miles on the State worksheet." })
    }

    /// The description as plain text, to print or share. It names stops and streets, never a student.
    public var paper: String {
        var out = [name, "\(miles) miles in a day. \(writtenWords) \(checkedWords)", ""]
        for leg in legs {
            out.append(leg.title)
            out.append(leg.runWords)
            if let note = leg.note { out.append(note) }
            for step in leg.steps { out.append("  \(step.say): \(step.tenths) (\(step.soFar) so far)") }
            out.append("")
        }
        out.append("Miles are to the nearest tenth. A part under a tenth is not rounded up. Roads: \(source). \(note)")
        return out.joined(separator: "\n")
    }
}
