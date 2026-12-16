#if K12_WATCH
import Foundation
import K12StackCore
import WatchConnectivity

/// The iPhone's side of the Apple Watch app (see Watch.swift in the core package for the rules).
///
/// The watch holds no sign-in and reaches no server. It sends a WatchAsk here; the iPhone answers as the signed-in
/// person, through the same server checks the app uses, and sends back what the wrist may show. The iPhone may be
/// locked or the app closed: iOS wakes the app in the background for the message.
final class WatchLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = WatchLink()

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data, replyHandler: @escaping (Data) -> Void) {
        let slot = ReplySlot(replyHandler)
        guard let ask = WatchDesk.ask(from: messageData) else { slot.send(.unreadable); return }
        Task { slot.send(await Self.answer(ask)) }
    }

    static func answer(_ ask: WatchAsk) async -> WatchReply {
        let backend = Backend.shared
        guard await backend.session() != nil else { return .signedOut }
        switch ask {
        case .look:
            return await look()
        case let .approve(item):
            // Off until the person turns it on, and then only a clean pass, checked fresh (ApprovalNotifier).
            guard LocalSettings.watchApprovals else { return .approvalsOff }
            switch await ApprovalNotifier.approveChecked(itemID: item) {
            case .approved:
                return await look(done: true, message: String(localized: "Approved. It's in your history in K12 Stack."))
            case let .notApproved(why):
                return await look(done: false, message: why)
            }
        case .start, .close:
            if case let .close(_, note) = ask, let problem = CloseOutStep.completeProblem(note: NoteText.english(of: note)) {
                return WatchReply(done: false, message: problem)
            }
            guard let change = WatchDesk.change(for: ask) else { return .unreadable }
            do {
                let reply = try await backend.call(change.call, change.args)
                if reply["allowed"]?.bool == false {
                    return WatchReply(done: false, message: reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that."))
                }
                let words: String
                switch ask {
                case let .start(id): words = String(localized: "\(id) is in progress.")
                case let .close(id, _): words = String(localized: "\(id) is closed. Nice work.")
                default: words = ""
                }
                return await look(done: true, message: words)
            } catch where Outbox.isOffline(error) {
                return .needsSignal
            } catch {
                return WatchReply(done: false, message: Assistant.message(error))
            }
        }
    }

    /// What the wrist shows, read fresh: approvals only while the person has them on.
    private static func look(done: Bool = true, message: String = "") async -> WatchReply {
        let backend = Backend.shared
        let on = LocalSettings.watchApprovals
        var approvals: [WatchApproval] = []
        if on, let reply = try? await backend.call(.my_work, .object([:])) {
            approvals = WatchDesk.approvals(from: WorkItem.list(from: reply))
        }
        do {
            let reply = try await backend.call(.my_work_orders, .object([:]))
            let jobs = WatchDesk.jobs(from: WorkOrderList(json: reply))
            return WatchReply(done: done, message: message, snapshot: WatchSnapshot(approvals: approvals, jobs: jobs, approvalsOn: on))
        } catch where Outbox.isOffline(error) {
            return message.isEmpty ? .needsSignal : WatchReply(done: done, message: message)
        } catch {
            return WatchReply(done: false, message: Assistant.message(error))
        }
    }
}

/// WatchConnectivity's reply handler, carried into the task that answers it. It is called once.
private struct ReplySlot: @unchecked Sendable {
    let handler: (Data) -> Void
    init(_ handler: @escaping (Data) -> Void) { self.handler = handler }
    func send(_ reply: WatchReply) { handler(WatchDesk.encode(reply)) }
}
#endif
