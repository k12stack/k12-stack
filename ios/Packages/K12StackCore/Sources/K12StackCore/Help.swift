import Foundation

// Help on a work order, notes in Spanish or English, and the language the app speaks. The help chat runs through
// the district's own wo-help service, which asks the database first (wo_help_input) and then sends the work order,
// never who asked for it or who has it, to ChatGPT or Claude with the district's or the person's own key.

/// The services on the district's server that are not database functions. The app may reach these and no other.
public enum EdgeFunction: String, CaseIterable, Sendable {
    case woHelp = "wo-help"
    /// Releasing a payment run after Face ID (0251): it checks the phone's signature, then releases as the person.
    case paymentRelease = "payment-release"
    /// The document a signer signs (0204), read by the signing link's token.
    case signatures = "signatures"
    /// A game ticket's Apple Wallet pass (0280), built and signed by the district's service with its pass certificate.
    case walletPass = "wallet-pass"
    /// Public Information (0300), as on the website: running a connector's search that was asked for (pir_queue_search),
    /// and checking that a connector answers. Each runs as the person and asks the database first. The connector's
    /// client secret is never sent from the phone.
    case pirDiscoveryRun = "pir-discovery/run"
    case pirDiscoveryCheck = "pir-discovery/check"
    /// A suggested reading of a request, or a first look at what was found: a model only where the district allows,
    /// keyword rules otherwise. It decides nothing.
    case pirAssistSuggest = "pir-assist/suggest"
    /// A file of a set of records to release (0371), read as the signed-in person.
    case pirReleaseStaff = "pir-release/staff"
    /// District backups (0289): Run now (`?do=request`) queues one as the person and starts it.
    case districtBackup = "district-backup"
    /// A teacher's first draft with AI (0687): quiz questions, a rubric or feedback. It saves nothing.
    case teacherDraft = "teacher-draft"
    /// A copy of a Google or Microsoft file for each student (0688), made in the teacher's own drive. Off unless the district has it on.
    case classCopies = "class-copies"
    /// What a young child made in the picture view, and a picture on their work (0692). No one is signed in: the child's word is in
    /// the body, and the database decides.
    case pictureFilesAdd = "picture-files/add"
    case pictureFilesSee = "picture-files/see"

    /// The services a child with no sign-in may reach.
    public var isPublic: Bool { self == .pictureFilesAdd || self == .pictureFilesSee }
}

/// The language the app speaks. Notes are always kept in English on the work order, with the words the person
/// said in Spanish kept after them.
public enum AppLanguage: String, CaseIterable, Sendable, Identifiable, Codable {
    case english = "en"
    case spanish = "es"

    public var id: String { rawValue }

    /// Its own name, as a speaker of it would look for it.
    public var name: String {
        switch self {
        case .english: return "English"
        case .spanish: return "Español"
        }
    }

    /// Where the phone listens and speaks for it.
    public var speechLocale: String {
        switch self {
        case .english: return "en-US"
        case .spanish: return "es-US"
        }
    }

    public init(code: String?) {
        let lower = (code ?? "").lowercased()
        self = lower.hasPrefix("es") ? .spanish : .english
    }
}

/// What a note on a work order says. The English goes first so every reader can follow it; what the technician
/// said in Spanish stays under it, so nothing is lost in translation.
public enum NoteText {
    public static let originalMark = "(Original, Spanish)"

    public static func forWorkOrder(english: String, spanish: String?) -> String {
        let english = english.trimmingCharacters(in: .whitespacesAndNewlines)
        let spanish = spanish?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if spanish.isEmpty || spanish == english { return english }
        if english.isEmpty { return spanish }
        return "\(english)\n\n\(originalMark) \(spanish)"
    }

    /// The English part of a note that was saved with its Spanish words.
    public static func english(of note: String) -> String {
        parts(of: note).english
    }

    /// A saved note, split back into its English and the Spanish it came from.
    public static func parts(of note: String) -> (english: String, spanish: String?) {
        guard let range = note.range(of: "\n\n\(originalMark) ") else { return (note, nil) }
        return (String(note[..<range.lowerBound]), String(note[range.upperBound...]))
    }
}

/// One line of the help chat.
public struct HelpTurn: Sendable, Equatable, Identifiable {
    public enum Role: String, Sendable { case technician = "user", helper = "assistant" }

    public var id: UUID
    public var role: Role
    public var text: String
    public var hasPhoto: Bool
    /// Written by Apple Intelligence on this phone, not by ChatGPT or Claude.
    public var onPhone: Bool

    public init(id: UUID = UUID(), role: Role, text: String, hasPhoto: Bool = false, onPhone: Bool = false) {
        self.id = id
        self.role = role
        self.text = text
        self.hasPhoto = hasPhoto
        self.onPhone = onPhone
    }
}

/// What the help service answered.
public enum HelpReply: Sendable, Equatable {
    case answer(text: String, vendor: String, model: String, ownKey: Bool)
    /// Nobody has saved a key yet: the district, or the person in Settings.
    case notSetUp(String)
    case refused(String)
}

public enum HelpChat {
    public static let maxTurns = 12
    public static let maxText = 2000
    /// The largest photo the service takes, as base64 characters.
    public static let maxPhoto = 3_000_000

    public enum Problem: Error, Equatable, Sendable {
        case nothingToAsk, photoTooLarge

