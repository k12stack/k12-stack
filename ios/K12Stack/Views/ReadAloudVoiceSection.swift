import SwiftUI
import K12StackCore

/// Settings: which voice "Read it to me" uses. Apple lets an app use only the voices installed for speech on the
/// phone, not the Siri voice, so the default is the most natural installed voice for the app's language.
struct ReadAloudVoiceSection: View {
    @Environment(AppModel.self) private var model
    @State private var choice = LocalSettings.readAloudVoice
    @State private var voices: [ReadAloudVoice.Option] = []

    private var locale: String { model.language.speechLocale }
    private var options: [ReadAloudVoice.Option] { ReadAloudVoice.choices(for: locale, among: voices) }

    var body: some View {
        Section {
            Picker("Voice", selection: $choice) {
                Text(automaticLabel).tag(ReadAloudVoice.Choice.automatic)
                Text("My Spoken Content voice").tag(ReadAloudVoice.Choice.spokenContent)
                ForEach(options) { voice in
                    Text(voice.label).tag(ReadAloudVoice.Choice.voice(voice.id))
                }
            }
            .onChange(of: choice) { _, picked in LocalSettings.readAloudVoice = picked }
            Button {
                if ReadAloud.shared.speaking {
                    ReadAloud.shared.stop()
                } else {
                    ReadAloud.shared.say(sample, in: model.language)
                }
            } label: {
                Label("Hear it", systemImage: "speaker.wave.2")
            }
        } header: {
            Text("Read it to me")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Apple lets apps use the voices installed on your iPhone for reading aloud, but not the Siri voice. Automatic picks the most natural one installed. My Spoken Content voice uses the voice and speed you set in Settings, Accessibility, Spoken Content.")
                if ReadAloudVoice.onlyBasic(for: locale, among: voices) {
                    Text(ReadAloudVoice.downloadHelp)
                }
            }
        }
        .onAppear { load() }
        .onChange(of: model.language) { _, _ in load() }
    }

    private var automaticLabel: String {
        if let best = ReadAloudVoice.best(for: locale, among: voices) {
            return "Automatic: \(best.label)"
        }
        return "Automatic"
    }

    private var sample: String {
        model.language == .spanish
            ? "Así suena la lectura en voz alta de K12 Stack."
            : "This is how K12 Stack sounds when it reads to you."
    }

    private func load() {
        voices = ReadAloud.installedVoices()
        // A picked voice that was deleted from the phone goes back to Automatic, so the picker never shows a blank.
        if case .voice(let id) = choice, !options.contains(where: { $0.id == id }) {
            choice = .automatic
            LocalSettings.readAloudVoice = .automatic
        }
    }
}
