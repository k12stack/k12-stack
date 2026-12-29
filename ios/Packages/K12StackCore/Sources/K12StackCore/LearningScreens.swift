import Foundation

// The Teaching and Learning screens on the phone (0293): the website's My classes, Gradebook, Grading alerts, Progress
// notices, Library, Campus, Notice tracker, Eligibility, TEKS coverage, Material reviews, Class tools, Rosters,
// Connections, TEKS and Courses. Each screen reads the server function the website reads (my_classes, class_gradebook
// and the rest), or, for TEKS and Courses, a reader that returns the same rows the website reads from its tables
// (learning_app_teks, learning_app_courses). Those functions return only what the person sees on the website: a
// teacher their own classes and students, a campus leader their campus. Every change goes through the function the
// website calls for that screen, which checks again who may.
//
// Kept on the website on purpose: sending a progress notice (it emails each parent outside K12 Stack), loading the
// TEKS from TEA's CASE files, and attaching a Microsoft 365, Google Drive or Canva file to a material.
//
// These screens hold student names, grades and notices. Nothing here goes to Siri, Spotlight, a widget or a
// notification. This file only reads the server's answers and builds the arguments.

public enum LearningScreens {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    /// Said wherever a progress notice would be sent.
    public static let sendOnWebsite = "Sending a notice emails each parent outside K12 Stack, so notices are sent from the website. Drafts, comments, paper notices and exemptions are done here."
    /// Said on the TEKS screen.
    public static let teaOnWebsite = "Loading the TEKS from TEA's CASE files is done on the website. A spreadsheet of standards loads under Import."
    /// Said on a material of your own.
    public static let attachOnWebsite = "Attaching a Microsoft 365, Google Drive or Canva file uses those companies' own pickers, so it's done on the website."
    /// The rule the gradebook keeps.
    public static let neverZero = "Work you haven't graded yet never counts against a student and never shows as a zero."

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

    static func list(_ json: JSONValue?) -> [String] { (json?.array ?? []).compactMap { $0.text } }

    /// A name as the website shows it, without the demo marker.
    public static func plain(_ name: String?) -> String {
        (name ?? "").replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }

    /// "1 student", "3 students".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }

    /// "Dec 31, 2026", or "" when there is no day.
    public static func day(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        return PlainDay.words(iso)
    }

    /// "62.2", "70": a number without trailing zeros.
    public static func figure(_ n: Double) -> String {
        if n.rounded() == n, abs(n) < 1e12 { return String(Int64(n)) }
        var s = String(format: "%.2f", n)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }

    /// Nil when the server took the change; otherwise its reason.
    public static func refusal(_ reply: JSONValue) -> String? { SafetyScreens.refusal(reply) }

    static func one(_ call: ServerCall, _ args: [String: JSONValue]) -> ([String: String]) -> [Step]? {
        { _ in [Step(call, .object(args))] }
    }

    static func answer(_ v: [String: String], _ name: String) -> String? { SafetyScreens.answer(v, name) }
    static func opt(_ v: [String: String], _ name: String) -> JSONValue { SafetyScreens.opt(answer(v, name)) }

    /// A number the person typed, "17", "17.5" or "1,200", or nil when it isn't one.
    public static func amount(_ value: String?) -> Double? {
        guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return Double(v.replacingOccurrences(of: ",", with: ""))
    }

    static let noYes: [Option] = [Option("no", "No"), Option("yes", "Yes")]

    // MARK: - My classes

    public struct ClassCard: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var campus: String
        public var period: String?
        public var students: Int
        public var toGrade: Int
        public var teacher: String?
        /// A master course the curriculum office builds (0681), not a class with students.
        public var isMaster: Bool

