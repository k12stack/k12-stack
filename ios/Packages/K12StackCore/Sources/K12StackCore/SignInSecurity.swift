import Foundation

// A second sign-in step (Core 0288, docs/design/backups-and-mfa.md): an authenticator app's six-digit code, through
// Supabase Auth's own MFA API. The server decides who must use it and refuses a session that still owes it; the
// phone only shows the screens. Everything here reads what the server and the sign-in service sent, and builds
// nothing the server does not check again.

/// What check_sign_in said about this sign-in, in the order the screens need it.
public enum SignInCheck: Equatable, Sendable {
    /// Carry on.
    case allowed
    /// Carry on, and say the person must set it up before this day.
    case soon(enrollBy: Date?, reason: String)
    /// Ask for the code. Do not sign out.
    case verify(String)
    /// Set up an authenticator app. Do not sign out.
    case enroll(String)
    /// The district's sign-in rules refuse this account here: sign out with the reason.
    case refused(String)

    public init(json: JSONValue) {
        let reason = SignInSecurity.filled(json["reason"]?.string)
        let mfa = json["mfa"]?.string
        if json["allowed"]?.bool == false {
            switch mfa {
            case "verify": self = .verify(reason ?? SignInSecurity.verifyWords)
            case "enroll": self = .enroll(reason ?? SignInSecurity.enrollWords)
            default: self = .refused(reason ?? SignInSecurity.refusedWords)
            }
            return
        }
        if mfa == "soon" {
            self = .soon(enrollBy: SignInSecurity.date(json["enroll_by"]?.string), reason: reason ?? SignInSecurity.soonWords)
            return
        }
        self = .allowed
    }

    /// Why this sign-in opens no staff work any more, when its staff access ended or is paused (0350) but the same sign-in
    /// is also a family's or an applicant's, so it stays.
    public static func staffEnded(_ json: JSONValue) -> String? { SignInSecurity.filled(json["staff_ended"]?.string) }

    /// The person still owes the second step on this session.
    public var owesSecondStep: Bool {
        switch self {
        case .verify, .enroll: return true
        default: return false
        }
    }
}

public enum SignInSecurity {
    static let verifyWords = "Enter the code from your authenticator app."
    static let enrollWords = "Your role needs a second sign-in step. Set up an authenticator app to continue."
    static let refusedWords = "This account cannot sign in here."
    static let soonWords = "Your role needs a second sign-in step. Set it up soon."

    /// The words every refusal that wants a fresh code carries (0288, 0289). The app then asks for a code and tries once more.
    public static let freshCodePhrase = "Enter a code from your authenticator app again"

    /// A server answer that refused only because the last code is too old.
    public static func wantsFreshCode(_ reply: JSONValue) -> Bool {
        guard reply["allowed"]?.bool == false, let reason = reply["reason"]?.string else { return false }
        return reason.range(of: freshCodePhrase, options: .caseInsensitive) != nil
    }

    /// The six digits a person typed or pasted, without spaces or dashes. Nil until there are exactly six.
    public static func code(_ typed: String) -> String? {
        let digits = typed.filter { $0.isASCII && $0.isNumber }
        let others = typed.filter { !($0.isASCII && $0.isNumber) && !" -\u{00A0}".contains($0) }
        guard digits.count == 6, others.isEmpty else { return nil }
        return digits
    }

    /// What the authenticator app lists the new entry as, unique for this account: the sign-in service refuses a
    /// second factor with the same name.
    public static func factorName(now: Date = Date(), calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        return String(format: "iPhone %04d-%02d-%02d %02d:%02d:%02d",
                      p.year ?? 0, p.month ?? 0, p.day ?? 0, p.hour ?? 0, p.minute ?? 0, p.second ?? 0)
    }

    /// The name the authenticator app shows above the code.
    public static let issuer = "K12 Stack"

    /// The person's own factor id, as the sign-in service gave it. Anything else is never put in an address.
    public static func isFactorID(_ id: String) -> Bool {
        UUID(uuidString: id) != nil
    }

