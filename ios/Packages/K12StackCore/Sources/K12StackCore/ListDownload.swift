import Foundation

// Sharing a list as a spreadsheet file (0368), as the website's Download button does. The file is made on the phone from
// the rows already on the screen, so it can hold nothing the person can't see. The server is asked first
// (log_list_download): it says no to lists of students and restricted fields, and writes who, which list and how many rows
// to the audit log. No yes, no file.

public enum ListDownload {
    /// The screens whose lists may be shared; anywhere else no button is drawn. The same as app/download.js and the server's
    /// own list (app/tests/download.test.mjs checks all three).
    public static let offeredScreens: [String: [String]] = [
        "core": ["Org chart", "Job titles", "Approval paths", "Stacks"],
        "work_orders": ["Overview", "Work orders", "Assets and PM", "Parts", "Inspections", "Cleanliness", "Campus health"],
        "facility_rentals": ["Overview", "Venues", "Blackouts", "Organizations"],
        "projects": ["Overview", "Projects", "Funding", "Change orders", "Pay applications", "RFIs and submittals", "Board report"],
        "energy": ["Command center", "Accounts and meters", "Bills", "Budget and forecast", "Equipment"],
        "business_office": ["Overview", "Budget", "Chart of accounts", "Requisitions", "Purchase orders", "Contracts", "Procurements", "Vendors", "Inventory", "Accounts payable", "Payment runs", "Payments by year", "Journal", "General ledger", "Financial statements", "Year end", "Capital assets", "Old checks", "Leases", "Debt", "Investments", "Grants", "Working papers", "Board report", "Contract review"],
        "technology": ["Equipment", "Replacement plan", "Supplies", "Purchasing"],
        "planning_funding": ["Overview", "Priorities", "Plans", "Funding", "Progress", "Reviews", "Grants", "Compliance", "Requirement library", "What the law asks"],
        "governance": ["Calendar", "Meetings", "Agendas", "Directives", "Policies", "Policy audit", "Law changes", "Training"],
        "hr": ["Positions", "Jobs", "Calendars", "Credentials"],
        "transportation": ["Fleet", "State reports", "What the rules ask"],
        "safety": ["Calendar", "Drills", "Equipment", "What the rules ask"],
    ]

    public static func offered(stack: String, screen: String) -> Bool {
        offeredScreens[stack]?.contains(screen) ?? false
    }

    /// A list ready to share: its columns and its rows, in the order they show.
    public struct Table: Sendable, Equatable {
        public var columns: [String]
        public var rows: [[String]]

        public init(columns: [String], rows: [[String]]) {
            self.columns = columns
            self.rows = rows
        }

        public var csv: String { ListDownload.csv(columns: columns, rows: rows) }
    }

    /// One record of a list as the phone shows it.
    public struct Record: Sendable, Equatable {
        public var title: String
        public var detail: String?
        public var value: String?
        public var status: String?
        public var facts: [[String]]

        public init(title: String, detail: String? = nil, value: String? = nil, status: String? = nil, facts: [[String]] = []) {
            self.title = title
            self.detail = detail
            self.value = value
            self.status = status
            self.facts = facts
        }
    }

    /// The records of one section as a table: the row's own words, then a column for each labeled fact. A column that would
    /// be empty for every record is left out.
    public static func table(_ records: [Record]) -> Table {
        var labels: [String] = []
        for record in records {
            for fact in record.facts where fact.count == 2 && !labels.contains(fact[0]) { labels.append(fact[0]) }
        }
        var columns: [(name: String, cells: [String])] = [
            ("Name", records.map(\.title)),
            ("Details", records.map { $0.detail ?? "" }),
            ("Amount", records.map { $0.value ?? "" }),
            ("Status", records.map { $0.status ?? "" }),
        ]
        for label in labels {
            let name = columns.contains { $0.name == label } ? "\(label), detail" : label
            columns.append((name, records.map { record in record.facts.first { $0.count == 2 && $0[0] == label }?[1] ?? "" }))
        }
        let kept = columns.filter { column in column.cells.contains { !$0.isEmpty } }
        return Table(columns: kept.map(\.name), rows: records.indices.map { i in kept.map { $0.cells[i] } })
    }

    /// The question to the server before a file is made.
    public static func args(stack: String, screen: String, table: Table) -> JSONValue {
        .object(["p_stack": .string(stack), "p_screen": .string(screen), "p_columns": .array(table.columns.map { .string($0) }),
                 "p_rows": .number(Double(table.rows.count)), "p_from": .string("phone")])
    }

    /// "vendors-2026-12-23.csv"
    public static func fileName(screen: String, day: String) -> String {
        let words = screen.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        return "\(words.joined(separator: "-"))-\(day).csv"
    }

