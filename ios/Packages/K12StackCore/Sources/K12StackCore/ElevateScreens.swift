import Foundation

// The Elevate Stack's website screens on the phone (0292): Overview, Command center, Visits, Calendar, Growth plan,
// Resources, Student growth, Calibration, Instruction, Frameworks, Assignments, Incentive allotment, Reports and Rules.
// Each screen reads the same server function the website reads (elevate_home, elevate_command_center,
// elevate_observations, elevate_calendar, elevate_office, elevate_plan, elevate_resources, elevate_growth,
// elevate_calibration, elevate_instruction, elevate_frameworks, elevate_framework, elevate_coaches, elevate_tia,
// elevate_trends, elevate_retention, elevate_esc_summary, elevate_rules), which returns only what the person sees on the
// website. Every change is the stack's own function, which checks again who may. Nothing here scores, ranks or
// calculates a rating, and no student is named: student growth is counts. Changes to the Teacher Incentive Allotment
// stay on the website. This file only reads the server's answers and builds the arguments.

public enum ElevateScreens {
    /// What the phone says where a step stays on the website.
    public static let incentiveOnWebsite = "Starting a designation record, the committee's recommendation and TEA's decision are recorded on the website. A designation decides teacher pay and its record goes to TEA, so those steps stay there."
    public static let frameworkOnWebsite = "Approving a framework, its governance record, its levels and its parts are recorded on the website, with the board's adopted document."
    /// Students are never named in an evaluation (0207): every box someone writes about a teacher says so.
    public static let noNames = "Never name a student. Write \"a student\"."

    public static let visitPurposes = ["Formative coaching", "Formal appraisal"]
    public static let visitKinds = ["Walkthrough", "Informal visit", "Coaching conversation", "Formal observation"]
    public static let planStatuses = ["Planned", "In progress", "Done", "Set aside"]
    public static let learningKinds = ["Attended", "Completed"]
    public static let resourceKinds = ["Course", "Workshop", "Conference", "Online learning", "Video", "Article or guide", "Coaching cycle",
                                       "PLC protocol", "Observation of a colleague", "Other"]
    public static let measureKinds = ["District assessment", "Student learning objective", "Portfolio", "Teacher-created assessment",
                                      "Third-party assessment, third-party targets", "Third-party assessment, district targets", "Other"]
    public static let priorityKinds = ["Instructional priority", "Instructional model", "Curriculum expectation", "Campus improvement priority",
                                       "District strategic goal"]
    public static let orientationWays = ["Face to face", "Online", "Other"]

    // MARK: Shared pieces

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

    static func allowed(_ json: JSONValue) -> Bool {
        json["allowed"]?.bool ?? false
    }

    static func reason(_ json: JSONValue, _ fallback: String) -> String {
        filled(json["reason"]?.string) ?? fallback
    }

    /// A day from the server ("2026-12-10" or a timestamp) as "Dec 10, 2026", or "" when there is none.
    public static func dayWords(_ text: String?) -> String {
        guard let text = filled(text) else { return "" }
        if text.count > 10, let date = GameTickets.date(text) {
            return PlainDay.words(isoDay(date))
        }
        return PlainDay.words(text)
    }

    /// A moment from the server in the phone's own time ("Fri, Dec 18, 3:45 PM"), or the day when it isn't a time.
    public static func whenWords(_ text: String?) -> String {
        guard let text = filled(text) else { return "" }
        return TransportTimes.shown(text) ?? dayWords(text)
    }

    /// A date as the server takes it: "2026-12-21", in the phone's own calendar.
    public static func isoDay(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 2000
        let month = parts.month ?? 1
        let day = parts.day ?? 1
        let mm = month < 10 ? "0\(month)" : "\(month)"
        let dd = day < 10 ? "0\(day)" : "\(day)"
        return "\(year)-\(mm)-\(dd)"
    }

    /// "1 thing", "3 things".
    public static func plural(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }

    /// "ok", "warn", "bad" or "" for a step's status, as the website colours it.
    public static func statusTone(_ status: String) -> String {
        switch status {
        case "Overdue", "Late", "Past the district target": return "bad"
        case "Due soon", "Draft", "Not counted", "Waiting on you": return "warn"
        case "Met", "Closed", "Acknowledged", "Done", "Designated", "Active", "Current", "Open": return "ok"
        default: return ""
        }
    }

    /// An appraisal's stage, coloured as the website does.
    public static func stageTone(_ status: String) -> String {
        switch status {
        case "Assigned", "Summative shared": return "warn"
        case "Acknowledged", "Closed": return "ok"
        default: return ""
        }
    }

    /// "Formal appraisal", "Coaching, marked as appraisal evidence" or "Formative coaching".
    public static func purposeWords(purpose: String, inAppraisal: Bool) -> String {
        if purpose == "Formal appraisal" { return "Formal appraisal" }
        return inAppraisal ? "Coaching, marked as appraisal evidence" : "Formative coaching"
    }

    static func uuid(_ text: String?) -> JSONValue {
        guard let text = filled(text), UUID(uuidString: text) != nil else { return .null }
        return .string(text)
    }

    static func text(_ value: String) -> JSONValue {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? .null : .string(trimmed)
    }

    static func day(_ date: Date?) -> JSONValue {
        date.map { .string(isoDay($0)) } ?? .null
    }

    /// A rule behind a date or a screen, as the legal baseline states it.
    public struct Rule: Sendable, Equatable, Identifiable {
        public var key: String
        public var title: String
        public var says: String
        public var note: String?
        public var citation: String
        public var url: URL?
        public var id: String { key + title }

        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            key = json["key"]?.text ?? json["rule_id"]?.text ?? ""
            title = json["title"]?.string ?? ""
            says = json["says"]?.string ?? ""
            note = ElevateScreens.filled(json["note"]?.string)
            citation = json["citation"]?.string ?? ""
            url = ElevateScreens.link(json["url"]?.string)
            if title.isEmpty, says.isEmpty, citation.isEmpty { return nil }
        }

