import SwiftUI

@main
struct K12StackApp: App {
    @State private var model = AppModel()

    init() {
        // Mileage tracking, when the person turned it on, starts again here, also when the phone relaunches the
        // app in the background after a large move.
        MileageTracker.shared.resume()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.boot() }
                .onOpenURL { link in
                    // Only a district's setup link is taken here, and only after the person agrees to it.
                    // Sign-in comes back through the sign-in sheet, never through this door.
                    model.offer(link)
                }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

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
            }
        }
        .onChange(of: model.mileage.openedDay) { _, day in
            // The person tapped a mileage reminder.
            if day != nil { model.showDueMileage() }
        }
    }
}
