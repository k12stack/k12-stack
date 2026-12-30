import Foundation

// The Human Resources screens on the phone (0290): the website's Overview, People, Positions, Hiring, Credentials,
// Clearances, Calendars, Pay rates, Leave, Substitutes, Time, Kiosk, Relations, Onboarding, My HR, Jobs and My hiring.
// Each screen reads one server function that returns only what the same person sees on the website (hr_app_overview
// and the rest, or the website's own my_hr, my_leave, my_time, my_relations, internal_jobs and hr_subs). Every change
// goes through the function the website calls for that screen, which checks again who may. Entering or approving a
// pay rate and saving a work calendar change what people are paid, so they stay on the website. Nothing here goes to
// Siri, Spotlight or a widget: it is about people. This file only reads the server's answers and builds the arguments.

public enum HRScreens {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option

    /// Said wherever a pay change would be made.
    public static let payOnWebsite = "Entering or approving a pay rate changes what someone is paid, so it's done on the website, where the district keeps its tighter security for pay."
    /// Said on Work calendars.
    public static let calendarOnWebsite = "A work calendar sets contract days and paydays, which change what people are paid, so it's added or replaced on the website."

    // MARK: Forms

    /// A form the website asks in a dialog: its fields, what it says first, and the stack's own call.
    public struct Form {
        public let title: String
        public var intro: String
        public let fields: [Field]
        public var submit: String
        /// Said before anything runs, for a step that ends, cancels or reaches people.
        public var confirm: String?
        public let steps: ([String: String]) -> [Step]?
        public var done: (JSONValue) -> String

        public init(_ title: String, intro: String = "", fields: [Field] = [], submit: String = "Save", confirm: String? = nil,
                    steps: @escaping ([String: String]) -> [Step]?, done: @escaping (JSONValue) -> String = { _ in "Saved." }) {
            self.title = title
            self.intro = intro
            self.fields = fields
            self.submit = submit
            self.confirm = confirm
            self.steps = steps
            self.done = done
        }

        /// The calls this form makes with these answers, or nil while a required answer is missing.
        public func calls(_ values: [String: String]) -> [Step]? {
            guard SafetyScreens.missing(fields, values).isEmpty else { return nil }
            return steps(values)
        }
    }

    /// One call with no answers to give, such as Verify or Approve.
    static func one(_ call: ServerCall, _ args: [String: JSONValue]) -> ([String: String]) -> [Step]? {
        { _ in [Step(call, .object(args))] }
    }

    // MARK: Reading the server's answers

