import Foundation

// The Employee Stack (app id `campus`) on the phone (0291): the website's My day, My HR, Absences, Subs, Staff, Access,
// Sub jobs, My schedule and My profile. Each screen reads the same server functions the website reads (my_day, my_hr,
// my_leave, my_time, my_relations, campus_absences, campus_staff_list, campus_fill_board, campus_job_subs, my_sub_home,
// capability_matrix), plus two readers for what the website reads from tables (campus_app_leave_types,
// campus_app_access). Every change goes through the website's own functions, which check again who may. A time punch
// is the employee's own; nothing here sends money out or changes a payroll step or bank details. This file only reads
// the server's answers and builds the arguments.

public enum CampusScreens {
    /// The parts of a day an absence or a sub job can cover, as the website offers them.
    public static let portions = ["Full day", "Morning", "Afternoon"]
    /// Why a sub job is posted by hand (staff absences post their own).
    public static let postReasons = ["Vacancy", "Duty coverage", "Absence"]
    /// Monday first, as the website's sub calendar; the server's weekdays are 1 (Monday) to 7 (Sunday).
    public static let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    // MARK: Shared pieces

    /// A name as the website shows it: without the demo's "(synthetic)" or "(demo)" marker.
    public static func plain(_ text: String?) -> String {
        (text ?? "").replacingOccurrences(of: " (synthetic)", with: "").replacingOccurrences(of: " (demo)", with: "")
    }

    static func filled(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func number(_ json: JSONValue?) -> Double? {
        if let n = json?.number { return n }
        if let s = json?.string { return Double(s) }
        return nil
    }

    static func int(_ json: JSONValue?) -> Int {
        Int(number(json) ?? 0)
    }

    static func strings(_ json: JSONValue?) -> [String] {
        (json?.array ?? []).compactMap { $0.text }
    }

    /// "$1,452.23", with cents.
    public static func money(_ amount: Double) -> String { MaintenanceScreens.cents(amount) }

    /// "$64,200", whole dollars.
    public static func dollars(_ amount: Double) -> String { MaintenanceScreens.dollars(amount) }

    /// "Dec 23, 2026", or "" when there is no day.
    public static func dayWords(_ iso: String?) -> String {
        guard let iso = filled(iso) else { return "" }
        return PlainDay.words(iso)
    }

    /// "Dec 23, 2026" for one day, "Dec 24, 2026 to Dec 25, 2026" for more.
    public static func span(_ starts: String?, _ ends: String?) -> String {
        let a = dayWords(starts)
        guard let ends = filled(ends), ends != filled(starts) else { return a }
        return "\(a) to \(dayWords(ends))"
    }

    /// "1 day", "0.5 days", "2 days".
    public static func daysWords(_ n: Double) -> String {
        let q = MaintenanceScreens.quantity(n)
        return n == 1 ? "1 day" : "\(q) days"
    }

    /// A date as the server takes it: "2026-12-21", in the phone's own calendar.
    public static func isoDay(_ date: Date, calendar: Calendar = .current) -> String {
        MaintenanceScreens.isoDay(date, calendar: calendar)
    }

    /// The day `days` from `date`, as the server takes it.
    public static func isoDay(_ date: Date, plus days: Int, calendar: Calendar = .current) -> String {
        isoDay(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }

    /// What the phone says once one of the website's functions answers: its refusal, or the words for success.
    public static func outcome(_ json: JSONValue, _ ok: String) -> (ok: Bool, words: String) {
        if json["allowed"]?.bool == false {
            return (false, filled(json["reason"]?.string) ?? "K12 Stack did not make the change.")
        }
        return (true, ok)
    }

    static func text(_ value: String) -> JSONValue {
        guard let t = filled(value) else { return .null }
        return .string(t)
    }

    /// A phone number as a link: "tel:2815550111", or nil when there is none.
    public static func telephone(_ phone: String?) -> URL? {
        guard let phone = filled(phone) else { return nil }
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard digits.count >= 7 else { return nil }
        return URL(string: "tel:" + digits)
    }

    // MARK: Absences

    /// The sub job behind an absence.
    public struct SubLine: Sendable, Equatable, Hashable {
        public var sub: String?
        public var jobNo: String?
        public var status: String

        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            sub = CampusScreens.filled(CampusScreens.plain(json["sub"]?.string))
            jobNo = CampusScreens.filled(json["job_no"]?.text)
            status = json["status"]?.string ?? "Open"
        }
    }

    public struct Absence: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        /// Whose absence, on a campus leader's lists. Nil on the person's own.
        public var name: String?
        public var title: String?
        public var starts: String
        public var ends: String
        public var leave: String
        public var status: String
        public var portion: String
        public var workdays: Double
        public var unpaidDays: Double
        public var needsSub: Bool
        public var note: String?
        public var sub: SubLine?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = CampusScreens.filled(CampusScreens.plain(json["name"]?.string))
            title = CampusScreens.filled(json["title"]?.string)
            starts = json["starts"]?.string ?? ""
            ends = json["ends"]?.string ?? starts
            leave = json["leave"]?.string ?? "Leave"
            status = json["status"]?.string ?? "Requested"
            portion = json["portion"]?.string ?? "Full day"
            workdays = CampusScreens.number(json["workdays"]) ?? 0
            unpaidDays = CampusScreens.number(json["unpaid_days"]) ?? 0
            needsSub = json["needs_sub"]?.bool ?? false
            note = CampusScreens.filled(json["note"]?.string)
            sub = SubLine(json: json["sub"])
        }

        static func list(_ json: JSONValue?) -> [Absence] {
            (json?.array ?? []).compactMap { Absence(json: $0) }
        }

        /// "Dec 23, 2026, morning".
        public var whenWords: String {
            let days = CampusScreens.span(starts, ends)
            return portion == "Full day" ? days : "\(days), \(portion.lowercased())"
        }

        /// "State personal leave, 0.5 days".
        public var leaveWords: String {
            var words = "\(leave), \(CampusScreens.daysWords(workdays))"
            if unpaidDays > 0 { words += ", \(CampusScreens.daysWords(unpaidDays)) unpaid" }
            return words
        }

        /// Who covers it, as the website's sub pill says it.
        public func subWords(beforePosting: String = "The sub job posts when it's approved.") -> String {
            guard needsSub else { return "No sub needed." }
            guard let sub else { return beforePosting }
            switch sub.status {
            case "Filled": return "Sub: \(sub.sub ?? "booked")"
            case "Open": return "Finding a sub" + (sub.jobNo.map { " (\($0))" } ?? "")
            default: return "Sub job \(sub.status.lowercased())"
            }
        }

        public var subTone: String {
            guard needsSub else { return "" }
            switch sub?.status {
            case "Filled": return "ok"
            case "Open": return "warn"
            case "Unfilled": return "bad"
            default: return sub == nil ? "warn" : ""
            }
        }

        public var statusTone: String { CampusScreens.absenceTone(status) }

