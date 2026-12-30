import Foundation

// Payroll on the phone (Payroll 0272): the website's Payroll, Pay runs and Payroll setup screens, to read. Payroll is
// Business and Finance, and Thomas keeps its steps on the website ("Once it hits business and finance it's got to be
// on the site so I can have better security parameters"), so the phone shows where each run stands and who has it
// next, and says the step itself is taken on the website. The server decides who sees any of it (payroll_staff()).

/// "2026-12-31" as "Dec 31, 2026". Anything else is returned as it came.
public enum PlainDay {
    public static func words(_ iso: String?) -> String {
        guard let iso, iso.count >= 10 else { return iso ?? "" }
        let parts = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return iso }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(months[parts[1] - 1]) \(parts[2]), \(parts[0])"
    }
}

/// What the phone says wherever a Business and Finance step would be taken.
public enum OnTheWebsite {
    public static let payroll = "Payroll's steps are taken on the website, where the district keeps its tighter security for Business and Finance."
    public static let stateReport = "A state report is filed in the State's own system, so it stays on the website. The worksheet is there, and you mark it filed when it's in."

    public static let businessAndFinance = "This step is Business and Finance's, so it's taken on the website, where the district keeps its tighter security for money."

    public static let contractReview = "Purchasing answers the checks and clears a contract on the website. Read every check here first."

    /// Why a to-do the phone shows is finished on the website, when the district keeps that step there on purpose.
    /// Thomas, Dec 19: "Once it hits business and finance it's got to be on the site so I can have better security
    /// parameters." A department approving a requisition is not one: it is decided on the phone with Face ID.
    public static func reason(for source: String, key: String = "") -> String? {
        switch source {
        case "payroll.runs", "payroll.adjustments": return payroll
        case "transportation.reports": return stateReport
        case "finance.payment_release", "finance.invoice_inbox": return businessAndFinance
        case "procurement.contract_review": return contractReview
        case "finance.needs_me":
            return key.hasPrefix("Approve a requisition:") ? nil : businessAndFinance
        case Signatures.ToDo.source:
            // A paper that moves money is signed on the website (0299); any other is signed on the phone.
            return key.hasPrefix("website:") ? Signatures.ToDo.website : nil
        case Signatures.ToDo.websiteSource:
            // Business and Finance's, Payroll's and a state report's own papers, signed on the website (0299).
            if key.hasPrefix("payroll_cutover:") { return payroll }
            if key.hasPrefix("state_report:") { return Signatures.ToDo.stateReport }
            return businessAndFinance
        default: return nil
        }
    }
}

/// One pay run as the Payroll screen lists it: its step and who is on first.
public struct PayRunRow: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var group: String
    public var payDate: String
    public var status: String
    public var gross: String
    public var net: String
    public var people: Int
    public var step: String
    public var who: String
    public var mine: Bool
    public var blocking: Int

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string else { return nil }
        self.id = id
        group = json["group"]?.string ?? ""
        payDate = json["pay_date"]?.string ?? ""
        status = json["status"]?.string ?? ""
        gross = json["gross"]?.string ?? ""
        net = json["net"]?.string ?? ""
        people = Int(json["people"]?.number ?? 0)
        step = json["next"]?["step"]?.string ?? ""
        who = json["next"]?["who"]?.string ?? ""
        mine = json["next"]?["mine"]?.bool ?? false
        blocking = Int(json["next"]?["blocking"]?.number ?? 0)
    }

    public var isOpen: Bool { ["Draft", "Submitted", "Approved"].contains(status) }

    /// "Dec 31, 2026 · 16 people · Net $45,777.45"
    public var detail: String {
        [PlainDay.words(payDate), "\(people) \(people == 1 ? "person" : "people")", net.isEmpty ? "" : "Net \(net)"]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// A one-time amount added to or taken from a person's next check.
public struct PayAdjustment: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var person: String
    public var amount: String
    public var note: String
    public var status: String
    public var enteredBy: String
    public var approvedBy: String?
    public var paidRun: String?
    public var mayApprove: Bool

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string else { return nil }
        self.id = id
        person = json["person"]?.string ?? ""
        amount = json["amount"]?.string ?? ""
        note = json["note"]?.string ?? ""
        status = json["status"]?.string ?? ""
        enteredBy = json["entered_by"]?.string ?? ""
        approvedBy = json["approved_by"]?.string
        paidRun = json["paid_run"]?.string
        mayApprove = json["may_approve"]?.bool ?? false
    }
}

