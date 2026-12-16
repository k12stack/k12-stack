import CoreLocation
import K12StackCore
import MapKit
import SwiftUI

/// A supervisor's map of their own staff who chose to share their location (Core 0232). Thomas, Dec 15: "My
/// maintenance and directors and supervisors should be able to see their staffs location on a map for those who have
/// the location turned on."
///
/// The server decides who is on it: only people in this person's own reporting line, who turned sharing on, during
/// work hours, last position only, and never a home address. Each look is logged on the server. The map is drawn by
/// Apple Maps on this phone: Apple receives the map area being viewed so it can send the map tiles, never the names.
struct StaffMapView: View {
    @Environment(AppModel.self) private var model
    @State private var map: StaffMap?
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        List { GlassRows {
            if let map {
                if !map.allowed {
                    Section {
                        Text(map.reason ?? "The staff map isn't open to your account.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        if map.people.isEmpty {
                            Text(map.inHours
                                 ? "No one on your staff is sharing right now. \(map.sharing) of \(map.inLine) chose to share."
                                 : "It's outside work hours\(map.hours.map { " (\($0))" } ?? ""), so no one's location is shown.")
                                .foregroundStyle(.secondary)
                        } else {
                            Map(position: $camera) {
                                ForEach(map.people) { person in
                                    Marker(person.name, systemImage: "person.fill",
                                           coordinate: CLLocationCoordinate2D(latitude: person.lat, longitude: person.lon))
                                }
                            }
                            .frame(height: 340)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .listRowInsets(EdgeInsets())
                            .accessibilityLabel("Map of \(map.people.count) staff members")
                        }
                    } footer: {
                        if !map.people.isEmpty {
                            Text("\(map.sharing) of the \(map.inLine) people who report to you chose to share. Each shows where their phone was last.")
                        }
                    }

                    if !map.people.isEmpty {
                        Section("Staff") {
                            ForEach(map.people) { person in
                                Button {
                                    withAnimation {
                                        camera = .region(MKCoordinateRegion(
                                            center: CLLocationCoordinate2D(latitude: person.lat, longitude: person.lon),
                                            latitudinalMeters: 1500, longitudinalMeters: 1500))
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(person.name)
                                            .font(.headline)
                                        Text([person.title, StaffMap.ago(person.minutes)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Section {
                        Text("Only people who report to you, who turned sharing on themselves, during work hours. Never a home. Each time you open this map, K12 Stack logs it. Apple Maps draws the map and receives only the area you are looking at.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    ProgressView("Asking K12 Stack")
                }
            }
        } }
        .glassList()
        .navigationTitle("My staff")
        .task { map = await model.staffMap() }
        .refreshable {
            map = await model.staffMap()
            camera = .automatic
        }
    }
}
