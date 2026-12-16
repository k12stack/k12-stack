import AVFoundation
import K12StackCore

/// Reads a summary out loud with the iPhone's own voice, in the app's language. Nothing is sent anywhere.
@MainActor
final class ReadAloud {
    static let shared = ReadAloud()

    private let voice = AVSpeechSynthesizer()

    var speaking: Bool { voice.isSpeaking }

    func say(_ text: String, in language: AppLanguage) {
        stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? session.setActive(true)
        let line = AVSpeechUtterance(string: text)
        line.voice = AVSpeechSynthesisVoice(language: language.speechLocale)
        voice.speak(line)
    }

    func stop() {
        if voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
    }
}