    static func filled(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func date(_ text: String?) -> Date? {
        GameTickets.date(text)
    }

    /// "Dec 28" (with the year when it is not this year), on the phone's own calendar.
    public static func dayWords(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.month, .day, .year], from: date)
        let month = months[max(0, min(11, (p.month ?? 1) - 1))]
        let year = p.year ?? calendar.component(.year, from: now)
        return year == calendar.component(.year, from: now) ? "\(month) \(p.day ?? 1)" : "\(month) \(p.day ?? 1), \(year)"
    }

    /// "Dec 28 at 3:04 PM".
    public static func whenWords(_ date: Date?, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let date else { return "" }
        return "\(dayWords(date, now: now, calendar: calendar)) at \(GameTickets.timeWords(date, calendar))"
    }

    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
}

// MARK: Factors (the sign-in service's own records)

/// One of the person's authenticator apps, from the sign-in service's user record ("factors").
public struct MFAFactor: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var type: String
    public var status: String
    public var createdAt: Date?

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string, SignInSecurity.isFactorID(id) else { return nil }
        self.id = id
        name = SignInSecurity.filled(json["friendly_name"]?.string) ?? ""
        type = json["factor_type"]?.string ?? ""
        status = json["status"]?.string ?? ""
        createdAt = SignInSecurity.date(json["created_at"]?.string)
    }

    /// Only a factor whose first code checked out counts.
    public var isVerified: Bool { status == "verified" }
    public var isApp: Bool { type == "totp" }

    /// "Authenticator app" with its name when it has one.
    public var label: String {
        name.isEmpty ? "Authenticator app" : name
    }

    /// From GET /auth/v1/user.
    public static func list(fromUser json: JSONValue) -> [MFAFactor] {
        (json["factors"]?.array ?? []).compactMap { MFAFactor(json: $0) }
            .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
    }

    /// The apps that count: verified authenticator apps.
    public static func verifiedApps(_ factors: [MFAFactor]) -> [MFAFactor] {
        factors.filter { $0.isVerified && $0.isApp }
    }

    /// Apps whose set-up was never finished. They are removed before a new set-up starts.
    public static func unfinished(_ factors: [MFAFactor]) -> [MFAFactor] {
        factors.filter { !$0.isVerified && $0.isApp }
    }
}

/// A new authenticator app, before its first code: what the person adds to their app.
public struct MFAEnrollment: Sendable, Equatable, Identifiable {
    public var id: String
    /// The otpauth://totp/ link: Apple Passwords and other apps add the code from it.
    public var uri: String
    public var secret: String

    /// From POST /auth/v1/factors. Nil unless it is a TOTP factor with an otpauth link.
    public init?(json: JSONValue) {
        guard let id = json["id"]?.string, SignInSecurity.isFactorID(id),
              let uri = json["totp"]?["uri"]?.string, uri.lowercased().hasPrefix("otpauth://totp/"),
              let secret = SignInSecurity.filled(json["totp"]?["secret"]?.string)
        else { return nil }
        self.id = id
        self.uri = uri
        self.secret = secret
    }

    /// The link, for the button that hands it to the phone's own password app.
    public var link: URL? { URL(string: uri) }

    /// The secret in groups of four, easier to type by hand.
    public var spacedSecret: String {
        var out = ""
        for (index, character) in secret.enumerated() {
            if index > 0, index.isMultiple(of: 4) { out.append(" ") }
            out.append(character)
        }
        return out
    }
}

// MARK: The person's own status (mfa_status)

public struct MFAStatus: Sendable, Equatable {
    public var staff: Bool
    public var aal: String
    public var turnedOn: Bool
    public var required: Bool
    public var groups: [String]
    public var enrollBy: Date?
    public var fresh: Bool
    public var freshMinutes: Int
    public var canTurnOff: Bool
    public var lastVerifiedAt: Date?