    static func text(_ json: JSONValue?) -> String? {
        let t = (json?.string ?? json?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    static func id(_ json: JSONValue?) -> String? {
        if let s = json?.string, !s.isEmpty { return s }
        if case let .number(n)? = json { return String(Int64(n)) }
        return nil
    }

    static func number(_ json: JSONValue?) -> Double? {
        if let n = json?.number { return n }
        if let s = json?.string { return Double(s) }
        return nil
    }

    static func int(_ json: JSONValue?) -> Int { Int(number(json) ?? 0) }

    static func flag(_ json: JSONValue?) -> Bool { json?.bool ?? false }

    static func words(_ json: JSONValue?) -> [String] { (json?.array ?? []).compactMap { $0.string } }

    /// [{value, label}] or a list of words, as choices.
    static func options(_ json: JSONValue?) -> [Option] { SafetyScreens.options(json) }

    /// The website's people picker: "Name · DEMO-0019".
    public static func people(_ json: JSONValue?) -> [Option] {
        (json?.array ?? []).compactMap { row in
            guard let id = id(row["id"]) else { return nil }
            let name = text(row["name"]) ?? "Someone"
            if let eid = text(row["employee_id"]) { return Option(id, "\(name) · \(eid)") }
            return Option(id, name)
        }
    }

    /// Nil when the server took the change; otherwise its reason.
    public static func refusal(_ reply: JSONValue) -> String? { SafetyScreens.refusal(reply) }

    // MARK: Words

    /// "Dec 31, 2026", or "" when there is no day.
    public static func day(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        return PlainDay.words(iso)
    }

    /// "Dec 19, 2026, 12:15 PM".
    public static func moment(_ timestamp: String?) -> String {
        guard let timestamp, !timestamp.isEmpty else { return "" }
        return SafetyScreens.moment(timestamp)
    }

    /// "1 day", "2.5 days", "0.25 days", as the website counts them.
    public static func days(_ n: Double) -> String {
        let whole = n.rounded() == n
        let shown = whole ? String(Int64(n)) : trimmed(String(format: "%.2f", n))
        return "\(shown) day\(n == 1 ? "" : "s")"
    }

    /// "39.9", "40", "0.08": hours without trailing zeros.
    public static func hours(_ n: Double) -> String { trimmed(String(format: "%.2f", n)) }

    static func trimmed(_ s: String) -> String {
        guard s.contains(".") else { return s }
        var t = s
        while t.hasSuffix("0") { t.removeLast() }
        if t.hasSuffix(".") { t.removeLast() }
        return t
    }

    /// "$1,028.50".
    public static func cents(_ amount: Double) -> String { MaintenanceScreens.cents(amount) }

    /// "$52,000".
    public static func dollars(_ amount: Double) -> String { MaintenanceScreens.dollars(amount) }

    /// "1 employee", "3 employees".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }

    /// "ok", "warn", "bad" or "" for a credential's state, as the website colours it.
    public static func credentialTone(_ status: String) -> String {
        switch status {
        case "Active", "No expiration": return "ok"
        case "Expiring": return "warn"
        case "Critical", "Expired": return "bad"
        default: return ""
        }
    }

    /// The tone of a stage or status word, as the website's pills colour it.
    public static func statusTone(_ status: String) -> String {
        let s = status.lowercased()
        if ["closed", "acknowledged", "approved", "granted", "hired", "open", "filled", "recommended", "cleared", "not listed", "active"]
            .contains(where: { s == $0 || s.hasPrefix($0 + " ") }) { return "ok" }
        if ["not approved", "denied", "rescinded", "returned", "listed", "do not use", "not selected", "withdrawn", "cancelled", "expired"]
            .contains(s) { return "bad" }
        if ["requested", "pending", "submitted", "level", "new", "recommended", "draft", "screening", "review", "offer", "interview", "needs review", "issued"]
            .contains(where: { s.contains($0) }) { return "warn" }
        return ""
    }

    /// A day and a clock time on the phone, "2026-12-21" and "15:30", as the server's moment.
    public static func moment(day: String, time: String, in zone: TimeZone = .current) -> String? {
        let d = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        let t = time.split(separator: ":").compactMap { Int($0) }
        guard d.count == 3, t.count >= 2 else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        guard let date = cal.date(from: DateComponents(year: d[0], month: d[1], day: d[2], hour: t[0], minute: t[1])) else { return nil }
        return SafetyScreens.timestamp(date)
    }

    /// An explainer's lines (pay_explainer, leave_explainer, timesheet_explainer), or the server's reason.
    public static func explained(_ reply: JSONValue) -> [String] {
        if let reason = refusal(reply) { return [reason] }
        let lines = words(reply["lines"])
        return lines.isEmpty ? ["Nothing to explain yet."] : lines
    }

    static func answer(_ v: [String: String], _ name: String) -> String? { SafetyScreens.answer(v, name) }
    static func opt(_ v: [String: String], _ name: String) -> JSONValue { SafetyScreens.opt(HRScreens.answer(v, name)) }
    static func amount(_ v: [String: String], _ name: String) -> JSONValue {
        guard let a = HRScreens.answer(v, name), let n = Double(a.replacingOccurrences(of: ",", with: "")) else { return .null }
        return .number(n)
    }
    static func yes(_ v: [String: String], _ name: String) -> Bool { HRScreens.answer(v, name) == "Yes" }

    static let yesNo: Field.Kind = .choice([Option("No"), Option("Yes")])

    // MARK: - Overview

    public struct Attention: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var credential: String
        public var expires: String?
        public var daysLeft: Int?
        public var status: String
    }

    public struct CalendarLine: Sendable, Equatable, Identifiable {
        public var code: String
        public var name: String
        public var schoolYear: String
        public var contractDays: Int
        public var checks: Int
        public var nextPay: String?
        public var id: String { code + schoolYear }
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var scope: String
        public var employees: Int
        public var noContract: Int
        public var positions: Int
        public var vacant: Int
        public var missingCredential: Int
        public var notAllowed: Int
        public var expiring: Int
        public var critical: Int
        public var expired: Int
        public var payRatesWaiting: Int
        public var onboardingOpen: Int
        public var leaveWaiting: Int
        public var attention: [Attention]
        public var calendars: [CalendarLine]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            scope = HRScreens.text(json["scope"]) ?? "district"
            employees = HRScreens.int(json["employees"])
            noContract = HRScreens.int(json["no_contract"])
            positions = HRScreens.int(json["positions"])
            vacant = HRScreens.int(json["vacant"])
            missingCredential = HRScreens.int(json["missing_credential"])
            notAllowed = HRScreens.int(json["not_allowed"])
            expiring = HRScreens.int(json["expiring"])
            critical = HRScreens.int(json["critical"])
            expired = HRScreens.int(json["expired"])
            payRatesWaiting = HRScreens.int(json["pay_rates_waiting"])
            onboardingOpen = HRScreens.int(json["onboarding_open"])
            leaveWaiting = HRScreens.int(json["leave_waiting"])
            attention = (json["attention"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                return Attention(id: id, name: HRScreens.text(row["name"]) ?? "", credential: HRScreens.text(row["credential"]) ?? "Credential",
                                 expires: HRScreens.text(row["expires"]), daysLeft: HRScreens.number(row["days_left"]).map { Int($0) },
                                 status: HRScreens.text(row["status"]) ?? "")
            }
            calendars = (json["calendars"]?.array ?? []).compactMap { row in
                guard let code = HRScreens.text(row["code"]) else { return nil }
                return CalendarLine(code: code, name: HRScreens.text(row["name"]) ?? "", schoolYear: HRScreens.text(row["school_year"]) ?? "",
                                    contractDays: HRScreens.int(row["contract_days"]), checks: HRScreens.int(row["checks"]),
                                    nextPay: HRScreens.text(row["next_pay"]))
            }
        }

        public var isMine: Bool { scope == "mine" }

        public var purpose: String {
            isMine
                ? "Your own record and your staff's. Human Resources sees the whole district."
                : "People, positions, pay and credential compliance. HR sets calendars and pay rates; payroll in Business and Finance pays them."
        }

        /// Who's on first: what waits and who takes it next.
        public var nextWords: String {
            var out: [String] = []
            if leaveWaiting > 0 {
                out.append("\(HRScreens.count(leaveWaiting, "leave request waits", "leave requests wait")) for a decision by the supervisor or HR.")
            }
            if expired > 0 {
                out.append("\(HRScreens.count(expired, "credential has", "credentials have")) expired: HR follows up with the employee.")
            }
            if notAllowed > 0 {
                out.append("\(HRScreens.count(notAllowed, "teacher is", "teachers are")) missing a certificate the law requires (TEC 21.0032).")
            }
            if payRatesWaiting > 0 {
                out.append("\(HRScreens.count(payRatesWaiting, "pay rate waits", "pay rates wait")) for approval on the website.")
            }
            if onboardingOpen > 0 {
                out.append("\(HRScreens.count(onboardingOpen, "onboarding item is", "onboarding items are")) still open.")
            }
            return out.isEmpty ? "Nothing is waiting on Human Resources." : out.joined(separator: " ")
        }
    }

    // MARK: - People

    public struct CredentialLine: Sendable, Equatable, Hashable {
        public var credential: String
        public var expires: String?
        public var status: String
        public var verified: Bool
    }

    public struct CheckLine: Sendable, Equatable, Hashable {
        public var kind: String?
        public var checkedOn: String?
        public var result: String
    }

    public struct ContractLine: Sendable, Equatable, Hashable {
        public var type: String
        public var starts: String?
        public var ends: String?
        public var boardDate: String?
        public var boardAction: String?

        /// "Aug 1, 2026 to Jul 31, 2027".
        public var spanWords: String {
            HRScreens.day(starts) + (ends.map { " to \(HRScreens.day($0))" } ?? "")
        }

        /// "Board Jun 18, 2026 · Item 7.B".
        public var boardWords: String {
            [boardDate.map { "Board \(HRScreens.day($0))" }, boardAction].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct PayLine: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var effective: String?
        public var contractAmount: Double?
        public var checkAmount: Double?
        public var checks: Int
        public var status: String

        /// "$24,684.00 this year · $1,028.50 × 24".
        public var words: String {
            var parts: [String] = []
            if let contractAmount { parts.append("\(HRScreens.cents(contractAmount)) this year") }
            if let checkAmount { parts.append("\(HRScreens.cents(checkAmount)) × \(checks)") }
            return parts.joined(separator: " · ")
        }
    }

    public struct Employee: Sendable, Equatable, Identifiable, Hashable {
        public var person: String
        public var name: String
        public var employeeID: String?
        public var title: String?
        public var positionCode: String?
        public var positionTitle: String?
        public var campus: String?
        public var supervisor: String?
        public var hireDate: String?
        public var employmentType: String?
        public var payType: String?
        public var flsa: String?
        public var status: String
        public var lastDay: String?
        public var contractType: String?
        public var contractEnds: String?
        public var clearedOn: String?
        public var registryCheckedOn: String?
        public var credentialsDue: Int
        public var onboardingOpen: Int
        public var credentials: [CredentialLine]
        public var clearances: [CheckLine]
        public var registry: [CheckLine]
        public var contracts: [ContractLine]
        public var pay: [PayLine]
        public var id: String { person }

        init?(json: JSONValue) {
            guard let person = HRScreens.id(json["person"]) else { return nil }
            self.person = person
            name = HRScreens.text(json["name"]) ?? "Employee"
            employeeID = HRScreens.text(json["employee_id"])
            title = HRScreens.text(json["title"])
            positionCode = HRScreens.text(json["position_code"])
            positionTitle = HRScreens.text(json["position_title"])
            campus = HRScreens.text(json["campus"])
            supervisor = HRScreens.text(json["supervisor"])
            hireDate = HRScreens.text(json["hire_date"])
            employmentType = HRScreens.text(json["employment_type"])
            payType = HRScreens.text(json["pay_type"])
            flsa = HRScreens.text(json["flsa"])
            status = HRScreens.text(json["status"]) ?? "Active"
            lastDay = HRScreens.text(json["last_day"])
            contractType = HRScreens.text(json["contract_type"])
            contractEnds = HRScreens.text(json["contract_ends"])
            clearedOn = HRScreens.text(json["cleared_on"])
            registryCheckedOn = HRScreens.text(json["registry_checked_on"])
            credentialsDue = HRScreens.int(json["credentials_due"])
            onboardingOpen = HRScreens.int(json["onboarding_open"])
            credentials = (json["credentials"]?.array ?? []).map {
                CredentialLine(credential: HRScreens.text($0["credential"]) ?? "Credential", expires: HRScreens.text($0["expires"]),
                               status: HRScreens.text($0["status"]) ?? "", verified: HRScreens.flag($0["verified"]))
            }
            clearances = (json["clearances"]?.array ?? []).map {
                CheckLine(kind: HRScreens.text($0["kind"]), checkedOn: HRScreens.text($0["checked_on"]), result: HRScreens.text($0["result"]) ?? "")
            }
            registry = (json["registry"]?.array ?? []).map {
                CheckLine(kind: nil, checkedOn: HRScreens.text($0["checked_on"]), result: HRScreens.text($0["result"]) ?? "")
            }
            contracts = (json["contracts"]?.array ?? []).map {
                ContractLine(type: HRScreens.text($0["contract_type"]) ?? "Contract", starts: HRScreens.text($0["starts"]),
                             ends: HRScreens.text($0["ends"]), boardDate: HRScreens.text($0["board_date"]),
                             boardAction: HRScreens.text($0["board_action"]))
            }
            pay = (json["pay"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                return PayLine(id: id, effective: HRScreens.text(row["effective"]), contractAmount: HRScreens.number(row["contract_amount"]),
                               checkAmount: HRScreens.number(row["check_amount"]), checks: HRScreens.int(row["checks"]),
                               status: HRScreens.text(row["status"]) ?? "")
            }
        }

        public var isGone: Bool { status == "Terminated" }

        /// "Teacher, Grade 4 (T-104) · Riverbend Elementary".
        public var positionWords: String {
            guard let positionTitle else { return "No position" }
            var w = positionTitle
            if let positionCode { w += " (\(positionCode))" }
            if let campus, !campus.isEmpty { w += " · \(campus)" }
            return w
        }

        /// What needs attention next, in plain words.
        public var nextWords: String {
            if isGone { return lastDay.map { "Left the district. Last day \(HRScreens.day($0))." } ?? "Left the district." }
            var out: [String] = []
            if contractType == nil { out.append("No contract is recorded. HR records it here.") }
            if credentialsDue > 0 { out.append("\(HRScreens.count(credentialsDue, "credential is", "credentials are")) due within 90 days.") }
            if clearedOn == nil { out.append("No cleared fingerprint check is on file (TEC 22.0831, 22.0833).") }
            if onboardingOpen > 0 { out.append("\(HRScreens.count(onboardingOpen, "onboarding item is", "onboarding items are")) open.") }
            return out.isEmpty ? "Nothing needs attention." : out.joined(separator: " ")
        }
    }

    public struct PeopleScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var contractTypes: [String]
        public var people: [Employee]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            contractTypes = HRScreens.words(json["contract_types"])
            people = (json["people"]?.array ?? []).compactMap { Employee(json: $0) }
        }
    }

    /// The website's "Record a contract" (save_contract, HR's, by the person).
    public static func contractForm(_ e: Employee, types: [String]) -> Form {
        Form("Contract: \(e.name)",
             intro: "Probationary, term and continuing contracts are Chapter 21 contracts: a suspension without pay or a termination goes to the Board (TEC 21.104, 21.156, 21.211). A new contract ends the one before it.",
             fields: [
                Field("t", "Type", .choice(types.map { Option($0) }), required: true),
                Field("s", "Starts", .date, required: true),
                Field("e", "Ends", .date, help: "Required for probationary and term contracts."),
                Field("bd", "Board meeting", .date),
                Field("ba", "Board action (agenda item or minutes)"),
                Field("n", "Note", .longText),
             ],
             steps: { v in
                 guard let type = HRScreens.answer(v, "t"), let starts = HRScreens.answer(v, "s") else { return nil }
                 return [Step(.save_contract, .object([
                     "p_person": .string(e.person), "p_type": .string(type), "p_starts": .string(starts),
                     "p_ends": HRScreens.opt(v, "e"), "p_board_date": HRScreens.opt(v, "bd"), "p_board_action": HRScreens.opt(v, "ba"), "p_note": HRScreens.opt(v, "n"),
                 ]))]
             },
             done: { _ in "Contract recorded." })
    }

    // MARK: - Positions

    public struct Position: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var code: String
        public var title: String
        public var status: String
        public var campus: String?
        public var calendarCode: String?
        public var account: String?
        public var payGrade: String?
        public var credential: String?
        public var subjectArea: String?
        public var gradeBand: String?
        public var holder: String?
        public var holderName: String?
        public var holderSince: String?
        public var missingCredential: Bool
        public var certStatus: String?
        public var certReason: String?
        public var certException: String?
        public var certExceptionUntil: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]), let code = HRScreens.text(json["code"]) else { return nil }
            self.id = id
            self.code = code
            title = HRScreens.text(json["title"]) ?? code
            status = HRScreens.text(json["status"]) ?? ""
            campus = HRScreens.text(json["campus"])
            calendarCode = HRScreens.text(json["calendar_code"])
            account = HRScreens.text(json["account"])
            payGrade = HRScreens.text(json["pay_grade"])
            credential = HRScreens.text(json["credential"])
            subjectArea = HRScreens.text(json["subject_area"])
            gradeBand = HRScreens.text(json["grade_band"])
            holder = HRScreens.id(json["holder"])
            holderName = HRScreens.text(json["holder_name"])
            holderSince = HRScreens.text(json["holder_since"])
            missingCredential = HRScreens.flag(json["missing_credential"])
            certStatus = HRScreens.text(json["cert_status"])
            certReason = HRScreens.text(json["cert_reason"])
            certException = HRScreens.text(json["cert_exception"])
            certExceptionUntil = HRScreens.text(json["cert_exception_until"])
        }

        public var isVacant: Bool { holder == nil }

        /// "Ana Ruiz, since Aug 10, 2026" or "Vacant".
        public var heldWords: String {
            guard let holderName else { return "Vacant" }
            return holderSince.map { "\(holderName), since \(HRScreens.day($0))" } ?? holderName
        }

        /// "Missing certificate: not allowed", or the position's status.
        public var stateWords: String {
            guard missingCredential else { return status }
            switch certStatus {
            case "Not allowed": return "Missing certificate: not allowed"
            case "Allowed": return "Missing certificate: allowed"
            default: return "Missing certificate: check"
            }
        }

        public var tone: String {
            guard missingCredential else { return status == "Vacant" ? "warn" : "" }
            return certStatus == "Allowed" ? "ok" : (certStatus == "Not allowed" ? "bad" : "warn")
        }
    }

    public struct PositionsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var count: Int
        public var filled: Int
        public var vacant: Int
        public var missingCredential: Int
        public var positions: [Position]
        public var subjects: [String]
        public var gradeBands: [String]
        public var exceptions: [String]
        public var campuses: [Option]
        public var accounts: [Option]
        public var calendars: [String]
        public var credentialTypes: [Option]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            count = HRScreens.int(json["count"])
            filled = HRScreens.int(json["filled"])
            vacant = HRScreens.int(json["vacant"])
            missingCredential = HRScreens.int(json["missing_credential"])
            positions = (json["positions"]?.array ?? []).compactMap { Position(json: $0) }
            subjects = HRScreens.words(json["subjects"])
            gradeBands = HRScreens.words(json["grade_bands"])
            exceptions = HRScreens.words(json["exceptions"])
            campuses = HRScreens.options(json["campuses"])
            accounts = HRScreens.options(json["accounts"])
            calendars = HRScreens.words(json["calendars"])
            credentialTypes = HRScreens.options(json["credential_types"])
            people = HRScreens.people(json["people"])
        }
    }

    public static func subjectForm(_ p: Position, _ s: PositionsScreen) -> Form {
        Form("Subject and grades: \(p.code)",
             intro: "Reading, mathematics, science and social studies are the foundation subjects. K-5 reading and mathematics teachers must hold the certificate from 2026-2027 (TEC 21.0032).",
             fields: [
                Field("s", "Subject", .choice(s.subjects.map { Option($0) }), value: p.subjectArea),
                Field("g", "Grades", .choice(s.gradeBands.map { Option($0) }), value: p.gradeBand),
             ],
             steps: { v in [Step(.set_position_subject, .object(["p_code": .string(p.code), "p_subject": HRScreens.opt(v, "s"), "p_grade_band": HRScreens.opt(v, "g")]))] })
    }

    public static func exceptionForm(_ p: Position, _ s: PositionsScreen) -> Form {
        Form("Permit or waiver: \(p.holderName ?? p.code)",
             intro: "It covers this person in this position and ends when they leave it. The position still shows as missing the certificate.",
             fields: [
                Field("x", "What covers this assignment", .choice(s.exceptions.map { Option($0) }), help: "None clears it.", value: p.certException),
                Field("u", "Good through", .date, value: p.certExceptionUntil),
                Field("n", "Where it is on file (board action or approval)"),
             ],
             steps: { v in [Step(.record_cert_exception, .object(["p_position_code": .string(p.code), "p_exception": HRScreens.opt(v, "x"),
                                                                 "p_until": HRScreens.opt(v, "u"), "p_note": HRScreens.opt(v, "n")]))] })
    }

    public static func addPositionForm(_ s: PositionsScreen) -> Form {
        Form("Add a position",
             fields: [
                Field("c", "Position number", required: true),
                Field("t", "Title", required: true),
                Field("l", "Campus", .choice(s.campuses), help: "None is the central office."),
                Field("cal", "Work calendar", .choice(s.calendars.map { Option($0) })),
                Field("a", "Account that pays it", .choice(s.accounts)),
                Field("cr", "Requires (TEC 21.003)", .choice(s.credentialTypes)),
                Field("g", "Pay grade"),
                Field("b", "Reports to position", .choice(s.positions.map { Option($0.code, "\($0.code) \($0.title)") })),
             ],
             submit: "Save position",
             steps: { v in
                 guard let code = HRScreens.answer(v, "c"), let title = HRScreens.answer(v, "t") else { return nil }
                 return [Step(.save_position, .object([
                     "p_code": .string(code), "p_title": .string(title), "p_campus_key": HRScreens.opt(v, "l"), "p_calendar_code": HRScreens.opt(v, "cal"),
                     "p_account_key": HRScreens.opt(v, "a"), "p_credential_type": HRScreens.opt(v, "cr"), "p_pay_grade": HRScreens.opt(v, "g"), "p_reports_to_code": HRScreens.opt(v, "b"),
                 ]))]
             },
             done: { _ in "Position saved." })
    }

    public static func hireForm(_ s: PositionsScreen) -> Form {
        Form("Hire into a position",
             intro: "A cleared fingerprint check (TEC 22.0831, 22.0833) and a Do Not Hire Registry check (TEC 22A.151) must be on file. The person must already be in K12 Stack; someone who worked here before is in the list, marked left, and is hired again on their own record.",
             fields: [
                Field("p", "Person", .choice(s.people), required: true),
                Field("c", "Vacant position", .choice(s.positions.filter(\.isVacant).map { Option($0.code, "\($0.code) \($0.title)") }), required: true),
                Field("s", "Start date", .date, required: true),
                Field("e", "Employment", .choice(["Full time", "Part time", "Substitute", "Temporary"].map { Option($0) }), required: true, value: "Full time"),
                Field("t", "Pay type", .choice([Option("Salaried"), Option("Hourly")]), required: true, value: "Salaried"),
                Field("x", "FLSA", .choice([Option("Exempt"), Option("Nonexempt")]), required: true, value: "Exempt"),
             ],
             submit: "Hire",
             confirm: "This hires the person into the position. Payroll is told; Technology isn't.",
             steps: { v in
                 guard let person = HRScreens.answer(v, "p"), let code = HRScreens.answer(v, "c"), let starts = HRScreens.answer(v, "s") else { return nil }
                 return [Step(.hire_employee, .object([
                     "p_person": .string(person), "p_position_code": .string(code), "p_starts": .string(starts),
                     "p_employment_type": HRScreens.opt(v, "e"), "p_pay_type": HRScreens.opt(v, "t"), "p_flsa": HRScreens.opt(v, "x"),
                 ]))]
             },
             done: { r in HRScreens.text(r["warning"]) ?? "Hired. Payroll was told. Ask Technology to set up their accounts." })
    }

    // MARK: - Hiring

    public struct Posting: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var jobNo: String
        public var title: String
        public var campus: String?
        public var category: String?
        public var status: String
        public var visibility: String?
        public var closesOn: String?
        public var hiringManager: String?
        public var applicants: Int

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            jobNo = HRScreens.text(json["job_no"]) ?? ""
            title = HRScreens.text(json["title"]) ?? "Job"
            campus = HRScreens.text(json["campus"])
            category = HRScreens.text(json["category"])
            status = HRScreens.text(json["status"]) ?? ""
            visibility = HRScreens.text(json["visibility"])
            closesOn = HRScreens.text(json["closes_on"])
            hiringManager = HRScreens.text(json["hiring_manager"])
            applicants = HRScreens.int(json["applicants"])
        }

        /// "Employees and public", "Employees only" or "Public".
        public var whoMayApply: String {
            switch visibility {
            case "Both": return "Employees and public"
            case "Internal": return "Employees only"
            default: return "Public"
            }
        }

        public var closesWords: String { closesOn.map { "Closes \(HRScreens.day($0))" } ?? "Open until filled" }

        /// "Riverbend Elementary · Employees only · Hiring manager Renee Castillo · Closes Jan 8, 2027".
        public var moreWords: String {
            var out: [String] = []
            if let campus { out.append(campus) }
            out.append(whoMayApply)
            if let hiringManager { out.append("Hiring manager \(hiringManager)") }
            out.append(closesWords)
            return out.joined(separator: " · ")
        }
    }

    public struct Applicant: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var appNo: String
        public var name: String
        public var job: String?
        public var status: String
        public var rating: Int?
        public var meetsMinimum: Bool?
        public var isEmployee: Bool
        public var knockout: Bool
        public var submittedAt: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            appNo = HRScreens.text(json["app_no"]) ?? ""
            name = HRScreens.text(json["name"]) ?? "Applicant"
            job = HRScreens.text(json["job"])
            status = HRScreens.text(json["status"]) ?? ""
            rating = HRScreens.number(json["rating"]).map { Int($0) }
            meetsMinimum = json["meets_minimum"]?.bool
            isEmployee = HRScreens.flag(json["internal"])
            knockout = HRScreens.flag(json["knockout"])
            submittedAt = HRScreens.text(json["submitted_at"])
        }

        /// "Employee · Below minimum", the website's flags.
        public var flagWords: String {
            var out: [String] = []
            if isEmployee { out.append("Employee") }
            if knockout { out.append("Screening question") }
            if meetsMinimum == false { out.append("Below minimum") }
            return out.joined(separator: " · ")
        }

        /// Who has the applicant next, by stage.
        public var nextWords: String {
            switch status {
            case "Submitted", "HR screening": return "HR screens the application next."
            case "Manager review": return "The hiring manager reviews it next."
            case "Interview": return "The interview panel meets the candidate."
            case "References": return "References are checked before anyone is recommended."
            case "Recommended": return "HR makes the offer next."
            case "Offer": return "The candidate answers the offer."
            case "Hired": return "Hired."
            default: return "Closed."
            }
        }
    }

    public struct JobDescription: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var code: String
        public var title: String
        public var version: Int
        public var category: String?
        public var flsa: String?
        public var payGrade: String?
        public var status: String
        public var credential: String?
        public var positions: Int

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            code = HRScreens.text(json["code"]) ?? ""
            title = HRScreens.text(json["title"]) ?? "Job description"
            version = HRScreens.int(json["version"])
            category = HRScreens.text(json["category"])
            flsa = HRScreens.text(json["flsa"])
            payGrade = HRScreens.text(json["pay_grade"])
            status = HRScreens.text(json["status"]) ?? ""
            credential = HRScreens.text(json["credential"])
            positions = HRScreens.int(json["positions"])
        }

        /// "Instruction · Elementary teaching certificate · Exempt · Grade T1 · 3 positions".
        public var moreWords: String {
            var out = [category, credential, flsa, payGrade.map { "Grade \($0)" }].compactMap { $0 }
            out.append(HRScreens.count(positions, "position", "positions"))
            return out.joined(separator: " · ")
        }
    }

    /// The website's stage order.
    public static let stages = ["Submitted", "HR screening", "Manager review", "Interview", "References", "Recommended", "Offer", "Hired",
                                "Not selected", "Withdrawn"]

    public struct HiringScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canApprove: Bool
        public var openPostings: Int
        public var pendingPostings: Int
        public var newApplications: Int
        public var managerReview: Int
        public var interviewsThisWeek: Int
        public var offers: Int
        public var hired: Int
        public var affidavitsToReview: Int?
        public var postings: [Posting]
        public var applicants: [Applicant]
        public var jobDescriptions: [JobDescription]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canApprove = HRScreens.flag(json["can_approve"])
            openPostings = HRScreens.int(json["open_postings"])
            pendingPostings = HRScreens.int(json["pending_postings"])
            newApplications = HRScreens.int(json["new_applications"])
            managerReview = HRScreens.int(json["manager_review"])
            interviewsThisWeek = HRScreens.int(json["interviews_this_week"])
            offers = HRScreens.int(json["offers"])
            hired = HRScreens.int(json["hired"])
            affidavitsToReview = HRScreens.number(json["affidavits_to_review"]).map { Int($0) }
            postings = (json["postings"]?.array ?? []).compactMap { Posting(json: $0) }
            applicants = (json["applicants"]?.array ?? []).compactMap { Applicant(json: $0) }
            jobDescriptions = (json["job_descriptions"]?.array ?? []).compactMap { JobDescription(json: $0) }
        }
    }

    public static func approveDescriptionForm(_ d: JobDescription) -> Form {
        Form("Approve \(d.title)", intro: "Version \(d.version). Once approved, postings and positions can use it.",
             submit: "Approve", confirm: "Approve \(d.code) \(d.title), version \(d.version)?",
             steps: one(.approve_job_description, ["p_id": .string(d.id)]), done: { _ in "Approved." })
    }

    // MARK: - Credentials

    public struct Credential: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var employeeID: String?
        public var credential: String
        public var number: String?
        public var expires: String?
        public var daysLeft: Int?
        public var status: String
        public var verified: Bool

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            employeeID = HRScreens.text(json["employee_id"])
            credential = HRScreens.text(json["credential"]) ?? "Credential"
            number = HRScreens.text(json["number"])
            expires = HRScreens.text(json["expires"])
            daysLeft = HRScreens.number(json["days_left"]).map { Int($0) }
            status = HRScreens.text(json["status"]) ?? ""
            verified = HRScreens.flag(json["verified"])
        }

        public var needsAttention: Bool { ["Expired", "Critical", "Expiring"].contains(status) }

        /// "Expires Jan 4, 2027 (14 days)", "Expired Dec 1, 2026", "Does not expire".
        public var expiresWords: String {
            guard let expires else { return "Does not expire" }
            if status == "Expired" { return "Expired \(HRScreens.day(expires))" }
            if let daysLeft { return "Expires \(HRScreens.day(expires)) (\(HRScreens.count(daysLeft, "day", "days")))" }
            return "Expires \(HRScreens.day(expires))"
        }
    }

    public struct CredentialType: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var kind: String
        public var renewYears: Int?
        public var cpeHours: Int?
        public var basis: String?
        public var sbec: Bool
        public var active: Bool

        public var renewWords: String { renewYears.map { "Renews every \($0) years" } ?? "Never renews" }

        /// "Certificate. Renews every 5 years, 150 CPE hours."
        public var detailWords: String {
            var w = "\(kind). \(renewWords)"
            if let cpeHours { w += ", \(cpeHours) CPE hours" }
            return w + "."
        }

        /// The law or policy behind it, and whether it is an SBEC certificate.
        public var moreWords: String {
            var out: [String] = []
            if let basis { out.append(basis) }
            if kind == "Certificate" { out.append(sbec ? "SBEC certificate" : "Not an SBEC certificate") }
            return out.joined(separator: " · ")
        }
    }

    public struct CredentialsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var credentials: [Credential]
        public var types: [CredentialType]
        public var kinds: [String]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            credentials = (json["credentials"]?.array ?? []).compactMap { Credential(json: $0) }
            types = (json["types"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.text(row["id"]) else { return nil }
                return CredentialType(id: id, name: HRScreens.text(row["name"]) ?? id, kind: HRScreens.text(row["kind"]) ?? "",
                                      renewYears: HRScreens.number(row["renew_years"]).map { Int($0) },
                                      cpeHours: HRScreens.number(row["cpe_hours"]).map { Int($0) }, basis: HRScreens.text(row["basis"]),
                                      sbec: HRScreens.flag(row["sbec"]), active: row["active"]?.bool ?? true)
            }
            kinds = HRScreens.words(json["kinds"])
            people = HRScreens.people(json["people"])
        }

        /// The website's tabs: "Needs attention", "Not verified", "All".
        public func shown(_ tab: String) -> [Credential] {
            switch tab {
            case "Needs attention": return credentials.filter(\.needsAttention).sorted { ($0.daysLeft ?? 0) < ($1.daysLeft ?? 0) }
            case "Not verified": return credentials.filter { !$0.verified }
            default: return credentials
            }
        }
    }

    public static func verifyForm(_ c: Credential) -> Form {
        Form("Verify \(c.credential)", intro: "Verify it only after you have checked it at its source, such as SBEC's certificate lookup.",
             submit: "Verify", confirm: "Mark \(c.name)'s \(c.credential) verified?",
             steps: one(.verify_credential, ["p_id": .string(c.id)]), done: { _ in "Verified." })
    }

    public static func sbecForm(_ t: CredentialType) -> Form {
        Form(t.sbec ? "Not an SBEC certificate" : "An SBEC certificate",
             intro: "An SBEC certificate is one issued under TEC chapter 21, subchapter B. It decides whether a misconduct report goes to SBEC or to TEA (TEC 22A.051, 22A.052).",
             submit: t.sbec ? "Mark it not SBEC" : "Mark it SBEC",
             steps: one(.mark_sbec_certificate, ["p_id": .string(t.id), "p_sbec": .bool(!t.sbec)]))
    }

    public static func addCredentialForm(_ s: CredentialsScreen) -> Form {
        Form("Add a credential",
             fields: [
                Field("p", "Employee", .choice(s.people), required: true),
                Field("t", "Credential", .choice(s.types.filter(\.active).map { Option($0.id, $0.name) }), required: true),
                Field("n", "Number"),
                Field("i", "Issued", .date),
                Field("x", "Expires", .date),
                Field("h", "CPE hours completed", .number),
             ],
             steps: { v in
                 guard let person = HRScreens.answer(v, "p"), let type = HRScreens.answer(v, "t") else { return nil }
                 return [Step(.save_credential, .object([
                     "p_person": .string(person), "p_type": .string(type), "p_number": HRScreens.opt(v, "n"), "p_issued": HRScreens.opt(v, "i"),
                     "p_expires": HRScreens.opt(v, "x"), "p_cpe_hours": HRScreens.amount(v, "h"),
                 ]))]
             },
             done: { _ in "Saved. A Specialist verifies it next." })
    }

    public static func addCredentialTypeForm(_ s: CredentialsScreen) -> Form {
        Form("Add a credential type",
             fields: [
                Field("id", "Id", required: true, help: "Short and in capitals, such as SBEC-CLASS."),
                Field("n", "Name", required: true),
                Field("k", "Kind", .choice(s.kinds.map { Option($0) }), required: true, value: "Certificate"),
                Field("r", "Renews every (years)", .number),
                Field("c", "CPE hours to renew", .number),
                Field("b", "Law or policy that requires it", .longText, required: true),
             ],
             steps: { v in
                 guard let id = HRScreens.answer(v, "id"), let name = HRScreens.answer(v, "n"), let kind = HRScreens.answer(v, "k"), let basis = HRScreens.answer(v, "b") else { return nil }
                 return [Step(.save_credential_type, .object([
                     "p_id": .string(id.uppercased()), "p_name": .string(name), "p_kind": .string(kind), "p_basis": .string(basis),
                     "p_renew_years": SafetyScreens.wholeNumber(v["r"]).map { JSONValue.number(Double($0)) } ?? .null,
                     "p_cpe_hours": SafetyScreens.wholeNumber(v["c"]).map { JSONValue.number(Double($0)) } ?? .null,
                 ]))]
             })
    }

    // MARK: - Clearances

    public struct Check: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var kind: String?
        public var checkedOn: String?
        public var result: String
        public var enteredBy: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            name = HRScreens.text(json["name"]) ?? ""
            kind = HRScreens.text(json["kind"])
            checkedOn = HRScreens.text(json["checked_on"])
            result = HRScreens.text(json["result"]) ?? ""
            enteredBy = HRScreens.text(json["entered_by"])
        }

        public var good: Bool { result == "Cleared" || result == "Not listed" }
    }

    public struct ClearancesScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var checks: [Check]
        public var registry: [Check]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            checks = (json["checks"]?.array ?? []).compactMap { Check(json: $0) }
            registry = (json["registry"]?.array ?? []).compactMap { Check(json: $0) }
            people = HRScreens.people(json["people"])
        }
    }

    public static func registryForm(_ s: ClearancesScreen) -> Form {
        Form("Record a registry check",
             intro: "Look the person up in the Do Not Hire Registry on the Texas Education Agency's site, then record what you found. A check must be on file to hire (TEC 22A.151).",
             fields: [
                Field("p", "Person", .choice(s.people), required: true),
                Field("d", "Date you checked", .date, required: true),
                Field("r", "Result", .choice([Option("Not listed"), Option("Listed")]), required: true, value: "Not listed"),
             ],
             submit: "Record",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let d = HRScreens.answer(v, "d"), let r = HRScreens.answer(v, "r") else { return nil }
                 return [Step(.record_registry_check, .object(["p_person": .string(p), "p_checked_on": .string(d), "p_result": .string(r)]))]
             },
             done: { r in HRScreens.text(r["warning"]) ?? "Recorded." })
    }

    public static func clearanceForm(_ s: ClearancesScreen) -> Form {
        Form("Record a clearance",
             intro: "A cleared check must be on file before a new hire starts (TEC 22.0831 for certified staff, 22.0833 for everyone else). The criminal history record stays in DPS's system (TEC 22.083).",
             fields: [
                Field("p", "Person", .choice(s.people), required: true),
                Field("d", "Date it came back", .date, required: true),
                Field("r", "Result", .choice([Option("Cleared"), Option("Needs review")]), required: true, value: "Cleared"),
                Field("k", "Check", .choice([Option("Fingerprint (FAST)"), Option("Name-based (DPS)")]), required: true, value: "Fingerprint (FAST)"),
             ],
             submit: "Record",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let d = HRScreens.answer(v, "d"), let r = HRScreens.answer(v, "r"), let k = HRScreens.answer(v, "k") else { return nil }
                 return [Step(.record_background_check, .object(["p_person": .string(p), "p_checked_on": .string(d), "p_result": .string(r),
                                                                 "p_kind": .string(k)]))]
             },
             done: { _ in "Recorded." })
    }

    // MARK: - Calendars

    public struct WorkCalendar: Sendable, Equatable, Identifiable, Hashable {
        public struct Month: Sendable, Equatable, Hashable, Identifiable {
            public var month: String
            public var workdays: Int
            public var id: String { month }
        }

        public var id: String
        public var code: String
        public var name: String
        public var schoolYear: String
        public var firstDay: String?
        public var lastDay: String?
        public var payFrequency: String?
        public var contractDays: Int
        public var checks: Int
        public var nextPay: String?
        public var payDates: [String]
        public var months: [Month]

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]), let code = HRScreens.text(json["code"]) else { return nil }
            self.id = id
            self.code = code
            name = HRScreens.text(json["name"]) ?? ""
            schoolYear = HRScreens.text(json["school_year"]) ?? ""
            firstDay = HRScreens.text(json["first_day"])
            lastDay = HRScreens.text(json["last_day"])
            payFrequency = HRScreens.text(json["pay_frequency"])
            contractDays = HRScreens.int(json["contract_days"])
            checks = HRScreens.int(json["checks"])
            nextPay = HRScreens.text(json["next_pay"])
            payDates = HRScreens.words(json["pay_dates"])
            months = (json["months"]?.array ?? []).compactMap { row in
                guard let m = HRScreens.text(row["month"]) else { return nil }
                return Month(month: m, workdays: HRScreens.int(row["workdays"]))
            }
        }

        /// "Aug 10, 2026 to May 27, 2027".
        public var spanWords: String { "\(HRScreens.day(firstDay)) to \(HRScreens.day(lastDay))" }
    }

    /// "2026-08" as "August 2026".
    public static func monthWords(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        guard parts.count == 2, (1...12).contains(parts[1]) else { return key }
        return "\(names[parts[1] - 1]) \(parts[0])"
    }

    public struct CalendarsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var calendars: [WorkCalendar]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            calendars = (json["calendars"]?.array ?? []).compactMap { WorkCalendar(json: $0) }
        }
    }

    // MARK: - Pay rates (to read)

    public struct Rate: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var basis: String?
        public var calendar: String?
        public var effective: String?
        public var payType: String
        public var annualRate: Double?
        public var hourlyRate: Double?
        public var daysPaid: Int
        public var contractDays: Int
        public var contractAmount: Double?
        public var checkAmount: Double?
        public var checks: Int
        public var firstCheck: String?
        public var status: String

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            name = HRScreens.text(json["name"]) ?? ""
            basis = HRScreens.text(json["basis"])
            calendar = HRScreens.text(json["calendar"])
            effective = HRScreens.text(json["effective"])
            payType = HRScreens.text(json["pay_type"]) ?? "Salaried"
            annualRate = HRScreens.number(json["annual_rate"])
            hourlyRate = HRScreens.number(json["hourly_rate"])
            daysPaid = HRScreens.int(json["days_paid"])
            contractDays = HRScreens.int(json["contract_days"])
            contractAmount = HRScreens.number(json["contract_amount"])
            checkAmount = HRScreens.number(json["check_amount"])
            checks = HRScreens.int(json["checks"])
            firstCheck = HRScreens.text(json["first_check"])
            status = HRScreens.text(json["status"]) ?? ""
        }

        /// "$52,000 a year" or "$16.50 an hour".
        public var rateWords: String {
            if payType == "Salaried", let annualRate { return "\(HRScreens.dollars(annualRate)) a year" }
            if let hourlyRate { return "\(HRScreens.cents(hourlyRate)) an hour" }
            return "No rate"
        }

        /// Someone who starts after the first day is paid the daily rate for the days left.
        public var midYear: Bool { daysPaid > 0 && daysPaid < contractDays }

        /// "$2,166.67 × 24 checks, first Sep 15, 2026".
        public var checkWords: String {
            guard let checkAmount else { return "" }
            var w = "\(HRScreens.cents(checkAmount)) × \(HRScreens.count(checks, "check", "checks"))"
            if let firstCheck { w += ", first \(HRScreens.day(firstCheck))" }
            return w
        }

        /// "Pending. Starts Aug 23, 2026, 187SEP calendar."
        public var detailWords: String {
            var w = "\(status). Starts \(HRScreens.day(effective))"
            if let calendar { w += ", \(calendar) calendar" }
            return w + "."
        }

        /// What it comes to: the year's amount, each check, mid-year days and where the rate comes from.
        public var moreWords: String {
            var out: [String] = []
            if let contractAmount { out.append("\(HRScreens.cents(contractAmount)) this year") }
            if !checkWords.isEmpty { out.append(checkWords) }
            if midYear { out.append("Mid-year: \(daysPaid) of \(contractDays) days") }
            if let basis { out.append(basis) }
            return out.joined(separator: " · ")
        }
    }

    public struct PayRatesScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var waiting: Int
        public var approved: Int
        public var rates: [Rate]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            waiting = HRScreens.int(json["waiting"])
            approved = HRScreens.int(json["approved"])
            rates = (json["rates"]?.array ?? []).compactMap { Rate(json: $0) }
        }

        public func shown(_ tab: String) -> [Rate] {
            switch tab {
            case "Waiting for approval": return rates.filter { $0.status == "Pending" }
            case "Approved": return rates.filter { $0.status == "Approved" }
            default: return rates
            }
        }
    }

    public static func payExplainerArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    // MARK: - Leave

    public static let countsWords = ["workdays": "Workdays", "calendar_days": "Calendar days", "workweeks": "Workweeks"]

    public struct Absence: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var leaveType: String
        public var leaveName: String
        public var counts: String
        public var starts: String?
        public var ends: String?
        public var workdays: Double
        public var calendarDays: Double
        public var charged: [String]
        public var unpaidDays: Double
        public var dockAmount: Double
        public var status: String
        public var note: String?
        public var decisionNote: String?
        public var fmlEligible: Bool?
        public var fmlBasis: [String]
        public var fmlNoticeDue: String?
        public var fmlNoticeSent: String?
        public var fmlDesignationSent: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            let type = HRScreens.text(json["leave_type"]) ?? ""
            leaveType = type
            leaveName = HRScreens.text(json["leave_name"]) ?? type
            counts = HRScreens.text(json["counts"]) ?? "workdays"
            starts = HRScreens.text(json["starts"])
            ends = HRScreens.text(json["ends"])
            workdays = HRScreens.number(json["workdays"]) ?? 0
            calendarDays = HRScreens.number(json["calendar_days"]) ?? 0
            charged = (json["charged"]?.object ?? [:]).sorted { $0.key < $1.key }
                .map { "\($0.key) \(HRScreens.trimmed(String(format: "%.2f", HRScreens.number($0.value) ?? 0)))" }
            unpaidDays = HRScreens.number(json["unpaid_days"]) ?? 0
            dockAmount = HRScreens.number(json["dock_amount"]) ?? 0
            status = HRScreens.text(json["status"]) ?? ""
            note = HRScreens.text(json["note"])
            decisionNote = HRScreens.text(json["decision_note"])
            fmlEligible = json["fml_eligible"]?.bool
            fmlBasis = HRScreens.words(json["fml_basis"])
            fmlNoticeDue = HRScreens.text(json["fml_notice_due"])
            fmlNoticeSent = HRScreens.text(json["fml_notice_sent"])
            fmlDesignationSent = HRScreens.text(json["fml_designation_sent"])
        }

        /// "Dec 18, 2026" or "Dec 18, 2026 to Dec 19, 2026".
        public var whenWords: String {
            if starts == ends || ends == nil { return HRScreens.day(starts) }
            return "\(HRScreens.day(starts)) to \(HRScreens.day(ends))"
        }

        /// "2 days" or "12 calendar days".
        public var countWords: String {
            counts == "calendar_days" ? "\(HRScreens.trimmed(String(format: "%.2f", calendarDays))) calendar days" : HRScreens.days(workdays)
        }

        /// "LSL 1 · STPB 1", "Unpaid" or "Paid, no balance used".
        public var chargedWords: String {
            if !charged.isEmpty { return charged.joined(separator: " · ") }
            return leaveType == "UNPD" ? "Unpaid" : "Paid, no balance used"
        }

        /// "1 day unpaid: payroll docks $132.00", or nil.
        public var dockWords: String? {
            guard dockAmount > 0 else { return nil }
            return "\(HRScreens.days(unpaidDays)) past every balance: payroll docks \(HRScreens.cents(dockAmount))."
        }

        public var isFMLA: Bool { leaveType == "FML" }

        /// Where the family and medical leave notices stand (29 CFR 825.300).
        public var fmlaWords: String? {
            guard isFMLA else { return nil }
            let eligible = fmlEligible == true ? "Eligible" : (fmlEligible == false ? "Not eligible" : "Confirm eligibility")
            if let d = fmlDesignationSent { return "\(eligible). Designation notice given \(HRScreens.day(d))." }
            if let n = fmlNoticeSent { return "\(eligible). Eligibility notice given \(HRScreens.day(n)); the designation notice is next." }
            return "\(eligible). Eligibility notice due \(HRScreens.day(fmlNoticeDue))."
        }

        public var fmlaNoticeNext: String? {
            guard isFMLA, fmlDesignationSent == nil else { return nil }
            return fmlNoticeSent == nil ? "Eligibility" : "Designation"
        }
    }

    public struct Balance: Sendable, Equatable, Identifiable, Hashable {
        public var person: String
        public var name: String
        public var leaveType: String
        public var leaveName: String
        public var added: Double
        public var used: Double
        public var balance: Double
        public var id: String { person + "|" + leaveType }
    }

    public struct LeaveType: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var source: String?
        public var counts: String
        public var paid: Bool
        public var balance: Bool
        public var protectsJob: Bool
        public var annualGrant: Double?
        public var limitAmount: Double?
        public var limitPeriod: String?
        public var basis: String?
        public var note: String?
        public var active: Bool

        public var payWords: String { balance ? "Uses a balance" : (paid ? "Paid" : "Unpaid") }

        /// "Workdays · Uses a balance · Job protected".
        public var detailWords: String {
            var out = [HRScreens.countsWords[counts] ?? counts, payWords]
            if let limitWords { out.append(limitWords) }
            if protectsJob { out.append("Job protected") }
            return out.joined(separator: " · ")
        }

        /// "12 workweeks in 12 months".
        public var limitWords: String? {
            guard let limitAmount else { return nil }
            let unit = (HRScreens.countsWords[counts] ?? counts).lowercased()
            let period = ["rolling_12_months": "in 12 months", "fiscal_year": "a fiscal year", "per_event": "per event"][limitPeriod ?? ""] ?? ""
            return "\(HRScreens.trimmed(String(format: "%.2f", limitAmount))) \(unit) \(period)".trimmingCharacters(in: .whitespaces)
        }
    }

    public struct LeaveScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var today: String
        public var waiting: Int
        public var outToday: Int
        public var daysUsed: Double
        public var approvedCount: Int
        public var docked: Double
        public var dockedCount: Int
        public var onFMLA: Int
        public var absences: [Absence]
        public var balances: [Balance]
        public var types: [LeaveType]
        public var schoolYears: [String]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            today = HRScreens.text(json["today"]) ?? ""
            waiting = HRScreens.int(json["waiting"])
            outToday = HRScreens.int(json["out_today"])
            daysUsed = HRScreens.number(json["days_used"]) ?? 0
            approvedCount = HRScreens.int(json["approved_count"])
            docked = HRScreens.number(json["docked"]) ?? 0
            dockedCount = HRScreens.int(json["docked_count"])
            onFMLA = HRScreens.int(json["on_fmla"])
            absences = (json["absences"]?.array ?? []).compactMap { Absence(json: $0) }
            balances = (json["balances"]?.array ?? []).compactMap { row in
                guard let person = HRScreens.id(row["person"]), let type = HRScreens.text(row["leave_type"]) else { return nil }
                return Balance(person: person, name: HRScreens.text(row["name"]) ?? "", leaveType: type,
                               leaveName: HRScreens.text(row["leave_name"]) ?? type, added: HRScreens.number(row["added"]) ?? 0,
                               used: HRScreens.number(row["used"]) ?? 0, balance: HRScreens.number(row["balance"]) ?? 0)
            }
            types = HRScreens.leaveTypes(json["types"])
            schoolYears = HRScreens.words(json["school_years"])
            people = HRScreens.people(json["people"])
        }

        public func shown(_ tab: String) -> [Absence] {
            switch tab {
            case "Waiting for a decision": return absences.filter { $0.status == "Requested" }
            case "Approved": return absences.filter { $0.status == "Approved" }
            default: return absences
            }
        }
    }

    static func leaveTypes(_ json: JSONValue?) -> [LeaveType] {
        (json?.array ?? []).compactMap { row in
            guard let id = HRScreens.text(row["id"]) else { return nil }
            return LeaveType(id: id, name: HRScreens.text(row["name"]) ?? id, source: HRScreens.text(row["source"]),
                             counts: HRScreens.text(row["counts"]) ?? "workdays", paid: HRScreens.flag(row["paid"]),
                             balance: HRScreens.flag(row["balance"]), protectsJob: HRScreens.flag(row["protects_job"]),
                             annualGrant: HRScreens.number(row["annual_grant"]), limitAmount: HRScreens.number(row["limit_amount"]),
                             limitPeriod: HRScreens.text(row["limit_period"]), basis: HRScreens.text(row["basis"]),
                             note: HRScreens.text(row["note"]), active: row["active"]?.bool ?? true)
        }
    }

    /// What the phone says once approve_absence answers.
    public static func absenceApproved(_ reply: JSONValue) -> String {
        let dock = number(reply["dock_amount"]) ?? 0
        if dock > 0 {
            return "Approved. \(days(number(reply["unpaid_days"]) ?? 0)) unpaid: payroll will dock \(cents(dock))."
        }
        return "Approved. Payroll was told."
    }

    public static func approveAbsenceForm(_ a: Absence) -> Form {
        Form("Approve \(a.leaveName)", intro: "\(a.name), \(a.whenWords). \(a.countWords), charged to \(a.chargedWords).\(a.dockWords.map { " " + $0 } ?? "")",
             submit: "Approve", confirm: "Approve \(a.name)'s \(a.leaveName.lowercased()), \(a.whenWords)?",
             steps: one(.approve_absence, ["p_id": .string(a.id)]), done: absenceApproved)
    }

    public static func denyAbsenceForm(_ a: Absence) -> Form {
        Form("Deny this request", intro: "\(a.name), \(a.leaveName), \(a.whenWords).",
             fields: [Field("n", "Why (the employee sees this)", .longText, required: true)],
             submit: "Deny",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.deny_absence, .object(["p_id": .string(a.id), "p_note": .string($0)]))] } },
             done: { _ in "Denied." })
    }

    public static func cancelAbsenceForm(_ a: Absence) -> Form {
        Form("Cancel an approved absence",
             intro: "Use this when the employee came to work after all, or the absence was entered by mistake. The days go back to the balance; payroll is told.",
             fields: [Field("n", "Why", .longText, required: true)],
             submit: "Cancel the absence",
             confirm: "Cancel \(a.name)'s \(a.leaveName.lowercased()), \(a.whenWords)?",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.withdraw_absence, .object(["p_id": .string(a.id), "p_note": .string($0)]))] } },
             done: { _ in "Cancelled. The days went back to the balance; payroll was told." })
    }

    public static func fmlaNoticeForm(_ a: Absence, today: String) -> Form? {
        guard let kind = a.fmlaNoticeNext else { return nil }
        let first = kind == "Eligibility"
        var fields: [Field] = []
        if first {
            let was = a.fmlEligible.map { $0 ? "Yes" : "No" }
            fields.append(Field("e", "Is the employee eligible?", .choice([Option("Yes"), Option("No")]), required: true, value: was))
        }
        fields.append(Field("d", "Day the notice was given", .date, required: true, value: today))
        let intro = first
            ? (a.fmlBasis + ["Tell the employee in writing within five business days of the request (29 CFR 825.300(b))."]).joined(separator: " ")
            : "Tell the employee in writing whether the leave counts as family and medical leave, within five business days of having enough to decide (29 CFR 825.300(d))."
        return Form(first ? "Eligibility notice" : "Designation notice", intro: intro, fields: fields, submit: "Record",
                    steps: { v in
                        guard let on = HRScreens.answer(v, "d") else { return nil }
                        let eligible: JSONValue = first ? (HRScreens.answer(v, "e").map { JSONValue.bool($0 == "Yes") } ?? .null) : .null
                        return [Step(.record_fmla_notice, .object(["p_absence": .string(a.id), "p_kind": .string(kind), "p_on": .string(on),
                                                                   "p_eligible": eligible]))]
                    },
                    done: { _ in "Recorded." })
    }

    /// The website's "Record an absence" (HR, for anyone) and "Request leave" (My HR, for yourself): request_absence.
    public static func requestAbsenceForm(types: [LeaveType], people: [Option], me: String?) -> Form {
        var fields: [Field] = []
        if me == nil { fields.append(Field("p", "Employee", .choice(people), required: true)) }
        fields += [
            Field("t", "Leave", .choice(types.filter(\.active).map { Option($0.id, "\($0.name) (\(HRScreens.countsWords[$0.counts] ?? $0.counts))") }), required: true),
            Field("s", "First day", .date, required: true),
            Field("e", "Last day", .date, help: "Leave it out for one day."),
            Field("h", "Part of a day", .choice([Option("0.5", "Half day"), Option("0.25", "Quarter day")]), help: "None is whole days."),
            Field("v", "Date of the assault (assault leave only)", .date),
            Field("n", "Note", .longText),
        ]
        return Form(me == nil ? "Record an absence" : "Request leave",
                    intro: "Sick and personal leave count workdays on the employee's calendar, so weekends and holidays don't use leave. Temporary disability leave counts calendar days. The supervisor or HR approves it; no one approves their own.",
                    fields: fields, submit: me == nil ? "Record for approval" : "Send to my supervisor",
                    steps: { v in
                        guard let person = me ?? HRScreens.answer(v, "p"), let type = HRScreens.answer(v, "t"), let starts = HRScreens.answer(v, "s") else { return nil }
                        return [Step(.request_absence, .object([
                            "p_person": .string(person), "p_leave_type": .string(type), "p_starts": .string(starts), "p_ends": HRScreens.opt(v, "e"),
                            "p_partial_days": HRScreens.amount(v, "h"), "p_use_order": .null, "p_note": HRScreens.opt(v, "n"), "p_event_date": HRScreens.opt(v, "v"),
                        ]))]
                    },
                    done: absenceRequested)
    }

    /// What the phone says once request_absence answers.
    public static func absenceRequested(_ reply: JSONValue) -> String {
        let unpaid = number(reply["unpaid_days"]) ?? 0
        if unpaid > 0 {
            return "Sent. \(days(unpaid)) aren't covered by leave and would be docked \(cents(number(reply["dock_amount"]) ?? 0))."
        }
        return "Sent: \(days(number(reply["workdays"]) ?? 0)), covered by leave."
    }

    public static func grantLeaveForm(years: [String]) -> Form {
        Form("Grant the year's leave",
             intro: "Everyone with an approved pay rate on that year's calendars gets each year's leave. Someone who started after the first day gets it prorated by days paid, rounded to the half day. Vacation goes only to 12-month calendars.",
             fields: [Field("y", "School year", .choice(years.map { Option($0) }), required: true, value: years.first)],
             submit: "Grant",
             steps: { v in HRScreens.answer(v, "y").map { [Step(.grant_annual_leave, .object(["p_school_year": .string($0)]))] } },
             done: { r in
                 let granted = HRScreens.int(r["granted"]), already = HRScreens.int(r["already_granted"])
                 return "Granted \(granted) balances\(already > 0 ? " (\(already) were already granted)" : "")."
             })
    }

    public static func adjustLeaveForm(types: [LeaveType], people: [Option]) -> Form {
        Form("Carry in or adjust a balance",
             intro: "State personal leave transfers with the employee from another Texas district (TEC 22.003(a)). A Specialist carries balances in; a Manager makes corrections.",
             fields: [
                Field("p", "Employee", .choice(people), required: true),
                Field("t", "Leave", .choice(types.filter(\.balance).map { Option($0.id, $0.name) }), required: true),
                Field("k", "Kind", .choice([Option("Carryover", "Carried in (from another district or system)"), Option("Adjustment", "Correction")]),
                      required: true, value: "Carryover"),
                Field("d", "Days (negative to take away)", required: true),
                Field("n", "Reason", .longText, required: true),
             ],
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let t = HRScreens.answer(v, "t"), let k = HRScreens.answer(v, "k"), let n = HRScreens.answer(v, "n"),
                       case let .number(d) = HRScreens.amount(v, "d") else { return nil }
                 return [Step(.adjust_leave, .object(["p_person": .string(p), "p_leave_type": .string(t), "p_days": .number(d),
                                                      "p_note": .string(n), "p_kind": .string(k)]))]
             })
    }

    // MARK: - Substitutes (hr_subs, the website's own)

    public struct Sub: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var email: String?
        public var phone: String?
        public var kinds: [String]
        public var certified: Bool
        public var clearedOn: String?
        public var status: String
        public var jobsThisYear: Int
        public var lastWorked: String?
        public var booked: Int
        public var smsOK: Bool
        /// Why no job can go to them yet, such as no fingerprint clearance on file (0782).
        public var hold: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            name = HRScreens.text(json["name"]).map { $0.replacingOccurrences(of: " (synthetic)", with: "").replacingOccurrences(of: " (demo)", with: "") } ?? "Substitute"
            email = HRScreens.text(json["email"])
            phone = HRScreens.text(json["phone"])
            kinds = HRScreens.words(json["kinds"])
            certified = HRScreens.flag(json["certified"])
            clearedOn = HRScreens.text(json["cleared_on"])
            status = HRScreens.text(json["status"]) ?? "Active"
            jobsThisYear = HRScreens.int(json["jobs_this_year"])
            lastWorked = HRScreens.text(json["last_worked"])
            booked = HRScreens.int(json["booked"])
            smsOK = HRScreens.flag(json["sms_ok"])
            hold = HRScreens.text(json["hold"])
        }

        /// "Teacher, Instructional aide · certified teacher".
        public var canTakeWords: String {
            var w = kinds.joined(separator: ", ")
            if certified { w += w.isEmpty ? "Certified teacher" : " · certified teacher" }
            return w
        }

        public var clearedWords: String { clearedOn.map { "Cleared \(HRScreens.day($0))" } ?? "No clearance on file (TEC 22.0834)" }

        /// What they can take, how often they worked and when last.
        public var moreWords: String {
            var out: [String] = []
            if let hold { out.append("No offers yet. \(hold)") }
            if !canTakeWords.isEmpty { out.append(canTakeWords) }
            out.append("\(jobsThisYear) jobs in 12 months")
            if let lastWorked { out.append("Last worked \(HRScreens.day(lastWorked))") }
            return out.joined(separator: " · ")
        }

        public var tone: String {
            if status == "Do not use" { return "bad" }
            if hold != nil { return "bad" }
            return status == "Active" && clearedOn == nil ? "warn" : ""
        }
    }

    public struct SubsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var subs: [Sub]
        public var jobs: Int
        public var filled: Int

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            subs = (json["subs"]?.array ?? []).compactMap { Sub(json: $0) }
            jobs = HRScreens.int(json["fill_rate"]?["jobs"])
            filled = HRScreens.int(json["fill_rate"]?["filled"])
        }

        /// "92%", or nil with no jobs in the last 30 days.
        public var fillRate: Int? { jobs > 0 ? Int((Double(filled) / Double(jobs) * 100).rounded()) : nil }
        public var active: Int { subs.filter { $0.status == "Active" }.count }
        public var bookedAhead: Int { subs.reduce(0) { $0 + $1.booked } }
    }

    /// The website's "Add a substitute" and "Edit" (save_substitute).
    public static func subForm(_ s: Sub?) -> Form {
        Form(s.map { "Edit \($0.name)" } ?? "Add a substitute",
             intro: "A sub must have a cleared fingerprint check before working with students (TEC 22.0834). No job is offered until the date is on file, and it has to be on or before the job's first day. \"Do not use\" stops all offers; the reason stays with the record.",
             fields: [
                Field("e", "Email (they sign in with it)", required: true, value: s?.email),
                Field("n", "Full name", required: true, value: s?.name),
                Field("p", "Mobile phone", value: s?.phone),
                Field("c", "Texas teaching certificate", .choice([Option("No"), Option("Yes")]), required: true, value: s?.certified == true ? "Yes" : "No"),
                Field("k", "Jobs they can take (separate with commas)", required: true,
                      help: "Teacher, Special education teacher, Instructional aide, Custodian, Cafeteria, Office, Nurse, Bus driver",
                      value: (s?.kinds ?? []).isEmpty ? Optional("Teacher") : s?.kinds.joined(separator: ", ")),
                Field("d", "Fingerprint clearance date (TEC 22.0834)", .date, value: s?.clearedOn),
                Field("s", "Status", .choice([Option("Active"), Option("Inactive"), Option("Do not use")]), required: true, value: s?.status ?? "Active"),
                Field("sn", "Status note"),
             ],
             steps: { v in
                 guard let email = HRScreens.answer(v, "e"), let name = HRScreens.answer(v, "n"), let kinds = HRScreens.answer(v, "k"), let status = HRScreens.answer(v, "s") else { return nil }
                 let list = kinds.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.map { JSONValue.string($0) }
                 return [Step(.save_substitute, .object([
                     "p_email": .string(email), "p_full_name": .string(name), "p_phone": HRScreens.opt(v, "p"), "p_kinds": .array(list),
                     "p_certified": .bool(HRScreens.yes(v, "c")), "p_status": .string(status), "p_cleared_on": HRScreens.opt(v, "d"), "p_employee_id": .null,
                     "p_status_note": HRScreens.opt(v, "sn"),
                 ]))]
             },
             done: { r in HRScreens.text(r["note"]) ?? "Saved." })
    }

    // MARK: - Time

    public struct Timesheet: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var weekStart: String?
        public var weekEnd: String?
        public var ended: Bool
        public var status: String
        public var hours: Double
        public var regularHours: Double
        public var overtimeHours: Double
        public var compHours: Double
        public var leaveDays: Double
        public var problems: Int
        public var exceptions: [String]
        /// Late, early or away from a listed place: worth a look, never a reason pay stops.
        public var flags: [String]
        public var decisionNote: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            weekStart = HRScreens.text(json["week_start"])
            weekEnd = HRScreens.text(json["week_end"])
            ended = HRScreens.flag(json["ended"])
            status = HRScreens.text(json["status"]) ?? "Open"
            hours = HRScreens.number(json["hours"]) ?? 0
            regularHours = HRScreens.number(json["regular_hours"]) ?? 0
            overtimeHours = HRScreens.number(json["overtime_hours"]) ?? 0
            compHours = HRScreens.number(json["comp_hours"]) ?? 0
            leaveDays = HRScreens.number(json["leave_days"]) ?? 0
            problems = HRScreens.int(json["problems"])
            exceptions = HRScreens.words(json["exceptions"])
            flags = TimeScreens.flagWords(json["flags"])
            decisionNote = HRScreens.text(json["decision_note"])
        }

        public var weekWords: String { "\(HRScreens.day(weekStart)) to \(HRScreens.day(weekEnd))" }
        public var waiting: Bool { status != "Approved" && ended && hours > 0 && problems == 0 }
        public var needsFix: Bool { problems > 0 && status != "Approved" }

        /// "39.9 hours · 0.08 overtime".
        public var hoursWords: String {
            var w = "\(HRScreens.hours(hours)) hours"
            if overtimeHours > 0 { w += " · \(HRScreens.hours(overtimeHours)) overtime" }
            if leaveDays > 0 { w += " · \(HRScreens.hours(leaveDays)) leave days" }
            return w
        }
    }

    public struct Punch: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var punchedAt: String?
        public var kind: String
        public var source: String?
        public var clock: String?
        public var note: String?
        /// The second job it was for, when it wasn't their regular work.
        public var job: String?
        public var away: Bool
        public var offline: Bool
        public var voided: Bool
        public var voidReason: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            punchedAt = HRScreens.text(json["punched_at"])
            kind = HRScreens.text(json["kind"]) ?? "In"
            source = HRScreens.text(json["source"])
            clock = HRScreens.text(json["clock"])
            note = HRScreens.text(json["note"])
            job = HRScreens.text(json["job"])
            away = HRScreens.text(json["place_result"]) == "Outside"
            offline = HRScreens.flag(json["offline"])
            voided = HRScreens.text(json["voided_at"]) != nil
            voidReason = HRScreens.text(json["void_reason"])
        }

        /// "Kiosk · Lakeview custodial office", or why it was removed.
        public var moreWords: String {
            if voided { return "Removed. \(voidReason ?? "")" }
            return [source, clock, job, away ? "Away from the listed places" : nil, offline ? "Kept while the kiosk had no connection" : nil, note]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct Clock: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var campus: String?
        public var active: Bool
        public var lastSeen: String?
        public var demoHint: String?

        /// "Lakeview Middle · Last used Dec 19, 2026, 7:29 AM".
        public var moreWords: String {
            "\(campus ?? "Central office") · Last used \(lastSeen.map { HRScreens.moment($0) } ?? "never")"
        }
    }

    static func clocks(_ json: JSONValue?) -> [Clock] {
        (json?.array ?? []).compactMap { row in
            guard let id = HRScreens.id(row["id"]) else { return nil }
            return Clock(id: id, name: HRScreens.text(row["name"]) ?? "Kiosk", campus: HRScreens.text(row["campus"]),
                         active: row["active"]?.bool ?? true, lastSeen: HRScreens.text(row["last_seen"]), demoHint: HRScreens.text(row["demo_hint"]))
        }
    }

    public struct TimeScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var onClock: Int
        public var waiting: Int
        public var needsFix: Int
        public var overtimeWaiting: Double
        public var kiosks: Int
        public var timesheets: [Timesheet]
        public var punches: [Punch]
        public var clocks: [Clock]
        public var campuses: [Option]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            onClock = HRScreens.int(json["on_clock"])
            waiting = HRScreens.int(json["waiting"])
            needsFix = HRScreens.int(json["needs_fix"])
            overtimeWaiting = HRScreens.number(json["overtime_waiting"]) ?? 0
            kiosks = HRScreens.int(json["kiosks"])
            timesheets = (json["timesheets"]?.array ?? []).compactMap { Timesheet(json: $0) }
            punches = (json["punches"]?.array ?? []).compactMap { Punch(json: $0) }
            clocks = HRScreens.clocks(json["clocks"])
            campuses = HRScreens.options(json["campuses"])
            people = HRScreens.people(json["people"])
        }

        public func shown(_ tab: String) -> [Timesheet] {
            switch tab {
            case "Waiting for approval": return timesheets.filter(\.waiting)
            case "Needs a fix": return timesheets.filter(\.needsFix)
            default: return timesheets.filter { $0.status == "Approved" }
            }
        }
    }

    /// What the phone says once approve_timesheet answers.
    public static func weekApproved(_ reply: JSONValue) -> String {
        let ot = number(reply["overtime_hours"]) ?? 0
        guard ot > 0 else { return "Approved. Payroll was told." }
        let comp = number(reply["comp_hours"]) ?? 0
        return "Approved: \(hours(number(reply["regular_hours"]) ?? 0)) regular and \(hours(ot)) overtime hours\(comp > 0 ? " (\(hours(comp)) h comp time)" : ""). Payroll was told."
    }

    public static func approveWeekForm(_ t: Timesheet) -> Form {
        Form("Approve \(t.name)'s week", intro: "\(t.weekWords). \(t.hoursWords). Payroll pays approved hours on the next check; overtime is hours over 40 in the workweek (29 U.S.C. 207).",
             submit: "Approve", confirm: "Approve \(t.name)'s week of \(HRScreens.day(t.weekStart))?",
             steps: one(.approve_timesheet, ["p_id": .string(t.id)]), done: weekApproved)
    }

    public static func returnWeekForm(_ t: Timesheet) -> Form {
        Form("Send this week back", intro: "\(t.name), \(t.weekWords).",
             fields: [Field("n", "What needs to change", .longText, required: true)], submit: "Send back",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.return_timesheet, .object(["p_id": .string(t.id), "p_note": .string($0)]))] } },
             done: { _ in "Sent back to the employee." })
    }

    public static func reopenWeekForm(_ t: Timesheet) -> Form {
        Form("Reopen an approved week", intro: "HR only. Fix the punches, then approve it again. Payroll is told to hold these hours.",
             fields: [Field("n", "Why", .longText, required: true)], submit: "Reopen",
             confirm: "Reopen \(t.name)'s approved week of \(HRScreens.day(t.weekStart))? Payroll holds these hours until it's approved again.",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.reopen_timesheet, .object(["p_id": .string(t.id), "p_reason": .string($0)]))] } },
             done: { _ in "Reopened. Payroll was told to hold these hours." })
    }

    public static func voidPunchForm(_ p: Punch) -> Form {
        Form("Remove a punch", intro: "For a duplicate or a punch on the wrong person. It stays in the log, struck through. No one changes their own time.",
             fields: [Field("n", "Why", .longText, required: true)], submit: "Remove",
             confirm: "Remove \(p.name)'s clock-\(p.kind.lowercased()) at \(HRScreens.moment(p.punchedAt))?",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.void_punch, .object(["p_id": .string(p.id), "p_reason": .string($0)]))] } },
             done: { _ in "Removed. It stays in the log, struck through." })
    }

    public static func addPunchForm(people: [Option], person: String?, today: String, jobs: [TimeScreens.Job] = []) -> Form {
        var fields: [Field] = [
            Field("p", "Employee", .choice(people), required: true, value: person),
            Field("k", "Clock", .choice([Option("Out"), Option("In")]), required: true, value: "Out"),
            Field("d", "Date", .date, required: true, value: today),
            Field("t", "Time", .time, required: true),
        ]
        let open = jobs.filter { $0.status == "Approved" && $0.hourly }
        if !open.isEmpty {
            fields.append(Field("j", "Job, for a clock-in", .choice(open.map { Option($0.id, "\($0.title) (\($0.name))") }), help: "None is their regular work."))
        }
        fields.append(Field("r", "Reason", .longText, required: true, help: "Such as: forgot to clock out; supervisor confirmed 3:30 PM."))
        return Form("Add a missing punch",
             intro: "The supervisor or HR adds it, with a reason, and it is marked as a correction. No one corrects their own time.",
             fields: fields,
             submit: "Add punch",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let k = HRScreens.answer(v, "k"), let d = HRScreens.answer(v, "d"), let t = HRScreens.answer(v, "t"), let r = HRScreens.answer(v, "r"),
                       let at = HRScreens.moment(day: d, time: t) else { return nil }
                 return [Step(.correct_punch, .object(["p_person": .string(p), "p_at": .string(at), "p_kind": .string(k), "p_reason": .string(r),
                                                       "p_job": k == "In" ? HRScreens.opt(v, "j") : .null]))]
             },
             done: { _ in "Added. The week was recounted." })
    }

    public static func registerClockForm(campuses: [Option]) -> Form {
        Form("Register a kiosk",
             fields: [
                Field("n", "Where it is", required: true, help: "Such as: Riverbend front office."),
                Field("c", "Campus", .choice(campuses), help: "None is the central office."),
             ],
             submit: "Register",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.register_time_clock, .object(["p_name": .string($0), "p_campus_key": HRScreens.opt(v, "c")]))] } },
             done: { r in
                 guard let key = HRScreens.text(r["key"]) else { return "Registered." }
                 return "Registered. Enter this key on the kiosk once; it is shown only now: \(key)"
             })
    }

    public static func retireClockForm(_ c: Clock) -> Form {
        Form("Retire \(c.name)", intro: "That kiosk can't punch anymore.", submit: "Retire",
             confirm: "Retire the kiosk \(c.name)? It can't punch anymore.",
             steps: one(.retire_time_clock, ["p_id": .string(c.id)]), done: { _ in "Retired. That kiosk can't punch anymore." })
    }

    // MARK: - Kiosk

    public struct KioskScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var clocks: [Clock]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            clocks = HRScreens.clocks(json["clocks"])
        }
    }

    // MARK: - Relations

    public static let disciplineSteps = ["Documented verbal warning", "Written warning", "Final written warning", "Suspension without pay",
                                         "Recommendation to terminate"]
    public static let relationTabs = ["Discipline", "Investigations", "Grievances", "Accommodations"]
    static let tabKinds = ["Discipline": "Discipline", "Investigations": "Investigation", "Grievances": "Grievance", "Accommodations": "Accommodation"]

    public struct CaseNote: Sendable, Equatable, Hashable {
        public var kind: String
        public var body: String
        public var at: String?
        public var by: String?
        public var visibleToEmployee: Bool

        /// "Dec 21, 2026 · Demo HR Director · the employee sees this".
        public var metaWords: String {
            var out = [HRScreens.day(at)]
            if let by { out.append(by) }
            if visibleToEmployee { out.append("the employee sees this") }
            return out.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Case: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var caseNo: String
        public var kind: String
        public var person: String
        public var name: String
        public var title: String
        public var status: String
        public var openedOn: String?
        public var due: String?
        public var closedOn: String?
        public var assignedName: String?
        public var category: String?
        public var step: Int?
        public var stepName: String?
        public var daysSuspended: Double?
        public var dockAmount: Double?
        public var boardAction: Bool
        public var acknowledgedAt: String?
        public var allegation: String?
        public var involvesStudent: Bool
        public var finding: String?
        public var level: Int?
        public var untimely: Bool
        public var basis: String?
        public var granted: String?
        public var reviewOn: String?
        public var outcome: String?
        public var overdue: Bool
        public var reportTrack: String?
        public var reportTo: String?
        public var reportDueAt: String?
        public var reportedAt: String?
        public var reportOverdue: Bool
        public var notes: [CaseNote]

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            caseNo = HRScreens.text(json["case_no"]) ?? ""
            kind = HRScreens.text(json["kind"]) ?? ""
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            title = HRScreens.text(json["title"]) ?? ""
            status = HRScreens.text(json["status"]) ?? ""
            openedOn = HRScreens.text(json["opened_on"])
            due = HRScreens.text(json["due"])
            closedOn = HRScreens.text(json["closed_on"])
            assignedName = HRScreens.text(json["assigned_name"])
            category = HRScreens.text(json["category"])
            step = HRScreens.number(json["step"]).map { Int($0) }
            stepName = HRScreens.text(json["step_name"])
            daysSuspended = HRScreens.number(json["days_suspended"])
            dockAmount = HRScreens.number(json["dock_amount"])
            boardAction = HRScreens.flag(json["board_action"])
            acknowledgedAt = HRScreens.text(json["acknowledged_at"])
            allegation = HRScreens.text(json["allegation"])
            involvesStudent = HRScreens.flag(json["involves_student"])
            finding = HRScreens.text(json["finding"])
            level = HRScreens.number(json["level"]).map { Int($0) }
            untimely = HRScreens.flag(json["untimely"])
            basis = HRScreens.text(json["basis"])
            granted = HRScreens.text(json["granted"])
            reviewOn = HRScreens.text(json["review_on"])
            outcome = HRScreens.text(json["outcome"])
            overdue = HRScreens.flag(json["overdue"])
            reportTrack = HRScreens.text(json["report_track"])
            reportTo = HRScreens.text(json["report_to"])
            reportDueAt = HRScreens.text(json["report_due_at"])
            reportedAt = HRScreens.text(json["reported_at"])
            reportOverdue = HRScreens.flag(json["report_overdue"])
            notes = (json["notes"]?.array ?? []).map {
                CaseNote(kind: HRScreens.text($0["kind"]) ?? "Note", body: HRScreens.text($0["body"]) ?? "", at: HRScreens.text($0["at"]),
                         by: HRScreens.text($0["by"]), visibleToEmployee: HRScreens.flag($0["visible_to_employee"]))
            }
        }

        public var isClosed: Bool { status == "Closed" || status == "Rescinded" || closedOn != nil }

        /// "1. Documented verbal warning (Attendance)", the allegation, "Level 1" or the basis.
        public var whatWords: String {
            switch kind {
            case "Discipline":
                var w = "\(step.map { "\($0). " } ?? "")\(stepName ?? "Discipline")"
                if let category { w += " (\(category))" }
                if let d = daysSuspended { w += ", \(HRScreens.trimmed(String(format: "%.2f", d))) days" }
                return w
            case "Investigation": return (allegation ?? "Investigation") + (involvesStudent ? ". A student is involved (not named here)." : "")
            case "Grievance": return "Level \(level ?? 1)\(untimely ? ", filed late" : "")"
            default: return basis ?? kind
            }
        }

        /// The misconduct report: to whom, by when, and whether it's filed (TEC 22A.051, 22A.052).
        public var reportWords: String? {
            guard let reportTrack else { return nil }
            let to = reportTo ?? "TEA"
            if let reportedAt { return "Reported to \(to) \(HRScreens.moment(reportedAt))." }
            return "Report to \(to) by \(HRScreens.moment(reportDueAt)) (\(reportTrack))\(reportOverdue ? ". Past due." : ".")"
        }

        /// Who has it next.
        public var nextWords: String {
            if isClosed { return outcome.map { "Closed: \($0)." } ?? "Closed." }
            if let words = reportWords, reportedAt == nil { return words + " The superintendent files it." }
            switch kind {
            case "Discipline":
                if status == "Pending board action" { return "Waiting on the Board (TEC 21.104, 21.156)." }
                return acknowledgedAt == nil ? "Waiting for the employee to acknowledge it." : "Acknowledged \(HRScreens.day(acknowledgedAt))."
            case "Investigation":
                switch status {
                case "New": return "HR assigns an investigator next."
                case "Finding made": return "HR closes it next, with what follows."
                default: return "\(assignedName ?? "The investigator") is investigating\(due.map { ", due \(HRScreens.day($0))" } ?? "")."
                }
            case "Grievance":
                return "Level \(level ?? 1) decides in writing\(due.map { " by \(HRScreens.day($0))" } ?? "") (DGBA(LOCAL))."
            default:
                return "HR decides it\(due.map { " by \(HRScreens.day($0))" } ?? "")."
            }
        }
    }

    public struct RelationsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canAct: Bool
        public var toAcknowledge: Int
        public var board: Int
        public var investigationsOpen: Int
        public var investigationsOverdue: Int
        public var reportsDue: Int
        public var reportsOverdue: Int
        public var grievancesOpen: Int
        public var accommodationsOpen: Int
        public var cases: [Case]
        public var people: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canAct = HRScreens.flag(json["can_act"])
            toAcknowledge = HRScreens.int(json["to_acknowledge"])
            board = HRScreens.int(json["board"])
            investigationsOpen = HRScreens.int(json["investigations_open"])
            investigationsOverdue = HRScreens.int(json["investigations_overdue"])
            reportsDue = HRScreens.int(json["reports_due"])
            reportsOverdue = HRScreens.int(json["reports_overdue"])
            grievancesOpen = HRScreens.int(json["grievances_open"])
            accommodationsOpen = HRScreens.int(json["accommodations_open"])
            cases = (json["cases"]?.array ?? []).compactMap { Case(json: $0) }
            people = HRScreens.people(json["people"])
        }

        public func shown(_ tab: String) -> [Case] {
            let kind = HRScreens.tabKinds[tab] ?? tab
            return cases.filter { $0.kind == kind }
        }

        /// The tab's rule, in the website's words.
        public static func rule(_ tab: String) -> String {
            switch tab {
            case "Discipline": return "Each step stays active for 12 months. Steps 1 and 2 can come from the supervisor; final warnings, suspensions and termination recommendations come from HR. For an employee on a probationary, term or continuing contract, a suspension without pay or termination goes to the Board."
            case "Investigations": return "Evidence of abuse, a romantic or sexual relationship, inappropriate communication or a failure to keep boundaries with a student is reported within 48 hours of the district learning of it: to SBEC for a certified educator (TEC 22A.051), to TEA for anyone else (TEC 22A.052). Have the district's attorney confirm these deadlines."
            case "Grievances": return "DGBA(LOCAL): file within 15 business days of the event; each level decided in writing within 10 business days; appeal within 10."
            default: return "Never record a diagnosis or medical details here. Medical documentation stays in HR's separate confidential file (42 U.S.C. 12112(d))."
            }
        }
    }

    /// The changes the website offers on a case, for someone who may act (each function checks again).
    public static func caseForms(_ c: Case, people: [Option]) -> [Form] {
        var out: [Form] = []
        let id = JSONValue.string(c.id)
        switch c.kind {
        case "Investigation":
            if c.reportTrack != nil && c.reportedAt == nil {
                out.append(Form("Record the filing", intro: "The superintendent files through the Texas Education Agency's reporting portal. Record it here once it is filed.",
                                fields: [Field("w", "When it was filed", .dateTime, help: "Leave it out for now."),
                                         Field("n", "Confirmation or reference from the filing", required: true)],
                                submit: "Record",
                                steps: { v in HRScreens.answer(v, "n").map { [Step(.record_misconduct_report, .object(["p_id": id, "p_reported_at": HRScreens.opt(v, "w"), "p_note": .string($0)]))] } },
                                done: { r in HRScreens.flag(r["late"]) ? "Recorded. It was filed after the deadline." : "Recorded." }))
            }
            if c.reportTrack != "48 hours" && c.reportedAt == nil && c.status != "Closed" {
                out.append(Form("Evidence of harm to a student",
                                intro: "Use this when there is evidence of abuse, a romantic or sexual relationship, inappropriate communication, or a failure to keep boundaries with a student or minor. The report is due 48 hours after the district learned of it and doesn't wait for the finding (TEC 22A.051(d)(2), 22A.052(e)).",
                                fields: [Field("w", "When the campus first learned of it", .dateTime, help: "Leave it out for now.")],
                                submit: "Start the 48-hour report",
                                confirm: "Start the 48-hour misconduct report for \(c.caseNo)? The superintendent gets the report task now.",
                                steps: { v in [Step(.flag_misconduct_evidence, .object(["p_id": id, "p_aware_at": HRScreens.opt(v, "w")]))] },
                                done: { r in "Report to \(HRScreens.text(r["report_to"]) ?? "TEA") by \(HRScreens.moment(HRScreens.text(r["report_due_at"]))). The superintendent has the task." }))
            }
            if c.status == "New" {
                out.append(Form("Assign an investigator", intro: "Assign someone who isn't the subject, the complainant or someone who reports to the subject.",
                                fields: [Field("i", "Investigator", .choice(people), required: true), Field("d", "Due", .date)],
                                submit: "Assign",
                                steps: { v in HRScreens.answer(v, "i").map { [Step(.assign_investigation, .object(["p_id": id, "p_investigator": .string($0), "p_due": HRScreens.opt(v, "d")]))] } },
                                done: { _ in "Assigned. They have a task." }))
            } else if c.status == "Assigned" || c.status == "Investigating" {
                out.append(Form("Record the finding", intro: "The assigned investigator records it.",
                                fields: [Field("f", "Finding", .choice([Option("Substantiated"), Option("Not substantiated"), Option("Inconclusive")]), required: true),
                                         Field("s", "Why", .longText, required: true)],
                                submit: "Record",
                                steps: { v in
                                    guard let f = HRScreens.answer(v, "f"), let s = HRScreens.answer(v, "s") else { return nil }
                                    return [Step(.record_finding, .object(["p_id": id, "p_finding": .string(f), "p_summary": .string(s)]))]
                                },
                                done: { r in HRScreens.flag(r["report_decision_needed"]) ? "Recorded. HR has a task to decide whether a misconduct report is due (TEC 22A.051)." : "Recorded." }))
            } else if c.status == "Finding made" {
                out.append(Form("Close the investigation",
                                fields: [Field("n", "What follows (discipline, training, no action)", .longText, required: true)],
                                submit: "Close",
                                steps: { v in HRScreens.answer(v, "n").map { [Step(.close_investigation, .object(["p_id": id, "p_note": .string($0)]))] } },
                                done: { _ in "Closed." }))
            }
        case "Grievance":
            if c.status.hasPrefix("Level") {
                out.append(Form("Decide this level",
                                fields: [Field("o", "Decision", .choice(["Denied", "Granted", "Partly granted", "Dismissed as untimely"].map { Option($0) }), required: true),
                                         Field("d", "The decision in writing", .longText, required: true)],
                                submit: "Decide",
                                steps: { v in
                                    guard let o = HRScreens.answer(v, "o"), let d = HRScreens.answer(v, "d") else { return nil }
                                    return [Step(.decide_grievance, .object(["p_id": id, "p_outcome": .string(o), "p_decision": .string(d)]))]
                                },
                                done: { r in HRScreens.text(r["appeal_by"]).map { "Decided. The employee may appeal by \(HRScreens.day($0))." } ?? "Decided and closed." }))
            }
        case "Accommodation":
            if c.status == "Requested" || c.status == "In discussion" {
                out.append(Form("Decide an accommodation", intro: "Don't record a diagnosis or medical details. The supervisor is told only what to provide.",
                                fields: [Field("s", "Decision", .choice(["In discussion", "Approved", "Approved with an alternative", "Not approved", "Withdrawn"].map { Option($0) }), required: true),
                                         Field("g", "What will be provided"),
                                         Field("n", "Reasons", .longText, required: true),
                                         Field("r", "Review on", .date),
                                         Field("m", "Medical documentation is in HR's separate file", HRScreens.yesNo, required: true, value: "No")],
                                steps: { v in
                                    guard let s = HRScreens.answer(v, "s"), let n = HRScreens.answer(v, "n") else { return nil }
                                    return [Step(.decide_accommodation, .object(["p_id": id, "p_status": .string(s), "p_granted": HRScreens.opt(v, "g"), "p_note": .string(n),
                                                                                 "p_review_on": HRScreens.opt(v, "r"), "p_medical_on_file": .bool(HRScreens.yes(v, "m"))]))]
                                }))
            }
        default:
            if c.status == "Pending board action" {
                out.append(Form("Record the Board's decision",
                                fields: [Field("o", "Decision", .choice([Option("Board approved"), Option("Board declined")]), required: true),
                                         Field("n", "Board action (date and item)", required: true)],
                                submit: "Record",
                                steps: { v in
                                    guard let o = HRScreens.answer(v, "o"), let n = HRScreens.answer(v, "n") else { return nil }
                                    return [Step(.resolve_discipline, .object(["p_id": id, "p_outcome": .string(o), "p_note": .string(n)]))]
                                },
                                done: { _ in "Recorded. Payroll was told if pay changes." }))
            } else if !c.isClosed {
                out.append(Form("Rescind this action", fields: [Field("n", "Why", .longText, required: true)], submit: "Rescind",
                                confirm: "Rescind \(c.caseNo) for \(c.name)? Any docked pay is given back.",
                                steps: { v in HRScreens.answer(v, "n").map { [Step(.resolve_discipline, .object(["p_id": id, "p_outcome": .string("Rescinded"), "p_note": .string($0)]))] } },
                                done: { _ in "Rescinded. Any docked pay is given back." }))
            }
        }
        if !c.isClosed {
            var fields = [Field("k", "What", .choice([Option("Note"), Option("Interview"), Option("Evidence")]), required: true, value: "Note"),
                          Field("b", "What was said or found", .longText, required: true)]
            if c.kind != "Investigation" { fields.append(Field("v", "Show to the employee", HRScreens.yesNo, required: true, value: "No")) }
            out.append(Form("Add a note, interview or evidence",
                            intro: c.kind == "Investigation" ? "Confidential. Don't name students; say a student was involved." : "",
                            fields: fields, submit: "Add",
                            steps: { v in
                                guard let k = HRScreens.answer(v, "k"), let b = HRScreens.answer(v, "b") else { return nil }
                                return [Step(.add_case_note, .object(["p_id": id, "p_kind": .string(k), "p_body": .string(b), "p_visible_to_employee": .bool(HRScreens.yes(v, "v"))]))]
                            },
                            done: { _ in "Added." }))
        }
        return out
    }

    public static func issueDisciplineForm(people: [Option]) -> Form {
        Form("Issue discipline", intro: "The system suggests the next step from the employee's active record in that category; going higher needs a reason.",
             fields: [
                Field("p", "Employee", .choice(people), required: true),
                Field("c", "Category", .choice(["Attendance", "Conduct", "Performance", "Policy", "Safety"].map { Option($0) }), required: true),
                Field("s", "Step", .choice(HRScreens.disciplineSteps.enumerated().map { Option(String($0.offset + 1), "\($0.offset + 1). \($0.element)") }), required: true),
                Field("t", "Title", required: true),
                Field("d", "What happened (dates, facts)", .longText, required: true),
                Field("x", "What is expected from now on", .longText, required: true),
                Field("n", "Days of suspension (step 4)", .number),
                Field("r", "Reason for skipping a step"),
             ],
             submit: "Issue",
             confirm: "Issue this discipline? The employee is asked to acknowledge it, and a suspension without pay is docked by payroll.",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let c = HRScreens.answer(v, "c"), let s = HRScreens.answer(v, "s").flatMap({ Int($0) }), let t = HRScreens.answer(v, "t"),
                       let d = HRScreens.answer(v, "d"), let x = HRScreens.answer(v, "x") else { return nil }
                 return [Step(.issue_discipline, .object([
                     "p_person": .string(p), "p_category": .string(c), "p_step": .number(Double(s)), "p_title": .string(t), "p_description": .string(d),
                     "p_expectations": .string(x), "p_days_suspended": HRScreens.amount(v, "n"), "p_skip_reason": HRScreens.opt(v, "r"),
                 ]))]
             },
             done: { r in
                 if HRScreens.text(r["status"]) == "Pending board action" { return "Issued; it waits for the Board." }
                 if let dock = HRScreens.number(r["dock_amount"]), dock > 0 { return "Issued. Payroll will dock \(HRScreens.cents(dock))." }
                 return "Issued. The employee is asked to acknowledge it."
             })
    }

    public static func openInvestigationForm(people: [Option]) -> Form {
        Form("Open an investigation",
             intro: "If you answer yes on evidence of harm, the superintendent gets the report task now (TEC 22A.051, 22A.052). If child abuse or neglect is suspected, the report under Family Code 261.101 is also required.",
             fields: [
                Field("p", "Who it is about", .choice(people), required: true),
                Field("a", "Allegation", .choice(["Harassment or discrimination", "Educator misconduct", "Workplace misconduct", "Policy violation", "Retaliation", "Other"].map { Option($0) }), required: true),
                Field("c", "Who reported it", .choice(people), help: "None is anonymous or outside."),
                Field("t", "Title", required: true),
                Field("s", "What is alleged", .longText, required: true),
                Field("k", "A student is involved (don't name them)", HRScreens.yesNo, required: true, value: "No"),
                Field("h", "Evidence of abuse, a romantic or sexual relationship, inappropriate communication, or a failure to keep boundaries with a student or minor", HRScreens.yesNo, required: true, value: "No"),
                Field("w", "When the campus first learned of it", .dateTime, help: "Leave it out for now. A principal tells the superintendent within 48 hours."),
             ],
             submit: "Open",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let a = HRScreens.answer(v, "a"), let t = HRScreens.answer(v, "t"), let s = HRScreens.answer(v, "s") else { return nil }
                 let harm = HRScreens.yes(v, "h")
                 return [Step(.open_investigation, .object([
                     "p_subject": .string(p), "p_allegation": .string(a), "p_title": .string(t), "p_summary": .string(s), "p_complainant": HRScreens.opt(v, "c"),
                     "p_involves_student": .bool(HRScreens.yes(v, "k")), "p_student_harm": .bool(harm), "p_aware_at": harm ? HRScreens.opt(v, "w") : .null,
                 ]))]
             },
             done: { r in
                 let no = HRScreens.text(r["case_no"]) ?? "the case"
                 if let due = HRScreens.text(r["report_due_at"]) { return "Opened \(no). Report to \(HRScreens.text(r["report_to"]) ?? "TEA") by \(HRScreens.moment(due))." }
                 return "Opened \(no). Assign an investigator next."
             })
    }

    /// File a grievance: for an employee (HR, with people) or for yourself (My HR, people empty).
    public static func grievanceForm(people: [Option]?) -> Form {
        var fields: [Field] = []
        if let people { fields.append(Field("p", "Employee", .choice(people), required: true)) }
        fields += [Field("e", "Date of the event", .date, required: true), Field("t", "Title", required: true),
                   Field("s", "What happened", .longText, required: true), Field("r", "What is being asked for", required: true)]
        return Form(people == nil ? "File a grievance" : "File a grievance for an employee",
                    intro: "File within 15 business days of the event. Level One is the supervisor, Level Two the Superintendent's designee, Level Three the Board (DGBA(LOCAL)).",
                    fields: fields, submit: "File",
                    steps: { v in
                        guard let e = HRScreens.answer(v, "e"), let t = HRScreens.answer(v, "t"), let s = HRScreens.answer(v, "s"), let r = HRScreens.answer(v, "r") else { return nil }
                        var args: [String: JSONValue] = ["p_event_date": .string(e), "p_title": .string(t), "p_summary": .string(s), "p_relief": .string(r)]
                        if people != nil {
                            guard let p = HRScreens.answer(v, "p") else { return nil }
                            args["p_person"] = .string(p)
                        }
                        return [Step(.file_grievance, .object(args))]
                    },
                    done: { r in HRScreens.flag(r["untimely"]) ? "Filed, flagged as late." : "Filed. Level One decision due \(HRScreens.day(HRScreens.text(r["due"])))." })
    }

    /// Ask for an accommodation: for an employee (HR) or for yourself (My HR).
    public static func accommodationForm(people: [Option]?) -> Form {
        var fields: [Field] = []
        if let people { fields.append(Field("p", "Employee", .choice(people), required: true)) }
        fields += [Field("b", "Basis", .choice([Option("Disability (ADA)"), Option("Pregnancy (PWFA)"), Option("Religious practice")]), required: true),
                   Field("r", "What change at work would help", .longText, required: true)]
        return Form(people == nil ? "Ask for an accommodation" : "Record an accommodation request", intro: "No diagnosis or medical details.",
                    fields: fields, submit: people == nil ? "Send to HR" : "Record",
                    steps: { v in
                        guard let b = HRScreens.answer(v, "b"), let r = HRScreens.answer(v, "r") else { return nil }
                        var args: [String: JSONValue] = ["p_basis": .string(b), "p_requested": .string(r)]
                        if people != nil {
                            guard let p = HRScreens.answer(v, "p") else { return nil }
                            args["p_person"] = .string(p)
                        }
                        return [Step(.request_accommodation, .object(args))]
                    },
                    done: { _ in people == nil ? "Sent. HR will contact you to talk it through." : "Recorded." })
    }

    // MARK: - Onboarding

    public struct OnboardingItem: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var label: String
        public var owner: String
        public var due: String?
        public var doneAt: String?
        public var closesItself: Bool
        /// A federal paper or a document to sign (0870): done on My papers, never marked by hand.
        public var isPaper: Bool = false

        public var done: Bool { doneAt != nil }
        public var whoWords: String { owner == "hr" ? "HR" : "Employee" }
        /// HR marks its own items; clearance, credential and registry items close themselves when HR records them.
        public var hrMarks: Bool { !done && owner == "hr" && !closesItself }
        /// What an open item waits for, said beside it.
        public var openWords: String {
            if isPaper { return "Closes itself when it is signed" }
            return closesItself ? "Closes itself when HR records it" : "Open"
        }
    }

    public struct NewHire: Sendable, Equatable, Identifiable, Hashable {
        public var person: String
        public var name: String
        public var done: Int
        public var total: Int
        public var items: [OnboardingItem]
        public var id: String { person }
    }

    static func onboardingItems(_ json: JSONValue?) -> [OnboardingItem] {
        (json?.array ?? []).compactMap { row in
            guard let id = HRScreens.id(row["id"]) else { return nil }
            return OnboardingItem(id: id, label: HRScreens.text(row["label"]) ?? "Item", owner: HRScreens.text(row["owner"]) ?? "employee",
                                  due: HRScreens.text(row["due"]), doneAt: HRScreens.text(row["done_at"]) ?? (HRScreens.flag(row["done"]) ? "done" : nil),
                                  closesItself: HRScreens.flag(row["closes_itself"]), isPaper: HRScreens.text(row["paper"]) != nil)
        }
    }

    public struct OnboardingScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEdit: Bool
        public var people: [NewHire]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            canEdit = HRScreens.flag(json["can_edit"])
            people = (json["people"]?.array ?? []).compactMap { row in
                guard let person = HRScreens.id(row["person"]) else { return nil }
                return NewHire(person: person, name: HRScreens.text(row["name"]) ?? "", done: HRScreens.int(row["done"]), total: HRScreens.int(row["total"]),
                               items: HRScreens.onboardingItems(row["items"]))
            }
        }
    }

    public static func completeItemForm(_ i: OnboardingItem) -> Form {
        Form(i.label, submit: "Mark it done", confirm: "Mark \"\(i.label)\" done?",
             steps: one(.complete_onboarding_item, ["p_id": .string(i.id)]), done: { _ in "Done." })
    }

    // MARK: - My HR (my_hr, my_leave, my_time, my_relations: the website's own)

    public struct MyBalance: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var balance: Double
        public var used: Double
        public var granted: Double
    }

    public struct MyAbsence: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var leaveType: String
        public var starts: String?
        public var ends: String?
        public var workdays: Double
        public var dockAmount: Double
        public var status: String

        public var whenWords: String {
            if starts == ends || ends == nil { return HRScreens.day(starts) }
            return "\(HRScreens.day(starts)) to \(HRScreens.day(ends))"
        }
    }

    public struct MyWeek: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var weekStart: String
        public var hours: Double
        public var overtimeHours: Double
        public var status: String
        public var exceptions: [String]
    }

    public struct MyCase: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var caseNo: String
        public var kind: String
        public var title: String
        public var status: String
        public var openedOn: String?
        public var due: String?
        public var stepName: String?
        public var category: String?
        public var summary: String?
        public var expectations: String?
        public var granted: String?
        public var acknowledgedAt: String?
        public var notes: [CaseNote]

        public var whatWords: String {
            if kind == "Discipline" { return "\(stepName ?? "Discipline")\(category.map { " (\($0))" } ?? "")" }
            return kind
        }

        public var moreWords: String {
            var out: [String] = []
            if let expectations { out.append("Expected: \(expectations)") }
            if let granted { out.append("Provided: \(granted)") }
            return out.joined(separator: " ")
        }
    }

    public struct MyCredential: Sendable, Equatable, Hashable {
        public var credential: String
        public var number: String?
        public var expires: String?
        public var status: String
        public var verified: Bool
    }

    public struct MyHR: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        /// Their last day, once notice is in and until it comes (0350).
        public var lastDay: String?
        public var me: String?
        public var name: String
        public var positionTitle: String?
        public var supervisor: String?
        public var calendarCode: String?
        public var nextPay: String?
        public var daysWorked: Int?
        public var contractDays: Int?
        public var payDates: [String]
        public var checkAmount: Double?
        public var payLines: [String]
        public var clearance: String?
        public var credentials: [MyCredential]
        public var onboarding: [OnboardingItem]
        // my_leave
        public var balances: [MyBalance]
        public var otherLeave: [String]
        public var absences: [MyAbsence]
        public var leaveTypes: [LeaveType]
        // my_time
        public var tracked: Bool
        public var hasPIN: Bool
        public var weeks: [MyWeek]
        /// The clock-in card, extra duty, comp time and grant time records (0323).
        public var mine: TimeScreens.MyTime?
        // my_relations
        public var cases: [MyCase]

        /// The four answers, each optional: the website shows what each function gives and skips one that isn't set up.
        public init(hr: JSONValue, leave: JSONValue?, time: JSONValue?, relations: JSONValue?) {
            allowed = hr["allowed"]?.bool ?? (hr["person"] != nil)
            reason = HRScreens.text(hr["reason"])
            lastDay = HRScreens.text(hr["employee"]?["status"]) == "Terminated" ? nil : HRScreens.text(hr["employee"]?["last_day"])
            me = HRScreens.id(hr["person"]?["id"])
            name = HRScreens.text(hr["person"]?["name"]).map { $0.replacingOccurrences(of: " (demo)", with: "") } ?? ""
            positionTitle = HRScreens.text(hr["position"]?["title"])
            supervisor = HRScreens.text(hr["supervisor"]).map { $0.replacingOccurrences(of: " (demo)", with: "") }
            let cal = hr["calendar"]
            calendarCode = HRScreens.text(cal?["code"])
            nextPay = HRScreens.text(cal?["next_pay"])
            daysWorked = HRScreens.number(cal?["days_worked"]).map { Int($0) }
            contractDays = HRScreens.number(cal?["contract_days"]).map { Int($0) }
            payDates = HRScreens.words(cal?["pay_dates"])
            checkAmount = HRScreens.number(hr["pay"]?["numbers"]?["check_amount"])
            payLines = HRScreens.words(hr["pay"]?["lines"])
            clearance = HRScreens.text(hr["clearance"])
            credentials = (hr["credentials"]?.array ?? []).map {
                MyCredential(credential: HRScreens.text($0["credential"]) ?? "Credential", number: HRScreens.text($0["number"]),
                             expires: HRScreens.text($0["expires"]), status: HRScreens.text($0["status"]) ?? "", verified: HRScreens.flag($0["verified"]))
            }
            onboarding = HRScreens.onboardingItems(hr["onboarding"])
            balances = (leave?["balances"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.text(row["id"]) else { return nil }
                return MyBalance(id: id, name: HRScreens.text(row["name"]) ?? id, balance: HRScreens.number(row["balance"]) ?? 0,
                                 used: HRScreens.number(row["used_this_year"]) ?? 0, granted: HRScreens.number(row["granted_this_year"]) ?? 0)
            }
            otherLeave = (leave?["other_leave"]?.array ?? []).compactMap { row in
                guard let name = HRScreens.text(row["name"]), let left = HRScreens.number(row["remaining"]) else { return nil }
                let unit = (HRScreens.countsWords[HRScreens.text(row["counts"]) ?? ""] ?? "").lowercased()
                return "\(name): \(HRScreens.trimmed(String(format: "%.2f", left))) \(unit) left"
            }
            absences = (leave?["absences"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                return MyAbsence(id: id, leaveType: HRScreens.text(row["leave_type"]) ?? "", starts: HRScreens.text(row["starts"]),
                                 ends: HRScreens.text(row["ends"]), workdays: HRScreens.number(row["workdays"]) ?? 0,
                                 dockAmount: HRScreens.number(row["dock_amount"]) ?? 0, status: HRScreens.text(row["status"]) ?? "")
            }
            let named = (leave?["balances"]?.array ?? []) + (leave?["other_leave"]?.array ?? [])
            leaveTypes = named.compactMap { row in
                guard let id = HRScreens.text(row["id"]) else { return nil }
                return LeaveType(id: id, name: HRScreens.text(row["name"]) ?? id, source: HRScreens.text(row["source"]),
                                 counts: HRScreens.text(row["counts"]) ?? "workdays", paid: HRScreens.flag(row["paid"]),
                                 balance: row["balance"] != nil && row["remaining"] == nil, protectsJob: HRScreens.flag(row["protects_job"]),
                                 annualGrant: nil, limitAmount: HRScreens.number(row["limit"]), limitPeriod: HRScreens.text(row["period"]),
                                 basis: HRScreens.text(row["basis"]), note: nil, active: true)
            }
            tracked = HRScreens.flag(time?["tracked"])
            hasPIN = HRScreens.flag(time?["has_pin"])
            mine = TimeScreens.MyTime(json: time)
            weeks = (time?["timesheets"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]), let start = HRScreens.text(row["week_start"]) else { return nil }
                return MyWeek(id: id, weekStart: start, hours: HRScreens.number(row["hours"]) ?? 0,
                              overtimeHours: HRScreens.number(row["overtime_hours"]) ?? 0, status: HRScreens.text(row["status"]) ?? "Open",
                              exceptions: HRScreens.words(row["exceptions"]))
            }
            cases = (relations?["cases"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                return MyCase(id: id, caseNo: HRScreens.text(row["case_no"]) ?? "", kind: HRScreens.text(row["kind"]) ?? "",
                              title: HRScreens.text(row["title"]) ?? "", status: HRScreens.text(row["status"]) ?? "",
                              openedOn: HRScreens.text(row["opened_on"]), due: HRScreens.text(row["due"]), stepName: HRScreens.text(row["step_name"]),
                              category: HRScreens.text(row["category"]), summary: HRScreens.text(row["summary"]),
                              expectations: HRScreens.text(row["expectations"]), granted: HRScreens.text(row["granted"]),
                              acknowledgedAt: HRScreens.text(row["acknowledged_at"]),
                              notes: (row["notes"]?.array ?? []).map {
                                  CaseNote(kind: HRScreens.text($0["kind"]) ?? "Note", body: HRScreens.text($0["body"]) ?? "",
                                           at: HRScreens.text($0["at"]), by: nil, visibleToEmployee: true)
                              })
            }
        }

        /// The paydays still to come, the next six.
        public func nextPaydays(today: String) -> [String] { Array(payDates.filter { $0 >= today }.prefix(6)) }

        public func leaveName(_ id: String) -> String { leaveTypes.first { $0.id == id }?.name ?? id }

        /// "Riley Chen · Teacher, Grade 4 · reports to Pat Lee".
        public var headWords: String {
            var w = name
            if let positionTitle { w += " · \(positionTitle)" }
            if let supervisor { w += " · reports to \(supervisor)" }
            return w
        }

        /// To-dos that are the employee's own: their onboarding items, a discipline to acknowledge, a week to sign.
        public func nextWords(today: String) -> String {
            var out: [String] = []
            let mine = onboarding.filter { !$0.done && $0.owner == "employee" }.count
            if mine > 0 { out.append("\(HRScreens.count(mine, "onboarding item is", "onboarding items are")) yours to finish.") }
            let ack = cases.filter { $0.kind == "Discipline" && $0.acknowledgedAt == nil && $0.status != "Rescinded" }.count
            if ack > 0 { out.append("\(HRScreens.count(ack, "notice waits", "notices wait")) for you to acknowledge.") }
            let sign = weeks.filter { canSign($0, today: today) }.count
            if sign > 0 { out.append("\(HRScreens.count(sign, "week waits", "weeks wait")) for you to sign.") }
            let records = (self.mine?.grantRecords ?? []).filter(\.toSign).count
            if records > 0 { out.append("\(HRScreens.count(records, "time record for a grant waits", "time records for grants wait")) for you to sign.") }
            let waiting = absences.filter { $0.status == "Requested" }.count
            if waiting > 0 { out.append("\(HRScreens.count(waiting, "leave request is", "leave requests are")) with your supervisor.") }
            return out.isEmpty ? "Nothing is waiting on you." : out.joined(separator: " ")
        }

        /// A week can be signed once it's over: Open or Returned, starting more than seven days ago (the website's test).
        public func canSign(_ w: MyWeek, today: String) -> Bool {
            guard w.status == "Open" || w.status == "Returned" else { return false }
            guard let start = SafetyScreens.date(day: w.weekStart), let now = SafetyScreens.date(day: today) else { return false }
            return start < now.addingTimeInterval(-7 * 86_400)
        }
    }

    public static func myItemForm(_ i: OnboardingItem) -> Form {
        Form(i.label, submit: "Done", steps: one(.complete_onboarding_item, ["p_id": .string(i.id)]), done: { _ in "Checked off." })
    }

    public static func withdrawMyLeaveForm(_ a: MyAbsence, name: String) -> Form {
        Form("Withdraw this request", intro: "\(name), \(a.whenWords).", submit: "Withdraw", confirm: "Withdraw your request for \(a.whenWords)?",
             steps: one(.withdraw_absence, ["p_id": .string(a.id)]), done: { _ in "Withdrawn." })
    }

    /// The arguments for set_time_pin: 4 to 8 digits, or nil. The phone keeps no PIN.
    public static func pinArgs(_ pin: String) -> JSONValue? {
        let p = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (4...8).contains(p.count), p.allSatisfy(\.isNumber) else { return nil }
        return .object(["p_pin": .string(p)])
    }

    public static func signWeekForm(_ w: MyWeek) -> Form {
        Form("Sign the week of \(HRScreens.day(w.weekStart))", intro: "\(HRScreens.hours(w.hours)) hours. Signing sends it to your supervisor to approve.",
             submit: "Sign and send",
             steps: one(.submit_timesheet, ["p_week": .string(w.weekStart)]), done: { _ in "Signed and sent to your supervisor." })
    }

    public static func acknowledgeForm(_ c: MyCase) -> Form {
        Form("Acknowledge \(c.caseNo)", intro: "Acknowledging says you received it, not that you agree. Your response is kept with the notice.",
             fields: [Field("r", "Your response", .longText)], submit: "Acknowledge",
             steps: { v in [Step(.acknowledge_discipline, .object(["p_id": .string(c.id), "p_response": HRScreens.opt(v, "r")]))] },
             done: { _ in "Acknowledged. Your response is kept with the notice." })
    }

    public static func appealForm(_ c: MyCase) -> Form {
        Form("Appeal \(c.caseNo)", fields: [Field("r", "Why you're appealing", .longText, required: true)], submit: "Appeal",
             steps: { v in HRScreens.answer(v, "r").map { [Step(.appeal_grievance, .object(["p_id": .string(c.id), "p_reason": .string($0)]))] } },
             done: { _ in "Appealed. The next level decides in writing." })
    }

    // MARK: - Jobs (internal_jobs, the website's own)

    public struct Job: Sendable, Equatable, Identifiable, Hashable {
        public var jobNo: String
        public var title: String
        public var category: String?
        public var campus: String?
        public var employmentType: String?
        public var pay: String?
        public var summary: String?
        public var internalOnly: Bool
        public var applied: Bool
        public var id: String { jobNo }

        /// "Founders High · Full time · $16 to $18".
        public var lineWords: String { [campus, employmentType, pay].compactMap { $0 }.joined(separator: " · ") }

        public var detailWords: String { [jobNo, category, internalOnly ? "Employees only" : nil].compactMap { $0 }.joined(separator: " · ") }

        public var moreWords: String {
            var out: [String] = []
            if !lineWords.isEmpty { out.append(lineWords) }
            if let summary { out.append(summary) }
            if applied { out.append("You applied.") }
            return out.joined(separator: "\n")
        }
    }

    public static func jobs(_ json: JSONValue) -> [Job] {
        (json.array ?? []).compactMap { row in
            guard let no = HRScreens.text(row["job_no"]) else { return nil }
            return Job(jobNo: no, title: HRScreens.text(row["title"]) ?? "Job", category: HRScreens.text(row["category"]),
                       campus: HRScreens.text(row["campus"]), employmentType: HRScreens.text(row["employment_type"]), pay: HRScreens.text(row["pay"]),
                       summary: HRScreens.text(row["summary"]), internalOnly: HRScreens.text(row["visibility"]) == "Internal",
                       applied: HRScreens.flag(row["applied"]))
        }
    }

    // MARK: - My hiring

    public struct Interview: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var startsAt: String?
        public var minutes: Int
        public var mode: String?
        public var location: String?
        public var candidate: String
        public var job: String?
        /// Its day is over and nobody marked it completed.
        public var past: Bool = false
        /// The application it is for, to open.
        public var application: String?

        public var formatWords: String { [mode, location].compactMap { $0 }.joined(separator: " · ") }

        public var moreWords: String {
            let over: String? = past ? "Over, and not marked completed yet" : nil
            return [over, job, formatWords.isEmpty ? nil : formatWords].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct MyHiringScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var jobsOpen: Int
        public var toReview: Int
        public var recommended: Int
        public var interviews: [Interview]
        public var applicants: [Applicant]
        public var jobs: [Posting]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            jobsOpen = HRScreens.int(json["jobs_open"])
            toReview = HRScreens.int(json["to_review"])
            recommended = HRScreens.int(json["recommended"])
            interviews = (json["interviews"]?.array ?? []).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                return Interview(id: id, startsAt: HRScreens.text(row["starts_at"]), minutes: HRScreens.int(row["minutes"]),
                                 mode: HRScreens.text(row["mode"]), location: HRScreens.text(row["location"]),
                                 candidate: HRScreens.text(row["candidate"]) ?? "Applicant", job: HRScreens.text(row["job"]),
                                 past: HRScreens.flag(row["past"]), application: HRScreens.id(row["application"]))
            }
            applicants = (json["applicants"]?.array ?? []).compactMap { Applicant(json: $0) }
            jobs = (json["jobs"]?.array ?? []).compactMap { Posting(json: $0) }
        }

        public var nextWords: String {
            var out: [String] = []
            if toReview > 0 { out.append("\(HRScreens.count(toReview, "applicant waits", "applicants wait")) for your review.") }
            let ahead = interviews.filter { !$0.past }.count
            if ahead > 0 { out.append("\(HRScreens.count(ahead, "interview is", "interviews are")) on your calendar.") }
            return out.isEmpty ? "Nothing is waiting on you. HR screens new applications first." : out.joined(separator: " ")
        }
    }
}
