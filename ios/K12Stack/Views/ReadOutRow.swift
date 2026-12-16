import K12StackCore
import SwiftUI

/// A button that makes a short summary, shows it and reads it aloud. The summary is written on this iPhone by Apple
/// Intelligence when it can be used, and from the facts on the screen when it can't.
struct ReadOutRow: View {
    @Environment(AppModel.self) private var model
    let label: LocalizedStringKey
    let make: @MainActor () async -> ReadOut

    @State private var readOut: ReadOut?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button {
                    Task { await run() }
                } label: {
                    Label(busy ? "Summarizing…" : label, systemImage: "text.bubble")
                }
                .disabled(busy)
                if readOut != nil {
                    Spacer()
                    Button {
                        if ReadAloud.shared.speaking {
                            ReadAloud.shared.stop()
                        } else if let readOut {
                            ReadAloud.shared.say(readOut.spoken, in: model.language)
                        }
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .accessibilityLabel("Read it aloud again, or stop")
                }
            }
            .buttonStyle(.borderless)
            if let readOut {
                Text(readOut.shown)
                    .textSelection(.enabled)
                Text(readOut.onPhone ? "Written by Apple Intelligence on this iPhone." : "Made from the facts on this screen.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .onDisappear { ReadAloud.shared.stop() }
    }

    private func run() async {
        busy = true
        defer { busy = false }
        let made = await make()
        readOut = made
        ReadAloud.shared.say(made.spoken, in: model.language)
    }
}
