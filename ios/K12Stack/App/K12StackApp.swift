import CoreSpotlight
import SwiftUI
import K12StackCore

@main
struct K12StackApp: App {
    @State private var model = AppModel()

    init() {
        // Mileage tracking, when the person turned it on, starts again here, also when the phone relaunches the
        // app in the background after a large move.
        MileageTracker.shared.resume()
        // Arrival notices, when the technician turned them on: the system may have opened the app for an arrival.
        ArrivalWatcher.shared.resume()
        // Approve and Review on a decision notification.
        ApprovalNotifier.registerCategory()
        #if K12_WATCH
        // Answers the Apple Watch app. It holds no sign-in; the iPhone asks the server for it.
        WatchLink.shared.start()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task {
                    ApprovalNotifier.onReview = { [model] item in model.review(item) }
                    // Back in signal: what was saved offline goes out, and the lists are read fresh.
                    Connectivity.shared.onBackOnline = { [model] in
                        guard model.phase == .ready else { return }
                        Task { await model.reload() }
                    }
                    await model.boot()
                }
                .onOpenURL { link in
                    // Opened for something: the opening gives way at once.
                    OpeningGate.cameForSomething = true
                    // The app's own links (from the widget and the Lock Screen) only move between screens.
                    // Otherwise only a district's setup link is taken here, and only after the person agrees to it.
                    // Sign-in comes back through the sign-in sheet, never through this door.
                    model.open(link)
                }
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    // A work order or campus the person found in Spotlight.
                    guard let link = SpotlightIndex.link(from: activity) else { return }
                    OpeningGate.cameForSomething = true
                    model.open(link)
                }
        }
        // Now and then, while the app is in the background, a look at what is waiting (when iOS allows it).
        .backgroundTask(.appRefresh(ApprovalNotifier.refreshTask)) {
            await ApprovalNotifier.refreshInBackground()
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    /// The short brand opening, decided once when the window first appears. It sits over the app, which loads
    /// underneath it, and never takes a tap.
    @State private var opening: OpeningStyle = OpeningGate.styleForThisLaunch()
    @State private var openingStarted = Date.now

    private var offering: Binding<Bool> {
        Binding(get: { model.offered != nil }, set: { showing in if !showing { model.declineOffer() } })
    }

    var body: some View {
        Group {
            switch model.phase {
            case .loading:
                ProgressView("Opening K12 Stack")
            case .setup:
                SetupView()
            case .signIn:
                SignInView()
            case .ready:
                HomeView()
            }
        }
        // The language chosen in Settings, for the app's own words. Notes on work orders stay in English as well.
        .environment(\.locale, Locale(identifier: model.language.rawValue))
        .overlay {
            if opening != .skipped {
                OpeningView(style: opening, started: openingStarted) { opening = .skipped }
                    .transition(.opacity)
            }
        }
        .alert("Use this server?", isPresented: offering, presenting: model.offered) { _ in
            Button("Use it") { Task { await model.acceptOffer() } }
            Button("Cancel", role: .cancel) { model.declineOffer() }
        } message: { address in
            Text("\(address.url.host() ?? address.url.absoluteString)\n\nAccept this only if your district gave you the link. You will be signed out of the server you use now.")
        }
        .onChange(of: scenePhase) { _, phase in
            // Coming back to the app asks the server again. Nothing shown is trusted from before.
            if phase == .active {
                model.mileage.resume()
            }
            if phase == .active, model.phase == .ready {
                Task { await model.reload() }
                model.pickUpSharedPhoto()
            }
            if phase == .background, model.phase == .ready {
                ApprovalNotifier.scheduleRefresh()
            }
        }
        .onChange(of: model.mileage.openedDay) { _, day in
            // The person tapped a mileage reminder.
            if day != nil { endOpening(); model.showDueMileage() }
        }
        .onOpenURL { _ in endOpening() }
        .onChange(of: model.path) { _, path in
            // Something (a shortcut, Siri, a notification) moved the app to a screen: get out of the way.
            if !path.isEmpty { endOpening() }
        }
        .onChange(of: model.phase) { _, phase in
            // Signed in after sharing a photo: the new work order opens now.
            if phase == .ready { model.pickUpSharedPhoto() }
        }
        .onChange(of: model.sharedPhotoDraft?.id) { _, id in
            if id != nil { endOpening() }
        }
        .onChange(of: model.settingsOpen) { _, open in
            if open { endOpening() }
        }
    }

    /// The person came in for something, so the opening goes now rather than at its end.
    private func endOpening() {
        guard opening != .skipped else { return }
        withAnimation(.easeOut(duration: 0.2)) { opening = .skipped }
    }
}