    public init(json: JSONValue) {
        staff = json["staff"]?.bool ?? false
        aal = json["aal"]?.string ?? "aal1"
        turnedOn = json["turned_on"]?.bool ?? false
        required = json["required"]?.bool ?? false
        groups = (json["groups"]?.array ?? []).compactMap(\.string)
        enrollBy = SignInSecurity.date(json["enroll_by"]?.string)
        fresh = json["fresh"]?.bool ?? false
        freshMinutes = Int(json["fresh_minutes"]?.number ?? 15)
        canTurnOff = json["can_turn_off"]?.bool ?? false
        lastVerifiedAt = SignInSecurity.date(json["last_verified_at"]?.string)
    }

    /// One line for Settings.
    public func summary(now: Date = Date(), calendar: Calendar = .current) -> String {
        if turnedOn {
            return required ? "On. Your role needs it." : "On."
        }
        if required {
            if let enrollBy, enrollBy > now {
                return "Off. Your role needs it by \(SignInSecurity.dayWords(enrollBy, now: now, calendar: calendar))."
            }
            return "Off. Your role needs it."
        }
        return "Off."
    }
}

// MARK: The district's rule, read only on the phone (mfa_rules)

public struct MFARules: Sendable, Equatable {
    public struct Group: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var help: String
        public var locked: Bool
        public var required: Bool
    }

    public var allowed: Bool
    public var reason: String?
    public var groups: [Group]
    public var enrollBy: Date?
    public var freshMinutes: Int
    public var turnedOn: Int
    public var mustButNotOn: Int

    public init(json: JSONValue) {
        // Administrators get the rule itself; anyone else gets {allowed: false, reason}.
        allowed = json["allowed"]?.bool ?? (json["require_groups"] != nil)
        reason = SignInSecurity.filled(json["reason"]?.string)
        let required = Set((json["require_groups"]?.array ?? []).compactMap(\.string))
        groups = (json["groups"]?.array ?? []).compactMap { g in
            guard let id = g["id"]?.string else { return nil }
            return Group(id: id, label: g["label"]?.string ?? id, help: g["help"]?.string ?? "",
                         locked: g["locked"]?.bool ?? false, required: required.contains(id) || g["locked"]?.bool == true)
        }
        enrollBy = SignInSecurity.date(json["enroll_by"]?.string)
        freshMinutes = Int(json["fresh_minutes"]?.number ?? 15)
        turnedOn = Int(json["turned_on"]?.number ?? 0)
        mustButNotOn = Int(json["must_but_not_on"]?.number ?? 0)
    }

    public var requiredLabels: [String] { groups.filter(\.required).map(\.label) }
}

// MARK: A lost phone: a reset two administrators approve (mfa_resets_list, mfa_reset_request, mfa_reset_decide)

public struct MFAReset: Sendable, Equatable, Identifiable, Hashable {
    public var id: String
    public var person: String
    public var personID: String
    public var reason: String
    public var checkedHow: String
    public var requestedBy: String
    public var requestedAt: Date?
    public var status: String
    public var decidedBy: String?
    public var decidedAt: Date?
    public var doneAt: Date?
    public var mine: Bool
    public var canDecide: Bool

    public init?(json: JSONValue) {
        guard let id = json["id"]?.string, !id.isEmpty else { return nil }
        self.id = id
        person = json["person"]?.string ?? ""
        personID = json["person_id"]?.string ?? ""
        reason = json["reason"]?.string ?? ""
        checkedHow = json["checked_how"]?.string ?? ""
        requestedBy = json["requested_by"]?.string ?? ""
        requestedAt = SignInSecurity.date(json["requested_at"]?.string)
        status = json["status"]?.string ?? "requested"
        decidedBy = SignInSecurity.filled(json["decided_by"]?.string)
        decidedAt = SignInSecurity.date(json["decided_at"]?.string)
        doneAt = SignInSecurity.date(json["done_at"]?.string)
        mine = json["mine"]?.bool ?? false
        canDecide = json["can_decide"]?.bool ?? false
    }

    public var isWaiting: Bool { status == "requested" }

    /// "In person", "On a video call", "Called back on the number on file".
    public var checkedWords: String { MFAResetList.checkedWords(checkedHow) }

