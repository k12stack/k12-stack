import AuthenticationServices
import K12StackCore
import SwiftUI

/// Sign-in happens on the district's own sign-in page, in the system's sign-in sheet. The app never sees a password.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webSignIn
    @State private var working = false

    /// The sign-in services the phone offers, by the names the server uses. The server says which are on.
    private static let known: [(id: String, label: String)] = [
        ("google", "Sign in with Google"),
        ("azure", "Sign in with Microsoft"),
    ]

    private var offered: [(id: String, label: String)] {
        Self.known.filter { model.providers.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let note = model.note {
                    Section {
                        Label(note, systemImage: "info.circle")
                    }
                }
                Section("Staff sign-in") {
                    if offered.isEmpty {
                        Text("This server has no phone sign-in turned on yet. Ask your district's System Architect.")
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
                        ForEach(model.demoPeople) { person in
                            Button {
                                Task { await model.startDemo(person) }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(person.label)
                                    if person.roleLabel != person.label {
                                        Text(person.roleLabel)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .disabled(working)
                        }
                    } header: {
                        Text("Try the demo district")
                    } footer: {
                        Text("The demo district is made up. Nothing in it is a real person or a real record.")
                    }
                }
                Section {
                    if let address = model.serverAddress {
                        LabeledContent("Server", value: address.url.host() ?? address.url.absoluteString)
                    }
                    Button("Try again") {
                        Task { await model.refresh() }
                    }
                    if !model.addressIsManaged {
                        Button("Use a different server", role: .destructive) {
                            Task { await model.forgetServer() }
                        }
                    }
                }
            }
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
