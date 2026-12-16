import Foundation
import K12StackCore
import WatchConnectivity

/// The watch's only way out: a WatchConnectivity message to the paired iPhone.
final class PhoneLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = PhoneLink()

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func ask(_ ask: WatchAsk) async -> WatchReply {
        let session = WCSession.default
        if session.activationState != .activated {
            session.activate()
            try? await Task.sleep(for: .milliseconds(600))
        }
        guard session.activationState == .activated, session.isReachable, let data = WatchDesk.encode(ask) else {
            return .noPhone
        }
        return await withCheckedContinuation { (done: CheckedContinuation<WatchReply, Never>) in
            let once = Once(done)
            session.sendMessageData(data, replyHandler: { reply in
                once.resume(WatchDesk.reply(from: reply) ?? .unreadable)
            }, errorHandler: { _ in
                once.resume(.noPhone)
            })
        }
    }
}

/// Resumes the waiting ask exactly once, whichever handler WatchConnectivity calls.
private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<WatchReply, Never>?
    init(_ continuation: CheckedContinuation<WatchReply, Never>) { self.continuation = continuation }
    func resume(_ reply: WatchReply) {
        lock.lock()
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume(returning: reply)
    }
}
