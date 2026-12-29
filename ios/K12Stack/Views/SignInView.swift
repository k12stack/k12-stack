import AuthenticationServices
import K12StackCore
import SwiftUI

/// Sign-in happens on the district's own sign-in page, in the system's sign-in sheet. The app never sees a password.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webSignIn
    @State private var working = false
    @State private var find = ""

    /// The sign-in services the phone offers, by the names the server uses. The server says which are on.
    private static let known: [(id: String, label: String)] = [
        ("google", "Sign in with Google"),
        ("azure", "Sign in with Microsoft"),
    ]

    private var offered: [(id: String, label: String)] {
        Self.known.filter { model.providers.contains($0.id) }
    }

    /// The demo's people, or those the words typed in Find a role describe.
    private var found: [DemoPerson] { DemoPerson.matching(find, in: model.demoPeople) }

    var body: some View {
        NavigationStack {
            Form {
                GlassRows {
                    if let note = model.note {
                        Section {
                            Label(note, systemImage: "info.circle")
                        }
                    }
                    Section("Staff sign-in") {
                        if model.serverUnreachable {
                            Text("K12 Stack did not answer. Check that the phone is online, then tap Try again.")
                                .foregroundStyle(.secondary)
                        } else if offered.isEmpty {
                            Text(model.demoPeople.isEmpty
                                 ? "This district has no phone sign-in turned on yet. Ask your district admin."
                                 : "This district has no staff sign-in turned on yet. You can try the demo below.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(offered, id: \.id) { provider in
                            Button(provider.label) {
                                Task { await signIn(provider.id) }
                            }
                            .disabled(working)
                        }
                    }
                    if model.demoOwner != nil { DemoOwnerSection() }
                    Section {
                        NavigationLink {
                            FamilySignInView()
                        } label: {
                            Label("Students and families", systemImage: "figure.and.child.holdinghands")
                        }
                    } footer: {
                        Text("Grades, messages with teachers, the calendar, fees and lunch money, and work that is due.")
                    }
                    Section {
                        NavigationLink {
                            PictureClassView(device: nil, language: model.language)
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Label("Class badge", systemImage: "person.crop.square.badge.camera")
                        }
                    } footer: {
                        Text("For young children whose teacher gave them a badge. No email and no password.")
                    }
                    Section {
                        NavigationLink {
                            PortalHomeView()
                        } label: {
                            Label("Board meetings, policies and records", systemImage: "building.columns")
                        }
                    } header: {
                        Text("Families, trustees and the public")
                    } footer: {
                        Text("Read the Board's agendas and policies, ask for the district's records, file a grievance or follow yours, or open the packet for the next meeting. No staff account is needed.")
                    }
                    if !model.demoPeople.isEmpty {
                        Section {
                            Text("Whose day do you want to see? Each person sees and does only what their job allows, the same as on the web.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            TextField("Find a role", text: $find)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            if found.isEmpty {
                                Text("No role matches that. Try another word.")
                                    .foregroundStyle(.secondary)
                            }
                            StartDistrictLink()
                        } header: {
                            Text("Try the demo district")
                        } footer: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("The demo district is made up. Nothing in it is a real person or a real record.")
                                Text("Everybody shares this one demo. You see each other’s changes, and it starts over every night at 3 AM Central. Please don’t type a real person’s details.")
                            }
                        }
                        ForEach(DemoPerson.sections(found), id: \.area) { section in
                            Section(section.area) {
                                ForEach(section.people) { person in
                                    DemoPersonButton(person: person) {
                                        Task { await model.startDemo(person) }
                                    }
                                    .disabled(working)
                                }
                            }
                        }
                    }
                    Section {
                        if model.serverAddress != nil {
                            LabeledContent("District", value: model.placeName)
                        }
                        Button("Try again") {
                            Task { await model.refresh() }
                        }
                        if !model.addressIsManaged {
                            Button("Change district") {
                                Task { await model.forgetServer() }
                            }
                        }
                    }
                }
            }
            .glassList()
            .navigationTitle("K12 Stack")
            .task(id: model.note) { await model.loadDemoOwner() }
        }
    }

    private func signIn(_ provider: String) async {
        working = true
        defer { working = false }
        guard let start = await model.beginSignIn(provider: provider) else { return }
        do {
            let callback = try await webSignIn.authenticate(
                using: start.url,
                callback: .customScheme(ServerRequests.callbackScheme),
                preferredBrowserSession: .ephemeral,
                additionalHeaderFields: [:]
            )
            await model.finishSignIn(callback: callback, verifier: start.verifier)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // The person closed the sheet. Nothing to say.
        } catch {
            model.signInFailed("Sign-in did not finish. Try again.")
        }
    }
}

/// One of the demo's people: who they are, and what their day looks like.
struct DemoPersonButton: View {
    let person: DemoPerson
    var isCurrent = false
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(person.name)
                    if !person.title.isEmpty {
                        Text(person.title)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if isCurrent {
                    Spacer()
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityLabel(person.title.isEmpty ? person.name : "\(person.name), \(person.title)")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

/// Settings, Change user (Thomas, 2026-12-22): the phone reopens as the last demo person, so this is the way to try the
/// others. The same people, groups and Find a role as the sign-in screen and the web demo's first page. Only in the demo.
struct ChangeUserView: View {
    @Environment(AppModel.self) private var model
    @State private var find = ""
    @State private var loading = true

    private var found: [DemoPerson] { DemoPerson.matching(find, in: model.demoPeople) }

    var body: some View {
        Form {
            GlassRows {
                Section {
                    if !model.demoPeople.isEmpty {
                        TextField("Find a role", text: $find)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if found.isEmpty {
                            Text("No role matches that. Try another word.")
                                .foregroundStyle(.secondary)
                        }
                    } else if loading {
                        ProgressView()
                    } else {
                        Text("K12 Stack did not answer. Check that the phone is online, then open this again.")
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Everybody shares this one demo. You see each other’s changes, and it starts over every night at 3 AM Central. Please don’t type a real person’s details.")
                }
                if !model.demoPeople.isEmpty {
                    Section { StartDistrictLink() }
                }
                ForEach(DemoPerson.sections(found), id: \.area) { section in
                    Section(section.area) {
                        ForEach(section.people) { person in
                            DemoPersonButton(person: person, isCurrent: person.key == (model.me?.persona ?? model.lens?.persona)) {
                                Task { await model.changeUser(person) }
                            }
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Change user")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.loadDemoPeople()
            loading = false
        }
    }
}
