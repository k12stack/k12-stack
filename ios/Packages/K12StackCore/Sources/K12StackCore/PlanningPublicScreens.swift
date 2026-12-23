import Foundation

// The Planning and Funding screens and the Public Information screens on the phone (0300): Planning's Overview,
// Plans, Funding, Progress, Reviews, Committees, What the law asks, Compliance, Grants, Evidence, Requirement library
// and Priorities, and Public Information's Overview, Requests, Discovery, Review, Release (0371), Department work,
// Legal and Connectors. Each is rebuilt natively, with the same steps the website offers each person.
//
// Two server functions answer every screen (planning_app_screen and pir_app_screen). Each applies the website's menu
// rule first, reads the website's own function for the screen, and lays the answer out in one shape, read here into
// one model: tiles, sections of records with their facts and lines, and the steps the person may take. A step names
// the website's own function, the arguments it always sends, and its form; the phone fills in the form and calls that
// function by name. The phone can call only the functions it knows (ServerCall): a step naming any other is left off.
// Every function checks again who may.
//
// Public Information's dates (the Texas Public Information Act's business-day clocks) come counted by the server, the
// same dates the website shows. Requestors' names and contact details, and the records under review, are shown only
// on these screens: nothing here goes to Siri, Spotlight, a widget or a notification. A connector's secret never comes
// to the phone; the screen says it is entered on the website by the System Architect.

public enum PlanningPublicScreens {
    /// The screens, by their website menu name (stacks/manifest.js), in the website's menu order.
    public static let planning: [String] = [
        "Overview", "Plans", "Funding", "Progress", "Reviews", "Committees", "What the law asks", "Compliance", "Grants",
        "Evidence", "Requirement library", "Priorities",
    ]
    public static let publicInformation: [String] = [
        "Overview", "Requests", "Discovery", "Review", "Release", "Department work", "Legal", "Connectors",
    ]

    /// The server function that reads one of a stack's screens.
    public static func reader(_ stack: String) -> ServerCall? {
        switch stack {
        case "planning_funding": return .planning_app_screen
        case "public_information": return .pir_app_screen
        default: return nil
        }
    }

    /// The arguments for the reader: the screen and what it opens (a plan, a request, a tab).
    public static func readArgs(screen: String, args: [String: JSONValue]) -> JSONValue {
        .object(["p_screen": .string(screen), "p_args": .object(args)])
    }

    /// A color the website uses for a state: good, needs attention, or a problem.
    public enum Tone: String, Sendable, Equatable {
        case ok, warn, bad, none

        init(_ json: JSONValue?) { self = Tone(rawValue: json?.string ?? "") ?? .none }
    }

    public struct Tile: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var detail: String?
        public var tone: Tone
        public var id: String { label }

