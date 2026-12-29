import Foundation

// A stack used on its own (0520 to 0534). Where the stack it used to lean on is off, its own screens do that step here, or
// say who to tell. The server says which are on (whoami's apps) and decides again on every call.

extension StudentRecordsScreens {
    /// A class whose grades are typed in for the open period, because there is no gradebook to post from.
    public struct EnterClass: Sendable, Equatable, Identifiable {
        public struct Student: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var grade: Double?
            public var comment: String? = nil
        }

        public var id: String
        public var name: String
        public var teacher: String
        public var posted: Int
        public var students: [Student]

        init?(json: JSONValue) {
            guard let id = StudentRecordsScreens.id(json["id"]) else { return nil }
            self.id = id
            name = StudentRecordsScreens.text(json["name"]) ?? "Class"
            teacher = StudentRecordsScreens.text(json["teacher"]) ?? ""
            posted = StudentRecordsScreens.int(json["posted"])
            students = EnterClass.students(json["students"])
        }

        static func students(_ json: JSONValue?) -> [Student] {
            StudentRecordsScreens.rows(json).compactMap { s in
                guard let id = StudentRecordsScreens.id(s["id"]) else { return nil }
                return Student(id: id, name: StudentRecordsScreens.text(s["name"]) ?? "", grade: StudentRecordsScreens.number(s["grade"]),
                               comment: StudentRecordsScreens.text(s["comment"]))
            }
        }

        public var enteredWords: String { posted >= students.count ? "All entered" : "\(posted) of \(students.count)" }
    }

    /// One number for each student, filled with the grade on file. A blank is left out, never sent as a zero.
    public static func enterGradesForm(_ c: EnterClass, _ g: GradesScreen) -> Form? {
        guard let open = g.openID else { return nil }
        return Form("\(c.name): \(g.openName ?? "")",
                    intro: "Leave a student blank if there is no grade yet. You can change a grade here until the period closes.",
                    fields: c.students.map { Field($0.id, $0.name, .number, value: $0.grade.map { figure($0) } ?? "") },
                    submit: "Save",
                    steps: { v in
                        var grades: [String: JSONValue] = [:]
                        for s in c.students { if let typed = answer(v, s.id) { grades[s.id] = .string(typed) } }
                        guard !grades.isEmpty else { return nil }
                        return [Step(.enter_class_grades, .object(["p_class": str(c.id), "p_period": str(open), "p_grades": .object(grades)]))]
                    },
                    done: { reply in "\(int(reply["posted"])) saved." })
    }

    /// Extra points a course adds in the weighted average (set_course_weight), from the district's own grading policy.
    public struct CourseWeights: Sendable, Equatable {
        public struct Course: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var extra: Double
            public var label: String?
        }

        public var on: Bool
        public var courses: [Course]

        init?(json: JSONValue) {
            guard !json.isNull else { return nil }
            on = StudentRecordsScreens.flag(json["on"])
            courses = StudentRecordsScreens.rows(json["courses"]).compactMap { c in
                guard let id = StudentRecordsScreens.id(c["id"]) else { return nil }
                return Course(id: id, name: StudentRecordsScreens.text(c["name"]) ?? "", extra: StudentRecordsScreens.number(c["extra"]) ?? 0,
                              label: StudentRecordsScreens.text(c["label"]))
            }
        }

        public var weighted: [Course] { courses.filter { $0.extra > 0 } }
        public var words: String {
            on ? "Transcripts show a weighted average with these points added."
                : "The weighted average is off, so these change nothing yet. It is turned on in Settings › Grades and transcripts."
        }
    }

    public static func courseWeightForm(_ w: CourseWeights) -> Form {
        Form("Set a course's extra points", intro: "From the district's own grading policy.",
             fields: [Field("course", "Course", .choice(w.courses.map { Option($0.id, $0.name) }), required: true),
                      Field("extra", "Extra points", .number, required: true, help: "Added to the course's final grade in the weighted average. Enter 0 to take a weight off."),
                      Field("label", "Why", help: "Such as Honors.")],
             submit: "Save",
             steps: { v in
                 let extra = decimal(v, "extra")
                 guard !extra.isNull else { return nil }
                 return [Step(.set_course_weight, .object(["p_course": opt(v, "course"), "p_extra": extra, "p_label": opt(v, "label")]))]
             },
             done: { _ in "Saved." })
    }

    public static func enterOneGradeForm(_ g: GradesScreen) -> Form? {
        guard let open = g.openID else { return nil }
        return Form("Enter one grade",
                    fields: [Field("student", "Student", .choice(g.studentNumbers), required: true), Field("course", "Course", .choice(g.courses), required: true),
                             Field("grade", "Grade", .number, required: true), Field("comment", "Comment for the family", .longText)],
                    submit: "Save",
                    steps: { v in
                        [Step(.enter_period_grade, .object(["p_student": opt(v, "student"), "p_course": opt(v, "course"), "p_period": str(open),
                                                            "p_grade": decimal(v, "grade"), "p_comment": opt(v, "comment")]))]
                    },
                    done: { reply in text(reply["said"]) ?? "Saved." })
    }

    public static func courseForm() -> Form {
        Form("Add a course", intro: "Use the same number again to change a course. A whole catalog loads on Import.",
             fields: [Field("code", "Course number", required: true), Field("title", "Title", required: true), Field("subject", "Subject"),
                      Field("credit", "High school credit", .number)],
             submit: "Save",
             steps: { v in
                 [Step(.save_course, .object(["p_code": opt(v, "code"), "p_title": opt(v, "title"), "p_subject": opt(v, "subject"), "p_credit": decimal(v, "credit")]))]
             },
             done: { _ in "Saved." })
    }
}

