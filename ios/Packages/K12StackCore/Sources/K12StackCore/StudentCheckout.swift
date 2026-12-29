import Foundation

// Check-out on the phone (0378): devices, books and materials handed to students and taken back, what is lost or
// damaged, and the yearly count. The campus office opens it from Student Records and Technology from Information
// Technology; each sees only its own campuses, because the phone calls the website's own functions (checkout_overview,
// checkout_students, checkout_student, checkout_item, check_out, check_in, record_item_loss, take_back_item_loss,
// start_item_count, count_items, item_count, close_item_count, checkout_lists and the four that save a list).
// Nothing here is charged to anyone, and nothing here goes to Siri, Spotlight, a widget or a notification.

public enum StudentCheckout {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    public static let notYours = "Check-out is for the campus office and Technology, at the campuses each covers."
    public static let noCharge = "The amount comes from the district's own price list. Nothing is charged here, and families are not shown it."
    public static let legalNote = "What a district may charge a family, and when, is UNVERIFIED — LEGAL REVIEW REQUIRED, so nothing here charges anyone."
    public static let countNote = "A count changes no record. An item with a student isn't missing. Someone who didn't count closes it."

    static func text(_ json: JSONValue?) -> String? { HRScreens.text(json) }
    static func id(_ json: JSONValue?) -> String? { HRScreens.id(json) }
    static func int(_ json: JSONValue?) -> Int { HRScreens.int(json) }
    static func flag(_ json: JSONValue?) -> Bool { HRScreens.flag(json) }
    static func rows(_ json: JSONValue?) -> [JSONValue] { json?.array ?? [] }
    static func words(_ json: JSONValue?) -> [String] { rows(json).compactMap { text($0) } }
    static func picks(_ json: JSONValue?) -> [Option] { StudentRecordsScreens.picks(json) }
    static func answer(_ v: [String: String], _ name: String) -> String? { SafetyScreens.answer(v, name) }
    static func opt(_ v: [String: String], _ name: String) -> JSONValue { SafetyScreens.opt(answer(v, name)) }
    static func whole(_ v: [String: String], _ name: String) -> JSONValue { StudentRecordsScreens.whole(v, name) }
    public static func day(_ iso: String?) -> String { HRScreens.day(iso) }

    /// "$42.50".
    public static func dollars(_ amount: Double) -> String { String(format: "$%.2f", locale: Locale(identifier: "en_US_POSIX"), amount) }

    static func one(_ call: ServerCall, _ args: [String: JSONValue]) -> ([String: String]) -> [Step]? {
        { _ in [Step(call, .object(args))] }
    }

    // MARK: - What is out

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var code: String
        public var what: String
        public var quantity: Int
        public var accessories: [String]
        public var outOn: String?
        public var dueOn: String?
        public var overdue: Bool
        public var closedOn: String?
        public var closedAs: String?
        public var notBack: [String]
        public var hasLoss: Bool
        public var student: String?
        public var studentName: String?
        public var leaving: Bool

        public init?(json: JSONValue) {
            guard let id = StudentCheckout.id(json["id"]) else { return nil }
            self.id = id
            name = StudentCheckout.text(json["name"]) ?? "Item"
            code = StudentCheckout.text(json["code"]) ?? ""
            what = StudentCheckout.text(json["what"]) ?? ""
            quantity = max(StudentCheckout.int(json["qty"]), 1)
            accessories = StudentCheckout.words(json["accessories"])
            outOn = StudentCheckout.text(json["out_on"])
            dueOn = StudentCheckout.text(json["due_on"])
            overdue = StudentCheckout.flag(json["overdue"])
            closedOn = StudentCheckout.text(json["closed_on"])
            closedAs = StudentCheckout.text(json["closed_as"])
            notBack = StudentCheckout.words(json["not_back"])
            hasLoss = !StudentCheckout.rows(json["losses"]).isEmpty
            student = StudentCheckout.id(json["student"])
            studentName = StudentCheckout.text(json["student_name"])
            leaving = StudentCheckout.flag(json["leaving"])
        }