        public init(label: String, value: String, detail: String? = nil, tone: Tone = .none) {
            self.label = label
            self.value = value
            self.detail = detail
            self.tone = tone
        }
    }

    public struct Fact: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }

        public init(label: String, value: String) {
            self.label = label
            self.value = value
        }
    }

    public struct Line: Sendable, Equatable, Identifiable {
        public var index: Int
        public var title: String
        public var detail: String?
        public var value: String?
        public var id: Int { index }

        public init(index: Int, title: String, detail: String? = nil, value: String? = nil) {
            self.index = index
            self.title = title
            self.detail = detail
            self.value = value
        }
    }

    /// Another screen to open, with its arguments: one of the same stack's, or the other half of a record that two stacks
    /// share (a grant and its award).
    public struct Open: Sendable, Equatable, Hashable {
        public var screen: String
        public var args: [String: JSONValue]
        /// The stack, when it is not the one the person is in, and what its link says.
        public var stack: String?
        public var label: String?

        public init(screen: String, args: [String: JSONValue], stack: String? = nil, label: String? = nil) {
            self.screen = screen
            self.args = args
            self.stack = stack
            self.label = label
        }

        init?(_ json: JSONValue?) {
            guard let screen = PlanningPublicScreens.text(json?["screen"]) else { return nil }
            self.init(screen: screen, args: json?["args"]?.object ?? [:], stack: PlanningPublicScreens.text(json?["stack"]),
                      label: PlanningPublicScreens.text(json?["label"]))
        }
    }

    /// A step that makes a paper to print or share: the server function that writes it.
    public struct PaperCall: Sendable, Equatable {
        public var call: ServerCall
        public var args: [String: JSONValue]

        public init(call: ServerCall, args: [String: JSONValue]) {
            self.call = call
            self.args = args
        }

        init?(_ json: JSONValue?) {
            guard let call = json?["call"]?.string.flatMap(ServerCall.init(rawValue:)) else { return nil }
            self.init(call: call, args: json?["args"]?.object ?? [:])
        }
    }

    /// One choice of a field: the value it sends and the words it shows.
    public struct Option: Sendable, Equatable, Identifiable {
        public var index: Int
        public var value: JSONValue
        public var label: String
        public var id: Int { index }

        public init(index: Int, value: JSONValue, label: String) {
            self.index = index
            self.value = value
            self.label = label
        }
    }

    /// One field of a step's form.
    public struct Field: Sendable, Equatable, Identifiable {
        public enum Kind: String, Sendable, Equatable {
            /// A line of words, several lines, a number, a day, a time, a day and time.
            case text, long, number, date, time, datetime
            /// One of the choices, several of them, or yes or no.
            case select, multi, toggle
            /// Words one to a line, sent as a list (mailboxes).
            case list
            /// A file to store first; its fingerprint is sent.
            case file
        }

        /// What an empty field sends: the website's own way for its place (nothing for an argument, empty words in a
        /// form's list of fields), or always nothing, empty words, or no key at all.
        public enum Blank: String, Sendable, Equatable { case standard, null, empty, omit }

        /// Where the value goes in the arguments: "p_note", or "p_fields.title". Empty for a choice that merges.
        public var key: String
        public var label: String
        public var kind: Kind
        public var required: Bool
        /// The value it starts with.
        public var value: JSONValue
        public var options: [Option]
        public var help: String?
        /// The chosen option is a set of arguments, merged into the call (a plan for the district or for a campus).
        public var merge: Bool
        public var blank: Blank
        public var id: String { key.isEmpty ? "merge:" + label : key }

        public init(key: String, label: String, kind: Kind = .text, required: Bool = false, value: JSONValue = .null,
                    options: [Option] = [], help: String? = nil, merge: Bool = false, blank: Blank = .standard) {
            self.key = key
            self.label = label
            self.kind = kind
            self.required = required
            self.value = value
            self.options = options
            self.help = help
            self.merge = merge
            self.blank = blank
        }

        init?(json: JSONValue) {
            guard let label = PlanningPublicScreens.text(json["label"]) else { return nil }
            let kind = Kind(rawValue: json["kind"]?.string ?? "text") ?? .text
            let options = (json["options"]?.array ?? []).enumerated().compactMap { index, o -> Option? in
                guard let label = PlanningPublicScreens.text(o["label"]) else { return nil }
                return Option(index: index, value: o["value"] ?? .null, label: label)
            }
            self.init(key: json["key"]?.string ?? "", label: label, kind: kind, required: json["required"]?.bool ?? false,
                      value: json["value"] ?? .null, options: options, help: PlanningPublicScreens.text(json["help"]),
                      merge: json["merge"]?.bool ?? false, blank: Blank(rawValue: json["blank"]?.string ?? "") ?? .standard)
        }

        /// What this field sends for the value given, or nil when it sends no key.
        public func sent(_ value: JSONValue) -> JSONValue? {
            switch kind {
            case .toggle:
                return .bool(value.bool ?? false)
            case .multi:
                return .array(value.array ?? [])
            case .list:
                if let list = value.array { return .array(list) }
                let lines = (value.string ?? "").split(whereSeparator: { $0 == "\n" || $0 == "," || $0 == ";" })
                    .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                return .array(lines.map { .string($0) })
            case .select:
                // A choice sends its own value, nothing included, as the website's choice does.
                return value
            case .number:
                if let n = value.number { return .number(n) }
                if let typed = value.string?.trimmingCharacters(in: .whitespaces), !typed.isEmpty,
                   let n = Double(typed.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: "")) {
                    return .number(n)
                }
                return empty
            case .file:
                return value.object == nil ? empty : value
            case .text, .long, .date, .time, .datetime:
                return value.isBlank ? empty : value
            }
        }

        /// What an empty field sends.
        var empty: JSONValue? {
            switch blank {
            case .null: return .null
            case .empty: return .string("")
            case .omit: return nil
            case .standard: return key.contains(".") ? .string("") : .null
            }
        }

        /// Whether a required field still needs filling in.
        public func isMissing(_ value: JSONValue) -> Bool {
            guard required else { return false }
            switch kind {
            case .toggle: return value.bool != true
            case .multi: return (value.array ?? []).isEmpty
            case .list: return (sent(value)?.array ?? []).isEmpty
            case .select: return value.isBlank
            case .number: return sent(value)?.number == nil
            case .file: return value.object == nil
            default: return value.isBlank
            }
        }
    }

    /// One of the district's services a step also asks: first (falling back to the step's own function when it
    /// does not answer), after the step (with the id the step gave), or alone.
    public struct Service: Sendable, Equatable {
        public var function: EdgeFunction
        public var body: [String: JSONValue]
        public var first: Bool
        public var after: Bool
        public var idKey: String?

        public init(function: EdgeFunction, body: [String: JSONValue] = [:], first: Bool = false, after: Bool = false, idKey: String? = nil) {
            self.function = function
            self.body = body
            self.first = first
            self.after = after
            self.idKey = idKey
        }

        init?(_ json: JSONValue?) {
            guard let json, let name = json["name"]?.string, let function = EdgeFunction(rawValue: name) else { return nil }
            self.init(function: function, body: json["body"]?.object ?? [:], first: json["first"]?.bool ?? false,
                      after: json["after"]?.bool ?? false, idKey: json["id_key"]?.string)
        }

        /// The body for the service, with the id the step's own function answered when the service runs after it.
        public func body(after reply: JSONValue?) -> JSONValue {
            var out = body
            if let idKey, let id = reply?["id"]?.string { out[idKey] = .string(id) }
            return .object(out)
        }
    }

    /// After a step that makes something new, the screen that opens it.
    public struct Opens: Sendable, Equatable {
        public var screen: String
        public var key: String
        public var from: String

        public func open(_ reply: JSONValue) -> Open? {
            guard let id = reply[from]?.string ?? reply[from]?.text, !id.isEmpty else { return nil }
            return Open(screen: screen, args: [key: .string(id)])
        }
    }

    /// One step the person may take, as the website offers it.
    public struct Action: Sendable, Equatable, Identifiable {
        public enum Style: String, Sendable, Equatable { case primary, destructive, plain }

        public var id: String
        public var label: String
        public var call: ServerCall?
        public var args: [String: JSONValue]
        public var fields: [Field]
        public var help: String?
        public var done: String?
        public var confirm: String?
        public var style: Style
        public var group: String?
        /// A step that only opens another screen.
        public var open: Open?
        public var opens: Opens?
        public var service: Service?
        /// A step that makes a paper to print or share.
        public var paper: PaperCall?

        public init(id: String, label: String, call: ServerCall?, args: [String: JSONValue] = [:], fields: [Field] = [],
                    help: String? = nil, done: String? = nil, confirm: String? = nil, style: Style = .plain, group: String? = nil,
                    open: Open? = nil, opens: Opens? = nil, service: Service? = nil, paper: PaperCall? = nil) {
            self.id = id
            self.label = label
            self.call = call
            self.args = args
            self.fields = fields
            self.help = help
            self.done = done
            self.confirm = confirm
            self.style = style
            self.group = group
            self.open = open
            self.opens = opens
            self.service = service
            self.paper = paper
        }

        /// A step the phone can take: it names a function or a service the phone may call, or opens a screen. Any
        /// other is left off.
        init?(json: JSONValue) {
            guard let id = PlanningPublicScreens.text(json["id"]), let label = PlanningPublicScreens.text(json["label"]) else { return nil }
            let named = json["call"]?.string
            let call = named.flatMap(ServerCall.init(rawValue:))
            let service = Service(json["service"])
            let open = Open(json["open"])
            if named != nil && call == nil { return nil }
            let paper = PaperCall(json["paper"])
            if call == nil && service == nil && open == nil && paper == nil { return nil }
            if json["service"] != nil && !(json["service"]?.isNull ?? true) && service == nil && call == nil { return nil }
            var opens: Opens?
            if let o = json["opens"], let screen = o["screen"]?.string, let key = o["key"]?.string {
                opens = Opens(screen: screen, key: key, from: o["from"]?.string ?? "id")
            }
            self.init(id: id, label: label, call: call, args: json["args"]?.object ?? [:],
                      fields: (json["fields"]?.array ?? []).compactMap(Field.init(json:)),
                      help: PlanningPublicScreens.text(json["help"]), done: PlanningPublicScreens.text(json["done"]),
                      confirm: PlanningPublicScreens.text(json["confirm"]), style: Style(rawValue: json["style"]?.string ?? "") ?? .plain,
                      group: PlanningPublicScreens.text(json["group"]), open: open, opens: opens, service: service, paper: paper)
        }

        /// Only opens another screen.
        public var isLink: Bool { call == nil && service == nil && open != nil }

        /// Whether a file has to be stored before the step.
        public var fileField: Field? { fields.first { $0.kind == .file } }

        /// The values the form starts with, by field.
        public var startingValues: [String: JSONValue] {
            Dictionary(fields.map { ($0.id, $0.value) }, uniquingKeysWith: { first, _ in first })
        }

        /// What still has to be filled in, in plain words, or nil when the step can go.
        public func problem(_ values: [String: JSONValue]) -> String? {
            for field in fields where field.isMissing(values[field.id] ?? field.value) {
                switch field.kind {
                case .toggle: return "Turn on “\(field.label)” to go on."
                case .file: return "Choose a file first."
                case .select: return "Choose \(field.label.lowercased())."
                default: return "Fill in “\(field.label)”."
                }
            }
            return nil
        }

        /// The arguments for the step's function: what it always sends, then each field at its place.
        public func arguments(_ values: [String: JSONValue]) -> JSONValue {
            var out = args
            for field in fields {
                let value = values[field.id] ?? field.value
                if field.merge {
                    for (k, v) in value.object ?? [:] { out[k] = v }
                    continue
                }
                guard !field.key.isEmpty, let sent = field.sent(value) else { continue }
                PlanningPublicScreens.put(sent, at: field.key.split(separator: ".").map(String.init), into: &out)
            }
            return .object(out)
        }
    }

    /// A file of a set of records to release (0371): read the original, read exactly what goes out, mark what to take
    /// out of it, or add a record's PDF to the set (then the id is the found item's, or "new").
    public struct FileLink: Sendable, Equatable, Identifiable {
        public enum Kind: String, Sendable, Equatable { case original, released, mark, add }

        public var file: String
        public var which: Kind
        public var label: String
        public var request: String?
        public var id: String { which.rawValue + ":" + file }

        public init(file: String, which: Kind, label: String, request: String? = nil) {
            self.file = file
            self.which = which
            self.label = label
            self.request = request
        }

        init?(_ json: JSONValue) {
            guard let file = PlanningPublicScreens.text(json["id"]), let which = Kind(rawValue: json["which"]?.string ?? ""),
                  let label = PlanningPublicScreens.text(json["label"]) else { return nil }
            self.init(file: file, which: which, label: label, request: PlanningPublicScreens.text(json["request"]))
        }
    }

    /// One record's row.
    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var detail: String?
        public var value: String?
        public var status: String?
        public var tone: Tone
        public var badge: String?
        /// The record's own long words (a request as it arrived), shown in full.
        public var text: String?
        /// "yyyy-MM-dd" when the record is due, for its colored edge.
        public var due: String?
        public var facts: [Fact]
        public var lines: [Line]
        public var open: Open?
        public var actions: [Action]
        /// The files the person may read.
        public var files: [FileLink]

        public init(id: String, title: String, detail: String? = nil, value: String? = nil, status: String? = nil, tone: Tone = .none,
                    badge: String? = nil, text: String? = nil, due: String? = nil, facts: [Fact] = [], lines: [Line] = [],
                    open: Open? = nil, actions: [Action] = [], files: [FileLink] = []) {
            self.id = id
            self.title = title
            self.detail = detail
            self.value = value
            self.status = status
            self.tone = tone
            self.badge = badge
            self.text = text
            self.due = due
            self.facts = facts
            self.lines = lines
            self.open = open
            self.actions = actions
            self.files = files
        }

        /// Whether opening the record shows anything more than its row.
        public var hasMore: Bool { !facts.isEmpty || !lines.isEmpty || !actions.isEmpty || !files.isEmpty || text != nil }
    }

    public struct Section: Sendable, Equatable, Identifiable {
        public var index: Int
        public var title: String
        public var footer: String?
        public var empty: String
        public var rows: [Row]
        public var id: Int { index }

        public init(index: Int, title: String, footer: String? = nil, empty: String = "Nothing here.", rows: [Row] = []) {
            self.index = index
            self.title = title
            self.footer = footer
            self.empty = empty
            self.rows = rows
        }
    }

    /// Tabs over a list (Open, Closed, All), and the argument each sets.
    public struct Choices: Sendable, Equatable {
        public var key: String
        public var value: String
        public var options: [Option]
    }

    /// A search over a list, and the argument it sets.
    public struct Search: Sendable, Equatable {
        public var key: String
        public var value: String
        public var prompt: String
    }

    /// One screen's answer.
    public struct Screen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var title: String?
        public var intro: String?
        public var note: String?
        public var tiles: [Tile]
        public var sections: [Section]
        public var actions: [Action]
        public var choices: Choices?
        public var search: Search?
        /// People's names and details are on it: hidden from screenshots of the app switcher.
        public var sensitive: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = PlanningPublicScreens.text(json["reason"])
            title = PlanningPublicScreens.text(json["title"])
            intro = PlanningPublicScreens.text(json["intro"])
            note = PlanningPublicScreens.text(json["note"])
            sensitive = json["sensitive"]?.bool ?? false
            tiles = (json["tiles"]?.array ?? []).compactMap { t in
                guard let label = PlanningPublicScreens.text(t["label"]), let value = PlanningPublicScreens.text(t["value"]) else { return nil }
                return Tile(label: label, value: value, detail: PlanningPublicScreens.text(t["detail"]), tone: Tone(t["tone"]))
            }
            sections = (json["sections"]?.array ?? []).filter { !$0.isNull }.enumerated().map { index, s in
                Section(index: index, title: PlanningPublicScreens.text(s["title"]) ?? "",
                        footer: PlanningPublicScreens.text(s["footer"]),
                        empty: PlanningPublicScreens.text(s["empty"]) ?? "Nothing here.",
                        rows: (s["rows"]?.array ?? []).compactMap(PlanningPublicScreens.row))
            }
            actions = (json["actions"]?.array ?? []).compactMap(Action.init(json:))
            if let c = json["choices"], let key = c["key"]?.string {
                let options = (c["options"]?.array ?? []).enumerated().compactMap { index, o -> Option? in
                    guard let label = PlanningPublicScreens.text(o["label"]) else { return nil }
                    return Option(index: index, value: o["value"] ?? .null, label: label)
                }
                choices = Choices(key: key, value: c["value"]?.string ?? "", options: options)
            }
            if let s = json["search"], let key = s["key"]?.string {
                search = Search(key: key, value: s["value"]?.string ?? "", prompt: PlanningPublicScreens.text(s["prompt"]) ?? "Search")
            }
        }

        /// The steps grouped as the screen offers them: each group's name (nil for steps on their own) and its steps.
        public var groupedActions: [(group: String?, actions: [Action])] { PlanningPublicScreens.grouped(actions) }

        /// The other screens this one leads to (Discovery, the request).
        public var links: [Action] { actions.filter(\.isLink) }
    }

    // MARK: Reading the server's answers

    static func text(_ json: JSONValue?) -> String? {
        let t = (json?.string ?? json?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    static func row(_ json: JSONValue) -> Row? {
        guard let id = text(json["id"]), let title = text(json["title"]) else { return nil }
        let facts: [Fact] = (json["facts"]?.array ?? []).compactMap { pair in
            guard let items = pair.array, items.count == 2, let label = text(items[0]), let value = text(items[1]) else { return nil }
            return Fact(label: label, value: plain(value))
        }
        let lines: [Line] = (json["lines"]?.array ?? []).enumerated().compactMap { index, line in
            guard let title = text(line["title"]) else { return nil }
            return Line(index: index, title: plain(title), detail: text(line["detail"]).map(plain), value: text(line["value"]))
        }
        return Row(id: id, title: plain(title), detail: text(json["detail"]).map(plain), value: text(json["value"]),
                   status: text(json["status"]), tone: Tone(json["tone"]), badge: text(json["badge"]),
                   text: json["text"]?.string.flatMap { $0.isEmpty ? nil : $0 }, due: text(json["due"]).map { String($0.prefix(10)) },
                   facts: facts, lines: lines, open: Open(json["open"]),
                   actions: (json["actions"]?.array ?? []).compactMap(Action.init(json:)),
                   files: (json["files"]?.array ?? []).compactMap { FileLink($0) })
    }

    /// Steps that take something, grouped in the order they come: a group's steps together under its name, a step
    /// with no group on its own. Steps that only open another screen are left out.
    public static func grouped(_ actions: [Action]) -> [(group: String?, actions: [Action])] {
        var out: [(group: String?, actions: [Action])] = []
        for action in actions where !action.isLink {
            if let group = action.group, let i = out.firstIndex(where: { $0.group == group }) {
                out[i].actions.append(action)
            } else {
                out.append((group: action.group, actions: [action]))
            }
        }
        return out
    }

    /// A name as the website shows it, without the demo marker.
    public static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }

    /// Puts a value at a path of keys, making the objects on the way.
    static func put(_ value: JSONValue, at path: [String], into object: inout [String: JSONValue]) {
        guard let first = path.first else { return }
        if path.count == 1 {
            object[first] = value
            return
        }
        var inner = object[first]?.object ?? [:]
        put(value, at: Array(path.dropFirst()), into: &inner)
        object[first] = .object(inner)
    }

    /// What to say when a step is done: the step's own words, or what the server answered.
    public static func said(_ action: Action, reply: JSONValue?) -> String {
        if let warning = text(reply?["warning"]) { return warning }
        if let done = action.done { return done }
        if let detail = text(reply?["detail"]) { return detail }
        return "Done."
    }
}
