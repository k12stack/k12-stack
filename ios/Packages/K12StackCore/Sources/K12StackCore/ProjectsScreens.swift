import Foundation

/// The Project Management Stack's screens on the phone (0284): the bond program's Overview, Projects, Change orders,
/// Pay applications, RFIs and submittals, the monthly Board report and Funding. The readers are capital_app_*; the
/// forms call the stack's own functions (save_capital_project, save_rfi, answer_rfi, save_submittal,
/// review_submittal), which check everything again. A pay application the person may certify or approve opens the
/// Face ID card the phone already has (0249, 0273). Recording a bond sale and releasing payment stay on the website.
public enum ProjectsScreens {
    // MARK: - Words and numbers

    /// "$1,234,567" or, with cents, "$1,234,567.89". The same in every region, so the tests can read it.
    public static func dollars(_ amount: Double, cents: Bool = false) -> String {
        let negative = amount < 0
        let scaled = (abs(amount) * (cents ? 100 : 1)).rounded()
        let whole = cents ? floor(scaled / 100) : scaled
        var digits = String(Int64(whole))
        var groups: [String] = []
        while digits.count > 3 {
            groups.insert(String(digits.suffix(3)), at: 0)
            digits = String(digits.dropLast(3))
        }
        groups.insert(digits, at: 0)
        var words = "$" + groups.joined(separator: ",")
        if cents {
            let rest = Int64(scaled) % 100
            words += String(format: ".%02lld", rest)
        }
        return negative ? "-" + words : words
    }

    /// "$36.1M", "$480K", "$1.2B": the website's short form for big numbers.
    public static func big(_ amount: Double) -> String {
        let a = abs(amount)
        let sign = amount < 0 ? "-" : ""
        func short(_ v: Double, _ unit: String) -> String {
            let rounded = (v * 10).rounded() / 10
            let text = rounded == rounded.rounded() ? String(Int64(rounded)) : String(format: "%.1f", rounded)
            return sign + "$" + text + unit
        }
        if a >= 1_000_000_000 { return short(a / 1_000_000_000, "B") }
        if a >= 1_000_000 { return short(a / 1_000_000, "M") }
        if a >= 10_000 { return short(a / 1_000, "K") }
        return dollars(amount)
    }

    /// A whole percent of the whole, 0 when the whole is 0.
    public static func percent(_ part: Double, of whole: Double) -> Int {
        guard whole != 0 else { return 0 }
        return Int((100 * part / whole).rounded())
    }

    /// "Dec 3, 2026", or "" when there is no date.
    public static func day(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        return PlainDay.words(iso)
    }

    /// "Due in 5 days", "Due today", "3 days past due".
    public static func dueWords(daysLeft: Int) -> String {
        if daysLeft < 0 { return daysLeft == -1 ? "1 day past due" : "\(-daysLeft) days past due" }
        if daysLeft == 0 { return "Due today" }
        return daysLeft == 1 ? "Due tomorrow" : "Due in \(daysLeft) days"
    }

    static func num(_ value: JSONValue?) -> Double {
        if let n = value?.number { return n }
        if let s = value?.string, let n = Double(s) { return n }
        return 0
    }

    static func optionalNum(_ value: JSONValue?) -> Double? {
        guard let value, !value.isNull else { return nil }
        if let n = value.number { return n }
        if let s = value.string { return Double(s) }
        return nil
    }

    static func int(_ value: JSONValue?) -> Int { Int(num(value)) }

    static func text(_ value: JSONValue?) -> String? {
        guard let t = value?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    static func rows(_ value: JSONValue?) -> [JSONValue] { value?.array ?? [] }

    static func clean(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    /// The server's words when it said no, or a plain fallback.
    static func refusal(_ json: JSONValue, _ fallback: String) -> String {
        json["reason"]?.string ?? fallback
    }

    public static let readFallback = "Bond program records are open to Construction and Business and Finance staff. Ask the Director of Construction if your work needs them."

    // MARK: - Projects

    public struct Project: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var phase: String
        public var location: String
        public var deliveryMethod: String
        public var manager: String?
        public var starts: String?
        public var substantialCompletion: String?
        public var budget: Double
        public var committed: Double
        public var spent: Double

        public var uncommitted: Double { budget - committed }
        public var committedPercent: Int { ProjectsScreens.percent(committed, of: budget) }
        public var spentPercent: Int { ProjectsScreens.percent(spent, of: budget) }

        /// "Construction · 78% committed · 27% spent"
        public var line: String {
            "\(phase) · \(committedPercent)% committed · \(spentPercent)% spent"
        }

        init(json row: JSONValue) {
            id = row["id"]?.text ?? ""
            name = row["name"]?.string ?? ""
            phase = row["phase"]?.string ?? ""
            location = (row["location"]?.string ?? "").replacingOccurrences(of: " (demo)", with: "")
            deliveryMethod = row["delivery_method"]?.string ?? ""
            manager = ProjectsScreens.text(row["manager"])
            starts = row["starts"]?.string
            substantialCompletion = row["substantial_completion"]?.string
            budget = ProjectsScreens.num(row["budget"])
            committed = ProjectsScreens.num(row["committed"])
            spent = ProjectsScreens.num(row["spent"])
        }
    }

    public struct Proposition: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var authorized: Double
        public var sold: Double
        public var budgeted: Double
        public var committed: Double
        public var spent: Double
        public var spentOfAuthorized: Int { ProjectsScreens.percent(spent, of: authorized) }
    }

    /// What is waiting across the program, as the next steps a person can act on.
    public struct Waiting: Sendable, Equatable {
        public var changeOrders: Int
        public var changeOrdersBoard: Int
        public var payAppsCertify: Int
        public var payAppsApprove: Int
        public var rfisOpen: Int
        public var rfisOverdue: Int
        public var submittalsReview: Int

