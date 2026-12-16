import AVFoundation
import K12StackCore
import Observation
import Speech

/// Turns what a technician says into text, in English or Spanish, on this iPhone. Where the phone can't do it on the
/// device, Apple's own speech service does it, as the keyboard's microphone does. Nothing is recorded or kept: the
/// words go into the note the person is writing, and they decide whether to save it.
@MainActor
@Observable
final class SpeechNotes {
    private(set) var listening = false
    private(set) var heard = ""
    private(set) var problem: String?

    private var engine: AVAudioEngine?
    private var feed: Feed?
    private var task: SFSpeechRecognitionTask?

    /// The request the microphone feeds. Apple documents appending audio to it from the audio thread.
    private final class Feed: @unchecked Sendable {
        let request = SFSpeechAudioBufferRecognitionRequest()
    }

    func toggle(_ language: AppLanguage) async {
        if listening { stop() } else { await start(language) }
    }

    func start(_ language: AppLanguage) async {
        problem = nil
        heard = ""
        guard await Self.microphoneAllowed() else {
            problem = "Turn on the microphone for K12 Stack in Settings to speak your note."
            return
        }
        guard await Self.speechAllowed() else {
            problem = "Turn on Speech Recognition for K12 Stack in Settings to speak your note."
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: language.speechLocale)), recognizer.isAvailable else {
            problem = "Speech isn't available on this phone right now. Type the note instead."
            return
        }
        let feed = Feed()
        feed.request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { feed.request.requiresOnDeviceRecognition = true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let engine = AVAudioEngine()
            let input = engine.inputNode
            input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0), block: Self.tap(feed))
            engine.prepare()
            try engine.start()
            self.engine = engine
        } catch {
            problem = "The microphone could not start. Try again."
            finish()
            return
        }
        self.feed = feed
        task = recognizer.recognitionTask(with: feed.request, resultHandler: Self.handler(self))
        listening = true
    }

    func stop() {
        feed?.request.endAudio()
        finish()
    }

    fileprivate func update(_ text: String?, final: Bool) {
        if let text, listening || !text.isEmpty { heard = text }
        if final { finish() }
    }

    private func finish() {
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        task?.finish()
        task = nil
        feed = nil
        listening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // Built outside the main actor, so the audio thread and the recognizer's queue can call them.

    private nonisolated static func tap(_ feed: Feed) -> @Sendable (AVAudioPCMBuffer, AVAudioTime) -> Void {
        { buffer, _ in feed.request.append(buffer) }
    }

    private nonisolated static func handler(_ owner: SpeechNotes) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString
            let final = (result?.isFinal ?? false) || error != nil
            Task { @MainActor in owner.update(text, final: final) }
        }
    }

    private nonisolated static func speechAllowed() async -> Bool {
        if SFSpeechRecognizer.authorizationStatus() == .authorized { return true }
        return await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { status in done.resume(returning: status == .authorized) }
        }
    }

    private nonisolated static func microphoneAllowed() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }
}
