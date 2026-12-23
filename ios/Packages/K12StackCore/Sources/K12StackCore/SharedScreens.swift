import Foundation

// The screens every stack shares (0278): Settings, Bulk import and the Safety and Security setup. Each one reads what
// the website's screen reads and changes things only through the same server functions (set_setting, import_rows,
// the ss_ setup calls), which check the person again on every call.

// MARK: Settings

/// One district setting a stack runs on, with its owner and whether this person may change it.
public struct StackSetting: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case yesNo, number, choice([String]), text, list, amounts([String]), object
    }

    public var key: String
    public var label: String
    public var category: String
    public var value: JSONValue
    public var kind: Kind
    public var min: Double?
    public var max: Double?
    public var basis: String
    public var detail: String
    public var owner: String
    /// Why this person may not change it, in the server's words, or nil when they may.
    public var whyNot: String?

    public var id: String { key }
    public var mayChange: Bool { whyNot == nil }

    public init(key: String, label: String, category: String = "", value: JSONValue, kind: Kind, min: Double? = nil,
                max: Double? = nil, basis: String = "", detail: String = "", owner: String = "", whyNot: String? = nil) {
        self.key = key
        self.label = label
        self.category = category
        self.value = value
        self.kind = kind
        self.min = min
        self.max = max
        self.basis = basis
        self.detail = detail
        self.owner = owner
        self.whyNot = whyNot
    }

    public init?(json: JSONValue) {
        guard let key = json["key"]?.string, !key.isEmpty else { return nil }
        self.key = key
        label = json["label"]?.string ?? key
        category = json["category"]?.string ?? ""
        value = json["value"] ?? .null
        min = json["min"]?.number
        max = json["max"]?.number
        basis = json["basis"]?.string ?? ""
        detail = json["description"]?.string ?? ""
        owner = json["owner"]?.string ?? ""
        whyNot = json["why_not"]?.string
        let options = (json["options"]?.array ?? []).compactMap(\.string)
        kind = Self.kind(type: json["value_type"]?.string ?? "", options: options, value: value)
    }

    /// The same choice of control the website's settings screen makes.
    static func kind(type: String, options: [String], value: JSONValue) -> Kind {
        if type == "boolean" { return .yesNo }
        if let members = value.object, !members.isEmpty, members.values.allSatisfy({ $0.number != nil }) {
            return .amounts(members.keys.sorted())
        }
        if type == "number" { return .number }
        if !options.isEmpty { return .choice(options) }
        if type == "text" || type == "timezone" { return .text }
        if type == "list" { return .list }
        return .object
    }

    /// The value as the person edits it: one line per list item, JSON for an object.
    public var editText: String {
        switch kind {
        case .list: return (value.array ?? []).compactMap(\.string).joined(separator: "\n")
        case .object: return String(decoding: value.data, as: UTF8.self)
        case .yesNo: return value.bool == true ? "true" : "false"
        default: return value.text ?? ""
        }
    }

    /// The value shown in the list.
    public var shown: String {
        switch kind {
        case .yesNo: return value.bool == true ? "Yes" : "No"
        case .list: return (value.array ?? []).compactMap(\.string).joined(separator: ", ")
        case let .amounts(names):
            return names.map { name in "\(name) \(value[name]?.text ?? "")" }.joined(separator: ", ")
        case .object: return String(decoding: value.data, as: UTF8.self)
        default: return value.text ?? ""
        }
    }

    /// What the person typed, as the value set_setting takes, or why it can't be. The server checks it again.
    public func parse(_ text: String, amounts: [String: String] = [:]) -> Result<JSONValue, SettingProblem> {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .yesNo:
            return .success(.bool(raw == "true"))
        case .number:
            guard let n = Double(raw), n.isFinite else { return .failure(SettingProblem("Enter a number.")) }
            if let min, n < min { return .failure(SettingProblem("Enter at least \(Self.plain(min)).")) }
            if let max, n > max { return .failure(SettingProblem("Enter at most \(Self.plain(max)).")) }
            return .success(.number(n))
        case let .choice(options):
            guard options.contains(raw) else { return .failure(SettingProblem("Choose one of the listed values.")) }
            return .success(.string(raw))
        case .text:
            return .success(.string(raw))
        case .list:
            let items = raw.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            guard !items.isEmpty else { return .failure(SettingProblem("A list needs at least one item.")) }
            return .success(.array(items.map { .string($0) }))
        case let .amounts(names):
            var out: [String: JSONValue] = [:]
            for name in names {
                guard let n = Double((amounts[name] ?? "").trimmingCharacters(in: .whitespaces)), n.isFinite, n >= 0 else {
                    return .failure(SettingProblem("Enter an amount for each row."))
                }
                out[name] = .number(n)
            }
            return .success(.object(out))
        case .object:
            guard let parsed = try? JSONValue.parse(Data(raw.utf8)), parsed.object != nil else {
                return .failure(SettingProblem("That isn't valid JSON. Enter an object, such as {\"a\": 1}."))
            }
            return .success(parsed)
        }
    }

    static func plain(_ n: Double) -> String {
        n == n.rounded() ? String(Int(n)) : String(n)
    }
}