extension LearningScreens {
    /// A grading period a class's averages can be sent for, when Student Records is off (grade_posting).
    public struct PostingPeriod: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var postedAt: String?
    }

    /// Nil when posting is not done here: with Student Records on, it stays on Report cards.
    public static func postingPeriods(_ json: JSONValue) -> [PostingPeriod]? {
        guard json["here"]?.bool == true else { return nil }
        return (json["periods"]?.array ?? []).compactMap { p in
            guard let id = p["id"]?.string else { return nil }
            return PostingPeriod(id: id, name: p["name"]?.string ?? "", postedAt: p["posted_at"]?.string)
        }
    }

    public static func postAloneForm(_ classID: String, _ periods: [PostingPeriod]) -> Form {
        Form("Post grades for a grading period",
             intro: "Sends each student's average for the work due in that period to your student records office. You can post again if a grade changes.",
             fields: [Field("period", "Grading period", .choice(periods.map { p in
                 Option(p.id, p.postedAt.map { "\(p.name), posted \(HRScreens.day(String($0.prefix(10))))" } ?? p.name)
             }), required: true)],
             submit: "Post",
             steps: { v in
                 guard let period = SafetyScreens.answer(v, "period") else { return nil }
                 return [Step(.post_class_grades, .object(["p_class": .string(classID), "p_period": .string(period)]))]
             },
             done: { reply in "\(SafetyScreens.int(reply["posted"])) posted, \(SafetyScreens.int(reply["ungraded"])) with no grade yet." })
    }
}

extension TechnologyScreens {
    /// Add a supply to the depot's shelf (save_supply). `finance`: Business and Finance is on, so the vendor and the
    /// account are its own records and not only what the person types.
    public static func addSupplyForm(finance: Bool) -> Form {
        Form("Add a supply", intro: "A number already on the shelf is replaced, count and all.",
             fields: [Field("key", "Supply number", required: true), Field("name", "Name", required: true), Field("place", "Where it is kept", required: true),
                      Field("on_hand", "On hand (count)", .number, required: true, value: "0"), Field("point", "Reorder at", .number, value: "0"),
                      Field("qty", "Order quantity", .number, value: "0"), Field("cost", "Unit cost", .number, value: "0"),
                      Field("vendor", "Vendor", help: finance ? "The number or name Purchasing has." : "Who you buy it from."),
                      Field("account", "Account code", help: finance ? "Needed to ask for more." : "If you know it. It is not checked here."),
                      Field("days", "Days for delivery", .number)],
             submit: "Save",
             steps: { v in
                 func n(_ name: String) -> JSONValue { amount(v[name]).map { .number($0) } ?? .number(0) }
                 func words(_ name: String) -> JSONValue { SafetyScreens.opt(SafetyScreens.answer(v, name)) }
                 let days: JSONValue = SafetyScreens.wholeNumber(v["days"]).map { .number(Double($0)) } ?? .null
                 return [Step(.save_supply, .object(["p_key": words("key"), "p_name": words("name"), "p_location_key": words("place"), "p_on_hand": n("on_hand"),
                                                     "p_reorder_point": n("point"), "p_reorder_qty": n("qty"), "p_unit_cost": n("cost"), "p_vendor": words("vendor"),
                                                     "p_account_key": words("account"), "p_lead_days": days]))]
             },
             done: { _ in "Saved." })
    }
}

