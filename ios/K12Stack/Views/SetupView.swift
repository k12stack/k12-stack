import SwiftUI

/// Shown once, when the phone does not yet know where the district's K12 Stack is.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @State private var url = ""
    @State private var key = ""
    @State private var web = ""
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("K12 Stack runs on your district's own server. Open the setup link your district gave you, or scan its code with the Camera, and this fills itself in. You can also type it here.")
                }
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
            .toolbar {
                if model.serverAddress != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Back") {
                            Task { await model.refresh() }
                        }
                    }
                }
            }
            .navigationTitle("Set up K12 Stack")
        }
    }
}
