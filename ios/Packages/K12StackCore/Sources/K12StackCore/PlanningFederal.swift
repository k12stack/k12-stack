import Foundation

/// A file filed against a record (federal documentation, for now), as the phone lists it: its title, and the stored
/// path when there is a stored copy. Sample records may name a file with no stored copy; the phone says so.
public struct RecordFile: Sendable, Equatable, Identifiable, Hashable {
    public var title: String
    public var path: String?
    public var datedOn: String?
    public var note: String?
    /// What a teacher wrote about a class's file (0682).
    public var words: String?
    public var id: String { (path ?? "") + "|" + title }

    public init(title: String, path: String?, datedOn: String? = nil, note: String? = nil, words: String? = nil) {
        self.title = title
        self.path = path
        self.datedOn = datedOn
        self.note = note
        self.words = words
    }

    init?(json: JSONValue) {
        guard let title = json["title"]?.string else { return nil }
        let path = json["path"]?.string
        self.init(title: title, path: path.flatMap { ServerRequests.isDocumentPath($0) || ServerRequests.isBidPath($0) || ServerRequests.classFilePath($0) != nil || ServerRequests.sampleURL($0) != nil ? $0 : nil },
                  datedOn: json["dated_on"]?.string, note: json["note"]?.string, words: json["words"]?.string)
    }

    /// The phone can open it: the district keeps a stored copy at a path the phone trusts.
    public var canOpen: Bool { path != nil }

    /// The extension of the stored copy, for the preview: "pdf", "jpg" and so on.
    public var ext: String? { path?.split(separator: ".").last.map(String.init) }

    /// The same file as one of a class, when that is where it is kept (0553), or a made-up one that ships with the website.
    public var classFile: Classroom.ClassFile? {
        guard let path, let ext else { return nil }
        if let kept = ServerRequests.classFilePath(path) { return Classroom.ClassFile(id: path, name: title, ext: ext, path: kept, words: words) }
        guard ServerRequests.sampleURL(path) != nil else { return nil }
        return Classroom.ClassFile(id: path, name: title, ext: ext, sample: "/app/samples/" + path.dropFirst("sample/".count), words: words)
    }

    static func list(_ json: JSONValue?) -> [RecordFile] { (json?.array ?? []).compactMap(RecordFile.init(json:)) }
}

/// One objective's review in one review window, on the phone (planning_review_form, Planning 0255). The person says
/// where implementation stands and names the evidence; pf_save_review saves the draft or files it, and checks again
/// who may.
public struct PlanningReviewForm: Sendable, Equatable {
    public struct Fields: Sendable, Equatable {
        public var implementation: String
        public var evidence: String
        public var obstacles: String
        public var corrective: String
        public var changes: String
        /// "yyyy-MM-dd", or empty.
        public var nextReviewOn: String

        public init(implementation: String = "", evidence: String = "", obstacles: String = "", corrective: String = "",
                    changes: String = "", nextReviewOn: String = "") {
            self.implementation = implementation
            self.evidence = evidence
            self.obstacles = obstacles
            self.corrective = corrective
            self.changes = changes
            self.nextReviewOn = nextReviewOn
        }
    }

    public var allowed: Bool
    public var reason: String?
    public var objective: String
    public var window: String
    public var statement: String
    public var planTitle: String
    public var unitName: String
    public var windowName: String
    public var dueOn: String?
    public var baseline: Double?
    public var target: Double?
    public var unit: String
    public var expected: Double?
    public var actual: Double?
    public var actualOn: String?
    public var status: String
    public var fields: Fields
    public var implementations: [String]
    public var mayWrite: Bool
    /// The files the review rests on (0842), each with the id that takes it off again while the review is open.
    public var files: [ReviewFile]
    public var next: WhoIsNext?