        public var message: String {
            switch self {
            case .nothingToAsk: return "Type or say a question first."
            case .photoTooLarge: return "That photo is too large to send. Try another one."
            }
        }
    }

    /// The request to wo-help: the work order's number, the chat so far (ending with the technician), a photo with
    /// the last question when there is one, and the language to answer in.
    public static func body(workOrder: String, turns: [HelpTurn], photoJPEG: Data?, language: AppLanguage) throws -> JSONValue {
        var lines = turns.compactMap { turn -> JSONValue? in
            let text = String(turn.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxText))
            guard !text.isEmpty else { return nil }
            return .object(["role": .string(turn.role.rawValue), "text": .string(text)])
        }
        lines = Array(lines.suffix(maxTurns))
        while let first = lines.first, first["role"]?.string != HelpTurn.Role.technician.rawValue { lines.removeFirst() }
        guard let last = lines.last, last["role"]?.string == HelpTurn.Role.technician.rawValue else { throw Problem.nothingToAsk }
        var body: [String: JSONValue] = [
            "work_order": .string(workOrder),
            "messages": .array(lines),
            "language": .string(language.rawValue),
        ]
        if let photoJPEG {
            let encoded = photoJPEG.base64EncodedString()
            guard encoded.count <= maxPhoto else { throw Problem.photoTooLarge }
            body["image"] = .string("data:image/jpeg;base64,\(encoded)")
        }
        return .object(body)
    }

    public static func reply(_ json: JSONValue) -> HelpReply {
        if json["allowed"]?.bool == true, let answer = json["answer"]?.string, !answer.isEmpty {
            return .answer(text: answer, vendor: json["vendor"]?.string ?? "", model: json["model"]?.string ?? "",
                           ownKey: json["own_key"]?.bool ?? false)
        }
        let reason = json["reason"]?.string ?? json["error"]?.string ?? "Help could not answer this time."
        if json["set_up"]?.bool == true { return .notSetUp(reason) }
        return .refused(reason)
    }

    /// Who answered, in a few words for under the answer.
    public static func credit(vendor: String, ownKey: Bool) -> String {
        let name = vendor.hasPrefix("Anthropic") ? "Claude" : (vendor.hasPrefix("OpenAI") ? "ChatGPT" : vendor)
        return ownKey ? "\(name), with your own key" : "\(name), with the district's key"
    }
}

/// An AI key's state, the district's (ai_district_key_status) or the person's own (ai_my_key_status). The key itself
/// never comes back to the phone.
public struct AIKeyStatus: Sendable, Equatable {
    public var allowed: Bool
    public var reason: String?
    public var hasKey: Bool
    public var provider: String?
    public var model: String?
    public var last4: String?
    /// District key: this person may save or remove it.
    public var maySet: Bool
    /// Own key: the district lets people use their own.
    public var districtAllows: Bool
    public var says: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        hasKey = json["has_key"]?.bool ?? false
        provider = json["provider"]?.string
        model = json["model"]?.string
        last4 = json["last4"]?.string
        maySet = json["may_set"]?.bool ?? false
        districtAllows = json["district_allows"]?.bool ?? false
        says = json["says"]?.string ?? ""
    }

    /// "Claude, ending 4f2a", for the settings screen.
    public var summary: String {
        guard hasKey else { return "None saved" }
        var parts = [AIProvider(rawValue: provider ?? "")?.name ?? (provider ?? "")]
        if let model, !model.isEmpty { parts.append(model) }
        if let last4, !last4.isEmpty { parts.append("ending \(last4)") }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// The two services the help chat may use.
public enum AIProvider: String, CaseIterable, Sendable, Identifiable {
    case anthropic
    case openai

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .anthropic: return "Claude (Anthropic)"
        case .openai: return "ChatGPT (OpenAI)"
        }
    }

    /// For ai_district_key_save and ai_my_key_save. The key goes to the server once and never comes back.
    public static func saveArgs(_ provider: AIProvider, model: String, key: String) -> JSONValue {
        .object([
            "p_provider": .string(provider.rawValue),
            "p_model": .string(model.trimmingCharacters(in: .whitespacesAndNewlines)),
            "p_key": .string(key.trimmingCharacters(in: .whitespacesAndNewlines)),
        ])
    }
}

/// What a person may do to a work order straight from the to-do card, by what the server says they may do.
/// A Facilities manager (may_assign) assigns, sets the priority, starts, holds, notes and closes; the technician it
/// is assigned to (may_update) starts, holds, notes and closes. The server checks each one again.
public enum WorkOrderAction: String, CaseIterable, Sendable, Identifiable {
    case assign, priority, start, hold, note, close, help

    public var id: String { rawValue }

    public static let priorities = ["Low", "Medium", "High", "Emergency"]

    public static func available(for order: WorkOrder) -> [WorkOrderAction] {
        guard !order.isDone else { return [] }
        var list: [WorkOrderAction] = []
        if order.mayAssign { list += [.assign, .priority] }
        if order.mayUpdate {
            if !order.isStarted { list.append(.start) }
            if !order.isOnHold { list.append(.hold) }
            list += [.note, .close]
        }
        if order.mayUpdate || order.mayAssign { list.append(.help) }
        return list
    }
}

public extension WorkOrderArgs {
    static func priority(_ id: String, _ priority: String) -> JSONValue {
        .object(["p_id": .string(id), "p_priority": .string(priority)])
    }
}
