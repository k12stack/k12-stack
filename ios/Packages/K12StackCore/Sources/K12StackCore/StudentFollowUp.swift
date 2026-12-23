import Foundation

// Attendance follow-up (0366) and discipline limits (0367) on the phone: the website's app/attendance-follow-up.js,
// app/discipline-limits.js and app/student-limits.js. Each screen reads the website's own server function, and every
// change goes through the function the website calls. The server works out who reached a count, who may receive a letter,
// what a limit refuses and who answers. K12 Stack never files anything with a court. This file only reads the server's
// answers and builds the arguments.

private typealias SR = StudentRecordsScreens

extension StudentRecordsScreens {
    /// Said beside anything the law decides that nobody has confirmed.
    public static let unverified = "UNVERIFIED — LEGAL REVIEW REQUIRED"

    // MARK: - The district's counts and limits

    public struct Limit: Sendable, Equatable, Identifiable {
        public var id: String
        public var words: String
        public var source: String
        public var basis: String
        public var readOn: String?
        public var counsel: String?
        public var effect: String?
        public var office: String?
        public var inForce: Bool
        public var mine: Bool
        public var comingOut: Bool

        init?(json: JSONValue) {
            guard let id = SR.id(json["id"]) else { return nil }
            self.id = id
            words = SR.text(json["words"]) ?? ""
            source = SR.text(json["source"]) ?? ""
            basis = SR.text(json["basis"]) ?? ""
            readOn = SR.text(json["read_on"])
            counsel = SR.text(json["counsel"])
            effect = SR.text(json["effect"])
            office = SR.text(json["office"])
            inForce = SR.text(json["status"]) == "Confirmed"
            mine = SR.flag(json["mine"])
            comingOut = SR.flag(json["coming_out"])
        }

        public var statusWords: String {
            if !inForce { return "Not in force. \(StudentRecordsScreens.unverified)" }
            return comingOut ? "In force. Someone asked to take it out" : "In force"
        }

        public var moreWords: String {
            var out: [String] = []
            if effect == "refuse" { out.append("Past it: refused") }
            if effect == "office" { out.append("Past it: \(office == "Principal" ? "the principal" : "Student Services") decides") }
            out.append("\(basis), read \(SR.day(readOn))")
            if let counsel { out.append("Counsel: \(counsel)") }
            return out.joined(separator: " · ")
        }
    }

    /// Someone other than whoever entered it confirms a limit. One from the law needs counsel's answer.
    public static func confirmLimitForm(_ l: Limit) -> Form {
        let law = l.source == "Law"
        let fields: [Field] = law ? [Field("c", "Who in counsel confirmed it, when, and where the answer is kept", .longText, required: true)] : []
        return Form("Confirm this limit", intro: "\(l.words). Read it yourself first: \(l.basis). Once confirmed, K12 Stack follows it.", fields: fields, submit: "Confirm",
                    steps: { v in [Step(.decide_student_limit, .object(["p_id": str(l.id), "p_decision": str("Confirmed"), "p_counsel": opt(v, "c")]))] },
                    done: { reply in text(reply["note"]) ?? "In force." })
    }

    public static func retireLimitForm(_ l: Limit) -> Form {
        Form("Take this limit out", intro: "\(l.words).", submit: "Take it out",
             confirm: l.inForce ? "Two people take out a limit that is in force. It stays until the second one agrees." : nil,
             steps: one(.decide_student_limit, ["p_id": str(l.id), "p_decision": str("Retired"), "p_counsel": .null]),
             done: { reply in text(reply["note"]) ?? "Taken out." })
    }

    static let dayKinds: Field.Kind = .choice([Option("school", "School days"), Option("calendar", "Calendar days")])
    static let effects: Field.Kind = .choice([Option("refuse", "It is refused"), Option("office", "An office decides")])
    static let offices: Field.Kind = .choice([Option("Student Services"), Option("Principal")])

    /// Where every limit was read.
    static func sourceFields(today: String) -> [Field] {
        [Field("source", "It comes from", .choice([Option("District policy"), Option("Law")]), required: true, value: "District policy"),
         Field("basis", "Where it is written", required: true, help: "The section, or the policy and the day it was adopted."),
         Field("read_on", "The day you read it", .date, required: true, value: today),
         Field("url", "Official page, for the law", help: "Such as https://statutes.capitol.texas.gov/...")]
    }