/// One paycheck a released run issued.
public struct Paycheck: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var run: String
    public var person: String
    public var payDate: String
    public var number: String
    public var net: String
    public var status: String
    public var voidReason: String?
    public var reissuedAs: String?

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string else { return nil }
        self.id = id
        run = json["run"]?.string ?? ""
        person = json["person"]?.string ?? ""
        payDate = json["pay_date"]?.string ?? ""
        number = json["number"]?.text ?? ""
        net = json["net"]?.string ?? ""
        status = json["status"]?.string ?? ""
        voidReason = json["void_reason"]?.string
        reissuedAs = json["reissued_as"]?.string
    }
}

/// Where a tax or TRS rate comes from.
public struct RateSource: Sendable, Equatable, Identifiable, Hashable {
    public var kind: String
    public var covers: String
    public var published: Bool
    public var publisher: String
    public var document: String
    public var checked: String
    public var id: String { "\(kind)|\(covers)" }

    public static let kinds = ["order_limit": "Limits on withholding orders", "levy_exempt": "What a tax levy leaves",
                               "federal_withholding": "Federal income tax withholding", "fica": "Social Security and Medicare",
                               "additional_medicare": "Additional Medicare", "medicare_coverage": "Medicare for staff hired before April 1986",
                               "trs": "TRS contributions", "state_income_tax": "Texas state income tax"]

    public init?(json: JSONValue) {
        guard let kind = json["kind"]?.string else { return nil }
        self.kind = kind
        covers = json["covers"]?.text ?? ""
        published = json["status"]?.string == "published"
        publisher = json["publisher"]?.string ?? ""
        document = json["document"]?.string ?? ""
        checked = json["checked"]?.string ?? ""
    }

    public var name: String { "\(Self.kinds[kind] ?? kind), \(covers)" }
}

/// The Payroll screen (payroll_app).
public struct PayrollHome: Sendable, Equatable {
    public struct Ready: Sendable, Equatable, Identifiable {
        public var text: String
        public var ok: Bool
        public var id: String { text }
    }

    public var allowed: Bool
    public var reason: String?
    public var peoplePaid: Int
    public var notInAGroup: Int
    public var openRuns: Int
    public var blocking: Int
    public var demo: Bool
    /// "Before money moves": each thing the district must have in place, and whether it is.
    public var ready: [Ready]
    public var runs: [PayRunRow]
    public var adjustments: [PayAdjustment]
    public var paychecks: [Paycheck]
    public var rates: [RateSource]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        let o = json["overview"]
        peoplePaid = Int(o?["people"]?.number ?? 0)
        notInAGroup = Int(o?["no_group"]?.number ?? 0)
        openRuns = Int(o?["runs_open"]?.number ?? 0)
        blocking = Int(o?["blocking"]?.number ?? 0)
        demo = o?["demo"]?.bool ?? false
        let cutover = o?["cutover"]?["signed_at"]?.string != nil
        let release = o?["release_enabled"]?.bool ?? false
        ready = [
            Ready(text: "Federal withholding, Social Security and Medicare for this year (IRS Publications 15-T and 15)", ok: o?["tax_loaded"]?.bool ?? false),
            Ready(text: "TRS rates for this school year (TRS of Texas)", ok: o?["trs_loaded"]?.bool ?? false),
            Ready(text: "Whether the district takes part in Social Security (a CFO setting)", ok: (o?["social_security"]?.string ?? "unknown") != "unknown"),
            Ready(text: "The cut-over: a parallel run with no differences from the old system", ok: cutover),
            Ready(text: demo ? "Demo district: releases run on made-up data only" : (release ? "Real releases are on" : "Real releases are off until the chief over Payroll turns them on"),
                  ok: demo || release),
        ]
        runs = (json["runs"]?.array ?? []).compactMap(PayRunRow.init(json:))
        adjustments = (json["adjustments"]?.array ?? []).compactMap(PayAdjustment.init(json:))
        paychecks = (json["paychecks"]?.array ?? []).compactMap(Paycheck.init(json:))
        rates = (json["rates"]?.array ?? []).compactMap(RateSource.init(json:))
    }

    public var openRunRows: [PayRunRow] { runs.filter(\.isOpen) }
    public var pendingAdjustments: [PayAdjustment] { adjustments.filter { $0.status == "Pending" } }
}

