import Foundation

// Forms (0376), as the website's app/forms.js shows them: what was sent to this person, what waits for them, one answer, a
// version to approve, who answered, and making a form. Each struct reads one server function's answer, which holds only what
// this person may see; every change goes through the website's own function, which checks again who may. Families answer in
// the family portal on the website.

public enum DistrictForms {
    static func list(_ json: JSONValue?) -> [JSONValue] { json?.array ?? [] }
    static func filled(_ json: JSONValue?) -> String? { CampusScreens.filled(json?.string) }

    public static let kinds: [Place] = [
        Place(id: "short", name: "Short answer"), Place(id: "long", name: "Long answer"), Place(id: "choice", name: "One choice from a list"),
        Place(id: "yesno", name: "Yes or no"), Place(id: "date", name: "Date"), Place(id: "number", name: "Number"), Place(id: "file", name: "A file (staff only)"),
    ]
    public static let roles: [Place] = [
        Place(id: "supervisor", name: "Their supervisor"), Place(id: "principal", name: "The principal"),
        Place(id: "department_head", name: "The head of the department that sent the form"),
    ]
    public static func kindWords(_ id: String) -> String { kinds.first { $0.id == id }?.name ?? id }
    public static func roleWords(_ id: String) -> String { roles.first { $0.id == id }?.name ?? id }

    /// "2026-12-21" as a day on the phone's calendar.
    public static func date(_ iso: String, calendar: Calendar = .current) -> Date? {
        let parts = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    // MARK: The questions

    public struct Question: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var label: String
        public var help: String
        public var required: Bool
        public var choices: [String]
        /// Shown only when this question has this answer.
        public var after: String
        public var equals: String

        public init(id: String, kind: String = "short", label: String = "", help: String = "", required: Bool = false, choices: [String] = [], after: String = "", equals: String = "") {
            self.id = id
            self.kind = kind
            self.label = label
            self.help = help
            self.required = required
            self.choices = choices
            self.after = after
            self.equals = equals
        }

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.init(id: id, kind: json["kind"]?.string ?? "short", label: json["label"]?.string ?? "", help: json["help"]?.string ?? "",
                      required: json["required"]?.bool ?? false, choices: CampusScreens.strings(json["choices"]),
                      after: json["show_if"]?["q"]?.text ?? "", equals: json["show_if"]?["is"]?.text ?? "")
        }

        /// What a question that depends on this one can wait for.
        public var answers: [String] { kind == "yesno" ? ["Yes", "No"] : kind == "choice" ? choices.compactMap { CampusScreens.filled($0) } : [] }

