import K12StackCore
import SwiftUI
import UniformTypeIdentifiers

// The screens every stack shares (0278), on the phone: a stack's Settings, its Bulk import and the Safety and
// Security setup. Each change goes through the same server function as on the website, which checks the person again.

// MARK: Settings

/// A stack's district settings, each with its owner and the rule behind it. The person changes the ones they own.
struct StackSettingsView: View {
    let stack: String
    let title: String
    @State private var settings: StackSettings?
    @State private var problem: String?
    @State private var editing: StackSetting?
    @State private var saved: String?

    var body: some View {
        List {
            GlassRows {
                if let settings {
                    if !settings.allowed {
                        Section { Text(settings.reason ?? "Settings are not part of your job here.").foregroundStyle(.secondary) }
                    } else if settings.settings.isEmpty {
                        Section { Text("This stack has no settings of its own yet.").foregroundStyle(.secondary) }
                    } else {
                        Section {
                            Text("The district choices this stack runs on, each with its owner. You can change the ones you own; the server checks the owner and the limits.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if let saved {
                            Section { Label(saved, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                        }
                        ForEach(settings.categories, id: \.self) { category in
                            Section(category) {
                                ForEach(settings.settings.filter { $0.category == category }) { setting in
                                    SettingRow(setting: setting) { editing = setting }
                                }
                            }
                        }
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the settings") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { setting in
            NavigationStack {
                SettingEditor(setting: setting) { label in
                    saved = "\(label) is saved."
                    editing = nil
                    Task { await load() }
                }
            }
        }
    }

    private func load() async {
        do {
            settings = StackSettings(json: try await Backend.shared.call(.my_stack_settings, StackSettings.args(stack: stack)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct SettingRow: View {
    let setting: StackSetting
    let change: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(setting.label).fontWeight(.semibold)
            Text(setting.shown.isEmpty ? "Not set" : setting.shown)
            if !setting.detail.isEmpty {
                Text(setting.detail).font(.footnote).foregroundStyle(.secondary)
            }
            if !setting.basis.isEmpty, setting.basis != setting.detail {
                Text("Basis: \(setting.basis)").font(.footnote).foregroundStyle(.secondary)
            }
            Text("Owner: \(setting.owner)").font(.footnote).foregroundStyle(.secondary)
            if setting.mayChange {
                Button("Change", action: change)
                    .buttonStyle(.bordered)
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 2)
    }
}

struct SettingEditor: View {
    let setting: StackSetting
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var flag = false
    @State private var amounts: [String: String] = [:]
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                Text(setting.label).fontWeight(.semibold)
                if !setting.detail.isEmpty { Text(setting.detail).font(.footnote).foregroundStyle(.secondary) }
            }
            Section("Value") { field }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
            Section {
                Text("Saving changes the district's setting for everyone, and the change is recorded with your name.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Change setting")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }.disabled(saving)
            }
        }
        .onAppear(perform: start)
    }

    @ViewBuilder private var field: some View {
        switch setting.kind {
        case .yesNo:
            Toggle(setting.label, isOn: $flag)
        case .number:
            TextField("Number", text: $text).keyboardType(.decimalPad)
            if let words = limits { Text(words).font(.footnote).foregroundStyle(.secondary) }
        case let .choice(options):
            Picker(setting.label, selection: $text) {
                ForEach(options, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.inline)
        case .text:
            TextField(setting.label, text: $text)
        case .list:
            TextField("One item a line", text: $text, axis: .vertical).lineLimit(3...10)
        case let .amounts(names):
            ForEach(names, id: \.self) { name in
                LabeledContent(name) {
                    TextField("Amount", text: Binding(get: { amounts[name] ?? "" }, set: { amounts[name] = $0 }))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
            }
        case .object:
            TextField("JSON", text: $text, axis: .vertical)
                .lineLimit(3...12)
                .font(.footnote.monospaced())
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    private var limits: String? {
        switch (setting.min, setting.max) {
        case let (min?, max?): return "From \(StackSettingWords.number(min)) to \(StackSettingWords.number(max))."
        case let (min?, nil): return "At least \(StackSettingWords.number(min))."
        case let (nil, max?): return "At most \(StackSettingWords.number(max))."
        default: return nil
        }
    }

    private func start() {
        text = setting.editText
        flag = setting.value.bool == true
        if case let .amounts(names) = setting.kind {
            for name in names { amounts[name] = setting.value[name]?.text ?? "" }
        }
    }

    private func save() async {
        let typed = setting.kind == .yesNo ? (flag ? "true" : "false") : text
        let value: JSONValue
        switch setting.parse(typed, amounts: amounts) {
        case let .success(parsed): value = parsed
        case let .failure(why):
            problem = why.message
            return
        }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.set_setting, StackSettings.saveArgs(key: setting.key, value: value))
            if reply["allowed"]?.bool == false {
                problem = reply["reason"]?.string ?? "It was not saved. Check the value and try again."
                return
            }
            done(setting.label)
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private enum StackSettingWords {
    static func number(_ n: Double) -> String {
        n == n.rounded() ? String(Int(n)) : String(n)
    }
}

// MARK: Bulk import

/// Load a whole sheet at once. Check runs every row through the same rules as the screens and saves nothing; Load
/// saves only if every row passes. A person can load only what they could enter by hand.
struct BulkImportView: View {
    @Environment(AppModel.self) private var model
    let stack: String
    @State private var kinds: [ImportKind]?
    @State private var reason: String?
    @State private var problem: String?
    @State private var chosen = ""
    @State private var picking = false
    @State private var rows: [[String: String]]?
    @State private var fileName = ""
    @State private var result: ImportResult?
    @State private var working = false
    @State private var files: [LargeFile] = []
    @State private var sending = ""

    private var kind: ImportKind? { kinds?.first { $0.kind == chosen } ?? kinds?.first }
    private var visitor: Bool { model.me?.visitor == true }

    var body: some View {
        List {
            GlassRows {
                if let kinds {
                    if kinds.isEmpty {
                        Section { Text(reason ?? "Nothing to load here.").foregroundStyle(.secondary) }
                    } else if let kind {
                        Section {
                            Picker("What to load", selection: $chosen) {
                                ForEach(kinds) { Text($0.title).tag($0.kind) }
                            }
                            Text(kind.detail).font(.footnote)
                            Text("Who can load it: \(kind.who).").font(.footnote).foregroundStyle(.secondary)
                            ShareLink("Share the CSV template", item: kind.template,
                                      preview: SharePreview("\(kind.kind).csv"))
                        }
                        Section("Columns") {
                            ForEach(kind.columns) { column in
                                ColumnRow(column: column)
                            }
                        }
                        Section("Your sheet") {
                            if visitor {
                                Button("Use our made-up rows") { Task { await ours(kind) } }
                                    .disabled(working)
                                NoFilesOfYourOwn()
                            } else {
                                Button {
                                    picking = true
                                } label: {
                                    Label(fileName.isEmpty ? "Choose a CSV file" : fileName, systemImage: "doc.badge.plus")
                                }
                                NavigationLink { SetupFileView(kind: kind.kind, app: stack) { await loadFiles() } } label: {
                                    Label("Load an Excel, Word or PDF list", systemImage: "tablecells")
                                }
                                Text("A CSV with these column names loads here. A list with other column names, or in Excel, Word or PDF, is matched for you first.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            NavigationLink { RecentLoadsView(kinds: [kind.kind]) { await loadFiles() } } label: {
                                Label("Files loaded lately", systemImage: "clock.arrow.circlepath")
                            }
                            if let rows {
                                Text(rowsWords(rows.count)).font(.footnote)
                                if rows.count > LargeFile.above {
                                    largeFile(kind, rows: rows)
                                } else {
                                    HStack {
                                        Button("Check") { Task { await run(kind, commit: false) } }
                                            .buttonStyle(.bordered)
                                            .disabled(working)
                                        Button("Load") { Task { await run(kind, commit: true) } }
                                            .buttonStyle(.borderedProminent)
                                            .disabled(working || !(result?.mayLoad ?? false))
                                    }
                                }
                            }
                            if !sending.isEmpty { Text(sending).font(.footnote) }
                        }
                        if let result { ImportResultSection(result: result) }
                        if !files.isEmpty {
                            Section("Large files") {
                                ForEach(files) { file in
                                    LargeFileRow(file: file) { await loadFiles() }
                                }
                            }
                        }
                    }
                    if let problem {
                        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading what this stack can load") }
                }
            }
        }
        .glassList()
        .navigationTitle("Bulk import")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .task {
            // While one is loading, its numbers move
            while !Task.isCancelled {
                await loadFiles()
                try? await Task.sleep(for: .seconds(files.contains(where: \.open) ? 15 : 60))
            }
        }
        .onChange(of: chosen) { _, _ in
            rows = nil
            fileName = ""
            result = nil
            sending = ""
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { picked in
            read(picked)
        }
    }

    @ViewBuilder private func largeFile(_ kind: ImportKind, rows: [[String: String]]) -> some View {
        if kind.inPieces {
            Text("This is a large file. It is sent in parts and loaded for you, so you can leave this screen. Good rows are kept, and the rows with a problem are listed to fix and send again.")
                .font(.footnote)
            Button("Load it now") { Task { await send(kind, rows: rows, tonight: false) } }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            Button("Load it tonight") { Task { await send(kind, rows: rows, tonight: true) } }
                .buttonStyle(.bordered)
                .disabled(working)
        } else {
            Text("This sheet has to balance or be checked as a whole, so it loads as one file of up to 5,000 rows.")
                .font(.footnote)
        }
    }

    private func loadFiles() async {
        if let reply = try? await Backend.shared.call(.my_loads, .object([:])) { files = LargeFile.list(reply) }
    }

    private func send(_ kind: ImportKind, rows: [[String: String]], tonight: Bool) async {
        working = true
        defer { working = false }
        do {
            let started = try await Backend.shared.call(.start_load, LargeFile.startArgs(kind: kind.kind, rows: rows.count, filename: fileName, tonight: tonight))
            guard let id = started["id"]?.string else {
                problem = started["reason"]?.string ?? "The file could not be sent."
                return
            }
            let parts = LargeFile.parts(id: id, rows: rows)
            for (n, part) in parts.enumerated() {
                sending = "Sending part \(n + 1) of \(parts.count). Keep this screen open until it says sent."
                let reply = try await Backend.shared.call(.add_load_rows, part)
                if let refusal = reply["reason"]?.string {
                    problem = refusal
                    sending = ""
                    return
                }
            }
            problem = nil
            sending = tonight ? "Sent. It loads tonight, and you are told when it is done." : "Sent. Loading starts within a minute, and you are told when it is done."
        } catch {
            problem = Assistant.message(error)
            sending = ""
        }
        await loadFiles()
    }

    private func rowsWords(_ n: Int) -> String {
        n == 1 ? "1 row read from \(fileName)." : "\(n) rows read from \(fileName)."
    }

    private func load() async {
        do {
            let found = ImportKind.list(try await Backend.shared.call(.my_import_kinds, ImportKind.args(stack: stack)))
            kinds = found.kinds
            reason = found.reason
            if chosen.isEmpty { chosen = found.kinds.first?.kind ?? "" }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The made-up rows of this sheet, checked and loaded by the same function as a district's own.
    private func ours(_ kind: ImportKind) async {
        result = nil
        rows = nil
        working = true
        defer { working = false }
        do {
            rows = MadeUpFile.rows(try await Backend.shared.call(.made_up_rows, .object(["p_kind": .string(kind.kind)])))
            fileName = String(localized: "made-up rows")
            problem = rows == nil ? String(localized: "There are no made-up rows for this sheet. Try Schools and buildings, or Vendors.") : nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func read(_ picked: Result<URL, Error>) {
        result = nil
        rows = nil
        switch picked {
        case let .failure(error):
            problem = error.localizedDescription
        case let .success(url):
            let opened = url.startAccessingSecurityScopedResource()
            defer { if opened { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                problem = "That file could not be read. Choose it again, or save it to Files first."
                return
            }
            let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
            do {
                rows = try CSV.rows(text)
                fileName = url.lastPathComponent
                problem = nil
            } catch {
                problem = "That file has no rows under its header line. The first line names the columns."
            }
        }
    }

    private func run(_ kind: ImportKind, commit: Bool) async {
        guard let rows else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.import_rows, kind.loadArgs(rows: rows, commit: commit, filename: fileName))
            result = ImportResult(json: reply)
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A file that was sent: how far it is, and the rows with a problem as a sheet to fix.
private struct LargeFileRow: View {
    let file: LargeFile
    let changed: () async -> Void
    @State private var sheet: String?
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(file.title).fontWeight(.semibold)
            Text(file.mine ? file.filename : "Sent by \(file.by)").font(.footnote).foregroundStyle(.secondary)
            Text("\(file.status): \(file.loaded) of \(file.total) loaded, \(file.problems) with a problem.").font(.footnote)
            if !file.why.isEmpty { Text(file.why).font(.footnote) }
            if file.open, file.total > 0 {
                ProgressView(value: Double(file.total - file.left), total: Double(file.total))
                    .accessibilityLabel("Progress")
                Button("Stop", role: .destructive) { Task { await stop() } }
                    .buttonStyle(.bordered)
            }
            if file.mine, file.problems > 0 {
                if let sheet {
                    ShareLink("Share the rows with a problem", item: sheet, preview: SharePreview("\(file.kind)-to-fix.csv"))
                } else {
                    Button("Get the rows with a problem") { Task { await fetch() } }
                        .buttonStyle(.bordered)
                }
            }
            if let problem { Text(problem).font(.footnote).foregroundStyle(.orange) }
        }
        .buttonStyle(.borderless)
    }

    private func stop() async {
        do {
            let reply = try await Backend.shared.call(.stop_load, .object(["p_id": .string(file.id)]))
            problem = reply["reason"]?.string
        } catch {
            problem = Assistant.message(error)
        }
        await changed()
    }

    private func fetch() async {
        do {
            let reply = try await Backend.shared.call(.load_problems, .object(["p_id": .string(file.id), "p_from": .number(0)]))
            if let refusal = reply["reason"]?.string { problem = refusal } else { sheet = LargeFile.problemSheet(reply) }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct ColumnRow: View {
    let column: ImportKind.Column

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(column.name).font(.body.monospaced())
                if column.required {
                    Text("Required").font(.caption.weight(.semibold)).foregroundStyle(Color.orange)
                }
            }
            if !column.help.isEmpty { Text(column.help).font(.footnote).foregroundStyle(.secondary) }
            if !column.example.isEmpty { Text("For example: \(column.example)").font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

private struct ImportResultSection: View {
    let result: ImportResult

    var body: some View {
        Section("Result") {
            if let refusal = result.refusal {
                Label(refusal, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            } else {
                Text(summary).fontWeight(.semibold)
                if result.committed {
                    Label("Loaded.", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                } else if result.errors == 0 {
                    Text("Every row passes. Choose Load to save them.").font(.footnote)
                } else {
                    Text("Fix these rows in your sheet, then choose the file again and Check.").font(.footnote)
                }
                ForEach(result.problems) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Row \(row.row)").fontWeight(.semibold)
                        Text(row.message).font(.footnote)
                    }
                }
            }
        }
    }

    private var summary: String {
        let problems = result.errors == 1 ? "1 problem" : "\(result.errors) problems"
        let rows = result.rows == 1 ? "1 row" : "\(result.rows) rows"
        return "\(result.status): \(rows), \(problems)."
    }
}

// MARK: Safety and Security setup

/// Campus profiles, the questions that wait for the district's counsel, and who is named to open the most
/// restricted records.
struct SafetySetupView: View {
    enum Part: String, CaseIterable, Identifiable {
        case campuses = "Campuses"
        case counsel = "Counsel questions"
        case access = "Named access"
        var id: String { rawValue }
    }

    @State private var part: Part = .campuses
    @State private var campuses: SafetySetup.Campuses?
    @State private var counsel: SafetySetup.Counsel?
    @State private var grants: SafetySetup.Grants?
    @State private var problem: String?
    @State private var note: String?
    @State private var profile: SafetySetup.Campus?
    @State private var naming = false
    @State private var ending: SafetySetup.Grant?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Picker("Part", selection: $part) {
                        ForEach(Part.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                if let note {
                    Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
                switch part {
                case .campuses: campusesPart
                case .counsel: counselPart
                case .access: accessPart
                }
            }
        }
        .glassList()
        .navigationTitle("Safety setup")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: part) { await load() }
        .refreshable { await load() }
        .sheet(item: $profile) { campus in
            NavigationStack {
                CampusProfileEditor(campus: campus) {
                    note = "Profile saved. Add what is missing on the calendar to bring in any new duty."
                    profile = nil
                    Task { await load() }
                }
            }
        }
        .sheet(isPresented: $naming) {
            NavigationStack {
                NameAPersonForm(campuses: campuses?.campuses ?? []) {
                    note = "Named. The grant is on record."
                    naming = false
                    Task { await load() }
                }
            }
        }
        .sheet(item: $ending) { grant in
            NavigationStack {
                EndGrantForm(grant: grant) {
                    note = "Grant ended."
                    ending = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private var campusesPart: some View {
        if let campuses {
            if !campuses.shown {
                Section { Text("Your role does not include campus profiles.").foregroundStyle(.secondary) }
            } else {
                Section {
                    Text("A profile decides which duties the calendar makes for a campus: a railroad nearby adds the train derailment annex, a polling place adds its own, and the local fire authority can set the number of fire drills.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if campuses.campuses.isEmpty {
                    Section { Text("No campus is set up in Core yet.").foregroundStyle(.secondary) }
                }
                ForEach(campuses.campuses) { campus in
                    Section(campus.name) {
                        LabeledContent("Principal", value: campus.principal.isEmpty ? "No principal named" : campus.principal)
                        LabeledContent("In use", value: campus.inUse ? "Yes" : "No")
                        LabeledContent("Within 1,000 yards of a railroad", value: SafetySetupWords.yesNo(campus.nearRail))
                        LabeledContent("Polling place", value: SafetySetupWords.yesNo(campus.pollingPlace))
                        LabeledContent("Fire drills each semester", value: SafetySetupWords.drills(campus))
                        LabeledContent("Profile", value: campus.saved ? "Saved" : "Not saved")
                        if campuses.canSetUp {
                            Button("Change the profile") { profile = campus }
                        }
                    }
                }
                if !campuses.rules.isEmpty {
                    Section("The rules behind it") {
                        ForEach(campuses.rules, id: \.self) { Text($0).font(.footnote) }
                    }
                }
            }
        } else {
            Section { ProgressView("Loading the campuses") }
        }
    }

    @ViewBuilder private var counselPart: some View {
        if let counsel {
            if !counsel.shown {
                Section { Text("Your role does not include the counsel questions.").foregroundStyle(.secondary) }
            } else {
                if !counsel.note.isEmpty {
                    Section { Text(counsel.note).font(.footnote).foregroundStyle(.secondary) }
                }
                ForEach(counsel.questions) { q in
                    Section {
                        Text(q.question)
                        Text("Until counsel answers: \(q.meanwhile)").font(.footnote)
                        ForEach(q.settings, id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
                        Text(q.confirmed ? "Confirmed by counsel" : "Not confirmed by counsel")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(q.confirmed ? Color.green : Color.orange)
                    }
                }
            }
        } else {
            Section { ProgressView("Loading the counsel questions") }
        }
    }

    @ViewBuilder private var accessPart: some View {
        if let grants {
            if !grants.shown {
                Section { Text("Your role does not include named access.").foregroundStyle(.secondary) }
            } else {
                Section {
                    Text("A few records open only to people named here, for a reason and until a day: the threat process log, restricted plan annexes and reunification rosters. Being Safety and Security staff is not enough.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if grants.canManage {
                        Button("Name a person") { naming = true }
                    }
                }
                if grants.grants.isEmpty {
                    Section { Text("Nobody is named.").foregroundStyle(.secondary) }
                }
                ForEach(grants.grants) { grant in
                    Section {
                        Text(grant.person).fontWeight(.semibold)
                        Text("May open: \(grant.kind), \(grant.campus)").font(.footnote)
                        Text("Why: \(grant.reason)").font(.footnote)
                        Text("Named \(grant.grantedOn) by \(grant.grantedBy). Until \(grant.endsOn).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(grant.state).font(.footnote.weight(.semibold))
                        if grants.canManage && grant.inForce {
                            Button("End it", role: .destructive) { ending = grant }
                        }
                    }
                }
                if grants.canManage {
                    Section("Reads by the superintendent") {
                        if grants.reads.isEmpty {
                            Text("No reads are recorded.").foregroundStyle(.secondary)
                        }
                        ForEach(grants.reads) { read in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(read.person): \(read.what)")
                                Text("\(read.campus), \(read.at)").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        } else {
            Section { ProgressView("Loading named access") }
        }
    }

    private func load() async {
        do {
            switch part {
            case .campuses:
                campuses = SafetySetup.Campuses(json: try await Backend.shared.call(.ss_campuses, .object([:])))
            case .counsel:
                counsel = SafetySetup.Counsel(json: try await Backend.shared.call(.ss_counsel, .object([:])))
            case .access:
                grants = SafetySetup.Grants(json: try await Backend.shared.call(.ss_grants, .object([:])))
                if campuses == nil {
                    campuses = SafetySetup.Campuses(json: try? await Backend.shared.call(.ss_campuses, .object([:])))
                }
            }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private enum SafetySetupWords {
    static func yesNo(_ value: Bool?) -> String {
        guard let value else { return "Not answered" }
        return value ? "Yes" : "No"
    }

    static func drills(_ campus: SafetySetup.Campus) -> String {
        guard let n = campus.fireDrills else { return "The rule's number" }
        return campus.fireAuthority.isEmpty ? String(n) : "\(n), set by \(campus.fireAuthority)"
    }
}

private struct CampusProfileEditor: View {
    let campus: SafetySetup.Campus
    let done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var inUse = true
    @State private var nearRail = "Not answered"
    @State private var polling = "Not answered"
    @State private var drills = ""
    @State private var authority = ""
    @State private var noteText = ""
    @State private var problem: String?
    @State private var saving = false
    private let answers = ["Not answered", "Yes", "No"]

    var body: some View {
        Form {
            Section {
                Toggle("In use this year", isOn: $inUse)
                Picker("Within 1,000 yards of a railroad", selection: $nearRail) {
                    ForEach(answers, id: \.self) { Text($0).tag($0) }
                }
                Picker("Used as a polling place", selection: $polling) {
                    ForEach(answers, id: \.self) { Text($0).tag($0) }
                }
            }
            Section {
                TextField("Fire drills each semester", text: $drills).keyboardType(.numberPad)
                TextField("Fire authority that set it", text: $authority)
            } footer: {
                Text("Leave the number blank to use the rule's number. Fill it in only when the local fire authority set another.")
            }
            Section("Note") {
                TextField("Note", text: $noteText, axis: .vertical).lineLimit(2...6)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .navigationTitle(campus.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(saving) }
        }
        .onAppear {
            inUse = campus.inUse
            nearRail = Self.word(campus.nearRail)
            polling = Self.word(campus.pollingPlace)
            drills = campus.fireDrills.map(String.init) ?? ""
            authority = campus.fireAuthority
            noteText = campus.note
        }
    }

    private static func word(_ value: Bool?) -> String {
        guard let value else { return "Not answered" }
        return value ? "Yes" : "No"
    }

    private static func bool(_ word: String) -> Bool? {
        word == "Yes" ? true : (word == "No" ? false : nil)
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let fields = SafetySetup.Campus.fields(inUse: inUse, nearRail: Self.bool(nearRail), pollingPlace: Self.bool(polling),
                                               fireDrills: drills, fireAuthority: authority, note: noteText)
        do {
            let reply = try await Backend.shared.call(.ss_save_campus_profile,
                                                      .object(["p_campus": .string(campus.campus), "p_fields": fields]))
            if reply["allowed"]?.bool == false {
                problem = reply["reason"]?.string ?? "The profile was not saved."
                return
            }
            done()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct NameAPersonForm: View {
    let campuses: [SafetySetup.Campus]
    let done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var people: [Choice] = []
    @State private var person = ""
    @State private var kind = SafetySetup.grantKinds[0]
    @State private var campus = ""
    @State private var until = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
    @State private var reason = ""
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                Text("Being Safety and Security staff is not enough to open these records. Each grant names one person, a reason and an end day.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section {
                Picker("Person", selection: $person) {
                    Text("Choose").tag("")
                    ForEach(people, id: \.valueText) { p in Text(p.label).tag(p.valueText) }
                }
                Picker("May open", selection: $kind) {
                    ForEach(SafetySetup.grantKinds, id: \.self) { Text($0).tag($0) }
                }
                Picker("Campus", selection: $campus) {
                    Text("Every campus").tag("")
                    ForEach(campuses) { c in Text(c.name).tag(c.campus) }
                }
                DatePicker("Until", selection: $until, in: Date()...(Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()),
                           displayedComponents: .date)
            } footer: {
                Text("A year at most.")
            }
            Section("Why") {
                TextField("A few words someone could read later. Never a student's name.", text: $reason, axis: .vertical)
                    .lineLimit(2...5)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .navigationTitle("Name a person")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Name them") { Task { await save() } }
                    .disabled(saving || person.isEmpty || reason.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .task {
            if let reply = try? await Backend.shared.call(.ss_grant_people, .object([:])) {
                people = Choice.list(from: reply)
            }
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let day = UploadDates.iso(until)
        do {
            let reply = try await Backend.shared.call(.ss_grant, SafetySetup.grantArgs(person: person, kind: kind,
                                                                                         campus: campus.isEmpty ? nil : campus,
                                                                                         reason: reason, endsOn: day))
            if reply["allowed"]?.bool == false {
                problem = reply["reason"]?.string ?? "The grant was not made."
                return
            }
            done()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct EndGrantForm: View {
    let grant: SafetySetup.Grant
    let done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                Text("\(grant.person) will no longer open the \(grant.kind.lowercased()).")
            }
            Section("Why") {
                TextField("A few words someone could read later. Never a student's name.", text: $reason, axis: .vertical)
                    .lineLimit(2...5)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .navigationTitle("End the grant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("End it", role: .destructive) { Task { await save() } }
                    .disabled(saving || reason.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.ss_revoke_grant, .object(["p_id": .string(grant.id),
                                                                                  "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))]))
            if reply["allowed"]?.bool == false {
                problem = reply["reason"]?.string ?? "The grant was not ended."
                return
            }
            done()
        } catch {
            problem = Assistant.message(error)
        }
    }
}
