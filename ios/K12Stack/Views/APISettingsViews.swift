import K12StackCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// The K12 Stack API's settings (0545). Off until a System Architect turns it on, one stack at a time. Anyone else sees only
// their own keys, and the head of an office sees the keys that ask to read as them. A new key is shown once.

struct APISettingsView: View {
    @State private var screen: APIScreen?
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let screen, screen.allowed {
                    content(screen)
                } else if let screen {
                    Section { Text(screen.reason ?? "").foregroundStyle(.secondary) }
                } else if let problem {
                    SetupNote(problem: problem)
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("API")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ screen: APIScreen) -> some View {
        SetupNote(problem: problem, done: note)
        Section {
            Text("The API lets another program read your lists or send you sheets, with a key instead of a person signing in. It is off until a System Architect turns it on.")
                .font(.footnote)
            Text("Columns that name or describe people stay out. No approvals, payments, signatures, grades or student records go through it.")
                .font(.footnote)
            if !screen.real { Text("This is not a real district, so no key works here. You can look at every setting.").font(.footnote) }
        }
        asked(screen)
        if screen.architect { architect(screen) }
        keys(screen)
    }

    /// Keys that would read a stack as this person, the head of its office.
    @ViewBuilder private func asked(_ screen: APIScreen) -> some View {
        let waiting = screen.keys.filter { key in !key.cancelled && key.stacks.contains(where: \.asksMe) }
        if !waiting.isEmpty {
            Section {
                ForEach(waiting) { key in
                    ForEach(key.stacks.filter(\.asksMe)) { stack in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(verbatim: "\(key.name): \(stack.name)").fontWeight(.semibold)
                            Text(LocalizedStringKey(stack.mode.words)).font(.footnote)
                            HStack {
                                Button("Agree") { Task { await answer(key, stack, true) } }.buttonStyle(.borderedProminent)
                                Button("Say no") { Task { await answer(key, stack, false) } }.buttonStyle(.bordered)
                            }
                            .disabled(working)
                        }
                    }
                }
            } header: {
                Text("Waiting on you")
            } footer: {
                Text("If you agree, the key sees what you can see in that stack and nothing more. You can cancel it at any time.")
            }
        }
    }

    @ViewBuilder private func architect(_ screen: APIScreen) -> some View {
        Section {
            Toggle("Keys for the district", isOn: Binding(get: { screen.districtOn }, set: { on in
                Task { await change(.set_api, APIScreen.onArgs(district: on, people: screen.peopleOn)) }
            }))
            Toggle("Keys for people", isOn: Binding(get: { screen.peopleOn }, set: { on in
                Task { await change(.set_api, APIScreen.onArgs(district: screen.districtOn, people: on)) }
            }))
        } header: {
            Text("Turn it on")
        } footer: {
            Text("Turning one off stops its keys at once. They work again if you turn it back on.")
        }
        .disabled(working)
        if screen.districtOn || screen.peopleOn {
            Section {
                ForEach(screen.stacks) { stack in
                    Picker(selection: Binding(get: { stack.mode }, set: { mode in
                        Task { await change(.set_api_stack, APIScreen.stackArgs(stack.app, mode)) }
                    })) {
                        Text("Off").tag(APIScreen.Mode?.none)
                        ForEach(APIScreen.Mode.allCases, id: \.self) { Text(LocalizedStringKey($0.words)).tag(APIScreen.Mode?.some($0)) }
                    } label: {
                        Text(verbatim: stack.name)
                    }
                }
            } header: {
                Text("Stacks it reaches")
            }
            .disabled(working)
        }
        if screen.peopleOn {
            Section {
                ForEach(screen.people) { person in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: person.name).fontWeight(.semibold)
                        if let mode = person.mode { Text(LocalizedStringKey(mode.words)).font(.footnote) }
                        Text("Until \(SetupWords.day(person.endsOn))").font(.footnote).foregroundStyle(.secondary)
                        Button("Take it away", role: .destructive) {
                            Task { await change(.set_api_person, APIScreen.personArgs(person.id, nil, endsOn: nil)) }
                        }
                        .buttonStyle(.bordered)
                        .disabled(working)
                    }
                }
                NavigationLink { APIPersonForm(staff: screen.staff) { await load() } } label: { Label("Let someone make a key", systemImage: "person.badge.key") }
            } header: {
                Text("People who may make a key")
            } footer: {
                Text("Their key sees what they see, and stops when their access ends.")
            }
        }
    }

    @ViewBuilder private func keys(_ screen: APIScreen) -> some View {
        Section {
            if screen.keys.isEmpty { Text("No keys yet.").foregroundStyle(.secondary) }
            ForEach(screen.keys) { key in
                NavigationLink { APIKeyView(id: key.id, screen: screen) { await load() } } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: key.name).fontWeight(.semibold)
                        Text("Ends in \(key.last4)").font(.footnote)
                        Text(key.cancelled ? "Cancelled" : key.district ? "The district's, until \(SetupWords.day(key.endsOn))" : "\(key.person ?? "")'s, until \(SetupWords.day(key.endsOn))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let mode = screen.myMode {
                NavigationLink { APIKeyForm(mine: true, stacks: screen.stacks.filter { $0.mode != nil }, most: mode, latest: screen.myEnd) { await load() } } label: {
                    Label("Make a key of your own", systemImage: "key.horizontal")
                }
            }
            if screen.architect, screen.districtOn {
                NavigationLink { APIKeyForm(mine: false, stacks: screen.stacks.filter { $0.mode != nil }, most: .write, latest: nil) { await load() } } label: {
                    Label("Make a key for the district", systemImage: "key.horizontal")
                }
            }
        } header: {
            Text("Keys")
        } footer: {
            if !screen.architect, screen.myMode == nil {
                Text("Ask your System Architect if you need a key of your own.")
            }
        }
    }

    private func load() async {
        let (reply, why) = await SetupServer.ask(.api_screen, .object([:]))
        if let reply { screen = APIScreen(json: reply) }
        if screen == nil { problem = why }
    }

    private func change(_ call: ServerCall, _ args: JSONValue) async {
        working = true
        defer { working = false }
        note = nil
        problem = await SetupServer.ask(call, args).problem
        await load()
    }

    private func answer(_ key: APIScreen.Key, _ stack: APIScreen.KeyStack, _ yes: Bool) async {
        await change(.answer_api_key, .object(["p_key": .string(key.id), "p_app": .string(stack.app), "p_yes": .bool(yes)]))
        if problem == nil { note = yes ? String(localized: "You agreed.") : String(localized: "You said no.") }
    }
}