        var json: JSONValue {
            var o: [String: JSONValue] = ["id": .string(id), "kind": .string(kind), "label": .string(label), "help": .string(help), "required": .bool(required)]
            if kind == "choice" { o["choices"] = .array(choices.compactMap { CampusScreens.filled($0) }.map { JSONValue.string($0) }) }
            if !after.isEmpty { o["show_if"] = .object(["q": .string(after), "is": .string(equals)]) }
            return .object(o)
        }
    }

    public struct Part: Sendable, Equatable, Identifiable, Hashable {
        public var id: Int
        public var title: String
        public var help: String
        public var questions: [Question]

        public init(id: Int, title: String = "", help: String = "", questions: [Question]) {
            self.id = id
            self.title = title
            self.help = help
            self.questions = questions
        }

        static func list(_ json: JSONValue?) -> [Part] {
            DistrictForms.list(json).enumerated().map { i, s in
                Part(id: i, title: s["title"]?.string ?? "", help: s["help"]?.string ?? "", questions: DistrictForms.list(s["questions"]).compactMap { Question(json: $0) })
            }
        }
    }

    /// Which questions show, given the answers so far. A question under a hidden one is hidden too.
    public static func showing(_ parts: [Part], _ answers: [String: String]) -> Set<String> {
        var on = Set<String>()
        var given: [String: String] = [:]
        for q in parts.flatMap(\.questions) {
            if !q.after.isEmpty, given[q.after] != q.equals { continue }
            on.insert(q.id)
            if let a = answers[q.id], !a.isEmpty { given[q.id] = a }
        }
        return on
    }

    /// The first required question with no answer, in words. The server says the same.
    public static func missing(_ parts: [Part], _ answers: [String: String], files: Set<String> = []) -> String? {
        let on = showing(parts, answers)
        for q in parts.flatMap(\.questions) where q.required && on.contains(q.id) {
            let has = q.kind == "file" ? files.contains(q.id) : CampusScreens.filled(answers[q.id]) != nil
            if !has { return "Answer \"\(q.label)\"." }
        }
        return nil
    }

    // MARK: Filling one in (form_to_answer, send_form_answer)

    public struct ToFill: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var form: String
        public var title: String
        public var unit: String
        public var intro: String?
        public var consent: String?
        public var many: Bool
        public var open: Bool
        public var isPrivate: Bool
        public var closes: String?
        public var parts: [Part]
        public var route: [String]
        public var lastAt: Date?
        public var lastStatus: String?
        public var lastNote: String?

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            form = json["form"]?.string ?? ""
            title = json["title"]?.string ?? ""
            unit = json["unit"]?.string ?? ""
            intro = DistrictForms.filled(json["intro"])
            consent = DistrictForms.filled(json["consent"])
            many = json["many"]?.bool ?? false
            open = json["open"]?.bool ?? false
            isPrivate = json["private"]?.bool ?? false
            closes = json["closes_on"]?.string
            parts = Part.list(json["sections"])
            route = CampusScreens.strings(json["route"])
            lastAt = WorkOrder.date(json["last"]?["at"])
            lastStatus = json["last"]?["status"]?.string
            lastNote = DistrictForms.filled(json["last"]?["note"])
        }

        /// "After you send it: your supervisor, then the head of the department that sent the form."
        public var routeWords: String? {
            guard !route.isEmpty else { return nil }
            let who = route.map { DistrictForms.roleWords($0).replacingOccurrences(of: "Their", with: "your").replacingOccurrences(of: "The ", with: "the ") }
            return "After you send it: " + who.joined(separator: ", then ") + "."
        }

        /// What send_form_answer takes. Only the questions that show are sent; a no asks nothing more.
        public func args(_ answers: [String: String], files: [String: JSONValue] = [:], says: Bool?, replaces: String? = nil) -> JSONValue {
            var out: [String: JSONValue] = [:]
            if !(consent != nil && says == false) {
                let on = DistrictForms.showing(parts, answers)
                for (k, v) in answers where on.contains(k) {
                    if let v = CampusScreens.filled(v) { out[k] = .string(v) }
                }
                for (k, v) in files where on.contains(k) { out[k] = v }
            }
            var yes = JSONValue.null
            if consent != nil, let says { yes = .bool(says) }
            let old = replaces.map { JSONValue.string($0) } ?? JSONValue.null
            return .object(["p_form": .string(form), "p_answers": .object(out), "p_says": yes, "p_replaces": old])
        }
    }

    /// A stored file as the server takes it: its fingerprint, its kind and the name people see.
    public static func file(_ stored: UploadedDocument, name: String) -> JSONValue {
        .object(["sha256": .string(stored.sha256), "ext": .string(stored.ext), "name": .string(name)])
    }

    public static func sentWords(_ json: JSONValue) -> String {
        guard let who = DistrictForms.filled(json["goes_to"]) else { return "Sent." }
        return "Sent. \(CampusScreens.plain(who)) looks at it next."
    }

    // MARK: The first screen (forms_home)

    public struct Row: Sendable, Equatable, Identifiable, Hashable {
        public var id: String { version }
        public var form: String
        public var version: String
        public var number: Int
        public var title: String
        public var unit: String
        public var unitName: String
        public var state: String
        public var audience: String
        public var many: Bool
        public var closes: String?
        public var by: String
        public var mine: String?
        public var answers: Int
        public var live: Bool
        public var flags: Int

        init?(json: JSONValue) {
            guard let form = json["form"]?.string, let version = json["version"]?.string else { return nil }
            self.form = form
            self.version = version
            number = CampusScreens.int(json["no"])
            title = json["title"]?.string ?? ""
            unit = json["unit"]?.string ?? ""
            unitName = json["unit_name"]?.string ?? ""
            state = json["state"]?.string ?? ""
            audience = json["audience"]?.string ?? "staff"
            many = json["many"]?.bool ?? false
            closes = json["closes_on"]?.string
            by = CampusScreens.plain(json["by"]?.string)
            mine = DistrictForms.filled(json["mine"])
            answers = CampusScreens.int(json["answers"])
            live = json["live"]?.bool ?? false
            flags = CampusScreens.int(json["flags"])
        }

        public var mineWords: String {
            if many { return "When you need it" }
            guard let mine else { return closes.map { "Answer by \(PlainDay.words($0))" } ?? "No answer yet" }
            return mine == "Received" ? "Answered" : mine
        }
    }

    public struct Sent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var form: String
        public var title: String
        public var at: Date?
        public var status: String
        public var with: String?
        public var note: String?
        public var replaced: Bool
        public var from: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.string else { return nil }
            self.id = id
            form = json["form"]?.string ?? ""
            title = json["title"]?.string ?? ""
            at = WorkOrder.date(json["at"])
            status = json["status"]?.string ?? ""
            with = DistrictForms.filled(json["with"]).map { CampusScreens.plain($0) }
            note = DistrictForms.filled(json["note"])
            replaced = json["replaced"]?.bool ?? false
            from = CampusScreens.plain(json["from"]?.string)
        }

        public var words: String {
            if replaced { return "Replaced by a newer answer" }
            if let with { return "\(status), with \(with)" }
            return status
        }
        public var needsFix: Bool { status == "Sent back" && !replaced }
    }

    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String

        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }

        static func list(_ json: JSONValue?) -> [Place] {
            DistrictForms.list(json).compactMap { (p: JSONValue) -> Place? in
                if let id = p["id"]?.text { return Place(id: id, name: p["name"]?.string ?? id) }
                return p.string.map { Place(id: $0, name: $0) }
            }
        }
    }

    public struct Home: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var build: [Place]
        public var fill: [Row]
        public var sent: [Sent]
        public var decide: [Sent]
        public var approve: [Row]
        public var forms: [Row]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            build = Place.list(json["build"])
            fill = DistrictForms.list(json["fill"]).compactMap { Row(json: $0) }
            sent = DistrictForms.list(json["sent"]).compactMap { Sent(json: $0) }
            decide = DistrictForms.list(json["decide"]).compactMap { Sent(json: $0) }
            approve = DistrictForms.list(json["approve"]).compactMap { Row(json: $0) }
            forms = DistrictForms.list(json["forms"]).compactMap { Row(json: $0) }
        }
    }

    // MARK: One answer (form_answer, decide_form_answer)

    public struct Line: Sendable, Equatable, Identifiable, Hashable {
        public var id: Int
        public var label: String
        public var value: String
        public var isPrivate: Bool
    }

    public struct Step: Sendable, Equatable, Identifiable, Hashable {
        public var id: Int
        public var person: String
        public var role: String
        public var status: String
        public var note: String?
    }

    public struct Answer: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var title: String
        public var number: Int
        public var from: String
        public var student: String?
        public var at: Date?
        public var how: String
        public var enteredBy: String?
        public var status: String
        public var consent: String?
        public var says: Bool?
        public var mayDecide: Bool
        public var lines: [Line]
        public var steps: [Step]
        public var earlier: [Sent]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            id = json["id"]?.string ?? ""
            title = json["title"]?.string ?? ""
            number = CampusScreens.int(json["no"])
            from = CampusScreens.plain(json["from"]?.string)
            student = DistrictForms.filled(json["student"])
            at = WorkOrder.date(json["at"])
            how = json["how"]?.string ?? ""
            enteredBy = DistrictForms.filled(json["entered_by"]).map { CampusScreens.plain($0) }
            status = json["status"]?.string ?? ""
            consent = DistrictForms.filled(json["consent"])
            says = json["says"]?.bool
            mayDecide = json["may_decide"]?.bool ?? false
            lines = DistrictForms.list(json["answers"]).enumerated().map { (i: Int, a: JSONValue) -> Line in
                let value = a["value"]?.text ?? ""
                return Line(id: i, label: a["label"]?.string ?? "", value: a["kind"]?.string == "date" ? PlainDay.words(value) : value, isPrivate: a["private"]?.bool ?? false)
            }
            steps = DistrictForms.list(json["steps"]).map { s in
                Step(id: CampusScreens.int(s["step"]), person: CampusScreens.plain(s["person"]?.string), role: DistrictForms.roleWords(s["role"]?.string ?? ""), status: s["status"]?.string ?? "", note: DistrictForms.filled(s["note"]))
            }
            earlier = DistrictForms.list(json["before"]).compactMap { Sent(json: $0) }
        }
    }

    /// Nil when it is sent back with no note.
    public static func decideAnswerArgs(_ id: String, approve: Bool, note: String) -> JSONValue? {
        guard approve || CampusScreens.filled(note) != nil else { return nil }
        return .object(["p_answer": .string(id), "p_approve": .bool(approve), "p_note": CampusScreens.text(note)])
    }

    // MARK: A version (form_version, submit_form, decide_form)

    public struct Version: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var form: String
        public var version: String
        public var number: Int
        public var title: String
        public var unit: String
        public var unitName: String
        public var by: String
        public var status: String
        public var state: String
        public var note: String?
        public var toWords: String
        public var intro: String
        public var consent: String
        public var audience: String
        public var many: Bool
        public var opens: String?
        public var closes: String?
        public var route: [String]
        public var parts: [Part]
        /// Why each private question is flagged, by the question's id.
        public var flags: [String: String]
        public var mayDecide: Bool
        public var mayChange: Bool
        public var approvedBy: String?
        var staffTo: JSONValue
        var familyTo: JSONValue

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            form = json["form"]?.string ?? ""
            version = json["version"]?.string ?? ""
            number = CampusScreens.int(json["no"])
            title = json["title"]?.string ?? ""
            unit = json["unit"]?.string ?? ""
            unitName = json["unit_name"]?.string ?? ""
            by = CampusScreens.plain(json["by"]?.string)
            status = json["status"]?.string ?? ""
            state = json["state"]?.string ?? ""
            note = DistrictForms.filled(json["note"])
            toWords = json["to_words"]?.string ?? ""
            intro = json["intro"]?.string ?? ""
            consent = json["consent_text"]?.string ?? ""
            audience = json["audience"]?.string ?? "staff"
            many = json["many"]?.bool ?? false
            opens = json["opens_on"]?.string
            closes = json["closes_on"]?.string
            route = CampusScreens.strings(json["route"])
            parts = Part.list(json["sections"])
            var flags: [String: String] = [:]
            for f in DistrictForms.list(json["flags"]) { if let id = f["id"]?.string { flags[id] = f["why"]?.string ?? "Private" } }
            self.flags = flags
            mayDecide = json["may_decide"]?.bool ?? false
            mayChange = json["may_change"]?.bool ?? false
            approvedBy = DistrictForms.filled(json["approved_by"]).map { CampusScreens.plain($0) }
            staffTo = json["staff_to"] ?? .object([:])
            familyTo = json["family_to"] ?? .object([:])
        }

        public var routeWords: String { route.isEmpty ? "Nobody has to approve it" : route.map { DistrictForms.roleWords($0) }.joined(separator: ", then ") }
        public var datesWords: String {
            let from = opens.map { PlainDay.words($0) } ?? "As soon as it is approved"
            return from + (closes.map { " to \(PlainDay.words($0))" } ?? ", with no last day")
        }
        public var maySend: Bool { mayChange && status != "Approved" }

        /// Nil until the note is there (sent back) or the private questions were read (approved).
        public func decideArgs(approve: Bool, note: String, readFlags: Bool) -> JSONValue? {
            guard approve ? (flags.isEmpty || readFlags) : CampusScreens.filled(note) != nil else { return nil }
            return .object(["p_version": .string(version), "p_approve": .bool(approve), "p_note": CampusScreens.text(note), "p_read_flags": .bool(readFlags)])
        }
    }

    /// What submit_form's answer says: whether anyone was there to be told.
    public static func submittedWords(_ json: JSONValue) -> String {
        CampusScreens.int(json["told"]) > 0 ? "Sent. A second person in the department approves it."
            : "Sent, but nobody else here can approve it. Ask your chief, or have the System Architect name a Manager."
    }

    // MARK: Who answered (form_answers_list)

    public struct Said: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String
    }

    public struct Student: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var grade: String
        public var state: String
        public var said: [Said]
        /// A court order is on file for this student, so someone checks it before relying on an answer.
        public var checkOrders: Bool
    }

    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        /// The answer to open, or nil when they haven't answered.
        public var answer: String?
        public var name: String
        public var title: String
        public var words: String
    }

    public struct Results: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var title: String
        public var unitName: String
        public var state: String
        public var audience: String
        public var many: Bool
        public var consent: Bool
        public var mayRun: Bool
        public var asked: Int
        public var answered: Int
        public var staffAsked: Int
        public var staffAnswered: Int
        public var yes: Int?
        public var no: Int?
        public var mixed: Int?
        public var hiddenNames: Int
        public var countsHidden: Bool
        public var smallGroup: Int
        public var students: [Student]
        public var staff: [Person]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            title = json["title"]?.string ?? ""
            unitName = json["unit_name"]?.string ?? ""
            state = json["state"]?.string ?? ""
            audience = json["audience"]?.string ?? "staff"
            many = json["many"]?.bool ?? false
            consent = json["consent"]?.bool ?? false
            mayRun = json["may_run"]?.bool ?? false
            asked = CampusScreens.int(json["asked"])
            answered = CampusScreens.int(json["answered"])
            staffAsked = CampusScreens.int(json["staff_asked"])
            staffAnswered = CampusScreens.int(json["staff_answered"])
            yes = json["yes"]?.number.map { Int($0) }
            no = json["no_"]?.number.map { Int($0) }
            mixed = json["mixed"]?.number.map { Int($0) }
            hiddenNames = CampusScreens.int(json["hidden_names"])
            countsHidden = json["counts_hidden"]?.bool ?? false
            smallGroup = CampusScreens.int(json["small_group"])
            let current = CampusScreens.int(json["no"])
            students = DistrictForms.list(json["students"]).compactMap { (s: JSONValue) -> Student? in
                guard let id = s["id"]?.string else { return nil }
                return Student(id: id, name: s["name"]?.string ?? "", grade: s["grade"]?.text ?? "", state: s["state"]?.string ?? "", said: DistrictForms.list(s["said"]).compactMap { (a: JSONValue) -> Said? in
                    guard let aid = a["id"]?.string else { return nil }
                    var w = CampusScreens.plain(a["by"]?.string)
                    if let says = a["says"]?.bool { w += says ? ": yes" : ": no" }
                    if let at = a["at"]?.string { w += ", \(PlainDay.words(at))" }
                    if a["replaced"]?.bool == true { w += " (changed since)" }
                    if CampusScreens.int(a["no"]) < current { w += " (to version \(CampusScreens.int(a["no"])))" }
                    if a["how"]?.string?.hasPrefix("On paper") == true { w += " (on paper)" }
                    return Said(id: aid, words: w)
                }, checkOrders: s["check_orders"]?.bool ?? false)
            }
            staff = DistrictForms.list(json["staff"]).enumerated().map { (i: Int, p: JSONValue) -> Person in
                let answer = p["id"]?.string
                var w = p["status"]?.string ?? ""
                if p["replaced"]?.bool == true { w = "Changed since" } else if let with = DistrictForms.filled(p["with"]) { w += ", with \(CampusScreens.plain(with))" }
                return Person(id: answer ?? "none-\(i)", answer: answer, name: CampusScreens.plain(p["name"]?.string), title: CampusScreens.plain(p["title"]?.string), words: w)
            }
        }

        public var forFamilies: Bool { audience != "staff" }
        public var forStaff: Bool { audience != "families" }
        public var isOpen: Bool { state == "Open" }
        /// The students behind a number: "asked", "answered", or one state.
        public func students(_ which: String) -> [Student] {
            switch which {
            case "asked": return students
            case "answered": return students.filter { $0.state != "No answer" }
            default: return students.filter { $0.state == which }
            }
        }
    }

    public static func adults(_ json: JSONValue) -> [Place] { Place.list(json["adults"]) }

    /// Nil until someone is chosen and it says how the paper came in.
    public static func paperArgs(form: String, student: String, adult: String, says: Bool, how: String) -> JSONValue? {
        guard !adult.isEmpty, let how = CampusScreens.filled(how) else { return nil }
        return .object(["p_form": .string(form), "p_student": .string(student), "p_guardian": .string(adult), "p_says": .bool(says), "p_how": .string(how)])
    }

    // MARK: Making one (form_choices, save_form)

    public struct Choices: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var familiesOn: Bool
        public var ownClassesOnly: Bool
        public var units: [Place]
        public var jobs: [Place]
        public var campuses: [Place]
        public var grades: [Place]
        public var classes: [Place]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictForms.filled(json["reason"])
            familiesOn = json["families_on"]?.bool ?? false
            ownClassesOnly = json["own_classes_only"]?.bool ?? false
            units = Place.list(json["units"])
            jobs = Place.list(json["jobs"])
            campuses = Place.list(json["campuses"])
            grades = Place.list(json["grades"])
            classes = Place.list(json["classes"])
        }
    }

    /// A form being written on the phone. It keeps every question a website draft holds.
    public struct Draft: Sendable, Equatable {
        public var version: String?
        public var unit: String
        public var title = ""
        public var intro = ""
        public var consent = ""
        public var audience = "staff"
        public var many = false
        public var opens: String?
        public var closes: String?
        public var everyone = true
        public var units: Set<String> = []
        public var jobs: Set<String> = []
        public var campuses: Set<String> = []
        public var grades: Set<String> = []
        public var classes: Set<String> = []
        public var first = ""
        public var second = ""
        public var parts: [Part]

        public init(unit: String, choices: Choices) {
            self.unit = unit
            if choices.campuses.count == 1 { campuses = [choices.campuses[0].id] }
            parts = [Part(id: 0, questions: [Question(id: "q1", required: true)])]
        }

        public init(_ v: Version) {
            version = v.version
            unit = v.unit
            title = v.title
            intro = v.intro
            consent = v.consent
            audience = v.audience
            many = v.many
            opens = v.opens
            closes = v.closes
            everyone = v.staffTo["everyone"]?.bool ?? false
            units = Set(CampusScreens.strings(v.staffTo["units"]))
            jobs = Set(CampusScreens.strings(v.staffTo["jobs"]))
            campuses = Set(CampusScreens.strings(v.familyTo["campuses"]))
            grades = Set(CampusScreens.strings(v.familyTo["grades"]))
            classes = Set(CampusScreens.strings(v.familyTo["classes"]))
            first = v.route.first ?? ""
            second = v.route.count > 1 ? v.route[1] : ""
            parts = v.parts
        }

        public var forStaff: Bool { audience != "families" }
        public var forFamilies: Bool { audience != "staff" }

        /// An id no question in this form has.
        public var nextId: String {
            let used = parts.flatMap(\.questions).compactMap { $0.id.hasPrefix("q") ? Int($0.id.dropFirst()) : nil }
            return "q\((used.max() ?? 0) + 1)"
        }
        public mutating func addQuestion(to part: Int) {
            guard parts.indices.contains(part) else { return }
            parts[part].questions.append(Question(id: nextId))
        }
        public mutating func addPart() {
            parts.append(Part(id: (parts.map(\.id).max() ?? -1) + 1, questions: [Question(id: nextId)]))
        }
        /// Takes a question out, and with it what other questions waited for from it.
        public mutating func remove(_ id: String) {
            for i in parts.indices {
                parts[i].questions.removeAll { $0.id == id }
                for j in parts[i].questions.indices where parts[i].questions[j].after == id {
                    parts[i].questions[j].after = ""
                    parts[i].questions[j].equals = ""
                }
            }
            parts.removeAll { $0.questions.isEmpty }
        }
        /// The questions before this one that it can depend on.
        public func before(_ id: String) -> [Question] {
            let all = parts.flatMap(\.questions)
            guard let at = all.firstIndex(where: { $0.id == id }) else { return [] }
            return all[..<at].filter { !$0.answers.isEmpty }
        }

        public var args: JSONValue? {
            guard let title = CampusScreens.filled(title) else { return nil }
            func words(_ s: Set<String>) -> JSONValue { .array(s.sorted().map { JSONValue.string($0) }) }
            func day(_ d: String?) -> JSONValue { d.map { JSONValue.string($0) } ?? .null }
            var route: [String] = []
            for r in [first, second] where !r.isEmpty && !route.contains(r) { route.append(r) }
            let staff: JSONValue = everyone ? .object(["everyone": .bool(true)]) : .object(["units": words(units), "jobs": words(jobs)])
            let families: JSONValue = .object(["campuses": words(campuses), "grades": words(grades), "classes": words(classes)])
            let sections: [JSONValue] = parts.map { part in
                JSONValue.object(["title": .string(part.title), "help": .string(part.help), "questions": .array(part.questions.map(\.json))])
            }
            var p: [String: JSONValue] = [:]
            p["unit"] = .string(unit)
            p["title"] = .string(title)
            p["intro"] = .string(intro)
            p["consent"] = .string(consent)
            p["audience"] = .string(audience)
            p["many"] = .bool(many)
            p["opens_on"] = day(opens)
            p["closes_on"] = day(closes)
            p["route"] = .array(route.map { JSONValue.string($0) })
            p["staff_to"] = staff
            p["family_to"] = families
            p["sections"] = .array(sections)
            let old = version.map { JSONValue.string($0) } ?? JSONValue.null
            return .object(["p_version": old, "p": .object(p)])
        }
    }

    // MARK: The to-do (core.forms)

    /// "answer:<form>", "step:<answer>" or "version:<version>", or nil.
    public enum Open: Sendable, Equatable, Hashable {
        case fill(String)
        case answer(String)
        case version(String)

        public init?(key: String) {
            let halves = key.split(separator: ":", maxSplits: 1).map(String.init)
            guard halves.count == 2, UUID(uuidString: halves[1]) != nil else { return nil }
            switch halves[0] {
            case "answer": self = .fill(halves[1])
            case "step": self = .answer(halves[1])
            case "version": self = .version(halves[1])
            default: return nil
            }
        }
    }
}
