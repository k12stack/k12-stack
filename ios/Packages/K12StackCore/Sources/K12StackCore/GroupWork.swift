import Foundation

// Group work on the phone (0599): putting students in groups, who shares a piece of work, a grade for the group or for one
// student, and what a student sees when a groupmate changed the work first. The website has the same in
// app/class-groups.js, over the same server functions. Every member keeps a whole copy of the group's work and the server
// changes the copies together, so the phone only ever reads and saves one student's own. Students see each other as a first
// name and a last initial, which is all the server sends. There is no chat.

extension Classroom {
    // MARK: Who shares the work

    /// One member, as their teacher sees them.
    public struct GroupMember: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var state: String
        public var score: Double?
        public var excused: Bool
        /// A grade of their own, which the group's grade doesn't write over.
        public var own: Bool
        /// Late by their own due date.
        public var late: Bool

        /// "17, their own score · late".
        public var detailWords: String {
            var parts: [String] = []
            if excused {
                parts.append("excused")
            } else if let score {
                parts.append(LearningScreens.figure(score) + (own ? ", their own score" : ""))
            } else {
                parts.append(Classroom.stateWords(state))
            }
            if late { parts.append("late") }
            return parts.joined(separator: " · ")
        }
    }

    /// The group behind a piece of work: whole for a teacher, first names and initials for a student, a number for a family.
    public struct WorkGroup: Sendable, Equatable {
        /// Nil when the work is done in groups and this student is in none yet.
        public var id: String?
        public var name: String
        /// How many others share it.
        public var others: Int
        public var members: [GroupMember]
        public var mates: [String]
        public var own: Bool
        /// Who added each file, by the file's id.
        public var added: [String: String]
        /// The number that came with the work. A save sends it back, so nobody's change is written over.
        public var edits: Int
        public var changedBy: String?
        public var turnedInBy: String?

        /// Nil when the work isn't done in groups.
        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            id = LearningScreens.id(json["id"])
            name = LearningScreens.text(json["name"]) ?? "The group"
            others = LearningScreens.int(json["others"])
            // A student's list is names alone, and a teacher's is a row for each member
            members = Classroom.many(json["members"]).compactMap { m in
                guard let id = LearningScreens.id(m["id"]) else { return nil }
                return GroupMember(id: id, name: LearningScreens.text(m["name"]) ?? "Student", state: LearningScreens.text(m["state"]) ?? "not_started",
                                   score: LearningScreens.number(m["score"]), excused: LearningScreens.flag(m["excused"]), own: LearningScreens.flag(m["own"]),
                                   late: LearningScreens.flag(m["late"]))
            }
            mates = Classroom.many(json["members"]).compactMap { $0.string }
            own = LearningScreens.flag(json["own"])
            var who: [String: String] = [:]
            for (file, name) in json["added"]?.object ?? [:] {
                if let name = LearningScreens.text(name) { who[file] = name }
            }
            added = who
            edits = LearningScreens.int(json["edits"])
            changedBy = LearningScreens.text(json["changed_by"])
            turnedInBy = LearningScreens.text(json["turned_in_by"])
        }

        public var isShared: Bool { id != nil }

        /// The others with a grade of their own, and this student when they have one, by name.
        public var ownNames: [String] { members.filter(\.own).map(\.name) }

        /// For the teacher: "Turned in by Bo Sample." or "Last changed by Bo Sample.", or nil.
        public var doneWords: String? {
            if let turnedInBy { return "Turned in by \(turnedInBy)." }
            return changedBy.map { "Last changed by \($0)." }
        }
    }

    /// A student's own draft from before they joined a group. Only they and their teacher see it.
    public struct PutAside: Sendable, Equatable {
        public var at: String?
        public var body: String?
        public var note: String?
        public var files: [ClassFile]
        public var links: [ClassLink]

        init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            at = LearningScreens.text(json["at"])
            body = LearningScreens.text(json["body"])
            note = LearningScreens.text(json["note"])
            files = Classroom.files(json["files"])
            links = Classroom.links(json["links"])
        }

        public var atWords: String { HRScreens.moment(at) }
    }

    // MARK: Putting students in groups

    public struct GroupStudent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
    }

    public struct EarlierGroups: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var groups: Int
    }

    /// One group on the form. A new one has no `saved` until the server keeps it.
    public struct GroupDraft: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var saved: String?
        public var name: String
        public var students: [String]
        /// "Started", "Turned in" or "Graded", in the server's words.
        public var state: String?

        public init(id: String, saved: String? = nil, name: String, students: [String] = [], state: String? = nil) {
            self.id = id
            self.saved = saved
            self.name = name
            self.students = students
            self.state = state
        }
    }

    /// A server list of groups. A suggested one has no id of its own, so it goes by its place.
    static func drafts(_ json: JSONValue?) -> [GroupDraft] {
        many(json).enumerated().map { i, g -> GroupDraft in
            let saved = LearningScreens.id(g["id"])
            return GroupDraft(id: saved ?? "new-\(i)", saved: saved, name: LearningScreens.text(g["name"]) ?? "Group \(i + 1)",
                              students: many(g["students"]).compactMap { $0.string }, state: LearningScreens.text(g["state"]))
        }
    }

    /// The groups of one assignment (assignment_groups_of).
    public struct GroupSheet: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var groupWork: Bool
        public var groups: [GroupDraft]
        public var students: [GroupStudent]
        public var earlier: [EarlierGroups]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            groupWork = LearningScreens.flag(json["group_work"])
            groups = Classroom.drafts(json["groups"])
            students = Classroom.many(json["students"]).compactMap { s in
                guard let id = LearningScreens.id(s["id"]) else { return nil }
                return GroupStudent(id: id, name: LearningScreens.text(s["name"]) ?? "Student")
            }
            earlier = Classroom.many(json["earlier"]).compactMap { e in
                guard let id = LearningScreens.id(e["id"]) else { return nil }
                return EarlierGroups(id: id, title: LearningScreens.text(e["title"]) ?? "Earlier work", groups: LearningScreens.int(e["groups"]))
            }
        }

        /// What moving students does once a group has begun, or nil.
        public var begunWords: String? {
            let n = groups.filter { $0.state != nil }.count
            guard n > 0 else { return nil }
            return "\(LearningScreens.count(n, "group has", "groups have")) already started. A student who changes groups gets the new group's work. Anyone with a grade stays where they are."
        }
    }

    public static let groupsHelp = "Everyone in a group shares one piece of work. Any of them can add to it and turn it in, and all of them see it. They see each other as a first name and a last initial. There is no chat."

    /// The form as the teacher has it now: the groups, and the group each student is in.
    public struct Arrangement: Sendable, Equatable {
        public private(set) var groups: [GroupDraft]
        /// A student's id to a group's id on this form. A student in no group has none.
        public private(set) var places: [String: String]

        public init(_ groups: [GroupDraft] = []) {
            self.groups = groups
            var places: [String: String] = [:]
            for g in groups { for s in g.students { places[s] = g.id } }
            self.places = places
        }

        public func place(of student: String) -> String { places[student] ?? "" }

        public mutating func put(_ student: String, in group: String) { places[student] = groups.contains { $0.id == group } ? group : nil }

        public mutating func rename(_ group: String, _ name: String) {
            guard let i = groups.firstIndex(where: { $0.id == group }) else { return }
            groups[i].name = name
        }

        public mutating func add() { groups.append(GroupDraft(id: "added-\(groups.count)", name: "Group \(groups.count + 1)")) }

        /// The groups with someone in them, each student in the class's own order.
        func made(_ students: [GroupStudent]) -> [GroupDraft] {
            groups.map { g -> GroupDraft in
                var out = g
                out.students = students.map(\.id).filter { places[$0] == g.id }
                return out
            }.filter { !$0.students.isEmpty }
        }

        public func aloneWords(_ students: [GroupStudent]) -> String {
            let none = students.filter { places[$0.id] == nil }.count
            return none == 0 ? "Everyone is in a group." : "\(LearningScreens.count(none, "student is", "students are")) in no group. They work alone until you choose one."
        }

        /// Nil while nobody is in a group.
        public func step(_ assignment: String, _ students: [GroupStudent]) -> Step? {
            let made = self.made(students)
            guard !made.isEmpty else { return nil }
            return Step(.set_assignment_groups, .object(["p_assignment": .string(assignment), "p_groups": .array(made.map { g -> JSONValue in
                var out: [String: JSONValue] = ["name": .string(g.name.trimmingCharacters(in: .whitespacesAndNewlines)), "students": .array(g.students.map { .string($0) })]
                if let saved = g.saved { out["id"] = .string(saved) }
                return .object(out)
            })]))
        }
    }

    /// Everyone back to working alone.
    public static func noGroupsStep(_ assignment: String) -> Step {
        Step(.set_assignment_groups, .object(["p_assignment": .string(assignment), "p_groups": .null]))
    }

    public static func shuffleArgs(_ assignment: String, size: Int) -> JSONValue {
        .object(["p_assignment": .string(assignment), "p_size": .number(Double(min(max(size, 2), 10))), "p_from": .null])
    }

    public static func reuseArgs(_ assignment: String, from: String) -> JSONValue {
        .object(["p_assignment": .string(assignment), "p_size": .null, "p_from": .string(from)])
    }

    /// A suggestion for the teacher to change and save. A group with the same students as one already there keeps that one's
    /// place and name, so nothing they wrote moves.
    public static func suggested(_ reply: JSONValue, now: [GroupDraft]) -> Arrangement {
        Arrangement(drafts(reply["groups"]).map { made -> GroupDraft in
            guard let old = now.first(where: { $0.saved != nil && Set($0.students) == Set(made.students) }) else { return made }
            return GroupDraft(id: old.id, saved: old.saved, name: old.name, students: made.students, state: old.state)
        })
    }

    public static func groupsSaved(_ reply: JSONValue) -> String {
        let n = LearningScreens.int(reply["groups"])
        return n == 0 ? "Everyone works alone." : "\(LearningScreens.count(n, "group", "groups")) saved."
    }

    // MARK: One grade for the group

    public static let groupComments = "Everyone in the group gets each comment. Write what is only for one student in their feedback."

    /// Who a grade is for. A student with a score of their own starts on their own. Empty for work done alone.
    static func gradeForFields(_ w: StudentWork) -> [Field] {
        guard let g = w.group, g.isShared else { return [] }
        var fields = [Field("for", "This grade is for", .choice([Option("all", "Everyone in \(g.name)"), Option("one", "Only \(w.name)")]), required: true, value: g.own ? "one" : "all")]
        if !g.ownNames.isEmpty {
            fields.append(Field("also", "Also change the ones with a score of their own", .yesNo, required: true, help: "\(g.ownNames.joined(separator: "; ")). It counts when the grade is for everyone.", value: "No"))
        }
        return fields
    }

    /// "Saved Bridge crew, 3 students. Ava Sample kept a score of their own".
    static func gradedWords(_ w: StudentWork, _ reply: JSONValue) -> String {
        guard let g = w.group, let n = LearningScreens.number(reply["students"]) else { return "Saved \(w.name)" }
        let kept = LearningScreens.list(reply["kept"])
        return "Saved \(g.name), \(LearningScreens.count(Int(n), "student", "students"))" + (kept.isEmpty ? "" : ". \(kept.joined(separator: ", ")) kept a score of their own")
    }
}

