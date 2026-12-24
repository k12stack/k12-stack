import Foundation

// A copy of a Google or Microsoft file for each student, on the phone (0688). The website has the same in app/class-copies.js, over the same
// server functions and the same service, class-copies. The phone never talks to Google or Microsoft itself: it opens their own sign-in page
// in the system's sign-in sheet, and what comes back is a handle that only this person's own sign-in to K12 Stack can use, once.

extension Classroom {
    /// A student's own copy, as the reader may know it. Nil when the work has none.
    public struct StudentCopy: Sendable, Equatable {
        public var name: String
        public var said: String
        /// Shared by a group.
        public var shared: Bool
        /// It should be closed and isn't yet, so nobody calls it closed.
        public var behind: Bool
        /// Nil for a family and a campus leader: the file is shared with the student alone, so it wouldn't open.
        public var address: URL?

        init?(json: JSONValue?) {
            guard let json, let said = LearningScreens.text(json["said"]) else { return nil }
            self.said = said
            name = LearningScreens.text(json["name"]) ?? "File"
            shared = LearningScreens.flag(json["shared"])
            behind = LearningScreens.flag(json["behind"])
            address = Classroom.driveAddress(json["url"])
        }
    }

    /// Only an https page of Google's or Microsoft's own drives opens.
    static func driveAddress(_ json: JSONValue?) -> URL? {
        guard let text = LearningScreens.text(json), let url = URL(string: text), url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return nil }
        let own = ["docs.google.com", "drive.google.com", "onedrive.live.com"].contains(host) || host.hasSuffix(".sharepoint.com") || host.hasSuffix(".office.com")
        return own ? url : nil
    }

    /// Google or Microsoft, and whether the district has it on.
    public struct CopyService: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var open: Bool
        public var why: String?
        /// Exactly what leaves K12 Stack, in the server's words.
        public var sends: String
        public var signedIn: Bool

        public var isMicrosoft: Bool { id == "microsoft_files" }
        public var staysWords: String {
            "The copies are kept in your own \(name) drive, in one folder. K12 Stack keeps only where each one is. They stay in your district's \(name) when the class ends."
        }
    }

    public struct CopyStudent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var access: String
        public var want: String
        public var why: String?

        /// What they can do with it right now, as Google or Microsoft last answered.
        public var accessWords: String {
            switch access {
            case "edit": return want == "edit" ? "Can work in it" : "Can still change it"
            case "view": return "Can read it"
            default: return want == "none" ? "Not shared yet" : "Waiting to be shared"
            }
        }
    }

    /// One copy: a student's, or a group's.
    public struct CopyItem: Sendable, Equatable, Identifiable, Hashable {
        public var id: Int { number }
        public var number: Int
        public var group: String?
        public var made: Bool
        public var address: URL?
        public var why: String?
        public var stuck: Bool
        public var students: [CopyStudent]

        public var title: String { group ?? students.first?.name ?? "" }
        /// A line for each thing to know about it, in order, each to be put in the reader's language by itself.
        public var lines: [String] {
            var out = ["Copy \(number)"]
            if let why { out.append(why) } else if !made { out.append("Not made yet") }
            guard made else { return out }
            for s in students {
                out.append(group == nil ? s.accessWords : "\(s.name) · \(s.accessWords)")
                if let why = s.why { out.append(why) }
            }
            return out
        }
        public var isBad: Bool { why != nil || students.contains { $0.why != nil } }
    }

    /// The copies one piece of work has.
    public struct CopySet: Sendable, Equatable {
        public var service: String
        public var source: String
        public var mine: Bool
        public var owner: String
        public var folder: URL?
        public var paused: Bool
        public var why: String?
        public var signIn: Bool
        public var total: Int
        public var made: Int
        public var left: Int
        public var items: [CopyItem]

        public var serviceName: String { service == "microsoft_files" ? "Microsoft" : "Google" }
        public var farWords: String {
            if made < total { return "\(made) of \(total) made" }
            return left == 0 ? "All \(total) made and shared" : "All \(total) made. \(LearningScreens.count(left, "change", "changes")) to who can open them still to do."
        }
        public var whereWords: String { (mine ? "The copies are in your own drive." : "The copies are in \(owner)'s own drive.") + " They stay there if you stop using them here." }
        public var isStuck: Bool { items.contains { $0.stuck || $0.isBad } }
    }

    /// Everything about the copies of one assignment (class_copies_state).
    public struct CopySheet: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        /// Why this kind of work has no copies, or nil.
        public var notHere: String?
        public var posted: Bool
        public var services: [CopyService]
        public var copies: CopySet?
        /// How many things the service just did, when this answer came from it.
        public var done: Int

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? true
            reason = LearningScreens.text(json["reason"])
            notHere = LearningScreens.text(json["not_here"])
            posted = LearningScreens.flag(json["posted"])
            done = LearningScreens.int(json["done"])
            services = Classroom.many(json["services"]).compactMap { s -> CopyService? in
                guard let id = LearningScreens.text(s["provider"]) else { return nil }
                return CopyService(id: id, name: LearningScreens.text(s["name"]) ?? "Google", open: LearningScreens.flag(s["open"]), why: LearningScreens.text(s["why"]),
                                   sends: LearningScreens.text(s["sends"]) ?? "", signedIn: LearningScreens.flag(s["signed_in"]))
            }
            guard let c = json["copies"], c.object != nil else { return }
            let items = Classroom.many(c["items"]).map { i -> CopyItem in
                let students = Classroom.many(i["students"]).compactMap { s -> CopyStudent? in
                    guard let id = LearningScreens.id(s["id"]) else { return nil }
                    return CopyStudent(id: id, name: LearningScreens.text(s["name"]) ?? "Student", access: LearningScreens.text(s["access"]) ?? "none", want: LearningScreens.text(s["want"]) ?? "none", why: LearningScreens.text(s["why"]))
                }
                return CopyItem(number: LearningScreens.int(i["number"]), group: LearningScreens.text(i["group"]), made: i["state"]?.string == "made", address: Classroom.driveAddress(i["url"]),
                         why: LearningScreens.text(i["why"]), stuck: LearningScreens.flag(i["stuck"]), students: students)
            }
            copies = CopySet(service: LearningScreens.text(c["provider"]) ?? "google_files", source: LearningScreens.text(c["source"]) ?? "File", mine: LearningScreens.flag(c["mine"]),
                          owner: LearningScreens.text(c["owner"]) ?? "another teacher", folder: Classroom.driveAddress(c["folder_url"]), paused: LearningScreens.flag(c["paused"]), why: LearningScreens.text(c["why"]),
                          signIn: LearningScreens.flag(c["sign_in"]), total: LearningScreens.int(c["total"]), made: LearningScreens.int(c["made"]), left: LearningScreens.int(c["left"]), items: items)
        }
    }

    public static let copiesHelp = "Choose a Doc, a Sheet, Slides, or a Word, Excel or PowerPoint file. Each student this work is for gets a copy of their own, and a group shares one. Only the students it is for and you can open it."
    public static let copiesGoOn = "You can close this. It goes on by itself, a few every five minutes."
    public static let copiesPaused = "Making copies is paused. Copies that are there still open and close with the work."
    public static let copiesStop = "Students can no longer open their copies. The files stay in the drive they are in. You can choose another file afterwards."

    /// Go on ("go", which also tries again), "pause", or stop using them ("remove").
    public static func copiesStep(_ assignment: String, _ what: String) -> Step {
        Step(.class_copies_set, .object(["p_assignment": .string(assignment), "p_do": .string(what)]))
    }

    public static func disconnectStep(_ service: String) -> Step { Step(.disconnect_provider, .object(["p_provider": .string(service)])) }

    /// What the service is asked with. `more` holds the service, a file, or words to look for.
    public static func copiesBody(_ assignment: String, _ more: [String: String] = [:]) -> JSONValue {
        var body: [String: JSONValue] = ["assignment": .string(assignment)]
        for (key, value) in more { body[key] = .string(value) }
        return .object(body)
    }

    /// The sign-in page to open: Google's or Microsoft's own, and nothing else.
    public static func copiesSignIn(_ reply: JSONValue) -> URL? {
        guard let text = reply["url"]?.string, let url = URL(string: text), url.scheme?.lowercased() == "https",
              ["accounts.google.com", "login.microsoftonline.com"].contains(url.host?.lowercased() ?? "") else { return nil }
        return url
    }

    /// What the sign-in sheet came back with.
    public enum CopyReturn: Sendable, Equatable {
        case handle(String)
        case said(String)
    }

    public static func copiesReturn(_ callback: URL) -> CopyReturn {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let ours = callback.scheme?.lowercased() == ServerRequests.callbackScheme && callback.host?.lowercased() == "copies"
        if ours, let handle = items.first(where: { $0.name == "handle" })?.value, !handle.isEmpty { return .handle(handle) }
        switch ours ? items.first(where: { $0.name == "result" })?.value : nil {
        case "closed": return .said("You closed the sign-in, so nothing was changed.")
        case "nofile": return .said("No file was chosen, so nothing was changed.")
        default: return .said("The sign-in didn't finish. Try again.")
        }
    }

    /// A Word, Excel or PowerPoint file of the teacher's own, by name.
    public struct DriveFile: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var at: String?

        public var atWords: String { at == nil ? "" : "Changed \(HRScreens.moment(at))" }
    }

    public static func driveFiles(_ reply: JSONValue) -> [DriveFile] {
        many(reply["files"]).compactMap { f -> DriveFile? in
            guard let id = LearningScreens.text(f["id"]) else { return nil }
            return DriveFile(id: id, name: LearningScreens.text(f["name"]) ?? "File", at: LearningScreens.text(f["at"]))
        }
    }
}
