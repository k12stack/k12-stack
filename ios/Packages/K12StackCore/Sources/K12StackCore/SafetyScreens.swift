import Foundation

/// Safety and Security on the phone, the rest of the website's menu (0287): Calendar, Drills, Plans, Committee,
/// Audits and findings, People, Equipment, Threat teams, Events, Incidents, Evidence and What the rules ask. Each
/// screen reads the stack's own functions (0261 to 0269), which check again who may and keep the read log, and each
/// change goes through the same function the website calls. Nothing here names a student except the reunification
/// roster, which opens only to the person named for the campus, and nothing here goes to Siri or Spotlight.
public enum SafetyScreens {
    // MARK: Shared pieces

    /// One line of what a rule asks, with its source, as the website's rule lines show it.
    public struct Rule: Sendable, Equatable, Identifiable {
        public var code: String
        public var label: String
        public var asks: String
        public var citation: String
        public var cite: String
        public var standing: String
        public var confirm: String?
        public var url: String?
        public var readOn: String?
        public var cadence: String?
        public var id: String { code + "|" + label }

        /// "Educ. Code 37.108, 37.108(b). Law."
        public var source: String {
            var words = citation
            if !cite.isEmpty && !citation.contains(cite) { words += words.isEmpty ? cite : ", \(cite)" }
            if !standing.isEmpty { words += words.isEmpty ? standing : ". \(standing)" }
            return words.isEmpty ? words : words + "."
        }
    }

    public static func rule(_ json: JSONValue?) -> Rule? {
        guard let json, let label = json["label"]?.string else { return nil }
        return Rule(code: json["code"]?.string ?? "", label: label, asks: json["asks"]?.string ?? "",
                    citation: json["citation"]?.string ?? "", cite: json["cite"]?.string ?? "",
                    standing: json["standing"]?.string ?? "", confirm: json["confirm"]?.string, url: json["url"]?.string,
                    readOn: json["read_on"]?.string, cadence: json["cadence"]?.string)
    }

    public static func rules(_ json: JSONValue?) -> [Rule] {
        (json?.array ?? []).compactMap { rule($0) }
    }

    /// The district's "Security confidential" mark, on the screens that carry it.
    public struct Stamp: Sendable, Equatable {
        public var label: String
        public var says: String
        public var counsel: String?
    }

    public static func stamp(_ json: JSONValue?) -> Stamp? {
        guard let label = json?["label"]?.string else { return nil }
        return Stamp(label: label, says: json?["says"]?.string ?? "", counsel: json?["counsel"]?.string)
    }

    /// A choice on a form: a campus, a person, a kind of drill.
    public struct Option: Sendable, Equatable, Hashable, Identifiable {
        public var value: String
        public var label: String
        public var id: String { value }
        public init(_ value: String, _ label: String? = nil) {
            self.value = value
            self.label = label ?? value
        }
    }

    /// A list of words, or of {value, label}, {campus, name} or {code, label} rows, as choices.
    public static func options(_ json: JSONValue?) -> [Option] {
        (json?.array ?? []).compactMap { row in
            if let word = row.string { return Option(word) }
            if let value = row["value"]?.text { return Option(value, row["label"]?.string) }
            if let value = row["campus"]?.text { return Option(value, row["name"]?.string) }
            if let value = row["code"]?.text { return Option(value, row["label"]?.string) }
            return nil
        }
    }

    /// The campuses a person may open, from ss_today, in the order Today lists them.
    public static func campuses(fromToday json: JSONValue) -> [Option] {
        options(json["campuses"])
    }

    /// ss_app_people: the staff the website's pickers offer.
    public static func people(_ json: JSONValue) -> [Option] {
        guard json["allowed"]?.bool == true else { return [] }
        return (json["people"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            return Option(id, row["name"]?.string ?? "")
        }
    }

    static func int(_ json: JSONValue?) -> Int { Int(json?.number ?? 0) }
    static func intOrNil(_ json: JSONValue?) -> Int? { json?.number.map { Int($0) } }
    static func words(_ json: JSONValue?) -> [String] { (json?.array ?? []).compactMap(\.string) }

    public static func yesNo(_ value: Bool?) -> String {
        guard let value else { return "Not answered" }
        return value ? "Yes" : "No"
    }

    /// "1 drill", "3 drills".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(many)"
    }

    /// Nil when the server took the change; otherwise its reason, in its own words.
    public static func refusal(_ reply: JSONValue) -> String? {
        if reply["allowed"]?.bool == false {
            return reply["reason"]?.string ?? "K12 Stack did not take it."
        }
        if reply.isNull { return "K12 Stack did not take it. You may not be able to make this change." }
        return nil
    }

    // MARK: Forms

    /// One field of a form, as the website's dialog asks for it.
    public struct Field: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable, Equatable {
            case text, longText, number, date, dateTime, time, yesNo
            case choice([Option])
        }

        public var name: String
        public var label: String
        public var kind: Kind
        public var required: Bool
        public var help: String
        public var value: String
        public var id: String { name }

