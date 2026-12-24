import Foundation

// Students and families on the phone (0550 to 0553). The server says who is asking (whoami, lenses), which children and
// which screens that person has (family_app, student_app), and describes each screen (family_screen, student_screen) in the
// same shape as the other described screens, so GovernanceScreens reads them and one view draws them. The website draws
// the same answers at #/d/<district>/family and /student.
//
// Nothing about a child is kept on the phone, given to Siri, Spotlight or a widget, or put in a notification. The one
// notice this makes says only that there is something new from school.

public enum FamilyApp {
    public enum Kind: String, Sendable, Equatable {
        case family, student

        /// The name the described screens use for it (GovernanceScreens.reader).
        public var stack: String { rawValue }
        public var reader: ServerCall { self == .family ? .family_app : .student_app }
        /// Joins a new sign-in to the parent or student the campus has on file, by the address signed in with.
        public var link: ServerCall { self == .family ? .link_family_account : .link_student_account }
    }

    /// Who is holding the phone, when they are not staff.
    public struct Lens: Sendable, Equatable {
        public var kind: Kind
        public var name: String
        public var district: String
        /// The demo login in use. Nil for a real parent or student.
        public var persona: String?
        /// The visitor's own copy of the demo district.
        public var privateCopy: Bool

        /// Nil when whoami names no parent or student. A person who is both opens as the parent.
        public init?(whoami: JSONValue) {
            let all: [(Kind, String)] = (whoami["lenses"]?.array ?? []).compactMap { l in
                guard let kind = Kind(rawValue: l["kind"]?.string ?? "") else { return nil }
                return (kind, l["name"]?.string ?? "")
            }
            guard let first = all.first(where: { $0.0 == .family }) ?? all.first else { return nil }
            kind = first.0
            name = first.1
            district = whoami["org"]?["name"]?.string ?? whoami["district"]?.string ?? ""
            let signedIn = whoami["signed_in"]?.bool == true
            persona = signedIn ? nil : whoami["persona"]?.string
            privateCopy = !signedIn && whoami["org"]?["kind"]?.string == "sandbox"
        }
    }

    /// One screen in the menu.
    public struct Tab: Sendable, Equatable, Hashable, Identifiable {
        public var screen: String
        public var symbol: String
        public var id: String { screen }

        public init(screen: String, symbol: String) {
            self.screen = screen
            self.symbol = symbol
        }

        static func list(_ json: JSONValue?) -> [Tab] {
            (json?.array ?? []).compactMap { t in
                guard let screen = t["screen"]?.string, !screen.isEmpty else { return nil }
                return Tab(screen: screen, symbol: t["symbol"]?.string ?? "doc.text")
            }
        }
    }

    public struct Child: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var first: String
        public var name: String
        public var grade: String
        public var campus: String
        public var unread: Int
        public var screens: [Tab]

