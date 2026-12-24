import Foundation

// Class work without a signal (0686). What the website keeps in app/work-keep.js, the phone keeps here, and more: a phone has a
// place that is locked with it, so photos and files wait too.
//
//   * A student: what is due, with its directions and small files, to read; and what they wrote and the photos they added, until
//     the school has them. Nothing is said to be turned in until the server says it is.
//   * A teacher: the work turned in for an assignment they chose to keep, and the scores and comments they gave it, until sent.
//
// Everything sent late carries a mark made on the phone, so the server does it once however often it is sent. When the work was
// turned in, closed, graded or changed somewhere else meanwhile, the server says so and changes nothing: the copy stays, and the
// person decides. Quizzes are never kept, because their clock and their key are the server's.
//
// One person's things are kept at a time. They go at sign out, and when somebody else signs in.

public enum ClassOffline {
    /// A file bigger than this is not kept to read, and all of them together stay under the second number.
    public static let mostFileBytes = 5 * 1_048_576
    public static let mostBytesInAll = 80 * 1_048_576

    public static let keptWords = "Kept on this phone. Not turned in yet."
    public static let gradeKeptWords = "Kept on this phone. Not sent yet. It goes when there is a signal."
    public static let quizWords = "A quiz can't be taken without a signal. Its clock and its questions stay with your school."

    // MARK: What a student wrote

    /// A photo or a file still on the phone only. Its id is its name in the app's own folder.
    public struct LocalFile: Codable, Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var name: String
        public var ext: String
        public var bytes: Int

        public init(id: String = UUID().uuidString, name: String, ext: String, bytes: Int) {
            self.id = id
            self.name = name
            self.ext = ext
            self.bytes = bytes
        }

