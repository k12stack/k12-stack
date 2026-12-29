import Foundation

// A walkthrough written in the classroom (0833): what was seen, each note under the dimensions it shows, the district's own
// form, and photos, files or a voice note. It is written on the phone and sent as one thing with a mark of its own, so it can
// wait for a signal and still be saved once. It is a draft only the observer sees. An answer on a form is never a rating.
//
// The kit (elevate_walk_kit) is what the phone keeps to do that: who the observer may visit, the dimensions of each one's
// framework, and the forms in use. Nothing written about anyone is in it.

public enum Walkthrough {
    /// The fewest letters in one note, as the server asks (elv_evidence).
    public static let leastWords = 10
    public static let mostFiles = 10
    public static let mostNotes = 50
    /// Where evidence comes from, as elv_evidence allows on a visit.
    public static let sources = ["Direct observation", "Student work", "Assessment data", "Other documentation"]
    public static let rule = "A look-for, not a rating. It never counts toward one, and nothing here is added up."
    /// Where the kit is kept with the other screens (OfflineCopy.screens).
    public static let kitKey = "elevate/Walkthrough kit/"

    /// A mark nothing else has, for a walkthrough, a note or a file.
    public static func mark() -> String { UUID().uuidString.lowercased() }

    // MARK: The kit

    public struct Dimension: Sendable, Equatable, Identifiable {
        public var code: String
        public var name: String
        public var id: String { code }
        public var label: String { name.isEmpty ? code : code + " " + name }
    }

    public struct Question: Sendable, Equatable, Identifiable {
        public var id: String
        public var ask: String
        public var kind: String
        public var answers: [String]
        public var codes: [String]
        public var required: Bool
        /// What a visit already has on it.
        public var answer: String
        public var words: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, let ask = json["ask"]?.string else { return nil }
            self.id = id
            self.ask = ask
            kind = json["kind"]?.string ?? ""
            answers = (json["answers"]?.array ?? []).compactMap(\.string)
            codes = (json["codes"]?.array ?? []).compactMap(\.string)
            required = json["required"]?.bool ?? false
            answer = json["answer"]?.string ?? ""
            words = json["words"]?.string ?? ""
        }

