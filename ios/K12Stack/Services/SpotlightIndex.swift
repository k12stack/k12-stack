import CoreSpotlight
import K12StackCore
import UniformTypeIdentifiers

/// Keeps the phone's Spotlight index in step with the person's work orders, IT tickets and the district's campuses, so
/// a search for "WO-1047" or "Roberts" opens it in the app. Each entry is also tied to its App Entity, so Siri and
/// Apple Intelligence can find and open the same records. Only numbers, campus names, addresses and statuses go in
/// (Spotlight.swift in Core). The index is readable only while the phone is unlocked, and emptied at sign-out.
@MainActor
enum SpotlightIndex {
    private static let index = CSSearchableIndex(name: "org.k12stack.app", protectionClass: .complete)

    static func update(orders: WorkOrderList?) async {
        await replace(SpotlightEntry.workOrderGroup, with: SpotlightEntry.entries(orders: orders))
    }

    static func update(campuses: CampusList) async {
        guard campuses.allowed else { return }
        await replace(SpotlightEntry.campusGroup, with: SpotlightEntry.entries(campuses: campuses))
    }

    static func update(tickets: ITTicketList?) async {
        await replace(SpotlightEntry.ticketGroup, with: SpotlightEntry.entries(tickets: tickets))
    }

    static func clear() async {
        try? await index.deleteAllSearchableItems()
    }

    private static func replace(_ group: String, with entries: [SpotlightEntry]) async {
        try? await index.deleteSearchableItems(withDomainIdentifiers: [group])
        guard !entries.isEmpty else { return }
        let items = entries.map { entry in
            let about = CSSearchableItemAttributeSet(contentType: .content)
            about.title = entry.title
            about.contentDescription = entry.detail
            about.keywords = entry.keywords
            let item = CSSearchableItem(uniqueIdentifier: entry.id, domainIdentifier: group, attributeSet: about)
            item.expirationDate = Date().addingTimeInterval(14 * 24 * 3600)
            RecordEntities.associate(item, with: entry)
            return item
        }
        try? await index.indexSearchableItems(items)
    }

    /// The app's link for a Spotlight result the person tapped, if it is one of ours.
    static func link(from activity: NSUserActivity) -> URL? {
        guard activity.activityType == CSSearchableItemActionType,
              let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
              let url = URL(string: id), AppLink(url) != nil else { return nil }
        return url
    }
}
