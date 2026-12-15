import AppIntents
import K12StackCore
import SwiftUI

/// What Siri says and shows at the end of one ask.
struct Spoken {
    var dialog: String
    var card: VoiceCard.Content
}

/// The card beside Siri's reply. One view for every ending, so every shortcut returns the same kind of result.
struct VoiceCard: View {
    indirect enum Content {
        case answer(AnswerReply, title: String)
        case check(CheckCard)
        case sent(SentResult)
        case measures([Measure])
        case work([WorkItem])
        case workOrders(WorkOrderList)
        case note(String)
        /// More than one answer to one question, as when someone who reads maintenance and technology asks
        /// how many work orders are open.
        case several([Content])
    }

    let content: Content

    var body: some View {
        VoiceCardBody(content: content)
            .padding(.horizontal)
    }
}

/// What a voice card shows, without its margin, so several can stand in one card.
struct VoiceCardBody: View {
    let content: VoiceCard.Content

    var body: some View {
        switch content {
        case let .answer(reply, title): AnswerCard(reply: reply, title: title)
        case let .check(card): CheckCardView(card: card)
        case let .sent(result): SentCard(result: result)
        case let .measures(found): MeasuresCard(measures: found)
        case let .work(items): WorkCard(items: items)
        case let .workOrders(list): WorkOrdersCard(list: list)
        case let .note(text): NoteCard(text: text)
        case let .several(parts):
            VStack(spacing: 12) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    AnyView(VoiceCardBody(content: part))
                }
            }
        }
    }
}

/// The request as it is shown while Siri waits for a yes.
struct ConfirmCard: View {
    let card: CheckCard

    nonisolated init(card: CheckCard) {
        self.card = card
    }

    var body: some View {
        CheckCardView(card: card)
            .padding(.horizontal)
    }
}

/// Carries one ask from the first sentence to its end with the app closed. It uses the same assistant as the
/// app's own screen. Every answer and every request goes through the district's server as the signed-in
/// person, so Siri can reach exactly what that person can reach and nothing more.
@MainActor
enum Conversation {
    /// More questions than this and the request is better finished on the screen.
    static let questionLimit = 8

    static func assistant() -> Assistant {
        Assistant(server: Backend.shared, myRoom: LocalSettings.myRoom)
    }

    /// The person's work orders, said aloud and shown: how many, and the next one with where it is.
    static func workOrders() async -> Spoken {
        do {
            let list = WorkOrderList(json: try await Backend.shared.call(.my_work_orders, .object([:])))
            guard list.allowed else {
                let text = list.reason ?? "Work orders are not part of your job here."
                return Spoken(dialog: text, card: .note(text))
            }
            return Spoken(dialog: list.spoken, card: .workOrders(list))
        } catch {
            let text = Assistant.message(error)
            return Spoken(dialog: text, card: .note(text))
        }
    }

    /// What is waiting on the person: how many, said aloud, and the list on screen. The items are never read
    /// aloud, because a title can name a student or a member of staff.
    static func waitingOnMe() async -> Spoken {
        do {
            let reply = try await Backend.shared.call(.my_work, .object([:]))
            if reply["allowed"]?.bool == false {
                let text = reply["reason"]?.string ?? "Open K12 Stack and sign in first."
                return Spoken(dialog: text, card: .note(text))
            }
            let items = WorkItem.list(from: reply)
            return Spoken(dialog: WorkItem.spokenCount(items.count), card: .work(items))
        } catch {
            let text = Assistant.message(error)
            return Spoken(dialog: text, card: .note(text))
        }
    }

    /// One of the one-breath questions. The person hears each answer of the topic that their role is offered, in
    /// turn, and nothing their role is not offered: the server decides that on every call.
    static func ask<I: AppIntent>(_ topic: AskTopic, for intent: I, more: IntentParameter<String?>) async throws -> Spoken {
        let assistant = assistant()
        let offers: [Offer]
        do {
            offers = try await assistant.offers()
        } catch {
            let text = Assistant.message(error)
            return Spoken(dialog: text, card: .note(text))
        }
        let keys = topic.offered(in: offers)
        guard !keys.isEmpty else {
            // Someone who is not signed in is offered nothing, and hears the server's own reason.
            if offers.isEmpty, let key = topic.keys.first {
                return try await carry(await assistant.open(.answer, key: key, said: topic.said), for: intent, more: more, with: assistant)
            }
            return Spoken(dialog: topic.notMine, card: .note(topic.notMine))
        }
        var parts: [Spoken] = []
        for key in keys {
            let first = await assistant.open(.answer, key: key, said: topic.said)
            parts.append(try await carry(first, for: intent, more: more, with: assistant))
        }
        guard parts.count > 1 else { return parts[0] }
        return Spoken(dialog: parts.map(\.dialog).joined(separator: " "), card: .several(parts.map(\.card)))
    }

