import SwiftUI

/// Shown once, when the phone does not yet know where the district's K12 Stack is.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @State private var url = ""
    @State private var key = ""
    @State private var web = ""
    @State private var problem: String?
    @State private var saving = false
    /// Typing an address is for a district this build does not carry, so it stays folded away when there are choices.
    @State private var typing = false

    var body: some View {
        NavigationStack {
            Form {
                GlassRows {
                    if model.choices.isEmpty {
                        Section {
                            Text("K12 Stack runs on your district's own server. Open the setup link your district gave you, or scan its code with the Camera, and this fills itself in. You can also type it here.")
                        }
                    } else {
                        Section {
                            ForEach(model.choices) { choice in
                                Button {
                                    saving = true
                                    Task {
                                        await model.choose(choice)
                                        saving = false
                                    }
                                } label: {
                                    HStack {
                                        Text(choice.name)
                                        Spacer()
                                        if choice.address == model.serverAddress {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                                .disabled(saving)
                            }
                            Button(typing ? "Hide another district" : "Another district") {
                                typing.toggle()
                            }
                        } header: {
                            Text("Where do you want to sign in?")
                        } footer: {
                            Text("Each one has its own sign-in. The demo district is made up.")
                        }
                    }
                    if model.choices.isEmpty || typing {
                        typedAddress
                    }
                }
            }
            .glassList()
            .toolbar {
                if model.serverAddress != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Back") {
                            Task { await model.refresh() }
                        }
                    }
                }
            }
            .navigationTitle(model.choices.isEmpty ? "Set up K12 Stack" : "Choose district")
        }
    }

    @ViewBuilder
    private var typedAddress: some View {
        Section("Your district's server") {
            TextField("Server address", text: $url)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            TextField("Publishable key", text: $key)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("K12 Stack web address (optional)", text: $web)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
        }
        if let problem {
            Section {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
            }
        }
        Section {
            Button("Continue") {
                saving = true
                Task {
                    problem = await model.saveAddress(url: url, key: key, web: web)
                    saving = false
                }
            }
            .disabled(url.isEmpty || key.isEmpty || saving)
        } footer: {
            Text("The publishable key is the one the web App uses. It is not a password. What you can see is decided by the server when you sign in.")
        }
    }
}
