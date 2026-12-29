import Foundation

/// Signature templates on the phone (Core 0843): start from a template, fill in who signs, send; send one document to a
/// group of staff; and put a signer's name or email right after sending. The server decides who may do what. A template
/// for a paper that moves money, and a sheet of names, stay on the website.
extension Signatures {
    // MARK: Templates

    public struct TemplateRole: Sendable, Equatable, Identifiable {
        public var key: String
        public var name: String
        public var isSigner: Bool
        public var step: Int
        public var verify: String
        /// The employee saved with the template, who fills this role unless someone else is chosen.
        public var person: String?
        public var personName: String?
        public var id: String { key }

        public init?(json: JSONValue) {
            guard let key = json["key"]?.text, !key.isEmpty else { return nil }
            self.key = key
            name = json["name"]?.string ?? "Signer"
            isSigner = (json["role"]?.string ?? "Signer") == "Signer"
            step = max(1, Signatures.int(json["step"]))
            verify = json["verify"]?.string ?? "Link"
            personName = Signatures.words(json["person_name"])
            person = personName == nil ? nil : Signatures.words(json["person"])
        }

        public var needsCode: Bool { verify == "Access code" }
        public var heading: String { isSigner ? "\(name), signs in step \(step)" : "\(name), gets a copy" }
    }