    static func dialog(_ text: String) -> IntentDialog {
        IntentDialog(stringLiteral: text)
    }

    /// A question as it is said aloud: with a few of the choices, when there are few enough to say.
    static func spoken(_ question: Question) -> String {
        let labels = question.choices.map(\.label)
        guard (2...4).contains(labels.count) else { return question.text }
        let list = labels.dropLast().joined(separator: ", ") + " or " + (labels.last ?? "")
        return "\(question.text) You can say \(list)."
    }

    /// Reads a request back, shows it, and waits for a yes. It throws when the person says no, cancels or
    /// does not answer, so the caller never reaches its send. It runs off the main actor because the system
    /// takes the card's builder across to its own process.
    nonisolated static func confirm<I: AppIntent>(_ card: CheckCard, saying dialog: IntentDialog, for intent: I) async throws {
        try await intent.requestConfirmation(
            conditions: [],
            actionName: .send,
            dialog: dialog,
            showDialogAsPrompt: true
        ) {
            ConfirmCard(card: card)
        }
    }

    /// Takes a turn to its end: asks what is missing, reads a request back, and sends only after a yes.
    static func carry<I: AppIntent>(
        _ first: Turn,
        for intent: I,
        more: IntentParameter<String?>,
        with assistant: Assistant
    ) async throws -> Spoken {
        var turn = first
        var asked = 0
        while case let .ask(question, pending) = turn {
            asked += 1
            guard asked <= questionLimit else {
                let text = "That takes more questions than I can ask by voice. Open K12 Stack to finish it. Nothing was sent."
                return Spoken(dialog: text, card: .note(text))
            }
            let heard: String? = try await more.requestValue(dialog(spoken(question)))
            let said = (heard ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !said.isEmpty else {
                let text = pending.offer.kind == .process ? "I did not catch that. Nothing was sent." : "I did not catch that."
                return Spoken(dialog: text, card: .note(text))
            }
            turn = await assistant.reply(said, to: pending)
        }

        switch turn {
        case let .answer(reply, offer):
            return Spoken(dialog: reply.spoken(sayAmounts: LocalSettings.sayAmounts), card: .answer(reply, title: offer.title))

        case let .check(card, lead, pending):
            let opening = lead.isEmpty ? "" : lead + " "
            guard card.ready, pending.ready else {
                return Spoken(dialog: opening + card.readBack + " Open K12 Stack to change it. Nothing was sent.", card: .check(card))
            }
            // The request is read back and shown. It goes only after a yes. A no, or no answer, ends here
            // with nothing sent, because the line below throws before the send is reached.
            try await confirm(card, saying: dialog(opening + card.readBack), for: intent)
            switch await assistant.send(pending) {
            case let .sent(result):
                return Spoken(dialog: result.sentence, card: .sent(result))
            case let .refused(text):
                return Spoken(dialog: text, card: .note(text))
            default:
                let text = "I could not tell whether it was sent. Check in K12 Stack before sending it again."
                return Spoken(dialog: text, card: .note(text))
            }

        case let .sent(result):
            return Spoken(dialog: result.sentence, card: .sent(result))

        case let .measures(found):
            // A number can be a sensitive one, so it is said aloud only when the person chose that.
            let text: String
            if LocalSettings.sayAmounts {
                text = found.prefix(3).map { "\($0.label): \($0.value)." }.joined(separator: " ")
            } else {
                text = found.count == 1 ? "I found it. It is on your screen." : "I found \(found.count) numbers. They are on your screen."
            }
            return Spoken(dialog: text, card: .measures(found))

        case let .unknown(text), let .refused(text), let .dropped(text):
            return Spoken(dialog: text, card: .note(text))

        case .ask:
            let text = "Open K12 Stack to finish that. Nothing was sent."
            return Spoken(dialog: text, card: .note(text))
        }
    }
}
