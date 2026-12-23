import SwiftUI
import UIKit
import K12StackCore

let env = ProcessInfo.processInfo.environment
let size = CGSize(width: Double(env["W"] ?? "402")!, height: Double(env["H"] ?? "874")!)

@main struct HarnessApp: App {
    @State private var go = false
    var body: some Scene {
        WindowGroup {
            Group { if go { Root() } else { Color.gray.ignoresSafeArea() } }
                .preferredColorScheme(.dark)
                .task {
                    for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
                        scene.sizeRestrictions?.minimumSize = size; scene.sizeRestrictions?.maximumSize = size
                        scene.titlebar?.titleVisibility = .hidden
                    }
                    try? await Task.sleep(for: .seconds(3))
                    Probe.say("start"); Probe.begin(); go = true
                }
        }
    }
}

/// The app's RootView, with a load that takes SLOW seconds: the same loading words, the same layers.
struct Root: View {
    @State private var loading = true
    @State private var opening: OpeningStyle = .film
    @State private var openingStarted = Date.now
    var body: some View {
        if Probe.old { layers(Group { screens }) } else { layers(ZStack { screens }.frame(maxWidth: .infinity, maxHeight: .infinity)) }
    }
    @ViewBuilder private var screens: some View {
        if loading { ProgressView("Opening K12 Stack") } else { ZStack { Backdrop(); Text("The app's first screen").font(.title2.bold()) } }
    }
    private func layers(_ base: some View) -> some View {
        base
        .overlay {
            switch opening {
            case .film, .still:
                OpeningFilmView(style: opening, started: openingStarted, ready: !loading) { opening = .skipped } onSkip: { opening = .skipped } onUnplayable: { Probe.say("UNPLAYABLE"); openingStarted = .now; opening = .animated }
                    .id(openingStarted).transition(.opacity)
            case .animated:
                OpeningView(style: opening, started: openingStarted, ready: !loading) { opening = .skipped }.id(openingStarted)
            case .skipped: EmptyView()
            }
        }
        .task { try? await Task.sleep(for: .seconds(Probe.slow)); Probe.say("app loaded"); loading = false }
    }
}