        public var asFile: Classroom.ClassFile { Classroom.ClassFile(id: id, name: name, ext: ext, bytes: Double(bytes)) }
    }

    /// One assignment's words, note, files and links, as the student left them.
    public struct Unsent: Codable, Sendable, Equatable, Identifiable {
        public var assignment: String
        public var title: String
        public var body: String
        public var note: String
        /// Files the school already has, as it described them.
        public var sentFiles: [JSONValue]
        public var links: [JSONValue]
        public var localFiles: [LocalFile]
        public var savedAt: Date
        /// When the school last said what it had of this work, in its own words.
        public var seen: String?
        /// Set when the student pressed Turn it in.
        public var pressedAt: Date?
        public var mark: String
        /// Why the school did not take it. The copy stays.
        public var refused: String?
        public var why: String?
        public var theirs: String?

        public var id: String { assignment }

        public init(assignment: String, title: String, body: String, note: String, files: [Classroom.ClassFile] = [], links: [Classroom.ClassLink] = [],
                    localFiles: [LocalFile] = [], savedAt: Date = Date(), seen: String? = nil, pressedAt: Date? = nil, mark: String = UUID().uuidString) {
            self.assignment = assignment
            self.title = title
            self.body = body
            self.note = note
            sentFiles = files.map(ClassOffline.json)
            self.links = links.map(\.asked)
            self.localFiles = localFiles
            self.savedAt = ClassOffline.whole(savedAt)
            self.seen = seen
            self.pressedAt = pressedAt.map(ClassOffline.whole)
            self.mark = mark
        }

        public var files: [Classroom.ClassFile] { Classroom.files(.array(sentFiles)) }
        public var classLinks: [Classroom.ClassLink] { Classroom.links(.array(links)) }

        /// The school took one of the photos: it is named with the work from now on, and is not sent again.
        public mutating func add(sent file: Classroom.ClassFile, for local: LocalFile) {
            localFiles.removeAll { $0.id == local.id }
            if !files.contains(where: { $0.id == file.id }) { sentFiles.append(ClassOffline.json(file)) }
        }

        /// Pressed, and not turned away: it goes by itself when there is a signal.
        public var isGoing: Bool { pressedAt != nil && refused == nil }

        /// What submit_work_later takes. The files are the ones the school has by now.
        public func args(anyway: Bool = false) -> JSONValue {
            let pressed = ClassOffline.iso(pressedAt ?? savedAt)
            let last: JSONValue = seen.map { .string($0) } ?? .null
            let out: [String: JSONValue] = ["p_assignment": .string(assignment), "p_mark": .string(mark), "p_said_at": .string(pressed), "p_said_by": .string("phone"),
                                            "p_body": .string(body), "p_files": .array(files.map(\.asked)), "p_links": .array(links), "p_note": .string(note),
                                            "p_seen": last, "p_anyway": .bool(anyway)]
            return .object(out)
        }

        /// The school changed what it has since this was written, and it isn't the same words: the student chooses.
        public func needsChoice(serverSavedAt: String?, serverBody: String?) -> Bool {
            guard let now = serverSavedAt, !(serverBody ?? "").isEmpty, serverBody != body else { return false }
            guard let seen else { return true }
            return ClassOffline.stamp(now) > ClassOffline.stamp(seen)
        }
    }

    // MARK: What a teacher gave

    /// A score or a comment waiting to be sent.
    public struct Waiting: Codable, Sendable, Equatable, Identifiable {
        public enum Kind: String, Codable, Sendable { case grade, comment }
        /// The mark that makes it one, however often it is sent.
        public var id: String
        public var kind: Kind
        public var assignment: String
        public var student: String
        public var name: String
        public var title: String
        public var args: JSONValue
        /// Take nothing off for lateness, when the teacher answered that too.
        public var waive: Bool?
        /// When the server gave the copy that was graded.
        public var takenAt: String
        public var savedAt: Date
        public var refused: String?
        public var why: String?
        /// The grade that is there now, when somebody gave one meanwhile.
        public var theirs: JSONValue?

        public init(id: String = UUID().uuidString, kind: Kind, assignment: String, student: String, name: String, title: String, args: JSONValue, waive: Bool? = nil,
                    takenAt: String, savedAt: Date = Date()) {
            self.id = id
            self.kind = kind
            self.assignment = assignment
            self.student = student
            self.name = name
            self.title = title
            self.args = args
            self.waive = waive
            self.takenAt = takenAt
            self.savedAt = ClassOffline.whole(savedAt)
        }

        func value(_ key: String) -> JSONValue { args[key] ?? .null }

        public var call: ServerCall { kind == .grade ? .grade_work_later : .add_work_comment_later }

        public func sendArgs(anyway: Bool = false) -> JSONValue {
            var out = args.object ?? [:]
            out["p_mark"] = .string(id)
            out["p_said_at"] = .string(ClassOffline.iso(savedAt))
            if kind == .grade {
                out["p_taken_at"] = .string(takenAt)
                out["p_waive"] = waive.map { .bool($0) } ?? .null
                out["p_anyway"] = .bool(anyway)
            } else {
                out["p_keep"] = nil
            }
            return .object(out)
        }

        /// "8", or "From the rubric".
        public var mineWords: String {
            if kind == .comment { return args["p_body"]?.string ?? "" }
            if args["p_excused"]?.bool == true { return "Excused" }
            if args["p_missing"]?.bool == true { return "Marked missing" }
            if let score = args["p_score"]?.number { return LearningScreens.figure(score) }
            return args["p_rubric"]?.object == nil ? "Feedback only" : "From the rubric"
        }

        /// "8, given by Demo Teacher Dec 24, 2026, 3:10 PM".
        public var theirsWords: String? {
            guard let t = theirs, t.object != nil else { return nil }
            let what = t["excused"]?.bool == true ? "Excused" : t["missing"]?.bool == true ? "Marked missing" : t["score"]?.number.map { LearningScreens.figure($0) } ?? "Feedback only"
            let by = LearningScreens.text(t["by"]).map { ", given by \($0)" } ?? ""
            let when = LearningScreens.text(t["at"]).map { " \(HRScreens.moment($0))" } ?? ""
            return what + by + when
        }
    }

    // MARK: What the server answered

    public enum Sent: Equatable, Sendable {
        case done
        /// The server said no and changed nothing. The copy stays, with why.
        case no(reason: String, why: String?)
    }

    public static func sent(_ reply: JSONValue) -> Sent {
        guard reply["allowed"]?.bool == false else { return .done }
        return .no(reason: LearningScreens.text(reply["reason"]) ?? "K12 Stack did not take it.", why: reply["why"]?.string)
    }

    // MARK: What is kept to read

    /// A student's phone: who, what is due, and the class pages they opened.
    public struct School: Codable, Sendable, Equatable {
        public var whoami: JSONValue
        public var home: JSONValue
        public var work: [JSONValue]
        public var quizzes: Int
        public var keptAt: Date
        public var screens: [String: JSONValue]
        public var screenTimes: [String: Date]

        public init(whoami: JSONValue, home: JSONValue, reply: JSONValue, keptAt: Date = Date(), before: School? = nil) {
            self.whoami = whoami
            self.home = home
            work = reply["work"]?.array ?? []
            quizzes = Int(reply["quizzes"]?.number ?? 0)
            self.keptAt = ClassOffline.whole(keptAt)
            screens = before?.screens ?? [:]
            screenTimes = before?.screenTimes ?? [:]
        }

        public func detail(_ assignment: String) -> JSONValue? { work.first { $0["assignment"]?["id"]?.string == assignment } }

        /// The files handed out with what is due, small ones only, up to the most the phone keeps.
        public var files: [Classroom.ClassFile] {
            ClassOffline.fitting(work.flatMap { Classroom.files($0["assignment"]?["files"]) + Classroom.files($0["work"]?["files"]) })
        }

        public static let mostScreens = 12
        /// Only the list of what is due and the class pages: never the calendar, books or money.
        public static func mayKeep(_ key: String) -> Bool { key.hasPrefix("student/To do/") || key.hasPrefix("student/Class/") }

        public mutating func keep(screen: JSONValue, for key: String, at time: Date = Date()) {
            guard Self.mayKeep(key), screen["allowed"]?.bool == true else { return }
            screens[key] = screen
            screenTimes[key] = ClassOffline.whole(time)
            while screens.count > Self.mostScreens, let oldest = screens.keys.filter({ $0 != key }).min(by: { (screenTimes[$0] ?? .distantPast, $0) < (screenTimes[$1] ?? .distantPast, $1) }) {
                screens[oldest] = nil
                screenTimes[oldest] = nil
            }
        }
    }

    /// One assignment's turned-in work on its teacher's phone.
    public struct Desk: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var takenAt: String
        public var keptAt: Date
        public var desk: JSONValue
        public var work: [JSONValue]

        /// Nil when the server said no.
        public init?(reply: JSONValue, keptAt: Date = Date()) {
            guard reply["allowed"]?.bool == true, let desk = reply["desk"], let id = desk["assignment"]?["id"]?.string, let taken = reply["taken_at"]?.string else { return nil }
            self.id = id
            title = desk["assignment"]?["title"]?.string ?? "Work"
            takenAt = taken
            self.keptAt = ClassOffline.whole(keptAt)
            self.desk = desk
            work = reply["work"]?.array ?? []
        }

        public var countWords: String { LearningScreens.count(work.count, "student's work", "students' work") }

        public var files: [Classroom.ClassFile] {
            ClassOffline.fitting(work.flatMap { Classroom.files($0["work"]?["files"]) } + Classroom.files(desk["assignment"]?["files"]))
        }

        /// The class list, with the ones graded on this phone shown as graded.
        public func deskJSON(waiting: [Waiting]) -> JSONValue {
            guard case var .object(out) = desk else { return desk }
            let mine = Set(waiting.filter { $0.kind == .grade && $0.assignment == id }.map(\.student))
            out["students"] = .array((desk["students"]?.array ?? []).map { row in
                guard case var .object(s) = row, let sid = s["id"]?.string, mine.contains(sid) else { return row }
                s["state"] = .string("graded")
                return .object(s)
            })
            return .object(out)
        }

        /// One student's work as kept, with the grade and comments waiting on this phone shown on it.
        public func workJSON(_ student: String, waiting: [Waiting]) -> JSONValue? {
            guard let row = work.first(where: { $0["student"]?["id"]?.string == student }) else { return nil }
            guard case var .object(out) = row else { return row }
            let here = waiting.filter { $0.assignment == id && $0.student == student }
            if let g = here.last(where: { $0.kind == .grade }) {
                let rubric: JSONValue = g.args["p_rubric"]?.object.map { .object($0) } ?? .object([:])
                let levels: JSONValue = g.args["p_levels"]?.object.map { .object($0) } ?? .object([:])
                let waived: Bool = g.waive ?? false
                let grade: [String: JSONValue] = ["score": g.value("p_score"), "excused": g.value("p_excused"), "missing": g.value("p_missing"),
                                                  "feedback": g.value("p_feedback"), "levels": levels, "rubric": rubric, "late_waived": .bool(waived)]
                out["grade"] = .object(grade)
                out["state"] = .string("graded")
            }
            let said = here.filter { $0.kind == .comment }.map { c -> JSONValue in
                let row: [String: JSONValue] = ["id": .string(c.id), "by": .string("Not sent yet"), "body": c.value("p_body"), "file": c.value("p_file"),
                                                "page": c.value("p_page"), "x": c.value("p_x"), "y": c.value("p_y")]
                return .object(row)
            }
            if !said.isEmpty { out["comments"] = .array((row["comments"]?.array ?? []) + said) }
            return .object(out)
        }

        public func name(of student: String) -> String { LearningScreens.text(work.first { $0["student"]?["id"]?.string == student }?["student"]?["name"]) ?? "Student" }
    }

    /// What is kept to read, and whose it is.
    public struct Copies: Codable, Sendable, Equatable {
        public var person: String
        public var school: School?
        public var desks: [Desk]

        public init(person: String, school: School? = nil, desks: [Desk] = []) {
            self.person = person
            self.school = school
            self.desks = desks
        }

        /// The most assignments a teacher keeps at once.
        public static let mostDesks = 6
    }

    /// What is waiting to be sent, and whose it is.
    public struct Outgoing: Codable, Sendable, Equatable {
        public var person: String
        public var work: [Unsent]
        public var grades: [Waiting]

        public init(person: String, work: [Unsent] = [], grades: [Waiting] = []) {
            self.person = person
            self.work = work
            self.grades = grades
        }

        public var isEmpty: Bool { work.isEmpty && grades.isEmpty }

        /// Keeps a piece of work, in place of an earlier copy of the same assignment.
        public mutating func put(_ u: Unsent) {
            if let i = work.firstIndex(where: { $0.assignment == u.assignment }) { work[i] = u } else { work.append(u) }
        }

        /// Keeps a teacher's step made without a signal. True when it was one that may wait: a grade, its late answer or a comment, on work kept on
        /// this phone. A second grade for the same student takes the place of the first.
        public mutating func keep(_ call: ServerCall, _ args: JSONValue, desks: [Desk], now: Date = Date()) -> Bool {
            guard let a = args["p_assignment"]?.string, let s = args["p_student"]?.string, let desk = desks.first(where: { $0.id == a }), desk.workJSON(s, waiting: []) != nil else { return false }
            switch call {
            case .grade_work:
                grades.removeAll { $0.kind == .grade && $0.assignment == a && $0.student == s }
                grades.append(Waiting(kind: .grade, assignment: a, student: s, name: desk.name(of: s), title: desk.title, args: args, takenAt: desk.takenAt, savedAt: now))
                return true
            case .waive_late:
                guard let i = grades.lastIndex(where: { $0.kind == .grade && $0.assignment == a && $0.student == s }) else { return false }
                grades[i].waive = args["p_waive"]?.bool ?? true
                return true
            case .add_work_comment:
                grades.append(Waiting(kind: .comment, assignment: a, student: s, name: desk.name(of: s), title: desk.title, args: args, takenAt: desk.takenAt, savedAt: now))
                return true
            default:
                return false
            }
        }

        /// "2 pieces of work and 3 grades or comments are only on this phone. Signing out deletes them."
        public var leavingWords: String? {
            if isEmpty { return nil }
            let parts = [work.isEmpty ? nil : LearningScreens.count(work.count, "piece of work", "pieces of work"), grades.isEmpty ? nil : LearningScreens.count(grades.count, "grade or comment", "grades or comments")].compactMap { $0 }
            let one = work.count + grades.count == 1
            return "\(parts.joined(separator: " and ")) \(one ? "is" : "are") only on this phone. Signing out deletes \(one ? "it" : "them")."
        }
    }

    // MARK: Small things

    /// Two people with the same name are two people: the address signed in with, the demo login, the district and the lens together.
    public static func tag(whoami: JSONValue) -> String {
        let lens = (whoami["lenses"]?.array ?? []).first { $0["kind"]?.string == "student" }
        let parts: [String?] = [whoami["email"]?.string, whoami["persona"]?.string, whoami["org"]?["id"]?.string, lens?["name"]?.string, lens?["grade"]?.string]
        return "student|" + parts.map { $0 ?? "" }.joined(separator: "|")
    }

    static func json(_ f: Classroom.ClassFile) -> JSONValue {
        let address: JSONValue = f.sample.map { .string($0) } ?? .null
        return .object(["id": .string(f.id), "name": .string(f.name), "ext": .string(f.ext), "path": .string(f.path), "bytes": .number(f.bytes), "url": address])
    }

    /// Each file once, none too big, and no more in all than the phone keeps.
    static func fitting(_ files: [Classroom.ClassFile]) -> [Classroom.ClassFile] {
        var seen = Set<String>(), left = Double(mostBytesInAll), out: [Classroom.ClassFile] = []
        for f in files where f.bytes <= Double(mostFileBytes) && f.bytes <= left && seen.insert(f.id).inserted {
            left -= f.bytes
            out.append(f)
        }
        return out
    }

    /// Whole seconds, because the saved copy keeps whole seconds and what is read back must equal itself.
    static func whole(_ d: Date) -> Date { Date(timeIntervalSince1970: d.timeIntervalSince1970.rounded(.down)) }

    static func iso(_ d: Date) -> String { d.formatted(.iso8601) }

    /// Two of the server's times, made comparable: it drops the zeros at the end of a fraction.
    static func stamp(_ s: String) -> String {
        let head = String(s.prefix(19)), tail = s.dropFirst(19)
        let digits = tail.first == "." ? String(tail.dropFirst().prefix { $0.isNumber }) : ""
        return head + "." + digits.padding(toLength: 6, withPad: "0", startingAt: 0)
    }

    public static func encoded<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(value)
    }

    public static func decoded<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }
}