extension FamilyApp {
    // MARK: A student's side of group work

    /// The same arguments for saving the group's work and for turning it in, with the number the work came with.
    public static func groupArgs(_ assignment: String, edits: Int, body: String, files: [Classroom.ClassFile], links: [Classroom.ClassLink], note: String, turnIn: Bool = false) -> JSONValue {
        Classroom.all(workArgs(assignment, body: body, files: files, links: links, note: note).object ?? [:], ["p_edits": .number(Double(edits)), "p_turn_in": .bool(turnIn)])
    }

    /// The number a save came back with.
    public static func edits(_ reply: JSONValue) -> Int? { LearningScreens.number(reply["edits"]).map { Int($0) } }

    /// A groupmate saved first. Nothing was written over: this is the group's work as it is now.
    public struct Met: Sendable, Equatable {
        public var by: String
        /// This student, on another phone or computer.
        public var mine: Bool
        public var turnedIn: Bool
        public var edits: Int
        public var body: String
        public var note: String
        public var files: [Classroom.ClassFile]
        public var links: [Classroom.ClassLink]

        /// Nil when the save went through.
        public init?(_ reply: JSONValue) {
            guard reply["changed"]?.bool == true else { return nil }
            by = LearningScreens.text(reply["by"]) ?? "Someone in your group"
            mine = by.hasPrefix("You,")
            turnedIn = LearningScreens.flag(reply["turned_in"])
            let work = reply["work"]
            edits = LearningScreens.int(work?["edits"])
            body = work?["body"]?.string ?? ""
            note = work?["note"]?.string ?? ""
            files = Classroom.files(work?["files"])
            links = Classroom.links(work?["links"])
        }

        /// What the student had typed, when it isn't what the group has now.
        public func unsaved(_ words: String) -> String? {
            let mine = words.trimmingCharacters(in: .whitespacesAndNewlines)
            return mine.isEmpty || mine == body.trimmingCharacters(in: .whitespacesAndNewlines) ? nil : words
        }

        /// The group's files, and the ones this student added since `start`. One the group took off stays off.
        public func together(_ mine: [Classroom.ClassFile], since start: [Classroom.ClassFile]) -> [Classroom.ClassFile] {
            files + mine.filter { m in !files.contains { $0.id == m.id } && !start.contains { $0.id == m.id } }
        }

        public func together(_ mine: [Classroom.ClassLink], since start: [Classroom.ClassLink]) -> [Classroom.ClassLink] {
            links + mine.filter { m in !links.contains { $0.url == m.url } && !start.contains { $0.url == m.url } }
        }
    }
}
