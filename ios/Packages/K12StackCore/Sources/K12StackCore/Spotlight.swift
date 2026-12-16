import Foundation

// Spotlight on the phone finds a work order by its number and a campus by its name, and opens it in the app.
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
        return Self.workOrderGroup
    }

    public static let workOrderGroup = "work-orders"
    public static let campusGroup = "campuses"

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
}
