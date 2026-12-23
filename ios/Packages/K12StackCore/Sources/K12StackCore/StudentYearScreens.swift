import Foundation

// Next year, Compare, terms and look-alike students on the phone (0404 to 0407), beside the other Student Records
// screens. As there, this file only reads the server's answers and builds the arguments; the server decides who may.

extension StudentRecordsScreens {
    // MARK: - Look-alikes

    /// A student already here who could be the one on a registration.
    public struct Match: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var number: String?
        public var campus: String?
        public var status: String
        public var leftOn: String?
        public var why: String
        public var canUse: Bool

        public var line: String { [number, campus, status, leftOn.map { StudentRecordsScreens.day($0) }].compactMap { $0 }.joined(separator: " · ") }

        public static func list(_ json: JSONValue) -> [Match] {
            StudentRecordsScreens.rows(json["matches"]).compactMap { m in
                guard let id = StudentRecordsScreens.id(m["id"]) else { return nil }
                return Match(id: id, name: StudentRecordsScreens.text(m["name"]) ?? "A student at another campus", number: StudentRecordsScreens.text(m["number"]),
                             campus: StudentRecordsScreens.text(m["campus"]), status: StudentRecordsScreens.text(m["status"]) ?? "",
                             leftOn: StudentRecordsScreens.text(m["left_on"]), why: StudentRecordsScreens.text(m["why"]) ?? "",
                             canUse: StudentRecordsScreens.flag(m["can_use"]))
            }
        }
    }

    /// Two records that could be one student.
    public struct Twin: Sendable, Equatable, Identifiable {
        public var one: String
        public var other: String
        public var name: String
        public var oneLine: String
        public var otherLine: String
        public var why: String
        public var id: String { one + other }

        static func line(_ s: JSONValue?) -> String {
            let parts: [String?] = [StudentRecordsScreens.text(s?["name"]) ?? "A student at another campus", StudentRecordsScreens.text(s?["number"]),
                                    StudentRecordsScreens.text(s?["grade"]).map { "Grade \($0)" }, StudentRecordsScreens.text(s?["campus"]),
                                    StudentRecordsScreens.text(s?["status"])]
            return parts.compactMap { $0 }.joined(separator: " · ")
        }

        public static func list(_ json: JSONValue) -> [Twin] {
            StudentRecordsScreens.rows(json["pairs"]).compactMap { p in
                guard let a = StudentRecordsScreens.id(p["a"]?["id"]), let b = StudentRecordsScreens.id(p["b"]?["id"]) else { return nil }
                return Twin(one: a, other: b, name: StudentRecordsScreens.text(p["a"]?["name"]) ?? StudentRecordsScreens.text(p["b"]?["name"]) ?? "Two records", oneLine: line(p["a"]), otherLine: line(p["b"]),
                            why: StudentRecordsScreens.text(p["why"]) ?? "")
            }
        }
    }

    public static func differForm(_ t: Twin) -> Form {
        Form("Two students", intro: "\(t.oneLine)\n\(t.otherLine)", submit: "They are two students",
             steps: one(.mark_students_differ, ["p_a": str(t.one), "p_b": str(t.other)]), done: { _ in "Kept as two students." })
    }

    // MARK: - Terms

    public struct Term: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var startsOn: String?
        public var endsOn: String?
        public var sections: Int
        public var line: String {
            "\(StudentRecordsScreens.day(startsOn)) to \(StudentRecordsScreens.day(endsOn)) · \(StudentRecordsScreens.count(sections, "section", "sections"))"
        }
    }

    public struct Clash: Sendable, Equatable, Identifiable {
        public var what: String
        public var kind: String
        public var period: String
        public var one: String
        public var two: String
        public var id: String { kind + what + period + one + two }
        public var line: String { "Period \(period): \(one) and \(two)" }
        public var kindWords: String { kind == "room" ? "Room" : kind == "teacher" ? "Teacher" : "In both classes" }
    }

    public static func termForm(_ s: ScheduleScreen, _ t: Term?) -> Form {
        Form(t.map { "Change \($0.name)" } ?? "Add a term", intro: "Two classes can share a teacher, a room and a period when they run in different terms.",
             fields: [Field("name", "Name", required: true, help: "Such as Fall.", value: t?.name), Field("starts", "First day", .date, required: true, value: t?.startsOn),
                      Field("ends", "Last day", .date, required: true, value: t?.endsOn)],
             steps: { v in
                 [Step(.save_school_term, .object(["p_year": SafetyScreens.opt(s.yearID), "p_name": opt(v, "name"), "p_starts": opt(v, "starts"),
                                                   "p_ends": opt(v, "ends"), "p_id": SafetyScreens.opt(t?.id)]))]
             })
    }

    public static func removeTermForm(_ t: Term) -> Form {
        Form("Remove \(t.name)", submit: "Remove", confirm: "No section runs in \(t.name), so nothing else changes.",
             steps: one(.remove_school_term, ["p_id": str(t.id)]), done: { _ in "Removed." })
    }

    // MARK: - One student's schedule

    /// The classes that fit together for one student, and what was left out (suggest_schedule).
    public struct Suggested: Sendable, Equatable {
        public struct Seat: Sendable, Equatable, Identifiable {
            public var id: String
            public var course: String
            public var line: String
        }

        public struct Left: Sendable, Equatable, Identifiable {
            public var course: String
            public var why: String
            public var id: String { course }
        }

        public var studentID: String
        public var student: String
        public var classes: [Seat]
        public var leftOut: [Left]

        public init(json: JSONValue) {
            studentID = StudentRecordsScreens.id(json["student_id"]) ?? ""
            student = StudentRecordsScreens.text(json["student"]) ?? "The student"
            classes = StudentRecordsScreens.rows(json["classes"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["section"]) else { return nil }
                let parts: [String?] = [StudentRecordsScreens.text(c["period"]).map { "Period \($0)" }, StudentRecordsScreens.text(c["term"]),
                                        StudentRecordsScreens.text(c["teacher"]) ?? "No teacher yet",
                                        StudentRecordsScreens.count(StudentRecordsScreens.int(c["left"]), "seat left", "seats left")]
                return Seat(id: id, course: StudentRecordsScreens.text(c["course"]) ?? "Class", line: parts.compactMap { $0 }.joined(separator: " · "))
            }
            leftOut = StudentRecordsScreens.rows(json["left_out"]).map { c in
                Left(course: StudentRecordsScreens.text(c["course"]) ?? "Course", why: StudentRecordsScreens.text(c["why"]) ?? "")
            }
        }
    }

    /// The first-choice courses a student asked for in one year, from student_schedule.
    public static func requestedCourses(_ json: JSONValue, year: String?) -> Set<String> {
        Set(rows(json["requests"]).filter { !flag($0["alternate"]) && id($0["year_id"]) == year }.compactMap { id($0["course_id"]) })
    }

    public static func suggestArgs(_ s: ScheduleScreen, student: String, courses: Set<String>) -> [String: JSONValue] {
        ["p_student": str(student), "p_year": SafetyScreens.opt(s.yearID), "p_courses": .array(courses.sorted().map { .string($0) })]
    }

    public static func placeForm(_ x: Suggested) -> Form {
        Form("Place \(x.student)", intro: "All of these classes, or none. Teachers who already have their class see the student at once.",
             fields: [Field("reason", "Why", required: true, value: "New to the campus")], submit: "Place the student",
             steps: { v in
                 [Step(.place_student, .object(["p_student": str(x.studentID), "p_sections": .array(x.classes.map { .string($0.id) }), "p_reason": opt(v, "reason")]))]
             }, done: { reply in
                 var words = "Placed in \(count(int(reply["classes"]), "class", "classes"))."
                 if int(reply["sent"]) > 0 { words += " \(int(reply["sent"])) on the teachers' rosters now." }
                 if int(reply["waiting"]) > 0 { words += " \(int(reply["waiting"])) wait for the schedule to be published." }
                 return words
             })
    }

    // MARK: - Next year

    public static let yearActions: [Option] = [Option("next", "Next grade"), Option("same_grade", "Same grade again"),
                                               Option("finished", "Finished here"), Option("leaving", "Leaving the district")]
    public static let yearLists: [Option] = [Option("changed", "Set by hand"), Option("problems", "Needs a campus"), Option("leaving", "Leaving"),
                                             Option("same_grade", "Same grade again"), Option("finished", "Finishing"), Option("all", "Everyone")]

    /// Where one grade goes when it moves up from one campus.
    public struct GradePath: Sendable, Equatable, Identifiable {
        public var campusID: String
        public var campus: String
        public var grade: String
        public var students: Int
        public var toID: String?
        public var to: String?
        public var id: String { campusID + "|" + grade + "|" + (toID ?? "") }
        public var goes: String { to.map { "To \($0)" } ?? "Choose a campus" }
        public var line: String { "\(StudentRecordsScreens.count(students, "student", "students")) from \(campus)" }
    }

    public struct YearMove: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var number: String?
        public var grade: String
        public var campus: String
        public var action: String
        public var toGrade: String?
        public var toID: String?
        public var to: String?
        public var byHand: Bool
        public var needsCampus: Bool { action == "next" && toID == nil }
        public var next: String {
            let what: String
            if action == "next" {
                what = "Next year: grade \(toGrade ?? "?"), \(to ?? "no campus yet")"
            } else {
                what = "Next year: " + (StudentRecordsScreens.yearActions.first { $0.value == action }?.label.lowercased() ?? action)
            }
            return what + (byHand ? " · set by hand" : "")
        }
        public var now: String { [number, "Grade \(grade)", campus].compactMap { $0 }.joined(separator: " · ") }
    }

    public struct NextYearScreen: Sendable, Equatable {
        public var allowed: Bool
        public var canPlan: Bool
        public var canChange: Bool
        public var yearID: String?
        public var yearName: String
        public var fromName: String
        public var fromEnds: String?
        public var fromOver: Bool
        public var status: String?
        public var mine: Bool
        public var problems: [String]
        public var startedAt: String?
        public var noUndo: String?
        public var gradesOpen: Int
        public var unconfirmed: Int
        public var movingUp: Int
        public var sameGrade: Int
        public var finishing: Int
        public var leaving: Int
        public var campuses: [Option]
        public var paths: [GradePath]
        public var students: [YearMove]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            canPlan = StudentRecordsScreens.flag(json["can_plan"])
            canChange = StudentRecordsScreens.flag(json["can_change"])
            yearID = StudentRecordsScreens.id(json["year"]?["id"])
            yearName = StudentRecordsScreens.text(json["year"]?["name"]) ?? "next year"
            fromName = StudentRecordsScreens.text(json["from"]?["name"]) ?? "this year"
            fromEnds = StudentRecordsScreens.text(json["from"]?["ends_on"])
            fromOver = StudentRecordsScreens.flag(json["from"]?["over"])
            let plan = json["plan"]
            status = StudentRecordsScreens.text(plan?["status"])
            mine = StudentRecordsScreens.flag(plan?["mine"])
            problems = StudentRecordsScreens.rows(plan?["problems"]).map { "\(StudentRecordsScreens.int($0["count"])) \(StudentRecordsScreens.text($0["what"]) ?? "")" }
            startedAt = StudentRecordsScreens.text(plan?["started_at"])
            noUndo = StudentRecordsScreens.text(plan?["no_undo"])
            gradesOpen = StudentRecordsScreens.int(json["grades_open"])
            unconfirmed = StudentRecordsScreens.int(json["unconfirmed"])
            let totals = StudentRecordsScreens.rows(json["totals"])
            movingUp = totals.reduce(0) { $0 + StudentRecordsScreens.int($1["next"]) }
            sameGrade = totals.reduce(0) { $0 + StudentRecordsScreens.int($1["same_grade"]) }
            finishing = totals.reduce(0) { $0 + StudentRecordsScreens.int($1["finished"]) }
            leaving = totals.reduce(0) { $0 + StudentRecordsScreens.int($1["leaving"]) }
            campuses = StudentRecordsScreens.picks(json["campuses"])
            paths = StudentRecordsScreens.rows(json["paths"]).compactMap { p in
                guard let campus = StudentRecordsScreens.id(p["campus_id"]) else { return nil }
                return GradePath(campusID: campus, campus: StudentRecordsScreens.text(p["campus"]) ?? "", grade: StudentRecordsScreens.text(p["grade"]) ?? "",
                                 students: StudentRecordsScreens.int(p["students"]), toID: StudentRecordsScreens.id(p["to_id"]), to: StudentRecordsScreens.text(p["to"]))
            }
            students = StudentRecordsScreens.rows(json["students"]).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["id"]) else { return nil }
                return YearMove(id: id, name: StudentRecordsScreens.text(s["name"]) ?? "Student", number: StudentRecordsScreens.text(s["number"]),
                                grade: StudentRecordsScreens.text(s["grade"]) ?? "?", campus: StudentRecordsScreens.text(s["campus"]) ?? "",
                                action: StudentRecordsScreens.text(s["action"]) ?? "next", toGrade: StudentRecordsScreens.text(s["to_grade"]),
                                toID: StudentRecordsScreens.id(s["to_id"]), to: StudentRecordsScreens.text(s["to"]), byHand: StudentRecordsScreens.flag(s["by_hand"]))
            }
        }

        public var open: Bool { status != nil && status != "Started" }
        public var mayRehearse: Bool { canPlan && open && problems.isEmpty }
        public var mayApprove: Bool { canPlan && status == "Draft" && problems.isEmpty && !mine }
        public var mayStart: Bool { canPlan && status == "Approved" && fromOver }
        public var mayUndo: Bool { canPlan && status == "Started" && noUndo == nil }

        public var nextWords: String {
            guard yearID != nil else {
                return canPlan ? "There is no year to plan yet. Add next year under Enrollment, then come back here." : "There is no year to plan yet. Student Services adds it first."
            }
            switch status {
            case nil: return canPlan ? "Make the plan for \(yearName). It changes no student." : "Student Services hasn't started the plan for \(yearName)."
            case "Started": return "\(yearName) started \(StudentRecordsScreens.moment(startedAt)). " + (noUndo ?? "It can still be undone.")
            case _ where !problems.isEmpty: return "Settle what is listed below, then someone else approves the plan."
            case "Approved": return fromOver ? "Approved. Start \(yearName) when the last day's records are in."
                : "Approved. \(yearName) can start after \(StudentRecordsScreens.day(fromEnds)). Rehearse it any time."
            default: return mine ? "Ready to approve. You made or changed it, so someone else approves it." : "Ready to approve."
            }
        }

        public var firstThings: [String] {
            guard open else { return [] }
            var out: [String] = []
            if gradesOpen > 0 { out.append("\(StudentRecordsScreens.count(gradesOpen, "grading period", "grading periods")) in \(fromName) still open. Final grades post from closed periods.") }
            if unconfirmed > 0 { out.append("\(StudentRecordsScreens.count(unconfirmed, "family has", "families have")) not confirmed next year yet. Their students still move.") }
            return out
        }
    }

    /// next_year_overview's arguments for one list of students.
    public static func nextYearArgs(show: String, find: String) -> [String: JSONValue] {
        let name = find.trimmingCharacters(in: .whitespacesAndNewlines)
        return ["p_year": .null, "p_campus": .null, "p_show": str(show), "p_find": name.isEmpty ? .null : str(name)]
    }

    /// "70 students, 56 move up, 1 repeats a grade, 12 finish, 1 leaves", from a rehearsal or a start.
    public static func countsWords(_ c: JSONValue?) -> String {
        var out = [count(int(c?["students"]), "student", "students"), count(int(c?["next"]), "moves up", "move up")]
        if int(c?["new_campus"]) > 0 { out.append(count(int(c?["new_campus"]), "goes to a new campus", "go to a new campus")) }
        if int(c?["same_grade"]) > 0 { out.append(count(int(c?["same_grade"]), "repeats a grade", "repeat a grade")) }
        if int(c?["finished"]) > 0 { out.append(count(int(c?["finished"]), "finishes", "finish")) }
        if int(c?["leaving"]) > 0 { out.append(count(int(c?["leaving"]), "leaves", "leave")) }
        return out.joined(separator: ", ")
    }

    private static func yearArgs(_ y: NextYearScreen) -> [String: JSONValue] { ["p_year": SafetyScreens.opt(y.yearID)] }

    public static func planYearForm(_ y: NextYearScreen) -> Form {
        Form(y.status == nil ? "Make the plan" : "Refresh the plan",
             intro: "Every student enrolled now goes in the plan for \(y.yearName). It changes no student, and choices made by hand are kept.",
             submit: y.status == nil ? "Make the plan" : "Refresh", steps: one(.plan_next_year, yearArgs(y)),
             done: { reply in "\(count(int(reply["students"]), "student", "students")) in the plan." })
    }

    public static func rehearseForm(_ y: NextYearScreen) -> Form {
        Form("Rehearse \(y.yearName)", intro: "Runs the whole start and then takes it back. Nothing is saved.", submit: "Rehearse",
             steps: one(.rehearse_next_year, yearArgs(y)), done: { reply in "It works. \(countsWords(reply["counts"])). Nothing was saved." })
    }

    public static func approveYearForm(_ y: NextYearScreen) -> Form {
        Form("Approve the plan", intro: "\(y.movingUp) move up, \(y.sameGrade) repeat a grade, \(y.finishing) finish and \(y.leaving) leave.", submit: "Approve",
             steps: one(.approve_next_year, yearArgs(y)), done: { _ in "Approved." })
    }

    /// A step for the whole district: the year's name is typed before it runs.
    private static func typedYear(_ y: NextYearScreen, _ title: String, submit: String, confirm: String, _ call: ServerCall, done: @escaping (JSONValue) -> String) -> Form {
        Form(title, fields: [Field("typed", "Type \(y.yearName) to go on", required: true)], submit: submit, confirm: confirm,
             steps: { v in answer(v, "typed") == y.yearName ? [Step(call, .object(yearArgs(y)))] : nil }, done: done)
    }

    public static func startYearForm(_ y: NextYearScreen) -> Form {
        typedYear(y, "Start \(y.yearName)", submit: "Start the year",
                  confirm: "Every student in the plan moves now, last year's classes are put away, and \(y.yearName) becomes the current year. It can be undone until attendance or grades are entered in the new year.",
                  .start_next_year, done: { reply in "\(y.yearName) started. \(countsWords(reply["counts"]))." })
    }

    public static func undoYearForm(_ y: NextYearScreen) -> Form {
        typedYear(y, "Undo the start of \(y.yearName)", submit: "Undo", confirm: "Every student goes back to the grade and campus they had. The plan stays, and goes back for approval.",
                  .undo_next_year, done: { _ in "Undone. Everyone is back where they were." })
    }

    public static func pathForm(_ y: NextYearScreen, _ p: GradePath) -> Form {
        Form("Where grade \(p.grade) goes", intro: "\(p.line). Students set by hand keep their own campus.",
             fields: [Field("to", "Campus", .choice(y.campuses), required: true, value: p.toID)],
             steps: { v in
                 [Step(.set_campus_feeder, .object(["p_year": SafetyScreens.opt(y.yearID), "p_campus": str(p.campusID), "p_grade": str(p.grade), "p_to_campus": opt(v, "to")]))]
             }, done: { reply in "\(count(int(reply["students"]), "student", "students")) set." })
    }

    public static func moveForm(_ y: NextYearScreen, _ m: YearMove) -> Form {
        let actions = yearActions + (m.byHand ? [Option("auto", "Follow the plan again")] : [])
        return Form("\(m.name): \(y.yearName)", intro: y.status == "Approved" ? "A change sends the plan back for approval." : "",
                    fields: [Field("action", "Next year", .choice(actions), required: true, value: m.action),
                             Field("to", "Campus", .choice(y.campuses), help: "Only when the student moves up or stays. Leave it as the plan has it otherwise.", value: m.byHand ? m.toID : nil),
                             Field("reason", "Why", .longText, help: "Needed unless the student moves up. Kept with the record.")],
                    steps: { v in
                        let action = answer(v, "action") ?? "next"
                        let moves = action == "next" || action == "same_grade"
                        return [Step(.set_next_year, .object(["p_year": SafetyScreens.opt(y.yearID), "p_student": str(m.id), "p_action": str(action),
                                                              "p_to_campus": moves ? opt(v, "to") : .null, "p_reason": opt(v, "reason")]))]
                    })
    }

    // MARK: - Compare

    public struct PastCheck: Sendable, Equatable, Identifiable {
        public var id: String
        public var at: String?
        public var by: String?
        public var rows: Int
        public var same: Int
        public var different: Int
        public var notHere: Int
        public var notThere: Int
        public var fields: String
        public var line: String { "\(same) of \(rows) the same (\(rows > 0 ? 100 * same / rows : 0)%)" }
        public var more: String {
            ["\(different) different", "\(notHere) not here", "\(notThere) not in the file"].joined(separator: " · ") + (fields.isEmpty ? "" : "\n" + fields)
        }
    }

    public struct CompareScreen: Sendable, Equatable {
        public var allowed: Bool
        public var checks: [PastCheck]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            checks = StudentRecordsScreens.rows(json["checks"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return PastCheck(id: id, at: StudentRecordsScreens.text(c["at"]), by: StudentRecordsScreens.text(c["by"]), rows: StudentRecordsScreens.int(c["rows"]),
                                 same: StudentRecordsScreens.int(c["same"]), different: StudentRecordsScreens.int(c["different"]),
                                 notHere: StudentRecordsScreens.int(c["not_here"]), notThere: StudentRecordsScreens.int(c["not_there"]),
                                 fields: Comparison.fieldWords(c["fields"]?.object ?? [:]))
            }
        }
    }

    /// One comparison: which heading is which column, the pieces sent, and what came back.
    public struct Comparison: Sendable, Equatable {
        public struct Column: Sendable, Equatable, Identifiable {
            public let key: String
            public let label: String
            let names: [String]
            public var id: String { key }
        }

        /// The columns looked for, and what other systems tend to call them (as in app/pages/next-year.js).
        public static let columns: [Column] = [
            Column(key: "student_number", label: "Student number", names: ["studentnumber", "studentid", "localid", "localstudentid", "otherid", "namekey", "id", "schoolid", "studentno"]),
            Column(key: "first_name", label: "First name", names: ["firstname", "first", "studentfirstname", "legalfirstname", "givenname"]),
            Column(key: "last_name", label: "Last name", names: ["lastname", "last", "studentlastname", "legallastname", "surname", "familyname"]),
            Column(key: "birth_date", label: "Birth date", names: ["birthdate", "dateofbirth", "dob", "birthday"]),
            Column(key: "grade", label: "Grade", names: ["grade", "gradelevel", "currentgrade", "gradelvl", "gr"]),
            Column(key: "campus_key", label: "Campus", names: ["campuskey", "campus", "school", "campusid", "entity", "entityid", "building", "schoolcode", "campuscode"]),
            Column(key: "status", label: "Status", names: ["status", "enrollmentstatus", "studentstatus", "active", "activestatus"]),
            Column(key: "credits_earned", label: "Credits earned", names: ["creditsearned", "earnedcredits", "totalcredits", "credits", "creditearned", "totalcreditsearned"])
        ]

        public static let piece = 1000

        public struct Line: Sendable, Equatable, Identifiable {
            public let id: Int
            public var title: String
            public var what: String
            public var detail: String
        }

        public var same = 0
        public var different = 0
        public var notHere = 0
        public var notThere = 0
        public var fields: [String: Int] = [:]
        public var lines: [Line] = []

        public init() {}

        static func plain(_ s: String) -> String { String(s.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }) }

        /// The heading each column most likely has in this file.
        public static func match(_ heads: [String]) -> [String: String] {
            var out: [String: String] = [:]
            for c in columns {
                for name in c.names {
                    if let hit = heads.first(where: { plain($0) == name }) {
                        out[c.key] = hit
                        break
                    }
                }
            }
            return out
        }

        /// 8/3/2015, 2015-08-03 and 08-03-15 all become 2015-08-03. Anything else goes as it is, so a person sees it.
        public static func isoDate(_ value: String) -> String {
            let t = value.trimmingCharacters(in: .whitespacesAndNewlines)
            let first = t.split(whereSeparator: { $0 == " " || $0 == "T" }).first.map(String.init) ?? t
            let parts = first.split(whereSeparator: { $0 == "-" || $0 == "/" }).map(String.init)
            guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && Int($0) != nil }) else { return t }
            func two(_ s: String) -> String { s.count == 1 ? "0" + s : s }
            if parts[0].count == 4 { return "\(parts[0])-\(two(parts[1]))-\(two(parts[2]))" }
            guard parts[2].count == 4 || parts[2].count == 2 else { return t }
            let year = parts[2].count == 4 ? parts[2] : ((Int(parts[2]) ?? 0) > 50 ? "19" : "20") + parts[2]
            return "\(year)-\(two(parts[0]))-\(two(parts[1]))"
        }

        /// The file's rows under the server's own column names. A row with no student number is left out.
        public static func rows(_ file: [[String: String]], _ map: [String: String]) -> [[String: String]] {
            file.compactMap { r in
                var out: [String: String] = [:]
                for (key, head) in map where !head.isEmpty {
                    let value = r[head] ?? ""
                    out[key] = key == "birth_date" ? isoDate(value) : value
                }
                return (out["student_number"] ?? "").isEmpty ? nil : out
            }
        }

        public static func compareArgs(_ rows: [[String: String]]) -> [String: JSONValue] {
            ["p_rows": .array(rows.map { .object($0.mapValues { .string($0) }) })]
        }

        static func fieldWords(_ f: [String: JSONValue]) -> String {
            f.map { (name: $0.key, n: StudentRecordsScreens.int($0.value)) }.sorted { $0.n != $1.n ? $0.n > $1.n : $0.name < $1.name }
                .map { "\($0.name) \($0.n)" }.joined(separator: ", ")
        }

        mutating func add(_ json: JSONValue?) {
            for l in json?.array ?? [] {
                let number = StudentRecordsScreens.text(l["number"]) ?? ""
                let there = StudentRecordsScreens.text(l["there"]), here = StudentRecordsScreens.text(l["here"])
                lines.append(Line(id: lines.count, title: StudentRecordsScreens.text(l["name"]).map { "\($0) · \(number)" } ?? number,
                                  what: StudentRecordsScreens.text(l["what"]) ?? "",
                                  detail: [there.map { "Old system: \($0)" }, here.map { "Here: \($0)" }].compactMap { $0 }.joined(separator: " · ")))
            }
        }

        /// Takes in one piece's answer.
        public mutating func take(_ reply: JSONValue) {
            same += StudentRecordsScreens.int(reply["same"])
            different += StudentRecordsScreens.int(reply["different"])
            notHere += StudentRecordsScreens.int(reply["not_here"])
            for (k, n) in reply["fields"]?.object ?? [:] { fields[k, default: 0] += StudentRecordsScreens.int(n) }
            add(reply["lines"])
        }

        public func finishArgs(numbers: [String], filename: String) -> [String: JSONValue] {
            let counts: [String: JSONValue] = ["same": .number(Double(same)), "different": .number(Double(different)), "not_here": .number(Double(notHere)),
                                               "fields": .object(fields.mapValues { .number(Double($0)) })]
            return ["p_numbers": .array(numbers.map { .string($0) }), "p_filename": .string(filename), "p_counts": .object(counts)]
        }

        public mutating func finish(_ reply: JSONValue) {
            notThere = StudentRecordsScreens.int(reply["not_there"])
            add(reply["lines"])
        }

        public var words: String {
            if different + notHere + notThere == 0 { return "Everything matches." }
            return "\(StudentRecordsScreens.count(same, "student matches", "students match")). \(StudentRecordsScreens.count(different, "differs", "differ")), \(notHere) not here, \(notThere) not in the file."
        }
    }
}
