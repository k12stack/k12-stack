import Foundation
import FoundationModels
import K12StackCore

/// Apple Intelligence, running on this phone. It works out where in the app a sentence wants to go, writes
/// troubleshooting ideas, gives the first answer in a work order's Help chat, tidies a spoken note, puts a Spanish
/// note into English when Apple's translation can't, and reads out a work order or what is waiting on the person.
/// The district's own check (ai_check) is asked first, as the web App does for its on-device model. Only the check
/// goes to the server; the sentence, the note and the work order stay on the phone. When Apple Intelligence isn't on
/// the phone or the district says no, each caller has a plain way instead.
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

    /// True when the phone's model can work in this language.
    static func speaks(_ language: AppLanguage) -> Bool {
        SystemLanguageModel.default.supportedLanguages.contains { $0.languageCode?.identifier == language.rawValue }
    }

    /// When the district last said yes to each use. A yes holds for ten minutes, so a chat or a note doesn't ask
    /// the server before every line; a no or a failed check is asked again next time.
    private static var allowedAt: [OnDeviceAI.Use: Date] = [:]

    /// The district's answer for this use. Returns why not, or nil when it may be used.
    static func districtRefusal(_ use: OnDeviceAI.Use) async -> String? {
        if let at = allowedAt[use], Date().timeIntervalSince(at) < 600 { return nil }
        do {
            let reply = try await Backend.shared.call(.ai_check, OnDeviceAI.checkArgs(use))
            let refusal = OnDeviceAI.refusal(reply)
            if refusal == nil { allowedAt[use] = Date() }
            return refusal
        } catch {
            return Assistant.message(error)
        }
    }

    enum Problem: Error {
        case unavailable(String)
    }

    /// Asks the phone's model, after checking the phone and the district. Throws with words for the person.
    private static func ask(_ use: OnDeviceAI.Use, instructions: String, prompt: String, language: AppLanguage? = nil,
                            temperature: Double? = nil) async throws -> String {
        if let why = unavailableReason() { throw Problem.unavailable(why) }
        if let language, !speaks(language) { throw Problem.unavailable("Apple Intelligence on this iPhone doesn't work in \(language.name) yet.") }
        if let why = await districtRefusal(use) { throw Problem.unavailable(why) }
        let session = LanguageModelSession(instructions: instructions)
        let options = temperature.map { GenerationOptions(temperature: $0) } ?? GenerationOptions()
        let reply = try await session.respond(to: prompt, options: options)
        return reply.content
    }

    /// Where in the app a sentence wants to go, or nil when no place fits or Apple Intelligence can't be used.
    static func destination(for sentence: String) async -> Destination? {
        guard unavailableReason() == nil, await districtRefusal(.navigate) == nil else { return nil }
        let session = LanguageModelSession(instructions: Destination.modelInstructions)
        guard let reply = try? await session.respond(to: "Sentence: \(sentence)") else { return nil }
        return Destination.fromModel(reply.content)
    }

    /// A question the stacks' phrases did not place. The phone's model looks up the person's own answers, as the
    /// person, by the keys the server offered them, then writes one lead sentence from what came back. Returns the
    /// lead and the lookups, or nil when nothing fit or Apple Intelligence can't be used. Nothing is sent or changed.
    static func answers(for sentence: String, assistant: Assistant, language: AppLanguage) async -> (lead: String?, turns: [Turn])? {
        guard unavailableReason() == nil, speaks(language), await districtRefusal(.ask) == nil,
              let offers = try? await assistant.offers(), offers.contains(where: { $0.kind == .answer })
        else { return nil }
        let found = FoundAnswers()
        let tool = LookUpAnswer(assistant: assistant, said: sentence, offers: offers, found: found)
        let session = LanguageModelSession(tools: [tool], instructions: PhoneAsk.instructions(offers, language: language))
        guard let reply = try? await session.respond(to: sentence, options: GenerationOptions(temperature: 0.2)) else { return nil }
        let turns = await found.turns
        guard !turns.isEmpty else { return nil }
        return (PhoneAsk.lead(reply.content, from: turns), turns)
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

    /// The first answer in the Help chat, written on this phone. Throws when the phone can't answer, and the chat
    /// then asks ChatGPT or Claude instead.
    static func helpAnswer(for order: WorkOrder, turns: [HelpTurn], language: AppLanguage) async throws -> String {
        let reply = try await ask(.help, instructions: PhoneHelp.instructions(language),
                                  prompt: PhoneHelp.prompt(for: order, turns: turns), language: language)
        let text = PhoneAI.plain(reply)
        if text.isEmpty { throw Problem.unavailable("Apple Intelligence had no answer for this one.") }
        return text
    }

    /// A tidy version of a note, and whether Apple Intelligence wrote it. Without it, or when its version changed a
    /// number, the plain tidy is used. Nothing is saved: the person reads it first.
    static func tidy(_ note: String, language: AppLanguage) async -> (text: String, onPhone: Bool) {
        if let reply = try? await ask(.tidyNote, instructions: NoteTidy.instructions(language),
                                      prompt: NoteTidy.prompt(note), language: language, temperature: 0.2),
           let text = NoteTidy.accept(reply, for: note) {
            return (text, true)
        }
        return (NoteTidy.basic(note), false)
    }

    /// Spanish into English with the phone's model, for when Apple's translation has no Spanish downloaded.
    static func toEnglish(_ spanish: String) async throws -> String {
        guard speaks(.spanish) else { throw Problem.unavailable("Apple Intelligence on this iPhone doesn't read Spanish yet.") }
        let reply = try await ask(.translate, instructions: PhoneTranslate.instructions,
                                  prompt: PhoneTranslate.prompt(spanish), language: .english, temperature: 0.1)
        guard let english = PhoneTranslate.accept(reply, for: spanish) else {
            throw Problem.unavailable("The translation changed a number, so it was not used.")
        }
        return english
    }

    /// A short read-out of a work order. Without Apple Intelligence, it is made from the work order's own fields.
    static func summary(of order: WorkOrder, partsUsed: Int, language: AppLanguage) async -> ReadOut {
        if let reply = try? await ask(.summarize, instructions: PhoneSummary.workOrderInstructions(language),
                                      prompt: PhoneSummary.workOrderPrompt(order, partsUsed: partsUsed), language: language) {
            let text = PhoneAI.plain(reply)
            if !text.isEmpty { return ReadOut(shown: text, spoken: text, onPhone: true) }
        }
        let plain = PhoneSummary.plain(order)
        return ReadOut(shown: plain, spoken: plain, onPhone: false)
    }

    /// What is waiting on the person. What is said aloud is only how many and from where; Apple Intelligence's
    /// summary, which may name what the items are, is shown on the screen and not read out.
    static func summary(of items: [WorkItem], mileageDays: Int, language: AppLanguage) async -> ReadOut {
        let spoken = PhoneSummary.waitingSpoken(items, mileageDays: mileageDays)
        guard !items.isEmpty,
              let reply = try? await ask(.summarize, instructions: PhoneSummary.waitingInstructions(language),
                                         prompt: PhoneSummary.waitingPrompt(items, mileageDays: mileageDays), language: language)
        else { return ReadOut(shown: spoken, spoken: spoken, onPhone: false) }
        let text = PhoneAI.plain(reply)
        return ReadOut(shown: text.isEmpty ? spoken : text, spoken: spoken, onPhone: !text.isEmpty)
    }
}

