import Foundation

// Courses for staff on the phone (0409): My courses for everyone and Staff courses for Human Resources, the website's
// app/pages/staff-courses.js. The server marks each question and sends the right answer only once it is answered. This
// file reads the server's answers and builds the arguments.

public enum StaffCourses {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    static func text(_ json: JSONValue?) -> String? { LearningScreens.text(json) }
    static func int(_ json: JSONValue?) -> Int { LearningScreens.int(json) }
    static func whole(_ json: JSONValue?) -> Int? { LearningScreens.number(json).map { Int($0) } }

    // MARK: My courses (my_staff_courses)

    public struct Mine: Sendable, Equatable {
        public struct Course: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var title: String
            public var about: String?
            public var minutes: Int?
            public var steps: Int
            public var done: Int
            public var required: Bool
            public var due: String?
            public var overdue: Bool
            public var finishedOn: String?
            public var status: String

            public var isFinished: Bool { status == "Finished" }

            /// "2 of 5 done", "Overdue, due Oct 1, 2026", "Finished Sep 3, 2026".
            public var stateWords: String {
                if isFinished { return finishedOn.map { "Finished \(HRScreens.moment($0))" } ?? "Done this year" }
                var parts: [String] = []
                if status == "Started" { parts.append("\(done) of \(steps) done") }
                if !required { parts.append("Not required") } else if let due { parts.append("\(overdue ? "Overdue, due" : "Due") \(LearningScreens.day(due))") }
                return parts.joined(separator: " · ")
            }

            public var moreWords: String { [minutes.map { "About \($0) minutes" }, about].compactMap { $0 }.joined(separator: " · ") }
            public var tone: String { isFinished ? "ok" : overdue ? "bad" : required ? "warn" : "" }
        }

        public var reason: String?
        public var courses: [Course]

        public init(json: JSONValue) {
            reason = LearningScreens.refusal(json)
            courses = (json["courses"]?.array ?? []).compactMap { c in
                guard let id = LearningScreens.id(c["id"]) else { return nil }
                return Course(id: id, title: LearningScreens.plain(text(c["title"])), about: text(c["about"]), minutes: whole(c["minutes"]), steps: int(c["steps"]),
                              done: int(c["done"]), required: c["required"]?.bool ?? false, due: text(c["due"]), overdue: c["due_status"]?.string == "Overdue",
                              finishedOn: text(c["finished_on"]), status: c["status"]?.string ?? "")
            }
        }

