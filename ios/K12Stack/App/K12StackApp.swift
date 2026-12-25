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
                    ReleaseReminder.onOpen = { [model] link in model.open(link) }
                    // Back in signal: what was saved offline goes out, and the lists are read fresh.
                    Connectivity.shared.onBackOnline = { [model] in
                        // Class work kept on this phone goes in too, a student's or a teacher's (0686)
                        guard model.phase == .ready || model.phase == .family else { return }
                        Task {
                            await SchoolStore.shared.sendAll()
                            if model.phase == .ready { await model.reload() }
                        }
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
    /// The short brand opening, played each time the app opens: when it starts, and when the person comes back
    /// to it after more than a quick switch. It sits over the app, which loads underneath it. A tap ends it.
    @State private var opening: OpeningStyle = OpeningGate.styleForThisLaunch()
    @State private var openingStarted = Date.now
    /// When the app last went to the background, so a quick switch away and back does not replay the opening.
    @State private var leftAt: Date?

    private var demoOver: Binding<Bool> {
        Binding(get: { model.demoStartedOver }, set: { model.demoStartedOver = $0 })
    }

    private var offering: Binding<Bool> {
        Binding(get: { model.offered != nil }, set: { showing in if !showing { model.declineOffer() } })
    }

    var body: some View {
        // A ZStack, not a Group: what is added to a Group goes on each screen inside it, so the opening would be
        // made anew, and its film start over, the moment the app has loaded.
        ZStack {
            switch model.phase {
            case .loading:
                ProgressView("Opening K12 Stack")
            case .setup:
                SetupView()
            case .signIn:
                SignInView()
            case .secondStep:
                SecondStepView()
            case .ready:
                HomeView()
            case .family:
                FamilyRootView()
            case .children:
                PictureClassView(device: model.classDevice, language: model.language) { Task { await model.closeClassHere() } }
            }
        }
        // A sensitive step asked for a fresh code (0288). Settings shows its own while it is open.
        .freshCodePrompt(active: !model.settingsOpen)
        // The language chosen in Settings, for the app's own words. Notes on work orders stay in English as well.
        .environment(\.locale, Locale(identifier: model.language.rawValue))
        // An overlay is only as big as what it lies on, and "Opening K12 Stack" is a few words wide. The whole
        // screen is taken here, so the opening fills it while the app is still loading, and a tap anywhere ends it.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            switch opening {
            case .film, .still:
                OpeningFilmView(style: opening, started: openingStarted, ready: model.phase != .loading) {
                    opening = .skipped
                } onSkip: {
                    withAnimation(.easeOut(duration: 0.2)) { opening = .skipped }
                } onUnplayable: {
                    openingStarted = .now
                    opening = .animated
                }
                .id(openingStarted)
                .transition(.opacity)
            case .animated:
                OpeningView(style: opening, started: openingStarted, ready: model.phase != .loading) { opening = .skipped }
                    .id(openingStarted)
                    .transition(.opacity)
            case .skipped:
                EmptyView()
            }
        }
        .alert("Use this server?", isPresented: offering, presenting: model.offered) { _ in
            Button("Use it") { Task { await model.acceptOffer() } }
            Button("Cancel", role: .cancel) { model.declineOffer() }
        } message: { address in
            Text("\(address.url.host() ?? address.url.absoluteString)\n\nAccept this only if your district gave you the link. You will be signed out of the server you use now.")
        }
        // The shared demo starts over at night, or when its owner says so, and this phone may be in it (0730).
        .alert("The demo started over", isPresented: demoOver) {
            Button("OK") {}
        } message: {
            Text("You are the same person, and everything is as it was in the morning.")
        }
        .task(id: model.sharedDemo) {
            while model.sharedDemo != nil, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(300))
                if !Task.isCancelled, scenePhase == .active { Task { await model.checkDemo() } }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                // Going away: put the opening's plain first frame up now, so coming back starts from it rather
                // than flashing the old screen first (and the app switcher shows no work).
                leftAt = .now
                OpeningGate.cameForSomething = false
                openingStarted = .distantFuture
                opening = OpeningGate.styleForThisLaunch()
            }
            if phase == .active, let away = leftAt.map({ Date.now.timeIntervalSince($0) }) {
                // Back again: play the opening over the refresh below, unless this was a quick switch or the
                // person came back for something.
                leftAt = nil
                let style = OpeningGate.styleOnReturn(away: away)
                if style == .skipped {
                    withAnimation(.easeOut(duration: 0.2)) { opening = .skipped }
                } else {
                    openingStarted = .now
                    opening = style
                }
            }
            // Coming back to the app asks the server again. Nothing shown is trusted from before.
            if phase == .active {
                model.mileage.resume()
            }
            if phase == .active { Task { await SchoolStore.shared.sendAll() } }
            if phase == .active { Task { await model.checkDemo() } }
            if phase == .active, model.phase == .ready {
                Task { await model.reload() }
                model.pickUpSharedPhoto()
            }
            if phase == .background, model.phase == .ready || model.phase == .family {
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
        // Remembered too, in case this happens while the app is still coming back from the background.
        OpeningGate.cameForSomething = true
        guard opening != .skipped else { return }
        withAnimation(.easeOut(duration: 0.2)) { opening = .skipped }
    }
}
