import CoreLocation
import Foundation
import K12StackCore

/// Where this phone is, asked once for one clock-in (0320), when the district compares clock-ins with its listed
/// places. Nothing is watched, kept or sent on its own: the point goes with that one punch, and the district keeps
/// only the place's name and whether the phone was there.
@MainActor
final class PhonePlace: NSObject {
    static let shared = PhonePlace()

    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<TimeScreens.Place?, Never>?
    private var limit: Task<Void, Never>?

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
    }

    /// The phone's place now, or nil when it is off, refused or can't be found in time. A punch never waits longer.
    func now() async -> TimeScreens.Place? {
        guard waiting == nil else { return nil }
        let asking = manager.authorizationStatus == .notDetermined
        return await withCheckedContinuation { continuation in
            waiting = continuation
            limit = Task { [weak self] in
                try? await Task.sleep(for: .seconds(asking ? 40 : 10))
                if !Task.isCancelled { self?.finish(nil) }
            }
            look(manager.authorizationStatus)
        }
    }

    private func look(_ status: CLAuthorizationStatus) {
        guard waiting != nil else { return }
        switch status {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(nil)
        default: manager.requestLocation()
        }
    }

    private func finish(_ place: TimeScreens.Place?) {
        limit?.cancel()
        limit = nil
        let continuation = waiting
        waiting = nil
        continuation?.resume(returning: place)
    }

    private func answered(_ status: CLAuthorizationStatus) {
        if status != .notDetermined { look(status) }
    }
}

extension PhonePlace: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let place = TimeScreens.Place(latitude: last.coordinate.latitude, longitude: last.coordinate.longitude, accuracy: last.horizontalAccuracy)
        Task { @MainActor in self.finish(place) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        Task { @MainActor in self.finish(nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.answered(status) }
    }
}
