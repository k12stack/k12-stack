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
    var body: some View {
        ZStack { Backdrop(); Text("The app's first screen").font(.title2.bold()) }
            .overlay {
                switch opening {
                case .film, .still:
                    OpeningFilmView(style: opening, started: started, ready: true) { say("finished"); opening = .skipped }
                        onSkip: { say("skipped"); opening = .skipped } onUnplayable: { say("UNPLAYABLE"); started = .now; opening = .animated }
                        .id(started)
                case .animated:
                    OpeningView(style: opening, started: started, ready: true) { say("drawn finished"); opening = .skipped }.id(started)
                case .skipped: EmptyView()
                }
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