/// An end date within the year the server allows.
private struct APIEndDate: View {
    let title: LocalizedStringKey
    @Binding var day: Date
    var latest: String?

    static func start(_ latest: String? = nil) -> Date {
        let wanted = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
        return min(wanted, last(latest))
    }

    private static func last(_ latest: String?) -> Date {
        let year = Calendar.current.date(byAdding: .day, value: 365, to: Date()) ?? Date()
        return min(year, latest.flatMap { UploadDates.date(String($0.prefix(10))) } ?? year)
    }

    var body: some View {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        DatePicker(title, selection: $day, in: tomorrow...max(tomorrow, Self.last(latest)), displayedComponents: .date)
    }
}

private struct APIPersonForm: View {
    let staff: [APIScreen.Person]
    let changed: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var person = ""
    @State private var mode = APIScreen.Mode.read
    @State private var ends = APIEndDate.start()
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Picker("Who", selection: $person) {
                        Text("Choose a person").tag("")
                        ForEach(staff) { Text(verbatim: $0.title.isEmpty ? $0.name : "\($0.name), \($0.title)").tag($0.id) }
                    }
                    .pickerStyle(.navigationLink)
                    Picker("What it may do", selection: $mode) {
                        ForEach(APIScreen.Mode.allCases, id: \.self) { Text(LocalizedStringKey($0.words)).tag($0) }
                    }
                    APIEndDate(title: "Until", day: $ends)
                }
                SetupNote(problem: problem)
                Section { Button("Allow it") { Task { await save() } }.disabled(working || person.isEmpty) }
            }
        }
        .glassList()
        .navigationTitle("Let someone make a key")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() async {
        working = true
        defer { working = false }
        problem = await SetupServer.ask(.set_api_person, APIScreen.personArgs(person, mode, endsOn: UploadDates.iso(ends))).problem
        guard problem == nil else { return }
        await changed()
        dismiss()
    }
}

/// A new key: its name, what it reaches and when it ends. Then the key itself, once.
private struct APIKeyForm: View {
    let mine: Bool
    let stacks: [APIScreen.Stack]
    let most: APIScreen.Mode
    let latest: String?
    let changed: () async -> Void

    @State private var name = ""
    @State private var chosen: [String: APIScreen.Mode] = [:]
    @State private var ends: Date
    @State private var key: String?
    @State private var copied = false
    @State private var working = false
    @State private var problem: String?

