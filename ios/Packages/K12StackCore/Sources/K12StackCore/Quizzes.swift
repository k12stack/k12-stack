import Foundation

// Quizzes and question banks on the phone (0402): the website's Quizzes screen (app/pages/quizzes.js). The key marks
// the answers on the server, and a paper being answered never carries it. K12 Stack records nothing else a student does
// on their computer during a quiz. Results name students, so nothing here goes to Siri, Spotlight, a widget or a
// notification. This file only reads the server's answers and builds the arguments.

public enum Quizzes {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    public static let watchesNothing = "K12 Stack doesn't watch or record what else a student does on their computer during a quiz."

    public enum Kind: String, Sendable, CaseIterable, Identifiable {
        case choice, multi, true_false, blank, number, match, order, essay
        /// Something to read in front of several questions (0680). It has no points and no answer.
        case passage
        public var id: String { rawValue }

        public var words: String {
            switch self {
            case .choice: return "One answer"
            case .multi: return "Several answers"
            case .true_false: return "True or false"
            case .blank: return "Fill in the blanks"
            case .number: return "A number"
            case .match: return "Match"
            case .order: return "Put in order"
            case .essay: return "Written answer"
            case .passage: return "Something to read first"
            }
        }

        /// The kinds a question bank keeps: something to read stays with its quiz.
        public static var forBanks: [Kind] { allCases.filter { $0 != .passage } }
    }

    public static let passageWords = "Read this first. The questions after it are about it."

    /// The number a question shows. Something to read has none, and isn't counted.
    public static func number(_ questions: [Question], at index: Int) -> Int {
        questions.prefix(index + 1).filter { $0.kind != .passage }.count
    }

    public struct Choice: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var text: String

