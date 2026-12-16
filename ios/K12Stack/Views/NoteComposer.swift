import K12StackCore
import SwiftUI
import Translation

/// A note on a work order, typed or spoken, in English or Spanish. Spanish is turned into English on this iPhone,
/// and the work order keeps both: the English first, so every reader can follow it, and the technician's own words
/// after it. Tidy up puts a spoken note in clean sentences, on this iPhone; the person reads it and can undo it. The note
/// goes nowhere until the person saves it or closes the work order with it.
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
    @State private var tidying = false
    /// The words before Tidy up changed them, for Undo, and who tidied them.
    @State private var untidy: String?
    @State private var tidiedOnPhone = false
    @State private var translatedOnPhone = false

    private var wordCount: Int { said.split(whereSeparator: \.isWhitespace).count }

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
                if wordCount >= 4, !speech.listening {
                    Button {
                        Task { await tidy() }
                    } label: {
                        Label(tidying ? "Tidying…" : "Tidy up", systemImage: "wand.and.stars")
                    }
                    .disabled(tidying)
                    .accessibilityHint("Puts your note in clean sentences. You read it before you save.")
                }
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
            if let untidy {
                HStack {
                    Text(tidiedOnPhone ? "Tidied by Apple Intelligence on this iPhone. Read it before you save." : "Tidied on this iPhone. Read it before you save.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Undo") {
                        said = untidy
                        self.untidy = nil
                    }
                    .font(.footnote)
                    .buttonStyle(.borderless)
                }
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
                        Text(translatedOnPhone ? "Translated by Apple Intelligence on this iPhone. Check it, and your own words are kept under the English." : "Your own words are kept under the English.")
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
        .onChange(of: said) { _, now in
            if keepEnglish { keepEnglish = false } else { english = "" }
            if let untidy, now == untidy { self.untidy = nil }
            translatedOnPhone = false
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
            // Spanish isn't downloaded for Apple's translation yet. Apple Intelligence on this iPhone can do it;
            // when it can't, Apple's sheet can download Spanish and translate.
            if let text = try? await AppleIntelligence.toEnglish(words), said == words {
                english = text
                translatedOnPhone = true
            } else {
                showSheet = true
            }
        }
    }

    private func tidy() async {
        problem = nil
        tidying = true
        defer { tidying = false }
        let words = said
        let tidied = await AppleIntelligence.tidy(words, language: NoteTranslator.looksSpanish(words) ? .spanish : model.language)
        // The person may have kept typing while it worked: their words win.
        guard said == words, !tidied.text.isEmpty, tidied.text != words else { return }
        said = tidied.text
        untidy = words
        tidiedOnPhone = tidied.onPhone
    }
}