    /// A cell a spreadsheet would run as a formula gets an apostrophe in front. A plain number, negative or not, stays one.
    /// The website writes the same file (app/csv.js).
    public static func safeCell(_ text: String) -> String {
        let clean = text.replacingOccurrences(of: "\0", with: "")
        if isPlainNumber(clean) { return clean }
        guard let start = clean.unicodeScalars.first else { return clean }
        if start == "\t" || start == "\r" || start == "\n" { return "'" + clean }
        let first = clean.unicodeScalars.first { !CharacterSet.whitespacesAndNewlines.contains($0) && $0 != "\u{FEFF}" }
        let risky: Set<Unicode.Scalar> = ["=", "+", "-", "@", "\u{FF1D}", "\u{FF0B}", "\u{FF0D}", "\u{FF20}"]
        if let first, risky.contains(first) { return "'" + clean }
        return clean
    }

    static func isPlainNumber(_ text: String) -> Bool {
        let body = text.hasPrefix("-") ? String(text.dropFirst()) : text
        let parts = body.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || parts.count == 2 else { return false }
        return parts.allSatisfy { part in !part.isEmpty && part.allSatisfy { $0.isASCII && $0.isNumber } }
    }

    public static func csv(columns: [String], rows: [[String]]) -> String {
        let lines = ([columns] + rows).map { row in
            row.map { "\"" + safeCell($0).replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ",")
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }
}

/// One search over Finance's register, Technology's devices and network gear, and Maintenance's equipment (asset_find,
/// 0369). To read: ties and mismatches are settled on the website. Who a device is assigned to never comes with it.
public struct AssetSearch: Sendable, Equatable {
    public struct Entry: Sendable, Equatable, Identifiable {
        public var list: String
        public var tag: String
        public var name: String
        public var detail: String
        public var id: String { list + "|" + tag }
    }

    public struct Thing: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var entries: [Entry]
    }

    public static let pageSize = 50

    public var allowed: Bool
    public var reason: String?
    public var total: Int
    public var things: [Thing]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        total = Int(json["total"]?.number ?? 0)
        things = (json["rows"]?.array ?? []).compactMap { row in
            guard let id = row["thing"]?.string else { return nil }
            let entries: [Entry] = (row["lists"]?.array ?? []).compactMap { e in
                guard let list = e["list"]?.string else { return nil }
                let serial = e["serial"]?.string.map { "serial \($0)" }
                let detail = [e["place"]?.string, serial, e["status"]?.string].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
                return Entry(list: list, tag: e["tag"]?.string ?? "No tag", name: BusinessScreens.plain(e["name"]?.string ?? ""), detail: BusinessScreens.plain(detail))
            }
            guard let first = entries.first else { return nil }
            return Thing(id: id, name: first.name, entries: entries)
        }
    }

    public static func args(_ words: String, page: Int) -> JSONValue {
        let clean = words.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_q": clean.isEmpty ? .null : .string(clean), "p_limit": .number(Double(pageSize)), "p_offset": .number(Double(max(0, page) * pageSize))])
    }
}

/// Full copies of the district's records and the reporting copy (0368), to read under Backups. Asking, approving,
/// downloading and turning the reporting copy on stay on the website, with a fresh code.
public struct CopiesOverview: Sendable, Equatable {
    public struct Copy: Sendable, Equatable, Identifiable {
        public var id: String
        public var state: String
        public var askedBy: String
        public var receiver: String
        public var reason: String
        public var tables: Int
        public var rows: Int
        public var waitsOnMe: Bool
    }

    public static let websiteOnly = "Asking for a full copy, approving it, downloading it and turning the reporting copy on happen on the K12 Stack website, with a fresh code."

    public var allowed: Bool
    public var copies: [Copy]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        copies = (json["copies"]?.array ?? []).compactMap { c in
            guard let id = c["id"]?.string else { return nil }
            return Copy(id: id, state: c["state"]?.string ?? "", askedBy: BusinessScreens.plain(c["requested_by"]?.string ?? ""), receiver: BusinessScreens.plain(c["receiver"]?.string ?? ""),
                        reason: BusinessScreens.plain(c["reason"]?.string ?? ""), tables: c["contents"]?.array?.count ?? 0, rows: Int(c["rows"]?.number ?? 0), waitsOnMe: c["can_decide"]?.bool ?? false)
        }
    }

    /// "On" or "Off", from reporting_copy_overview. Nil when the person may not see it.
    public static func reporting(_ json: JSONValue) -> String? {
        guard json["allowed"]?.bool == true else { return nil }
        return json["on"]?.bool == true ? "On" : "Off"
    }
}