/// One pay run's card (payroll_run_app): the checks, who is on first, and each person's lines.
public struct PayRunCard: Sendable, Equatable {
    public struct Exception: Sendable, Equatable, Identifiable {
        public var person: String
        public var blocking: Bool
        public var message: String
        public var id: String { "\(person)|\(message)" }
    }

    public struct Line: Sendable, Equatable, Identifiable {
        public var code: String
        public var kind: String
        public var amount: String
        public var explanation: String
        public var id: String { "\(kind)|\(code)|\(amount)" }
    }

    public struct Person: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var gross: String
        public var net: String
        public var lines: [Line]
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var status: String
    public var review: ToDoReview
    public var next: WhoIsNext?
    public var exceptions: [Exception]
    public var people: [Person]
    public var sources: [String]
    public var paychecks: [Paycheck]
    /// How the run compares with the last one: who changed, who is new, who is missing (0610).
    public var glance: [Glance]
    /// Said when the run pays more people than the phone shows.
    public var shown: String?

    public struct Glance: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }
    }

    /// The run, and a name to look for among everyone it pays.
    public static func args(_ run: String, search: String = "") -> JSONValue {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(q.isEmpty ? ["p_run": .string(run)] : ["p_run": .string(run), "p_q": .string(q)])
    }

    public init(json: JSONValue, run: String) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["run"]?["id"]?.string ?? run
        status = json["run"]?["status"]?.string ?? ""
        review = ToDoReview(json: json, title: "Pay run \(json["run"]?["id"]?.string ?? run)")
        next = WhoIsNext(json: json["next"])
        exceptions = (json["exceptions"]?.array ?? []).map {
            Exception(person: $0["person"]?.string ?? "", blocking: $0["blocking"]?.bool ?? false, message: $0["message"]?.string ?? "")
        }
        people = (json["people"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            let lines = (row["lines"]?.array ?? []).map {
                Line(code: $0["code"]?.string ?? "", kind: $0["kind"]?.string ?? "", amount: $0["amount"]?.string ?? "",
                     explanation: $0["explanation"]?.string ?? "")
            }
            return Person(id: id, name: row["name"]?.string ?? "", gross: row["gross"]?.string ?? "", net: row["net"]?.string ?? "", lines: lines)
        }
        sources = (json["sources"]?.array ?? []).map { row in
            [row["publisher"]?.string, row["document"]?.string].compactMap { $0 }.joined(separator: ", ")
        }
        paychecks = (json["paychecks"]?.array ?? []).compactMap(Paycheck.init(json:))
        shown = json["shown"]?.string
        glance = [("People", "people"), ("Pay changed", "changed"), ("New this run", "new"), ("Paid last time, not this time", "missing"), ("Same as last time", "same")]
            .compactMap { label, key in json["glance"]?[key]?.number.map { Glance(label: label, value: String(Int($0))) } }
    }

    public var blockingCount: Int { exceptions.filter(\.blocking).count }

    /// The line kinds in the words the website uses.
    public static func kindWord(_ kind: String) -> String {
        ["earning": "Earning", "tax": "Tax or TRS", "deduction": "Deduction", "employer": "Paid by the district"][kind] ?? kind
    }
}

