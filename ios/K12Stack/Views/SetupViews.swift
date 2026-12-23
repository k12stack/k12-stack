import K12StackCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// Set up your district (0540 to 0545), the same steps and words as on the website: what each stack needs, who has each
// sheet, how many are there, the choices to make, and when its people can start. The server says what this person may do
// and checks it again on every step.

/// One question to the server, with what to tell the person when it said no or could not be reached.
@MainActor
enum SetupServer {
    static func ask(_ call: ServerCall, _ args: JSONValue, patiently: Bool = false) async -> (reply: JSONValue?, problem: String?) {
        do {
            let reply = try await patiently ? Backend.shared.callPatiently(call, args) : Backend.shared.call(call, args)
            if reply["allowed"]?.bool == false {
                return (reply, reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that."))
            }
            return (reply, nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }
}

/// The board, kept while its screens are open, so a step on one shows on the others.
@MainActor
@Observable
final class SetupDesk {
    var board: SetupBoard?
    var problem: String?

    func load() async {
        let (reply, why) = await SetupServer.ask(.setup_board, .object([:]), patiently: true)
        if let reply {
            board = SetupBoard(json: reply)
            problem = nil
        } else {
            problem = why
        }
    }

    func stack(_ app: String) -> SetupBoard.Stack? { board?.stack(app) }
    func item(_ id: String) -> SetupBoard.Item? { board?.stacks.flatMap(\.items).first { $0.id == id } }
}

/// A line that says something went wrong, or that it was done.
struct SetupNote: View {
    var problem: String?
    var done: String?

    var body: some View {
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        if let done {
            Section { Label(done, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
        }
    }
}

// MARK: The board

struct SetupBoardView: View {
    @Environment(AppModel.self) private var model
    @State private var desk = SetupDesk()
    @State private var adding: String?
    @State private var note: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let board = desk.board, board.allowed {
                    content(board)
                } else if let board = desk.board {
                    Section { Text(board.reason ?? "").foregroundStyle(.secondary) }
                } else if let problem = desk.problem {
                    SetupNote(problem: problem)
                } else {
                    Section { ProgressView("Loading your setup") }
                }
            }
        }
        .glassList()
        .navigationTitle("Set up your district")
        .navigationBarTitleDisplayMode(.inline)
        .task { await desk.load() }
        .refreshable { await desk.load() }
    }

    @ViewBuilder private func content(_ board: SetupBoard) -> some View {
        if board.practice { PracticeSection() }
        SetupNote(problem: problem, done: note)
        if let cfo = board.cfo, cfo.waits { cfoSection(cfo, board) }
        Section {
            if board.stacks.isEmpty {
                Text("Nothing is waiting on you here.").foregroundStyle(.secondary)
            }
            ForEach(board.stacks) { stack in
                NavigationLink {
                    SetupStackView(app: stack.app, desk: desk)
                } label: {
                    SetupStackRow(stack: stack)
                }
            }
        } header: {
            Text("Your stacks")
        } footer: {
            Text("Start with one. Load what it needs, and its people can start while you work on the next.")
        }
        if let cfo = board.cfo, !cfo.waits { cfoSection(cfo, board) }
        Section("Files and lists") {
            NavigationLink { SetupFileView(kind: nil, app: nil) { await desk.load() } } label: { Label("Load a file you already have", systemImage: "doc.badge.plus") }
            NavigationLink { RecentLoadsView(kinds: nil) { await desk.load() } } label: { Label("Files loaded lately", systemImage: "clock.arrow.circlepath") }
            NavigationLink { ExportListsView(app: nil) } label: { Label("Lists to send", systemImage: "square.and.arrow.up") }
            NavigationLink { HandOversView(apps: board.stacks.map(\.app)) } label: { Label("Work for another program", systemImage: "arrow.left.arrow.right") }
        }
        if board.lead, !board.off.isEmpty {
            Section {
                ForEach(board.off) { off in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: off.want).fontWeight(.semibold)
                        Text(verbatim: off.name).font(.footnote).foregroundStyle(.secondary)
                        if off.wasOn {
                            Text("It was on before. Its records are back when you turn it on.").font(.footnote).foregroundStyle(.secondary)
                        }
                        Button(off.wasOn ? "Turn it on again" : "Add this stack") { Task { await add(off) } }
                            .buttonStyle(.bordered)
                            .disabled(adding != nil)
                            .accessibilityLabel(Text(verbatim: "\(off.wasOn ? String(localized: "Turn it on again") : String(localized: "Add this stack")): \(off.name)"))
                        if adding == off.app { ProgressView() }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Add a stack")
            } footer: {
                Text("Every stack is free, and you can add one at any time.")
            }
        }
    }

    /// Business and Finance waits for a CFO, who alone changes the finance settings (0549).
    @ViewBuilder private func cfoSection(_ cfo: SetupBoard.CFO, _ board: SetupBoard) -> some View {
        Section {
            if let name = cfo.name { LabeledContent("Your CFO", value: name) }
            if board.practice {
                if cfo.name == nil {
                    Button("Use a made-up CFO") { Task { await nameCFO(.object([:])) } }
                }
            } else {
                NavigationLink {
                    NameCFOView(helpers: board.helpers) { say in
                        problem = nil
                        note = say
                        await refresh()
                    }
                } label: {
                    Label(cfo.name == nil ? "Name your CFO" : "Name a different CFO", systemImage: "person.badge.key")
                }
            }
        } header: {
            Text("Your CFO")
        } footer: {
            if cfo.waits {
                Text("Business and Finance turns on when your CFO is named. Everything else you picked is ready now.")
            } else {
                Text("Only the CFO changes the finance settings and the Board's purchase limit.")
            }
        }
    }

    private func nameCFO(_ args: JSONValue) async {
        note = nil
        let (reply, why) = await SetupServer.ask(.name_cfo, args, patiently: true)
        problem = why
        guard why == nil else { return }
        note = reply?["say"]?.string
        await refresh()
    }

    private func refresh() async {
        await desk.load()
        await model.loadAreas()
    }

    private func add(_ off: SetupBoard.Off) async {
        adding = off.app
        defer { adding = nil }
        note = nil
        problem = await SetupServer.ask(.add_stacks, SetupBoard.addArgs([off.app]), patiently: true).problem
        guard problem == nil else { return }
        note = String(localized: "\(off.name) is on.")
        await desk.load()
        await model.loadAreas()
    }
}

/// Someone new, someone on the staff list, or the person setting up.
private struct NameCFOView: View {
    let helpers: [SetupBoard.Helper]
    let named: (String) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var how = SetupBoard.CFOChoice.new
    @State private var name = ""
    @State private var email = ""
    @State private var person = ""
    @State private var working = false
    @State private var problem: String?

    private var args: JSONValue? { SetupBoard.cfoArgs(how, name: name, email: email, person: person) }

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Picker("Who is it?", selection: $how) {
                        Text("Someone not here yet").tag(SetupBoard.CFOChoice.new)
                        if !helpers.isEmpty { Text("Someone on your staff list").tag(SetupBoard.CFOChoice.staff) }
                        Text("I am the CFO").tag(SetupBoard.CFOChoice.me)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Who is it?")
                } footer: {
                    Text("Only the CFO changes the finance settings and the Board's purchase limit.")
                }
                if how == .new {
                    Section {
                        TextField("Name", text: $name).textInputAutocapitalization(.words).autocorrectionDisabled()
                        TextField("Work email", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } footer: {
                        Text("They sign in with this email.")
                    }
                }
                if how == .staff {
                    Section {
                        Picker("Who", selection: $person) {
                            Text("Choose").tag("")
                            ForEach(helpers) { helper in
                                Text(verbatim: helper.title.isEmpty ? helper.name : "\(helper.name), \(helper.title)").tag(helper.id)
                            }
                        }
                    }
                }
                SetupNote(problem: problem)
                Section {
                    Button("Name the CFO") { Task { await save() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(working || args == nil)
                }
            }
        }
        .glassList()
        .navigationTitle("Name your CFO")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() async {
        guard let args else { return }
        working = true
        defer { working = false }
        let (reply, why) = await SetupServer.ask(.name_cfo, args, patiently: true)
        problem = why
        guard why == nil else { return }
        await named(reply?["say"]?.string ?? String(localized: "Your CFO is named."))
        dismiss()
    }
}

private struct SetupStackRow: View {
    let stack: SetupBoard.Stack

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: stack.want).fontWeight(.semibold)
            Text(verbatim: stack.name).font(.footnote).foregroundStyle(.secondary)
            Group {
                if stack.opened {
                    Label("Open to its people", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else if stack.missing.isEmpty {
                    Label("Ready to open", systemImage: "circle.fill").foregroundStyle(Color.accentColor)
                } else {
                    Label("Still needs: \(stack.missing.map(\.title).joined(separator: ", "))", systemImage: "circle.dotted")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: One stack

struct SetupStackView: View {
    let app: String
    let desk: SetupDesk

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var missing: [String] = []
    @State private var askingOpen = false
    @State private var off: SetupOff?
    @State private var why = ""
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?
    @State private var editing: StackSetting?

    var body: some View {
        List {
            GlassRows {
                if let stack = desk.stack(app) {
                    content(stack)
                } else {
                    Section { Text("This stack is off now.").foregroundStyle(.secondary) }
                }
            }
        }
        .glassList()
        .navigationTitle(desk.stack(app)?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await desk.load() }
        .confirmationDialog("Some sheets are still empty. Open it anyway?", isPresented: $askingOpen, titleVisibility: .visible) {
            Button("Open it anyway") { Task { await open(anyway: true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(verbatim: missing.joined(separator: ", "))
        }
        .sheet(item: $editing) { setting in
            NavigationStack {
                SettingEditor(setting: setting) { label in
                    note = String(localized: "\(label) is saved.")
                    editing = nil
                    Task { await desk.load() }
                }
            }
        }
        .sheet(isPresented: Binding(get: { off != nil }, set: { if !$0 { off = nil } })) {
            if let off {
                NavigationStack { TurnOffStackView(off: off, why: $why, problem: problem) { Task { await turnOff() } } }
            }
        }
    }

    @ViewBuilder private func content(_ stack: SetupBoard.Stack) -> some View {
        SetupNote(problem: off == nil ? problem : nil, done: note)
        Section {
            Text(verbatim: stack.want).font(.headline)
            if !stack.win.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("The first thing to try").font(.footnote.weight(.semibold))
                    Text(verbatim: stack.win).font(.footnote)
                }
            }
            if stack.opened {
                Label("Open to its people", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Open it to its people") { Task { await open(anyway: false) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(working)
            }
        }
        ForEach(SetupBoard.Need.allCases, id: \.self) { need in
            let items = stack.items(need)
            if !items.isEmpty {
                Section(LocalizedStringKey(need.title)) {
                    ForEach(items) { item in
                        NavigationLink {
                            SetupItemView(id: item.id, desk: desk)
                        } label: {
                            SetupItemRow(item: item)
                        }
                    }
                }
            }
        }
        if !stack.choices.isEmpty {
            Section {
                ForEach(stack.choices) { choice in
                    SetupChoiceRow(choice: choice, working: working, use: { Task { await use(choice) } }, change: { editing = choice.setting })
                }
            } header: {
                Text("Choices to make")
            } footer: {
                Text("A choice changes how the stack works for everyone, and it is recorded with your name. You can change it later in Settings.")
            }
        }
        if !stack.edges.isEmpty {
            Section("When the work goes to another office") {
                ForEach(stack.edges) { SetupEdgeRow(edge: $0) }
            }
        }
        Section("Lists") {
            NavigationLink { ExportListsView(app: stack.app) } label: { Label("Lists to send", systemImage: "square.and.arrow.up") }
            NavigationLink { HandOversView(apps: [stack.app]) } label: { Label("Work for another program", systemImage: "arrow.left.arrow.right") }
        }
        if desk.board?.lead == true {
            Section {
                Button("Turn this stack off", role: .destructive) { Task { await check() } }
                    .disabled(working)
            } footer: {
                Text("You see what would stop before anything does. Its records stay.")
            }
        }
    }

    private func open(anyway: Bool) async {
        working = true
        defer { working = false }
        note = nil
        let (reply, why) = await SetupServer.ask(.open_stack, SetupBoard.openArgs(app, anyway: anyway))
        missing = (reply?["missing"]?.array ?? []).compactMap(\.string)
        if !missing.isEmpty, why != nil {
            problem = nil
            askingOpen = true
            return
        }
        problem = why
        if why == nil { note = String(localized: "It is open. Its people can start.") }
        await desk.load()
    }

    private func use(_ choice: SetupBoard.Choice) async {
        guard let value = choice.recommend else { return }
        working = true
        defer { working = false }
        note = nil
        problem = await SetupServer.ask(.set_setup_choice, StackSettings.saveArgs(key: choice.setting.key, value: value)).problem
        if problem == nil { note = String(localized: "\(choice.setting.label) is saved.") }
        await desk.load()
    }

    private func check() async {
        working = true
        defer { working = false }
        note = nil
        problem = nil
        let (reply, why) = await SetupServer.ask(.turn_off_stack, SetupBoard.offArgs(app, check: true))
        if let why { problem = why } else if let reply { off = SetupOff(json: reply) }
    }

    private func turnOff() async {
        working = true
        defer { working = false }
        problem = await SetupServer.ask(.turn_off_stack, SetupBoard.offArgs(app, why: why, check: false)).problem
        guard problem == nil else { return }
        off = nil
        dismiss()
        await desk.load()
        await model.loadAreas()
    }
}

/// What stops and what stays, read before a stack is turned off.
private struct TurnOffStackView: View {
    let off: SetupOff
    @Binding var why: String
    let problem: String?
    let turnOff: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Text(verbatim: off.say)
                    if off.people > 0 { LabeledContent("People who work in it", value: "\(off.people)") }
                }
                if !off.handedOver.isEmpty {
                    Section {
                        ForEach(off.handedOver, id: \.self) { Text(verbatim: $0).font(.footnote) }
                    } header: {
                        Text("Work from your other stacks that will wait on a list")
                    } footer: {
                        Text("Send that list to whoever does the work. It is under Work for another program.")
                    }
                }
                Section { TextField("Why, if you want to say", text: $why, axis: .vertical) }
                SetupNote(problem: problem)
                Section { Button("Turn it off", role: .destructive, action: turnOff) }
            }
        }
        .glassList()
        .navigationTitle(off.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }
}

private struct SetupItemRow: View {
    let item: SetupBoard.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: item.title).fontWeight(.semibold)
                Spacer(minLength: 8)
                SetupItemState(item: item)
            }
            Text(verbatim: item.why).font(.footnote).foregroundStyle(.secondary)
            if let who = item.assignedTo {
                Text(item.mine ? "Given to you" : "Given to \(who)").font(.footnote.weight(.medium))
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct SetupItemState: View {
    let item: SetupBoard.Item

    var body: some View {
        Group {
            if item.have > 0 {
                Label("\(item.have) there now", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else if item.skipped {
                Label("Skipped", systemImage: "forward").foregroundStyle(.secondary)
            } else if item.state == "Done" {
                Label("Done", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Label("Nothing yet", systemImage: "circle.dotted").foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .labelStyle(.titleAndIcon)
    }
}

private struct SetupChoiceRow: View {
    let choice: SetupBoard.Choice
    let working: Bool
    let use: () -> Void
    let change: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: choice.setting.label).fontWeight(.semibold)
            Text("Now: \(choice.setting.shown.isEmpty ? String(localized: "Not set") : choice.setting.shown)")
            if let suggested = choice.suggested, !choice.agrees { Text("We suggest: \(suggested)") }
            Text(verbatim: choice.say).font(.footnote)
            if !choice.source.isEmpty {
                Text("Where this comes from: \(choice.source)").font(.footnote).foregroundStyle(.secondary)
            }
            if let by = choice.by, !by.isEmpty { Text("Decided by \(by)").font(.footnote).foregroundStyle(.secondary) }
            HStack {
                if choice.suggested != nil, !choice.agrees || !choice.decided {
                    Button(choice.agrees ? "Keep this" : "Use what we suggest", action: use).buttonStyle(.borderedProminent)
                }
                Button("Change", action: change).buttonStyle(.bordered)
            }
            .disabled(working)
        }
        .padding(.vertical, 2)
    }
}

private struct SetupEdgeRow: View {
    let edge: SetupBoard.Edge

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: edge.when).fontWeight(.medium)
            Group {
                if edge.on, let needs = edge.needs {
                    Text("It goes to \(needs) by itself.")
                } else if let needs = edge.needs {
                    Text("\(needs) is off here. Send the list \"\(edge.out)\" and load \"\(edge.back)\" when it comes back.")
                } else {
                    Text("Send the list \"\(edge.out)\" and load \"\(edge.back)\" when it comes back.")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: One sheet

struct SetupItemView: View {
    let id: String
    let desk: SetupDesk

    @State private var sheet: SetupSheet?
    @State private var person = ""
    @State private var hasDue = false
    @State private var due = Date()
    @State private var words = ""
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let item = desk.item(id) {
                    content(item)
                } else {
                    Section { Text("This sheet is not on your list now.").foregroundStyle(.secondary) }
                }
            }
        }
        .glassList()
        .navigationTitle(desk.item(id)?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            // The sheet's own columns, asked for with no file: its name is all that is sent
            guard sheet == nil, let item = desk.item(id) else { return }
            let empty = SetupAsk(SetupTable(headers: ["Name"], rows: []), known: KnownHeaders(names: ["name"], parts: []))
            sheet = await SetupServer.ask(.match_file, SetupFiles.matchArgs(empty, kind: item.kind, app: nil)).reply.flatMap { SetupMatch(json: $0).sheets.first }
        }
    }

    @ViewBuilder private func content(_ item: SetupBoard.Item) -> some View {
        SetupNote(problem: problem, done: note)
        Section {
            Text(verbatim: item.why)
            SetupItemState(item: item)
            if !item.who.isEmpty { Text("Who can load it: \(item.who).").font(.footnote).foregroundStyle(.secondary) }
            if let who = item.assignedTo {
                Text(item.mine ? "Given to you" : "Given to \(who)")
                if let day = item.due { LabeledContent("Due", value: SetupWords.day(day)) }
                if let said = item.note, !said.isEmpty { Text(verbatim: said).font(.footnote) }
            }
        }
        Section {
            if desk.board?.practice == true {
                Button("Load our made-up rows") { Task { await sample(item) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(working)
                if working { ProgressView() }
            }
            NavigationLink { SetupFileView(kind: item.kind, app: item.app) { await desk.load() } } label: {
                Label(desk.board?.practice == true ? "Try a file of your own" : "Load a file", systemImage: "doc.badge.plus")
            }
            NavigationLink { RecentLoadsView(kinds: [item.kind]) { await desk.load() } } label: {
                Label("Files loaded lately", systemImage: "clock.arrow.circlepath")
            }
        } footer: {
            Text("Any Excel, CSV, Word or PDF list you already have. The column names do not have to match ours.")
        }
        if let sheet, !sheet.kind.columns.isEmpty {
            Section("What goes in it") {
                ForEach(sheet.kind.columns) { SetupColumnHelp(column: $0) }
                ShareLink(item: SheetFile(name: "\(sheet.kind.kind).csv", text: sheet.kind.template), preview: SharePreview("\(sheet.kind.kind).csv")) {
                    Label("Share a blank one to fill in", systemImage: "square.and.arrow.up")
                }
            }
        }
        if let board = desk.board, board.lead, !board.helpers.isEmpty { give(item, board.helpers) }
        Section {
            if item.state == "To do" {
                Button("Skip this one") { Task { await save(item, state: "Skipped", done: String(localized: "Skipped. You can come back to it.")) } }
                Button("Mark it done") { Task { await save(item, state: "Done", done: String(localized: "Marked done.")) } }
            } else {
                Button("Put it back on the list") { Task { await save(item, state: "To do", done: String(localized: "It is back on the list.")) } }
            }
        }
        .disabled(working)
    }

    @ViewBuilder private func give(_ item: SetupBoard.Item, _ helpers: [SetupBoard.Helper]) -> some View {
        Section {
            Picker("Who", selection: $person) {
                Text("Choose a person").tag("")
                ForEach(helpers) { Text(verbatim: $0.title.isEmpty ? $0.name : "\($0.name), \($0.title)").tag($0.id) }
            }
            .pickerStyle(.navigationLink)
            Toggle("Needed by a day", isOn: $hasDue)
            if hasDue { DatePicker("Day", selection: $due, in: Date()..., displayedComponents: .date) }
            TextField("A note for them", text: $words, axis: .vertical)
            Button("Give it to them") {
                Task {
                    await save(item, person: person, due: hasDue ? UploadDates.iso(due) : nil, note: words,
                               done: String(localized: "Given. They are told what to load."))
                }
            }
            .disabled(working || person.isEmpty)
        } header: {
            Text("Give it to someone")
        }
    }

    private func save(_ item: SetupBoard.Item, state: String? = nil, person: String? = nil, due: String? = nil, note words: String? = nil, done: String) async {
        working = true
        defer { working = false }
        note = nil
        problem = await SetupServer.ask(.save_setup_task, SetupBoard.taskArgs(item, state: state, person: person, due: due, note: words)).problem
        if problem == nil {
            note = done
            self.person = ""
            self.words = ""
        }
        await desk.load()
    }

    private func sample(_ item: SetupBoard.Item) async {
        working = true
        defer { working = false }
        note = nil
        let (reply, why) = await SetupServer.ask(.load_sample, .object(["p_kind": .string(item.kind)]), patiently: true)
        let result = reply.map(ImportResult.init(json:))
        problem = result?.problems.first?.message ?? why
        if why == nil, let result, result.committed {
            problem = nil
            note = String(localized: "\(result.rows) made-up rows are loaded.")
        }
        await desk.load()
    }
}

struct SetupColumnHelp: View {
    let column: ImportKind.Column

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(verbatim: column.plain)
                if column.required { Text("Needed").font(.caption.weight(.semibold)).foregroundStyle(.orange) }
            }
            if !column.help.isEmpty { Text(verbatim: column.help).font(.footnote).foregroundStyle(.secondary) }
            if !column.example.isEmpty { Text("For example: \(column.example)").font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A sheet made on the phone and handed to the share sheet as a CSV file, never kept.
struct SheetFile: Transferable, Sendable {
    let name: String
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        // The mark at the start tells Excel the letters are UTF-8
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data("\u{FEFF}\($0.text)".utf8) }
            .suggestedFileName { $0.name }
    }
}

// MARK: The ways in

/// Settings: setting up the district, the lists a person may send and the API, each only for those it concerns.
struct SetupSection: View {
    let doors: SetupDoors
    @Environment(AppModel.self) private var model

    var body: some View {
        if doors.board || doors.lists || doors.api?.concernsMe == true {
            Section("Your district's setup") {
                if doors.board {
                    NavigationLink { SetupBoardView().environment(model) } label: { Label("Set up your district", systemImage: "checklist") }
                }
                if doors.lists {
                    NavigationLink { ExportListsView(app: nil) } label: { Label("Lists to send", systemImage: "square.and.arrow.up") }
                    NavigationLink { HandOversView(apps: Array(Set(model.areas.flatMap(\.screens).map(\.stack))).sorted()) } label: {
                        Label("Work for another program", systemImage: "arrow.left.arrow.right")
                    }
                }
                if let api = doors.api, api.concernsMe {
                    NavigationLink { APISettingsView() } label: {
                        LabeledContent {
                            if api.waitingOnMe > 0 { Text("\(api.waitingOnMe) waiting on you") }
                        } label: {
                            Label("API", systemImage: "key.horizontal")
                        }
                    }
                }
            }
        }
    }
}

/// Which of those concern this person. The server says; asked when Settings opens.
@MainActor
@Observable
final class SetupDoors {
    private(set) var board = false
    private(set) var lists = false
    private(set) var api: APIScreen?

    func load() async {
        async let asked = SetupServer.ask(.setup_board, .object([:]), patiently: true)
        async let mine = SetupServer.ask(.my_exports, .object(["p_app": .null]))
        async let keys = SetupServer.ask(.api_screen, .object([:]))
        let (first, second, third) = await (asked, mine, keys)
        board = first.reply?["allowed"]?.bool == true
        lists = !ExportList.list(second.reply ?? .null).isEmpty
        api = third.reply.map(APIScreen.init(json:))
    }
}

/// What an empty screen says, above the screen itself: what to load first, and the way to load it.
struct SetupHintBar: ViewModifier {
    let app: String
    let screen: String
    @State private var hint: SetupHint?

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top) {
                if let hint {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top) {
                            Label(hint.say, systemImage: "tray.and.arrow.down")
                                .font(.subheadline)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("Hide this", systemImage: "xmark") { self.hint = nil }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                        }
                        if hint.canLoad, let kind = hint.kind, let title = hint.title {
                            NavigationLink { SetupFileView(kind: kind, app: app) { await load() } } label: { Text("Load \(title)") }
                                .buttonStyle(.glassProminent)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pane()
                    .padding(.horizontal)
                    // It stands over the screen, so the largest text sizes leave room for what is under it
                    .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                }
            }
            .task { await load() }
    }

    private func load() async {
        // Nothing to say, or no answer: the screen speaks for itself
        guard let reply = try? await Backend.shared.call(.setup_hint, SetupHint.args(app: app, screen: screen)) else { return }
        hint = SetupHint(json: reply)
    }
}
