import Foundation

/// Signatures on the phone (Core 0204): the website's Signatures screen and a signer's signing page. The server decides
/// everything (who may see an envelope, whose turn it is, what a signer must fill in); these helpers only read its
/// replies and build what the phone sends back. Signing is the person's own act: nothing here fills a signature in.
public enum Signatures {
    // MARK: The list

    /// The list's groups, as the website names them. On the phone each envelope sits in one group only.
    public enum Group: String, CaseIterable, Sendable, Identifiable {
        case yourTurn = "Waiting on you"
        case out = "Out for signature"
        case completed = "Completed"
        case drafts = "Drafts"
        case closed = "Closed"

        public var id: String { rawValue }
    }

    public static let closedStatuses: Set<String> = ["Declined", "Voided", "Expired"]

    public struct EnvelopeRow: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var title: String
        public var status: String
        public var myTurn: Bool
        public var mine: Bool
        public var signed: Int
        public var signers: Int
        public var waitingOn: [String]
        public var from: String?
        public var sentAt: String?
        public var sample: Bool

        public init(id: String, title: String, status: String, myTurn: Bool = false, mine: Bool = false, signed: Int = 0,
                    signers: Int = 0, waitingOn: [String] = [], from: String? = nil, sentAt: String? = nil, sample: Bool = false) {
            self.id = id
            self.title = title
            self.status = status
            self.myTurn = myTurn
            self.mine = mine
            self.signed = signed
            self.signers = signers
            self.waitingOn = waitingOn
            self.from = from
            self.sentAt = sentAt
            self.sample = sample
        }

        /// The one group the envelope is shown in.
        public var group: Group? {
            if myTurn { return .yourTurn }
            switch status {
            case "Sent": return .out
            case "Completed": return .completed
            case "Draft": return .drafts
            default: return Signatures.closedStatuses.contains(status) ? .closed : nil
            }
        }

        /// "Signed 1 of 2", or nil while no one is named to sign.
        public var signedLine: String? {
            signers > 0 ? "Signed \(signed) of \(signers)" : nil
        }

