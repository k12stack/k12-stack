import AVFoundation
import K12StackCore

/// Reads a summary out loud on the iPhone, in the app's language. Nothing is sent anywhere.
///
/// Apple lets an app speak only with the voices installed for speech on the phone; the Siri voice isn't one of them.
/// So by default it reads with the most natural installed voice for the language (Premium, then Enhanced), and the
/// person can pick another in Settings, or use the voice they set for Spoken Content in iOS Settings.
@MainActor
final class ReadAloud {
    static let shared = ReadAloud()

    private let voice = AVSpeechSynthesizer()
    /// Goes up with each new reading, so an older one that is still waiting knows it is over.
    private var turn = 0

    var speaking: Bool { voice.isSpeaking }

    /// The installed voices, as the app's voice picker reads them.
    static func installedVoices() -> [ReadAloudVoice.Option] {
        AVSpeechSynthesisVoice.speechVoices().map { v in
            let quality: ReadAloudVoice.Option.Quality
            switch v.quality {
            case .premium: quality = .premium
            case .enhanced: quality = .enhanced
            default: quality = .basic
            }
            let special = v.voiceTraits.contains(.isNoveltyVoice) || v.voiceTraits.contains(.isPersonalVoice)
            return ReadAloudVoice.Option(id: v.identifier, name: v.name, language: v.language, quality: quality, special: special)
        }
    }

    func say(_ text: String, in language: AppLanguage) {
        stop()
        speak(text, in: language)
    }

    /// Reads lines one after another, each in its own language, and says which one it is on (0596). Ends when they are
    /// read, when something else is read, or when it is stopped.
    func read(_ lines: [String], in languages: [AppLanguage], on line: (Int) -> Void) async {
        stop()
        turn += 1
        let mine = turn
        for (i, text) in lines.enumerated() where !text.isEmpty {
            guard mine == turn, !Task.isCancelled else { return }
            line(i)
            speak(text, in: i < languages.count ? languages[i] : .english)
            repeat {
                try? await Task.sleep(for: .milliseconds(120))
            } while mine == turn && voice.isSpeaking && !Task.isCancelled
        }
    }

    private func speak(_ text: String, in language: AppLanguage) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? session.setActive(true)
        let line = AVSpeechUtterance(string: text)
        let choice = LocalSettings.readAloudVoice
        if let picked = ReadAloudVoice.voice(for: choice, locale: language.speechLocale, among: Self.installedVoices()),
           let installed = AVSpeechSynthesisVoice(identifier: picked.id) {
            line.voice = installed
        } else {
            line.voice = AVSpeechSynthesisVoice(language: language.speechLocale)
        }
        // The voice and speed the person set for Spoken Content in iOS Settings, when they asked for it here.
        line.prefersAssistiveTechnologySettings = choice == .spokenContent
        voice.speak(line)
    }

    func stop() {
        turn += 1
        if voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
    }
}
