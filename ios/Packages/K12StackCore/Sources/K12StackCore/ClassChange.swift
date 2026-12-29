import Foundation

// Changing work after it was saved, on the phone (0830): the form, deleting or stopping it, another due date for one student, and a
// copy with a moved date. The website's same forms are in app/class-change.js. The server checks every step again and works out lateness
// and scores; the phone only shows and asks.

extension LearningScreens {
    /// One piece of work as its teacher may change it (assignment_editor).
    public struct WorkEditor: Sendable, Equatable {
        public struct Who: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var name: String
            public var isFor: Bool
            public var dueOn: String?
        }

        public var allowed: Bool
        public var reason: String?
        /// A district test: why nobody here changes it.
        public var locked: String?
        public var id: String
        public var classID: String
        public var title: String
        public var instructions: String?
        public var category: String?
        public var points: Double?
        public var dueOn: String?
        public var standards: [String]
        public var submissionType: String
        public var isQuiz: Bool
        public var isPosted: Bool
        public var stopped: Bool
        public var turnedIn: Int
        public var graded: Int
        public var scored: Int
        public var started: Int
        public var canDelete: Bool
        public var categories: [Category]
        public var classes: [Option]
        public var students: [Who]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            locked = LearningScreens.text(json["locked"])
            let w = json["work"]
            id = LearningScreens.id(w?["id"]) ?? ""
            classID = LearningScreens.id(w?["class"]) ?? ""
            title = LearningScreens.text(w?["title"]) ?? "Assignment"
            instructions = LearningScreens.text(w?["instructions"])
            category = LearningScreens.text(w?["category"])
            points = LearningScreens.number(w?["points"])
            dueOn = LearningScreens.text(w?["due_on"])
            standards = LearningScreens.list(w?["standards"])
            submissionType = LearningScreens.text(w?["submission_type"]) ?? "online"
            isQuiz = w?["kind"]?.string == "quiz"
            isPosted = w?["status"]?.string == "published"
            stopped = LearningScreens.flag(w?["stopped"])
            let far = json["so_far"]
            turnedIn = LearningScreens.int(far?["turned_in"])
            graded = LearningScreens.int(far?["graded"])
            scored = LearningScreens.int(far?["scored"])
            started = LearningScreens.int(far?["started"])
            canDelete = LearningScreens.flag(json["can_delete"])
            categories = (json["categories"]?.array ?? []).compactMap { row in
                guard let name = LearningScreens.text(row["name"]) else { return nil }
                return Category(name: name, weight: LearningScreens.number(row["weight"]) ?? 0)
            }
            classes = (json["classes"]?.array ?? []).compactMap { row in
                guard let id = LearningScreens.id(row["id"]) else { return nil }
                return Option(id, LearningScreens.plain(LearningScreens.text(row["name"]) ?? "Class"))
            }
            students = (json["students"]?.array ?? []).compactMap { row in
                guard let id = LearningScreens.id(row["id"]) else { return nil }
                return Who(id: id, name: LearningScreens.text(row["name"]) ?? "Student", isFor: LearningScreens.flag(row["for"]), dueOn: LearningScreens.text(row["due_on"]))
            }
        }

        /// "Turned in: 3 · Graded: 2".
        public var soFarWords: String { "Turned in: \(turnedIn) · Graded: \(graded)" }
        public var hasBegun: Bool { started > 0 }
        /// The students who have a due date of their own.
        public var ownDates: [Who] { students.filter { $0.isFor && $0.dueOn != nil } }
    }

    public static let changeWarning = "If you change the due date, lateness is worked out again for work already turned in. If you change the points, averages change right away. Grades already posted to a report card stay until you post them again."

    /// The website's "Change it" form, through change_assignment. The phone offers the first three TEKS to change and keeps any others.
    public static func changeForm(_ e: WorkEditor, standards: [Standard]) -> Form {
        let teks: [Option] = standards.filter { $0.active || e.standards.contains($0.id) }.map { Option($0.id, $0.pickerWords) }
        let kept: [String] = Array(e.standards.dropFirst(3))
        func now(_ i: Int) -> String? { i < e.standards.count ? e.standards[i] : nil }
        let categories: [Option] = e.categories.map { Option($0.name, "\($0.name) (\(figure($0.weight))%)") }
        var fields: [Field] = [
            Field("t", "Title", required: true, value: e.title),
            Field("c", "Category", .choice(categories), value: e.category),
            Field("p", "Points", help: "Leave empty to grade by TEKS mastery or feedback only.", value: e.points.map { figure($0) }),
        ]
        if e.scored > 0 {
            fields.append(Field("s", "Scores already given", .choice([Option("keep", "Keep the points: 17 stays 17"), Option("percent", "Keep the percent: 17 of 20 becomes 34 of 40")]),
                                required: true, help: "Only used if you change the points.", value: "keep"))
        }
        fields.append(Field("d", "Due date", .date, help: "Leave empty for no due date.", value: e.dueOn))
        if e.turnedIn == 0 {
            fields.append(Field("k", "Turned in", .choice([Option("online", "Online"), Option("in_class", "In class (paper)"), Option("none", "Nothing to turn in")]), required: true, value: e.submissionType))
        }
        fields.append(Field("s1", "TEKS", .choice(teks), value: now(0)))
        fields.append(Field("s2", "Another TEKS", .choice(teks), value: now(1)))
        fields.append(Field("s3", "Another TEKS", .choice(teks), value: now(2)))
        fields.append(Field("i", "Instructions", .longText, value: e.instructions))
        let intro = e.hasBegun ? "Students have started this. \(e.soFarWords). \(changeWarning)" : ""
        return Form("Change \(e.title)", intro: intro, fields: fields, submit: "Save the change",
                    steps: { v in
                        guard let title = answer(v, "t") else { return nil }
                        var points: JSONValue = .null
                        if let typed = answer(v, "p") {
                            guard let n = amount(typed), n >= 0 else { return nil }
                            points = .number(n)
                        }
                        var picked: [String] = []
                        for name in ["s1", "s2", "s3"] {
                            if let s = answer(v, name), !picked.contains(s) { picked.append(s) }
                        }
                        for s in kept where !picked.contains(s) { picked.append(s) }
                        let args: [String: JSONValue] = [
                            "p_id": .string(e.id), "p_title": .string(title), "p_instructions": opt(v, "i"), "p_category": opt(v, "c"),
                            "p_points": points, "p_due_date": opt(v, "d"), "p_standards": .array(picked.map { .string($0) }),
                            "p_submission_type": .string(answer(v, "k") ?? e.submissionType), "p_scores": .string(answer(v, "s") ?? "keep"),
                        ]
                        return [Step(.change_assignment, .object(args))]
                    },
                    done: { r in
                        let n = int(r["regraded"])
                        return n > 0 ? "Saved. Worked out again for \(count(n, "student", "students"))." : "Saved."
                    })
    }

    /// Delete work nobody has started, or stop giving work that somebody has. Nil when neither can be done now.
    public static func takeBackForm(_ e: WorkEditor) -> Form? {
        if e.canDelete {
            return Form("Delete \(e.title)?", intro: "Nobody has started it. It leaves the gradebook and the class page, and it can't be brought back.", submit: "Delete it",
                        confirm: "Delete \(e.title)?", steps: one(.delete_assignment, ["p_id": .string(e.id)]), done: { _ in "Deleted" })
        }
        guard e.isPosted, e.locked == nil else { return nil }
        return Form("Stop giving \(e.title)?", intro: "\(e.soFarWords). Work that students have started or that has a grade can't be deleted. " + stopWords, submit: "Stop giving it",
                    confirm: "Stop giving \(e.title)?", steps: one(.stop_assignment, ["p_id": .string(e.id)]), done: { _ in "Stopped" })
    }

    public static let stopWords = "If you stop giving it, those students keep their work and their grades, and the grades still count. Nobody else is asked for it any more, and it is no longer missing for them. You can give it again later."

    public static func giveAgainForm(_ e: WorkEditor) -> Form {
        Form("Give it again", submit: "Give it again", steps: one(.stop_assignment, ["p_id": .string(e.id), "p_stop": .bool(false)]),
             done: { r in flag(r["choose"]) ? "It is open again for the students who have it. Add others under Who gets it." : "Everyone has it again" })
    }

    /// Another due date for one student, through give_student_date.
    public static func studentDateForm(_ e: WorkEditor) -> Form {
        let who: [Option] = e.students.filter(\.isFor).map { Option($0.id, $0.name) }
        let now = e.dueOn.map { "The class's due date is \(day($0))." } ?? "The class has no due date."
        return Form("Another due date for one student", intro: "\(now) Only this student and their family see the other date.",
                    fields: [Field("s", "Student", .choice(who), required: true), Field("d", "Due date", .date, required: true, help: "If the work already came in, whether it was late is worked out again.")],
                    submit: "Give this date",
                    steps: { v in
                        guard let s = answer(v, "s"), let d = answer(v, "d") else { return nil }
                        return [Step(.give_student_date, .object(["p_assignment": .string(e.id), "p_student": .string(s), "p_due_date": .string(d)]))]
                    },
                    done: { r in "Saved. Due \(day(text(r["due_at"])))." })
    }

    public static func dateBackForm(_ e: WorkEditor, _ s: WorkEditor.Who) -> Form {
        Form("Take it back", intro: "\(s.name) goes back to the class's date.", submit: "Take it back",
             steps: one(.give_student_date, ["p_assignment": .string(e.id), "p_student": .string(s.id), "p_due_date": .null]), done: { _ in "Back to the class's date" })
    }

    /// " Check these dates, there is no school that day: Essay (Nov 27, 2026)." after a copy, or "".
    public static func offDayWords(_ r: JSONValue) -> String {
        let rows: [String] = (r["off_days"]?.array ?? []).prefix(5).map { "\(text($0["title"]) ?? "") (\(day(text($0["due_on"]))))" }
        return rows.isEmpty ? "" : " Check these dates, there is no school that day: \(rows.joined(separator: ", "))."
    }

    /// A copy of one piece of work in one of the teacher's classes, its due date moved by the days they pick.
    public static func copyWorkForm(_ e: WorkEditor) -> Form {
        var fields: [Field] = [Field("to", "To", .choice(e.classes), required: true, value: e.classID)]
        if let due = e.dueOn {
            fields.append(Field("n", "Move the due date by this many days", help: "Now \(day(due)). Leave empty for no due date.", value: "7"))
        }
        return Form("Copy \(e.title)", intro: "The copy is a draft. Students, work and grades are not copied.", fields: fields, submit: "Copy it",
                    steps: { v in
                        guard let to = answer(v, "to") else { return nil }
                        var days: JSONValue = .null
                        if let typed = answer(v, "n") {
                            guard let n = Int(typed) else { return nil }
                            days = .number(Double(n))
                        }
                        return [Step(.copy_assignment, .object(["p_id": .string(e.id), "p_to": .string(to), "p_shift_days": days]))]
                    },
                    done: { r in
                        "Copied as a draft." + (flag(r["no_category"]) ? " That class has no category by the same name, so choose one." : "") + offDayWords(r)
                    })
    }
}

