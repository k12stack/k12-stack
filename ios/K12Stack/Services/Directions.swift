import CoreLocation
import Foundation
import K12StackCore
import MapKit

/// Directions to a campus, in Apple Maps. Where the campus is comes from the district's own record of it.
@MainActor
enum Directions {
    /// Opens driving directions. Returns false when the district has not recorded where the campus is.
    @discardableResult
    static func open(to campus: Campus) -> Bool {
        guard campus.canGiveDirections, let latitude = campus.latitude, let longitude = campus.longitude else { return false }
        let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
        item.name = campus.name
        return item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }

    /// The same directions as an Apple Maps address, for Siri to open with the app closed.
    nonisolated static func url(to campus: Campus) -> URL? {
        guard campus.canGiveDirections, let latitude = campus.latitude, let longitude = campus.longitude else { return nil }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [
            URLQueryItem(name: "daddr", value: "\(latitude),\(longitude)"),
            URLQueryItem(name: "dirflg", value: "d"),
        ]
        return parts?.url
    }
}