        public init(_ name: String, _ label: String, _ kind: Kind = .text, required: Bool = false, help: String = "", value: String? = nil) {
            self.name = name
            self.label = label
            self.kind = kind
            self.required = required
            self.help = help
            self.value = value ?? ""
        }
    }

    /// One call a form makes when it is sent: the stack's own function and what it is given.
    public struct Step: Sendable, Equatable {
        public var call: ServerCall
        public var args: JSONValue
        public init(_ call: ServerCall, _ args: JSONValue) {
            self.call = call
            self.args = args
        }
    }

    /// The starting answers of a form.
    public static func values(_ fields: [Field], now: Date = Date()) -> [String: String] {
        var out: [String: String] = [:]
        for f in fields {
            var v = f.value
            if v.isEmpty && f.required {
                switch f.kind {
                case .date: v = day(now)
                case .dateTime: v = timestamp(now)
                default: break
                }
            }
            out[f.name] = v
        }
        return out
    }

    /// The labels of the required fields not answered yet.
    public static func missing(_ fields: [Field], _ values: [String: String]) -> [String] {
        fields.filter { $0.required && blank(values[$0.name]) }.map(\.label)
    }

    static func blank(_ value: String?) -> Bool {
        (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The answer, trimmed, or nil when blank.
    public static func answer(_ values: [String: String], _ name: String) -> String? {
        let v = (values[name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return v.isEmpty ? nil : v
    }

    static func string(_ values: [String: String], _ name: String) -> JSONValue {
        opt(answer(values, name))
    }

    /// A word, or null when there is none.
    public static func opt(_ value: String?) -> JSONValue {
        guard let value else { return .null }
        return .string(value)
    }

    /// The form's answers as the website's p_fields: each field by name, a blank as null, the rest as words.
    public static func fieldsObject(_ fields: [Field], _ values: [String: String], skip: Set<String> = []) -> JSONValue {
        var out: [String: JSONValue] = [:]
        for f in fields where !skip.contains(f.name) {
            out[f.name] = string(values, f.name)
        }
        return .object(out)
    }

    /// Whole numbers only, as a count.
    public static func wholeNumber(_ value: String?) -> Int? {
        guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty, let n = Int(v), n >= 0 else { return nil }
        return n
    }

    // MARK: Days and times

    /// "2026-12-21" for a day, in the phone's own time zone.
    public static func day(_ date: Date, in zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The day "2026-12-21" at noon, so a picker shows the same day in any time zone.
    public static func date(day: String, in zone: TimeZone = .current) -> Date? {
        let parts = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    /// "14:05" for a clock time.
    public static func time(_ date: Date, in zone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    public static func date(time: String, in zone: TimeZone = .current) -> Date? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let today = cal.dateComponents([.year, .month, .day], from: Date())
        return cal.date(from: DateComponents(year: today.year, month: today.month, day: today.day, hour: parts[0], minute: parts[1]))
    }

    /// A moment as the server takes it: "2026-12-21T18:15:00Z".
    public static func timestamp(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }

    /// The server's moment, with or without fractions of a second (Postgres sends six digits).
    public static func date(timestamp: String) -> Date? {
        var whole = timestamp
        if let dot = whole.firstIndex(of: "."), whole.distance(from: whole.startIndex, to: dot) >= 19 {
            var end = whole.index(after: dot)
            while end < whole.endIndex, whole[end].isNumber { end = whole.index(after: end) }
            whole.removeSubrange(dot..<end)
        }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: whole)
    }

    /// "Dec 19, 2026, 12:15 PM" for a moment the server sent.
    public static func moment(_ timestamp: String?) -> String {
        guard let timestamp, let d = date(timestamp: timestamp) else { return PlainDay.words(timestamp) }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d, yyyy, h:mm a"
        return f.string(from: d)
    }

    // MARK: Calendar

    public struct Duty: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var campus: String?
        public var campusName: String
        public var period: String
        public var dueOn: String?
        public var state: String
        public var status: String
        public var owner: String?
        public var ownerName: String?
        public var doneOn: String?
        public var doneBy: String?
        public var evidence: String?
        public var note: String?
        public var rule: Rule?
    }

    public struct CalendarScreen: Sendable, Equatable {
        public var allowed: Bool
        public var year: String
        public var today: String
        public var canManage: Bool
        public var canCompleteDistrict: Bool
        public var items: [Duty]

        public init(json: JSONValue) {
            allowed = json["items"] != nil
            year = json["year"]?.string ?? ""
            today = json["today"]?.string ?? ""
            canManage = json["can_manage"]?.bool ?? false
            canCompleteDistrict = json["can_complete_district"]?.bool ?? false
            items = (json["items"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Duty(id: id, title: row["title"]?.string ?? "", campus: row["campus"]?.text,
                            campusName: row["campus_name"]?.string ?? "District", period: row["period"]?.string ?? "",
                            dueOn: row["due_on"]?.string, state: row["state"]?.string ?? "", status: row["status"]?.string ?? "",
                            owner: row["owner"]?.text, ownerName: row["owner_name"]?.string, doneOn: row["done_on"]?.string,
                            doneBy: row["done_by"]?.string, evidence: row["evidence"]?.string, note: row["note"]?.string,
                            rule: SafetyScreens.rule(row["rule"]))
            }
        }

        /// The website's rule: an open campus duty may be marked done by anyone who sees it; a district duty only by
        /// someone who completes the district's own.
        public func canComplete(_ duty: Duty) -> Bool {
            duty.status == "Open" && (duty.campus != nil || canCompleteDistrict)
        }

        /// The duties by the month they are due, soonest first; a duty with no due day comes last.
        public var byMonth: [MonthGroup] {
            var groups: [String: [Duty]] = [:]
            for d in items { groups[String((d.dueOn ?? "").prefix(7)), default: []].append(d) }
            return groups.keys.sorted { a, b in a.isEmpty ? false : (b.isEmpty ? true : a < b) }.map { key in
                MonthGroup(month: SafetyScreens.monthWords(key), items: groups[key] ?? [])
            }
        }

        /// The duties by campus, the district's first, each in due order as the server sent them.
        public var byCampus: [(name: String, items: [Duty])] {
            var order: [String] = []
            var groups: [String: [Duty]] = [:]
            for d in items {
                let key = d.campus == nil ? "District" : d.campusName
                if groups[key] == nil { order.append(key) }
                groups[key, default: []].append(d)
            }
            order.sort { a, b in a == "District" ? b != "District" : (b == "District" ? false : a < b) }
            return order.map { ($0, groups[$0] ?? []) }
        }
    }

    public struct MonthGroup: Sendable, Equatable, Identifiable {
        public var month: String
        public var items: [Duty]
        public var id: String { month }
    }

    /// "2026-12" is "December 2026"; no month is "No due day".
    public static func monthWords(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, (1...12).contains(parts[1]) else { return "No due day" }
        let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return "\(months[parts[1] - 1]) \(parts[0])"
    }

    public static func doneFields(today: String) -> [Field] {
        [Field("done_on", "Day it was done", .date, required: true, value: today),
         Field("evidence", "What proves it was done", .longText, required: true, help: "Where the record is kept: minutes, a signed form, a file name."),
         Field("note", "Note")]
    }

    public static func doneSteps(_ duty: Duty, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "done_on"), let evidence = answer(v, "evidence") else { return nil }
        return [Step(.ss_complete_item, .object(["p_id": .string(duty.id), "p_done_on": .string(on), "p_evidence": .string(evidence),
                                                  "p_note": string(v, "note")]))]
    }

    public static func changeDutyFields(_ duty: Duty) -> [Field] {
        [Field("due_on", "Due", .date, value: duty.dueOn),
         Field("status", "State", .choice([Option("Open"), Option("Not applicable", "Does not apply to this campus")]), required: true,
               value: duty.status == "Not applicable" ? "Not applicable" : "Open"),
         Field("note", "Why", .longText, help: "Needed when a due date moves or a duty does not apply.", value: duty.note)]
    }

    /// The owner stays who it is: the phone changes the day, the state and why.
    public static func changeDutySteps(_ duty: Duty, _ v: [String: String]) -> [Step]? {
        guard let status = answer(v, "status") else { return nil }
        if (status == "Not applicable" || answer(v, "due_on") != duty.dueOn) && answer(v, "note") == nil { return nil }
        return [Step(.ss_set_item, .object(["p_id": .string(duty.id), "p_fields": .object([
            "due_on": string(v, "due_on"), "owner": opt(duty.owner), "status": .string(status), "note": string(v, "note")])]))]
    }

    public static func built(_ reply: JSONValue) -> String {
        "\(int(reply["added"])) duties added for the \(reply["year"]?.string ?? "") school year."
    }

    // MARK: Drills

    public struct DrillAsk: Sendable, Equatable, Identifiable {
        public var kind: String
        public var asked: Int
        public var held: Int
        public var overdue: Int
        public var rule: Rule?
        public var next: String?
        public var id: String { kind }

        public var line: String {
            var w = "\(held) of \(asked) held this year"
            if overdue > 0 { w += ", \(overdue) overdue" }
            return w + "."
        }
    }

    public struct Followup: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var issue: String
        public var open: Bool
        public var report: String?
        public var reportStatus: String?
        public var doneNote: String?
    }

    public struct Drill: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var status: String
        public var plannedOn: String?
        public var day: String?
        public var startedAt: String?
        public var ledBy: String?
        public var ledByName: String?
        public var minutes: Int?
        public var participants: Int?
        public var announced: Bool?
        public var late: Bool
        public var countedFor: String?
        public var notes: String?
        public var cancelledReason: String?
        public var accommodationsReviewed: Bool?
        public var accommodationsCount: Int?
        public var loggedBy: String?
        public var followups: [Followup]

        public var when: String {
            switch status {
            case "Held": return "Held \(PlainDay.words(day))" + (startedAt.map { " at \($0)" } ?? "")
            case "Planned": return "Planned for \(PlainDay.words(plannedOn))"
            default: return status
            }
        }
    }

    public struct Exercise: Sendable, Equatable, Identifiable {
        public var id: String
        public var campus: String
        public var campusName: String
        public var state: String
        public var plannedOn: String?
        public var heldOn: String?
        public var note: String?
        public var checks: [(asks: String, shows: String, ok: Bool?)]
        public var raw: JSONValue

        public static func == (a: Exercise, b: Exercise) -> Bool { a.raw == b.raw }
    }

    public struct DrillsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var campus: String
        public var name: String
        public var year: String
        public var today: String
        public var kinds: [String]
        public var followupKinds: [String]
        public var canRecord: Bool
        public var canTakeBack: Bool
        public var asks: [DrillAsk]
        public var drills: [Drill]
        public var accommodations: String?

        public init(json: JSONValue) {
            allowed = json["drills"] != nil
            campus = json["campus"]?.text ?? ""
            name = json["name"]?.string ?? ""
            year = json["year"]?.string ?? ""
            today = json["today"]?.string ?? ""
            kinds = SafetyScreens.words(json["kinds"])
            followupKinds = SafetyScreens.words(json["followup_kinds"])
            canRecord = json["can"]?["record"]?.bool ?? false
            canTakeBack = json["can"]?["take_back"]?.bool ?? false
            asks = (json["asks"]?.array ?? []).compactMap { row in
                guard let kind = row["kind"]?.string else { return nil }
                let open = (row["items"]?.array ?? []).first { $0["status"]?.string == "Open" }
                var next: String?
                if let planned = open?["planned"]?["day"]?.string {
                    next = "Planned for \(PlainDay.words(planned))"
                } else if let due = open?["due_on"]?.string {
                    next = "\(open?["title"]?.string ?? kind) due \(PlainDay.words(due))"
                }
                return DrillAsk(kind: kind, asked: SafetyScreens.int(row["asked"]), held: SafetyScreens.int(row["held"]),
                                overdue: SafetyScreens.int(row["overdue"]), rule: SafetyScreens.rule(row["rule"]), next: next)
            }
            drills = (json["drills"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let followups: [Followup] = (row["followups"]?.array ?? []).compactMap { f in
                    guard let fid = f["id"]?.text else { return nil }
                    return Followup(id: fid, kind: f["kind"]?.string ?? "", issue: f["issue"]?.string ?? "", open: f["open"]?.bool ?? false,
                                    report: f["report"]?.text, reportStatus: f["report_status"]?.string, doneNote: f["done_note"]?.string)
                }
                return Drill(id: id, kind: row["kind"]?.string ?? "", status: row["status"]?.string ?? "", plannedOn: row["planned_on"]?.string,
                             day: row["day"]?.string, startedAt: row["started_at"]?.string, ledBy: row["led_by"]?.text,
                             ledByName: row["led_by_name"]?.string, minutes: SafetyScreens.intOrNil(row["minutes"]),
                             participants: SafetyScreens.intOrNil(row["participants"]), announced: row["announced"]?.bool,
                             late: row["late"]?.bool ?? false, countedFor: row["counted_for"]?.string, notes: row["notes"]?.string,
                             cancelledReason: row["cancelled_reason"]?.string, accommodationsReviewed: row["accommodations_reviewed"]?.bool,
                             accommodationsCount: SafetyScreens.intOrNil(row["accommodations_count"]), loggedBy: row["logged_by"]?.string,
                             followups: followups)
            }
            accommodations = json["accommodations"]?["counsel"]?.string
        }

        public var planned: [Drill] { drills.filter { $0.status == "Planned" } }
        public var logged: [Drill] { drills.filter { $0.status != "Planned" } }
    }

    public static func planDrillFields(kinds: [String], today: String) -> [Field] {
        [Field("kind", "Drill", .choice(kinds.map { Option($0) }), required: true),
         Field("day", "Day", .date, required: true, value: today)]
    }

    public static func planDrillSteps(campus: String, drill: Drill?, _ v: [String: String]) -> [Step]? {
        guard let kind = drill?.kind ?? answer(v, "kind"), let day = answer(v, "day") else { return nil }
        return [Step(.ss_plan_drill, .object(["p_id": opt(drill?.id), "p_campus": .string(campus),
                                               "p_kind": .string(kind), "p_day": .string(day),
                                               "p_led_by": opt(drill?.ledBy)]))]
    }

    /// The website's log form (DRILL_FIELDS), led by the person logging it unless a planned drill names someone.
    public static func logDrillFields(_ screen: DrillsScreen, planned: Drill?) -> [Field] {
        var fields: [Field] = []
        if planned == nil { fields.append(Field("kind", "Drill", .choice(screen.kinds.map { Option($0) }), required: true)) }
        fields += [
            Field("day", "Day held", .date, required: true, value: planned?.plannedOn ?? screen.today),
            Field("started_at", "Started at", .time),
            Field("minutes", "Minutes it took", .number, required: true),
            Field("participants", "How many took part", .number),
            Field("announced", "Were staff and students told beforehand", .yesNo, required: true),
            Field("accommodations_reviewed", "Were students' safety accommodations reviewed for it", .yesNo),
            Field("accommodations_count", "How many accommodations were planned for", .number, help: "A count only. Never whose."),
            Field("notes", "What happened", .longText, help: "Never a student's name."),
            Field("issue_kind", "Something to fix? What kind", .choice(screen.followupKinds.map { Option($0) })),
            Field("issue", "What needs fixing", help: "A Building problem goes to Maintenance as a report."),
            Field("issue_where", "Where (for a Building problem)"),
        ]
        return fields
    }

    static func yes(_ value: String?) -> JSONValue {
        switch value {
        case "Yes": return .bool(true)
        case "No": return .bool(false)
        default: return .null
        }
    }

    /// The website's drillFields: counts as words, yes and no as true and false, a thing to fix as one issue.
    public static func logDrillSteps(_ screen: DrillsScreen, planned: Drill?, _ v: [String: String]) -> [Step]? {
        guard let kind = planned?.kind ?? answer(v, "kind"), let day = answer(v, "day"), let minutes = answer(v, "minutes"),
              wholeNumber(minutes) != nil, answer(v, "announced") != nil else { return nil }
        var issues: [JSONValue] = []
        if let k = answer(v, "issue_kind"), let issue = answer(v, "issue") {
            issues.append(.object(["kind": .string(k), "issue": .string(issue), "item": k == "Building" ? .string(issue) : .null,
                                   "where": string(v, "issue_where")]))
        }
        let fields: JSONValue = .object([
            "day": .string(day), "started_at": string(v, "started_at"), "minutes": .string(minutes), "announced": yes(answer(v, "announced")),
            "participants": string(v, "participants"), "led_by": opt(planned?.ledBy), "notes": string(v, "notes"),
            "accommodations_reviewed": yes(answer(v, "accommodations_reviewed")), "accommodations_count": string(v, "accommodations_count"),
            "issues": .array(issues)])
        return [Step(.ss_log_drill, .object(["p_id": opt(planned?.id), "p_campus": .string(screen.campus),
                                              "p_kind": .string(kind), "p_fields": fields]))]
    }

    public static func drillLogged(_ reply: JSONValue) -> String {
        reply["counted"]?.bool == true
            ? "Logged. It counts for this year's duty, which is now done."
            : "Logged. It counts for no open duty."
    }

    public static func reasonField(_ label: String = "Why", help: String = "A few words someone could read later. Never a student's name.") -> [Field] {
        [Field("r", label, .longText, required: true, help: help)]
    }

    /// A step that takes one id and one reason: cancel a drill, take one back, close a follow-up, remove a paper.
    public static func reasonSteps(_ call: ServerCall, id: String, idKey: String = "p_id", reasonKey: String = "p_reason",
                                   _ v: [String: String]) -> [Step]? {
        guard let r = answer(v, "r") else { return nil }
        return [Step(call, .object([idKey: .string(id), reasonKey: .string(r)]))]
    }

    public struct Exercises: Sendable, Equatable {
        public var allowed: Bool
        public var canManage: Bool
        public var notices: String?
        public var rule: Rule?
        public var exercises: [Exercise]

        public init(json: JSONValue) {
            allowed = json["exercises"] != nil
            canManage = json["can"]?["manage"]?.bool ?? false
            notices = json["notices"]?.string
            rule = SafetyScreens.rule(json["rule"])
            exercises = (json["exercises"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let checks = (row["checks"]?.array ?? []).map { c in
                    (asks: c["asks"]?.string ?? "", shows: c["shows"]?.string ?? "", ok: c["ok"]?.bool)
                }
                return Exercise(id: id, campus: row["campus"]?.text ?? "", campusName: row["campus_name"]?.string ?? "",
                                state: row["state"]?.string ?? "", plannedOn: row["planned_on"]?.string, heldOn: row["held_on"]?.string,
                                note: row["note"]?.string, checks: checks, raw: row)
            }
        }
    }

    static func yn(_ json: JSONValue?) -> String {
        switch json?.bool {
        case true?: return "Yes"
        case false?: return "No"
        default: return ""
        }
    }

    public static func exerciseFields(_ e: Exercise?) -> [Field] {
        let r = e?.raw
        return [Field("planned_on", "Planned for", .date, required: true, value: r?["planned_on"]?.string),
                Field("notice_sent_on", "Day parents were told", .date, value: r?["notice_sent_on"]?.string),
                Field("notice_how", "How parents were told", value: r?["notice_how"]?.string),
                Field("opt_in", "Students take part only if a parent opts them in", .yesNo, value: yn(r?["opt_in"])),
                Field("announced", "Announced to students and staff", .yesNo, value: yn(r?["announced"])),
                Field("held_on", "Held on", .date, value: r?["held_on"]?.string),
                Field("review_done_on", "Review done on", .date, value: r?["review_done_on"]?.string),
                Field("data_sent_on", "Results sent to the Texas School Safety Center on", .date, value: r?["data_sent_on"]?.string),
                Field("cancelled_on", "Cancelled on", .date, value: r?["cancelled_on"]?.string),
                Field("note", "Note", .longText, value: r?["note"]?.string)]
    }

    public static func exerciseSteps(_ e: Exercise?, campus: String, _ v: [String: String]) -> [Step]? {
        let fields = exerciseFields(e)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_exercise, .object(["p_id": opt(e?.id), "p_campus": .string(e?.campus ?? campus),
                                                  "p_fields": fieldsObject(fields, v)]))]
    }

    // MARK: Plans

    public struct Plan: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var title: String
        public var campus: String?
        public var campusName: String
        public var parent: String?
        public var status: String
        public var version: String?
        public var adoptedOn: String?
        public var adoptedBy: String?
        public var heldAt: String?
        public var restricted: Bool
        public var missing: Int
        public var lastReview: String?
        public var reviewedThisYear: Bool
        public var canManage: Bool
        public var note: String?
        public var covers: [String: Bool?]
        public var annexes: [Plan]

        init?(json row: JSONValue) {
            guard let id = row["id"]?.text else { return nil }
            self.id = id
            kind = row["kind"]?.string ?? ""
            title = row["title"]?.string ?? ""
            campus = row["campus"]?.text
            campusName = row["campus_name"]?.string ?? "District"
            parent = row["parent"]?.text
            status = row["status"]?.string ?? ""
            version = row["version"]?.string
            adoptedOn = row["adopted_on"]?.string
            adoptedBy = row["adopted_by"]?.string
            heldAt = row["held_at"]?.string
            restricted = row["restricted"]?.bool ?? false
            missing = SafetyScreens.int(row["missing"])
            lastReview = row["last_review"]?.string ?? row["last_review"]?["reviewed_on"]?.string
            reviewedThisYear = row["reviewed_this_year"]?.bool ?? false
            canManage = row["can"]?["manage"]?.bool ?? false
            note = row["note"]?.string
            var covers: [String: Bool?] = [:]
            for (k, v) in row["covers"]?.object ?? [:] { covers[k] = v.bool }
            self.covers = covers
            annexes = (row["annexes"]?.array ?? []).compactMap { Plan(json: $0) }
        }
    }

    public struct Cover: Sendable, Equatable, Identifiable {
        public var key: String
        public var label: String
        public var id: String { key }
    }

    public struct Request: Sendable, Equatable, Identifiable {
        public var id: String
        public var state: String
        public var receivedOn: String?
        public var sentOn: String?
        public var dueOn: String?
        public var findingsOn: String?
        public var findings: Int?
        public var fixedOn: String?
        public var note: String?
        public var escalation: String?
    }

    public struct PlansScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var canDistrict: Bool
        public var canRequests: Bool
        public var canRestricted: Bool
        public var plans: [Plan]
        public var covers: [Cover]
        public var requests: [Request]
        public var withoutPlan: [String]
        public var restrictedHidden: Int
        public var stamp: Stamp?
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["plans"] != nil
            today = json["today"]?.string ?? ""
            canDistrict = json["can"]?["district"]?.bool ?? false
            canRequests = json["can"]?["requests"]?.bool ?? false
            canRestricted = json["can"]?["restricted"]?.bool ?? false
            plans = (json["plans"]?.array ?? []).compactMap { Plan(json: $0) }
            covers = (json["covers"]?.array ?? []).compactMap { row in
                guard let key = row["key"]?.string else { return nil }
                return Cover(key: key, label: row["label"]?.string ?? key)
            }
            requests = (json["requests"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Request(id: id, state: row["state"]?.string ?? "", receivedOn: row["received_on"]?.string, sentOn: row["sent_on"]?.string,
                               dueOn: row["due_on"]?.string, findingsOn: row["findings_on"]?.string,
                               findings: SafetyScreens.intOrNil(row["findings"]), fixedOn: row["fixed_on"]?.string, note: row["note"]?.string,
                               escalation: row["escalation"]?.string)
            }
            withoutPlan = SafetyScreens.words(json["campuses_without_plan"])
            restrictedHidden = (json["plans"]?.array ?? []).reduce(0) { $0 + SafetyScreens.int($1["restricted_hidden"]) }
            stamp = SafetyScreens.stamp(json["stamp"])
            rules = SafetyScreens.rules(json["rules"])
        }

        public var canAdd: Bool { canDistrict || plans.contains { $0.canManage } }
    }

    public static func reviewFields(today: String) -> [Field] {
        [Field("on", "Reviewed on", .date, required: true, value: today),
         Field("changes", "What changed", .longText, required: true, help: "Or write \"No changes\".")]
    }

    public static func reviewSteps(plan: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on"), let changes = answer(v, "changes") else { return nil }
        return [Step(.ss_review_plan, .object(["p_plan": .string(plan), "p_reviewed_on": .string(on), "p_changes": .string(changes)]))]
    }

    /// The website's plan form: a campus plan, the district plan or an annex, with what it covers.
    public static func planFields(_ screen: PlansScreen, campuses: [Option], plan: Plan?, parent: Plan?) -> [Field] {
        let kind = plan?.kind ?? (parent != nil ? "Annex" : screen.canDistrict ? "District plan" : "Campus plan")
        let annex = kind == "Annex"
        let kinds: [String] = annex ? ["Annex"] : screen.canDistrict ? ["District plan", "Campus plan"] : ["Campus plan"]
        var fields = [Field("kind", "Kind", .choice(kinds.map { Option($0) }), required: true, value: kind)]
        if !annex {
            fields.append(Field("campus", "Campus", .choice(campuses), help: "A campus plan names its campus. Leave it empty for the district plan.",
                                value: plan?.campus))
        }
        fields += [Field("title", "Title", required: true, value: plan?.title),
                   Field("version", "Version", value: plan?.version),
                   Field("status", "State", .choice(["Draft", "Adopted", "Replaced"].map { Option($0) }), required: true, value: plan?.status ?? "Draft"),
                   Field("adopted_on", "Adopted on", .date, value: plan?.adoptedOn),
                   Field("adopted_by", "Adopted by", help: "A body or a title, such as \"Board, regular meeting\".", value: plan?.adoptedBy),
                   Field("held_at", "Where the signed copy is kept", help: "A place, never a link.", value: plan?.heldAt)]
        if annex && screen.canRestricted {
            fields.append(Field("restricted", "Restricted (only people the district named may open it)", .yesNo,
                                value: plan.map { $0.restricted ? "Yes" : "No" }))
        }
        if !annex {
            for c in screen.covers {
                let current: Bool?? = plan?.covers[c.key]
                var value = ""
                if case let .some(.some(b)) = current { value = b ? "Yes" : "No" }
                fields.append(Field("c_" + c.key, "Covers: \(c.label)", .yesNo, value: value))
            }
        }
        fields.append(Field("note", "Note", .longText, value: plan?.note))
        return fields
    }

    public static func planSteps(_ screen: PlansScreen, campuses: [Option], plan: Plan?, parent: Plan?, _ v: [String: String]) -> [Step]? {
        let fields = planFields(screen, campuses: campuses, plan: plan, parent: parent)
        guard missing(fields, v).isEmpty, let kind = answer(v, "kind"), let title = answer(v, "title"), let status = answer(v, "status") else { return nil }
        var covers: [String: JSONValue] = [:]
        for c in screen.covers where fields.contains(where: { $0.name == "c_" + c.key }) {
            covers[c.key] = string(v, "c_" + c.key)
        }
        let campus = opt(answer(v, "campus") ?? parent?.campus ?? plan?.campus)
        let parentId = opt(parent?.id ?? plan?.parent)
        return [Step(.ss_save_plan, .object(["p_id": opt(plan?.id), "p_campus": kind == "District plan" ? .null : campus,
                                              "p_fields": .object([
                                                "kind": .string(kind), "parent": parentId, "title": .string(title), "version": string(v, "version"),
                                                "status": .string(status), "adopted_on": string(v, "adopted_on"), "adopted_by": string(v, "adopted_by"),
                                                "held_at": string(v, "held_at"), "restricted": .string(answer(v, "restricted") ?? "No"),
                                                "covers": .object(covers), "note": string(v, "note")])]))]
    }

    public static func requestFields(_ r: Request?, today: String) -> [Field] {
        [Field("received_on", "Day the request came", .date, required: true, value: r?.receivedOn ?? today),
         Field("sent_on", "Day the plan was sent", .date, value: r?.sentOn),
         Field("findings_on", "Day the Center sent what it found", .date, value: r?.findingsOn),
         Field("findings", "How many findings", .number, value: r?.findings.map(String.init)),
         Field("fixed_on", "Day they were corrected", .date, value: r?.fixedOn),
         Field("note", "Note", .longText, value: r?.note)]
    }

    public static func requestSteps(_ r: Request?, today: String, _ v: [String: String]) -> [Step]? {
        let fields = requestFields(r, today: today)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_plan_request, .object(["p_id": opt(r?.id), "p_fields": fieldsObject(fields, v)]))]
    }

    public struct Share: Sendable, Equatable, Identifiable {
        public var id: String
        public var agency: String
        public var agencyName: String?
        public var sentOn: String?
        public var walkthroughOfferedOn: String?
        public var walkthroughOn: String?
    }

    public struct SitePlan: Sendable, Equatable, Identifiable {
        public var id: String
        public var current: Bool
        public var version: String?
        public var drawnOn: String?
        public var trueNorth: Bool?
        public var doorNumbers: Bool?
        public var inMainOffice: Bool?
        public var fileRef: String?
        public var note: String?
        public var replacedOn: String?
        public var notSent: [String]
        public var doorsChangedSince: Int
        public var shares: [Share]
    }

    public struct Space: Sendable, Equatable, Identifiable {
        public var id: String
        public var space: String
        public var kind: String
        public var occupancyOn: String?
        public var reviewedOn: String?
        public var reviewedBy: String?
        public var certifiedOn: String?
        public var note: String?
        public var state: String?
    }

    public struct SitePlans: Sendable, Equatable {
        public var allowed: Bool
        public var campus: String
        public var name: String
        public var today: String
        public var canManage: Bool
        public var storage: Bool
        public var agencies: [String]
        public var plans: [SitePlan]
        public var spaces: [Space]
        public var storageCounsel: String?
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["plans"] != nil
            campus = json["campus"]?.text ?? ""
            name = json["name"]?.string ?? ""
            today = json["today"]?.string ?? ""
            canManage = json["can"]?["manage"]?.bool ?? false
            storage = json["storage"]?.bool ?? false
            agencies = SafetyScreens.words(json["agencies"])
            storageCounsel = json["storage_counsel"]?.string
            rules = SafetyScreens.rules(json["rules"])
            plans = (json["plans"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let shares: [Share] = (row["shares"]?.array ?? []).compactMap { s in
                    guard let sid = s["id"]?.text else { return nil }
                    return Share(id: sid, agency: s["agency"]?.string ?? "", agencyName: s["agency_name"]?.string, sentOn: s["sent_on"]?.string,
                                 walkthroughOfferedOn: s["walkthrough_offered_on"]?.string, walkthroughOn: s["walkthrough_on"]?.string)
                }
                return SitePlan(id: id, current: row["current"]?.bool ?? false, version: row["version"]?.string, drawnOn: row["drawn_on"]?.string,
                                trueNorth: row["true_north"]?.bool, doorNumbers: row["door_numbers"]?.bool, inMainOffice: row["in_main_office"]?.bool,
                                fileRef: row["file_ref"]?.string, note: row["note"]?.string, replacedOn: row["replaced_on"]?.string,
                                notSent: SafetyScreens.words(row["not_sent"]), doorsChangedSince: SafetyScreens.int(row["doors_changed_since"]),
                                shares: shares)
            }
            spaces = (json["spaces"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Space(id: id, space: row["space"]?.string ?? "", kind: row["kind"]?.string ?? "", occupancyOn: row["occupancy_on"]?.string,
                             reviewedOn: row["reviewed_on"]?.string, reviewedBy: row["reviewed_by"]?.string, certifiedOn: row["certified_on"]?.string,
                             note: row["note"]?.string, state: row["state"]?.string)
            }
        }

        public var current: SitePlan? { plans.first { $0.current } }
    }

    static func ynWord(_ b: Bool?) -> String {
        switch b {
        case true?: return "Yes"
        case false?: return "No"
        default: return ""
        }
    }

    public static func sitePlanFields(_ s: SitePlans, plan: SitePlan?) -> [Field] {
        var fields = [Field("drawn_on", "Drawn or last corrected on", .date, required: true, value: plan?.drawnOn ?? s.today),
                      Field("version", "Version", value: plan?.version),
                      Field("true_north", "Oriented to true north", .yesNo, value: ynWord(plan?.trueNorth)),
                      Field("door_numbers", "Door numbers shown", .yesNo, value: ynWord(plan?.doorNumbers)),
                      Field("in_main_office", "A copy in the main office", .yesNo, value: ynWord(plan?.inMainOffice))]
        if s.storage {
            fields.append(Field("file_ref", "File name", help: "The name of the file the district keeps. Never a link.", value: plan?.fileRef))
        }
        fields.append(Field("note", "Note", .longText, value: plan?.note))
        return fields
    }

    public static func sitePlanSteps(_ s: SitePlans, plan: SitePlan?, _ v: [String: String]) -> [Step]? {
        let fields = sitePlanFields(s, plan: plan)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_site_plan, .object(["p_id": opt(plan?.id), "p_campus": .string(s.campus),
                                                   "p_fields": fieldsObject(fields, v)]))]
    }

    public static func shareFields(_ s: SitePlans) -> [Field] {
        [Field("agency", "Kind of agency", .choice(s.agencies.map { Option($0) }), required: true),
         Field("agency_name", "Agency"),
         Field("sent_on", "Sent on", .date, required: true, value: s.today),
         Field("walkthrough_offered_on", "Walk-through offered on", .date),
         Field("walkthrough_on", "Walk-through held on", .date),
         Field("note", "Note", .longText)]
    }

    public static func shareSteps(_ s: SitePlans, sitePlan: String, _ v: [String: String]) -> [Step]? {
        let fields = shareFields(s)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_share_site_plan, .object(["p_site_plan": .string(sitePlan), "p_fields": fieldsObject(fields, v)]))]
    }

    public static func spaceFields(_ v: Space?) -> [Field] {
        [Field("space", "Space", required: true, help: "For example \"New wing, rooms 300 to 320\".", value: v?.space),
         Field("kind", "It is", .choice(["New", "Acquired", "Substantially renovated"].map { Option($0) }), required: true, value: v?.kind),
         Field("occupancy_on", "Day students first use it", .date, required: true, value: v?.occupancyOn),
         Field("reviewed_on", "Security review on", .date, value: v?.reviewedOn),
         Field("reviewed_by", "Reviewed by", help: "A title or a firm, never a link.", value: v?.reviewedBy),
         Field("certified_on", "Certified to the agency on", .date, value: v?.certifiedOn),
         Field("note", "Note", .longText, value: v?.note)]
    }

    public static func spaceSteps(_ space: Space?, campus: String, _ v: [String: String]) -> [Step]? {
        let fields = spaceFields(space)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_space_review, .object(["p_id": opt(space?.id), "p_campus": .string(campus),
                                                      "p_fields": fieldsObject(fields, v)]))]
    }

    // MARK: Committee

    public struct Seat: Sendable, Equatable, Identifiable {
        public var id: String
        public var seat: String
        public var holder: String
        public var person: String?
        public var startsOn: String?
    }

    public struct AgendaItem: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var session: String
        public var closedBasis: String?
        public var outcome: String?
    }

    public struct Meeting: Sendable, Equatable, Identifiable {
        public var id: String
        public var meetsOn: String?
        public var term: String
        public var year: String
        public var status: String
        public var heldOn: String?
        public var noticePostedOn: String?
        public var noticeDays: Int?
        public var noNotice: Bool
        public var minutesApprovedOn: String?
        public var note: String?
        public var items: [AgendaItem]
    }

    public struct Term: Sendable, Equatable, Identifiable {
        public var term: String
        public var held: Bool
        public var scheduled: Bool
        public var startsOn: String?
        public var endsOn: String?
        public var id: String { term + (startsOn ?? "") }
    }

    public struct CommitteeScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var canManage: Bool
        public var seats: [Seat]
        public var vacant: [String]
        public var seatKinds: [String]
        public var meetings: [Meeting]
        public var terms: [Term]
        public var notice: String?
        public var noticeCounsel: String?
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["seats"] != nil
            today = json["today"]?.string ?? ""
            canManage = json["can"]?["manage"]?.bool ?? false
            seats = (json["seats"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Seat(id: id, seat: row["seat"]?.string ?? "", holder: row["holder"]?.string ?? "", person: row["person"]?.text,
                            startsOn: row["starts_on"]?.string)
            }
            vacant = SafetyScreens.words(json["vacant"])
            seatKinds = SafetyScreens.words(json["seat_kinds"])
            meetings = (json["meetings"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let items: [AgendaItem] = (row["items"]?.array ?? []).compactMap { i in
                    guard let iid = i["id"]?.text else { return nil }
                    return AgendaItem(id: iid, title: i["title"]?.string ?? "", session: i["session"]?.string ?? "Open",
                                      closedBasis: i["closed_basis"]?.string, outcome: i["outcome"]?.string)
                }
                return Meeting(id: id, meetsOn: row["meets_on"]?.string, term: row["term"]?.string ?? "", year: row["year"]?.string ?? "",
                               status: row["status"]?.string ?? "", heldOn: row["held_on"]?.string, noticePostedOn: row["notice_posted_on"]?.string,
                               noticeDays: SafetyScreens.intOrNil(row["notice_days"]), noNotice: row["no_notice"]?.bool ?? false,
                               minutesApprovedOn: row["minutes_approved_on"]?.string, note: row["note"]?.string, items: items)
            }
            terms = (json["terms"]?.array ?? []).compactMap { row in
                guard let term = row["term"]?.string else { return nil }
                return Term(term: term, held: row["held"]?.bool ?? false, scheduled: row["scheduled"]?.bool ?? false,
                            startsOn: row["starts_on"]?.string, endsOn: row["ends_on"]?.string)
            }
            notice = json["notice"]?.string
            noticeCounsel = json["notice_counsel"]?.string
            rules = SafetyScreens.rules(json["rules"])
        }
    }

    /// The website's agenda: one item to a line; "Closed: title | ground" for an item heard in closed session.
    public static func agenda(_ text: String) -> [JSONValue] {
        text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { line in
            let lower = line.lowercased()
            if lower.hasPrefix("closed:"), let bar = line.firstIndex(of: "|") {
                let title = line[line.index(line.startIndex, offsetBy: 7)..<bar].trimmingCharacters(in: .whitespaces)
                let basis = line[line.index(after: bar)...].trimmingCharacters(in: .whitespaces)
                return .object(["title": .string(title), "session": .string("Closed"), "closed_basis": .string(basis)])
            }
            let title = lower.hasPrefix("open:") ? String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces) : line
            return .object(["title": .string(title), "session": .string("Open")])
        }
    }

    public static func agendaText(_ items: [AgendaItem]) -> String {
        items.map { $0.session == "Closed" ? "Closed: \($0.title) | \($0.closedBasis ?? "")" : $0.title }.joined(separator: "\n")
    }

    public static func meetingFields(_ m: Meeting?) -> [Field] {
        [Field("meets_on", "Day", .date, required: true, value: m?.meetsOn),
         Field("notice_posted_on", "Notice posted on", .date, value: m?.noticePostedOn),
         Field("items", "Agenda, one item to a line", .longText,
               help: "Write \"Closed: title | ground\" for an item heard in closed session. Closed items stay out of the public packet.",
               value: m.map { agendaText($0.items) }),
         Field("note", "Note", .longText, value: m?.note)]
    }

    public static func meetingSteps(_ m: Meeting?, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "meets_on") else { return nil }
        return [Step(.ss_save_meeting, .object(["p_id": opt(m?.id), "p_fields": .object([
            "meets_on": .string(on), "notice_posted_on": string(v, "notice_posted_on"), "note": string(v, "note"),
            "items": .array(agenda(v["items"] ?? ""))])]))]
    }

    public static func closeMeetingFields(_ m: Meeting) -> [Field] {
        [Field("held", "Held", .choice([Option("Yes", "It was held"), Option("No", "It was cancelled")]), required: true),
         Field("on", "Day", .date, required: true, value: m.meetsOn)]
            + m.items.map { Field("o_" + $0.id, "Outcome: \($0.title)", value: $0.outcome) }
            + [Field("note", "Note", .longText)]
    }

    public static func closeMeetingSteps(_ m: Meeting, _ v: [String: String]) -> [Step]? {
        guard let held = answer(v, "held"), let on = answer(v, "on") else { return nil }
        let outcomes: [JSONValue] = m.items.map { .object(["item": .string($0.id), "outcome": .string(answer(v, "o_" + $0.id) ?? "")]) }
        return [Step(.ss_close_meeting, .object(["p_id": .string(m.id), "p_held": .bool(held == "Yes"), "p_on": .string(on),
                                                  "p_note": string(v, "note"), "p_outcomes": .array(outcomes)]))]
    }

    public static func minutesFields(today: String) -> [Field] {
        [Field("on", "Approved on", .date, required: true, value: today)]
    }

    public static func minutesSteps(meeting: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on") else { return nil }
        return [Step(.ss_approve_minutes, .object(["p_id": .string(meeting), "p_on": .string(on)]))]
    }

    /// The website's seat form: every seat held now, each vacant seat, and two empty rows. A seat left out ends today.
    public static func seatRows(_ c: CommitteeScreen) -> [Seat] {
        c.seats + c.vacant.enumerated().map { Seat(id: "vacant\($0.offset)", seat: $0.element, holder: "", person: nil, startsOn: nil) }
            + [Seat(id: "new0", seat: "", holder: "", person: nil, startsOn: nil), Seat(id: "new1", seat: "", holder: "", person: nil, startsOn: nil)]
    }

    public static func seatFields(_ c: CommitteeScreen) -> [Field] {
        seatRows(c).enumerated().flatMap { i, r in
            [Field("s\(i)", "Seat", .choice(c.seatKinds.map { Option($0) }), value: r.seat),
             Field("h\(i)", "Held by", help: i == 0 ? "A name or a title. Clear it to end the seat." : "", value: r.holder)]
        }
    }

    public static func seatSteps(_ c: CommitteeScreen, _ v: [String: String]) -> [Step]? {
        let seats: [JSONValue] = seatRows(c).enumerated().compactMap { i, r in
            guard let seat = answer(v, "s\(i)"), let holder = answer(v, "h\(i)") else { return nil }
            return .object(["seat": .string(seat), "holder": .string(holder),
                            "person": opt(holder == r.holder ? r.person : nil)])
        }
        return [Step(.ss_set_committee, .object(["p_seats": .array(seats)]))]
    }

    // MARK: Audits and findings

    public struct Action: Sendable, Equatable, Identifiable {
        public var id: String
        public var what: String
        public var owner: String?
        public var dueOn: String?
        public var doneOn: String?
        public var doneBy: String?
        public var note: String?
    }

    public struct Finding: Sendable, Equatable, Identifiable {
        public var id: String
        public var area: String
        public var summary: String
        public var campusName: String
        public var auditKind: String
        public var foundOn: String?
        public var dueOn: String?
        public var status: String
        public var daysLeft: Int?
        public var late: Bool
        public var ownerName: String?
        public var stateFinding: Bool
        public var openSteps: [String]
        public var doneSteps: [(key: String, on: String)]
        public var actions: [Action]
        public var proof: String?
        public var closedOn: String?
        public var deficiencyStatus: String?

        public static func == (a: Finding, b: Finding) -> Bool {
            a.id == b.id && a.status == b.status && a.actions == b.actions && a.openSteps == b.openSteps
                && a.doneSteps.map(\.key) == b.doneSteps.map(\.key) && a.proof == b.proof
        }

        /// "40 days left", "12 days late", "Closed Jan 3, 2027".
        public var when: String {
            if let closedOn { return "Closed \(PlainDay.words(closedOn))" }
            guard let daysLeft else { return dueOn.map { "Due \(PlainDay.words($0))" } ?? "" }
            if daysLeft < 0 { return SafetyScreens.count(-daysLeft, "day", "days") + " late" }
            return SafetyScreens.count(daysLeft, "day", "days") + " left"
        }
    }

    static func finding(_ row: JSONValue) -> Finding? {
        guard let id = row["id"]?.text else { return nil }
        let done: [(key: String, on: String)] = (row["steps"]?.object ?? [:]).compactMap { k, v in
            v.string.map { (key: k, on: $0) }
        }.sorted { $0.on < $1.on }
        let actions: [Action] = (row["actions"]?.array ?? []).compactMap { a in
            guard let aid = a["id"]?.text else { return nil }
            return Action(id: aid, what: a["what"]?.string ?? "", owner: a["owner"]?.string, dueOn: a["due_on"]?.string,
                          doneOn: a["done_on"]?.string, doneBy: a["done_by"]?.string, note: a["note"]?.string)
        }
        return Finding(id: id, area: row["area"]?.string ?? "", summary: row["summary"]?.string ?? "",
                       campusName: row["campus_name"]?.string ?? "District", auditKind: row["audit_kind"]?.string ?? "",
                       foundOn: row["found_on"]?.string, dueOn: row["due_on"]?.string, status: row["status"]?.string ?? "",
                       daysLeft: intOrNil(row["days_left"]), late: row["late"]?.bool ?? false, ownerName: row["owner_name"]?.string,
                       stateFinding: row["state_finding"]?.bool ?? false, openSteps: words(row["open_steps"]), doneSteps: done,
                       actions: actions, proof: row["proof"]?.string, closedOn: row["closed_on"]?.string,
                       deficiencyStatus: row["deficiency_status"]?.string)
    }

    public struct FindingsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var canWork: Bool
        public var findings: [Finding]
        public var rule: Rule?
        public var stamp: Stamp?

        public init(json: JSONValue) {
            allowed = json["findings"] != nil
            today = json["today"]?.string ?? ""
            canWork = json["can"]?["work"]?.bool ?? false
            findings = (json["findings"]?.array ?? []).compactMap { SafetyScreens.finding($0) }
            rule = SafetyScreens.rule(json["rule"])
            stamp = SafetyScreens.stamp(json["stamp"])
        }
    }

    /// The steps after a state finding, as the website names them.
    public static let findingStepChoices: [Option] = [
        Option("board_item", "Put on a board agenda"), Option("doors_fixed", "Door defects fixed"), Option("staff_trained", "Staff trained"),
        Option("plan_sent", "Improvement plan sent to the agency"), Option("committee_reviewed", "Reviewed at a committee meeting"),
    ]

    public static func stepWords(_ key: String) -> String {
        findingStepChoices.first { $0.value == key }?.label ?? key.replacingOccurrences(of: "_", with: " ")
    }

    public static func findingStepFields(today: String) -> [Field] {
        [Field("step", "Step", .choice(findingStepChoices), required: true),
         Field("on", "Done on", .date, required: true, value: today)]
    }

    public static func findingStepSteps(finding: String, _ v: [String: String]) -> [Step]? {
        guard let step = answer(v, "step"), let on = answer(v, "on") else { return nil }
        return [Step(.ss_finding_step, .object(["p_id": .string(finding), "p_step": .string(step), "p_on": .string(on)]))]
    }

    public static func actionFields(people: [Option]) -> [Field] {
        [Field("what", "What will be done", .longText, required: true),
         Field("owner", "Owner", .choice(people)),
         Field("due_on", "Due", .date)]
    }

    public static func actionSteps(finding: String, _ v: [String: String]) -> [Step]? {
        guard let what = answer(v, "what") else { return nil }
        return [Step(.ss_save_action, .object(["p_id": .null, "p_finding": .string(finding), "p_what": .string(what),
                                                "p_owner": string(v, "owner"), "p_due_on": string(v, "due_on")]))]
    }

    public static func finishActionSteps(action: String, today: String, _ v: [String: String]) -> [Step]? {
        guard let note = answer(v, "r") else { return nil }
        return [Step(.ss_finish_action, .object(["p_id": .string(action), "p_on": .string(today), "p_note": .string(note)]))]
    }

    public struct Audit: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var title: String?
        public var campus: String?
        public var campusName: String
        public var dates: [(label: String, key: String, on: String?)]
        public var keptAt: String?
        public var note: String?
        public var findings: [Finding]

        public static func == (a: Audit, b: Audit) -> Bool {
            a.id == b.id && a.kind == b.kind && a.title == b.title && a.findings == b.findings && a.dates.map(\.on) == b.dates.map(\.on)
        }

        public func on(_ key: String) -> String? { dates.first { $0.key == key }?.on }
    }

    public static let auditDates: [(label: String, key: String)] = [
        ("Notice came", "notice_on"), ("Started", "started_on"), ("Finished", "finished_on"), ("Report came", "report_on"),
        ("Reported to the board", "board_reported_on"), ("Reported to the Center", "center_reported_on"),
    ]

    public struct Certification: Sendable, Equatable, Identifiable {
        public var year: String
        public var certifiedOn: String?
        public var certifiedBy: String?
        public var allotmentUsed: Bool?
        public var keptAt: String?
        public var id: String { year }
    }

    public struct AuditsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var canManage: Bool
        public var canWork: Bool
        public var kinds: [String]
        public var areas: [String]
        public var findingDays: Int
        public var audits: [Audit]
        public var certifications: [Certification]
        public var certifiedThisYear: Bool
        public var cycle: String?
        public var rules: [Rule]
        public var stamp: Stamp?

        public init(json: JSONValue) {
            allowed = json["audits"] != nil
            today = json["today"]?.string ?? ""
            canManage = json["can"]?["manage"]?.bool ?? false
            canWork = json["can"]?["work"]?.bool ?? false
            kinds = SafetyScreens.words(json["kinds"])
            areas = SafetyScreens.words(json["areas"])
            findingDays = SafetyScreens.intOrNil(json["finding_days"]) ?? 60
            audits = (json["audits"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Audit(id: id, kind: row["kind"]?.string ?? "", title: row["title"]?.string, campus: row["campus"]?.text,
                             campusName: row["campus_name"]?.string ?? "District",
                             dates: SafetyScreens.auditDates.map { (label: $0.label, key: $0.key, on: row[$0.key]?.string) },
                             keptAt: row["kept_at"]?.string, note: row["note"]?.string,
                             findings: (row["findings"]?.array ?? []).compactMap { SafetyScreens.finding($0) })
            }
            certifications = (json["certifications"]?.array ?? []).compactMap { row in
                guard let year = row["year"]?.string else { return nil }
                return Certification(year: year, certifiedOn: row["certified_on"]?.string, certifiedBy: row["certified_by"]?.string,
                                     allotmentUsed: row["allotment_used_as_allowed"]?.bool, keptAt: row["kept_at"]?.string)
            }
            certifiedThisYear = json["certified_this_year"]?.bool ?? false
            if let s = json["cycle"]?["starts_on"]?.string, let e = json["cycle"]?["ends_on"]?.string {
                cycle = "The audit cycle runs \(PlainDay.words(s)) to \(PlainDay.words(e))."
            }
            rules = SafetyScreens.rules(json["rules"])
            stamp = SafetyScreens.stamp(json["stamp"])
        }
    }

    /// Why the yearly certification is recorded on the website, not the phone.
    public static let certifyOnWebsite = "Recording the yearly certification stays on the website: it records who certified it, in their words, as the signed copy says. Open it on the website to do this."

    public static func auditFields(_ a: AuditsScreen, campuses: [Option], audit: Audit?) -> [Field] {
        [Field("kind", "Kind", .choice(a.kinds.map { Option($0) }), required: true, value: audit?.kind),
         Field("title", "Title", value: audit?.title),
         Field("campus", "Campus", .choice(campuses), help: "Leave it empty for the district.", value: audit?.campus)]
            + auditDates.map { Field($0.key, $0.label, .date, value: audit?.on($0.key)) }
            + [Field("kept_at", "Where the report is kept", help: "A place, never the report's text or a link.", value: audit?.keptAt),
               Field("note", "Note", .longText, value: audit?.note)]
    }

    public static func auditSteps(_ a: AuditsScreen, campuses: [Option], audit: Audit?, _ v: [String: String]) -> [Step]? {
        let fields = auditFields(a, campuses: campuses, audit: audit)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_audit, .object(["p_id": opt(audit?.id), "p_fields": fieldsObject(fields, v)]))]
    }

    public static func findingFields(_ a: AuditsScreen, campuses: [Option], people: [Option], audit: Audit) -> [Field] {
        [Field("campus", "Campus", .choice(campuses), help: "Leave it empty for the district.", value: audit.campus),
         Field("area", "Area", .choice(a.areas.map { Option($0) }), required: true),
         Field("summary", "What was found", .longText, required: true, help: "One or two lines. Never a person's name."),
         Field("found_on", "Found on", .date, required: true, value: audit.on("report_on") ?? a.today),
         Field("due_on", "Due", .date, help: "Left empty, a state finding is due \(a.findingDays) days after it was found."),
         Field("owner", "Owner", .choice(people), help: "Left empty, the campus principal.")]
    }

    public static func findingSteps(_ a: AuditsScreen, campuses: [Option], people: [Option], audit: Audit, _ v: [String: String]) -> [Step]? {
        let fields = findingFields(a, campuses: campuses, people: people, audit: audit)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_add_finding, .object(["p_audit": .string(audit.id), "p_fields": fieldsObject(fields, v)]))]
    }

    // MARK: People

    public struct Coverage: Sendable, Equatable, Identifiable {
        public var campus: String
        public var name: String
        public var how: String?
        public var officerKind: String?
        public var officers: Int?
        public var state: String
        public var alternativeStandard: String?
        public var boardClaimedOn: String?
        public var note: String?
        public var id: String { campus }
    }

    public struct PeopleScreen: Sendable, Equatable {
        public var allowed: Bool
        public var year: String
        public var today: String
        public var canManage: Bool
        public var coverage: [Coverage]
        public var trainingLine: String?
        public var trainingShort: Int
        public var pio: [(label: String, value: String)]
        public var sheriffMeetings: [(on: String, person: String, note: String)]
        public var marshalRegsOn: String?
        public var rules: [Rule]

        public static func == (a: PeopleScreen, b: PeopleScreen) -> Bool {
            a.allowed == b.allowed && a.coverage == b.coverage && a.trainingLine == b.trainingLine && a.pio.map(\.value) == b.pio.map(\.value)
                && a.sheriffMeetings.map(\.on) == b.sheriffMeetings.map(\.on) && a.marshalRegsOn == b.marshalRegsOn
        }

        public init(json: JSONValue) {
            allowed = json["coverage"] != nil
            year = json["year"]?.string ?? ""
            today = json["today"]?.string ?? ""
            canManage = json["can"]?["manage"]?.bool ?? false
            coverage = (json["coverage"]?.array ?? []).compactMap { row in
                guard let campus = row["campus"]?.text else { return nil }
                return Coverage(campus: campus, name: row["name"]?.string ?? "", how: row["how"]?.string, officerKind: row["officer_kind"]?.string,
                                officers: SafetyScreens.intOrNil(row["officers"]), state: row["state"]?.string ?? "",
                                alternativeStandard: row["alternative_standard"]?.string, boardClaimedOn: row["board_claimed_on"]?.string,
                                note: row["note"]?.string)
            }
            let t = json["training"]
            if let trained = SafetyScreens.intOrNil(t?["trained"]), let inScope = SafetyScreens.intOrNil(t?["in_scope"]) {
                var line = "\(trained) of \(inScope) staff trained (\(SafetyScreens.int(t?["share"]))%)"
                if let target = SafetyScreens.intOrNil(t?["target"]) { line += ", against \(target)%" }
                if let asOf = t?["as_of"]?.string { line += ", as of \(PlainDay.words(asOf))" }
                trainingLine = line + "."
            }
            trainingShort = SafetyScreens.int(t?["short_by"])
            let p = json["pio"]
            let lines: [(label: String, value: String)] = [
                (label: "Public information officer", value: p?["person"]?.string ?? "Nobody named"),
                (label: "Appointed", value: PlainDay.words(p?["appointed_on"]?.string ?? "")),
                (label: "Certified", value: PlainDay.words(p?["certified_on"]?.string ?? "")),
                (label: "Certify by", value: PlainDay.words(p?["certify_by"]?.string ?? "")),
                (label: "Continuing education", value: PlainDay.words(p?["continuing_on"]?.string ?? "")),
            ]
            pio = lines.filter { !$0.value.isEmpty }
            sheriffMeetings = (json["sheriff_meetings"]?.array ?? []).map { m in
                (on: m["on"]?.string ?? "", person: m["person"]?.string ?? "", note: m["note"]?.string ?? "")
            }
            marshalRegsOn = json["marshal_regs_on"]?.string
            rules = SafetyScreens.rules(json["rules"])
        }
    }

    public static func coverageFields(_ c: Coverage) -> [Field] {
        [Field("how", "How the campus is covered", .choice(["Armed officer present", "Good cause exception"].map { Option($0) }), required: true, value: c.how),
         Field("officer_kind", "Kind of officer", .choice(["District police officer", "School resource officer", "Contracted peace officer", "School marshal", "Mixed"].map { Option($0) }),
               value: c.officerKind),
         Field("officers", "How many officers", .number, help: "A count, never names.", value: c.officers.map(String.init)),
         Field("alternative_standard", "The board's alternative standard", .longText, help: "For a good cause exception: in a line, or where it is kept.",
               value: c.alternativeStandard),
         Field("board_claimed_on", "Board claimed the exception on", .date, value: c.boardClaimedOn),
         Field("note", "Note", .longText, value: c.note)]
    }

    public static func coverageSteps(_ c: Coverage, year: String, _ v: [String: String]) -> [Step]? {
        let fields = coverageFields(c)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_coverage, .object(["p_campus": .string(c.campus), "p_year": .string(year), "p_fields": fieldsObject(fields, v)]))]
    }

    public static func trainingFields(today: String) -> [Field] {
        [Field("as_of", "As of", .date, required: true, value: today),
         Field("in_scope", "Staff in scope", .number, required: true),
         Field("trained", "Of them, trained", .number, required: true),
         Field("kept_at", "Where the list of names is kept", help: "The names stay in the training system. This keeps only the count.")]
    }

    public static func trainingSteps(_ v: [String: String]) -> [Step]? {
        guard let asOf = answer(v, "as_of"), let inScope = wholeNumber(v["in_scope"]), let trained = wholeNumber(v["trained"]) else { return nil }
        return [Step(.ss_save_training_count, .object(["p_as_of": .string(asOf), "p_in_scope": .number(Double(inScope)),
                                                        "p_trained": .number(Double(trained)), "p_kept_at": string(v, "kept_at")]))]
    }

    public static let peopleKinds = ["Public information officer appointed", "Public information officer certified",
                                     "Public information officer continuing education", "Marshal regulations adopted", "Sheriff meeting attended"]

    public static func logPeopleFields(today: String, people: [Option]) -> [Field] {
        [Field("kind", "What happened", .choice(peopleKinds.map { Option($0) }), required: true),
         Field("on", "On", .date, required: true, value: today),
         Field("person", "Who", .choice(people)),
         Field("note", "Note", .longText)]
    }

    public static func logPeopleSteps(_ v: [String: String]) -> [Step]? {
        guard let kind = answer(v, "kind"), let on = answer(v, "on") else { return nil }
        return [Step(.ss_log_people, .object(["p_kind": .string(kind), "p_on": .string(on), "p_person": string(v, "person"), "p_note": string(v, "note")]))]
    }

    // MARK: Equipment

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var label: String?
        public var location: String?
        public var tag: String?
        public var state: String
        public var status: String
        public var lastTest: String?
        public var testDays: Int?
        public var expiresOn: String?
        public var installedOn: String?

        public var name: String { label.map { "\(kind): \($0)" } ?? kind }
    }

    public struct EquipmentCampus: Sendable, Equatable, Identifiable {
        public var campus: String
        public var name: String
        public var canTest: Bool
        public var canManage: Bool
        public var classrooms: Int
        public var panicAlerts: Int
        public var items: [Item]
        public var id: String { campus }
    }

    public struct EquipmentScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var kinds: [String]
        public var testDays: Int
        public var campuses: [EquipmentCampus]
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["campuses"] != nil
            today = json["today"]?.string ?? ""
            kinds = SafetyScreens.words(json["kinds"])
            testDays = SafetyScreens.intOrNil(json["test_days"]) ?? 90
            rules = SafetyScreens.rules(json["rules"])
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let campus = row["campus"]?.text else { return nil }
                let items: [Item] = (row["items"]?.array ?? []).compactMap { i in
                    guard let id = i["id"]?.text else { return nil }
                    return Item(id: id, kind: i["kind"]?.string ?? "", label: i["label"]?.string, location: i["location"]?.string, tag: i["tag"]?.string,
                                state: i["state"]?.string ?? "", status: i["status"]?.string ?? "", lastTest: i["last_test"]?.string ?? i["last_test"]?["on"]?.string,
                                testDays: SafetyScreens.intOrNil(i["test_days"]), expiresOn: i["expires_on"]?.string, installedOn: i["installed_on"]?.string)
                }
                return EquipmentCampus(campus: campus, name: row["name"]?.string ?? "", canTest: row["can"]?["test"]?.bool ?? false,
                                       canManage: row["can"]?["manage"]?.bool ?? false, classrooms: SafetyScreens.int(row["classrooms"]),
                                       panicAlerts: SafetyScreens.int(row["panic_alerts"]), items: items)
            }
        }

        public var manageable: [Option] { campuses.filter(\.canManage).map { Option($0.campus, $0.name) } }
    }

    public static func testFields(today: String) -> [Field] {
        [Field("on", "Tested on", .date, required: true, value: today),
         Field("passed", "Result", .choice([Option("Yes", "It works"), Option("No", "It does not work")]), required: true),
         Field("note", "Note", .longText, help: "Needed when it does not work.")]
    }

    public static func testSteps(item: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on"), let passed = answer(v, "passed") else { return nil }
        if passed == "No" && answer(v, "note") == nil { return nil }
        return [Step(.ss_test_equipment, .object(["p_id": .string(item), "p_on": .string(on), "p_passed": .bool(passed == "Yes"), "p_note": string(v, "note")]))]
    }

    public static func equipmentFields(_ e: EquipmentScreen, item: Item?, campus: String?) -> [Field] {
        var fields: [Field] = []
        if item == nil { fields.append(Field("campus", "Campus", .choice(e.manageable), required: true, value: campus)) }
        fields += [Field("kind", "Kind", .choice(e.kinds.map { Option($0) }), required: true, value: item?.kind),
                   Field("label", "Name", value: item?.label),
                   Field("location", "Where it is", value: item?.location),
                   Field("tag", "Asset tag", value: item?.tag),
                   Field("installed_on", "Installed on", .date, value: item?.installedOn),
                   Field("expires_on", "Expires on", .date, value: item?.expiresOn),
                   Field("test_days", "Test every so many days", .number, help: "Left empty, the district's \(e.testDays) days.", value: item?.testDays.map(String.init)),
                   Field("status", "State", .choice(["In service", "Out of service", "Removed"].map { Option($0) }), required: true,
                         value: item?.status ?? "In service")]
        return fields
    }

    public static func equipmentSteps(_ e: EquipmentScreen, item: Item?, _ v: [String: String]) -> [Step]? {
        let fields = equipmentFields(e, item: item, campus: nil)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_equipment, .object(["p_id": opt(item?.id),
                                                   "p_campus": item == nil ? string(v, "campus") : .null,
                                                   "p_fields": fieldsObject(fields, v, skip: ["campus"])]))]
    }

    // MARK: Threat teams

    public struct Member: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var role: String
        public var designation: String?
        public var trainedOn: String?
        public var trainedBy: String?
        public var joinedOn: String?
    }

    public struct Team: Sendable, Equatable, Identifiable {
        public var campus: String
        public var campusName: String
        public var members: [Member]
        public var hasChair: Bool
        public var untrained: Int
        public var canManage: Bool
        public var canOpenLog: Bool
        public var boardActionOn: String?
        public var keptAt: String?
        public var id: String { campus }
    }

    public struct TeamsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var roles: [String]
        public var designations: [String]
        public var trainers: [String]
        public var counsel: String?
        public var teams: [Team]
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["teams"] != nil
            today = json["today"]?.string ?? ""
            roles = SafetyScreens.words(json["roles"])
            designations = SafetyScreens.words(json["designations"])
            trainers = SafetyScreens.words(json["trainers"])
            counsel = json["counsel"]?.string
            rules = SafetyScreens.rules(json["rules"])
            teams = (json["teams"]?.array ?? []).compactMap { row in
                guard let campus = row["campus"]?.text else { return nil }
                let members: [Member] = (row["members"]?.array ?? []).compactMap { m in
                    guard let id = m["id"]?.text else { return nil }
                    return Member(id: id, name: m["name"]?.string ?? "", role: m["role"]?.string ?? "", designation: m["designation"]?.string,
                                  trainedOn: m["trained_on"]?.string, trainedBy: m["trained_by"]?.string, joinedOn: m["joined_on"]?.string)
                }
                return Team(campus: campus, campusName: row["campus_name"]?.string ?? "", members: members, hasChair: row["has_chair"]?.bool ?? false,
                            untrained: SafetyScreens.int(row["untrained"]), canManage: row["can_manage"]?.bool ?? false,
                            canOpenLog: row["can_open_log"]?.bool ?? false, boardActionOn: row["board_action_on"]?.string, keptAt: row["kept_at"]?.string)
            }
        }
    }

    public static func memberFields(_ t: TeamsScreen, member: Member?, people: [Option]) -> [Field] {
        var fields: [Field] = []
        if member == nil { fields.append(Field("person", "Person", .choice(people), required: true)) }
        fields += [Field("role", "Part on the team", .choice(t.roles.map { Option($0) }), required: true, value: member?.role),
                   Field("designation", "Serves as", .choice(t.designations.map { Option($0) }), value: member?.designation ?? "District employee"),
                   Field("trained_on", "Training finished on", .date, value: member?.trainedOn),
                   Field("trained_by", "Training given by", .choice(t.trainers.map { Option($0) }), value: member?.trainedBy),
                   Field("joined_on", "Joined on", .date, value: member?.joinedOn ?? t.today)]
        return fields
    }

    public static func memberSteps(_ t: TeamsScreen, campus: String, member: Member?, people: [Option], _ v: [String: String]) -> [Step]? {
        let fields = memberFields(t, member: member, people: people)
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_save_team_member, .object(["p_id": opt(member?.id), "p_campus": .string(campus),
                                                     "p_fields": fieldsObject(fields, v)]))]
    }

    public static func dayFields(_ label: String, today: String) -> [Field] {
        [Field("on", label, .date, required: true, value: today)]
    }

    /// A step that takes one id and one day: a member left the team, a log entry closed.
    public static func daySteps(_ call: ServerCall, id: String, idKey: String = "p_id", dayKey: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on") else { return nil }
        return [Step(call, .object([idKey: .string(id), dayKey: .string(on)]))]
    }

    public static func boardActionFields(_ team: Team) -> [Field] {
        [Field("board_action_on", "Day the board established the team", .date, value: team.boardActionOn),
         Field("kept_at", "Where the board item is kept", value: team.keptAt)]
    }

    public static func boardActionSteps(_ team: Team, _ v: [String: String]) -> [Step]? {
        [Step(.ss_save_team, .object(["p_campus": .string(team.campus), "p_fields": fieldsObject(boardActionFields(team), v)]))]
    }

    public struct ThreatStep: Sendable, Equatable, Identifiable {
        public var step: String
        public var label: String
        public var needed: Bool
        public var doneOn: String?
        public var state: String
        public var id: String { step }
    }

    public struct ThreatEntry: Sendable, Equatable, Identifiable {
        public var id: String
        public var openedOn: String?
        public var sentinelRef: String?
        public var specialEducation: Bool?
        public var threatToCampus: Bool?
        public var outcome: String?
        public var closedOn: String?
        public var late: Int
        public var openSteps: Int
        public var steps: [ThreatStep]

        /// "Opened Dec 12, 2026. 4 steps open, 2 late." No student and no narrative: the case is in Sentinel.
        public var line: String {
            var w = "Opened \(PlainDay.words(openedOn))."
            if let closedOn { return w + " Closed \(PlainDay.words(closedOn))." }
            w += " " + SafetyScreens.count(openSteps, "step", "steps") + " open"
            if late > 0 { w += ", \(late) late" }
            return w + "."
        }
    }

    /// ss_threat_log: nil for a person with no grant to the campus's log; the superintendent first acknowledges the
    /// student-record notice, as on the website.
    public struct ThreatLog: Sendable, Equatable {
        public var allowed: Bool
        public var needsNotice: Bool
        public var says: String
        public var counsel: String?
        public var canRecord: Bool
        public var stepDays: Int
        public var today: String
        public var entries: [ThreatEntry]
        public var rules: [Rule]

        public init(json: JSONValue) {
            needsNotice = json["needs_notice"]?.string != nil
            allowed = json["entries"] != nil
            says = json["says"]?.string ?? ""
            counsel = json["counsel"]?.string
            canRecord = json["can_record"]?.bool ?? false
            stepDays = SafetyScreens.intOrNil(json["step_days"]) ?? 5
            today = json["today"]?.string ?? ""
            rules = SafetyScreens.rules(json["rules"])
            entries = (json["entries"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let steps: [ThreatStep] = (row["steps"]?.array ?? []).compactMap { s in
                    guard let step = s["step"]?.string else { return nil }
                    return ThreatStep(step: step, label: s["label"]?.string ?? step, needed: s["needed"]?.bool ?? false,
                                      doneOn: s["done_on"]?.string, state: s["state"]?.string ?? "")
                }
                return ThreatEntry(id: id, openedOn: row["opened_on"]?.string, sentinelRef: row["sentinel_ref"]?.string,
                                   specialEducation: row["special_education"]?.bool, threatToCampus: row["threat_to_campus"]?.bool,
                                   outcome: row["outcome"]?.string, closedOn: row["closed_on"]?.string, late: SafetyScreens.int(row["late"]),
                                   openSteps: SafetyScreens.int(row["open_steps"]), steps: steps)
            }
        }
    }

    public static func openEntryFields(today: String) -> [Field] {
        [Field("on", "Opened on", .date, required: true, value: today),
         Field("ref", "Sentinel case number", help: "The case itself stays in Sentinel. Never a student's name here.")]
    }

    public static func openEntrySteps(campus: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on") else { return nil }
        return [Step(.ss_open_threat_entry, .object(["p_campus": .string(campus), "p_opened_on": .string(on), "p_sentinel_ref": string(v, "ref")]))]
    }

    public static func threatStepSteps(entry: String, step: String, _ v: [String: String]) -> [Step]? {
        guard let on = answer(v, "on") else { return nil }
        return [Step(.ss_threat_step, .object(["p_id": .string(entry), "p_step": .string(step), "p_value": .string(on)]))]
    }

    public static func outcomeFields(_ e: ThreatEntry) -> [Field] {
        [Field("special_education", "The student receives special education services", .yesNo, value: ynWord(e.specialEducation)),
         Field("threat_to_campus", "The threat was to a campus", .yesNo, value: ynWord(e.threatToCampus)),
         Field("outcome", "Outcome", .choice(["Not a serious risk", "Serious risk"].map { Option($0) }), value: e.outcome),
         Field("sentinel_ref", "Sentinel case number", value: e.sentinelRef)]
    }

    /// One ss_threat_step for each answer given, as the website sends them.
    public static func outcomeSteps(_ e: ThreatEntry, _ v: [String: String]) -> [Step]? {
        let steps = ["special_education", "threat_to_campus", "outcome", "sentinel_ref"].compactMap { k in
            answer(v, k).map { Step(.ss_threat_step, .object(["p_id": .string(e.id), "p_step": .string(k), "p_value": .string($0)])) }
        }
        return steps.isEmpty ? nil : steps
    }

    /// The record notice the superintendent acknowledges before the log opens (0224).
    public struct RecordNotice: Sendable, Equatable {
        public var title: String
        public var text: String
        public var logged: String
        public init(json: JSONValue) {
            title = json["title"]?.string ?? "Before you open a student education record"
            text = json["text"]?.string ?? "This is a student education record. Open it only for the work your job requires."
            logged = json["logged"]?.string ?? "Your acknowledgement is logged."
        }
    }

    // MARK: Events

    public struct Event: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var campus: String
        public var campusName: String
        public var eventOn: String?
        public var venue: String?
        public var expected: Int?
        public var attended: Int?
        public var officers: Int?
        public var officersNeeded: Int
        public var commander: String?
        public var commanderName: String?
        public var equipmentReady: Bool
        public var planNeeded: Bool
        public var planKeptAt: String?
        public var status: String
        public var state: String
        public var problems: [String]
        public var note: String?
    }

    public struct EventsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var canManage: Bool
        public var events: [Event]
        public var rule: Rule?

        public init(json: JSONValue) {
            allowed = json["events"] != nil
            today = json["today"]?.string ?? ""
            canManage = json["can_manage"]?.bool ?? false
            rule = SafetyScreens.rule(json["rule"])
            events = (json["events"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Event(id: id, title: row["title"]?.string ?? "", campus: row["campus"]?.text ?? "", campusName: row["campus_name"]?.string ?? "",
                             eventOn: row["event_on"]?.string, venue: row["venue"]?.string, expected: SafetyScreens.intOrNil(row["expected"]),
                             attended: SafetyScreens.intOrNil(row["attended"]), officers: SafetyScreens.intOrNil(row["officers"]),
                             officersNeeded: SafetyScreens.int(row["officers_needed"]), commander: row["commander"]?.text,
                             commanderName: row["commander_name"]?.string, equipmentReady: row["equipment_ready"]?.bool ?? false,
                             planNeeded: row["plan_needed"]?.bool ?? false, planKeptAt: row["plan_kept_at"]?.string,
                             status: row["status"]?.string ?? "", state: row["state"]?.string ?? "", problems: SafetyScreens.words(row["problems"]),
                             note: row["note"]?.string)
            }
        }
    }

    public static func eventFields(_ v: Event?, campuses: [Option], campus: String?, people: [Option]) -> [Field] {
        var fields: [Field] = []
        if v == nil { fields.append(Field("campus", "Campus", .choice(campuses), required: true, value: campus)) }
        fields += [Field("title", "Event", required: true, value: v?.title),
                   Field("event_on", "Day", .date, required: true, value: v?.eventOn),
                   Field("venue", "Where", value: v?.venue),
                   Field("expected", "People expected", .number, required: true, value: v?.expected.map(String.init)),
                   Field("plan_kept_at", "Where the security and medical plan is kept", help: "Needed above 250 people expected.", value: v?.planKeptAt),
                   Field("commander", "Incident commander", .choice(people), value: v?.commander),
                   Field("equipment_ready", "Safety equipment checked", .yesNo, value: (v?.equipmentReady ?? false) ? "Yes" : "No"),
                   Field("officers", "Uniformed officers scheduled", .number, value: String(v?.officers ?? 0)),
                   Field("status", "State", .choice(["Planned", "Held", "Cancelled"].map { Option($0) }), required: true, value: v?.status ?? "Planned"),
                   Field("attended", "People who came", .number, help: "Once it is held.", value: v?.attended.map(String.init)),
                   Field("note", "Note", .longText, value: v?.note)]
        return fields
    }

    public static func eventSteps(_ v: Event?, campuses: [Option], people: [Option], _ values: [String: String]) -> [Step]? {
        let fields = eventFields(v, campuses: campuses, campus: nil, people: people)
        guard missing(fields, values).isEmpty, let campus = v?.campus ?? answer(values, "campus") else { return nil }
        return [Step(.ss_save_event, .object(["p_id": opt(v?.id), "p_campus": .string(campus),
                                               "p_fields": fieldsObject(fields, values, skip: ["campus"])]))]
    }

    public static func eventSaved(_ reply: JSONValue) -> String {
        let problems = words(reply["problems"])
        return problems.isEmpty ? "Saved. Nothing more is needed for this event." : "Saved. Still to do: " + problems.joined(separator: " ")
    }

    // MARK: Incidents

    public struct Notice: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var title: String?
        public var body: String?
        public var required: Bool
        public var drafted: Bool
        public var doneAt: String?
        public var doneBy: String?
        public var how: String?
        public var note: String?
        public var counsel: String?

        /// A parent or staff notice goes to people through the district's own messaging; the rest are reports made.
        public var goesToPeople: Bool { kind == "Parent notice" || kind == "Staff notice" }
    }

    public struct Incident: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var what: String
        public var state: String
        public var campus: String
        public var campusName: String
        public var occurredAt: String?
        public var closedOn: String?
        public var afterActionOn: String?
        public var afterActionKeptAt: String?
        public var eventTitle: String?
        public var notices: [Notice]
    }

    public struct Reunification: Sendable, Equatable, Identifiable {
        public var id: String
        public var site: String
        public var campus: String
        public var campusName: String
        public var startedAt: String?
        public var endedAt: String?
        public var practice: Bool
        public var lead: String?
        public var canOpenRoster: Bool
    }

    public struct IncidentsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var says: String
        public var police: String?
        public var kinds: [String]
        public var noticeKinds: [String]
        public var canRecord: Bool
        public var canSend: Bool
        public var canTemplates: Bool
        public var templatesApproved: Bool
        public var incidents: [Incident]
        public var reunifications: [Reunification]
        public var rule: Rule?

        public init(json: JSONValue) {
            allowed = json["incidents"] != nil
            today = json["today"]?.string ?? ""
            says = json["says"]?.string ?? ""
            police = json["police"]?.string
            kinds = SafetyScreens.words(json["kinds"])
            noticeKinds = SafetyScreens.words(json["notice_kinds"])
            canRecord = json["can"]?["record"]?.bool ?? false
            canSend = json["can"]?["send"]?.bool ?? false
            canTemplates = json["can"]?["templates"]?.bool ?? false
            templatesApproved = json["templates_approved"]?.bool ?? false
            rule = SafetyScreens.rule(json["rule"])
            incidents = (json["incidents"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let notices: [Notice] = (row["notices"]?.array ?? []).compactMap { n in
                    guard let nid = n["id"]?.text else { return nil }
                    return Notice(id: nid, kind: n["kind"]?.string ?? "", title: n["title"]?.string, body: n["body"]?.string,
                                  required: n["required"]?.bool ?? false, drafted: n["drafted"]?.bool ?? false, doneAt: n["done_at"]?.string,
                                  doneBy: n["done_by"]?.string, how: n["how"]?.string, note: n["note"]?.string, counsel: n["counsel"]?.string)
                }
                return Incident(id: id, kind: row["kind"]?.string ?? "", what: row["what"]?.string ?? "", state: row["state"]?.string ?? "",
                                campus: row["campus"]?.text ?? "", campusName: row["campus_name"]?.string ?? "", occurredAt: row["occurred_at"]?.string,
                                closedOn: row["closed_on"]?.string, afterActionOn: row["after_action_on"]?.string,
                                afterActionKeptAt: row["after_action_kept_at"]?.string, eventTitle: row["event_title"]?.string, notices: notices)
            }
            reunifications = (json["reunifications"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Reunification(id: id, site: row["site"]?.string ?? "", campus: row["campus"]?.text ?? "",
                                     campusName: row["campus_name"]?.string ?? "", startedAt: row["started_at"]?.string,
                                     endedAt: row["ended_at"]?.string, practice: row["practice"]?.bool ?? false, lead: row["lead"]?.string,
                                     canOpenRoster: row["can_open_roster"]?.bool ?? false)
            }
        }

        /// The website's rule for recording a notice: a parent or staff notice by someone who may send it, any other
        /// report by someone who records incidents; never after the incident closed or once recorded.
        public func canRecordNotice(_ n: Notice, in i: Incident) -> Bool {
            i.closedOn == nil && n.doneAt == nil && (n.goesToPeople ? canSend : canRecord)
        }
    }

    public static func logIncidentFields(_ x: IncidentsScreen, campuses: [Option], campus: String?, events: [Option]) -> [Field] {
        [Field("campus", "Campus", .choice(campuses), required: true, value: campus),
         Field("at", "When", .dateTime, required: true),
         Field("kind", "What kind", .choice(x.kinds.map { Option($0) }), required: true),
         Field("what", "What happened, in a line", .longText, required: true, help: "Never a student's name. 300 characters at most."),
         Field("event", "At an event", .choice(events))]
    }

    public static func logIncidentSteps(_ v: [String: String]) -> [Step]? {
        guard let campus = answer(v, "campus"), let at = answer(v, "at"), let kind = answer(v, "kind"), let what = answer(v, "what") else { return nil }
        return [Step(.ss_log_incident, .object(["p_campus": .string(campus), "p_occurred_at": .string(at), "p_kind": .string(kind),
                                                 "p_what": .string(what), "p_event_plan": string(v, "event")]))]
    }

    public static func incidentLogged(_ reply: JSONValue) -> String {
        let required = words(reply["required"])
        return required.isEmpty ? "Logged." : "Logged. Required: \(required.joined(separator: ", "))."
    }

    public static func addNoticeFields(_ x: IncidentsScreen) -> [Field] {
        [Field("kind", "Kind", .choice(x.noticeKinds.map { Option($0) }), required: true),
         Field("note", "Note", .longText)]
    }

    public static func addNoticeSteps(incident: String, _ v: [String: String]) -> [Step]? {
        guard let kind = answer(v, "kind") else { return nil }
        return [Step(.ss_add_notice, .object(["p_incident": .string(incident), "p_kind": .string(kind), "p_note": string(v, "note")]))]
    }

    public static func draftFields(_ n: Notice) -> [Field] {
        [Field("title", "Title", required: true, value: n.title),
         Field("body", "Text", .longText, required: true, value: n.body)]
    }

    public static func draftSteps(_ n: Notice, _ v: [String: String]) -> [Step]? {
        guard let title = answer(v, "title"), let body = answer(v, "body") else { return nil }
        return [Step(.ss_edit_notice, .object(["p_id": .string(n.id), "p_title": .string(title), "p_body": .string(body)]))]
    }

    public static func noticeDoneFields(_ n: Notice) -> [Field] {
        [Field("at", "When", .dateTime, required: true),
         Field("how", "How", required: true, help: n.goesToPeople ? "Such as \"District messaging system\"." : "Such as \"Called the police non-emergency line\".")]
    }

    public static func noticeDoneSteps(_ n: Notice, _ v: [String: String]) -> [Step]? {
        guard let at = answer(v, "at"), let how = answer(v, "how") else { return nil }
        return [Step(.ss_mark_notice_done, .object(["p_id": .string(n.id), "p_done_at": .string(at), "p_how": .string(how)]))]
    }

    /// Who a notice reaches, said before it is recorded. K12 Stack sends nothing: the district's own messaging does.
    public static func noticeWho(_ n: Notice, campus: String) -> String {
        switch n.kind {
        case "Parent notice":
            return "This records that the parent notice went to the families of \(campus) students, through the district's own messaging. Send it there first: K12 Stack sends nothing."
        case "Staff notice":
            return "This records that the staff notice went to the staff of \(campus), through the district's own messaging. Send it there first: K12 Stack sends nothing."
        default:
            return "This records that the \(n.kind.lowercased()) was made, when and how. K12 Stack sends nothing."
        }
    }

    public static func afterActionFields(today: String) -> [Field] {
        [Field("after_action_on", "Held on", .date, required: true, value: today),
         Field("after_action_kept_at", "Where the review is kept", required: true)]
    }

    public static func closeIncidentFields(today: String) -> [Field] {
        [Field("closed_on", "Closed on", .date, required: true, value: today)]
    }

    public static func updateIncidentSteps(incident: String, fields: [Field], _ v: [String: String]) -> [Step]? {
        guard missing(fields, v).isEmpty else { return nil }
        return [Step(.ss_update_incident, .object(["p_id": .string(incident), "p_fields": fieldsObject(fields, v)]))]
    }

    public static func startReunificationFields(campuses: [Option], campus: String?) -> [Field] {
        var fields: [Field] = []
        if campus == nil { fields.append(Field("campus", "Campus", .choice(campuses), required: true)) }
        fields.append(Field("site", "Reunification site", required: true))
        return fields
    }

    public static func startReunificationSteps(campus: String?, incident: String?, _ v: [String: String]) -> [Step]? {
        guard let c = campus ?? answer(v, "campus"), let site = answer(v, "site") else { return nil }
        return [Step(.ss_start_reunification, .object(["p_campus": .string(c), "p_site": .string(site),
                                                        "p_incident": opt(incident)]))]
    }

    public struct RosterStudent: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var grade: String
        public var pickupAdults: [String]
        public var releasedTo: String?
        public var releasedAt: String?
        public var releasedBy: String?
        /// The office has to be asked first: an order on file isn't settled (0780).
        public var askFirst: [String] = []
        /// A court order bars these adults from picking the student up.
        public var notAllowed: [String] = []
    }

    /// One reunification's roster, for the person named for the campus. Every opening is logged by the server.
    public struct Roster: Sendable, Equatable {
        public var allowed: Bool
        public var site: String
        public var campusName: String
        public var released: Int
        public var ended: Bool
        public var canRelease: Bool
        public var says: String?
        public var students: [RosterStudent]?

        public init(json: JSONValue) {
            allowed = json["id"] != nil
            site = json["site"]?.string ?? ""
            campusName = json["campus_name"]?.string ?? ""
            released = SafetyScreens.int(json["released"])
            ended = !(json["ended_at"]?.isNull ?? true)
            canRelease = json["can_release"]?.bool ?? false
            says = json["says"]?.string ?? json["share_says"]?.string
            if let rows = json["roster"]?.array {
                students = rows.compactMap { s in
                    guard let id = s["student"]?.text else { return nil }
                    return RosterStudent(id: id, name: s["name"]?.string ?? "", grade: s["grade"]?.text ?? "",
                                         pickupAdults: SafetyScreens.words(s["pickup_adults"]), releasedTo: s["released_to"]?.string,
                                         releasedAt: s["released_at"]?.string, releasedBy: s["released_by"]?.string,
                                         askFirst: SafetyScreens.words(s["pickup_ask_first"]),
                                         notAllowed: SafetyScreens.words(s["pickup_not_allowed"]))
                }
            } else {
                students = nil
            }
        }
    }

    public static let someoneElse = "Someone else"

    public static func releaseFields(_ s: RosterStudent) -> [Field] {
        let asking: String = s.askFirst.isEmpty ? "" : ", and for \(s.askFirst.joined(separator: " or ")): say who in the office cleared it"
        return [Field("adult", "Released to", .choice((s.pickupAdults + s.askFirst + [someoneElse]).map { Option($0) }), required: true),
                Field("other", "If someone else, their name"),
                Field("id_checked", "Photo identification checked", .yesNo, required: true),
                Field("reason", "Why this adult", .longText, help: "Needed for someone not listed\(asking).")]
    }

    public static func releaseSteps(reunification: String, _ s: RosterStudent, _ v: [String: String]) -> [Step]? {
        guard let adult = answer(v, "adult"), let checked = answer(v, "id_checked") else { return nil }
        let to = adult == someoneElse ? answer(v, "other") : adult
        guard let to else { return nil }
        if (adult == someoneElse || s.askFirst.contains(adult)) && answer(v, "reason") == nil { return nil }
        return [Step(.ss_release_student, .object(["p_id": .string(reunification), "p_student": .string(s.id), "p_released_to": .string(to),
                                                    "p_id_checked": .bool(checked == "Yes"), "p_reason": string(v, "reason")]))]
    }

    public struct Template: Sendable, Equatable, Identifiable {
        public var kind: String
        public var title: String
        public var body: String
        public var updatedAt: String?
        public var updatedBy: String?
        public var id: String { kind }
    }

    public struct Templates: Sendable, Equatable {
        public var allowed: Bool
        public var says: String
        public var approved: Bool
        public var canEdit: Bool
        public var templates: [Template]

        public init(json: JSONValue) {
            allowed = json["templates"] != nil
            says = json["says"]?.string ?? ""
            approved = json["approved"]?.bool ?? false
            canEdit = json["can_edit"]?.bool ?? false
            templates = (json["templates"]?.array ?? []).compactMap { row in
                guard let kind = row["kind"]?.string else { return nil }
                return Template(kind: kind, title: row["title"]?.string ?? "", body: row["body"]?.string ?? "",
                                updatedAt: row["updated_at"]?.string, updatedBy: row["updated_by"]?.string)
            }
        }
    }

    public static func templateFields(_ t: Template) -> [Field] {
        [Field("title", "Title", required: true, value: t.title),
         Field("body", "Text", .longText, required: true, help: "{campus}, {day} and {what} are filled in from the incident.", value: t.body)]
    }

    public static func templateSteps(_ t: Template, _ v: [String: String]) -> [Step]? {
        guard let title = answer(v, "title"), let body = answer(v, "body") else { return nil }
        return [Step(.ss_save_notice_template, .object(["p_kind": .string(t.kind), "p_title": .string(title), "p_body": .string(body)]))]
    }

    // MARK: Evidence

    public struct ReportKind: Sendable, Equatable, Identifiable {
        public var kind: String
        public var forWhom: String
        public var about: String
        public var lead: Bool
        public var oneCampus: Bool
        public var id: String { kind }
    }

    public struct ReportList: Sendable, Equatable {
        public var allowed: Bool
        public var says: String
        public var year: String
        public var years: [String]
        public var reports: [ReportKind]
        public var campuses: [Option]

        public init(json: JSONValue) {
            allowed = json["reports"] != nil
            says = json["says"]?.string ?? ""
            year = json["year"]?.string ?? ""
            years = SafetyScreens.words(json["years"])
            campuses = SafetyScreens.options(json["campuses"])
            reports = (json["reports"]?.array ?? []).compactMap { row in
                guard let kind = row["kind"]?.string else { return nil }
                return ReportKind(kind: kind, forWhom: row["for"]?.string ?? "", about: row["about"]?.string ?? "",
                                  lead: row["lead"]?.bool ?? false, oneCampus: row["campus"]?.bool ?? false)
            }
        }
    }

    public struct ReportLine: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label + "|" + value }
    }

    public struct ReportSection: Sendable, Equatable, Identifiable {
        public var title: String
        public var lines: [ReportLine]
        public var id: String { title }
    }

    /// A key as a person would say it: "open_deficiencies" is "Open deficiencies".
    public static func humanize(_ key: String) -> String {
        let words = key.replacingOccurrences(of: "_", with: " ")
        guard let first = words.first else { return words }
        return first.uppercased() + words.dropFirst()
    }

    static func scalar(_ v: JSONValue) -> String? {
        switch v {
        case let .string(s):
            if s.count == 10, s.dropFirst(4).first == "-", s.dropFirst(7).first == "-" { return PlainDay.words(s) }
            return s
        case let .bool(b): return b ? "Yes" : "No"
        case .number: return v.text
        default: return nil
        }
    }

    static let titleKeys = ["title", "kind", "label", "name", "topic", "campus_name", "what", "item", "asks", "seat", "summary"]
    static let hiddenKeys: Set<String> = ["id", "campus", "item", "requirement", "rule", "url", "document", "person", "owner", "audit"]

    /// The scalars of a row, but not the one used as its title: "Held: 1. Asked: 2. Late: 0."
    static func rowWords(_ row: [String: JSONValue], skipping titleKey: String?) -> String {
        row.keys.sorted().compactMap { k -> String? in
            guard k != titleKey, !hiddenKeys.contains(k), let v = row[k], let s = scalar(v), !s.isEmpty else { return nil }
            return "\(humanize(k)): \(s)"
        }.joined(separator: ". ")
    }

    static func rowTitle(_ row: [String: JSONValue]) -> (key: String?, title: String) {
        for k in titleKeys {
            if let v = row[k], let s = scalar(v), !s.isEmpty { return (k, s) }
        }
        return (nil, "Row")
    }

    /// Any report the stack makes, as sections a person reads down: the plain facts first, then each part. A list of
    /// rows becomes one line a row; a row that holds its own list becomes a section of its own.
    public static func reportSections(_ body: JSONValue, title: String = "Summary", limit: Int = 80) -> [ReportSection] {
        var sections: [ReportSection] = []
        func walk(_ value: JSONValue, _ title: String) {
            guard sections.count < limit else { return }
            if let object = value.object {
                var lines: [ReportLine] = []
                var later: [(String, JSONValue)] = []
                for k in object.keys.sorted() {
                    guard let v = object[k], !hiddenKeys.contains(k) else { continue }
                    if let s = scalar(v) {
                        lines.append(ReportLine(label: humanize(k), value: s))
                    } else if v.object != nil || v.array != nil {
                        later.append((k, v))
                    }
                }
                if !lines.isEmpty { sections.append(ReportSection(title: title, lines: lines)) }
                for (k, v) in later {
                    let sub = title == "Summary" ? humanize(k) : "\(title): \(humanize(k).lowercased())"
                    walk(v, sub)
                }
            } else if let array = value.array {
                let rows = array.compactMap(\.object)
                if rows.isEmpty {
                    let words = array.compactMap { scalar($0) }
                    if !words.isEmpty { sections.append(ReportSection(title: title, lines: [ReportLine(label: "", value: words.joined(separator: ", "))])) }
                    return
                }
                let nested = rows.contains { row in row.values.contains { $0.array?.contains { $0.object != nil } ?? false } }
                if nested {
                    for row in rows {
                        let t = rowTitle(row)
                        var lines: [ReportLine] = []
                        let words = rowWords(row, skipping: t.key)
                        if !words.isEmpty { lines.append(ReportLine(label: "", value: words)) }
                        for k in row.keys.sorted() {
                            guard let inner = row[k]?.array else { continue }
                            for r in inner.compactMap(\.object) {
                                let it = rowTitle(r)
                                lines.append(ReportLine(label: it.title, value: rowWords(r, skipping: it.key)))
                            }
                        }
                        if sections.count < limit { sections.append(ReportSection(title: "\(title): \(t.title)", lines: lines)) }
                    }
                } else {
                    let lines = rows.map { row -> ReportLine in
                        let t = rowTitle(row)
                        return ReportLine(label: t.title, value: rowWords(row, skipping: t.key))
                    }
                    sections.append(ReportSection(title: title, lines: lines.isEmpty ? [ReportLine(label: "", value: "None")] : lines))
                }
            }
        }
        walk(body, title)
        // Two sections may share a title; keep each one by numbering the later ones.
        var seen: [String: Int] = [:]
        return sections.map { s in
            seen[s.title, default: 0] += 1
            let n = seen[s.title] ?? 1
            return n == 1 ? s : ReportSection(title: "\(s.title) (\(n))", lines: s.lines)
        }
    }

    public struct Report: Sendable, Equatable {
        public var allowed: Bool
        public var kind: String
        public var forWhom: String
        public var about: String
        public var says: String
        public var campusName: String?
        public var year: String
        public var madeAt: String?
        public var madeBy: String?
        public var watermark: String?
        public var stamp: Stamp?
        public var sections: [ReportSection]

        public init(json: JSONValue) {
            allowed = json["body"] != nil || json["kind"] != nil
            kind = json["kind"]?.string ?? ""
            forWhom = json["for"]?.string ?? ""
            about = json["about"]?.string ?? ""
            says = json["says"]?.string ?? ""
            campusName = json["campus_name"]?.string
            year = json["year"]?.string ?? ""
            madeAt = json["made_at"]?.string
            madeBy = json["made_by"]?.string
            watermark = json["watermark"]?.string
            stamp = SafetyScreens.stamp(json["stamp"])
            sections = SafetyScreens.reportSections(json["body"] ?? .null)
        }
    }

    public struct PublicFact: Sendable, Equatable, Identifiable {
        public var n: Int
        public var asks: String
        public var from: String
        public var answer: String
        public var detail: String?
        public var id: Int { n }
    }

    public struct PublicSheet: Sendable, Equatable {
        public var allowed: Bool
        public var says: String
        public var counsel: String?
        public var year: String
        public var items: [PublicFact]
        public var rule: Rule?

        public init(json: JSONValue) {
            allowed = json["items"] != nil
            says = json["says"]?.string ?? ""
            counsel = json["counsel"]?.string
            year = json["year"]?.string ?? ""
            rule = SafetyScreens.rule(json["rule"])
            items = (json["items"]?.array ?? []).enumerated().map { i, row in
                PublicFact(n: SafetyScreens.intOrNil(row["n"]) ?? i + 1, asks: row["asks"]?.string ?? "", from: row["from"]?.string ?? "",
                           answer: row["answer"]?.string ?? "", detail: row["detail"]?.string)
            }
        }
    }

    public struct Paper: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var topic: String?
        public var requirementLabel: String?
        public var campusName: String
        public var datedOn: String?
        public var heldAt: String?
        public var documentTitle: String?
        public var filedBy: String?
        public var filedOn: String?
        public var confidential: Bool
        public var removedOn: String?
        public var removedBy: String?
        public var removedReason: String?
        public var note: String?
    }

    public struct Binder: Sendable, Equatable {
        public var allowed: Bool
        public var today: String
        public var campusName: String
        public var canFile: Bool
        public var duties: [Option]
        public var topics: [String]
        public var lines: [Paper]
        public var stamp: Stamp?

        public init(json: JSONValue) {
            allowed = json["lines"] != nil
            today = json["today"]?.string ?? ""
            campusName = json["campus_name"]?.string ?? "District"
            canFile = json["can_file"]?.bool ?? false
            duties = (json["duties"]?.array ?? []).compactMap { d in
                guard let code = d["code"]?.string else { return nil }
                return Option(code, "\(d["topic"]?.string ?? ""): \(d["label"]?.string ?? code)")
            }
            topics = SafetyScreens.words(json["topics"])
            stamp = SafetyScreens.stamp(json["stamp"])
            lines = (json["lines"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Paper(id: id, title: row["title"]?.string ?? "", topic: row["topic"]?.string, requirementLabel: row["requirement_label"]?.string,
                             campusName: row["campus_name"]?.string ?? "District", datedOn: row["dated_on"]?.string, heldAt: row["held_at"]?.string,
                             documentTitle: row["document_title"]?.string, filedBy: row["filed_by"]?.string, filedOn: row["filed_on"]?.string,
                             confidential: row["confidential"]?.bool ?? true, removedOn: row["removed_on"]?.string,
                             removedBy: row["removed_by"]?.string, removedReason: row["removed_reason"]?.string, note: row["note"]?.string)
            }
        }
    }

    public static func fileFields(_ b: Binder) -> [Field] {
        [Field("requirement", "Duty it answers", .choice(b.duties)),
         Field("topic", "Topic, when it answers no one duty", .choice(b.topics.map { Option($0) })),
         Field("title", "What the paper is", required: true, help: "For example: Board minutes, March 12, item 9. Never a student's name."),
         Field("dated_on", "Day on the paper", .date, required: true, value: b.today),
         Field("held_at", "Where it is kept", help: "For example: Safety office, binder 1, tab 2."),
         Field("confidential", "Security confidential", .yesNo, required: true, help: "Counsel question C3. The default is Yes.", value: "Yes"),
         Field("note", "Note", .longText)]
    }

    public static func fileSteps(_ b: Binder, campus: String?, _ v: [String: String]) -> [Step]? {
        guard let title = answer(v, "title"), let dated = answer(v, "dated_on") else { return nil }
        if answer(v, "requirement") == nil && answer(v, "topic") == nil { return nil }
        return [Step(.ss_file_evidence, .object(["p_id": .null, "p_campus": opt(campus), "p_fields": .object([
            "requirement": string(v, "requirement"), "topic": string(v, "topic"), "title": .string(title), "dated_on": .string(dated),
            "held_at": string(v, "held_at"), "document": .null, "confidential": .bool(answer(v, "confidential") != "No"),
            "note": string(v, "note")])]))]
    }

    // MARK: What the rules ask

    public struct Source: Sendable, Equatable, Identifiable {
        public var citation: String
        public var title: String
        public var kind: String
        public var readOn: String?
        public var read: String?
        public var url: String?
        public var id: String { citation + title }
    }

    public struct Retention: Sendable, Equatable, Identifiable {
        public var what: String
        public var series: String
        public var period: String
        public var basis: String
        public var id: String { what + series }
    }

    public struct RulesScreen: Sendable, Equatable {
        public var allowed: Bool
        public var note: String
        public var topics: [(topic: String, rules: [Rule])]
        public var sources: [Source]
        public var retention: [Retention]

        public static func == (a: RulesScreen, b: RulesScreen) -> Bool {
            a.allowed == b.allowed && a.note == b.note && a.topics.map(\.topic) == b.topics.map(\.topic)
                && a.topics.map(\.rules) == b.topics.map(\.rules) && a.sources == b.sources && a.retention == b.retention
        }

        public init(json: JSONValue) {
            allowed = json["topics"] != nil
            note = json["note"]?.string ?? ""
            topics = (json["topics"]?.array ?? []).map { t in
                (topic: t["topic"]?.string ?? "Other", rules: SafetyScreens.rules(t["items"]))
            }
            sources = (json["sources"]?.array ?? []).map { s in
                Source(citation: s["citation"]?.string ?? "", title: s["title"]?.string ?? "", kind: s["kind"]?.string ?? "",
                       readOn: s["read_on"]?.string, read: s["read"]?.string, url: s["url"]?.string)
            }
            retention = (json["retention"]?.array ?? []).map { r in
                Retention(what: r["what"]?.string ?? "", series: r["series"]?.string ?? "", period: r["period"]?.string ?? "",
                          basis: r["basis"]?.string ?? "")
            }
        }
    }
}
