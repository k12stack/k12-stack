import Foundation

// Releasing a payment run from the phone with Face ID (Finance 0251). Thomas: releasing payment from the phone is fine
// "as long as all of the approvals are in place and a FACE ID is used to verify the person releasing the payment is
// the correct person."
//
// The phone adds its own Secure Enclave key once (register_release_key); a new phone waits before it can release, and
// the person is told it was added. To release, the district checks the run and gives a two-minute challenge naming
// the district, the run, its total and its invoices (release_challenge). The phone shows all of it, asks for Face ID,
// signs the challenge, and sends the signature to the district's payment-release service, which checks it and only
// then releases as the person. This file holds what the phone reads and sends; nothing here signs or sends.

/// Whether the person may release payment runs, and which of their phones can.
public struct ReleaseKeyStatus: Sendable, Equatable {
    public struct Phone: Sendable, Equatable, Identifiable {
        public let id: String
        public let device: String
        public let usableFrom: Date?
        public let ready: Bool
    }

    public let mayRelease: Bool
    /// Whether the person may add a phone for Face ID approvals (0273): district staff.
    public let mayApprove: Bool
    public let waitHours: Int
    public let phones: [Phone]

    public init(json: JSONValue) {
        mayRelease = json["may_release"]?.bool ?? false
        mayApprove = json["may_approve"]?.bool ?? false
        waitHours = Int(json["wait_hours"]?.number ?? 24)
        phones = (json["keys"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Phone(id: id, device: row["device"]?.string ?? "", usableFrom: WorkOrder.date(row["usable_from"]),
                         ready: row["ready"]?.bool ?? false)
        }
    }

    /// This phone's key, when the district still has it on file.
    public func phone(_ keyID: String?) -> Phone? {
        guard let keyID else { return nil }
        return phones.first { $0.id == keyID }
    }
}

/// What the person sees before Face ID: the run, each invoice and who approved it, and anything that holds it.
public struct ReleaseFacts: Sendable, Equatable {
    public struct Invoice: Sendable, Equatable, Identifiable {
        public let id: String
        public let vendor: String
        public let invoiceNumber: String
        public let amountText: String
        public let entered: String?
        public let approved: String?
        public let needsSecond: Bool
        public let second: String?

        /// Approved, and second-approved where the district asks for it.
        public var isApproved: Bool { approved != nil && (!needsSecond || second != nil) }

        /// "Entered by Demo AP Clerk · Approved by Demo AP Manager · Second approval by Demo Operations Chief"
        public var approvals: String {
            var parts: [String] = []
            if let entered { parts.append("Entered by \(entered)") }
            parts.append(approved.map { "Approved by \($0)" } ?? "Not approved yet")
            if needsSecond { parts.append(second.map { "Second approval by \($0)" } ?? "Waiting on a second approval") }
            return parts.joined(separator: " · ")
        }
    }

    public let run: String
    public let totalText: String
    public let runDate: String
    public let madeBy: String?
    public let invoices: [Invoice]
    public let holds: [String]
    public let approvalsInPlace: Bool
    public let ready: Bool
    public let reason: String?

    public init?(json: JSONValue?) {
        guard let json, let run = json["run"]?.string else { return nil }
        self.run = run
        totalText = json["total_text"]?.string ?? ""
        runDate = json["run_date"]?.string ?? ""
        madeBy = json["made_by"]?.string
        invoices = (json["invoices"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.string else { return nil }
            return Invoice(id: id, vendor: row["vendor"]?.string ?? "", invoiceNumber: row["invoice_no"]?.text ?? "",
                           amountText: row["amount_text"]?.string ?? "", entered: row["entered"]?.string,
                           approved: row["approved"]?.string, needsSecond: row["needs_second"]?.bool ?? false,
                           second: row["second"]?.string)
        }
        holds = (json["holds"]?.array ?? []).compactMap(\.string)
        approvalsInPlace = json["approvals_in_place"]?.bool ?? false
        // The phone never offers Face ID unless the district said the run is ready and every invoice it lists agrees.
        ready = (json["ready"]?.bool ?? false) && holds.isEmpty && !invoices.isEmpty && invoices.allSatisfy(\.isApproved)
        reason = json["reason"]?.string
    }

    /// "3 invoices, $175,980.00"
    public var summary: String {
        "\(invoices.count) \(invoices.count == 1 ? "invoice" : "invoices"), \(totalText)"
    }
}

/// The district's challenge for one release. The phone signs `message` after Face ID.
public struct ReleaseChallenge: Sendable, Equatable {
    public static let version = "k12stack-release-v1"

    public let id: String
    public let payload: String
    public let expiresAt: Date?
    public let faceIDReason: String
    public let facts: ReleaseFacts

    /// Nil unless the district allowed it and the challenge is for `run`, a ready run, with the run's own total.
    public init?(json: JSONValue, run: String) {
        guard json["allowed"]?.bool == true, let id = json["challenge"]?.string, let payload = json["payload"]?.string,
              let facts = ReleaseFacts(json: json["facts"]), facts.run == run, facts.ready else { return nil }
        let parts = payload.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 7, parts[0] == Self.version, parts[2] == run,
              parts[4] == facts.invoices.map(\.id).joined(separator: ",") else { return nil }
        self.id = id
        self.payload = payload
        expiresAt = WorkOrder.date(json["expires_at"])
        faceIDReason = json["face_id"]?.string ?? "Release \(run): \(facts.totalText)"
        self.facts = facts
    }

    /// The bytes the phone signs: the challenge's text, exactly as the district wrote it.
    public var message: Data { Data(payload.utf8) }

