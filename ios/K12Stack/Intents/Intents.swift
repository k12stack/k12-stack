import AppIntents
import K12StackCore
import SwiftUI

// Every shortcut below needs the phone unlocked. Each one asks the district's server as the signed-in person.
// None of them holds a rule about who may see or send what, and none of them opens the app.

/// "Hey Siri, ask K12 Stack": any sentence, placed by the same assistant the app uses.
struct AskK12StackIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask K12 Stack"
    static let description = IntentDescription("Ask a question or start a request in your own words. K12 Stack answers as you, with your access.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "What you need", requestValueDialog: "What do you need?")
    var request: String

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        // "My work orders" and "what's my next work order" are answered from the Work Orders stack directly.
        if let place = Destination.match(request), place == .workOrders || place == .nextWorkOrder || place == .directions {
            let out = await Conversation.workOrders()
            return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
        }
        let assistant = Conversation.assistant()
        let first = await assistant.start(request)
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

/// "Am I low on any stock": the procurement stack's own answer.
struct CheckStockIntent: AppIntent {
    static let title: LocalizedStringResource = "Check stock"
    static let description = IntentDescription("Hear which stock items are at or under their reorder point.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Item")
    var item: String?

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        var facts: [String: JSONValue] = [:]
        if let item, !item.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { facts["item"] = .string(item) }
        let first = await assistant.open(.answer, key: "procurement.stock", said: "Am I low on any stock", facts: facts)
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

/// "Is there money in this account": the finance stack's own answer. Amounts stay on the screen unless the
/// person chose to hear them.
struct CheckAccountIntent: AppIntent {
    static let title: LocalizedStringResource = "Check a budget account"
    static let description = IntentDescription("Hear whether a budget account you can see has money available.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Account")
    var account: String?

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let named = (account ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let said = named.isEmpty ? "Is there money in this account" : "Is there money in \(named)"
        let first = await assistant.open(.answer, key: "finance.account", said: said)
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

/// "It's cold in my room": a maintenance request, read back before it is sent.
struct RoomTooColdIntent: AppIntent {
    static let title: LocalizedStringResource = "My room is too cold"
    static let description = IntentDescription("Start a maintenance request for a cold room. You hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: "facilities.request", said: "It is cold in my room")
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

struct RoomTooHotIntent: AppIntent {
    static let title: LocalizedStringResource = "My room is too hot"
    static let description = IntentDescription("Start a maintenance request for a hot room. You hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: "facilities.request", said: "It is hot in my room")
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

struct ReportProblemIntent: AppIntent {
    static let title: LocalizedStringResource = "Report a problem"
    static let description = IntentDescription("Start a maintenance request in your own words. You hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "What is wrong", requestValueDialog: "What is wrong?")
    var problem: String

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: "facilities.request", said: problem)
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

struct RequestTimeOffIntent: AppIntent {
    static let title: LocalizedStringResource = "Request time off"
    static let description = IntentDescription("Start an absence request. You hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "When", requestValueDialog: "Which day or days?")
    var when: String

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: "people.absence", said: "I need time off \(when)")
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

struct StartPurchaseIntent: AppIntent {
    static let title: LocalizedStringResource = "Start a purchase request"
    static let description = IntentDescription("Start a requisition. The stack's checks run and you hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "What you need", requestValueDialog: "What do you need to buy?")
    var item: String

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: "procurement.requisition", said: "I need to order \(item)")
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

/// "What is waiting on me": Siri says how many and shows the list. It never reads the items aloud,
/// because a title can name a student or a member of staff.
struct WaitingOnMeIntent: AppIntent {
    static let title: LocalizedStringResource = "What is waiting on me"
    static let description = IntentDescription("Hear how many things are waiting on you and see them on screen.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        do {
            let reply = try await Backend.shared.call(.my_work, .object([:]))
            if reply["allowed"]?.bool == false {
                let text = reply["reason"]?.string ?? "Open K12 Stack and sign in first."
                return .result(dialog: Conversation.dialog(text), view: VoiceCard(content: .note(text)))
            }
            let items = WorkItem.list(from: reply)
            return .result(dialog: Conversation.dialog(WorkItem.spokenCount(items.count)), view: VoiceCard(content: .work(items)))
        } catch {
            let text = Assistant.message(error)
            return .result(dialog: Conversation.dialog(text), view: VoiceCard(content: .note(text)))
        }
    }
}

/// "Take me to my next work order": driving directions in Maps to the campus of the next one, with the app closed.
struct DirectionsToNextWorkOrderIntent: AppIntent {
    static let title: LocalizedStringResource = "Directions to my next work order"
    static let description = IntentDescription("Get driving directions in Maps to the campus of your next work order.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & OpensIntent {
        let reply: JSONValue
        do {
            reply = try await Backend.shared.call(.my_work_orders, .object([:]))
        } catch {
            throw SpokenProblem(Assistant.message(error))
        }
        let list = WorkOrderList(json: reply)
        guard list.allowed else { throw SpokenProblem(list.reason ?? "Work orders are not part of your job here.") }
        guard let next = list.next else { throw SpokenProblem("You have no open work orders.") }
        guard let campus = next.campus, let url = Directions.url(to: campus) else {
            throw SpokenProblem("\(next.id) has no campus location on record, so I can't give directions.")
        }
        var said = "Directions to \(campus.name) for \(next.id), \(next.title)."
        if !next.room.isEmpty { said += " It is in room \(next.room)." }
        return .result(opensIntent: OpenURLIntent(url), dialog: Conversation.dialog(said))
    }
}

/// A sentence Siri says when a shortcut can't go on.
struct SpokenProblem: Error, CustomLocalizedStringResourceConvertible {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var localizedStringResource: LocalizedStringResource {
        LocalizedStringResource(stringLiteral: text)
    }
}

/// The phrases Siri knows from the day the app is installed. No setup by the person.
struct K12StackShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskK12StackIntent(),
            phrases: [
                "Ask \(.applicationName)",
                "Ask \(.applicationName) a question",
                "Tell \(.applicationName) something",
            ],
            shortTitle: "Ask K12 Stack",
            systemImageName: "bubble.left.and.text.bubble.right"
        )
        AppShortcut(
            intent: CheckStockIntent(),
            phrases: [
                "Am I low on any stock in \(.applicationName)",
                "Ask \(.applicationName) if I am low on any stock",
                "Check stock in \(.applicationName)",
            ],
            shortTitle: "Check stock",
            systemImageName: "shippingbox"
        )
        AppShortcut(
            intent: CheckAccountIntent(),
            phrases: [
                "Is there money in my account in \(.applicationName)",
                "Ask \(.applicationName) if there is money in my account",
                "Check a budget account in \(.applicationName)",
            ],
            shortTitle: "Check a budget account",
            systemImageName: "banknote"
        )
        AppShortcut(
            intent: RoomTooColdIntent(),
            phrases: [
                "Tell \(.applicationName) it's cold in my room",
                "Tell \(.applicationName) my room is cold",
                "It's cold in my room \(.applicationName)",
            ],
            shortTitle: "My room is too cold",
            systemImageName: "thermometer.snowflake"
        )
        AppShortcut(
            intent: RoomTooHotIntent(),
            phrases: [
                "Tell \(.applicationName) it's hot in my room",
                "Tell \(.applicationName) my room is hot",
                "It's hot in my room \(.applicationName)",
            ],
            shortTitle: "My room is too hot",
            systemImageName: "thermometer.sun"
        )
        AppShortcut(
            intent: ReportProblemIntent(),
            phrases: [
                "Report a problem in \(.applicationName)",
                "Report a problem with \(.applicationName)",
                "Start a work order in \(.applicationName)",
            ],
            shortTitle: "Report a problem",
            systemImageName: "wrench.and.screwdriver"
        )
        AppShortcut(
            intent: RequestTimeOffIntent(),
            phrases: [
                "Request time off in \(.applicationName)",
                "Tell \(.applicationName) I need time off",
            ],
            shortTitle: "Request time off",
            systemImageName: "calendar.badge.clock"
        )
        AppShortcut(
            intent: StartPurchaseIntent(),
            phrases: [
                "Start a purchase request in \(.applicationName)",
                "Tell \(.applicationName) I need to order something",
            ],
            shortTitle: "Start a purchase request",
            systemImageName: "cart"
        )
        AppShortcut(
            intent: WaitingOnMeIntent(),
            phrases: [
                "What is waiting on me in \(.applicationName)",
                "What needs me in \(.applicationName)",
                "Ask \(.applicationName) what is waiting on me",
            ],
            shortTitle: "What is waiting on me",
            systemImageName: "tray.full"
        )
        AppShortcut(
            intent: DirectionsToNextWorkOrderIntent(),
            phrases: [
                "Take me to my next work order in \(.applicationName)",
                "Directions to my next work order in \(.applicationName)",
                "Get me to my next job with \(.applicationName)",
            ],
            shortTitle: "Directions to next work order",
            systemImageName: "car.fill"
        )
    }
}