        public var title: String { quantity > 1 ? "\(name) × \(quantity)" : name }
        public var line: String {
            var out = [code]
            if !accessories.isEmpty { out.append("with \(accessories.joined(separator: ", "))") }
            return out.filter { !$0.isEmpty }.joined(separator: " · ")
        }
        public var dueWords: String {
            guard let dueOn else { return "No date" }
            return overdue ? "Was due \(StudentCheckout.day(dueOn))" : "Due \(StudentCheckout.day(dueOn))"
        }
        public var backWords: String {
            var out = "\(closedAs ?? "Back") \(StudentCheckout.day(closedOn))"
            if !notBack.isEmpty { out += ". Not back: \(notBack.joined(separator: ", "))" }
            return out
        }
        public var tone: String { overdue || leaving ? "bad" : "" }
    }

    public struct Leaving: Sendable, Equatable, Identifiable {
        public var student: String
        public var name: String
        public var leftOn: String?
        public var items: Int
        public var id: String { student }
        public var line: String { "Last day \(StudentCheckout.day(leftOn)) · \(StudentRecordsScreens.count(items, "item", "items"))" }
    }

    public struct Loss: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var name: String
        public var code: String
        public var studentName: String
        public var on: String?
        public var amount: Double?
        public var label: String?
        /// The repair ticket it opened (0825), and whether one may be opened.
        public var ticket: String?
        public var mayRepair = false
        public var line: String { "\(kind) · \(studentName) · \(StudentCheckout.day(on))" }
        public var amountWords: String {
            guard let amount else { return "No price chosen" }
            return "Proposed: \(StudentCheckout.dollars(amount))" + (label.map { ", \($0)" } ?? "")
        }
    }

    public struct CountRow: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var status: String
        public var startedOn: String?
        public var startedBy: String?
        public var closedOn: String?
        public var closedBy: String?
        public var scanned: Int
        public var isOpen: Bool { status == "Open" }
        public var line: String {
            isOpen ? "Open since \(StudentCheckout.day(startedOn)), started by \(startedBy ?? "someone") · \(scanned) scanned"
                : "Closed \(StudentCheckout.day(closedOn)) by \(closedBy ?? "someone") · \(scanned) scanned"
        }
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canSetup: Bool
        public var campus: String?
        public var campusName: String
        public var campuses: [Option]
        public var out: Int
        public var students: Int
        public var overdue: Int
        public var items: [Item]
        public var leaving: [Leaving]
        public var losses: [Loss]
        public var counts: [CountRow]
        public var classes: [Option]
        public var prices: [Option]
        public var accessories: [String]
        public var conditions: [String]
        public var today: String

        public init(json: JSONValue) {
            allowed = StudentCheckout.flag(json["allowed"])
            reason = StudentCheckout.text(json["reason"])
            canSetup = StudentCheckout.flag(json["can_setup"])
            campus = StudentCheckout.id(json["campus"])
            campusName = StudentCheckout.text(json["campus_name"]) ?? ""
            campuses = StudentCheckout.picks(json["campuses"])
            out = StudentCheckout.int(json["totals"]?["out"])
            students = StudentCheckout.int(json["totals"]?["students"])
            overdue = StudentCheckout.int(json["totals"]?["overdue"])
            items = StudentCheckout.rows(json["items"]).compactMap { Item(json: $0) }
            leaving = StudentCheckout.rows(json["returns"]).compactMap { r in
                guard let student = StudentCheckout.id(r["student"]) else { return nil }
                return Leaving(student: student, name: StudentCheckout.text(r["name"]) ?? "A student", leftOn: StudentCheckout.text(r["left_on"]), items: StudentCheckout.int(r["items"]))
            }
            losses = StudentCheckout.rows(json["losses"]).compactMap { l in
                guard let id = StudentCheckout.id(l["id"]) else { return nil }
                return Loss(id: id, kind: StudentCheckout.text(l["kind"]) ?? "", name: StudentCheckout.text(l["name"]) ?? "Item", code: StudentCheckout.text(l["code"]) ?? "",
                            studentName: StudentCheckout.text(l["student_name"]) ?? "", on: StudentCheckout.text(l["recorded_on"]), amount: HRScreens.number(l["amount"]), label: StudentCheckout.text(l["label"]),
                            ticket: StudentCheckout.text(l["ticket"]), mayRepair: l["may_repair"]?.bool ?? false)
            }
            counts = StudentCheckout.rows(json["counts"]).compactMap { c in
                guard let id = StudentCheckout.id(c["id"]) else { return nil }
                return CountRow(id: id, kind: StudentCheckout.text(c["kind"]) ?? "", status: StudentCheckout.text(c["status"]) ?? "", startedOn: StudentCheckout.text(c["started_on"]), startedBy: StudentCheckout.text(c["started_by"]),
                                closedOn: StudentCheckout.text(c["closed_on"]), closedBy: StudentCheckout.text(c["closed_by"]), scanned: StudentCheckout.int(c["scanned"]))
            }
            classes = StudentCheckout.picks(json["classes"])
            prices = StudentCheckout.rows(json["prices"]).compactMap { p in
                guard let id = StudentCheckout.id(p["id"]), let name = StudentCheckout.text(p["name"]) else { return nil }
                return Option(id, HRScreens.number(p["amount"]).map { "\(name): \(StudentCheckout.dollars($0))" } ?? name)
            }
            accessories = StudentCheckout.words(json["accessories"])
            conditions = StudentCheckout.words(json["conditions"])
            today = StudentCheckout.text(json["today"]) ?? ""
        }

        public var nextWords: String {
            if campuses.isEmpty {
                return canSetup ? "No campus is named for you yet. Someone else names yours: nobody names their own."
                    : "No campus is named for you yet, so no student shows here. A Technology manager names the campuses you cover."
            }
            if !leaving.isEmpty { return "\(StudentRecordsScreens.count(leaving.count, "student has", "students have")) left and still \(leaving.count == 1 ? "has" : "have") items." }
            if overdue > 0 { return "\(StudentRecordsScreens.count(overdue, "item is", "items are")) past the date." }
            return out == 0 ? "Nothing is checked out." : "Nothing is late."
        }

        /// What a new count may be of: one open count for each kind at a campus.
        public var countKinds: [Option] {
            ["Devices", "Books and materials"].filter { k in !counts.contains { $0.isOpen && $0.kind == k } }.map { Option($0) }
        }
    }

    // MARK: - One student

    public struct Student: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var number: String
        public var grade: String?
        public var has: Int
        public var line: String {
            var parts: [String] = number.isEmpty ? [] : [number]
            if let grade { parts.append("Grade \(grade)") }
            if has > 0 { parts.append("has \(has) already") }
            return parts.joined(separator: " · ")
        }
    }

    public static func students(_ json: JSONValue) -> [Student] {
        rows(json["students"]).compactMap { s in
            guard let id = id(s["id"]) else { return nil }
            return Student(id: id, name: text(s["name"]) ?? "A student", number: text(s["number"]) ?? "", grade: text(s["grade"]), has: int(s["has"]))
        }
    }

    public struct StudentScreen: Sendable, Equatable {
        public var allowed: Bool
        public var name: String
        public var line: String
        public var held: [Item]
        public var past: [Item]

        public init(json: JSONValue) {
            allowed = StudentCheckout.flag(json["allowed"])
            name = StudentCheckout.text(json["name"]) ?? "Student"
            var parts: [String] = []
            if let number = StudentCheckout.text(json["number"]) { parts.append(number) }
            if let grade = StudentCheckout.text(json["grade"]) { parts.append("Grade \(grade)") }
            if let campus = StudentCheckout.text(json["campus_name"]) { parts.append(campus) }
            if StudentCheckout.flag(json["leaving"]) { parts.append("has left") }
            line = parts.joined(separator: " · ")
            held = StudentCheckout.rows(json["held"]).compactMap { Item(json: $0) }
            past = StudentCheckout.rows(json["past"]).compactMap { Item(json: $0) }
        }
    }

    // MARK: - Scanning

    /// One line to send: an item for a student, or an item coming back.
    public struct Line: Sendable, Equatable, Identifiable {
        public var id: String { "\(student ?? "")/\(code.lowercased())" }
        public var student: String?
        public var name: String
        public var code: String
        public var quantity: Int
        public var condition: String
        public var accessories: [String]

        public init(student: String? = nil, name: String, code: String, quantity: Int = 1, condition: String = "Good", accessories: [String] = []) {
            self.student = student
            self.name = name
            self.code = code
            self.quantity = quantity
            self.condition = condition
            self.accessories = accessories
        }

        var json: JSONValue {
            var o: [String: JSONValue] = ["code": .string(code), "condition": .string(condition), "accessories": .array(accessories.map { JSONValue.string($0) })]
            if let student {
                o["student"] = .string(student)
                o["qty"] = .number(Double(quantity))
            }
            return .object(o)
        }
    }

    /// Handing out: one student who takes every scan, or a class whose students take one scan each, in turn.
    public struct Basket: Sendable, Equatable {
        public var people: [Student] = []
        public var single = true
        public var skipped: Set<String> = []
        public var lines: [Line] = []

        public init() {}

        public mutating func choose(_ student: Student) {
            people = [student]
            single = true
            skipped = []
        }

        public mutating func choose(classOf students: [Student]) {
            people = students
            single = false
            skipped = []
        }

        /// Who the next scan goes to.
        public var next: Student? {
            if single { return people.first }
            return people.first { p in !skipped.contains(p.id) && !lines.contains { $0.student == p.id } }
        }

        public mutating func skip() {
            if !single, let next { skipped.insert(next.id) }
        }

        /// Nil when the scan was added; otherwise what to say.
        public mutating func add(_ code: String, quantity: Int = 1, condition: String = "Good", accessories: [String] = []) -> String? {
            let tag = code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tag.isEmpty else { return "Scan or type a tag." }
            guard let next else { return people.isEmpty ? "Choose a student or a class first." : "Every student in the class has an item." }
            guard !lines.contains(where: { $0.code.lowercased() == tag.lowercased() && ($0.student == next.id || !single) }) else { return "\(tag) is already in the list." }
            lines.append(Line(student: next.id, name: next.name, code: tag, quantity: max(quantity, 1), condition: condition, accessories: accessories))
            return nil
        }

        /// One of a title kept by count for every student in the class who has nothing in the list yet.
        public mutating func addToEveryoneLeft(_ code: String, quantity: Int = 1, condition: String = "Good") -> String? {
            let tag = code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !single, next != nil else { return "Choose a class first." }
            guard !tag.isEmpty else { return "Type the title's code." }
            while let next {
                lines.append(Line(student: next.id, name: next.name, code: tag, quantity: max(quantity, 1), condition: condition))
            }
            return nil
        }

        public func args(campus: String, due: String?) -> JSONValue {
            let on: JSONValue = due.map { JSONValue.string($0) } ?? .null
            return .object(["p_campus": .string(campus), "p_due": on, "p_lines": .array(lines.map(\.json))])
        }

        /// Keeps only what the server turned away, so it can be put right and sent again.
        public mutating func keepRefused(_ results: [Outcome]) {
            lines = zip(lines, results).filter { !$0.1.ok }.map { $0.0 }
        }
    }

    public static func checkInArgs(campus: String, lines: [Line]) -> JSONValue {
        .object(["p_campus": .string(campus), "p_lines": .array(lines.map(\.json))])
    }

    /// What the server said about one line.
    public struct Outcome: Sendable, Equatable, Identifiable {
        public var id: Int
        public var checkout: String?
        public var code: String
        public var name: String
        public var student: String?
        public var ok: Bool
        public var damaged: Bool
        public var words: String
    }

    public static func outcomes(_ json: JSONValue) -> [Outcome] {
        rows(json["results"]).enumerated().map { n, r in
            let ok = flag(r["ok"])
            var said: [String] = []
            if ok {
                said.append("Done")
                if let place = text(r["belongs_to"]) { said.append("Belongs to \(place). Send it back there") }
                let gone = words(r["not_back"])
                if !gone.isEmpty { said.append("Not back: \(gone.joined(separator: ", "))") }
            } else {
                said.append(text(r["reason"]) ?? text(r["result"]) ?? "K12 Stack did not take it")
            }
            return Outcome(id: n, checkout: id(r["checkout"]), code: text(r["code"]) ?? "", name: text(r["name"]) ?? "", student: text(r["student"]), ok: ok, damaged: flag(r["damaged"]), words: said.joined(separator: ". "))
        }
    }

    /// One scanned tag, before it is taken back.
    public struct Found: Sendable, Equatable {
        public var found: Bool
        public var code: String
        public var name: String
        public var holder: String?
        public var accessories: [String]

        public init(json: JSONValue, code: String) {
            found = StudentCheckout.flag(json["found"])
            self.code = StudentCheckout.text(json["code"]) ?? code
            name = StudentCheckout.text(json["name"]) ?? "Not on the list"
            holder = StudentCheckout.text(json["holder"])
            accessories = StudentCheckout.words(json["accessories"])
        }

        public var line: Line { Line(name: holder.map { "\(name), from \($0)" } ?? "\(name). Not checked out", code: code, accessories: accessories) }
    }

    // MARK: - Forms on one item

    public static func checkInForm(_ i: Item, campus: String, conditions: [String]) -> Form {
        var fields: [Field] = []
        if i.quantity > 1 { fields.append(Field("qty", "How many of \(i.quantity)", .number, required: true, value: "\(i.quantity)")) }
        fields.append(Field("condition", "Condition", .choice(conditions.map { Option($0) }), required: true, value: "Good"))
        for (n, a) in i.accessories.enumerated() { fields.append(Field("a\(n)", "\(a) came back", .choice([Option("Yes"), Option("No")]), required: true, value: "Yes")) }
        return Form("Check in \(i.code)", intro: i.title, fields: fields, submit: "Check in",
                    steps: { v in
                        let back = i.accessories.enumerated().filter { answer(v, "a\($0.offset)") != "No" }.map { JSONValue.string($0.element) }
                        let quantity: JSONValue = i.quantity > 1 ? whole(v, "qty") : .number(1)
                        let line: [String: JSONValue] = ["checkout": .string(i.id), "qty": quantity, "condition": opt(v, "condition"), "accessories": .array(back)]
                        return [Step(.check_in, .object(["p_campus": .string(campus), "p_lines": .array([.object(line)])]))]
                    }, done: { reply in
                        guard let first = outcomes(reply).first else { return "Checked in." }
                        return first.ok ? first.words.replacingOccurrences(of: "Done", with: "Checked in") : "Not checked in: \(first.words)"
                    })
    }

    public static func lossForm(checkout: String, code: String, prices: [Option], damageOnly: Bool) -> Form {
        Form(damageOnly ? "Record the damage" : "Lost or damaged", intro: "\(code). The amount is a proposal. Nothing is charged and the family is not sent anything.",
             fields: [Field("kind", "What happened", .choice(damageOnly ? [Option("Damaged")] : [Option("Lost"), Option("Damaged")]), required: true, value: damageOnly ? "Damaged" : nil),
                      Field("price", "Price from the district's list", .choice(prices))],
             submit: "Record",
             steps: { v in [Step(.record_item_loss, .object(["p_checkout": .string(checkout), "p_kind": opt(v, "kind"), "p_price": opt(v, "price")]))] },
             done: { reply in HRScreens.number(reply["amount"]).map { "Recorded. Proposed amount \(dollars($0)). Nothing is charged." } ?? "Recorded, with no price." })
    }

    public static func foundForm(_ l: Loss) -> Form {
        Form(l.kind == "Lost" ? "It was found" : "Take this record back", intro: "\(l.name), \(l.code)", submit: "Save",
             confirm: l.kind == "Lost" ? "The item goes back on the list as in service at its campus." : "The damage record comes off this list.",
             steps: one(.take_back_item_loss, ["p_id": .string(l.id)]))
    }

    /// A repair ticket from a damage record (0825). It names the device, never the student.
    public static func repairForm(_ l: Loss) -> Form {
        Form("Open a repair ticket", intro: "\(l.name), \(l.code). The ticket names the device, not the student.", submit: "Open it",
             steps: one(.open_repair_ticket, ["p_loss": .string(l.id)]))
    }

    // MARK: - The count

    public struct CountLine: Sendable, Equatable, Identifiable {
        public var code: String
        public var name: String
        public var result: String
        public var quantity: Int
        public var expected: Int?
        public var id: String { code.lowercased() }
        public var tone: String {
            switch result {
            case "Here": return "ok"
            case "With a student": return ""
            case "Missing", "Short", "Not counted": return "bad"
            default: return "warn"
            }
        }
        public var words: String { expected.map { "\(result). Counted \(quantity), \($0) on the list" } ?? result }
    }

    public struct Count: Sendable, Equatable {
        public var allowed: Bool
        public var id: String
        public var kind: String
        public var campusName: String
        public var isOpen: Bool
        public var canClose: Bool
        public var countedByMe: Bool
        public var started: String
        public var closed: String?
        public var lines: [CountLine]
        public var totals: [Option]

        public init(json: JSONValue) {
            allowed = StudentCheckout.flag(json["allowed"])
            id = StudentCheckout.id(json["id"]) ?? ""
            let kind = StudentCheckout.text(json["kind"]) ?? ""
            self.kind = kind
            campusName = StudentCheckout.text(json["campus_name"]) ?? ""
            isOpen = StudentCheckout.text(json["status"]) == "Open"
            canClose = StudentCheckout.flag(json["can_close"])
            countedByMe = StudentCheckout.flag(json["counted_by_me"])
            started = "Started \(StudentCheckout.day(StudentCheckout.text(json["started_on"]))) by \(StudentCheckout.text(json["started_by"]) ?? "someone")"
            closed = StudentCheckout.text(json["closed_on"]).map { "Closed \(StudentCheckout.day($0)) by \(StudentCheckout.text(json["closed_by"]) ?? "someone")" }
            lines = StudentCheckout.rows(json["rows"]).compactMap { r in
                guard let code = StudentCheckout.text(r["code"]) else { return nil }
                return CountLine(code: code, name: StudentCheckout.text(r["name"]) ?? "", result: StudentCheckout.text(r["result"]) ?? "", quantity: StudentCheckout.int(r["qty"]),
                                 expected: kind == "Devices" || r["expected"]?.isNull != false ? nil : StudentCheckout.int(r["expected"]))
            }
            totals = StudentCheckout.rows(json["totals"]).compactMap { t in
                StudentCheckout.text(t["result"]).map { Option($0, "\(StudentCheckout.int(t["n"]))") }
            }
        }
    }

    public static func startCountForm(_ o: Overview) -> Form {
        Form("Start a count", intro: "Scan everything that is there. The count says what is missing or belongs somewhere else. \(countNote)",
             fields: [Field("kind", "What to count", .choice(o.countKinds), required: true)], submit: "Start",
             steps: { v in [Step(.start_item_count, .object(["p_campus": .string(o.campus ?? ""), "p_kind": opt(v, "kind")]))] }, done: { _ in "Started. Open it below to scan." })
    }

    public static func countArgs(_ count: String, code: String, quantity: Int) -> JSONValue {
        .object(["p_count": .string(count), "p_lines": .array([.object(["code": .string(code), "qty": .number(Double(quantity))])])])
    }

    /// "CB-0514: Here" after one scan of the count.
    public static func countSaid(_ reply: JSONValue) -> String {
        guard let r = rows(reply["results"]).first else { return text(reply["reason"]) ?? "Nothing was read." }
        return "\(text(r["code"]) ?? ""): \(text(r["result"]) ?? "")"
    }

    public static func closeCountForm(_ c: Count) -> Form {
        Form("Close the count", intro: c.campusName, submit: "Close it", confirm: "It keeps what was found today. Nothing more can be scanned into it.",
             steps: one(.close_item_count, ["p_count": .string(c.id)]),
             done: { reply in int(reply["missing"]) > 0 ? "Closed. \(int(reply["missing"])) missing or short." : "Closed. Nothing is missing." })
    }

    // MARK: - The district's lists

    public struct Title: Sendable, Equatable, Identifiable {
        public var id: String
        public var code: String
        public var name: String
        public var kind: String
        public var numbered: Bool
        public var active: Bool
        public var stock: [String]
        public var line: String { "\(code) · \(kind) · \(numbered ? "a tag on each copy" : "kept by count")" + (active ? "" : " · no longer used") }
    }

    public struct Price: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var amount: Double
        public var title: String?
        public var active: Bool
        public var line: String {
            var parts: [String] = [StudentCheckout.dollars(amount)]
            if let title { parts.append("\(title) only") }
            if !active { parts.append("no longer used") }
            return parts.joined(separator: " · ")
        }
    }

    public struct Coverage: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var isMe: Bool
        public var campuses: [Option]
        public var line: String { campuses.isEmpty ? "None: sees no students" : campuses.map(\.label).joined(separator: ", ") }
    }

    public struct Lists: Sendable, Equatable {
        public var allowed: Bool
        public var canSetup: Bool
        public var campuses: [Option]
        public var titles: [Title]
        public var prices: [Price]
        public var people: [Coverage]

        public init(json: JSONValue) {
            allowed = StudentCheckout.flag(json["allowed"])
            canSetup = StudentCheckout.flag(json["can_setup"])
            campuses = StudentCheckout.picks(json["campuses"])
            titles = StudentCheckout.rows(json["titles"]).compactMap { t in
                guard let id = StudentCheckout.id(t["id"]) else { return nil }
                return Title(id: id, code: StudentCheckout.text(t["code"]) ?? "", name: StudentCheckout.text(t["name"]) ?? "", kind: StudentCheckout.text(t["kind"]) ?? "Book", numbered: StudentCheckout.flag(t["numbered"]), active: StudentCheckout.flag(t["active"]),
                             stock: StudentCheckout.rows(t["stock"]).map { "\(StudentCheckout.text($0["name"]) ?? "Campus"): \(StudentCheckout.int($0["have"])), \(StudentCheckout.int($0["out"])) out" })
            }
            prices = StudentCheckout.rows(json["prices"]).compactMap { p in
                guard let id = StudentCheckout.id(p["id"]) else { return nil }
                return Price(id: id, label: StudentCheckout.text(p["label"]) ?? "", amount: HRScreens.number(p["amount"]) ?? 0, title: StudentCheckout.text(p["title"]), active: StudentCheckout.flag(p["active"]))
            }
            people = StudentCheckout.rows(json["people"]).compactMap { p in
                guard let id = StudentCheckout.id(p["id"]) else { return nil }
                return Coverage(id: id, name: StudentCheckout.text(p["name"]) ?? "", isMe: StudentCheckout.flag(p["me"]), campuses: StudentCheckout.picks(p["campuses"]))
            }
        }
    }

    private static let keeps = [Option("tags", "A tag on each copy"), Option("count", "A count at each campus")]
    private static let used = [Option("Yes"), Option("No")]

    public static func titleForm(_ t: Title?) -> Form {
        let keep = t?.numbered == false ? "count" : "tags"
        let which: JSONValue = t.map { JSONValue.string($0.id) } ?? .null
        var fields: [Field] = [Field("code", "Code", required: true, value: t?.code), Field("name", "Name", required: true, value: t?.name)]
        fields.append(Field("kind", "Kind", .choice([Option("Book"), Option("Material")]), required: true, value: t?.kind ?? "Book"))
        fields.append(Field("keep", "How copies are kept", .choice(keeps), required: true, value: keep))
        if let t { fields.append(Field("used", "In use", .choice(used), required: true, value: t.active ? "Yes" : "No")) }
        return Form(t == nil ? "Add a title" : "Change this title", intro: "One list for the whole district.", fields: fields,
                    steps: { v in
                        [Step(.save_material_title, .object(["p_id": which, "p_code": opt(v, "code"), "p_name": opt(v, "name"), "p_kind": opt(v, "kind"),
                                                             "p_numbered": .bool(answer(v, "keep") == "tags"), "p_active": .bool(answer(v, "used") != "No")]))]
                    })
    }

    public static func copiesForm(_ t: Title, campuses: [Option]) -> Form {
        let more = t.numbered ? Field("tags", "Tags to add, one on each line", .longText, required: true)
            : Field("qty", "How many the campus has", .number, required: true, help: "With the ones checked out.")
        return Form("Copies of \(t.name)", fields: [Field("campus", "Campus", .choice(campuses), required: true), more],
             steps: { v in
                 let typed: [String] = (answer(v, "tags") ?? "").components(separatedBy: CharacterSet(charactersIn: "\n,;"))
                 let tags: [JSONValue] = typed.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { JSONValue.string($0) }
                 let quantity: JSONValue = t.numbered ? .null : whole(v, "qty")
                 let list: JSONValue = t.numbered ? .array(tags) : .null
                 return [Step(.save_material_copies, .object(["p_title": .string(t.id), "p_campus": opt(v, "campus"), "p_qty": quantity, "p_tags": list]))]
             }, done: { reply in
                 let taken = words(reply["taken"])
                 return taken.isEmpty ? "Saved." : "\(int(reply["added"])) added. Already on something else: \(taken.joined(separator: ", "))"
             })
    }

    public static func priceForm(_ p: Price?, titles: [Title]) -> Form {
        let which: JSONValue = p.map { JSONValue.string($0.id) } ?? .null
        let amount: String? = p.map { String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), $0.amount) }
        let only: String? = titles.first(where: { $0.name == p?.title })?.id
        let choices: [Option] = titles.map { Option($0.id, $0.name) }
        var fields: [Field] = [Field("label", "What it is for", required: true, value: p?.label), Field("amount", "Amount", .number, required: true, value: amount)]
        fields.append(Field("title", "Only for one title", .choice(choices), help: "Leave it empty for any item.", value: only))
        if let p { fields.append(Field("used", "In use", .choice(used), required: true, value: p.active ? "Yes" : "No")) }
        return Form(p == nil ? "Add a price" : "Change this price", intro: legalNote, fields: fields,
                    steps: { v in
                        [Step(.save_checkout_price, .object(["p_id": which, "p_label": opt(v, "label"), "p_amount": StudentRecordsScreens.decimal(v, "amount"), "p_title": opt(v, "title"),
                                                             "p_active": .bool(answer(v, "used") != "No")]))]
                    })
    }

    public static func nameCampusForm(_ p: Coverage, campuses: [Option]) -> Form {
        Form("Name a campus for \(p.name)", fields: [Field("campus", "Campus", .choice(campuses), required: true)],
             confirm: "They will see the names of that campus's students on this screen.",
             steps: { v in [Step(.set_checkout_campus, .object(["p_person": .string(p.id), "p_campus": opt(v, "campus"), "p_on": .bool(true)]))] })
    }

    public static func dropCampusForm(_ p: Coverage, _ campus: Option) -> Form {
        Form("Take \(campus.label) away from \(p.name)", submit: "Take away", confirm: "They stop seeing that campus's students on this screen.",
             steps: one(.set_checkout_campus, ["p_person": .string(p.id), "p_campus": .string(campus.value), "p_on": .bool(false)]))
    }
}
