import Foundation

// Help for every employee (0358, 0359), as the website's app/staff-help.js shows it: the tickets a person sent to IT, how-to
// guides, the staff directory, and the links to the district's other systems. Each struct reads one server function's answer,
// which holds only what this person may see; every change goes through the website's own function, which checks again who may.

public enum StaffHelp {
    static func whole(_ json: JSONValue?) -> Int { CampusScreens.int(json) }

    /// "1 person", "12 people".
    public static func people(_ n: Int) -> String { n == 1 ? "1 person" : "\(n) people" }

    // MARK: My tickets (my_it_tickets)

    public struct Reply: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var who: String
        public var mine: Bool
        public var body: String
        public var at: Date?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            who = CampusScreens.plain(json["who"]?.string)
            mine = json["mine"]?.bool ?? false
            body = json["body"]?.string ?? ""
            at = WorkOrder.date(json["at"])
        }

        public static func list(_ json: JSONValue?) -> [Reply] { (json?.array ?? []).compactMap { Reply(json: $0) } }
    }

    /// One ticket as the person who sent it sees it: where it stands, and none of IT's notes or costs.
    public struct SentTicket: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var detail: String
        public var category: String
        public var status: String
        public var place: String
        public var next: String
        public var resolution: String
        public var sent: Date?
        public var replies: [Reply]
        public var isOpen: Bool
        public var waitingOnMe: Bool
        public var mayReply: Bool
        public var mayClose: Bool
        public var mayReopen: Bool

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            title = json["title"]?.string ?? id
            detail = json["detail"]?.string ?? ""
            category = json["category"]?.string ?? ""
            status = json["status"]?.string ?? ""
            place = json["place"]?.string ?? ""
            next = CampusScreens.plain(json["next"]?.string)
            resolution = json["resolution"]?.string ?? ""
            sent = WorkOrder.date(json["created_at"])
            replies = Reply.list(json["replies"])
            isOpen = json["open"]?.bool ?? false
            waitingOnMe = json["waiting_on_me"]?.bool ?? false
            mayReply = json["may_reply"]?.bool ?? false
            mayClose = json["may_close"]?.bool ?? false
            mayReopen = json["may_reopen"]?.bool ?? false
        }
    }

    public struct SentTickets: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var tickets: [SentTicket]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            tickets = (json["sent"]?.array ?? []).compactMap { SentTicket(json: $0) }
        }

        public var open: [SentTicket] { tickets.filter(\.isOpen) }
        public var done: [SentTicket] { tickets.filter { !$0.isOpen } }
        public var waitingOnMe: [SentTicket] { tickets.filter(\.waitingOnMe) }
    }

    /// What a reply does besides being read: nothing, open a fixed ticket again, or (from IT) wait for the answer.
    public enum After: String, Sendable { case reopen = "Reopen", wait = "Wait" }

    /// Nil when nothing is written yet.
    public static func replyArgs(_ id: String, body: String, then: After? = nil) -> JSONValue? {
        guard let words = CampusScreens.filled(body) else { return nil }
        return .object(["p_id": .string(id), "p_body": .string(words), "p_then": then.map { JSONValue.string($0.rawValue) } ?? JSONValue.null])
    }

    public static func closeArgs(_ id: String, note: String) -> JSONValue {
        .object(["p_id": .string(id), "p_note": CampusScreens.text(note)])
    }

    // MARK: How-to guides (find_guides, read_guide, guides_for_request, guide_desk)

    public struct Unit: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var kind: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? id
            kind = json["kind"]?.string ?? ""
        }

        static func list(_ json: JSONValue?) -> [Unit] { (json?.array ?? []).compactMap { Unit(json: $0) } }
    }

    public struct Guide: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var version: String
        public var title: String
        public var department: String
        public var departmentName: String
        public var summary: String
        public var body: String
        public var keywords: String
        public var link: URL?
        public var status: String
        public var updated: Date?
        public var helped: Int
        public var notHelped: Int
        public var savedTickets: Int
        public var by: String
        public var reason: String?
        public var mayEdit: Bool
        public var mayDecide: Bool

        init?(json: JSONValue?) {
            guard let json, let id = json["id"]?.text, !id.isEmpty, let title = CampusScreens.filled(json["title"]?.string) else { return nil }
            self.id = id
            self.title = title
            version = json["version"]?.text ?? ""
            department = json["department"]?.string ?? ""
            departmentName = json["department_name"]?.string ?? ""
            summary = json["summary"]?.string ?? ""
            body = json["body"]?.string ?? ""
            keywords = json["keywords"]?.string ?? ""
            link = StaffHelp.webAddress(json["link"]?.string)
            status = json["status"]?.string ?? ""
            updated = WorkOrder.date(json["updated"])
            helped = StaffHelp.whole(json["helped"])
            notHelped = StaffHelp.whole(json["not_helped"])
            savedTickets = StaffHelp.whole(json["saved_tickets"])
            by = CampusScreens.plain(json["by"]?.string)
            reason = CampusScreens.filled(json["reason"]?.string)
            mayEdit = json["may_edit"]?.bool ?? false
            mayDecide = json["may_decide"]?.bool ?? false
        }

        static func list(_ json: JSONValue?) -> [Guide] { (json?.array ?? []).compactMap { Guide(json: $0) } }

        /// "Information Technology. Helped 12 people."
        public var footWords: String {
            [departmentName, helped > 0 ? "Helped \(StaffHelp.people(helped))" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// The steps, a line at a time, without blank lines.
        public var lines: [String] {
            body.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
    }

    public struct GuideResults: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var guides: [Guide]
        public var count: Int
        public var departments: [Unit]
        public var mayWrite: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            guides = Guide.list(json["guides"])
            count = StaffHelp.whole(json["count"])
            departments = Unit.list(json["departments"])
            mayWrite = json["may_write"]?.bool ?? false
        }
    }

    /// The guides offered while a request is being written (guides_for_request answers a plain list).
    public static func offered(_ json: JSONValue) -> [Guide] { Guide.list(json) }

    public struct GuidePage: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var guide: Guide?
        /// A version on its way, which only the department sees.
        public var next: Guide?
        public var myMark: Bool?
        public var mayEdit: Bool
        public var mayRetire: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            guide = Guide(json: json)
            next = Guide(json: json["next"])
            myMark = json["my_mark"]?.bool
            mayEdit = json["may_edit"]?.bool ?? false
            mayRetire = json["may_retire"]?.bool ?? false
        }
    }

    public struct GuideDesk: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var departments: [Unit]
        public var coming: [Guide]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            departments = Unit.list(json["departments"])
            coming = Guide.list(json["coming"])
        }

        public var toDecide: [Guide] { coming.filter(\.mayDecide) }
    }

    /// A guide being written. The server has the last word on each of these.
    public struct GuideDraft: Sendable, Equatable {
        public var id: String?
        public var department = ""
        public var title = ""
        public var body = ""
        public var keywords = ""
        public var link = ""

        public init() {}

        public init(_ guide: Guide) {
            id = guide.id
            department = guide.department
            title = guide.title
            body = guide.body
            keywords = guide.keywords
            link = guide.link?.absoluteString ?? ""
        }

        public var problems: [String] {
            var out: [String] = []
            if id == nil, department.isEmpty { out.append("Choose the department.") }
            if (CampusScreens.filled(title) ?? "").count < 3 { out.append("Give it a title, the way someone would ask for it.") }
            if (CampusScreens.filled(body) ?? "").count < 10 { out.append("Write the steps.") }
            if let link = CampusScreens.filled(link), StaffHelp.webAddress(link) == nil { out.append("The link has to start with https://.") }
            return out
        }

        public func args(send: Bool) -> JSONValue? {
            guard problems.isEmpty else { return nil }
            return .object(["p_id": id.map { JSONValue.string($0) } ?? JSONValue.null, "p_department": id == nil ? JSONValue.string(department) : JSONValue.null,
                            "p_title": CampusScreens.text(title), "p_body": CampusScreens.text(body),
                            "p_keywords": CampusScreens.text(keywords), "p_link": CampusScreens.text(link), "p_send": .bool(send)])
        }
    }

    public static func findArgs(_ words: String, department: String = "") -> JSONValue {
        .object(["p_words": CampusScreens.text(words), "p_department": CampusScreens.text(department)])
    }

    /// What is being asked for, and which stack would get it. Nil until there is enough to look for.
    public static func offerArgs(title: String, detail: String, workOrder: Bool) -> JSONValue? {
        let words = [title, detail].compactMap { CampusScreens.filled($0) }.joined(separator: " ")
        guard words.count > 3 else { return nil }
        return .object(["p_words": .string(words), "p_stack": .string(workOrder ? "work_orders" : "technology")])
    }

    public static func markArgs(_ id: String, helped: Bool, beforeTicket: Bool = false) -> JSONValue {
        .object(["p_id": .string(id), "p_helped": .bool(helped), "p_before_ticket": .bool(beforeTicket)])
    }

    public static func decideArgs(_ guides: [Guide], approve: Bool, reason: String = "") -> JSONValue {
        .object(["p_versions": .array(guides.prefix(200).map { JSONValue.string($0.version) }), "p_approve": .bool(approve), "p_reason": CampusScreens.text(reason)])
    }

    // MARK: The directory (staff_directory)

    public struct DirectoryPerson: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var places: [String]
        public var email: String?
        public var phone: String?
        public var ext: String?
        public var room: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = CampusScreens.plain(json["name"]?.string)
            title = CampusScreens.plain(json["title"]?.string)
            places = CampusScreens.strings(json["where"])
            email = CampusScreens.filled(json["email"]?.string)
            phone = CampusScreens.filled(json["phone"]?.string)
            ext = CampusScreens.filled(json["extension"]?.text)
            room = CampusScreens.filled(json["room"]?.string)
        }

        public static func list(_ json: JSONValue?) -> [DirectoryPerson] { (json?.array ?? []).compactMap { DirectoryPerson(json: $0) } }

        public var whereWords: String { (places + [room].compactMap { $0 }).joined(separator: " · ") }

        public var phoneWords: String? {
            guard let phone else { return ext.map { "ext. \($0)" } }
            return ext.map { "\(phone) ext. \($0)" } ?? phone
        }

        /// Calls the work phone, then the extension after a pause.
        public var call: URL? {
            guard let base = CampusScreens.telephone(phone) else { return nil }
            guard let ext else { return base }
            return URL(string: base.absoluteString + "," + ext) ?? base
        }

        public var mail: URL? { email.flatMap { URL(string: "mailto:\($0)") } }
    }

    public struct Directory: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var count: Int
        public var people: [DirectoryPerson]
        public var units: [Unit]
        public var mayEdit: Bool
        public var mayLeaveOut: Bool
        public var imLeftOut: Bool
        public var leftOut: [DirectoryPerson]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            count = StaffHelp.whole(json["count"])
            people = DirectoryPerson.list(json["people"])
            units = Unit.list(json["units"])
            mayEdit = json["may_edit"]?.bool ?? false
            mayLeaveOut = json["may_leave_out"]?.bool ?? false
            imLeftOut = json["im_left_out"]?.bool ?? false
            leftOut = DirectoryPerson.list(json["left_out"])
        }

        public var campuses: [Unit] { units.filter { $0.kind == "campus" } }
        public var departments: [Unit] { units.filter { $0.kind == "department" } }
    }

    public static func directoryArgs(_ words: String, unit: String = "", from: Int = 0) -> JSONValue {
        .object(["p_words": CampusScreens.text(words), "p_unit": CampusScreens.text(unit), "p_from": .number(Double(from))])
    }

    public static func contactArgs(_ person: String, phone: String, ext: String, room: String) -> JSONValue {
        .object(["p_person": .string(person), "p_phone": CampusScreens.text(phone), "p_extension": CampusScreens.text(ext), "p_room": CampusScreens.text(room)])
    }

    public static func leaveOutArgs(_ person: String, out: Bool) -> JSONValue {
        .object(["p_person": .string(person), "p_out": .bool(out)])
    }

    // MARK: Links to the district's other systems (my_links, links_kept)

    /// Only a plain https address with a host opens from the phone.
    public static func webAddress(_ text: String?) -> URL? {
        guard let text = CampusScreens.filled(text), let url = URL(string: text), url.scheme?.lowercased() == "https",
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }

    public struct SystemLink: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var address: URL
        public var about: String
        /// The demo district's systems are made up: an address ending in .example opens nothing, so nothing offers to open it.
        public var isSample: Bool { address.host?.lowercased().hasSuffix(".example") ?? false }

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, let name = CampusScreens.filled(json["name"]?.string),
                  let address = StaffHelp.webAddress(json["address"]?.string) else { return nil }
            self.id = id
            self.name = name
            self.address = address
            about = json["about"]?.string ?? ""
        }

        public static func list(_ json: JSONValue) -> [SystemLink] { (json.array ?? []).compactMap { SystemLink(json: $0) } }
    }

    /// A link as Technology keeps it, or a new one.
    public struct LinkDraft: Sendable, Equatable, Identifiable, Hashable {
        public var id: String = ""
        public var name = ""
        public var address = "https://"
        public var about = ""
        public var departments: Set<String> = []
        public var campuses: Set<String> = []
        public var jobs: Set<String> = []
        public var sort = 100
        public var active = true
        public var who = ""

        public init() {}

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? ""
            address = json["address"]?.string ?? ""
            about = json["about"]?.string ?? ""
            departments = Set(CampusScreens.strings(json["departments"]))
            campuses = Set(CampusScreens.strings(json["campuses"]))
            jobs = Set(CampusScreens.strings(json["jobs"]))
            sort = StaffHelp.whole(json["sort"])
            active = json["active"]?.bool ?? true
            who = json["who"]?.string ?? ""
        }

        public var problems: [String] {
            var out: [String] = []
            if (CampusScreens.filled(name) ?? "").count < 2 { out.append("Give the link a name.") }
            if StaffHelp.webAddress(address) == nil { out.append("Enter a full address that starts with https://.") }
            return out
        }

        public var args: JSONValue? {
            guard problems.isEmpty else { return nil }
            func list(_ set: Set<String>) -> JSONValue { .array(set.sorted().map { JSONValue.string($0) }) }
            return .object(["p_id": id.isEmpty ? JSONValue.null : JSONValue.string(id), "p_name": CampusScreens.text(name), "p_address": CampusScreens.text(address),
                            "p_about": CampusScreens.text(about), "p_departments": list(departments), "p_campuses": list(campuses), "p_jobs": list(jobs),
                            "p_sort": .number(Double(sort)), "p_active": .bool(active)])
        }
    }

    public struct LinksKept: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayEdit: Bool
        public var links: [LinkDraft]
        public var departments: [Unit]
        public var campuses: [Unit]
        public var jobs: [String]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = CampusScreens.filled(json["reason"]?.string)
            mayEdit = json["may_edit"]?.bool ?? false
            links = (json["links"]?.array ?? []).compactMap { LinkDraft(json: $0) }
            departments = Unit.list(json["departments"])
            campuses = Unit.list(json["campuses"])
            jobs = CampusScreens.strings(json["jobs"])
        }
    }
}
