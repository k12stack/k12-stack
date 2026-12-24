import Foundation

/// A teacher's first draft with AI (0687), as on the website: quiz questions, a rubric's rows, or feedback from the rubric's
/// marks. The server says whether the help is there and decides what the model may see (the teacher-draft service). What comes
/// back opens in the ordinary form, marked as a draft by AI. Nothing is saved until the teacher reads it and saves it.
public enum TeacherDrafts {
    public static let note = "Draft by AI. Read every word before you use it. It can be wrong."
    public static let notNow = "This help is not here right now."
    public static let none = "There is no draft. Nothing was saved."
    public static let mostText = 12_000

    /// Whether the help is on, or why it isn't, in the server's words.
    public struct Ready: Sendable, Equatable {
        public var on: Bool
        public var why: String

        public init(json: JSONValue) {
            on = LearningScreens.flag(json["on"])
            why = LearningScreens.text(json["why"]) ?? TeacherDrafts.notNow
        }
    }

    /// What the questions are about, as the teacher fills it in.
    public struct QuizAsk: Sendable, Equatable {
        public var classID: String
        public var topic = ""
        public var teks = ""
        /// One of the teacher's own class pages, when the questions are only about it.
        public var page = ""
        public var text = ""
        public var count = 5
        public var kinds: Set<Quizzes.Kind> = [.choice]

        public init(classID: String) { self.classID = classID }

        /// The kinds a model may draft. The others need a teacher's hand.
        public static let offered: [Quizzes.Kind] = [.choice, .multi, .true_false, .number, .essay]

        public var problem: String? {
            let said = !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if !said, teks.isEmpty, page.isEmpty { return "Write a topic, choose a TEKS, or give the words of your page." }
            return kinds.isEmpty ? "Choose at least one kind of question." : nil
        }

        public var body: JSONValue {
            TeacherDrafts.asking("quiz", [
                "class": .string(classID), "topic": .string(topic), "teks": .array(teks.isEmpty ? [] : [.string(teks)]), "item": page.isEmpty ? .null : .string(page),
                "text": .string(String(text.prefix(TeacherDrafts.mostText))), "count": .number(Double(count)),
                "kinds": .array(TeacherDrafts.QuizAsk.offered.filter { kinds.contains($0) }.map { .string($0.rawValue) }),
            ])
        }
    }

    public static func rubricBody(assignment: String) -> JSONValue {
        asking("rubric", ["assignment": .string(assignment), "rows": .number(4)])
    }

    /// The rubric's marks as the grade form holds them (r_ and the row's id), and the teacher's own words. The student's work
    /// is never part of it.
    public static func feedbackBody(assignment: String, student: String, rows: [String], values: [String: String]) -> JSONValue {
        var marks: [String: JSONValue] = [:]
        for id in rows {
            if let p = LearningScreens.amount(values["r_" + id]) { marks[id] = .number(p) }
        }
        return asking("feedback", ["assignment": .string(assignment), "student": .string(student), "marks": .object(marks), "words": .string(values["fb"] ?? "")])
    }

    static func asking(_ kind: String, _ ask: [String: JSONValue]) -> JSONValue {
        .object(["kind": .string(kind), "ask": .object(ask)])
    }

    /// What came back: a draft, or why there is none.
    public struct Reply: Sendable, Equatable {
        public var problem: String?
        public var questions: [Quizzes.Draft]
        public var rubric: Classroom.Rubric?
        public var feedback: String?

        public init(json: JSONValue) {
            let draft = json["draft"]
            let allowed = LearningScreens.flag(json["allowed"])
            questions = !allowed ? [] : (draft?["questions"]?.array ?? []).compactMap { q in
                guard var one = Quizzes.Draft(json: q) else { return nil }
                one.ai = true
                return one
            }
            let rows = !allowed ? [] : (draft?["criteria"]?.array ?? []).map { Classroom.Criterion(json: $0) }
            rubric = rows.isEmpty ? nil : Classroom.Rubric(title: LearningScreens.text(draft?["title"]) ?? "", criteria: rows)
            feedback = !allowed ? nil : LearningScreens.text(draft?["feedback"])
            let empty = questions.isEmpty && rubric == nil && feedback == nil
            problem = empty ? (LearningScreens.text(json["reason"]) ?? LearningScreens.text(json["error"]) ?? TeacherDrafts.none) : nil
        }
    }
}