public struct SettingProblem: Error, Sendable, Equatable {
    public var message: String
    public init(_ message: String) { self.message = message }
}

/// A stack's settings, by category, or why the person can't see them.
public struct StackSettings: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var settings: [StackSetting]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        settings = (json["settings"]?.array ?? []).compactMap(StackSetting.init(json:))
    }

    public var categories: [String] {
        var seen = Set<String>()
        return settings.map(\.category).filter { seen.insert($0).inserted }
    }

    public static func args(stack: String) -> JSONValue { .object(["p_stack": .string(stack)]) }

    public static func saveArgs(key: String, value: JSONValue) -> JSONValue {
        .object(["p_key": .string(key), "p_value": value])
    }
}

// MARK: Bulk import

/// One kind of sheet a stack can load, with its columns.
public struct ImportKind: Sendable, Equatable, Identifiable {
    public struct Column: Sendable, Equatable, Identifiable {
        public var name: String
        public var required: Bool
        public var type: String
        public var help: String
        public var example: String
        public var id: String { name }
    }

    public var kind: String
    public var title: String
    public var detail: String
    public var who: String
    public var columns: [Column]
    /// Safe to load row by row, so a large file can be sent in parts (0356).
    public var inPieces: Bool
    public var id: String { kind }

    public init?(json: JSONValue) {
        guard let kind = json["kind"]?.string, !kind.isEmpty else { return nil }
        self.kind = kind
        title = json["title"]?.string ?? kind
        detail = json["description"]?.string ?? ""
        who = json["who"]?.string ?? ""
        inPieces = json["in_pieces"]?.bool ?? false
        columns = (json["columns"]?.array ?? []).compactMap { c in
            guard let name = c["name"]?.string else { return nil }
            return Column(name: name, required: c["required"]?.bool ?? false, type: c["type"]?.text ?? "",
                          help: c["help"]?.text ?? "", example: c["example"]?.text ?? "")
        }
    }

    public static func list(_ json: JSONValue) -> (kinds: [ImportKind], reason: String?) {
        if json["allowed"]?.bool == false { return ([], json["reason"]?.string) }
        return ((json["kinds"]?.array ?? []).compactMap(ImportKind.init(json:)), nil)
    }

    /// A CSV with the header and the example row, as the website's "Download CSV template" makes it.
    public var template: String {
        CSV.line(columns.map(\.name)) + "\n" + CSV.line(columns.map(\.example)) + "\n"
    }

    public static func args(stack: String) -> JSONValue { .object(["p_stack": .string(stack)]) }

    public func loadArgs(rows: [[String: String]], commit: Bool, filename: String) -> JSONValue {
        .object([
            "p_kind": .string(kind),
            "p_rows": .array(rows.map { row in .object(row.mapValues { .string($0) }) }),
            "p_commit": .bool(commit),
            "p_filename": .string(filename),
        ])
    }
}

