import Foundation

// Scan or send any document (0310, 0311). The phone reads the words off the page; the district's own server says what
// it looks like, why, and what the person can do with it; the person confirms the kind and every field. Nothing is
// saved, sent or received on recognition alone, and the file goes to the district only when the person confirms a step.
//
// The words of a document are data. They fill in forms and are compared with patterns on the district's server; no AI
// reads them, and nothing on the page is ever followed as an instruction.

/// The words read off a document, made ready to send to the district's server.
public enum DocumentText {
    /// The most the server reads of one document.
    public static let most = 400_000

    /// The words with anything that could be a tax id, a card number or a bank account covered, the same patterns the
    /// server covers before it stores a contract's words (_contract_words, 0311). The numbers never leave the phone as text.
    public static func masked(_ text: String) -> String {
        var out = String(text.prefix(most))
        for (from, to) in [("\u{2018}", "'"), ("\u{2019}", "'"), ("\u{201C}", "\""), ("\u{201D}", "\""), ("\u{2013}", "-"), ("\u{2014}", "-"), ("\u{00A0}", " ")] {
            out = out.replacingOccurrences(of: from, with: to)
        }
        let covered: [(String, String)] = [
            (#"(?<![0-9])[0-9]{3}-[0-9]{2}-[0-9]{4}(?![0-9])"#, "(covered)"),
            (#"(?<![0-9-])[0-9]{2}-[0-9]{7}(?![0-9])"#, "(covered)"),
            (#"(?<![0-9])([0-9]{4}[ -]?){3}[0-9]{1,4}(?![0-9])"#, "(covered)"),
            (#"((routing|account|aba)\s*(no\.?|number|num\.?|#)?\s*:?\s*)[0-9-]{6,17}(?![0-9])"#, "$1(covered)"),
        ]
        for (pattern, template) in covered {
            out = out.replacingOccurrences(of: pattern, with: template, options: [.regularExpression, .caseInsensitive])
        }
        return out
    }
}

// MARK: Recognition

/// What a document looks like and what the person can do with it (recognize_document, 0310).
public struct RecognizedDocument: Sendable, Equatable, Hashable {
    public struct Kind: Sendable, Equatable, Hashable, Identifiable {
        public let id: String
        public let name: String
    }

    /// One thing the person can do: the question, what answering yes does, and the button's words.
    public struct Action: Sendable, Equatable, Hashable, Identifiable {
        public let id: String
        public let ask: String
        public let label: String
        public let does: String
        public let primary: Bool
        /// The purchase order the page names, when the action uses one.
        public let po: String?
        /// The person's own card statement and the charge on it, for a receipt paid with a district card.
        public let statement: String?
        public let line: Int?
        /// What a vendor's paper is: insurance, conflict_disclosure or interested_parties.
        public let item: String?

        public init(id: String, ask: String, label: String, does: String, primary: Bool = false, po: String? = nil,
                    statement: String? = nil, line: Int? = nil, item: String? = nil) {
            self.id = id
            self.ask = ask
            self.label = label
            self.does = does
            self.primary = primary
            self.po = po
            self.statement = statement
            self.line = line
            self.item = item
        }

        init?(json: JSONValue) {
            guard let id = json["id"]?.string else { return nil }
            self.init(id: id, ask: json["ask"]?.string ?? "", label: json["label"]?.string ?? "Continue", does: json["does"]?.string ?? "",
                      primary: json["primary"]?.bool ?? false, po: json["po"]?.string, statement: json["statement"]?.string,
                      line: json["line"]?.number.map { Int($0) }, item: json["item"]?.string)
        }

        /// A W-9 or a letter about bank details: K12 Stack says what to do and never takes the file.
        public var neverSent: Bool { id == "none" }

        /// Whether this version of the phone app has the screen for it.
        public var known: Bool {
            ["invoice", "card", "file", "reimburse", "delivery", "requisition", "contract", "pay_app", "vendor_file", "none", "utility_bill", "attach"].contains(id)
        }
    }

    public let allowed: Bool
    public let reason: String?
    public let kind: String
    public let name: String
    /// "sure", "likely", "unsure", or "chosen" when the person said what it is.
    public let sure: String
    public let say: String
    public let why: [String]
    /// Said when this exact file is already filed.
    public let seen: String?
    public let kinds: [Kind]
    /// What to offer, the recommended one first.
    public let actions: [Action]
    public let fields: [String: JSONValue]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        kind = json["kind"]?.string ?? "other"
        name = json["name"]?.string ?? ""
        sure = json["sure"]?.string ?? "unsure"
        say = json["say"]?.string ?? ""
        why = (json["why"]?.array ?? []).compactMap(\.string)
        seen = json["seen"]?.string
        kinds = (json["kinds"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string else { return nil }
            return Kind(id: id, name: item["name"]?.string ?? id)
        }
        let all = (json["actions"]?.array ?? []).compactMap(Action.init(json:)).filter(\.known)
        actions = all.filter(\.primary) + all.filter { !$0.primary }
        fields = json["fields"]?.object ?? [:]
    }

    /// The text is covered here, so no caller can forget to.
    public static func args(text: String, name: String?, sha256: String?, kind: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_text": .string(DocumentText.masked(text))]
        if let name, !name.isEmpty { args["p_name"] = .string(DocumentText.masked(name)) }
        if let sha256 { args["p_sha256"] = .string(sha256) }
        if let kind { args["p_kind"] = .string(kind) }
        return .object(args)
    }

    /// A field read off the page, as words.
    public func field(_ key: String) -> String? {
        guard let value = fields[key], !value.isBlank else { return nil }
        return value.text
    }

    /// An amount read off the page, as the person would type it: "36.24".
    public func amount(_ key: String) -> String? {
        guard let value = fields[key], value.number != nil else { return nil }
        return "\(Cents.decimal(value))"
    }
}

/// A name and its key, for a list to choose from.
public struct KeyedName: Sendable, Equatable, Hashable, Identifiable {
    public let key: String
    public let name: String
    public var id: String { key }

    public init(key: String, name: String) {
        self.key = key
        self.name = name
    }

    static func list(_ json: JSONValue?) -> [KeyedName] {
        (json?.array ?? []).compactMap { item in
            guard let key = item["key"]?.string else { return nil }
            return KeyedName(key: key, name: item["name"]?.string ?? key)
        }
    }
}

enum FormText {
    static func put(_ args: inout [String: JSONValue], _ key: String, _ value: String?) {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return }
        args[key] = .string(value)
    }
}

// MARK: A receipt

/// What the person needs to turn a receipt into an expense report line (receipt_form, submit_receipt).
public struct ReceiptForm: Sendable, Equatable {
    public struct Report: Sendable, Equatable, Identifiable {
        public let id: String
        public let account: String
        public let total: Decimal
    }

    public let allowed: Bool
    public let reason: String?
    public let accounts: [KeyedName]
    public let kinds: [String]
    /// The person's own reports that are still open, so a second receipt can join one.
    public let reports: [Report]
    /// A line for the same amount on the same day is already on one of the person's reports.
    public let duplicate: String?
    public let tax: String?
    public let next: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        accounts = KeyedName.list(json["accounts"])
        kinds = (json["kinds"]?.array ?? []).compactMap(\.string)
        reports = (json["reports"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string else { return nil }
            return Report(id: id, account: item["account"]?.string ?? "", total: Cents.decimal(item["total"]))
        }
        duplicate = json["duplicate"]?.string
        tax = json["tax"]?.string
        next = json["next"]?.string ?? ""
    }

    public static func args(amount: Decimal?, tax: Decimal?, date: String?) -> JSONValue {
        var facts: [String: JSONValue] = [:]
        if let amount { facts["amount"] = Cents.json(amount) }
        if let tax { facts["tax"] = Cents.json(tax) }
        FormText.put(&facts, "date", date)
        return .object(["p_facts": .object(facts)])
    }

    /// `report` adds the receipt to an open report; nil starts one on `account`. `send` sends the report for approval;
    /// false keeps it as a draft. `duplicateOK` is the person's own answer that this is a different receipt.
    /// `replaceOK` is their answer that this corrects the line the same receipt is already on.
    public static func submitArgs(merchant: String, date: String, amount: Decimal, tax: Decimal?, kind: String, purpose: String,
                                  account: String?, report: String?, duplicateOK: Bool, replaceOK: Bool = false, send: Bool, document: UploadedDocument?) -> JSONValue {
        var facts: [String: JSONValue] = ["amount": Cents.json(amount), "date": .string(date), "kind": .string(kind),
                                          "duplicate_ok": .bool(duplicateOK), "send": .bool(send)]
        if replaceOK { facts["replace_ok"] = .bool(true) }
        FormText.put(&facts, "merchant", merchant)
        FormText.put(&facts, "purpose", purpose)
        if let tax, tax > 0 { facts["tax"] = Cents.json(tax) }
        if let report { facts["report"] = .string(report) } else { FormText.put(&facts, "account_key", account) }
        return .object(["p_facts": .object(facts), "p_doc": document?.json ?? .null])
    }

    public static func cardArgs(statement: String, line: Int, document: UploadedDocument?) -> JSONValue {
        .object(["p_statement": .string(statement), "p_line": .number(Double(line)), "p_doc": document?.json ?? .null])
    }
}

// MARK: A delivery

/// An order to receive against a packing slip, and what the slip says came (delivery_form, record_delivery).
public struct DeliveryForm: Sendable, Equatable {
    public struct Order: Sendable, Equatable, Identifiable {
        public let id: String
        public let vendor: String
        public let amount: Decimal
        public let what: String?
        /// Why this person can't receive it.
        public let stop: String?
    }

    /// A line of the order. `slip` is how many the packing slip says were shipped, when it could be read.
    public struct Line: Sendable, Equatable, Identifiable {
        public let id: Int
        public let item: String
        public let name: String
        public let location: String?
        public let ordered: Decimal
        public let left: Decimal
        public let slip: Decimal?
    }

    /// A stocked item the slip names that the order does not carry line by line.
    public struct Stock: Sendable, Equatable, Identifiable {
        public let item: String
        public let name: String
        public let locationKey: String
        public let location: String
        public let onHand: Decimal
        public let slip: Decimal?
        /// Whether this person may add to stock outside an order.
        public let may: Bool
        public var id: String { item + "|" + locationKey }
    }

    public let allowed: Bool
    public let reason: String?
    public let po: String?
    public let vendor: String?
    public let amount: Decimal?
    public let stop: String?
    public let orders: [Order]
    public let lines: [Line]
    public let stock: [Stock]
    /// The slip names an order the person can't see.
    public let notFound: String?
    /// The district saves a count over what was ordered and marks it, instead of refusing it (0379).
    public let extraAllowed: Bool
    public let next: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        po = json["po"]?.string
        vendor = json["vendor"]?.string
        amount = json["amount"]?.number == nil ? nil : Cents.decimal(json["amount"])
        stop = json["stop"]?.string
        orders = (json["orders"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string else { return nil }
            return Order(id: id, vendor: item["vendor"]?.string ?? "", amount: Cents.decimal(item["amount"]), what: item["what"]?.string, stop: item["stop"]?.string)
        }
        lines = (json["lines"]?.array ?? []).compactMap { item in
            guard let id = item["line"]?.number else { return nil }
            return Line(id: Int(id), item: item["item"]?.string ?? "", name: item["name"]?.string ?? "", location: item["location"]?.string,
                        ordered: Cents.decimal(item["ordered"]), left: Cents.decimal(item["left"]), slip: Quantity.read(item["slip"]))
        }
        stock = (json["stock"]?.array ?? []).compactMap { item in
            guard let key = item["item"]?.string, let place = item["location_key"]?.string else { return nil }
            return Stock(item: key, name: item["name"]?.string ?? key, locationKey: place, location: item["location"]?.string ?? place,
                         onHand: Cents.decimal(item["on_hand"]), slip: Quantity.read(item["slip"]), may: item["may"]?.bool ?? false)
        }
        notFound = json["not_found"]?.string
        extraAllowed = json["extra_ok"]?.bool ?? false
        next = json["next"]?.string ?? ""
    }

    public static func args(text: String?, po: String?) -> JSONValue {
        var args: [String: JSONValue] = [:]
        if let text, !text.isEmpty { args["p_text"] = .string(DocumentText.masked(text)) }
        FormText.put(&args, "p_po", po)
        return .object(args)
    }

    /// What the form opens with: the slip's own count where it was read, never more than is left. The person counts the box.
    public func startingCounts() -> [String: String] {
        var counts: [String: String] = [:]
        for line in lines { counts["line:\(line.id)"] = line.slip.map { Quantity.text(extraAllowed ? $0 : min($0, line.left)) } ?? "" }
        for item in stock where item.may { counts["stock:\(item.id)"] = "" }
        return counts
    }

    /// Lines counted past what is left on the order. The server stops them too.
    public func over(_ counts: [String: String]) -> [Line] {
        extraAllowed ? [] : lines.filter { (Quantity.parse(counts["line:\($0.id)"] ?? "") ?? 0) > $0.left }
    }

    /// Whether anything was counted at all.
    public func counted(_ counts: [String: String]) -> Bool {
        counts.values.contains { (Quantity.parse($0) ?? 0) > 0 }
    }

    /// The counts as record_delivery takes them. Counts go as text, so "40" arrives as 40 and nothing is rounded on the way.
    public func lineArgs(_ counts: [String: String]) -> JSONValue {
        var out: [JSONValue] = []
        for line in lines {
            guard let count = Quantity.parse(counts["line:\(line.id)"] ?? ""), count > 0 else { continue }
            out.append(.object(["line": .number(Double(line.id)), "qty": .string(Quantity.text(count))]))
        }
        for item in stock where item.may {
            guard let count = Quantity.parse(counts["stock:\(item.id)"] ?? ""), count > 0 else { continue }
            out.append(.object(["item": .string(item.item), "location": .string(item.locationKey), "qty": .string(Quantity.text(count))]))
        }
        return .array(out)
    }

    /// `allHere` is the person's answer that everything came, for an order with no lines to count.
    public static func recordArgs(po: String?, lines: JSONValue, note: String, allHere: Bool, document: UploadedDocument?) -> JSONValue {
        var args: [String: JSONValue] = ["p_po": po.map(JSONValue.string) ?? .null, "p_lines": lines, "p_all_here": .bool(allHere)]
        if let document { args["p_doc"] = document.json }
        FormText.put(&args, "p_note", note)
        return .object(args)
    }
}

/// A count of things: "40", or "2.5" for something sold by the foot or the pound.
public enum Quantity {
    static func read(_ json: JSONValue?) -> Decimal? { json?.number == nil ? nil : Cents.decimal(json) }

    public static func text(_ value: Decimal) -> String { "\(value)" }

    public static func parse(_ typed: String) -> Decimal? {
        let cleaned = typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "")
        guard cleaned.range(of: #"^\d{1,9}(\.\d{1,2})?$"#, options: .regularExpression) != nil else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }
}

// MARK: A vendor's paper, and keeping a document

/// The district's vendors, with those the page seems to be about first (vendor_matches, file_vendor_paper, 0310).
public struct VendorMatches: Sendable, Equatable {
    public let allowed: Bool
    public let reason: String?
    public let fits: [KeyedName]
    public let vendors: [KeyedName]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        fits = KeyedName.list(json["fits"])
        vendors = KeyedName.list(json["vendors"])
    }

    public static func args(_ text: String) -> JSONValue { .object(["p_text": .string(DocumentText.masked(text))]) }

    public static func fileArgs(vendor: String, item: String, expires: String?, document: UploadedDocument?) -> JSONValue {
        .object(["p_vendor_key": .string(vendor), "p_item": .string(item), "p_expires": expires.map(JSONValue.string) ?? .null,
                 "p_doc": document?.json ?? .null])
    }

    /// What the paper is called on the form.
    public static func itemName(_ item: String) -> String {
        switch item {
        case "insurance": return "Insurance certificate"
        case "conflict_disclosure": return "Conflict of interest questionnaire"
        case "interested_parties": return "Certificate of interested parties"
        default: return "Vendor document"
        }
    }
}

public enum KeptDocument {
    public static func args(document: UploadedDocument?, kind: String, title: String, po: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_doc": document?.json ?? .null, "p_kind": .string(kind),
                                         "p_title": .string(title.trimmingCharacters(in: .whitespacesAndNewlines))]
        FormText.put(&args, "p_po", po)
        return .object(args)
    }
}

// MARK: A contract

/// How much of the file could be read, so the review says which pages nobody checked.
public struct DocumentPages: Sendable, Equatable, Hashable {
    public var count: Int
    public var unread: Int
    public var tracked: Int
    public var comments: Int

    public init(count: Int = 1, unread: Int = 0, tracked: Int = 0, comments: Int = 0) {
        self.count = count
        self.unread = unread
        self.tracked = tracked
        self.comments = comments
    }

    public var json: JSONValue {
        .object(["count": .number(Double(count)), "unread": .number(Double(unread)), "tracked": .number(Double(tracked)), "comments": .number(Double(comments))])
    }
}

/// What the person confirms before a contract goes to review (contract_review_form, submit_contract_review, 0311).
public struct ContractForm: Sendable, Equatable {
    /// A contract the district already has, for a renewal or a change.
    public struct Existing: Sendable, Equatable, Identifiable, Hashable {
        public let key: String
        public let name: String
        public let vendor: String
        public var id: String { key }
    }

    /// The person's answers. The form opens with what the server read off the page.
    public struct Facts: Sendable, Equatable {
        public var title = ""
        public var vendor: String?
        public var type: String?
        public var amount = ""
        public var starts: String?
        public var ends: String?
        public var method: String?
        public var vendorKind = "Not sure"
        public var employees = "Not sure"
        public var federal = "Not sure"
        public var students = "Not sure"
        public var boardAction = ""
        public var contract: String?

        public init() {}

        init(json: JSONValue?) {
            title = json?["title"]?.string ?? ""
            vendor = json?["vendor"]?.string
            type = json?["type"]?.string
            if let value = json?["amount"], value.number != nil { amount = "\(Cents.decimal(value))" }
            starts = json?["starts"]?.string
            ends = json?["ends"]?.string
            method = json?["method"]?.string
            vendorKind = json?["vendor_kind"]?.string ?? "Not sure"
            employees = json?["employees"]?.string ?? "Not sure"
            federal = json?["federal"]?.string ?? "Not sure"
            students = json?["students"]?.string ?? "Not sure"
            boardAction = json?["board_action"]?.string ?? ""
            contract = json?["contract"]?.string
        }

        /// What still has to be filled in, in plain words. Nil when it can be sent.
        public var missing: String? {
            if title.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 { return "Give the contract a name people will recognize." }
            if vendor == nil { return "Choose the vendor. If it is not on the list, Purchasing adds it first." }
            if type == nil { return "Choose what kind of contract it is." }
            if Money.parse(amount) == nil { return "Enter the most this contract can cost. If it costs nothing, enter 0." }
            if method == nil { return "Say how the vendor was chosen. If that has not happened, choose Not chosen yet." }
            return nil
        }

        public func json(starts: String, ends: String) -> JSONValue {
            var facts: [String: JSONValue] = ["starts": .string(starts), "ends": .string(ends), "vendor_kind": .string(vendorKind),
                                              "employees": .string(employees), "federal": .string(federal), "students": .string(students)]
            FormText.put(&facts, "title", title)
            FormText.put(&facts, "vendor", vendor)
            FormText.put(&facts, "type", type)
            FormText.put(&facts, "method", method)
            FormText.put(&facts, "board_action", boardAction)
            FormText.put(&facts, "contract", contract)
            if let amount = Money.parse(amount) { facts["amount"] = Cents.json(amount) }
            return .object(facts)
        }
    }

    public static let answers = ["Yes", "No", "Not sure"]

    public let allowed: Bool
    public let reason: String?
    public let types: [String]
    public let methods: [String]
    public let vendorKinds: [String]
    public let vendors: [KeyedName]
    public let contracts: [Existing]
    /// The district sends contracts of this much or more to its board.
    public let boardAt: Decimal?
    public let guess: Facts
    public let next: String
    public let about: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        types = (json["types"]?.array ?? []).compactMap(\.string)
        methods = (json["methods"]?.array ?? []).compactMap(\.string)
        vendorKinds = (json["vendor_kinds"]?.array ?? []).compactMap(\.string)
        vendors = KeyedName.list(json["vendors"])
        contracts = (json["contracts"]?.array ?? []).compactMap { item in
            guard let key = item["key"]?.string else { return nil }
            return Existing(key: key, name: item["name"]?.string ?? key, vendor: item["vendor"]?.string ?? "")
        }
        boardAt = json["board_at"]?.number == nil ? nil : Cents.decimal(json["board_at"])
        guess = Facts(json: json["guess"])
        next = json["next"]?.string ?? ""
        about = json["about"]?.string ?? ""
    }

    /// `replacing` is a contract in review or sent back that this copy takes the place of.
    public static func args(text: String, name: String?, replacing: String?) -> JSONValue {
        var args: [String: JSONValue] = ["p_text": .string(DocumentText.masked(text))]
        if let name, !name.isEmpty { args["p_name"] = .string(DocumentText.masked(name)) }
        FormText.put(&args, "p_id", replacing)
        return .object(args)
    }

    public static func submitArgs(facts: JSONValue, text: String, pages: DocumentPages, replacing: String?, document: UploadedDocument?) -> JSONValue {
        var args: [String: JSONValue] = ["p_facts": facts, "p_doc": document?.json ?? .null, "p_text": .string(DocumentText.masked(text)), "p_pages": pages.json]
        FormText.put(&args, "p_id", replacing)
        return .object(args)
    }
}

// MARK: A contract in review, to read

/// One contract in review (contract_review, 0311): every check with what it found, its source, and the answer a person
/// gave. To read on the phone. Purchasing answers and clears on the website.
public struct ContractReview: Sendable, Equatable {
    public struct Finding: Sendable, Equatable, Identifiable {
        public let id: String
        public let area: String
        public let name: String
        /// Found, None found, Missing, Problem, A person decides, Does not apply, Not confirmed.
        public let state: String
        public let says: String
        /// The contract's own words near the match.
        public let found: String?
        public let fix: String?
        public let cite: String?
        public let source: URL?
        public let readOn: String?
        public let forCounsel: Bool
        public let note: String?
        public let answer: String?
        public let answerNote: String?
        public let answerBy: String?
        /// Still waits on an answer.
        public let open: Bool
    }

