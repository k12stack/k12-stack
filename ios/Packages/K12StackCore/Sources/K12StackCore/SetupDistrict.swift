import Foundation

// Start your district (0500, 0540 to 0545): what each stack needs and who has it, a practice district for the demo, lists
// that leave the app, work waiting for another program, and the API. Everything here is read from the server's own
// functions, which check the person again on every call; the phone holds no rule.

// MARK: The board

public struct SetupBoard: Sendable, Equatable {
    public enum Need: String, Sendable, CaseIterable {
        case needs, better, later

        public var title: String {
            switch self {
            case .needs: return "Load first"
            case .better: return "Works better with"
            case .later: return "Can wait"
            }
        }
    }

    public struct Item: Sendable, Equatable, Identifiable {
        public var app: String
        public var kind: String
        public var title: String
        public var need: Need
        public var why: String
        public var who: String
        public var have: Int
        public var state: String
        public var assignedTo: String?
        public var mine: Bool
        public var due: String?
        public var note: String?
        public var id: String { "\(app)/\(kind)" }

        public var skipped: Bool { state == "Skipped" }
        /// Something is loaded, or a person said this one is finished or not needed.
        public var settled: Bool { have > 0 || state != "To do" }

        init?(json: JSONValue, app: String) {
            guard let kind = json["kind"]?.string else { return nil }
            self.app = app
            self.kind = kind
            title = json["title"]?.string ?? SetupWords.plain(kind)
            need = json["need"]?.string.flatMap(Need.init(rawValue:)) ?? .later
            why = json["why"]?.string ?? ""
            who = json["who"]?.string ?? ""
            have = Int(json["have"]?.number ?? 0)
            state = json["state"]?.string ?? "To do"
            assignedTo = json["assigned_to"]?.string
            mine = json["mine"]?.bool ?? false
            due = json["due"]?.string
            note = json["note"]?.string
        }
    }

    /// A district choice the stack runs on, with what we suggest and where that comes from.
    public struct Choice: Sendable, Equatable, Identifiable {
        public var setting: StackSetting
        public var recommend: JSONValue?
        public var say: String
        public var source: String
        public var decided: Bool
        public var by: String?
        public var id: String { setting.key }

        /// The suggestion in words, or nil when only the district can say.
        public var suggested: String? {
            guard let recommend else { return nil }
            var shown = setting
            shown.value = recommend
            return shown.shown
        }

        /// Already set to what we suggest.
        public var agrees: Bool { recommend == setting.value }

        init?(json: JSONValue) {
            guard let key = json["key"]?.string else { return nil }
            let value = json["now"] ?? .null
            let options = (json["options"]?.array ?? []).compactMap(\.string)
            let kind = StackSetting.kind(type: json["type"]?.string ?? "", options: options, value: value)
            setting = StackSetting(key: key, label: json["label"]?.string ?? key, value: value, kind: kind)
            recommend = json["recommend"].flatMap { $0.isNull ? nil : $0 }
            say = json["say"]?.string ?? ""
            source = json["source"]?.string ?? ""
            decided = json["decided"]?.bool ?? false
            by = json["by"]?.string
        }
    }

    /// A moment when this stack hands work to another, and what happens where that one is off.
    public struct Edge: Sendable, Equatable, Identifiable {
        public var id: Int
        public var when: String
        public var needs: String?
        public var on: Bool
        public var out: String
        public var back: String
    }

    public struct Stack: Sendable, Equatable, Identifiable {
        public var app: String
        public var name: String
        public var want: String
        public var win: String
        public var opened: Bool
        public var items: [Item]
        public var choices: [Choice]
        public var edges: [Edge]
        public var id: String { app }

        public func items(_ need: Need) -> [Item] { items.filter { $0.need == need } }
        /// What it must have before its people can start, still not there.
        public var missing: [Item] { items(.needs).filter { !$0.settled } }

        init?(json: JSONValue) {
            guard let app = json["app"]?.string else { return nil }
            self.app = app
            name = json["name"]?.string ?? app
            want = json["want"]?.string ?? ""
            win = json["win"]?.string ?? ""
            opened = json["opened_at"]?.string != nil
            items = (json["items"]?.array ?? []).compactMap { Item(json: $0, app: app) }
            choices = (json["choices"]?.array ?? []).compactMap(Choice.init(json:))
            edges = (json["edges"]?.array ?? []).enumerated().map { n, e in
                Edge(id: n, when: e["when"]?.string ?? "", needs: e["needs"]?.string, on: e["on"]?.bool ?? false,
                     out: e["out"]?.string ?? "", back: e["back"]?.string ?? "")
            }
        }
    }