/// The answers the phone's model looked up for one question, in the order it asked.
actor FoundAnswers {
    private(set) var turns: [Turn] = []

    func add(_ turn: Turn) { turns.append(turn) }
}

/// The one tool the phone's model gets: look up one of the person's own answers by its key. The server answers as
/// the person, so the model sees only what that person's screen would show.
struct LookUpAnswer: Tool {
    let name = "lookUpAnswer"
    let description = "Looks up one K12 Stack answer for the person by its key from the list, and returns what their district's records say."
    let assistant: Assistant
    let said: String
    let offers: [Offer]
    let found: FoundAnswers

    @Generable
    struct Arguments {
        @Guide(description: "The key of one answer from the list, written exactly as it appears there")
        var key: String
    }

    func call(arguments: Arguments) async throws -> String {
        guard let key = PhoneAsk.key(arguments.key, among: offers) else { return PhoneAsk.unknownKey }
        guard await found.turns.count < PhoneAsk.maxLookUps else { return PhoneAsk.enough }
        let turn = await assistant.open(.answer, key: key, said: said)
        await found.add(turn)
        return PhoneAsk.toolText(turn)
    }
}

/// A summary: the words on the screen, the words said aloud, and whether Apple Intelligence wrote them.
struct ReadOut: Equatable {
    var shown: String
    var spoken: String
    var onPhone: Bool
}