        public var inWords: Bool { kind == "words" }
        public var label: String { required ? ask : ask + " (optional)" }
    }

    public struct Form: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var purpose: String
        public var questions: [Question]

        public init?(json: JSONValue?) {
            guard let json, let id = json["id"]?.text, let name = json["name"]?.string else { return nil }
            self.id = id
            self.name = name
            purpose = json["purpose"]?.string ?? ""
            questions = (json["questions"]?.array ?? []).compactMap(Question.init(json:))
        }
    }

    public struct Person: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var title: String
        /// Whether a formal appraisal visit may be recorded for them by this observer.
        public var appraise: Bool
        public var framework: String?
        public var label: String { title.isEmpty ? name : name + ", " + title }
    }

    public struct Kit: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String
        public var people: [Person]
        public var forms: [Form]
        private var frameworks: [String: [Dimension]]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string ?? "This is not available to you."
            people = (json["people"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text, let name = p["name"]?.string else { return nil }
                return Person(id: id, name: name, title: p["title"]?.string ?? "", appraise: p["appraise"]?.bool ?? false, framework: p["framework"]?.text)
            }
            forms = (json["forms"]?.array ?? []).compactMap { Form(json: $0) }
            var found: [String: [Dimension]] = [:]
            if case let .object(all)? = json["frameworks"] {
                for (key, value) in all { found[key] = Walkthrough.dimensions(value["dimensions"]) }
            }
            frameworks = found
        }

        /// The dimensions a note about this person can be filed under. None when they have no open appraisal to take them from.
        public func dimensions(for person: String) -> [Dimension] {
            guard let framework = people.first(where: { $0.id == person })?.framework else { return [] }
            return frameworks[framework] ?? []
        }

        public func purposes(for person: String) -> [String] {
            let may = people.first(where: { $0.id == person })?.appraise ?? false
            return may ? ElevateScreens.visitPurposes : ElevateScreens.visitPurposes.filter { $0 != "Formal appraisal" }
        }
    }

    /// The kinds of visit each purpose takes, as the server asks.
    public static func kinds(for purpose: String) -> [String] {
        purpose == "Formal appraisal" ? ["Walkthrough", "Formal observation"] : ["Walkthrough", "Informal visit", "Coaching conversation"]
    }

    public static func dimensions(_ json: JSONValue?) -> [Dimension] {
        (json?.array ?? []).compactMap { d in
            guard let code = d["code"]?.string else { return nil }
            return Dimension(code: code, name: d["name"]?.string ?? "")
        }
    }

    // MARK: What is written

    public struct Note: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var body: String
        public var source: String
        public var codes: [String]
        public var at: Date

        public init(id: String = Walkthrough.mark(), body: String, source: String = "Direct observation", codes: [String] = [], at: Date = Date()) {
            self.id = id
            self.body = body.trimmingCharacters(in: .whitespacesAndNewlines)
            self.source = source
            self.codes = codes
            // Whole seconds, because the saved copy keeps whole seconds
            self.at = Date(timeIntervalSince1970: at.timeIntervalSince1970.rounded(.down))
        }

        public var problem: String? { body.count < Walkthrough.leastWords ? "Write what was seen, heard or provided." : nil }
    }

    /// A photo, a paper or a recording that is on the phone until it is sent.
    public struct LocalFile: Codable, Sendable, Equatable, Identifiable {
        /// Its name in the phone's own folder.
        public var id: String
        /// The walkthrough it goes with, by its mark, or by the visit's id once there is one.
        public var client: String
        public var observation: String?
        public var name: String
        public var ext: String
        public var sha256: String
        public var bytes: Int
        /// Set for a recording.
        public var seconds: Int?

        public init(id: String = Walkthrough.mark(), client: String, observation: String? = nil, name: String, ext: String, sha256: String, bytes: Int,
                    seconds: Int? = nil) {
            self.id = id
            self.client = client
            self.observation = observation
            self.name = name
            self.ext = ext.lowercased()
            self.sha256 = sha256.lowercased()
            self.bytes = bytes
            self.seconds = seconds
        }

        public var kind: String { seconds == nil ? "Attachment" : "Voice note" }

        /// Where on the server it goes (elevate_visit_file_path).
        public func placeArgs(visit: String) -> JSONValue {
            .object(["p_observation": .string(visit), "p_sha256": .string(sha256), "p_ext": .string(ext)])
        }

        /// Puts it on the visit once it is stored (elevate_visit_file_add).
        public func addArgs(visit: String, path: String) -> JSONValue {
            var fields: [String: JSONValue] = ["observation": .string(visit), "kind": .string(kind), "name": .string(name), "path": .string(path),
                                               "sha256": .string(sha256), "mime": .string(UploadedDocument.mimeType(ext)), "bytes": .number(Double(bytes))]
            if let seconds { fields["seconds"] = .number(Double(seconds)) }
            return .object(["p_fields": .object(fields)])
        }
    }

    /// The kinds of file a visit takes. An Office file is not one.
    public static func takes(_ ext: String) -> Bool { ext.lowercased() == "pdf" || UploadedDocument.pictures.contains(ext.lowercased()) }

    /// A walkthrough as it is written, kept on the phone after every change so a phone that is put away loses nothing.
    public struct Draft: Codable, Sendable, Equatable {
        /// Its own mark (p_client).
        public var client: String
        /// Whose phone it was written on. Never opened for anybody else.
        public var owner: String?
        /// Set when it adds to a visit already saved: then who, what for and what kind are settled.
        public var observation: String?
        public var employee: String
        public var purpose: String
        public var kind: String
        public var startedAt: Date
        public var minutes: String
        public var setting: String
        public var form: String
        /// By the question's id.
        public var answers: [String: String]
        public var words: [String: String]
        public var notes: [Note]
        public var files: [LocalFile]

        public init(observation: String? = nil, owner: String? = nil, startedAt: Date = Date()) {
            client = Walkthrough.mark()
            self.owner = owner
            self.observation = observation
            employee = ""
            purpose = "Formative coaching"
            kind = "Walkthrough"
            self.startedAt = Date(timeIntervalSince1970: startedAt.timeIntervalSince1970.rounded(.down))
            minutes = ""
            setting = ""
            form = ""
            answers = [:]
            words = [:]
            notes = []
            files = []
        }

        /// Whether anything was written that would be lost.
        public var isBlank: Bool {
            notes.isEmpty && files.isEmpty && answers.values.allSatisfy(\.isEmpty) && words.values.allSatisfy(\.isEmpty)
        }

        /// What stops it, or nil.
        public var problem: String? {
            if observation == nil {
                if let first = ElevateScreens.Visits.newProblem(employee: employee, purpose: purpose, kind: kind, minutes: minutes) { return first }
            } else if isBlank {
                return "Write a note, answer the form, or add a file."
            }
            return notes.compactMap(\.problem).first
        }

        /// What elevate_walk_save takes. The files follow on their own.
        public func args(_ form: Form?) -> JSONValue {
            var fields: [String: JSONValue] = [:]
            if let observation {
                fields["observation"] = .string(observation)
            } else {
                fields["employee"] = .string(employee)
                fields["purpose"] = .string(purpose)
                fields["kind"] = .string(kind)
                fields["started_at"] = .string(ElevateTime.iso(startedAt))
                if let m = Int(minutes.trimmingCharacters(in: .whitespaces)), m > 0 { fields["minutes"] = .number(Double(m)) }
                let place = setting.trimmingCharacters(in: .whitespacesAndNewlines)
                if !place.isEmpty { fields["setting"] = .string(place) }
            }
            if let form {
                fields["form"] = .string(form.id)
                fields["answers"] = .array(form.questions.map { answer(to: $0) })
            }
            if !notes.isEmpty { fields["notes"] = .array(notes.map { Self.note($0) }) }
            return .object(["p_client": .string(client), "p_fields": .object(fields)])
        }

        private func answer(to question: Question) -> JSONValue {
            let said = answers[question.id] ?? ""
            let told = (words[question.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return .object(["question": .string(question.id),
                            "answer": said.isEmpty || question.inWords ? .null : .string(said),
                            "words": told.isEmpty ? .null : .string(told)])
        }

        private static func note(_ n: Note) -> JSONValue {
            .object(["mark": .string(n.id), "body": .string(n.body), "source": .string(n.source),
                     "codes": .array(n.codes.map { .string($0) }), "noted_at": .string(ElevateTime.iso(n.at))])
        }

        /// The form's questions still to be answered before the visit can be shared. It can be saved without them.
        public func unanswered(_ form: Form?) -> [String] {
            (form?.questions ?? []).filter { q in
                q.required && (answers[q.id] ?? "").isEmpty && (words[q.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }.map(\.ask)
        }

        /// Starts from what the visit already has on its form.
        public mutating func fill(from form: Form) {
            self.form = form.id
            for q in form.questions {
                if answers[q.id] == nil { answers[q.id] = q.answer }
                if words[q.id] == nil { words[q.id] = q.words }
            }
        }

        public var encoded: Data? {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            return try? encoder.encode(self)
        }

        /// The walkthrough left on the phone, when it is this person's and about this visit (or a new one).
        public static func decoded(_ data: Data?, for owner: String?, observation: String?) -> Draft? {
            guard let data, let owner else { return nil }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let kept = try? decoder.decode(Draft.self, from: data), kept.owner == owner, kept.observation == observation else { return nil }
            return kept
        }
    }

    // MARK: The server's answers

    public static func problems(_ reply: JSONValue) -> [String] { (reply["problems"]?.array ?? []).compactMap(\.string) }

    /// The visit a saved walkthrough became.
    public static func visit(_ reply: JSONValue) -> String? { reply["allowed"]?.bool == true ? reply["id"]?.text : nil }

    /// Finds the visit of a walkthrough already sent, by its mark.
    public static func findArgs(client: String) -> JSONValue { .object(["p_client": .string(client), "p_fields": .object([:])]) }

    /// Everything somebody wrote in a walkthrough that could not be saved, so the words are not lost.
    static func words(in args: JSONValue) -> String {
        let fields = args["p_fields"]
        let notes = (fields?["notes"]?.array ?? []).compactMap { $0["body"]?.string }
        let told = (fields?["answers"]?.array ?? []).compactMap { $0["words"]?.string }
        return (notes + told).joined(separator: "\n")
    }

    public static func encoded(_ files: [LocalFile]) -> Data? { try? JSONEncoder().encode(files) }
    public static func decoded(files data: Data?) -> [LocalFile] {
        guard let data else { return [] }
        return (try? JSONDecoder().decode([LocalFile].self, from: data)) ?? []
    }
}
