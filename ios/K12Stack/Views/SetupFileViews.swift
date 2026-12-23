import K12StackCore
import SwiftUI
import UniformTypeIdentifiers

// A file a district already has, matched to our sheets by the names of its columns (0542). The phone reads the file. The
// server is asked with the column names K12 Stack knows and the shapes under them (SetupAsk), and gets rows only when the
// person checks or loads them, with our own columns and nothing else. In a practice district no row is ever sent.

struct SetupFileView: View {
    /// The sheet, when the person already said which. Nil: K12 Stack says what the file looks like.
    let kind: String?
    let app: String?
    /// After a load, or one taken back.
    let changed: () async -> Void

    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var fileName = ""
    @State private var tables: [SetupTable] = []
    @State private var tab = 0
    @State private var asked: SetupAsk?
    @State private var known: KnownHeaders?
    @State private var match: SetupMatch?
    @State private var sheets: [SetupSheet] = []
    @State private var chosen = ""
    @State private var result: ImportResult?
    @State private var lines: [Int] = []
    @State private var working = false
    @State private var sending: String?
    @State private var note: String?
    @State private var problem: String?
    @State private var loads = 0

    private var table: SetupTable? { tables.indices.contains(tab) ? tables[tab] : nil }
    private var at: Int? { sheets.firstIndex { $0.id == chosen } }
    private var practice: Bool { model.me?.practice == true }