        public var intro: String {
            let waiting = courses.filter { $0.required && !$0.isFinished }.count
            return waiting == 0 ? "Nothing required is waiting for you." : "\(LearningScreens.count(waiting, "required course", "required courses")) to finish. You can stop part way and come back."
        }
    }

    // MARK: Taking one (staff_course, start_staff_course, do_course_step)

    public struct Page: Sendable, Equatable, Identifiable {
        public var id: String
        public var isQuestion: Bool
        public var title: String
        public var body: String?
        public var link: String?
        public var choices: [String]
        public var done: Bool
        public var chose: Int?
        public var right: Bool
        /// Only once it is answered.
        public var answer: Int?
        public var why: String?

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            isQuestion = json["kind"]?.string == "check"
            title = text(json["title"]) ?? ""
            body = text(json["body"])
            link = text(json["link"])
            choices = LearningScreens.list(json["choices"])
            done = json["done"]?.bool ?? false
            chose = whole(json["chose"])
            right = json["right"]?.bool ?? false
            answer = whole(json["answer"])
            why = text(json["why"])
        }

        public func choice(_ n: Int?) -> String {
            guard let n, choices.indices.contains(n - 1) else { return "" }
            return choices[n - 1]
        }

        /// The web address of the link, when it is one.
        public var address: URL? {
            guard let link, let url = URL(string: link), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
            return url
        }
    }

    public struct Taking: Sendable, Equatable {
        public var id: String
        public var reason: String?
        public var title: String
        public var about: String?
        public var minutes: Int?
        public var passMark: Int
        public var started: Bool
        public var finished: Bool
        public var passed: Bool
        public var score: Int
        public var finishedAt: String?
        public var pages: [Page]

        public init(json: JSONValue) {
            id = LearningScreens.id(json["id"]) ?? ""
            reason = LearningScreens.refusal(json)
            title = LearningScreens.plain(text(json["title"]))
            about = text(json["about"])
            minutes = whole(json["minutes"])
            passMark = int(json["pass_mark"])
            started = json["started"]?.bool ?? false
            finished = json["finished"]?.bool ?? false
            passed = json["passed"]?.bool ?? false
            score = int(json["score"])
            finishedAt = text(json["finished_at"])
            pages = (json["steps"]?.array ?? []).compactMap { Page(json: $0) }
        }

        /// The page or question to do now, while the course is under way.
        public var now: Page? { started && !finished ? pages.first { !$0.done } : nil }
        /// What shows on the screen: everything done, then the one to do now.
        public var shown: [Page] { started ? pages.filter { $0.done || $0.id == now?.id } : [] }
        public func number(_ p: Page) -> Int { (pages.firstIndex { $0.id == p.id } ?? 0) + 1 }

        /// "Finish" when Human Resources took out the only step left.
        public var startLabel: String { !started ? "Start" : finished ? "Take it again" : "Finish" }

        public var headWords: String {
            var parts = [LearningScreens.count(pages.count, "step", "steps")]
            if let minutes { parts.append("about \(minutes) minutes") }
            if started && !finished { parts.append("\(pages.filter(\.done).count) done") }
            return parts.joined(separator: " · ")
        }

        public var resultWords: String? {
            guard finished else { return nil }
            return passed ? "Finished \(HRScreens.moment(finishedAt)), with \(score)%." : "You got \(score)%, and this course needs \(passMark)%. Look over what you missed, then take it again."
        }

        public var startWords: String {
            let about = self.about ?? "Read each page and answer each question."
            return pages.contains(where: \.isQuestion) ? "\(about)\n\nYour first answer to each question counts. You need \(passMark)%." : about
        }
    }

    public static func openArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    /// A page read, or a question answered with a choice counted from 1.
    public static func stepArgs(course: String, page: String, choice: Int?) -> JSONValue {
        .object(["p_id": .string(course), "p_step": .string(page), "p_choice": choice.map { .number(Double($0)) } ?? .null])
    }

    // MARK: Human Resources (staff_courses_overview, staff_course_people)

    public struct Overview: Sendable, Equatable {
        public struct Course: Sendable, Equatable, Identifiable, Hashable {
            public var id: String
            public var title: String
            public var status: String
            public var requirement: String?
            public var pages: Int
            public var questions: Int
            public var finished: Int
            public var taking: Int

            public var detail: String { "\(status) · \(finished) finished" + (taking > 0 ? ", \(taking) partway" : "") }
            public var more: String {
                "\(LearningScreens.count(pages, "page", "pages")), \(LearningScreens.count(questions, "question", "questions")) · \(requirement.map { "Counts for \($0)" } ?? "Nothing required")"
            }
            public var tone: String { status == "Open" ? "ok" : status == "Draft" ? "warn" : "" }
        }

        public var reason: String?
        public var canEdit: Bool
        public var courses: [Course]
        public var requirements: [Option]

        public init(json: JSONValue) {
            reason = LearningScreens.refusal(json)
            canEdit = json["can_edit"]?.bool ?? false
            courses = (json["courses"]?.array ?? []).compactMap { c in
                guard let id = LearningScreens.id(c["id"]) else { return nil }
                return Course(id: id, title: LearningScreens.plain(text(c["title"])), status: c["status"]?.string ?? "", requirement: text(c["requirement"]), pages: int(c["pages"]),
                              questions: int(c["questions"]), finished: int(c["finished"]), taking: int(c["taking"]))
            }
            requirements = [Option("", "Nothing required")] + (json["requirements"]?.array ?? []).compactMap { r in
                LearningScreens.id(r["id"]).map { Option($0, text(r["name"])) }
            }
        }
    }

    public struct Taker: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var status: String
        public var detail: String
        public var tone: String {
            switch status {
            case "Finished": return "ok"
            case "Taking it": return "warn"
            case "Not started": return ""
            default: return "bad"
            }
        }
    }

    /// "4 people still have to start it.", or nil when nobody is waiting.
    public static func notStartedWords(_ json: JSONValue) -> String? {
        let n = int(json["not_started"])
        if n == 0 { return nil }
        return n == 1 ? "1 person still has to start it." : "\(n) people still have to start it."
    }

    /// "The first 200 of 9,001", or nil when everyone is listed.
    public static func takersNote(_ json: JSONValue) -> String? {
        let shown = json["people"]?.array?.count ?? 0, total = int(json["total"])
        return total > shown ? "The first \(shown) of \(total), with whoever still has to finish at the top. Find a person by name." : nil
    }

    public static func peopleArgs(_ id: String, find: String) -> JSONValue {
        .object(["p_id": .string(id), "p_find": find.isEmpty ? .null : .string(find)])
    }

    public static func takers(_ json: JSONValue) -> [Taker] {
        (json["people"]?.array ?? []).compactMap { p in
            guard let id = LearningScreens.id(p["person"]) else { return nil }
            let parts: [String?] = [text(p["title"]), whole(p["score"]).map { "\($0)%" }, HRScreens.moment(text(p["on"])),
                                    int(p["tries"]) > 0 ? LearningScreens.count(int(p["tries"]), "try", "tries") : nil]
            return Taker(id: id, name: LearningScreens.plain(text(p["name"])), status: p["status"]?.string ?? "", detail: parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
        }
    }

    public static func statusForm(_ id: String, title: String, opening: Bool) -> Form {
        Form(opening ? "Open to staff" : "Close the course", submit: opening ? "Open it" : "Close it",
             confirm: opening ? "Everyone on staff will see \(title) on My courses." : "\(title) leaves everyone's list. What people finished stays.",
             steps: { _ in [Step(.set_staff_course_status, .object(["p_id": .string(id), "p_status": .string(opening ? "Open" : "Closed")]))] },
             done: { _ in opening ? "Open to staff." : "Closed." })
    }

    // MARK: Writing one (staff_course_edit, save_staff_course)

    /// A course as Human Resources writes it. Each change sends the whole course, as the website does.
    public struct Editor: Sendable, Equatable {
        public var id: String?
        public var reason: String?
        public var title: String
        public var status: String
        var whole: [String: JSONValue]
        public var steps: [JSONValue]

        public init(json: JSONValue) {
            id = LearningScreens.id(json["id"])
            reason = LearningScreens.refusal(json)
            title = text(json["title"]) ?? ""
            status = json["status"]?.string ?? ""
            whole = Dictionary(uniqueKeysWithValues: ["title", "about", "minutes", "requirement", "pass_mark", "updated_at"].map { ($0, json[$0] ?? .null) })
            steps = json["steps"]?.array ?? []
        }

        /// A course not saved yet.
        public init() { self.init(json: .object(["pass_mark": .number(80)])) }

        func save(_ steps: [JSONValue]? = nil, changing: [String: JSONValue] = [:]) -> [Step] {
            var p = whole.merging(changing) { _, new in new }
            p["steps"] = .array(steps ?? self.steps)
            return [Step(.save_staff_course, .object(["p_id": SafetyScreens.opt(id), "p": .object(p)]))]
        }

        public func isQuestion(_ i: Int) -> Bool { steps.indices.contains(i) && steps[i]["kind"]?.string == "check" }
        public func stepTitle(_ i: Int) -> String { steps.indices.contains(i) ? "\(i + 1). \(text(steps[i]["title"]) ?? "")" : "" }
        public func stepDetail(_ i: Int) -> String {
            guard isQuestion(i) else { return "Page" }
            let choices = LearningScreens.list(steps[i]["choices"]), n = int(steps[i]["answer"])
            return "Question · right answer: \(choices.indices.contains(n - 1) ? choices[n - 1] : "")"
        }
    }

    public static func detailsForm(_ c: Editor, requirements: [Option]) -> Form {
        Form(c.id == nil ? "New course" : "Course details", fields: [
            Field("title", "Title", required: true, value: c.title), Field("about", "What it covers", .longText, value: text(c.whole["about"])),
            Field("requirement", "Finishing it counts for", .choice(requirements), value: text(c.whole["requirement"])),
            Field("minutes", "About how many minutes", .number, value: whole(c.whole["minutes"]).map { String($0) }),
            Field("pass", "Percent needed to pass", .number, required: true, value: whole(c.whole["pass_mark"]).map { String($0) }),
        ], steps: { v -> [Step]? in
            func number(_ name: String) -> JSONValue { SafetyScreens.answer(v, name).flatMap { Double($0) }.map { .number($0.rounded()) } ?? .null }
            return c.save(changing: ["title": SafetyScreens.opt(SafetyScreens.answer(v, "title")), "about": SafetyScreens.opt(SafetyScreens.answer(v, "about")),
                                     "requirement": SafetyScreens.opt(SafetyScreens.answer(v, "requirement")), "minutes": number("minutes"), "pass_mark": number("pass")])
        }, done: { _ in c.id == nil ? "Saved as a draft. Add its pages and questions, then open it to staff." : "Saved." })
    }

    /// Adds a page, or changes the one at `at`.
    public static func pageForm(_ c: Editor, at: Int?) -> Form {
        let old = at.map { c.steps[$0] }
        return Form(at == nil ? "Add a page" : "Change the page", fields: [
            Field("title", "Heading", required: true, value: text(old?["title"])), Field("body", "What it says", .longText, value: text(old?["body"])),
            Field("link", "A link, such as a video", value: text(old?["link"])),
        ], steps: { v in
            put(c, at, ["id": old?["id"] ?? .null, "kind": .string("read"), "title": SafetyScreens.opt(SafetyScreens.answer(v, "title")),
                        "body": SafetyScreens.opt(SafetyScreens.answer(v, "body")), "link": SafetyScreens.opt(SafetyScreens.answer(v, "link"))])
        })
    }

    /// Adds a question, or changes the one at `at`. A blank choice is left out, and the right answer keeps its words.
    public static func questionForm(_ c: Editor, at: Int?) -> Form {
        let old = at.map { c.steps[$0] }, had = LearningScreens.list(old?["choices"]), right = int(old?["answer"])
        var fields: [Field] = [Field("title", "Question", .longText, required: true, value: text(old?["title"]))]
        for i in 0..<6 {
            fields.append(Field("c\(i)", "Choice \(i + 1)", required: i < 2, value: had.indices.contains(i) ? had[i] : nil))
        }
        let numbers: [Option] = (1...6).map { Option(String($0), "Choice \($0)") }
        fields.append(Field("answer", "The right one", .choice(numbers), required: true, value: right > 0 ? String(right) : nil))
        fields.append(Field("why", "Why (shown after they answer)", .longText, value: text(old?["why"])))
        return Form(at == nil ? "Add a question" : "Change the question", fields: fields, steps: { v -> [Step]? in
            let words: [String?] = (0..<6).map { SafetyScreens.answer(v, "c\($0)") }
            guard let n = SafetyScreens.answer(v, "answer").flatMap({ Int($0) }), words.indices.contains(n - 1), words[n - 1] != nil else { return nil }
            let kept: [JSONValue] = words.compactMap { $0 }.map { JSONValue.string($0) }
            let place = words[0..<n].compactMap { $0 }.count
            return put(c, at, ["id": old?["id"] ?? .null, "kind": .string("check"), "title": SafetyScreens.opt(SafetyScreens.answer(v, "title")),
                               "choices": .array(kept), "answer": .number(Double(place)), "why": SafetyScreens.opt(SafetyScreens.answer(v, "why"))])
        })
    }

    private static func put(_ c: Editor, _ at: Int?, _ step: [String: JSONValue]) -> [Step] {
        var all = c.steps
        if let at, all.indices.contains(at) { all[at] = .object(step) } else { all.append(.object(step)) }
        return c.save(all)
    }

    public static func moveUpForm(_ c: Editor, at i: Int) -> Form {
        var all = c.steps
        if i > 0, all.indices.contains(i) { all.swapAt(i, i - 1) }
        let moved = all
        return Form("Move it up", intro: c.stepTitle(i), submit: "Move up", steps: { _ in c.save(moved) }, done: { _ in "Moved." })
    }

    public static func removeForm(_ c: Editor, at i: Int) -> Form {
        var all = c.steps
        if all.indices.contains(i) { all.remove(at: i) }
        let left = all
        return Form("Remove it", submit: "Remove", confirm: "\(c.stepTitle(i)) comes out of the course.", steps: { _ in c.save(left) }, done: { _ in "Removed." })
    }
}
