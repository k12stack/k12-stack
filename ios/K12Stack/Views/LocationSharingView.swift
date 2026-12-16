import K12StackCore
import SwiftUI
import UIKit

/// The person's own switch for sharing where their phone is with their supervisors (Core 0232). Off until they turn it
/// on, separate from mileage, and they can turn it off any time. The server checks the district's switch, the work
/// hours and who above them may look.
struct LocationSharingView: View {
    @Environment(AppModel.self) private var model
    @State private var working = false
    @State private var problem: String?
    @State private var confirmOn = false

    private var tracker: MileageTracker { model.mileage }

    var body: some View {
        Form { GlassRows {
            if let sharing = model.sharing {
                if !sharing.allowed {
                    Section {
                        Text(sharing.reason ?? "Location sharing isn't open to your account.")
                            .foregroundStyle(.secondary)
                    }
                } else if !sharing.districtOn {
                    Section {
                        Text("Your district has location sharing turned off. Human Resources decides this in K12 Stack settings.")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        Toggle("Share my location with my supervisor", isOn: Binding(get: { tracker.sharing }, set: { on in
                            if on {
                                confirmOn = true
                            } else {
                                Task { await change(false) }
                            }
                        }))
                        .disabled(working)
                        Text(sharing.whoSees)
                            .font(.subheadline)
                        if tracker.sharing, let note = tracker.permissionNote {
                            Text(note)
                                .font(.footnote)
                                .foregroundStyle(.orange)
                            if let link = URL(string: UIApplication.openSettingsURLString) {
                                Link("Open the Settings app", destination: link)
                            }
                        }
                        if tracker.sharing, !sharing.inHours {
                            Text("It's outside work hours now, so nothing is shared until they start.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } footer: {
                        Text("Your choice. Off until you turn it on, and separate from mileage.")
                    }

                    Section {
                        Text("Where your phone is, to about 11 meters, sent when you move and every 15 minutes or so, only during work hours.")
                        Text("Your supervisors see only the last position. K12 Stack drops it when work hours end and after 12 hours, and logs each time someone opens the map.")
                        Text("Never from home: the phone takes the position back when you get there.")
                    } header: {
                        Text("What is shared")
                    }
                    .font(.subheadline)

                    if tracker.home == nil {
                        Section {
                            NavigationLink("Set my home") {
                                MileageSettingsView()
                                    .environment(model)
                            }
                        } footer: {
                            Text("With your home set, the phone never sends a position from there. Home stays on this phone.")
                        }
                    }
                }
            } else {
                Section {
                    ProgressView("Asking K12 Stack")
                }
            }

            if let problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } }
        .glassList()
        .navigationTitle("Share my location")
        .task { await model.loadSharing() }
        .confirmationDialog("Share your location with your supervisor?", isPresented: $confirmOn, titleVisibility: .visible) {
            Button("Share in work hours") {
                Task { await change(true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(model.sharing?.whoSees ?? "")
        }
    }

    private func change(_ on: Bool) async {
        working = true
        defer { working = false }
        problem = await model.setSharing(on)
    }
}