        /// The website offers Withdraw on a request, and on an approved absence that hasn't started.
        public func canWithdraw(today: String) -> Bool {
            status == "Requested" || (status == "Approved" && starts > today)
        }
    }

    /// The rows of campus_absences: who is out across the campus, or none when the person doesn't see them.
    public static func campusAbsences(_ json: JSONValue) -> [Absence] {
        guard json["allowed"]?.bool != false else { return [] }
        return Absence.list(json["rows"])
    }

    public static func absenceTone(_ status: String) -> String {
        switch status {
        case "Approved": return "ok"
        case "Requested": return "warn"
        case "Denied": return "bad"
        default: return ""
        }
    }

    // MARK: My day

    public struct Training: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var basis: String?
        public var due: String?
        public var status: String
        public var completedOn: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            title = json["title"]?.string ?? id
            basis = CampusScreens.filled(json["basis"]?.string)
            due = CampusScreens.filled(json["due"]?.string)
            status = json["status"]?.string ?? "To do"
            completedOn = CampusScreens.filled(json["completed_on"]?.string)
        }

        /// "Done Sep 12, 2026" or "Due Nov 1, 2026".
        public var dueWords: String {
            if status == "Complete" { return "Done \(CampusScreens.dayWords(completedOn))" }
            return due.map { "Due \(CampusScreens.dayWords($0))" } ?? "No due date"
        }

        public var tone: String {
            switch status {
            case "Complete": return "ok"
            case "Overdue": return "bad"
            case "Due soon": return "warn"
            default: return ""
            }
        }
    }

    public struct Credential: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var credential: String
        public var number: String?
        public var expires: String?
        public var status: String
        public var verified: Bool

        init?(json: JSONValue) {
            let name = json["credential"]?.string ?? ""
            guard let id = json["id"]?.text ?? CampusScreens.filled(name) else { return nil }
            self.id = id
            credential = name.isEmpty ? "Credential" : name
            number = CampusScreens.filled(json["number"]?.text)
            expires = CampusScreens.filled(json["expires"]?.string)
            status = json["status"]?.string ?? "Current"
            verified = json["verified"]?.bool ?? false
        }

        public var needsRenewal: Bool { status == "Expired" || status == "Critical" }

        public var expiresWords: String {
            expires.map { "Expires \(CampusScreens.dayWords($0))" } ?? "Doesn't expire"
        }

        public var tone: String {
            if needsRenewal { return "bad" }
            return status == "Expiring" ? "warn" : "ok"
        }
    }

    public struct Balance: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var balance: Double
        public var used: Double
        public var granted: Double

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? id
            balance = CampusScreens.number(json["balance"]) ?? 0
            used = CampusScreens.number(json["used_this_year"]) ?? 0
            granted = CampusScreens.number(json["granted_this_year"]) ?? 0
        }

        /// "3 days left, 0 used this year".
        public var words: String {
            "\(CampusScreens.daysWords(balance)) left, \(MaintenanceScreens.quantity(used)) used this year"
        }
    }

    /// Leave counted another way (family and medical leave, military leave), with what's left where it's counted.
    public struct OtherLeave: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var remaining: Double?
        public var counts: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? id
            remaining = CampusScreens.number(json["remaining"])
            counts = json["counts"]?.string ?? "workdays"
        }

        /// "Family and medical leave: 12 workweeks left", or nil when it isn't counted down.
        public var words: String? {
            guard let remaining else { return nil }
            let unit: String
            switch counts {
            case "workweeks": unit = "workweeks"
            case "calendar_days": unit = "calendar days"
            default: unit = "workdays"
            }
            return "\(name): \(MaintenanceScreens.quantity(remaining)) \(unit) left"
        }
    }

    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
    }

    public struct PayLine: Sendable, Equatable, Hashable {
        public var name: String
        public var hours: Double?
        public var amount: Double
        public var pretax: Bool
        public var employer: Bool

        init(json: JSONValue) {
            name = json["name"]?.string ?? json["code"]?.text ?? "Line"
            hours = CampusScreens.number(json["hours"])
            amount = CampusScreens.number(json["amount"]) ?? 0
            pretax = json["pretax"]?.bool ?? false
            employer = json["employer"]?.bool ?? false
        }
    }

    /// A paycheck, as payroll loaded it. The phone only shows it.
    public struct Stub: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var payDate: String
        public var gross: Double
        public var net: Double
        public var hours: Double?
        public var periodStart: String?
        public var periodEnd: String?
        public var source: String
        public var earnings: [PayLine]
        public var deductions: [PayLine]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            payDate = json["pay_date"]?.string ?? ""
            gross = CampusScreens.number(json["gross"]) ?? 0
            net = CampusScreens.number(json["net"]) ?? 0
            hours = CampusScreens.number(json["hours"])
            periodStart = CampusScreens.filled(json["period_start"]?.string)
            periodEnd = CampusScreens.filled(json["period_end"]?.string)
            source = json["source"]?.string ?? "payroll"
            earnings = (json["earnings"]?.array ?? []).map { PayLine(json: $0) }
            deductions = (json["deductions"]?.array ?? []).map { PayLine(json: $0) }
        }

        /// What came out of the person's own pay.
        public var mine: [PayLine] { deductions.filter { !$0.employer } }
        /// What the district paid for them, not taken from their pay.
        public var districtPaid: [PayLine] { deductions.filter(\.employer) }
        public var takenOut: Double { mine.reduce(0) { $0 + $1.amount } }
    }

    public struct Pattern: Sendable, Equatable, Identifiable, Hashable {
        public var name: String
        public var title: String?
        public var days: Double
        public var absences: Int
        public var nextToWeekend: Int
        public var unpaid: Double
        public var id: String { name + (title ?? "") }

        init?(json: JSONValue) {
            guard let name = CampusScreens.filled(CampusScreens.plain(json["name"]?.string)) else { return nil }
            self.name = name
            title = CampusScreens.filled(json["title"]?.string)
            days = CampusScreens.number(json["days"]) ?? 0
            absences = CampusScreens.int(json["absences"])
            nextToWeekend = CampusScreens.int(json["mon_fri"])
            unpaid = CampusScreens.number(json["unpaid"]) ?? 0
        }

        /// Half or more of the absences fall on a Monday or a Friday.
        public var weekendHeavy: Bool { absences > 0 && Double(nextToWeekend) / Double(absences) >= 0.5 }

        /// "6 absences, 7 days; 4 of 6 next to a weekend".
        public var words: String {
            var words = "\(absences) absences, \(CampusScreens.daysWords(days)); \(nextToWeekend) of \(absences) next to a weekend"
            if unpaid > 0 { words += "; \(CampusScreens.daysWords(unpaid)) unpaid" }
            return words
        }
    }

    /// The campus leader's part of My day: who is out, coverage, and what waits for them.
    public struct Leader: Sendable, Equatable {
        public var day: String
        public var campuses: [String]
        public var staff: Int
        public var out: [Absence]
        public var pending: [Absence]
        public var patterns: [Pattern]
        public var jobs: Int
        public var open: Int
        public var filled: Int
        public var unfilled: Int
        public var mayApprove: Bool
        public var openNextTwoWeeks: Int

        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            day = json["day"]?.string ?? ""
            campuses = CampusScreens.strings(json["campuses"]).map { CampusScreens.plain($0) }
            staff = CampusScreens.int(json["staff"])
            out = Absence.list(json["out"])
            pending = Absence.list(json["pending"])
            patterns = (json["patterns"]?.array ?? []).compactMap { Pattern(json: $0) }
            jobs = CampusScreens.int(json["coverage"]?["jobs"])
            open = CampusScreens.int(json["coverage"]?["open"])
            filled = CampusScreens.int(json["coverage"]?["filled"])
            unfilled = CampusScreens.int(json["coverage"]?["unfilled"])
            mayApprove = json["may_approve"]?.bool ?? false
            openNextTwoWeeks = CampusScreens.int(json["open_next_2_weeks"])
        }

        /// "Dec 21, 2026 at Riverbend Elementary".
        public var heading: String {
            let place = campuses.isEmpty ? "your campus" : campuses.joined(separator: ", ")
            return "\(CampusScreens.dayWords(day)) at \(place)"
        }

        /// Who's on first at the campus today, in short sentences.
        public var nextWords: String {
            var words: [String] = []
            words.append(out.isEmpty ? "Everyone is in today." : (out.count == 1 ? "1 person is out today." : "\(out.count) people are out today."))
            if jobs > 0 {
                words.append(open > 0 ? "\(filled) of \(jobs) sub jobs today are filled; \(open) still open." : "Every sub job today is filled.")
            }
            if mayApprove {
                switch pending.count {
                case 0: words.append("No leave request waits for you.")
                case 1: words.append("1 leave request waits for your approval.")
                default: words.append("\(pending.count) leave requests wait for your approval.")
                }
            }
            if openNextTwoWeeks > 0 {
                words.append(openNextTwoWeeks == 1 ? "1 sub job in the next two weeks is still open." : "\(openNextTwoWeeks) sub jobs in the next two weeks are still open.")
            }
            return words.joined(separator: " ")
        }
    }

    public struct Timesheet: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var weekStart: String
        public var hours: Double
        public var overtime: Double
        public var status: String
        public var note: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            weekStart = json["week_start"]?.string ?? ""
            hours = CampusScreens.number(json["hours"]) ?? 0
            overtime = CampusScreens.number(json["overtime_hours"]) ?? 0
            status = json["status"]?.string ?? "Open"
            note = CampusScreens.filled(json["note"]?.string)
        }

        /// "46.47 hours, 6.47 overtime".
        public var hoursWords: String {
            var words = String(format: "%.2f hours", hours)
            if overtime > 0 { words += String(format: ", %.2f overtime", overtime) }
            return words
        }

        /// The website offers Sign on an open or returned week once the week is over (it started over a week ago).
        public func canSign(weekAgo: String) -> Bool {
            (status == "Open" || status == "Returned") && weekStart < weekAgo
        }

        public var tone: String {
            switch status {
            case "Approved", "Paid": return "ok"
            case "Returned": return "bad"
            case "Submitted": return "warn"
            default: return ""
            }
        }
    }

    /// The time clock, for staff whose time is tracked.
    public struct TimeClock: Sendable, Equatable {
        public var tracked: Bool
        public var hasPin: Bool
        public var timesheets: [Timesheet]

        public init?(json: JSONValue?) {
            guard let json, json.object != nil, json["allowed"]?.bool != false else { return nil }
            tracked = json["tracked"]?.bool ?? true
            hasPin = json["has_pin"]?.bool ?? false
            timesheets = (json["timesheets"]?.array ?? []).compactMap { Timesheet(json: $0) }
        }
    }

    /// What the phone says once punch answers.
    public static func punched(_ json: JSONValue) -> (ok: Bool, words: String) {
        let result = outcome(json, filled(json["message"]?.string) ?? "Done.")
        return result
    }

    public struct MyDay: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isSub: Bool
        public var personId: String?
        public var name: String
        public var title: String?
        public var campus: String?
        public var campusId: String?
        public var supervisor: String?
        public var positionTitle: String?
        public var roles: [String]
        public var caps: [String]
        public var nextPay: String?
        public var contractAmount: Double?
        public var checkAmount: Double?
        public var payType: String?
        public var trsYears: Double?
        public var yearsHere: Double?
        public var stubs: [Stub]
        public var training: [Training]
        public var credentials: [Credential]
        public var absences: [Absence]
        public var balances: [Balance]
        public var favorites: [Person]
        public var leader: Leader?
        public var clock: Bool
        public var time: TimeClock?
        /// The clock-in card, with the jobs someone may clock in to (0323).
        public var mine: TimeScreens.MyTime?

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = CampusScreens.filled(json["reason"]?.string)
            isSub = json["is_sub"]?.bool ?? false
            personId = CampusScreens.filled(json["person"]?["id"]?.text)
            name = CampusScreens.plain(json["person"]?["name"]?.string)
            title = CampusScreens.filled(json["person"]?["title"]?.string)
            campus = CampusScreens.filled(CampusScreens.plain(json["campus"]?.string))
            campusId = CampusScreens.filled(json["campus_id"]?.text)
            supervisor = CampusScreens.filled(CampusScreens.plain(json["supervisor"]?.string))
            positionTitle = CampusScreens.filled(json["position"]?["title"]?.string)
            roles = CampusScreens.strings(json["roles"])
            caps = CampusScreens.strings(json["caps"])
            nextPay = CampusScreens.filled(json["calendar"]?["next_pay"]?.string)
            contractAmount = CampusScreens.number(json["pay"]?["numbers"]?["contract_amount"])
            checkAmount = CampusScreens.number(json["pay"]?["numbers"]?["check_amount"])
            payType = CampusScreens.filled(json["employee"]?["pay_type"]?.string)
            trsYears = CampusScreens.number(json["employee"]?["trs_service_years"])
            yearsHere = CampusScreens.number(json["employee"]?["years_here"])
            stubs = (json["stubs"]?.array ?? []).compactMap { Stub(json: $0) }
            training = (json["training"]?.array ?? []).compactMap { Training(json: $0) }
            credentials = (json["credentials"]?.array ?? []).compactMap { Credential(json: $0) }
            absences = Absence.list(json["absences"])
            balances = (json["leave"]?["balances"]?.array ?? []).compactMap { Balance(json: $0) }
            favorites = (json["favorites"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Person(id: id, name: CampusScreens.plain(row["name"]?.string))
            }
            leader = Leader(json: json["leader"])
            clock = json["clock"]?.bool ?? false
            time = clock ? TimeClock(json: json["time"]) : nil
            mine = clock ? TimeScreens.MyTime(json: json["time"]) : nil
        }

        public func has(_ capability: String) -> Bool { caps.contains(capability) }

        /// The first name, without "Dr." or "Ms.", as the website greets.
        public var firstName: String {
            var words = name.split(separator: " ").map(String.init)
            if let first = words.first, ["Dr.", "Mr.", "Ms.", "Mrs."].contains(first) { words.removeFirst() }
            return words.first ?? name
        }

        /// "Teacher, Grade 3 · Riverbend Elementary · reports to Maya Ellison".
        public var subtitle: String {
            var parts: [String] = []
            if let t = positionTitle ?? title { parts.append(t) }
            if let campus, campus != "District office" { parts.append(campus) }
            if let supervisor { parts.append("reports to \(supervisor)") }
            return parts.joined(separator: " · ")
        }

        public var trainingDone: Int { training.filter { $0.status == "Complete" }.count }
        public var trainingOverdue: [Training] { training.filter { $0.status == "Overdue" } }
        public var renewals: [Credential] { credentials.filter(\.needsRenewal) }

        /// The absences still to come, or the last four when none is.
        public func upcoming(today: String) -> [Absence] {
            let ahead = absences.filter { $0.ends >= today && ($0.status == "Requested" || $0.status == "Approved") }
            return ahead.isEmpty ? Array(absences.prefix(4)) : ahead
        }

        /// "$38,795 this year · $2,041.85 per check", or the check amount alone.
        public var payWords: String? {
            if let contractAmount {
                var words = "\(CampusScreens.dollars(contractAmount)) this year"
                if let checkAmount { words += " · \(CampusScreens.money(checkAmount)) per check" }
                return words
            }
            if let checkAmount { return "\(CampusScreens.money(checkAmount)) per check" }
            return nil
        }

        /// Who's on first for the person today, in short sentences.
        public func nextWords(today: String) -> String {
            var words: [String] = []
            if let overdue = trainingOverdue.first {
                words.append(trainingOverdue.count == 1
                             ? "Required training is overdue: \(overdue.title)."
                             : "\(trainingOverdue.count) required trainings are overdue, starting with \(overdue.title).")
            }
            if let renewal = renewals.first {
                words.append("\(renewal.credential) needs renewal. Human Resources verifies the new one.")
            }
            let waiting = absences.filter { $0.status == "Requested" && $0.ends >= today }
            if let first = waiting.first {
                let who = supervisor ?? "your supervisor"
                words.append(waiting.count == 1
                             ? "Your leave on \(first.whenWords) is waiting for \(who) to approve it."
                             : "\(waiting.count) leave requests are waiting for \(who) to approve them.")
            }
            if let mine, mine.tracked, !mine.exceptions.isEmpty {
                words.append("Your time this week has a problem to fix with your supervisor.")
            }
            if let nextPay { words.append("Your next payday is \(CampusScreens.dayWords(nextPay)).") }
            if words.isEmpty { return "Nothing waits for you today." }
            return words.joined(separator: " ")
        }
    }

    // MARK: Requesting leave

    public struct LeaveType: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var paid: Bool
        public var protectsJob: Bool
    }

    /// The leave types the request form offers, from campus_app_leave_types.
    public static func leaveTypes(_ json: JSONValue) -> (allowed: Bool, reason: String?, types: [LeaveType]) {
        let types: [LeaveType] = (json["types"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text, !id.isEmpty else { return nil }
            return LeaveType(id: id, name: row["name"]?.string ?? id, paid: row["paid"]?.bool ?? true,
                             protectsJob: row["protects_job"]?.bool ?? false)
        }
        return (json["allowed"]?.bool ?? false, filled(json["reason"]?.string), types)
    }

    /// The website's Request leave form (campus_request_absence): for the person, or, for the campus office, for a
    /// staff member.
    public struct LeaveRequest: Sendable, Equatable {
        /// The staff member, when the office enters it for someone. Empty for the person's own request.
        public var person = ""
        public var forStaff = false
        public var leaveType = ""
        public var starts = Date()
        public var ends: Date?
        public var portion = "Full day"
        public var needsSub = true
        /// A favorite sub who already agreed to come.
        public var prearranged = ""
        public var subNotes = ""
        public var note = ""

        public init(forStaff: Bool = false) {
            self.forStaff = forStaff
        }

        /// What still stops it from being sent, in plain words. Empty when it can be sent.
        public func problems(calendar: Calendar = .current) -> [String] {
            var out: [String] = []
            if forStaff, CampusScreens.filled(person) == nil { out.append("Choose the staff member.") }
            if CampusScreens.filled(leaveType) == nil { out.append("Choose the leave.") }
            if let ends {
                let a = CampusScreens.isoDay(starts, calendar: calendar)
                let b = CampusScreens.isoDay(ends, calendar: calendar)
                if b < a { out.append("The last day is before the first day.") }
                if portion != "Full day", b != a { out.append("A half-day absence is one day. Enter longer absences as whole days.") }
            }
            return out
        }

        /// The arguments for campus_request_absence, as the website sends them, or nil while something is missing.
        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard problems(calendar: calendar).isEmpty else { return nil }
            let first = CampusScreens.isoDay(starts, calendar: calendar)
            var last: JSONValue = .null
            if let ends {
                let day = CampusScreens.isoDay(ends, calendar: calendar)
                if day != first { last = .string(day) }
            }
            return .object([
                "p_person": forStaff ? JSONValue.string(person) : JSONValue.null,
                "p_leave_type": .string(leaveType),
                "p_starts": .string(first),
                "p_ends": last,
                "p_portion": .string(portion),
                "p_note": CampusScreens.text(note),
                "p_needs_sub": .bool(needsSub),
                "p_sub_notes": needsSub ? CampusScreens.text(subNotes) : JSONValue.null,
                "p_prearranged": needsSub && !forStaff ? CampusScreens.text(prearranged) : JSONValue.null,
                "p_event_date": .null,
            ])
        }

        /// What the phone reads back before sending.
        public func readBack(leaveName: String?, personName: String?, calendar: Calendar = .current) -> String {
            let first = CampusScreens.isoDay(starts, calendar: calendar)
            let last = ends.map { CampusScreens.isoDay($0, calendar: calendar) }
            var days = CampusScreens.span(first, last)
            if portion != "Full day" { days += ", \(portion.lowercased())" }
            let leave = leaveName ?? "leave"
            let who = forStaff ? "Enter \(leave) for \(personName ?? "the staff member")" : "Ask for \(leave)"
            var words = "\(who) on \(days)?"
            words += needsSub ? " The sub job goes out to subs right away." : " No sub is needed."
            if !forStaff { words += " Your supervisor approves it." }
            return words
        }
    }

    /// What the phone says once campus_request_absence answers, as the website says it.
    public static func requestSent(_ json: JSONValue) -> (ok: Bool, words: String) {
        if json["allowed"]?.bool == false {
            return (false, filled(json["reason"]?.string) ?? "K12 Stack did not send the request.")
        }
        let workdays = number(json["workdays"]) ?? 0
        let unpaid = number(json["unpaid_days"]) ?? 0
        let dock = number(json["dock_amount"]) ?? 0
        var words = unpaid > 0
            ? "Sent. \(daysWords(unpaid)) aren't covered by leave and would be docked \(money(dock))."
            : "Sent: \(daysWords(workdays)), covered by leave."
        if let job = json["sub_job"], job.object != nil {
            let no = job["job_no"]?.text ?? "The sub job"
            if job["status"]?.string == "Filled" {
                words += " \(plain(job["sub"]?.string)) is booked (\(no))."
            } else {
                words += " Sub job \(no) went out by email, and as a phone notice to subs who turned those on."
            }
        } else if json["needs_sub"]?.bool == true {
            words += " The sub job goes out when it is approved."
        }
        return (true, words)
    }

    /// What the phone says once approve_absence answers.
    public static func approved(_ json: JSONValue) -> (ok: Bool, words: String) {
        let dock = number(json["dock_amount"]) ?? 0
        return outcome(json, dock > 0 ? "Approved. Payroll was told to dock \(money(dock))." : "Approved.")
    }

    // MARK: Work order and tech ticket from My day

    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var key: String
        public var name: String
    }

    /// The campuses and categories for My day's quick forms (campus_app_request_options).
    public struct RequestOptions: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var campuses: [Place]
        public var workOrderCategories: [String]
        public var ticketCategories: [String]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let key = row["key"]?.text, !key.isEmpty else { return nil }
                return Place(id: row["id"]?.text ?? key, key: key, name: CampusScreens.plain(row["name"]?.string))
            }
            workOrderCategories = CampusScreens.strings(json["wo_categories"])
            ticketCategories = CampusScreens.strings(json["it_categories"])
        }

        /// The campus's key for the person's own campus, by its id from my_day.
        public func key(forCampus id: String?) -> String? {
            guard let id else { return nil }
            return campuses.first { $0.id == id }?.key
        }
    }

    /// How urgent, as the website's quick forms offer it.
    public static let urgencies = ["Low", "Medium", "High", "Critical"]
    /// A work order calls its most urgent an Emergency. Until 0360 the form sent "Critical", which the server refused.
    public static let workOrderUrgencies = ["Low", "Medium", "High", "Emergency"]

    /// My day's Work order for Maintenance (create_work_order) or Tech ticket for IT (create_it_ticket).
    public struct QuickRequest: Sendable, Equatable {
        public enum Kind: String, Sendable { case workOrder, ticket }
        public var kind: Kind
        public var title = ""
        public var campusKey = ""
        public var room = ""
        public var category = ""
        public var priority = "Medium"
        public var detail = ""
        /// One reference per form, so sending twice opens one work order.
        public var clientRef = UUID().uuidString

        public init(kind: Kind) {
            self.kind = kind
        }

        /// How urgent, in the words the stack that gets it takes.
        public var urgencies: [String] { kind == .workOrder ? CampusScreens.workOrderUrgencies : CampusScreens.urgencies }

        public var problems: [String] {
            var out: [String] = []
            if CampusScreens.filled(title) == nil { out.append("Say what's wrong.") }
            if CampusScreens.filled(campusKey) == nil { out.append("Choose the campus.") }
            if kind == .workOrder, CampusScreens.filled(room) == nil { out.append("Say the room or area.") }
            return out
        }

        /// The arguments, as the website sends them, from the iPhone app.
        public func args(requestedBy: String?) -> JSONValue? {
            guard problems.isEmpty else { return nil }
            switch kind {
            case .workOrder:
                return .object([
                    "p_title": CampusScreens.text(title),
                    "p_detail": CampusScreens.text(detail),
                    "p_location_key": .string(campusKey),
                    "p_asset_key": .null,
                    "p_priority": .string(priority),
                    "p_requested_by": requestedBy.map { JSONValue.string($0) } ?? JSONValue.null,
                    "p_channel": .string("iPhone app"),
                    "p_assign_to": .null,
                    "p_category": CampusScreens.text(category),
                    "p_room": CampusScreens.text(room),
                    "p_client_ref": .string(clientRef),
                    "p_estimated_cost": .null,
                ])
            case .ticket:
                return .object([
                    "p_title": CampusScreens.text(title),
                    "p_detail": CampusScreens.text(detail),
                    "p_category": CampusScreens.filled(category).map { JSONValue.string($0) } ?? JSONValue.string("Device"),
                    "p_priority": .string(priority),
                    "p_location_key": .string(campusKey),
                    "p_room": CampusScreens.text(room),
                    "p_device_key": .null,
                    "p_requester": .null,
                    "p_channel": .string("iPhone app"),
                    "p_assign_to": .null,
                ])
            }
        }

        public func readBack(campusName: String?) -> String {
            let what = CampusScreens.filled(title) ?? "it"
            let place = [campusName, CampusScreens.filled(room)].compactMap { $0 }.joined(separator: ", ")
            let to = kind == .workOrder ? "Send to Maintenance" : "Send to IT"
            return "\(to): \(what)\(place.isEmpty ? "" : " at \(place)"), \(priority.lowercased()) urgency?"
        }
    }

    /// What the phone says once create_work_order or create_it_ticket answers.
    public static func quickSent(_ json: JSONValue, kind: QuickRequest.Kind) -> (ok: Bool, words: String) {
        let id = json["id"]?.text
        switch kind {
        case .workOrder:
            return outcome(json, "\(id ?? "The work order") went to Maintenance. You'll see updates under Work orders.")
        case .ticket:
            return outcome(json, "\(id ?? "The ticket") opened with IT.")
        }
    }

    // MARK: My HR

    public struct OnboardingItem: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var label: String
        public var due: String?
        public var done: Bool
        public var owner: String
        /// A federal paper or a document to sign (0870): done on My papers, never checked off by hand.
        public var isPaper: Bool = false

        /// The employee checks off their own items; Human Resources checks off the rest.
        public var isMine: Bool { owner == "employee" }
    }

    /// An absence on My HR's leave list.
    public struct LeaveRecord: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var leaveType: String
        public var leaveName: String
        public var starts: String
        public var ends: String
        public var workdays: Double
        public var dock: Double
        public var status: String

        public var whenWords: String { CampusScreens.span(starts, ends) }
        public var tone: String { CampusScreens.absenceTone(status) }
    }

    public struct CaseNote: Sendable, Equatable, Hashable {
        public var kind: String
        public var at: String
        public var body: String
    }

    /// A discipline, grievance or accommodation case of the person's own (my_relations).
    public struct RelationsCase: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var caseNo: String
        public var kind: String
        public var stepName: String?
        public var category: String?
        public var title: String
        public var status: String
        public var openedOn: String?
        public var summary: String?
        public var expectations: String?
        public var requested: String?
        public var granted: String?
        public var due: String?
        public var acknowledgedAt: String?
        public var notes: [CaseNote]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            caseNo = json["case_no"]?.text ?? ""
            kind = json["kind"]?.string ?? "Case"
            stepName = CampusScreens.filled(json["step_name"]?.string)
            category = CampusScreens.filled(json["category"]?.string)
            title = json["title"]?.string ?? kind
            status = json["status"]?.string ?? ""
            openedOn = CampusScreens.filled(json["opened_on"]?.string)
            summary = CampusScreens.filled(json["summary"]?.string)
            expectations = CampusScreens.filled(json["expectations"]?.string)
            requested = CampusScreens.filled(json["requested"]?.string)
            granted = CampusScreens.filled(json["granted"]?.string)
            due = CampusScreens.filled(json["due"]?.string)
            acknowledgedAt = CampusScreens.filled(json["acknowledged_at"]?.string)
            notes = (json["notes"]?.array ?? []).map { row in
                CaseNote(kind: row["kind"]?.string ?? "Note", at: row["at"]?.string ?? "", body: row["body"]?.string ?? "")
            }
        }

        /// "Written warning (Attendance)" for a discipline, the kind otherwise.
        public var whatWords: String {
            if kind == "Discipline", let stepName {
                return category.map { "\(stepName) (\($0))" } ?? stepName
            }
            return kind
        }

        public var canAcknowledge: Bool { kind == "Discipline" && acknowledgedAt == nil && status != "Rescinded" }

        public func canAppeal(today: String) -> Bool {
            guard kind == "Grievance", status == "Decided", let due else { return false }
            return due >= today
        }

        public var tone: String {
            switch status {
            case "Closed", "Granted", "Decided", "Acknowledged": return "ok"
            case "Rescinded", "Denied": return ""
            default: return "warn"
            }
        }
    }

    public struct MyHR: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var personId: String?
        public var name: String
        public var positionTitle: String?
        public var supervisor: String?
        public var payLines: [String]
        public var payDates: [String]
        public var nextPay: String?
        public var daysWorked: Int?
        public var contractDays: Int?
        public var calendarCode: String?
        public var checkAmount: Double?
        public var onboarding: [OnboardingItem]
        public var credentials: [Credential]
        public var clearance: String?
        public var balances: [Balance]
        public var otherLeave: [OtherLeave]
        public var leave: [LeaveRecord]
        public var time: TimeClock?
        /// The clock-in card, extra duty, comp time and grant time records (0323).
        public var mine: TimeScreens.MyTime?
        public var cases: [RelationsCase]

        /// From my_hr, with my_leave, my_time and my_relations where the district has them set up.
        public init(hr: JSONValue, leave: JSONValue?, time: JSONValue?, relations: JSONValue?) {
            allowed = hr["allowed"]?.bool ?? true
            reason = CampusScreens.filled(hr["reason"]?.string)
            personId = CampusScreens.filled(hr["person"]?["id"]?.text)
            name = CampusScreens.plain(hr["person"]?["name"]?.string)
            positionTitle = CampusScreens.filled(hr["position"]?["title"]?.string)
            supervisor = CampusScreens.filled(CampusScreens.plain(hr["supervisor"]?.string))
            payLines = CampusScreens.strings(hr["pay"]?["lines"])
            payDates = CampusScreens.strings(hr["calendar"]?["pay_dates"])
            nextPay = CampusScreens.filled(hr["calendar"]?["next_pay"]?.string)
            daysWorked = CampusScreens.number(hr["calendar"]?["days_worked"]).map { Int($0) }
            contractDays = CampusScreens.number(hr["calendar"]?["contract_days"]).map { Int($0) }
            calendarCode = CampusScreens.filled(hr["calendar"]?["code"]?.text)
            checkAmount = CampusScreens.number(hr["pay"]?["numbers"]?["check_amount"])
            onboarding = (hr["onboarding"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return OnboardingItem(id: id, label: row["label"]?.string ?? "", due: CampusScreens.filled(row["due"]?.string),
                                      done: row["done"]?.bool ?? false, owner: row["owner"]?.string ?? "hr",
                                      isPaper: row["paper"]?.string != nil)
            }
            credentials = (hr["credentials"]?.array ?? []).compactMap { Credential(json: $0) }
            clearance = CampusScreens.filled(hr["clearance"]?.string)
            let balances = (leave?["balances"]?.array ?? []).compactMap { Balance(json: $0) }
            let other = (leave?["other_leave"]?.array ?? []).compactMap { OtherLeave(json: $0) }
            self.balances = balances
            otherLeave = other
            self.leave = (leave?["absences"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                let type = row["leave_type"]?.text ?? ""
                let name = other.first(where: { $0.id == type })?.name ?? balances.first(where: { $0.id == type })?.name ?? type
                let starts = row["starts"]?.string ?? ""
                return LeaveRecord(id: id, leaveType: type, leaveName: name, starts: starts, ends: row["ends"]?.string ?? starts,
                                   workdays: CampusScreens.number(row["workdays"]) ?? 0,
                                   dock: CampusScreens.number(row["dock_amount"]) ?? 0, status: row["status"]?.string ?? "")
            }
            let clock = TimeClock(json: time)
            self.time = clock?.tracked == true ? clock : nil
            mine = TimeScreens.MyTime(json: time)
            cases = (relations?["cases"]?.array ?? []).compactMap { RelationsCase(json: $0) }
        }

        public var toDo: [OnboardingItem] { onboarding.filter { !$0.done } }

        /// The next six paydays from today.
        public func paydays(from today: String) -> [String] {
            Array(payDates.filter { $0 >= today }.prefix(6))
        }

        /// "89 of 187 days, 187SEP calendar".
        public var daysWords: String? {
            guard let contractDays else { return nil }
            var words = "\(daysWorked ?? 0) of \(contractDays) days"
            if let calendarCode { words += ", \(calendarCode) calendar" }
            return words
        }

        public var otherLeaveWords: String? {
            let words = otherLeave.compactMap(\.words)
            return words.isEmpty ? nil : words.joined(separator: " · ")
        }

        /// Who's on first in the person's own HR record.
        public func nextWords(today: String) -> String {
            var words: [String] = []
            let mine = toDo.filter(\.isMine)
            if let first = mine.first {
                words.append(mine.count == 1 ? "One thing is yours to do: \(first.label)." : "\(mine.count) things are yours to do, starting with \(first.label).")
            }
            let hrItems = toDo.filter { !$0.isMine }
            if !hrItems.isEmpty {
                words.append(hrItems.count == 1 ? "Human Resources has 1 onboarding step left." : "Human Resources has \(hrItems.count) onboarding steps left.")
            }
            if let ack = cases.first(where: \.canAcknowledge) {
                words.append("\(ack.caseNo) waits for you to acknowledge receiving it.")
            }
            if let time, let sheet = time.timesheets.first(where: { $0.status == "Returned" }) {
                words.append("Your timesheet for the week of \(CampusScreens.dayWords(sheet.weekStart)) came back to fix.")
            }
            if let nextPay { words.append("Your next payday is \(CampusScreens.dayWords(nextPay)).") }
            return words.isEmpty ? "Nothing waits for you." : words.joined(separator: " ")
        }
    }

    /// The lines of leave_explainer or timesheet_explainer, or the refusal.
    public static func explainer(_ json: JSONValue) -> (ok: Bool, lines: [String]) {
        if json["allowed"]?.bool == false {
            return (false, [filled(json["reason"]?.string) ?? "K12 Stack could not explain it."])
        }
        return (true, strings(json["lines"]))
    }

    /// The website's File a grievance form.
    public struct GrievanceDraft: Sendable, Equatable {
        public var eventDate = Date()
        public var title = ""
        public var summary = ""
        public var relief = ""

        public init() {}

        public var problems: [String] {
            var out: [String] = []
            if CampusScreens.filled(title) == nil { out.append("Give it a title.") }
            if CampusScreens.filled(summary) == nil { out.append("Say what happened.") }
            if CampusScreens.filled(relief) == nil { out.append("Say what you are asking for.") }
            return out
        }

        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard problems.isEmpty else { return nil }
            return .object([
                "p_event_date": .string(CampusScreens.isoDay(eventDate, calendar: calendar)),
                "p_title": CampusScreens.text(title),
                "p_summary": CampusScreens.text(summary),
                "p_relief": CampusScreens.text(relief),
            ])
        }
    }

    /// What the phone says once file_grievance answers.
    public static func grievanceFiled(_ json: JSONValue) -> (ok: Bool, words: String) {
        let due = filled(json["due"]?.string).map { " Your supervisor decides by \(dayWords($0))." } ?? ""
        return outcome(json, "Filed." + due)
    }

    /// The bases the website's accommodation form offers.
    public static let accommodationBases = ["Disability (ADA)", "Pregnancy (PWFA)", "Religious practice"]

    /// The arguments for request_accommodation, or nil without a request.
    public static func accommodationArgs(basis: String, requested: String) -> JSONValue? {
        guard let requested = filled(requested), accommodationBases.contains(basis) else { return nil }
        return .object(["p_basis": .string(basis), "p_requested": .string(requested)])
    }

    /// A kiosk PIN is 4 to 8 digits.
    public static func pinProblem(_ pin: String) -> String? {
        let ok = (4...8).contains(pin.count) && pin.allSatisfy { $0.isASCII && $0.isNumber }
        return ok ? nil : "A PIN is 4 to 8 digits."
    }

    // MARK: Staff

    public struct StaffMember: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var campus: String?
        public var email: String?
        public var roles: [String]
        public var out: Bool
    }

    public struct StaffList: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [StaffMember]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            rows = (json["rows"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text, !id.isEmpty else { return nil }
                return StaffMember(id: id, name: CampusScreens.plain(row["name"]?.string), title: row["title"]?.string ?? "",
                                   campus: CampusScreens.filled(CampusScreens.plain(row["campus"]?.string)),
                                   email: CampusScreens.filled(row["email"]?.string), roles: CampusScreens.strings(row["roles"]),
                                   out: row["out"]?.bool ?? false)
            }
        }

        public var outToday: [StaffMember] { rows.filter(\.out) }

        public func matching(_ search: String) -> [StaffMember] {
            guard let q = CampusScreens.filled(search)?.lowercased() else { return rows }
            return rows.filter { $0.name.lowercased().contains(q) || $0.title.lowercased().contains(q) }
        }
    }

    // MARK: Subs (the fill board)

    public struct SubJob: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var jobNo: String
        public var title: String
        public var campus: String
        public var starts: String
        public var ends: String
        public var startTime: String
        public var endTime: String
        public var portion: String
        public var reason: String
        public var absent: String?
        public var notes: String?
        public var status: String
        public var offers: Int
        public var opened: Int
        public var declined: Int
        public var stage: String?
        /// When the next group of subs is told, in words, and whether everyone who can take it has been told (0808).
        public var nextGroup: String?
        public var allTold: Bool
        public var sub: String?
        public var subPhone: String?
        public var via: String?
        public var confirmCode: String?
        public var pay: Double?
        /// On a substitute's own list: whose class it covers.
        public var covering: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            jobNo = json["job_no"]?.text ?? ""
            title = json["title"]?.string ?? "Sub job"
            campus = CampusScreens.plain(json["campus"]?.string)
            starts = json["starts"]?.string ?? ""
            ends = json["ends"]?.string ?? starts
            startTime = json["start_time"]?.string ?? ""
            endTime = json["end_time"]?.string ?? ""
            portion = json["portion"]?.string ?? "Full day"
            reason = json["reason"]?.string ?? "Absence"
            absent = CampusScreens.filled(CampusScreens.plain(json["absent"]?.string))
            notes = CampusScreens.filled(json["notes"]?.string)
            status = json["status"]?.string ?? "Open"
            offers = CampusScreens.int(json["offers"])
            opened = CampusScreens.int(json["opened"])
            declined = CampusScreens.int(json["declined"])
            stage = CampusScreens.filled(json["stage"]?.string)
            nextGroup = CampusScreens.filled(json["next_group"]?.string)
            allTold = json["all_told"]?.bool ?? false
            sub = CampusScreens.filled(CampusScreens.plain(json["sub"]?.string))
            subPhone = CampusScreens.filled(json["sub_phone"]?.string)
            via = CampusScreens.filled(json["via"]?.string)
            confirmCode = CampusScreens.filled(json["confirm_code"]?.text)
            pay = CampusScreens.number(json["pay"])
            covering = CampusScreens.filled(CampusScreens.plain(json["covering"]?.string))
        }

        static func list(_ json: JSONValue?) -> [SubJob] {
            (json?.array ?? []).compactMap { SubJob(json: $0) }
        }

        /// "Dec 22, 2026 · 7:30 AM to 3:30 PM (morning)".
        public var whenWords: String {
            var words = CampusScreens.span(starts, ends)
            if !startTime.isEmpty { words += " · \(startTime) to \(endTime)" }
            if portion != "Full day" { words += " (\(portion.lowercased()))" }
            return words
        }

        /// "For Rosa Mendez", "Vacancy".
        public var forWords: String {
            if let covering { return "Covering for \(covering)" }
            if reason == "Absence", let absent { return "For \(absent)" }
            return reason
        }

        /// Where the job stands, as the website's fill board says it.
        public var progressWords: String {
            switch status {
            case "Open":
                var words = "Sent to \(offers) sub\(offers == 1 ? "" : "s") · \(opened) opened · \(declined) passed"
                if stage == "Favorites" { words += " · favorites first" }
                if let nextGroup {
                    words += " · next group is told \(nextGroup)"
                } else if allTold {
                    words += " · everyone who can take it has it"
                }
                return words
            case "Filled":
                let how = (via ?? "").lowercased() == "office" ? "the office" : (via ?? "the app").lowercased()
                var words = "\(sub ?? "A sub") has it, accepted by \(how)"
                if let confirmCode { words += " · confirmation \(confirmCode)" }
                return words
            case "Unfilled": return "No sub took it."
            default: return status
            }
        }

        public var tone: String {
            switch status {
            case "Open": return "warn"
            case "Filled": return "ok"
            case "Unfilled": return "bad"
            default: return ""
            }
        }

        /// "$110.00 a day".
        public var payWords: String? { pay.map { "\(CampusScreens.money($0)) a day" } }
    }

    public struct Position: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var campus: String
        public var holder: String?

        /// "Teacher, Grade 5 · Riverbend Elementary (vacant)".
        public var words: String {
            "\(title) · \(campus)" + (holder.map { " (\($0))" } ?? " (vacant)")
        }
    }

    public struct JobDay: Sendable, Equatable, Identifiable {
        public var day: String
        public var jobs: [SubJob]
        public var id: String { day }
    }

    public struct FillBoard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var contact: Bool
        public var jobs: [SubJob]
        public var positions: [Position]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            contact = json["contact"]?.bool ?? false
            jobs = SubJob.list(json["jobs"])
            positions = (json["positions"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Position(id: id, title: row["title"]?.string ?? "Position", campus: CampusScreens.plain(row["campus"]?.string),
                                holder: CampusScreens.filled(CampusScreens.plain(row["holder"]?.string)))
            }
        }

        public var openCount: Int { jobs.filter { $0.status == "Open" }.count }
        public var filledCount: Int { jobs.filter { $0.status == "Filled" }.count }
        public var unfilledCount: Int { jobs.filter { $0.status == "Unfilled" }.count }

        public func today(_ today: String) -> [SubJob] { jobs.filter { $0.starts <= today && $0.ends >= today } }

        /// The jobs by the day they start, in order.
        public var byDay: [JobDay] {
            let days = Array(Set(jobs.map(\.starts))).sorted()
            return days.map { d in JobDay(day: d, jobs: jobs.filter { $0.starts == d }) }
        }

        /// Who's on first on the fill board.
        public func nextWords(today: String) -> String {
            let now = self.today(today)
            var words: [String] = []
            if !now.isEmpty {
                let filled = now.filter { $0.status == "Filled" }.count
                words.append("Today: \(filled) of \(now.count) sub jobs filled.")
            }
            words.append(openCount == 0 ? "No sub job is open." : (openCount == 1 ? "1 sub job is still open." : "\(openCount) sub jobs are still open."))
            if openCount > 0 { words.append("Subs get it by email and phone notice; call down the list if it's close to the day.") }
            return words.joined(separator: " ")
        }
    }

    /// The arguments for campus_job_action: "resend", "release", "cancel" or "no_sub_needed".
    public static func jobActionArgs(job: String, action: String, note: String = "") -> JSONValue? {
        guard ["resend", "release", "cancel", "no_sub_needed"].contains(action) else { return nil }
        if action != "resend", filled(note) == nil { return nil }
        return .object(["p_job": .string(job), "p_action": .string(action), "p_note": text(note)])
    }

    /// What the phone says once campus_job_action answers.
    public static func jobActionDone(_ json: JSONValue, action: String) -> (ok: Bool, words: String) {
        let offered = int(json["offered"])
        switch action {
        case "resend":
            return outcome(json, offered > 0 ? "Sent to \(offered) more sub\(offered == 1 ? "" : "s")."
                                              : "Every eligible sub already has it. Call down the list instead.")
        case "release":
            return outcome(json, "Reopened and sent to \(offered) sub\(offered == 1 ? "" : "s").")
        default:
            return outcome(json, "Done. A booked sub was told by email, and by a phone notice if they turned those on.")
        }
    }

    /// A sub the office can call for a job (campus_job_subs).
    public struct Candidate: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var phone: String?
        public var kinds: [String]
        public var favorite: Bool
        public var certified: Bool
        public var workedHere: Int
        public var offer: String?
        public var opened: Bool
        public var response: String?
        public var whyNot: String?
        /// This campus asked for no offers to them, and why (sub_keep_away).
        public var keptAway: Bool = false
        public var keptAwayWhy: String?

        /// "Declined", "Opened", "Sent", "Queued" or "Not sent".
        public var offerWords: String {
            if let response { return response }
            if opened { return "Opened" }
            if offer == "Queued" { return "Queued" }
            return offer == nil ? "Not sent" : "Sent"
        }
    }

    public struct JobSubs: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var contact: Bool
        public var subs: [Candidate]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            contact = json["contact"]?.bool ?? false
            subs = (json["subs"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Candidate(id: id, name: CampusScreens.plain(row["name"]?.string), phone: CampusScreens.filled(row["phone"]?.string),
                                 kinds: CampusScreens.strings(row["kinds"]), favorite: row["favorite"]?.bool ?? false,
                                 certified: row["certified"]?.bool ?? false, workedHere: CampusScreens.int(row["worked_here"]),
                                 offer: CampusScreens.filled(row["offer"]?.string), opened: !(row["opened"]?.isNull ?? true),
                                 response: CampusScreens.filled(row["response"]?.string),
                                 whyNot: CampusScreens.filled(row["why_not"]?.string), keptAway: row["kept_away"]?.bool ?? false,
                                 keptAwayWhy: CampusScreens.filled(row["kept_away_why"]?.string))
            }
        }

        /// The subs who can take it: favorites first, then those who've worked here, as the server orders them.
        public var eligible: [Candidate] { subs.filter { $0.whyNot == nil } }
        public var cannot: [Candidate] { subs.filter { $0.whyNot != nil } }
    }

    /// The arguments for campus_assign_sub, after the sub said yes on the phone.
    public static func assignArgs(job: String, sub: String) -> JSONValue {
        .object(["p_job": .string(job), "p_sub": .string(sub), "p_note": .string("Confirmed by phone")])
    }

    /// The arguments for sub_keep_away: stop offers from this campus, with the reason, or start them again. Nil without a reason.
    public static func keepAwayArgs(job: String, sub: String, on: Bool, why: String) -> JSONValue? {
        let reason = why.trimmingCharacters(in: .whitespacesAndNewlines)
        if on, reason.count < 5 { return nil }
        return .object(["p_job": .string(job), "p_sub": .string(sub), "p_on": .bool(on), "p_why": on ? JSONValue.string(reason) : JSONValue.null])
    }

    /// What the phone says once sub_keep_away answers.
    public static func keptAway(_ json: JSONValue) -> (ok: Bool, words: String) {
        outcome(json, filled(json["say"]?.string) ?? "Saved.")
    }

    /// What the phone says once campus_assign_sub or sub_accept answers.
    public static func booked(_ json: JSONValue, name: String?) -> (ok: Bool, words: String) {
        let code = filled(json["confirm_code"]?.text).map { " Confirmation \($0)." } ?? ""
        if let name { return outcome(json, "\(name) is booked.\(code)") }
        return outcome(json, "It's yours.\(code) Check in at the front office.")
    }

    /// The website's Post a sub job form (campus_post_job), for a vacancy or extra coverage.
    public struct PostJob: Sendable, Equatable {
        public var position = ""
        public var reason = "Vacancy"
        public var starts = Date()
        public var ends: Date?
        public var portion = "Full day"
        public var notes = ""

        public init() {}

        public func problems(calendar: Calendar = .current) -> [String] {
            var out: [String] = []
            if CampusScreens.filled(position) == nil { out.append("Choose the position.") }
            if let ends, CampusScreens.isoDay(ends, calendar: calendar) < CampusScreens.isoDay(starts, calendar: calendar) {
                out.append("The last day is before the first day.")
            }
            return out
        }

        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard problems(calendar: calendar).isEmpty else { return nil }
            return .object([
                "p_position": .string(position),
                "p_starts": .string(CampusScreens.isoDay(starts, calendar: calendar)),
                "p_ends": ends.map { JSONValue.string(CampusScreens.isoDay($0, calendar: calendar)) } ?? JSONValue.null,
                "p_portion": .string(portion),
                "p_notes": CampusScreens.text(notes),
                "p_reason": .string(reason),
            ])
        }

        public func readBack(positionWords: String?, calendar: Calendar = .current) -> String {
            let first = CampusScreens.isoDay(starts, calendar: calendar)
            let last = ends.map { CampusScreens.isoDay($0, calendar: calendar) }
            return "Post a sub job for \(positionWords ?? "the position") on \(CampusScreens.span(first, last))? It goes out by email, and as a phone notice to subs who turned those on: favorites first, then everyone else in groups."
        }
    }

    /// What the phone says once campus_post_job answers.
    public static func jobPosted(_ json: JSONValue) -> (ok: Bool, words: String) {
        let offered = int(json["offered"])
        let no = json["job_no"]?.text ?? "The job"
        return outcome(json, "\(no) posted and sent to \(offered) eligible sub\(offered == 1 ? "" : "s").")
    }

    // MARK: Access

    public struct TeamMember: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String?
        public var roles: [String]
    }

    public struct RoleChoice: Sendable, Equatable, Identifiable, Hashable {
        public var name: String
        public var base: String
        public var id: String { name }
        public var words: String { name == base ? name : "\(name) (\(base))" }
    }

    /// The people on the campus team, from campus_app_access.
    public struct Team: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var canAdd: Bool
        public var department: String?
        public var departmentName: String?
        public var team: [TeamMember]
        public var candidates: [TeamMember]
        public var roles: [RoleChoice]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            canAdd = json["can_add"]?.bool ?? false
            department = CampusScreens.filled(json["department"]?.string)
            departmentName = CampusScreens.filled(CampusScreens.plain(json["department_name"]?.string))
            team = Team.members(json["team"])
            candidates = Team.members(json["candidates"])
            roles = (json["roles"]?.array ?? []).compactMap { row in
                guard let name = row["name"]?.string else { return nil }
                return RoleChoice(name: name, base: row["base"]?.string ?? name)
            }
        }

        static func members(_ rows: JSONValue?) -> [TeamMember] {
            (rows?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return TeamMember(id: id, name: CampusScreens.plain(row["name"]?.string), title: CampusScreens.filled(row["title"]?.string),
                                  roles: CampusScreens.strings(row["roles"]))
            }
        }

        /// "Riverbend Elementary's team" or "Every staff member".
        public var heading: String {
            departmentName.map { "\($0)'s team" } ?? "Every staff member"
        }
    }

    public struct Capability: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var area: String
        public var label: String
        public var description: String
        public var sensitive: Bool
        public var fromRole: Bool
        /// "grant", "deny", or nil for the job title's default.
        public var override: String?
        public var reason: String?
        public var by: String?
        public var effective: Bool
        public var id: String { key }

        /// "Allowed for this person by Maya Ellison: covers the front office".
        public var overrideWords: String? {
            guard let override else { return nil }
            var words = override == "grant" ? "Allowed for this person" : "Blocked for this person"
            if let by { words += " by \(by)" }
            if let reason { words += ": \(reason)" }
            return words
        }
    }

    public struct CapabilityArea: Sendable, Equatable, Identifiable {
        public var area: String
        public var capabilities: [Capability]
        public var id: String { area }
    }

    /// What one person can do in the stack (capability_matrix).
    public struct Matrix: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var roles: [String]
        public var capabilities: [Capability]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            roles = (json["roles"]?.array ?? []).compactMap { row in
                guard let role = row["role"]?.string else { return nil }
                let dept = (row["department"]?.string ?? "").replacingOccurrences(of: "campus_", with: "campus ").replacingOccurrences(of: "_", with: " ")
                return dept.isEmpty ? role : "\(role) in \(dept)"
            }
            capabilities = (json["capabilities"]?.array ?? []).compactMap { row in
                guard let key = row["key"]?.string else { return nil }
                return Capability(key: key, area: row["area"]?.string ?? "Other", label: row["label"]?.string ?? key,
                                  description: row["description"]?.string ?? "", sensitive: row["sensitive"]?.bool ?? false,
                                  fromRole: row["from_role"]?.bool ?? false, override: CampusScreens.filled(row["override"]?.string),
                                  reason: CampusScreens.filled(row["reason"]?.string), by: CampusScreens.filled(CampusScreens.plain(row["by"]?.string)),
                                  effective: row["effective"]?.bool ?? false)
            }
        }

        /// The capabilities by area, in the server's order.
        public var areas: [CapabilityArea] {
            var seen: [String] = []
            for c in capabilities where !seen.contains(c.area) { seen.append(c.area) }
            return seen.map { a in CapabilityArea(area: a, capabilities: capabilities.filter { $0.area == a }) }
        }

        public var rolesWords: String { roles.isEmpty ? "No job title in this stack" : roles.joined(separator: ", ") }
    }

    /// The arguments for set_person_capability: effect "grant", "deny", or nil for the job title's default. A
    /// sensitive permission needs a reason to allow it.
    public static func capabilityArgs(person: String, capability: Capability, effect: String?, reason: String) -> JSONValue? {
        if let effect, !["grant", "deny"].contains(effect) { return nil }
        if effect == "grant", capability.sensitive, filled(reason) == nil { return nil }
        return .object([
            "p_person": .string(person),
            "p_capability": .string(capability.key),
            "p_effect": effect.map { JSONValue.string($0) } ?? JSONValue.null,
            "p_reason": text(reason),
        ])
    }

    /// What the phone says once set_person_capability answers.
    public static func capabilitySet(_ json: JSONValue, label: String, effect: String?) -> (ok: Bool, words: String) {
        let what = effect == "grant" ? "allowed" : (effect == "deny" ? "blocked" : "back to the job title default")
        let can = json["effective"]?.bool == true ? " (can)" : " (can't)"
        return outcome(json, "\(label): \(what)\(can).")
    }

    /// The arguments for end_staff_role (0351): the person's role at this campus or department ends today.
    public static func endRoleArgs(person: String, department: String) -> JSONValue {
        .object(["p_person": .string(person), "p_department": .string(department)])
    }

    /// What ending a role did. The server says so when classes are still in the person's name.
    public static func roleEnded(_ json: JSONValue) -> (ok: Bool, words: String) {
        outcome(json, filled(json["note"]?.string) ?? "Ended. They are off the team.")
    }

    /// The arguments for staff_department, adding someone to the campus team with a job title.
    public static func addToTeamArgs(person: String, department: String, role: String, supervisor: String?) -> JSONValue? {
        guard filled(person) != nil, filled(department) != nil, filled(role) != nil else { return nil }
        return .object([
            "p_person": .string(person),
            "p_department": .string(department),
            "p_role": .string(role),
            "p_supervisor": supervisor.map { JSONValue.string($0) } ?? JSONValue.null,
            "p_ends": .null,
        ])
    }

    // MARK: Substitutes

    public struct Booked: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var jobNo: String
        public var title: String
        public var campus: String
        public var time: String
    }

    public struct SubDay: Sendable, Equatable, Identifiable, Hashable {
        public var day: String
        /// 1 (Monday) to 7 (Sunday).
        public var weekday: Int
        public var off: Bool
        public var marked: Bool
        public var open: Int
        public var booked: [Booked]
        public var id: String { day }

        public var dayNumber: Int { Int(day.suffix(2)) ?? 0 }
        public var weekend: Bool { weekday >= 6 }
    }

    public struct Worked: Sendable, Equatable, Identifiable, Hashable {
        public var jobNo: String
        public var title: String
        public var campus: String
        public var starts: String
        public var ends: String
        public var days: Int
        public var pay: Double
        /// What the days came to, with half days and days not worked (0782).
        public var amount: Double?
        public var id: String { jobNo + starts }

        public var earned: Double { amount ?? pay * Double(days) }
    }

    public struct SubProfile: Sendable, Equatable {
        public var phone: String
        public var email: String
        public var smsOK: Bool
        public var emailOK: Bool
        public var kinds: [String]
        public var certified: Bool
        public var weekdays: Set<Int>
        public var campuses: Set<String>

        init(json: JSONValue?) {
            phone = json?["phone"]?.string ?? ""
            email = json?["email"]?.string ?? ""
            smsOK = json?["sms_ok"]?.bool ?? false
            emailOK = json?["email_ok"]?.bool ?? false
            kinds = CampusScreens.strings(json?["kinds"])
            certified = json?["certified"]?.bool ?? false
            weekdays = Set((json?["weekdays"]?.array ?? []).compactMap { value in CampusScreens.number(value).map { Int($0) } })
            campuses = Set(CampusScreens.strings(json?["campuses"]))
        }

        /// What still stops it from being saved.
        public var problems: [String] {
            var out: [String] = []
            let digits = phone.filter(\.isNumber)
            if smsOK, digits.count < 10 { out.append("Enter a 10-digit mobile number to get texts.") }
            if emailOK, !email.contains("@") { out.append("Enter an email address to get emails.") }
            return out
        }

        /// The arguments for sub_save_profile, as the website sends them.
        public var args: JSONValue? {
            guard problems.isEmpty else { return nil }
            return .object([
                "p_phone": .string(phone.trimmingCharacters(in: .whitespaces)),
                "p_email": .string(email.trimmingCharacters(in: .whitespaces)),
                "p_sms_ok": .bool(smsOK),
                "p_email_ok": .bool(emailOK),
                "p_weekdays": .array(weekdays.sorted().map { JSONValue.number(Double($0)) }),
                "p_campuses": .array(campuses.sorted().map { JSONValue.string($0) }),
            ])
        }

        /// "Teacher, Instructional aide · certified teacher".
        public var kindsWords: String {
            kinds.joined(separator: ", ") + (certified ? " · certified teacher" : "")
        }
    }

    /// The substitute's own home (my_sub_home): the month's calendar, open jobs, bookings, history and profile.
    public struct SubHome: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var month: String
        public var days: [SubDay]
        public var openJobs: [SubJob]
        public var upcoming: [SubJob]
        public var history: [Worked]
        public var profile: SubProfile
        public var campuses: [Person]
        public var cancelHours: Int
        public var earned: Double
        /// Why no job can come to them yet, such as no fingerprint clearance on file.
        public var hold: String?

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            month = json["month"]?.string ?? ""
            days = (json["days"]?.array ?? []).compactMap { row in
                guard let day = row["day"]?.string else { return nil }
                let booked: [Booked] = (row["booked"]?.array ?? []).compactMap { b in
                    guard let id = b["id"]?.text else { return nil }
                    return Booked(id: id, jobNo: b["job_no"]?.text ?? "", title: b["title"]?.string ?? "",
                                  campus: CampusScreens.plain(b["campus"]?.string), time: b["time"]?.string ?? "")
                }
                return SubDay(day: day, weekday: CampusScreens.int(row["dow"]), off: row["off"]?.bool ?? false,
                              marked: row["marked"]?.bool ?? false, open: CampusScreens.int(row["open"]), booked: booked)
            }
            openJobs = SubJob.list(json["open_jobs"])
            upcoming = SubJob.list(json["upcoming"])
            history = (json["history"]?.array ?? []).map { row in
                Worked(jobNo: row["job_no"]?.text ?? "", title: row["title"]?.string ?? "", campus: CampusScreens.plain(row["campus"]?.string),
                       starts: row["starts"]?.string ?? "", ends: row["ends"]?.string ?? "",
                       days: CampusScreens.int(row["days"]), pay: CampusScreens.number(row["pay"]) ?? 0, amount: CampusScreens.number(row["amount"]))
            }
            profile = SubProfile(json: json["profile"])
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Person(id: id, name: CampusScreens.plain(row["name"]?.string))
            }
            cancelHours = Int(CampusScreens.number(json["cancel_hours"]) ?? 12)
            earned = CampusScreens.number(json["earned_this_year"]) ?? 0
            hold = CampusScreens.filled(json["hold"]?.string)
        }

        /// "December 2026".
        public var monthWords: String {
            let parts = month.prefix(10).split(separator: "-").compactMap { Int($0) }
            guard parts.count >= 2, (1...12).contains(parts[1]) else { return month }
            let names = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
                         "November", "December"]
            return "\(names[parts[1] - 1]) \(parts[0])"
        }

        /// Blank cells before the first day, so Monday comes first.
        public var leadingBlanks: Int {
            guard let first = days.first else { return 0 }
            return max(0, min(6, first.weekday - 1))
        }

        /// The open jobs on one day, or all of them.
        public func jobs(on day: String?) -> [SubJob] {
            guard let day else { return openJobs }
            return openJobs.filter { $0.starts <= day && $0.ends >= day }
        }

        public var workedDays: Int { history.reduce(0) { $0 + $1.days } }

        /// Who's on first for the substitute.
        public var nextWords: String {
            var words: [String] = []
            if let next = upcoming.first {
                words.append("Next: \(next.title) at \(next.campus), \(next.whenWords).")
            } else {
                words.append("Nothing is booked.")
            }
            if let hold { return words.joined(separator: " ") + " No jobs can come to you yet. " + hold }
            words.append(openJobs.isEmpty ? "No open job fits you right now; an email comes when one does."
                                          : (openJobs.count == 1 ? "1 open job fits you. The first sub to accept gets it."
                                                                 : "\(openJobs.count) open jobs fit you. The first sub to accept gets each one."))
            return words.joined(separator: " ")
        }
    }

    /// The first of the month `offset` months from `month` ("2026-12-01"), as my_sub_home takes it.
    public static func month(_ month: String, plus offset: Int) -> String {
        let parts = month.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count >= 2 else { return month }
        var index = parts[0] * 12 + (parts[1] - 1) + offset
        if index < 0 { index = 0 }
        let year = index / 12
        let m = index % 12 + 1
        return "\(year)-\(m < 10 ? "0" : "")\(m)-01"
    }

    /// The arguments for sub_set_days: the days picked, as days off or days the sub can work.
    public static func setDaysArgs(_ days: Set<String>, available: Bool) -> JSONValue? {
        guard !days.isEmpty else { return nil }
        return .object(["p_days": .array(days.sorted().map { JSONValue.string($0) }), "p_available": .bool(available)])
    }

    /// The arguments for sub_drop, with the reason the campus sees.
    public static func dropArgs(job: String, reason: String) -> JSONValue? {
        guard let reason = filled(reason) else { return nil }
        return .object(["p_job": .string(job), "p_reason": .string(reason)])
    }
}
