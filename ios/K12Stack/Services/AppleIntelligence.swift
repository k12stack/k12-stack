import Foundation
import FoundationModels
import K12StackCore

/// Apple Intelligence, running on this phone. It helps in two places only: working out where in the app a
/// sentence wants to go when the words alone don't say, and writing troubleshooting ideas for a work order.
/// The district's own check (ai_check) is asked first, every time, as the web App does for its on-device model.
/// Only the check goes to the server; the sentence and the work order stay on the phone.
@MainActor
enum AppleIntelligence {
    /// Why it can't help right now, in words for the person, or nil when it can.
    static func unavailableReason() -> String? {
        switch SystemLanguageModel.default.availability {
        case .available:
            return nil
        case .unavailable(.deviceNotEligible):
            return "This iPhone does not have Apple Intelligence."
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Apple Intelligence is turned off in Settings."
        case .unavailable(.modelNotReady):
            return "Apple Intelligence is still getting ready on this iPhone. Try again later."
        case .unavailable:
            return "Apple Intelligence is not available right now."
        }
    }

    /// The district's answer for this use. Returns why not, or nil when it may be used.
    static func districtRefusal(_ use: OnDeviceAI.Use) async -> String? {
        do {
            let reply = try await Backend.shared.call(.ai_check, OnDeviceAI.checkArgs(use))
            return OnDeviceAI.refusal(reply)
        } catch {
            return Assistant.message(error)
        }
    }

    /// Where in the app a sentence wants to go, or nil when no place fits or Apple Intelligence can't be used.
    static func destination(for sentence: String) async -> Destination? {
        guard unavailableReason() == nil, await districtRefusal(.navigate) == nil else { return nil }
        let session = LanguageModelSession(instructions: Destination.modelInstructions)
        guard let reply = try? await session.respond(to: "Sentence: \(sentence)") else { return nil }
        return Destination.fromModel(reply.content)
    }

    enum Problem: Error {
        case unavailable(String)
    }

    /// Up to five things to check first, written on this phone. Only ideas: the technician decides.
    static func troubleshootingIdeas(for order: WorkOrder) async throws -> [String] {
        if let why = unavailableReason() { throw Problem.unavailable(why) }
        if let why = await districtRefusal(.troubleshoot) { throw Problem.unavailable(why) }
        let session = LanguageModelSession(instructions: Troubleshoot.instructions)
        let reply = try await session.respond(to: Troubleshoot.prompt(for: order))
        let ideas = Troubleshoot.ideas(from: reply.content)
        if ideas.isEmpty { throw Problem.unavailable("Apple Intelligence had no ideas for this one.") }
        return ideas
    }
}