// MARK: - Categories and weights (0831)

extension LearningScreens {
    /// A class's grading categories, the district's own, and whether the teacher may change them (class_categories).
    public struct Weights: Sendable, Equatable {
        public struct Row: Sendable, Equatable, Hashable {
            public var id: String
            public var name: String
            public var weight: Double
            public var drop: Int
            public var work: Int
        }

        public var allowed: Bool
        public var locked: Bool
        public var same: Bool
        public var noCategory: Int
        public var rows: [Row]
        public var district: [Category]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            locked = LearningScreens.flag(json["locked"])
            same = LearningScreens.flag(json["same"])
            noCategory = LearningScreens.int(json["no_category"])
            rows = (json["categories"]?.array ?? []).compactMap { r in
                guard let id = LearningScreens.id(r["id"]) else { return nil }
                return Row(id: id, name: LearningScreens.text(r["name"]) ?? "", weight: LearningScreens.number(r["weight"]) ?? 0, drop: LearningScreens.int(r["drop"]), work: LearningScreens.int(r["work"]))
            }
            district = (json["district"]?.array ?? []).compactMap { r in
                guard let name = LearningScreens.text(r["name"]) else { return nil }
                return Category(name: name, weight: LearningScreens.number(r["weight"]) ?? 0)
            }
        }

