import AppIntents
import K12StackCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var campus = ""
    @State private var room = ""
    @State private var amounts = false
    @State private var watchApprovals = LocalSettings.watchApprovals
    @State private var language = AppLanguage.english
    /// Setting up an authenticator app, pushed from Sign-in security (or from Set up now on the home screen).
    @State private var settingUp = false
    /// Signing out with grades or comments that wait for a signal (0686).
    @State private var leavingWork = false
    @State private var securityReload = 0
    @State private var doors = SetupDoors()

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
                            if !me.signedIn {
                                NavigationLink {
                                    ChangeUserView()
                                        .environment(model)
                                } label: {
                                    Label("Change user", systemImage: "person.2")
                                }
                            }
                            if me.practice {
                                Button {
                                    dismiss()
                                    Task { await model.leavePractice() }
                                } label: {
                                    Label("Back to the demo", systemImage: "arrow.uturn.backward")
                                }
                            }
                            Button(me.signedIn ? "Sign out" : "Leave the demo", role: .destructive) {
                                if SchoolStore.shared.outgoing?.isEmpty ?? true {
                                    dismiss()
                                    Task { await model.signOut() }
                                } else {
                                    leavingWork = true
                                }
                            }
                            .confirmationDialog("Some grades here are not sent", isPresented: $leavingWork, titleVisibility: .visible) {
                                Button("Sign out and delete them", role: .destructive) {
                                    dismiss()
                                    Task { await model.signOut() }
                                }
                                Button("Stay signed in", role: .cancel) {}
                            } message: {
                                Text(schoolWords(SchoolStore.shared.outgoing?.leavingWords ?? ""))
                            }
                        }
                    }

                    SignInSecuritySection(settingUp: $settingUp, reloadToken: securityReload)

                    if model.me != nil {
                        Section {
                            NavigationLink {
                                NoticeChoicesView()
                            } label: {
                                Label("Choose what you hear about", systemImage: "bell")
                            }
                        } footer: {
                            Text("In the app and by email, for each kind of notice. Texts and quiet hours are set on the website.")
                        }
                    }

                    ArchitectSection()

                    if model.demoOwner != nil { DemoOwnerSection() }

                    SetupSection(doors: doors)

                    Section {
                        NavigationLink {
                            PortalHomeView()
                        } label: {
                            Label("The district's public pages", systemImage: "building.columns")
                        }
                    } footer: {
                        Text("What families, trustees and the public see: Board meetings, adopted policy, grievances, the trustee portal and public information requests.")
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

                    ReadAloudVoiceSection()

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
                        Text("The room your district has on file for you is used without asking. Fill this in only if it is wrong or missing. It stays on this phone, and you still say yes before a request is sent.")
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

                    ArrivalNoticesSection()

                    #if K12_WATCH
                    Section {
                        Toggle("Approve from Apple Watch", isOn: $watchApprovals)
                            .onChange(of: watchApprovals) { _, on in LocalSettings.watchApprovals = on }
                    } header: {
                        Text("Apple Watch")
                    } footer: {
                        Text("Your unlocked Apple Watch can approve only what the stack's own checks all pass. Anything else waits for you on your iPhone. Urgent work orders and close notes work either way.")
                    }
                    #endif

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
                        if let guide = URL(string: "https://github.com/k12stack/k12-stack/wiki") {
                            Link("Read the K12 Stack guide", destination: guide)
                        }
                    }
                }
            }
            .glassList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $settingUp) {
                AppSetupView {
                    settingUp = false
                    securityReload += 1
                }
                .environment(model)
            }
            .freshCodePrompt()
            .onAppear {
                if model.openSecurity {
                    model.openSecurity = false
                    settingUp = true
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await doors.load() }
            .task { await model.loadDemoOwner() }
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


/// "Your technician is on site": the technician's own switch, with what it sends said before it is turned on.
private struct ArrivalNoticesSection: View {
    @Environment(AppModel.self) private var model
    @State private var asking = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Section {
            Toggle("Tell requesters when I arrive", isOn: Binding(
                get: { model.arrivalNoticesOn },
                set: { on in
                    if on { asking = true } else { Task { await change(false) } }
                }))
                .disabled(working)
            if model.arrivalNoticesOn, let note = ArrivalWatcher.shared.permissionNote {
                Label(note, systemImage: "location.slash")
                    .foregroundStyle(.secondary)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("Arrival notices")
        } footer: {
            Text(LocalizedStringKey(ArrivalPlan.disclosure))
        }
        .confirmationDialog("Tell requesters when you arrive?", isPresented: $asking, titleVisibility: .visible) {
            Button("Turn on") { Task { await change(true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(LocalizedStringKey(ArrivalPlan.disclosure))
        }
    }

    private func change(_ on: Bool) async {
        working = true
        defer { working = false }
        problem = await model.setArrivalNotices(on)
    }
}

/// For the owner of the shared demo, signed in with their own account: start it over before showing it to somebody (0730).
/// The server decides who that is, so a visitor is never shown this, whoever they play. The website has it on the list of people.
struct DemoOwnerSection: View {
    @Environment(AppModel.self) private var model
    @State private var asking = false
    @State private var working = false
    @State private var said: String?

    var body: some View {
        Section {
            Button {
                asking = true
            } label: {
                if working {
                    ProgressView("Starting over. It takes about a minute.")
                } else {
                    Label("Start the demo over", systemImage: "arrow.counterclockwise")
                }
            }
            .disabled(working)
            .confirmationDialog("Start the shared demo over now?", isPresented: $asking, titleVisibility: .visible) {
                Button("Start the demo over", role: .destructive) {
                    working = true
                    Task {
                        said = await model.startDemoOver()
                        working = false
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Everything visitors changed today is deleted, for everybody.")
            }
            if let said { Text(said).foregroundStyle(.secondary) }
        } header: {
            Text("The shared demo is yours to start over")
        } footer: {
            if let opened = model.demoOwner?.openedAt {
                Text("It opened \(opened.formatted(date: .abbreviated, time: .shortened)). It also starts over by itself every night at 3 AM Central.")
            }
        }
    }
}
