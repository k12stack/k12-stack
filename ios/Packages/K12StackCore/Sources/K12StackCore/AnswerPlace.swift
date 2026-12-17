import Foundation

/// Where on the phone an Ask or Siri answer goes next (2026-12-17). An answer names its records as a website path;
/// the phone opens its own screen for the paths it has one for, and for rows that name one work order or one ticket.
/// An answer with no such place is whole on its card, so nothing sends the person to the website.
public enum AnswerPlace: Hashable, Sendable {
    /// The Technology department's ticket list.
    case tickets
    /// The work order list.
    case workOrders
    /// What waits on the person, where each approval opens on its decision card.
    case waiting
    case workOrder(String)
    case ticket(String)

    /// The screen for the answer as a whole, from its website path. Nil when the phone has none.
    public static func list(link: String?) -> AnswerPlace? {
        guard let link else { return nil }
        let path = link.split(separator: "?", maxSplits: 1).first.map(String.init) ?? link
        switch path {
        case "#/technology/tickets": return .tickets
        case "#/work_orders/work-orders": return .workOrders
        case "#/business_office/requisitions": return .waiting
        default: return nil
        }
    }

    /// The screen for one row, when its label starts with a work order's or a ticket's number ("WO-1042: Leak").
    public static func row(_ row: AnswerRow) -> AnswerPlace? {
        let head = row.label.split(separator: ":", maxSplits: 1).first.map(String.init) ?? ""
        let parts = head.split(separator: "-", maxSplits: 1)
        guard parts.count == 2, !parts[1].isEmpty, parts[1].allSatisfy(\.isNumber) else { return nil }
        switch parts[0] {
        case "WO": return .workOrder(head)
        case "IT": return .ticket(head)
        default: return nil
        }
    }

    /// The answer's own button: only when its rows don't each open on their own. A person's own requests can be a
    /// ticket they asked for, which they may open, on a list that is only for the Technology department.
    public static func button(for reply: AnswerReply) -> AnswerPlace? {
        if !reply.rows.isEmpty, reply.rows.allSatisfy({ row($0) != nil }) { return nil }
        return list(link: reply.link)
    }

    /// The button's words.
    public var label: String {
        switch self {
        case .tickets: return "Open the tickets"
        case .workOrders: return "Open the work orders"
        case .waiting: return "Open what waits on me"
        case let .workOrder(id): return "Open \(id)"
        case let .ticket(id): return "Open \(id)"
        }
    }
}