    /// "Waiting for a second administrator", "Approved by Ana Ruiz", ...
    public var statusWords: String {
        switch status {
        case "requested": return canDecide ? "Waiting for your decision" : "Waiting for a second administrator"
        case "approved": return decidedBy.map { "Approved by \($0). Their apps are being removed." } ?? "Approved. Their apps are being removed."
        case "done": return decidedBy.map { "Approved by \($0). Done." } ?? "Done."
        case "declined": return decidedBy.map { "Declined by \($0)" } ?? "Declined"
        case "expired": return "Expired. Ask again if it is still needed."
        default: return status.capitalized
        }
    }
}

public struct MFAResetList: Sendable, Equatable {
    /// A person a reset can be asked for, when the server lists them.
    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
    }

    public var items: [MFAReset]
    /// People the server offers for a new ask. 0288 answers a bare list, so this holds only the people of earlier
    /// resets unless the server adds "people".
    public var people: [Person]

    /// mfa_resets_list answers a list; an object with "items" (or "resets") and "people" reads too.
    public init(json: JSONValue) {
        let rows = json.array ?? json["items"]?.array ?? json["resets"]?.array ?? []
        items = rows.compactMap { MFAReset(json: $0) }
        var found: [Person] = (json["people"]?.array ?? []).compactMap { p in
            guard let id = p["id"]?.string ?? p["value"]?.string, UUID(uuidString: id) != nil,
                  let name = SignInSecurity.filled(p["name"]?.string ?? p["label"]?.string) else { return nil }
            return Person(id: id, name: name)
        }
        for reset in items where UUID(uuidString: reset.personID) != nil && !found.contains(where: { $0.id == reset.personID }) {
            found.append(Person(id: reset.personID, name: reset.person))
        }
        people = found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public var waiting: [MFAReset] { items.filter(\.isWaiting) }
    public var earlier: [MFAReset] { items.filter { !$0.isWaiting } }

    /// How the person's identity was checked: the only three the server takes.
    public static let checkedChoices: [(id: String, label: String)] = [
        ("in_person", "In person"),
        ("video_call", "On a video call"),
        ("call_back", "Called back on the number on file"),
    ]

    public static func checkedWords(_ id: String) -> String {
        checkedChoices.first { $0.id == id }?.label ?? id
    }

    /// The server asks for a sentence of at least ten characters.
    public static func reasonIsLongEnough(_ reason: String) -> Bool {
        reason.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10
    }

    public static func requestArgs(person: String, reason: String, checkedHow: String) -> JSONValue {
        .object(["p_person": .string(person),
                 "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines)),
                 "p_checked_how": .string(checkedHow)])
    }

    public static func decideArgs(reset: String, approve: Bool) -> JSONValue {
        .object(["p_reset": .string(reset), "p_approve": .bool(approve)])
    }
}

// MARK: District backups, as the phone shows them (backup_overview; Run now through district-backup)

public struct BackupOverview: Sendable, Equatable {
    public struct Run: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var status: String
        public var requestedAt: Date?
        public var requestedBy: String?
        public var finishedAt: Date?
        public var tables: Int
        public var rows: Int
        public var bytes: Int
        public var copiedAt: Date?
        public var copyError: String?
        public var error: String?
        public var downloads: Int
        public var copiesSent: Int
        public var copiesFailed: Int

        public init?(json: JSONValue) {
            guard let id = json["id"]?.string, !id.isEmpty else { return nil }
            self.id = id
            kind = json["kind"]?.string ?? "scheduled"
            status = json["status"]?.string ?? "queued"
            requestedAt = SignInSecurity.date(json["requested_at"]?.string)
            requestedBy = SignInSecurity.filled(json["requested_by"]?.string)
            finishedAt = SignInSecurity.date(json["finished_at"]?.string)
            tables = Int(json["tables"]?.number ?? 0)
            rows = Int(json["rows"]?.number ?? 0)
            bytes = Int(json["bytes"]?.number ?? 0)
            copiedAt = SignInSecurity.date(json["copied_at"]?.string)
            copyError = SignInSecurity.filled(json["copy_error"]?.string)
            error = SignInSecurity.filled(json["error"]?.string)
            downloads = Int(json["downloads"]?.number ?? 0)
            copiesSent = Int(json["copies_ok"]?.number ?? 0)
            copiesFailed = Int(json["copies_failed"]?.number ?? 0)
        }