    public struct Off: Sendable, Equatable, Identifiable {
        public var app: String
        public var name: String
        public var want: String
        public var wasOn: Bool
        public var id: String { app }
    }

    /// The CFO, who alone changes the finance settings in a district that signed itself up (0549). Business and Finance
    /// waits until there is one.
    public struct CFO: Sendable, Equatable {
        public var name: String?
        public var waits: Bool
    }

    public struct Helper: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
    }

    public var allowed: Bool
    public var reason: String?
    public var lead: Bool
    public var district: String
    public var practice: Bool
    public var expiresAt: String?
    public var stacks: [Stack]
    public var off: [Off]
    public var helpers: [Helper]
    public var cfo: CFO?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        lead = json["lead"]?.bool ?? false
        district = json["district"]?.string ?? ""
        practice = json["practice"]?.bool ?? false
        expiresAt = json["expires_at"]?.string
        if let found = json["cfo"], found["waits"] != nil {
            cfo = CFO(name: found["name"]?.string, waits: found["waits"]?.bool ?? false)
        }
        stacks = (json["stacks"]?.array ?? []).compactMap(Stack.init(json:))
        off = (json["off"]?.array ?? []).compactMap { o in
            guard let app = o["app"]?.string else { return nil }
            return Off(app: app, name: o["name"]?.string ?? app, want: o["want"]?.string ?? "", wasOn: o["was_on"]?.bool ?? false)
        }
        helpers = (json["helpers"]?.array ?? []).compactMap { h in
            guard let id = h["id"]?.string else { return nil }
            return Helper(id: id, name: h["name"]?.string ?? "", title: h["title"]?.string ?? "")
        }
    }

    public func stack(_ app: String) -> Stack? { stacks.first { $0.app == app } }

    // What the board sends

    public static func taskArgs(_ item: Item, state: String? = nil, person: String? = nil, due: String? = nil, note: String? = nil) -> JSONValue {
        func text(_ s: String?) -> JSONValue {
            guard let s = s?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return .null }
            return .string(s)
        }
        return .object(["p_app": .string(item.app), "p_kind": .string(item.kind), "p_state": text(state), "p_person": text(person),
                        "p_due": text(due), "p_note": text(note)])
    }

    /// Who the CFO is: a new person by name and work email, someone on the staff list, or the person setting up.
    public enum CFOChoice: String, Sendable, CaseIterable, Identifiable {
        case new, staff, me
        public var id: String { rawValue }
    }

    /// Nil while something is missing.
    public static func cfoArgs(_ how: CFOChoice, name: String = "", email: String = "", person: String? = nil) -> JSONValue? {
        switch how {
        case .me: return .object(["p_me": .bool(true)])
        case .staff:
            guard let person, !person.isEmpty else { return nil }
            return .object(["p_person": .string(person)])
        case .new:
            let name = name.trimmingCharacters(in: .whitespacesAndNewlines), email = email.trimmingCharacters(in: .whitespacesAndNewlines)
            guard name.count >= 2, email.contains("@") else { return nil }
            return .object(["p_name": .string(name), "p_email": .string(email)])
        }
    }

    public static func openArgs(_ app: String, anyway: Bool) -> JSONValue {
        .object(["p_app": .string(app), "p_anyway": .bool(anyway)])
    }

    public static func addArgs(_ apps: [String]) -> JSONValue { .object(["p_app_ids": .array(apps.map { .string($0) })]) }

    /// `check` true only asks what would happen. Nothing is turned off until the person has seen it and says so.
    public static func offArgs(_ app: String, why: String = "", check: Bool) -> JSONValue {
        let why = why.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_app": .string(app), "p_why": why.isEmpty ? .null : .string(why), "p_check": .bool(check)])
    }
}

/// What turning a stack off would do, said before it is done.
public struct SetupOff: Sendable, Equatable {
    public var refusal: String?
    public var name: String
    public var say: String
    public var people: Int
    public var handedOver: [String]

    public init(json: JSONValue) {
        refusal = json["allowed"]?.bool == true ? nil : json["reason"]?.string ?? ""
        name = json["name"]?.string ?? ""
        say = json["say"]?.string ?? ""
        people = Int(json["people"]?.number ?? 0)
        handedOver = (json["handed_over"]?.array ?? []).compactMap(\.string)
    }
}

