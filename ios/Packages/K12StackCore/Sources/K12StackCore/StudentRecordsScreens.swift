import Foundation

// The Student Records screens on the phone (0294): the website's Students, Families, Enrollment, Attendance,
// Scheduling, Report cards, Discipline, Special programs and Data protection. Each screen reads the very server
// function the website reads (student_roster, family_registration_status, enrollment_overview, attendance_overview,
// schedule_overview, grades_overview, discipline_overview, programs_overview, sis_protection_overview, and their detail
// readers), so a person sees exactly what the website shows them: restricted fields arrive masked, a reveal asks why
// and is logged, and highly restricted text opens only for the people named on it. Every change goes through the
// function the website calls for that screen, which checks again who may. Anything that releases records outside the
// district, or sends a family a welcome email stays on the website. Since 0367 the server checks every removal against the
// district's limits, so an action is decided here too (StudentFollowUp.swift). Nothing here goes
// to Siri, Spotlight, a widget or a notification: it is about students. This file only reads the server's answers and
// builds the arguments.

public enum StudentRecordsScreens {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    // MARK: What stays on the website, and why

    public static let familiesOnWebsite = "Welcome emails go to families outside K12 Stack, so they are sent, and the way they are sent is changed, on the website."
    public static let exportsOnWebsite = "An export takes student records out of the district, so asking for one, approving it and downloading it stay on the website."
    public static let sharesOnWebsite = "Turning a share to another stack on or off changes who can read student records, so it's done on the website."
    public static let transcriptOnWebsite = "An official copy of a transcript leaves the district, so it's issued and printed on the website."
    public static let outgoingOnWebsite = "Marking another school's request done records that the records left the district, so it's done on the website."
    public static let signatureOnWebsite = "Sending the plan for signature reaches parents outside K12 Stack, so it's sent from the website."

    /// Said when a screen's reader answers nothing, as the website's notice says it.
    public static let notYours = "This screen isn't part of your role."

    // MARK: Reading the server's answers

    static func text(_ json: JSONValue?) -> String? { HRScreens.text(json) }
    static func id(_ json: JSONValue?) -> String? { HRScreens.id(json) }
    static func number(_ json: JSONValue?) -> Double? { HRScreens.number(json) }
    static func int(_ json: JSONValue?) -> Int { HRScreens.int(json) }
    static func flag(_ json: JSONValue?) -> Bool { HRScreens.flag(json) }
    static func rows(_ json: JSONValue?) -> [JSONValue] { json?.array ?? [] }

    /// [{id, name}] rows as choices: students, campuses, courses, teachers, staff.
    public static func picks(_ json: JSONValue?) -> [Option] {
        rows(json).compactMap { row in
            guard let id = id(row["id"]) else { return nil }
            return Option(id, text(row["name"]) ?? "")
        }
    }

    /// Nil when the server took the change; otherwise its reason.
    public static func refusal(_ reply: JSONValue) -> String? { SafetyScreens.refusal(reply) }

    /// "Dec 31, 2026", or "" when there is no day.
    public static func day(_ iso: String?) -> String { HRScreens.day(iso) }

    /// "Dec 19, 2026, 12:15 PM".
    public static func moment(_ timestamp: String?) -> String { HRScreens.moment(timestamp) }

    /// "1 student", "3 students".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }

    /// A grade or a number as the website prints it: "88", "72.5".
    public static func figure(_ n: Double) -> String { HRScreens.hours(n) }

    /// The tone of a status word, as the website's pills colour it.
    public static func tone(_ status: String) -> String {
        switch status {
        case "Approved", "Verified", "Completed", "Closed", "Registered", "Active", "Published", "Ready", "Downloaded", "Mastered", "Accepted": return "ok"
        case "Denied", "Missing", "Refused", "Link expired", "Not enough progress", "Expired": return "bad"
        case "Submitted", "Draft", "Open", "Received", "Waiting", "Welcome sent", "Referral", "Consent", "Evaluation", "Eligibility", "Plan": return "warn"
        default: return ""
        }
    }

    static func answer(_ v: [String: String], _ name: String) -> String? { SafetyScreens.answer(v, name) }
    static func opt(_ v: [String: String], _ name: String) -> JSONValue { SafetyScreens.opt(answer(v, name)) }
    static func str(_ value: String) -> JSONValue { .string(value) }
    static func decimal(_ v: [String: String], _ name: String) -> JSONValue {
        guard let a = answer(v, name), let n = Double(a.replacingOccurrences(of: ",", with: "")) else { return .null }
        return .number(n)
    }
    static func whole(_ v: [String: String], _ name: String) -> JSONValue {
        guard let n = SafetyScreens.wholeNumber(answer(v, name)) else { return .null }
        return .number(Double(n))
    }

    static let noYes: Field.Kind = .choice([Option("No"), Option("Yes")])

    /// One call with no answers to give, such as Send in or Close.
    static func one(_ call: ServerCall, _ args: [String: JSONValue]) -> ([String: String]) -> [Step]? {
        { _ in [Step(call, .object(args))] }
    }

    // MARK: - The record notice and a reveal

    /// The class of protected record every Student Records screen opens, as the website's menu rules name it.
    public static let recordClass = "student"
    public static var noticeArgs: JSONValue { .object(["p_class": .string(recordClass)]) }

    /// A masked field to reveal: the table, the column and the row, as the website's Show link names them.
    public struct Masked: Sendable, Equatable, Identifiable {
        public var table: String
        public var column: String
        public var row: String
        public var label: String
        public var id: String { "\(table).\(column).\(row)" }

        public init(table: String, column: String, row: String, label: String) {
            self.table = table
            self.column = column
            self.row = row
            self.label = label
        }
    }

    /// reveal_student_field's arguments, or nil until a reason is given.
    public static func revealArgs(_ m: Masked, reason: String) -> JSONValue? {
        let why = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !why.isEmpty else { return nil }
        return .object(["p_tbl": .string(m.table), "p_col": .string(m.column), "p_row": .string(m.row), "p_reason": .string(why)])
    }