        public init(id: String, text: String) {
            self.id = id
            self.text = text
        }
    }

    static func choices(_ json: JSONValue?) -> [Choice] {
        (json?.array ?? []).compactMap { c in
            guard let id = LearningScreens.id(c["id"]) else { return nil }
            return Choice(id: id, text: LearningScreens.text(c["text"]) ?? "")
        }
    }

    /// The blanks a question has: the highest [[n]] in it, and at least one.
    static func blankCount(_ prompt: String) -> Int {
        guard let pattern = try? NSRegularExpression(pattern: #"\[\[(\d{1,2})\]\]"#) else { return 1 }
        let whole = prompt as NSString
        let found = pattern.matches(in: prompt, range: NSRange(location: 0, length: whole.length)).compactMap { Int(whole.substring(with: $0.range(at: 1))) }
        return max(1, found.max() ?? 1)
    }

    static func shownPrompt(_ kind: Kind, _ prompt: String) -> String {
        guard kind == .blank else { return prompt }
        return prompt.replacingOccurrences(of: #"\[\[(\d{1,2})\]\]"#, with: "____ ($1)", options: .regularExpression)
    }

    // MARK: A question to answer, or marked

    public struct Question: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: Kind
        public var prompt: String
        public var points: Double
        public var choices: [Choice]
        public var options: [Choice]
        public var files: [Classroom.ClassFile]
        public var teks: [String]
        /// Only when the server decided this person may see it.
        public var answer: JSONValue?
        public var feedback: String?
        public var given: Double?
        public var note: String?

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]), let kind = Kind(rawValue: json["kind"]?.string ?? "") else { return nil }
            self.id = id
            self.kind = kind
            prompt = json["prompt"]?.string ?? ""
            points = LearningScreens.number(json["points"]) ?? 0
            choices = Quizzes.choices(json["choices"])
            options = Quizzes.choices(json["options"])
            files = Classroom.files(json["files"])
            teks = LearningScreens.list(json["teks"])
            answer = json["answer"].flatMap { $0.isNull ? nil : $0 }
            feedback = LearningScreens.text(json["feedback"])
            given = LearningScreens.number(json["mark"]?["points"])
            note = LearningScreens.text(json["mark"]?["note"])
        }

        public var shownPrompt: String { Quizzes.shownPrompt(kind, prompt) }
        public var blanks: Int { Quizzes.blankCount(prompt) }
        public var pointsWords: String { "\(LearningScreens.figure(points)) point\(points == 1 ? "" : "s")" }

        /// An answer, or the key, in words, as the website writes it.
        public func words(_ a: JSONValue?) -> String {
            func name(_ v: JSONValue) -> String { choices.first { $0.id == v.string }?.text ?? "" }
            guard let a, !a.isNull, a.string != "", a.array?.isEmpty != true else { return "No answer" }
            switch kind {
            case .choice: return name(a)
            case .multi: return (a.array ?? []).map(name).joined(separator: "; ")
            case .true_false: return a.bool == true ? "True" : "False"
            case .blank: return (a.array ?? []).map { b in b.array.map { $0.compactMap(\.text).joined(separator: " or ") } ?? b.text ?? "" }.joined(separator: "; ")
            case .number:
                guard a.object != nil else { return a.text ?? "" }
                let within = LearningScreens.number(a["within"]) ?? 0
                return (a["value"]?.text ?? "") + (within != 0 ? " (within \(LearningScreens.figure(within)))" : "")
            case .match:
                return choices.map { c in "\(c.text): \(options.first { $0.id == a[c.id]?.string }?.text ?? "no answer")" }.joined(separator: "; ")
            case .order: return (a.array ?? []).map(name).joined(separator: ", then ")
            case .essay: return a.text ?? ""
            case .passage: return ""
            }
        }

        public var isRight: Bool { given.map { $0 >= points } ?? false }

        /// "Partly right · 2 of 3 points", or that it waits for a mark.
        public var markWords: String {
            guard let given else { return "Waiting for a mark" }
            return "\(isRight ? "Right" : given > 0 ? "Partly right" : "Not right") · \(LearningScreens.figure(given)) of \(pointsWords)"
        }

        public var tone: String { given == nil ? "warn" : isRight ? "ok" : (given ?? 0) > 0 ? "warn" : "bad" }

        /// The right answer, when it was sent and this one wasn't right.
        public var keyWords: String? { kind == .essay || kind == .passage || answer == nil || isRight ? nil : words(answer) }
    }

    // MARK: The list

    public struct Quiz: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var className: String
        public var isDraft: Bool
        public var questions: Int
        public var points: Double
        public var minutes: Int?
        public var dueAt: String?
        public var done: Int
        public var students: Int
        public var toMark: Int
        public var average: Double?
        /// The class's copy of a district test (0680).
        public var district: Bool = false

        /// "8 questions · 17 points · 25 minutes".
        public var detailWords: String {
            var parts = [LearningScreens.count(questions, "question", "questions"), "\(LearningScreens.figure(points)) points"]
            if let minutes { parts.append("\(minutes) minutes") }
            return parts.joined(separator: " · ")
        }

        /// "6 of 12 turned in · 3 to mark · average 71%", or that it is a draft.
        public var stateWords: String {
            if isDraft { return "Draft" }
            var parts = ["\(done) of \(students) turned in"]
            if toMark > 0 { parts.append("\(toMark) to mark") }
            if let average { parts.append("average \(LearningScreens.figure(average))%") }
            return parts.joined(separator: " · ")
        }
    }

    /// What ties a quiz to the district (0680, 0681): the test the office writes for every class, a class's own copy of
    /// one, or a quiz in a master course. Nil for a teacher's own quiz.
    public struct DistrictTie: Sendable, Equatable {
        public enum Role: String, Sendable, Equatable {
            case test, copy, master
        }

        public var role: Role
        /// The classes that already have the test.
        public var classes: Int
        /// Why a teacher can't change a copy, in the server's words.
        public var reason: String?
        public var released: Bool

        public init?(json: JSONValue?) {
            guard let role = json?["role"]?.string.flatMap(Role.init(rawValue:)) else { return nil }
            self.role = role
            classes = LearningScreens.int(json?["classes"])
            reason = LearningScreens.text(json?["reason"])
            released = LearningScreens.flag(json?["released"])
        }

        /// Said over a class's copy, whose questions, rules and days its teacher can't change.
        public var copyWords: String? {
            guard role == .copy else { return nil }
            let locked = reason ?? "This is a district test. Its questions, rules and days are the same in every class."
            return locked + (released ? " Results are released." : " You see results now. Students see them when Curriculum and Instruction releases them.")
        }

        /// Said over the office's own copy, once classes have it.
        public var testWords: String? {
            guard role == .test, classes > 0 else { return nil }
            return "\(LearningScreens.count(classes, "class has", "classes have")) this test. What you save here changes every copy."
        }
    }

    public struct Mine: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var quizzes: [Quiz]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            quizzes = (json["quizzes"]?.array ?? []).compactMap { q in
                guard let id = LearningScreens.id(q["id"]) else { return nil }
                return Quiz(id: id, title: LearningScreens.text(q["title"]) ?? "Quiz", className: LearningScreens.plain(LearningScreens.text(q["class_name"])),
                            isDraft: q["status"]?.string == "draft", questions: LearningScreens.int(q["questions"]), points: LearningScreens.number(q["points"]) ?? 0,
                            minutes: LearningScreens.number(q["minutes"]).map { Int($0) }, dueAt: LearningScreens.text(q["due_at"]), done: LearningScreens.int(q["done"]),
                            students: LearningScreens.int(q["students"]), toMark: LearningScreens.int(q["to_mark"]), average: LearningScreens.number(q["average"]),
                            district: LearningScreens.flag(q["district"]))
            }
        }
    }

    // MARK: Results

    public struct Attempt: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var number: Int
        public var submittedAt: String?
        public var waiting: Int
        public var ranOut: Bool

        /// "Try 1", with what is special about it.
        public var words: String {
            guard submittedAt != nil else { return "Try \(number), working now" }
            return "Try \(number)" + (waiting > 0 ? " (to mark)" : "") + (ranOut ? ", time ran out" : "")
        }
    }

    public struct ResultStudent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var score: Double?
        public var byTeacher: Bool
        public var extraTime: Int?
        public var attempts: [Attempt]
        /// The score after lateness, and what lateness took off.
        public var counts: Double? = nil
        public var latePercent: Double = 0
        /// Questions are always read aloud for this student, whatever a quiz says.
        public var readAloud = false

        public var turnedIn: Bool { attempts.contains { $0.submittedAt != nil } }
    }

    public struct ToMark: Sendable, Equatable, Identifiable, Hashable {
        public var attempt: String
        public var question: String
        public var name: String
        public var prompt: String
        public var answer: String
        public var guide: String?
        public var points: Double
        public var id: String { "\(attempt)/\(question)" }
    }

    public struct TeksResult: Sendable, Equatable, Hashable {
        public var code: String
        public var statement: String
        public var questions: Int
        public var percent: Double
        public var words: String { "\(LearningScreens.figure(percent))% right · \(LearningScreens.count(questions, "question", "questions"))" }
    }

    public struct QuestionResult: Sendable, Equatable, Identifiable, Hashable {
        public struct Count: Sendable, Equatable, Hashable {
            public var text: String
            public var count: Int
            public var right: Bool
        }
        public var id: String
        public var number: Int
        public var prompt: String
        public var percent: Double?
        public var answered: Int
        public var choices: [Count]
        public var commonWrong: String?

        public var words: String {
            let earned = percent.map { "\(LearningScreens.figure($0))% of the points earned" } ?? "Not marked yet"
            return "\(earned) · \(LearningScreens.count(answered, "student", "students"))"
        }
    }

    public struct Results: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var classID: String
        public var className: String
        public var title: String
        public var dueAt: String?
        public var isDraft: Bool
        public var isTeacher: Bool
        public var points: Double
        public var students: [ResultStudent]
        public var toMark: [ToMark]
        public var teks: [TeksResult]
        public var questions: [QuestionResult]
        public var district: DistrictTie?

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            district = DistrictTie(json: json["district"])
            id = LearningScreens.id(json["id"]) ?? ""
            classID = LearningScreens.id(json["class"]) ?? ""
            className = LearningScreens.plain(LearningScreens.text(json["class_name"]))
            title = LearningScreens.text(json["title"]) ?? "Quiz"
            dueAt = LearningScreens.text(json["due_at"])
            isDraft = json["status"]?.string == "draft"
            isTeacher = json["viewer"]?.string == "teacher"
            points = LearningScreens.number(json["points"]) ?? 0
            students = (json["students"]?.array ?? []).compactMap { s in
                guard let id = LearningScreens.id(s["id"]) else { return nil }
                let tries = (s["attempts"]?.array ?? []).compactMap { a -> Attempt? in
                    guard let id = LearningScreens.id(a["id"]) else { return nil }
                    return Attempt(id: id, number: LearningScreens.int(a["number"]), submittedAt: LearningScreens.text(a["submitted_at"]),
                                   waiting: LearningScreens.int(a["waiting"]), ranOut: LearningScreens.flag(a["ran_out"]))
                }
                return ResultStudent(id: id, name: LearningScreens.text(s["name"]) ?? "Student", score: LearningScreens.number(s["score"]),
                                     byTeacher: s["source"]?.string == "teacher", extraTime: LearningScreens.number(s["extra_time"]).map { Int($0) }, attempts: tries,
                                     counts: LearningScreens.number(s["counts"]), latePercent: LearningScreens.number(s["late_percent"]) ?? 0, readAloud: LearningScreens.flag(s["read_aloud"]))
            }
            toMark = (json["to_mark"]?.array ?? []).compactMap { m in
                guard let attempt = LearningScreens.id(m["attempt"]), let question = LearningScreens.id(m["question"]) else { return nil }
                return ToMark(attempt: attempt, question: question, name: LearningScreens.text(m["name"]) ?? "Student", prompt: LearningScreens.text(m["prompt"]) ?? "",
                              answer: LearningScreens.text(m["answer"]) ?? "No answer", guide: LearningScreens.text(m["guide"]), points: LearningScreens.number(m["points"]) ?? 0)
            }
            teks = (json["teks"]?.array ?? []).map { t in
                TeksResult(code: LearningScreens.text(t["code"]) ?? "", statement: LearningScreens.text(t["statement"]) ?? "",
                           questions: LearningScreens.int(t["questions"]), percent: LearningScreens.number(t["percent"]) ?? 0)
            }
            questions = (json["questions"]?.array ?? []).compactMap { q in
                guard let id = LearningScreens.id(q["id"]) else { return nil }
                let wrong = (q["common_wrong"]?.array ?? []).map { "\(Quizzes.wrongWords($0["text"]?.text ?? "")) (\(LearningScreens.int($0["count"])))" }
                return QuestionResult(id: id, number: LearningScreens.int(q["number"]),
                                      prompt: RichText.plain(Quizzes.shownPrompt(Kind(rawValue: q["kind"]?.string ?? "") ?? .essay, q["prompt"]?.string ?? ""), most: 220),
                                      percent: LearningScreens.number(q["percent"]), answered: LearningScreens.int(q["answered"]),
                                      choices: (q["choices"]?.array ?? []).map { .init(text: LearningScreens.text($0["text"]) ?? "", count: LearningScreens.int($0["count"]), right: LearningScreens.flag($0["right"])) },
                                      commonWrong: wrong.isEmpty ? nil : wrong.joined(separator: ", "))
            }
        }

        public var done: Int { students.filter(\.turnedIn).count }

        /// The average of the scores in, as a percent, or nil before the first one.
        public var average: Int? {
            let scores = students.filter(\.turnedIn).compactMap { $0.counts ?? $0.score }
            guard !scores.isEmpty, points > 0 else { return nil }
            return Int((scores.reduce(0) { $0 + $1 / points } / Double(scores.count) * 100).rounded())
        }

        /// "94% · 16 of 17 · your score", or how far they are.
        public func words(_ s: ResultStudent) -> String {
            guard let score = s.counts ?? s.score, points > 0 else {
                if s.attempts.isEmpty { return "Not started" }
                return s.turnedIn ? "Waiting for a mark" : "Working now"
            }
            let percent = Int((score / points * 100).rounded())
            let yours = (s.byTeacher ? " · your score" : "") + (s.latePercent > 0 ? " · \(LearningScreens.figure(s.latePercent))% off, late" : "")
            return "\(percent)% · \(LearningScreens.figure(score)) of \(LearningScreens.figure(points))\(yours)"
        }
    }

    /// A wrong answer to several blanks comes as a list written out: ["top"] reads "top".
    static func wrongWords(_ text: String) -> String {
        guard text.hasPrefix("["), let parts = (try? JSONValue.parse(Data(text.utf8)))?.array else { return text }
        return parts.compactMap(\.text).joined(separator: "; ")
    }

    public static func markForm(_ m: ToMark) -> Form {
        scoreForm(title: "Mark \(m.name)", intro: [RichText.plain(m.prompt, most: 400), "Answer: \(m.answer)", m.guide.map { "Look for: \($0)" } ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n"),
                  attempt: m.attempt, question: m.question, most: m.points, now: nil, note: nil)
    }

    /// Changing the points of one answer on a try.
    public static func changeForm(_ t: Paper, _ q: Question) -> Form {
        scoreForm(title: "Change the points", intro: "\(q.shownPrompt)\n\nAnswer: \(q.words(t.answers[q.id]))", attempt: t.id, question: q.id, most: q.points, now: q.given, note: q.note)
    }

    static func scoreForm(title: String, intro: String, attempt: String, question: String, most: Double, now: Double?, note: String?) -> Form {
        Form(title, intro: intro, fields: [Field("p", "Points out of \(LearningScreens.figure(most))", required: true, value: now.map { LearningScreens.figure($0) }), Field("n", "Note", value: note)],
             steps: { v in
                 guard let p = LearningScreens.amount(LearningScreens.answer(v, "p")), p >= 0, p <= most else { return nil }
                 return [Step(.score_quiz_answer, .object(["p_attempt": .string(attempt), "p_question": .string(question), "p_points": .number(p), "p_note": LearningScreens.opt(v, "n")]))]
             },
             done: { r in LearningScreens.int(r["waiting"]) > 0 ? "Saved." : "Saved. That try is all marked, so its grade is in." })
    }

    public static func moreForm(_ r: Results) -> Form {
        Form("Extra time or another try", intro: "The student sees their own time limit. Nobody else in the class sees it. Reading aloud works even on a quiz where you turned it off.",
             fields: [Field("s", "Student", .choice(r.students.map { Option($0.id, $0.name) }), required: true),
                      Field("w", "What", .choice([Option("time", "More time on every timed quiz in this class"), Option("try", "One more try on this quiz"),
                                               Option("read", "Questions read aloud, on every quiz in this class"), Option("noread", "Take reading aloud away again")]), required: true, value: "time"),
                      Field("p", "How much more time", .choice([Option("50", "Half again (50%)"), Option("100", "Double (100%)"), Option("25", "A quarter (25%)"), Option("0", "None: take it away")]), value: "50")],
             steps: { v in
                 guard let student = LearningScreens.answer(v, "s") else { return nil }
                 if v["w"] == "try" { return [Step(.allow_quiz_try, .object(["p_assignment": .string(r.id), "p_student": .string(student)]))] }
                 if v["w"] == "read" || v["w"] == "noread" {
                     return [Step(.set_read_aloud, .object(["p_class": .string(r.classID), "p_student": .string(student), "p_on": .bool(v["w"] == "read")]))]
                 }
                 guard let percent = LearningScreens.amount(LearningScreens.answer(v, "p")) else { return nil }
                 return [Step(.set_extra_time, .object(["p_class": .string(r.classID), "p_student": .string(student), "p_percent": .number(percent)]))]
             })
    }

    /// One turned-in try, marked.
    public struct Paper: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isTeacher: Bool
        public var id: String
        public var student: String
        public var number: Int
        public var headerWords: String
        public var questions: [Question]
        public var answers: [String: JSONValue]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            isTeacher = json["viewer"]?.string == "teacher"
            student = LearningScreens.text(json["student"]) ?? "Student"
            let t = json["attempt"]
            id = LearningScreens.id(t?["id"]) ?? ""
            number = LearningScreens.int(t?["number"])
            let waiting = LearningScreens.int(t?["waiting"])
            let score = LearningScreens.figure(LearningScreens.number(t?["score"]) ?? 0)
            let possible = LearningScreens.figure(LearningScreens.number(t?["possible"]) ?? 0)
            let when = HRScreens.moment(LearningScreens.text(t?["submitted_at"]))
            let how = LearningScreens.flag(t?["ran_out"]) ? " when time ran out" : ""
            let marked = waiting > 0 ? "\(LearningScreens.count(waiting, "answer", "answers")) to mark" : "\(score) of \(possible)"
            headerWords = "Turned in \(when)\(how) · \(marked)"
            questions = (t?["questions"]?.array ?? []).compactMap { Question(json: $0) }
            answers = t?["answers"]?.object ?? [:]
        }
    }

    // MARK: Trying it

    /// The paper as a student sees it, with no key.
    public struct Preview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var title: String
        public var instructions: String?
        public var questions: [Question]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            title = LearningScreens.text(json["title"]) ?? "Quiz"
            instructions = LearningScreens.text(json["instructions"])
            questions = (json["questions"]?.array ?? []).compactMap { Question(json: $0) }
        }

        /// The same questions, marked by check_quiz_preview.
        public func marked(_ json: JSONValue) -> [Question] {
            questions.map { q in
                var out = q
                let m = json["marks"]?[q.id]
                out.answer = m?["answer"].flatMap { $0.isNull ? nil : $0 }
                out.feedback = LearningScreens.text(m?["feedback"])
                out.given = LearningScreens.number(m?["points"])
                return out
            }
        }

        public static func scoreWords(_ json: JSONValue) -> String {
            let waiting = LearningScreens.int(json["waiting"])
            let score = LearningScreens.figure(LearningScreens.number(json["score"]) ?? 0)
            let possible = LearningScreens.figure(LearningScreens.number(json["possible"]) ?? 0)
            let rest = waiting > 0 ? ", with \(LearningScreens.count(waiting, "written answer", "written answers")) for you to mark." : "."
            return "\(score) of \(possible)\(rest)"
        }
    }

    // MARK: Writing a question

    /// A question being written or changed. Reading one and saving it unchanged sends the server the same question.
    public struct Draft: Sendable, Equatable, Identifiable {
        /// Questions drawn from a bank, a different set for each student.
        public struct Draw: Sendable, Equatable {
            public var bank: String
            public var title: String
            public var count: String
            public var points: String

            public init(bank: String, title: String, count: String, points: String) {
                self.bank = bank
                self.title = title
                self.count = count
                self.points = points
            }
        }

        public var id: String
        public var kind: Kind
        public var prompt: String
        public var points: String
        public var feedback: String
        public var standard: String
        public var otherStandards: [String]
        public var files: JSONValue
        public var partial: Bool
        public var exactCase: Bool
        public var choices: [Choice]
        public var right: Set<String>
        public var truth: Bool?
        /// Answers for each blank, the ones that are both right parted by a semicolon.
        public var blanks: [String]
        public var number: String
        public var within: String
        /// What each item goes with, in the item's order.
        public var matches: [String: String]
        /// Wrong matches, one on a line.
        public var extra: String
        public var options: [Choice]
        public var draw: Draw?
        public var from: String?
        /// A question AI drafted (0687), until the quiz is saved. It is a mark on the screen and is never sent as part of the question.
        public var ai = false

        public init(kind: Kind, id: String) {
            self.id = id
            self.kind = kind
            prompt = ""
            points = kind == .passage ? "0" : "1"
            feedback = ""
            standard = ""
            otherStandards = []
            files = .array([])
            partial = true
            exactCase = false
            choices = [.choice, .multi, .match, .order].contains(kind) ? (1...3).map { Choice(id: "c\($0)", text: "") } : []
            right = []
            truth = nil
            blanks = kind == .blank ? [""] : []
            number = ""
            within = "0"
            matches = [:]
            extra = ""
            options = []
            draw = nil
            from = nil
        }

        /// Questions drawn from a bank.
        public init(draw: Draw, id: String) {
            self.init(kind: .essay, id: id)
            self.draw = draw
        }

        public init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            if let d = json["draw"], let bank = LearningScreens.id(d["bank"]) {
                self.init(draw: Draw(bank: bank, title: LearningScreens.text(d["title"]) ?? "a bank", count: d["count"]?.text ?? "1", points: d["points"]?.text ?? "1"), id: id)
                return
            }
            guard let kind = Kind(rawValue: json["kind"]?.string ?? "") else { return nil }
            self.init(kind: kind, id: id)
            prompt = json["prompt"]?.string ?? ""
            points = LearningScreens.number(json["points"]).map { LearningScreens.figure($0) } ?? "0"
            feedback = json["feedback"]?.string ?? ""
            let all = LearningScreens.list(json["standards"])
            standard = all.first ?? ""
            otherStandards = Array(all.dropFirst())
            files = json["files"] ?? .array([])
            partial = json["partial"]?.bool ?? true
            exactCase = json["exact_case"]?.bool ?? false
            choices = Quizzes.choices(json["choices"])
            options = Quizzes.choices(json["options"])
            from = LearningScreens.id(json["from"])
            let key = json["answer"]
            switch kind {
            case .choice: right = Set([key?.string].compactMap { $0 })
            case .multi: right = Set((key?.array ?? []).compactMap(\.string))
            case .true_false: truth = key?.bool
            case .blank: blanks = (key?.array ?? []).map { ($0.array ?? [$0]).compactMap(\.text).joined(separator: "; ") }
            case .number:
                number = key?["value"]?.text ?? ""
                within = key?["within"]?.text ?? "0"
            case .match:
                for (left, r) in key?.object ?? [:] { matches[left] = options.first { $0.id == r.string }?.text ?? "" }
                let used = Set((key?.object ?? [:]).values.compactMap(\.string))
                extra = options.filter { !used.contains($0.id) }.map(\.text).joined(separator: "\n")
            case .order, .essay, .passage: break
            }
        }

        public var title: String { draw.map { "Draw \($0.count) from \($0.title)" } ?? (prompt.isEmpty ? (kind == .passage ? "Something to read" : "New question") : RichText.plain(Quizzes.shownPrompt(kind, prompt), most: 90)) }
        public var detailWords: String { draw == nil ? (kind == .passage ? "For the questions after it" : "\(ai ? "Draft by AI · " : "")\(kind.words) · \(points) points") : "Each student gets their own set · \(draw?.points ?? "1") points each" }

        /// The points this adds to the quiz, and how many questions.
        public var worth: (questions: Int, points: Double) {
            if let draw { return (Int(draw.count) ?? 0, Double(Int(draw.count) ?? 0) * (LearningScreens.amount(draw.points) ?? 0)) }
            if kind == .passage { return (0, 0) }
            return (1, LearningScreens.amount(points) ?? 0)
        }

        public mutating func addChoice() {
            choices.append(Choice(id: Quizzes.newID(choices.map(\.id), "c"), text: ""))
        }

        /// The question as the server keeps it.
        public var asked: JSONValue {
            var out: [String: JSONValue] = [:]
            if !id.isEmpty { out["id"] = .string(id) }
            if let draw {
                out["draw"] = .object(["bank": .string(draw.bank), "title": .string(draw.title), "count": .number(Double(Int(draw.count) ?? 0)), "points": .number(LearningScreens.amount(draw.points) ?? 0)])
                return .object(out)
            }
            out["kind"] = .string(kind.rawValue)
            out["prompt"] = .string(prompt)
            out["points"] = .number(LearningScreens.amount(points) ?? 0)
            out["feedback"] = .string(feedback)
            let kept: [String] = standard.isEmpty ? [] : [standard] + otherStandards.filter { $0 != standard }
            out["standards"] = .array(kept.map { .string($0) })
            out["files"] = files
            if let from { out["from"] = .string(from) }
            let picked: [JSONValue] = choices.map { .object(["id": .string($0.id), "text": .string($0.text)]) }
            switch kind {
            case .choice:
                out["choices"] = .array(picked)
                out["answer"] = SafetyScreens.opt(choices.first { right.contains($0.id) }?.id)
            case .multi:
                out["choices"] = .array(picked)
                out["answer"] = .array(choices.filter { right.contains($0.id) }.map { .string($0.id) })
                out["partial"] = .bool(partial)
            case .true_false:
                if let truth { out["answer"] = .bool(truth) } else { out["answer"] = .null }
            case .order:
                out["choices"] = .array(picked)
                out["answer"] = .array(choices.map { .string($0.id) })
                out["partial"] = .bool(partial)
            case .blank:
                let keys: [JSONValue] = blanks.map { b in
                    let same = b.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    return .array(same.map { .string($0) })
                }
                out["answer"] = .array(keys)
                out["exact_case"] = .bool(exactCase)
                out["partial"] = .bool(partial)
            case .number:
                let close = within.trimmingCharacters(in: .whitespaces)
                out["answer"] = .object(["value": .string(number.trimmingCharacters(in: .whitespaces)), "within": .string(close.isEmpty ? "0" : close)])
            case .match:
                var made: [Choice] = []
                func put(_ words: String) -> String {
                    if let same = made.first(where: { $0.text == words }) { return same.id }
                    let id = options.first { o in o.text == words && !made.contains { $0.id == o.id } }?.id ?? Quizzes.newID((made + options).map(\.id), "m")
                    made.append(Choice(id: id, text: words))
                    return id
                }
                var key: [String: JSONValue] = [:]
                for c in choices {
                    let words = (matches[c.id] ?? "").trimmingCharacters(in: .whitespaces)
                    if !words.isEmpty { key[c.id] = .string(put(words)) }
                }
                for line in extra.components(separatedBy: "\n") {
                    let words = line.trimmingCharacters(in: .whitespaces)
                    if !words.isEmpty { _ = put(words) }
                }
                out["choices"] = .array(picked)
                out["options"] = .array(made.map { .object(["id": .string($0.id), "text": .string($0.text)]) })
                out["answer"] = .object(key)
                out["partial"] = .bool(partial)
            case .essay, .passage:
                out["answer"] = .null
            }
            return .object(out)
        }
    }

    /// The first of "q1", "q2"... that isn't taken.
    static func newID(_ used: [String], _ start: String) -> String {
        var n = 1
        while used.contains("\(start)\(n)") { n += 1 }
        return "\(start)\(n)"
    }

    // MARK: Writing a quiz

    public struct Editor: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        /// Empty for a new quiz.
        public var id: String
        public var classID: String
        public var title: String
        public var instructions: String
        public var category: String
        public var due: String
        public var points: String
        public var isDraft: Bool
        /// Students who started it. Its questions can then be fixed, not added, taken out or moved.
        public var begun: Int
        public var minutes: String
        public var attempts: String
        public var keep: String
        public var show: String
        public var code: String
        public var mixQuestions: Bool
        public var mixChoices: Bool
        /// This quiz tests reading, so its questions aren't read aloud (0682). A student the teacher gave it to still has it.
        public var readAloudOff = false
        private var knewReadAloud = false
        public var items: [Draft]
        /// Set when the quiz is the district's: it has no category, due day or posting of its own here.
        public var district: DistrictTie? = nil

        /// A new quiz for a class. `master`: the class is a master course, so the quiz has no category, due day or posting there.
        public init(classID: String, master: Bool) {
            self.init(classID: classID)
            if master { district = DistrictTie(json: .object(["role": .string("master")])) }
        }
        /// The teacher said they read every question AI drafted and its right answer.
        public var readDrafts = false

        /// A new quiz for a class.
        public init(classID: String) {
            allowed = true
            reason = nil
            id = ""
            self.classID = classID
            title = ""
            instructions = ""
            category = ""
            due = ""
            points = ""
            isDraft = true
            begun = 0
            minutes = ""
            attempts = "1"
            keep = "highest"
            show = "score"
            code = ""
            mixQuestions = false
            mixChoices = false
            items = []
        }

        public init(json: JSONValue) {
            self.init(classID: LearningScreens.id(json["class"]) ?? "")
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            id = LearningScreens.id(json["id"]) ?? ""
            title = LearningScreens.text(json["title"]) ?? ""
            instructions = json["instructions"]?.string ?? ""
            category = LearningScreens.text(json["category"]) ?? ""
            due = LearningScreens.text(json["due_at"]).flatMap { SafetyScreens.date(timestamp: $0) }.map { SafetyScreens.day($0) } ?? ""
            let own = LearningScreens.number(json["points"])
            points = own == LearningScreens.number(json["question_points"]) ? "" : own.map { LearningScreens.figure($0) } ?? ""
            isDraft = json["status"]?.string == "draft"
            begun = LearningScreens.int(json["begun"])
            let s = json["settings"]
            minutes = s?["minutes"]?.text ?? ""
            attempts = s?["attempts"]?.text ?? ""
            keep = LearningScreens.text(s?["keep"]) ?? "highest"
            show = LearningScreens.text(s?["show"]) ?? "score"
            code = LearningScreens.text(s?["code"]) ?? ""
            mixQuestions = LearningScreens.flag(s?["shuffle_questions"])
            mixChoices = LearningScreens.flag(s?["shuffle_choices"])
            readAloudOff = LearningScreens.flag(s?["read_aloud_off"])
            knewReadAloud = s?["read_aloud_off"] != nil
            items = (json["items"]?.array ?? []).compactMap { Draft(json: $0) }
            district = DistrictTie(json: json["district"])
        }

        public static let keepChoices = [Option("highest", "The best one"), Option("latest", "The last one")]
        public static let showChoices = [Option("score", "Their score"), Option("answers", "Their score, and the right answers when no tries are left"),
                                         Option("answers_after_due", "Their score now, the right answers after the due date when no tries are left")]

        /// "8 questions, 17 points".
        public var sumWords: String {
            let worth = items.map(\.worth)
            return "\(LearningScreens.count(worth.reduce(0) { $0 + $1.questions }, "question", "questions")), \(LearningScreens.figure(worth.reduce(0) { $0 + $1.points })) points"
        }

        public var hasDrafts: Bool { items.contains(where: \.ai) }
        /// Questions AI drafted that the teacher has not said they read. Nothing is saved or posted until then.
        public var mustRead: Bool { hasDrafts && !readDrafts }

        /// Questions AI drafted go in at the end, each with its own id, and have to be read.
        public mutating func add(drafts: [Draft]) {
            for var q in drafts {
                q.id = newQuestionID
                q.ai = true
                items.append(q)
            }
            if !drafts.isEmpty { readDrafts = false }
        }

        public var newQuestionID: String { Quizzes.newID(items.map(\.id), "q") }

        public var begunWords: String? {
            begun > 0 ? "\(LearningScreens.count(begun, "student", "students")) started this quiz. You can still fix words, answers and points, and every try is marked again. Questions can't be added or taken out." : nil
        }

        public func saveArgs(post: Bool) -> JSONValue {
            func words(_ s: String) -> JSONValue {
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                return t.isEmpty ? .null : .string(t)
            }
            var settings: [String: JSONValue] = ["minutes": words(minutes), "attempts": words(attempts), "keep": .string(keep), "show": .string(show), "code": words(code),
                                       "shuffle_questions": .bool(mixQuestions), "shuffle_choices": .bool(mixChoices)]
            if readAloudOff || knewReadAloud { settings["read_aloud_off"] = .bool(readAloudOff) }
            if hasDrafts { settings["ai_drafted"] = .bool(true) }
            return .object([
                "p_class": .string(classID), "p_title": .string(title), "p_items": .array(items.map(\.asked)), "p_settings": .object(settings),
                "p_instructions": words(instructions), "p_category": words(category), "p_points": Classroom.num(LearningScreens.amount(points)),
                "p_due_date": words(due), "p_publish": .bool(post), "p_id": words(id),
            ])
        }

        public static func savedWords(_ r: JSONValue, post: Bool) -> String {
            let again = LearningScreens.int(r["marked_again"])
            if again > 0 { return "Saved. \(LearningScreens.count(again, "try", "tries")) marked again." }
            return post ? "Posted to students." : "Saved."
        }
    }

    // MARK: Question banks

    public struct Bank: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var course: String?
        public var courseCode: String?
        public var questions: Int
        public var mine: Bool
        public var shared: Bool
        public var owner: String

        init?(json: JSONValue?) {
            guard let json, let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            title = LearningScreens.text(json["title"]) ?? "Question bank"
            course = LearningScreens.text(json["course"]).map { LearningScreens.plain($0) }
            courseCode = LearningScreens.text(json["course_code"])
            questions = LearningScreens.int(json["questions"])
            mine = LearningScreens.flag(json["mine"])
            shared = LearningScreens.flag(json["shared"])
            owner = LearningScreens.plain(LearningScreens.text(json["owner"]))
        }

        public var usersWords: String { mine ? (shared ? "Every teacher in the district" : "Only you") : "Shared by \(owner)" }
        /// "Math, Grade 3 · 8 questions · Only you".
        public var detailWords: String { [course ?? "", LearningScreens.count(questions, "question", "questions"), usersWords].filter { !$0.isEmpty }.joined(separator: " · ") }
    }

    public struct Banks: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var banks: [Bank]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            banks = (json["banks"]?.array ?? []).compactMap { Bank(json: $0) }
        }
    }

    public struct BankQuestions: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var bank: Bank?
        public var questions: [Question]
        public var drafts: [Draft]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            bank = Bank(json: json["bank"])
            questions = (json["questions"]?.array ?? []).compactMap { Question(json: $0) }
            drafts = (json["questions"]?.array ?? []).compactMap { Draft(json: $0) }
        }
    }

    public static func bankForm(_ b: Bank?, courses: [LearningScreens.Course]) -> Form {
        Form(b == nil ? "New question bank" : "Bank settings",
             fields: [Field("t", "Name", required: true, value: b?.title), Field("c", "Course", .choice(courses.filter(\.active).map { Option($0.code, $0.title) }), help: "None is any course.", value: b?.courseCode),
                      Field("s", "Every teacher in the district may use it", .yesNo, required: true, value: b?.shared == true ? "Yes" : "No")],
             steps: { v in
                 guard let title = LearningScreens.answer(v, "t") else { return nil }
                 return [Step(.save_question_bank, .object(["p_title": .string(title), "p_course_code": LearningScreens.opt(v, "c"), "p_shared": .bool(v["s"] == "Yes"), "p_id": SafetyScreens.opt(b?.id)]))]
             })
    }

    public static func retireBankForm(_ b: Bank) -> Form {
        Form("Retire \(b.title)?", intro: "It comes off the list. Quizzes made from it keep their questions.", submit: "Retire it",
             steps: LearningScreens.one(.retire_question_bank, ["p_id": .string(b.id)]), done: { _ in "Retired. Go back to the list." })
    }

    public static func retireQuestionForm(_ q: Question) -> Form {
        Form("Take it out of the bank?", intro: RichText.plain(q.shownPrompt), submit: "Take it out",
             steps: LearningScreens.one(.retire_question, ["p_id": .string(q.id)]), done: { _ in "Out of the bank. Quizzes that have it keep it." })
    }

    /// Saving questions to a bank. From a quiz they go without their quiz's ids and pictures, as on the website.
    public static func saveQuestionsArgs(bank: String, _ drafts: [Draft], fromQuiz: Bool) -> JSONValue {
        let asked: [JSONValue] = drafts.filter { $0.draw == nil && $0.kind != .passage }.map { d in
            guard fromQuiz, var o = d.asked.object else { return d.asked }
            for key in ["id", "from", "files"] { o[key] = nil }
            return .object(o)
        }
        return .object(["p_bank": .string(bank), "p_questions": .array(asked)])
    }

    /// A bank's questions as a quiz's own copies, with new ids after the ones the quiz has.
    public static func copies(_ picked: [Draft], into items: [Draft]) -> [Draft] {
        var used = items.map(\.id)
        return picked.map { d in
            var out = d
            out.from = d.id
            out.id = newID(used, "q")
            used.append(out.id)
            return out
        }
    }
}
