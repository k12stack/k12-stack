import Foundation

/// The questions a person can ask K12 Stack in one breath ("Hey Siri, what's our mean time to resolution in K12 Stack").
/// "What is waiting on me" has its own shortcut, because it reads the person's to-do list rather than an answer.
/// Each topic is one or more answers the stacks publish (my_answers, Core 0226 and 0228). Which of them a person hears
/// is decided by what the server offers that person: the Director of Maintenance is offered the maintenance answer,
/// the Director of Technology the technology one, and someone who reads both hears both. Nothing here decides access.
public enum AskTopic: String, CaseIterable, Sendable {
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

    /// The answers behind the topic, in the order they are said.
    public var keys: [String] {
        switch self {
        case .approvals: ["procurement.approvals"]
        case .workOrders: ["facilities.work_orders", "technology.tickets"]
        case .closeTime: ["facilities.close_time", "technology.close_time"]
        case .cleanliness: ["facilities.cleanliness"]
        case .kpis: ["core.measures"]
        case .contractorPay: ["capital.contractor_pay"]
        case .oldInvoices: ["finance.old_invoices"]
        case .leaveBalance: ["people.leave_balance"]
        case .myRequests: ["core.my_requests"]
        case .stock: ["procurement.stock"]
        case .budgetAccount: ["finance.account"]
        case .bus: ["transportation.bus"]
        case .myTrips: ["transportation.my_trips"]
        }
    }

    /// The person's own words for the question, sent with the answer as what was said.
    public var said: String {
        switch self {
        case .approvals: "How many requisitions need my approval"
        case .workOrders: "How many work orders are in the system"
        case .closeTime: "What is our mean time to resolution"
        case .cleanliness: "How clean are our campuses"
        case .kpis: "List my KPIs"
        case .contractorPay: "What is the average time to pay my contractors"
        case .oldInvoices: "Are there any invoices over 40 days old"
        case .leaveBalance: "What is my leave balance"
        case .myRequests: "Where do my requests stand"
        case .stock: "Am I low on any stock"
        case .budgetAccount: "Is there money in this account"
        case .bus: "Where is bus"
        case .myTrips: "Where do my trips stand"
        }
    }

    /// The answers of this topic that this person is offered, in the topic's order.
    public func offered(in offers: [Offer]) -> [String] {
        let mine = Set(offers.filter { $0.kind == .answer }.map(\.key))
        return keys.filter { mine.contains($0) }
    }

    /// What Siri says when none of the topic's answers is offered to this person.
    public var notMine: String {
        switch self {
        case .workOrders, .closeTime, .cleanliness:
            "Work order numbers are for the maintenance and technology teams. You can ask where your own requests stand."
        case .contractorPay, .oldInvoices:
            "Invoices and contractor payments are for the business office and construction teams."
        case .bus:
            "Bus questions are for the Transportation office and campus leaders."
        default:
            "That is not something you can ask from here."
        }
    }
}

/// The two kinds of work order a person can submit by voice.
public enum WorkOrderKind: String, CaseIterable, Sendable {
    case maintenance
    case technology

    /// The request the stack published for it (Core 0211 and 0228).
    public var processKey: String {
        switch self {
        case .maintenance: "facilities.request"
        case .technology: "technology.request"
        }
    }

}
