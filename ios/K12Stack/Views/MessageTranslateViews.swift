import K12StackCore
import SwiftUI
import Translation

// A family message in the reader's own language (0597): a parent reads a teacher's message in Spanish, and a teacher reads the
// parent's in English. Apple's translation works on this phone, so the words go nowhere. What was sent always stays above, and
// the other words say a computer made them. The website offers the same only when the district turns it on
// (app/message-translate.js).

/// The button under a message, and what it gives.
struct MessageTranslation: View {
    let words: String
    let reading: GovernanceScreens.OtherLanguage
    @State private var other: String?
    @State private var working = false
    @State private var showSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let other {
                Text(verbatim: other).textSelection(.enabled)
                AloudButton(lines: other.components(separatedBy: "\n"))
                Text("A computer translated this, and it can be wrong. The words above are what was sent.").font(.footnote).foregroundStyle(.secondary)
            } else if working {
                ProgressView("Translating")
            } else {
                Button { Task { await translate() } } label: {
                    Label(reading.to == .spanish ? "Read it in Spanish" : "Read it in English", systemImage: "translate")
                }
                .buttonStyle(.borderless)
            }
        }
        // Apple's own sheet, when this phone doesn't have the languages yet. It can download them.
        .translationPresentation(isPresented: $showSheet, text: words)
    }

    private func translate() async {
        working = true
        defer { working = false }
        do {
            other = try await SchoolTranslator.say(words, from: reading.from, to: reading.to)
        } catch {
            showSheet = true
        }
    }
}

/// English and Spanish on this iPhone, with Apple's own translation. Nothing is sent anywhere, and nothing is kept.
enum SchoolTranslator {
    nonisolated static func say(_ words: String, from: AppLanguage, to: AppLanguage) async throws -> String {
        let session = TranslationSession(installedSource: Locale.Language(identifier: from.rawValue), target: Locale.Language(identifier: to.rawValue))
        return try await session.translate(words).targetText
    }
}