        public init(id: String, name: String, campus: String = "", period: String? = nil, students: Int = 0, toGrade: Int = 0, teacher: String? = nil,
                    isMaster: Bool = false) {
            self.id = id
            self.name = name
            self.campus = campus
            self.period = period
            self.students = students
            self.toGrade = toGrade
            self.teacher = teacher
            self.isMaster = isMaster
        }

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.init(id: id, name: LearningScreens.plain(LearningScreens.text(json["name"]) ?? "Class"),
                      campus: LearningScreens.plain(LearningScreens.text(json["campus"])), period: LearningScreens.text(json["period"]),
                      students: LearningScreens.int(json["students"]), toGrade: LearningScreens.int(json["to_grade"]),
                      teacher: LearningScreens.text(json["teacher"]).map { LearningScreens.plain($0) }, isMaster: LearningScreens.flag(json["master"]))
        }

        /// "Riverbend Elementary · Period 1".
        public var placeWords: String {
            [campus, period.map { "Period \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// "12 students · 4 to grade".
        public var countWords: String {
            LearningScreens.count(students, "student", "students") + (toGrade > 0 ? " · \(toGrade) to grade" : "")
        }
    }

    public struct MyClasses: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var teaching: [ClassCard]
        public var campus: [ClassCard]
        public var overdue: Int
        public var windowDays: Int

        /// my_classes, and my_grading_alerts for the banner.
        public init(json: JSONValue, alerts: JSONValue? = nil) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            teaching = (json["teaching"]?.array ?? []).compactMap { ClassCard(json: $0) }
            campus = (json["campus"]?.array ?? []).compactMap { ClassCard(json: $0) }
            overdue = (alerts?["items"]?.array ?? []).filter { $0["severity"]?.string == "high" }.count
            windowDays = LearningScreens.int(alerts?["window_days"])
        }

        /// Every class the person may open in the gradebook: their own first, then the rest of their campus.
        public var all: [ClassCard] {
            teaching + campus.filter { c in !teaching.contains { $0.id == c.id } }
        }

        /// "2 assignments past the 7-day grading window. Families and students are waiting.", or nil.
        public var alertWords: String? {
            guard overdue > 0 else { return nil }
            return "\(LearningScreens.count(overdue, "assignment", "assignments")) past the \(windowDays)-day grading window. Families and students are waiting."
        }

        public var emptyWords: String { "You don't teach any classes this term. Campus schedulers assign teachers to classes." }
    }

    // MARK: - Grading alerts

    public struct Alert: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var classID: String
        public var className: String
        public var title: String
        public var high: Bool
        public var students: Int
        public var oldestDays: Int

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["assignment"]) ?? LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            classID = LearningScreens.id(json["class"]) ?? ""
            className = LearningScreens.plain(LearningScreens.text(json["class_name"]))
            title = LearningScreens.text(json["title"]) ?? "Assignment"
            high = json["severity"]?.string == "high"
            students = LearningScreens.int(json["students"])
            oldestDays = LearningScreens.int(json["oldest_days"])
        }

        public var stateWords: String { high ? "Overdue" : "Due soon" }

        /// "12 students waiting · oldest 9 days".
        public var detailWords: String {
            "\(LearningScreens.count(students, "student", "students")) waiting · oldest \(LearningScreens.count(oldestDays, "day", "days"))"
        }
    }

    public struct Alerts: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var items: [Alert]
        public var windowDays: Int
        public var basis: String

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            items = (json["items"]?.array ?? []).compactMap { Alert(json: $0) }
            windowDays = LearningScreens.int(json["window_days"])
            basis = LearningScreens.text(json["basis"]) ?? ""
        }

        public var purpose: String {
            "Work waiting more than \(windowDays) days for a grade. It doesn't count against students, but they and their families are waiting."
        }
    }

    // MARK: - Gradebook

    public struct Category: Sendable, Equatable, Hashable {
        public var name: String
        public var weight: Double
        public var id: String? = nil
        /// How many of the lowest scores it leaves out.
        public var drop: Int = 0
    }

    public struct Assignment: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var category: String?
        public var points: Double?
        public var dueAt: String?
        public var status: String
        public var overdue: Bool
        public var released: Bool
        public var teks: [String]
        public var standards: [String]
        public var submissionType: String
        /// Only for the students in `chosen`.
        public var onlySome: Bool
        public var chosen: [String]
        /// Done in groups that share one piece of work (0685).
        public var groupWork: Bool
        public var isQuiz: Bool
        /// The teacher stopped giving it: only the students who had started keep it (0830).
        public var stopped: Bool

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            stopped = LearningScreens.flag(json["stopped"])
            groupWork = LearningScreens.flag(json["group_work"])
            isQuiz = json["kind"]?.string == "quiz"
            onlySome = LearningScreens.flag(json["only_some"])
            chosen = LearningScreens.list(json["for"])
            title = LearningScreens.text(json["title"]) ?? "Assignment"
            category = LearningScreens.text(json["category"])
            points = LearningScreens.number(json["points"])
            dueAt = LearningScreens.text(json["due_at"])
            status = LearningScreens.text(json["status"]) ?? ""
            overdue = LearningScreens.flag(json["overdue"])
            released = LearningScreens.flag(json["released"])
            teks = LearningScreens.list(json["teks"])
            standards = LearningScreens.list(json["standards"])
            submissionType = LearningScreens.text(json["submission_type"]) ?? ""
        }

        public var isDraft: Bool { status == "draft" }
        public func isFor(_ student: String) -> Bool { !onlySome || chosen.contains(student) }

        /// "Due Dec 1, 2026" or "No due date".
        public var dueWords: String { dueAt.map { "Due \(LearningScreens.day($0))" } ?? "No due date" }

        /// "Daily work · 20 points · Online".
        public var detailWords: String {
            var parts: [String] = [category ?? "No category", points.map { "\(LearningScreens.figure($0)) points" } ?? "Not scored"]
            let turnedIn = LearningScreens.turnedIn(submissionType)
            if !turnedIn.isEmpty { parts.append(turnedIn) }
            if isDraft { parts.append("Draft") }
            if groupWork { parts.append("In groups") }
            if stopped { parts.append("Stopped") }
            if onlySome, !stopped { parts.append("For \(LearningScreens.count(chosen.count, "student", "students"))") }
            return parts.joined(separator: " · ")
        }
    }

    /// The website's "Turned in" words.
    public static func turnedIn(_ kind: String) -> String {
        switch kind {
        case "online": return "Online"
        case "in_class": return "In class (paper)"
        case "none": return "Nothing to turn in"
        default: return ""
        }
    }

    public struct Work: Sendable, Equatable, Hashable {
        public var state: String
        public var score: Double?
        public var late: Bool
        public var excused: Bool
        public var overdue: Bool
        public var override: Bool
        /// The score after lateness, and what lateness took off.
        public var counts: Double?
        public var latePercent: Double
        public var lateWaived: Bool

        public init(state: String, score: Double? = nil, late: Bool = false, excused: Bool = false, overdue: Bool = false, override: Bool = false,
                    counts: Double? = nil, latePercent: Double = 0, lateWaived: Bool = false) {
            self.counts = counts
            self.latePercent = latePercent
            self.lateWaived = lateWaived
            self.state = state
            self.score = score
            self.late = late
            self.excused = excused
            self.overdue = overdue
            self.override = override
        }

        init(json: JSONValue) {
            self.init(state: LearningScreens.text(json["state"]) ?? "not_started", score: LearningScreens.number(json["score"]),
                      late: LearningScreens.flag(json["late"]), excused: LearningScreens.flag(json["excused"]),
                      overdue: LearningScreens.flag(json["overdue"]), override: LearningScreens.flag(json["override"]),
                      counts: LearningScreens.number(json["counts"]), latePercent: LearningScreens.number(json["late_percent"]) ?? 0,
                      lateWaived: LearningScreens.flag(json["late_waived"]))
        }
    }

    public struct Mastery: Sendable, Equatable, Hashable {
        public var code: String
        public var level: Int
        public var evidence: Int

        /// "DM3.1: 2 Approaching (3 pieces of evidence)".
        public var words: String {
            "\(code): \(LearningScreens.levelWords(level)) (\(LearningScreens.count(evidence, "piece", "pieces")) of evidence)"
        }
    }

    /// "1 Beginning" to "4 Masters", as the website names the levels.
    public static func levelWords(_ level: Int) -> String {
        switch level {
        case 1: return "1 Beginning"
        case 2: return "2 Approaching"
        case 3: return "3 Meets"
        case 4: return "4 Masters"
        default: return "\(level)"
        }
    }

    /// The mastery levels to choose from. The four words are the four-level scale's; any other scale is numbered, as on the website.
    public static func levelOptions(_ count: Int) -> [Option] {
        let top = max(2, count)
        return (1...top).map { (n: Int) -> Option in
            if top == 4 { return Option(String(n), levelWords(n)) }
            return Option(String(n), n == 1 ? "1 Lowest" : n == top ? "\(n) Highest" : "\(n)")
        }
    }

    public struct Student: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var localID: String?
        public var average: Double?
        public var missing: Int
        public var work: [String: Work]
        public var mastery: [Mastery]
        /// The letter beside the average, when the district has a scale.
        public var letter: String?
        /// The assignments left out of the average as the lowest scores.
        public var dropped: Set<String>

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            name = LearningScreens.text(json["name"]) ?? "Student"
            localID = LearningScreens.text(json["local_id"])
            average = LearningScreens.number(json["average"])
            missing = LearningScreens.int(json["missing"])
            letter = LearningScreens.text(json["letter"])
            dropped = Set(LearningScreens.list(json["dropped"]))
            var w: [String: Work] = [:]
            for (key, value) in json["work"]?.object ?? [:] { w[key] = Work(json: value) }
            work = w
            mastery = (json["mastery"]?.array ?? []).compactMap { m in
                guard let code = LearningScreens.text(m["code"]) else { return nil }
                return Mastery(code: code, level: LearningScreens.int(m["level"]), evidence: LearningScreens.int(m["evidence"]))
            }
        }

        /// "62.2%" or "No grades yet".
        public var averageWords: String { average.map { "\(LearningScreens.figure($0))%" + (letter.map { " \($0)" } ?? "") } ?? "No grades yet" }
    }

    /// What one cell of the gradebook says, and its tone ("bad", "warn" or "").
    public struct Cell: Sendable, Equatable {
        public var words: String
        public var tone: String
    }

    /// The website's cell: the score as a percent with the points under it; otherwise what is happening, never a zero.
    public static func cell(_ w: Work?, _ a: Assignment, passing: Double?, leftOut: Bool = false) -> Cell {
        guard let w else { return Cell(words: a.onlySome ? "Not for them" : "Not assigned", tone: "") }
        if w.state == "graded", let score = w.counts ?? w.score {
            let late = (w.late ? " · late" : "") + (w.latePercent > 0 ? ", \(figure(w.latePercent))% off" : "") + (leftOut ? " · left out of the average" : "")
            guard let points = a.points, points > 0 else { return Cell(words: figure(score) + late, tone: "") }
            let pct = (score / points * 1000).rounded() / 10
            let tone = passing.map { pct < $0 } == true && !leftOut ? "bad" : ""
            return Cell(words: "\(figure(pct))% · \(figure(score)) of \(figure(points))\(late)", tone: tone)
        }
        if w.state == "graded" { return Cell(words: "Graded", tone: "") }
        let (label, tone) = stateWords(w.state)
        if label.isEmpty {
            return Cell(words: w.override ? "Not turned in yet · extra time or a new due date" : "Not turned in yet", tone: "")
        }
        if w.overdue { return Cell(words: "\(label) · past the grading window, not counted in the average", tone: "bad") }
        return Cell(words: label, tone: tone)
    }

    /// The website's words for a piece of work's state.
    public static func stateWords(_ state: String) -> (String, String) {
        switch state {
        case "graded": return ("", "")
        case "excused": return ("Excused", "")
        case "missing": return ("Missing", "bad")
        case "submitted": return ("Turned in", "warn")
        case "submitted_late": return ("Turned in late", "warn")
        case "returned": return ("Returned", "")
        case "not_graded": return ("Not graded yet", "warn")
        case "draft": return ("Draft", "")
        case "not_started": return ("", "")
        case "not_open": return ("Not open yet", "")
        default: return (state, "")
        }
    }

    public struct Gradebook: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isTeacher: Bool
        public var classID: String
        public var course: String
        public var campus: String
        public var period: String?
        public var passing: Double
        public var windowDays: Int
        public var categories: [Category]
        public var assignments: [Assignment]
        public var students: [Student]
        /// The district's letter scale, or nil when letters are off.
        public var letters: String?
        /// Percent of the points a day, and the most. Nil when the district takes nothing off.
        public var latePerDay: Double?
        public var lateMost: Double?
        /// The district counts missing work as zero in averages.
        public var missingZero: Bool
        /// How many levels the district's mastery scale has.
        public var levels: Int

        public init(json: JSONValue) {
            missingZero = json["missing_zero"]?.bool ?? false
            levels = LearningScreens.number(json["levels"]).map { Int($0) } ?? 4
            letters = LearningScreens.text(json["letters"])
            latePerDay = LearningScreens.number(json["late_rule"]?["per_day"])
            lateMost = LearningScreens.number(json["late_rule"]?["most"])
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            isTeacher = json["viewer"]?.string == "teacher"
            let c = json["class"]
            classID = LearningScreens.id(c?["id"]) ?? ""
            course = LearningScreens.plain(LearningScreens.text(c?["course"]) ?? LearningScreens.text(c?["name"]) ?? "Class")
            campus = LearningScreens.plain(LearningScreens.text(c?["campus"]))
            period = LearningScreens.text(c?["period"])
            passing = LearningScreens.number(json["passing"]) ?? 70
            windowDays = LearningScreens.int(json["window_days"])
            categories = (json["categories"]?.array ?? []).compactMap { row in
                guard let name = LearningScreens.text(row["name"]) else { return nil }
                return Category(name: name, weight: LearningScreens.number(row["weight"]) ?? 0, id: LearningScreens.id(row["id"]), drop: LearningScreens.int(row["drop"]))
            }
            assignments = (json["assignments"]?.array ?? []).compactMap { Assignment(json: $0) }
            students = (json["students"]?.array ?? []).compactMap { Student(json: $0) }
        }

        /// "Math, Grade 3 · Riverbend Elementary · Period 1", and "read-only, logged" for someone who doesn't teach it.
        public var headerWords: String {
            var parts = [course]
            if !campus.isEmpty { parts.append(campus) }
            if let period { parts.append("Period \(period)") }
            if !isTeacher { parts.append("read-only, logged") }
            return parts.joined(separator: " · ")
        }

        public var belowPassing: [Student] { students.filter { ($0.average ?? 100) < passing && $0.average != nil } }
        public var missingCount: Int { students.reduce(0) { $0 + $1.missing } }
        public var overdueCount: Int { assignments.filter(\.overdue).count }

        /// "1 assignment with work waiting more than 7 days for a grade. Ungraded work isn't in any average.", or nil.
        public var overdueWords: String? {
            guard overdueCount > 0 else { return nil }
            return "\(LearningScreens.count(overdueCount, "assignment", "assignments")) with work waiting more than \(windowDays) days for a grade. Ungraded work isn't in any average."
        }

        /// Each piece of missing work: the student, the assignment and its due day.
        public var missingWork: [(student: String, assignment: String, due: String)] {
            students.flatMap { s in
                assignments.filter { s.work[$0.id]?.state == "missing" }
                    .map { (student: s.name, assignment: $0.title, due: LearningScreens.day($0.dueAt)) }
            }
        }

        public func cell(_ s: Student, _ a: Assignment) -> Cell { LearningScreens.cell(s.work[a.id], a, passing: passing, leftOut: s.dropped.contains(a.id)) }

        /// What the averages leave out, what lateness takes and what the letters mean, or "".
        public var ruleWords: String {
            var out: [String] = []
            let drops = categories.filter { $0.drop > 0 }
            if !drops.isEmpty { out.append("Left out of each average: the lowest \(drops.map { "\($0.drop) in \($0.name)" }.joined(separator: ", ")).") }
            if let latePerDay { out.append("Late work turned in online loses \(LearningScreens.figure(latePerDay))% of the points a day, \(LearningScreens.figure(lateMost ?? 100))% at most, unless you take nothing off.") }
            if let letters { out.append("Letters: \(letters).") }
            return out.joined(separator: " ")
        }

        public var footer: String {
            (missingZero ? "Averages count the grades entered, and missing work counts as zero." : "Averages count only grades entered.")
                + " \"Not graded yet\" and \"Turned in\" never count as zero. Grades reflect mastery and no minimum grade is required (TEC 28.0216). Below \(LearningScreens.figure(passing)) at the end of a grading period affects extracurricular eligibility (TEC 33.081)."
        }
    }

    /// The grade form for one student's work, as the website's dialog asks it, through grade_work.
    public static func gradeForm(_ g: Gradebook, _ a: Assignment, _ s: Student) -> Form {
        let w = s.work[a.id]
        var fields: [Field] = []
        if let points = a.points {
            fields.append(Field("sc", "Score (out of \(figure(points)))", help: "A number, such as 17 or 17.5.", value: w?.score.map { figure($0) }))
        }
        let current = w?.state == "missing" ? "missing" : (w?.excused == true ? "excused" : "")
        fields.append(Field("st", "Instead of a score", .choice([Option("missing", "Mark missing"), Option("excused", "Excuse it (not counted)")]),
                            help: "Leave it at None to use the score.", value: current))
        for (i, standard) in a.standards.enumerated() {
            let code = i < a.teks.count ? a.teks[i] : ""
            fields.append(Field("m_" + standard, "TEKS \(code) mastery", .choice(levelOptions(g.levels)),
                                help: "None means no evidence."))
        }
        let wasWaived = w?.lateWaived == true
        let asksLate = g.latePerDay != nil && (w?.late == true || wasWaived)
        if asksLate {
            fields.append(Field("lw", "Take nothing off for lateness", .yesNo, required: true, help: "Give the score the work earned. The district's late rule does the rest.", value: wasWaived ? "Yes" : "No"))
        }
        fields.append(Field("fb", "Feedback", .longText))
        var intro = ""
        if let w {
            let (label, _) = stateWords(w.state)
            if !label.isEmpty { intro = "Now: \(label)\(w.overdue ? ", past the grading window" : "")." }
        }
        return Form("\(s.name): \(a.title)\(a.groupWork ? ", for this student alone" : "")", intro: intro, fields: fields, submit: "Save grade",
                    steps: { v in
                        let state = answer(v, "st")
                        let typed = answer(v, "sc")
                        var score: JSONValue = .null
                        if state == nil, let typed {
                            guard let n = amount(typed), n >= 0 else { return nil }
                            score = .number(n)
                        }
                        var levels: [String: JSONValue] = [:]
                        for standard in a.standards {
                            if let level = answer(v, "m_" + standard), let n = Int(level) { levels[standard] = .number(Double(n)) }
                        }
                        let waive = v["lw"] == "Yes"
                        let late = asksLate && waive != wasWaived ? [Classroom.waiveStep(a.id, s.id, waive)] : []
                        return [Step(.grade_work, .object([
                            "p_assignment": .string(a.id), "p_student": .string(s.id), "p_score": score,
                            "p_feedback": opt(v, "fb"), "p_levels": .object(levels),
                            "p_excused": .bool(state == "excused"), "p_missing": .bool(state == "missing"),
                        ]))] + late
                    },
                    done: { r in
                        guard let off = number(r["late_percent"]), off > 0, let counts = number(r["counts"]) else { return "Saved." }
                        return "Saved. It counts \(figure(counts))\(Classroom.offWords(off))."
                    })
    }

    /// The website's New assignment dialog, through save_assignment. The website picks several TEKS from one list; the
    /// phone offers three pickers.
    public static func newAssignmentForm(_ g: Gradebook, standards: [Standard]) -> Form {
        let teks = standards.filter(\.active).map { Option($0.id, $0.pickerWords) }
        return Form("New assignment",
                    fields: [
                        Field("t", "Title", required: true),
                        Field("c", "Category", .choice(g.categories.map { Option($0.name, "\($0.name) (\(figure($0.weight))%)") })),
                        Field("p", "Points", help: "Leave empty to grade by TEKS mastery or feedback only.", value: "100"),
                        Field("d", "Due date", .date, help: "Due at the district's default time."),
                        Field("k", "Turned in", .choice([Option("online", "Online"), Option("in_class", "In class (paper)"), Option("none", "Nothing to turn in")]),
                              required: true, help: "In class or nothing to turn in: it is never marked missing automatically.", value: "online"),
                        Field("s1", "TEKS", .choice(teks)),
                        Field("s2", "Another TEKS", .choice(teks)),
                        Field("s3", "Another TEKS", .choice(teks)),
                        Field("i", "Instructions", .longText),
                        Field("pub", "Post now?", .choice([Option("yes", "Post to students now"), Option("no", "Save as a draft"), Option("some", "Choose who gets it first")]), required: true,
                              help: "To choose who gets it, it is saved as a draft: open it, press Who gets it, then post it.", value: "yes"),
                    ],
                    steps: { v in
                        guard let title = answer(v, "t"), let kind = answer(v, "k"), let pub = answer(v, "pub") else { return nil }
                        var points: JSONValue = .null
                        if let typed = answer(v, "p") {
                            guard let n = amount(typed), n >= 0 else { return nil }
                            points = .number(n)
                        }
                        var picked: [String] = []
                        for name in ["s1", "s2", "s3"] {
                            if let s = answer(v, name), !picked.contains(s) { picked.append(s) }
                        }
                        return [Step(.save_assignment, .object([
                            "p_class": .string(g.classID), "p_title": .string(title), "p_instructions": opt(v, "i"),
                            "p_category": opt(v, "c"), "p_points": points, "p_due_date": opt(v, "d"),
                            "p_standards": .array(picked.map { .string($0) }), "p_publish": .bool(pub == "yes"),
                            "p_submission_type": .string(kind),
                        ]))]
                    },
                    done: { _ in postedWords })
    }

    /// The words after New assignment: the reply doesn't say which was chosen, so they read true for both.
    public static let postedWords = "Saved. Posted work shows to students now; a draft waits until you post it."

    public static func publishForm(_ a: Assignment) -> Form {
        Form("Post to students", intro: "Students see it in their to-do list once it's posted.", submit: "Post",
             confirm: "Post \(a.title) to students?", steps: one(.publish_assignment, ["p_id": .string(a.id)]), done: { _ in "Posted." })
    }

    public static func releaseForm(_ a: Assignment) -> Form {
        Form("Release grades", intro: "Students and families see the grades in K12 Stack's student and family portal.", submit: "Release",
             confirm: "Release the grades for \(a.title) to students and families?",
             steps: one(.release_grades, ["p_assignment": .string(a.id)]), done: { _ in "Released." })
    }

    // MARK: - Progress notices (the teacher's)

    public struct Needed: Sendable, Equatable, Hashable {
        public var classID: String
        public var className: String
        public var student: String
        public var average: Double?
    }

    public struct Notice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var no: String
        public var student: String
        public var className: String
        public var average: Double?
        public var status: String
        public var overdue: Bool
        public var sentAt: String?
        public var ackAt: String?
        public var ackMethod: String?
        public var conference: Bool
        public var parentComment: String?
        public var comment: String?

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            no = LearningScreens.text(json["no"]) ?? ""
            student = LearningScreens.text(json["student"]) ?? "Student"
            className = LearningScreens.plain(LearningScreens.text(json["class_name"]))
            average = LearningScreens.number(json["average"])
            status = LearningScreens.text(json["status"]) ?? ""
            overdue = LearningScreens.flag(json["overdue"])
            sentAt = LearningScreens.text(json["sent_at"])
            ackAt = LearningScreens.text(json["ack_at"])
            ackMethod = LearningScreens.text(json["ack_method"])
            conference = LearningScreens.flag(json["conference"])
            parentComment = LearningScreens.text(json["parent_comment"])
            comment = LearningScreens.text(json["comment"])
        }

        /// The website's pill: "Signature overdue", "Waiting for signature", "Signed", "Draft", "Exempt".
        public var statusWords: String {
            if overdue { return "Signature overdue" }
            switch status {
            case "draft": return "Draft"
            case "sent": return "Waiting for signature"
            case "acknowledged": return "Signed"
            case "exempt": return "Exempt"
            default: return status
            }
        }

        public var tone: String {
            if overdue { return "bad" }
            switch status {
            case "sent": return "warn"
            case "acknowledged": return "ok"
            default: return ""
            }
        }

        /// "No. 4 · Math, Grade 3 (period 1) · average 62.2".
        public var detailWords: String {
            var parts = ["No. \(no)"]
            if !className.isEmpty { parts.append(className) }
            if let average { parts.append("average \(LearningScreens.figure(average))") }
            return parts.joined(separator: " · ")
        }

        /// "Sent Dec 15, 2026 · Signed Dec 17, 2026 (handwritten) · Asked for a conference".
        public var historyWords: String {
            var parts: [String] = []
            if let sentAt { parts.append("Sent \(LearningScreens.day(sentAt))") }
            if let ackAt { parts.append("Signed \(LearningScreens.day(ackAt))" + (ackMethod.map { " (\($0))" } ?? "")) }
            if conference { parts.append("Asked for a conference") }
            return parts.joined(separator: " · ")
        }
    }

    public struct ProgressNotices: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var threshold: Double
        public var returnDays: Int
        public var schedule: String?
        public var needed: [Needed]
        public var notices: [Notice]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            threshold = LearningScreens.number(json["threshold"]) ?? 70
            returnDays = LearningScreens.int(json["return_days"])
            schedule = LearningScreens.text(json["schedule"])
            needed = (json["needed"]?.array ?? []).compactMap { row in
                guard let cls = LearningScreens.id(row["class"]) else { return nil }
                return Needed(classID: cls, className: LearningScreens.plain(LearningScreens.text(row["class_name"])),
                              student: LearningScreens.text(row["student"]) ?? "Student", average: LearningScreens.number(row["average"]))
            }
            notices = (json["notices"]?.array ?? []).compactMap { Notice(json: $0) }
        }

        public var purpose: String {
            let when = schedule == "fourth_week_of_nine_weeks" ? "during the fourth week of each nine-week grading period" : "at least every three weeks"
            return "Students below \(LearningScreens.figure(threshold)) in a foundation subject get a notice for a parent to sign, \(when) (TEC 28.022(a)(3)). Only grades you've entered count."
        }

        /// The classes with students needing a notice, in the order the server gave them, each with its students.
        public var neededByClass: [(classID: String, className: String, students: String)] {
            var order: [String] = []
            for n in needed where !order.contains(n.classID) { order.append(n.classID) }
            return order.map { cid in
                let rows = needed.filter { $0.classID == cid }
                let names = rows.map { n in n.average.map { "\(n.student) (\(LearningScreens.figure($0)))" } ?? n.student }
                return (classID: cid, className: rows.first?.className ?? "", students: names.joined(separator: ", "))
            }
        }

        public var drafts: [Notice] { notices.filter { $0.status == "draft" } }

        public var footer: String {
            "Parents sign in the family portal (TEC 28.022(e)) or on paper (28.022(b)). After \(LearningScreens.count(returnDays, "day", "days")) an unsigned notice shows as overdue."
        }
    }

    public static func draftNoticesForm(classID: String, className: String) -> Form {
        Form("Draft notices", intro: "Drafts go nowhere until they're sent. Add a comment first if you like.", submit: "Draft notices",
             steps: one(.draft_progress_notices, ["p_class": .string(classID)]), done: { reply in
                 if let n = reply["drafted"]?.number { return "Drafted \(LearningScreens.count(Int(n), "notice", "notices")) for \(className)." }
                 return "Drafted."
             })
    }

    public static func commentForm(_ n: Notice) -> Form {
        Form("Comment for the parent", fields: [Field("c", "Comment", .longText, value: n.comment)],
             steps: { v in [Step(.update_progress_notice, .object(["p_id": .string(n.id), "p_comment": opt(v, "c")]))] })
    }

    /// A paper notice the parent signed and returned (record_handwritten_notice).
    public static func paperForm(_ n: Notice) -> Form {
        Form("Paper notice returned",
             intro: "The handwritten option is always available (TEC 28.022(e)). Scan the signed page into the student's folder if your campus does.",
             fields: [Field("s", "Parent who signed", required: true),
                      Field("k", "They asked for a conference", .choice(noYes), required: true, value: "no")],
             submit: "Record it",
             steps: { v in
                 guard let signer = answer(v, "s") else { return nil }
                 return [Step(.record_handwritten_notice, .object(["p_id": .string(n.id), "p_signer": .string(signer),
                                                                   "p_conference": .bool(answer(v, "k") == "yes")]))]
             },
             done: { _ in "Recorded." })
    }

    /// An exemption from the notice (TEC 28.022(c)).
    public static func exemptForm(_ n: Notice) -> Form {
        Form("Exempt from the notice",
             fields: [Field("r", "TEC 28.022(c)", .choice([
                Option("18_living_apart", "18 or older and lives apart from parents"), Option("married", "Married"),
                Option("minority_removed", "Disabilities of minority removed"),
             ]), required: true)],
             submit: "Mark exempt", confirm: "Mark notice No. \(n.no) for \(n.student) exempt?",
             steps: { v in
                 guard let reason = answer(v, "r") else { return nil }
                 return [Step(.exempt_progress_notice, .object(["p_id": .string(n.id), "p_reason": .string(reason)]))]
             },
             done: { _ in "Marked exempt." })
    }

    // MARK: - Campus (grading timeliness)

    public struct LateItem: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var classID: String
        public var className: String
        public var title: String
        public var days: Int
    }

    public struct TeacherTimeliness: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var teacher: String
        public var classes: Int
        public var overdueItems: Int
        public var overdueStudents: Int
        public var oldestDays: Int
        public var items: [LateItem]

        /// "2 classes · 2 overdue · 24 students waiting · oldest 9 days".
        public var detailWords: String {
            var parts = [LearningScreens.count(classes, "class", "classes"), "\(overdueItems) overdue"]
            if overdueStudents > 0 { parts.append("\(LearningScreens.count(overdueStudents, "student", "students")) waiting") }
            if oldestDays > 0 { parts.append("oldest \(LearningScreens.count(oldestDays, "day", "days"))") }
            return parts.joined(separator: " · ")
        }
    }

    public struct Campus: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var windowDays: Int
        public var teachers: [TeacherTimeliness]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            windowDays = LearningScreens.int(json["window_days"])
            teachers = (json["teachers"]?.array ?? []).compactMap { row in
                guard let person = LearningScreens.id(row["person"]) else { return nil }
                let items: [LateItem] = (row["items"]?.array ?? []).compactMap { i in
                    guard let a = LearningScreens.id(i["assignment"]) else { return nil }
                    return LateItem(id: a, classID: LearningScreens.id(i["class"]) ?? "", className: LearningScreens.plain(LearningScreens.text(i["class_name"])),
                                    title: LearningScreens.text(i["title"]) ?? "Assignment", days: LearningScreens.int(i["days"]))
                }
                return TeacherTimeliness(id: person, teacher: LearningScreens.plain(LearningScreens.text(row["teacher"])),
                                         classes: LearningScreens.int(row["classes"]), overdueItems: LearningScreens.int(row["overdue_items"]),
                                         overdueStudents: LearningScreens.int(row["overdue_students"]), oldestDays: LearningScreens.int(row["oldest_days"]),
                                         items: items)
            }
        }

        public var late: [TeacherTimeliness] { teachers.filter { $0.overdueItems > 0 } }
        public var overdueItems: Int { late.reduce(0) { $0 + $1.overdueItems } }
        public var studentsWaiting: Int { late.reduce(0) { $0 + $1.overdueStudents } }

        public var purpose: String {
            "Grading timeliness by teacher. Work waiting more than \(windowDays) days for a grade is overdue. It never counts against students."
        }
    }

    // MARK: - Notice tracker (campus office and leaders)

    public struct TeacherNotices: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var teacher: String
        public var needed: Int
        public var draft: Int
        public var sent: Int
        public var overdue: Int
        public var signed: Int
        public var items: [Notice]

        /// "1 needs a notice · 0 drafts · 2 waiting · 1 overdue · 3 signed".
        public var detailWords: String {
            "\(needed) need\(needed == 1 ? "s" : "") a notice · \(LearningScreens.count(draft, "draft", "drafts")) · \(sent) waiting · \(overdue) overdue · \(signed) signed"
        }
    }

    public struct Tracker: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var campuses: [Option]
        public var teachers: [TeacherNotices]
        public var twelveWeek: [Notice]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let key = LearningScreens.text(row["key"]) else { return nil }
                return Option(key, LearningScreens.plain(LearningScreens.text(row["name"]) ?? key))
            }
            teachers = (json["teachers"]?.array ?? []).compactMap { row in
                guard let person = LearningScreens.id(row["person"]) else { return nil }
                return TeacherNotices(id: person, teacher: LearningScreens.plain(LearningScreens.text(row["teacher"])),
                                      needed: LearningScreens.int(row["needed"]), draft: LearningScreens.int(row["draft"]),
                                      sent: LearningScreens.int(row["sent"]), overdue: LearningScreens.int(row["overdue"]),
                                      signed: LearningScreens.int(row["signed"]),
                                      items: (row["items"]?.array ?? []).compactMap { Notice(json: $0) })
            }
            twelveWeek = (json["twelve_week"]?.array ?? []).compactMap { Notice(json: $0) }
        }

        public func total(_ key: KeyPath<TeacherNotices, Int>) -> Int { teachers.reduce(0) { $0 + $1[keyPath: key] } }
    }

    public static func twelveWeekForm(_ campus: Option) -> Form {
        Form("Draft 12-week notices: \(campus.label)",
             intro: "Drafts a 12-week progress report for every student at the campus who needs one (TEC 28.022(a)(2)). Drafts go nowhere until they're sent.",
             submit: "Draft notices",
             steps: one(.draft_twelve_week_notices, ["p_campus_key": .string(campus.value)]),
             done: { reply in
                 if let n = reply["drafted"]?.number { return "Drafted \(LearningScreens.count(Int(n), "notice", "notices"))." }
                 return "Drafted."
             })
    }

    // MARK: - Eligibility

    public struct Period: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var name: String
        public var startsOn: String?
        public var endsOn: String?
        public var ended: Bool
    }

    public struct EligibilityStudent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var localID: String?
        public var grade: String?
        public var below: [String]
        public var decision: String?
        public var decisionNote: String?
        public var decidedBy: String?

        /// "DEMO-S1087 · grade 3".
        public var detailWords: String {
            [localID ?? "", grade.map { "grade \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// "Ineligible: Math average 62 at the end of Six weeks 2 · Dr. Grant", or nil.
        public var decisionWords: String? {
            guard let decision else { return nil }
            var w = decision == "ineligible" ? "Ineligible" : "Eligible"
            if let decisionNote { w += ": \(decisionNote)" }
            if let decidedBy { w += " · \(decidedBy)" }
            return w
        }
    }

    public struct Eligibility: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var basis: String
        public var period: Period?
        public var periods: [Period]
        public var students: [EligibilityStudent]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            basis = LearningScreens.text(json["basis"]) ?? ""
            func readPeriod(_ p: JSONValue?) -> Period? {
                guard let p, let id = LearningScreens.id(p["id"]) else { return nil }
                return Period(id: id, name: LearningScreens.text(p["name"]) ?? "Grading period", startsOn: LearningScreens.text(p["starts_on"]),
                              endsOn: LearningScreens.text(p["ends_on"]), ended: LearningScreens.flag(p["ended"]))
            }
            period = readPeriod(json["period"])
            periods = (json["periods"]?.array ?? []).compactMap { readPeriod($0) }
            students = (json["students"]?.array ?? []).compactMap { row in
                guard let id = LearningScreens.id(row["student"]) else { return nil }
                let below: [String] = (row["classes"]?.array ?? []).map { c in
                    let avg = LearningScreens.number(c["average"]).map { LearningScreens.figure($0) } ?? ""
                    return "\(LearningScreens.plain(LearningScreens.text(c["class"]))): \(avg)"
                }
                let d = row["decision"]
                return EligibilityStudent(id: id, name: LearningScreens.text(row["name"]) ?? "Student", localID: LearningScreens.text(row["local_id"]),
                                          grade: LearningScreens.text(row["grade"]), below: below,
                                          decision: LearningScreens.text(d?["status"]), decisionNote: LearningScreens.text(d?["note"]),
                                          decidedBy: LearningScreens.text(d?["by"]).map { LearningScreens.plain($0) })
            }
        }

        /// "Six weeks 4: Dec 16, 2026 to Jan 26, 2027. In progress: this is a watch list. Decisions come after the period ends."
        public var periodWords: String {
            guard let p = period else { return "No grading periods yet." }
            let span = "\(p.name): \(LearningScreens.day(p.startsOn)) to \(LearningScreens.day(p.endsOn))."
            return span + (p.ended ? " Ended: review each student." : " In progress: this is a watch list. Decisions come after the period ends.")
        }

        public var mayDecide: Bool { period?.ended == true }

        public var footer: String {
            "Courses the district identifies under TEC 33.081(d-1) aren't counted. A suspension lasts at least three school weeks; UIL counts a school week as five class days. Grades not entered yet never count."
        }
    }

    public static func eligibilityForm(_ s: EligibilityStudent, period: Period) -> Form {
        Form("Eligibility decision: \(s.name)",
             fields: [
                Field("s", "Decision", .choice([Option("ineligible", "Ineligible for at least three school weeks"), Option("eligible", "Eligible")]), required: true),
                Field("n", "Basis", .longText, required: true, help: "For example: Math average 62 at the end of \(period.name)."),
             ],
             submit: "Record",
             steps: { v in
                 guard let status = answer(v, "s"), let note = answer(v, "n") else { return nil }
                 return [Step(.decide_eligibility, .object(["p_student": .string(s.id), "p_session": .string(period.id),
                                                            "p_status": .string(status), "p_note": .string(note)]))]
             },
             done: { _ in "Recorded." })
    }

    // MARK: - Library (HB 1605)

    public struct Link: Sendable, Equatable, Hashable {
        public var url: String
        public var label: String

        /// Only an https address opens from the phone.
        public var address: URL? {
            guard let u = URL(string: url), u.scheme?.lowercased() == "https", u.host?.isEmpty == false else { return nil }
            return u
        }
    }

    public struct Item: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var kind: String
        public var tier: String
        public var status: String
        public var requestedTier: String?
        public var owner: String
        public var campus: String?
        public var course: String?
        public var courseTitle: String?
        public var summary: String?
        public var body: String?
        public var links: [Link]
        public var teks: [String]
        public var forks: Int
        public var mine: Bool
        public var canApprove: Bool
        public var canRetire: Bool
        public var sboeApproved: Bool
        public var parentVisible: Bool
        public var source: String
        public var sealed: String?
        public var approvedBy: String?
        public var approvedAt: String?
        public var unitOrder: Int?

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            title = LearningScreens.text(json["title"]) ?? "Material"
            kind = LearningScreens.text(json["kind"]) ?? "lesson"
            tier = LearningScreens.text(json["tier"]) ?? "personal"
            status = LearningScreens.text(json["status"]) ?? ""
            requestedTier = LearningScreens.text(json["requested_tier"])
            owner = LearningScreens.plain(LearningScreens.text(json["owner"]))
            campus = LearningScreens.text(json["campus"]).map { LearningScreens.plain($0) }
            course = LearningScreens.text(json["course"])
            courseTitle = LearningScreens.text(json["course_title"])
            summary = LearningScreens.text(json["summary"])
            body = LearningScreens.text(json["body"])
            links = (json["links"]?.array ?? []).compactMap { l in
                guard let url = LearningScreens.text(l["url"]) else { return nil }
                return Link(url: url, label: LearningScreens.text(l["label"]) ?? LearningScreens.text(l["name"]) ?? "Open")
            }
            teks = LearningScreens.list(json["teks"])
            forks = LearningScreens.int(json["forks"])
            mine = LearningScreens.flag(json["mine"])
            canApprove = LearningScreens.flag(json["can_approve"])
            canRetire = LearningScreens.flag(json["can_retire"])
            sboeApproved = LearningScreens.flag(json["sboe_approved"])
            parentVisible = LearningScreens.flag(json["parent_visible"])
            source = LearningScreens.text(json["source"]) ?? ""
            sealed = LearningScreens.text(json["sealed"])
            approvedBy = LearningScreens.text(json["approved_by"]).map { LearningScreens.plain($0) }
            approvedAt = LearningScreens.text(json["approved_at"])
            unitOrder = LearningScreens.number(json["unit_order"]).map { Int($0) }
        }

        /// The website's pill: "Waiting for district approval", "Returned", "District Approved", "Campus Shared", "Personal".
        public var tierWords: String {
            if status == "pending" { return "Waiting for \(requestedTier == "district" ? "district" : "campus") approval" }
            if status == "returned" { return "Returned" }
            return LearningScreens.tierName(tier)
        }

        public var tone: String {
            if status == "pending" { return "warn" }
            if status == "returned" { return "bad" }
            return tier == "district" ? "ok" : ""
        }

        /// "unit · Biology · Hannah Lee".
        public var detailWords: String {
            var parts = [LearningScreens.kindWord(kind)]
            if let c = courseTitle ?? course { parts.append(c) }
            if !owner.isEmpty { parts.append(owner) }
            return parts.joined(separator: " · ")
        }

        /// "DB.1 · 1 fork".
        public var teksWords: String {
            var w = teks.joined(separator: ", ")
            if forks > 0 { w += (w.isEmpty ? "" : " · ") + LearningScreens.count(forks, "fork", "forks") }
            return w
        }

        public var mayEdit: Bool { mine && tier == "personal" && status != "pending" }
        public var mayShareWithCampus: Bool { mine && tier == "personal" && status != "pending" }
        public var maySubmitToDistrict: Bool { mine && tier != "district" && status != "pending" }

        /// "Parents can review it (TEC 26.006)" or "Not shown to parents".
        public var parentWords: String {
            parentVisible && kind != "assessment" ? "Parents can review it (TEC 26.006)" : "Not shown to parents"
        }
    }

    public static func tierName(_ tier: String) -> String {
        switch tier {
        case "district": return "District Approved"
        case "campus": return "Campus Shared"
        default: return "Personal"
        }
    }

    public static func kindWord(_ kind: String) -> String { kind.replacingOccurrences(of: "_", with: " ") }

    public static func sourceWord(_ source: String) -> String {
        switch source {
        case "teacher_developed": return "Teacher-developed"
        case "district_developed": return "District-developed"
        case "adopted": return "Adopted"
        case "open_education_resource": return "Open education resource"
        case "state_developed": return "State-developed (Bluebonnet)"
        default: return source.replacingOccurrences(of: "_", with: " ")
        }
    }

    public static let kinds = ["unit", "lesson", "activity", "assessment", "resource", "scope_and_sequence"]

    public struct Agreement: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var mine: Bool
        public var teacher: String
        public var scope: [String]
        public var status: String
        public var courses: [String]
        public var startsOn: String?
        public var endsOn: String?
        public var offeredBy: String
        public var description: String
        public var compensation: String?
        public var extraDuties: String?
        public var canEnd: Bool = false

        /// "initial lesson design · DEMO-MATH3 · Jan 10, 2027 to Jan 30, 2027 · $35 an hour · offered by Dr. Alicia Grant".
        public var detailWords: String {
            var parts = [scope.map { LearningScreens.kindWord($0) }.joined(separator: " and ")]
            if !courses.isEmpty { parts.append(courses.joined(separator: ", ")) }
            parts.append("\(LearningScreens.day(startsOn)) to \(LearningScreens.day(endsOn))")
            if let compensation { parts.append(compensation) }
            parts.append("offered by \(offeredBy)")
            return parts.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct DevelopmentRequest: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var note: String?
        public var course: String?
        public var teacher: String
        public var dueOn: String?
        public var underAgreement: Bool
        public var status: String
        public var mine: Bool

        /// "DEMO-MATH3 · Demo Teacher · due Jan 30, 2027 · under a signed agreement · open".
        public var detailWords: String {
            var parts: [String] = []
            if let course { parts.append(course) }
            if !teacher.isEmpty { parts.append(teacher) }
            if let dueOn { parts.append("due \(LearningScreens.day(dueOn))") }
            if underAgreement { parts.append("under a signed agreement") }
            parts.append(status)
            return parts.joined(separator: " · ")
        }
    }

    public struct Library: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var items: [Item]
        public var toApprove: [Item]
        public var minePending: [Item]
        public var requests: [DevelopmentRequest]
        public var agreements: [Agreement]
        public var myClasses: [Option]
        public var canWrite: Bool
        public var canApprove: Bool
        public var canManage: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            items = (json["items"]?.array ?? []).compactMap { Item(json: $0) }
            toApprove = (json["to_approve"]?.array ?? []).compactMap { Item(json: $0) }
            minePending = (json["mine_pending"]?.array ?? []).compactMap { Item(json: $0) }
            requests = (json["requests"]?.array ?? []).compactMap { r in
                guard let id = LearningScreens.id(r["id"]) else { return nil }
                return DevelopmentRequest(id: id, title: LearningScreens.text(r["title"]) ?? "Materials", note: LearningScreens.text(r["note"]),
                                          course: LearningScreens.text(r["course"]), teacher: LearningScreens.plain(LearningScreens.text(r["teacher"])),
                                          dueOn: LearningScreens.text(r["due_on"]), underAgreement: LearningScreens.flag(r["under_agreement"]),
                                          status: LearningScreens.text(r["status"]) ?? "", mine: LearningScreens.flag(r["mine"]))
            }
            agreements = (json["agreements"]?.array ?? []).compactMap { a in
                guard let id = LearningScreens.id(a["id"]) else { return nil }
                return Agreement(id: id, mine: LearningScreens.flag(a["mine"]), teacher: LearningScreens.plain(LearningScreens.text(a["teacher"])),
                                 scope: LearningScreens.list(a["scope"]), status: LearningScreens.text(a["status"]) ?? "",
                                 courses: LearningScreens.list(a["courses"]), startsOn: LearningScreens.text(a["starts_on"]),
                                 endsOn: LearningScreens.text(a["ends_on"]), offeredBy: LearningScreens.plain(LearningScreens.text(a["offered_by"])),
                                 description: LearningScreens.text(a["description"]) ?? "Supplemental agreement",
                                 compensation: LearningScreens.text(a["compensation"]), extraDuties: LearningScreens.text(a["extra_duties"]),
                                 canEnd: LearningScreens.flag(a["can_end"]))
            }
            myClasses = (json["my_classes"]?.array ?? []).compactMap { c in
                guard let id = LearningScreens.id(c["id"]) else { return nil }
                return Option(id, LearningScreens.plain(LearningScreens.text(c["name"]) ?? "Class"))
            }
            canWrite = LearningScreens.flag(json["can_write"])
            canApprove = LearningScreens.flag(json["can_approve"])
            canManage = LearningScreens.flag(json["can_manage"])
        }

        /// Agreements offered to the signed-in teacher, waiting for their answer.
        public var toSign: [Agreement] { agreements.filter { $0.mine && $0.status == "offered" } }
        /// Agreements still running, or waiting for the teacher, that this person may end.
        public var running: [Agreement] { agreements.filter { $0.canEnd && !($0.mine && $0.status == "offered") } }
    }

    /// The library's tabs, as the website names them, and the tier each asks curriculum_library for.
    public static let libraryTabs = ["All", "District Approved", "Campus Shared", "Mine"]

    public static func libraryArgs(tab: String, search: String) -> JSONValue {
        let tier: JSONValue
        switch tab {
        case "District Approved": tier = .string("district")
        case "Campus Shared": tier = .string("campus")
        case "Mine": tier = .string("personal")
        default: tier = .null
        }
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_q": q.isEmpty ? .null : .string(q), "p_tier": tier])
    }

    public struct HistoryLine: Sendable, Equatable, Hashable {
        public var at: String?
        public var action: String
        public var by: String
        public var note: String?

        /// "Dec 1, 2026: approved by Dr. Alicia Grant".
        public var words: String {
            "\(LearningScreens.day(at)): \(action) by \(by)" + (note.map { ". \($0)" } ?? "")
        }
    }

    public struct ItemDetail: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var item: Item?
        public var sealedMatches: Bool
        public var lineage: [String]
        public var forkOwners: [String]
        public var forksTotal: Int
        public var history: [HistoryLine]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            item = json["item"].flatMap { Item(json: $0) }
            sealedMatches = LearningScreens.flag(json["sealed_matches"])
            lineage = (json["lineage"]?.array ?? []).map { a in
                "\(LearningScreens.text(a["title"]) ?? "Material") (\(LearningScreens.tierName(LearningScreens.text(a["tier"]) ?? "")), \(LearningScreens.plain(LearningScreens.text(a["owner"]))))"
            }
            forkOwners = (json["forks"]?.array ?? []).map { LearningScreens.plain(LearningScreens.text($0["owner"])) }
            forksTotal = LearningScreens.int(json["forks_total"])
            history = (json["history"]?.array ?? []).map { h in
                HistoryLine(at: LearningScreens.text(h["at"]), action: LearningScreens.text(h["action"]) ?? "", by: LearningScreens.plain(LearningScreens.text(h["by"])),
                            note: LearningScreens.text(h["note"]))
            }
        }

        /// "Sealed when approved by Dr. Alicia Grant on Dec 1, 2026 · d5760f90b902", or the warning when it changed since.
        public var sealWords: String? {
            guard let item, let sealed = item.sealed else { return nil }
            let lead = sealedMatches ? "Sealed" : "Changed since sealing"
            return "\(lead) when approved by \(item.approvedBy ?? "the approver") on \(LearningScreens.day(item.approvedAt)) · \(sealed.prefix(12))"
        }

        /// "Forked from Unit 2 (District Approved, Grace Kim)", or nil.
        public var lineageWords: String? {
            lineage.isEmpty ? nil : "Forked from " + lineage.joined(separator: " ← ")
        }

        /// "2 forks: Demo Teacher, Lena Ortiz", or nil.
        public var forkWords: String? {
            guard forksTotal > 0 else { return nil }
            let who = forkOwners.isEmpty ? "" : ": " + forkOwners.joined(separator: ", ")
            return LearningScreens.count(forksTotal, "fork", "forks") + who
        }
    }

    public static func forkForm(_ i: Item) -> Form {
        Form("Fork", intro: "A copy goes into your library as your own. Its lineage is kept.", submit: "Fork",
             steps: one(.fork_curriculum_item, ["p_id": .string(i.id)]), done: { _ in "Forked into your library." })
    }

    public static func useForm(_ i: Item, classes: [Option]) -> Form {
        Form("Use in class", intro: "Makes a draft assignment in the class's gradebook. Students see nothing until you post it.",
             fields: [Field("c", "Class", .choice(classes), required: true, value: classes.count == 1 ? classes[0].value : nil)],
             submit: "Use in class",
             steps: { v in
                 guard let cls = answer(v, "c") else { return nil }
                 return [Step(.use_curriculum_item, .object(["p_item": .string(i.id), "p_class": .string(cls)]))]
             },
             done: { _ in "Draft assignment created in the gradebook." })
    }

    public static func submitForm(_ i: Item, tier: String) -> Form {
        let campus = tier == "campus"
        return Form(campus ? "Share with my campus" : "Submit for District Approved",
                    intro: campus ? "Your campus leader approves it before it's shared." : "Curriculum and Instruction approves it before it's District Approved.",
                    submit: campus ? "Share" : "Submit",
                    steps: one(.submit_curriculum_item, ["p_id": .string(i.id), "p_tier": .string(tier)]),
                    done: { _ in campus ? "Sent to your campus leader." : "Sent to Curriculum and Instruction." })
    }

    public static func approveForm(_ i: Item) -> Form {
        Form("Approve", intro: "Approving seals the material as it is now.", submit: "Approve", confirm: "Approve \(i.title)?",
             steps: one(.decide_curriculum_item, ["p_id": .string(i.id), "p_decision": .string("approve")]), done: { _ in "Approved and sealed." })
    }

    /// Take a material off the library's list (retire_curriculum_item).
    public static func retireForm(_ i: Item) -> Form {
        Form("Take it off the list", intro: "Nobody finds it in the library any more. Copies people made, and work already given to a class, stay as they are.",
             fields: [Field("n", "Why", .longText)], submit: "Take it off",
             steps: { v in [Step(.retire_curriculum_item, .object(["p_id": .string(i.id), "p_note": opt(v, "n")]))] },
             done: { _ in "Taken off the list." })
    }

    public static func endAgreementForm(_ a: Agreement) -> Form {
        Form("End this agreement", intro: "\(a.description) With \(a.teacher). Work already asked for under it stays on the list. A new agreement can be offered later.",
             submit: "End it", confirm: "The agreement stops today.",
             steps: one(.end_supplemental_agreement, ["p_id": .string(a.id)]), done: { _ in "Ended." })
    }

    public static func returnForm(_ i: Item) -> Form {
        Form("Return to the author", fields: [Field("n", "What should change", .longText, required: true)], submit: "Return",
             steps: { v in
                 guard let note = answer(v, "n") else { return nil }
                 return [Step(.decide_curriculum_item, .object(["p_id": .string(i.id), "p_decision": .string("return"), "p_note": .string(note)]))]
             },
             done: { _ in "Returned." })
    }

    public static func finishRequestForm(_ r: DevelopmentRequest) -> Form {
        Form("Mark done", submit: "Done", confirm: "Mark \(r.title) done?",
             steps: one(.finish_development_request, ["p_id": .string(r.id)]), done: { _ in "Marked done." })
    }

    /// The teacher's own signature on a supplemental agreement offered to them: their typed full name.
    public static func signForm(_ a: Agreement) -> Form {
        Form("Sign the agreement",
             intro: "\(a.description) TEC 21.4045: you can't be required to use planning time to create or select materials that first cover the TEKS unless you sign an agreement like this.",
             fields: [Field("n", "Type your full name to sign", required: true)],
             submit: "Sign",
             steps: { v in
                 guard let name = answer(v, "n") else { return nil }
                 return [Step(.respond_supplemental_agreement, .object(["p_id": .string(a.id), "p_accept": .bool(true), "p_typed_name": .string(name)]))]
             },
             done: { _ in "Signed." })
    }

    public static func declineForm(_ a: Agreement) -> Form {
        Form("Decline the agreement", submit: "Decline", confirm: "Decline the agreement offered by \(a.offeredBy)?",
             steps: one(.respond_supplemental_agreement, ["p_id": .string(a.id), "p_accept": .bool(false)]), done: { _ in "Declined." })
    }

    /// New material, or a change to one of your own (save_curriculum_item).
    public static func itemForm(_ i: Item?) -> Form {
        Form(i == nil ? "New material" : "Edit material",
             intro: "Your materials are yours. No one can require you to publish what you made to the parent portal (TEC 31.154(c)).",
             fields: [
                Field("t", "Title", required: true, value: i?.title),
                Field("k", "Kind", .choice(kinds.map { Option($0, kindWord($0)) }), required: true, value: i?.kind ?? "lesson"),
                Field("c", "Course number", value: i?.course),
                Field("s", "Summary", .longText, value: i?.summary),
                Field("b", "Lesson details", .longText, value: i?.body),
                Field("x", "TEKS codes (comma-separated)", value: i?.teks.joined(separator: ", ")),
                Field("u", "Link (https)", value: i?.links.first?.url),
                Field("ul", "Link label", value: i?.links.first?.label),
                Field("o", "Order in the course", .number, value: i?.unitOrder.map { String($0) }),
                Field("v", "Parents can review it", .choice([Option("no", "No (my own work stays private)"), Option("yes", "Yes")]),
                      required: true, value: i?.parentVisible == true ? "yes" : "no"),
             ],
             steps: { v in
                 guard let title = answer(v, "t"), let kind = answer(v, "k") else { return nil }
                 var links: JSONValue = .null
                 if let url = answer(v, "u") {
                     guard url.lowercased().hasPrefix("https://") else { return nil }
                     links = .array([.object(["url": .string(url), "label": .string(answer(v, "ul") ?? "Open")])])
                 }
                 var teks = JSONValue.null
                 if let codes = answer(v, "x") {
                     let list: [JSONValue] = codes.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                         .filter { !$0.isEmpty }.map { JSONValue.string($0) }
                     teks = .array(list)
                 }
                 var order = JSONValue.null
                 if let typed = answer(v, "o"), let n = Int(typed) { order = .number(Double(n)) }
                 let itemID: JSONValue = i.map { JSONValue.string($0.id) } ?? JSONValue.null
                 return [Step(.save_curriculum_item, .object([
                     "p_id": itemID, "p_title": .string(title), "p_kind": .string(kind),
                     "p_course_code": opt(v, "c"), "p_summary": opt(v, "s"), "p_body": opt(v, "b"), "p_links": links, "p_teks": teks,
                     "p_unit_order": order, "p_parent_visible": .bool(answer(v, "v") == "yes"),
                 ]))]
             },
             done: { _ in "Saved to your library." })
    }

    public static func askForMaterialsForm() -> Form {
        Form("Ask a teacher for materials",
             intro: "For a foundation course, the teacher needs a signed supplemental agreement first (TEC 21.4045(b)). The teacher sees the request in their library.",
             fields: [
                Field("e", "Teacher's email", required: true),
                Field("c", "Course number"),
                Field("t", "What is needed", required: true),
                Field("d", "Due", .date),
                Field("n", "Note", .longText),
             ],
             submit: "Send the request",
             steps: { v in
                 guard let email = answer(v, "e"), let title = answer(v, "t") else { return nil }
                 return [Step(.request_material_development, .object([
                     "p_teacher_email": .string(email), "p_course_code": opt(v, "c"), "p_title": .string(title),
                     "p_due": opt(v, "d"), "p_note": opt(v, "n"),
                 ]))]
             },
             done: { _ in "Requested." })
    }

    public static func offerAgreementForm() -> Form {
        Form("Offer a supplemental agreement",
             intro: "TEC 21.4045(a): for work not normally done during the instructional day and not assigned to every teacher of the subject and grade. The teacher signs it in their library.",
             fields: [
                Field("e", "Teacher's email", required: true),
                Field("s", "Work", .choice([Option("initial_lesson_design", "Initial lesson design"), Option("material_selection", "Instructional material selection"),
                                            Option("both", "Both")]), required: true, value: "initial_lesson_design"),
                Field("d", "Description", .longText, required: true),
                Field("c", "Courses (comma-separated numbers)"),
                Field("p", "Compensation"),
                Field("a", "Starts", .date, required: true),
                Field("b", "Ends", .date, required: true),
                Field("x", "Extra noninstructional duties, if any", .longText,
                      help: "TEC 21.4045(c): list them when the teacher carries more than others at the grade."),
             ],
             submit: "Offer",
             steps: { v in
                 guard let email = answer(v, "e"), let work = answer(v, "s"), let description = answer(v, "d"),
                       let starts = answer(v, "a"), let ends = answer(v, "b") else { return nil }
                 let scope: [String] = work == "both" ? ["initial_lesson_design", "material_selection"] : [work]
                 let courses: [JSONValue] = (answer(v, "c") ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                     .filter { !$0.isEmpty }.map { .string($0) }
                 return [Step(.offer_supplemental_agreement, .object([
                     "p_teacher_email": .string(email), "p_scope": .array(scope.map { .string($0) }), "p_description": .string(description),
                     "p_starts": .string(starts), "p_ends": .string(ends), "p_courses": .array(courses),
                     "p_extra_duties": opt(v, "x"), "p_compensation": opt(v, "p"),
                 ]))]
             },
             done: { _ in "Offered. The teacher signs it in their library." })
    }

    // MARK: - TEKS coverage (TEC 31.1011)

    public struct CoverageCourse: Sendable, Equatable, Identifiable, Hashable {
        public var id: String { course }
        public var course: String
        public var title: String
        public var subject: String?
        public var foundation: Bool
        public var standards: Int
        public var covered: Int
        public var missing: [Standard]
        public var materials: [String]

        public var full: Bool { standards > 0 && covered == standards }

        /// "1 of 2 covered".
        public var coveredWords: String { "\(covered) of \(standards) covered" }

        /// "DEMO-MATH7 · Mathematics · foundation".
        public var detailWords: String {
            [course, subject ?? "", foundation ? "foundation" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Certification: Sendable, Equatable, Hashable {
        public var year: String
        public var subject: String
        public var gradeBand: String
        public var coversAll: Bool
        public var boardMeeting: String?
        public var by: String

        /// "2026-27 · Mathematics, K-5 · all TEKS covered · board meeting Apr 14, 2027 · by Dr. Alicia Grant".
        public var words: String {
            var parts = [year, "\(subject), \(gradeBand)", coversAll ? "all TEKS covered" : "not every TEKS covered"]
            if let boardMeeting { parts.append("board meeting \(LearningScreens.day(boardMeeting))") }
            if !by.isEmpty { parts.append("by \(by)") }
            return parts.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Coverage: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var basis: String
        public var schoolYear: String?
        public var courses: [CoverageCourse]
        public var certifications: [Certification]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            basis = LearningScreens.text(json["basis"]) ?? ""
            schoolYear = LearningScreens.text(json["school_year"])
            courses = (json["courses"]?.array ?? []).compactMap { c in
                guard let code = LearningScreens.text(c["course"]) else { return nil }
                return CoverageCourse(course: code, title: LearningScreens.text(c["title"]) ?? code, subject: LearningScreens.text(c["subject"]),
                                      foundation: LearningScreens.flag(c["foundation"]), standards: LearningScreens.int(c["standards"]),
                                      covered: LearningScreens.int(c["covered"]),
                                      missing: (c["missing"]?.array ?? []).compactMap { Standard(json: $0) },
                                      materials: (c["materials"]?.array ?? []).compactMap { m in
                                          guard let t = LearningScreens.text(m["title"]) else { return nil }
                                          return LearningScreens.flag(m["sboe_approved"]) ? "\(t) (SBOE)" : t
                                      })
            }
            certifications = (json["certifications"]?.array ?? []).map { x in
                Certification(year: LearningScreens.text(x["year"]) ?? "", subject: LearningScreens.text(x["subject"]) ?? "",
                              gradeBand: LearningScreens.text(x["grade_band"]) ?? "", coversAll: LearningScreens.flag(x["covers_all"]),
                              boardMeeting: LearningScreens.text(x["board_meeting"]), by: LearningScreens.plain(LearningScreens.text(x["by"])))
            }
        }

        public var fullyCovered: Int { courses.filter(\.full).count }
        public var notCovered: Int { courses.reduce(0) { $0 + $1.missing.count } }

        public var footer: String {
            "TEA asks districts to discuss the certification with the board in an open, public-noticed meeting, recommended by May 1 (TEA guidance). This records what the district certified; it does not file with TEA."
        }
    }

    public static func certificationForm(_ c: Coverage) -> Form {
        Form("Record the certification", intro: "The coverage shown now is saved with the record. This does not file with TEA.",
             fields: [
                Field("s", "Subject", required: true, value: c.courses.first?.subject),
                Field("g", "Grade band", required: true, help: "K-5, 6-8 or 9-12"),
                Field("c", "Materials cover every TEKS", .choice([Option("yes", "Yes"), Option("no", "No")]), required: true, value: "yes"),
                Field("m", "Board meeting", .date),
                Field("n", "Note", .longText),
             ],
             submit: "Record",
             steps: { v in
                 guard let subject = answer(v, "s"), let band = answer(v, "g"), let covers = answer(v, "c") else { return nil }
                 return [Step(.record_materials_certification, .object([
                     "p_subject": .string(subject), "p_grade_band": .string(band), "p_covers_all": .bool(covers == "yes"),
                     "p_board_meeting": opt(v, "m"), "p_note": opt(v, "n"),
                 ]))]
             },
             done: { _ in "Recorded." })
    }

    // MARK: - Material reviews (TEC 26.0061, 31.0252)

    public struct Review: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var no: String
        public var source: String
        public var percent: Double?
        public var parent: String?
        public var campus: String
        public var subject: String
        public var grade: String
        public var reason: String?
        public var status: String
        public var decision: String?
        public var outcome: String?
        public var reviewer: String?
        public var required: Bool
        public var reviewedThisYear: Bool

        /// "Petition · 30%" or the parent's name.
        public var fromWords: String {
            source == "petition" ? "Petition · \(percent.map { LearningScreens.figure($0) } ?? "")%" : (parent ?? "Parent")
        }

        /// "Founders High · Science, grade 10".
        public var detailWords: String { "\(campus) · \(subject), grade \(grade)" }

        public var statusWords: String {
            switch status {
            case "received": return "Waiting for the board"
            case "granted": return "Review granted"
            case "denied": return "Denied"
            case "completed": return "Completed"
            default: return status
            }
        }

        public var tone: String {
            switch status {
            case "received": return "warn"
            case "completed": return "ok"
            default: return ""
            }
        }

        /// The notes the website shows under the reason.
        public var notes: [String] {
            var out: [String] = []
            if reviewedThisYear && status == "received" { out.append("Already reviewed this school year (TEC 26.0061(d))") }
            if required && status == "granted" { out.append("Required by petition") }
            if let decision { out.append(decision) }
            if let outcome { out.append("\(reviewer ?? "Reviewer"): \(outcome)") }
            return out
        }
    }

    public struct Reviews: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var basis: String
        public var canDecide: Bool
        public var campuses: [Option]
        public var requests: [Review]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            basis = LearningScreens.text(json["basis"]) ?? ""
            canDecide = LearningScreens.flag(json["can_decide"])
            campuses = (json["campuses"]?.array ?? []).compactMap { c in
                guard let key = LearningScreens.text(c["key"]) else { return nil }
                return Option(key, LearningScreens.plain(LearningScreens.text(c["name"]) ?? key))
            }
            requests = (json["requests"]?.array ?? []).compactMap { x in
                guard let id = LearningScreens.id(x["id"]) else { return nil }
                return Review(id: id, no: LearningScreens.text(x["no"]) ?? "", source: LearningScreens.text(x["source"]) ?? "parent",
                              percent: LearningScreens.number(x["percent"]), parent: LearningScreens.text(x["parent"]),
                              campus: LearningScreens.plain(LearningScreens.text(x["campus"])), subject: LearningScreens.text(x["subject"]) ?? "",
                              grade: LearningScreens.text(x["grade"]) ?? "", reason: LearningScreens.text(x["reason"]),
                              status: LearningScreens.text(x["status"]) ?? "", decision: LearningScreens.text(x["decision"]),
                              outcome: LearningScreens.text(x["outcome"]), reviewer: LearningScreens.text(x["reviewer"]),
                              required: LearningScreens.flag(x["required"]), reviewedThisYear: LearningScreens.flag(x["reviewed_this_year"]))
            }
        }
    }

    public static func boardDecisionForm(_ r: Review) -> Form {
        Form("The board's decision",
             fields: [
                Field("s", "Decision", .choice([Option("granted", "Granted"), Option("denied", "Denied")]), required: true),
                Field("m", "Board meeting", .date),
                Field("n", "Reason", .longText, required: true),
             ],
             submit: "Record",
             steps: { v in
                 guard let status = answer(v, "s"), let note = answer(v, "n") else { return nil }
                 return [Step(.decide_material_review, .object(["p_id": .string(r.id), "p_status": .string(status),
                                                                "p_board_meeting": opt(v, "m"), "p_note": .string(note)]))]
             },
             done: { _ in "Recorded." })
    }

    public static func reviewResultForm(_ r: Review) -> Form {
        Form("Review result", intro: "TEC 31.0252(d).",
             fields: [
                Field("w", "Reviewer", required: true, help: "Education service center or approved provider"),
                Field("o", "Result", .longText, required: true),
             ],
             submit: "Record",
             steps: { v in
                 guard let reviewer = answer(v, "w"), let outcome = answer(v, "o") else { return nil }
                 return [Step(.complete_material_review, .object(["p_id": .string(r.id), "p_reviewer": .string(reviewer), "p_outcome": .string(outcome)]))]
             },
             done: { _ in "Recorded." })
    }

    public static func petitionForm(_ s: Reviews) -> Form {
        Form("Record a petition",
             intro: "At 25 percent or more the board must review, unless the petition is from fewer than half and a majority of the board denies it.",
             fields: [
                Field("c", "Campus", .choice(s.campuses), required: true),
                Field("s", "Subject", required: true),
                Field("g", "Grade", required: true),
                Field("p", "Share of the campus's students whose parents signed (%)", required: true, help: "A number, such as 30 or 27.5."),
                Field("d", "A majority of the board denied it", .choice(noYes), required: true, value: "no"),
                Field("m", "Board meeting", .date),
             ],
             submit: "Record",
             steps: { v in
                 guard let campus = answer(v, "c"), let subject = answer(v, "s"), let grade = answer(v, "g"),
                       let percent = amount(answer(v, "p")), percent >= 0 else { return nil }
                 return [Step(.record_review_petition, .object([
                     "p_campus_key": .string(campus), "p_subject": .string(subject), "p_grade": .string(grade), "p_percent": .number(percent),
                     "p_board_denied": .bool(answer(v, "d") == "yes"), "p_board_meeting": opt(v, "m"),
                 ]))]
             },
             done: { reply in
                 reply["required"]?.bool == true ? "Recorded. The review is required (TEC 26.0061(c))." : "Recorded."
             })
    }

    // MARK: - Class tools (LTI 1.3)

    public struct PendingScore: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var student: String
        public var link: String
        public var given: Double?
        public var maximum: Double?
        public var points: Double?
        public var comment: String?
        public var receivedAt: String?
        /// Why it is taken on its own and never with the rest: above the points, not final, or in place of a grade.
        public var look: String? = nil

        /// "9 of 10", or "".
        public var scoreWords: String {
            guard let given, let maximum else { return "" }
            return "\(LearningScreens.figure(given)) of \(LearningScreens.figure(maximum))"
        }

        /// "18 of 20 in the gradebook", or "" when the tool gives no score or the link has no gradebook column.
        public var gradebookWords: String {
            guard let given, let maximum, maximum > 0, let points, points > 0 else { return "" }
            let n = (given / maximum * points * 100).rounded() / 100
            return "\(LearningScreens.figure(n)) of \(LearningScreens.figure(points)) in the gradebook"
        }
    }

    public struct ToolLink: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var tool: String
        public var points: Double?
        public var hasColumn: Bool
        public var students: Bool
        public var pending: [PendingScore]
        /// Why it can't be opened now, for its teacher.
        public var why: String? = nil

        /// "20 points · students can open it" or "No scores · teachers only".
        public var detailWords: String {
            let column = hasColumn ? "\(points.map { LearningScreens.figure($0) } ?? "") points" : "No scores"
            return "\(tool) · \(column) · \(students ? "students can open it" : "teachers only")"
        }
    }

    public struct ToolChoice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var scores: Bool
        /// A teacher can pick one item inside it.
        public var picks = false
    }

    /// Something a teacher picked inside a tool, waiting to be put in the class.
    public struct ToolPick: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var tool: String
        public var about: String?
        public var points: Double?

        public var detailWords: String { [tool, about ?? "", points.map { "\(LearningScreens.figure($0)) points" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
    }

    public struct ClassTools: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var links: [ToolLink]
        public var available: [ToolChoice]
        /// Why no tool opens at all, when the connection is off.
        public var off: String?
        public var picks: [ToolPick]
        public var units: [Option]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            links = (json["links"]?.array ?? []).compactMap { l in
                guard let id = LearningScreens.id(l["id"]) else { return nil }
                let title = LearningScreens.text(l["title"]) ?? "Tool"
                let points = LearningScreens.number(l["points"])
                return ToolLink(id: id, title: title, tool: LearningScreens.plain(LearningScreens.text(l["tool"])), points: points,
                                hasColumn: LearningScreens.id(l["assignment"]) != nil, students: LearningScreens.flag(l["students"]),
                                pending: (l["pending"]?.array ?? []).compactMap { p in
                                    guard let pid = LearningScreens.id(p["id"]) else { return nil }
                                    return PendingScore(id: pid, student: LearningScreens.text(p["student"]) ?? "Student", link: title,
                                                        given: LearningScreens.number(p["given"]), maximum: LearningScreens.number(p["maximum"]),
                                                        points: points, comment: LearningScreens.text(p["comment"]),
                                                        receivedAt: LearningScreens.text(p["received_at"]), look: LearningScreens.text(p["look"]))
                                },
                                why: LearningScreens.text(l["why"]))
            }
            available = (json["available"]?.array ?? []).compactMap { a in
                guard let id = LearningScreens.id(a["id"]) else { return nil }
                return ToolChoice(id: id, name: LearningScreens.plain(LearningScreens.text(a["name"]) ?? "Tool"), scores: LearningScreens.flag(a["scores"]), picks: LearningScreens.flag(a["picks"]))
            }
            off = LearningScreens.text(json["off"])
            picks = (json["picks"]?.array ?? []).compactMap { p in
                guard let id = LearningScreens.id(p["id"]) else { return nil }
                return ToolPick(id: id, title: LearningScreens.text(p["title"]) ?? "Item", tool: LearningScreens.plain(LearningScreens.text(p["tool"])),
                                about: LearningScreens.text(p["about"]), points: LearningScreens.number(p["points"]))
            }
            units = (json["units"]?.array ?? []).compactMap { u in
                LearningScreens.id(u["id"]).map { Option($0, LearningScreens.text(u["title"]) ?? "Unit") }
            }
        }

        public var pending: [PendingScore] { links.flatMap(\.pending) }
        /// The tools that let a teacher pick an item inside them.
        public var pickers: [ToolChoice] { available.filter(\.picks) }

        public var purpose: String {
            "Learning tools that open from your class with LTI 1.3. Tools get a private id for each person, not names, unless the district set them up otherwise. Scores a tool sends wait for you."
        }
    }

    public static func scoresForm(_ t: ClassTools, accept: Bool) -> Form {
        let ids = t.pending.map { JSONValue.string($0.id) }
        return Form(accept ? "Accept all scores" : "Dismiss all scores",
                    intro: accept ? "Each score goes into the gradebook column for its tool." : "Dismissed scores never enter the gradebook.",
                    submit: accept ? "Accept all" : "Dismiss all",
                    confirm: accept ? "Put \(LearningScreens.count(ids.count, "score", "scores")) in the gradebook?" : "Dismiss \(LearningScreens.count(ids.count, "score", "scores"))?",
                    steps: one(.decide_lti_scores, ["p_ids": .array(ids), "p_accept": .bool(accept)]),
                    done: { reply in
                        if accept, let n = reply["count"]?.number {
                            let left = reply["left"]?.number ?? 0
                            return "\(LearningScreens.count(Int(n), "score", "scores")) in the gradebook." + (left > 0 ? " \(Int(left)) left for you to look at." : "")
                        }
                        return accept ? "Accepted." : "Dismissed."
                    })
    }

    /// One score that has something to look at first, taken on its own.
    public static func scoreForm(_ p: PendingScore) -> Form {
        Form("Accept this score", intro: p.look ?? "", submit: "Accept", confirm: "Put \(p.gradebookWords.isEmpty ? p.scoreWords : p.gradebookWords) for \(p.student)?",
             steps: one(.decide_lti_scores, ["p_ids": .array([.string(p.id)]), "p_accept": .bool(true)]), done: { _ in "In the gradebook." })
    }

    /// Where something picked inside a tool goes (place_lti_pick): the class page, or the gradebook as an assignment.
    public static func placePickForm(_ p: ToolPick, units: [Option]) -> Form {
        Form("Put it in the class", intro: p.detailWords,
             fields: [
                Field("as", "Where it goes", .choice([Option("page", "On the class page"), Option("work", "As an assignment")]), required: true, value: p.points == nil ? "page" : "work"),
                Field("n", "Title", required: true, value: p.title),
                Field("u", "Unit", .choice(units), help: "Leave it empty for no unit."),
                Field("p", "Points, for an assignment", .number, value: p.points.map { LearningScreens.figure($0) }),
                Field("d", "Due, for an assignment", .date),
                Field("post", "Students see it", .choice([Option("no", "Not yet"), Option("yes", "Now")]), required: true, value: "no"),
             ],
             submit: "Put it in the class",
             steps: { v in
                 guard let how = answer(v, "as"), let title = answer(v, "n") else { return nil }
                 var points: JSONValue = .null
                 if how == "work", let typed = answer(v, "p") {
                     guard let n = amount(typed), n > 0 else { return nil }
                     points = .number(n)
                 }
                 return [Step(.place_lti_pick, .object(["p_id": .string(p.id), "p_as": .string(how), "p_title": .string(title), "p_unit": opt(v, "u"), "p_points": points,
                                                        "p_due_date": how == "work" ? opt(v, "d") : .null, "p_publish": .bool(answer(v, "post") == "yes")]))]
             },
             done: { _ in "It is in the class." })
    }

    public static func dropPickForm(_ p: ToolPick) -> Form {
        Form("Leave out \(p.title)", submit: "Leave it out", confirm: "Leave it out? You can pick it again in the tool.",
             steps: one(.place_lti_pick, ["p_id": .string(p.id), "p_as": .string("drop")]), done: { _ in "Left out." })
    }

    public static func addToolForm(_ t: ClassTools, classID: String) -> Form {
        Form("Add a tool to the class",
             fields: [
                Field("t", "Tool", .choice(t.available.map { Option($0.id, $0.name + ($0.scores ? "" : " (no scores)")) }), required: true,
                      value: t.available.count == 1 ? t.available[0].id : nil),
                Field("n", "Title in the class", required: true),
                Field("p", "Points", .number, help: "Leave blank for no gradebook column."),
                Field("d", "Due", .date),
             ],
             submit: "Add",
             steps: { v in
                 guard let tool = answer(v, "t"), let title = answer(v, "n") else { return nil }
                 var points: JSONValue = .null
                 if let typed = answer(v, "p") {
                     guard let n = amount(typed), n > 0 else { return nil }
                     points = .number(n)
                 }
                 var due = JSONValue.null
                 if let day = answer(v, "d") { due = .string("\(day)T16:00:00") }
                 return [Step(.add_lti_link, .object(["p_class": .string(classID), "p_tool": .string(tool), "p_title": .string(title),
                                                      "p_points": points, "p_due": due]))]
             },
             done: { _ in "Added." })
    }

    public static func removeToolForm(_ l: ToolLink) -> Form {
        Form("Remove \(l.title)", submit: "Remove", confirm: "Remove \(l.title) from the class? Scores already in the gradebook stay.",
             steps: one(.remove_lti_link, ["p_id": .string(l.id)]), done: { _ in "Removed." })
    }

    /// The tool's own sign-in address with the launch's values (lti_begin_launch), as the website opens it (Outside.place).
    public static func launchAddress(_ reply: JSONValue) -> URL? { Outside.place(reply)?.url }

    // MARK: - Rosters (OneRoster 1.2 CSV)

    /// The OneRoster files the import reads; other files are ignored.
    public static let rosterFiles = ["orgs.csv", "academicSessions.csv", "courses.csv", "classes.csv", "users.csv", "enrollments.csv"]

    public static func isRosterFile(_ name: String) -> Bool { rosterFiles.contains(name) }

    /// oneroster_import's arguments: each file's rows by its name, and whether this is only a preview.
    public static func rosterArgs(_ files: [String: [[String: String]]], preview: Bool) -> JSONValue {
        var out: [String: JSONValue] = [:]
        for (name, rows) in files where isRosterFile(name) {
            out[name] = .array(rows.map { row in JSONValue.object(row.mapValues { JSONValue.string($0) }) })
        }
        return .object(["p_files": .object(out), "p_dry_run": .bool(preview)])
    }

    /// "orgs.csv: 3 rows · users.csv: 40 rows", in the order the import reads them.
    public static func rosterFilesWords(_ files: [String: [[String: String]]]) -> String {
        rosterFiles.compactMap { name in files[name].map { "\(name): \(count($0.count, "row", "rows"))" } }.joined(separator: " · ")
    }

    public struct RosterReport: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var preview: Bool
        public var loaded: [(String, String)]
        public var problems: [(file: String, row: String, problem: String)]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            preview = LearningScreens.flag(json["dry_run"])
            loaded = (json["loaded"]?.object ?? [:]).sorted { $0.key < $1.key }.map { ($0.key.replacingOccurrences(of: "_", with: " "), $0.value.text ?? "") }
            problems = (json["problems"]?.array ?? []).map { p in
                (file: LearningScreens.text(p["file"]) ?? "", row: LearningScreens.text(p["id"]) ?? "", problem: LearningScreens.text(p["problem"]) ?? "")
            }
        }

        public var title: String { preview ? "Preview: nothing has changed yet" : "Loaded" }

        /// "campuses matched: 3 · classes: 12".
        public var loadedWords: String { loaded.map { "\($0.0): \($0.1)" }.joined(separator: " · ") }

        public static func == (a: RosterReport, b: RosterReport) -> Bool {
            a.allowed == b.allowed && a.reason == b.reason && a.preview == b.preview && a.loadedWords == b.loadedWords
                && a.problems.map { "\($0.file)|\($0.row)|\($0.problem)" } == b.problems.map { "\($0.file)|\($0.row)|\($0.problem)" }
        }
    }

    // MARK: - Connections

    public struct Connection: Sendable, Equatable, Identifiable, Hashable {
        public var id: String { kind }
        public var kind: String
        public var name: String
        public var what: String
        public var open: Bool
        public var reasons: [String]
        /// This person is signed in there, so they can disconnect it.
        public var signedIn: Bool = false

        public var statusWords: String { open ? "Open" : (["Not available"] + reasons).joined(separator: ". ") }
    }

    /// The website's names and words for each connection, in its order.
    public static let connectionKinds: [(kind: String, name: String, what: String)] = [
        ("microsoft_files", "Microsoft 365 files", "Teachers attach OneDrive and SharePoint files to materials and assignments, and can make a copy of a Word, Excel or PowerPoint file for each student."),
        ("google_files", "Google Drive files", "Teachers attach Drive files, and can make a copy of a Doc, Sheet or Slides file for each student."),
        ("canva", "Canva", "Teachers create a Canva design from a library material. Each teacher signs in to Canva once."),
        ("live_class", "Live class by video", "Teachers put a Zoom, Google Meet or Teams meeting on a class. Students see Join only near the time. Nothing is sent to those companies."),
        ("class_video", "Videos on a class page", "A YouTube or Vimeo video plays inside a class page once someone presses Play."),
        ("lti", "LTI 1.3 tools", "Outside learning tools open from a class, with scores held for the teacher to accept (LTI 1.3, AGS, NRPS)."),
        ("claude_mcp", "Claude connector (MCP)", "Teachers use Claude with the TEKS and the library. It reads curriculum and saves drafts. No student information."),
    ]

    public struct Connections: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var connections: [Connection]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            let cs = json["connections"]
            connections = LearningScreens.connectionKinds.map { k in
                let c = cs?[k.kind]
                return Connection(kind: k.kind, name: k.name, what: k.what, open: LearningScreens.flag(c?["open"]),
                                  reasons: LearningScreens.list(c?["reasons"]), signedIn: LearningScreens.flag(c?["signed_in"]))
            }
        }

        public var claudeOpen: Bool { connections.first { $0.kind == "claude_mcp" }?.open ?? false }
    }

    /// Ends this person's own sign-in to one service. Nothing they made there changes.
    public static func disconnectForm(_ c: Connection) -> Form {
        Form("Disconnect", intro: "K12 Stack forgets your sign-in there. What you made stays where it is.", submit: "Disconnect",
             confirm: "Disconnect \(c.name)?", steps: one(.disconnect_provider, ["p_provider": .string(c.kind)]), done: { _ in "Disconnected." })
    }

    /// The Claude connector's address on the district's own server, as the website gives it: its functions' "mcp".
    public static func mcpAddress(_ server: URL) -> String {
        var base = server.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        return base + "/functions/v1/mcp"
    }

    public static let claudeSteps = [
        "In Claude, open Settings, then Connectors, and add a custom connector.",
        "Use the address below.",
        "Sign in with your district account when asked, and allow access.",
    ]

    public static let claudeNote = "Claude can read the TEKS for your courses, search the library, see your classes as counts, and save drafts to your library or gradebook. Drafts stay private until you review them. It never sees student names, and nothing it does is published, graded or sent. Every call is logged."

    // MARK: - TEKS

    public struct Standard: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var framework: String
        public var code: String
        public var statement: String
        public var subject: String?
        public var grade: String?
        public var tac: String
        public var staar: String?
        public var courseTitle: String?
        public var sourceURL: String?
        public var active: Bool

        public init(id: String, framework: String = "TEKS", code: String, statement: String, subject: String? = nil, grade: String? = nil,
                    tac: String = "", staar: String? = nil, courseTitle: String? = nil, sourceURL: String? = nil, active: Bool = true) {
            self.id = id
            self.framework = framework
            self.code = code
            self.statement = statement
            self.subject = subject
            self.grade = grade
            self.tac = tac
            self.staar = staar
            self.courseTitle = courseTitle
            self.sourceURL = sourceURL
            self.active = active
        }

        init?(json: JSONValue) {
            guard let code = LearningScreens.text(json["code"]) else { return nil }
            let tac = ["tac_section", "knowledge_skill", "student_expectation", "breakout"].compactMap { LearningScreens.text(json[$0]) }.joined()
            self.init(id: LearningScreens.id(json["id"]) ?? code, framework: LearningScreens.text(json["framework"]) ?? "TEKS", code: code,
                      statement: LearningScreens.text(json["statement"]) ?? "", subject: LearningScreens.text(json["subject"]),
                      grade: LearningScreens.text(json["grade"]), tac: tac, staar: LearningScreens.text(json["staar_designation"]),
                      courseTitle: LearningScreens.text(json["course_title"]), sourceURL: LearningScreens.text(json["source_url"]),
                      active: json["active"]?.bool ?? true)
        }

        /// "Readiness", "Supporting" or nil.
        public var staarWords: String? {
            guard let staar else { return nil }
            return staar == "readiness" ? "STAAR readiness" : "STAAR supporting"
        }

        /// "Math, Grade 3" or "Mathematics, Grade 3".
        public var courseWords: String {
            courseTitle ?? [subject ?? "", grade.map { "Grade \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        }

        /// "19 TAC 111.5(b)(3)(A) · Mathematics, Grade 3 · STAAR readiness".
        public var detailWords: String {
            var parts: [String] = []
            if framework != "TEKS" { parts.append(framework) }
            if !tac.isEmpty { parts.append("19 TAC \(tac)") }
            if !courseWords.isEmpty { parts.append(courseWords) }
            if let staarWords { parts.append(staarWords) }
            return parts.joined(separator: " · ")
        }

        /// The New assignment picker's words: "DM3.1 · Demo: adds and subtracts within 1,000".
        public var pickerWords: String {
            let short = statement.count > 80 ? String(statement.prefix(80)) + "…" : statement
            return [code, staar ?? "", short].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// Only an https source opens from the phone.
        public var source: URL? {
            guard let sourceURL, let u = URL(string: sourceURL), u.scheme?.lowercased() == "https" else { return nil }
            return u
        }

        public func matches(_ search: String) -> Bool {
            let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !q.isEmpty else { return true }
            return [code, statement, courseWords, tac].contains { $0.lowercased().contains(q) }
        }
    }

    public struct Teks: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var standards: [Standard]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            standards = (json["standards"]?.array ?? []).compactMap { Standard(json: $0) }
        }

        public var purpose: String {
            "The standards teachers align work to. The Texas Essential Knowledge and Skills are adopted in 19 TAC (for example Chapter 111, Mathematics): each course is a section with knowledge and skills statements and lettered student expectations."
        }

        public var emptyWords: String {
            "No standards loaded yet. Curriculum and Instruction loads the TEKS from TEA's published files."
        }
    }

    // MARK: - Courses

    public struct Course: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var code: String
        public var title: String
        public var subject: String?
        public var grades: [String]
        public var credit: Double?
        public var active: Bool

        /// "Mathematics · grades 3 · 1 credit".
        public var detailWords: String {
            var parts: [String] = []
            if let subject { parts.append(subject) }
            if !grades.isEmpty { parts.append("\(grades.count == 1 ? "grade" : "grades") \(grades.joined(separator: ", "))") }
            if let credit { parts.append("\(LearningScreens.figure(credit)) credit") }
            if !active { parts.append("not offered") }
            return parts.joined(separator: " · ")
        }

        public func matches(_ search: String) -> Bool {
            let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !q.isEmpty else { return true }
            return [code, title, subject ?? ""].contains { $0.lowercased().contains(q) }
        }
    }

    public struct Courses: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var courses: [Course]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            courses = (json["courses"]?.array ?? []).compactMap { c in
                guard let id = LearningScreens.id(c["id"]), let code = LearningScreens.text(c["code"]) else { return nil }
                return Course(id: id, code: code, title: LearningScreens.text(c["title"]) ?? code, subject: LearningScreens.text(c["subject"]),
                              grades: LearningScreens.list(c["grade_levels"]), credit: LearningScreens.number(c["credit"]),
                              active: c["active"]?.bool ?? true)
            }
        }

        public var purpose: String { "The district's course catalog. Classes at each campus are sections of these courses." }
    }
}