/// What an empty screen says, to the person looking at it (setup_hint).
public struct SetupHint: Sendable, Equatable {
    public var say: String
    public var kind: String?
    public var title: String?
    public var canLoad: Bool

    public init?(json: JSONValue) {
        guard let say = json["say"]?.string, !say.isEmpty else { return nil }
        self.say = say
        kind = json["kind"]?.string
        title = json["title"]?.string
        canLoad = json["can_load"]?.bool ?? false
    }

    public static func args(app: String, screen: String) -> JSONValue {
        .object(["p_app": .string(app), "p_screen": .string(screen)])
    }
}

/// The first question for a new district, one answer for each stack. The board says the same words (setup_stacks), but it
/// has to be asked before there is a district to ask; app/tests/ios.test.mjs keeps the two in step.
public struct SetupWant: Sendable, Equatable, Identifiable {
    public var app: String
    public var want: String
    public var id: String { app }
    public var stack: String { AppArea.stackNames[app] ?? app }

    public static let all: [SetupWant] = [
        // start of setup wants
        SetupWant(app: "work_orders", want: "Fix what is broken at our schools"),
        SetupWant(app: "facility_rentals", want: "Rent our gyms, fields and rooms to groups"),
        SetupWant(app: "projects", want: "Track bond projects from budget to finish"),
        SetupWant(app: "energy", want: "Find the energy waste in our bills"),
        SetupWant(app: "transportation", want: "Run our bus routes and check our buses"),
        SetupWant(app: "safety", want: "Check our doors and drills, and prove it"),
        SetupWant(app: "business_office", want: "Buy things, pay bills and close the books"),
        SetupWant(app: "planning_funding", want: "Write the improvement plan and track results"),
        SetupWant(app: "hr", want: "Know your staff, their certificates and their leave"),
        SetupWant(app: "campus", want: "Let staff ask for leave and find a sub"),
        SetupWant(app: "learning", want: "Post classwork, grade it and tell families"),
        SetupWant(app: "student_records", want: "Enroll students and take attendance every day"),
        SetupWant(app: "elevate", want: "Appraise and coach teachers through the year"),
        SetupWant(app: "technology", want: "Fix tech problems and keep track of devices"),
        SetupWant(app: "governance", want: "Run a board meeting from agenda to minutes"),
        SetupWant(app: "public_information", want: "Answer public records requests on time"),
        SetupWant(app: "communications", want: "Send staff and families a message they receive"),
        // end of setup wants
    ]

    public static func startArgs(name: String, apps: Set<String>) -> JSONValue? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2, !apps.isEmpty else { return nil }
        return .object(["p_name": .string(String(name.prefix(120))), "p_stacks": .array(all.map(\.app).filter(apps.contains).map { .string($0) })])
    }
}

// MARK: Loads

/// A file somebody loaded lately, and whether it can be taken back.
public struct RecentLoad: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: String
    public var title: String
    public var file: String
    public var rows: Int
    public var at: String
    public var by: String
    public var takenBack: Bool
    public var whyNot: String?

    public static func list(_ json: JSONValue) -> [RecentLoad] {
        (json.array ?? []).compactMap { l in
            guard let id = l["id"]?.string else { return nil }
            return RecentLoad(id: id, kind: l["kind"]?.string ?? "", title: l["title"]?.string ?? "", file: l["file"]?.string ?? "",
                              rows: Int(l["rows"]?.number ?? 0), at: l["at"]?.string ?? "", by: l["by"]?.string ?? "",
                              takenBack: l["undone_at"]?.string != nil, whyNot: l["why_not"]?.string)
        }
    }

    public static func args(kinds: [String]?) -> JSONValue {
        .object(["p_kinds": kinds.map { .array($0.map { .string($0) }) } ?? .null])
    }

    /// `go` false only asks what would change.
    public func undoArgs(go: Bool) -> JSONValue { .object(["p_batch": .string(id), "p_do": .bool(go)]) }
}

// MARK: Lists to send

/// A list this person may take out of the app (my_exports), and the columns that name or describe people.
public struct ExportList: Sendable, Equatable, Identifiable, Hashable {
    public var feed: String
    public var app: String
    public var title: String
    public var privateColumns: [String]
    public var id: String { feed }
    public var namesPeople: Bool { !privateColumns.isEmpty }

