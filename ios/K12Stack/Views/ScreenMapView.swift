import K12StackCore
import MapKit
import SwiftUI

// Attendance areas on the phone (0480): each campus's area in its own color with its name, the campuses, and drawing a new
// area by pressing its corners. The map shows no student and no count; those are in the screen's own lists.

struct ScreenMapView: View {
    let map: GovernanceScreens.AreaMap
    let title: String
    let changed: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var camera: MapCameraPosition = .automatic
    @State private var drawing = false
    @State private var corners: [GovernanceScreens.AreaMap.Spot] = []
    @State private var acting: GovernanceScreens.Action?

    private static let colors: [Color] = [.blue, .orange, .teal, .yellow, .pink]

    var body: some View {
        MapReader { reader in
            Map(position: $camera) {
                ForEach(map.areas) { area in
                    MapPolygon(coordinates: area.corners.map(place))
                        .foregroundStyle(color(area).opacity(0.2))
                        .stroke(color(area), lineWidth: 2)
                    Annotation("", coordinate: place(area.middle), anchor: .center) {
                        Text(area.name)
                            .font(.caption).fontWeight(.semibold)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.regularMaterial, in: Capsule())
                    }
                }
                ForEach(map.campuses) { campus in
                    Marker(campus.name, systemImage: "building.2", coordinate: place(campus.spot))
                }
                if corners.count > 2 {
                    MapPolygon(coordinates: corners.map(place))
                        .foregroundStyle(Color.accentColor.opacity(0.15))
                        .stroke(Color.accentColor, lineWidth: 2.5)
                } else if corners.count == 2 {
                    MapPolyline(coordinates: corners.map(place)).stroke(Color.accentColor, lineWidth: 2.5)
                }
                ForEach(Array(corners.enumerated()), id: \.offset) { index, corner in
                    Annotation("", coordinate: place(corner), anchor: .center) {
                        Circle().fill(.background).stroke(Color.accentColor, lineWidth: 2.5).frame(width: 12, height: 12)
                            .accessibilityLabel("Corner \(index + 1)")
                    }
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .onTapGesture { spot in
                guard drawing, let at = reader.convert(spot, from: .local) else { return }
                corners.append(.init(lat: at.latitude, lng: at.longitude))
            }
        }
        .accessibilityLabel("Map of \(map.areas.count) attendance areas")
        .safeAreaInset(edge: .bottom) {
            if let words = hint {
                Text(words).font(.footnote).padding(8).frame(maxWidth: .infinity).background(.regularMaterial)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .bottomBar) {
                if let draw = map.draw {
                    if drawing {
                        Button("Take back a corner", systemImage: "arrow.uturn.backward") { corners.removeLast() }.disabled(corners.isEmpty)
                        Button("Stop") {
                            drawing = false
                            corners = []
                        }
                        Spacer()
                        Button("Finish the area") { acting = GovernanceScreens.AreaMap.outlined(draw, corners: corners) }
                            .disabled(corners.count < 3)
                    } else {
                        Button(draw.label, systemImage: "pencil.and.outline") { drawing = true }
                    }
                }
            }
        }
        .sheet(item: $acting) { picked in
            NavigationStack {
                GovernanceActionForm(action: picked) { words in
                    acting = nil
                    changed(words)
                    dismiss()
                }
            }
        }
    }

    private var hint: String? {
        guard drawing else { return nil }
        return corners.count < 3
            ? "Press each corner, going around the edge. \(corners.count) so far; an area needs three."
            : "\(corners.count) corners. Finish the area when you are back at the start."
    }

    private func place(_ spot: GovernanceScreens.AreaMap.Spot) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: spot.lat, longitude: spot.lng)
    }

    private func color(_ area: GovernanceScreens.AreaMap.Area) -> Color {
        Self.colors[abs(area.color) % Self.colors.count]
    }
}
