import Foundation

// The classroom on the phone (0400, 0401, 0403): Course pages, Grade work and Rubrics, the screens the website has in
// app/pages/classroom.js. A teacher reads and changes their own classes; a campus leader reads the page and the work of
// a class at their campus, and that reading is logged. Every change goes through the function the website calls, which
// checks again who may.
//
// Kept on the website on purpose: reading a course file from Schoology or another system. The file is opened on the
// person's own computer, and it is a computer that downloads it.
//
// These screens hold student names, work and grades. Nothing here goes to Siri, Spotlight, a widget or a notification.
// This file only reads the server's answers and builds the arguments.

public enum Classroom {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    /// Said where a course file would be chosen.
    public static let courseFileOnWebsite = "Bringing in a course file from Schoology or another system is done on the website, on the computer that has the file. Copying one of your own classes works here."
    public static let marksHelp = "A line that starts with # is a heading, - is a list, **two stars** make words bold, and [words](https://address) is a link."

    static func many(_ json: JSONValue?) -> [JSONValue] { json?.array ?? [] }
    static func num(_ n: Double?) -> JSONValue {
        guard let n else { return .null }
        return .number(n)
    }
    /// The arguments of a save with who sees it added.
    static func all(_ base: [String: JSONValue], _ open: [String: JSONValue]) -> JSONValue {
        .object(base.merging(open) { kept, _ in kept })
    }

    // MARK: Files and links

    /// One file of a class: handed out by the teacher or turned in by a student. It opens from its path in the
    /// district's private bucket, where the storage rules check the person again.
    public struct ClassFile: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var ext: String
        public var path: String
        public var bytes: Double
        /// A made-up file of the demo district, kept with the website: "/app/samples/class-work-explain.jpg".
        public var sample: String?
        /// What the teacher wrote about it: what a picture shows, or what a recording says (0682).
        public var words: String?

