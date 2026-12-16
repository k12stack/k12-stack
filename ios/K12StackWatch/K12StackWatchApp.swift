import K12StackCore
import SwiftUI

/// K12 Stack on Apple Watch: quick approvals, urgent work orders and spoken close notes.
/// It holds no sign-in and reaches no server; everything goes through the iPhone (PhoneLink).
@main
struct K12StackWatchApp: App {
    @State private var desk = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchHome()
                .environment(desk)
        }
    }
}

/// What the wrist shows, kept in memory only. Nothing is saved on the watch.
@MainActor
@Observable
final class WatchModel {
    private(set) var snapshot: WatchSnapshot?
    private(set) var message = ""
    private(set) var working = false

    func look() async {
        await send(.look)
    }

    /// Sends an ask to the iPhone and shows what came back. True when it was done.
    @discardableResult
    func send(_ ask: WatchAsk) async -> Bool {
        working = true
        defer { working = false }
        let reply = await PhoneLink.shared.ask(ask)
        if let fresh = reply.snapshot { snapshot = fresh }
        if case .look = ask, reply.done { message = "" } else { message = reply.message }
        if reply == .signedOut || reply == .noPhone { snapshot = nil }
        return reply.done
    }
}
