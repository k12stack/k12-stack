import CoreLocation
import Foundation
import K12StackCore

/// "Your technician is on site" (Facilities 0236). While the technician has arrival notices on, the phone watches
/// the campuses of their own open work orders (Core Location's region monitoring, which the system runs even when
/// the app is closed). Reaching one sends those work orders' numbers to the district's server, which tells the
/// person who opened each one, during work hours, once a day. The phone keeps no record of where it has been and
/// sends nothing on leaving. Turning arrival notices off stops the watching at once.
@MainActor
final class ArrivalWatcher {
    static let shared = ArrivalWatcher()

    private static let monitorName = "org.k12stack.arrival"
    private var monitor: CLMonitor?
    private var listening: Task<Void, Never>?
    private let manager = CLLocationManager()

    /// Starts listening again at launch, also when the system opens the app in the background for an arrival.
    func resume() {
        guard !LocalSettings.arrivalCampuses.isEmpty else { return }
        Task { await start() }
    }

    /// Watches these campuses and nothing else. An empty plan stops watching.
    func watch(_ plan: [ArrivalCampus]) async {
        LocalSettings.arrivalCampuses = Dictionary(plan.map { ($0.key, $0.workOrders) }, uniquingKeysWith: { a, _ in a })
        guard !plan.isEmpty else { await stop(); return }
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        if manager.authorizationStatus == .authorizedWhenInUse { manager.requestAlwaysAuthorization() }
        await start()
        guard let monitor else { return }
        let wanted = Set(plan.map(\.key))
        for id in await monitor.identifiers where !wanted.contains(id) { await monitor.remove(id) }
        let have = Set(await monitor.identifiers)
        for campus in plan where !have.contains(campus.key) {
            let center = CLLocationCoordinate2D(latitude: campus.latitude, longitude: campus.longitude)
            let condition = CLMonitor.CircularGeographicCondition(center: center, radius: ArrivalPlan.radius)
            // Assumed not there yet: being on campus when the list is made does not count as arriving.
            await monitor.add(condition, identifier: campus.key, assuming: .unsatisfied)
        }
    }

    /// Stops watching and forgets the campuses.
    func stop() async {
        LocalSettings.arrivalCampuses = [:]
        listening?.cancel()
        listening = nil
        if let monitor {
            for id in await monitor.identifiers { await monitor.remove(id) }
        }
        monitor = nil
    }

    /// What the technician should know about the phone's permission, or nil when all is well.
    var permissionNote: String? {
        switch manager.authorizationStatus {
        case .denied, .restricted:
            return String(localized: "Location is off for K12 Stack, so arrivals can't be noticed. Turn it on in the Settings app under K12 Stack, Location.")
        case .authorizedWhenInUse:
            return String(localized: "Location is set to While Using the App, so an arrival is noticed only while K12 Stack is open. Choose Always in the Settings app for it to work all day.")
        default:
            return nil
        }
    }

    private func start() async {
        if monitor == nil { monitor = await CLMonitor(Self.monitorName) }
        guard listening == nil, let monitor else { return }
        listening = Task { [weak self] in
            do {
                for try await event in await monitor.events {
                    guard event.state == .satisfied else { continue }
                    await self?.arrived(at: event.identifier)
                }
            } catch {}
        }
    }

    private func arrived(at campus: String) async {
        let orders = LocalSettings.arrivalCampuses[campus] ?? []
        for id in orders {
            // The server checks it all again: still assigned, still open, work hours, once a day.
            _ = try? await Backend.shared.call(.work_order_arrived, ArrivalPlan.args(id))
        }
    }
}