        /// "Grade 3 at Riverbend Elementary".
        public var placeWords: String {
            let g = grade.isEmpty ? "" : "Grade \(grade)"
            return campus.isEmpty ? g : g.isEmpty ? campus : "\(g) at \(campus)"
        }
    }

    /// What this person may open (family_app or student_app).
    public struct Home: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var name: String
        public var district: String
        /// The language a parent keeps on their record (0683); nil for a student.
        public var language: AppLanguage?
        public var children: [Child]
        /// The screens that are about no one child, or a student's own screens.
        public var screens: [Tab]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = GovernanceScreens.text(json["reason"])
            name = GovernanceScreens.text(json["name"]) ?? ""
            district = GovernanceScreens.text(json["district"]) ?? ""
            language = GovernanceScreens.text(json["language"]).map { AppLanguage(code: $0) }
            children = (json["students"]?.array ?? []).compactMap { s in
                guard let id = GovernanceScreens.text(s["id"]) else { return nil }
                let name = GovernanceScreens.text(s["name"]) ?? "Student"
                return Child(id: id, first: GovernanceScreens.text(s["first"]) ?? name, name: name, grade: GovernanceScreens.text(s["grade"]) ?? "",
                             campus: GovernanceScreens.plain(GovernanceScreens.text(s["campus"]) ?? ""), unread: Int(s["unread"]?.number ?? 0), screens: Tab.list(s["screens"]))
            }
            screens = Tab.list(json["screens"]) + Tab.list(json["general"])
        }

        /// The child the person had open, or the first.
        public func child(_ id: String?) -> Child? { children.first { $0.id == id } ?? children.first }
    }

    /// Splits a menu into the few along the bottom of the phone and the rest, under More.
    public static func bar(_ all: [Tab], first wanted: [String]) -> (bar: [Tab], more: [Tab]) {
        let bar = wanted.compactMap { w in all.first { $0.screen == w } }
        return (bar, all.filter { t in !bar.contains(t) })
    }

    public static let familyBar = ["Home", "Grades", "Messages", "Calendar"]
    public static let studentBar = ["To do", "Classes", "Calendar", "Books and devices"]

    /// The arguments for one screen. A parent's names the child; a student's names no one, because the server knows who asks.
    public static func args(stack: String, student: String?, screen: String, ref: String? = nil, q: String? = nil) -> JSONValue {
        var out: [String: JSONValue] = ["p_screen": .string(screen), "p_ref": GovernanceScreens.opt(ref), "p_q": GovernanceScreens.opt(q)]
        if stack == Kind.family.stack { out["p_student"] = GovernanceScreens.opt(student) }
        return .object(out)
    }

    /// The language a parent picked, for their own record.
    public static func languageArgs(_ language: AppLanguage) -> JSONValue { .object(["p_language": .string(language.rawValue)]) }

    /// The one notice, with no name, grade or amount in it. Nil when the server says there is nothing new.
    public static func notice(_ reply: JSONValue) -> (title: String, body: String)? {
        guard reply["allowed"]?.bool == true, reply["news"]?.bool == true else { return nil }
        return ("K12 Stack", "There's something new from school. Open K12 Stack.")
    }

    // MARK: A student's own work

    /// One assignment, as the student it is for sees it (my_work_detail).
    public struct MyWork: Sendable, Equatable {
        public var work: Classroom.StudentWork
        public var canTurnIn: Bool
        public var canTakeBack: Bool
        /// "online", "in_class" or "none".
        public var how: String
        public var mostMegabytes: Int
        /// When the school last had a change to this work, in the server's own words. Sent back with work that waited for a signal.
        public var savedAt: String?
        /// The outside tools this work opens (0694).
        public var doors: [Outside.Door]

        public init(json: JSONValue) {
            work = Classroom.StudentWork(json: json)
            doors = Outside.doors(json["doors"])
            savedAt = json["work"]?["saved_at"]?.string
            canTurnIn = json["can_turn_in"]?.bool ?? false
            canTakeBack = json["can_take_back"]?.bool ?? false
            how = json["assignment"]?["submission_type"]?.string ?? "online"
            mostMegabytes = Int(json["file_mb"]?.number ?? 25)
        }

        /// What to do when nothing is turned in from the phone.
        public var elsewhereWords: String? {
            how == "online" ? nil : how == "in_class" ? "You turn this one in at school, on paper." : "There is nothing to turn in for this one."
        }

        public var gradeWords: String? {
            if work.excused { return "Excused" }
            if work.missing { return "Marked missing" }
            guard let score = work.counts ?? work.score else { return nil }
            guard let most = work.assignment.points, most > 0 else { return LearningScreens.figure(score) }
            return "\(LearningScreens.figure((score / most * 1000).rounded() / 10))%, \(LearningScreens.figure(score)) of \(LearningScreens.figure(most))"
        }

        /// What lateness took and whether the average leaves it out, said under the grade. Empty when neither.
        public var gradeNotes: [String] {
            var out: [String] = []
            if work.latePercent > 0, let score = work.score {
                out.append("The work earned \(LearningScreens.figure(score)). It came in late, and the district's rule takes \(LearningScreens.figure(work.latePercent))% of the points off.")
            }
            if work.dropped { out.append("This is one of the lowest scores, so it is left out of the average.") }
            return out
        }
    }

    /// Where a file of this assignment goes: the server names the place and checks that it is this student's.
    public static func filePlaceArgs(name: String, sha256: String, bytes: Int, assignment: String) -> JSONValue {
        .object(["p_name": .string(name), "p_sha256": .string(sha256), "p_bytes": .number(Double(bytes)), "p_assignment": .string(assignment), "p_class": .null])
    }

    /// The same arguments for saving a draft and for turning it in.
    public static func workArgs(_ assignment: String, body: String, files: [Classroom.ClassFile], links: [Classroom.ClassLink], note: String) -> JSONValue {
        .object(["p_assignment": .string(assignment), "p_body": .string(body), "p_files": .array(files.map(\.asked)), "p_links": .array(links.map(\.asked)), "p_note": .string(note)])
    }

    /// "Turned in, late. Receipt 1f0c…": the receipt is what a student shows if the work is ever in doubt.
    public static func turnedInWords(_ reply: JSONValue) -> String {
        let late = reply["late"]?.bool == true ? "Turned in, late." : "Turned in."
        return reply["receipt"]?.string.map { "\(late) Receipt \($0)." } ?? late
    }

    // MARK: A quiz

    /// One try, open or turned in.
    public struct QuizTry: Sendable, Equatable, Identifiable {
        public var id: String
        public var number: Int
        public var secondsLeft: Int?
        public var submittedAt: String?
        public var ranOut: Bool
        public var waiting: Int
        public var score: Double?
        public var possible: Double?
        public var questions: [Quizzes.Question]
        public var answers: [String: JSONValue]

        /// The try start_quiz opened, or gave back when one was already open.
        public init?(attempt reply: JSONValue) { self.init(reply["attempt"]) }

        init?(_ json: JSONValue?) {
            guard let json, let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            number = Int(json["number"]?.number ?? 1)
            secondsLeft = json["seconds_left"]?.number.map { Int($0) }
            submittedAt = LearningScreens.text(json["submitted_at"])
            ranOut = json["ran_out"]?.bool ?? false
            waiting = Int(json["waiting"]?.number ?? 0)
            score = json["score"]?.number
            possible = json["possible"]?.number
            questions = (json["questions"]?.array ?? []).compactMap { Quizzes.Question(json: $0) }
            answers = json["answers"]?.object ?? [:]
        }

        public var words: String {
            var parts = ["Turned in \(HRScreens.moment(submittedAt))"]
            if ranOut { parts.append("when time ran out") }
            if let score { parts.append("\(LearningScreens.figure(score)) of \(LearningScreens.figure(possible ?? 0))") }
            else if waiting > 0 { parts.append("\(LearningScreens.count(waiting, "answer", "answers")) waiting for your teacher") }
            return parts.joined(separator: " · ")
        }
    }

    /// A quiz before, during and after (my_quiz). The key comes only when the server decided this student may see it.
    public struct MyQuiz: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var title: String
        public var instructions: String?
        public var dueAt: String?
        public var points: Double?
        public var minutes: Int?
        public var questions: Int
        public var tries: Int?
        public var used: Int
        public var keepsLast: Bool
        public var needsCode: Bool
        public var mayStart: Bool
        /// False when the teacher turned reading aloud off because the quiz tests reading (0682).
        public var readAloud: Bool
        public var whyNot: String?
        public var open: QuizTry?
        /// After lateness, which is what counts.
        public var score: Double?
        public var earned: Double?
        public var latePercent: Double
        public var feedback: String?
        public var past: [QuizTry]
        /// The outside tools this quiz opens, such as a locked-down test (0694, 0695).
        public var doors: [Outside.Door]

        public init(json: JSONValue) {
            doors = Outside.doors(json["doors"])
            allowed = json["allowed"]?.bool ?? false
            reason = LearningScreens.text(json["reason"])
            id = LearningScreens.id(json["id"]) ?? ""
            title = LearningScreens.text(json["title"]) ?? "Quiz"
            instructions = LearningScreens.text(json["instructions"])
            dueAt = LearningScreens.text(json["due_at"])
            points = json["points"]?.number
            minutes = json["minutes"]?.number.map { Int($0) }
            questions = Int(json["questions"]?.number ?? 0)
            tries = json["tries"]?.number.flatMap { $0 > 1000 ? nil : Int($0) }
            used = Int(json["used"]?.number ?? 0)
            keepsLast = json["keep"]?.string == "latest"
            needsCode = json["needs_code"]?.bool ?? false
            mayStart = json["may_start"]?.bool ?? false
            readAloud = json["read_aloud"]?.bool ?? true
            whyNot = LearningScreens.text(json["why_not"])
            open = QuizTry(json["open"])
            earned = json["grade"]?["score"]?.number
            score = json["grade"]?["counts"]?.number ?? earned
            latePercent = json["grade"]?["late_percent"]?.number ?? 0
            feedback = LearningScreens.text(json["grade"]?["feedback"])
            past = (json["attempts"]?.array ?? []).compactMap { QuizTry($0) }
        }

        public var headerWords: String {
            [Classroom.dueWords(dueAt), LearningScreens.count(questions, "question", "questions"), points.map { "\(LearningScreens.figure($0)) points" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        public var lateWords: String? {
            guard latePercent > 0, let earned else { return nil }
            return "You earned \(LearningScreens.figure(earned)). You started late, and the district's rule takes \(LearningScreens.figure(latePercent))% of the points off."
        }

        /// What the student should know before the clock starts.
        public var rules: [String] {
            var out: [String] = []
            let counts = "Your \(keepsLast ? "last" : "best") one counts."
            if let tries {
                let start = LearningScreens.count(tries, "try", "tries")
                let spent = used > 0 ? "\(start), \(used) used" : start
                out.append(tries > 1 ? "\(spent). \(counts)" : "\(spent).")
            } else {
                out.append("As many tries as you like. \(counts)")
            }
            out.append(minutes.map { "You have \($0) minutes from when you start. The clock keeps going if you leave, and your answers are turned in when it runs out." } ?? "There is no time limit.")
            out.append("Your answers save as you go.")
            if !readAloud { out.append("Your teacher turned reading aloud off for this quiz, because it tests reading.") }
            return out
        }
    }

    /// The numbers of the questions with no answer, for one last look before turning it in.
    public static func unanswered(_ questions: [Quizzes.Question], _ answers: [String: JSONValue]) -> [Int] {
        questions.enumerated().compactMap { i, q in
            if q.kind == .passage { return nil }
            let number = Quizzes.number(questions, at: i)
            guard let a = answers[q.id], !a.isNull else { return number }
            if let words = a.string, words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return number }
            return nil
        }
    }

    /// Every question's answer, with a null for one left empty.
    public static func answersArgs(_ attempt: String, _ questions: [Quizzes.Question], _ answers: [String: JSONValue], only: Set<String>? = nil) -> JSONValue {
        var out: [String: JSONValue] = [:]
        for q in questions where only?.contains(q.id) ?? true { out[q.id] = answers[q.id] ?? .null }
        return .object(["p_attempt": .string(attempt), "p_answers": .object(out)])
    }

    /// One way a district's students sign in (0690): Google, Clever, or the district's own service by the district's name for it.
    public struct SignInWay: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var provider: String

        public init(id: String, label: String, provider: String) {
            self.id = id
            self.label = label
            self.provider = provider
        }
    }

    /// The ways the district lists for its students (public_student_sign_in), or nil when it lists none and every way that is on works.
    public static func signInWays(_ json: JSONValue) -> [SignInWay]? {
        guard json["on"]?.bool == true else { return nil }
        return (json["ways"]?.array ?? []).compactMap { way in
            guard let id = way["id"]?.string, let label = way["label"]?.string, let provider = way["provider"]?.string else { return nil }
            return SignInWay(id: id, label: label, provider: provider)
        }
    }

    /// The buttons to show. Google and Microsoft also have to be on where the district's server signs people in; a code by email is a form
    /// of its own, not a button.
    public static func signInButtons(_ ways: [SignInWay]?, serverHas: Set<String>) -> [SignInWay] {
        let all = ways ?? [SignInWay(id: "google", label: "Google", provider: "google"), SignInWay(id: "azure", label: "Microsoft", provider: "azure")]
        return all.filter { $0.id != "email" && ($0.provider.hasPrefix("custom:") || serverHas.contains($0.provider)) }
    }

    public static func signInByEmail(_ ways: [SignInWay]?) -> Bool { ways?.contains { $0.id == "email" } ?? true }

    /// "4:05".
    public static func clock(_ seconds: Int) -> String { "\(max(0, seconds) / 60):" + String(format: "%02d", max(0, seconds) % 60) }
}
