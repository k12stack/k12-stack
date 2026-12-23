import BackgroundTasks
import Foundation
import K12StackCore
import UserNotifications

/// Approvals from a notification (see ApprovalAlerts in the core package for the rules).
///
/// - While the app is in the background, the phone looks at the person's list now and then (Background App Refresh,
///   when iOS allows it) and shows a notification for each new thing it can decide: the kind of ask only.
/// - Approve on the notification needs the phone unlocked with Face ID, Touch ID or the passcode. The app then reads
///   the to-do and the stack's checks fresh from the server and approves only when every check passes. Otherwise it
///   says to open the app; it never declines or holds from a notification.
/// - Review opens the decision card.
///
/// Nothing here needs push keys. Once the district's push keys exist, a push can wake the same check sooner.
@MainActor
enum ApprovalNotifier {
    nonisolated static let refreshTask = "org.k12stack.app.refresh"
    /// Set when the window appears: what Review (or a tap on the notification) opens. A tap that came first,
    /// as when the notification launched the app, waits for it.
    static var onReview: ((String?) -> Void)? {
        didSet {
            guard let onReview, let waiting = waitingReview else { return }
            waitingReview = nil
            onReview(waiting.item)
        }
    }
    private static var waitingReview: (item: String?, at: Date)?  // at: kept for a later expiry

    static func review(_ item: String?) {
        if let onReview { onReview(item) } else { waitingReview = (item, .now) }
    }

    /// Called once at launch: the two buttons a decision notification carries.
    static func registerCategory() {
        let approve = UNNotificationAction(identifier: ApprovalAlerts.approveAction, title: String(localized: "Approve"),
                                           options: [.authenticationRequired],
                                           icon: UNNotificationActionIcon(systemImageName: "checkmark.seal"))
        let review = UNNotificationAction(identifier: ApprovalAlerts.reviewAction, title: String(localized: "Review"),
                                          options: [.foreground],
                                          icon: UNNotificationActionIcon(systemImageName: "doc.text.magnifyingglass"))
        let category = UNNotificationCategory(identifier: ApprovalAlerts.category, actions: [approve, review], intentIdentifiers: [],
                                              hiddenPreviewsBodyPlaceholder: String(localized: "Something is waiting on you"),
                                              options: [])
        let center = UNUserNotificationCenter.current()
        center.getNotificationCategories { existing in
            var all = existing.filter { $0.identifier != ApprovalAlerts.category }
            all.insert(category)
            center.setNotificationCategories(all)
        }
    }

    /// After the list is read. In the foreground the person sees the list itself, so everything on it counts as
    /// told; in the background, new things get a notification.
    static func noticed(_ work: [WorkItem], inBackground: Bool) async {
        let seen = LocalSettings.alertedItems
        let fresh = ApprovalAlerts.fresh(in: work, seen: seen)
        // Keep only ids still on the list, so the record stays small.
        let onList = Set(work.map(\.id))
        LocalSettings.alertedItems = seen.intersection(onList).union(fresh.map(\.id))
        guard inBackground, !fresh.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        if fresh.count > ApprovalAlerts.most {
            let words = ApprovalAlerts.severalWords(fresh.count)
            await post(id: "k12.approvals.several", title: words.title, body: words.body, item: nil)
            return
        }
        for item in fresh {
            let words = ApprovalAlerts.words(for: item)
            await post(id: "k12.approval.\(item.id)", title: words.title, body: words.body, item: item.id)
        }
    }

    static func forgetAll() {
        LocalSettings.alertedItems = []
        LocalSettings.schoolSeenAt = nil
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix("k12.approval") }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    private static func post(id: String, title: String, body: String, item: String?) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "approvals"
        if let item {
            content.categoryIdentifier = ApprovalAlerts.category
            content.userInfo = [ApprovalAlerts.itemKey: item]
        }
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    // MARK: The buttons

    /// What came of an approval made away from the decision card (a notification or the Apple Watch).
    enum Checked: Equatable {
        case approved
        /// Not approved; the words are safe for the lock screen and the wrist.
        case notApproved(String)
    }

    /// Reads the to-do and the stack's checks fresh, and approves only on a clean pass.
    static func approveChecked(itemID: String) async -> Checked {
        let backend = Backend.shared
        var outcome = ApprovalAlerts.Outcome.review(String(localized: "Open K12 Stack to review it."))
        if let reply = try? await backend.call(.my_work, .object([:])) {
            let item = WorkItem.list(from: reply).first { $0.id == itemID }
            var review: ToDoReview?
            if let item, let answer = try? await backend.call(.my_work_review, ToDoReview.reviewArgs(item)) {
                review = ToDoReview(json: answer, title: item.title)
            }
            outcome = ApprovalAlerts.outcome(item: item, review: review)
        }
        switch outcome {
        case let .approve(call, args):
            let reply = try? await backend.call(call, args)
            if let reply, reply["allowed"]?.bool != false { return .approved }
            return .notApproved(reply?["reason"]?.string == nil
                ? String(localized: "It wasn't approved. Open K12 Stack to review it.")
                : String(localized: "It wasn't approved: the stack's rules stopped it. Open K12 Stack to see why."))
        case let .review(why):
            return .notApproved(why)
        }
    }

    /// Approve on the notification, after the phone was unlocked.
    static func approve(itemID: String) async {
        let checked = await approveChecked(itemID: itemID)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["k12.approval.\(itemID)"])
        switch checked {
        case .approved:
            await post(id: "k12.approval.done.\(itemID)", title: "K12 Stack", body: String(localized: "Approved. It's in your history in K12 Stack."), item: nil)
        case let .notApproved(why):
            await post(id: "k12.approval.done.\(itemID)", title: "K12 Stack", body: why, item: itemID)
        }
    }

    // MARK: Background App Refresh

    /// Asks iOS for a look at the list in a while. iOS decides when, or whether, it runs.
    static func scheduleRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: refreshTask)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// The background look: the list only, as the signed-in person.
    static func refreshInBackground() async {
        scheduleRefresh()
        if let since = LocalSettings.schoolSeenAt { return await schoolNews(since: since) }
        guard let reply = try? await Backend.shared.call(.my_work, .object([:])) else { return }
        await noticed(WorkItem.list(from: reply), inBackground: true)
    }

    /// The background look for a parent or a student (0553): the server answers yes or no, and the notice names no child,
    /// grade or amount. One notice until they open the app again.
    private static func schoolNews(since: Date) async {
        guard let reply = try? await Backend.shared.call(.family_news, .object(["p_since": .string(since.ISO8601Format())])),
              let words = FamilyApp.notice(reply) else { return }
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .authorized else { return }
        LocalSettings.schoolSeenAt = Date()
        await post(id: "k12.approval.school", title: words.title, body: String(localized: "There's something new from school. Open K12 Stack."), item: nil)
    }

    /// Asked for in the family's and the student's own More screen.
    static func allowSchoolNotices() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func schoolNoticesAllowed() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
    }
}
