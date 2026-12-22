import Foundation

/// Which voice "Read it to me" uses. Apple lets an app speak only with the voices installed for speech on the phone
/// (AVSpeechSynthesisVoice.speechVoices()); the Siri voice is not one of them. So the phone picks the most natural
/// installed voice for the app's language (Premium, then Enhanced, then the basic one), or the voice the person chose
/// in Settings, or the voice they set for Spoken Content in iOS Settings. Nothing about the choice leaves the phone.
public enum ReadAloudVoice {
    /// One installed voice, as the app reads it from the phone.
    public struct Option: Sendable, Equatable, Identifiable {
        public enum Quality: Int, Sendable, Comparable {
            case basic = 1, enhanced = 2, premium = 3
            public static func < (a: Quality, b: Quality) -> Bool { a.rawValue < b.rawValue }
        }

        public let id: String
        public let name: String
        /// A BCP 47 code such as en-US.
        public let language: String
        public let quality: Quality
        /// A novelty voice (Bells, Zarvox and the like) or the person's own Personal Voice: never picked on its own.
        public let special: Bool

        public init(id: String, name: String, language: String, quality: Quality, special: Bool = false) {
            self.id = id
            self.name = name
            self.language = language
            self.quality = quality
            self.special = special
        }

        /// How the voice shows in the picker, such as "Ava (Premium)".
        public var label: String {
            switch quality {
            case .premium: return "\(name) (Premium)"
            case .enhanced: return "\(name) (Enhanced)"
            case .basic: return name
            }
        }
    }

    /// What the person picked in the app's Settings.
    public enum Choice: Hashable, Sendable {
        /// The most natural voice installed for the app's language. The default.
        case automatic
        /// The voice and speed set in iOS Settings, Accessibility, Spoken Content.
        case spokenContent
        /// One installed voice, by its identifier.
        case voice(String)

        public init(stored: String?) {
            switch stored {
            case nil, "", "automatic": self = .automatic
            case "spoken-content": self = .spokenContent
            case let id?: self = .voice(id)
            }
        }

        public var stored: String {
            switch self {
            case .automatic: return "automatic"
            case .spokenContent: return "spoken-content"
            case .voice(let id): return id
            }
        }
    }

    private static func base(_ code: String) -> String {
        String(code.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "")
    }

    /// The voices that can read the app's language, best first: Premium, then Enhanced, then basic; within each,
    /// the app's own locale (en-US) before others of the same language (en-GB), then by name. Special voices are left out.
    public static func choices(for locale: String, among voices: [Option]) -> [Option] {
        let lang = base(locale)
        let exact = locale.lowercased().replacingOccurrences(of: "_", with: "-")
        return voices
            .filter { !$0.special && base($0.language) == lang }
            .sorted { a, b in
                if a.quality != b.quality { return a.quality > b.quality }
                let ae = a.language.lowercased() == exact, be = b.language.lowercased() == exact
                if ae != be { return ae }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    /// The most natural installed voice for the language, if any.
    public static func best(for locale: String, among voices: [Option]) -> Option? {
        choices(for: locale, among: voices).first
    }

    /// The voice to read with. A picked voice is used only while it is installed and reads the app's language
    /// (a Spanish voice never reads English); otherwise the best one is used. Nil means the system's own default.
    public static func voice(for choice: Choice, locale: String, among voices: [Option]) -> Option? {
        if case .voice(let id) = choice,
           let picked = choices(for: locale, among: voices).first(where: { $0.id == id }) {
            return picked
        }
        return best(for: locale, among: voices)
    }

    /// True when the phone has only basic voices for the language, so Settings says how to download a better one.
    public static func onlyBasic(for locale: String, among voices: [Option]) -> Bool {
        (best(for: locale, among: voices)?.quality ?? .basic) == .basic
    }

    /// Where to download a more natural voice, in the words iOS Settings uses.
    public static let downloadHelp = "For a more natural voice, open the Settings app, then Accessibility, Spoken Content, Voices. Pick the language, then a voice marked Premium or Enhanced, and download it. It shows here when it's done."
}
