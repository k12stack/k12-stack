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
                                 ? "This district has no phone sign-in turned on yet. Ask your district's System Architect."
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
                        } header: {
                            Text("Try the demo district")
                        } footer: {
                            Text("The demo district is made up. Nothing in it is a real person or a real record.")
                        }
                        ForEach(DemoPerson.sections(found), id: \.area) { section in
                            Section(section.area) {
                                ForEach(section.people) { person in
                                    Button {
                                        Task { await model.startDemo(person) }
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(person.name)
                                            if !person.title.isEmpty {
                                                Text(person.title)
                                                    .font(.footnote)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                    .accessibilityLabel(person.title.isEmpty ? person.name : "\(person.name), \(person.title)")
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