extension HRScreens {
    /// The words of a step that tells Payroll, for a district whose payroll is not here: nobody was told, so the person
    /// is asked to tell them.
    public static func payrollElsewhere(_ words: String) -> String {
        guard words.range(of: "payroll", options: .caseInsensitive) != nil else { return words }
        return words.replacingOccurrences(of: "Payroll is told; Technology isn't.", with: "Tell your payroll office and Technology.")
            .replacingOccurrences(of: "; payroll was told.", with: ". Tell your payroll office.")
            .replacingOccurrences(of: "Payroll will dock", with: "Tell your payroll office to dock")
            .replacingOccurrences(of: #"Payroll (was|is) told"#, with: "Tell your payroll office", options: .regularExpression)
    }

    /// The steps everyone hired from now on gets (onboarding_checklist).
    public struct HireChecklist: Sendable, Equatable {
        public struct Item: Sendable, Equatable, Identifiable {
            public var id: String
            public var title: String
            public var employee: Bool
            public var days: Int
            public var closesItself: Bool

            public var whoWords: String { employee ? "Employee" : "HR" }
            public var dueWords: String {
                switch days {
                case 0: return "The first day"
                case 1: return "1 day after the first day"
                case -1: return "1 day before the first day"
                case 2...: return "\(days) days after the first day"
                default: return "\(-days) days before the first day"
                }
            }
        }

        public var canChange: Bool
        public var steps: [Item]

        /// Nil for someone the checklist is not for, and on a server that has none yet.
        public init?(json: JSONValue) {
            guard json["allowed"]?.bool == true else { return nil }
            canChange = json["can_change"]?.bool ?? false
            steps = (json["steps"]?.array ?? []).compactMap { s in
                guard let key = s["key"]?.string else { return nil }
                return Item(id: key, title: s["title"]?.string ?? key, employee: s["who"]?.string == "employee", days: Int(s["days"]?.number ?? 0),
                            closesItself: s["closes_itself"]?.bool ?? false)
            }
        }
    }

    public static func checklistForm(_ item: HireChecklist.Item?) -> Form {
        Form(item == nil ? "Add a step" : "Change the step",
             fields: [Field("title", "What the person reads", required: true, value: item?.title),
                      Field("who", "Who does it", .choice([Option("hr", "HR"), Option("employee", "The employee")]), required: true, value: item?.employee == true ? "employee" : "hr"),
                      Field("days", "Days after the first day", required: true, help: "Less than 0 means before it.", value: String(item?.days ?? 0))],
             steps: { v in
                 guard let days = SafetyScreens.answer(v, "days").flatMap({ Int($0) }) else { return nil }
                 return [Step(.save_onboarding_step, .object(["p_key": SafetyScreens.opt(item?.id), "p_title": SafetyScreens.opt(SafetyScreens.answer(v, "title")),
                                                              "p_who": SafetyScreens.opt(SafetyScreens.answer(v, "who")), "p_days": .number(Double(days))]))]
             })
    }

    public static func takeStepAwayForm(_ item: HireChecklist.Item) -> Form {
        Form(item.title, submit: "Take it away", confirm: "Take \"\(item.title)\" off the checklist?",
             steps: one(.save_onboarding_step, ["p_key": .string(item.id), "p_title": .string(item.title), "p_remove": .bool(true)]), done: { _ in "Taken off the checklist." })
    }
}
