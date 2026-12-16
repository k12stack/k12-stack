import CoreLocation
import Foundation
import K12StackCore
import MapKit
import UIKit

/// Directions to a campus, in Apple Maps. Where the campus is comes from the district's own record of it: its map
/// point when the district recorded one, otherwise its street address (0232).
@MainActor
enum Directions {
    /// Opens driving directions. Returns false when the district has recorded neither a map point nor an address.
    @discardableResult
    static func open(to campus: Campus) -> Bool {
        if campus.hasMapPoint, let latitude = campus.latitude, let longitude = campus.longitude {
            let item = MKMapItem(location: CLLocation(latitude: latitude, longitude: longitude), address: nil)
            item.name = campus.name
            return item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
        }
        guard let url = campus.mapsURL else { return false }
        UIApplication.shared.open(url)
        return true
    }

    /// The same directions as an Apple Maps address, for Siri to open with the app closed.
    nonisolated static func url(to campus: Campus) -> URL? { campus.mapsURL }
}