    public static func list(_ json: JSONValue) -> [ExportList] {
        (json.array ?? []).compactMap { x in
            guard let feed = x["feed"]?.string else { return nil }
            return ExportList(feed: feed, app: x["app"]?.string ?? "", title: x["title"]?.string ?? feed,
                              privateColumns: (x["private"]?.object ?? [:]).keys.sorted())
        }
    }

    public func args(withPeople: Bool, reason: String, from: Int = 0) -> JSONValue {
        let reason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_feed": .string(feed), "p_private": .bool(withPeople), "p_reason": reason.isEmpty ? .null : .string(reason),
                        "p_from": .number(Double(from))])
    }

    /// The file's name: the list and the day, with nothing in it about anyone.
    public func fileName(day: String) -> String {
        let name = title.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
        return "\(name)-\(day).csv"
    }

    /// The rows as a CSV. The server sends each row's columns without an order, so the ones a person looks for come first.
    public static func csv(_ rows: [JSONValue]) -> String {
        var names = Set<String>()
        for row in rows { names.formUnion((row.object ?? [:]).keys) }
        let first = ["number", "id", "key", "employee_id", "student_id", "asset", "part", "name", "title", "event", "project", "status"]
        let columns = first.filter(names.contains) + names.subtracting(first).sorted()
        let lines = rows.map { row in
            CSV.line(columns.map { column -> String in
                guard let value = row[column] else { return "" }
                if let list = value.array { return CSV.safe(list.compactMap(\.text).joined(separator: "; ")) }
                if value.object != nil { return CSV.safe(String(decoding: value.data, as: UTF8.self)) }
                return CSV.safe(value.text ?? "")
            })
        }
        return ([CSV.line(columns)] + lines).joined(separator: "\n") + "\n"
    }
}

/// One list that left the app: who took it, when and why. Never what was in it.
public struct ExportRecord: Sendable, Equatable, Identifiable {
    public var id: Int
    public var title: String
    public var by: String
    public var at: String
    public var rows: Int
    public var namedPeople: Bool
    public var reason: String?

    public static func list(_ json: JSONValue) -> [ExportRecord] {
        (json.array ?? []).enumerated().map { n, e in
            ExportRecord(id: n, title: e["title"]?.string ?? "", by: e["by"]?.string ?? "", at: e["at"]?.string ?? "",
                         rows: Int(e["rows"]?.number ?? 0), namedPeople: !(e["private"]?.array ?? []).isEmpty, reason: e["reason"]?.string)
        }
    }
}

// MARK: Work for another program

/// Work this stack would have handed to a stack that is off here, waiting to be sent, answered or taken in.
public struct HandOver: Sendable, Equatable, Identifiable {
    public var id: Int
    public var number: String
    public var what: String
    public var to: String
    public var toApp: String
    public var details: [(name: String, value: String)]
    public var at: String
    public var status: String
    public var theirReference: String?
    public var theirStatus: String?
    public var answeredOn: String?
    public var note: String?
    /// That stack is on now, so the line can go to it.
    public var backOn: Bool

    public static func == (a: HandOver, b: HandOver) -> Bool {
        a.id == b.id && a.status == b.status && a.theirReference == b.theirReference && a.theirStatus == b.theirStatus
            && a.answeredOn == b.answeredOn && a.note == b.note && a.backOn == b.backOn
    }

    public static func list(_ json: JSONValue) -> [HandOver]? {
        guard json["allowed"]?.bool == true else { return nil }
        return (json["items"]?.array ?? []).compactMap { i in
            guard let id = i["id"]?.number else { return nil }
            return HandOver(id: Int(id), number: i["number"]?.string ?? "K12-\(Int(id))", what: i["what"]?.string ?? "",
                            to: i["to"]?.string ?? "", toApp: i["to_app"]?.string ?? "",
                            details: (i["details"]?.object ?? [:]).sorted { $0.key < $1.key }.compactMap { k, v in
                                v.text.map { (name: SetupWords.plain(k), value: $0) }
                            },
                            at: i["at"]?.string ?? "", status: i["status"]?.string ?? "",
                            theirReference: i["their_reference"]?.string, theirStatus: i["their_status"]?.string,
                            answeredOn: i["answered_on"]?.string, note: i["note"]?.string, backOn: i["back_on"]?.bool ?? false)
        }
    }

    public static func args(app: String, all: Bool) -> JSONValue { .object(["p_app": .string(app), "p_all": .bool(all)]) }

