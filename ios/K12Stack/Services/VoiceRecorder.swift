import AVFoundation
import K12StackCore
import Observation

/// Records a teacher's voice comment on a student's work (0592): up to three minutes. The sound stays on the phone until the
/// teacher sends it to their own district's K12 Stack, and the copy on the phone is deleted then or when they leave. Nothing
/// is sent to a speech service and nothing is written down from it.
@MainActor
@Observable
final class VoiceRecorder {
    struct Take: Equatable {
        var data: Data
        var seconds: Int
        var ext: String
    }

    /// The longest recording, in seconds. A young child's is shorter (0692).
    var most = Classroom.voiceMost
    private(set) var recording = false
    private(set) var elapsed = 0
    private(set) var take: Take?
    private(set) var problem: String?

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var clock: Task<Void, Never>?

    func start() async {
        guard !recording else { return }
        discard()
        guard await Self.allowed() else {
            problem = String(localized: "Turn on the microphone for K12 Stack in Settings to record your voice.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
            try session.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("m4a")
            let made = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 22_050, AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
            ])
            guard made.record(forDuration: TimeInterval(most)) else { throw CocoaError(.fileWriteUnknown) }
            recorder = made
        } catch {
            problem = String(localized: "The microphone could not start. Try again.")
            quiet()
            return
        }
        recording = true
        elapsed = 0
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self, self.tick() else { return }
            }
        }
    }

    /// False once the recording is over: three minutes, or a phone call that took the microphone.
    private func tick() -> Bool {
        guard recording, let recorder else { return false }
        if recorder.isRecording {
            elapsed = Int(recorder.currentTime)
            return true
        }
        stop()
        return false
    }

    func stop() {
        guard let done = recorder else { return }
        done.stop()
        recorder = nil
        recording = false
        clock?.cancel()
        clock = nil
        let data = try? Data(contentsOf: done.url)
        try? FileManager.default.removeItem(at: done.url)
        quiet()
        guard let data, let length = try? AVAudioPlayer(data: data).duration, length >= 1 else {
            problem = String(localized: "That was too short. Try again.")
            return
        }
        problem = nil
        take = Take(data: data, seconds: min(most, max(1, Int(length.rounded()))), ext: "m4a")
    }

    /// The demo's own recording, in place of a visitor's voice.
    func use(sample data: Data, seconds: Int) {
        problem = nil
        take = Take(data: data, seconds: seconds, ext: "wav")
    }

    func say(_ words: String) { problem = words }

    func play() {
        guard let take else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        player = try? AVAudioPlayer(data: take.data)
        player?.play()
    }

    /// Nothing is left of it on the phone.
    func discard() {
        clock?.cancel()
        clock = nil
        if let recorder {
            recorder.stop()
            try? FileManager.default.removeItem(at: recorder.url)
        }
        recorder = nil
        recording = false
        player?.stop()
        player = nil
        take = nil
        problem = nil
        elapsed = 0
    }

    private func quiet() { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }

    private nonisolated static func allowed() async -> Bool { await AVAudioApplication.requestRecordPermission() }
}