    public struct Template: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var title: String
        public var message: String
        public var from: String?
        public var fileName: String?
        public var pages: Int
        public var shared: Bool
        public var websiteOnly: Bool
        public var roles: [TemplateRole]

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            name = json["name"]?.string ?? "Template"
            title = json["title"]?.string ?? ""
            message = json["message"]?.string ?? ""
            from = Signatures.words(json["from"])
            fileName = Signatures.words(json["file"]?["name"])
            pages = Signatures.int(json["file"]?["pages"])
            shared = json["shared"]?.bool ?? false
            websiteOnly = json["website_only"]?.bool ?? false
            roles = (json["roles"]?.array ?? []).compactMap { TemplateRole(json: $0) }
        }

        public var signers: [TemplateRole] { roles.filter { $0.isSigner } }
        /// "Employee, Principal"
        public var signsWords: String { signers.map(\.name).joined(separator: ", ") }
        /// One access code for everyone would not be private, so such a template goes to one person at a time.
        public var canGoToMany: Bool { !websiteOnly && !signers.isEmpty && !roles.contains { $0.needsCode } }
    }

    /// One document sent to many people: how far it is.
    public struct ManySend: Sendable, Equatable, Identifiable {
        public struct Person: Sendable, Equatable, Identifiable {
            public var id: String
            public var name: String
            public var status: String
            public var envelope: String?
            public var why: String?
            public var waitingOn: String?
        }

        public var id: String
        public var title: String
        public var forWhom: String
        public var state: String
        public var people: Int
        public var signed: Int
        public var out: Int
        public var waiting: Int
        public var notSent: Int
        public var closed: Int
        public var mine: Bool
        public var stopReason: String?
        public var daily: Int
        public var list: [Person]

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            title = json["title"]?.string ?? ""
            forWhom = json["for_whom"]?.string ?? ""
            state = json["state"]?.string ?? ""
            people = Signatures.int(json["people"])
            signed = Signatures.int(json["signed"])
            out = Signatures.int(json["out"])
            waiting = Signatures.int(json["waiting"])
            notSent = Signatures.int(json["not_sent"])
            closed = Signatures.int(json["closed"])
            mine = json["mine"]?.bool ?? false
            stopReason = Signatures.words(json["stop_reason"])
            daily = Signatures.int(json["daily"])
            let rows: [JSONValue] = json["list"]?.array ?? []
            list = rows.enumerated().map { index, row in
                Person(id: "\(index)", name: row["name"]?.string ?? "", status: row["status"]?.string ?? "",
                       envelope: Signatures.words(row["envelope"]), why: Signatures.words(row["why"]), waitingOn: Signatures.words(row["waiting_on"]))
            }
        }

        public var signedWords: String { "\(signed) of \(people) signed" }

        /// Why some have not gone yet, or nil when all have.
        public var waitingWords: String? {
            guard waiting > 0 else { return nil }
            let who = waiting == 1 ? "1 person waits" : "\(waiting) people wait"
            return "\(who). The district sends up to \(daily) of these in a day. The rest go on their own."
        }
    }

    public struct TemplateListing: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayMany: Bool
        public var templates: [Template]
        public var sends: [ManySend]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = Signatures.words(json["reason"])
            mayMany = json["may_many"]?.bool ?? false
            templates = (json["templates"]?.array ?? []).compactMap { Template(json: $0) }
            sends = (json["sends"]?.array ?? []).compactMap { ManySend(json: $0) }
        }
    }

    // MARK: Filling the roles

    /// Who fills one role: a member of staff, or someone outside by name and email.
    public struct RoleAnswer: Sendable, Equatable {
        public var person: String?
        public var personName: String?
        public var name = ""
        public var email = ""
        public var code = ""

        public init(person: String? = nil, personName: String? = nil, name: String = "", email: String = "", code: String = "") {
            self.person = person
            self.personName = personName
            self.name = name
            self.email = email
            self.code = code
        }

        public init(role: TemplateRole) {
            person = role.person
            personName = role.personName
        }

        var isEmpty: Bool { person == nil && Signatures.trimmed(name).isEmpty && Signatures.trimmed(email).isEmpty }

        func json(role: String) -> JSONValue {
            var out: [String: JSONValue] = ["role": .string(role)]
            if let person {
                out["person"] = .string(person)
            } else {
                out["name"] = .string(Signatures.trimmed(name))
                out["email"] = .string(Signatures.trimmed(email))
            }
            if !Signatures.trimmed(code).isEmpty { out["access_code"] = .string(Signatures.trimmed(code)) }
            return .object(out)
        }
    }

    static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    static func looksLikeEmail(_ text: String) -> Bool {
        let parts = trimmed(text).split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        return parts[1].contains(".") && !parts[1].hasPrefix(".") && !parts[1].hasSuffix(".") && !trimmed(text).contains(" ")
    }

    /// The first thing still missing, in the words the screen shows, or nil when every role is filled.
    public static func missing(_ roles: [TemplateRole], _ answers: [String: RoleAnswer]) -> String? {
        for role in roles {
            let answer = answers[role.key] ?? RoleAnswer()
            if !role.isSigner && answer.isEmpty { continue }
            if answer.person == nil {
                if trimmed(answer.name).isEmpty { return "Name who fills the role \(role.name)." }
                if !looksLikeEmail(answer.email) { return "\(role.name) needs an email address." }
            }
            if role.needsCode && trimmed(answer.code).count < 4 { return "\(role.name) needs an access code of at least 4 characters." }
        }
        return nil
    }

    static func roleList(_ roles: [TemplateRole], _ answers: [String: RoleAnswer]) -> JSONValue {
        .array(roles.compactMap { role in
            let answer = answers[role.key] ?? RoleAnswer()
            return answer.isEmpty ? nil : answer.json(role: role.key)
        })
    }

    /// signature_from_template: sent at once. The key is made once for the screen, so a second press sends nothing more.
    public static func fromTemplateArgs(_ template: Template, title: String, message: String, answers: [String: RoleAnswer], key: String) -> JSONValue? {
        guard missing(template.roles, answers) == nil else { return nil }
        let fields: [String: JSONValue] = ["title": .string(trimmed(title)), "message": .string(message), "send": .bool(true),
                                           "key": .string(key), "people": roleList(template.roles, answers)]
        return .object(["p_template": .string(template.id), "p_fields": .object(fields)])
    }

    // MARK: One document to many people

    public struct StaffGroup: Sendable, Equatable, Hashable, Identifiable {
        public var scope: String
        public var key: String
        public var label: String
        public var kind: String
        public var id: String { "\(scope):\(key)" }
    }

    public struct Groups: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var limit: Int
        public var groups: [StaffGroup]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = Signatures.words(json["reason"])
            limit = Signatures.int(json["limit"])
            var found: [StaffGroup] = [StaffGroup(scope: "all", key: "", label: "Everyone who works here (\(Signatures.int(json["everyone"])))", kind: "Everyone")]
            for unit in json["units"]?.array ?? [] {
                guard let id = unit["id"]?.text else { continue }
                let kind: String = unit["kind"]?.string == "campus" ? "Campuses" : "Departments"
                found.append(StaffGroup(scope: "unit", key: id, label: unit["name"]?.string ?? id, kind: kind))
            }
            for title in json["titles"]?.array ?? [] {
                guard let name = title["title"]?.string else { continue }
                found.append(StaffGroup(scope: "title", key: name, label: "\(name) (\(Signatures.int(title["people"])))", kind: "Job titles"))
            }
            groups = found
        }

        public static let kinds = ["Everyone", "Campuses", "Departments", "Job titles"]
        public func of(_ kind: String) -> [StaffGroup] { groups.filter { $0.kind == kind } }
    }

    /// What the server found when it looked at the list, before anything is sent.
    public struct Look: Sendable, Equatable {
        public var people: Int
        public var today: Int
        public var words: String

        public init(json: JSONValue) {
            people = Signatures.int(json["people"])
            today = Signatures.int(json["today"])
            let none = Signatures.int(json["no_email_count"]), done = Signatures.int(json["done"])
            var lines: [String] = [people == 1 ? "1 person will get it." : "\(people) people will get it."]
            if none > 0 { lines.append(none == 1 ? "1 person has no email address and will not." : "\(none) people have no email address and will not.") }
            if done > 0 { lines.append(done == 1 ? "1 person has it already and is left out." : "\(done) people have it already and are left out.") }
            if people > today { lines.append("\(today) go today. The rest go in the days after.") }
            words = lines.joined(separator: " ")
        }
    }

    public static func manyArgs(_ template: Template, role: String, group: StaffGroup, title: String, message: String,
                                answers: [String: RoleAnswer], key: String, look: Bool) -> JSONValue? {
        let others = template.roles.filter { $0.key != role }
        guard template.canGoToMany, missing(others, answers) == nil else { return nil }
        let to: [String: JSONValue] = ["scope": .string(group.scope), "id": .string(group.key)]
        let fields: [String: JSONValue] = ["role": .string(role), "group": .object(to), "title": .string(trimmed(title)), "message": .string(message),
                                           "others": roleList(others, answers), "leave_out_done": .bool(true), "key": .string(key), "look": .bool(look)]
        return .object(["p_template": .string(template.id), "p_fields": .object(fields)])
    }

    public static func batchArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func stopArgs(_ id: String, reason: String) -> JSONValue? {
        guard trimmed(reason).count >= 3 else { return nil }
        return .object(["p_batch": .string(id), "p_reason": .string(trimmed(reason))])
    }

    // MARK: A signer put right after sending

    /// signature_fix_recipient, or nil until there is a right name and address (and a new code, where one is asked for).
    public static func fixArgs(recipient: Recipient, answer: RoleAnswer) -> JSONValue? {
        var fields: [String: JSONValue] = [:]
        if let person = answer.person {
            fields["person"] = .string(person)
        } else {
            guard !trimmed(answer.name).isEmpty, looksLikeEmail(answer.email) else { return nil }
            fields["name"] = .string(trimmed(answer.name))
            fields["email"] = .string(trimmed(answer.email))
        }
        if !trimmed(answer.code).isEmpty { fields["access_code"] = .string(trimmed(answer.code)) }
        return .object(["p_recipient": .string(recipient.id), "p_fields": .object(fields)])
    }

    public static func fixedWords(_ json: JSONValue) -> String {
        if let to = words(json["sent_to"]) { return "A new link went to \(to). The old one stopped working." }
        return "Saved. They get their link when it is their turn."
    }

    /// Only the sender, only while it is out, and never someone who has signed or declined.
    public static func canFix(_ recipient: Recipient, in envelope: Envelope) -> Bool {
        envelope.mine && envelope.status == "Sent" && recipient.status != "Signed" && recipient.status != "Declined"
    }
}