    /// save_student_limit's one argument. Two pickers give the actions, since the phone's form picks one at a time.
    static func limitStep(_ area: String, _ kind: String, _ v: [String: String]) -> [Step] {
        var p: [String: JSONValue] = ["area": str(area), "kind": str(kind)]
        for name in ["label", "source", "basis", "read_on", "url", "absences", "within_days", "step", "days", "per", "effect", "office", "due_days", "day_kind", "due_from"] {
            if let a = answer(v, name) { p[name] = str(a) }
        }
        if answer(v, "due_days") == nil { p["day_kind"] = nil }
        let actions = ["a1", "a2"].compactMap { answer(v, $0) }
        let grades = (answer(v, "grades") ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        p["actions"] = .array(actions.map { JSONValue.string($0) })
        p["behaviors"] = .array(["b1"].compactMap { answer(v, $0) }.map { JSONValue.string($0) })
        p["grades"] = .array(grades.map { JSONValue.string($0) })
        p["repeats"] = .bool(answer(v, "repeats") == "Yes")
        return [Step(.save_student_limit, .object(["p": .object(p)]))]
    }

    static func limitForm(_ title: String, _ area: String, _ kind: String, _ fields: [Field], today: String) -> Form {
        Form(title, intro: "Enter what you read at its source. It counts nothing until someone else confirms it.", fields: fields + sourceFields(today: today), submit: "Add",
             steps: { v in limitStep(area, kind, v) }, done: { reply in text(reply["note"]) ?? "Added." })
    }

    public static func attendanceLimitForms(today: String) -> [Form] {
        let steps: [Option] = [Option("Notice", "Notice to the parent"), Option("Call"), Option("Meeting"), Option("Prevention plan"), Option("Referral review")]
        let mark: [Field] = [Field("absences", "Unexcused absences", .number, required: true),
                             Field("within_days", "In how many calendar days", .number, help: "Blank counts the whole school year."),
                             Field("step", "The step it asks for", .choice(steps), required: true),
                             Field("due_days", "Within how many days", .number, help: "Blank if none is given."), Field("day_kind", "Counted in", dayKinds)]
        return [limitForm("Add a number of absences", "attendance", "mark", mark, today: today),
                limitForm("Add a paper the referral file must hold", "attendance", "paper", [Field("label", "What must exist", required: true)], today: today)]
    }

    public static func disciplineLimitForms(_ d: LimitsScreen, today: String) -> [Form] {
        let name = Field("label", "Short name", required: true)
        let which: [Field] = [Field("a1", "Action", .choice(d.actions), help: "Leave blank for every removal."), Field("a2", "Another action", .choice(d.actions))]
        let someGrades = Field("grades", "Grades, with commas", help: "Leave blank for every grade.")
        let past: [Field] = [Field("effect", "Past it", effects, required: true), Field("office", "If an office decides, which", offices)]
        let per: Field.Kind = .choice([Option("incident", "One incident"), Option("year", "The school year")])
        let from: Field.Kind = .choice([Option("decided", "The decision"), Option("first day", "The first day"), Option("last day", "The last day")])
        let about: Field.Kind = .choice([Option("Conference"), Option("Notice to the parent"), Option("Review"), Option("Other")])
        var longest: [Field] = [name, Field("days", "Days at most", .number, required: true), Field("per", "Counted over", per, required: true)]
        longest += past
        longest.append(someGrades)
        longest += which
        var grades: [Field] = [name, Field("grades", "Grades, with commas", required: true)]
        grades += past
        grades += which
        grades.append(Field("b1", "A behavior this does not limit", .choice(d.behaviors)))
        var paper: [Field] = [Field("label", "What must exist first", required: true), someGrades]
        paper += which
        var due: [Field] = [Field("label", "What is due", required: true), Field("step", "It is a", about, required: true), Field("due_days", "Days", .number, required: true),
                            Field("day_kind", "Counted in", dayKinds, required: true, value: "school"), Field("due_from", "Counted from", from, required: true),
                            Field("repeats", "Comes back while the removal lasts", noYes, required: true, value: "No"), someGrades]
        due += which
        return [limitForm("Add the longest a removal may be", "discipline", "longest", longest, today: today),
                limitForm("Add grades where an action is limited", "discipline", "grades", grades, today: today),
                limitForm("Add what must exist before an action", "discipline", "paper", paper, today: today),
                limitForm("Add a reminder with a date", "discipline", "due", due, today: today)]
    }

    // MARK: - Attendance follow-up

    /// A count a student reached, and whether the step it asks for was done.
    public struct Reached: Sendable, Equatable, Identifiable {
        public var words: String
        public var step: String
        public var on: String?
        public var due: String?
        public var answeredOn: String?
        public var id: String { words + (on ?? "") }

        init(json: JSONValue) {
            words = SR.text(json["words"]) ?? ""
            step = SR.text(json["step"]) ?? ""
            on = SR.text(json["on"]) ?? SR.text(json["reached_on"])
            due = SR.text(json["due"])
            answeredOn = SR.text(json["answered_on"])
        }

        public var line: String {
            let reached = "Reached \(SR.day(on))"
            if let answeredOn { return "\(reached), done \(SR.day(answeredOn))" }
            if let due { return "\(reached), due \(SR.day(due))" }
            return "\(reached), not done yet"
        }
    }

    public struct DoneStep: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var on: String?
        public var by: String?
        public var note: String?

        init(json: JSONValue, at index: Int) {
            id = SR.id(json["id"]) ?? "\(index)"
            kind = SR.text(json["kind"]) ?? ""
            on = SR.text(json["on"])
            by = SR.text(json["by"])
            note = SR.text(json["note"])
        }

        public var line: String { [SR.day(on), by].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
    }

    static func doneSteps(_ json: JSONValue?) -> [DoneStep] { rows(json).enumerated().map { DoneStep(json: $1, at: $0) } }

    public struct FollowUpStudent: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var grade: String?
        public var unexcused: Int
        public var reached: [Reached]
        public var done: [DoneStep]
        public var next: String?
        public var nextOn: String?
        public var late: Bool

        public var nextWords: String {
            guard let next else { return "Nothing set next" }
            let by = nextOn.map { ", by \(SR.day($0))" } ?? ""
            return "Next: \(next)\(by)\(late ? " (past due)" : "")"
        }

        public var line: String {
            let last = done.first.map { "last step: \($0.kind), \(SR.day($0.on))" } ?? "nothing done yet"
            return [grade.map { "Grade \($0)" }, SR.count(unexcused, "unexcused absence", "unexcused absences"), last].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// A letter or a referral file, as a row on a list.
    public struct FollowUpPaper: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var student: String?
        public var to: String?
        public var status: String
        public var by: String?
        /// "Mail, Dec 17, 2026", once a letter has gone out.
        public var went: String?
        public var line: String { [status, went, student, to.map { "to \($0)" }, by.map { "by \($0)" }].compactMap { $0 }.joined(separator: " · ") }

        init?(json: JSONValue, title fallback: String) {
            guard let id = SR.id(json["id"]) else { return nil }
            self.id = id
            title = SR.text(json["title"]) ?? fallback
            student = SR.text(json["student"])
            to = SR.text(json["to"])
            status = SR.text(json["status"]) ?? ""
            by = SR.text(json["by"])
            went = SR.text(json["delivered_on"]).map { "\(SR.text(json["how"]) ?? "Out"), \(SR.day($0))" }
        }
    }

    static func papers(_ json: JSONValue?, _ title: String) -> [FollowUpPaper] { rows(json).compactMap { FollowUpPaper(json: $0, title: title) } }

    /// One of the letters the district wrote.
    public struct LetterTemplate: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var language: String
        public var title: String
        public var body: String
        public var basis: String?
        public var counsel: String?

        init?(json: JSONValue) {
            guard let id = SR.id(json["id"]) else { return nil }
            self.id = id
            name = SR.text(json["name"]) ?? ""
            language = SR.text(json["language"]) ?? "en"
            title = SR.text(json["title"]) ?? ""
            body = SR.text(json["body"]) ?? ""
            basis = SR.text(json["basis"])
            counsel = SR.text(json["counsel"])
        }
    }