        /// "Waiting on Maya Patel, Sam Ortiz", or nil.
        public var waitingLine: String? {
            waitingOn.isEmpty ? nil : "Waiting on " + waitingOn.joined(separator: ", ")
        }
    }

    public struct Bucket: Sendable, Equatable, Identifiable {
        public var group: Group
        public var rows: [EnvelopeRow]
        public var id: String { group.rawValue }
    }

    /// signature_envelopes(): every envelope the person sent, is named on, or (a chief) any in the district.
    public struct Listing: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var oversee: Bool
        public var envelopes: [EnvelopeRow]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? (json["envelopes"]?.array != nil)
            reason = json["reason"]?.string
            oversee = json["oversee"]?.bool ?? false
            envelopes = (json["envelopes"]?.array ?? []).compactMap(Signatures.row)
        }

        /// The groups that hold an envelope, in the website's order.
        public var buckets: [Bucket] {
            Group.allCases.compactMap { group in
                let rows = envelopes.filter { $0.group == group }
                return rows.isEmpty ? nil : Bucket(group: group, rows: rows)
            }
        }

        public func count(_ group: Group) -> Int {
            envelopes.filter { $0.group == group }.count
        }
    }

    static func row(_ json: JSONValue) -> EnvelopeRow? {
        guard let id = json["id"]?.text else { return nil }
        return EnvelopeRow(id: id, title: json["title"]?.string ?? "Untitled", status: json["status"]?.string ?? "",
                           myTurn: json["my_turn"]?.bool ?? false, mine: json["mine"]?.bool ?? false,
                           signed: int(json["signed"]), signers: int(json["signers"]),
                           waitingOn: (json["waiting_on"]?.array ?? []).compactMap(\.string),
                           from: json["from"]?.string, sentAt: json["sent_at"]?.string, sample: json["sample"]?.bool ?? false)
    }

    static func int(_ json: JSONValue?) -> Int {
        if let n = json?.number { return Int(n) }
        if let s = json?.string, let n = Int(s) { return n }
        return 0
    }

    static func words(_ json: JSONValue?) -> String? {
        guard let json, !json.isBlank, let text = json.text else { return nil }
        return text
    }

    // MARK: One envelope

    public struct Recipient: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var title: String?
        public var role: String
        public var step: Int
        public var status: String
        public var when: String?
        public var declineReason: String?
        public var person: String?
        public var email: String = ""
        public var verify: String = "Link"

        public var isSigner: Bool { role == "Signer" }

        /// "Signer, step 1" or "Copy".
        public var roleWords: String {
            isSigner ? "Signer, step \(step)" : "Copy"
        }
    }

    public struct Envelope: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var title: String
        public var message: String?
        public var status: String
        public var from: String?
        public var mine: Bool
        public var myTurn: Bool
        public var closeReason: String?
        public var sentAt: String?
        public var expiresAt: String?
        public var completedAt: String?
        public var fileName: String?
        public var signed: Int
        public var signers: Int
        public var recipients: [Recipient]
        public var chainOK: Bool
        public var events: Int
        public var sample: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            id = json["id"]?.text ?? ""
            title = json["title"]?.string ?? "Signature request"
            message = Signatures.words(json["message"])
            status = json["status"]?.string ?? ""
            from = Signatures.words(json["from"])
            mine = json["mine"]?.bool ?? false
            myTurn = json["my_turn"]?.bool ?? false
            closeReason = Signatures.words(json["close_reason"])
            sentAt = Signatures.words(json["sent_at"])
            expiresAt = Signatures.words(json["expires_at"])
            completedAt = Signatures.words(json["completed_at"])
            fileName = Signatures.words(json["file"]?["name"])
            signed = Signatures.int(json["signed"])
            signers = Signatures.int(json["signers"])
            recipients = (json["recipients"]?.array ?? []).compactMap { r in
                guard let id = r["id"]?.text else { return nil }
                let when = Signatures.words(r["signed_at"]) ?? Signatures.words(r["declined_at"])
                    ?? Signatures.words(r["viewed_at"]) ?? Signatures.words(r["notified_at"])
                return Recipient(id: id, name: r["name"]?.string ?? "", title: Signatures.words(r["title"]),
                                 role: r["role"]?.string ?? "Signer", step: max(1, Signatures.int(r["step"])),
                                 status: r["status"]?.string ?? "", when: when,
                                 declineReason: Signatures.words(r["decline_reason"]), person: Signatures.words(r["person"]),
                                 email: r["email"]?.string ?? "", verify: r["verify"]?.string ?? "Link")
            }
            chainOK = json["chain_ok"]?.bool ?? false
            events = json["events"]?.array?.count ?? 0
            sample = json["sample"]?.bool ?? false
        }

        /// The website's buttons, exactly: Sign now when it is the person's turn, a reminder from the sender while it
        /// is out, and Void while it is out (the server checks who may void).
        public var canSign: Bool { myTurn }
        public var canRemind: Bool { status == "Sent" && mine }
        public var canVoid: Bool { status == "Sent" }
        /// The sender's own draft: fields are placed on the PDF, which needs a larger screen.
        public var isOwnDraft: Bool { status == "Draft" && mine }

        public var auditWords: String {
            let entries = events == 1 ? "1 entry" : "\(events) entries"
            return chainOK ? "Intact, \(entries)." : "Does not check out, \(entries)."
        }
    }

    public static let draftOnWebsite = "Finish this draft on the website: placing signature boxes on the document needs a larger screen."
    public static let voidWarning = "Voiding stops signing for good and emails everyone who was asked to sign. Signatures already given stay in the audit trail."
    public static let demoDocument = "This is a demo document, so there is no file to show."

    public static func envelopeArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func envelopeOnly(_ id: String) -> JSONValue { .object(["p_envelope": .string(id)]) }

    /// signature_void's arguments, or nil until a reason is given.
    public static func voidArgs(envelope: String, reason: String) -> JSONValue? {
        let r = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !r.isEmpty else { return nil }
        return .object(["p_envelope": .string(envelope), "p_reason": .string(r)])
    }

    /// What the server said when it refused, or nil when it took the step.
    public static func refusal(_ json: JSONValue, otherwise: String = "K12 Stack did not take that step.") -> String? {
        if json["allowed"]?.bool == false { return json["reason"]?.string ?? otherwise }
        return nil
    }

    public static func remindedWords(_ json: JSONValue) -> String {
        if let no = refusal(json, otherwise: "K12 Stack did not send the reminder.") { return no }
        let n = int(json["reminded"])
        if n == 0 { return "No one is waiting to sign, so no reminder went out." }
        return n == 1 ? "Reminded 1 signer with a fresh link." : "Reminded \(n) signers, each with a fresh link."
    }

    /// signature_sign_link: the person's own fresh signing link, or why not.
    public static func signLink(_ json: JSONValue) -> (token: String?, reason: String?) {
        if let no = refusal(json, otherwise: "This envelope isn't waiting on your signature.") { return (nil, no) }
        guard let token = json["token"]?.string, !token.isEmpty else { return (nil, "This envelope isn't waiting on your signature.") }
        return (token, nil)
    }

    // MARK: Signing

    public struct Field: Sendable, Equatable, Identifiable {
        public var id: String
        public var kind: String
        public var page: Int
        public var required: Bool
        public var mine: Bool
        public var label: String?
        public var value: String?
        public var image: String?

        public init(id: String, kind: String, page: Int = 1, required: Bool = true, mine: Bool = true,
                    label: String? = nil, value: String? = nil, image: String? = nil) {
            self.id = id
            self.kind = kind
            self.page = page
            self.required = required
            self.mine = mine
            self.label = label
            self.value = value
            self.image = image
        }

        /// The field's name as the signing page shows it.
        public var title: String {
            if let label, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return label }
            return kind == "Date signed" ? "Date" : kind
        }

        public var isMark: Bool { kind == "Signature" || kind == "Initials" }
    }

    /// public_signature_open: where the signer stands and what they may do.
    public struct Opened: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var state: String
        public var needs: String?
        public var emailHint: String?
        public var name: String
        public var district: String?
        public var title: String
        public var message: String?
        public var from: String
        public var consentText: String
        public var myName: String
        public var signsAs: String?
        public var consented: Bool
        public var fields: [Field]
        public var fileName: String?
        public var sampleFile: String?
        public var sealed: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            state = json["state"]?.string ?? ""
            needs = Signatures.words(json["needs"])
            emailHint = Signatures.words(json["email_hint"])
            district = Signatures.words(json["district"])
            title = Signatures.words(json["title"]) ?? "Signature request"
            message = Signatures.words(json["message"])
            from = Signatures.words(json["from"]) ?? "The district"
            consentText = json["consent_text"]?.string ?? ""
            let me = json["me"]
            myName = me?["name"]?.string ?? json["name"]?.string ?? ""
            name = json["name"]?.string ?? myName
            signsAs = Signatures.words(me?["title"])
            consented = me?["consented"]?.bool ?? false
            let parsed: [Field] = (json["fields"]?.array ?? []).compactMap { f in
                guard let id = f["id"]?.text, let kind = f["kind"]?.string else { return nil }
                return Field(id: id, kind: kind, page: max(1, Signatures.int(f["page"])), required: f["required"]?.bool ?? true,
                             mine: f["mine"]?.bool ?? false, label: Signatures.words(f["label"]),
                             value: Signatures.words(f["value"]), image: Signatures.words(f["image"]))
            }
            // Page order, keeping the server's order (top to bottom) within a page.
            fields = parsed.enumerated().sorted { a, b in
                a.element.page == b.element.page ? a.offset < b.offset : a.element.page < b.element.page
            }.map { $0.element }
            fileName = Signatures.words(json["file"]?["name"])
            sampleFile = Signatures.words(json["file"]?["sample"])
            sealed = json["sealed"]?.bool ?? false
        }

        /// The signer's own fields, in page order.
        public var mine: [Field] { fields.filter(\.mine) }

        /// A demo envelope's file the server can't serve.
        public var isDemoFile: Bool { sampleFile != nil }

        public var greeting: String {
            "Hello \(name). \(from) asks you to sign this document."
        }

        /// How the signer proves who they are.
        public var proveWords: String {
            switch needs {
            case "Access code": return "\(from) gave you an access code for this document. Enter it to continue."
            case "Email code": return "We'll email a 6-digit code to \(emailHint ?? "your email") to confirm it's you."
            case "Sign-in": return "This document is for \(name) on the district's staff. Sign in to K12 Stack as \(name) to sign it."
            default: return "Confirm who you are to continue."
            }
        }

        /// Whether the prove step takes a typed code.
        public var takesCode: Bool { needs == "Access code" || needs == "Email code" }

        /// Where things stand once there is nothing left for this person to sign.
        public var standing: String? {
            switch state {
            case "completed":
                return sealed ? "Everyone has signed. The signed copy with its certificate of completion is ready."
                    : "Everyone has signed. The signed copy is being prepared."
            case "signed": return "You signed. We'll email you when everyone has."
            case "copy": return "You will receive the signed copy when everyone has signed."
            case "waiting": return "Someone signs before you. We'll email you when it's your turn."
            default: return nil
            }
        }
    }

    public static func tokenArgs(_ token: String) -> JSONValue { .object(["p_token": .string(token)]) }

    /// public_signature_prove's arguments, or nil until a code is typed.
    public static func proveArgs(token: String, code: String) -> JSONValue? {
        let c = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { return nil }
        return .object(["p_token": .string(token), "p_code": .string(c)])
    }

    public static func codeSentWords(_ json: JSONValue) -> String {
        if let no = refusal(json, otherwise: "The code could not be sent.") { return no }
        if let to = json["sent_to"]?.string { return "Code sent to \(to)." }
        return "Code sent."
    }

    /// public_signature_decline's arguments, or nil until the reason has at least 3 characters.
    public static func declineArgs(token: String, reason: String) -> JSONValue? {
        let r = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard r.count >= 3 else { return nil }
        return .object(["p_token": .string(token), "p_reason": .string(r)])
    }

    public static func signedWords(_ json: JSONValue) -> String {
        json["completed"]?.bool == true ? "Signed. Everyone has signed." : "Signed. Thank you."
    }

    /// The most a Text field takes, as on the signing page.
    public static let textLimit = 500

    public static func clip(_ text: String) -> String {
        text.count > textLimit ? String(text.prefix(textLimit)) : text
    }

    /// The pixel size of an adopted mark: a signature is wider than initials.
    public static func pixels(for kind: String) -> (width: Int, height: Int) {
        kind == "Initials" ? (300, 200) : (600, 200)
    }

    /// Longest typed name and typed initials, as on the signing page.
    public static func typedLimit(for kind: String) -> Int { kind == "Initials" ? 6 : 80 }

    /// A PNG as the server takes it.
    public static func pngDataURL(_ png: Data) -> String {
        "data:image/png;base64," + png.base64EncodedString()
    }

    /// The PNG bytes back out of a data URL, to show what was adopted.
    public static func pngData(fromDataURL url: String) -> Data? {
        let prefix = "data:image/png;base64,"
        guard url.hasPrefix(prefix) else { return nil }
        return Data(base64Encoded: String(url.dropFirst(prefix.count)))
    }

    /// What the signer has filled in so far. Starts empty: no signature is ever filled in for them.
    public struct Entries: Sendable, Equatable {
        public var signaturePNG: String?
        public var initialsPNG: String?
        public var method: String?
        public var typedName: String?
        public var values: [String: String] = [:]

        public init() {}

        /// The signer adopted a mark. method is "drawn" or "typed"; typed is the name typed, when typed.
        public mutating func adopt(kind: String, png: String, method: String, typed: String?) {
            if kind == "Initials" {
                initialsPNG = png
                if self.method == nil { self.method = method }
            } else {
                signaturePNG = png
                self.method = method
                typedName = method == "typed" ? typed : nil
            }
        }

        public func png(for kind: String) -> String? {
            kind == "Initials" ? initialsPNG : (kind == "Signature" ? signaturePNG : nil)
        }

        public mutating func setText(_ id: String, _ text: String) {
            values[id] = Signatures.clip(text)
        }

        public func isChecked(_ id: String) -> Bool { values[id] == "true" }

        public mutating func setChecked(_ id: String, _ on: Bool) {
            values[id] = on ? "true" : ""
        }

        /// The fields still to fill, as the signing page counts them.
        public func remaining(_ fields: [Field]) -> [Field] {
            fields.filter { f in
                guard f.mine else { return false }
                if f.kind == "Signature" { return signaturePNG == nil }
                if f.kind == "Initials" { return initialsPNG == nil }
                if f.required && (f.kind == "Text" || f.kind == "Checkbox") {
                    return (values[f.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }
                return false
            }
        }

        public func progressWords(_ fields: [Field]) -> String {
            let left = remaining(fields).count
            return left == 0 ? "All set. Choose Finish to sign." : "\(left) to go"
        }

        /// What the signer filled in, as the server takes it, or nil while anything is left to fill.
        public func payload(fields: [Field]) -> JSONValue? {
            guard remaining(fields).isEmpty else { return nil }
            let mineIDs = Set(fields.filter(\.mine).map(\.id))
            var filled: [String: JSONValue] = [:]
            for (id, value) in values where mineIDs.contains(id) {
                filled[id] = .string(value)
            }
            let payload: [String: JSONValue] = [
                "signature_png": Signatures.orNull(signaturePNG),
                "initials_png": Signatures.orNull(initialsPNG),
                "method": .string(method ?? "drawn"),
                "typed_name": Signatures.orNull(typedName),
                "fields": .object(filled),
            ]
            return .object(payload)
        }

        /// public_signature_submit's arguments (the signing page's own step), or nil while anything is left to fill.
        public func submitArgs(token: String, fields: [Field]) -> JSONValue? {
            guard let values = payload(fields: fields) else { return nil }
            return .object(["p_token": .string(token), "p_values": values])
        }

        /// signature_challenge's arguments (0299): signing on the phone takes Face ID, checked by the district.
        public func challengeArgs(envelope: String, fields: [Field], phone: String) -> JSONValue? {
            guard let values = payload(fields: fields) else { return nil }
            return .object(["p_envelope": .string(envelope), "p_values": values, "p_phone": .string(phone)])
        }
    }

    /// What is left before signing on the phone, where the last step is Face ID (0299).
    public static func faceIDProgressWords(_ entries: Entries, _ fields: [Field]) -> String {
        let left = entries.remaining(fields).count
        return left == 0 ? "All set. Choose Sign with Face ID." : "\(left) to go"
    }

    // MARK: In the work list (0299)

    /// Where a signature waits: in the signer's own work list (my_work's core.signatures), never a screen of its own.
    /// Thomas, Dec 22: "If a signature is needed it shows up in the task list and you can sign with face ID."
    public enum ToDo {
        public static let source = "core.signatures"

        /// A document waiting on the person: its envelope, and whether the phone may sign it. "sign:<envelope>" is
        /// signed on the phone with Face ID; "website:<envelope>" moves money, so it is signed on the website.
        public struct Step: Sendable, Equatable {
            public var envelope: String
            public var onPhone: Bool
        }

        public static func step(_ item: WorkItem) -> Step? {
            guard item.source == source else { return nil }
            let parts = item.key.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2, UUID(uuidString: parts[1]) != nil else { return nil }
            switch parts[0] {
            case "sign": return Step(envelope: parts[1], onPhone: true)
            case "website": return Step(envelope: parts[1], onPhone: false)
            default: return nil
            }
        }

        /// The to-do for an envelope opened from its own screen, so signing there takes the same Face ID step.
        public static func item(envelope: String, title: String) -> WorkItem {
            WorkItem(source: source, stack: "core", key: "sign:\(envelope)", title: "Sign: \(title)", detail: "", due: nil, link: nil)
        }

        public static let website = "This document moves money, so it's signed on the K12 Stack website, where the district keeps its tighter security for money."

        /// The other papers that wait in the work list and are signed on the website (0299): the investment report, a
        /// bank reconciliation, the finance cut-over checklist, the payroll cut-over and a part of a state report.
        public static let websiteSource = "core.signoffs"
        public static let stateReport = "A state report is sealed and filed from the website, so its parts are signed there too."

        /// The person's own weekly timesheet and a supplemental agreement offered to them: signed in the work list with
        /// Face ID (0299), like a document.
        public static let timesheetSource = "people.timesheet_sign"
        public static let agreementSource = "learning.agreements"

        /// The work list's id for the person's own week ("people.timesheet_sign|timesheet:2026-12-13"), so the My time
        /// screens open the same Face ID card as the work list.
        public static func timesheetID(week: String) -> String { "\(timesheetSource)|timesheet:\(week)" }

        /// The work list's id for an agreement offered to the person.
        public static func agreementID(_ id: String) -> String { "\(agreementSource)|agreement:\(id)" }

        /// The payment-release service speaks of releasing, and an approval of approving; for a signature, nothing was signed.
        public static func words(_ reason: String) -> String {
            ApprovalChallenge.words(reason)
                .replacingOccurrences(of: "Nothing was approved.", with: "Nothing was signed.")
                .replacingOccurrences(of: "Nothing more was released.", with: "Nothing more was signed.")
                .replacingOccurrences(of: "Approve it on the website.", with: "Sign it on the website.")
                .replacingOccurrences(of: "approve on the website", with: "sign on the website")
                .replacingOccurrences(of: "Approving needs a signal.", with: "Signing needs a signal.")
        }
    }

    static func orNull(_ text: String?) -> JSONValue {
        guard let text else { return .null }
        return .string(text)
    }

    // MARK: Dates

    /// Today as the Date signed field shows it: MM/DD/YYYY.
    public static func today(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%02d/%02d/%04d", parts.month ?? 0, parts.day ?? 0, parts.year ?? 0)
    }

    /// A server time (2026-12-18T14:05:12.123456+00:00) as a Date.
    public static func date(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        var text = iso.replacingOccurrences(of: " ", with: "T")
        // Fractions of a second, however many digits, are dropped: a minute is all the screen shows.
        if let dot = text.firstIndex(of: "."), let end = text[dot...].firstIndex(where: { !$0.isNumber && $0 != "." }) {
            text.removeSubrange(dot..<end)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text)
    }

    /// A server time in words, in the phone's own time zone: "Dec 18, 2026 at 8:05 AM".
    public static func when(_ iso: String?) -> String? {
        guard let iso, !iso.isEmpty else { return nil }
        guard let date = date(iso) else { return PlainDay.words(iso) }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}