    public struct ReviewFile: Sendable, Equatable, Identifiable {
        public var id: String
        public var file: RecordFile
    }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        files = (json["files"]?.array ?? []).compactMap { (row: JSONValue) -> ReviewFile? in
            guard let id = row["id"]?.string, let file = RecordFile(json: row) else { return nil }
            return ReviewFile(id: id, file: file)
        }
        objective = json["objective"]?.string ?? ""
        window = json["window"]?.string ?? ""
        statement = json["statement"]?.string ?? ""
        planTitle = json["plan_title"]?.string ?? ""
        unitName = json["unit_name"]?.string ?? ""
        windowName = json["window_name"]?.string ?? ""
        dueOn = json["due_on"]?.string
        baseline = json["baseline"]?.number
        target = json["target"]?.number
        unit = json["unit"]?.string ?? ""
        expected = json["expected"]?.number
        actual = json["actual"]?.number
        actualOn = json["actual_on"]?.string
        status = json["status"]?.string ?? "Not started"
        let f = json["fields"]
        fields = Fields(implementation: f?["implementation"]?.string ?? "", evidence: f?["evidence"]?.string ?? "",
                        obstacles: f?["obstacles"]?.string ?? "", corrective: f?["corrective"]?.string ?? "",
                        changes: f?["changes"]?.string ?? "", nextReviewOn: f?["next_review_on"]?.string ?? "")
        implementations = (json["implementations"]?.array ?? []).compactMap(\.string)
        if implementations.isEmpty { implementations = ["Not started", "Under way", "Done", "Stopped"] }
        mayWrite = json["may_write"]?.bool ?? false
        next = WhoIsNext(json: json["next"])
    }

    /// The measure as a person reads it: "93.3 %" or "93.3".
    public func show(_ value: Double?) -> String {
        guard let value else { return "Not measured yet" }
        let number = value.rounded() == value ? String(Int(value)) : String(format: "%.2f", value)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
        return unit.isEmpty ? number : "\(number) \(unit)"
    }

    /// Where the objective stands against where it should be by now, in one sentence. Nil without both numbers.
    public var onTrack: String? {
        guard let expected, let actual, let baseline, let target else { return nil }
        let rising = target >= baseline
        let ahead = rising ? actual >= expected : actual <= expected
        return ahead ? "On track: \(show(actual)) against \(show(expected)) expected by now."
                     : "Behind: \(show(actual)) against \(show(expected)) expected by now."
    }

    /// What stops filing, in the stack's own words. Nil when it can be filed.
    public static func fileProblem(_ fields: Fields) -> String? {
        if fields.implementation.isEmpty { return "Say where implementation stands before filing." }
        if fields.evidence.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 {
            return "Name the evidence the review rests on before filing."
        }
        return nil
    }

    public static func formArgs(objective: String, window: String) -> JSONValue {
        .object(["p_objective": .string(objective), "p_window": .string(window)])
    }

    public static func saveArgs(objective: String, window: String, fields: Fields, file: Bool) -> JSONValue {
        func text(_ value: String) -> JSONValue {
            let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? .null : .string(value)
        }
        return .object([
            "p_objective": .string(objective), "p_window": .string(window), "p_file": .bool(file),
            "p_fields": .object([
                "implementation": text(fields.implementation), "evidence": text(fields.evidence),
                "obstacles": text(fields.obstacles), "corrective": text(fields.corrective),
                "changes": text(fields.changes), "next_review_on": text(fields.nextReviewOn),
            ]),
        ])
    }

    public static func uploadArgs(objective: String, window: String, document: UploadedDocument?, title: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_objective": .string(objective), "p_window": .string(window)]
        if let document { args["p_doc"] = document.json }
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { args["p_title"] = .string(title) }
        return .object(args)
    }

    public static func removeArgs(_ file: ReviewFile) -> JSONValue { .object(["p_id": .string(file.id)]) }

    /// The objective and window a planning.review to-do is about: its key is "<objective>:<window>".
    public static func ids(fromKey key: String) -> (objective: String, window: String)? {
        let parts = key.split(separator: ":")
        guard parts.count == 2, UUID(uuidString: String(parts[0])) != nil, UUID(uuidString: String(parts[1])) != nil else { return nil }
        return (String(parts[0]), String(parts[1]))
    }
}

/// A federal programs requirement, as the person filing its documentation sees it (federal_requirement_card,
/// Federal Programs 0255): what it asks, the files filed against it, files of theirs they can reuse, and who is on
/// first. fp_attach_upload, fp_attach_evidence and fp_submit check again that this person may.
public struct FederalRequirement: Sendable, Equatable {
    public struct MyFile: Sendable, Equatable, Identifiable, Hashable {
        public var document: String
        public var title: String
        public var id: String { document }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var name: String
    public var asks: String
    public var citation: String?
    public var grantName: String?
    public var unitName: String?
    public var status: String
    public var flag: String?
    public var dueOn: String?
    public var responsible: String?
    public var evidence: [RecordFile]
    public var myFiles: [MyFile]
    public var mayAttach: Bool
    public var maySubmit: Bool
    public var returnNote: String?
    public var next: WhoIsNext?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        name = json["name"]?.string ?? ""
        asks = json["asks"]?.string ?? ""
        citation = json["citation"]?.string
        grantName = json["grant_name"]?.string
        unitName = json["unit_name"]?.string
        status = json["status"]?.string ?? ""
        flag = json["flag"]?.string
        dueOn = json["due_on"]?.string
        responsible = json["responsible_name"]?.string
        evidence = RecordFile.list(json["evidence"])
        let filed = Set((json["evidence"]?.array ?? []).compactMap { $0["document"]?.string })
        myFiles = (json["my_files"]?.array ?? []).compactMap { row in
            guard let document = row["document"]?.string, !filed.contains(document) else { return nil }
            return MyFile(document: document, title: row["title"]?.string ?? "A file you filed")
        }
        mayAttach = json["may_attach"]?.bool ?? false
        maySubmit = json["may_submit"]?.bool ?? false
        returnNote = json["return_note"]?.string
        next = WhoIsNext(json: json["next"])
    }

    public static func cardArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func uploadArgs(_ id: String, document: UploadedDocument?, title: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_requirement": .string(id)]
        if let document { args["p_doc"] = document.json }
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { args["p_title"] = .string(title) }
        return .object(args)
    }

    public static func reuseArgs(_ id: String, file: MyFile) -> JSONValue {
        .object(["p_requirement": .string(id), "p_document": .string(file.document), "p_title": .string(file.title)])
    }

    public static func submitArgs(_ id: String, note: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_requirement": .string(id)]
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { args["p_note"] = .string(note) }
        return .object(args)
    }
}

/// The governance to-dos a person owns: "directive:<id>" or "priority:<id>" (governance.owned).
public enum GovernanceItem {
    public static func fields(_ option: Decision.Option, reason: String) -> JSONValue {
        let status = option.choice == .approve ? "Done" : "Dropped"
        return .object(["status": .string(status), "note": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
    }
}