    public struct FollowUpScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canRules: Bool
        public var emailOn: Bool
        public var inForce: Int
        public var list: [FollowUpStudent]
        public var letters: [FollowUpPaper]
        public var packets: [FollowUpPaper]
        public var limits: [Limit]
        public var templates: [LetterTemplate]
        public var students: [Option]

        public init(json: JSONValue) {
            allowed = SR.flag(json["allowed"])
            canRules = SR.flag(json["can_rules"])
            emailOn = SR.flag(json["email_on"])
            inForce = SR.int(json["in_force"])
            list = SR.rows(json["list"]).compactMap { s in
                guard let id = SR.id(s["student"]) else { return nil }
                return FollowUpStudent(id: id, name: SR.text(s["name"]) ?? "", grade: SR.text(s["grade"]), unexcused: SR.int(s["unexcused"]),
                                       reached: SR.rows(s["reached"]).map { Reached(json: $0) }, done: SR.doneSteps(s["done"]),
                                       next: SR.text(s["next"]), nextOn: SR.text(s["next_on"]), late: SR.flag(s["late"]))
            }
            letters = SR.papers(json["letters"], "Letter")
            packets = SR.papers(json["packets"], "Referral file")
            limits = SR.rows(json["limits"]).compactMap { Limit(json: $0) }
            templates = SR.rows(json["templates"]).compactMap { LetterTemplate(json: $0) }
            students = SR.picks(json["students"])
        }

