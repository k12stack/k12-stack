import SwiftUI
import UIKit
import K12StackCore

func say(_ words: String) { FileHandle.standardOutput.write(Data("\(String(format: "%.2f", Date.now.timeIntervalSince1970)) \(words)\n".utf8)) }
let env = ProcessInfo.processInfo.environment
let size = CGSize(width: Double(env["W"] ?? "402")!, height: Double(env["H"] ?? "874")!)

@main struct HarnessApp: App {
    var body: some Scene { WindowGroup { Screen() } }
}

struct Screen: View {
    @State private var opening: OpeningStyle = .skipped
    @State private var started = Date.now
    @State private var word = "The app's first screen"
    var body: some View {
        ZStack { Backdrop(); Text(word).font(.title2.bold()) }
            .overlay {
                if opening == .film, env["VARIANT"] == "plain" {
                    Color.black.onTapGesture { say("skipped"); opening = .skipped; word = "Skipped by a tap" }
                } else if opening == .film, env["VARIANT"] == "old" {
                    OldFilmView(style: opening, started: started, ready: true) { started = .now } onSkip: { opening = .skipped; word = "Skipped by a tap" } onUnplayable: { started = .now }.id(started)
                } else { switch opening {
                case .film, .still:
                    OpeningFilmView(style: opening, started: started, ready: true) { say("finished"); if env["LOOP"] == nil { opening = .skipped; word = "Played out" } else { started = .now } }
                        onSkip: { say("skipped"); opening = .skipped; word = "Skipped by a tap" } onUnplayable: { say("UNPLAYABLE"); started = .now; opening = .animated }
                        .id(started)
                case .animated:
                    OpeningView(style: opening, started: started, ready: true) { say("drawn finished"); opening = .skipped }.id(started)
                case .skipped: EmptyView()
                } }
            }
            .preferredColorScheme(env["LOOK"] == "dark" ? .dark : .light)
            .task {
                for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                    scene.sizeRestrictions?.minimumSize = size; scene.sizeRestrictions?.maximumSize = size
                    scene.titlebar?.titleVisibility = .hidden
                }
                try? await Task.sleep(for: .seconds(4))
                say("window \(UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.coordinateSpace.bounds.size })")
                say("start"); started = .now; opening = env["STILL"] == nil ? .film : .still
            }
    }
}
