import Foundation

/// Approvals from a notification. When something the phone can decide lands on the person's list while the app is
/// in the background, the phone shows a notification that names only the kind of ask (the lock-screen rule: no
/// vendor, amount, name or date), with Approve and Review. Approve needs the phone unlocked (Face ID, Touch ID or
/// the passcode), and then it approves only when the stack's own checks all pass, exactly as the decision card
/// would recommend; anything less opens nothing and asks the person to review it in the app.
public enum ApprovalAlerts {
    public static let category = "k12.approval"
    public static let approveAction = "k12.approval.approve"
    public static let reviewAction = "k12.approval.review"
    /// Key of the to-do's id (WorkItem.id) in the notification. An internal number, never a record's words.
    public static let itemKey = "item"
    /// At most this many new notifications at once; more than that is one "several things" notification.
    public static let most = 3

    /// The to-dos to tell the person about: ones the phone can decide that they have not been told about.
    public static func fresh(in work: [WorkItem], seen: Set<String>) -> [WorkItem] {
        work.filter { !seen.contains($0.id) && notifies($0) && Decision.make(for: $0, tone: nil, recommend: nil)?.option(.approve) != nil }
    }

    /// Business and Finance's own steps are taken on the website (Thomas, Dec 19), so the phone never offers them.
    /// Approving a plan, accepting federal documentation and closing a Board directive are read first, so they are
    /// never approved from the lock screen either.
    static func notifies(_ item: WorkItem) -> Bool {
        if ["planning.approve", "planning.action", "federal_programs.review", "governance.owned"].contains(item.source) { return false }
        guard item.source == "finance.needs_me" else { return true }
        return Decision.kind(item) == "Approve a requisition"
    }

    /// Whether Approve may be pressed without opening the app: a department's money approval takes Face ID in the app
    /// (0273), so its notification and the watch only show it.
    public static func approvesWithoutTheApp(_ item: WorkItem) -> Bool {
        guard notifies(item), let option = Decision.make(for: item, tone: nil, recommend: nil)?.option(.approve) else { return false }
        return !option.faceID
    }

    /// What the notification says: the kind of ask only.
    public static func words(for item: WorkItem) -> (title: String, body: String) {
        switch (item.source, Decision.kind(item)) {
        case ("people.absences", _):
            return ("Human Resource", "A leave request is waiting for your decision.")
        case ("finance.needs_me", "Approve a requisition"):
            return ("Finance", "A requisition is waiting for your approval.")
        case (Signatures.ToDo.source, _):
            // The kind only: a document's title can name a person.
            return ("Signatures", "A document is waiting for your signature.")
        default:
            return ("K12 Stack", "Something is waiting on you.")
        }
    }

    public static func severalWords(_ count: Int) -> (title: String, body: String) {
        ("K12 Stack", "\(count) things are waiting on you.")
    }

    public enum Outcome: Equatable, Sendable {
        /// Approve with this function and these arguments.
        case approve(ServerCall, JSONValue)
        /// Not from a notification: the reason, in words safe for the lock screen.
        case review(String)
    }

    /// Whether Approve from the notification may go ahead, decided from the item as it stands now and the stack's
    /// own review of it. Only a clear pass approves: the stack recommends approval, or every check it ran passed.
    public static func outcome(item: WorkItem?, review: ToDoReview?) -> Outcome {
        guard let item else { return .review("It's no longer waiting on you.") }
        guard notifies(item) else { return .review("Open K12 Stack to review it.") }
        guard let review, review.allowed, let card = review.card else { return .review("Open K12 Stack to review it.") }
        let checksPass = card.tone == "ok" && !card.reasons.isEmpty && card.reasons.allSatisfy { $0.ok == true }
        let recommended = review.recommend == "approve" || (review.recommend == nil && checksPass)
        guard recommended, review.recommend != "hold", review.recommend != "decline", card.tone != "bad",
              let decision = Decision.make(for: item, tone: card.tone, recommend: review.recommend),
              decision.recommended == .approve,
              let option = decision.option(.approve), !option.needsReason, let call = option.call,
              let args = Decision.args(option, item: item, reason: "")
        else { return .review("A check needs your eye. Open K12 Stack to review it.") }
        guard !option.faceID else { return .review("Approving this takes Face ID. Open K12 Stack to approve it.") }
        return .approve(call, args)
    }
}