        public var nextWords: String {
            if inForce == 0 { return "No count is in force, so nobody is listed by a count yet. The counts in Tex. Educ. Code ch. 25: \(StudentRecordsScreens.unverified)." }
            let late = list.filter(\.late).count
            if late > 0 { return "\(SR.count(late, "student has", "students have")) a step past due." }
            if list.isEmpty { return "Nobody has reached a count, and no follow-up is open." }
            return "\(SR.count(list.count, "student needs", "students need")) follow-up. Nothing is past due."
        }
    }

    public struct LetterAdult: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var relationship: String
        public var confidential: Bool
    }

    public struct FollowUpDetail: Sendable, Equatable {
        public var allowed: Bool
        public var id: String
        public var name: String
        public var grade: String?
        public var campus: String?
        public var open: Bool
        public var absences: [String]
        public var reached: [Reached]
        public var steps: [DoneStep]
        public var letters: [FollowUpPaper]
        public var packets: [FollowUpPaper]
        public var adults: [LetterAdult]
        public var templates: [Option]
        public var noAdults: String?

        public init(json: JSONValue) {
            allowed = SR.flag(json["allowed"])
            id = SR.id(json["student"]) ?? ""
            name = SR.text(json["name"]) ?? ""
            grade = SR.text(json["grade"])
            campus = SR.text(json["campus"])
            open = SR.flag(json["open"])
            absences = SR.rows(json["absences"]).compactMap { SR.text($0) }
            reached = SR.rows(json["reached"]).map { Reached(json: $0) }
            steps = SR.doneSteps(json["steps"])
            letters = SR.papers(json["letters"], "Letter")
            packets = SR.papers(json["packets"], "Referral file")
            adults = SR.rows(json["adults"]).compactMap { a in
                guard let id = SR.id(a["id"]) else { return nil }
                return LetterAdult(id: id, name: SR.text(a["name"]) ?? "", relationship: SR.text(a["relationship"]) ?? "", confidential: SR.flag(a["confidential"]))
            }
            templates = SR.rows(json["templates"]).compactMap { t in
                guard let id = SR.id(t["id"]) else { return nil }
                return Option(id, "\(SR.text(t["name"]) ?? "Letter"), \(SR.text(t["language"]) ?? "en")")
            }
            noAdults = SR.text(json["no_adults"])
        }

        public var line: String { [grade.map { "Grade \($0)" }, campus, "this opening was logged"].compactMap { $0 }.joined(separator: " · ") }
        public var absenceWords: String { absences.isEmpty ? "None this school year." : absences.map { SR.day($0) }.joined(separator: "; ") }
    }

    public static func stepForm(_ s: FollowUpDetail, today: String) -> Form {
        let kinds: [Option] = [Option("Call"), Option("Meeting"), Option("Prevention plan"), Option("Notice"), Option("Referral review"), Option("Other")]
        return Form("Record a step", intro: "For \(s.name).",
                    fields: [Field("kind", "What was done", .choice(kinds), required: true), Field("on", "When", .date, required: true, value: today),
                             Field("note", "What happened, or for a plan what was agreed", .longText, required: true, help: "Encrypted. Write only what the school needs."),
                             Field("next", "What is next"), Field("next_on", "By", .date)],
                    submit: "Record",
                    steps: { v in
                        [Step(.record_attendance_step, .object(["p_student": str(s.id), "p_kind": opt(v, "kind"), "p_on": opt(v, "on"), "p_note": opt(v, "note"),
                                                                "p_next_step": opt(v, "next"), "p_next_on": opt(v, "next_on")]))]
                    }, done: { _ in "Recorded." })
    }

    public static func letterForm(_ s: FollowUpDetail) -> Form {
        let who: [Option] = s.adults.map { a in Option(a.id, "\(a.name), \(a.relationship)\(a.confidential ? " (address confidential)" : "")") }
        return Form("Write a letter", intro: "Only adults who may receive this student's information are listed. Court orders are followed.",
                    fields: [Field("g", "To", .choice(who), required: true), Field("t", "Letter", .choice(s.templates), required: true)], submit: "Draft it",
                    steps: { v in [Step(.draft_attendance_letter, .object(["p_student": str(s.id), "p_guardian": opt(v, "g"), "p_template": opt(v, "t")]))] },
                    done: { reply in text(reply["note"]) ?? "Drafted." })
    }

    public static func fileForm(_ s: FollowUpDetail) -> Form {
        Form("Put together a referral file", intro: "It holds the absences, what was tried and the letters. Someone else reviews it. K12 Stack never files it.", submit: "Put it together",
             steps: one(.prepare_attendance_packet, ["p_student": str(s.id)]), done: { reply in text(reply["note"]) ?? "Put together." })
    }

    public static func closeFollowUpForm(_ s: FollowUpDetail) -> Form {
        let ends: [Option] = [Option("Attendance improved"), Option("Absences were excused"), Option("Left the district"), Option("Referred by the district"), Option("Other")]
        return Form("Close the follow-up", intro: "For \(s.name).", fields: [Field("o", "How it ended", .choice(ends), required: true)], submit: "Close it",
                    steps: { v in [Step(.close_attendance_follow_up, .object(["p_student": str(s.id), "p_outcome": opt(v, "o")]))] }, done: { _ in "Closed." })
    }

    /// Plain wording to start from. It cites nothing, and Student Services changes it to fit.
    static let starterLetter = "Dear {parent},\n\n{student}, grade {grade}, has been absent from {campus} {absences} days this school year with no note: {days}.\n\nPlease call the campus attendance office so we can help."

    public static func templateForm(_ t: LetterTemplate?) -> Form {
        let blanks = "Blanks: {parent}, {student}, {grade}, {campus}, {district}, {date}, {absences}, {days}."
        let kept: JSONValue = t.map { JSONValue.string($0.id) } ?? .null
        return Form(t == nil ? "Add a letter" : "Change a letter",
                    fields: [Field("name", "Name", required: true, value: t?.name), Field("language", "Language, such as en or es", required: true, value: t?.language ?? "en"),
                             Field("title", "Title on the letter", required: true, value: t?.title ?? "Attendance of {student}"),
                             Field("body", "Wording", .longText, required: true, help: blanks, value: t?.body ?? starterLetter), Field("basis", "Law or policy it rests on", value: t?.basis),
                             Field("counsel", "Who in counsel read it, and when", help: "Blank shows \(unverified) to whoever approves a letter.", value: t?.counsel)],
                    steps: { v in
                        let p: [String: JSONValue] = ["id": kept, "name": opt(v, "name"), "language": opt(v, "language"), "title": opt(v, "title"),
                                                      "body": opt(v, "body"), "basis": opt(v, "basis"), "counsel": opt(v, "counsel")]
                        return [Step(.save_attendance_template, .object(["p": .object(p)]))]
                    }, done: { reply in text(reply["note"]) ?? "Saved." })
    }

    // MARK: - One letter

    public struct Letter: Sendable, Equatable {
        public var allowed: Bool
        public var id: String
        public var title: String
        public var body: String
        public var status: String
        public var parent: String
        public var district: String?
        public var campus: String?
        public var address: String?
        public var addressNote: String?
        public var sentBack: String?
        public var draftedBy: String?
        public var approvedBy: String?
        public var deliveredOn: String?
        public var deliveredHow: String?
        public var isUnverified: Bool
        public var mayReceive: Bool
        public var mine: Bool
        public var canEdit: Bool
        public var canApprove: Bool
        public var emailOn: Bool
        public var emailed: Bool

        public init(json: JSONValue) {
            allowed = SR.flag(json["allowed"])
            id = SR.id(json["id"]) ?? ""
            title = SR.text(json["title"]) ?? "Letter"
            body = SR.text(json["body"]) ?? ""
            status = SR.text(json["status"]) ?? ""
            parent = SR.text(json["parent"]) ?? ""
            district = SR.text(json["district"])
            campus = SR.text(json["campus"])
            address = SR.text(json["address"])
            addressNote = SR.text(json["address_note"])
            sentBack = SR.text(json["sent_back"])
            draftedBy = SR.text(json["drafted_by"])
            approvedBy = SR.text(json["approved_by"])
            deliveredOn = SR.text(json["delivered_on"])
            deliveredHow = SR.text(json["delivered_how"])
            isUnverified = SR.flag(json["unverified"])
            mayReceive = SR.flag(json["may_receive"])
            mine = SR.flag(json["mine"])
            canEdit = SR.flag(json["can_edit"])
            canApprove = SR.flag(json["can_approve"])
            emailOn = SR.flag(json["email_on"])
            emailed = SR.text(json["emailed_at"]) != nil
        }

        /// Approved words, to an adult who may still receive them: the only letter that is printed or delivered.
        public var canGoOut: Bool { mayReceive && (status == "Approved" || status == "Delivered") }
        public var canDeliver: Bool { canGoOut && status == "Approved" }
        public var canEmail: Bool { canGoOut && emailOn && !emailed }
        public var canWithdraw: Bool { status == "Draft" || status == "Approved" }

        public var line: String {
            var out: [String] = [sentBack == nil ? status : "Sent back"]
            if let draftedBy { out.append("written by \(draftedBy)") }
            if let approvedBy { out.append("approved by \(approvedBy)") }
            if let deliveredOn { out.append("\(deliveredHow ?? "Delivered"), \(SR.day(deliveredOn))") }
            out.append("this opening was logged")
            return out.joined(separator: " · ")
        }

        /// What goes on the paper. A confidential address never reaches the phone, so it can't be printed.
        public var printed: String {
            let from = [district, campus].compactMap { $0 }.joined(separator: "\n")
            let to = [parent, address].compactMap { $0 }.joined(separator: "\n")
            return [from, to, title, body].filter { !$0.isEmpty }.joined(separator: "\n\n")
        }
    }

    static func decideLetter(_ l: Letter, _ decision: String, note: JSONValue = .null) -> [Step] {
        [Step(.decide_attendance_letter, .object(["p_id": str(l.id), "p_decision": str(decision), "p_note": note]))]
    }

    public static func approveLetterForm(_ l: Letter) -> Form {
        Form("Approve the letter", intro: "To \(l.parent). The words can't change after this.", submit: "Approve", steps: { _ in decideLetter(l, "Approved") },
             done: { reply in text(reply["note"]) ?? "Approved." })
    }

    public static func sendBackLetterForm(_ l: Letter) -> Form {
        Form("Send it back", fields: [Field("n", "What to change", .longText, required: true)], submit: "Send back",
             steps: { v in decideLetter(l, "Sent back", note: opt(v, "n")) }, done: { _ in "Sent back." })
    }

    public static func withdrawLetterForm(_ l: Letter) -> Form {
        Form("Withdraw the letter", submit: "Withdraw", confirm: "It won't go out. Draft another if one is still needed.", steps: { _ in decideLetter(l, "Withdrawn") }, done: { _ in "Withdrawn." })
    }

    public static func editLetterForm(_ l: Letter) -> Form {
        Form("Change the words", intro: "Whoever changes the words last can't be the one who approves them.",
             fields: [Field("t", "Title", required: true, value: l.title), Field("b", "Letter", .longText, required: true, value: l.body)],
             steps: { v in [Step(.save_attendance_letter, .object(["p_id": str(l.id), "p_title": opt(v, "t"), "p_body": opt(v, "b")]))] })
    }

    public static func deliverLetterForm(_ l: Letter, today: String) -> Form {
        let ways: [Option] = [Option("Handed to the parent"), Option("Mail"), Option("Certified mail"), Option("Sent home with the student")]
        return Form("Record delivery", fields: [Field("h", "How it went", .choice(ways), required: true), Field("o", "When", .date, required: true, value: today)], submit: "Record",
                    steps: { v in [Step(.record_letter_delivery, .object(["p_id": str(l.id), "p_how": opt(v, "h"), "p_on": opt(v, "o")]))] },
                    done: { reply in text(reply["note"]) ?? "Recorded." })
    }

    public static func emailLetterForm(_ l: Letter) -> Form {
        Form("Email the parent", submit: "Send the email", confirm: "\(l.parent) gets an email that a letter is waiting. It names no student. They sign in to read it.",
             steps: one(.email_attendance_letter, ["p_id": str(l.id)]), done: { reply in text(reply["note"]) ?? "Sent." })
    }

    // MARK: - The referral file

    public struct FilePaper: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var dated: String?
        public var keptAt: String?
        public var line: String { keptAt.map { "\(SR.day(dated)), \($0)" } ?? "Missing" }
    }

    public struct ReferralFile: Sendable, Equatable {
        public var allowed: Bool
        public var id: String
        public var status: String
        public var warning: String
        public var preparedBy: String?
        public var reviewedBy: String?
        public var resultOn: String?
        public var resultNote: String?
        public var mine: Bool
        public var canReview: Bool
        public var student: String
        public var about: String
        public var absences: [String]
        public var counts: [Reached]
        public var steps: [DoneStep]
        public var letters: [String]
        public var papers: [FilePaper]

        public init(json: JSONValue) {
            allowed = SR.flag(json["allowed"])
            id = SR.id(json["id"]) ?? ""
            status = SR.text(json["status"]) ?? ""
            warning = SR.text(json["warning"]) ?? ""
            preparedBy = SR.text(json["prepared_by"])
            reviewedBy = SR.text(json["reviewed_by"])
            resultOn = SR.text(json["result_on"])
            resultNote = SR.text(json["result_note"])
            mine = SR.flag(json["mine"])
            canReview = SR.flag(json["can_review"])
            let c: JSONValue = json["content"] ?? .null
            student = SR.text(c["student"]) ?? ""
            let bits: [String?] = [SR.text(c["student_number"]), SR.text(c["grade"]).map { "grade \($0)" }, SR.text(c["campus"]), "as of \(SR.day(SR.text(c["as_of"])))"]
            about = bits.compactMap { $0 }.joined(separator: " · ")
            absences = SR.rows(c["absences"]).compactMap { SR.text($0) }
            counts = SR.rows(c["counts"]).map { Reached(json: $0) }
            steps = SR.doneSteps(c["steps"])
            letters = SR.rows(c["letters"]).map { l in
                "\(SR.text(l["title"]) ?? "Letter"), to \(SR.text(l["to"]) ?? ""): \(SR.text(l["how"]) ?? ""), \(SR.day(SR.text(l["delivered_on"])))"
            }
            papers = SR.rows(c["papers"]).compactMap { p in
                guard let id = SR.id(p["limit"]) else { return nil }
                return FilePaper(id: id, label: SR.text(p["label"]) ?? "", dated: SR.text(p["dated"]), keptAt: SR.text(p["kept_at"]))
            }
        }

        public var missing: [FilePaper] { papers.filter { $0.keptAt == nil } }

        public var line: String {
            var out: [String] = [status]
            if let preparedBy { out.append("put together by \(preparedBy)") }
            if let reviewedBy { out.append("reviewed by \(reviewedBy)") }
            if let resultOn { out.append("\(SR.day(resultOn)): \(resultNote ?? "")") }
            out.append("this opening was logged")
            return out.joined(separator: " · ")
        }

        public var printed: String {
            var out: [String] = ["Attendance referral file: \(status)", "\(student)\n\(about)"]
            out.append("Unexcused absences this school year: \(absences.count)\n" + absences.map { SR.day($0) }.joined(separator: "; "))
            out.append("Counts reached\n" + (counts.isEmpty ? "None" : counts.map { "\($0.words). \($0.line)" }.joined(separator: "\n")))
            out.append("What was tried\n" + (steps.isEmpty ? "Nothing" : steps.map { "\($0.kind), \($0.line). \($0.note ?? "")" }.joined(separator: "\n")))
            out.append("Letters delivered\n" + (letters.isEmpty ? "None" : letters.joined(separator: "\n")))
            out.append("Papers\n" + (papers.isEmpty ? "The district lists none." : papers.map { "\($0.label): \($0.line)" }.joined(separator: "\n")))
            out.append(warning)
            return out.joined(separator: "\n\n")
        }
    }

    public static func filePaperForm(_ f: ReferralFile, today: String) -> Form {
        Form("Add a paper", fields: [Field("l", "Paper", .choice(f.missing.map { Option($0.id, $0.label) }), required: true), Field("d", "Dated", .date, required: true, value: today),
                                     Field("k", "Where it is kept", required: true)], submit: "Add",
             steps: { v in [Step(.add_packet_paper, .object(["p_packet": str(f.id), "p_limit": opt(v, "l"), "p_dated": opt(v, "d"), "p_kept_at": opt(v, "k")]))] }, done: { _ in "Added." })
    }

    public static func reviewFileForm(_ f: ReferralFile) -> Form {
        Form("Mark it reviewed", submit: "Mark reviewed", confirm: "You read the whole file. It is sealed as it is now. K12 Stack does not file it.",
             steps: one(.review_attendance_packet, ["p_id": str(f.id)]), done: { reply in text(reply["note"]) ?? "Reviewed." })
    }

    public static func fileResultForm(_ f: ReferralFile, today: String) -> Form {
        Form("Record what happened", intro: "K12 Stack never files anything. This records what a person did.",
             fields: [Field("f", "What the district decided", .choice([Option("no", "Not filed"), Option("yes", "A person filed it")]), required: true),
                      Field("o", "When", .date, required: true, value: today), Field("n", "Who filed it and where, or why not", .longText, required: true)], submit: "Record",
             steps: { v in
                 [Step(.record_packet_result, .object(["p_id": str(f.id), "p_filed": .bool(answer(v, "f") == "yes"), "p_on": opt(v, "o"), "p_note": opt(v, "n")]))]
             }, done: { _ in "Recorded." })
    }

    // MARK: - Discipline limits

    /// A removal a limit sent to an office. The student stays in class until someone answers.
    public struct Removal: Sendable, Equatable, Identifiable {
        public var id: String
        public var incident: String
        public var student: String
        public var action: String
        public var days: Double
        public var startsOn: String?
        public var why: String
        public var office: String
        public var status: String
        public var answer: String?
        public var askedBy: String?
        public var mine: Bool
        public var canDecide: Bool

        init?(json: JSONValue) {
            guard let id = SR.id(json["id"]) else { return nil }
            self.id = id
            incident = SR.id(json["incident"]) ?? ""
            student = SR.text(json["student"]) ?? ""
            action = SR.text(json["action"]) ?? "Action"
            days = SR.number(json["days"]) ?? 0
            startsOn = SR.text(json["starts_on"])
            why = SR.text(json["why"]) ?? ""
            office = SR.text(json["office"]) ?? ""
            status = SR.text(json["status"]) ?? ""
            answer = SR.text(json["answer"])
            askedBy = SR.text(json["asked_by"])
            mine = SR.flag(json["mine"])
            canDecide = SR.flag(json["can_decide"])
        }

        public var asked: String { "\(action), \(SR.figure(days)) \(days == 1 ? "day" : "days") from \(SR.day(startsOn))" }
        public var line: String {
            if status == "Refused" { return "Refused: \(answer ?? why)" }
            return "Waiting for \(office == "Principal" ? "the principal" : "Student Services")\(askedBy.map { ", asked by \($0)" } ?? "")"
        }
    }

    public struct Reminder: Sendable, Equatable, Identifiable {
        public var id: String
        public var incident: String
        public var student: String
        public var label: String
        public var basis: String?
        public var dueOn: String?
        public var doneOn: String?
        public var late: Bool

        init?(json: JSONValue) {
            guard let id = SR.id(json["id"]) else { return nil }
            self.id = id
            incident = SR.id(json["incident"]) ?? ""
            student = SR.text(json["student"]) ?? ""
            label = SR.text(json["label"]) ?? ""
            basis = SR.text(json["basis"])
            dueOn = SR.text(json["due_on"])
            doneOn = SR.text(json["done_on"])
            late = SR.flag(json["late"])
        }

        public var line: String {
            if let doneOn { return "Done \(SR.day(doneOn))" }
            guard let dueOn else { return "Due when the school calendar reaches it" }
            return "Due \(SR.day(dueOn))\(late ? " (past due)" : "")"
        }
    }

    /// A paper that must exist before an action, asked for on the form that decides one.
    public struct NeededPaper: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var needs: String
    }

    public struct LimitsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canRules: Bool
        public var canConfirm: Bool
        public var bounded: Bool
        public var longCheck: Bool
        public var watchDays: Double
        public var limits: [Limit]
        public var actions: [Option]
        public var behaviors: [Option]
        public var waiting: [Removal]
        public var due: [Reminder]

        public init(json: JSONValue) {
            allowed = SR.flag(json["allowed"])
            canRules = SR.flag(json["can_rules"])
            canConfirm = SR.flag(json["can_confirm"])
            bounded = SR.flag(json["bounded"])
            longCheck = SR.flag(json["long_check"])
            watchDays = SR.number(json["watch_days"]) ?? 5
            limits = SR.rows(json["limits"]).compactMap { Limit(json: $0) }
            actions = SR.codeOptions(json["actions"])
            behaviors = SR.codeOptions(json["behaviors"])
            waiting = SR.rows(json["waiting"]).compactMap { Removal(json: $0) }
            due = SR.rows(json["due"]).compactMap { Reminder(json: $0) }
        }

        public var nextWords: String {
            let mine = waiting.filter(\.canDecide).count
            if mine > 0 { return "\(SR.count(mine, "removal waits", "removals wait")) for your answer." }
            let late = due.filter(\.late).count
            if late > 0 { return "\(SR.count(late, "reminder is", "reminders are")) past due." }
            if !waiting.isEmpty { return "\(SR.count(waiting.count, "removal is", "removals are")) waiting for an answer from an office." }
            return "Nothing is waiting."
        }

        public var unboundedWords: String? {
            if bounded { return nil }
            let law = "No longest removal is confirmed. The limits in Tex. Educ. Code ch. 37: \(StudentRecordsScreens.unverified)."
            return longCheck ? "\(law) Until one is, a removal of more than \(SR.figure(watchDays)) days for one incident waits for Student Services. That is the district's choice, not the law."
                : "\(law) The district turned off the check on long removals, so nothing stops one."
        }
    }

    static func codeOptions(_ json: JSONValue?) -> [Option] {
        rows(json).compactMap { row in
            guard let code = text(row["code"]) else { return nil }
            return Option(code, text(row["label"]) ?? code)
        }
    }

    public static func answerRemovalForm(_ r: Removal) -> Form {
        Form("Answer: \(r.student)", intro: "\(r.asked). \(r.why)",
             fields: [Field("a", "Your answer", .choice([Option("Refused", "No, it doesn't go ahead"), Option("Approved", "Yes, it goes ahead")]), required: true),
                      Field("n", "Why", .longText, required: true)], submit: "Answer",
             steps: { v in [Step(.decide_discipline_request, .object(["p_id": str(r.id), "p_decision": opt(v, "a"), "p_note": opt(v, "n")]))] },
             done: { reply in text(reply["note"]) ?? "Answered." })
    }

    public static func withdrawRemovalForm(_ r: Removal) -> Form {
        Form("Withdraw the request", intro: "\(r.student): \(r.asked).", submit: "Withdraw",
             steps: one(.decide_discipline_request, ["p_id": str(r.id), "p_decision": str("Withdrawn"), "p_note": .null]), done: { _ in "Withdrawn." })
    }

    public static func reminderForm(_ r: Reminder, today: String) -> Form {
        Form("Mark it done", intro: "\(r.label), \(r.student).", fields: [Field("o", "When", .date, required: true, value: today), Field("n", "What came of it", .longText, help: "Encrypted.")], submit: "Done",
             steps: { v in [Step(.complete_discipline_reminder, .object(["p_id": str(r.id), "p_on": opt(v, "o"), "p_note": opt(v, "n")]))] }, done: { _ in "Done." })
    }

    /// Decide an action on the phone, with the website's own check: past a limit the server refuses it or sends it to an office.
    public static func decideActionForm(_ i: IncidentDetail, today: String) -> Form {
        let who: [Option] = i.students.filter { $0.role == "involved" }.map { Option($0.student, $0.name) }
        var fields: [Field] = [Field("student", "Student", .choice(who), required: true), Field("action", "Action", .choice(i.choices), required: true),
                               Field("starts", "First day", .date, required: true, value: today), Field("days", "Days, for a removal", .number)]
        for (n, p) in i.papers.enumerated() {
            fields.append(Field("pd\(n)", "\(p.label): the day it happened", .date, help: "Must exist first for: \(p.needs)."))
            fields.append(Field("pk\(n)", "\(p.label): where the paper is kept"))
        }
        fields.append(Field("notes", "Notes", .longText, help: "Encrypted."))
        let needed = i.papers
        return Form("Decide an action", intro: "The district's limits are checked before anything is recorded.", fields: fields, submit: "Decide",
                    steps: { v in
                        var papers: [JSONValue] = []
                        for (n, p) in needed.enumerated() {
                            if let dated = answer(v, "pd\(n)"), let kept = answer(v, "pk\(n)") {
                                papers.append(.object(["limit": .string(p.id), "dated": .string(dated), "kept_at": .string(kept)]))
                            }
                        }
                        let days: JSONValue = answer(v, "days") == nil ? .number(0) : decimal(v, "days")
                        return [Step(.assign_discipline_action, .object(["p_incident": str(i.id), "p_student": opt(v, "student"), "p_action": opt(v, "action"), "p_starts": opt(v, "starts"),
                                                                         "p_days": days, "p_notes": opt(v, "notes"), "p_papers": .array(papers)]))]
                    }, done: { reply in text(reply["note"]) ?? "Decided." })
    }
}