/// A large file (0356): sent in parts, loaded by the server now or tonight. Good rows are kept, and the rows with a
/// problem are listed to fix and send again.
public struct LargeFile: Sendable, Equatable, Identifiable {
    /// More rows than this go as a large file. The server says the same.
    public static let above = 5000
    static let part = 2000

    public var id: String
    public var kind: String
    public var title: String
    public var filename: String
    public var mine: Bool
    public var by: String
    public var total: Int
    public var loaded: Int
    public var problems: Int
    public var left: Int
    public var status: String
    public var why: String
    public var open: Bool

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string else { return nil }
        self.id = id
        kind = json["kind"]?.string ?? ""
        title = json["title"]?.string ?? kind
        filename = json["filename"]?.string ?? ""
        mine = json["mine"]?.bool ?? false
        by = json["by"]?.string ?? ""
        total = Int(json["total"]?.number ?? 0)
        loaded = Int(json["loaded"]?.number ?? 0)
        problems = Int(json["problems"]?.number ?? 0)
        left = max(0, total - loaded - problems - Int(json["skipped"]?.number ?? 0))
        status = json["status"]?.string ?? ""
        why = json["why"]?.string ?? ""
        open = json["open"]?.bool ?? false
    }

    public static func list(_ json: JSONValue) -> [LargeFile] { (json.array ?? []).compactMap(LargeFile.init(json:)) }

    public static func startArgs(kind: String, rows: Int, filename: String, tonight: Bool) -> JSONValue {
        .object(["p_kind": .string(kind), "p_total": .number(Double(rows)), "p_filename": .string(filename), "p_tonight": .bool(tonight)])
    }

    /// The parts to send, each numbered from the file's first row. A part sent twice counts once.
    public static func parts(id: String, rows: [[String: String]]) -> [JSONValue] {
        stride(from: 0, to: rows.count, by: part).map { from in
            .object([
                "p_id": .string(id),
                "p_from": .number(Double(from + 1)),
                "p_rows": .array(rows[from ..< min(from + part, rows.count)].map { row in .object(row.mapValues { .string($0) }) }),
            ])
        }
    }

    /// The rows with a problem as a sheet, with the reason in the last column. Text a spreadsheet would run is quoted.
    public static func problemSheet(_ json: JSONValue) -> String {
        let names = (json["columns"]?.array ?? []).compactMap { $0["name"]?.string }
        let lines = (json["rows"]?.array ?? []).map { row -> String in
            let values = names.map { row["data"]?[$0]?.text ?? "" } + [row["message"]?.text ?? ""]
            return CSV.line(values.map(CSV.safe))
        }
        return ([CSV.line(names + ["problem"])] + lines).joined(separator: "\n") + "\n"
    }
}

/// What import_rows said about a sheet: checked or loaded, and each row's problem.
public struct ImportResult: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public var row: Int
        public var ok: Bool
        public var skipped: Bool
        public var message: String
        public var id: Int { row }
    }

    public var refusal: String?
    public var status: String
    public var rows: Int
    public var errors: Int
    public var results: [Row]

    public init(json: JSONValue) {
        refusal = json["reason"]?.string
        status = json["status"]?.string ?? ""
        rows = Int(json["rows"]?.number ?? 0)
        errors = Int(json["errors"]?.number ?? 0)
        results = (json["results"]?.array ?? []).map { r in
            Row(row: Int(r["row"]?.number ?? 0), ok: r["ok"]?.bool ?? false, skipped: r["skipped"]?.bool ?? false,
                message: r["message"]?.text ?? "")
        }
    }

    public var committed: Bool { status == "Committed" }
    /// Load is offered only after a check with no problems.
    public var mayLoad: Bool { refusal == nil && errors == 0 && !committed }
    public var problems: [Row] { results.filter { !$0.ok } }
}

/// A CSV sheet read the way the website reads one: the first line names the columns, every value is text and
/// trimmed, columns with no name are dropped, and blank lines are skipped.
public enum CSV {
    public enum Problem: Error, Equatable, Sendable {
        case empty
        case noHeader
    }