    public struct Area: Sendable, Equatable, Identifiable {
        public let name: String
        public let findings: [Finding]
        public var id: String { name }
    }

    public let allowed: Bool
    public let reason: String?
    public let id: String
    public let title: String
    public let vendor: String
    public let status: String
    public let version: Int
    public let amount: Decimal?
    public let type: String?
    public let sentBy: String?
    public let mine: Bool
    public let decidedBy: String?
    public let note: String?
    public let open: Int
    public let findings: [Finding]
    /// This person may send a new copy.
    public let mayReplace: Bool
    public let whyNot: String?
    public let about: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        title = BusinessScreens.plain(json["title"]?.string ?? "")
        vendor = BusinessScreens.plain(json["vendor"]?.string ?? "")
        status = json["status"]?.string ?? ""
        version = Int(json["version"]?.number ?? 1)
        amount = json["facts"]?["amount"]?.number == nil ? nil : Cents.decimal(json["facts"]?["amount"])
        type = json["facts"]?["type"]?.string
        sentBy = json["sent_by"]?.string.map(BusinessScreens.plain)
        mine = json["mine"]?.bool ?? false
        decidedBy = json["decided_by"]?.string.map(BusinessScreens.plain)
        note = json["note"]?.string
        open = Int(json["open"]?.number ?? 0)
        findings = (json["findings"]?.array ?? []).compactMap(ContractReview.finding)
        mayReplace = json["may"]?["replace"]?.bool ?? false
        whyNot = json["why_not"]?.string
        about = json["about"]?.string ?? ""
    }

