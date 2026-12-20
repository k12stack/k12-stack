import AppIntents
import CoreSpotlight
import K12StackCore

// The person's work orders, IT tickets and the district's campuses as App Entities, so Siri, Spotlight and Apple
// Intelligence can find one by its number or name and open it in the app ("Open WO-1047"). Each entity is made from
// the same Spotlight entry (Spotlight.swift in Core): a number or name, a campus and a status, and nothing a
// requester wrote. Each lookup asks the server as the signed-in person, so an entity is only ever one of their own.
// Opening one moves between the app's own screens; nothing is changed.

/// A work order the person has, or one waiting for someone when they may assign it.
struct WorkOrderEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Work order"
    static let defaultQuery = WorkOrderEntityQuery()

    let id: String
    let detail: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id)", subtitle: "\(detail)")
    }

    init(_ entry: SpotlightEntry) {
        id = entry.title
        detail = entry.detail
    }
}

/// An IT ticket the person has, or one waiting for someone when they may assign it.
struct ITTicketEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "IT ticket"
    static let defaultQuery = ITTicketEntityQuery()

    let id: String
    let detail: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(id)", subtitle: "\(detail)")
    }

    init(_ entry: SpotlightEntry) {
        id = entry.title
        detail = entry.detail
    }
}

/// A campus in the district, by its name and address.
struct CampusEntity: AppEntity, IndexedEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Campus"
    static let defaultQuery = CampusEntityQuery()

    let id: String
    let name: String
    let address: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(address)")
    }

    init?(_ entry: SpotlightEntry) {
        guard case let .campus(key) = entry.link else { return nil }
        id = key
        name = entry.title
        address = entry.detail
    }
}

/// Builds the entities from the server's own lists, as the person, every time they are asked for.
@MainActor
enum RecordEntities {
    static func workOrders() async throws -> [WorkOrderEntity] {
        let list = WorkOrderList(json: try await Backend.shared.call(.my_work_orders, .object([:])))
        return SpotlightEntry.entries(orders: list).map(WorkOrderEntity.init)
    }

    static func tickets() async throws -> [ITTicketEntity] {
        let list = ITTicketList(json: try await Backend.shared.call(.my_it_tickets, .object([:])))
        return SpotlightEntry.entries(tickets: list).map(ITTicketEntity.init)
    }

    static func campuses() async throws -> [CampusEntity] {
        let list = CampusList(json: try await Backend.shared.call(.my_campuses, .object([:])))
        return SpotlightEntry.entries(campuses: list).compactMap(CampusEntity.init)
    }

    /// Ties a Spotlight item to its entity, so Apple Intelligence knows what the result is.
    static func associate(_ item: CSSearchableItem, with entry: SpotlightEntry) {
        switch entry.link {
        case .workOrder: item.associateAppEntity(WorkOrderEntity(entry), priority: 1)
        case .itTicket: item.associateAppEntity(ITTicketEntity(entry), priority: 1)
        case .campus:
            if let campus = CampusEntity(entry) { item.associateAppEntity(campus, priority: 0) }
        default: break
        }
    }

    nonisolated static func matching(_ text: String, _ fields: [String]) -> Bool {
        let wanted = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !wanted.isEmpty else { return true }
        let digits = wanted.filter(\.isNumber)
        return fields.contains { field in
            let field = field.lowercased()
            return field.contains(wanted) || (!digits.isEmpty && field.filter(\.isNumber) == digits)
        }
    }
}

struct WorkOrderEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [WorkOrderEntity] {
        try await RecordEntities.workOrders().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [WorkOrderEntity] {
        try await RecordEntities.workOrders().filter { RecordEntities.matching(string, [$0.id, $0.detail]) }
    }

    func suggestedEntities() async throws -> [WorkOrderEntity] {
        try await RecordEntities.workOrders()
    }
}

struct ITTicketEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [ITTicketEntity] {
        try await RecordEntities.tickets().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [ITTicketEntity] {
        try await RecordEntities.tickets().filter { RecordEntities.matching(string, [$0.id, $0.detail]) }
    }

    func suggestedEntities() async throws -> [ITTicketEntity] {
        try await RecordEntities.tickets()
    }
}

struct CampusEntityQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [CampusEntity] {
        try await RecordEntities.campuses().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [CampusEntity] {
        try await RecordEntities.campuses().filter { RecordEntities.matching(string, [$0.name, $0.address]) }
    }

    func suggestedEntities() async throws -> [CampusEntity] {
        try await RecordEntities.campuses()
    }
}

/// "Open WO-1047": the work order in the app.
struct OpenWorkOrderIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open work order"
    static let description = IntentDescription("Open one of your work orders in K12 Stack.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Work order")
    var target: WorkOrderEntity

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(AppLink.workOrder(target.id).url))
    }
}

/// "Open ticket IT-2210": the IT ticket in the app.
struct OpenITTicketIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open IT ticket"
    static let description = IntentDescription("Open one of your IT tickets in K12 Stack.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "IT ticket")
    var target: ITTicketEntity

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(AppLink.itTicket(target.id).url))
    }
}

/// "Open Roberts Elementary": the campus in the app's campus list.
struct OpenCampusIntent: OpenIntent {
    static let title: LocalizedStringResource = "Open campus"
    static let description = IntentDescription("Open a campus in K12 Stack.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Campus")
    var target: CampusEntity

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(AppLink.campus(target.id).url))
    }
}