    public static func rows(_ text: String) throws -> [[String: String]] {
        let table = cells(text)
        guard let header = table.first else { throw Problem.empty }
        let names = header.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard names.contains(where: { !$0.isEmpty }) else { throw Problem.noHeader }
        var out: [[String: String]] = []
        for line in table.dropFirst() {
            var row: [String: String] = [:]
            // "problem" is the reason column of a file sent back to fix (LargeFile.problemSheet)
            for (i, name) in names.enumerated() where !name.isEmpty && name != "problem" {
                var value = i < line.count ? line[i].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                if value.hasPrefix("'"), let next = value.dropFirst().first, "=+-@".contains(next) { value.removeFirst() }
                row[name] = value
            }
            if row.values.contains(where: { !$0.isEmpty }) { out.append(row) }
        }
        if out.isEmpty { throw Problem.empty }
        return out
    }

    /// Cells by line, with quoted values that hold commas, quotes ("") or line breaks.
    static func cells(_ text: String, separator: Character = ",", keepBlank: Bool = false) -> [[String]] {
        var table: [[String]] = []
        var line: [String] = []
        var cell = ""
        var quoted = false
        var chars = Array(text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text)
        chars.append("\n")
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if quoted {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" { cell.append("\""); i += 1 } else { quoted = false }
                } else {
                    cell.append(c)
                }
            } else if c == "\"" {
                quoted = true
            } else if c == separator {
                line.append(cell)
                cell = ""
            } else if c == "\n" || c == "\r" || c == "\r\n" {
                line.append(cell)
                cell = ""
                if keepBlank || line.count > 1 || !(line.first ?? "").isEmpty { table.append(line) }
                line = []
            } else {
                cell.append(c)
            }
            i += 1
        }
        return table
    }

    /// A value a spreadsheet would run as a formula, kept as words.
    static func safe(_ value: String) -> String {
        guard let first = value.first, "=+-@".contains(first), Double(value) == nil else { return value }
        return "'" + value
    }

    static func line(_ values: [String]) -> String {
        values.map { v in
            v.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : v
        }.joined(separator: ",")
    }
}

// MARK: Safety and Security setup

/// The setup screen's three parts, as ss_campuses, ss_counsel and ss_grants return them.
public enum SafetySetup {
    public struct Campus: Sendable, Equatable, Identifiable {
        public var campus: String
        public var name: String
        public var principal: String
        public var inUse: Bool
        public var nearRail: Bool?
        public var pollingPlace: Bool?
        public var fireDrills: Int?
        public var fireAuthority: String
        public var note: String
        public var saved: Bool
        public var id: String { campus }

        public init(json: JSONValue) {
            campus = json["campus"]?.text ?? ""
            name = json["name"]?.string ?? ""
            principal = json["principal"]?.string ?? ""
            inUse = json["in_use"]?.bool ?? true
            nearRail = json["near_rail"]?.bool
            pollingPlace = json["polling_place"]?.bool
            fireDrills = json["fire_drills_per_semester"]?.number.map { Int($0) }
            fireAuthority = json["fire_authority"]?.string ?? ""
            note = json["note"]?.string ?? ""
            saved = json["profile_saved"]?.bool ?? false
        }

        /// The fields ss_save_campus_profile takes, with the website's Yes, No and blank for "not answered".
        public static func fields(inUse: Bool, nearRail: Bool?, pollingPlace: Bool?, fireDrills: String,
                                  fireAuthority: String, note: String) -> JSONValue {
            func yesNo(_ b: Bool?) -> JSONValue { b.map { .string($0 ? "Yes" : "No") } ?? .string("") }
            let drills = fireDrills.trimmingCharacters(in: .whitespaces)
            return .object([
                "in_use": .string(inUse ? "Yes" : "No"),
                "near_rail": yesNo(nearRail),
                "polling_place": yesNo(pollingPlace),
                "fire_drills_per_semester": .string(drills),
                "fire_authority": .string(fireAuthority.trimmingCharacters(in: .whitespacesAndNewlines)),
                "note": .string(note.trimmingCharacters(in: .whitespacesAndNewlines)),
            ])
        }
    }

    public struct Campuses: Sendable, Equatable {
        public var shown: Bool
        public var canSetUp: Bool
        public var campuses: [Campus]
        public var rules: [String]