    public func isExpired(at now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now
    }
}

public enum PaymentRelease {
    /// A P-256 public key as the district keeps it: 65 bytes, uncompressed (X9.63).
    public static func isPublicKey(_ data: Data) -> Bool { data.count == 65 && data.first == 0x04 }

    /// A P-256 signature as CryptoKit gives it: r then s, 64 bytes.
    public static func isSignature(_ data: Data) -> Bool { data.count == 64 }

    public static func registerArgs(publicKey: Data, device: String, replaces: String?) -> JSONValue? {
        guard isPublicKey(publicKey) else { return nil }
        var args: [String: JSONValue] = ["p_public_key": .string(publicKey.base64EncodedString()),
                                         "p_device": .string(String(device.prefix(60)))]
        if let replaces { args["p_replaces"] = .string(replaces) }
        return .object(args)
    }

    /// The reminder that a newly added phone may now release (2026-12-17): one per run, set for the moment the wait
    /// ends. Nil when the wait has no end yet or ends within the minute, where the screen itself shows it.
    public static func reminderDate(until: Date?, now: Date = Date()) -> Date? {
        guard let until, until > now.addingTimeInterval(60) else { return nil }
        return until
    }

    public static func reminderID(run: String) -> String { "k12.release.\(run)" }

    /// How long the release screen waits before it looks again on its own: until the wait ends, and at most an hour
    /// at a time, so a phone left open still notices.
    public static func recheckAfter(until: Date?, now: Date = Date()) -> TimeInterval? {
        guard let until else { return nil }
        return min(max(until.timeIntervalSince(now) + 5, 5), 3600)
    }

    public static func challengeArgs(run: String, key: String) -> JSONValue {
        .object(["p_run": .string(run), "p_key": .string(key)])
    }

    /// What goes to the payment-release service: the challenge and the signature, and nothing else.
    public static func body(challenge: String, signature: Data) -> JSONValue? {
        guard isSignature(signature) else { return nil }
        return .object(["challenge": .string(challenge), "signature": .string(signature.base64EncodedString())])
    }

    /// "Release:RUN-1124" (the to-do or the guided step) to "RUN-1124".
    public static func run(fromKey key: String) -> String? {
        guard key.hasPrefix("Release:") else { return nil }
        let run = String(key.dropFirst("Release:".count))
        return run.hasPrefix("RUN-") ? run : nil
    }
}

// MARK: Department approvals with Face ID (0273)

// Thomas, Dec 19: "Approval from the department should be face ID." The same phone key signs a two-minute challenge
// naming the district, the to-do's source and its key (approval_challenge); the payment-release service checks the
// signature, and only then does the stack's own approval run, as the person. Releasing a payment run is done on the
// website now.

/// The district's challenge for one approval. The phone signs `message` after Face ID.
public struct ApprovalChallenge: Sendable, Equatable {
    public static let version = "k12stack-approve-v1"

    /// The word Face ID starts with for a to-do: none for a signature, whose title already starts "Sign:" (a timesheet,
    /// a supplemental agreement, 0299), "Approve" for anything else.
    public static func verb(for item: WorkItem) -> String? {
        item.title.hasPrefix("Sign:") ? nil : "Approve"
    }

    public let id: String
    public let payload: String
    public let expiresAt: Date?
    public let faceIDReason: String

    /// Nil unless the district allowed it and the challenge names exactly this to-do. `verb` starts what Face ID
    /// shows ("Approve: ..."); a signature's to-do already starts "Sign:", so it passes none.
    public init?(json: JSONValue, item: WorkItem, verb: String? = "Approve") {
        guard json["allowed"]?.bool == true, let id = json["challenge"]?.string, let payload = json["payload"]?.string else { return nil }
        let parts = payload.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 6, parts[0] == Self.version, parts[2] == item.source, parts[3] == item.key else { return nil }
        self.id = id
        self.payload = payload
        expiresAt = WorkOrder.date(json["expires_at"])
        let what = json["face_id"]?.string ?? item.title
        faceIDReason = verb.map { "\($0): \(what)" } ?? what
    }

    public var message: Data { Data(payload.utf8) }

    /// The word Face ID starts with for a to-do: none for a signature, whose title already starts "Sign:" (a timesheet,
    /// a supplemental agreement, 0299), "Approve" for anything else.
    public static func verb(for item: WorkItem) -> String? {
        item.title.hasPrefix("Sign:") ? nil : "Approve"
    }

    public static func args(item: WorkItem, note: String, phone: String) -> JSONValue {
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_source": .string(item.source), "p_key": .string(item.key),
                        "p_note": note.isEmpty ? .null : .string(note), "p_phone": .string(phone)])
    }

    /// The payment-release service speaks of releasing; for an approval, nothing was approved.
    public static func words(_ reason: String) -> String {
        reason.replacingOccurrences(of: "Nothing was released.", with: "Nothing was approved.")
            .replacingOccurrences(of: "Release the run on the website.", with: "Approve it on the website.")
            .replacingOccurrences(of: "Releasing a payment needs a signal.", with: "Approving needs a signal.")
            .replacingOccurrences(of: "The release check", with: "The Face ID check")
            .replacingOccurrences(of: "That release check", with: "That Face ID check")
    }
}

/// Where a Face ID approval stands on this phone.
public enum FaceIDApproval: Sendable, Equatable {
    case done
    /// This phone has no Face ID key yet; a new one waits this many hours.
    case setUp(waitHours: Int)
    /// This phone's key is new and can approve from then.
    case waiting(until: Date?)
    case stopped(String)
}