    init(mine: Bool, stacks: [APIScreen.Stack], most: APIScreen.Mode, latest: String?, changed: @escaping () async -> Void) {
        self.mine = mine
        self.stacks = stacks
        self.most = most
        self.latest = latest
        self.changed = changed
        _ends = State(initialValue: APIEndDate.start(latest))
    }

    var body: some View {
        Form {
            GlassRows {
                if let key { made(key) } else { form }
            }
        }
        .glassList()
        .navigationTitle(mine ? "Make a key of your own" : "Make a key for the district")
        .navigationBarTitleDisplayMode(.inline)
        // Gone from the screen, it can't be read again
        .onDisappear { key = nil }
    }

    @ViewBuilder private func made(_ key: String) -> some View {
        Section {
            Text(verbatim: key)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .privacySensitive()
                .accessibilityLabel(Text("Your new key"))
            Button(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc") { copy(key) }
        } header: {
            Text("Your new key")
        } footer: {
            Text("This is the only time it is shown. Copy it into the program that will use it now. Anyone who has it can do what it does, so never send it by email.")
        }
        if !mine {
            Section { Text("It works for each stack once the head of that office agrees. They are told now.").font(.footnote) }
        }
    }

    @ViewBuilder private var form: some View {
        Section {
            TextField("The program that will use it", text: $name)
            APIEndDate(title: "It ends on", day: $ends, latest: latest)
        }
        Section {
            if stacks.isEmpty { Text("The API is not on for any stack yet.").foregroundStyle(.secondary) }
            ForEach(stacks) { stack in
                Picker(selection: Binding(get: { chosen[stack.app] }, set: { chosen[stack.app] = $0 })) {
                    Text("No").tag(APIScreen.Mode?.none)
                    Text("Read only").tag(APIScreen.Mode?.some(.read))
                    if stack.mode == .write, most == .write { Text("Read and write").tag(APIScreen.Mode?.some(.write)) }
                } label: {
                    Text(verbatim: stack.name)
                }
            }
        } header: {
            Text("What it reaches")
        }
        SetupNote(problem: problem)
        Section {
            Button("Make the key") { Task { await make() } }
                .buttonStyle(.borderedProminent)
                .disabled(working || chosen.isEmpty || name.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
        }
    }

    private func make() async {
        working = true
        defer { working = false }
        let picked = stacks.compactMap { stack in chosen[stack.app].map { (app: stack.app, mode: $0) } }
        let (reply, why) = await SetupServer.ask(.make_api_key, APIScreen.keyArgs(name: name, mine: mine, stacks: picked, endsOn: UploadDates.iso(ends)))
        problem = why
        guard why == nil else { return }
        key = reply?["key"]?.string
        await changed()
    }

    /// On this phone's clipboard only, and gone from it after two minutes.
    private func copy(_ key: String) {
        UIPasteboard.general.setItems([[UTType.plainText.identifier: key]],
                                      options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(120)])
        copied = true
    }
}

/// One key: what it reaches, who agreed, what it did lately, and stopping it.
private struct APIKeyView: View {
    let id: String
    let screen: APIScreen
    let changed: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var calls: [APICall]?
    @State private var cancelling = false
    @State private var working = false
    @State private var problem: String?

    private var key: APIScreen.Key? { screen.keys.first { $0.id == id } }

    var body: some View {
        List {
            GlassRows {
                if let key { content(key) }
                SetupNote(problem: problem)
            }
        }
        .glassList()
        .navigationTitle(key?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let (reply, _) = await SetupServer.ask(.api_key_calls, .object(["p_key": .string(id)]))
            calls = reply.map(APICall.list) ?? []
        }
        .confirmationDialog("Cancel this key?", isPresented: $cancelling, titleVisibility: .visible) {
            Button("Cancel the key", role: .destructive) {
                Task { await step(.cancel_api_key, .object(["p_key": .string(id)])) }
            }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("It stops at once and can't be turned back on. The program that uses it needs a new one.")
        }
    }