        public init(json: JSONValue?) {
            guard let json, !json.isNull else {
                shown = false; canSetUp = false; campuses = []; rules = []
                return
            }
            shown = true
            canSetUp = json["can_setup"]?.bool ?? false
            campuses = (json["campuses"]?.array ?? []).map(Campus.init(json:))
            rules = ["rail", "polling", "fire"].compactMap { key in
                guard let rule = json["rules"]?[key], !rule.isNull else { return nil }
                let citation = rule["citation"]?.string ?? ""
                let asks = rule["asks"]?.string ?? ""
                let line = [citation, asks].filter { !$0.isEmpty }.joined(separator: ": ")
                return line.isEmpty ? nil : line
            }
        }
    }

    public struct Question: Sendable, Equatable, Identifiable {
        public var id: String
        public var question: String
        public var meanwhile: String
        public var settings: [String]
        public var confirmed: Bool
    }

    public struct Counsel: Sendable, Equatable {
        public var shown: Bool
        public var note: String
        public var questions: [Question]

        public init(json: JSONValue?) {
            guard let json, !json.isNull else {
                shown = false; note = ""; questions = []
                return
            }
            shown = true
            note = json["note"]?.string ?? ""
            questions = (json["questions"]?.array ?? []).enumerated().map { i, q in
                Question(id: q["id"]?.text ?? String(i + 1), question: q["question"]?.string ?? "",
                         meanwhile: q["default"]?.string ?? "",
                         settings: (q["settings"]?.array ?? []).map { s in
                             let value = s["value"].map { v in v.string ?? String(decoding: v.data, as: UTF8.self) } ?? ""
                             return "\(s["label"]?.string ?? s["key"]?.string ?? ""): \(value)"
                         },
                         confirmed: q["confirmed"]?.bool ?? false)
            }
        }
    }

    public struct Grant: Sendable, Equatable, Identifiable {
        public var id: String
        public var person: String
        public var kind: String
        public var campus: String
        public var reason: String
        public var grantedBy: String
        public var grantedOn: String
        public var endsOn: String
        public var state: String
        public var inForce: Bool { state == "Active" || state == "Ends soon" || state == "In force" }
    }

    public struct Read: Sendable, Equatable, Identifiable {
        public var person: String
        public var what: String
        public var campus: String
        public var at: String
        public var id: String { "\(person)|\(what)|\(at)" }
    }

    public struct Grants: Sendable, Equatable {
        public var shown: Bool
        public var canManage: Bool
        public var grants: [Grant]
        public var reads: [Read]

        public init(json: JSONValue?) {
            guard let json, !json.isNull else {
                shown = false; canManage = false; grants = []; reads = []
                return
            }
            shown = true
            canManage = json["can_manage"]?.bool ?? false
            grants = (json["grants"]?.array ?? []).map { g in
                Grant(id: g["id"]?.text ?? "", person: g["person_name"]?.string ?? "", kind: g["kind"]?.string ?? "",
                      campus: g["campus_name"]?.string ?? "Every campus", reason: g["reason"]?.string ?? "",
                      grantedBy: g["granted_by"]?.string ?? "", grantedOn: g["granted_on"]?.text ?? "",
                      endsOn: g["ends_on"]?.text ?? "", state: g["state"]?.string ?? "Active")
            }
            reads = (json["reads"]?.array ?? []).map { r in
                Read(person: r["person"]?.string ?? "", what: r["what"]?.string ?? "",
                     campus: r["campus_name"]?.string ?? "District", at: r["at"]?.text ?? "")
            }
        }
    }

    /// What a grant may open, as the website lists it.
    public static let grantKinds = ["Threat process log", "Restricted plan annexes", "Reunification roster"]

    public static func grantArgs(person: String, kind: String, campus: String?, reason: String, endsOn: String) -> JSONValue {
        .object([
            "p_person": .string(person),
            "p_kind": .string(kind),
            "p_campus": campus.map { .string($0) } ?? .null,
            "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines)),
            "p_ends_on": .string(endsOn),
        ])
    }
}
