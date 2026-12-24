import Foundation

// The Business and Finance screens on the phone, to read (0297): the website's Overview, Budget, Next year's budget,
// Chart of accounts, Requisitions, Purchase orders, Contracts, Contract review (0311), Procurements, Vendors, Inventory, Cards and travel,
// Payments by year, General ledger, Financial statements, Year end, Receipts, Receivables, Activity funds, Investments,
// Grants, Capital assets, Leases, Debt, Working papers, Board report, Bank accounts, Bank reconciliation, Old checks (0370), Switching
// over, Reports, and Bank and tax files (0610). Thomas, Dec 21: "View only on phone". Every finance step stays on the website, where the district keeps its
// tighter security for money; each screen and each record says where its next step happens and who has it.
//
// One server function answers every screen (business_app_screen), as the signed-in person, through the same row
// security the website's screen reads with, so the phone never shows a record the website would not. Every answer has
// the same shape, read here into one model: an intro, the screen's next-step line, a few tiles, and sections of records,
// each with its facts and its own lines. A record that waits on the person's own Face ID approval (a requisition, or a
// mileage or expense report as supervisor) carries the id of that to-do in Waiting on you instead of a website step.
//
// No bank account or routing number, card number or tax id comes to the phone: the server never reads them. Names of
// people and vendors do, so nothing here goes to Siri, Spotlight, a widget or a notification. This file only reads the
// server's answers.

public enum BusinessScreens {
    /// The screens, by their website menu name (stacks/manifest.js), in the website's menu order.
    public static let screens: [String] = [
        "Overview", "Budget", "Next year's budget", "Chart of accounts", "Requisitions", "Purchase orders", "Contracts",
        "Contract review", "Procurements", "Vendors", "Inventory", "Cards and travel", "Payments by year", "General ledger",
        "Financial statements", "Year end", "Receipts", "Receivables", "Activity funds", "Investments", "Grants",
        "Capital assets", "Leases", "Debt", "Working papers", "Board report", "Bank accounts", "Bank reconciliation",
        "Old checks", "Switching over", "Reports", "Bank and tax files",
    ]

    /// Said at the foot of every screen.
    public static let viewOnly = "To read on the phone. Business and Finance's steps are taken on the K12 Stack website, where the district keeps its tighter security for money."

    /// Said beside a record whose next step is the person's own approval with Face ID.
    public static let approveInWaiting = "Open it in Waiting on you"

    /// The arguments for business_app_screen: the screen, a saved report opened from Reports, and what to look for. A long
    /// list sends 200 records; the search looks through all of them on the district's server.
    public static func args(_ screen: String, report: String? = nil, search: String = "") -> JSONValue {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let q = report.map { words.isEmpty ? "report:\($0)" : "report:\($0) \(words)" } ?? words
        return .object(q.isEmpty ? ["p_screen": .string(screen)] : ["p_screen": .string(screen), "p_q": .string(q)])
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

    /// One labeled fact of a record, such as its vendor or amount.
    public struct Fact: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }

        public init(label: String, value: String) {
            self.label = label
            self.value = value
        }
    }

    /// One of a record's own lines: a change order, an expense, a payment due.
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

    public struct Row: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var detail: String?
        public var value: String?
        public var status: String?
        public var tone: Tone
        /// Where the next step happens and who has it.
        public var next: String?
        /// The record's to-do in Waiting on you, when its next step is the person's own Face ID approval.
        public var todo: String?
        public var facts: [Fact]
        public var lines: [Line]
        /// The other half of this record in another stack: an award's grant record in Planning and Funding.
        public var open: PlanningPublicScreens.Open?
        /// The order to receive, count or send back from, when this record is one (0379).
        public var receive: String?
        /// The saved report this record opens (0610).
        public var report: String?

        public init(id: String, title: String, detail: String? = nil, value: String? = nil, status: String? = nil, tone: Tone = .none,
                    next: String? = nil, todo: String? = nil, facts: [Fact] = [], lines: [Line] = [], open: PlanningPublicScreens.Open? = nil, receive: String? = nil, report: String? = nil) {
            self.id = id
            self.title = title
            self.detail = detail
            self.value = value
            self.status = status
            self.tone = tone
            self.next = next
            self.todo = todo
            self.facts = facts
            self.lines = lines
            self.open = open
            self.receive = receive
            self.report = report
        }

        /// True when the next step is the person's own, in Waiting on you.
        public var waitsOnMe: Bool { todo != nil }

        /// Whether opening the record shows anything more than its row.
        public var hasMore: Bool { !facts.isEmpty || !lines.isEmpty || next != nil }
    }

    public struct Section: Sendable, Equatable, Identifiable {
        public var index: Int
        public var title: String
        public var footer: String?
        public var empty: String
        public var rows: [Row]
        /// False for a list that stays on the screen, such as a report about pay.
        public var shares: Bool
        public var id: Int { index }

        public init(index: Int, title: String, footer: String? = nil, empty: String = "Nothing here.", rows: [Row] = [], shares: Bool = true) {
            self.index = index
            self.title = title
            self.footer = footer
            self.empty = empty
            self.rows = rows
            self.shares = shares
        }
    }

    /// One screen's answer from business_app_screen.
    public struct Screen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var screen: String
        public var intro: String?
        public var next: String?
        public var tiles: [Tile]
        public var sections: [Section]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = BusinessScreens.text(json["reason"])
            screen = BusinessScreens.text(json["screen"]) ?? ""
            intro = BusinessScreens.text(json["intro"])
            next = BusinessScreens.text(json["next"])
            tiles = (json["tiles"]?.array ?? []).compactMap { t in
                guard let label = BusinessScreens.text(t["label"]), let value = BusinessScreens.text(t["value"]) else { return nil }
                return Tile(label: label, value: value, detail: BusinessScreens.text(t["detail"]), tone: Tone(t["tone"]))
            }
            sections = (json["sections"]?.array ?? []).enumerated().map { index, s in
                Section(index: index, title: BusinessScreens.text(s["title"]) ?? "",
                        footer: BusinessScreens.text(s["footer"]),
                        empty: BusinessScreens.text(s["empty"]) ?? "Nothing here.",
                        rows: (s["rows"]?.array ?? []).compactMap(BusinessScreens.row), shares: s["share"]?.bool ?? true)
            }
        }

        /// Records that wait on the person, across the screen, for the top of the screen.
        public var waitingOnMe: [Row] { sections.flatMap(\.rows).filter(\.waitsOnMe) }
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
                   status: text(json["status"]), tone: Tone(json["tone"]), next: text(json["next"]), todo: text(json["todo"]),
                   facts: facts, lines: lines, open: PlanningPublicScreens.Open(json["open"]), receive: text(json["receive"]), report: text(json["report"]))
    }

    /// A name as the website shows it, without the demo marker.
    public static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }
}
