import K12StackCore
import SwiftUI

/// Which ChatGPT or Claude account answers Help on a work order. The district's key is set by a chief, the CTO,
/// the privacy officer or the Superintendent; a person may add their own when the district allows it. A key goes to
/// the district's server once, is stored there encrypted and is never shown again: only its last four characters.
struct AIKeysSection: View {
    @Environment(AppModel.self) private var model

    @State private var district: AIKeyStatus?
    @State private var mine: AIKeyStatus?
    @State private var editing: Target?
    @State private var problem: String?
    @State private var removing: Target?

    enum Target: String, Identifiable {
        case district, mine
        var id: String { rawValue }
    }

    var body: some View {
        Section {
            Toggle("Answer on this iPhone first", isOn: Binding(get: { model.helpOnPhoneFirst },
                                                                set: { model.setHelpOnPhoneFirst($0) }))
            if let district, district.allowed {
                LabeledContent("District key", value: district.summary)
                if district.maySet {
                    Button(district.hasKey ? "Change the district's key" : "Add the district's key") { editing = .district }
                    if district.hasKey {
                        Button("Remove the district's key", role: .destructive) { removing = .district }
                    }
                }
            }
            if let mine, mine.allowed {
                if mine.districtAllows || mine.hasKey {
                    LabeledContent("Your own key", value: mine.summary)
                }
                if mine.districtAllows {
                    Button(mine.hasKey ? "Change your own key" : "Add your own key") { editing = .mine }
                }
                if mine.hasKey {
                    Button("Remove your own key", role: .destructive) { removing = .mine }
                }
            }
            if district == nil, mine == nil {
                ProgressView()
            }
            if let problem {
                Text(problem)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("Help on work orders")
        } footer: {
            Text("On: Apple Intelligence answers first on this iPhone, and your question stays on the phone. A photo, or a tap on Ask ChatGPT or Claude, goes through your district's server, under the district's AI policy. It sends the work order and your question with personal details taken out, never who asked for it. Free ChatGPT Edu and Claude for Education plans don't include a key for apps: the key comes from an API account.")
        }
        .task { await load() }
        .sheet(item: $editing) { target in
            AIKeyForm(district: target == .district) { provider, modelName, key in
                let stopped = await model.saveAIKey(district: target == .district, provider: provider, model: modelName, key: key)
                if stopped == nil { await load() }
                return stopped
            }
        }
        .confirmationDialog(removing == .district ? "Remove the district's key?" : "Remove your own key?",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                let target = removing
                removing = nil
                Task {
                    problem = await model.removeAIKey(district: target == .district)
                    await load()
                }
            }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: {
            Text(removing == .district ? "Help stops for everyone in the district until a key is added again." : "Help goes back to the district's key, if it has one.")
        }
    }

    private func load() async {
        district = await model.aiKeyStatus(district: true)
        mine = await model.aiKeyStatus(district: false)
    }
}

/// Typing a key. It is sent once, when Save is tapped, and the field is cleared.
struct AIKeyForm: View {
    let district: Bool
    let save: @MainActor (AIProvider, String, String) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var provider = AIProvider.anthropic
    @State private var modelName = ""
    @State private var key = ""
    @State private var saving = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                GlassRows {
                    Section {
                        Picker("Service", selection: $provider) {
                            ForEach(AIProvider.allCases) { choice in
                                Text(verbatim: choice.name).tag(choice)
                            }
                        }
                        TextField("Model, as your provider spells it", text: $modelName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("API key", text: $key)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } footer: {
                        Text(district
                             ? "Everyone in the district uses this key for Help on work orders. Use a key the district pays for and approved."
                             : "Only you use this key. Your district must allow personal keys.")
                    }
                    if let problem {
                        Text(problem)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .glassList()
            .navigationTitle(district ? "District key" : "Your own key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            saving = true
                            defer { saving = false }
                            problem = await save(provider, modelName, key)
                            key = ""
                            if problem == nil { dismiss() }
                        }
                    }
                    .disabled(saving || key.isEmpty || modelName.trimmingCharacters(in: .whitespaces).count < 2)
                }
            }
        }
    }
}