        public var statusWords: String {
            switch status {
            case "queued": return "Waiting to start"
            case "running": return "Running"
            case "ready": return "Ready"
            case "failed": return "Failed"
            default: return status.capitalized
            }
        }

        /// "Tone" in the app's words: good, warn or bad.
        public var tone: String {
            switch status {
            case "ready": return copyError == nil ? "ok" : "warn"
            case "failed": return "bad"
            default: return ""
            }
        }

        public var kindWords: String { kind == "on_demand" ? (requestedBy.map { "Run by \($0)" } ?? "Run by hand") : "Scheduled" }

        /// "412 tables, 1,204,331 rows, 38.2 MB".
        public var sizeWords: String {
            guard status == "ready" else { return "" }
            return "\(BackupOverview.count(tables, "table")), \(BackupOverview.count(rows, "row")), \(BackupOverview.bytesWords(bytes))"
        }

        /// The places this backup was copied to (0725).
        public var copyWords: String? {
            if copiesFailed > 0 {
                let sent = copiesSent > 0 ? "Sent to \(BackupOverview.count(copiesSent, "place")), " : ""
                return sent + "\(BackupOverview.count(copiesFailed, "copy", "copies")) failed" + (copyError.map { ": \($0)" } ?? "")
            }
            if copiesSent > 0 { return "Sent to \(BackupOverview.count(copiesSent, "place"))" }
            if let copyError { return "Copy failed: \(copyError)" }
            return nil
        }
    }

    /// A place the district's copies go (0725): set up, approved and changed on the website only.
    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var label: String
        public var state: String
        public var automatic: Bool
        public var keepCount: Int
        public var lastCopyAt: Date?
        public var lastError: String?

        public init?(json: JSONValue) {
            guard let id = json["id"]?.string, !id.isEmpty else { return nil }
            self.id = id
            kind = json["kind"]?.string ?? ""
            label = SignInSecurity.filled(json["label"]?.string) ?? "Backup place"
            state = json["state"]?.string ?? "waiting"
            automatic = json["automatic"]?.bool ?? (kind != "backup_computer")
            keepCount = Int(json["keep_count"]?.number ?? 8)
            lastCopyAt = SignInSecurity.date(json["last_copy_at"]?.string)
            lastError = SignInSecurity.filled(json["last_error"]?.string)
        }

        public var kindWords: String {
            switch kind {
            case "backup_computer": return "Backup computer (USB drive or network folder)"
            case "s3": return "S3-compatible storage"
            case "google_drive": return "Google Drive"
            case "onedrive": return "OneDrive"
            default: return kind
            }
        }

        public var stateWords: String {
            switch state {
            case "needs_key": return "Needs its key, on the website"
            case "needs_sign_in": return "Needs a sign-in, on the website"
            case "needs_approval": return "Waiting for a second person"
            case "paused": return "Paused"
            case "failing": return "Last copy failed"
            case "ok": return "Working"
            default: return "Ready, no copy yet"
            }
        }

        public var tone: String {
            switch state {
            case "ok": return "ok"
            case "failing": return "bad"
            case "needs_key", "needs_sign_in", "needs_approval": return "warn"
            default: return ""
            }
        }

        /// "Automatic after each backup" or how a backup computer gets it.
        public var howWords: String { automatic ? "Automatic after each backup" : "Fetched by the backup computer when it is on" }
    }

    public var allowed: Bool
    public var reason: String?
    public var role: String
    public var canRun: Bool
    public var readyToRun: Bool
    public var schedule: String
    public var runHourUTC: Int
    public var keepCount: Int
    public var places: [Place]
    public var notIncluded: [String]
    public var keysApproved: Int
    public var keysWaiting: Int
    public var runs: [Run]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = SignInSecurity.filled(json["reason"]?.string)
        role = json["role"]?.string ?? ""
        canRun = json["can"]?["run"]?.bool ?? false
        readyToRun = json["ready_to_run"]?.bool ?? false
        let settings = json["settings"] ?? .null
        schedule = settings["schedule"]?.string ?? "weekly"
        runHourUTC = Int(settings["run_hour_utc"]?.number ?? 8)
        keepCount = Int(settings["keep_count"]?.number ?? 8)
        places = (json["destinations"]?.array ?? []).compactMap { Place(json: $0) }
        notIncluded = (json["not_included"]?.array ?? []).compactMap { SignInSecurity.filled($0.string) }
        let keys = json["keys"]?.array ?? []
        keysApproved = keys.filter { SignInSecurity.filled($0["approved_by"]?.string) != nil }.count
        keysWaiting = keys.count - keysApproved
        runs = (json["backups"]?.array ?? []).compactMap { Run(json: $0) }
    }

    /// A backup is on its way, so Run now would be refused.
    public var running: Bool { runs.contains { $0.status == "queued" || $0.status == "running" } }

    public var lastReady: Run? { runs.first { $0.status == "ready" } }

    /// "Weekly, Sundays at 2:00 AM", in the phone's own time.
    public func scheduleWords(now: Date = Date(), calendar: Calendar = .current) -> String {
        switch schedule {
        case "off": return "Off. Only Run now makes a backup."
        case "daily", "weekly":
            var utc = Calendar(identifier: .gregorian)
            utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
            var parts = utc.dateComponents([.year, .month, .day], from: now)
            parts.hour = max(0, min(23, runHourUTC))
            var at = utc.date(from: parts) ?? now
            if schedule == "weekly" {
                // The server runs it on Sunday at that hour, UTC.
                let back = (utc.component(.weekday, from: at) - 1)
                at = utc.date(byAdding: .day, value: -back, to: at) ?? at
            }
            let time = GameTickets.timeWords(at, calendar)
            if schedule == "daily" { return "Daily at \(time)" }
            let weekday = ["Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays"][
                max(0, min(6, calendar.component(.weekday, from: at) - 1))]
            return "Weekly, \(weekday) at \(time)"
        default: return schedule.capitalized
        }
    }

    /// Where the district's copies go, in one line.
    public var copyWords: String {
        let working = places.filter { $0.state == "ok" || $0.state == "waiting" }.count
        let failing = places.filter { $0.state == "failing" }.count
        if places.isEmpty { return "No places set up yet. A backup keeper downloads each copy from the website." }
        var words = "\(BackupOverview.count(working, "place")) working"
        if failing > 0 { words += ", \(failing) with a failed copy" }
        let waiting = places.count - working - failing
        if waiting > 0 { words += ", \(waiting) not ready yet" }
        return words + "."
    }

    /// "8 copies kept on the server".
    public var keepWords: String { "\(BackupOverview.count(keepCount, "copy", "copies")) kept on the server" }

    /// "2 backup keys approved", with any waiting.
    public var keyWords: String {
        let approved = BackupOverview.count(keysApproved, "backup key") + " approved"
        return keysWaiting > 0 ? "\(approved), \(keysWaiting) waiting for a second person" : approved
    }

    /// Why Run now can't be pressed, or nil when it can.
    public var runBlocked: String? {
        if !canRun { return "Running a backup is not yours." }
        if !readyToRun { return "Add a backup key on the website and have a second person approve it first." }
        if running { return "A backup is already on its way." }
        return nil
    }

    /// The one line that says what stays on the website.
    public static let websiteOnly = "Backup keys, adding or changing where copies go, approvals and downloads are on the website."

    /// The route of the district-backup service that queues and runs one now, as the person.
    public static let runNowRoute = "request"

    static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        let number = formatter.string(from: NSNumber(value: n)) ?? String(n)
        return "\(number) \(n == 1 ? one : (many ?? one + "s"))"
    }

    /// "38.2 MB", in steps of 1,000 as the Files app shows sizes.
    public static func bytesWords(_ bytes: Int) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB"]
        var value = Double(max(0, bytes))
        var unit = 0
        while value >= 1000, unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        if unit == 0 { return "\(Int(value)) bytes" }
        return String(format: value < 10 ? "%.1f" : "%.0f", value) + " " + units[unit]
    }
}
