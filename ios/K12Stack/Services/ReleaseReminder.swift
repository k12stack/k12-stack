import Foundation
import K12StackCore
import UserNotifications

/// The reminder that a newly added phone may now release payment runs (2026-12-17). It is set on this phone only and
/// says what kind of thing it is, never the run's number or amount. Tapping it opens that run's release screen.
@MainActor
enum ReleaseReminder {
    nonisolated static let thread = "release"
    nonisolated static let linkKey = "link"

    /// Set when the window appears: what a tap on the reminder opens. A tap that launched the app waits for it.
    static var onOpen: ((URL) -> Void)? {
        didSet {
            guard let onOpen, let waiting else { return }
            self.waiting = nil
            onOpen(waiting)
        }
    }
    private static var waiting: URL?

    static func open(_ url: URL) {
        if let onOpen { onOpen(url) } else { waiting = url }
    }

    /// True once the reminder is set. Asks for permission to notify if the person hasn't been asked yet.
    static func schedule(run: String, at: Date) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let allowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard allowed else { return false }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Payment run")
        content.body = String(localized: "This phone can release payment runs now. Open K12 Stack to release.")
        content.sound = .default
        content.threadIdentifier = thread
        content.userInfo = [linkKey: AppLink.release(run).url.absoluteString]
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at)
        let request = UNNotificationRequest(identifier: PaymentRelease.reminderID(run: run), content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    /// The app's own link a reminder carries, or nil for anything else.
    nonisolated static func link(_ userInfo: [AnyHashable: Any]) -> URL? {
        guard let text = userInfo[linkKey] as? String, let url = URL(string: text), AppLink(url) != nil else { return nil }
        return url
    }
}