    public static func markArgs(_ ids: [Int], status: String) -> JSONValue {
        .object(["p_ids": .array(ids.map { .number(Double($0)) }), "p_status": .string(status)])
    }

    public func answerArgs(reference: String, status: String, on: String, note: String) -> JSONValue {
        func text(_ s: String) -> JSONValue {
            let s = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? .null : .string(s)
        }
        return .object(["p_number": .string(number), "p_reference": text(reference), "p_status": text(status), "p_on": text(on), "p_note": text(note)])
    }

    /// The lines as a sheet to send. What comes back is loaded as "Answers from another program", so the first column is
    /// the number that sheet asks for.
    public static func csv(_ items: [HandOver]) -> String {
        var names: [String] = []
        for item in items { for d in item.details where !names.contains(d.name) { names.append(d.name) } }
        let lines = items.map { item in
            CSV.line([item.number, item.what, item.to, String(item.at.prefix(10))].map(CSV.safe)
                + names.map { name in CSV.safe(item.details.first { $0.name == name }?.value ?? "") })
        }
        return ([CSV.line(["Number", "What", "For", "Day"] + names)] + lines).joined(separator: "\n") + "\n"
    }
}

// MARK: The API

/// The API's settings (api_screen): an architect sees the district's, a person sees their own, and the head of an office
/// sees the keys that ask to read as them.
public struct APIScreen: Sendable, Equatable {
    public enum Mode: String, Sendable, CaseIterable {
        case read, write

        public var words: String { self == .read ? "Read only" : "Read and write" }
    }

    public struct ListInAPI: Sendable, Equatable, Identifiable {
        public var list: String
        public var title: String
        /// "yes": every key for the stack reads it without its private columns. "allowed": only once an architect allows it.
        public var yes: Bool
        public var privateColumns: [String]
        public var id: String { list }
    }

    public struct Stack: Sendable, Equatable, Identifiable {
        public var app: String
        public var name: String
        public var mode: Mode?
        public var lists: [ListInAPI]
        public var sheets: [String]
        public var id: String { app }
    }