        public var sentences: [String] {
            var out: [String] = []
            if changeOrders > 0 { out.append(ProjectsScreens.count(changeOrders, "change order waits", "change orders wait") + " for approval.") }
            if changeOrdersBoard > 0 { out.append(ProjectsScreens.count(changeOrdersBoard, "change order needs", "change orders need") + " the Board first.") }
            if payAppsCertify > 0 { out.append(ProjectsScreens.count(payAppsCertify, "pay application waits", "pay applications wait") + " to be certified.") }
            if payAppsApprove > 0 { out.append(ProjectsScreens.count(payAppsApprove, "pay application waits", "pay applications wait") + " for the director's approval.") }
            if rfisOverdue > 0 { out.append(ProjectsScreens.count(rfisOverdue, "RFI is", "RFIs are") + " past due for an answer.") }
            else if rfisOpen > 0 { out.append(ProjectsScreens.count(rfisOpen, "RFI is", "RFIs are") + " open.") }
            if submittalsReview > 0 { out.append(ProjectsScreens.count(submittalsReview, "submittal waits", "submittals wait") + " for review.") }
            return out.isEmpty ? ["Nothing is waiting on the bond program right now."] : out
        }
    }

    /// "1 change order waits", "2 change orders wait".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(many)"
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var authorized: Double
        public var sold: Double
        public var budgeted: Double
        public var committed: Double
        public var spent: Double
        public var propositions: [Proposition]
        public var projects: [Project]
        public var waiting: Waiting

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            let t = json["totals"]
            authorized = ProjectsScreens.num(t?["authorized"])
            sold = ProjectsScreens.num(t?["sold"])
            budgeted = ProjectsScreens.num(t?["budgeted"])
            committed = ProjectsScreens.num(t?["committed"])
            spent = ProjectsScreens.num(t?["spent"])
            propositions = ProjectsScreens.rows(json["propositions"]).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Proposition(id: id, name: row["name"]?.string ?? id, authorized: ProjectsScreens.num(row["authorized"]),
                                   sold: ProjectsScreens.num(row["sold"]), budgeted: ProjectsScreens.num(row["budgeted"]),
                                   committed: ProjectsScreens.num(row["committed"]), spent: ProjectsScreens.num(row["spent"]))
            }
            projects = ProjectsScreens.rows(json["projects"]).map(Project.init(json:)).filter { !$0.id.isEmpty }
            let w = json["waiting"]
            waiting = Waiting(changeOrders: ProjectsScreens.int(w?["change_orders"]), changeOrdersBoard: ProjectsScreens.int(w?["change_orders_board"]),
                              payAppsCertify: ProjectsScreens.int(w?["pay_apps_certify"]), payAppsApprove: ProjectsScreens.int(w?["pay_apps_approve"]),
                              rfisOpen: ProjectsScreens.int(w?["rfis_open"]), rfisOverdue: ProjectsScreens.int(w?["rfis_overdue"]),
                              submittalsReview: ProjectsScreens.int(w?["submittals_review"]))
        }

        public var soldPercent: Int { ProjectsScreens.percent(sold, of: authorized) }
        public var committedPercent: Int { ProjectsScreens.percent(committed, of: budgeted) }
        public var spentPercent: Int { ProjectsScreens.percent(spent, of: budgeted) }
    }

    public struct Option: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var label: String
    }

    public struct ProjectList: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var projects: [Project]
        public var mayAdd: Bool
        public var programs: [Option]
        public var campuses: [Option]
        public var deliveryMethods: [String]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            projects = ProjectsScreens.rows(json["projects"]).map(Project.init(json:)).filter { !$0.id.isEmpty }
            mayAdd = json["may_add"]?.bool ?? false
            programs = ProjectsScreens.rows(json["programs"]).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Option(id: id, label: row["name"]?.string ?? id)
            }
            campuses = ProjectsScreens.rows(json["campuses"]).compactMap { row in
                guard let key = row["key"]?.text else { return nil }
                return Option(id: key, label: (row["name"]?.string ?? key).replacingOccurrences(of: " (demo)", with: ""))
            }
            deliveryMethods = ProjectsScreens.rows(json["delivery_methods"]).compactMap { $0.string }
        }

        /// Projects by phase, in the order a project moves through them.
        public var byPhase: [PhaseGroup] {
            let order = ProjectsScreens.phases
            let phases = Set(projects.map(\.phase))
            let known = order.filter { phases.contains($0) }
            let other = phases.subtracting(order).sorted()
            return (known + other).map { phase in PhaseGroup(phase: phase, projects: projects.filter { $0.phase == phase }) }
        }
    }

    public struct PhaseGroup: Sendable, Equatable, Identifiable {
        public var phase: String
        public var projects: [Project]
        public var id: String { phase }
    }

    public static let phases = ["Planning", "Design", "Procurement", "Construction", "Closeout", "Complete"]

    /// Where a project is in its phases: done, now or still to come.
    public static func phaseState(_ phase: String, current: String) -> String {
        guard let at = phases.firstIndex(of: current), let index = phases.firstIndex(of: phase) else { return "later" }
        if index < at { return "done" }
        return index == at ? "now" : "later"
    }

    /// Adding a project (save_capital_project). Gov't Code 2269 lists the delivery methods.
    public struct ProjectDraft: Sendable, Equatable {
        public var program = ""
        public var name = ""
        public var campus = ""
        public var deliveryMethod = ""
        public var starts: String?
        public var substantialCompletion: String?

        public init(list: ProjectList? = nil) {
            if let list {
                program = list.programs.count == 1 ? list.programs[0].id : ""
            }
        }

        /// What is still missing, in one sentence, or nil when it can be saved.
        public var problem: String? {
            if program.isEmpty { return "Pick the program that funds it." }
            if ProjectsScreens.clean(name) == nil { return "Name the project." }
            if campus.isEmpty { return "Pick the campus." }
            if deliveryMethod.isEmpty { return "Pick the delivery method (Gov't Code 2269)." }
            if let starts, let end = substantialCompletion, end < starts { return "Substantial completion comes after the start." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil, let n = ProjectsScreens.clean(name) else { return nil }
            var a: [String: JSONValue] = ["p_program": .string(program), "p_name": .string(n), "p_location_key": .string(campus),
                                          "p_delivery_method": .string(deliveryMethod)]
            if let starts { a["p_starts"] = .string(starts) }
            if let substantialCompletion { a["p_substantial_completion"] = .string(substantialCompletion) }
            return .object(a)
        }
    }

    // MARK: - One project

    public struct BudgetLine: Sendable, Equatable, Identifiable {
        public var costCode: String
        public var codeName: String
        public var category: String
        public var fund: String
        public var budget: Double
        public var committed: Double
        public var spent: Double
        public var uncommitted: Double
        public var id: String { costCode + "|" + fund }
    }

    public struct Entry: Sendable, Equatable, Identifiable {
        public var id: Int
        public var on: String?
        public var title: String
        public var detail: String
        public var amount: Double
    }

    public struct SOVLine: Sendable, Equatable, Identifiable {
        public var line: Int
        public var description: String
        public var costCode: String
        public var scheduled: Double
        public var billed: Double
        public var changeOrder: String?
        public var id: Int { line }
        public var billedPercent: Int { scheduled > 0 ? ProjectsScreens.percent(billed, of: scheduled) : 0 }
    }

    public struct Contract: Sendable, Equatable, Identifiable {
        public var id: String
        public var project: String
        public var vendor: String
        public var contractKey: String
        public var kind: String
        public var status: String
        public var original: Double
        public var approvedChanges: Double
        public var pendingChanges: Double
        public var revised: Double
        public var changePercent: Double
        public var capApplies: Bool
        public var billed: Double
        public var percentComplete: Double
        public var retainagePercent: Double
        public var retainageHeld: Double
        public var paid: Double
        public var open: Bool
        public var lines: [SOVLine]

        init(json row: JSONValue) {
            id = row["id"]?.text ?? ""
            project = row["project"]?.text ?? ""
            vendor = (row["vendor"]?.string ?? "").replacingOccurrences(of: " (demo)", with: "")
            contractKey = row["contract_key"]?.string ?? ""
            kind = row["kind"]?.string ?? ""
            status = row["status"]?.string ?? ""
            original = ProjectsScreens.num(row["original"])
            approvedChanges = ProjectsScreens.num(row["approved_changes"])
            pendingChanges = ProjectsScreens.num(row["pending_changes"])
            revised = ProjectsScreens.num(row["revised"])
            changePercent = ProjectsScreens.num(row["change_pct"])
            capApplies = row["cap_applies"]?.bool ?? false
            billed = ProjectsScreens.num(row["billed"])
            percentComplete = ProjectsScreens.num(row["pct_complete"])
            retainagePercent = ProjectsScreens.num(row["retainage_pct"])
            retainageHeld = ProjectsScreens.num(row["retainage_held"])
            paid = ProjectsScreens.num(row["paid"])
            open = row["open"]?.bool ?? false
            lines = ProjectsScreens.rows(row["lines"]).map { l in
                SOVLine(line: ProjectsScreens.int(l["line"]), description: l["description"]?.string ?? "",
                        costCode: l["cost_code"]?.string ?? "", scheduled: ProjectsScreens.num(l["scheduled"]),
                        billed: ProjectsScreens.num(l["billed"]), changeOrder: ProjectsScreens.text(l["change_order"]))
            }
        }

        /// The 25 percent rule on contracts of $1 million or more (Tex. Educ. Code 44.0411).
        public var capWords: String {
            guard capApplies else { return "Under $1 million, so the 25 percent limit does not apply." }
            return String(format: "Changes add %.1f%% of the 25%% allowed (Tex. Educ. Code 44.0411).", changePercent)
        }

        /// ok, warn or bad, as the website colors the 25 percent pill.
        public var capTone: String {
            guard capApplies else { return "" }
            return changePercent >= 20 ? "bad" : (changePercent >= 15 ? "warn" : "ok")
        }
    }

    public struct ChangeOrder: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: Int
        public var cc: String
        public var project: String
        public var projectName: String
        public var vendor: String
        public var title: String
        public var reason: String
        public var description: String?
        public var amount: Double
        public var days: Int
        public var costCode: String?
        public var fund: String?
        public var status: String
        public var boardAction: String?
        public var note: String?
        public var enteredBy: String?
        public var enteredOn: String?
        public var decidedBy: String?
        public var decidedOn: String?
        public var next: String
        /// The newest email to the contractor about it, or why none went (0806).
        public var told: String?

        init(json row: JSONValue) {
            told = ProjectsScreens.text(row["told"])
            id = row["id"]?.text ?? ""
            number = ProjectsScreens.int(row["number"])
            cc = row["cc"]?.text ?? ""
            project = row["project"]?.text ?? ""
            projectName = row["project_name"]?.string ?? ""
            vendor = (row["vendor"]?.string ?? "").replacingOccurrences(of: " (demo)", with: "")
            title = row["title"]?.string ?? ""
            reason = row["reason"]?.string ?? ""
            description = ProjectsScreens.text(row["description"])
            amount = ProjectsScreens.num(row["amount"])
            days = ProjectsScreens.int(row["days"])
            costCode = ProjectsScreens.text(row["cost_code"])
            fund = ProjectsScreens.text(row["funding_source"])
            status = row["status"]?.string ?? ""
            boardAction = ProjectsScreens.text(row["board_action"])
            note = ProjectsScreens.text(row["note"])
            enteredBy = ProjectsScreens.text(row["entered_by"])
            enteredOn = row["entered_on"]?.string
            decidedBy = ProjectsScreens.text(row["decided_by"])
            decidedOn = row["decided_on"]?.string
            next = row["next"]?.string ?? status
        }

        public var waiting: Bool { status == "Pending approval" || status == "Needs board approval" }

        /// "+$185,000" or "-$62,000 (a deduct)".
        public var amountWords: String {
            if amount == 0 { return "Days only" }
            return amount < 0 ? ProjectsScreens.dollars(amount) + " (a deduct)" : "+" + ProjectsScreens.dollars(amount)
        }

        public var tone: String {
            switch status {
            case "Approved": return "ok"
            case "Rejected": return "bad"
            case "Needs board approval": return "bad"
            default: return "warn"
            }
        }
    }

    public struct PayApp: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: Int
        public var kind: String
        public var cc: String
        public var project: String
        public var projectName: String
        public var vendor: String
        public var periodTo: String?
        public var workToDate: Double
        public var storedToDate: Double
        public var retainagePercent: Double
        public var retainageToDate: Double
        public var amountDue: Double
        public var status: String
        public var note: String?
        public var invoice: String?
        public var invoiceStatus: String?
        public var dueOn: String?
        public var daysLeft: Int?
        public var paid: Bool
        public var enteredBy: String?
        public var certifiedBy: String?
        public var approvedBy: String?
        public var next: String
        /// The to-do the person may take on the phone (certify or approve, with Face ID), or nil.
        public var decide: WorkItem?
        public var files: [RecordFile]
        public var mayAdd: Bool
        /// The newest email to the contractor about it, or why none went (0806).
        public var told: String?

        init(json row: JSONValue) {
            told = ProjectsScreens.text(row["told"])
            files = RecordFile.list(row["files"])
            mayAdd = row["may_add"]?.bool ?? false
            id = row["id"]?.text ?? ""
            number = ProjectsScreens.int(row["number"])
            kind = row["kind"]?.string ?? ""
            cc = row["cc"]?.text ?? ""
            project = row["project"]?.text ?? ""
            projectName = row["project_name"]?.string ?? ""
            vendor = (row["vendor"]?.string ?? "").replacingOccurrences(of: " (demo)", with: "")
            periodTo = row["period_to"]?.string
            workToDate = ProjectsScreens.num(row["work_to_date"])
            storedToDate = ProjectsScreens.num(row["stored_to_date"])
            retainagePercent = ProjectsScreens.num(row["retainage_pct"])
            retainageToDate = ProjectsScreens.num(row["retainage_to_date"])
            amountDue = ProjectsScreens.num(row["amount_due"])
            status = row["status"]?.string ?? ""
            note = ProjectsScreens.text(row["note"])
            invoice = ProjectsScreens.text(row["invoice"])
            invoiceStatus = ProjectsScreens.text(row["invoice_status"])
            dueOn = row["due_on"]?.string
            daysLeft = ProjectsScreens.optionalNum(row["days_left"]).map { Int($0) }
            paid = row["paid"]?.bool ?? false
            enteredBy = ProjectsScreens.text(row["entered_by"])
            certifiedBy = ProjectsScreens.text(row["certified_by"])
            approvedBy = ProjectsScreens.text(row["approved_by"])
            next = row["next"]?.string ?? status
            decide = ProjectsScreens.workItem(row["decide"])
        }

        public var isProgress: Bool { kind == "Progress" }

        /// The prompt-payment words (Gov't Code 2251.021), or nil when it is paid or has no date yet.
        public var promptPay: String? {
            if paid { return "Paid" }
            guard let daysLeft, status != "Returned" else { return nil }
            return ProjectsScreens.dueWords(daysLeft: daysLeft)
        }

        public var promptTone: String {
            if paid { return "ok" }
            guard let daysLeft else { return "" }
            return daysLeft < 0 ? "bad" : (daysLeft <= 7 ? "warn" : "")
        }

        /// "Certify it" or "Approve it" when the step is the person's own.
        public var decideLabel: String? {
            guard let decide else { return nil }
            return decide.key.hasPrefix("Certify:") ? "Certify it" : "Approve it"
        }
    }

    /// The to-do a row carries, as the list of to-dos would give it: the same source and key, so the decision card
    /// is the one the phone already has.
    public static func workItem(_ value: JSONValue?) -> WorkItem? {
        guard let value, let source = value["source"]?.string, let key = value["key"]?.text, !key.isEmpty else { return nil }
        return WorkItem(source: source, stack: "", key: key, title: value["title"]?.string ?? key,
                        detail: value["detail"]?.string ?? "", due: nil, link: nil)
    }

    /// add_project_file: a filed document goes on a question, a submittal or a pay application.
    public static func fileArgs(about: String, ref: String, document: String, caption: String) -> JSONValue {
        .object(["p_about": .string(about), "p_ref": .string(ref), "p_document": .string(document),
                 "p_caption": ProjectsScreens.text(.string(caption)).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public struct RFI: Sendable, Equatable, Identifiable {
        public var id: String
        public var project: String
        public var projectName: String
        public var subject: String
        public var question: String
        public var answer: String?
        public var status: String
        public var ball: String
        public var dueOn: String?
        public var overdue: Bool
        public var costImpact: Bool
        public var scheduleImpact: Bool
        public var askedBy: String?
        public var answeredBy: String?
        public var answeredOn: String?
        public var files: [RecordFile]
        public var mayAdd: Bool
        /// The newest email to the contractor about it, or why none went (0806).
        public var told: String?

        init(json row: JSONValue) {
            told = ProjectsScreens.text(row["told"])
            files = RecordFile.list(row["files"])
            mayAdd = row["may_add"]?.bool ?? false
            id = row["id"]?.text ?? ""
            project = row["project"]?.text ?? ""
            projectName = row["project_name"]?.string ?? ""
            subject = row["subject"]?.string ?? ""
            question = row["question"]?.string ?? ""
            answer = ProjectsScreens.text(row["answer"])
            status = row["status"]?.string ?? ""
            ball = row["ball_in_court"]?.string ?? ""
            dueOn = row["due_on"]?.string
            overdue = row["overdue"]?.bool ?? false
            costImpact = row["cost_impact"]?.bool ?? false
            scheduleImpact = row["schedule_impact"]?.bool ?? false
            askedBy = ProjectsScreens.text(row["asked_by"])
            answeredBy = ProjectsScreens.text(row["answered_by"])
            answeredOn = row["answered_on"]?.string
        }

        public var mayAnswer: Bool { status != "Closed" }

        /// Who has it and what is next, in one sentence.
        public var next: String {
            switch status {
            case "Closed": return "Closed."
            case "Answered": return "Answered. The \(ball.lowercased()) has it; close it once the answer is built."
            default:
                let due = dueOn.map { " by " + ProjectsScreens.day($0) } ?? ""
                return overdue ? "Past due: the \(ball.lowercased()) owes the answer\(due)." : "The \(ball.lowercased()) owes the answer\(due)."
            }
        }

        public var impacts: String? {
            switch (costImpact, scheduleImpact) {
            case (true, true): return "May change cost and schedule"
            case (true, false): return "May change cost"
            case (false, true): return "May change the schedule"
            default: return nil
            }
        }
    }

    public struct Submittal: Sendable, Equatable, Identifiable {
        public var id: String
        public var project: String
        public var projectName: String
        public var spec: String
        public var title: String
        public var revision: Int
        public var status: String
        public var ball: String
        public var dueOn: String?
        public var overdue: Bool
        public var note: String?
        public var reviewedBy: String?
        public var files: [RecordFile]
        public var mayAdd: Bool
        /// The newest email to the contractor about it, or why none went (0806).
        public var told: String?

        init(json row: JSONValue) {
            told = ProjectsScreens.text(row["told"])
            files = RecordFile.list(row["files"])
            mayAdd = row["may_add"]?.bool ?? false
            id = row["id"]?.text ?? ""
            project = row["project"]?.text ?? ""
            projectName = row["project_name"]?.string ?? ""
            spec = row["spec_section"]?.string ?? ""
            title = row["title"]?.string ?? ""
            revision = ProjectsScreens.int(row["revision"])
            status = row["status"]?.string ?? ""
            ball = row["ball_in_court"]?.string ?? ""
            dueOn = row["due_on"]?.string
            overdue = row["overdue"]?.bool ?? false
            note = ProjectsScreens.text(row["note"])
            reviewedBy = ProjectsScreens.text(row["reviewed_by"])
        }

        public var inReview: Bool { status == "Submitted" }
        public var returned: Bool { status == "Revise and resubmit" || status == "Rejected" }

        public var next: String {
            if inReview {
                let due = dueOn.map { " by " + ProjectsScreens.day($0) } ?? ""
                return overdue ? "Past due: the \(ball.lowercased()) owes the review\(due)." : "In review with the \(ball.lowercased())\(due)."
            }
            if returned { return "Back with the contractor to revise and resubmit." }
            return "\(status). Nothing more is needed."
        }
    }

    public struct ProjectCard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var project: Project?
        public var lines: [BudgetLine]
        public var commitments: [Entry]
        public var history: [Entry]
        public var spending: [Entry]
        public var contracts: [Contract]
        public var changeOrders: [ChangeOrder]
        public var payApps: [PayApp]
        public var rfis: [RFI]
        public var submittals: [Submittal]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            project = json["project"].map(Project.init(json:)).flatMap { $0.id.isEmpty ? nil : $0 }
            lines = ProjectsScreens.rows(json["lines"]).map { l in
                BudgetLine(costCode: l["cost_code"]?.text ?? "", codeName: l["code_name"]?.string ?? "", category: l["category"]?.string ?? "",
                           fund: l["funding_source"]?.text ?? "", budget: ProjectsScreens.num(l["budget"]),
                           committed: ProjectsScreens.num(l["committed"]), spent: ProjectsScreens.num(l["spent"]),
                           uncommitted: ProjectsScreens.num(l["uncommitted"]))
            }
            commitments = ProjectsScreens.rows(json["commitments"]).enumerated().map { i, c in
                Entry(id: i, on: c["on"]?.string, title: c["what"]?.string ?? "",
                      detail: [c["cost_code"]?.text, c["funding_source"]?.text, ProjectsScreens.text(c["note"])].compactMap { $0 }.joined(separator: " · "),
                      amount: ProjectsScreens.num(c["amount"]))
            }
            history = ProjectsScreens.rows(json["history"]).enumerated().map { i, c in
                Entry(id: i, on: c["on"]?.string, title: c["kind"]?.string ?? "",
                      detail: [c["cost_code"]?.text, c["funding_source"]?.text, ProjectsScreens.text(c["reason"])].compactMap { $0 }.joined(separator: " · "),
                      amount: ProjectsScreens.num(c["change"]))
            }
            spending = ProjectsScreens.rows(json["spending"]).enumerated().map { i, c in
                Entry(id: i, on: c["on"]?.string, title: c["invoice"]?.string ?? "",
                      detail: [c["cost_code"]?.text, c["funding_source"]?.text].compactMap { $0 }.joined(separator: " · "),
                      amount: ProjectsScreens.num(c["amount"]))
            }
            contracts = ProjectsScreens.rows(json["contracts"]).map(Contract.init(json:)).filter { !$0.id.isEmpty }
            changeOrders = ProjectsScreens.rows(json["change_orders"]).map(ChangeOrder.init(json:)).filter { !$0.id.isEmpty }
            payApps = ProjectsScreens.rows(json["pay_apps"]).map(PayApp.init(json:)).filter { !$0.id.isEmpty }
            rfis = ProjectsScreens.rows(json["rfis"]).map(RFI.init(json:)).filter { !$0.id.isEmpty }
            submittals = ProjectsScreens.rows(json["submittals"]).map(Submittal.init(json:)).filter { !$0.id.isEmpty }
        }

        /// What needs someone on this project, in short sentences.
        public var nextSteps: [String] {
            var out: [String] = []
            let cos = changeOrders.filter(\.waiting)
            if !cos.isEmpty { out.append(ProjectsScreens.count(cos.count, "change order is", "change orders are") + " waiting.") }
            let mine = payApps.filter { $0.decide != nil }
            if !mine.isEmpty { out.append(ProjectsScreens.count(mine.count, "pay application waits", "pay applications wait") + " on you.") }
            let late = rfis.filter(\.overdue)
            if !late.isEmpty { out.append(ProjectsScreens.count(late.count, "RFI is", "RFIs are") + " past due.") }
            let review = submittals.filter(\.inReview)
            if !review.isEmpty { out.append(ProjectsScreens.count(review.count, "submittal is", "submittals are") + " in review.") }
            return out
        }
    }

    public static func projectArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    // MARK: - Change orders

    public struct ChangeOrderBoard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var waiting: Int
        public var waitingAmount: Double
        public var needsBoard: Int
        public var approved: Int
        public var approvedAmount: Double
        public var contracts: [Contract]
        public var changeOrders: [ChangeOrder]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            waiting = ProjectsScreens.int(json["waiting"])
            waitingAmount = ProjectsScreens.num(json["waiting_amount"])
            needsBoard = ProjectsScreens.int(json["needs_board"])
            approved = ProjectsScreens.int(json["approved"])
            approvedAmount = ProjectsScreens.num(json["approved_amount"])
            contracts = ProjectsScreens.rows(json["contracts"]).map(Contract.init(json:)).filter { !$0.id.isEmpty }
            changeOrders = ProjectsScreens.rows(json["change_orders"]).map(ChangeOrder.init(json:)).filter { !$0.id.isEmpty }
        }

        /// Waiting ones first, then the rest, each newest first as the server sent them.
        public var waitingFirst: [ChangeOrder] {
            changeOrders.filter(\.waiting) + changeOrders.filter { !$0.waiting }
        }
    }

    public static let changeOrderRule = "Approved by the district when the project stays within its Board-approved budget; anything that raises the budget needs the Board first (CV(LOCAL)). On contracts of $1 million or more, change orders can add at most 25 percent (Tex. Educ. Code 44.0411)."

    public static let changeOrderDecideWords = "Approving or rejecting a change order is done on the website for now."

    // MARK: - Pay applications

    public struct PayAppBoard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var toCertify: Int
        public var toApprove: Int
        public var inAP: Int
        public var inAPAmount: Double
        public var pastDue: Int
        public var retainageHeld: Double
        public var mayEnter: Bool
        public var contracts: [Contract]
        public var payApps: [PayApp]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            toCertify = ProjectsScreens.int(json["to_certify"])
            toApprove = ProjectsScreens.int(json["to_approve"])
            inAP = ProjectsScreens.int(json["in_ap"])
            inAPAmount = ProjectsScreens.num(json["in_ap_amount"])
            pastDue = ProjectsScreens.int(json["past_due"])
            retainageHeld = ProjectsScreens.num(json["retainage_held"])
            mayEnter = json["may_enter"]?.bool ?? false
            contracts = ProjectsScreens.rows(json["contracts"]).map(Contract.init(json:)).filter { !$0.id.isEmpty }
            payApps = ProjectsScreens.rows(json["pay_apps"]).map(PayApp.init(json:)).filter { !$0.id.isEmpty }
        }

        /// The person's own steps first, then the rest.
        public var mineFirst: [PayApp] {
            payApps.filter { $0.decide != nil } + payApps.filter { $0.decide == nil }
        }

        public var openContracts: [Contract] { contracts.filter(\.open) }
    }

    public static let payAppRule = "Construction certifies the work is in place, the director approves, and the pay application becomes an Accounts Payable invoice with its prompt-payment date (Gov't Code 2251.021)."

    public static let paymentOnWebsite = "Accounts Payable pays it from a payment run, which is released on the website."

    // MARK: - RFIs and submittals

    /// A project to log an RFI or submittal against, with the contract it goes on.
    public struct ProjectPick: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var cc: String?
    }

    public struct RFIBoard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayLog: Bool
        public var openRFIs: Int
        public var overdueRFIs: Int
        public var inReview: Int
        public var returned: Int
        public var projects: [ProjectPick]
        public var balls: [String]
        public var reviews: [String]
        public var rfis: [RFI]
        public var submittals: [Submittal]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            mayLog = json["may_log"]?.bool ?? false
            openRFIs = ProjectsScreens.int(json["open_rfis"])
            overdueRFIs = ProjectsScreens.int(json["overdue_rfis"])
            inReview = ProjectsScreens.int(json["in_review"])
            returned = ProjectsScreens.int(json["returned"])
            projects = ProjectsScreens.rows(json["projects"]).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return ProjectPick(id: id, name: row["name"]?.string ?? id, cc: ProjectsScreens.text(row["cc"]))
            }
            balls = ProjectsScreens.rows(json["balls"]).compactMap { $0.string }
            reviews = ProjectsScreens.rows(json["reviews"]).compactMap { $0.string }
            rfis = ProjectsScreens.rows(json["rfis"]).map(RFI.init(json:)).filter { !$0.id.isEmpty }
            submittals = ProjectsScreens.rows(json["submittals"]).map(Submittal.init(json:)).filter { !$0.id.isEmpty }
        }

        /// The contract a new RFI or submittal is logged against: the project's first contract, as on the website.
        public func contract(for project: String) -> String? {
            projects.first { $0.id == project }?.cc
        }

        /// Open and overdue first, then open, answered, closed.
        public var rfisInOrder: [RFI] {
            func rank(_ r: RFI) -> Int { r.overdue ? 0 : (r.status == "Open" ? 1 : (r.status == "Answered" ? 2 : 3)) }
            return rfis.enumerated().sorted { a, b in
                rank(a.element) != rank(b.element) ? rank(a.element) < rank(b.element) : a.offset < b.offset
            }.map(\.element)
        }

        public var submittalsInOrder: [Submittal] {
            func rank(_ s: Submittal) -> Int { s.overdue ? 0 : (s.inReview ? 1 : (s.returned ? 2 : 3)) }
            return submittals.enumerated().sorted { a, b in
                rank(a.element) != rank(b.element) ? rank(a.element) < rank(b.element) : a.offset < b.offset
            }.map(\.element)
        }
    }

    public struct RFIDraft: Sendable, Equatable {
        public var project = ""
        public var subject = ""
        public var question = ""
        public var ball = "Architect"
        public var dueOn: String?
        public var costImpact = false
        public var scheduleImpact = false

        public init() {}

        public var problem: String? {
            if project.isEmpty { return "Pick the project." }
            if ProjectsScreens.clean(subject) == nil { return "Give the RFI a subject." }
            if ProjectsScreens.clean(question) == nil { return "Ask the question." }
            return nil
        }

        public func args(cc: String?) -> JSONValue? {
            guard problem == nil, let s = ProjectsScreens.clean(subject), let q = ProjectsScreens.clean(question) else { return nil }
            var a: [String: JSONValue] = ["p_project": .string(project), "p_subject": .string(s), "p_question": .string(q),
                                          "p_ball": .string(ball), "p_cost": .bool(costImpact), "p_schedule": .bool(scheduleImpact)]
            if let dueOn { a["p_due_on"] = .string(dueOn) }
            if let cc { a["p_cc"] = .string(cc) }
            return .object(a)
        }
    }

    public struct SubmittalDraft: Sendable, Equatable {
        public var project = ""
        public var spec = ""
        public var title = ""
        public var dueOn: String?

        public init() {}

        public var problem: String? {
            if project.isEmpty { return "Pick the project." }
            if ProjectsScreens.clean(spec) == nil { return "Give the spec section, like 08 71 00." }
            if ProjectsScreens.clean(title) == nil { return "Name the item." }
            return nil
        }

        public func args(cc: String?) -> JSONValue? {
            guard problem == nil, let sp = ProjectsScreens.clean(spec), let t = ProjectsScreens.clean(title) else { return nil }
            var a: [String: JSONValue] = ["p_project": .string(project), "p_spec": .string(sp), "p_title": .string(t)]
            if let dueOn { a["p_due_on"] = .string(dueOn) }
            if let cc { a["p_cc"] = .string(cc) }
            return .object(a)
        }
    }

    public static func answerArgs(id: String, answer: String, close: Bool) -> JSONValue? {
        guard let a = clean(answer) else { return nil }
        return .object(["p_id": .string(id), "p_answer": .string(a), "p_close": .bool(close)])
    }

    /// Recording a submittal review. "Submitted" logs the contractor's resubmittal as the next revision.
    public static func reviewArgs(id: String, status: String, note: String) -> JSONValue? {
        guard !status.isEmpty else { return nil }
        if status == "Revise and resubmit" || status == "Rejected", clean(note) == nil { return nil }
        var a: [String: JSONValue] = ["p_id": .string(id), "p_status": .string(status)]
        a["p_note"] = clean(note).map { .string($0) } ?? .null
        return .object(a)
    }

    /// The checks before an RFI answer is recorded, as a decision card.
    public static func answerCard(_ rfi: RFI, answer: String, close: Bool) -> CheckCard {
        var reasons: [CheckReason] = []
        if clean(answer) == nil {
            reasons.append(CheckReason(name: "Answer", ok: false, text: "There is no answer yet.", fix: "Write the design team's answer above."))
        } else {
            reasons.append(CheckReason(name: "Answer", ok: true, text: "It says what the design team answered."))
        }
        if let impacts = rfi.impacts {
            reasons.append(CheckReason(name: "Impact", ok: nil, text: impacts + ".",
                                       fix: "If it does, start a change order on the website so the budget follows."))
        }
        reasons.append(CheckReason(name: "Next", ok: true,
                                   text: close ? "It closes. Nobody owes anything more on it." : "The contractor gets the ball to build to the answer."))
        return card(title: close ? "Answer and close \(rfi.id)?" : "Record the answer to \(rfi.id)?",
                    lines: [CheckLine(label: "RFI", value: "\(rfi.id): \(rfi.subject)"), CheckLine(label: "Project", value: rfi.projectName)],
                    reasons: reasons, ready: "Ready to record", notReady: "Not ready to record")
    }

    public static func answerDecision(ready: Bool, close: Bool) -> Decision {
        var options: [Decision.Option] = []
        if ready {
            options.append(Decision.Option(choice: .approve, label: close ? "Answer and close" : "Record the answer",
                                           effect: close ? "Records the answer and closes the RFI." : "Records the answer. The contractor has the ball.",
                                           call: .answer_rfi))
        }
        options.append(Decision.Option(choice: .decline, label: "Not yet", effect: "Keeps it open. Nothing changes.", call: nil))
        return Decision(options: options, recommended: ready ? .approve : .decline, note: ready ? nil : "Write the answer, then record it.")
    }

    /// The checks before a submittal review is recorded, as a decision card.
    public static func reviewCard(_ submittal: Submittal, status: String, note: String) -> CheckCard {
        var reasons: [CheckReason] = []
        let returning = status == "Revise and resubmit" || status == "Rejected"
        if status.isEmpty {
            reasons.append(CheckReason(name: "Action", ok: false, text: "No action is picked.", fix: "Pick Approved, Approved as noted, Revise and resubmit or Rejected."))
        } else {
            reasons.append(CheckReason(name: "Action", ok: true, text: status + "."))
        }
        if returning && clean(note) == nil {
            reasons.append(CheckReason(name: "Comments", ok: false, text: "The contractor needs to know what to change.", fix: "Add your comments."))
        } else if status == "Approved as noted" && clean(note) == nil {
            reasons.append(CheckReason(name: "Comments", ok: nil, text: "Approved as noted, with no notes.", fix: "Add the notes the contractor must follow."))
        } else if clean(note) != nil {
            reasons.append(CheckReason(name: "Comments", ok: true, text: "Your comments go with it."))
        }
        if submittal.overdue {
            reasons.append(CheckReason(name: "Due", ok: nil, text: "The review was due \(day(submittal.dueOn)).", fix: "Record it today so the contractor can order."))
        }
        reasons.append(CheckReason(name: "Next", ok: true,
                                   text: returning ? "It goes back to the contractor to revise and resubmit." : "The district has it, and the contractor can go ahead."))
        return card(title: "Record the review of \(submittal.id)?",
                    lines: [CheckLine(label: "Submittal", value: "\(submittal.spec) \(submittal.title)"), CheckLine(label: "Project", value: submittal.projectName)],
                    reasons: reasons, ready: "Ready to record", notReady: "Not ready to record")
    }

    public static func reviewDecision(ready: Bool, status: String) -> Decision {
        var options: [Decision.Option] = []
        if ready {
            options.append(Decision.Option(choice: .approve, label: "Record: \(status)", effect: "Records the review as \(status.lowercased()).",
                                           call: .review_submittal))
        }
        options.append(Decision.Option(choice: .decline, label: "Not yet", effect: "Leaves it in review. Nothing changes.", call: nil))
        return Decision(options: options, recommended: ready ? .approve : .decline, note: ready ? nil : "Finish the review, then record it.")
    }

    static func card(title: String, lines: [CheckLine], reasons: [CheckReason], ready: String, notReady: String) -> CheckCard {
        let stops = reasons.filter { $0.ok == false }.count
        let looks = reasons.filter { $0.ok == nil }.count
        let tone = stops > 0 ? "bad" : (looks > 0 ? "warn" : "ok")
        let summary = stops > 0 ? "\(stops) of \(reasons.count) checks stopped."
            : (looks > 0 ? "\(looks) of \(reasons.count) checks need a look." : "All \(reasons.count) checks passed.")
        return CheckCard(title: title, lines: lines, verdict: stops > 0 ? notReady : ready, tone: tone, summary: summary, reasons: reasons)
    }

    // MARK: - Board report

    public struct ReportItem: Sendable, Equatable, Identifiable {
        public var id: Int
        public var on: String?
        public var project: String
        public var projectName: String
        public var ref: String
        public var description: String
        public var amount: Double
        public var boardAction: String?
    }

    public struct ReportSection: Sendable, Equatable, Identifiable {
        public var item: String
        public var title: String
        public var total: Double
        public var items: [ReportItem]
        public var id: String { item }
    }

    public struct BoardReport: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var months: [String]
        public var month: String?
        public var sections: [ReportSection]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            months = ProjectsScreens.rows(json["months"]).compactMap { $0.string }
            month = json["month"]?.string
            sections = ProjectsScreens.rows(json["sections"]).map { s in
                ReportSection(item: s["item"]?.string ?? "", title: s["title"]?.string ?? "", total: ProjectsScreens.num(s["total"]),
                              items: ProjectsScreens.rows(s["items"]).enumerated().map { i, r in
                                  ReportItem(id: i, on: r["on"]?.string, project: r["project"]?.text ?? "",
                                             projectName: r["project_name"]?.string ?? "", ref: r["ref"]?.text ?? "",
                                             description: r["description"]?.string ?? "", amount: ProjectsScreens.num(r["amount"]),
                                             boardAction: ProjectsScreens.text(r["board_action"]))
                              })
            }
        }

        /// "December 2026" for "2026-12-01".
        public static func monthWords(_ iso: String?) -> String {
            guard let iso else { return "" }
            let parts = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
            guard parts.count >= 2, (1...12).contains(parts[1]) else { return iso }
            let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
            return "\(names[parts[1] - 1]) \(parts[0])"
        }

        public var title: String { "Construction change orders and project budget adjustments, \(Self.monthWords(month))" }
    }

    public static let boardReportRule = "CV(LOCAL): the Superintendent reports all change orders and project budget adjustments to the Board each month as a written information report."

    public static func boardReportArgs(month: String?) -> JSONValue {
        guard let month, !month.isEmpty else { return .object([:]) }
        return .object(["p_month": .string(month)])
    }

    // MARK: - Funding

    public struct Program: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var kind: String
        public var electionDate: String?
        public var boardAction: String?
    }

    public struct Source: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var kind: String
        public var purpose: String?
        public var authorized: Double
        public var sold: Double
        public var budgeted: Double
        public var unsold: Double { max(authorized - sold, 0) }
    }

    public struct Sale: Sendable, Equatable, Identifiable {
        public var id: String
        public var fund: String
        public var saleDate: String?
        public var par: Double
        public var note: String?
    }

    public struct Funding: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var recordSale: String
        public var programs: [Program]
        public var sources: [Source]
        public var sales: [Sale]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            recordSale = json["record_sale"]?.string ?? "Recording a bond sale is a Business and Finance step. Open it on the website to do this."
            programs = ProjectsScreens.rows(json["programs"]).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return Program(id: id, name: p["name"]?.string ?? id, kind: p["kind"]?.string ?? "",
                               electionDate: p["election_date"]?.string, boardAction: ProjectsScreens.text(p["board_action"]))
            }
            sources = ProjectsScreens.rows(json["sources"]).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return Source(id: id, name: s["name"]?.string ?? id, kind: s["kind"]?.string ?? "", purpose: ProjectsScreens.text(s["purpose"]),
                              authorized: ProjectsScreens.num(s["authorized"]), sold: ProjectsScreens.num(s["sold"]),
                              budgeted: ProjectsScreens.num(s["budgeted"]))
            }
            sales = ProjectsScreens.rows(json["sales"]).compactMap { b in
                guard let id = b["id"]?.text else { return nil }
                return Sale(id: id, fund: b["funding_source"]?.text ?? "", saleDate: b["sale_date"]?.string,
                            par: ProjectsScreens.num(b["par"]), note: ProjectsScreens.text(b["note"]))
            }
        }
    }

    // MARK: - After a save

    /// What the phone says after one of the stack's own functions answers.
    public static func saved(_ json: JSONValue, done: String) -> (ok: Bool, words: String) {
        if json["allowed"]?.bool == true {
            if let id = json["id"]?.text, !id.isEmpty { return (true, "\(id): \(done)") }
            return (true, done)
        }
        return (false, refusal(json, "K12 Stack did not save it. Try again, or open it on the website."))
    }
}
