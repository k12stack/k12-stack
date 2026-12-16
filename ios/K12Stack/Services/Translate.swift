import Foundation
import NaturalLanguage
import Translation

/// Spanish to English on this iPhone, with Apple's own translation. Nothing is sent anywhere: the words stay on the
/// phone until the person saves the note.
enum NoteTranslator {
    /// True when the words read as Spanish.
    static func looksSpanish(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.split(whereSeparator: \.isWhitespace).count >= 2 else { return false }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.english, .spanish]
        recognizer.processString(trimmed)
        return recognizer.dominantLanguage == .spanish
    }

    /// The English for Spanish words, when the phone has Spanish downloaded for translation. Throws when it hasn't,
    /// and the screen then offers Apple's translation sheet, which can download it.
    nonisolated static func toEnglish(_ spanish: String) async throws -> String {
        let session = TranslationSession(installedSource: Locale.Language(identifier: "es"),
                                         target: Locale.Language(identifier: "en"))
        return try await session.translate(spanish).targetText
    }
}