    public struct Person: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var title: String
        public var mode: Mode?
        public var endsOn: String?
    }

    public struct KeyStack: Sendable, Equatable, Identifiable {
        public var app: String
        public var name: String
        public var mode: Mode
        public var agreedBy: String?
        public var declined: Bool
        /// This person is the head who is asked.
        public var asksMe: Bool
        public var id: String { app }
    }

    public struct Allowance: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var fields: [String]
        public var system: String
        public var reason: String
        public var endsOn: String
        public var by: String
    }

    public struct Key: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var last4: String
        public var mine: Bool
        public var district: Bool
        public var person: String?
        public var endsOn: String
        public var cancelled: Bool
        public var lastUsed: String?
        public var today: Int
        public var stacks: [KeyStack]
        public var allowances: [Allowance]
    }

    public var allowed: Bool
    public var reason: String?
    public var architect: Bool
    /// False in the demo and in a practice district, where no key works.
    public var real: Bool
    public var districtOn: Bool
    public var peopleOn: Bool
    public var myMode: Mode?
    public var myEnd: String?
    public var stacks: [Stack]
    public var people: [Person]
    public var staff: [Person]
    public var keys: [Key]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        architect = json["architect"]?.bool ?? false
        real = json["real"]?.bool ?? false
        districtOn = json["district_on"]?.bool ?? false
        peopleOn = json["people_on"]?.bool ?? false
        myMode = json["mine"]?["mode"]?.string.flatMap(Mode.init(rawValue:))
        myEnd = json["mine"]?["ends_on"]?.string
        stacks = (json["stacks"]?.array ?? []).compactMap { s in
            guard let app = s["app"]?.string else { return nil }
            return Stack(app: app, name: s["name"]?.string ?? app, mode: s["mode"]?.string.flatMap(Mode.init(rawValue:)),
                         lists: (s["lists"]?.array ?? []).compactMap { l in
                             guard let list = l["list"]?.string else { return nil }
                             return ListInAPI(list: list, title: l["title"]?.string ?? list, yes: l["api"]?.string == "yes",
                                              privateColumns: (l["private"]?.object ?? [:]).keys.sorted())
                         },
                         sheets: (s["sheets"]?.array ?? []).compactMap(\.string))
        }
        func person(_ p: JSONValue, _ key: String) -> Person? {
            guard let id = p[key]?.string else { return nil }
            return Person(id: id, name: p["name"]?.string ?? "", title: p["title"]?.string ?? "",
                          mode: p["mode"]?.string.flatMap(Mode.init(rawValue:)), endsOn: p["ends_on"]?.string)
        }
        people = (json["people"]?.array ?? []).compactMap { person($0, "person") }
        staff = (json["staff"]?.array ?? []).compactMap { person($0, "id") }
        keys = (json["keys"]?.array ?? []).compactMap { k in
            guard let id = k["id"]?.string else { return nil }
            return Key(id: id, name: k["name"]?.string ?? "", last4: k["last4"]?.string ?? "", mine: k["mine"]?.bool ?? false,
                       district: k["district"]?.bool ?? false, person: k["person"]?.string, endsOn: k["ends_on"]?.string ?? "",
                       cancelled: k["cancelled_at"]?.string != nil, lastUsed: k["last_used_at"]?.string, today: Int(k["today"]?.number ?? 0),
                       stacks: (k["stacks"]?.array ?? []).compactMap { s in
                           guard let app = s["app"]?.string else { return nil }
                           return KeyStack(app: app, name: s["name"]?.string ?? app, mode: s["mode"]?.string == "write" ? .write : .read,
                                           agreedBy: s["agreed_at"]?.string == nil ? nil : s["agreed_by"]?.string ?? "",
                                           declined: s["declined_at"]?.string != nil, asksMe: s["asks_me"]?.bool ?? false)
                       },
                       allowances: (k["private"]?.array ?? []).compactMap { a in
                           guard let id = a["id"]?.string else { return nil }
                           return Allowance(id: id, title: a["title"]?.string ?? "", fields: (a["fields"]?.array ?? []).compactMap(\.string),
                                            system: a["system"]?.string ?? "", reason: a["reason"]?.string ?? "",
                                            endsOn: a["ends_on"]?.string ?? "", by: a["by"]?.string ?? "")
                       })
        }
    }

    /// Whether My account shows the API at all: only to someone it is on for, who has a key, or who is asked about one.
    public var concernsMe: Bool { allowed && (architect || myMode != nil || !keys.isEmpty) }
    public var waitingOnMe: Int { keys.filter { !$0.cancelled && $0.stacks.contains(where: \.asksMe) }.count }

    public static func onArgs(district: Bool, people: Bool) -> JSONValue { .object(["p_district": .bool(district), "p_people": .bool(people)]) }
    public static func stackArgs(_ app: String, _ mode: Mode?) -> JSONValue { .object(["p_app": .string(app), "p_mode": mode.map { .string($0.rawValue) } ?? .null]) }
    public static func personArgs(_ person: String, _ mode: Mode?, endsOn: String?) -> JSONValue {
        .object(["p_person": .string(person), "p_mode": mode.map { .string($0.rawValue) } ?? .null, "p_ends_on": endsOn.map { .string($0) } ?? .null])
    }

    public static func keyArgs(name: String, mine: Bool, stacks: [(app: String, mode: Mode)], endsOn: String) -> JSONValue {
        .object(["p_name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)), "p_mine": .bool(mine),
                 "p_stacks": .array(stacks.map { .object(["app": .string($0.app), "mode": .string($0.mode.rawValue)]) }),
                 "p_ends_on": .string(endsOn)])
    }

    public static func privateArgs(key: String, list: String, fields: [String], system: String, reason: String, endsOn: String) -> JSONValue {
        .object(["p_key": .string(key), "p_list": .string(list), "p_fields": .array(fields.map { .string($0) }),
                 "p_system": .string(system.trimmingCharacters(in: .whitespacesAndNewlines)),
                 "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines)), "p_ends_on": .string(endsOn)])
    }
}

/// One call a key made: what it asked for and how many rows. Never what was in them.
public struct APICall: Sendable, Equatable, Identifiable {
    public var id: Int
    public var at: String
    public var way: String
    public var what: String
    public var rows: Int?
    public var outcome: String
    public var privateColumns: [String]

    public static func list(_ json: JSONValue) -> [APICall] {
        (json.array ?? []).enumerated().map { n, c in
            APICall(id: n, at: c["at"]?.string ?? "", way: c["way"]?.string ?? "", what: c["what"]?.string ?? "",
                    rows: c["rows"]?.number.map { Int($0) }, outcome: c["outcome"]?.string ?? "",
                    privateColumns: (c["private"]?.array ?? []).compactMap(\.string))
        }
    }
}