    @ViewBuilder private func content(_ key: APIScreen.Key) -> some View {
        Section {
            LabeledContent("Ends in", value: key.last4)
            LabeledContent("Until", value: SetupWords.day(key.endsOn))
            LabeledContent("Last used", value: key.lastUsed == nil ? String(localized: "Never") : SetupWords.day(key.lastUsed))
            LabeledContent("Calls in the last day", value: "\(key.today)")
        }
        Section("What it reaches") {
            ForEach(key.stacks) { stack in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: stack.name).fontWeight(.semibold)
                    Text(LocalizedStringKey(stack.mode.words)).font(.footnote)
                    if key.district {
                        Group {
                            if stack.declined { Text("The head of that office said no.") } else if let by = stack.agreedBy { Text("\(by) agreed") } else { Text("Waiting for the head of that office") }
                        }
                        .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        if !key.allowances.isEmpty || (screen.architect && !key.cancelled) {
            Section {
                ForEach(key.allowances) { allowance in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "\(allowance.title): \(allowance.fields.map(SetupWords.plain).joined(separator: ", "))").fontWeight(.semibold)
                        Text("To \(allowance.system), until \(SetupWords.day(allowance.endsOn))").font(.footnote)
                        Text("Why: \(allowance.reason)").font(.footnote).foregroundStyle(.secondary)
                        if screen.architect {
                            Button("Stop this", role: .destructive) { Task { await step(.stop_api_private, .object(["p_id": .string(allowance.id)])) } }
                                .buttonStyle(.bordered)
                                .disabled(working)
                        }
                    }
                }
                if screen.architect, !key.cancelled {
                    NavigationLink { APIPrivateForm(key: key, stacks: screen.stacks) { await changed(); dismiss() } } label: {
                        Label("Allow a column about people", systemImage: "person.crop.circle.badge.exclamationmark")
                    }
                }
            } header: {
                Text("Columns about people")
            } footer: {
                Text("Left out unless an architect allows them, one by one, for one program and until a day.")
            }
        }
        Section("Lately") {
            if let calls {
                if calls.isEmpty { Text("Nothing has used it yet.").foregroundStyle(.secondary) }
                ForEach(calls.prefix(50)) { call in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: call.what.isEmpty ? call.way : call.what)
                        Text(verbatim: [SetupWords.day(call.at), call.outcome, call.rows.map { String(localized: "\($0) rows") } ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } else {
                ProgressView()
            }
        }
        if !key.cancelled {
            Section { Button("Cancel the key", role: .destructive) { cancelling = true }.disabled(working) }
        }
    }

    private func step(_ call: ServerCall, _ args: JSONValue) async {
        working = true
        defer { working = false }
        problem = await SetupServer.ask(call, args).problem
        guard problem == nil else { return }
        await changed()
        dismiss()
    }
}

/// Letting one program have named columns about people. The other architects are told.
private struct APIPrivateForm: View {
    let key: APIScreen.Key
    let stacks: [APIScreen.Stack]
    let changed: () async -> Void

    @State private var list = ""
    @State private var fields: Set<String> = []
    @State private var system = ""
    @State private var reason = ""
    @State private var ends: Date
    @State private var working = false
    @State private var problem: String?

    init(key: APIScreen.Key, stacks: [APIScreen.Stack], changed: @escaping () async -> Void) {
        self.key = key
        self.stacks = stacks
        self.changed = changed
        _ends = State(initialValue: APIEndDate.start(key.endsOn))
    }

    private var lists: [APIScreen.ListInAPI] {
        let reached = Set(key.stacks.map(\.app))
        return stacks.filter { reached.contains($0.app) }.flatMap(\.lists).filter { !$0.privateColumns.isEmpty }
    }

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Picker("List", selection: $list) {
                        Text("Choose a list").tag("")
                        ForEach(lists) { Text(verbatim: $0.title).tag($0.id) }
                    }
                    if let picked = lists.first(where: { $0.id == list }) {
                        ForEach(picked.privateColumns, id: \.self) { column in
                            Toggle(isOn: Binding(get: { fields.contains(column) }, set: { on in
                                if on { fields.insert(column) } else { fields.remove(column) }
                            })) { Text(verbatim: SetupWords.plain(column)) }
                        }
                    }
                } footer: {
                    Text("Pick only the columns the program can't do without.")
                }
                Section {
                    TextField("The program that receives them", text: $system)
                    TextField("Why it needs them", text: $reason, axis: .vertical)
                    APIEndDate(title: "Until", day: $ends, latest: key.endsOn)
                } footer: {
                    Text("The other System Architects and the head of the office are told what you allowed, and why.")
                }
                SetupNote(problem: problem)
                Section { Button("Allow these columns") { Task { await save() } }.disabled(working || fields.isEmpty || system.isEmpty || reason.count < 10) }
            }
        }
        .glassList()
        .navigationTitle("Allow a column about people")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: list) { _, _ in fields = [] }
    }

    private func save() async {
        working = true
        defer { working = false }
        problem = await SetupServer.ask(.allow_api_private, APIScreen.privateArgs(key: key.id, list: list, fields: fields.sorted(), system: system, reason: reason,
                                                                                 endsOn: UploadDates.iso(ends))).problem
        guard problem == nil else { return }
        await changed()
    }
}