    /// What a reveal answered: the value shown once, or the reason it was refused.
    public struct Revealed: Sendable, Equatable {
        public var allowed: Bool
        public var label: String
        public var value: String
        public var reason: String?

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            label = StudentRecordsScreens.text(json["label"]) ?? "Value"
            value = StudentRecordsScreens.text(json["value"]) ?? "Nothing on file"
            reason = allowed ? nil : (StudentRecordsScreens.text(json["reason"]) ?? "K12 Stack did not show it.")
        }
    }

    // MARK: - Students

    public struct Adult: Sendable, Equatable, Identifiable {
        public var guardian: String
        public var name: String
        public var isPrimary: Bool
        public var verified: Bool
        public var pickup: Bool
        public var phone: String?
        public var email: String?
        public var id: String { guardian }

        /// "Primary · Verified · No pickup".
        public var marks: String {
            var out: [String] = []
            if isPrimary { out.append("Primary") }
            if verified { out.append("Verified") }
            if !pickup { out.append("No pickup") }
            return out.joined(separator: " · ")
        }
    }

    public struct Student: Sendable, Equatable, Identifiable {
        public var id: String
        public var localID: String?
        public var firstName: String
        public var lastName: String
        public var grade: String?
        public var born: String?
        public var adults: [Adult]
        public var name: String { "\(firstName) \(lastName)" }
        public var line: String {
            [localID, grade.map { "Grade \($0)" }, born.map { "Born \($0)" }].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct Roster: Sendable, Equatable {
        public var students: [Student]

        public init(json: JSONValue) {
            students = StudentRecordsScreens.rows(json).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["id"]) else { return nil }
                let adults: [Adult] = StudentRecordsScreens.rows(s["adults"]).compactMap { a in
                    guard let g = StudentRecordsScreens.id(a["guardian"]) else { return nil }
                    return Adult(guardian: g, name: StudentRecordsScreens.text(a["name"]) ?? "Someone",
                                 isPrimary: StudentRecordsScreens.flag(a["is_primary"]), verified: StudentRecordsScreens.flag(a["identity_verified"]),
                                 pickup: StudentRecordsScreens.flag(a["pickup"]), phone: StudentRecordsScreens.text(a["phone"]),
                                 email: StudentRecordsScreens.text(a["email"]))
                }
                return Student(id: id, localID: StudentRecordsScreens.text(s["local_id"]), firstName: StudentRecordsScreens.text(s["first_name"]) ?? "",
                               lastName: StudentRecordsScreens.text(s["last_name"]) ?? "", grade: StudentRecordsScreens.text(s["grade"]),
                               born: StudentRecordsScreens.text(s["born"]), adults: adults)
            }
        }

        public var adultsOnFile: Int { Set(students.flatMap { $0.adults.map(\.guardian) }).count }
        public var verified: Int { students.flatMap(\.adults).filter(\.verified).count }
        public var noPickup: Int { students.flatMap(\.adults).filter { !$0.pickup }.count }

        /// The first thing to know about the roster.
        public var nextWords: String {
            if students.isEmpty { return "No students loaded yet. Bring them in from Import, or the SIS once it is connected." }
            var words = "\(StudentRecordsScreens.count(students.count, "student", "students")), with \(StudentRecordsScreens.count(adultsOnFile, "adult", "adults")) on file."
            if noPickup > 0 { words += " \(StudentRecordsScreens.count(noPickup, "adult is", "adults are")) not cleared for pickup." }
            return words
        }
    }

    // MARK: - Families

    public struct Family: Sendable, Equatable, Identifiable {
        public var guardian: String
        public var name: String
        public var email: String?
        public var students: String
        public var campus: String
        public var status: String
        public var lastSent: String?
        public var id: String { guardian }
        public var line: String {
            [email, students, campus, lastSent.map { "Last email \(StudentRecordsScreens.moment($0))" }]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct FamiliesScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mode: String
        public var link: String?
        public var families: [Family]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            mode = StudentRecordsScreens.text(json["mode"]) ?? "off"
            link = StudentRecordsScreens.text(json["link"])
            families = StudentRecordsScreens.rows(json["families"]).compactMap { f in
                guard let g = StudentRecordsScreens.id(f["guardian"]) else { return nil }
                return Family(guardian: g, name: StudentRecordsScreens.text(f["name"]) ?? "Someone", email: StudentRecordsScreens.text(f["email"]),
                              students: StudentRecordsScreens.text(f["students"]) ?? "", campus: StudentRecordsScreens.text(f["campus"]) ?? "",
                              status: StudentRecordsScreens.text(f["status"]) ?? "", lastSent: StudentRecordsScreens.text(f["last_sent"]))
            }
        }

        public static let statuses = ["Registered", "Welcome sent", "Link expired", "Not invited yet"]

        public func count(_ status: String) -> Int { families.filter { $0.status == status }.count }

        public var modeWords: String {
            switch mode {
            case "off": return "Off"
            case "manual": return "Sent by the office"
            case "on_verification": return "Sent when a parent is verified"
            default: return mode
            }
        }

        public var nextWords: String {
            if families.isEmpty { return "No verified families yet. Verify parents on enrollment, or load them from Import." }
            let waiting = count("Not invited yet") + count("Link expired")
            return "\(StudentRecordsScreens.count(count("Registered"), "family has", "families have")) registered for the family portal. "
                + (waiting == 0 ? "Every verified family has a good link." : "\(StudentRecordsScreens.count(waiting, "parent still needs", "parents still need")) a welcome email, sent from the website.")
        }
    }

    // MARK: - Enrollment

    public struct SchoolYear: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var startsOn: String?
        public var endsOn: String?
        public var status: String
        public var instructionDays: Int
        public var daysOff: [String]
        public var datesWords: String { "\(status) · \(StudentRecordsScreens.day(startsOn)) to \(StudentRecordsScreens.day(endsOn))" }
        public var daysWords: String {
            (instructionDays > 0 ? "\(instructionDays) instruction days" : "Calendar not built")
                + (daysOff.isEmpty ? "" : " · next days off: \(daysOff.joined(separator: "; "))")
        }
    }

    public struct CampusCount: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var enrolled: Int
    }

    public struct Document: Sendable, Equatable, Identifiable {
        public var requirement: String
        public var label: String
        public var required: Bool
        public var status: String
        public var id: String { requirement }
    }

    public struct Registration: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var status: String
        public var name: String
        public var grade: String?
        public var campus: String?
        public var born: String?
        public var adult: String?
        public var adultPhone: String?
        public var mine: Bool
        public var byFamily: Bool
        public var documents: [Document]

        public var line: String {
            ["Grade \(grade ?? "?")", born.map { "born \($0)" }, campus].compactMap { $0 }.joined(separator: " · ")
        }
        public var kindWords: String { (kind == "new" ? "New" : "Returning") + (byFamily ? ", from the family" : "") }
    }

    public struct Move: Sendable, Equatable, Identifiable {
        public var student: String
        public var campus: String
        public var grade: String?
        public var enteredOn: String?
        public var exitedOn: String?
        public var code: String?
        public var id: String { student + (enteredOn ?? "") + (exitedOn ?? "") }
        public var place: String { [campus, grade.map { "Grade \($0)" }].compactMap { $0 }.joined(separator: " · ") }
        public var dates: String {
            var out = "Entered \(StudentRecordsScreens.day(enteredOn))"
            if let exitedOn { out += ", left \(StudentRecordsScreens.day(exitedOn))" }
            if let code { out += " · \(code)" }
            return out
        }
    }

    public struct RecordsRequest: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var direction: String
        public var otherSchool: String
        public var requestedOn: String?
        public var dueOn: String?
        public var status: String
        public var late: Bool
        public var isOutgoing: Bool { direction == "outgoing" }
        public var directionWords: String { isOutgoing ? "They asked us" : "We asked them" }
        public var dates: String {
            "Asked \(StudentRecordsScreens.day(requestedOn)) · due \(StudentRecordsScreens.day(dueOn)) · \(status)" + (late ? " · past due" : "")
        }
    }

    public struct Code: Sendable, Equatable, Identifiable {
        public var kind: String
        public var code: String
        public var label: String
        public var stateCode: String?
        public var excused: Bool
        public var removal: Bool
        public var id: String { kind + "|" + code }
        public var stateWords: String { stateCode ?? "State code: pause and confirm" }
    }

    static func codes(_ json: JSONValue?) -> [Code] {
        rows(json).compactMap { c in
            guard let code = text(c["code"]) else { return nil }
            return Code(kind: text(c["kind"]) ?? "", code: code, label: text(c["label"]) ?? code, stateCode: text(c["state_code"]),
                        excused: flag(c["excused"]), removal: flag(c["removal"]))
        }
    }

    public struct Requirement: Sendable, Equatable, Identifiable {
        public var key: String
        public var label: String
        public var required: Bool
        public var appliesTo: String
        public var basis: String?
        public var id: String { key }
        public var forWords: String {
            switch appliesTo {
            case "all": return "Everyone"
            case "new": return "New students"
            case "returning": return "Returning students"
            default: return appliesTo
            }
        }
    }

    public struct EnrollmentScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canManage: Bool
        public var canCalendar: Bool
        public var registrationOpen: Bool
        public var years: [SchoolYear]
        public var campuses: [CampusCount]
        public var byGrade: [(grade: String, n: Int)]
        public var notEnrolled: Int
        public var registrations: [Registration]
        public var moves: [Move]
        public var requests: [RecordsRequest]
        public var requirements: [Requirement]
        public var codes: [Code]
        public var students: [Option]
        /// Read beside the overview: pairs that could be one student, and who a registration could already be.
        public var twins: [Twin] = []
        public var matches: [Match] = []

        public static func == (a: EnrollmentScreen, b: EnrollmentScreen) -> Bool {
            a.registrations == b.registrations && a.years == b.years && a.requests == b.requests && a.students == b.students
                && a.canManage == b.canManage && a.notEnrolled == b.notEnrolled && a.twins == b.twins && a.matches == b.matches
        }

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            canCalendar = StudentRecordsScreens.flag(json["can_calendar"])
            registrationOpen = StudentRecordsScreens.flag(json["registration_open"])
            years = StudentRecordsScreens.rows(json["years"]).compactMap { y in
                guard let id = StudentRecordsScreens.id(y["id"]) else { return nil }
                return SchoolYear(id: id, name: StudentRecordsScreens.text(y["name"]) ?? "", startsOn: StudentRecordsScreens.text(y["starts_on"]),
                                  endsOn: StudentRecordsScreens.text(y["ends_on"]), status: StudentRecordsScreens.text(y["status"]) ?? "",
                                  instructionDays: StudentRecordsScreens.int(y["instruction_days"]),
                                  daysOff: StudentRecordsScreens.rows(y["days_off"]).map { d in
                                      let when = StudentRecordsScreens.day(StudentRecordsScreens.text(d["day"]))
                                      return StudentRecordsScreens.text(d["note"]).map { "\(when) \($0)" } ?? when
                                  })
            }
            campuses = StudentRecordsScreens.rows(json["campuses"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return CampusCount(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "", enrolled: StudentRecordsScreens.int(c["enrolled"]))
            }
            byGrade = StudentRecordsScreens.rows(json["by_grade"]).map { g in
                (grade: StudentRecordsScreens.text(g["grade"]) ?? "Not set", n: StudentRecordsScreens.int(g["n"]))
            }
            notEnrolled = StudentRecordsScreens.int(json["not_enrolled"])
            registrations = StudentRecordsScreens.rows(json["registrations"]).compactMap { r in
                guard let id = StudentRecordsScreens.id(r["id"]) else { return nil }
                let docs: [Document] = StudentRecordsScreens.rows(r["documents"]).compactMap { d in
                    guard let q = StudentRecordsScreens.id(d["requirement"]) else { return nil }
                    return Document(requirement: q, label: StudentRecordsScreens.text(d["label"]) ?? "Document",
                                    required: StudentRecordsScreens.flag(d["required"]), status: StudentRecordsScreens.text(d["status"]) ?? "Missing")
                }
                return Registration(id: id, kind: StudentRecordsScreens.text(r["kind"]) ?? "new", status: StudentRecordsScreens.text(r["status"]) ?? "",
                                    name: StudentRecordsScreens.text(r["name"]) ?? "", grade: StudentRecordsScreens.text(r["grade"]),
                                    campus: StudentRecordsScreens.text(r["campus"]), born: StudentRecordsScreens.text(r["born"]),
                                    adult: StudentRecordsScreens.text(r["adult"]), adultPhone: StudentRecordsScreens.text(r["adult_phone"]),
                                    mine: StudentRecordsScreens.flag(r["mine"]), byFamily: StudentRecordsScreens.flag(r["by_family"]), documents: docs)
            }
            moves = StudentRecordsScreens.rows(json["moves"]).map { m in
                Move(student: StudentRecordsScreens.text(m["student"]) ?? "", campus: StudentRecordsScreens.text(m["campus"]) ?? "",
                     grade: StudentRecordsScreens.text(m["grade"]), enteredOn: StudentRecordsScreens.text(m["entered_on"]),
                     exitedOn: StudentRecordsScreens.text(m["exited_on"]), code: StudentRecordsScreens.text(m["code"]))
            }
            requests = StudentRecordsScreens.rows(json["requests"]).compactMap { q in
                guard let id = StudentRecordsScreens.id(q["id"]) else { return nil }
                return RecordsRequest(id: id, student: StudentRecordsScreens.text(q["student"]) ?? "", direction: StudentRecordsScreens.text(q["direction"]) ?? "",
                                      otherSchool: StudentRecordsScreens.text(q["other_school"]) ?? "", requestedOn: StudentRecordsScreens.text(q["requested_on"]),
                                      dueOn: StudentRecordsScreens.text(q["due_on"]), status: StudentRecordsScreens.text(q["status"]) ?? "",
                                      late: StudentRecordsScreens.flag(q["late"]))
            }
            requirements = StudentRecordsScreens.rows(json["requirements"]).compactMap { q in
                guard let key = StudentRecordsScreens.text(q["key"]) else { return nil }
                return Requirement(key: key, label: StudentRecordsScreens.text(q["label"]) ?? key, required: StudentRecordsScreens.flag(q["required"]),
                                   appliesTo: StudentRecordsScreens.text(q["applies_to"]) ?? "all", basis: StudentRecordsScreens.text(q["basis"]))
            }
            codes = StudentRecordsScreens.codes(json["codes"])
            students = StudentRecordsScreens.picks(json["students"])
        }

        public var current: SchoolYear? { years.first { $0.status == "Current" } }
        public var enrolled: Int { campuses.reduce(0) { $0 + $1.enrolled } }
        public var waiting: [Registration] { registrations.filter { $0.status == "Submitted" } }
        public var campusOptions: [Option] { campuses.map { Option($0.id, $0.name) } }

        public var nextWords: String {
            var out: [String] = []
            if current == nil { out.append("No school year is marked current.") }
            let w = waiting.count
            if w > 0 { out.append("\(StudentRecordsScreens.count(w, "registration waits", "registrations wait")) for the campus office to decide.") }
            let late = requests.filter(\.late).count
            if late > 0 { out.append("\(StudentRecordsScreens.count(late, "records request is", "records requests are")) past due.") }
            if notEnrolled > 0 { out.append("\(StudentRecordsScreens.count(notEnrolled, "student has", "students have")) no enrollment row.") }
            return out.isEmpty ? "Nothing is waiting on the campus office." : out.joined(separator: " ")
        }
    }

    public static func registerForm(campuses: [Option]) -> Form {
        let relationship: Field.Kind = .choice([Option("parent", "Parent"), Option("legal_guardian", "Legal guardian"), Option("acting_as_parent", "Acting as a parent")])
        let fields = [Field("first_name", "First name", required: true), Field("last_name", "Last name", required: true),
                      Field("birth_date", "Date of birth", .date, required: true), Field("grade", "Grade"),
                      Field("campus", "Campus", .choice(campuses), required: true), Field("prior_school", "Previous school"),
                      Field("adult_name", "Parent or guardian"), Field("relationship", "Relationship", relationship, value: "parent"),
                      Field("adult_phone", "Phone"), Field("adult_email", "Email"), Field("address", "Home address", .longText)]
        return Form("Register a student", intro: "Someone else approves it. Approval creates the student and enrolls them.", fields: fields,
                    submit: "Save as a draft", steps: { v in
                        [Step(.start_registration, .object(["p": SafetyScreens.fieldsObject(fields, v)]))]
                    }, done: { _ in "Draft saved. Check the documents, then send it in." })
    }

    public static func submitForm(_ r: Registration) -> Form {
        Form("Send in: \(r.name)", intro: "The campus office is told, and someone other than you decides it.", submit: "Send in",
             steps: one(.submit_registration, ["p_id": str(r.id)]), done: { _ in "Sent in." })
    }

    public static func documentForm(_ r: Registration, _ d: Document) -> Form {
        Form(d.label, intro: "\(r.name): \(d.required ? "required" : "not required").",
             fields: [Field("status", "Status", .choice([Option("Missing"), Option("Received"), Option("Verified")]), required: true, value: d.status),
                      Field("note", "Note")],
             steps: { v in
                 [Step(.check_registration_document, .object(["p_registration": str(r.id), "p_requirement": str(d.requirement),
                                                              "p_status": opt(v, "status"), "p_note": opt(v, "note")]))]
             })
    }

    /// With students already here who look the same, the person deciding says which one it is, or that it is someone new.
    public static func decideForm(_ r: Registration, alike: [Match] = []) -> Form {
        var who: [Option] = alike.filter(\.canUse).map { Option($0.id, "Coming back: \($0.name), \($0.number ?? "no number")") }
        who.append(Option("new", "Someone new"))
        var fields = [Field("approve", "Decision", .choice([Option("yes", "Approve and enroll"), Option("no", "Deny")]), required: true)]
        if !alike.isEmpty { fields.append(Field("who", "Who is this?", .choice(who), help: "Needed to approve. Bringing a student back keeps their number, grades and history.")) }
        fields.append(Field("note", "Note", .longText, help: "Needed to deny, or to enroll while a required document is missing."))
        var intro = "Approving creates the student and enrolls them. A denial needs a reason, and the family is told it in the family portal."
        if !alike.isEmpty {
            let lines: [String] = alike.map { "\($0.name), \($0.line): \($0.why.lowercased())." }
            intro = "This may be a student we already have. " + lines.joined(separator: " ")
            if alike.contains(where: { $0.status == "enrolled" }) { intro += " A student who is enrolled now is transferred instead, and this one denied." }
        }
        return Form("Decide: \(r.name)", intro: intro, fields: fields, submit: "Decide",
                    steps: { v in
                        let yes = answer(v, "approve") == "yes"
                        let picked = answer(v, "who")
                        if yes && !alike.isEmpty && picked == nil { return nil }
                        let same: JSONValue = picked == nil || picked == "new" ? .null : opt(v, "who")
                        return [Step(.decide_registration, .object(["p_id": str(r.id), "p_approve": .bool(yes), "p_note": opt(v, "note"),
                                                                    "p_same": same, "p_new": .bool(picked == "new")]))]
                    }, done: { reply in text(reply["status"]) ?? "Decided." })
    }

    public static func withdrawForm(_ e: EnrollmentScreen, today: String) -> Form {
        let exits = e.codes.filter { $0.kind == "exit" }.map { Option($0.code, "\($0.code) \($0.label)") }
        return Form("Withdraw a student",
                    fields: [Field("student", "Student", .choice(e.students), required: true), Field("on", "Last day", .date, required: true, value: today),
                             Field("code", "Exit code", .choice(exits)), Field("note", "Note")],
                    submit: "Withdraw", confirm: "The student's enrollment ends on that day and the student is marked withdrawn.",
                    steps: { v in
                        [Step(.withdraw_student, .object(["p_student": opt(v, "student"), "p_on": opt(v, "on"), "p_code": opt(v, "code"), "p_note": opt(v, "note")]))]
                    }, done: { _ in "Withdrawn." })
    }

    public static func transferForm(_ e: EnrollmentScreen, today: String) -> Form {
        Form("Transfer inside the district", intro: "Needs someone who covers both campuses.",
             fields: [Field("student", "Student", .choice(e.students), required: true), Field("campus", "To campus", .choice(e.campusOptions), required: true),
                      Field("on", "First day there", .date, required: true, value: today)],
             submit: "Transfer", confirm: "The student leaves their campus the day before and is enrolled at the new one.",
             steps: { v in
                 [Step(.transfer_student, .object(["p_student": opt(v, "student"), "p_campus": opt(v, "campus"), "p_on": opt(v, "on")]))]
             }, done: { _ in "Transferred." })
    }

    public static func recordsRequestForm(_ e: EnrollmentScreen, today: String) -> Form {
        Form("Log a records request",
             fields: [Field("student", "Student", .choice(e.students), required: true),
                      Field("direction", "Who asked", .choice([Option("outgoing", "Another school asked us"), Option("incoming", "We asked another school")]), required: true),
                      Field("school", "School or district", required: true), Field("on", "Date asked", .date, required: true, value: today)],
             submit: "Log it",
             steps: { v in
                 [Step(.open_records_request, .object(["p_student": opt(v, "student"), "p_direction": opt(v, "direction"),
                                                       "p_other_school": opt(v, "school"), "p_requested_on": opt(v, "on")]))]
             }, done: { _ in "Logged." })
    }

    /// Mark a request we made done. Nil for a request another school made of us: that one records that records left
    /// the district, so it is marked on the website.
    public static func completeRequestForm(_ q: RecordsRequest) -> Form? {
        guard !q.isOutgoing, q.status == "Open" else { return nil }
        return Form("Mark done: \(q.student)", intro: "The records from \(q.otherSchool) have arrived.", submit: "Mark done",
                    steps: one(.complete_records_request, ["p_id": str(q.id)]), done: { _ in "Marked done." })
    }

    public static func yearForm() -> Form {
        Form("Add a school year",
             fields: [Field("name", "Name", required: true, help: "Such as 2027-28."), Field("s", "First day", .date, required: true),
                      Field("e", "Last day", .date, required: true)],
             submit: "Add",
             steps: { v in [Step(.save_school_year, .object(["p_name": opt(v, "name"), "p_starts": opt(v, "s"), "p_ends": opt(v, "e")]))] },
             done: { _ in "Added." })
    }

    public static func buildCalendarForm(_ y: SchoolYear) -> Form {
        Form("Build the calendar: \(y.name)", intro: "Adds every weekday as an instruction day. Then mark the holidays.", submit: "Build",
             steps: one(.build_school_calendar, ["p_year": str(y.id)]),
             done: { reply in "\(int(reply["added"])) weekdays added. Now mark the holidays." })
    }

    public static func dayForm(_ y: SchoolYear) -> Form {
        Form("Mark a day: \(y.name)",
             fields: [Field("day", "Day", .date, required: true),
                      Field("kind", "Kind", .choice([Option("holiday", "Holiday"), Option("staff_day", "Staff day, no students"),
                                                     Option("closure", "Closure"), Option("instruction", "Instruction day")]), required: true),
                      Field("note", "Note")],
             steps: { v in
                 [Step(.set_school_day, .object(["p_year": str(y.id), "p_day": opt(v, "day"), "p_kind": opt(v, "kind"), "p_note": opt(v, "note")]))]
             })
    }

    public static func makeCurrentForm(_ y: SchoolYear) -> Form {
        Form("Make \(y.name) current", submit: "Make current", confirm: "Every screen counts from this year once it is current.",
             steps: one(.set_school_year_status, ["p_id": str(y.id), "p_status": str("Current")]), done: { _ in "This is now the current year." })
    }

    public static func reregistrationForm(_ y: SchoolYear) -> Form {
        Form("Open re-registration: \(y.name)", intro: "Each enrolled family gets a registration to confirm in the family portal.", submit: "Open",
             confirm: "Families at your campuses see a registration to confirm in the family portal.",
             steps: one(.open_reregistration, ["p_year": str(y.id)]),
             done: { reply in "\(StudentRecordsScreens.count(int(reply["drafts"]), "family has", "families have")) a registration to confirm in the portal." })
    }

    public static func requirementForm() -> Form {
        Form("Add a registration document",
             fields: [Field("key", "Short key", required: true), Field("label", "What families see", required: true),
                      Field("applies", "For", .choice([Option("new", "New students"), Option("returning", "Returning students"), Option("all", "Everyone")]), required: true),
                      Field("required", "Required", noYes, required: true, value: "Yes"), Field("basis", "Law or policy behind it", .longText)],
             submit: "Add",
             steps: { v in
                 [Step(.save_registration_requirement, .object(["p_key": opt(v, "key"), "p_label": opt(v, "label"), "p_required": .bool(answer(v, "required") == "Yes"),
                                                                "p_applies_to": opt(v, "applies"), "p_basis": opt(v, "basis")]))]
             }, done: { _ in "Added." })
    }

    public static func enrollmentCodeForm() -> Form {
        Form("Add an entry or exit code",
             fields: [Field("kind", "Kind", .choice([Option("entry"), Option("exit")]), required: true), Field("code", "Code", required: true),
                      Field("label", "Label", required: true), Field("state", "State code", help: "From the state's published list. Leave blank if not confirmed.")],
             submit: "Add",
             steps: { v in
                 [Step(.save_enrollment_code, .object(["p_kind": opt(v, "kind"), "p_code": opt(v, "code"), "p_label": opt(v, "label"), "p_state_code": opt(v, "state")]))]
             }, done: { _ in "Added." })
    }

    public static func backfillForm(_ n: Int) -> Form {
        Form("Give each student a row", intro: "\(StudentRecordsScreens.count(n, "student has", "students have")) no enrollment row. Each one is enrolled at their campus from the first day of the year.",
             submit: "Give each one a row", steps: one(.backfill_enrollments, [:]),
             done: { reply in "\(int(reply["added"])) students given an enrollment row." })
    }

    // MARK: - Attendance

    public struct MyClass: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var period: String?
        public var students: Int
        public var taken: Bool
        public var marked: Int
        public var rollWords: String { taken ? "Taken, \(marked) marked" : "Not taken" }
    }

    public struct CampusDay: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var schoolDay: Bool
        public var enrolled: Int
        public var absent: Int
        public var tardy: Int
        public var rollsDue: Int
    }

    public struct RollDue: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var period: String?
        public var campus: String
        public var teacher: String?
    }

    public struct Absent: Sendable, Equatable, Identifiable {
        public var student: String
        public var name: String
        public var grade: String?
        public var code: String
        public var label: String
        public var kind: String
        public var id: String { student }
        public var tone: String { kind.hasPrefix("absent") ? (kind.hasSuffix("excused") ? "" : "bad") : kind.hasPrefix("tardy") ? "warn" : "" }
    }

    public struct AbsenceNote: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var from: String?
        public var to: String?
        public var by: String?
        public var days: String {
            from == to ? StudentRecordsScreens.day(from) : "\(StudentRecordsScreens.day(from)) to \(StudentRecordsScreens.day(to))"
        }
    }

    public struct Watch: Sendable, Equatable, Identifiable {
        public var student: String
        public var name: String
        public var grade: String?
        public var unexcused: Int
        public var last: String?
        public var id: String { student }
    }

    public struct Change: Sendable, Equatable, Identifiable {
        public var student: String
        public var at: String?
        public var what: String
        public var reason: String
        public var by: String?
        public var id: String { student + (at ?? "") + what }
        public var more: String {
            [reason, by, StudentRecordsScreens.moment(at)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct AttendanceScreen: Sendable, Equatable {
        public var allowed: Bool
        public var day: String
        public var canManage: Bool
        public var canCodes: Bool
        public var officialPeriod: String?
        public var codes: [Code]
        public var myClasses: [MyClass]
        public var campuses: [CampusDay]
        public var notTaken: [RollDue]
        public var exceptions: [Absent]
        public var notes: [AbsenceNote]
        public var watch: [Watch]
        public var watchAbsences: Int
        public var watchDays: Int
        public var changes: [Change]
        public var students: [Option]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            day = StudentRecordsScreens.text(json["day"]) ?? ""
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            canCodes = StudentRecordsScreens.flag(json["can_codes"])
            officialPeriod = StudentRecordsScreens.text(json["official_period"])
            codes = StudentRecordsScreens.codes(json["codes"])
            myClasses = StudentRecordsScreens.rows(json["my_classes"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return MyClass(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "Class", period: StudentRecordsScreens.text(c["period"]),
                               students: StudentRecordsScreens.int(c["students"]), taken: StudentRecordsScreens.flag(c["taken"]),
                               marked: StudentRecordsScreens.int(c["marked"]))
            }
            campuses = StudentRecordsScreens.rows(json["campuses"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return CampusDay(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "", schoolDay: StudentRecordsScreens.flag(c["school_day"]),
                                 enrolled: StudentRecordsScreens.int(c["enrolled"]), absent: StudentRecordsScreens.int(c["absent"]),
                                 tardy: StudentRecordsScreens.int(c["tardy"]), rollsDue: StudentRecordsScreens.int(c["rolls_due"]))
            }
            notTaken = StudentRecordsScreens.rows(json["not_taken"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return RollDue(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "Class", period: StudentRecordsScreens.text(c["period"]),
                               campus: StudentRecordsScreens.text(c["campus"]) ?? "", teacher: StudentRecordsScreens.text(c["teacher"]))
            }
            exceptions = StudentRecordsScreens.rows(json["exceptions"]).compactMap { x in
                guard let s = StudentRecordsScreens.id(x["student"]) else { return nil }
                let code = StudentRecordsScreens.text(x["code"]) ?? ""
                return Absent(student: s, name: StudentRecordsScreens.text(x["name"]) ?? "", grade: StudentRecordsScreens.text(x["grade"]), code: code,
                              label: StudentRecordsScreens.text(x["label"]) ?? code, kind: StudentRecordsScreens.text(x["kind"]) ?? "")
            }
            notes = StudentRecordsScreens.rows(json["notes"]).compactMap { n in
                guard let id = StudentRecordsScreens.id(n["id"]) else { return nil }
                return AbsenceNote(id: id, student: StudentRecordsScreens.text(n["student"]) ?? "", from: StudentRecordsScreens.text(n["from"]),
                                   to: StudentRecordsScreens.text(n["to"]), by: StudentRecordsScreens.text(n["by"]))
            }
            watch = StudentRecordsScreens.rows(json["watch"]).compactMap { w in
                guard let s = StudentRecordsScreens.id(w["student"]) else { return nil }
                return Watch(student: s, name: StudentRecordsScreens.text(w["name"]) ?? "", grade: StudentRecordsScreens.text(w["grade"]),
                             unexcused: StudentRecordsScreens.int(w["unexcused"]), last: StudentRecordsScreens.text(w["last"]))
            }
            watchAbsences = StudentRecordsScreens.int(json["watch_rule"]?["absences"])
            watchDays = StudentRecordsScreens.int(json["watch_rule"]?["days"])
            changes = StudentRecordsScreens.rows(json["changes"]).map { c in
                Change(student: StudentRecordsScreens.text(c["student"]) ?? "", at: StudentRecordsScreens.text(c["at"]),
                       what: "\(StudentRecordsScreens.day(StudentRecordsScreens.text(c["day"]))): \(StudentRecordsScreens.text(c["old"]) ?? "present") to \(StudentRecordsScreens.text(c["new"]) ?? "present")",
                       reason: StudentRecordsScreens.text(c["reason"]) ?? "", by: StudentRecordsScreens.text(c["by"]))
            }
            students = StudentRecordsScreens.picks(json["students"])
        }

        public var enrolled: Int { campuses.reduce(0) { $0 + $1.enrolled } }
        public var absent: Int { campuses.reduce(0) { $0 + $1.absent } }
        public var tardy: Int { campuses.reduce(0) { $0 + $1.tardy } }
        public var rollsDue: Int { campuses.reduce(0) { $0 + $1.rollsDue } }

        /// "97.5% present", as the website rounds it, or "" with nobody enrolled.
        public var presentWords: String {
            guard enrolled > 0 else { return "" }
            let pct = (1 - Double(absent) / Double(enrolled)) * 1000
            return "\(StudentRecordsScreens.figure(pct.rounded() / 10))% present"
        }

        /// The choices for a mark: Present (no code), then the district's codes.
        public var markOptions: [Option] { [Option("", "Present")] + codes.map { Option($0.code, "\($0.code) \($0.label)") } }

        public var nextWords: String {
            var out: [String] = []
            let mine = myClasses.filter { !$0.taken }.count
            if mine > 0 { out.append("\(StudentRecordsScreens.count(mine, "of your rolls is", "of your rolls are")) not taken.") }
            if canManage {
                if rollsDue > 0 { out.append("\(StudentRecordsScreens.count(rollsDue, "roll is", "rolls are")) not taken across your campuses.") }
                if !notes.isEmpty { out.append("\(StudentRecordsScreens.count(notes.count, "absence note waits", "absence notes wait")) for a decision.") }
                if !watch.isEmpty { out.append("\(StudentRecordsScreens.count(watch.count, "student is", "students are")) on the watch list.") }
            }
            return out.isEmpty ? "Every roll is in and nothing is waiting." : out.joined(separator: " ")
        }

        public var officialWords: String {
            "The official record is the office's entry, or else the mark from "
                + (officialPeriod.map { "period \($0)" } ?? "the official period (not set: only office entries count)")
                + ". The state's snapshot rule is not built in: pause and confirm."
        }
    }

    public struct RollStudent: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var code: String?
        public var office: String?
    }

    public struct Roll: Sendable, Equatable {
        public var allowed: Bool
        public var className: String
        public var period: String?
        public var day: String
        public var schoolDay: Bool
        public var takenAt: String?
        public var takenBy: String?
        public var codes: [Code]
        public var students: [RollStudent]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            className = StudentRecordsScreens.text(json["class"]) ?? "Class"
            period = StudentRecordsScreens.text(json["period"])
            day = StudentRecordsScreens.text(json["day"]) ?? ""
            schoolDay = StudentRecordsScreens.flag(json["school_day"])
            takenAt = StudentRecordsScreens.text(json["taken"]?["at"])
            takenBy = StudentRecordsScreens.text(json["taken"]?["by"])
            codes = StudentRecordsScreens.codes(json["codes"])
            students = StudentRecordsScreens.rows(json["students"]).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["id"]) else { return nil }
                return RollStudent(id: id, name: StudentRecordsScreens.text(s["name"]) ?? "", code: StudentRecordsScreens.text(s["code"]),
                                   office: StudentRecordsScreens.text(s["office"]))
            }
        }

        /// Each student's mark as the roll opens: the code already taken, or present.
        public var marks: [String: String] {
            Dictionary(uniqueKeysWithValues: students.map { ($0.id, $0.code ?? "") })
        }

        public var markOptions: [Option] { [Option("", "Present")] + codes.map { Option($0.code, "\($0.code) \($0.label)") } }

        public var takenWords: String {
            guard let takenAt else { return "Mark only who is absent or late. Everyone else is present." }
            return "Mark only who is absent or late. Everyone else is present. Taken \(StudentRecordsScreens.moment(takenAt)) by \(takenBy ?? "someone")."
        }
    }

    /// take_attendance's arguments: only the students marked absent or late, as the website sends them.
    public static func rollArgs(classID: String, day: String, marks: [String: String]) -> JSONValue {
        let marked: [JSONValue] = marks.keys.sorted().compactMap { student in
            guard let code = marks[student], !code.isEmpty else { return nil }
            return JSONValue.object(["student": .string(student), "code": .string(code)])
        }
        return .object(["p_class": .string(classID), "p_day": .string(day), "p_marks": .array(marked)])
    }

    /// The office's entry or correction for one student, or (no student) daily attendance for anyone.
    public static func correctForm(_ a: AttendanceScreen, student: String? = nil, name: String? = nil) -> Form {
        var fields: [Field] = []
        if student == nil { fields.append(Field("student", "Student", .choice(a.students), required: true)) }
        fields.append(Field("code", "Official record", .choice(a.codes.map { Option($0.code, "\($0.code) \($0.label)") }),
                            help: "Leave it blank for present."))
        fields.append(Field("reason", "Why", .longText, required: true, help: "Kept with the change."))
        return Form(name.map { "Correct: \($0)" } ?? "Enter daily attendance", intro: "For \(StudentRecordsScreens.day(a.day)).", fields: fields,
                    steps: { v in
                        [Step(.correct_attendance, .object(["p_student": student.map { JSONValue.string($0) } ?? opt(v, "student"), "p_day": str(a.day),
                                                            "p_code": .string(answer(v, "code") ?? ""), "p_reason": opt(v, "reason")]))]
                    })
    }

    public static func noteForm(_ n: AbsenceNote, accept: Bool) -> Form {
        Form(accept ? "Accept the note" : "Don't accept the note",
             intro: "\(n.student), \(n.days)\(n.by.map { ", from \($0)" } ?? "").",
             submit: accept ? "Accept" : "Don't accept",
             confirm: accept ? "Each school day in the note is marked with the district's excused code." : nil,
             steps: one(.decide_absence_note, ["p_id": str(n.id), "p_accept": .bool(accept)]), done: { _ in "Decided." })
    }

    public static func attendanceCodeForm() -> Form {
        Form("Add an attendance code",
             fields: [Field("code", "Code", required: true), Field("label", "Label", required: true),
                      Field("kind", "Kind", .choice([Option("absent", "Absent"), Option("tardy", "Tardy"), Option("present", "Present, not in class")]), required: true),
                      Field("excused", "Excused", noYes, required: true, value: "No"), Field("state", "State code", help: "Leave blank if not confirmed.")],
             submit: "Add",
             steps: { v in
                 [Step(.save_attendance_code, .object(["p_code": opt(v, "code"), "p_label": opt(v, "label"), "p_kind": opt(v, "kind"),
                                                       "p_excused": .bool(answer(v, "excused") == "Yes"), "p_state_code": opt(v, "state")]))]
             }, done: { _ in "Added." })
    }

    // MARK: - Scheduling

    public struct ClassSection: Sendable, Equatable, Identifiable {
        public var id: String
        public var campus: String
        public var course: String
        public var section: String
        public var period: String
        public var teacher: String?
        public var room: String?
        public var seats: Int
        public var filled: Int
        public var status: String
        public var campusID: String = ""
        public var courseID: String?
        public var teacherID: String?
        public var termID: String?
        public var term: String?
        public var full: Bool { filled >= seats && seats > 0 }
        public var label: String { "\(course) · P\(period) · sec \(section) (\(filled)/\(seats))" }
        public var seatsWords: String { "Period \(period)" + (term.map { ", \($0)" } ?? "") + " · \(filled) of \(seats) seats" + (full ? " · full" : "") }
        public var more: String {
            [teacher ?? "No teacher of record yet", room.map { "Room \($0)" }, campus, status].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Demand: Sendable, Equatable, Identifiable {
        public var course: String
        public var requests: Int
        public var sections: Int
        public var seats: Int
        public var short: Int
        public var id: String { course }
    }

    public struct Unfilled: Sendable, Equatable, Identifiable {
        public var student: String
        public var course: String
        public var why: String
        public var id: String { student + course }
    }

    public struct ScheduleScreen: Sendable, Equatable {
        public var allowed: Bool
        public var yearID: String?
        public var yearName: String?
        public var years: [Option]
        public var campuses: [Option]
        public var sections: [ClassSection]
        public var demand: [Demand]
        public var unfilled: [Unfilled]
        public var changes: [Change]
        public var courses: [Option]
        public var teachers: [Option]
        public var students: [Option]
        /// Teaching and Learning is off here (0530), so publishing makes the classes and courses are added here.
        public var alone: Bool
        public var canAddCourse: Bool
        public var canTerms: Bool
        public var terms: [Term]
        public var clashes: [Clash]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            alone = StudentRecordsScreens.flag(json["alone"])
            canAddCourse = StudentRecordsScreens.flag(json["can_add_course"])
            yearID = StudentRecordsScreens.id(json["year"]?["id"])
            yearName = StudentRecordsScreens.text(json["year"]?["name"])
            years = StudentRecordsScreens.picks(json["years"])
            let camps = StudentRecordsScreens.picks(json["campuses"])
            campuses = camps
            let names = Dictionary(camps.map { ($0.value, $0.label) }, uniquingKeysWith: { a, _ in a })
            sections = StudentRecordsScreens.rows(json["sections"]).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["id"]) else { return nil }
                let campus = StudentRecordsScreens.id(s["campus"]) ?? ""
                return ClassSection(id: id, campus: names[campus] ?? "", course: StudentRecordsScreens.text(s["course"]) ?? "Course",
                               section: StudentRecordsScreens.text(s["section"]) ?? "", period: StudentRecordsScreens.text(s["period"]) ?? "",
                               teacher: StudentRecordsScreens.text(s["teacher"]), room: StudentRecordsScreens.text(s["room"]),
                               seats: StudentRecordsScreens.int(s["seats"]), filled: StudentRecordsScreens.int(s["filled"]),
                               status: StudentRecordsScreens.text(s["status"]) ?? "", campusID: campus, courseID: StudentRecordsScreens.id(s["course_id"]),
                               teacherID: StudentRecordsScreens.id(s["teacher_id"]), termID: StudentRecordsScreens.id(s["term_id"]),
                               term: StudentRecordsScreens.text(s["term"]))
            }
            canTerms = StudentRecordsScreens.flag(json["can_terms"])
            terms = StudentRecordsScreens.rows(json["terms"]).compactMap { t in
                guard let id = StudentRecordsScreens.id(t["id"]) else { return nil }
                return Term(id: id, name: StudentRecordsScreens.text(t["name"]) ?? "Term", startsOn: StudentRecordsScreens.text(t["starts_on"]),
                            endsOn: StudentRecordsScreens.text(t["ends_on"]), sections: StudentRecordsScreens.int(t["sections"]))
            }
            clashes = StudentRecordsScreens.rows(json["clashes"]).map { c in
                Clash(what: StudentRecordsScreens.text(c["what"]) ?? "", kind: StudentRecordsScreens.text(c["kind"]) ?? "", period: StudentRecordsScreens.text(c["period"]) ?? "",
                      one: StudentRecordsScreens.text(c["one"]) ?? "", two: StudentRecordsScreens.text(c["two"]) ?? "")
            }
            demand = StudentRecordsScreens.rows(json["demand"]).map { d in
                Demand(course: StudentRecordsScreens.text(d["course"]) ?? "", requests: StudentRecordsScreens.int(d["requests"]),
                       sections: StudentRecordsScreens.int(d["sections"]), seats: StudentRecordsScreens.int(d["seats"]), short: StudentRecordsScreens.int(d["short"]))
            }
            unfilled = StudentRecordsScreens.rows(json["unfilled"]).map { u in
                Unfilled(student: StudentRecordsScreens.text(u["student"]) ?? "", course: StudentRecordsScreens.text(u["course"]) ?? "",
                         why: StudentRecordsScreens.text(u["why"]) ?? "")
            }
            changes = StudentRecordsScreens.rows(json["changes"]).map { c in
                let from = StudentRecordsScreens.text(c["from"]) ?? "nothing"
                let to = StudentRecordsScreens.text(c["to"]) ?? "nothing"
                return Change(student: StudentRecordsScreens.text(c["student"]) ?? "", at: StudentRecordsScreens.text(c["at"]), what: "\(from) to \(to)",
                              reason: StudentRecordsScreens.text(c["reason"]) ?? "", by: StudentRecordsScreens.text(c["by"]))
            }
            courses = StudentRecordsScreens.picks(json["courses"])
            teachers = StudentRecordsScreens.picks(json["teachers"])
            students = StudentRecordsScreens.picks(json["students"])
        }

        public var draft: Int { sections.filter { $0.status == "Draft" }.count }
        public var filledSeats: Int { sections.reduce(0) { $0 + $1.filled } }
        public var seats: Int { sections.reduce(0) { $0 + $1.seats } }
        public var short: Int { demand.filter { $0.short > 0 }.count }

        public var nextWords: String {
            guard yearID != nil else { return "Set up the school year first, under Enrollment." }
            var out: [String] = []
            if !clashes.isEmpty { out.append("\(StudentRecordsScreens.count(clashes.count, "double booking", "double bookings")) to sort out.") }
            if !unfilled.isEmpty { out.append("\(StudentRecordsScreens.count(unfilled.count, "request is", "requests are")) unfilled.") }
            if short > 0 { out.append("\(StudentRecordsScreens.count(short, "course is", "courses are")) short of seats.") }
            if draft > 0 { out.append("\(StudentRecordsScreens.count(draft, "section is", "sections are")) not yet published to Teaching and Learning.") }
            return out.isEmpty ? "Every first-choice request is scheduled and every section is published." : out.joined(separator: " ")
        }
    }

    public static func runSchedulerForm(_ s: ScheduleScreen) -> Form {
        Form("Run the scheduler", intro: "It fills first choices first, keeps sections balanced, and never moves a student who is already seated.",
             fields: [Field("campus", "Campus", .choice(s.campuses), required: true)], submit: "Run",
             steps: { v in [Step(.run_scheduler, .object(["p_year": SafetyScreens.opt(s.yearID), "p_campus": opt(v, "campus")]))] },
             done: { reply in "\(int(reply["placed"])) placed, \(int(reply["unfilled"])) unfilled." })
    }

    public static func publishForm(_ s: ScheduleScreen) -> Form {
        Form("Publish the schedule", intro: "Teachers see their classes and rosters once it is published.",
             fields: [Field("campus", "Campus", .choice(s.campuses), required: true)], submit: "Publish",
             confirm: s.alone ? "This makes the classes, so teachers can take roll and enter grades." : "Classes, teachers and rosters are sent to Teaching and Learning.",
             steps: { v in [Step(.publish_schedule, .object(["p_year": SafetyScreens.opt(s.yearID), "p_campus": opt(v, "campus")]))] },
             done: { reply in
                 let sections = int(reply["sections"])
                 return flag(reply["alone"]) ? "\(sections) sections published. Teachers can take roll in them now." : "\(sections) sections sent to Teaching and Learning."
             })
    }

    public static func sectionForm(_ s: ScheduleScreen, _ x: ClassSection? = nil) -> Form {
        var fields = [Field("campus", "Campus", .choice(s.campuses), required: true, value: x?.campusID), Field("course", "Course", .choice(s.courses), required: true, value: x?.courseID),
                      Field("section", "Section", required: true, help: "Such as 01.", value: x?.section), Field("period", "Period", required: true, value: x?.period)]
        if !s.terms.isEmpty { fields.append(Field("term", "When", .choice(s.terms.map { Option($0.id, $0.name) }), help: "Leave it for a class that runs all year.", value: x?.termID)) }
        fields += [Field("teacher", "Teacher of record", .choice(s.teachers), help: "Leave it to decide later.", value: x?.teacherID), Field("room", "Room", value: x?.room),
                   Field("seats", "Seats", .number, value: x.map { "\($0.seats)" })]
        return Form(x.map { "Change \($0.course) section \($0.section)" } ?? "Add a section", fields: fields, submit: x == nil ? "Add" : "Save",
                    steps: { v in
                        [Step(.save_schedule_section, .object(["p_year": SafetyScreens.opt(s.yearID), "p_campus": opt(v, "campus"), "p_course": opt(v, "course"),
                                                               "p_section": opt(v, "section"), "p_period": opt(v, "period"), "p_teacher": opt(v, "teacher"),
                                                               "p_room": opt(v, "room"), "p_seats": whole(v, "seats"), "p_id": SafetyScreens.opt(x?.id), "p_term": opt(v, "term")]))]
                    }, done: { _ in x == nil ? "Added." : "Saved." })
    }

    public static func courseRequestForm(_ s: ScheduleScreen) -> Form {
        Form("Add a course request",
             fields: [Field("student", "Student", .choice(s.students), required: true), Field("course", "Course", .choice(s.courses), required: true),
                      Field("priority", "Priority", .number, required: true, value: "1"), Field("alt", "Alternate", noYes, required: true, value: "No")],
             submit: "Add",
             steps: { v in
                 [Step(.save_course_request, .object(["p_student": opt(v, "student"), "p_course": opt(v, "course"),
                                                      "p_priority": .number(Double(SafetyScreens.wholeNumber(answer(v, "priority")) ?? 1)),
                                                      "p_alternate": .bool(answer(v, "alt") == "Yes")]))]
             }, done: { _ in "Added." })
    }

    public static func changeScheduleForm(_ s: ScheduleScreen) -> Form {
        let secs = s.sections.map { Option($0.id, $0.label) }
        return Form("Change a schedule",
                    fields: [Field("student", "Student", .choice(s.students), required: true), Field("from", "Leave", .choice(secs)),
                             Field("to", "Join", .choice(secs)), Field("reason", "Why", .longText, required: true)],
                    submit: "Change",
                    steps: { v in
                        guard answer(v, "from") != nil || answer(v, "to") != nil else { return nil }
                        return [Step(.change_schedule, .object(["p_student": opt(v, "student"), "p_from": opt(v, "from"), "p_to": opt(v, "to"), "p_reason": opt(v, "reason")]))]
                    }, done: { reply in text(reply["note"]) ?? "Changed." })
    }

    // MARK: - Report cards

    public struct Period: Sendable, Equatable, Identifiable {
        public var id: String
        public var seq: Int
        public var name: String
        public var startsOn: String?
        public var endsOn: String?
        public var status: String
        public var posted: Int
    }

    public struct GradeClass: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var students: Int
        public var posted: Int
        public var teacher: String?
        public var campus: String?
        /// The class list during the open period, with each comment already written.
        public var kids: [EnterClass.Student] = []
        public var postedWords: String {
            posted >= students && students > 0 ? "All posted" : posted > 0 ? "\(posted) of \(students) posted" : "Not posted"
        }
    }

    public struct Failing: Sendable, Equatable, Identifiable {
        public var id: String
        public var studentID: String
        public var student: String
        public var course: String
        public var teacher: String?
        public var grade: Double?
    }

    public struct GradesScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canManage: Bool
        public var canSetup: Bool
        public var passing: Double
        public var year: String?
        public var yearName: String?
        public var periods: [Period]
        public var openID: String?
        public var openName: String?
        public var myClasses: [GradeClass]
        public var classes: [GradeClass]
        public var failing: [Failing]
        public var lastPeriod: String?
        public var changes: [Change]
        public var plans: [String]
        public var requirements: [(plan: String, subject: String, credits: Double, basis: String?)]
        public var campuses: [Option]
        public var students: [Option]
        /// False when Teaching and Learning is off (0530): with no gradebook, a class's grades are typed here.
        public var gradebook: Bool
        public var toEnter: [EnterClass]
        public var courses: [Option]
        /// Each student by the district's own number, which enter_period_grade takes.
        public var studentNumbers: [Option]
        /// Each course's extra points in the weighted average, for whoever sets them.
        public var weights: CourseWeights?

        public static func == (a: GradesScreen, b: GradesScreen) -> Bool {
            a.periods == b.periods && a.myClasses == b.myClasses && a.failing == b.failing && a.openID == b.openID && a.canManage == b.canManage
                && a.toEnter == b.toEnter && a.weights == b.weights
        }

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            canSetup = StudentRecordsScreens.flag(json["can_setup"])
            passing = StudentRecordsScreens.number(json["passing"]) ?? 70
            year = StudentRecordsScreens.id(json["year"])
            yearName = StudentRecordsScreens.text(json["year_name"])
            periods = StudentRecordsScreens.rows(json["periods"]).compactMap { p in
                guard let id = StudentRecordsScreens.id(p["id"]) else { return nil }
                return Period(id: id, seq: StudentRecordsScreens.int(p["seq"]), name: StudentRecordsScreens.text(p["name"]) ?? "",
                              startsOn: StudentRecordsScreens.text(p["starts_on"]), endsOn: StudentRecordsScreens.text(p["ends_on"]),
                              status: StudentRecordsScreens.text(p["status"]) ?? "", posted: StudentRecordsScreens.int(p["posted"]))
            }
            openID = StudentRecordsScreens.id(json["open"]?["id"])
            openName = StudentRecordsScreens.text(json["open"]?["name"])
            myClasses = StudentRecordsScreens.rows(json["my_classes"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return GradeClass(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "Class", students: StudentRecordsScreens.int(c["students"]),
                                  posted: StudentRecordsScreens.int(c["posted"]), teacher: nil, campus: nil,
                                  kids: EnterClass.students(c["kids"]))
            }
            classes = StudentRecordsScreens.rows(json["classes"]).enumerated().map { n, c in
                GradeClass(id: "\(n)", name: StudentRecordsScreens.text(c["name"]) ?? "Class", students: StudentRecordsScreens.int(c["students"]),
                           posted: StudentRecordsScreens.int(c["posted"]), teacher: StudentRecordsScreens.text(c["teacher"]), campus: StudentRecordsScreens.text(c["campus"]))
            }
            failing = StudentRecordsScreens.rows(json["failing"]).compactMap { x in
                guard let id = StudentRecordsScreens.id(x["id"]) else { return nil }
                return Failing(id: id, studentID: StudentRecordsScreens.id(x["student_id"]) ?? "", student: StudentRecordsScreens.text(x["student"]) ?? "",
                               course: StudentRecordsScreens.text(x["course"]) ?? "", teacher: StudentRecordsScreens.text(x["teacher"]),
                               grade: StudentRecordsScreens.number(x["grade"]))
            }
            lastPeriod = StudentRecordsScreens.text(json["last_period"])
            changes = StudentRecordsScreens.rows(json["changes"]).map { c in
                let old = StudentRecordsScreens.number(c["old"]).map { StudentRecordsScreens.figure($0) } ?? "none"
                let new = StudentRecordsScreens.number(c["new"]).map { StudentRecordsScreens.figure($0) } ?? "none"
                let course = StudentRecordsScreens.text(c["course"]).map { "\($0): " } ?? ""
                return Change(student: StudentRecordsScreens.text(c["student"]) ?? "", at: StudentRecordsScreens.text(c["at"]), what: "\(course)\(old) to \(new)",
                              reason: StudentRecordsScreens.text(c["reason"]) ?? "", by: StudentRecordsScreens.text(c["by"]))
            }
            let reqs: [(plan: String, subject: String, credits: Double, basis: String?)] = StudentRecordsScreens.rows(json["requirements"]).map { q in
                (plan: StudentRecordsScreens.text(q["plan"]) ?? "", subject: StudentRecordsScreens.text(q["subject"]) ?? "",
                 credits: StudentRecordsScreens.number(q["credits"]) ?? 0, basis: StudentRecordsScreens.text(q["basis"]))
            }
            requirements = reqs
            var seen: [String] = []
            for q in reqs where !seen.contains(q.plan) { seen.append(q.plan) }
            plans = seen
            campuses = StudentRecordsScreens.picks(json["campuses"])
            students = StudentRecordsScreens.picks(json["students"])
            gradebook = json["gradebook"]?.bool ?? true
            toEnter = StudentRecordsScreens.rows(json["to_enter"]).compactMap(EnterClass.init(json:))
            courses = StudentRecordsScreens.picks(json["courses"])
            weights = json["weights"].flatMap(CourseWeights.init(json:))
            studentNumbers = StudentRecordsScreens.rows(json["students"]).compactMap { s in
                StudentRecordsScreens.text(s["number"]).map { Option($0, StudentRecordsScreens.text(s["name"]) ?? $0) }
            }
        }

        public var nextWords: String {
            if periods.isEmpty { return "No grading periods for \(yearName ?? "the current year") yet." }
            var out: [String] = []
            if let openName {
                let due = myClasses.filter { $0.posted == 0 }.count
                if due > 0 { out.append("\(StudentRecordsScreens.count(due, "of your classes has", "of your classes have")) no grades posted for \(openName).") }
                if canManage {
                    let left = classes.filter { $0.posted < $0.students }.count
                    if left > 0 { out.append("\(StudentRecordsScreens.count(left, "class is", "classes are")) still posting for \(openName).") }
                }
            } else {
                out.append("No grading period is open for posting.")
            }
            if canManage && !failing.isEmpty { out.append("\(StudentRecordsScreens.count(failing.count, "grade is", "grades are")) below passing.") }
            return out.isEmpty ? "Every class has posted." : out.joined(separator: " ")
        }

        public var passingWords: String { "Passing is \(StudentRecordsScreens.figure(passing)), from the district's grading policy." }
    }

    public static func postForm(_ c: GradeClass, _ g: GradesScreen) -> Form? {
        guard let open = g.openID else { return nil }
        let comments: [Field] = c.kids.map { (s: EnterClass.Student) -> Field in
            let posted: String = s.grade.map { ", posted \(figure($0))" } ?? ""
            return Field(s.id, s.name + posted, .longText, value: s.comment ?? "")
        }
        return Form(c.posted > 0 ? "Post again: \(c.name)" : "Post grades: \(c.name)",
                    intro: "Posting copies each student's average for the work due in \(g.openName ?? "the open period") from your gradebook. You can post again until the period closes. A comment is up to you: families read it on the report card.",
                    fields: comments,
                    submit: c.posted > 0 ? "Post again" : "Post grades",
                    steps: { v in
                        // every comment is sent as it stands, so one that is cleared comes off the report card
                        var said: [String: JSONValue] = [:]
                        for s in c.kids { said[s.id] = .string(answer(v, s.id) ?? "") }
                        return [Step(.post_class_grades, .object(["p_class": str(c.id), "p_period": str(open), "p_comments": .object(said)]))]
                    },
                    done: { reply in
                        let ungraded = int(reply["ungraded"])
                        return "\(int(reply["posted"])) posted" + (ungraded > 0 ? ", \(ungraded) with no grade yet." : ".")
                    })
    }

    /// Open, close or reopen a period: the next step the website offers for its status.
    public static func periodForm(_ p: Period) -> Form {
        let next = p.status == "Open" ? "Closed" : "Open"
        let title = p.status == "Upcoming" ? "Open for posting" : p.status == "Open" ? "Close and send report cards" : "Reopen"
        return Form("\(title): \(p.name)", submit: title,
                    confirm: next == "Closed" ? "Families see the report cards in the family portal once the period closes." : nil,
                    steps: one(.set_grading_period_status, ["p_id": str(p.id), "p_status": str(next)]),
                    done: { _ in next == "Closed" ? "Closed. Families can see report cards." : "Open for posting." })
    }

    public static func addPeriodForm(_ g: GradesScreen) -> Form {
        Form("Add a grading period",
             fields: [Field("seq", "Order", .number, required: true, value: "\(g.periods.count + 1)"), Field("name", "Name", required: true),
                      Field("s", "First day", .date, required: true), Field("e", "Last day", .date, required: true)],
             submit: "Add",
             steps: { v in
                 [Step(.save_grading_period, .object(["p_year": SafetyScreens.opt(g.year), "p_seq": whole(v, "seq"), "p_name": opt(v, "name"),
                                                      "p_starts": opt(v, "s"), "p_ends": opt(v, "e")]))]
             }, done: { _ in "Added." })
    }

    public static func finalizeYearForm(_ g: GradesScreen) -> Form {
        Form("Finalize the year", intro: "Averages each course's period grades and awards credit at or above passing. Every period must be closed.",
             fields: [Field("campus", "Campus", .choice(g.campuses), required: true)], submit: "Finalize",
             confirm: "Final grades and credit are written to each student's transcript.",
             steps: { v in [Step(.finalize_year_grades, .object(["p_year": SafetyScreens.opt(g.year), "p_campus": opt(v, "campus")]))] },
             done: { reply in "\(int(reply["entries"])) final grades written to transcripts." })
    }

    public static func changeGradeForm(_ f: Failing) -> Form {
        Form("Change a posted grade", intro: "\(f.student), \(f.course). Whoever posted a grade can't change it. The reason is kept.",
             fields: [Field("grade", "New grade (was \(f.grade.map { StudentRecordsScreens.figure($0) } ?? "none"))", .number, required: true),
                      Field("reason", "Why", .longText, required: true)],
             submit: "Change",
             steps: { v in
                 let grade = decimal(v, "grade")
                 guard !grade.isNull else { return nil }
                 return [Step(.change_posted_grade, .object(["p_id": str(f.id), "p_grade": grade, "p_reason": opt(v, "reason")]))]
             }, done: { _ in "Changed." })
    }

    public static func graduationRequirementForm() -> Form {
        Form("Add a graduation requirement",
             fields: [Field("plan", "Plan", required: true), Field("subject", "Subject", required: true, help: "Matches the subject on the course."),
                      Field("credits", "Credits", .number, required: true), Field("basis", "Law or policy behind it", .longText)],
             submit: "Add",
             steps: { v in
                 let credits = decimal(v, "credits")
                 guard !credits.isNull else { return nil }
                 return [Step(.save_graduation_requirement, .object(["p_plan": opt(v, "plan"), "p_subject": opt(v, "subject"), "p_credits": credits, "p_basis": opt(v, "basis")]))]
             }, done: { _ in "Added." })
    }

    public static func gradPlanForm(_ g: GradesScreen) -> Form {
        Form("Put a student on a plan",
             fields: [Field("student", "Student", .choice(g.students), required: true), Field("plan", "Plan", .choice(g.plans.map { Option($0) }), required: true)],
             steps: { v in [Step(.set_student_grad_plan, .object(["p_student": opt(v, "student"), "p_plan": opt(v, "plan")]))] })
    }

    public static func transferCreditForm(_ g: GradesScreen) -> Form {
        Form("Enter transfer credit",
             fields: [Field("student", "Student", .choice(g.students), required: true), Field("school", "School", required: true),
                      Field("year", "School year", required: true, help: "Such as 2025-26."), Field("title", "Course", required: true),
                      Field("subject", "Subject"), Field("grade", "Grade", .number), Field("credit", "Credit", .number, required: true)],
             submit: "Add",
             steps: { v in
                 let credit = decimal(v, "credit")
                 guard !credit.isNull else { return nil }
                 return [Step(.add_transfer_credit, .object(["p_student": opt(v, "student"), "p_year_name": opt(v, "year"), "p_school": opt(v, "school"),
                                                             "p_course_title": opt(v, "title"), "p_subject": opt(v, "subject"), "p_grade": decimal(v, "grade"),
                                                             "p_credit": credit]))]
             }, done: { _ in "Added." })
    }

    public struct TranscriptEntry: Sendable, Equatable, Identifiable {
        public var title: String
        public var grade: Double?
        public var attempted: Double
        public var earned: Double
        public var transferFrom: String?
        public var mark: String?
        public var term: String?
        public var id: String { title + (term ?? "") + "\(attempted)" + (transferFrom ?? "") }
        public var line: String {
            (term.map { "\($0) · " } ?? "") + "\(grade.map { StudentRecordsScreens.figure($0) } ?? mark ?? "No grade") · \(StudentRecordsScreens.figure(earned)) of \(StudentRecordsScreens.figure(attempted)) credit"
                + (transferFrom.map { " · from \($0)" } ?? "")
        }
    }

    public struct Transcript: Sendable, Equatable {
        public var allowed: Bool
        public var name: String
        public var number: String?
        public var campus: String?
        public var grade: String?
        public var years: [(year: String, entries: [TranscriptEntry])]
        public var average: Double?
        public var weighted: Double?
        public var creditsAttempted: Double
        public var creditsEarned: Double
        public var rank: (rank: Int, of: Int)?
        public var plan: String?
        public var planSubjects: [(subject: String, earned: Double, required: Double)]

        public static func == (a: Transcript, b: Transcript) -> Bool {
            a.name == b.name && a.average == b.average && a.creditsEarned == b.creditsEarned && a.plan == b.plan && a.allowed == b.allowed
        }

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            name = StudentRecordsScreens.text(json["student"]?["name"]) ?? "Student"
            number = StudentRecordsScreens.text(json["student"]?["number"])
            campus = StudentRecordsScreens.text(json["student"]?["campus"])
            grade = StudentRecordsScreens.text(json["student"]?["grade"])
            years = StudentRecordsScreens.rows(json["years"]).map { y in
                (year: StudentRecordsScreens.text(y["year"]) ?? "",
                 entries: StudentRecordsScreens.rows(y["entries"]).map { e in
                     TranscriptEntry(title: StudentRecordsScreens.text(e["title"]) ?? "Course", grade: StudentRecordsScreens.number(e["grade"]),
                                     attempted: StudentRecordsScreens.number(e["attempted"]) ?? 0, earned: StudentRecordsScreens.number(e["earned"]) ?? 0,
                                     transferFrom: StudentRecordsScreens.text(e["source"]) == "transfer" ? (StudentRecordsScreens.text(e["school"]) ?? "Transfer") : nil,
                                     mark: StudentRecordsScreens.text(e["mark"]), term: StudentRecordsScreens.text(e["term"]))
                 })
            }
            average = StudentRecordsScreens.number(json["gpa"]?["average"])
            weighted = StudentRecordsScreens.number(json["gpa"]?["weighted"])
            creditsAttempted = StudentRecordsScreens.number(json["gpa"]?["credits_attempted"]) ?? 0
            creditsEarned = StudentRecordsScreens.number(json["gpa"]?["credits_earned"]) ?? 0
            if let r = json["rank"], !r.isNull { rank = (rank: StudentRecordsScreens.int(r["rank"]), of: StudentRecordsScreens.int(r["of"])) } else { rank = nil }
            plan = StudentRecordsScreens.text(json["plan"]?["plan"])
            planSubjects = StudentRecordsScreens.rows(json["plan"]?["subjects"]).map { q in
                (subject: StudentRecordsScreens.text(q["subject"]) ?? "", earned: StudentRecordsScreens.number(q["earned"]) ?? 0,
                 required: StudentRecordsScreens.number(q["required"]) ?? 0)
            }
        }

        /// "Average 88.5 · Weighted 90.1 · 6 of 7 credits · Rank 3 of 40".
        public var summary: String {
            var out = ["Average \(average.map { StudentRecordsScreens.figure($0) } ?? "none")"]
            if let weighted { out.append("Weighted \(StudentRecordsScreens.figure(weighted))") }
            out.append("\(StudentRecordsScreens.figure(creditsEarned)) of \(StudentRecordsScreens.figure(creditsAttempted)) credits")
            if let rank { out.append("Rank \(rank.rank) of \(rank.of)") }
            return out.joined(separator: " · ")
        }
    }

    // MARK: - Discipline

    public struct Incident: Sendable, Equatable, Identifiable {
        public var id: String
        public var occurredAt: String?
        public var campus: String?
        public var status: String
        public var behavior: String?
        public var students: Int
        public var actions: Int
        public var noticeDue: Int
        public var reportedBy: String?
        public var when: String { "\(status) · \(StudentRecordsScreens.moment(occurredAt))" + (noticeDue > 0 ? " · notice due" : "") }
        public var more: String {
            [campus, "\(students) students", "\(actions) actions", reportedBy.map { "filed by \($0)" }].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct Referral: Sendable, Equatable, Identifiable {
        public var occurredAt: String?
        public var filed: String?
        public var status: String
        public var id: String { (filed ?? "") + (occurredAt ?? "") }
    }

    public struct Restraint: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var occurredAt: String?
        public var kind: String
        public var minutes: Int?
        public var parentNotifiedOn: String?
        public var writtenNoticeOn: String?
        public var kindWords: String { kind == "restraint" ? "Restraint" : "Time-out" }
        public var detail: String { "\(kindWords) · \(StudentRecordsScreens.moment(occurredAt))" + (minutes.map { " · \($0) minutes" } ?? "") }
        public var notices: String {
            let told = parentNotifiedOn.map { StudentRecordsScreens.day($0) } ?? "not recorded"
            let written = writtenNoticeOn.map { StudentRecordsScreens.day($0) } ?? "not recorded"
            return "Parent told: \(told) · written notice: \(written)"
        }
    }

    public struct DisciplineScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canManage: Bool
        public var canCodes: Bool
        public var watchDays: Double
        public var codes: [Code]
        public var campuses: [Option]
        public var students: [Option]
        public var mine: [Referral]
        public var incidents: [Incident]
        public var byBehavior: [Demand]
        public var removals: [Watch]
        public var restraints: [Restraint]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            canCodes = StudentRecordsScreens.flag(json["can_codes"])
            watchDays = StudentRecordsScreens.number(json["watch_days"]) ?? 5
            codes = StudentRecordsScreens.codes(json["codes"])
            campuses = StudentRecordsScreens.picks(json["campuses"])
            students = StudentRecordsScreens.picks(json["students"])
            mine = StudentRecordsScreens.rows(json["mine"]).map { m in
                Referral(occurredAt: StudentRecordsScreens.text(m["occurred_at"]), filed: StudentRecordsScreens.text(m["filed"]),
                         status: StudentRecordsScreens.text(m["status"]) ?? "")
            }
            incidents = StudentRecordsScreens.rows(json["incidents"]).compactMap { i in
                guard let id = StudentRecordsScreens.id(i["id"]) else { return nil }
                return Incident(id: id, occurredAt: StudentRecordsScreens.text(i["occurred_at"]), campus: StudentRecordsScreens.text(i["campus"]),
                                status: StudentRecordsScreens.text(i["status"]) ?? "", behavior: StudentRecordsScreens.text(i["behavior"]),
                                students: StudentRecordsScreens.int(i["students"]), actions: StudentRecordsScreens.int(i["actions"]),
                                noticeDue: StudentRecordsScreens.int(i["notice_due"]), reportedBy: StudentRecordsScreens.text(i["reported_by"]))
            }
            byBehavior = StudentRecordsScreens.rows(json["by_behavior"]).map { b in
                Demand(course: StudentRecordsScreens.text(b["behavior"]) ?? "", requests: StudentRecordsScreens.int(b["n"]), sections: 0, seats: 0, short: 0)
            }
            removals = StudentRecordsScreens.rows(json["removals"]).map { r in
                Watch(student: StudentRecordsScreens.text(r["student"]) ?? "", name: StudentRecordsScreens.text(r["student"]) ?? "",
                      grade: StudentRecordsScreens.text(r["grade"]), unexcused: StudentRecordsScreens.int(r["days"]), last: nil)
            }
            restraints = StudentRecordsScreens.rows(json["restraints"]).compactMap { r in
                guard let id = StudentRecordsScreens.id(r["id"]) else { return nil }
                return Restraint(id: id, student: StudentRecordsScreens.text(r["student"]) ?? "", occurredAt: StudentRecordsScreens.text(r["occurred_at"]),
                                 kind: StudentRecordsScreens.text(r["kind"]) ?? "", minutes: StudentRecordsScreens.number(r["minutes"]).map { Int($0) },
                                 parentNotifiedOn: StudentRecordsScreens.text(r["parent_notified_on"]), writtenNoticeOn: StudentRecordsScreens.text(r["written_notice_on"]))
            }
        }

        public var behaviors: [Option] { codes.filter { $0.kind == "behavior" }.map { Option($0.code, $0.label) } }
        public var open: Int { incidents.filter { $0.status == "Open" }.count }
        public var noticeDue: Int { incidents.reduce(0) { $0 + $1.noticeDue } }

        public var nextWords: String {
            if !canManage { return "An administrator decides what happens next. You see the status of your referrals, not the decision." }
            var out: [String] = []
            if open > 0 { out.append("\(StudentRecordsScreens.count(open, "incident is", "incidents are")) open.") }
            if noticeDue > 0 { out.append("\(StudentRecordsScreens.count(noticeDue, "action needs", "actions need")) the parent's notice recorded.") }
            let restraintDue = restraints.filter { $0.parentNotifiedOn == nil }.count
            if restraintDue > 0 { out.append("\(StudentRecordsScreens.count(restraintDue, "restraint or time-out has", "restraints or time-outs have")) no parent notice recorded.") }
            return out.isEmpty ? "Nothing is waiting on an administrator." : out.joined(separator: " ")
        }
    }

    /// File a referral, with up to three students: the first is required. The website's list picks many.
    public static func referralForm(_ d: DisciplineScreen) -> Form {
        let fields = [Field("campus", "Campus", .choice(d.campuses), required: true), Field("at", "When", .dateTime, required: true),
                      Field("behavior", "Behavior", .choice(d.behaviors), required: true), Field("location", "Where"),
                      Field("s1", "Student involved", .choice(d.students), required: true), Field("s2", "Another student", .choice(d.students)),
                      Field("s3", "Another student", .choice(d.students)),
                      Field("narrative", "What happened", .longText, required: true, help: "Encrypted. Read only by the administrators who handle discipline.")]
        return Form("File a referral", intro: "Every student must be enrolled at the campus you pick.", fields: fields, submit: "File it",
                    steps: { v in
                        var seen: [String] = []
                        for key in ["s1", "s2", "s3"] { if let s = answer(v, key), !seen.contains(s) { seen.append(s) } }
                        guard !seen.isEmpty else { return nil }
                        let kids: [JSONValue] = seen.map { JSONValue.object(["student": .string($0), "role": .string("involved")]) }
                        return [Step(.report_incident, .object(["p_campus": opt(v, "campus"), "p_occurred_at": opt(v, "at"), "p_behavior": opt(v, "behavior"),
                                                                "p_narrative": opt(v, "narrative"), "p_location": opt(v, "location"), "p_students": .array(kids)]))]
                    }, done: { _ in "Filed. An administrator has been told." })
    }

    public struct IncidentStudent: Sendable, Equatable, Identifiable {
        public var student: String
        public var name: String
        public var grade: String?
        public var role: String
        public var removedDays: Double
        public var id: String { student + role }
        public var roleWords: String {
            switch role {
            case "involved": return "Involved"
            case "harmed": return "Harmed"
            case "witness": return "Witness"
            default: return role
            }
        }
    }

    public struct Action: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var action: String
        public var notes: String?
        public var startsOn: String?
        public var days: Double
        public var parentNotifiedOn: String?
        public var parentNotifiedHow: String?
        /// Who said yes when a limit sent the removal to an office.
        public var approvedBy: String? = nil
    }

    public struct IncidentDetail: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var status: String
        public var occurredAt: String?
        public var location: String?
        public var campus: String?
        public var behavior: String?
        public var reportedBy: String?
        public var mine: Bool
        public var narrative: String?
        public var students: [IncidentStudent]
        public var actions: [Action]
        /// The district's actions, the papers a limit asks for first, removals an office answers, and what is due (0367).
        public var choices: [Option]
        public var papers: [NeededPaper]
        public var waiting: [Removal]
        public var due: [Reminder]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            id = StudentRecordsScreens.id(json["id"]) ?? ""
            status = StudentRecordsScreens.text(json["status"]) ?? ""
            occurredAt = StudentRecordsScreens.text(json["occurred_at"])
            location = StudentRecordsScreens.text(json["location"])
            campus = StudentRecordsScreens.text(json["campus"])
            behavior = StudentRecordsScreens.text(json["behavior"])
            reportedBy = StudentRecordsScreens.text(json["reported_by"])
            mine = StudentRecordsScreens.flag(json["mine"])
            narrative = StudentRecordsScreens.text(json["narrative"])
            students = StudentRecordsScreens.rows(json["students"]).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["student"]) else { return nil }
                return IncidentStudent(student: id, name: StudentRecordsScreens.text(s["name"]) ?? "", grade: StudentRecordsScreens.text(s["grade"]),
                                       role: StudentRecordsScreens.text(s["role"]) ?? "", removedDays: StudentRecordsScreens.number(s["removed_days"]) ?? 0)
            }
            actions = StudentRecordsScreens.rows(json["actions"]).compactMap { a in
                guard let id = StudentRecordsScreens.id(a["id"]) else { return nil }
                return Action(id: id, student: StudentRecordsScreens.text(a["student"]) ?? "", action: StudentRecordsScreens.text(a["action"]) ?? "Action",
                              notes: StudentRecordsScreens.text(a["notes"]), startsOn: StudentRecordsScreens.text(a["starts_on"]),
                              days: StudentRecordsScreens.number(a["days"]) ?? 0, parentNotifiedOn: StudentRecordsScreens.text(a["parent_notified_on"]),
                              parentNotifiedHow: StudentRecordsScreens.text(a["parent_notified_how"]), approvedBy: StudentRecordsScreens.text(a["approved_by"]))
            }
            choices = StudentRecordsScreens.rows(json["choices"]).compactMap { c in
                guard let code = StudentRecordsScreens.text(c["code"]) else { return nil }
                let label = StudentRecordsScreens.text(c["label"]) ?? code
                return Option(code, StudentRecordsScreens.flag(c["removal"]) ? "\(label) (removal)" : label)
            }
            papers = StudentRecordsScreens.rows(json["papers"]).compactMap { p in
                guard let id = StudentRecordsScreens.id(p["id"]) else { return nil }
                return NeededPaper(id: id, label: StudentRecordsScreens.text(p["label"]) ?? "", needs: StudentRecordsScreens.text(p["for"]) ?? "")
            }
            waiting = StudentRecordsScreens.rows(json["waiting"]).compactMap { Removal(json: $0) }
            due = StudentRecordsScreens.rows(json["due"]).compactMap { Reminder(json: $0) }
        }

        /// "Riverbend Elementary · the library · filed by Pat Doe · this opening was logged".
        public var line: String {
            [campus, location, reportedBy.map { "filed by \($0)" }, "this opening was logged"].compactMap { $0 }.joined(separator: " · ")
        }

        public var canDecide: Bool { status == "Open" && !mine }
    }

    public static func disciplineNoticeForm(_ a: Action, today: String) -> Form {
        Form("How was the parent told?", intro: "\(a.student): \(a.action).",
             fields: [Field("how", "How", required: true, help: "Such as a phone call with the mother."), Field("on", "When", .date, required: true, value: today)],
             steps: { v in [Step(.record_discipline_notice, .object(["p_action": str(a.id), "p_how": opt(v, "how"), "p_on": opt(v, "on")]))] },
             done: { _ in "Recorded." })
    }

    public static func closeIncidentForm(_ i: IncidentDetail) -> Form {
        Form("Close the incident", submit: "Close", confirm: "Parent notice must be recorded for every action first.",
             steps: one(.close_incident, ["p_id": str(i.id)]), done: { _ in "Closed." })
    }

    public static func restraintForm(_ d: DisciplineScreen) -> Form {
        Form("Restraint or time-out",
             fields: [Field("student", "Student", .choice(d.students), required: true),
                      Field("kind", "Kind", .choice([Option("restraint", "Restraint"), Option("time_out", "Time-out")]), required: true),
                      Field("at", "When", .dateTime, required: true), Field("minutes", "Minutes", .number),
                      Field("staff", "Staff who did it or watched", required: true),
                      Field("desc", "What happened", .longText, required: true, help: "Encrypted.")],
             steps: { v in
                 [Step(.log_restraint, .object(["p_student": opt(v, "student"), "p_occurred_at": opt(v, "at"), "p_kind": opt(v, "kind"),
                                                "p_minutes": whole(v, "minutes"), "p_staff": opt(v, "staff"), "p_description": opt(v, "desc")]))]
             }, done: { reply in text(reply["note"]) ?? "Saved." })
    }

    public static func restraintNoticeForm(_ r: Restraint, today: String) -> Form {
        Form("Record notice to the parent", intro: "\(r.student): \(r.kindWords.lowercased()), \(StudentRecordsScreens.moment(r.occurredAt)).",
             fields: [Field("how", "How the parent was told"), Field("on", "When", .date, value: r.parentNotifiedOn ?? today),
                      Field("written", "Written notice sent on", .date, value: r.writtenNoticeOn ?? "")],
             steps: { v in
                 [Step(.record_restraint_notice, .object(["p_id": str(r.id), "p_how": opt(v, "how"), "p_on": opt(v, "on"), "p_written_on": opt(v, "written")]))]
             }, done: { _ in "Recorded." })
    }

    public struct RestraintDetail: Sendable, Equatable {
        public var allowed: Bool
        public var student: String
        public var occurredAt: String?
        public var kind: String
        public var minutes: Int?
        public var staff: String?
        public var description: String?

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            student = StudentRecordsScreens.text(json["student"]) ?? ""
            occurredAt = StudentRecordsScreens.text(json["occurred_at"])
            kind = StudentRecordsScreens.text(json["kind"]) ?? ""
            minutes = StudentRecordsScreens.number(json["minutes"]).map { Int($0) }
            staff = StudentRecordsScreens.text(json["staff"])
            description = StudentRecordsScreens.text(json["description"])
        }

        public var line: String {
            (kind == "restraint" ? "Restraint" : "Time-out") + (minutes.map { ", \($0) minutes" } ?? "")
                + (staff.map { " · \($0)" } ?? "") + " · this opening was logged"
        }
    }

    public static func disciplineCodeForm() -> Form {
        Form("Add a behavior or action",
             fields: [Field("kind", "Kind", .choice([Option("behavior"), Option("action")]), required: true), Field("code", "Code", required: true),
                      Field("label", "Label", required: true), Field("removal", "Removes from class (actions)", noYes, required: true, value: "No"),
                      Field("state", "State code", help: "Leave blank if not confirmed.")],
             submit: "Add",
             steps: { v in
                 [Step(.save_discipline_code, .object(["p_kind": opt(v, "kind"), "p_code": opt(v, "code"), "p_label": opt(v, "label"),
                                                       "p_removal": .bool(answer(v, "removal") == "Yes"), "p_state_code": opt(v, "state")]))]
             }, done: { _ in "Added." })
    }

    // MARK: - Special programs

    public static let programs = [Option("special_education", "Special education"), Option("section_504", "Section 504"),
                                  Option("emergent_bilingual", "Emergent bilingual"), Option("gifted", "Gifted and talented")]
    public static let caseSteps = [Option("consent_requested", "Consent requested"), Option("consent_received", "Consent received"),
                               Option("consent_refused", "Consent refused"), Option("evaluation_completed", "Evaluation completed"),
                               Option("eligible", "Found eligible"), Option("not_eligible", "Found not eligible"),
                               Option("annual_review", "Annual review held"), Option("reevaluation", "Reevaluation completed"),
                               Option("exit", "Exited the program"), Option("note", "Note")]

    public struct Case: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var program: String
        public var status: String
        public var caseManager: String?
        public var nextDue: String?
        public var nextLabel: String?
        public var late: Bool
        public var reviewDue: String?

        public var closed: Bool { ["Closed", "Not eligible", "Exited"].contains(status) }
        public var detail: String { "\(program) · \(status) · \(caseManager ?? "no case manager")" }
        public var more: String {
            [nextWords, reviewDue.map { "review due \(StudentRecordsScreens.day($0))" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        public var nextWords: String {
            guard let nextLabel else { return "" }
            return nextLabel + (nextDue.map { " \(StudentRecordsScreens.day($0))" } ?? "") + (late ? " · past due" : "")
        }
    }

    public struct Clock: Sendable, Equatable, Identifiable {
        public var program: String
        public var label: String
        public var days: Int
        public var dayKind: String
        public var basis: String?
        public var id: String { program + label }
    }

    public struct ProgramsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canManage: Bool
        public var canRules: Bool
        public var seesCases: Bool
        public var cases: [Case]
        public var byProgram: [(program: String, open: Int, active: Int)]
        public var rules: [Clock]
        public var staff: [Option]
        public var students: [Option]

        public static func == (a: ProgramsScreen, b: ProgramsScreen) -> Bool {
            a.cases == b.cases && a.rules == b.rules && a.staff == b.staff && a.students == b.students && a.seesCases == b.seesCases
        }

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            canRules = StudentRecordsScreens.flag(json["can_rules"])
            seesCases = StudentRecordsScreens.flag(json["sees_cases"])
            cases = StudentRecordsScreens.rows(json["cases"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return Case(id: id, student: StudentRecordsScreens.text(c["student"]) ?? "", program: StudentRecordsScreens.text(c["program"]) ?? "",
                            status: StudentRecordsScreens.text(c["status"]) ?? "", caseManager: StudentRecordsScreens.text(c["case_manager"]),
                            nextDue: StudentRecordsScreens.text(c["next_due"]), nextLabel: StudentRecordsScreens.text(c["next_label"]),
                            late: StudentRecordsScreens.flag(c["late"]), reviewDue: StudentRecordsScreens.text(c["review_due"]))
            }
            byProgram = StudentRecordsScreens.rows(json["by_program"]).map { x in
                (program: StudentRecordsScreens.text(x["program"]) ?? "", open: StudentRecordsScreens.int(x["open"]), active: StudentRecordsScreens.int(x["active"]))
            }
            rules = StudentRecordsScreens.rows(json["rules"]).map { r in
                Clock(program: StudentRecordsScreens.text(r["program"]) ?? "", label: StudentRecordsScreens.text(r["label"]) ?? "",
                      days: StudentRecordsScreens.int(r["days"]), dayKind: StudentRecordsScreens.text(r["day_kind"]) ?? "", basis: StudentRecordsScreens.text(r["basis"]))
            }
            staff = StudentRecordsScreens.picks(json["staff"])
            students = StudentRecordsScreens.picks(json["students"])
        }

        public var openCases: Int { cases.filter { !$0.closed }.count }
        public var late: Int { cases.filter(\.late).count }
        public var unstaffed: Int { cases.filter { $0.caseManager == nil && $0.status == "Referral" }.count }

        public var nextWords: String {
            guard seesCases else { return "Refer a student when you see a need. You won't see the case afterwards unless you are put on it." }
            var out: [String] = []
            if late > 0 { out.append("\(StudentRecordsScreens.count(late, "case has a deadline", "cases have a deadline")) past due.") }
            if unstaffed > 0 { out.append("\(StudentRecordsScreens.count(unstaffed, "referral waits", "referrals wait")) for a case manager.") }
            return out.isEmpty ? "\(StudentRecordsScreens.count(openCases, "case is", "cases are")) open, none past due." : out.joined(separator: " ")
        }
    }

    public struct Accommodation: Sendable, Equatable, Identifiable {
        public var student: String
        public var className: String
        public var items: [String]
        public var id: String { student + "|" + className }
    }

    /// my_accommodations: what a teacher delivers for students in their own classes, and nothing else.
    public static func accommodations(_ json: JSONValue) -> [Accommodation] {
        rows(json["students"]).map { x in
            Accommodation(student: text(x["student"]) ?? "", className: text(x["class"]) ?? "",
                          items: rows(x["accommodations"]).map { a in
                              [text(a["text"]), text(a["applies_to"])].compactMap { $0 }.joined(separator: " · ")
                          })
        }
    }

    public static func referForm(_ p: ProgramsScreen) -> Form {
        Form("Refer a student", intro: "You won't see the case afterwards unless you are put on it.",
             fields: [Field("student", "Student", .choice(p.students), required: true), Field("program", "For", .choice(programs), required: true),
                      Field("reason", "What have you seen?", .longText, required: true, help: "Encrypted. Read only by the program staff.")],
             submit: "Refer",
             steps: { v in [Step(.refer_student, .object(["p_student": opt(v, "student"), "p_program": opt(v, "program"), "p_reason": opt(v, "reason")]))] },
             done: { reply in text(reply["note"]) ?? "Referred." })
    }

    public static func clockForm() -> Form {
        let from = [Option("referral", "Referral"), Option("plan_final", "Plan made final")] + caseSteps.filter { $0.value != "note" }
        return Form("Add a deadline clock",
                    intro: "For a clock that repeats, like a yearly review, pick the same step for both: each one starts the next. Add a second clock that starts at Plan made final for the first review.",
                    fields: [Field("program", "Program", .choice(programs), required: true), Field("label", "What is due", required: true),
                             Field("from", "Starts at", .choice(from), required: true), Field("to", "Stops at", .choice(caseSteps.filter { $0.value != "note" }), required: true),
                             Field("days", "Days", .number, required: true),
                             Field("day_kind", "Counted in", .choice([Option("school", "School days"), Option("calendar", "Calendar days")]), required: true),
                             Field("basis", "Law or policy behind it", .longText)],
                    submit: "Add",
                    steps: { v in
                        let days = whole(v, "days")
                        guard !days.isNull else { return nil }
                        return [Step(.save_program_deadline_rule, .object(["p_program": opt(v, "program"), "p_from": opt(v, "from"), "p_to": opt(v, "to"),
                                                                           "p_days": days, "p_day_kind": opt(v, "day_kind"), "p_label": opt(v, "label"),
                                                                           "p_basis": opt(v, "basis")]))]
                    }, done: { _ in "Added." })
    }

    public struct Goal: Sendable, Equatable, Identifiable {
        public var id: String
        public var area: String?
        public var goal: String
        public var measure: String?
        public var baseline: String?
        public var progress: String?
        public var progressOn: String?
        public var progressNote: String?
        public var details: String {
            [measure.map { "Measured by: \($0)." }, baseline.map { "Baseline: \($0)." }].compactMap { $0 }.joined(separator: " ")
        }
        public var title: String { (area.map { "\($0): " } ?? "") + goal }
        public var progressWords: String {
            guard let progress else { return "" }
            return "\(progress), \(StudentRecordsScreens.day(progressOn))" + (progressNote.map { ". \($0)" } ?? "")
        }
        /// The goal as an item of the draft, to take it off.
        public var asItem: PlanItem { PlanItem(id: id, table: "plan_goals", words: goal) }
    }

    public struct PlanItem: Sendable, Equatable, Identifiable {
        public var id: String
        public var table: String
        public var words: String

        public init(id: String, table: String, words: String) {
            self.id = id
            self.table = table
            self.words = words
        }
    }

    public struct Plan: Sendable, Equatable, Identifiable {
        public var id: String
        public var version: Int
        public var status: String
        public var startsOn: String?
        public var endsOn: String?
        public var meetingDate: String?
        public var presentLevels: String?
        public var meetingNotes: String?
        public var goals: [Goal]
        public var services: [PlanItem]
        public var accommodations: [PlanItem]
        public var signatures: [PlanItem]
        /// The case has closed since: the plan stays on file and nobody works under it.
        public var ended: Bool = false
        public var isDraft: Bool { status == "Draft" }

        /// "Draft plan · version 2 · Jan 5, 2027 to Jan 4, 2028 · meeting Jan 5, 2027".
        public var heading: String {
            var out = [isDraft ? "Draft plan" : ended ? "Last plan, no longer in force" : "Plan in force", "version \(version)"]
            if let startsOn { out.append("\(StudentRecordsScreens.day(startsOn)) to \(StudentRecordsScreens.day(endsOn))") }
            if let meetingDate { out.append("meeting \(StudentRecordsScreens.day(meetingDate))") }
            return out.joined(separator: " · ")
        }
    }

    public struct Deadline: Sendable, Equatable, Identifiable {
        public var label: String
        public var due: String?
        public var late: Bool
        public var basis: String?
        public var id: String { label }
        public var words: String {
            "\(label) due \(due.map { StudentRecordsScreens.day($0) } ?? "when the calendar reaches it")\(late ? " (past due)" : "")"
        }
    }

    public struct CaseEvent: Sendable, Equatable, Identifiable {
        public var kind: String
        public var on: String?
        public var notes: String?
        public var by: String?
        public var id: String { kind + (on ?? "") + (notes ?? "") + (by ?? "") }
    }

    public struct CaseDetail: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var canWrite: Bool
        public var canStaff: Bool
        public var student: String
        public var grade: String?
        public var program: String
        public var status: String
        public var openedOn: String?
        public var referralSource: String?
        public var referralReason: String?
        public var caseManager: String?
        public var team: [String]
        public var deadlines: [Deadline]
        public var events: [CaseEvent]
        public var plans: [Plan]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            id = StudentRecordsScreens.id(json["id"]) ?? ""
            canWrite = StudentRecordsScreens.flag(json["can_write"])
            canStaff = StudentRecordsScreens.flag(json["can_staff"])
            student = StudentRecordsScreens.text(json["student"]) ?? ""
            grade = StudentRecordsScreens.text(json["grade"])
            program = StudentRecordsScreens.text(json["program"]) ?? ""
            status = StudentRecordsScreens.text(json["status"]) ?? ""
            openedOn = StudentRecordsScreens.text(json["opened_on"])
            referralSource = StudentRecordsScreens.text(json["referral_source"])
            referralReason = StudentRecordsScreens.text(json["referral_reason"])
            caseManager = StudentRecordsScreens.text(json["case_manager"])
            team = StudentRecordsScreens.rows(json["team"]).map { t in
                "\(StudentRecordsScreens.text(t["name"]) ?? "Someone") (\(StudentRecordsScreens.text(t["role"]) ?? "team"))"
            }
            deadlines = StudentRecordsScreens.rows(json["deadlines"]).map { d in
                Deadline(label: StudentRecordsScreens.text(d["label"]) ?? "", due: StudentRecordsScreens.text(d["due"]),
                         late: StudentRecordsScreens.flag(d["late"]), basis: StudentRecordsScreens.text(d["basis"]))
            }
            events = StudentRecordsScreens.rows(json["events"]).map { e in
                CaseEvent(kind: StudentRecordsScreens.text(e["kind"]) ?? "", on: StudentRecordsScreens.text(e["on"]),
                          notes: StudentRecordsScreens.text(e["notes"]), by: StudentRecordsScreens.text(e["by"]))
            }
            let active = status == "Active"
            plans = StudentRecordsScreens.rows(json["plans"]).compactMap { p in
                guard let id = StudentRecordsScreens.id(p["id"]) else { return nil }
                let goals: [Goal] = StudentRecordsScreens.rows(p["goals"]).compactMap { g in
                    guard let gid = StudentRecordsScreens.id(g["id"]) else { return nil }
                    return Goal(id: gid, area: StudentRecordsScreens.text(g["area"]), goal: StudentRecordsScreens.text(g["goal"]) ?? "",
                                measure: StudentRecordsScreens.text(g["measure"]), baseline: StudentRecordsScreens.text(g["baseline"]),
                                progress: StudentRecordsScreens.text(g["progress"]?["status"]), progressOn: StudentRecordsScreens.text(g["progress"]?["on"]),
                                progressNote: StudentRecordsScreens.text(g["progress"]?["note"]))
                }
                let services: [PlanItem] = StudentRecordsScreens.rows(p["services"]).compactMap { s in
                    guard let sid = StudentRecordsScreens.id(s["id"]) else { return nil }
                    let minutes = StudentRecordsScreens.number(s["minutes"]).map { "\(Int($0)) minutes" }
                    let words = [StudentRecordsScreens.text(s["service"]) ?? "Service", minutes, StudentRecordsScreens.text(s["frequency"]),
                                 StudentRecordsScreens.text(s["provider"]), StudentRecordsScreens.text(s["location"])].compactMap { $0 }.joined(separator: ", ")
                    return PlanItem(id: sid, table: "plan_services", words: words)
                }
                let accommodations: [PlanItem] = StudentRecordsScreens.rows(p["accommodations"]).compactMap { a in
                    guard let aid = StudentRecordsScreens.id(a["id"]) else { return nil }
                    let words = [StudentRecordsScreens.text(a["text"]), StudentRecordsScreens.text(a["applies_to"])].compactMap { $0 }.joined(separator: " · ")
                    return PlanItem(id: aid, table: "plan_accommodations", words: words)
                }
                let signatures: [PlanItem] = StudentRecordsScreens.rows(p["signatures"]).compactMap { s in
                    guard let sid = StudentRecordsScreens.id(s["id"]) else { return nil }
                    let agreed = s["agreed"]?.bool ?? true
                    let words = "\(StudentRecordsScreens.text(s["name"]) ?? "Someone"), \(StudentRecordsScreens.text(s["role"]) ?? "Member"), \(StudentRecordsScreens.day(StudentRecordsScreens.text(s["on"])))"
                        + (agreed ? "" : " · disagrees")
                    return PlanItem(id: sid, table: "plan_signatures", words: words)
                }
                return Plan(id: id, version: StudentRecordsScreens.int(p["version"]), status: StudentRecordsScreens.text(p["status"]) ?? "",
                            startsOn: StudentRecordsScreens.text(p["starts_on"]), endsOn: StudentRecordsScreens.text(p["ends_on"]),
                            meetingDate: StudentRecordsScreens.text(p["meeting_date"]), presentLevels: StudentRecordsScreens.text(p["present_levels"]),
                            meetingNotes: StudentRecordsScreens.text(p["meeting_notes"]), goals: goals, services: services,
                            accommodations: accommodations, signatures: signatures,
                            ended: StudentRecordsScreens.text(p["status"]) == "Final" && !active)
            }
        }

        public var draft: Plan? { plans.first(where: \.isDraft) }
        public var inForce: Plan? { plans.first { $0.status == "Final" && !$0.ended } }
        /// The plan a closed case ended with.
        public var lastPlan: Plan? { plans.first(where: \.ended) }
        public var canPlan: Bool { canWrite && ["Plan", "Active"].contains(status) }

        /// "Grade 3 · Evaluation · case manager Pat Doe · opened Sep 2, 2026 · this opening was logged".
        public var line: String {
            ["Grade \(grade ?? "")", status, "case manager \(caseManager ?? "not named")", "opened \(StudentRecordsScreens.day(openedOn))",
             "this opening was logged"].joined(separator: " · ")
        }

        public var planButton: String { draft != nil ? "Edit the draft" : inForce != nil ? "Start a review" : "Start the plan" }
    }

    static let stepRule = "A reevaluation leaves the plan in force. Leaving the program, not eligible, or a parent withdrawing consent closes the case, and teachers stop seeing its accommodations."

    public static func stepForm(_ c: CaseDetail, today: String) -> Form {
        Form("Record a step", intro: "\(c.student), \(c.program)." + (c.inForce == nil ? "" : " \(stepRule)"),
             fields: [Field("kind", "Step", .choice(caseSteps), required: true), Field("on", "When", .date, required: true, value: today),
                      Field("notes", "Notes", .longText, help: "Encrypted.")],
             submit: "Record",
             steps: { v in [Step(.add_program_event, .object(["p_case": str(c.id), "p_kind": opt(v, "kind"), "p_on": opt(v, "on"), "p_notes": opt(v, "notes")]))] },
             done: { reply in text(reply["note"]) ?? "Recorded." })
    }

    public static func teamForm(_ c: CaseDetail, staff: [Option]) -> Form {
        Form("Staff the case", intro: "People named here can open this case. Nobody else can, apart from the administrators over the campus.",
             fields: [Field("person", "Person", .choice(staff), required: true),
                      Field("role", "Role", .choice([Option("case_manager", "Case manager"), Option("program_staff", "Program staff"), Option("evaluator", "Evaluator"),
                                                     Option("administrator", "Administrator"), Option("remove", "Take off the case")]), required: true)],
             steps: { v in [Step(.set_case_team, .object(["p_case": str(c.id), "p_person": opt(v, "person"), "p_role": opt(v, "role")]))] })
    }

    public static func planForm(_ c: CaseDetail, today: String) -> Form {
        let d = c.draft
        let fields = [Field("starts_on", "Plan starts", .date, value: d?.startsOn ?? today),
                      Field("ends_on", "Plan ends (next review due)", .date, value: d?.endsOn ?? ""),
                      Field("meeting_date", "Meeting date", .date, value: d?.meetingDate ?? ""),
                      Field("present_levels", "Present levels", .longText, value: d?.presentLevels ?? c.inForce?.presentLevels ?? ""),
                      Field("meeting_notes", "Meeting notes", .longText, value: d?.meetingNotes ?? "")]
        return Form(c.planButton, intro: "Everything typed here is encrypted.", fields: fields,
                    steps: { v in
                        var p: [String: JSONValue] = [:]
                        for f in fields { p[f.name] = .string(answer(v, f.name) ?? "") }
                        return [Step(.save_plan, .object(["p_case": str(c.id), "p": .object(p)]))]
                    })
    }

    public static func itemForm(_ draft: Plan) -> Form {
        Form("Add to the draft",
             fields: [Field("kind", "What", .choice([Option("goal", "Goal"), Option("service", "Service"), Option("accommodation", "Accommodation"),
                                                     Option("signature", "Signature")]), required: true),
                      Field("text", "Goal, service, accommodation, or the signer's name", .longText, required: true),
                      Field("a", "Area (goal) · minutes (service) · role (signature)"),
                      Field("b", "How measured (goal) · how often (service)"),
                      Field("c", "Baseline (goal) · provider (service) · applies to (accommodation)"),
                      Field("where", "Where it is given (service)"),
                      Field("agreed", "Agrees with the plan (signature)", .choice([Option("Yes"), Option("No")]),
                            help: "A parent who disagrees can still sign. The plan shows it.", value: "Yes")],
             submit: "Add",
             steps: { v in
                 guard let kind = answer(v, "kind"), let words = answer(v, "text") else { return nil }
                 let p: [String: JSONValue]
                 switch kind {
                 case "goal": p = ["goal": .string(words), "area": opt(v, "a"), "measure": opt(v, "b"), "baseline": opt(v, "c")]
                 case "service":
                     p = ["service": .string(words), "minutes": SafetyScreens.wholeNumber(answer(v, "a")).map { JSONValue.number(Double($0)) } ?? JSONValue.null,
                          "frequency": opt(v, "b"), "provider": opt(v, "c"), "location": opt(v, "where")]
                 case "accommodation": p = ["text": .string(words), "applies_to": opt(v, "c")]
                 default: p = ["name": .string(words), "role": .string(answer(v, "a") ?? "Member"), "agreed": .bool(answer(v, "agreed") != "No")]
                 }
                 return [Step(.add_plan_item, .object(["p_plan": str(draft.id), "p_kind": .string(kind), "p": .object(p)]))]
             }, done: { _ in "Added." })
    }

    public static func removeItemForm(_ draft: Plan, _ item: PlanItem) -> Form {
        Form("Remove from the draft", intro: item.words, submit: "Remove", confirm: "It comes off the draft plan.",
             steps: one(.add_plan_item, ["p_plan": str(draft.id), "p_kind": str("remove"),
                                         "p": .object(["table": .string(item.table), "id": .string(item.id)])]),
             done: { _ in "Removed." })
    }

    public static func finalizePlanForm(_ draft: Plan) -> Form {
        Form("Make the plan final", intro: "A plan is final when the meeting is recorded, it has something in it, and at least two people have signed.",
             submit: "Make it final", confirm: "Teachers of the student's classes then see its accommodations, and only those.",
             steps: one(.finalize_plan, ["p_plan": str(draft.id)]), done: { _ in "The plan is final. Teachers now see its accommodations." })
    }

    public static func progressForm(_ g: Goal) -> Form {
        Form("Record progress", intro: g.goal,
             fields: [Field("status", "Progress", .choice([Option("Progressing"), Option("Mastered"), Option("Not enough progress"), Option("Not started")]), required: true),
                      Field("note", "Note")],
             submit: "Record",
             steps: { v in [Step(.record_goal_progress, .object(["p_goal": str(g.id), "p_status": opt(v, "status"), "p_note": opt(v, "note")]))] },
             done: { _ in "Recorded." })
    }

    // MARK: - Data protection

    public struct FieldClass: Sendable, Equatable, Identifiable {
        public var table: String
        public var column: String
        public var label: String
        public var cls: String
        public var mask: String
        public var id: String { table + "." + column }
        public var classWords: String { StudentRecordsScreens.classWords(cls) }
        public var maskWords: String {
            switch mask {
            case "none": return "Shown"
            case "year": return "Year only"
            case "last4": return "Last four"
            case "initial": return "First letter"
            case "hidden": return "Hidden"
            default: return mask
            }
        }
    }

    public static func classWords(_ c: String) -> String {
        switch c {
        case "directory": return "Directory"
        case "education": return "Education record"
        case "restricted": return "Restricted"
        case "high": return "Highly restricted"
        default: return c
        }
    }

    public struct Export: Sendable, Equatable, Identifiable {
        public var id: String
        public var what: String
        public var purpose: String
        public var destination: String
        public var count: Int
        public var classes: [String]
        public var status: String
        public var who: String?
        public var at: String?
        public var detail: String { "\(status) · \(count) students · going to \(destination)" }
        public var more: String {
            [purpose, classes.joined(separator: ", "), who.map { "asked by \($0)" }, StudentRecordsScreens.moment(at)]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Share: Sendable, Equatable, Identifiable {
        public var key: String
        public var label: String
        public var consumer: String
        public var fields: [String]
        public var enabled: Bool
        public var id: String { key }
    }

    public struct LogLine: Sendable, Equatable, Identifiable {
        public var at: String?
        public var who: String?
        public var action: String
        public var student: String?
        public var field: String?
        public var reason: String?
        public var id: String { (at ?? "") + action + (field ?? "") + (who ?? "") }
        public var title: String { actionWords + (student.map { ": \($0)" } ?? "") }
        public var detail: String { [who, StudentRecordsScreens.moment(at)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
        public var more: String { [field, reason].compactMap { $0 }.joined(separator: " · ") }
        public var actionWords: String {
            switch action {
            case "reveal": return "Revealed"
            case "decrypt": return "Opened"
            case "export": return "Exported"
            case "break_glass": return "Emergency access"
            case "share": return "Shared"
            default: return action
            }
        }
    }

    public struct ReviewItem: Sendable, Equatable, Identifiable {
        public var person: String
        public var name: String
        public var capability: String
        public var label: String
        public var confirmed: Bool
        public var id: String { person + "|" + capability }
    }

    public struct ProtectionScreen: Sendable, Equatable {
        public var allowed: Bool
        public var manager: Bool
        public var fields: [FieldClass]
        public var exports: [Export]
        public var shares: [Share]
        public var log: [LogLine]
        public var reviewID: String?
        public var reviewDue: String?
        public var reviewItems: [ReviewItem]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            manager = StudentRecordsScreens.flag(json["manager"])
            fields = StudentRecordsScreens.rows(json["fields"]).compactMap { f in
                guard let t = StudentRecordsScreens.text(f["tbl"]), let c = StudentRecordsScreens.text(f["col"]) else { return nil }
                return FieldClass(table: t, column: c, label: StudentRecordsScreens.text(f["label"]) ?? c, cls: StudentRecordsScreens.text(f["class"]) ?? "",
                                  mask: StudentRecordsScreens.text(f["mask"]) ?? "")
            }
            let kinds = Dictionary(StudentRecordsScreens.rows(json["kinds"]).compactMap { k -> (String, String)? in
                guard let kind = StudentRecordsScreens.text(k["kind"]) else { return nil }
                return (kind, StudentRecordsScreens.text(k["label"]) ?? kind)
            }, uniquingKeysWith: { a, _ in a })
            exports = StudentRecordsScreens.rows(json["exports"]).compactMap { x in
                guard let id = StudentRecordsScreens.id(x["id"]) else { return nil }
                let kind = StudentRecordsScreens.text(x["kind"]) ?? ""
                return Export(id: id, what: kinds[kind] ?? kind, purpose: StudentRecordsScreens.text(x["purpose"]) ?? "",
                              destination: StudentRecordsScreens.text(x["destination"]) ?? "", count: StudentRecordsScreens.int(x["count"]),
                              classes: HRScreens.words(x["classes"]).map { StudentRecordsScreens.classWords($0) },
                              status: StudentRecordsScreens.text(x["status"]) ?? "", who: StudentRecordsScreens.text(x["who"]), at: StudentRecordsScreens.text(x["at"]))
            }
            shares = StudentRecordsScreens.rows(json["shares"]).compactMap { s in
                guard let key = StudentRecordsScreens.text(s["key"]) else { return nil }
                return Share(key: key, label: StudentRecordsScreens.text(s["label"]) ?? key, consumer: StudentRecordsScreens.text(s["consumer"]) ?? "",
                             fields: HRScreens.words(s["fields"]), enabled: StudentRecordsScreens.flag(s["enabled"]))
            }
            log = StudentRecordsScreens.rows(json["log"]).map { l in
                LogLine(at: StudentRecordsScreens.text(l["at"]), who: StudentRecordsScreens.text(l["who"]), action: StudentRecordsScreens.text(l["action"]) ?? "",
                        student: StudentRecordsScreens.text(l["student"]), field: StudentRecordsScreens.text(l["field"]), reason: StudentRecordsScreens.text(l["reason"]))
            }
            reviewID = StudentRecordsScreens.id(json["review"]?["id"])
            reviewDue = StudentRecordsScreens.text(json["review"]?["due"])
            reviewItems = StudentRecordsScreens.rows(json["review"]?["items"]).compactMap { i in
                guard let p = StudentRecordsScreens.id(i["person"]), let c = StudentRecordsScreens.text(i["capability"]) else { return nil }
                return ReviewItem(person: p, name: StudentRecordsScreens.text(i["name"]) ?? "Someone", capability: c,
                                  label: StudentRecordsScreens.text(i["label"]) ?? c, confirmed: StudentRecordsScreens.flag(i["confirmed"]))
            }
        }

        public var waiting: Int { exports.filter { $0.status == "Waiting" }.count }
        public var restricted: Int { fields.filter { $0.cls == "restricted" || $0.cls == "high" }.count }
        public var sharesOn: Int { shares.filter(\.enabled).count }

        public var nextWords: String {
            var out: [String] = []
            if waiting > 0 { out.append("\(StudentRecordsScreens.count(waiting, "export waits", "exports wait")) for a second person, on the website.") }
            let left = reviewItems.filter { !$0.confirmed }.count
            if manager && reviewID != nil && left > 0 {
                out.append("\(StudentRecordsScreens.count(left, "permission waits", "permissions wait")) to be confirmed in the access review, due \(StudentRecordsScreens.day(reviewDue)).")
            }
            return out.isEmpty ? "Nothing is waiting on data protection." : out.joined(separator: " ")
        }
    }

    public static func openReviewForm() -> Form {
        Form("Start an access review", intro: "Everyone who holds a student-record permission is listed. Anything not confirmed by the due date lapses.",
             submit: "Start the review", confirm: "Each permission not confirmed by the due date lapses.",
             steps: one(.open_sis_access_review, [:]), done: { _ in "Review opened." })
    }

    public static func confirmAccessForm(reviewID: String, _ item: ReviewItem) -> Form {
        Form("Confirm: \(item.name)", intro: "\(item.label). Confirming keeps the permission past the review.", submit: "Confirm",
             steps: one(.confirm_sis_access, ["p_review": str(reviewID), "p_person": str(item.person), "p_capability": str(item.capability)]),
             done: { _ in "Confirmed." })
    }
}