/// Payroll setup (payroll_setup_app): who is paid, the pay groups and the codes.
public struct PayrollSetup: Sendable, Equatable {
    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var group: String?
        public var pay: String
        public var trs: Bool?
        public var status: String
        public var deductions: [String]
    }

    public struct Code: Sendable, Equatable, Identifiable, Hashable {
        public var code: String
        public var name: String
        public var detail: String
        public var id: String { code }
    }

    public var allowed: Bool
    public var reason: String?
    public var people: [Person]
    public var groups: [Code]
    public var earnings: [Code]
    public var deductions: [Code]
    /// How many people Payroll pays in all: the phone is sent 200 at a time.
    public var total: Int

    /// A name or an employee ID to look for among everyone paid.
    public static func args(search: String) -> JSONValue {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(q.isEmpty ? [:] : ["p_q": .string(q)])
    }

    /// Said under the list when it is not everyone.
    public func shown(searching: Bool) -> String? {
        !searching && total > people.count ? "Showing \(people.count) of \(total). Search to find anyone else." : nil
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        people = (json["people"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Person(id: id, name: row["name"]?.string ?? "", group: row["group"]?.string, pay: row["pay"]?.string ?? "",
                          trs: row["trs"]?.bool, status: row["status"]?.string ?? "",
                          deductions: (row["deductions"]?.array ?? []).compactMap(\.string))
        }
        total = json["total"]?.number.map { Int($0) } ?? people.count
        groups = (json["groups"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Code(code: id, name: row["name"]?.string ?? id,
                        detail: [row["frequency"]?.string, row["pay_type"]?.string].compactMap { $0 }.joined(separator: " · "))
        }
        earnings = (json["earnings"]?.array ?? []).compactMap { row in
            guard let code = row["code"]?.string else { return nil }
            return Code(code: code, name: row["name"]?.string ?? code,
                        detail: "Taxed: \(Self.answer(row["federal"]?.bool)) · Counts for TRS: \(Self.answer(row["trs"]?.bool))")
        }
        deductions = (json["deductions"]?.array ?? []).compactMap { row in
            guard let code = row["code"]?.string else { return nil }
            let side = row["side"]?.string == "employer" ? "Paid by the district" : "Paid by the employee"
            let limit = row["limit"]?.string.map { " · Yearly limit \($0)" } ?? ""
            // Medicare has its own answer: a 403(b) lowers income tax and not Social Security or Medicare (0863)
            let income = "Lowers income tax: \(Self.answer(row["federal"]?.bool))"
            let medicare = "Lowers Social Security and Medicare: \(Self.answer(row["medicare"]?.bool))"
            let trs = "Lowers TRS: \(Self.answer(row["trs"]?.bool))"
            return Code(code: code, name: row["name"]?.string ?? code, detail: [side + limit, income, medicare, trs].joined(separator: " · "))
        }
    }

    /// What a code does to taxes or TRS: Yes, No, or not answered yet. A run that uses one with no answer stops.
    public static func answer(_ value: Bool?) -> String {
        guard let value else { return "Not answered" }
        return value ? "Yes" : "No"
    }

    /// Yes, No, or "Pause and confirm" when the district has not said.
    public static func flag(_ value: Bool?) -> String {
        guard let value else { return "Pause and confirm" }
        return value ? "Yes" : "No"
    }
}

/// One person's part of Payroll (payroll_person_app). Pay itself is HR's.
public struct PayrollPerson: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var name: String
    public var facts: [(String, String)]
    public var deductions: [String]
    public var orders: [String]?
    /// Said under the orders: how they are taken, or why this district doesn't take them yet.
    public var ordersNote: String

    public static func == (a: PayrollPerson, b: PayrollPerson) -> Bool {
        a.allowed == b.allowed && a.name == b.name && a.deductions == b.deductions && a.orders == b.orders
            && a.facts.map(\.0) == b.facts.map(\.0) && a.facts.map(\.1) == b.facts.map(\.1)
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        let p = json["person"]
        name = p?["name"]?.string ?? ""
        var facts: [(String, String)] = [("Pay group", p?["group"]?.string ?? "None yet"), ("Pay", p?["pay"]?.string ?? ""),
                                         ("TRS member", PayrollSetup.flag(p?["trs"]?.bool)), ("Status", p?["status"]?.string ?? "")]
        if let bank = json["deposit"], !bank.isNull {
            facts.append(("Deposit election", "\(bank["bank"]?.string ?? ""), account ending \(bank["last4"]?.string ?? "")"))
        } else {
            facts.append(("Deposit election", "None on file"))
        }
        if let form = json["w4"]?["form_year"]?.string {
            facts.append(("W-4", "\(form) form, used from \(PlainDay.words(json["w4"]?["effective"]?.string))"))
        } else {
            facts.append(("W-4", "None on file, so tax is withheld as Single"))
        }
        self.facts = facts
        ordersNote = json["orders_stop"]?.string
            ?? "Taken from pay up to the legal limit. The check says how each was worked out. Only Managers in Payroll read orders."
        deductions = (json["deductions"]?.array ?? []).map { row in
            let amount = row["amount"]?.string ?? row["percent"]?.number.map { "\(($0 * 100).formatted())%" } ?? ""
            return "\(row["code"]?.string ?? "") \(amount) from \(PlainDay.words(row["starts"]?.string))"
                + (row["ends"]?.string.map { " to \(PlainDay.words($0))" } ?? "")
        }
        if let list = json["orders"]?.array {
            orders = list.map { row in
                let amount = row["amount"]?.string.map { ", \($0) a check" } ?? ""
                return "\(row["kind"]?.string ?? "") to \(row["payee"]?.string ?? "")\(amount)"
            }
        } else {
            orders = nil
        }
    }
}