        static func list(_ json: JSONValue?) -> [Rule] {
            (json?.array ?? []).compactMap { Rule(json: $0) }
        }
    }

    /// A web address the server gave, only when it is https.
    static func link(_ text: String?) -> URL? {
        guard let text = filled(text), text.lowercased().hasPrefix("https://"), let url = URL(string: text) else { return nil }
        return url
    }

    /// Someone the person may choose: an employee, an appraiser, a coach.
    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String?
        public var campus: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? ""
            title = ElevateScreens.filled(json["title"]?.string)
            campus = ElevateScreens.filled(json["campus"]?.string)
        }

        public init(id: String, name: String, title: String? = nil, campus: String? = nil) {
            self.id = id
            self.name = name
            self.title = title
            self.campus = campus
        }

        /// "Carmen Ruiz, Assistant Principal (Riverbend Elementary)".
        public var label: String {
            var words = name
            if let title { words += ", \(title)" }
            if let campus { words += " (\(campus))" }
            return words
        }

        static func list(_ json: JSONValue?) -> [Person] {
            (json?.array ?? []).compactMap { Person(json: $0) }
        }
    }

    /// A dimension of a framework, as a choice.
    public struct DimensionChoice: Sendable, Equatable, Identifiable, Hashable {
        public var code: String
        public var name: String
        public var id: String { code }

        public var label: String { "\(code) \(name)" }

        static func list(_ json: JSONValue?) -> [DimensionChoice] {
            (json?.array ?? []).compactMap { row in
                guard let code = row["code"]?.text else { return nil }
                return DimensionChoice(code: code, name: row["name"]?.string ?? "")
            }
        }
    }

    /// A framework with its dimensions, as a choice (Calibration, Instruction, Resources).
    public struct FrameworkChoice: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var short: String
        public var dimensions: [DimensionChoice]

        static func list(_ json: JSONValue?) -> [FrameworkChoice] {
            (json?.array ?? []).compactMap { row in
                let label = row["label"]?.string ?? ""
                let short = row["short"]?.string ?? String(label.split(separator: ",").first ?? "")
                let id = row["id"]?.text ?? short
                guard !id.isEmpty else { return nil }
                return FrameworkChoice(id: id, label: label, short: short, dimensions: DimensionChoice.list(row["dimensions"]))
            }
        }
    }

    /// A count by name ("Assigned": 9), in a steady order.
    public struct Count: Sendable, Equatable, Identifiable {
        public var name: String
        public var count: Int
        public var id: String { name }

        static func list(_ json: JSONValue?) -> [Count] {
            (json?.object ?? [:]).map { Count(name: $0.key, count: ElevateScreens.int($0.value)) }.sorted { $0.name < $1.name }
        }

        /// "9 assigned, 2 in progress".
        public static func words(_ counts: [Count]) -> String {
            counts.map { "\($0.count) \($0.name.lowercased())" }.joined(separator: ", ")
        }
    }

    /// How many at one level ("Proficient": 3), as a group count.
    public struct LevelCount: Sendable, Equatable, Identifiable {
        public var level: String
        public var n: Int
        public var id: String { level }
    }

    /// A labelled fact, such as a line of a governance record.
    public struct Fact: Sendable, Equatable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }
    }

    // MARK: Overview (elevate_home)

    public struct Step: Sendable, Equatable, Identifiable {
        public var what: String
        public var employee: String?
        public var due: String?
        public var status: String
        public var evaluation: String?
        public var observation: String?
        public var id: String { [what, employee ?? "", evaluation ?? "", observation ?? ""].joined(separator: "|") }

        init(json: JSONValue) {
            what = json["what"]?.string ?? ""
            employee = ElevateScreens.filled(json["employee"]?.string)
            due = ElevateScreens.filled(json["due"]?.text)
            status = json["status"]?.string ?? ""
            evaluation = ElevateScreens.filled(json["evaluation"]?.text)
            observation = ElevateScreens.filled(json["observation"]?.text)
        }

        init(what: String, due: String? = nil, status: String, evaluation: String? = nil, observation: String? = nil) {
            self.what = what
            self.due = due
            self.status = status
            self.evaluation = evaluation
            self.observation = observation
        }

        /// "Due Dec 15, 2026 · Overdue".
        public var dueWords: String {
            [due.map { "By \(ElevateScreens.dayWords($0))" }, status.isEmpty ? nil : status].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct CoachedTeacher: Sendable, Equatable, Identifiable {
        public var employeeID: String
        public var employee: String
        public var focus: String?
        public var lastVisit: String?
        public var days: Int?
        public var drafts: Int
        public var planOpen: Int
        public var id: String { employeeID }

        /// "Last visit Dec 16, 2026 (5 days)" or "No visit yet".
        public var lastVisitWords: String {
            guard let lastVisit else { return "No visit yet" }
            let ago = days.map { " (\(ElevateScreens.plural($0, "day", "days")))" } ?? ""
            return "Last visit \(ElevateScreens.dayWords(lastVisit))\(ago)"
        }
    }

    public struct AppraiserLoad: Sendable, Equatable, Identifiable {
        public var appraiser: String
        public var appraisals: Int
        public var overdue: Int
        public var mine: Bool
        public var id: String { appraiser }
    }

    public struct CampusCount: Sendable, Equatable, Identifiable {
        public var campus: String
        public var appraisals: Int
        public var visitsShared30: Int
        public var id: String { campus }
    }

    public struct Overview: Sendable, Equatable {
        public struct Employee: Sendable, Equatable {
            public var evaluationID: String?
            public var evaluationStatus: String?
            public var appraiser: String?
            public var framework: String?
            public var steps: [Step]
            public var toAcknowledge: String?
            public var toAnswer: [Step]
            public var goalsToAgree: Int
            public var planOpen: Int
            public var planDue: Int
            public var coaches: [String]

            /// What is the employee's to do, in the website's order.
            public var todo: [Step] {
                var list: [Step] = []
                if let toAcknowledge {
                    list.append(Step(what: "Acknowledge your summative (acknowledging is not agreeing)", status: "Waiting on you", evaluation: toAcknowledge))
                }
                list += toAnswer
                if goalsToAgree > 0 {
                    let words = goalsToAgree == 1 ? "your goal" : "\(goalsToAgree) goals"
                    list.append(Step(what: "Agree \(words) with your appraiser", status: "Draft", evaluation: evaluationID))
                }
                list += steps.map { step in
                    var s = step
                    if s.evaluation == nil { s.evaluation = evaluationID }
                    return s
                }
                return list
            }
        }

        public struct Appraiser: Sendable, Equatable {
            public var people: Int
            public var overdue: Int
            public var dueSoon: Int
            public var drafts: Int
            public var draftsLate: Int
            public var awaitingAck: Int
            public var queue: [Step]
        }

        public struct Lead: Sendable, Equatable {
            public var campuses: [String]
            public var total: Int
            public var byStatus: [Count]
            public var overdue: Int
            public var visitsShared30: Int
            public var byAppraiser: [AppraiserLoad]
        }

        /// Something waiting on the office, with how many, and the screen it is on.
        public struct Need: Sendable, Equatable, Identifiable {
            public var what: String
            public var count: Int
            public var screen: String
            public var id: String { what }
        }

        public struct Office: Sendable, Equatable {
            public var total: Int
            public var byStatus: [Count]
            public var appraisalsOverdue: Int
            public var overdueSteps: Int
            public var coaching: Int
            /// What waits on the office, with how many, and the screen it is on.
            public var needs: [Need]
        }

        public var allowed: Bool
        public var reason: String?
        public var name: String?
        public var roles: [String]
        public var cycleName: String?
        public var cycleStarts: String?
        public var cycleEnds: String?
        public var targetDays: Int
        public var employee: Employee?
        public var appraiser: Appraiser?
        public var coach: [CoachedTeacher]?
        public var lead: Lead?
        public var instruction: [CampusCount]?
        public var office: Office?
        /// The district's setting lets the appraiser read a coach's visits (elevate_coach_visits_to_appraiser).
        public var coachVisitsToAppraiser: Bool

        /// What the teacher is told about their coach's visits.
        public var coachWords: String {
            coachVisitsToAppraiser ? "Your district lets your appraiser read your coach's visits."
                : "What you discuss with your coach stays between you."
        }

        /// What the coach is told about their own visits.
        public var coachingWords: String {
            coachVisitsToAppraiser
                ? "Your district lets the teacher's appraiser and campus leader read your visits, so tell the teacher. You see no appraisal, rating or deadline."
                : "Coaching stays between you and the teacher: you see no appraisal, rating or deadline, and the appraiser does not see your visits."
        }

        public init(json: JSONValue) {
            coachVisitsToAppraiser = json["coach_visits_to_appraiser"]?.bool ?? false
            allowed = ElevateScreens.allowed(json)
            reason = ElevateScreens.filled(json["reason"]?.string)
            name = ElevateScreens.filled(json["name"]?.string)
            roles = ElevateScreens.strings(json["roles"])
            cycleName = ElevateScreens.filled(json["cycle"]?["name"]?.string)
            cycleStarts = ElevateScreens.filled(json["cycle"]?["starts"]?.text)
            cycleEnds = ElevateScreens.filled(json["cycle"]?["ends"]?.text)
            targetDays = ElevateScreens.number(json["target_days"]).map { Int($0) } ?? 5
            if let e = json["employee"], e.object != nil {
                let ev = e["evaluation"]
                employee = Employee(
                    evaluationID: ElevateScreens.filled(ev?["id"]?.text), evaluationStatus: ElevateScreens.filled(ev?["status"]?.string),
                    appraiser: ElevateScreens.filled(ev?["appraiser"]?.string), framework: ElevateScreens.filled(ev?["framework"]?.string),
                    steps: (e["steps"]?.array ?? []).map { Step(json: $0) },
                    toAcknowledge: ElevateScreens.filled(e["to_acknowledge"]?.text),
                    toAnswer: (e["to_answer"]?.array ?? []).compactMap { row in
                        guard let id = row["id"]?.text else { return nil }
                        let kind = (row["kind"]?.string ?? "visit").lowercased()
                        let observer = row["observer"]?.string ?? ""
                        return Step(what: "Read and answer: \(kind) by \(observer)",
                                    status: "Shared \(ElevateScreens.dayWords(row["shared_at"]?.text))", observation: id)
                    },
                    goalsToAgree: ElevateScreens.int(e["goals_to_agree"]), planOpen: ElevateScreens.int(e["plan_open"]),
                    planDue: ElevateScreens.int(e["plan_due"]), coaches: ElevateScreens.strings(e["coaches"]))
            }
            if let a = json["appraiser"], a.object != nil {
                appraiser = Appraiser(people: ElevateScreens.int(a["people"]), overdue: ElevateScreens.int(a["overdue"]),
                                      dueSoon: ElevateScreens.int(a["due_soon"]), drafts: ElevateScreens.int(a["drafts"]),
                                      draftsLate: ElevateScreens.int(a["drafts_late"]), awaitingAck: ElevateScreens.int(a["awaiting_ack"]),
                                      queue: (a["queue"]?.array ?? []).map { Step(json: $0) })
            }
            if let c = json["coach"], c.object != nil {
                coach = (c["teachers"]?.array ?? []).compactMap { row in
                    guard let id = row["employee_id"]?.text else { return nil }
                    return CoachedTeacher(employeeID: id, employee: row["employee"]?.string ?? "", focus: ElevateScreens.filled(row["focus"]?.string),
                                          lastVisit: ElevateScreens.filled(row["last_visit"]?.text),
                                          days: ElevateScreens.number(row["days"]).map { Int($0) },
                                          drafts: ElevateScreens.int(row["drafts"]), planOpen: ElevateScreens.int(row["plan_open"]))
                }
            }
            if let l = json["lead"], l.object != nil {
                lead = Lead(campuses: ElevateScreens.strings(l["campuses"]), total: ElevateScreens.int(l["total"]),
                            byStatus: Count.list(l["by_status"]), overdue: ElevateScreens.int(l["overdue"]),
                            visitsShared30: ElevateScreens.int(l["visits_shared_30"]),
                            byAppraiser: (l["by_appraiser"]?.array ?? []).map { row in
                                AppraiserLoad(appraiser: row["appraiser"]?.string ?? "", appraisals: ElevateScreens.int(row["appraisals"]),
                                              overdue: ElevateScreens.int(row["overdue"]), mine: row["mine"]?.bool ?? false)
                            })
            }
            if let i = json["instruction"], i.object != nil {
                instruction = (i["campuses"]?.array ?? []).map { row in
                    CampusCount(campus: row["campus"]?.string ?? "", appraisals: ElevateScreens.int(row["appraisals"]),
                                visitsShared30: ElevateScreens.int(row["visits_shared_30"]))
                }
            }
            if let f = json["office"], f.object != nil {
                let needs: [Need] = [
                    Need(what: "Second appraisals asked for", count: ElevateScreens.int(f["second_appraisals"]), screen: "Calendar"),
                    Need(what: "Teachers new to T-TESS without an orientation", count: ElevateScreens.int(f["orientation_needed"]), screen: "Calendar"),
                    Need(what: "Frameworks waiting for approval", count: ElevateScreens.int(f["frameworks_waiting"]), screen: "Frameworks"),
                    Need(what: "Student growth measures waiting for approval", count: ElevateScreens.int(f["measures_waiting"]), screen: "Student growth"),
                    Need(what: "Cycles whose appraisal calendar is not recorded as given", count: ElevateScreens.int(f["calendar_not_given"]), screen: "Calendar"),
                ]
                office = Office(total: ElevateScreens.int(f["total"]), byStatus: Count.list(f["by_status"]),
                                appraisalsOverdue: ElevateScreens.int(f["appraisals_overdue"]), overdueSteps: ElevateScreens.int(f["overdue_steps"]),
                                coaching: ElevateScreens.int(f["coaching"]),
                                needs: needs.filter { $0.count > 0 })
            }
        }

        /// "Cycle 2026-27, Aug 1, 2026 to Jun 15, 2027." or that no cycle is open.
        public var cycleWords: String {
            guard let cycleName else { return "No cycle is open." }
            return "Cycle \(cycleName), \(ElevateScreens.dayWords(cycleStarts)) to \(ElevateScreens.dayWords(cycleEnds))."
        }

        /// The parts the person plays, in plain words.
        public var partWords: String {
            let names = ["employee": "being appraised", "appraiser": "appraiser", "coach": "coach", "lead": "campus leader",
                         "instruction": "instruction", "office": "Educator Effectiveness office"]
            return roles.map { names[$0] ?? $0 }.joined(separator: ", ")
        }

        /// Who's on first: the most pressing thing for this person, in a sentence or two.
        public var next: WhoIsNext {
            if let e = employee, let first = e.todo.first {
                return WhoIsNext(mine: true, text: "Next for you: \(first.what).")
            }
            if let a = appraiser, let first = a.queue.first {
                let whom = first.employee.map { " for \($0)" } ?? ""
                let late = first.status == "Overdue" || first.status == "Past the district target" ? " It is past its date." : ""
                return WhoIsNext(mine: true, text: "Next for you: \(first.what)\(whom).\(late)")
            }
            if let c = coach, let first = c.first {
                return WhoIsNext(mine: true, text: "Longest since a coaching visit: \(first.employee). \(first.lastVisitWords).")
            }
            if let f = office {
                if let first = f.needs.first {
                    return WhoIsNext(mine: true, text: "Waiting on the office: \(first.what.lowercased()), \(first.count).")
                }
                return WhoIsNext(text: "Nothing is waiting on the office. \(f.appraisalsOverdue) appraisals have an overdue step; their appraisers have them.")
            }
            if let l = lead {
                return l.overdue > 0
                    ? WhoIsNext(text: "\(ElevateScreens.plural(l.overdue, "step is", "steps are")) overdue across the campus. Each appraiser has their own.")
                    : WhoIsNext(text: "Nothing is overdue across the campus.")
            }
            if employee != nil {
                return WhoIsNext(text: "Nothing is waiting on you. Your appraiser and the dates are under My appraisal.")
            }
            if roles.isEmpty {
                return WhoIsNext(text: "You have no part in an appraisal or in coaching. Resources and Rules are open to everyone.")
            }
            return WhoIsNext(text: "Nothing is waiting on you.")
        }
    }

    // MARK: Command center (elevate_command_center)

    public struct CommandCenter: Sendable, Equatable {
        public struct Row: Sendable, Equatable, Identifiable {
            public var id: String
            public var employee: String
            public var roleLabel: String?
            public var campus: String?
            public var status: String
            public var next: String
            public var nextConference: String?
            public var appraisalVisits: Int
            public var coachingVisits: Int
            public var drafts: Int
            public var lateDrafts: Int
            public var lastVisit: String?
            public var rated: Int
            public var dimensions: Int
            public var goals: Int
            public var goalsToAgree: Int
            public var sample: Bool

            /// "1 appraisal, 1 coaching visit".
            public var visitWords: String {
                "\(appraisalVisits) appraisal, \(coachingVisits) coaching"
            }
        }

        public struct Upcoming: Sendable, Equatable, Identifiable {
            public var at: String?
            public var kind: String
            public var employee: String
            public var evaluation: String
            public var id: String { evaluation + kind + (at ?? "") }
        }

        public struct Workload: Sendable, Equatable, Identifiable {
            public var appraiser: String
            public var people: Int
            public var summativeShared: Int
            public var id: String { appraiser }
        }

        /// The website's filters on the command center.
        public enum Filter: String, CaseIterable, Sendable, Identifiable {
            case everyone, late, drafts, goals, novisit, ack, close
            public var id: String { rawValue }
            public var title: String {
                switch self {
                case .everyone: return "Everyone"
                case .late: return "Feedback past the target"
                case .drafts: return "Draft visits to share"
                case .goals: return "Goals to write or agree"
                case .novisit: return "No visit yet"
                case .ack: return "Waiting for acknowledgment"
                case .close: return "Ready to close"
                }
            }
        }

        public var allowed: Bool
        public var reason: String
        public var targetDays: Int
        public var people: Int
        public var feedbackLate: Int
        public var feedbackWaiting: Int
        public var goalsToAgree: Int
        public var noGoals: Int
        public var noVisit: Int
        public var awaitingAcknowledgment: Int
        public var readyToClose: Int
        public var rows: [Row]
        public var upcoming: [Upcoming]
        public var workload: [Workload]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "You are not assigned to appraise anyone, and you do not lead a campus. Your own appraisal is under My appraisal.")
            targetDays = ElevateScreens.number(json["target_days"]).map { Int($0) } ?? 5
            let c = json["counts"]
            people = ElevateScreens.int(c?["people"])
            feedbackLate = ElevateScreens.int(c?["feedback_late"])
            feedbackWaiting = ElevateScreens.int(c?["feedback_waiting"])
            goalsToAgree = ElevateScreens.int(c?["goals_to_agree"])
            noGoals = ElevateScreens.int(c?["no_goals"])
            noVisit = ElevateScreens.int(c?["no_visit"])
            awaitingAcknowledgment = ElevateScreens.int(c?["awaiting_acknowledgment"])
            readyToClose = ElevateScreens.int(c?["ready_to_close"])
            rows = (json["people"]?.array ?? []).compactMap { r in
                guard let id = r["id"]?.text else { return nil }
                return Row(id: id, employee: r["employee"]?.string ?? "", roleLabel: ElevateScreens.filled(r["role_label"]?.string),
                           campus: ElevateScreens.filled(r["campus"]?.string), status: r["status"]?.string ?? "",
                           next: r["next"]?.string ?? "", nextConference: ElevateScreens.filled(r["next_conference"]?.text),
                           appraisalVisits: ElevateScreens.int(r["appraisal_visits"]), coachingVisits: ElevateScreens.int(r["coaching_visits"]),
                           drafts: ElevateScreens.int(r["drafts"]), lateDrafts: ElevateScreens.int(r["late_drafts"]),
                           lastVisit: ElevateScreens.filled(r["last_visit"]?.text), rated: ElevateScreens.int(r["rated"]),
                           dimensions: ElevateScreens.int(r["dimensions"]), goals: ElevateScreens.int(r["goals"]),
                           goalsToAgree: ElevateScreens.int(r["goals_to_agree"]), sample: r["sample"]?.bool ?? false)
            }
            upcoming = (json["upcoming"]?.array ?? []).compactMap { u in
                guard let e = u["evaluation"]?.text else { return nil }
                return Upcoming(at: ElevateScreens.filled(u["at"]?.text), kind: u["kind"]?.string ?? "", employee: u["employee"]?.string ?? "", evaluation: e)
            }
            workload = (json["workload"]?.array ?? []).map { w in
                Workload(appraiser: w["appraiser"]?.string ?? "", people: ElevateScreens.int(w["people"]),
                         summativeShared: ElevateScreens.int(w["summative_shared"]))
            }
        }

        /// The people one filter keeps, as the website filters them.
        public func filtered(_ filter: Filter) -> [Row] {
            rows.filter { r in
                switch filter {
                case .everyone: return true
                case .late: return r.lateDrafts > 0
                case .drafts: return r.drafts > 0
                case .goals: return r.goalsToAgree > 0 || r.goals == 0
                case .novisit: return r.lastVisit == nil
                case .ack: return r.status == "Summative shared"
                case .close: return r.status == "Acknowledged"
                }
            }
        }

        /// How many each filter keeps, for its count.
        public func count(_ filter: Filter) -> Int {
            switch filter {
            case .everyone: return people
            case .late: return feedbackLate
            case .drafts: return feedbackWaiting
            case .goals: return goalsToAgree + noGoals
            case .novisit: return noVisit
            case .ack: return awaitingAcknowledgment
            case .close: return readyToClose
            }
        }

        public var next: WhoIsNext {
            if rows.isEmpty { return WhoIsNext(text: "You are not assigned to appraise anyone in an open cycle.") }
            if feedbackLate > 0 {
                return WhoIsNext(mine: true, text: "\(ElevateScreens.plural(feedbackLate, "visit's feedback is", "visits' feedback is")) past the district's \(targetDays)-day target. Share it first.")
            }
            if feedbackWaiting > 0 {
                return WhoIsNext(mine: true, text: "\(ElevateScreens.plural(feedbackWaiting, "draft visit waits", "draft visits wait")) for you to share.")
            }
            if let first = rows.first {
                return WhoIsNext(mine: true, text: "\(first.employee): \(first.next)")
            }
            return WhoIsNext(text: "Nothing is waiting on you.")
        }
    }

    // MARK: Visits (elevate_observations)

    public struct Visits: Sendable, Equatable {
        public struct Recorded: Sendable, Equatable, Identifiable {
            public var id: String
            public var employee: String
            public var kind: String
            public var purpose: String
            public var inAppraisal: Bool
            public var status: String
            public var startedAt: String?
            public var sharedAt: String?
            public var days: Int
            public var evidence: Int
            public var sample: Bool

            public var isDraft: Bool { status == "Draft" }

            /// "Draft, 7 days old", "Draft" or "Shared Dec 13, 2026".
            public func stateWords(target: Int) -> String {
                if isDraft { return days > target ? "Draft, \(days) days old" : "Draft" }
                return "Shared \(ElevateScreens.dayWords(sharedAt))"
            }

            public func late(target: Int) -> Bool { isDraft && days > target }
        }

        public struct Shared: Sendable, Equatable, Identifiable {
            public var id: String
            public var kind: String
            public var observer: String
            public var purpose: String
            public var inAppraisal: Bool
            public var startedAt: String?
            public var sharedAt: String?
            public var answered: Bool
            public var sample: Bool
        }

        public struct Visitable: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var name: String
            public var title: String?
            /// The person appraises them in an open appraisal, so a formal appraisal visit is theirs to record.
            public var appraise: Bool

            public var label: String { title.map { "\(name), \($0)" } ?? name }
        }

        public var allowed: Bool
        public var reason: String
        public var targetDays: Int
        public var recorded: [Recorded]
        public var shared: [Shared]
        public var mayVisit: [Visitable]

        public init(json: JSONValue) {
            allowed = ElevateScreens.allowed(json)
            reason = ElevateScreens.reason(json, "Nothing here is yours to see with this role.")
            targetDays = ElevateScreens.number(json["target_days"]).map { Int($0) } ?? 5
            recorded = (json["recorded"]?.array ?? []).compactMap { v in
                guard let id = v["id"]?.text else { return nil }
                return Recorded(id: id, employee: v["employee"]?.string ?? "", kind: v["kind"]?.string ?? "", purpose: v["purpose"]?.string ?? "",
                                inAppraisal: v["in_appraisal"]?.bool ?? false, status: v["status"]?.string ?? "",
                                startedAt: ElevateScreens.filled(v["started_at"]?.text), sharedAt: ElevateScreens.filled(v["shared_at"]?.text),
                                days: ElevateScreens.int(v["days"]), evidence: ElevateScreens.int(v["evidence"]), sample: v["sample"]?.bool ?? false)
            }
            shared = (json["shared_with_me"]?.array ?? []).compactMap { v in
                guard let id = v["id"]?.text else { return nil }
                return Shared(id: id, kind: v["kind"]?.string ?? "", observer: v["observer"]?.string ?? "", purpose: v["purpose"]?.string ?? "",
                              inAppraisal: v["in_appraisal"]?.bool ?? false, startedAt: ElevateScreens.filled(v["started_at"]?.text),
                              sharedAt: ElevateScreens.filled(v["shared_at"]?.text), answered: v["answered"]?.bool ?? false,
                              sample: v["sample"]?.bool ?? false)
            }
            mayVisit = (json["may_visit"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return Visitable(id: id, name: p["name"]?.string ?? "", title: ElevateScreens.filled(p["title"]?.string), appraise: p["appraise"]?.bool ?? false)
            }
        }

        public var mayRecord: Bool { !mayVisit.isEmpty }
        public var drafts: [Recorded] { recorded.filter(\.isDraft) }
        public var toAnswer: [Shared] { shared.filter { !$0.answered } }

        public var next: WhoIsNext {
            if let late = drafts.first(where: { $0.late(target: targetDays) }) {
                return WhoIsNext(mine: true, text: "Share your \(late.kind.lowercased()) of \(late.employee): it is past the district's \(targetDays)-day target.")
            }
            if let draft = drafts.first {
                return WhoIsNext(mine: true, text: "Finish and share your \(draft.kind.lowercased()) of \(draft.employee).")
            }
            if let answer = toAnswer.first {
                return WhoIsNext(mine: true, text: "Read the \(answer.kind.lowercased()) \(answer.observer) shared with you. You may answer it.")
            }
            return WhoIsNext(text: mayRecord ? "Nothing is waiting. Record a visit when you make one." : "Nothing is waiting on you.")
        }

        /// What stops a new visit before it is sent.
        public static func newProblem(employee: String, purpose: String, kind: String, minutes: String) -> String? {
            if employee.isEmpty { return "Choose who the visit is for." }
            if purpose.isEmpty { return "Say what the visit is for. It can't be changed afterwards." }
            if kind.isEmpty { return "Choose the kind of visit." }
            let m = minutes.trimmingCharacters(in: .whitespaces)
            if !m.isEmpty, (Int(m) ?? 0) < 1 { return "Minutes is a whole number, or leave it empty." }
            return nil
        }

        /// A new visit, saved as a draft only the observer sees (elevate_observation_save).
        public static func newArgs(employee: String, purpose: String, kind: String, startedAt: Date, minutes: String, setting: String) -> JSONValue {
            var fields: [String: JSONValue] = ["employee": .string(employee), "purpose": .string(purpose), "kind": .string(kind),
                                               "started_at": .string(ElevateTime.iso(startedAt)), "setting": ElevateScreens.text(setting)]
            if let m = Int(minutes.trimmingCharacters(in: .whitespaces)), m > 0 { fields["minutes"] = .number(Double(m)) }
            return .object(["p_id": .null, "p_fields": .object(fields)])
        }

        /// The new visit's id from elevate_observation_save's answer.
        public static func savedID(_ json: JSONValue) -> String? {
            ElevateScreens.filled(json["id"]?.text)
        }

        /// An answer to a shared visit (elevate_respond).
        public static func answerArgs(visit: String, body: String) -> JSONValue {
            .object(["p_fields": .object(["observation": .string(visit), "body": .string(body.trimmingCharacters(in: .whitespacesAndNewlines))])])
        }
    }

    // MARK: Calendar (elevate_calendar)

    public struct AppraisalCalendar: Sendable, Equatable {
        public struct Due: Sendable, Equatable, Identifiable {
            public var what: String
            public var who: String
            public var due: String?
            public var done: String?
            public var status: String
            public var employee: String
            public var appraiser: String
            public var evaluation: String
            public var mine: Bool
            public var note: String?
            public var rule: Rule?
            public var id: String { evaluation + "|" + what }

            /// "By Dec 15, 2026 · Overdue", or "Not counted".
            public var dateWords: String {
                let when = due.map { "By \(ElevateScreens.dayWords($0))" } ?? "Not counted"
                return [when, status].filter { !$0.isEmpty }.joined(separator: " · ")
            }
        }

        public struct Cycle: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var starts: String?
            public var ends: String?
            public var schoolYear: String?
            public var firstInstruction: String?
            public var lastInstruction: String?
            public var instructionDays: Int?
            public var calendarGivenOn: String?
            public var calendarDue: String?
            public var calendarLate: Bool

            /// "Given Aug 25, 2026", "Due by Sep 3, 2026" or "Not recorded".
            public var givenWords: String {
                if let calendarGivenOn { return "Given \(ElevateScreens.dayWords(calendarGivenOn))\(calendarLate ? ", late" : "")" }
                if let calendarDue { return "Due by \(ElevateScreens.dayWords(calendarDue))" }
                return "Not recorded"
            }
        }

        public struct Orientation: Sendable, Equatable, Identifiable {
            public var evaluation: String
            public var employee: String
            public var framework: String
            public var heldOn: String?
            public var id: String { evaluation }
        }

        public struct Second: Sendable, Equatable, Identifiable {
            public var id: String
            public var evaluation: String?
            public var employee: String
            public var firstAppraiser: String
            public var scope: String
            public var late: Bool
            public var secondAppraiser: String?
            public var status: String
        }

        public struct Administrator: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var title: String?
            public var lastClosed: String?
            public var rule: Rule?
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var office: Bool
        public var due: [Due]
        public var cycles: [Cycle]
        public var orientation: [Orientation]
        public var seconds: [Second]
        public var administrators: [Administrator]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "The calendar is not available.")
            says = ElevateScreens.filled(json["says"]?.string)
            office = json["office"]?.bool ?? false
            due = (json["due"]?.array ?? []).compactMap { x in
                guard let e = x["evaluation"]?.text else { return nil }
                return Due(what: x["what"]?.string ?? "", who: x["who"]?.string ?? "", due: ElevateScreens.filled(x["due"]?.text),
                           done: ElevateScreens.filled(x["done"]?.text), status: x["status"]?.string ?? "", employee: x["employee"]?.string ?? "",
                           appraiser: x["appraiser"]?.string ?? "", evaluation: e, mine: x["mine"]?.bool ?? false,
                           note: ElevateScreens.filled(x["note"]?.string), rule: Rule(json: x["rule"]))
            }
            cycles = (json["cycles"]?.array ?? []).compactMap { c in
                guard let id = c["id"]?.text else { return nil }
                let y = c["school_year"]
                return Cycle(id: id, name: c["name"]?.string ?? "", starts: ElevateScreens.filled(c["starts"]?.text), ends: ElevateScreens.filled(c["ends"]?.text),
                             schoolYear: ElevateScreens.filled(y?["name"]?.string), firstInstruction: ElevateScreens.filled(y?["first_instruction"]?.text),
                             lastInstruction: ElevateScreens.filled(y?["last_instruction"]?.text),
                             instructionDays: ElevateScreens.number(y?["instruction_days"]).map { Int($0) },
                             calendarGivenOn: ElevateScreens.filled(c["calendar_given_on"]?.text), calendarDue: ElevateScreens.filled(c["calendar_due"]?.text),
                             calendarLate: c["calendar_late"]?.bool ?? false)
            }
            orientation = (json["orientation"]?.array ?? []).compactMap { x in
                guard let e = x["evaluation"]?.text else { return nil }
                return Orientation(evaluation: e, employee: x["employee"]?.string ?? "", framework: x["framework"]?.string ?? "",
                                   heldOn: ElevateScreens.filled(x["held_on"]?.text))
            }
            seconds = (json["second_appraisals"]?.array ?? []).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return Second(id: id, evaluation: ElevateScreens.filled(s["evaluation"]?.text), employee: s["employee"]?.string ?? "",
                              firstAppraiser: s["first_appraiser"]?.string ?? "", scope: s["scope"]?.string ?? "", late: s["late"]?.bool ?? false,
                              secondAppraiser: ElevateScreens.filled(s["second_appraiser"]?.string), status: s["status"]?.string ?? "")
            }
            administrators = (json["administrators"]?.array ?? []).compactMap { a in
                guard let id = a["id"]?.text else { return nil }
                return Administrator(id: id, name: a["name"]?.string ?? "", title: ElevateScreens.filled(a["title"]?.string),
                                     lastClosed: ElevateScreens.filled(a["last_closed"]?.text), rule: Rule(json: a["rule"]))
            }
        }

        public var overdue: [Due] { due.filter { $0.status == "Overdue" || $0.status == "Late" } }
        public var orientationMissing: [Orientation] { orientation.filter { $0.heldOn == nil } }

        public var next: WhoIsNext {
            if let first = overdue.first(where: \.mine) ?? overdue.first {
                let who = first.mine ? "" : (first.who.localizedCaseInsensitiveContains("appraiser") ? first.appraiser : first.employee)
                return WhoIsNext(who: who, mine: first.mine, text: "\(first.what), for \(first.employee). It is past its date.")
            }
            if let first = due.first {
                return WhoIsNext(mine: first.mine, text: "\(first.what), for \(first.employee). \(first.dateWords).")
            }
            return WhoIsNext(text: "Nothing is due in an open T-TESS appraisal.")
        }

        public static func givenArgs(cycle: String, on day: Date) -> JSONValue {
            .object(["p_cycle": .string(cycle), "p_given_on": .string(ElevateScreens.isoDay(day))])
        }

        public static func assignArgs(second: String, appraiser: String) -> JSONValue {
            .object(["p_id": .string(second), "p_appraiser": .string(appraiser)])
        }

        public static func orientationArgs(employee: String, framework: String, heldOn: Date, how: String) -> JSONValue {
            .object(["p_employee": .string(employee), "p_framework_short": .string(framework),
                     "p_held_on": .string(ElevateScreens.isoDay(heldOn)), "p_how": .string(how)])
        }
    }

    // MARK: Growth plan (elevate_plan)

    public struct GrowthPlan: Sendable, Equatable {
        public struct Suggested: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var title: String
            public var kind: String?
            public var why: String?
            public var url: URL?
        }

        public struct Learning: Sendable, Equatable, Identifiable {
            public var id: String
            public var kind: String
            public var title: String
            public var onDate: String?
            public var hours: Double?
            public var note: String?
            public var planItem: String?
        }

        public struct Item: Sendable, Equatable, Identifiable {
            public var id: String
            public var need: String
            public var cameFrom: String
            public var observation: String?
            public var addedBy: String?
            public var code: String?
            public var dimension: String?
            public var action: String?
            public var resource: Suggested?
            public var dueOn: String?
            public var reflection: String?
            public var status: String
            public var statusNote: String?
            public var suggested: [Suggested]
            public var learning: [Learning]
            public var sample: Bool

            public var open: Bool { ["Planned", "In progress"].contains(status) }

            /// "From feedback on a visit, added by Hollis Grant".
            public var fromWords: String {
                var words = "From \(cameFrom.lowercased())"
                if let addedBy { words += ", added by \(addedBy)" }
                return words
            }

            /// The resources the person may pick for this line: what the library suggests, and the one chosen.
            public var resourceChoices: [Suggested] {
                var list = suggested
                if let resource, !list.contains(where: { $0.id == resource.id }) { list.append(resource) }
                return list
            }
        }

        public struct Goal: Sendable, Equatable, Identifiable {
            public var id: String
            public var kind: String
            public var statement: String
        }

        public struct Supported: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var title: String?
            public var asWhat: String
            public var open: Int

            public var asWords: String { asWhat == "coach" ? "Their coach" : "Their appraiser" }
        }

        public struct Coach: Sendable, Equatable, Identifiable {
            public var name: String
            public var focus: String?
            public var id: String { name }
        }

        public struct Closed: Sendable, Equatable, Identifiable {
            public var openedAt: String?
            public var closedAt: String?
            public var items: Int
            public var done: Int
            public var note: String?
            public var id: String { (openedAt ?? "") + (closedAt ?? "") }
        }

        public var allowed: Bool
        public var reason: String
        /// "self", "appraiser", "coach" or "lead".
        public var role: String
        public var says: String?
        public var employeeID: String?
        public var employeeName: String
        public var employeeTitle: String?
        public var appraisalFramework: String?
        public var appraiser: String?
        public var planID: String?
        public var items: [Item]
        public var goals: [Goal]
        public var learning: [Learning]
        public var closed: [Closed]
        public var people: [Supported]
        public var coaches: [Coach]
        public var dimensions: [DimensionChoice]
        public var hoursThisYear: Double

        public init(json: JSONValue) {
            allowed = ElevateScreens.allowed(json)
            reason = ElevateScreens.reason(json, "That growth plan is not available to you.")
            role = json["role"]?.string ?? "self"
            says = ElevateScreens.filled(json["says"]?.string)
            employeeID = ElevateScreens.filled(json["employee"]?["id"]?.text)
            employeeName = json["employee"]?["name"]?.string ?? ""
            employeeTitle = ElevateScreens.filled(json["employee"]?["title"]?.string)
            appraisalFramework = ElevateScreens.filled(json["appraisal"]?["framework"]?.string)
            appraiser = ElevateScreens.filled(json["appraisal"]?["appraiser"]?.string)
            planID = ElevateScreens.filled(json["plan"]?["id"]?.text)
            func suggested(_ r: JSONValue) -> Suggested? {
                guard let id = r["id"]?.text else { return nil }
                return Suggested(id: id, title: r["title"]?.string ?? "", kind: ElevateScreens.filled(r["kind"]?.string),
                                 why: ElevateScreens.filled(r["why"]?.string), url: ElevateScreens.link(r["url"]?.string))
            }
            func learningRow(_ l: JSONValue) -> Learning? {
                let id = l["id"]?.text ?? ((l["title"]?.string ?? "") + (l["on_date"]?.text ?? ""))
                guard !id.isEmpty else { return nil }
                return Learning(id: id, kind: l["kind"]?.string ?? "", title: l["title"]?.string ?? "", onDate: ElevateScreens.filled(l["on_date"]?.text),
                                hours: ElevateScreens.number(l["hours"]), note: ElevateScreens.filled(l["note"]?.string),
                                planItem: ElevateScreens.filled(l["plan_item"]?.text))
            }
            items = (json["items"]?.array ?? []).compactMap { i in
                guard let id = i["id"]?.text else { return nil }
                return Item(id: id, need: i["need"]?.string ?? "", cameFrom: i["came_from"]?.string ?? "the plan",
                            observation: ElevateScreens.filled(i["observation"]?.text), addedBy: ElevateScreens.filled(i["added_by"]?.string),
                            code: ElevateScreens.filled(i["code"]?.text), dimension: ElevateScreens.filled(i["dimension"]?.string),
                            action: ElevateScreens.filled(i["action"]?.string), resource: i["resource"].flatMap { suggested($0) },
                            dueOn: ElevateScreens.filled(i["due_on"]?.text), reflection: ElevateScreens.filled(i["reflection"]?.string),
                            status: i["status"]?.string ?? "Planned", statusNote: ElevateScreens.filled(i["status_note"]?.string),
                            suggested: (i["suggested"]?.array ?? []).compactMap { suggested($0) },
                            learning: (i["learning"]?.array ?? []).compactMap { learningRow($0) }, sample: i["sample"]?.bool ?? false)
            }
            goals = (json["goals"]?.array ?? []).compactMap { g in
                guard let id = g["id"]?.text else { return nil }
                return Goal(id: id, kind: g["kind"]?.string ?? "", statement: g["statement"]?.string ?? "")
            }
            learning = (json["learning"]?.array ?? []).compactMap { learningRow($0) }
            closed = (json["closed"]?.array ?? []).map { p in
                Closed(openedAt: ElevateScreens.filled(p["opened_at"]?.text), closedAt: ElevateScreens.filled(p["closed_at"]?.text),
                       items: ElevateScreens.int(p["items"]), done: ElevateScreens.int(p["done"]), note: ElevateScreens.filled(p["note"]?.string))
            }
            people = (json["people"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return Supported(id: id, name: p["name"]?.string ?? "", title: ElevateScreens.filled(p["title"]?.string),
                                 asWhat: p["as"]?.string ?? "appraiser", open: ElevateScreens.int(p["open"]))
            }
            coaches = (json["coaches"]?.array ?? []).map { c in Coach(name: c["name"]?.string ?? "", focus: ElevateScreens.filled(c["focus"]?.string)) }
            dimensions = DimensionChoice.list(json["dimensions"])
            hoursThisYear = ElevateScreens.number(json["hours_this_year"]) ?? 0
        }

        public var mine: Bool { role == "self" }
        public var openItems: [Item] { items.filter(\.open) }
        public var doneCount: Int { items.filter { $0.status == "Done" }.count }
        /// Closing a plan is the educator's own, or their appraiser's.
        public var mayClose: Bool { planID != nil && ["self", "appraiser"].contains(role) }

        /// "You are reading this as their coach."
        public var readingWords: String {
            switch role {
            case "self": return "What you are working on, where each need came from, and what the district offers for it."
            case "appraiser": return "You are reading this as their appraiser."
            case "coach": return "You are reading this as their coach."
            case "lead": return "You are reading this as their campus leader."
            default: return ""
            }
        }

        /// "2 hours", "9.5 hours".
        public var hoursWords: String {
            let h = hoursThisYear
            let n = h.rounded() == h ? String(Int(h)) : String(format: "%g", h)
            return "\(n) \(h == 1 ? "hour" : "hours")"
        }

        public var next: WhoIsNext {
            let today = ElevateScreens.isoDay(Date())
            if let late = openItems.first(where: { ($0.dueOn ?? "9999") < today }) {
                return WhoIsNext(mine: mine, text: "\"\(late.need)\" was to be looked at again by \(ElevateScreens.dayWords(late.dueOn)). Update it.")
            }
            if let first = openItems.sorted(by: { ($0.dueOn ?? "9999") < ($1.dueOn ?? "9999") }).first {
                let by = first.dueOn.map { " by \(ElevateScreens.dayWords($0))" } ?? ""
                return WhoIsNext(mine: mine, text: "Next: \(first.action ?? first.need)\(by).")
            }
            if !goals.isEmpty { return WhoIsNext(mine: true, text: "An agreed goal is not in the plan yet. Add it as a need.") }
            if mine, !people.isEmpty, items.isEmpty {
                return WhoIsNext(text: "Your own plan is empty. The people whose growth you support are listed below.")
            }
            return WhoIsNext(text: "Nothing in the plan is open. A need can come from feedback on a visit, from a goal, or from you.")
        }

        public static func needProblem(_ need: String) -> String? {
            need.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 ? "Say the need in plain words." : nil
        }

        /// A new line in the plan (elevate_plan_item_save).
        public static func needArgs(employee: String, need: String, code: String, action: String, dueOn: Date?, goal: String? = nil) -> JSONValue {
            var fields: [String: JSONValue] = ["employee": .string(employee), "need": .string(need.trimmingCharacters(in: .whitespacesAndNewlines)),
                                               "action": ElevateScreens.text(action), "due_on": ElevateScreens.day(dueOn)]
            if !code.isEmpty { fields["code"] = .string(code) }
            if let goal { fields["goal"] = .string(goal) }
            return .object(["p_id": .null, "p_fields": .object(fields)])
        }

        public static func updateProblem(status: String, note: String) -> String? {
            status == "Set aside" && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Say why it is set aside." : nil
        }

        /// A line updated: status, note, action, resource, date, dimension, and the educator's own reflection.
        public static func updateArgs(item: String, status: String, note: String, action: String, resource: String, dueOn: Date?,
                                      code: String, reflection: String?) -> JSONValue {
            var fields: [String: JSONValue] = ["status": .string(status), "status_note": ElevateScreens.text(note), "action": ElevateScreens.text(action),
                                               "resource": ElevateScreens.uuid(resource), "due_on": ElevateScreens.day(dueOn)]
            if !code.isEmpty { fields["code"] = .string(code) }
            if let reflection { fields["reflection"] = ElevateScreens.text(reflection) }
            return .object(["p_id": .string(item), "p_fields": .object(fields)])
        }

        public static func learningProblem(resource: String, title: String, hours: String) -> String? {
            if resource.isEmpty, title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Choose it from the library, or name it." }
            let h = hours.trimmingCharacters(in: .whitespaces)
            if !h.isEmpty, (Double(h) ?? -1) < 0 { return "Hours is a number, or leave it empty." }
            return nil
        }

        /// Learning that took place (elevate_learning_record). It is not evidence and changes nothing on its own.
        public static func learningArgs(resource: String, title: String, kind: String, on day: Date, hours: String, planItem: String, note: String) -> JSONValue {
            var fields: [String: JSONValue] = ["kind": .string(kind), "on_date": .string(ElevateScreens.isoDay(day)),
                                               "resource": ElevateScreens.uuid(resource), "title": ElevateScreens.text(title),
                                               "plan_item": ElevateScreens.uuid(planItem), "note": ElevateScreens.text(note)]
            if let h = Double(hours.trimmingCharacters(in: .whitespaces)), h >= 0 { fields["hours"] = .number(h) }
            return .object(["p_fields": .object(fields)])
        }

        public static func closeArgs(employee: String, note: String) -> JSONValue {
            .object(["p_employee": .string(employee), "p_note": .string(note.trimmingCharacters(in: .whitespacesAndNewlines))])
        }

        public static func readArgs(employee: String?) -> JSONValue {
            guard let employee else { return .object([:]) }
            return .object(["p_employee": .string(employee)])
        }
    }

    // MARK: Resources (elevate_resources)

    public struct Resources: Sendable, Equatable {
        public struct Resource: Sendable, Equatable, Identifiable {
            public var id: String
            public var title: String
            public var kind: String
            public var source: String
            public var owner: String?
            public var description: String?
            public var url: URL?
            public var status: String
            public var reviewDue: Bool
            public var roles: [String]
            public var licence: String?
            public var accessibility: String?
            public var inPlans: Int
            public var speaksTo: [String]
            public var sample: Bool
        }

        public struct Alignment: Sendable, Equatable, Identifiable {
            public var framework: String
            public var code: String
            public var name: String
            public var hidden: Bool
            public var needs: Int
            public var people: Int
            public var resources: Int
            public var id: String { framework + code }
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var canManage: Bool
        public var minGroup: Int
        public var resources: [Resource]
        public var frameworks: [FrameworkChoice]
        public var alignment: [Alignment]
        public var priorities: [Person]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "The library is not available.")
            says = ElevateScreens.filled(json["says"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            minGroup = ElevateScreens.number(json["min_group"]).map { Int($0) } ?? 5
            resources = (json["resources"]?.array ?? []).compactMap { r in
                guard let id = r["id"]?.text else { return nil }
                let dims = (r["dimensions"]?.array ?? []).map { d in
                    "\(d["framework"]?.string ?? "") \(d["code"]?.text ?? "") \(d["name"]?.string ?? "")".trimmingCharacters(in: .whitespaces)
                }
                let prios = (r["priorities"]?.array ?? []).compactMap { p in p["name"]?.string.map { "Priority: \($0)" } }
                return Resource(id: id, title: r["title"]?.string ?? "", kind: r["kind"]?.string ?? "", source: r["source"]?.string ?? "",
                                owner: ElevateScreens.filled(r["owner"]?.string), description: ElevateScreens.filled(r["description"]?.string),
                                url: ElevateScreens.link(r["url"]?.string), status: r["status"]?.string ?? "Active",
                                reviewDue: r["review_due"]?.bool ?? false, roles: ElevateScreens.strings(r["roles"]),
                                licence: ElevateScreens.filled(r["licence"]?.string), accessibility: ElevateScreens.filled(r["accessibility"]?.string),
                                inPlans: ElevateScreens.int(r["in_plans"]), speaksTo: dims + prios, sample: r["sample"]?.bool ?? false)
            }
            frameworks = FrameworkChoice.list(json["frameworks"])
            alignment = (json["alignment"]?.array ?? []).map { a in
                Alignment(framework: a["framework"]?.string ?? "", code: a["code"]?.text ?? "", name: a["name"]?.string ?? "",
                          hidden: a["hidden"]?.bool ?? false, needs: ElevateScreens.int(a["needs"]), people: ElevateScreens.int(a["people"]),
                          resources: ElevateScreens.int(a["resources"]))
            }
            priorities = Person.list(json["priority_list"])
        }

        /// The dimension codes the library can be searched by.
        public var codes: [String] {
            var seen = Set<String>()
            return frameworks.flatMap { $0.dimensions.map(\.code) }.filter { seen.insert($0).inserted }
        }

        public static func readArgs(search: String, code: String) -> JSONValue {
            .object(["p_search": ElevateScreens.text(search), "p_code": code.isEmpty ? .null : .string(code)])
        }

        public static func addProblem(title: String, kind: String, source: String) -> String? {
            if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give the resource a title." }
            if kind.isEmpty { return "Choose the kind of resource." }
            if source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Say where it comes from." }
            return nil
        }

        /// A new resource for the library (elevate_resource_save). It links to the work rather than copying it.
        public static func addArgs(title: String, kind: String, source: String, url: String, description: String, roles: String,
                                   licence: String, accessibility: String) -> JSONValue {
            let roleList = roles.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            return .object(["p_id": .null, "p_fields": .object([
                "title": .string(title.trimmingCharacters(in: .whitespacesAndNewlines)), "kind": .string(kind),
                "source": .string(source.trimmingCharacters(in: .whitespacesAndNewlines)), "url": ElevateScreens.text(url),
                "description": ElevateScreens.text(description), "roles": .array(roleList.map { .string($0) }),
                "licence": ElevateScreens.text(licence), "accessibility": ElevateScreens.text(accessibility)])])
        }

        /// File a resource under a dimension ("T-TESS|2.4") or beside a priority (elevate_resource_link).
        public static func fileArgs(resource: String, dimension: String, priority: String) -> JSONValue? {
            if !priority.isEmpty {
                return .object(["p_resource": .string(resource), "p_framework_short": .null, "p_code": .null,
                                "p_priority": .string(priority), "p_on": .bool(true)])
            }
            let parts = dimension.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            return .object(["p_resource": .string(resource), "p_framework_short": .string(parts[0]), "p_code": .string(parts[1]),
                            "p_priority": .null, "p_on": .bool(true)])
        }
    }

    // MARK: Student growth (elevate_growth)

    public struct StudentGrowth: Sendable, Equatable {
        public struct Measure: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var kind: String
            public var forKind: String
            public var appliesTo: String?
            public var method: String
            public var expected: String
            public var source: String
            public var status: String
            public var draftedBy: String?
            public var approvedBy: String?
            public var results: Int
            public var mine: Bool
            public var sample: Bool

            /// "Approved" for an active measure, as the website says it.
            public var statusWords: String { status == "Active" ? "Approved" : status }
        }

        public struct Term: Sendable, Equatable, Identifiable {
            public var rank: Int
            public var level: String
            public var expectation: String
            public var citation: String
            public var id: Int { rank }
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var canManage: Bool
        public var canApprove: Bool
        public var measures: [Measure]
        public var terms: [Term]
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "The catalog of growth measures is kept by the Educator Effectiveness office.")
            says = ElevateScreens.filled(json["says"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            canApprove = json["can_approve"]?.bool ?? false
            measures = (json["measures"]?.array ?? []).compactMap { m in
                guard let id = m["id"]?.text else { return nil }
                return Measure(id: id, name: m["name"]?.string ?? "", kind: m["kind"]?.string ?? "", forKind: m["for_kind"]?.string ?? "Teacher",
                               appliesTo: ElevateScreens.filled(m["applies_to"]?.string), method: m["method"]?.string ?? "",
                               expected: m["expected"]?.string ?? "", source: m["source"]?.string ?? "", status: m["status"]?.string ?? "Draft",
                               draftedBy: ElevateScreens.filled(m["drafted_by"]?.string), approvedBy: ElevateScreens.filled(m["approved_by"]?.string),
                               results: ElevateScreens.int(m["results"]), mine: m["mine"]?.bool ?? false, sample: m["sample"]?.bool ?? false)
            }
            terms = (json["terms"]?.array ?? []).map { t in
                Term(rank: ElevateScreens.int(t["rank"]), level: t["level"]?.string ?? "", expectation: t["expectation"]?.string ?? "",
                     citation: t["citation"]?.string ?? "")
            }
            rules = Rule.list(json["rules"])
        }

        /// Someone other than the person who drafted it approves a measure.
        public func mayApprove(_ m: Measure) -> Bool { m.status == "Draft" && canApprove && !m.mine }
        public func mayRetire(_ m: Measure) -> Bool { m.status == "Active" && canApprove }

        public var resultsEntered: Int { measures.reduce(0) { $0 + $1.results } }

        public var next: WhoIsNext {
            if let waiting = measures.first(where: { $0.status == "Draft" }) {
                return mayApprove(waiting)
                    ? WhoIsNext(mine: true, text: "\(waiting.name) waits for your approval.")
                    : WhoIsNext(who: "another approver", text: "\(waiting.name) waits for someone other than its author to approve it.")
            }
            if measures.isEmpty { return WhoIsNext(text: "No measure yet. Draft one; someone else approves it.") }
            return WhoIsNext(text: "Every measure is approved or retired. Appraisers enter results as counts on each appraisal.")
        }

        public static func draftProblem(name: String, kind: String, method: String, expected: String, source: String) -> String? {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the measure." }
            if kind.isEmpty { return "Choose the kind of measure." }
            if method.trimmingCharacters(in: .whitespacesAndNewlines).count < 10 { return "Say how growth is determined." }
            if expected.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 { return "Say what \"met expected growth\" means." }
            if source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Say where the data come from." }
            return nil
        }

        public static func draftArgs(name: String, kind: String, forKind: String, method: String, expected: String, source: String, appliesTo: String) -> JSONValue {
            .object(["p_id": .null, "p_fields": .object([
                "name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)), "kind": .string(kind), "for_kind": .string(forKind),
                "method": .string(method.trimmingCharacters(in: .whitespacesAndNewlines)),
                "expected": .string(expected.trimmingCharacters(in: .whitespacesAndNewlines)),
                "source": .string(source.trimmingCharacters(in: .whitespacesAndNewlines)), "applies_to": ElevateScreens.text(appliesTo)])])
        }

        public static func idArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
    }

    // MARK: Calibration (elevate_calibration)

    public struct Calibration: Sendable, Equatable {
        public struct Compared: Sendable, Equatable, Identifiable {
            public var code: String
            public var name: String
            public var mine: String
            public var expert: String
            public var apart: String
            public var why: String?
            public var id: String { code }
        }

        public struct GroupRow: Sendable, Equatable, Identifiable {
            public var code: String
            public var same: Int
            public var oneApart: Int
            public var further: Int
            public var id: String { code }
        }

        public struct CalibrationSet: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var description: String
            public var url: URL?
            public var framework: String
            public var status: String
            public var expert: String?
            public var rated: Bool
            public var isExpert: Bool
            public var builtByMe: Bool
            public var peopleTried: Int?
            public var myAttempts: Int
            public var dimensions: [DimensionChoice]
            public var levels: [Appraisal.Level]
            public var myLast: [Compared]
            public var group: [GroupRow]
            public var sample: Bool
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var canManage: Bool
        public var canOpen: Bool
        public var minGroup: Int
        public var sets: [CalibrationSet]
        public var frameworks: [FrameworkChoice]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "Calibration is for appraisers.")
            says = ElevateScreens.filled(json["says"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            canOpen = json["can_open"]?.bool ?? false
            minGroup = ElevateScreens.number(json["min_group"]).map { Int($0) } ?? 5
            sets = (json["sets"]?.array ?? []).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return CalibrationSet(id: id, name: s["name"]?.string ?? "", description: s["description"]?.string ?? "", url: ElevateScreens.link(s["url"]?.string),
                            framework: s["framework"]?.string ?? "", status: s["status"]?.string ?? "Draft",
                            expert: ElevateScreens.filled(s["expert"]?.string), rated: s["rated"]?.bool ?? false,
                            isExpert: s["is_expert"]?.bool ?? false, builtByMe: s["built_by_me"]?.bool ?? false,
                            peopleTried: ElevateScreens.number(s["people_tried"]).map { Int($0) }, myAttempts: ElevateScreens.int(s["my_attempts"]),
                            dimensions: DimensionChoice.list(s["dimensions"]),
                            levels: (s["levels"]?.array ?? []).compactMap { l in
                                guard let rank = ElevateScreens.number(l["rank"]), let name = l["name"]?.string else { return nil }
                                return Appraisal.Level(rank: Int(rank), name: name)
                            }.sorted { $0.rank > $1.rank },
                            myLast: (s["my_last"]?.array ?? []).map { x in
                                Compared(code: x["code"]?.text ?? "", name: x["name"]?.string ?? "", mine: x["mine"]?.text ?? "",
                                         expert: x["expert"]?.text ?? "", apart: x["apart"]?.string ?? "", why: ElevateScreens.filled(x["why"]?.string))
                            },
                            group: (s["group"]?.array ?? []).map { g in
                                GroupRow(code: g["code"]?.text ?? "", same: ElevateScreens.int(g["same"]), oneApart: ElevateScreens.int(g["one_apart"]),
                                         further: ElevateScreens.int(g["further"]))
                            },
                            sample: s["sample"]?.bool ?? false)
            }
            frameworks = FrameworkChoice.list(json["frameworks"])
        }

        public func mayTry(_ s: CalibrationSet) -> Bool { s.status == "Open" && !s.isExpert }
        public func mayRateAsExpert(_ s: CalibrationSet) -> Bool { s.isExpert && s.status == "Draft" }
        /// Someone other than the expert and the builder opens a set.
        public func mayOpen(_ s: CalibrationSet) -> Bool { s.status == "Draft" && canOpen && !s.isExpert && !s.builtByMe }
        public func mayClose(_ s: CalibrationSet) -> Bool { s.status == "Open" && canManage }

        public var next: WhoIsNext {
            if let s = sets.first(where: { mayRateAsExpert($0) }) {
                return WhoIsNext(mine: true, text: "Rate \(s.name) as its expert, with a reason for each dimension.")
            }
            if let s = sets.first(where: { mayTry($0) && $0.myAttempts == 0 }) {
                return WhoIsNext(mine: true, text: "Try \(s.name). Only you see how your attempt compares with the expert's.")
            }
            if let s = sets.first(where: { mayOpen($0) }) {
                return WhoIsNext(mine: true, text: "\(s.name) waits for someone other than its expert and builder to open it.")
            }
            return WhoIsNext(text: sets.isEmpty ? "No set yet." : "Nothing is waiting on you.")
        }

        /// What stops ratings before they are sent: one level for each dimension, and the expert's reasons.
        public static func ratingsProblem(_ set: CalibrationSet, ranks: [String: Int], reasons: [String: String]?) -> String? {
            for d in set.dimensions {
                if ranks[d.code] == nil { return "Choose a level for \(d.code) \(d.name)." }
                if let reasons, (reasons[d.code] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).count < 5 {
                    return "Write why, for \(d.code)."
                }
            }
            return nil
        }

        public static func attemptArgs(set: String, ranks: [String: Int]) -> JSONValue {
            .object(["p_set": .string(set), "p_ratings": .object(ranks.mapValues { .number(Double($0)) })])
        }

        public static func expertArgs(set: String, ranks: [String: Int], reasons: [String: String]) -> JSONValue {
            .object(["p_set": .string(set), "p_ratings": .object(ranks.mapValues { .number(Double($0)) }),
                     "p_reasons": .object(reasons.mapValues { .string($0.trimmingCharacters(in: .whitespacesAndNewlines)) })])
        }

        public static func setArgs(_ set: String) -> JSONValue { .object(["p_set": .string(set)]) }

        public static func closeArgs(_ set: String) -> JSONValue {
            .object(["p_id": .string(set), "p_fields": .object(["status": .string("Closed")])])
        }

        /// "2.4, 2.5" → ["2.4", "2.5"].
        public static func codes(_ text: String) -> [String] {
            text.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\n" }).map { String($0) }.filter { !$0.isEmpty }
        }

        public static func buildProblem(framework: String, name: String, description: String, codes: String) -> String? {
            if framework.isEmpty { return "Choose the framework." }
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the set." }
            if description.trimmingCharacters(in: .whitespacesAndNewlines).count < 10 { return "Say what appraisers look at." }
            if Calibration.codes(codes).isEmpty { return "Name the dimensions it asks about, by code." }
            return nil
        }

        /// A new set (elevate_calibration_save). The expert rates it; someone else opens it.
        public static func buildArgs(framework: String, name: String, description: String, url: String, codes: String, expert: String) -> JSONValue {
            .object(["p_id": .null, "p_fields": .object([
                "framework": .string(framework), "name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)),
                "description": .string(description.trimmingCharacters(in: .whitespacesAndNewlines)), "url": ElevateScreens.text(url),
                "codes": .array(Calibration.codes(codes).map { .string($0) }), "expert": ElevateScreens.uuid(expert)])])
        }
    }

    // MARK: Instruction (elevate_instruction)

    public struct Instruction: Sendable, Equatable {
        public struct Campus: Sendable, Equatable, Identifiable {
            public var campus: String
            public var appraisals: Int
            public var notStarted: Int
            public var inProgress: Int
            public var summativeShared: Int
            public var coachingVisits: Int
            public var appraisalVisits: Int
            public var visits: Int
            public var sharedInTarget: Int
            public var id: String { campus }
        }

        public struct Dimension: Sendable, Equatable, Identifiable {
            public var code: String
            public var name: String
            public var domain: String
            public var framework: String
            public var evidence: Int
            public var people: Int
            public var of: Int
            public var priorities: [String]
            /// Shared ratings by level, only for a group large enough; nil when hidden.
            public var ratings: [LevelCount]?
            public var id: String { framework + code }
        }

        public struct Priority: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var kind: String
            public var campus: String?
            public var description: String?
            public var active: Bool
            public var links: [String]
            public var evidence: Int
            public var sample: Bool
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var office: Bool
        public var canManage: Bool
        public var minGroup: Int
        public var targetDays: Int
        public var appraisals: Int
        public var notStarted: Int
        public var summativeShared: Int
        public var visits: Int
        public var coachingVisits: Int
        public var sharedInTarget: Int
        public var campuses: [Campus]
        public var dimensions: [Dimension]
        public var priorities: [Priority]
        public var frameworks: [FrameworkChoice]
        public var campusList: [Person]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "Nothing here is yours to see with this role.")
            says = ElevateScreens.filled(json["says"]?.string)
            office = json["office"]?.bool ?? false
            canManage = json["can_manage"]?.bool ?? false
            minGroup = ElevateScreens.number(json["min_group"]).map { Int($0) } ?? 5
            targetDays = ElevateScreens.number(json["target_days"]).map { Int($0) } ?? 5
            let c = json["counts"]
            appraisals = ElevateScreens.int(c?["appraisals"])
            notStarted = ElevateScreens.int(c?["not_started"])
            summativeShared = ElevateScreens.int(c?["summative_shared"])
            visits = ElevateScreens.int(c?["visits"])
            coachingVisits = ElevateScreens.int(c?["coaching_visits"])
            sharedInTarget = ElevateScreens.int(c?["shared_in_target"])
            campuses = (json["campuses"]?.array ?? []).map { x in
                Campus(campus: x["campus"]?.string ?? "", appraisals: ElevateScreens.int(x["appraisals"]), notStarted: ElevateScreens.int(x["not_started"]),
                       inProgress: ElevateScreens.int(x["in_progress"]), summativeShared: ElevateScreens.int(x["summative_shared"]),
                       coachingVisits: ElevateScreens.int(x["coaching_visits"]), appraisalVisits: ElevateScreens.int(x["appraisal_visits"]),
                       visits: ElevateScreens.int(x["visits"]), sharedInTarget: ElevateScreens.int(x["shared_in_target"]))
            }
            dimensions = (json["dimensions"]?.array ?? []).map { d in
                let r = d["ratings"]
                let hidden = r == nil || r?.isNull == true || r?["hidden"]?.bool == true
                var ratings: [LevelCount]? = nil
                if !hidden {
                    var shown: [LevelCount] = []
                    for l in r?["levels"]?.array ?? [] {
                        let n = ElevateScreens.int(l["n"])
                        if n > 0 { shown.append(LevelCount(level: l["level"]?.string ?? "", n: n)) }
                    }
                    ratings = shown
                }
                return Dimension(code: d["code"]?.text ?? "", name: d["name"]?.string ?? "", domain: d["domain"]?.string ?? "",
                                 framework: d["framework"]?.string ?? "", evidence: ElevateScreens.int(d["evidence"]),
                                 people: ElevateScreens.int(d["people"]), of: ElevateScreens.int(d["of"]),
                                 priorities: ElevateScreens.strings(d["priorities"]), ratings: ratings)
            }
            priorities = (json["priorities"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return Priority(id: id, name: p["name"]?.string ?? "", kind: p["kind"]?.string ?? "", campus: ElevateScreens.filled(p["campus"]?.string),
                                description: ElevateScreens.filled(p["description"]?.string), active: p["active"]?.bool ?? true,
                                links: (p["links"]?.array ?? []).compactMap { $0["label"]?.string }, evidence: ElevateScreens.int(p["evidence"]),
                                sample: p["sample"]?.bool ?? false)
            }
            frameworks = FrameworkChoice.list(json["frameworks"])
            campusList = Person.list(json["campus_list"])
        }

        /// "100%", or nil with no visits.
        public var inTargetWords: String? {
            visits > 0 ? "\(Int((100.0 * Double(sharedInTarget) / Double(visits)).rounded()))%" : nil
        }

        public var notStartedCampuses: [Campus] { campuses.filter { $0.notStarted > 0 } }

        public var next: WhoIsNext {
            if notStarted > 0 {
                return WhoIsNext(text: "\(ElevateScreens.plural(notStarted, "appraisal has", "appraisals have")) not started: no goal agreed and no visit shared. Their appraisers start them.")
            }
            return WhoIsNext(text: "Every appraisal this cycle has started.")
        }

        public static func priorityProblem(name: String, kind: String) -> String? {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the priority." }
            if kind.isEmpty { return "Choose the kind of priority." }
            return nil
        }

        public static func priorityArgs(name: String, kind: String, campus: String, description: String) -> JSONValue {
            .object(["p_id": .null, "p_fields": .object([
                "name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)), "kind": .string(kind),
                "campus": campus.isEmpty ? .null : .string(campus), "description": ElevateScreens.text(description)])])
        }

        /// Put a priority beside a dimension ("<framework id>|<code>"): context only, never an appraisal criterion.
        public static func linkArgs(priority: String, at: String) -> JSONValue? {
            let parts = at.split(separator: "|", maxSplits: 1).map(String.init)
            guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
            return .object(["p_priority": .string(priority), "p_framework": .string(parts[0]), "p_code": .string(parts[1]), "p_on": .bool(true)])
        }
    }

    // MARK: Frameworks (elevate_frameworks, elevate_framework)

    public struct Frameworks: Sendable, Equatable {
        public struct District: Sendable, Equatable, Identifiable {
            public var id: String
            public var short: String
            public var name: String
            public var version: String
            public var kind: String
            public var origin: String
            public var status: String
            public var domains: Int
            public var dimensions: Int
            public var indicators: Int
            public var appraisals: Int
            public var gaps: [String]
            public var effectiveFrom: String?
            public var effectiveTo: String?
            public var sample: Bool
            public var whoApproves: String? = nil

            /// "Approved" for an active framework, as the website says it.
            public var statusWords: String { status == "Active" ? "Approved" : status }

            /// "4 domains, 16 dimensions".
            public var partsWords: String {
                var words = "\(ElevateScreens.plural(domains, "domain", "domains")), \(ElevateScreens.plural(dimensions, "dimension", "dimensions"))"
                if indicators > 0 { words += ", \(ElevateScreens.plural(indicators, "indicator", "indicators"))" }
                return words
            }
        }

        public struct Library: Sendable, Equatable, Identifiable {
            public var key: String
            public var short: String
            public var name: String
            public var version: String
            public var status: String
            public var note: String?
            public var source: String?
            public var url: URL?
            public var readOn: String?
            public var adopted: Bool
            public var adoptable: Bool
            public var structure: [Domain]
            public var id: String { key }
        }

        public struct Domain: Sendable, Equatable, Identifiable {
            public var code: String
            public var name: String
            public var dimensions: [Part]
            public var id: String { code }
        }

        public struct Part: Sendable, Equatable, Identifiable {
            public var code: String
            public var name: String
            public var guiding: String?
            public var appliesNote: String?
            public var indicators: [String]
            public var descriptors: Int
            public var id: String { code }
        }

        static func domains(_ json: JSONValue?) -> [Domain] {
            (json?.array ?? []).map { d in
                Domain(code: d["code"]?.text ?? "", name: d["name"]?.string ?? "",
                       dimensions: (d["dimensions"]?.array ?? []).map { m in
                           Part(code: m["code"]?.text ?? "", name: m["name"]?.string ?? "", guiding: ElevateScreens.filled(m["guiding"]?.string),
                                appliesNote: ElevateScreens.filled(m["applies_note"]?.string),
                                indicators: (m["indicators"]?.array ?? []).compactMap { $0["name"]?.string ?? $0.string },
                                descriptors: m["descriptors"]?.object?.count ?? 0)
                       })
            }
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var canDraft: Bool
        public var canApprove: Bool
        public var district: [District]
        public var library: [Library]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "Frameworks are kept by the Educator Effectiveness office.")
            says = ElevateScreens.filled(json["says"]?.string)
            canDraft = json["can_draft"]?.bool ?? false
            canApprove = json["can_approve"]?.bool ?? false
            district = (json["frameworks"]?.array ?? []).compactMap { f in
                guard let id = f["id"]?.text else { return nil }
                return District(id: id, short: f["short"]?.string ?? "", name: f["name"]?.string ?? "", version: f["version"]?.text ?? "",
                                kind: f["kind"]?.string ?? "", origin: f["origin"]?.string ?? "", status: f["status"]?.string ?? "Draft",
                                domains: ElevateScreens.int(f["domains"]), dimensions: ElevateScreens.int(f["dimensions"]),
                                indicators: ElevateScreens.int(f["indicators"]), appraisals: ElevateScreens.int(f["appraisals"]),
                                gaps: ElevateScreens.strings(f["gaps"]), effectiveFrom: ElevateScreens.filled(f["effective_from"]?.text),
                                effectiveTo: ElevateScreens.filled(f["effective_to"]?.text), sample: f["sample"]?.bool ?? false,
                                whoApproves: ElevateScreens.filled(f["who_approves"]?.string))
            }
            library = (json["library"]?.array ?? []).compactMap { l in
                guard let key = l["key"]?.text else { return nil }
                return Library(key: key, short: l["short"]?.string ?? "", name: l["name"]?.string ?? "", version: l["version"]?.text ?? "",
                               status: l["status"]?.string ?? "", note: ElevateScreens.filled(l["note"]?.string),
                               source: ElevateScreens.filled(l["source"]?.string), url: ElevateScreens.link(l["url"]?.string),
                               readOn: ElevateScreens.filled(l["read_on"]?.text), adopted: l["adopted"]?.bool ?? false,
                               adoptable: l["adoptable"]?.bool ?? false, structure: Frameworks.domains(l["structure"]))
            }
        }

        public func mayAdopt(_ l: Library) -> Bool { canDraft && !l.adopted && l.adoptable }

        public var next: WhoIsNext {
            if let draft = district.first(where: { $0.status == "Draft" }) {
                if draft.gaps.isEmpty {
                    return WhoIsNext(who: "an approver", text: "\(draft.short), version \(draft.version) is ready for someone other than its author to approve, on the website.")
                }
                return WhoIsNext(text: "\(draft.short), version \(draft.version) is a draft with \(ElevateScreens.plural(draft.gaps.count, "thing", "things")) to finish before approval.")
            }
            return WhoIsNext(text: district.isEmpty ? "The district has no framework yet. Adopt one from the State library." : "Every framework is approved or retired.")
        }

        public static func adoptArgs(_ key: String) -> JSONValue { .object(["p_library": .string(key)]) }
        public static func readArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
    }

    /// One framework (elevate_framework).
    public struct Framework: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String
        public var short: String
        public var name: String
        public var version: String
        public var kind: String
        public var origin: String
        public var status: String
        public var gaps: [String]
        public var draftedBy: String?
        public var approvedBy: String?
        public var approvedAt: String?
        public var effectiveFrom: String?
        public var effectiveTo: String?
        public var appraisals: Int
        public var fingerprint: String?
        public var governance: [Fact]
        public var levels: [String]
        public var structure: [Frameworks.Domain]
        /// Who can approve a draft, in the server's words, or that nobody can yet (0531). Nil once it is approved.
        public var whoApproves: String?

        public init(json: JSONValue) {
            allowed = ElevateScreens.allowed(json)
            reason = ElevateScreens.reason(json, "Nothing here is yours to see with this role.")
            whoApproves = ElevateScreens.filled(json["who_approves"]?.string)
            short = json["short"]?.string ?? ""
            name = json["name"]?.string ?? ""
            version = json["version"]?.text ?? ""
            kind = json["kind"]?.string ?? ""
            origin = json["origin"]?.string ?? ""
            status = json["status"]?.string ?? ""
            gaps = ElevateScreens.strings(json["gaps"])
            draftedBy = ElevateScreens.filled(json["drafted_by"]?.string)
            approvedBy = ElevateScreens.filled(json["approved_by"]?.string)
            approvedAt = ElevateScreens.filled(json["approved_at"]?.text)
            effectiveFrom = ElevateScreens.filled(json["effective_from"]?.text)
            effectiveTo = ElevateScreens.filled(json["effective_to"]?.text)
            appraisals = ElevateScreens.int(json["appraisals"])
            fingerprint = ElevateScreens.filled(json["fingerprint"]?.string)
            let labels: [(String, String)] = [("policy_reference", "Adopted policy"), ("board_action", "Board action"),
                                              ("district_committee", "District-level committee"), ("campus_committees", "Campus-level committees"),
                                              ("criteria_statement", "What the criteria cover"), ("superintendent_recommendation", "Superintendent's recommendation"),
                                              ("esc_submission", "Submission to the service center"), ("pilot_participant", "Pilot participant")]
            let g = json["governance"]
            var rows: [Fact] = []
            for pair in labels {
                if let value = ElevateScreens.filled(g?[pair.0]?.string) { rows.append(Fact(label: pair.1, value: value)) }
            }
            governance = rows
            levels = (json["levels"]?.array ?? []).compactMap { $0["name"]?.string }
            structure = Frameworks.domains(json["structure"])
        }

        public var isDraft: Bool { status == "Draft" }
    }

    // MARK: Assignments (elevate_office, elevate_coaches)

    public struct Assignments: Sendable, Equatable {
        public struct Cycle: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var starts: String?
            public var ends: String?
            public var status: String
            public var appraisals: Int
            public var closed: Int
        }

        public struct Row: Sendable, Equatable, Identifiable {
            public var id: String
            public var employee: String
            public var role: String?
            public var campus: String?
            public var appraiser: String
            public var framework: String
            public var cycle: String
            public var status: String
            public var sample: Bool
        }

        public struct Authorization: Sendable, Equatable, Identifiable {
            public var id: String
            public var person: String
            public var framework: String
            public var credential: String
            public var certifiedOn: String?
            public var expiresOn: String?
            public var current: Bool
            public var assigned: Int

            public var currentWords: String {
                if current { return expiresOn.map { "Current to \(ElevateScreens.dayWords($0))" } ?? "Current" }
                return "Expired \(ElevateScreens.dayWords(expiresOn))"
            }
        }

        public struct Coaching: Sendable, Equatable, Identifiable {
            public var id: String
            public var coach: String
            public var employee: String
            public var focus: String?
            public var starts: String?
            public var ends: String?
            public var current: Bool
            public var visits: Int
        }

        public struct FrameworkOption: Sendable, Equatable, Identifiable {
            public var id: String
            public var label: String
            public var short: String
            public var status: String
        }

        public var allowed: Bool
        public var reason: String
        public var canManage: Bool
        public var requireAuthorization: Bool
        public var cycles: [Cycle]
        public var appraisals: [Row]
        public var appraisers: [Authorization]
        public var people: [Person]
        public var frameworks: [FrameworkOption]
        public var coaching: [Coaching]?
        public var canAssignCoach: Bool
        public var coachVisitsToAppraiser: Bool

        public init(office json: JSONValue, coaches: JSONValue?) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "Assignments are kept by the Educator Effectiveness office.")
            canManage = json["can_manage"]?.bool ?? false
            requireAuthorization = json["require_authorization"]?.bool ?? false
            cycles = (json["cycles"]?.array ?? []).compactMap { c in
                guard let id = c["id"]?.text else { return nil }
                return Cycle(id: id, name: c["name"]?.string ?? "", starts: ElevateScreens.filled(c["starts"]?.text), ends: ElevateScreens.filled(c["ends"]?.text),
                             status: c["status"]?.string ?? "", appraisals: ElevateScreens.int(c["appraisals"]), closed: ElevateScreens.int(c["closed"]))
            }
            appraisals = (json["appraisals"]?.array ?? []).compactMap { e in
                guard let id = e["id"]?.text else { return nil }
                return Row(id: id, employee: e["employee"]?.string ?? "", role: ElevateScreens.filled(e["role"]?.string),
                           campus: ElevateScreens.filled(e["campus"]?.string), appraiser: e["appraiser"]?.string ?? "",
                           framework: e["framework"]?.string ?? "", cycle: e["cycle"]?.string ?? "", status: e["status"]?.string ?? "",
                           sample: e["sample"]?.bool ?? false)
            }
            appraisers = (json["appraisers"]?.array ?? []).compactMap { a in
                guard let id = a["id"]?.text else { return nil }
                return Authorization(id: id, person: a["person"]?.string ?? "", framework: a["framework"]?.string ?? "",
                                     credential: a["credential"]?.string ?? "", certifiedOn: ElevateScreens.filled(a["certified_on"]?.text),
                                     expiresOn: ElevateScreens.filled(a["expires_on"]?.text), current: a["current"]?.bool ?? false,
                                     assigned: ElevateScreens.int(a["assigned"]))
            }
            people = Person.list(json["people"])
            frameworks = (json["frameworks"]?.array ?? []).compactMap { f in
                guard let id = f["id"]?.text else { return nil }
                return FrameworkOption(id: id, label: f["label"]?.string ?? "", short: f["short"]?.string ?? "", status: f["status"]?.string ?? "")
            }
            if let co = coaches, co.object != nil, co["allowed"]?.bool != false {
                coaching = (co["coaching"]?.array ?? []).compactMap { c in
                    guard let id = c["id"]?.text else { return nil }
                    return Coaching(id: id, coach: c["coach"]?.string ?? "", employee: c["employee"]?.string ?? "",
                                    focus: ElevateScreens.filled(c["focus"]?.string), starts: ElevateScreens.filled(c["starts"]?.text),
                                    ends: ElevateScreens.filled(c["ends"]?.text), current: c["current"]?.bool ?? false, visits: ElevateScreens.int(c["visits"]))
                }
                canAssignCoach = co["can_assign"]?.bool ?? false
                coachVisitsToAppraiser = co["visits_to_appraiser"]?.string == "yes"
            } else {
                coaching = nil
                canAssignCoach = false
                coachVisitsToAppraiser = false
            }
        }

        public var openCycles: [Cycle] { cycles.filter { $0.status != "Closed" } }
        public var activeFrameworks: [FrameworkOption] { frameworks.filter { $0.status == "Active" } }
        public var frameworkShorts: [String] {
            var seen = Set<String>()
            return frameworks.map(\.short).filter { seen.insert($0).inserted }
        }

        public var next: WhoIsNext {
            if openCycles.isEmpty { return WhoIsNext(mine: canManage, text: "No cycle is open. Add the next one.") }
            if activeFrameworks.isEmpty { return WhoIsNext(text: "No framework is approved, so no appraisal can be assigned yet.") }
            if let expired = appraisers.first(where: { !$0.current && $0.assigned > 0 }) {
                return WhoIsNext(mine: canManage, text: "\(expired.person)'s authorization has expired, and they appraise \(expired.assigned). Record a current one or change the appraiser.")
            }
            let notStarted = appraisals.filter { $0.status == "Assigned" }.count
            return WhoIsNext(text: "\(ElevateScreens.plural(appraisals.count, "appraisal is", "appraisals are")) assigned; \(notStarted) not started. Their appraisers have them.")
        }

        public static func assignProblem(cycle: String, employee: String, appraiser: String, framework: String) -> String? {
            if cycle.isEmpty { return "Choose the cycle." }
            if employee.isEmpty { return "Choose the employee." }
            if appraiser.isEmpty { return "Choose the appraiser." }
            if appraiser == employee { return "Someone does not appraise themselves." }
            if framework.isEmpty { return "Choose an approved framework." }
            return nil
        }

        public static func assignArgs(cycle: String, employee: String, appraiser: String, framework: String) -> JSONValue {
            .object(["p_cycle": .string(cycle), "p_employee": .string(employee), "p_appraiser": .string(appraiser), "p_framework": .string(framework)])
        }

        public static func changeProblem(appraiser: String, reason: String) -> String? {
            if appraiser.isEmpty { return "Choose the new appraiser." }
            if reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 { return "Say why. The reason goes in the history." }
            return nil
        }

        public static func changeArgs(evaluation: String, appraiser: String, reason: String) -> JSONValue {
            .object(["p_cycle": .null, "p_employee": .null, "p_appraiser": .string(appraiser), "p_framework": .null,
                     "p_evaluation": .string(evaluation), "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
        }

        public static func authorizationProblem(person: String, framework: String, credential: String) -> String? {
            if person.isEmpty { return "Choose the person." }
            if framework.isEmpty { return "Choose the framework." }
            if credential.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the certificate or training on file." }
            return nil
        }

        public static func authorizationArgs(person: String, framework: String, credential: String, certifiedOn: Date, expiresOn: Date?) -> JSONValue {
            .object(["p_fields": .object(["person": .string(person), "framework_short": .string(framework),
                                          "credential": .string(credential.trimmingCharacters(in: .whitespacesAndNewlines)),
                                          "certified_on": .string(ElevateScreens.isoDay(certifiedOn)), "expires_on": ElevateScreens.day(expiresOn)])])
        }

        public static func cycleProblem(name: String, starts: Date, ends: Date) -> String? {
            if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Name the cycle, such as 2027-28." }
            if ends <= starts { return "The last day comes after the first." }
            return nil
        }

        public static func cycleArgs(name: String, starts: Date, ends: Date) -> JSONValue {
            .object(["p_id": .null, "p_fields": .object(["name": .string(name.trimmingCharacters(in: .whitespacesAndNewlines)),
                                                         "starts": .string(ElevateScreens.isoDay(starts)), "ends": .string(ElevateScreens.isoDay(ends))])])
        }

        public static func coachProblem(coach: String, employee: String) -> String? {
            if coach.isEmpty { return "Choose the coach." }
            if employee.isEmpty { return "Choose who they coach." }
            if coach == employee { return "Someone does not coach themselves." }
            return nil
        }

        public static func coachArgs(coach: String, employee: String, starts: Date, ends: Date?, focus: String) -> JSONValue {
            .object(["p_coach": .string(coach), "p_employee": .string(employee), "p_starts": .string(ElevateScreens.isoDay(starts)),
                     "p_ends": ElevateScreens.day(ends), "p_focus": ElevateScreens.text(focus)])
        }

        public static func endCoachArgs(_ id: String, on day: Date) -> JSONValue {
            .object(["p_id": .string(id), "p_on": .string(ElevateScreens.isoDay(day))])
        }
    }

    // MARK: Incentive allotment (elevate_tia), read only on the phone

    public struct Incentive: Sendable, Equatable {
        public struct Standard: Sendable, Equatable, Identifiable {
            public var designation: String
            public var domainMeanMin: String
            public var growthShareMin: String
            public var id: String { designation }
        }

        public struct Record: Sendable, Equatable, Identifiable {
            public var id: String
            public var employee: String
            public var schoolYear: String
            public var assignment: String
            public var appraisalMean: String?
            public var appraisalRatings: Int
            public var appraisalCycle: String?
            public var observedMinutes: Int
            public var growthMeasure: String?
            public var growthStudents: Int
            public var growthMet: Int
            public var growthShare: String?
            public var attested: Int
            public var status: String
            public var recommendation: String?
            public var designation: String?
            public var expiresOn: String?
            public var sample: Bool

            /// "3.13 over 8 ratings, 2025-26; 0 minutes observed", or "None".
            public var appraisalWords: String {
                guard let appraisalMean else { return "No full T-TESS appraisal with a shared summative" }
                return "\(appraisalMean) over \(appraisalRatings) ratings, \(appraisalCycle ?? ""); \(observedMinutes) minutes observed"
            }

            /// "77.3% (17 of 22 students), Grade-level unit assessments (demo)", as counts only.
            public var growthWords: String {
                guard growthStudents > 0 else { return "Not entered" }
                var words = "\(growthShare ?? "")% (\(growthMet) of \(growthStudents) students)"
                if let growthMeasure { words += ", \(growthMeasure)" }
                return words
            }

            /// Who has it next.
            public var nextWords: String {
                switch status {
                case "Draft": return "The committee finishes the data and conditions, then recommends, on the website."
                case "Recommended": return "Recommended\(recommendation.map { ": \($0)" } ?? ""). TEA validates; the office records its decision on the website."
                case "Designated": return "\(designation ?? "Designated")\(expiresOn.map { " until \(ElevateScreens.dayWords($0))" } ?? "")."
                default: return status
                }
            }
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var standards: [Standard]
        public var rules: [Rule]
        public var records: [Record]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "The designation records are kept by the Educator Effectiveness office.")
            says = ElevateScreens.filled(json["says"]?.string)
            standards = (json["standards"]?.array ?? []).map { s in
                Standard(designation: s["designation"]?.string ?? "", domainMeanMin: s["domain_mean_min"]?.text ?? "",
                         growthShareMin: s["growth_share_min"]?.text ?? "")
            }
            rules = Rule.list(json["rules"])
            records = (json["records"]?.array ?? []).compactMap { t in
                guard let id = t["id"]?.text else { return nil }
                let a = t["appraisal"]
                let attested = (t["attested"]?.object ?? [:]).values.filter { $0.bool == true }.count
                return Record(id: id, employee: t["employee"]?.string ?? "", schoolYear: t["school_year"]?.string ?? "",
                              assignment: t["assignment"]?.string ?? "", appraisalMean: ElevateScreens.filled(a?["mean"]?.text),
                              appraisalRatings: ElevateScreens.int(a?["ratings"]), appraisalCycle: ElevateScreens.filled(a?["cycle"]?.string),
                              observedMinutes: ElevateScreens.int(a?["observed_minutes"]), growthMeasure: ElevateScreens.filled(t["growth_measure"]?.string),
                              growthStudents: ElevateScreens.int(t["growth_students"]), growthMet: ElevateScreens.int(t["growth_met"]),
                              growthShare: ElevateScreens.filled(t["growth_share"]?.text), attested: attested, status: t["status"]?.string ?? "Draft",
                              recommendation: ElevateScreens.filled(t["recommendation"]?.string), designation: ElevateScreens.filled(t["designation"]?.string),
                              expiresOn: ElevateScreens.filled(t["expires_on"]?.text), sample: t["sample"]?.bool ?? false)
            }
        }

        public var next: WhoIsNext {
            if let draft = records.first(where: { $0.status == "Draft" }) {
                return WhoIsNext(who: "the committee", text: "\(draft.employee)'s \(draft.schoolYear) record is a draft: the committee finishes it and recommends, on the website.")
            }
            if let waiting = records.first(where: { $0.status == "Recommended" }) {
                return WhoIsNext(who: "TEA", text: "\(waiting.employee) is recommended and waits on TEA. Record its decision on the website.")
            }
            return WhoIsNext(text: records.isEmpty ? "No record yet. Start one on the website." : "Nothing is waiting.")
        }
    }

    // MARK: Reports (elevate_trends, elevate_esc_summary, elevate_retention)

    public struct Reports: Sendable, Equatable {
        public struct Series: Sendable, Equatable, Identifiable {
            public var cycle: String
            public var framework: String
            public var hidden: Bool
            public var appraisals: Int
            public var dimensions: [Levels]
            public var id: String { cycle + framework }
        }

        /// One dimension's ratings by level, for a group.
        public struct Levels: Sendable, Equatable, Identifiable {
            public var name: String
            public var levels: [LevelCount]
            public var id: String { name }

            /// "Distinguished 0, Accomplished 3, Proficient 2".
            public var words: String { levels.map { "\($0.level) \($0.n)" }.joined(separator: ", ") }
        }

        public struct EscCampus: Sendable, Equatable, Identifiable {
            public var campus: String
            public var kind: String
            public var appraisals: Int
            public var levels: String
            public var id: String { campus + kind }
        }

        public struct Kept: Sendable, Equatable, Identifiable {
            public var what: String
            public var series: String
            public var description: String?
            public var period: String
            public var note: String?
            public var classified: Int?
            public var id: String { what + series }
        }

        public struct CycleOption: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var name: String
        }

        public var trendsShown: Bool
        public var trendsSays: String?
        public var minGroup: Int
        public var series: [Series]
        public var escShown: Bool
        public var escSays: String?
        public var escRule: Rule?
        public var escCampuses: [EscCampus]
        public var cycles: [CycleOption]
        public var keptShown: Bool
        public var keptSays: String?
        public var kept: [Kept]
        public var unscheduled: String?

        public init(trends t: JSONValue?, retention r: JSONValue?, calendar cal: JSONValue?, esc: JSONValue?) {
            trendsShown = t?.object != nil && t?["allowed"]?.bool != false
            trendsSays = ElevateScreens.filled(t?["says"]?.string)
            minGroup = ElevateScreens.number(t?["min_group"]).map { Int($0) } ?? 5
            var all: [Series] = []
            for s in t?["series"]?.array ?? [] {
                var dims: [Levels] = []
                for d in s["dimensions"]?.array ?? [] {
                    var levels: [LevelCount] = []
                    for l in d["levels"]?.array ?? [] {
                        levels.append(LevelCount(level: l["level"]?.string ?? "", n: ElevateScreens.int(l["ratings"])))
                    }
                    let name = "\(d["code"]?.text ?? "") \(d["name"]?.string ?? "")"
                    dims.append(Levels(name: name, levels: levels))
                }
                all.append(Series(cycle: s["cycle"]?.string ?? "", framework: s["framework"]?.string ?? "", hidden: s["hidden"]?.bool ?? false,
                                  appraisals: ElevateScreens.int(s["appraisals"]), dimensions: dims))
            }
            series = all
            escShown = esc?.object != nil && esc?["allowed"]?.bool != false
            escSays = ElevateScreens.filled(esc?["says"]?.string)
            escRule = Rule(json: esc?["rule"])
            escCampuses = (esc?["campuses"]?.array ?? []).map { c in
                EscCampus(campus: c["campus"]?.string ?? "", kind: c["kind"]?.string ?? "", appraisals: ElevateScreens.int(c["appraisals"]),
                          levels: (c["levels"]?.array ?? []).map { "\($0["level"]?.string ?? ""): \(ElevateScreens.int($0["ratings"]))" }.joined(separator: "; "))
            }
            cycles = cal?["office"]?.bool == true ? (cal?["cycles"]?.array ?? []).compactMap { c in
                guard let id = c["id"]?.text else { return nil }
                return CycleOption(id: id, name: c["name"]?.string ?? "")
            } : []
            keptShown = r?.object != nil && r?["allowed"]?.bool != false
            keptSays = ElevateScreens.filled(r?["says"]?.string)
            kept = (r?["records"]?.array ?? []).map { x in
                Kept(what: x["what"]?.string ?? "", series: x["series"]?.string ?? "", description: ElevateScreens.filled(x["description"]?.string),
                     period: x["period"]?.string ?? "", note: ElevateScreens.filled(x["note"]?.string), classified: ElevateScreens.number(x["classified"]).map { Int($0) })
            }
            unscheduled = ElevateScreens.filled(r?["unscheduled"]?.string ?? r?["unmapped"]?.string)
        }

        public var anything: Bool { trendsShown || keptShown }

        public static func escArgs(_ cycle: String) -> JSONValue { .object(["p_cycle": .string(cycle)]) }
    }

    // MARK: Rules (elevate_rules)

    public struct Rules: Sendable, Equatable {
        public struct Source: Sendable, Equatable, Identifiable {
            public var id: String
            public var citation: String
            public var title: String
            public var appliesTo: String?
            public var status: String
            public var kind: String
            public var read: String?
            public var readOn: String?
            public var says: String?
            public var url: URL?
        }

        public struct BaselineRule: Sendable, Equatable, Identifiable {
            public var id: String
            public var title: String
            public var says: String
            public var note: String?
            public var citation: String
            public var url: URL?
            public var applies: String?
            public var inForceSince: String?
            /// "Counted", "Enforced" or "Shown", as the website marks each rule.
            public var use: String
        }

        public struct Year: Sendable, Equatable, Identifiable {
            public var year: String
            public var what: String
            public var status: String
            public var id: String { year }
        }

        public var allowed: Bool
        public var reason: String
        public var says: String?
        public var baseline: String?
        public var timeline: [Year]
        public var timelineSource: String?
        public var sources: [Source]
        public var rules: [BaselineRule]

        public init(json: JSONValue) {
            allowed = json.object != nil && (json["allowed"]?.bool ?? true)
            reason = ElevateScreens.reason(json, "Sign in to read the rules.")
            says = ElevateScreens.filled(json["says"]?.string)
            baseline = ElevateScreens.filled(json["baseline"]?.string)
            timeline = (json["timeline"]?.array ?? []).map { t in
                Year(year: t["year"]?.string ?? "", what: t["what"]?.string ?? "", status: t["status"]?.string ?? "")
            }
            timelineSource = ElevateScreens.filled(json["timeline_source"]?.string)
            sources = (json["sources"]?.array ?? []).map { s in
                Source(id: s["id"]?.text ?? (s["citation"]?.string ?? ""), citation: s["citation"]?.string ?? "", title: s["title"]?.string ?? "",
                       appliesTo: ElevateScreens.filled(s["applies_to"]?.string), status: s["status"]?.string ?? "", kind: s["kind"]?.string ?? "",
                       read: ElevateScreens.filled(s["read"]?.string), readOn: ElevateScreens.filled(s["read_on"]?.text),
                       says: ElevateScreens.filled(s["says"]?.string), url: ElevateScreens.link(s["url"]?.string))
            }
            rules = (json["rules"]?.array ?? []).map { r in
                let kind = r["kind"]?.string ?? ""
                let counted = r["counted"]?.bool ?? false
                return BaselineRule(id: r["rule_id"]?.text ?? (r["key"]?.text ?? ""), title: r["title"]?.string ?? "", says: r["says"]?.string ?? "",
                                    note: ElevateScreens.filled(r["note"]?.string), citation: r["citation"]?.string ?? "",
                                    url: ElevateScreens.link(r["url"]?.string), applies: ElevateScreens.filled(r["applies"]?.string),
                                    inForceSince: ElevateScreens.filled(r["in_force_since"]?.text),
                                    use: counted ? "Counted" : (kind == "gate" || kind == "check" ? "Enforced" : "Shown"))
            }
        }

        /// Rules whose title, words or citation hold the search, or all of them.
        public func rules(matching search: String) -> [BaselineRule] {
            let s = search.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !s.isEmpty else { return rules }
            return rules.filter {
                $0.title.localizedCaseInsensitiveContains(s) || $0.says.localizedCaseInsensitiveContains(s) || $0.citation.localizedCaseInsensitiveContains(s)
            }
        }
    }
}
