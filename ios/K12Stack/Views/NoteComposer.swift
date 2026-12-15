import K12StackCore
import SwiftUI
import Translation

/// A note on a work order, typed or spoken, in English or Spanish. Spanish is turned into English on this iPhone,
/// and the work order keeps both: the English first, so every reader can follow it, and the technician's own words
/// after it. The note goes nowhere until the person saves it or closes the work order with it.
struct NoteComposer: View {
    @Environment(AppModel.self) private var model
    /// What goes on the work order.
    @Binding var note: String

    @State private var said = ""
    @State private var english = ""
    @State private var before = ""
    @State private var speech = SpeechNotes()
    @State private var translating = false
    @State private var showSheet = false
    @State private var problem: String?
    @State private var restored = false
    @State private var keepEnglish = false

    private var spanish: Bool { NoteTranslator.looksSpanish(said) }

    /// True when the note reads as Spanish and has no English yet, so it should not be saved or closed with.
    static func needsEnglish(_ note: String) -> Bool {
        NoteText.parts(of: note).spanish == nil && NoteTranslator.looksSpanish(note)
    }

    var body: some View {
        Group {
            TextField("What you found and what you did", text: $said, axis: .vertical)
                .lineLimit(3...8)
            HStack {
                Button {
                    if !speech.listening { before = said }
                    Task { await speech.toggle(model.language) }
                } label: {
                    Label(speech.listening ? "Stop" : "Speak", systemImage: speech.listening ? "stop.circle.fill" : "mic.fill")
                }
                .accessibilityHint("Speak your note in \(model.language.name)")
                if spanish {
                    Spacer()
                    Button {
                        Task { await translate() }
                    } label: {
                        Label(translating ? "Translating…" : "Translate to English", systemImage: "translate")
                    }
                    .disabled(translating)
                }
            }
            .buttonStyle(.borderless)
            if speech.listening {
                Label("Listening. Tap Stop when you're done.", systemImage: "waveform")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .symbolEffect(.variableColor.iterative, isActive: speech.listening)
            }
            if let why = speech.problem ?? problem {
                Text(why)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            if spanish {
                if english.isEmpty {
                    Text("This note reads as Spanish. Translate it so the work order has it in English too.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("English for the work order")
                            .font(.footnote.weight(.semibold))
                        TextField("English", text: $english, axis: .vertical)
                            .lineLimit(2...8)
                        Text("Your own words are kept under the English.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear(perform: restore)
        .onChange(of: speech.heard) { _, heard in
            guard !heard.isEmpty else { return }
            said = before.isEmpty ? heard : before + " " + heard
        }
        .onChange(of: said) {
            if keepEnglish { keepEnglish = false } else { english = "" }
            update()
        }
        .onChange(of: english) { update() }
        .translationPresentation(isPresented: $showSheet, text: said) { translated in
            english = translated
        }
    }

    private func restore() {
        guard !restored else { return }
        restored = true
        let parts = NoteText.parts(of: note)
        if let original = parts.spanish {
            keepEnglish = true
            said = original
            english = parts.english
        } else {
            said = note
        }
    }

    private func update() {
        note = spanish && !english.isEmpty ? NoteText.forWorkOrder(english: english, spanish: said) : said
    }

    private func translate() async {
        problem = nil
        translating = true
        defer { translating = false }
        let words = said
        do {
            english = try await NoteTranslator.toEnglish(words)
        } catch {
            // Spanish isn't downloaded for translation yet: Apple's sheet can download it and translate.
            showSheet = true
        }
    }
}
