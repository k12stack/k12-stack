import AppIntents
import K12StackCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var campus = ""
    @State private var room = ""
    @State private var amounts = false
    @State private var language = AppLanguage.english

    var body: some View {
        NavigationStack {
            Form {
                GlassRows {
                    if let me = model.me {
                        Section("You") {
                            LabeledContent("Name", value: me.name)
                            if !me.roleLabel.isEmpty { LabeledContent("Role", value: me.roleLabel) }
                            if !me.district.isEmpty { LabeledContent("District", value: me.district) }
                            if let email = me.email, !email.isEmpty { LabeledContent("Account", value: email) }
                            Button(me.signedIn ? "Sign out" : "Leave the demo", role: .destructive) {
                                dismiss()
                                Task { await model.signOut() }
                            }
                        }
                    }

                    Section {
                        Picker("Language", selection: $language) {
                            ForEach(AppLanguage.allCases) { choice in
                                Text(verbatim: choice.name).tag(choice)
                            }
                        }
                        .onChange(of: language) { _, chosen in model.setLanguage(chosen) }
                    } header: {
                        Text("Language")
                    } footer: {
                        Text("The app's own words and Help answers follow this. Work orders keep every note in English, with Spanish kept under it. Names and details from K12 Stack stay as your district wrote them.")
                    }

                    AIKeysSection()

                    Section {
                        if model.campuses.isEmpty {
                            Text("Your campuses did not load. Pull down on the home screen and open this again.")
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("Campus", selection: $campus) {
                                Text("Not set").tag("")
                                ForEach(Array(model.campuses.enumerated()), id: \.offset) { _, choice in
                                    Text(choice.label).tag(choice.valueText)
                                }
                            }
                            TextField("Room, for example Room 204", text: $room)
                                .onSubmit(saveRoom)
                        }
                    } header: {
                        Text("My room")
                    } footer: {
                        Text("Kept on this phone only. It lets \"it's cold in my room\" go through without a question. You still check the request before it is sent.")
                    }
                    .onChange(of: campus) { _, _ in saveRoom() }
                    .onChange(of: room) { _, _ in saveRoom() }

                    Section {
                        NavigationLink {
                            MileageSettingsView()
                                .environment(model)
                        } label: {
                            LabeledContent("Track my mileage", value: model.mileage.enabled ? "On" : "Off")
                        }
                    } header: {
                        Text("Mileage")
                    } footer: {
                        Text("Off until you turn it on. The phone measures your work driving and asks you each evening to approve the day's miles. Only the miles you approve go to your district.")
                    }

                    Section {
                        NavigationLink {
                            LocationSharingView()
                                .environment(model)
                        } label: {
                            LabeledContent("Share my location with my supervisor", value: model.mileage.sharing ? "On" : "Off")
                        }
                        if model.sharing?.seesStaff == true {
                            Button {
                                dismiss()
                                model.path = [.staffMap]
                            } label: {
                                Label("Map of my staff", systemImage: "map")
                            }
                        }
                    } header: {
                        Text("Location")
                    } footer: {
                        Text("Off until you turn it on. Separate from mileage. Your supervisors see only where your phone was last, during work hours, and never your home.")
                    }

                    Section {
                        Toggle("Say amounts aloud", isOn: $amounts)
                            .onChange(of: amounts) { _, on in model.setSayAmounts(on) }
                        ShortcutsLink()
                    } header: {
                        Text("Siri")
                    } footer: {
                        Text("Off: for a budget account, Siri says whether money is available and shows the amounts on your screen. On: Siri reads the amounts out. Say \"Hey Siri, ask K12 Stack\", or \"Tell K12 Stack my room is cold\".")
                    }

                    Section("District") {
                        if model.serverAddress != nil {
                            LabeledContent("Signed in to", value: model.placeName)
                            NavigationLink {
                                CampusesView()
                                    .environment(model)
                            } label: {
                                Label("Campuses and directions", systemImage: "map")
                            }
                        }
                        if model.addressIsManaged {
                            Text("Set by your district for this phone.")
                                .foregroundStyle(.secondary)
                        } else {
                            Button("Change district") {
                                dismiss()
                                Task { await model.forgetServer() }
                            }
                        }
                    }

                    Section("About") {
                        LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                        Text("K12 Stack is open source under the AGPL 3.0 license. This app keeps no student, staff or money records on the phone. Every answer is asked from your district's server as you.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .glassList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                campus = model.myRoom?.locationKey ?? ""
                room = model.myRoom?.room ?? ""
                amounts = model.sayAmounts
                language = model.language
                await model.loadCampuses()
            }
        }
    }

    private func saveRoom() {
        // Until the campuses load, nothing typed here replaces what was saved.
        guard !model.campuses.isEmpty else { return }
        model.saveMyRoom(campus: model.campuses.first { $0.valueText == campus }, room: room)
    }
}