    private static let kinds: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .pdf]
        + ["xlsx", "docx", "xls", "doc"].compactMap { UTType(filenameExtension: $0) }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Button { picking = true } label: {
                        Label(fileName.isEmpty ? String(localized: "Choose a file") : fileName, systemImage: "doc.badge.plus")
                    }
                    .disabled(working)
                    if tables.count > 1 {
                        Picker("Which part of it", selection: $tab) {
                            ForEach(tables.indices, id: \.self) { i in
                                Text(tables[i].name.isEmpty ? String(localized: "Table \(i + 1)") : tables[i].name).tag(i)
                            }
                        }
                    }
                    if let table { Text("\(table.rows.count) rows read.").font(.footnote) }
                    if working { ProgressView() }
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(practice
                             ? "What is in your file stays on this phone. A practice district loads our made-up rows only."
                             : "Excel, CSV, Word or PDF. The phone reads it. Your rows are sent when you press Check or Load, with only the columns you matched.")
                        Text("To suggest where each column goes, we send two things. The first is the column names we know, such as \"room number\"; one we don't know is sent as \"column 7\". The second is the pattern of what is under each column, such as 99/99/9999 for a date.")
                    }
                }
                SetupNote(problem: problem, done: note)
                if let match { matched(match) }
                if let result { SetupResultSection(result: result, lines: lines) }
                if let sending { Section { Text(verbatim: sending) } }
                if loads > 0, let at {
                    Section {
                        NavigationLink { RecentLoadsView(kinds: [sheets[at].id], changed: changed) } label: {
                            Label("Not right? Take this load back", systemImage: "arrow.uturn.backward")
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Load a file")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $picking, allowedContentTypes: Self.kinds) { picked in
            Task { await read(picked) }
        }
        .onChange(of: tab) { _, _ in Task { await ask() } }
        .onChange(of: chosen) { _, _ in clearResult() }
    }

    // MARK: The match

    @ViewBuilder private func matched(_ match: SetupMatch) -> some View {
        if !match.refused.isEmpty {
            Section {
                ForEach(match.refused) { column in
                    LabeledContent { Text(verbatim: column.why) } label: { Text(verbatim: column.header) }
                }
            } header: {
                Text("Never loaded")
            } footer: {
                Text("These columns stay on your phone, whatever you match.")
            }
        }
        if sheets.isEmpty {
            Section {
                Text("None of our sheets looks like this file. Open the stack it belongs to, pick the sheet there, and choose the file again.")
                    .foregroundStyle(.secondary)
            }
        } else {
            if sheets.count > 1 {
                Section {
                    Picker("What is in this file?", selection: $chosen) {
                        ForEach(sheets) { Text(verbatim: $0.kind.title).tag($0.id) }
                    }
                    .pickerStyle(.inline)
                }
            }
            if let at, let table { columns(at, table) }
        }
    }

    @ViewBuilder private func columns(_ at: Int, _ table: SetupTable) -> some View {
        let sheet = sheets[at]
        let ours = sheet.kind.columns
        let shown = ours.filter { sheet.map[$0.name] != nil || $0.required }
        let rest = ours.filter { sheet.map[$0.name] == nil && !$0.required }
        Section {
            ForEach(shown) { column in row(column, at, table) }
        } header: {
            Text(verbatim: sheet.kind.title)
        } footer: {
            Text(sheet.saved ? "Matched the way your district matched a file like this before. Change any that is wrong."
                 : "Each of our columns, and the column of your file it comes from. Change any that is wrong.")
        }
        if !rest.isEmpty {
            Section {
                DisclosureGroup("More columns we can take") {
                    ForEach(rest) { column in row(column, at, table) }
                }
            }
        }
        if let asked {
            Section {
                DisclosureGroup("See exactly what was sent to suggest this") {
                    ForEach(asked.lines, id: \.self) { Text(verbatim: $0).font(.footnote.monospaced()) }
                }
            }
        }
        let left = sheet.leftOut(table.headers)
        if !left.isEmpty {
            Section("Stays on your phone") { Text(verbatim: left.joined(separator: ", ")).font(.footnote) }
        }
        steps(sheet, table)
    }

    private func row(_ column: ImportKind.Column, _ at: Int, _ table: SetupTable) -> some View {
        SetupMatchRow(column: column, headers: table.headers.filter { header in !(match?.refused.contains { $0.header == header } ?? false) },
                      example: sheets[at].rows(SetupTable(headers: table.headers, rows: Array(table.rows.prefix(1)))).rows.first?[column.name],
                      match: Binding(get: { sheets.indices.contains(at) ? sheets[at].map[column.name] : nil },
                                     set: { new in
                                         guard sheets.indices.contains(at) else { return }
                                         sheets[at].map[column.name] = new
                                         clearResult()
                                     }))
    }

    @ViewBuilder private func steps(_ sheet: SetupSheet, _ table: SetupTable) -> some View {
        Section {
            if !sheet.missing.isEmpty {
                Label("Still needs: \(sheet.missing.map(\.plain).joined(separator: ", "))", systemImage: "circle.dotted")
            }
            if practice {
                Text("\(sheet.rows(table).rows.count) rows would be loaded. In your own district, the next step checks each one.")
                Button("Load our made-up rows") { Task { await sample(sheet) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(working)
            } else if table.rows.count > LargeFile.above {
                Text("This is a large file. It is sent in parts and loaded for you, so you can leave this screen. Good rows are kept, and the rows with a problem are listed to fix and send again.")
                    .font(.footnote)
                Button("Load it now") { Task { await send(sheet, table, tonight: false) } }
                    .buttonStyle(.borderedProminent)
                    .disabled(working || !sheet.missing.isEmpty)
                Button("Load it tonight") { Task { await send(sheet, table, tonight: true) } }
                    .buttonStyle(.bordered)
                    .disabled(working || !sheet.missing.isEmpty)
            } else {
                HStack {
                    Button("Check") { Task { await run(sheet, table, commit: false) } }
                        .buttonStyle(.bordered)
                        .disabled(working || !sheet.missing.isEmpty)
                    Button("Load") { Task { await run(sheet, table, commit: true) } }
                        .buttonStyle(.borderedProminent)
                        .disabled(working || !(result?.mayLoad ?? false))
                }
            }
        } footer: {
            if !practice, table.rows.count <= LargeFile.above {
                Text("Check reads every row through the same rules as the screens and saves nothing. Load saves them only when every row passes.")
            }
        }
    }

    // MARK: The steps

    private func clearResult() {
        result = nil
        note = nil
        sending = nil
        loads = 0
    }

    private func read(_ picked: Result<URL, Error>) async {
        clearResult()
        tables = []
        asked = nil
        match = nil
        sheets = []
        switch picked {
        case let .failure(error): problem = error.localizedDescription
        case let .success(url):
            working = true
            let found = await SetupFileReader.tables(url)
            working = false
            problem = found.problem
            fileName = url.lastPathComponent
            guard let largest = SetupFiles.largest(found.tables) else { return }
            let first = found.tables.firstIndex(of: largest) ?? 0
            tables = found.tables
            // Another tab asks by itself when it is picked; the same one has to be asked here
            if tab == first { await ask() } else { tab = first }
        }
    }

    private func ask() async {
        clearResult()
        guard let table else { return }
        working = true
        defer { working = false }
        if known == nil {
            let (names, why) = await SetupServer.ask(.known_headers, .object([:]))
            problem = why
            known = names.flatMap(KnownHeaders.init(json:))
        }
        guard let known else { return }
        let asking = SetupAsk(table, known: known)
        let (reply, why) = await SetupServer.ask(.match_file, SetupFiles.matchArgs(asking, kind: kind, app: app))
        problem = why
        guard why == nil, let reply else { return }
        asked = asking
        let found = asking.read(reply)
        match = found
        sheets = found.sheets
        chosen = found.sheets.first?.id ?? ""
    }

    private func run(_ sheet: SetupSheet, _ table: SetupTable, commit: Bool) async {
        working = true
        defer { working = false }
        let built = sheet.rows(table)
        let (reply, why) = await SetupServer.ask(.setup_import, sheet.kind.loadArgs(rows: built.rows, commit: commit, filename: fileName), patiently: true)
        guard let reply else {
            problem = why
            return
        }
        problem = nil
        lines = built.lines
        let said = ImportResult(json: reply)
        result = said
        guard said.committed else { return }
        loads += 1
        // Next month's export from the same program needs no matching
        if let asked { _ = await SetupServer.ask(.save_match, sheet.saveArgs(asked)) }
        await changed()
    }

    private func sample(_ sheet: SetupSheet) async {
        working = true
        defer { working = false }
        let (reply, why) = await SetupServer.ask(.load_sample, .object(["p_kind": .string(sheet.id)]), patiently: true)
        problem = why
        if why == nil, let rows = reply?["rows"]?.number {
            note = String(localized: "\(Int(rows)) made-up rows are loaded.")
            loads += 1
        }
        await changed()
    }

    private func send(_ sheet: SetupSheet, _ table: SetupTable, tonight: Bool) async {
        working = true
        defer { working = false }
        let rows = sheet.rows(table).rows
        let started = await SetupServer.ask(.start_load, LargeFile.startArgs(kind: sheet.id, rows: rows.count, filename: fileName, tonight: tonight))
        guard let id = started.reply?["id"]?.string else {
            problem = started.problem ?? started.reply?["reason"]?.string ?? String(localized: "The file could not be sent.")
            return
        }
        let parts = LargeFile.parts(id: id, rows: rows)
        for (n, part) in parts.enumerated() {
            sending = String(localized: "Sending part \(n + 1) of \(parts.count). Keep this screen open until it says sent.")
            let sent = await SetupServer.ask(.add_load_rows, part, patiently: true)
            if let why = sent.problem ?? sent.reply?["reason"]?.string {
                problem = why
                sending = nil
                return
            }
        }
        problem = nil
        sending = tonight ? String(localized: "Sent. It loads tonight, and you are told when it is done.")
            : String(localized: "Sent. Loading starts within a minute, and you are told when it is done.")
        if let asked { _ = await SetupServer.ask(.save_match, sheet.saveArgs(asked)) }
        await changed()
    }
}

/// One of our columns, the column of the file it comes from, and what the file's first row says there.
private struct SetupMatchRow: View {
    let column: ImportKind.Column
    let headers: [String]
    let example: String?
    @Binding var match: SetupColumnMatch?

    private var from: String {
        guard let match else { return String(localized: "Nothing") }
        switch match.how {
        case .same: return String(localized: "The same on every row")
        case .join: return match.from.joined(separator: " + ")
        case .first: return String(localized: "First name in \(match.from.first ?? "")")
        case .last: return String(localized: "Last name in \(match.from.first ?? "")")
        case nil: return match.from.first ?? String(localized: "Nothing")
        }
    }
    private var unsure: Bool { match.map { !$0.sure } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: column.plain).fontWeight(.semibold)
                if column.required { Text("Needed").font(.caption.weight(.semibold)).foregroundStyle(match == nil ? Color.orange : Color.secondary) }
            }
            Menu {
                Button("Nothing") { match = nil }
                Button("The same on every row") { match = SetupColumnMatch(from: [], how: .same, value: match?.value ?? "") }
                if column.name == "first_name" || column.name == "last_name" {
                    Menu(column.name == "first_name" ? "The first name in" : "The last name in") {
                        ForEach(headers, id: \.self) { header in
                            Button { match = SetupColumnMatch(from: [header], how: column.name == "first_name" ? .first : .last) } label: { Text(verbatim: header) }
                        }
                    }
                }
                if let first = match?.from.first, match?.how == nil || match?.how == .join {
                    Menu("Put another column after it") {
                        ForEach(headers.filter { !(match?.from.contains($0) ?? false) }, id: \.self) { header in
                            Button { match = SetupColumnMatch(from: [first, header], how: .join) } label: { Text(verbatim: header) }
                        }
                    }
                }
                Section("Columns in your file") {
                    ForEach(headers, id: \.self) { header in
                        Button { match = SetupColumnMatch(from: [header]) } label: { Text(verbatim: header) }
                    }
                }
            } label: {
                HStack {
                    Text(verbatim: from).multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").font(.footnote).accessibilityHidden(true)
                }
            }
            .accessibilityLabel(Text("\(column.plain) comes from \(from)"))
            .accessibilityHint(Text("Change where it comes from"))
            if match?.how == .same {
                TextField(column.example.isEmpty ? String(localized: "What every row should say") : column.example,
                          text: Binding(get: { match?.value ?? "" }, set: { match = SetupColumnMatch(from: [], how: .same, value: $0) }))
                    .textFieldStyle(.roundedBorder)
            } else if let example {
                Text("In the first row: \(example)").font(.footnote).foregroundStyle(.secondary)
            }
            if unsure {
                HStack {
                    Label("Check this one", systemImage: "questionmark.circle.fill").font(.footnote.weight(.semibold)).foregroundStyle(.orange)
                    Button("It is right") { match?.sure = true }.buttonStyle(.bordered).font(.footnote)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// What the check or the load said, with the line of the person's own file.
private struct SetupResultSection: View {
    let result: ImportResult
    let lines: [Int]

    var body: some View {
        Section("Result") {
            if let refusal = result.refusal {
                Label(refusal, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            } else if result.committed {
                Label("\(result.rows - result.errors) rows are loaded.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else if result.errors == 0 {
                Label("Every row passes. Choose Load to save them.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Text("\(result.errors) of \(result.rows) rows have a problem. Fix them in your file, choose it again, and check.").fontWeight(.semibold)
            }
            ForEach(result.problems.prefix(200)) { row in
                VStack(alignment: .leading, spacing: 2) {
                    Text("Line \(lines.indices.contains(row.row - 1) ? lines[row.row - 1] : row.row) of your file").fontWeight(.semibold)
                    Text(verbatim: row.message).font(.footnote)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: Taking a load back

struct RecentLoadsView: View {
    let kinds: [String]?
    let changed: () async -> Void

    @State private var loads: [RecentLoad]?
    @State private var asking: RecentLoad?
    @State private var changes = 0
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                SetupNote(problem: problem, done: note)
                if let loads {
                    Section {
                        if loads.isEmpty { Text("No file has been loaded here yet.").foregroundStyle(.secondary) }
                        ForEach(loads) { load in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(verbatim: load.title).fontWeight(.semibold)
                                Text("\(load.rows) rows from \(load.file.isEmpty ? String(localized: "a file") : load.file)").font(.footnote)
                                Text(verbatim: [load.by, SetupWords.day(load.at)].filter { !$0.isEmpty }.joined(separator: ", "))
                                    .font(.footnote).foregroundStyle(.secondary)
                                if load.takenBack {
                                    Label("Taken back", systemImage: "arrow.uturn.backward").font(.footnote)
                                } else if let why = load.whyNot {
                                    Text(verbatim: why).font(.footnote).foregroundStyle(.secondary)
                                } else {
                                    Button("Take this load back") { Task { await check(load) } }
                                        .buttonStyle(.bordered)
                                        .disabled(working)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    } footer: {
                        Text("Taking a load back removes what it added and puts back what it changed. It is refused when something was built on it since.")
                    }
                } else if problem == nil {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("Files loaded lately")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Take this load back?", isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
                            titleVisibility: .visible, presenting: asking) { load in
            Button("Take it back", role: .destructive) { Task { await takeBack(load) } }
            Button("Cancel", role: .cancel) {}
        } message: { load in
            Text("\(load.title): \(changes) changes are undone.")
        }
    }

    private func load() async {
        let (reply, why) = await SetupServer.ask(.recent_loads, RecentLoad.args(kinds: kinds))
        if let reply { loads = RecentLoad.list(reply) }
        if let why { problem = why }
    }

    private func check(_ load: RecentLoad) async {
        working = true
        defer { working = false }
        note = nil
        let (reply, why) = await SetupServer.ask(.undo_load, load.undoArgs(go: false), patiently: true)
        problem = why
        guard why == nil else { return }
        changes = Int(reply?["changes"]?.number ?? 0)
        asking = load
    }

    private func takeBack(_ load: RecentLoad) async {
        working = true
        defer { working = false }
        problem = await SetupServer.ask(.undo_load, load.undoArgs(go: true), patiently: true).problem
        if problem == nil { note = String(localized: "The load is taken back.") }
        await self.load()
        await changed()
    }
}
