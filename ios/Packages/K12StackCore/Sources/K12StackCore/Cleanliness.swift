import Foundation

/// Cleanliness inspections on the phone (Work Order Stack, 0270; the phone's screen 0274). The same functions the
/// website uses: cleanliness_scorecard, cleanliness_walks and record_cleanliness_inspection. Levels run from 1, the
/// cleanest, to 5; each area has the district's target, and a rating at or under its target meets it.
public enum Cleanliness {
    public struct Level: Sendable, Equatable, Identifiable {
        public var level: Int
        public var name: String
        public var meaning: String
        public var id: Int { level }
    }

    public struct Area: Sendable, Equatable, Identifiable {
        public var area: String
        public var target: Int
        public var id: String { area }
    }

    public struct Place: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var campus: Bool
    }

    public struct Campus: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var walks: Int
        public var lastDay: String?
        public var average: Double?
        public var levelName: String
        public var rated: Int
        public var met: Int
        public var tone: String
        public var priorAverage: Double?
        public var due: Bool
        public var followUp: String?
        /// The worst rating on the latest walk, in words ("Restrooms (Gym): level 4, target 3").
        public var worst: String?

        /// "Last inspected Dec 3, 2026: average 2.4, Ordinary tidiness. 9 of 11 areas at target."
        public var line: String {
            guard let lastDay, let average else { return "No cleanliness inspection is recorded." }
            return "Last inspected \(PlainDay.words(lastDay)): average \(Cleanliness.number(average)), \(levelName). "
                + "\(met) of \(rated) areas at target."
        }

        /// Better, worse or the same as the walk before, when there was one. Lower is cleaner.
        public var change: String? {
            guard let average, let priorAverage else { return nil }
            if abs(average - priorAverage) < 0.05 { return "Same as the walk before." }
            return average < priorAverage
                ? "Cleaner than the walk before (\(Cleanliness.number(priorAverage)))."
                : "Less clean than the walk before (\(Cleanliness.number(priorAverage)))."
        }
    }

    public struct AreaScore: Sendable, Equatable, Identifiable {
        public var area: String
        public var target: Int
        public var average: Double
        public var met: Int
        public var rated: Int
        public var tone: String
        public var id: String { area }
    }

    public struct Scorecard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var levels: [Level]
        public var areas: [Area]
        public var places: [Place]
        public var campuses: [Campus]
        public var byArea: [AreaScore]
        public var canInspect: Bool
        public var intervalDays: Int
        public var followUpLevel: Int
        public var districtAverage: Double?
        public var districtLevelName: String
        public var districtMet: Int
        public var districtRated: Int
        public var districtTone: String
        public var due: Int
        public var sample: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            levels = (json["levels"]?.array ?? []).compactMap { row in
                guard let n = row["level"]?.number else { return nil }
                return Level(level: Int(n), name: row["name"]?.string ?? "", meaning: row["meaning"]?.string ?? "")
            }
            areas = (json["areas"]?.array ?? []).compactMap { row in
                guard let name = row["area"]?.string else { return nil }
                return Area(area: name, target: Int(row["target"]?.number ?? 3))
            }
            places = (json["locations"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Place(id: id, name: row["name"]?.string ?? "", campus: row["campus"]?.bool ?? false)
            }
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                var worst: String?
                if let w = row["worst"], let area = w["area"]?.string, let level = w["level"]?.number {
                    let place = w["place"]?.string.map { " (\($0))" } ?? ""
                    worst = "\(area)\(place): level \(Int(level)), target \(Int(w["target"]?.number ?? 3))"
                }
                return Campus(id: id, name: row["name"]?.string ?? "", walks: Int(row["walks"]?.number ?? 0),
                              lastDay: row["last_day"]?.string, average: row["average"]?.number,
                              levelName: row["level_name"]?.string ?? "", rated: Int(row["rated"]?.number ?? 0),
                              met: Int(row["met"]?.number ?? 0), tone: row["tone"]?.string ?? "",
                              priorAverage: row["prior_average"]?.number, due: row["due"]?.bool ?? false,
                              followUp: row["follow_up"]?.text, worst: worst)
            }
            byArea = (json["by_area"]?.array ?? []).compactMap { row in
                guard let name = row["area"]?.string, let average = row["average"]?.number else { return nil }
                return AreaScore(area: name, target: Int(row["target"]?.number ?? 3), average: average,
                                 met: Int(row["met"]?.number ?? 0), rated: Int(row["rated"]?.number ?? 0),
                                 tone: row["tone"]?.string ?? "")
            }
            canInspect = json["can_inspect"]?.bool ?? false
            intervalDays = Int(json["interval_days"]?.number ?? 30)
            followUpLevel = Int(json["followup_level"]?.number ?? 4)
            let d = json["district"]
            districtAverage = d?["average"]?.number
            districtLevelName = d?["level_name"]?.string ?? ""
            districtMet = Int(d?["met"]?.number ?? 0)
            districtRated = Int(d?["rated"]?.number ?? 0)
            districtTone = d?["tone"]?.string ?? ""
            due = Int(d?["due"]?.number ?? 0)
            sample = json["sample"]?.bool ?? false
        }

        /// The campuses most in need first: due a walk, then the least clean.
        public var needsFirst: [Campus] {
            campuses.sorted { a, b in
                if a.due != b.due { return a.due }
                return (a.average ?? 9) > (b.average ?? 9)
            }
        }

        public func level(_ n: Int) -> Level? { levels.first { $0.level == n } }
    }

    public struct Rating: Sendable, Equatable, Identifiable {
        public var area: String
        public var place: String?
        public var level: Int
        public var target: Int
        public var note: String?
        public var id: String { area + "|" + (place ?? "") }
        public var meetsTarget: Bool { level <= target }
    }

    public struct Walk: Sendable, Equatable, Identifiable {
        public var id: String
        public var campus: String
        public var day: String
        public var inspector: String
        public var note: String?
        public var average: Double?
        public var levelName: String
        public var met: Int
        public var rated: Int
        public var tone: String
        public var followUp: String?
        public var followUpStatus: String?
        public var ratings: [Rating]
    }

    public static func walks(_ json: JSONValue) -> (allowed: Bool, reason: String?, walks: [Walk]) {
        let allowed = json["allowed"]?.bool ?? false
        let walks: [Walk] = (json["walks"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            let ratings: [Rating] = (row["ratings"]?.array ?? []).compactMap { r in
                guard let area = r["area"]?.string, let level = r["level"]?.number else { return nil }
                return Rating(area: area, place: r["place"]?.string, level: Int(level),
                              target: Int(r["target"]?.number ?? 3), note: r["note"]?.string)
            }
            return Walk(id: id, campus: row["campus"]?.string ?? "", day: row["day"]?.string ?? "",
                        inspector: row["inspector"]?.string ?? "", note: row["note"]?.string,
                        average: row["average"]?.number, levelName: row["level_name"]?.string ?? "",
                        met: Int(row["met"]?.number ?? 0), rated: Int(row["rated"]?.number ?? 0),
                        tone: row["tone"]?.string ?? "", followUp: row["follow_up"]?.text,
                        followUpStatus: row["follow_up_status"]?.string, ratings: ratings)
        }
        return (allowed, json["reason"]?.string, walks)
    }

    public static func walksArgs(location: String) -> JSONValue {
        .object(["p_location": .string(location)])
    }

    /// One area being rated on the phone. A level of nil means the area is skipped this walk.
    public struct Draft: Sendable, Equatable, Identifiable {
        public var area: String
        public var target: Int
        public var place: String = ""
        public var level: Int?
        public var note: String = ""
        public var id: String { area }

        public init(area: String, target: Int) {
            self.area = area
            self.target = target
        }
    }

    public static func drafts(_ areas: [Area]) -> [Draft] {
        areas.map { Draft(area: $0.area, target: $0.target) }
    }

    /// The arguments for record_cleanliness_inspection, or nil when nothing is rated yet. clientRef makes a retry
    /// after a lost signal record the walk once.
    public static func recordArgs(location: String, drafts: [Draft], note: String, clientRef: String) -> JSONValue? {
        let rated = drafts.filter { $0.level != nil }
        guard !location.isEmpty, !rated.isEmpty else { return nil }
        let ratings: [JSONValue] = rated.map { d in
            var row: [String: JSONValue] = ["area": .string(d.area), "level": .number(Double(d.level ?? 3))]
            let place = d.place.trimmingCharacters(in: .whitespacesAndNewlines)
            if !place.isEmpty { row["place"] = .string(place) }
            let n = d.note.trimmingCharacters(in: .whitespacesAndNewlines)
            if !n.isEmpty { row["note"] = .string(n) }
            return .object(row)
        }
        var args: [String: JSONValue] = ["p_location": .string(location), "p_ratings": .array(ratings),
                                         "p_client_ref": .string(clientRef)]
        let n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { args["p_note"] = .string(n) }
        return .object(args)
    }

    /// What the phone says once the walk is recorded.
    public static func recorded(_ json: JSONValue, followUpLevel: Int) -> String {
        guard json["allowed"]?.bool == true else {
            return json["reason"]?.string ?? "K12 Stack did not record the inspection."
        }
        let rated = Int(json["rated"]?.number ?? 0)
        let met = Int(json["at_target"]?.number ?? 0)
        var words = "Recorded. \(met) of \(rated) areas at target"
        if let average = json["average"]?.number {
            words += ", average \(number(average))"
            if let name = json["level_name"]?.string, !name.isEmpty { words += ", \(name)" }
        }
        words += "."
        if let wo = json["follow_up"]?.text, !wo.isEmpty {
            words += " Work order \(wo) went to the custodial team for the areas at level \(followUpLevel) or worse."
        }
        return words
    }

    /// The campus a "Inspect … for cleanliness" to-do is for: its key is "cleanliness:<location id>".
    public static func location(fromKey key: String) -> String? {
        guard key.hasPrefix("cleanliness:") else { return nil }
        let id = String(key.dropFirst("cleanliness:".count))
        return UUID(uuidString: id) == nil ? nil : id
    }

    static func number(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