        public init(id: String, name: String, ext: String, path: String = "", bytes: Double = 0, sample: String? = nil, words: String? = nil) {
            self.id = id
            self.name = name
            self.ext = ext
            self.path = path
            self.bytes = bytes
            self.sample = sample
            self.words = words
        }

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.init(id: id, name: LearningScreens.text(json["name"]) ?? "File", ext: LearningScreens.text(json["ext"]) ?? "",
                      path: LearningScreens.text(json["path"]) ?? "", bytes: LearningScreens.number(json["bytes"]) ?? 0,
                      sample: LearningScreens.text(json["url"]), words: LearningScreens.text(json["words"]))
        }

        public var isPicture: Bool { ["jpg", "png", "webp", "gif", "heic"].contains(ext) }
        public var isPDF: Bool { ext == "pdf" }

        public var kindWords: String {
            switch ext {
            case "pdf": return "PDF"
            case "jpg", "png", "webp", "gif", "heic": return "Photo"
            case "docx", "doc": return "Word"
            case "xlsx", "xls": return "Excel"
            case "pptx", "ppt": return "Slides"
            case "mp3", "m4a", "wav": return "Sound"
            case "mp4", "mov", "webm": return "Video"
            case "txt": return "Text"
            case "csv": return "Table"
            default: return ext
            }
        }

        /// "PDF · 2 KB".
        public var detailWords: String {
            if bytes <= 0 { return kindWords }
            let size = bytes >= 1_048_576 ? String(format: "%.1f MB", bytes / 1_048_576) : "\(max(1, Int((bytes / 1024).rounded()))) KB"
            return [kindWords, size].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// Where a demo file is on the district's own website. Nil for a real file, and for anything but a sample.
        public func sampleURL(web: URL?) -> URL? {
            guard let sample, let web, sample.range(of: #"^/app/samples/[a-z0-9-]+\.[a-z0-9]{2,5}$"#, options: .regularExpression) != nil,
                  var parts = URLComponents(url: web, resolvingAgainstBaseURL: false) else { return nil }
            parts.path = sample
            parts.query = nil
            parts.fragment = nil
            return parts.url
        }

        /// Everything the server said about it, for a question that carries its pictures.
        public var whole: JSONValue {
            var out: [String: JSONValue] = ["id": .string(id), "name": .string(name), "ext": .string(ext), "path": .string(path), "bytes": .number(bytes)]
            if let sample { out["url"] = .string(sample) }
            return .object(out)
        }

        /// How a file is named in a save: the server already knows the rest.
        public var asked: JSONValue { .object(["id": .string(id)]) }
    }

    public struct ClassLink: Sendable, Equatable, Hashable {
        public var url: String
        public var label: String

        /// Everything the server said about it. A link picked from Drive or Microsoft carries marks that a save must send back.
        public var whole: [String: JSONValue]

        public init(url: String, label: String, whole: [String: JSONValue] = [:]) {
            self.url = url
            self.label = label
            self.whole = whole
        }

        init?(json: JSONValue) {
            guard let url = LearningScreens.text(json["url"]) else { return nil }
            self.init(url: url, label: LearningScreens.text(json["label"]) ?? url, whole: json.object ?? [:])
        }

        /// Only an https address opens.
        public var address: URL? {
            guard let u = URL(string: url), u.scheme?.lowercased() == "https" else { return nil }
            return u
        }

        /// Its teacher saw the video's captions (0695).
        public var hasCaptions: Bool { LearningScreens.flag(whole["captions"]) }
        /// The service a video plays from, when the district has switched that on, so it can play over the app.
        public var playsFrom: String? { LearningScreens.text(whole["play"]) == nil ? nil : LearningScreens.text(whole["from"]) }

        public var asked: JSONValue { .object(whole.merging(["url": .string(url), "label": .string(label)]) { _, new in new }) }
    }

    public static func files(_ json: JSONValue?) -> [ClassFile] { many(json).compactMap { ClassFile(json: $0) } }
    static func links(_ json: JSONValue?) -> [ClassLink] { many(json).compactMap { ClassLink(json: $0) } }

    /// A link the person typed, or nil when it isn't one: https and no spaces, as the website asks.
    public static func link(_ address: String?, _ words: String?) -> ClassLink? {
        guard let a = address?.trimmingCharacters(in: .whitespacesAndNewlines),
              a.range(of: #"^https://[A-Za-z0-9.-]+\.[A-Za-z0-9-]+(:[0-9]+)?([/?#]\S*)?$"#, options: .regularExpression) != nil else { return nil }
        let w = words?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return ClassLink(url: a, label: w.isEmpty ? String(a.dropFirst(8).prefix(60)) : w)
    }

    /// What a new file of a class is asked about: its name, hash and size. The server answers the place.
    public static func placeArgs(name: String, sha256: String, bytes: Int, classID: String) -> JSONValue {
        .object(["p_name": .string(name), "p_sha256": .string(sha256), "p_bytes": .number(Double(bytes)), "p_assignment": .null, "p_class": .string(classID)])
    }

    // MARK: Words for work

    /// The website's words for a piece of work's state on Grade work.
    public static func stateWords(_ state: String) -> String {
        switch state {
        case "graded": return "Graded"
        case "excused": return "Excused"
        case "missing": return "Missing"
        case "submitted": return "Turned in"
        case "submitted_late": return "Turned in late"
        case "returned": return "Sent back"
        case "not_graded": return "Not graded yet"
        case "draft": return "Started"
        case "not_started": return "Not started"
        case "not_open": return "Not open yet"
        default: return state
        }
    }

    public static func stateTone(_ state: String) -> String {
        switch state {
        case "missing": return "bad"
        case "submitted", "submitted_late", "not_graded": return "warn"
        case "graded": return "ok"
        default: return ""
        }
    }

    public static func waits(_ state: String) -> Bool { ["submitted", "submitted_late", "not_graded"].contains(state) }

    public static func dueWords(_ iso: String?) -> String { iso.map { "Due \(HRScreens.moment($0))" } ?? "No due date" }

    // MARK: - Course pages

    public struct WorkRef: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var title: String
        public var isQuiz: Bool
        public var dueAt: String?
        public var points: Double?
        public var isDraft: Bool
        /// Only for the students the teacher chose. A student is never told.
        public var onlySome: Bool

        init?(json: JSONValue?, title: String? = nil) {
            guard let json, let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            self.title = title ?? LearningScreens.text(json["title"]) ?? "Work"
            isQuiz = json["kind"]?.string == "quiz"
            dueAt = LearningScreens.text(json["due_at"])
            points = LearningScreens.number(json["points"])
            isDraft = json["status"]?.string == "draft"
            onlySome = LearningScreens.flag(json["only_some"])
        }

        /// "Quiz · Due Dec 26, 2026, 4:00 PM · 17 points".
        public var detailWords: String {
            var parts = [isQuiz ? "Quiz" : "Work", Classroom.dueWords(dueAt)]
            if let points { parts.append("\(LearningScreens.figure(points)) points") }
            if onlySome { parts.append("Some students") }
            return parts.joined(separator: " · ")
        }
    }

    public struct Item: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var title: String
        public var body: String?
        public var unit: String?
        public var open: Bool
        public var published: Bool
        public var publishAt: String?
        public var files: [ClassFile]
        public var links: [ClassLink]
        public var work: WorkRef?
        public var materialID: String?
        public var materialSummary: String?
        /// The step it waits for, for its teacher.
        public var after: After?
        /// What it opens outside K12 Stack (0694).
        public var doors: [Outside.Door]

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            kind = LearningScreens.text(json["kind"]) ?? "page"
            title = LearningScreens.text(json["title"]) ?? "Untitled"
            body = LearningScreens.text(json["body"])
            unit = LearningScreens.id(json["unit"])
            open = LearningScreens.flag(json["open"])
            published = LearningScreens.flag(json["published"])
            publishAt = LearningScreens.text(json["publish_at"])
            work = WorkRef(json: json["work"], title: title)
            let m = json["material"]
            materialID = LearningScreens.id(m?["id"])
            materialSummary = LearningScreens.text(m?["summary"])
            files = Classroom.files(json["files"])
            links = Classroom.links(json["links"]) + Classroom.links(m?["links"])
            after = After(json: json["after"])
            doors = Outside.doors(json["doors"])
        }

        /// What students see of it now.
        public var isOpen: Bool { work.map { !$0.isDraft } ?? open }

        /// "Draft", "Hidden", "Opens Jan 5, 2027", or nil when students see it.
        public var hiddenWords: String? {
            guard !isOpen else { return nil }
            if let publishAt, Classroom.later(publishAt) { return "Opens \(HRScreens.moment(publishAt))" }
            return work == nil ? "Hidden" : "Draft"
        }

        /// The quieter line under its title.
        public var detailWords: String {
            if let work { return work.detailWords }
            if kind == "material" { return materialSummary ?? "From the library" }
            return RichText.plain(body, most: 90)
        }
    }

    public struct Unit: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var summary: String?
        public var open: Bool
        public var published: Bool
        public var publishAt: String?
        public var items: [Item]
        public var after: After?

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            title = LearningScreens.text(json["title"]) ?? "Unit"
            summary = LearningScreens.text(json["summary"])
            open = LearningScreens.flag(json["open"])
            published = LearningScreens.flag(json["published"])
            publishAt = LearningScreens.text(json["publish_at"])
            items = Classroom.many(json["items"]).compactMap { Item(json: $0) }
            after = After(json: json["after"])
        }

        public var drafts: [Item] { items.filter { $0.work?.isDraft == true } }
        public var hiddenWords: String? {
            open ? nil : (publishAt.flatMap { Classroom.later($0) ? "Opens \(HRScreens.moment($0))" : nil } ?? "Hidden from students")
        }
        /// Something in it, or the unit itself, is not on students' screens yet.
        public var canPost: Bool { !open || items.contains { !$0.isOpen } }
    }

    public struct Update: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var by: String
        public var at: String?
        public var body: String?
        public var pinned: Bool
        public var files: [ClassFile]
        public var links: [ClassLink]

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            by = LearningScreens.plain(LearningScreens.text(json["by"]))
            at = LearningScreens.text(json["at"])
            body = LearningScreens.text(json["body"])
            pinned = LearningScreens.flag(json["pinned"])
            files = Classroom.files(json["files"])
            links = Classroom.links(json["links"])
        }

        /// "Pinned · Demo Teacher · Dec 23, 2026, 8:15 AM".
        public var byWords: String { [pinned ? "Pinned" : "", by, HRScreens.moment(at)].filter { !$0.isEmpty }.joined(separator: " · ") }
    }

    public struct Page: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isTeacher: Bool
        public var classID: String
        public var name: String
        public var intro: String?
        public var campus: String
        public var course: String
        public var teacher: String
        public var shareCopy: Bool
        public var familyPage: Bool
        public var top: [Item]
        public var units: [Unit]
        public var updates: [Update]
        public var otherWork: [WorkRef]
        /// A master course the curriculum office builds, that classes follow (0681).
        public var isMaster: Bool
        /// Its live classes and the outside tools on the class itself (0694, 0695).
        public var doors: [Outside.Door]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            isTeacher = json["viewer"]?.string == "teacher"
            let c = json["class"]
            classID = LearningScreens.id(c?["id"]) ?? ""
            name = LearningScreens.plain(LearningScreens.text(c?["name"]) ?? "Class")
            intro = LearningScreens.text(c?["intro"])
            campus = LearningScreens.plain(LearningScreens.text(c?["campus"]))
            course = LearningScreens.plain(LearningScreens.text(c?["course"]))
            teacher = LearningScreens.plain(LearningScreens.text(c?["teacher"]))
            shareCopy = LearningScreens.flag(c?["share_copy"])
            familyPage = LearningScreens.flag(c?["family_page"])
            isMaster = LearningScreens.flag(c?["master"])
            doors = Outside.doors(json["doors"])
            top = Classroom.many(json["top"]).compactMap { Item(json: $0) }
            units = Classroom.many(json["units"]).compactMap { Unit(json: $0) }
            updates = Classroom.many(json["updates"]).compactMap { Update(json: $0) }
            otherWork = Classroom.many(json["other_work"]).compactMap { WorkRef(json: $0) }
        }

        public var headerWords: String {
            [campus, teacher, isTeacher ? "" : "read-only, logged"].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        public var familyWords: String {
            if isMaster {
                return "What is on this page goes to the classes that follow it when you press Send the changes in Master courses. Hidden or posted here makes no difference: it always arrives as a draft."
            }
            return familyPage ? "Families can read this page and the updates."
                : "Families see the updates. The page itself is for students until you share it in Page settings."
        }

        public func item(_ id: String) -> Item? { (top + units.flatMap(\.items)).first { $0.id == id } }

        /// The items beside this one, in order: the unit's, or the top of the page's.
        public func group(of item: Item) -> [Item] {
            guard let unit = item.unit else { return top }
            return units.first { $0.id == unit }?.items ?? []
        }
    }

    // MARK: Forms for the page

    static let whoSees: [Option] = [Option("no", "Hidden for now"), Option("yes", "Students see it now"), Option("on", "Open it on a date")]

    static func openFields(published: Bool, publishAt: String?, new: Bool) -> [Field] {
        let waits = published && later(publishAt)
        let now = waits ? "on" : (new || published ? "yes" : "no")
        return [Field("open", "Who sees it", .choice(whoSees), required: true, value: now),
                Field("on", "Opens on", .date, help: "Only for \"Open it on a date\". It opens at 6 AM.",
                      value: waits ? publishAt.flatMap { SafetyScreens.date(timestamp: $0) }.map { SafetyScreens.day($0) } : nil)]
    }

    /// A time that has not come yet.
    static func later(_ at: String?, now: Date = Date()) -> Bool {
        at.flatMap { SafetyScreens.date(timestamp: $0) }.map { $0 > now } ?? false
    }

    /// The two arguments for who sees it, or nil while a day is still needed.
    static func openArgs(_ v: [String: String], zone: TimeZone = .current) -> [String: JSONValue]? {
        let open = LearningScreens.answer(v, "open")
        guard open == "on" else { return ["p_published": .bool(open == "yes"), "p_publish_at": .null] }
        guard let day = LearningScreens.answer(v, "on"), let noon = SafetyScreens.date(day: day, in: zone) else { return nil }
        return ["p_published": .bool(true), "p_publish_at": .string(SafetyScreens.timestamp(noon.addingTimeInterval(-6 * 3600)))]
    }

    static func ids(_ files: [ClassFile]) -> JSONValue { .array(files.map(\.asked)) }

    /// The website's Page settings, through save_class_page.
    public static func settingsForm(_ p: Page) -> Form {
        Form("Page settings", fields: [
            Field("i", "Welcome words, at the top", .longText, help: marksHelp, value: p.intro),
            Field("f", "Families can read this page too", .yesNo, required: true, help: "They always see the updates.", value: p.familyPage ? "Yes" : "No"),
            Field("s", "Other teachers of this course may copy it", .yesNo, required: true,
                  help: "Copies never carry a student's name, work or grades.", value: p.shareCopy ? "Yes" : "No"),
        ], steps: { v in
            [Step(.save_class_page, .object(["p_class": .string(p.classID), "p_intro": LearningScreens.opt(v, "i"),
                                             "p_family": .bool(v["f"] == "Yes"), "p_share": .bool(v["s"] == "Yes")]))]
        })
    }

    public static func unitForm(_ classID: String, _ u: Unit? = nil) -> Form {
        Form(u == nil ? "Add a unit" : "Edit the unit",
             fields: [Field("t", "Title", required: true, value: u?.title), Field("s", "What it is about", .longText, value: u?.summary)]
                + openFields(published: u?.published ?? false, publishAt: u?.publishAt, new: u == nil),
             steps: { v in
                 guard let title = LearningScreens.answer(v, "t"), let open = openArgs(v) else { return nil }
                 return [Step(.save_unit, all(["p_class": .string(classID), "p_title": .string(title), "p_summary": LearningScreens.opt(v, "s"),
                                               "p_id": SafetyScreens.opt(u?.id)], open))]
             })
    }

    public static func postUnitForm(_ u: Unit) -> Form {
        let n = u.drafts.count
        let ask = Field("w", "Also post its \(LearningScreens.count(n, "draft assignment", "draft assignments"))", .yesNo, required: true,
                        help: u.drafts.map(\.title).joined(separator: ", "), value: "No")
        return Form("Post \(u.title)", intro: "Students see the unit and its pages now.", fields: n > 0 ? [ask] : [], submit: "Post it",
                    steps: { v in [Step(.post_unit, .object(["p_id": .string(u.id), "p_with_work": .bool(v["w"] == "Yes")]))] },
                    done: { r in
                        let left = LearningScreens.int(r["work_waiting"])
                        return left > 0 ? "Posted. \(LearningScreens.count(left, "assignment", "assignments")) still a draft." : "Posted."
                    })
    }

    public static func removeUnitForm(_ u: Unit) -> Form {
        Form("Remove \(u.title)?", intro: "Its \(LearningScreens.count(u.items.count, "item", "items")) come off the page and its pages are deleted. Assignments, work and grades stay in the gradebook.",
             submit: "Remove it", confirm: "Remove \(u.title) and the pages in it?",
             steps: LearningScreens.one(.remove_unit, ["p_id": .string(u.id)]), done: { _ in "Removed." })
    }

    public static func takeOffForm(_ i: Item) -> Form {
        let what = i.work != nil ? "The assignment, the work turned in and the grades stay in the gradebook."
            : i.kind == "material" ? "It stays in the library." : "Its words are deleted. A file it holds is kept."
        return Form("Take it off the page?", intro: what, submit: "Take it off", confirm: "Take \(i.title) off the page?",
                    steps: LearningScreens.one(.remove_class_item, ["p_id": .string(i.id)]), done: { _ in "Off the page." })
    }

    static func unitChoice(_ p: Page, _ value: String?) -> Field {
        Field("u", "Unit", .choice(p.units.map { Option($0.id, $0.title) }), help: "None puts it at the top of the page.", value: value)
    }

    public static func headingForm(_ p: Page, _ i: Item? = nil, unit: String? = nil) -> Form {
        Form(i == nil ? "Add a heading" : "Edit the heading",
             fields: [Field("t", "Heading", required: true, value: i?.title), unitChoice(p, i.map { $0.unit ?? "" } ?? unit)]
                + openFields(published: i?.published ?? false, publishAt: i?.publishAt, new: i == nil),
             steps: { v in
                 guard let title = LearningScreens.answer(v, "t"), let open = openArgs(v) else { return nil }
                 return [itemStep(p, kind: "heading", title: title, unit: LearningScreens.opt(v, "u"), open: open, id: i?.id)]
             })
    }

    /// Work or a quiz the teacher already made, put on the page.
    public static func placeWorkForm(_ p: Page, work: WorkRef? = nil, unit: String? = nil) -> Form {
        Form("Put work on the page",
             fields: [Field("w", "Work", .choice(p.otherWork.map { Option($0.id, $0.isDraft ? "\($0.title) (draft)" : $0.title) }), required: true, value: work?.id),
                      unitChoice(p, unit ?? (work == nil ? nil : p.units.first?.id))],
             submit: "Put it there",
             steps: { v in
                 guard let id = LearningScreens.answer(v, "w"), let w = p.otherWork.first(where: { $0.id == id }) else { return nil }
                 return [itemStep(p, kind: "work", title: w.title, unit: LearningScreens.opt(v, "u"), assignment: w.id, open: ["p_published": .bool(true)])]
             },
             done: { _ in "On the page." })
    }

    /// Something from the library, put on the page.
    public static func materialForm(_ p: Page, library: [Option], _ i: Item? = nil, unit: String? = nil) -> Form {
        let pick = Field("m", "From the library", .choice(library), required: true, value: i?.materialID)
        return Form(i == nil ? "Add from the library" : "Edit \(i?.title ?? "")",
                    fields: (i == nil ? [pick] : []) + [unitChoice(p, i.map { $0.unit ?? "" } ?? unit)]
                        + openFields(published: i?.published ?? false, publishAt: i?.publishAt, new: i == nil),
                    steps: { v in
                        guard let id = i?.materialID ?? LearningScreens.answer(v, "m"), let open = openArgs(v) else { return nil }
                        let title = i?.title ?? library.first { $0.value == id }?.label ?? "Material"
                        return [itemStep(p, kind: "material", title: title, unit: LearningScreens.opt(v, "u"), material: id, open: open, id: i?.id)]
                    })
    }

    static func itemStep(_ p: Page, kind: String, title: String, unit: JSONValue, body: JSONValue = .null, files: [ClassFile] = [], links: [ClassLink] = [],
                         assignment: String? = nil, material: String? = nil, open: [String: JSONValue], id: String? = nil) -> Step {
        Step(.save_class_item, all([
            "p_class": .string(p.classID), "p_kind": .string(kind), "p_title": .string(title), "p_unit": unit, "p_body": body,
            "p_files": ids(files), "p_links": .array(links.map(\.asked)), "p_assignment": SafetyScreens.opt(assignment),
            "p_material": SafetyScreens.opt(material), "p_id": SafetyScreens.opt(id),
        ], open))
    }

    /// Saving a page to read, with its files and links: the phone's page editor.
    public static func pageFields(_ p: Page, _ i: Item?, unit: String?) -> [Field] {
        [Field("t", "Title", required: true, value: i?.title), unitChoice(p, i.map { $0.unit ?? "" } ?? unit),
         Field("b", "Words", .longText, help: marksHelp, value: i?.body)]
            + openFields(published: i?.published ?? false, publishAt: i?.publishAt, new: i == nil)
    }

    public static func pageSteps(_ p: Page, _ i: Item?, _ v: [String: String], files: [ClassFile], links: [ClassLink]) -> [Step]? {
        guard let title = LearningScreens.answer(v, "t"), let open = openArgs(v) else { return nil }
        return [itemStep(p, kind: "page", title: title, unit: LearningScreens.opt(v, "u"), body: LearningScreens.opt(v, "b"), files: files, links: links, open: open, id: i?.id)]
    }

    /// An update for the class and its families, to one class or to every class the person teaches.
    public static func updateFields(teaching: Int) -> [Field] {
        var fields = [Field("b", "What to tell the class", .longText, required: true,
                            help: "Students and their families see it. It isn't a private message, and nobody can answer it here.")]
        if teaching > 1 {
            fields.append(Field("to", "Post it to", .choice([Option("one", "This class"), Option("all", "Every class I teach")]), required: true, value: "one"))
        }
        fields.append(Field("p", "Pin it to the top", .yesNo, required: true, value: "No"))
        return fields
    }

    public static func updateSteps(_ classID: String, teaching: [String], _ v: [String: String], files: [ClassFile], links: [ClassLink]) -> [Step]? {
        guard let body = LearningScreens.answer(v, "b") else { return nil }
        let to = v["to"] == "all" && !teaching.isEmpty ? teaching : [classID]
        return [Step(.post_class_update, .object(["p_classes": .array(to.map { .string($0) }), "p_body": .string(body), "p_links": .array(links.map(\.asked)),
                                                  "p_files": ids(files), "p_pinned": .bool(v["p"] == "Yes")]))]
    }

    public static func updateDone(_ r: JSONValue) -> String { "Posted to \(LearningScreens.count(LearningScreens.int(r["posted"]), "class", "classes"))." }

    public static func takeDownForm(_ u: Update) -> Form {
        Form("Take this update down?", intro: RichText.plain(u.body), submit: "Take it down", confirm: "Students and families stop seeing it.",
             steps: LearningScreens.one(.remove_class_update, ["p_id": .string(u.id)]), done: { _ in "Taken down." })
    }

    static func moved(_ ids: [String], _ id: String, by: Int) -> [String]? {
        guard let i = ids.firstIndex(of: id), ids.indices.contains(i + by) else { return nil }
        var out = ids
        out.swapAt(i, i + by)
        return out
    }

    /// The call that moves a unit up (-1) or down (1), or nil at the end of the list.
    public static func move(_ p: Page, unit: Unit, by: Int) -> Step? {
        guard let order = moved(p.units.map(\.id), unit.id, by: by) else { return nil }
        return Step(.arrange_class_page, .object(["p_class": .string(p.classID), "p_units": .array(order.map { .string($0) })]))
    }

    public static func move(_ p: Page, item: Item, by: Int) -> Step? {
        guard let order = moved(p.group(of: item).map(\.id), item.id, by: by) else { return nil }
        return Step(.arrange_class_page, .object(["p_class": .string(p.classID), "p_items": .array(order.map { id in
            .object(["id": .string(id), "unit": SafetyScreens.opt(item.unit)])
        })]))
    }

    // MARK: Copying a class

    public struct Source: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var session: String
        public var startsOn: String?
        public var tally: String
    }

    public struct Brought: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var at: String?
        public var source: String
        public var tally: String
        public var undone: Bool
        public var isCopy: Bool

        public var detailWords: String { [LearningScreens.day(at), undone ? "Undone" : tally].filter { !$0.isEmpty }.joined(separator: " · ") }
        public var canUndo: Bool { !undone && !isCopy }
    }

    /// "2 units, 5 pages, 6 assignments".
    public static func tally(_ json: JSONValue?) -> String {
        let parts = [("units", "unit", "units"), ("pages", "page", "pages"), ("work", "assignment", "assignments"), ("quizzes", "quiz", "quizzes"), ("banks", "question bank", "question banks")]
            .compactMap { key, one, several -> String? in
                let n = LearningScreens.int(json?[key])
                return n > 0 ? LearningScreens.count(n, one, several) : nil
            }
        return parts.isEmpty ? "nothing yet" : parts.joined(separator: ", ")
    }

    public struct Sources: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var sources: [Source]
        public var brought: [Brought]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            sources = Classroom.many(json["sources"]).compactMap { s in
                guard let id = LearningScreens.id(s["id"]) else { return nil }
                return Source(id: id, name: LearningScreens.plain(LearningScreens.text(s["name"]) ?? "Class"), session: LearningScreens.text(s["session"]) ?? "",
                              startsOn: LearningScreens.text(s["starts_on"]), tally: Classroom.tally(s))
            }
            brought = Classroom.many(json["imports"]).compactMap { i in
                guard let id = LearningScreens.id(i["id"]) else { return nil }
                return Brought(id: id, at: LearningScreens.text(i["at"]), source: LearningScreens.plain(LearningScreens.text(i["source"]) ?? "A course"),
                               tally: Classroom.tally(i["counts"]), undone: LearningScreens.flag(i["undone"]), isCopy: i["kind"]?.string == "copy")
            }
        }
    }

    public static func copyForm(_ s: Source, to classID: String) -> Form {
        Form("Copy \(s.name)", intro: "Units, pages, assignments, quizzes and rubrics come across as drafts. Students, work and grades never do.",
             fields: [Field("a", "First day of that class", .date, value: s.startsOn),
                      Field("b", "First day of this one", .date, help: "With both days, every due date moves by the days between them."),
                      Field("n", "Or move every due date by this many days", help: "Leave this and the day above empty to bring the work in with no due dates.")],
             submit: "Copy it",
             steps: { v in
                 var shift: JSONValue = .null
                 if let typed = LearningScreens.answer(v, "n") {
                     guard let n = Int(typed) else { return nil }
                     shift = .number(Double(n))
                 } else if let a = LearningScreens.answer(v, "a").flatMap({ SafetyScreens.date(day: $0) }), let b = LearningScreens.answer(v, "b").flatMap({ SafetyScreens.date(day: $0) }) {
                     shift = .number((b.timeIntervalSince(a) / 86400).rounded())
                 }
                 return [Step(.copy_class, .object(["p_from": .string(s.id), "p_to": .string(classID), "p_shift_days": shift]))]
             },
             done: { r in "Copied \(tally(r)). It is all still a draft." + LearningScreens.offDayWords(r) })
    }

    public static func undoForm(_ b: Brought) -> Form {
        Form("Undo this import?", intro: "What came from \(b.source) is taken out. Work that students have started, or that you have posted or changed since, stays.", submit: "Undo it",
             confirm: "Take out what came from \(b.source)?", steps: LearningScreens.one(.undo_course_import, ["p_import": .string(b.id)]),
             done: { r in
                 let kept = LearningScreens.int(r["work_kept"])
                 return kept > 0 ? "Taken out. \(LearningScreens.count(kept, "assignment", "assignments")) stayed, because you have posted or changed them, or students have started them." : "Taken out."
             })
    }

    // MARK: - Grade work

    public struct QueueItem: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var isQuiz: Bool
        public var className: String
        public var dueAt: String?
        public var waiting: Int
        public var graded: Int
        public var students: Int
        public var oldestDays: Int?
        public var overdue: Bool
        /// Done in groups that share one piece of work.
        public var groupWork: Bool

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.id = id
            groupWork = LearningScreens.flag(json["group_work"])
            title = LearningScreens.text(json["title"]) ?? "Work"
            isQuiz = json["kind"]?.string == "quiz"
            className = LearningScreens.plain(LearningScreens.text(json["class_name"]))
            dueAt = LearningScreens.text(json["due_at"])
            waiting = LearningScreens.int(json["waiting"])
            graded = LearningScreens.int(json["graded"])
            students = LearningScreens.int(json["students"])
            oldestDays = LearningScreens.number(json["oldest_days"]).map { Int($0) }
            overdue = LearningScreens.flag(json["overdue"])
        }

        /// "5 waiting, oldest 1 day · 1 of 12 graded".
        public var detailWords: String {
            var first = waiting > 0 ? "\(waiting) waiting" : "None waiting"
            if waiting > 0, let oldestDays { first += ", oldest \(LearningScreens.count(oldestDays, "day", "days"))" }
            return "\(first) · \(graded) of \(students) graded"
        }

        public var placeWords: String { [isQuiz ? "Quiz" : groupWork ? "Group work" : "", className, LearningScreens.day(dueAt)].filter { !$0.isEmpty }.joined(separator: " · ") }
        public var tone: String { waiting == 0 ? "" : overdue ? "bad" : "warn" }
    }

    public struct Queue: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var windowDays: Int
        public var work: [QueueItem]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            windowDays = LearningScreens.int(json["window_days"])
            work = Classroom.many(json["work"]).compactMap { QueueItem(json: $0) }
        }

        public var waiting: [QueueItem] { work.filter { $0.waiting > 0 } }
        public var rest: [QueueItem] { work.filter { $0.waiting == 0 } }
        public var purpose: String { "Work your students have turned in. Anything waiting more than \(windowDays) days for a grade is shown in red. It never counts against a student." }
    }

    public struct Level: Sendable, Equatable, Hashable {
        public var points: Double
        public var label: String
        public var about: String

        public init(points: Double, label: String, about: String = "") {
            self.points = points
            self.label = label
            self.about = about
        }

        init(json: JSONValue) {
            self.init(points: LearningScreens.number(json["points"]) ?? 0, label: LearningScreens.text(json["label"]) ?? "", about: LearningScreens.text(json["about"]) ?? "")
        }

        /// "4 · Got it: Every fraction is placed by counting equal parts."
        public var words: String { "\(LearningScreens.figure(points)) · \(label)\(about.isEmpty ? "" : ": \(about)")" }
    }

    /// One row of a rubric.
    public struct Criterion: Sendable, Equatable, Hashable, Identifiable {
        /// Empty for a row the teacher is writing now; the server names it.
        public var id: String
        public var title: String
        public var about: String
        public var standard: String?
        public var levels: [Level]

        public init(id: String = "", title: String = "", about: String = "", standard: String? = nil, levels: [Level] = Classroom.fourLevels) {
            self.id = id
            self.title = title
            self.about = about
            self.standard = standard
            self.levels = levels
        }

        init(json: JSONValue) {
            self.init(id: LearningScreens.text(json["id"]) ?? "", title: LearningScreens.text(json["title"]) ?? "", about: LearningScreens.text(json["about"]) ?? "",
                      standard: LearningScreens.id(json["standard"]), levels: Classroom.many(json["levels"]).map { Level(json: $0) })
        }

        public var top: Double { levels.map(\.points).max() ?? 0 }

        public var asked: JSONValue {
            var out: [String: JSONValue] = ["title": .string(title), "about": .string(about), "standard": SafetyScreens.opt(standard), "levels": .array(levels.map { l in
                .object(["points": .number(l.points), "label": .string(l.label), "about": .string(l.about)])
            })]
            if !id.isEmpty { out["id"] = .string(id) }
            return .object(out)
        }
    }

    public static let fourLevels = [Level(points: 4, label: "Masters"), Level(points: 3, label: "Meets"), Level(points: 2, label: "Approaching"), Level(points: 1, label: "Beginning")]

    public struct Teks: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var code: String
        public var statement: String
    }

    public struct Assignment: Sendable, Equatable {
        public var id: String
        public var classID: String
        public var className: String
        public var title: String
        public var instructions: String?
        public var isQuiz: Bool
        /// Done in groups that share one piece of work (0685).
        public var groupWork: Bool
        /// Students turn it in here, not on paper or in class, and it isn't a quiz: it can have copies and be checked for copying.
        public var turnedInOnline: Bool
        public var dueAt: String?
        public var points: Double?
        public var rubric: [Criterion]
        public var teks: [Teks]
        public var files: [ClassFile]
        public var links: [ClassLink]

        init(json: JSONValue?) {
            id = LearningScreens.id(json?["id"]) ?? ""
            classID = LearningScreens.id(json?["class"]) ?? ""
            className = LearningScreens.plain(LearningScreens.text(json?["class_name"]))
            title = LearningScreens.text(json?["title"]) ?? "Work"
            instructions = LearningScreens.text(json?["instructions"])
            isQuiz = json?["kind"]?.string == "quiz"
            groupWork = LearningScreens.flag(json?["group_work"])
            turnedInOnline = json?["submission_type"]?.string == "online" && json?["kind"]?.string != "quiz"
            dueAt = LearningScreens.text(json?["due_at"])
            points = LearningScreens.number(json?["points"])
            rubric = Classroom.many(json?["rubric"]).map { Criterion(json: $0) }
            teks = Classroom.many(json?["teks"]).compactMap { t in
                guard let id = LearningScreens.id(t["id"]) else { return nil }
                return Teks(id: id, code: LearningScreens.text(t["code"]) ?? "", statement: LearningScreens.text(t["statement"]) ?? "")
            }
            files = Classroom.files(json?["files"])
            links = Classroom.links(json?["links"])
        }

        public var headerWords: String {
            [className, Classroom.dueWords(dueAt), points.map { "\(LearningScreens.figure($0)) points" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct DeskStudent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var state: String
        public var score: Double?
        /// The score after lateness, which is what the average uses.
        public var counts: Double? = nil
        /// The group they share the work with, when it is group work.
        public var group: String? = nil

        public var detailWords: String { Classroom.stateWords(state) + ((counts ?? score).map { " · \(LearningScreens.figure($0))" } ?? "") }
    }

    public struct SavedComment: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var body: String
    }

    public struct Desk: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isTeacher: Bool
        public var assignment: Assignment
        public var students: [DeskStudent]
        public var saved: [SavedComment]
        public var levels: Int
        /// Grades wait for the teacher to release them.
        public var heldForRelease: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            isTeacher = json["viewer"]?.string == "teacher"
            assignment = Assignment(json: json["assignment"])
            students = Classroom.many(json["students"]).compactMap { s in
                guard let id = LearningScreens.id(s["id"]) else { return nil }
                return DeskStudent(id: id, name: LearningScreens.text(s["name"]) ?? "Student", state: LearningScreens.text(s["state"]) ?? "not_started", score: LearningScreens.number(s["score"]),
                                   counts: LearningScreens.number(s["counts"]), group: LearningScreens.text(s["group"]))
            }
            saved = Classroom.many(json["saved_comments"]).compactMap { c in
                guard let id = LearningScreens.id(c["id"]), let body = LearningScreens.text(c["body"]) else { return nil }
                return SavedComment(id: id, body: body)
            }
            let n = LearningScreens.int(json["levels"])
            levels = n > 0 ? n : 4
            heldForRelease = json["release"]?.string == "manual"
        }

        public var waiting: [DeskStudent] { students.filter { Classroom.waits($0.state) } }
        public var waitingWords: String { "\(LearningScreens.count(waiting.count, "student", "students")) waiting" }

        /// The student's group, or that they have none yet. Empty when the work isn't done in groups.
        public func groupWords(_ s: DeskStudent) -> String { assignment.groupWork ? s.group ?? "No group yet" : "" }

        /// The next student whose work waits, after this one and then from the top.
        public func next(after id: String) -> DeskStudent? {
            guard let i = students.firstIndex(where: { $0.id == id }) else { return waiting.first }
            return (students[(i + 1)...] + students[..<i]).first { Classroom.waits($0.state) }
        }

        public var releaseWords: String {
            heldForRelease ? "Students and families see grades when you release them." : "The student and family see it as soon as you save."
        }
    }

    public struct WorkComment: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var body: String
        public var by: String
        public var file: String?
        public var page: Int?
        public var x: Double?
        public var y: Double?
        /// The teacher's voice, when the comment has one, and how long it is.
        public var audio: ClassFile? = nil
        public var seconds: Int? = nil
    }

    public struct Try: Sendable, Equatable {
        public var attempt: Int
        public var submittedAt: String?
        public var late: Bool
        public var note: String?
        public var body: String?
        public var files: [ClassFile]
        public var links: [ClassLink]
        /// Set when it waited for a signal: when the phone or the browser says it was pressed (0686).
        public var saidAt: String?
        public var saidBy: String?

        init(json: JSONValue?) {
            saidAt = LearningScreens.text(json?["said_at"])
            saidBy = LearningScreens.text(json?["said_by"])
            attempt = LearningScreens.int(json?["attempt"])
            submittedAt = LearningScreens.text(json?["submitted_at"])
            late = LearningScreens.flag(json?["late"])
            note = LearningScreens.text(json?["note"])
            body = LearningScreens.text(json?["body"])
            files = Classroom.files(json?["files"])
            links = Classroom.links(json?["links"])
        }

        /// "Pressed Dec 24, 2026, 4:55 PM, as said by the phone. It waited for a signal."
        public var saidWords: String? {
            guard let saidAt else { return nil }
            return "Pressed \(HRScreens.moment(saidAt)), as said by the \(saidBy == "browser" ? "browser" : "phone"). It waited for a signal."
        }

        /// "Turned in Dec 21, 2026, 5:18 PM · late · try 2".
        public var turnedInWords: String {
            guard let submittedAt else { return "Nothing turned in yet." }
            var parts = ["Turned in \(HRScreens.moment(submittedAt))"]
            if late { parts.append("late") }
            if attempt > 1 { parts.append("try \(attempt)") }
            return parts.joined(separator: " · ")
        }
    }

    public struct StudentWork: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var isTeacher: Bool
        public var studentID: String
        public var name: String
        public var state: String
        public var work: Try
        public var returnedNote: String?
        public var earlier: [Try]
        public var comments: [WorkComment]
        public var assignment: Assignment
        public var score: Double?
        public var feedback: String?
        public var excused: Bool
        public var missing: Bool
        /// The points given in each row of the rubric, and the note beside them.
        public var marks: [String: Double]
        public var markNotes: [String: String]
        /// The mastery level shown for each TEKS.
        public var levels: [String: Int]
        /// The score after lateness, what lateness took, and whether the teacher let it go.
        public var counts: Double?
        public var latePercent: Double
        public var lateWaived: Bool
        /// One of the lowest scores, left out of the average.
        public var dropped: Bool
        /// What the district's rule would take off this work, for its teacher. Zero when it came in on time.
        public var lateOff: Double
        /// What the teacher drew on the pages.
        public var ink: [InkPage]
        /// Who shares this work, or nil when it isn't done in groups.
        public var group: WorkGroup?
        /// The student's own draft from before they joined the group.
        public var putAside: PutAside?
        /// Their own copy of a Google or Microsoft file (0688), or nil.
        public var copy: StudentCopy?

        public init(json: JSONValue) {
            group = WorkGroup(json: json["group"])
            putAside = PutAside(json: json["put_aside"])
            copy = StudentCopy(json: json["copy"])
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            isTeacher = json["viewer"]?.string == "teacher"
            studentID = LearningScreens.id(json["student"]?["id"]) ?? ""
            name = LearningScreens.text(json["student"]?["name"]) ?? "Student"
            state = LearningScreens.text(json["state"]) ?? "not_started"
            let now = Try(json: json["work"])
            work = now
            returnedNote = LearningScreens.text(json["work"]?["returned_note"])
            earlier = Classroom.many(json["history"]).map { Try(json: $0) }.filter { $0.attempt != now.attempt }
            comments = Classroom.many(json["comments"]).compactMap { c in
                guard let id = LearningScreens.id(c["id"]) else { return nil }
                return WorkComment(id: id, body: LearningScreens.text(c["body"]) ?? "", by: LearningScreens.plain(LearningScreens.text(c["by"])),
                                   file: LearningScreens.id(c["file"]), page: LearningScreens.number(c["page"]).map { Int($0) },
                                   x: LearningScreens.number(c["x"]), y: LearningScreens.number(c["y"]),
                                   audio: c["audio"].flatMap { ClassFile(json: $0) }, seconds: LearningScreens.number(c["seconds"]).map { Int($0) })
            }
            assignment = Assignment(json: json["assignment"])
            let g = json["grade"]
            score = LearningScreens.number(g?["score"])
            feedback = LearningScreens.text(g?["feedback"])
            excused = LearningScreens.flag(g?["excused"])
            missing = LearningScreens.flag(g?["missing"])
            var points: [String: Double] = [:]
            var notes: [String: String] = [:]
            for (row, mark) in g?["rubric"]?.object ?? [:] {
                if let p = LearningScreens.number(mark["points"]) { points[row] = p }
                if let n = LearningScreens.text(mark["note"]) { notes[row] = n }
            }
            marks = points
            markNotes = notes
            var shown: [String: Int] = [:]
            for (standard, level) in g?["levels"]?.object ?? [:] { shown[standard] = LearningScreens.int(level) }
            levels = shown
            counts = LearningScreens.number(g?["counts"])
            latePercent = LearningScreens.number(g?["late_percent"]) ?? 0
            lateWaived = LearningScreens.flag(g?["late_waived"])
            dropped = LearningScreens.flag(g?["dropped"])
            lateOff = LearningScreens.number(json["late_off"]) ?? 0
            ink = Classroom.many(json["marks"]).compactMap { InkPage(json: $0) }
        }

        /// The name of the group this student shares the work with, or nil when they work alone.
        public var groupName: String? { group.flatMap { $0.isShared ? $0.name : nil } }

        public func strokes(on file: String, page: Int) -> [Stroke] { ink.first { $0.file == file && $0.page == page }?.strokes ?? [] }

        /// The comments on one file, or on the whole piece when file is nil.
        public func comments(on file: String?) -> [WorkComment] { comments.filter { $0.file == file } }

        /// What the rubric alone gives, once every row has a level.
        var rubricScore: Double? {
            let rows = assignment.rubric
            guard let points = assignment.points, !rows.isEmpty, rows.allSatisfy({ marks[$0.id] != nil }) else { return nil }
            let top = rows.reduce(0) { $0 + $1.top }
            guard top > 0 else { return nil }
            return (rows.reduce(0) { $0 + (marks[$1.id] ?? 0) } / top * points * 100).rounded() / 100
        }

        /// The score the teacher typed over the rubric, or with no rubric. A save that left it out would drop it.
        public var typedScore: Double? {
            guard let score else { return nil }
            if let rubricScore, abs(rubricScore - score) < 0.005 { return nil }
            return score
        }

        /// A mastery level the teacher set by hand: one the rubric would not have given.
        public func handLevel(_ standard: String, of most: Int) -> Int? {
            guard let level = levels[standard] else { return nil }
            if let row = assignment.rubric.last(where: { $0.standard == standard && marks[$0.id] != nil }), row.top > 0,
               max(1, Int(((marks[row.id] ?? 0) / row.top * Double(most)).rounded())) == level { return nil }
            return level
        }

        public var gradeWords: String {
            guard let score else { return "Not graded" }
            let of = assignment.points.map { " of \(LearningScreens.figure($0))" } ?? ""
            let before = latePercent > 0 ? " (\(LearningScreens.figure(score)) before)" : ""
            return LearningScreens.figure(counts ?? score) + of + Classroom.offWords(latePercent) + before + (dropped ? ". Left out of the average." : "")
        }
    }

    /// Grading one student's work, as the website's desk asks it: a level in each rubric row, or a score, the TEKS
    /// levels the rubric doesn't set, feedback, or missing or excused instead.
    public static func gradeForm(_ d: Desk, _ w: StudentWork) -> Form {
        let a = w.assignment
        let marks: [Field] = a.rubric.map { c in
            Field("r_" + c.id, c.title, .choice(c.levels.map { Option(LearningScreens.figure($0.points), $0.words) }), help: c.about, value: w.marks[c.id].map { LearningScreens.figure($0) })
        }
        var fields: [Field] = gradeForFields(w) + marks
        if let points = a.points {
            fields.append(Field("sc", "Score out of \(LearningScreens.figure(points))", help: a.rubric.isEmpty ? "A number, such as 17 or 17.5." : "Leave it empty to use the rubric.",
                                value: w.typedScore.map { LearningScreens.figure($0) }))
        }
        for t in a.teks {
            let byRubric = a.rubric.contains { $0.standard == t.id }
            fields.append(Field("t_" + t.id, "\(t.code) level", .choice((1...max(d.levels, 1)).map { Option(String($0), String($0)) }),
                                help: byRubric ? "None takes it from the rubric." : t.statement, value: w.handLevel(t.id, of: d.levels).map { String($0) }))
        }
        let asksLate = a.points != nil && (w.lateOff > 0 || w.lateWaived)
        if asksLate {
            fields.append(Field("lw", w.groupName != nil ? "Take nothing off for lateness, for \(w.name) alone" : "Take nothing off for lateness", .yesNo, required: true,
                                help: w.lateOff > 0 ? "It came in late. The district's rule takes \(LearningScreens.figure(w.lateOff))% of the points off. Give the score the work earned." : "",
                                value: w.lateWaived ? "Yes" : "No"))
        }
        fields.append(Field("fb", "Feedback", .longText, value: w.feedback))
        fields.append(Field("st", "Instead of a score", .choice([Option("missing", "Mark it missing"), Option("excused", "Excuse it (not counted)")]),
                            help: "Leave it at None to use the score.", value: w.missing ? "missing" : w.excused ? "excused" : nil))
        return Form(w.name, intro: "\(a.title). \(d.releaseWords)", fields: fields, submit: "Save grade", steps: { v in
            let how = LearningScreens.answer(v, "st")
            var score: JSONValue = .null
            if how == nil, let typed = LearningScreens.answer(v, "sc") {
                guard let n = LearningScreens.amount(typed), n >= 0 else { return nil }
                score = .number(n)
            }
            var rows: [String: JSONValue] = [:]
            for c in a.rubric {
                guard let p = LearningScreens.amount(LearningScreens.answer(v, "r_" + c.id)) else { continue }
                var mark: [String: JSONValue] = ["points": .number(p)]
                if let note = w.markNotes[c.id] { mark["note"] = .string(note) }
                rows[c.id] = .object(mark)
            }
            var levels: [String: JSONValue] = [:]
            for t in a.teks {
                if let l = LearningScreens.answer(v, "t_" + t.id), let n = Int(l) { levels[t.id] = .number(Double(n)) }
            }
            let waive = v["lw"] == "Yes"
            let late = asksLate && waive != w.lateWaived ? [waiveStep(a.id, w.studentID, waive)] : []
            var args: [String: JSONValue] = [
                "p_assignment": .string(a.id), "p_student": .string(w.studentID), "p_score": score, "p_feedback": LearningScreens.opt(v, "fb"),
                "p_levels": .object(levels), "p_excused": .bool(how == "excused"), "p_missing": .bool(how == "missing"),
                "p_rubric": how == nil && !rows.isEmpty ? .object(rows) : .null,
            ]
            // The same grade for everyone in the group, or this one student's own
            let everyone = w.groupName != nil && v["for"] == "all"
            if everyone { args["p_everyone"] = .bool(v["also"] == "Yes") }
            return [Step(everyone ? .grade_group : .grade_work, .object(args))] + late
        }, done: { r in
            if r["kept"]?.bool == true { return ClassOffline.gradeKeptWords }
            guard let got = LearningScreens.number(r["counts"]) ?? LearningScreens.number(r["score"]) else { return "\(gradedWords(w, r))." }
            let of = a.points.map { " of \(LearningScreens.figure($0))" } ?? ""
            return "\(gradedWords(w, r)): \(LearningScreens.figure(got))\(of)\(offWords(LearningScreens.number(r["late_percent"])))."
        })
    }

    public static func sendBackForm(_ w: StudentWork) -> Form {
        Form("Send it back to \(w.groupName ?? w.name)", fields: [Field("n", "What to fix", .longText, required: true, help: w.groupName == nil ? "The student and family see this." : "Everyone in the group and their families see this."),
                                                   Field("d", "New due date, if you want one", .date)],
             submit: "Send it back",
             steps: { v in
                 guard let note = LearningScreens.answer(v, "n") else { return nil }
                 return [Step(.return_work, .object(["p_assignment": .string(w.assignment.id), "p_student": .string(w.studentID), "p_note": .string(note), "p_due_date": LearningScreens.opt(v, "d")]))]
             },
             done: { _ in "Sent back." })
    }

    /// A comment on the whole piece or on one of its files. Pressing a spot on a page fills in where it points.
    public static func commentForm(_ d: Desk, _ w: StudentWork, file: String? = nil, page: Int? = nil, x: Double? = nil, y: Double? = nil) -> Form {
        var fields: [Field] = []
        if x == nil, !w.work.files.isEmpty {
            fields.append(Field("f", "Where", .choice(w.work.files.map { Option($0.id, $0.name) }), help: "None is the whole piece.", value: file))
        }
        if !d.saved.isEmpty {
            fields.append(Field("s", "One you use often", .choice(d.saved.map { Option($0.body, $0.body) })))
        }
        fields.append(Field("b", "Comment", .longText, help: d.saved.isEmpty ? "" : "Add to the one you chose, or write your own."))
        fields.append(Field("k", "Keep it to use again", .yesNo, required: true, value: "No"))
        let spot = x == nil ? "" : "It points to where you pressed on the page."
        let shared = w.groupName != nil ? groupComments : ""
        return Form("Comment for \(w.groupName ?? w.name)", intro: [spot, shared].filter { !$0.isEmpty }.joined(separator: " "), fields: fields, submit: "Add it",
                    steps: { v in
                        let body = [LearningScreens.answer(v, "s"), LearningScreens.answer(v, "b")].compactMap { $0 }.joined(separator: " ")
                        guard !body.isEmpty else { return nil }
                        let on = x == nil ? LearningScreens.answer(v, "f") : file
                        return [Step(.add_work_comment, .object([
                            "p_assignment": .string(w.assignment.id), "p_student": .string(w.studentID), "p_body": .string(body), "p_file": SafetyScreens.opt(on),
                            "p_page": on == nil ? .null : .number(Double(page ?? 1)), "p_x": num(x.map { ($0 * 10000).rounded() / 10000 }),
                            "p_y": num(y.map { ($0 * 10000).rounded() / 10000 }), "p_keep": .bool(v["k"] == "Yes"),
                        ]))]
                    },
                    done: { r in r["kept"]?.bool == true ? ClassOffline.gradeKeptWords : "Added." })
    }

    public static func removeCommentForm(_ c: WorkComment) -> Form {
        Form("Remove this comment?", intro: c.body, submit: "Remove it", steps: LearningScreens.one(.remove_work_comment, ["p_id": .string(c.id)]), done: { _ in "Removed." })
    }

    public static func forgetCommentForm(_ c: SavedComment) -> Form {
        Form("Forget this comment?", intro: "\(c.body)\n\nIt comes off your list. Work that has it keeps it.", submit: "Forget it",
             steps: LearningScreens.one(.forget_saved_comment, ["p_id": .string(c.id)]), done: { _ in "Off your list." })
    }

    /// A column of scores for work on paper: one box for each student, empty to skip.
    public static func scoresForm(_ d: Desk) -> Form {
        let of = d.assignment.points.map { " of \(LearningScreens.figure($0))" } ?? ""
        return Form("Enter scores", intro: "For work on paper. Leave a student empty to skip them. Feedback and rubric marks you already gave stay.",
                    fields: d.students.map { s in Field(s.id, s.name, help: "Now: \(s.score.map { LearningScreens.figure($0) + of } ?? stateWords(s.state))") },
                    submit: "Save scores",
                    steps: { v in
                        var rows: [JSONValue] = []
                        for s in d.students {
                            guard let typed = LearningScreens.answer(v, s.id) else { continue }
                            guard let n = LearningScreens.amount(typed), n >= 0 else { return nil }
                            rows.append(.object(["student": .string(s.id), "score": .number(n)]))
                        }
                        guard !rows.isEmpty else { return nil }
                        return [Step(.enter_scores, .object(["p_assignment": .string(d.assignment.id), "p_rows": .array(rows)]))]
                    },
                    done: { r in "Saved \(LearningScreens.count(LearningScreens.int(r["saved"]), "score", "scores"))." })
    }

    public static func rubricChoiceForm(_ d: Desk, _ all: [Rubric]) -> Form {
        let has = !d.assignment.rubric.isEmpty
        var choices = has ? [Option("keep", "Keep the one it has")] : []
        choices += all.map { Option($0.id, "\($0.title) (\(LearningScreens.figure($0.points)) points)") }
        return Form("Rubric for \(d.assignment.title)", intro: "The assignment keeps its own copy, so changing the rubric later never changes a grade.",
                    fields: [Field("r", "Rubric", .choice(choices), help: "None takes the rubric off.", value: has ? "keep" : nil)],
                    steps: { v in
                        let pick = LearningScreens.answer(v, "r")
                        if pick == "keep" { return [Step(.grading_desk, .object(["p_assignment": .string(d.assignment.id)]))] }
                        return [Step(.set_assignment_rubric, .object(["p_assignment": .string(d.assignment.id), "p_rubric": SafetyScreens.opt(pick)]))]
                    })
    }

    /// The files and links handed out with an assignment, as they stand after a change on the phone.
    public static func handoutStep(_ a: Assignment, files: [ClassFile], links: [ClassLink]) -> Step {
        Step(.set_assignment_files, .object(["p_assignment": .string(a.id), "p_files": ids(files), "p_links": .array(links.map(\.asked))]))
    }

    // MARK: - Rubrics

    public struct Rubric: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var points: Double
        public var mine: Bool
        public var shared: Bool
        public var owner: String
        public var used: Int
        public var criteria: [Criterion]

        public init(id: String = "", title: String = "", points: Double = 0, mine: Bool = true, shared: Bool = false, owner: String = "", used: Int = 0, criteria: [Criterion] = [Criterion()]) {
            self.id = id
            self.title = title
            self.points = points
            self.mine = mine
            self.shared = shared
            self.owner = owner
            self.used = used
            self.criteria = criteria
        }

        init?(json: JSONValue) {
            guard let id = LearningScreens.id(json["id"]) else { return nil }
            self.init(id: id, title: LearningScreens.text(json["title"]) ?? "Rubric", points: LearningScreens.number(json["points"]) ?? 0,
                      mine: LearningScreens.flag(json["mine"]), shared: LearningScreens.flag(json["shared"]),
                      owner: LearningScreens.plain(LearningScreens.text(json["owner"])), used: LearningScreens.int(json["used"]),
                      criteria: Classroom.many(json["criteria"]).map { Criterion(json: $0) })
        }

        /// "3 rows · 10 points · Shared with every teacher in the district · on 1 assignment".
        public var detailWords: String {
            var parts = [LearningScreens.count(criteria.count, "row", "rows"), "\(LearningScreens.figure(points)) points",
                         mine ? (shared ? "Shared with every teacher in the district" : "Only you") : "Shared by \(owner)"]
            if used > 0 { parts.append("on \(LearningScreens.count(used, "assignment", "assignments"))") }
            return parts.joined(separator: " · ")
        }

        /// A new rubric that starts from this one.
        public var copy: Rubric {
            Rubric(title: "\(title) (copy)", points: points, criteria: criteria)
        }

        /// What is still needed before it can be saved, or nil.
        public var problem: String? {
            if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Give the rubric a name." }
            if criteria.isEmpty { return "Add a row." }
            if criteria.contains(where: { $0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { return "Every row needs a name." }
            if criteria.contains(where: { $0.levels.count < 2 }) { return "Every row needs at least two levels." }
            if criteria.contains(where: { $0.levels.contains { $0.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }) { return "Every level needs a name." }
            return nil
        }

        public var saveArgs: JSONValue {
            .object(["p_title": .string(title), "p_criteria": .array(criteria.map(\.asked)), "p_shared": .bool(shared), "p_id": id.isEmpty ? .null : .string(id)])
        }
    }

    public struct Rubrics: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rubrics: [Rubric]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            rubrics = Classroom.many(json["rubrics"]).compactMap { Rubric(json: $0) }
        }

        public var purpose: String { "What good work looks like, in rows. Score with a tap for each row, and the points add up by themselves." }
    }

    public static func retireRubricForm(_ r: Rubric) -> Form {
        Form("Retire \(r.title)?", intro: "It comes off the list. Work already scored with it keeps its marks.", submit: "Retire it",
             steps: LearningScreens.one(.retire_rubric, ["p_id": .string(r.id)]), done: { _ in "Off the list." })
    }
}