        /// "Daily work 40%, Assessments 60%".
        public var districtWords: String { district.map { "\($0.name) \(LearningScreens.figure($0.weight))%" }.joined(separator: ", ") }
        /// Categories with work in them that the district's set doesn't have.
        public var leaving: [Row] {
            let names = Set(district.map { $0.name.lowercased() })
            return rows.filter { $0.work > 0 && !names.contains($0.name.lowercased()) }
        }
    }

    static func averagesWords(_ r: JSONValue) -> String {
        let n = int(r["changed"])
        return n > 0 ? "Saved. \(count(n, "average", "averages")) changed." : "Saved. No average changed."
    }

    /// The website's Categories and weights, through save_categories. An empty name takes a category out; two empty places are for new ones.
    public static func categoriesForm(_ w: Weights, classID: String) -> Form {
        var fields: [Field] = []
        let places = min(w.rows.count + 2, 12)
        for i in 0..<places {
            let row: Weights.Row? = i < w.rows.count ? w.rows[i] : nil
            let help = row.map { "Assignments: \($0.work). Empty the name to take it out." } ?? "Leave it empty if you don't need another."
            fields.append(Field("n\(i)", row == nil ? "Another category" : "Category", help: help, value: row?.name))
            fields.append(Field("w\(i)", "Percent", .number, value: row.map { figure($0.weight) }))
        }
        let busy: [Option] = w.rows.map { Option($0.name, $0.name) }
        if w.rows.contains(where: { $0.work > 0 }) {
            fields.append(Field("to", "Work in a category you take out goes to", .choice(busy), help: "Only used if you take one out."))
        }
        return Form("Categories and weights", intro: "The percents add up to 100. Averages change as soon as you save. Grades already posted to a report card stay until you post them again.", fields: fields,
                    steps: { v in
                        var out: [JSONValue] = []
                        for i in 0..<places {
                            guard let name = answer(v, "n\(i)") else { continue }
                            guard let weight = amount(answer(v, "w\(i)")), weight >= 0 else { return nil }
                            var one: [String: JSONValue] = ["name": .string(name), "weight": .number(weight)]
                            if i < w.rows.count {
                                one["id"] = .string(w.rows[i].id)
                                one["drop"] = .number(Double(w.rows[i].drop))
                            }
                            out.append(.object(one))
                        }
                        return out.isEmpty ? nil : [Step(.save_categories, .object(["p_class": .string(classID), "p_categories": .array(out), "p_move_to": opt(v, "to")]))]
                    },
                    done: { r in averagesWords(r) })
    }

    /// Take the district's own set: the only change while the district holds them.
    public static func districtCategoriesForm(_ w: Weights, classID: String) -> Form {
        var fields: [Field] = []
        if !w.leaving.isEmpty {
            let names = w.leaving.map(\.name).joined(separator: ", ")
            fields.append(Field("to", "Work in \(names) goes to", .choice(w.district.map { Option($0.name, $0.name) }), required: true))
        }
        return Form("Use the district's categories", intro: "The district's categories: \(w.districtWords).", fields: fields, submit: "Use the district's categories",
                    steps: { v in [Step(.save_categories, .object(["p_class": .string(classID), "p_categories": .null, "p_move_to": opt(v, "to")]))] },
                    done: { r in averagesWords(r) })
    }
}
