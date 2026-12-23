import K12StackCore
import SwiftUI

/// Settings: the way in to System Architect access (0354), for the superintendent and for staff who are one of the
/// district's System Architects. No one else sees a line of it.
struct ArchitectSection: View {
    @Environment(AppModel.self) private var model
    @State private var offer: ArchitectOffer?

    var body: some View {
        Group {
            if let offer, offer.may {
                Section {
                    NavigationLink {
                        ArchitectView(offer: offer)
                            .environment(model)
                    } label: {
                        Label("System Architect access", systemImage: "building.columns")
                    }
                } footer: {
                    if offer.have < Architects.least {
                        Text("Your district needs at least two System Architects. Step in and name another.")
                    }
                }
            }
        }
        .task { offer = await model.architectOffer() }
    }
}

/// Stepping in, for an hour at most: who the System Architects are, naming one and ending one. Leaving the screen
/// steps out. The rest of Core's set-up is done on the website.
struct ArchitectView: View {
    let offer: ArchitectOffer

    @Environment(AppModel.self) private var model
    @State private var reason = ""
    @State private var list: Architects?
    @State private var email = ""
    @State private var name = ""
    @State private var ending: Architects.Architect?
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?
    /// Opened over this screen and not after it, because leaving this screen steps out.
    @State private var open: ArchitectScreen?

    var body: some View {
        Form {
            GlassRows {
                if let until = model.architectUntil {
                    inside(until)
                } else {
                    before
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if let note {
                    Section {
                        Label(note, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("System Architect access")
        .navigationBarTitleDisplayMode(.inline)
        // The hour is up while the screen is open: back to their own work.
        .task(id: model.architectUntil) {
            guard let until = model.architectUntil else { return }
            try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow) + 1))
            guard !Task.isCancelled else { return }
            await model.stopArchitect()
        }
        .onDisappear {
            Task { await model.stopArchitect() }
        }
        .onChange(of: model.architectUntil) { _, until in
            if until == nil { open = nil }
        }
        .sheet(item: $open) { screen in
            NavigationStack {
                Group {
                    switch screen {
                    case .setup: SetupBoardView()
                    case .api: APISettingsView()
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { open = nil } }
                }
            }
            .environment(model)
        }
    }

    @ViewBuilder private var before: some View {
        Section {
            if offer.backup {
                TextField("Why you need it", text: $reason, axis: .vertical)
            }
            Button {
                Task { await start() }
            } label: {
                if working { ProgressView() } else { Text("Work as System Architect") }
            }
            .disabled(working || offer.startArgs(reason: reason) == nil)
        } footer: {
            Text(offer.backup
                 ? "You are the backup when neither System Architect can be reached. It lasts an hour, on this phone only, and they are told. While it is on you can set the district up, but you can't open records or approve anything."
                 : "You are one of your district's System Architects. It lasts an hour, on this phone only. While it is on you can set the district up, but you can't open records or approve anything.")
        }
    }

    @ViewBuilder private func inside(_ until: Date) -> some View {
        Section {
            Text("You are working as System Architect until \(until.formatted(date: .omitted, time: .shortened)).")
            Button("Go back to your own work") {
                note = nil
                Task { await model.stopArchitect() }
            }
        } footer: {
            Text("Leaving this screen goes back too. The org chart, accounts, approval paths and connections are set up on the website.")
        }
        Section("Core settings") {
            ForEach(ArchitectScreen.allCases) { screen in
                Button {
                    open = screen
                } label: {
                    Label(LocalizedStringKey(screen.title), systemImage: screen.symbol)
                }
            }
        }
        if let list {
            people(list)
            if list.canChange { naming }
        } else {
            Section { ProgressView() }
        }
    }

    @ViewBuilder private func people(_ list: Architects) -> some View {
        Section {
            ForEach(list.list) { person in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: person.name)
                        Group {
                            if person.onStaff {
                                Text("On staff. Steps in from Settings.")
                            } else if let email = person.email {
                                Text(verbatim: email)
                            }
                            if let note = person.note { Text(verbatim: note) }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    if list.mayEnd(person) {
                        Button("End access", role: .destructive) { ending = person }
                            .buttonStyle(.borderless)
                            .disabled(working)
                    }
                }
            }
            if !list.backup.isEmpty {
                LabeledContent("Backup", value: list.backup.joined(separator: ", "))
            }
        } header: {
            Text("System Architects")
        } footer: {
            if list.tooFew {
                Text("Your district needs at least two System Architects who can sign in. Name another below.")
            }
        }
        .confirmationDialog("End their System Architect access?", isPresented: Binding(get: { ending != nil }, set: { if !$0 { ending = nil } }),
                            titleVisibility: .visible, presenting: ending) { person in
            Button("End access", role: .destructive) {
                Task { await change(.end_architect, Architects.endArgs(person), done: String(localized: "Ended")) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { person in
            Text(verbatim: person.name)
        }
    }

    @ViewBuilder private var naming: some View {
        Section {
            TextField("Work email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Full name, if they have no account yet", text: $name)
            Button("Name them") {
                guard let args = Architects.nameArgs(email: email, name: name) else { return }
                Task { await change(.name_architect, args, done: String(localized: "Named. The other System Architects are told.")) }
            }
            .disabled(working || Architects.nameArgs(email: email, name: name) == nil)
        } header: {
            Text("Name a System Architect")
        } footer: {
            Text("They can change the org chart, accounts, approval paths and connections. They read no records and approve nothing. Someone on staff keeps their own record.")
        }
    }

    private func start() async {
        guard let args = offer.startArgs(reason: reason) else { return }
        working = true
        defer { working = false }
        problem = await model.startArchitect(args)
        if problem == nil { list = await model.architects() }
    }

    private func change(_ call: ServerCall, _ args: JSONValue, done: String) async {
        working = true
        defer { working = false }
        note = nil
        problem = await model.architectStep(call, args)
        guard problem == nil else { return }
        if call == .name_architect {
            email = ""
            name = ""
        }
        note = done
        list = await model.architects()
    }
}

/// The parts of Core an architect sets on the phone while the turn is on.
enum ArchitectScreen: String, CaseIterable, Identifiable {
    case setup, api

    var id: String { rawValue }
    var title: String { self == .setup ? "Set up your district" : "API" }
    var symbol: String { self == .setup ? "checklist" : "key.horizontal" }
}
