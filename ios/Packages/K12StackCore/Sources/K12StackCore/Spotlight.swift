import Foundation

// Spotlight on the phone finds a work order or an IT ticket by its number and a campus by its name, and opens it in
// the app. Siri and Apple Intelligence see the same entries as App Entities (RecordEntities.swift), and nothing more.
// What goes in the index is the least that answers that: a work order's number, its campus and its status, and a
// campus's name and address. A work order's own title and notes stay out, as do people's names, so nothing a
// requester wrote shows in a search. The index is kept on the phone, readable only while it is unlocked, and is
// emptied when the person signs out.

public struct SpotlightEntry: Sendable, Equatable, Identifiable {
    /// The app's own link, which also names the entry in the index.
    public var link: AppLink
    public var title: String
    public var detail: String
    public var keywords: [String]

    public var id: String { link.url.absoluteString }

    /// Groups entries, so a whole kind can be replaced at once.
    public var group: String {
        if case .campus = link { return Self.campusGroup }
        if case .itTicket = link { return Self.ticketGroup }
        return Self.workOrderGroup
    }

    public static let workOrderGroup = "work-orders"
    public static let campusGroup = "campuses"
    public static let ticketGroup = "it-tickets"

    /// The person's own open work orders and those waiting for someone, if they may assign them.
    public static func entries(orders: WorkOrderList?) -> [SpotlightEntry] {
        guard let orders, orders.allowed else { return [] }
        var seen = Set<String>()
        return (orders.open + orders.waiting).compactMap { order in
            guard !order.isDone, AppLink.plainID(order.id) != nil, seen.insert(order.id).inserted else { return nil }
            let campus = order.campus?.name ?? ""
            let digits = order.id.filter(\.isNumber)
            return SpotlightEntry(link: .workOrder(order.id), title: order.id,
                                  detail: [campus, order.status].filter { !$0.isEmpty }.joined(separator: " · "),
                                  keywords: [order.id, digits, campus, "work order"].filter { !$0.isEmpty })
        }
    }

    public static func entries(campuses: CampusList?) -> [SpotlightEntry] {
        guard let campuses, campuses.allowed else { return [] }
        return campuses.items.compactMap { item in
            guard AppLink.plainID(item.campus.key) != nil else { return nil }
            return SpotlightEntry(link: .campus(item.campus.key), title: item.campus.name,
                                  detail: item.campus.address ?? "",
                                  keywords: [item.campus.name, item.campus.key, "campus"])
        }
    }

    /// The person's own open IT tickets and those waiting for someone, if they may assign them. Like a work order,
    /// only the number, the campus and the status: a ticket's title can name a teacher or a student.
    public static func entries(tickets: ITTicketList?) -> [SpotlightEntry] {
        guard let tickets, tickets.allowed else { return [] }
        var seen = Set<String>()
        return (tickets.mine + tickets.waiting).compactMap { ticket in
            guard !ticket.isDone, AppLink.plainID(ticket.id) != nil, seen.insert(ticket.id).inserted else { return nil }
            let campus = ticket.campus?.name ?? ""
            let digits = ticket.id.filter(\.isNumber)
            return SpotlightEntry(link: .itTicket(ticket.id), title: ticket.id,
                                  detail: [campus, ticket.status].filter { !$0.isEmpty }.joined(separator: " · "),
                                  keywords: [ticket.id, digits, campus, "IT ticket", "ticket"].filter { !$0.isEmpty })
        }
    }
}