    private static func finding(_ json: JSONValue) -> Finding? {
        guard let id = json["id"]?.string, let name = json["name"]?.string else { return nil }
        let link = json["source"]?.string.flatMap { URL(string: $0) }
        return Finding(id: id, area: json["area"]?.string ?? "", name: name, state: json["state"]?.string ?? "", says: json["says"]?.string ?? "",
                       found: json["found"]?.string, fix: json["fix"]?.string, cite: json["cite"]?.string, source: officialPage(link),
                       readOn: json["read_on"]?.string, forCounsel: json["counsel"]?.bool ?? false, note: json["note"]?.string,
                       answer: json["answer"]?.string, answerNote: json["answer_note"]?.string,
                       answerBy: json["answer_by"]?.string.map(BusinessScreens.plain), open: json["open"]?.bool ?? false)
    }

    /// Only the state's and the federal government's own pages are ever linked.
    static func officialPage(_ url: URL?) -> URL? {
        guard let url, url.scheme == "https", let host = url.host(), ["statutes.capitol.texas.gov", "www.ecfr.gov"].contains(host) else { return nil }
        return url
    }

    /// What still waits on somebody, first.
    public var waiting: [Finding] { findings.filter(\.open) }

    /// The rest by area, in the review's own order, without the rules that do not reach this contract.
    public var areas: [Area] {
        var order: [String] = []
        var groups: [String: [Finding]] = [:]
        for finding in findings where !finding.open && finding.state != "Does not apply" {
            if groups[finding.area] == nil { order.append(finding.area) }
            groups[finding.area, default: []].append(finding)
        }
        return order.map { Area(name: $0, findings: groups[$0] ?? []) }
    }

    public var doNotApply: [Finding] { findings.filter { $0.state == "Does not apply" } }

    public static func args(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    /// "Contract:CR-1" (to review) or "ContractFix:CR-1" (sent back to whoever sent it in).
    public static func step(fromKey key: String) -> (id: String, fix: Bool)? {
        let parts = key.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, parts[1].hasPrefix("CR-"), parts[0] == "Contract" || parts[0] == "ContractFix" else { return nil }
        return (parts[1], parts[0] == "ContractFix")
    }
}
