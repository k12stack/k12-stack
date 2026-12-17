import AppIntents
import K12StackCore
import SwiftUI

// The questions and the work order walk-through added with Core 0228. Like every shortcut in the app, each one needs
// the phone unlocked, asks the district's server as the signed-in person, and does not open the app.

/// The questions a person can ask in one breath. Siri matches the words below inside the shortcut's phrases, so
/// "How many requisitions need my approval in K12 Stack" picks the approvals question.
enum TopicChoice: String, AppEnum {
    case approvals
    case workOrders
    case closeTime
    case cleanliness
    case kpis
    case contractorPay
    case oldInvoices
    case leaveBalance
    case myRequests
    case stock
    case budgetAccount
    case bus
    case myTrips

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Question"

    static let caseDisplayRepresentations: [TopicChoice: DisplayRepresentation] = [
        .approvals: DisplayRepresentation(
            title: "Requisitions waiting for my approval",
            synonyms: ["how many requisitions need my approval", "requisitions that need my approval", "my approvals",
                       "requisitions to approve"]),
        .workOrders: DisplayRepresentation(
            title: "How many work orders are open",
            synonyms: ["how many work orders are in the system", "how many work orders are open", "open work orders",
                       "the work order backlog", "how many tickets are open"]),
        .closeTime: DisplayRepresentation(
            title: "Time to resolve work orders",
            synonyms: ["what's our mean time to resolution", "mean time to resolution",
                       "what's the average time to close a work order", "average time to close a work order",
                       "how long work orders take"]),
        .cleanliness: DisplayRepresentation(
            title: "How clean our campuses are",
            synonyms: ["how clean are our campuses", "how clean are the campuses", "campus cleanliness",
                       "custodial walkthroughs"]),
        .kpis: DisplayRepresentation(
            title: "My KPIs",
            synonyms: ["list my KPIs", "my dashboard numbers", "how are we doing", "my measures"]),
        .contractorPay: DisplayRepresentation(
            title: "Time to pay contractors",
            synonyms: ["what's the average time to pay my contractors", "how long it takes to pay contractors",
                       "average time to pay contractors", "contractor pay applications"]),
        .oldInvoices: DisplayRepresentation(
            title: "Invoices over 40 days old",
            synonyms: ["are there any invoices over 40 days old", "old invoices", "unpaid invoices",
                       "invoices past due"]),
        .leaveBalance: DisplayRepresentation(
            title: "My leave balance",
            synonyms: ["what's my leave balance", "how many sick days do I have", "my sick days", "my leave"]),
        .myRequests: DisplayRepresentation(
            title: "Where my requests stand",
            synonyms: ["where is my work order", "the status of my work orders", "where is my ticket", "my requests"]),
        .stock: DisplayRepresentation(
            title: "Stock that is running low",
            synonyms: ["am I low on any stock", "low stock", "what needs reordering"]),
        .budgetAccount: DisplayRepresentation(
            title: "Money in a budget account",
            synonyms: ["is there money in my account", "is there money in this account", "my budget account"]),
        .bus: DisplayRepresentation(
            title: "Where a bus is",
            synonyms: ["where is the bus", "where's my bus", "is the bus late", "is the bus running late"]),
        .myTrips: DisplayRepresentation(
            title: "Where my trips stand",
            synonyms: ["where do my trips stand", "my field trips", "is my trip approved", "who has my trip"]),
    ]

    var topic: AskTopic {
        AskTopic(rawValue: rawValue) ?? .approvals
    }
}

/// "Hey Siri, what's our mean time to resolution in K12 Stack." The person hears the answers their role reads:
/// maintenance hears maintenance, technology hears technology, and someone who reads both hears both.
struct AskAboutIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask K12 Stack a question"
    static let description = IntentDescription("Hear one of K12 Stack's answers: approvals, work orders, time to resolve, cleanliness, your KPIs, contractor pay, old invoices, leave, your requests, stock, a budget account, a bus or your trips.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Question", requestValueDialog: "What would you like to know?")
    var topic: TopicChoice

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let out = try await Conversation.ask(topic.topic, for: self, more: $detail)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}

/// The two kinds of work order, as Siri asks for them.
enum WorkOrderChoice: String, AppEnum {
    case maintenance
    case technology

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Kind of work order"

    static let caseDisplayRepresentations: [WorkOrderChoice: DisplayRepresentation] = [
        .maintenance: DisplayRepresentation(title: "Maintenance", synonyms: ["facilities", "building", "repair"]),
        .technology: DisplayRepresentation(title: "Technology", synonyms: ["IT", "tech", "computer", "help desk"]),
    ]

    var kind: WorkOrderKind {
        WorkOrderKind(rawValue: rawValue) ?? .maintenance
    }
}

/// "I need to submit a work order": Siri asks whether it is maintenance or technology, then walks the person
/// through that stack's own request and reads it back. Nothing is sent without a yes.
struct SubmitWorkOrderIntent: AppIntent {
    static let title: LocalizedStringResource = "Submit a work order"
    static let description = IntentDescription("Submit a maintenance or technology work order. You hear it back before it is sent.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Kind of work order", requestValueDialog: "Is this a maintenance or a technology work order?")
    var kind: WorkOrderChoice

    @Parameter(title: "What is wrong", requestValueDialog: "What is wrong?")
    var problem: String

    @Parameter(title: "More detail")
    var detail: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let assistant = Conversation.assistant()
        let first = await assistant.open(.process, key: kind.kind.processKey, said: problem)
        let out = try await Conversation.carry(first, for: self, more: $detail, with: assistant)
        return .result(dialog: Conversation.dialog(out.dialog), view: VoiceCard(content: out.card))
    }
}
