import CryptoKit
import K12StackCore
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

// The Board and Governance Stack's and the Communications Stack's screens on the phone (0301). One native screen draws
// each of the twenty-one from the server's answer (governance_app_screen, communications_app_screen), which applies
// the website's menu rule and reads through the website's own functions. Every button is the website's own step: the
// phone asks the website's form, then sends the website's function, which checks again who may.
//
// A step that publishes, sends or reaches people says what it does before it runs. A message or an alert names its
// audience and counts the people first (preview_audience), then asks once more. A document attached to an agenda item
// is sent with the phone's own document upload; a caption file is read on the phone into captions; a closed-session
// record's fingerprint is worked out on the phone, and the file goes nowhere. Every screen is hidden from screenshots
// of the app switcher, and nothing here goes to Siri, Spotlight, a widget or a notification. A recording opens where
// the district keeps it, as on the website.
//
// The same view draws the Board's papers, grievances, records and legal holds (0362 to 0364), and a district's public
// Board pages (stack "portal"), from public_board_screen. A paper is read with the person's own sign-in, checked
// against its fingerprint, opened in the phone's preview and deleted from the phone when it is closed.

// MARK: - Shared pieces

private func gcTone(_ tone: GovernanceScreens.Tone) -> Color {
    switch tone {
    case .ok: return Color.green
    case .warn: return Color.orange
    case .bad: return Color.red
    case .none: return Color.secondary
    }
}

/// Today, as the server writes a day.
private func gcToday() -> String { SafetyScreens.day(Date()) }

/// A record's row: its title, value, state and detail.
private struct GCRowView: View {
    let row: GovernanceScreens.Row

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.title).fontWeight(.semibold)
                Spacer(minLength: 8)
                if let value = row.value { Text(value).monospacedDigit() }
            }
            if let detail = row.detail {
                Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(4)
            }
            if let status = row.status {
                Text(status).font(.footnote).foregroundStyle(gcTone(row.tone))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct GCTileView: View {
    let tile: GovernanceScreens.Tile

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(tile.label) {
                Text(tile.value).fontWeight(.semibold).monospacedDigit()
                    .foregroundStyle(tile.tone == .none ? Color.primary : gcTone(tile.tone))
            }
            if let detail = tile.detail {
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A paper in the phone's preview. The copy on the phone lasts only while it is open.
private struct GCPaperPreview: ViewModifier {
    @Binding var paper: URL?
    var closed: () -> Void = {}

    func body(content: Content) -> some View {
        content
            .quickLookPreview($paper)
            .onChange(of: paper) { old, new in
                if new == nil, let old {
                    try? FileManager.default.removeItem(at: old.deletingLastPathComponent())
                    closed()
                }
            }
    }
}

/// Fetches the paper a reply names, as the person, and keeps a protected copy to preview. A paper the server wrote as a
/// list of blocks (0570, a contract or a service record) is made into a PDF here, and the preview prints or shares it.
@MainActor private func gcPaper(_ reply: JSONValue, for action: GovernanceScreens.Action) async throws -> URL {
    if action.kind == .print {
        let written = Paper(json: reply)
        let place = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let made = place.appendingPathComponent(written.fileName).appendingPathExtension("pdf")
        // Class badges have a square code each, so the phone draws them itself (0692)
        let drawn = written.badges.isEmpty ? PaperPDF.data(written.html()) : BadgePDF.data(written)
        try drawn.write(to: made, options: [.atomic, .completeFileProtection])
        return made
    }
    if action.kind == .savefile {
        guard let written = GovernanceScreens.Action.written(reply) else { throw GovernanceScreens.Problem("K12 Stack did not send the file.") }
        let place = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let made = place.appendingPathComponent(written.name)
        try Data(written.words.utf8).write(to: made, options: [.atomic, .completeFileProtection])
        return made
    }
    guard let file = StoredFile(reply), let ext = file.ext else {
        throw GovernanceScreens.Problem("K12 Stack did not say where that paper is.")
    }
    let data: Data
    do {
        data = try await Backend.shared.readStored(file)
    } catch ServerError.unreadable {
        throw GovernanceScreens.Problem("The stored file does not match its fingerprint, so it was not opened. Tell the office that keeps it.")
    }
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let name = GovernanceScreens.plain(file.title).filter { $0.isLetter || $0.isNumber || $0 == " " }.prefix(60)
    let url = folder.appendingPathComponent(name.isEmpty ? "Paper" : String(name)).appendingPathExtension(ext)
    try data.write(to: url, options: [.atomic, .completeFileProtection])
    return url
}

/// Where a tile or a row leads: another screen of the same stack, or one of its records.
private struct GCOpenLink<Content: View>: View {
    let stack: String
    var district: String? = nil
    var student: String? = nil
    let open: GovernanceScreens.Open
    let current: String
    @ViewBuilder let label: () -> Content

    var body: some View {
        let target = open.screen ?? current
        if stack == "student", target == "Work", let work = open.ref {
            // A student's own work is done here: writing, a photo, a file, or a quiz (0400, 0402).
            NavigationLink { StudentWorkView(id: work) } label: { label() }
        } else if stack == "family", target == "Marked work", let work = open.ref, let student {
            // The pages with the teacher's drawing on them, which a described screen can't show (0593).
            NavigationLink { FamilyMarkedWorkView(student: student, assignment: work) } label: { label() }
        } else if stack == "work_orders", target == "Work orders", let order = open.ref {
            // A job, from an asset's page or the calendar (0822).
            NavigationLink(value: Route.workOrder(order)) { label() }
        } else if stack == "learning", target == "Quizzes", let quiz = open.ref {
            // One quiz, from District tests (0680) or Falling behind (0684): a class's results, or the questions the office writes.
            NavigationLink {
                if quiz.hasSuffix("|edit") { QZOpenEditorView(id: String(quiz.dropLast(5))) } else { QZResultsView(id: quiz, title: "Quiz") }
            } label: { label() }
        } else if stack == "learning", target == "Course pages", let page = open.ref {
            // A master course's page, or the page of a class that follows one (0681).
            NavigationLink { LearningCoursePagesView(start: page) } label: { label() }
        } else if stack == "learning", target == "Grade work", let ref = open.ref, ref.contains("/"), let work = ref.split(separator: "/").first, let who = ref.split(separator: "/").last {
            // A student's work opens on the grading desk (0684): "work/student".
            NavigationLink { CLStudentWorkView(assignment: String(work), start: String(who)) } label: { label() }
        } else if target == "Sign", let envelope = open.ref {
            // A document to sign, from My papers (0870): the phone's own signing.
            NavigationLink { SignatureEnvelopeLink(id: envelope) } label: { label() }
        } else if GovernanceScreens.draws(stack, target) {
            NavigationLink {
                GovernanceScreenView(stack: stack, screen: target, title: schoolWords(target), ref: open.ref, district: district, student: student)
            } label: {
                label()
            }
        } else {
            NavigationLink(value: Route.screen(AppArea.Screen(stack: stack, screen: target, title: target, symbol: "square.grid.2x2"))) {
                label()
            }
        }
    }
}

/// A step's button. A step with nothing to ask runs when it is pressed; any other opens its form.
private struct GCActionButton: View {
    let action: GovernanceScreens.Action
    let ask: (GovernanceScreens.Action) -> Void
    let run: (GovernanceScreens.Action) -> Void

    var body: some View {
        Button(role: action.destructive ? ButtonRole.destructive : nil) {
            if action.runsAtOnce { run(action) } else { ask(action) }
        } label: {
            Label(action.label, systemImage: icon)
                .fontWeight(action.primary ? .semibold : .regular)
        }
    }

    private var icon: String {
        switch action.kind {
        case .attach: return "paperclip"
        case .captions: return "captions.bubble"
        case .textfile: return "doc.badge.arrow.up"
        case .reveal: return "lock.open"
        case .paper: return "doc.richtext"
        case .print: return "printer"
        case .savefile: return "square.and.arrow.down"
        case .upload: return "paperclip"
        case .erase: return "trash"
        case .classHere: return "ipad"
        case .launch: return "arrow.up.forward.app"
        case .form: return action.check != nil ? "paperplane" : (action.destructive ? "xmark.circle" : "square.and.pencil")
        }
    }
}

// MARK: - A screen

/// One of the website's Board and Governance or Communications screens, natively, with the website's own steps.
struct GovernanceScreenView: View {
    let stack: String
    let screen: String
    let title: String
    var ref: String?
    /// For a district's public Board pages (stack "portal"), the district's name in a web address.
    var district: String?
    /// For a parent's screens (stack "family", 0553), the child they are about.
    var student: String?

    @State private var paper: URL?
    /// An outside tool or a live class that a step's answer named (0694, 0695).
    @State private var place: Outside.Place?
    @Environment(AppModel.self) private var model
    @State private var answer: GovernanceScreens.Screen?
    @State private var problem: String?
    @State private var note: String?
    @State private var acting: GovernanceScreens.Action?
    @State private var running = false
    @State private var chosen: String?
    @State private var started = false
    @State private var query = ""
    /// The PDFs this screen has already opened to look at.
    @State private var looked: Set<String> = []
    /// What was showing before another record was chosen, to go back to when that one can't be read.
    @State private var before: (ref: String?, answer: GovernanceScreens.Screen)?

    var body: some View {
        List {
            GlassRows {
                if let note {
                    Section { Label(schoolWords(note), systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
                if let problem {
                    Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let answer, answer.allowed {
                    content(answer)
                } else if let answer {
                    Section {
                        Text(schoolWords(answer.reason ?? "This screen is not open to you.")).foregroundStyle(.secondary)
                    }
                } else if problem == nil {
                    Section { ProgressView("Loading \(schoolWords(title))") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(answer?.title.map(GovernanceScreens.plain) ?? schoolWords(title))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if !started {
                chosen = ref
                started = true
            }
            await load()
        }
        .refreshable { await load() }
        .modifier(GCPaperPreview(paper: $paper))
        .modifier(OutsideOpening(place: $place))
        .sheet(item: $acting) { picked in
            NavigationStack {
                GovernanceActionForm(action: picked) { words in
                    note = schoolWords(words)
                    acting = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ answer: GovernanceScreens.Screen) -> some View {
        if answer.intro != nil || answer.note != nil {
            Section {
                if let intro = answer.intro {
                    Text(GovernanceScreens.plain(intro)).font(.footnote).foregroundStyle(.secondary)
                }
                if let note = answer.note {
                    Label(note, systemImage: answer.isPrivate ? "lock.shield" : "info.circle").font(.footnote)
                }
            }
        }
        if let why = answer.signIn {
            EmailCodeSection(why: why) {
                // A trustee's first sign-in joins the account to the address Board Services has on file.
                if screen == "Trustee", let district {
                    _ = try? await Backend.shared.call(.link_trustee_account, .object(["p_district": .string(district)]))
                }
                await load()
            }
        }
        if let search = answer.search {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(search.prompt, text: $query)
                        .submitLabel(.search)
                        .onSubmit { Task { await load() } }
                    if !query.isEmpty {
                        Button {
                            query = ""
                            Task { await load() }
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Clear the search")
                    }
                }
            }
        }
        if let pick = answer.pick, !pick.options.isEmpty {
            Section {
                Picker(pick.label, selection: Binding(get: { chosen ?? answer.ref ?? "" }, set: { picked in
                    // The record that was showing goes at once, with its steps, so nothing is filed under the wrong one
                    before = (chosen, answer)
                    self.answer = nil
                    problem = nil
                    chosen = picked.isEmpty ? nil : picked
                    Task { await load() }
                })) {
                    if let none = pick.none { Text(none).tag("") }
                    ForEach(pick.options) { option in
                        Text(GovernanceScreens.plain(option.label)).tag(option.value)
                    }
                }
            }
        }
        if let drawing = answer.drawing {
            Section {
                NavigationLink {
                    DrawingView(drawing: drawing) { words in
                        note = words
                        Task { await load() }
                    }
                } label: {
                    Label("Open the drawing", systemImage: "ruler").fontWeight(.semibold)
                }
            }
        }
        if !answer.tiles.isEmpty {
            Section {
                ForEach(answer.tiles) { tile in
                    if let open = tile.open {
                        GCOpenLink(stack: stack, district: district, student: student, open: open, current: screen) { GCTileView(tile: tile) }
                    } else {
                        GCTileView(tile: tile)
                    }
                }
            }
        }
        if let map = answer.map {
            Section {
                NavigationLink {
                    ScreenMapView(map: map, title: GovernanceScreens.plain(answer.title ?? title)) { words in
                        note = words
                        Task { await load() }
                    }
                } label: {
                    Label("Open the map", systemImage: "map").fontWeight(.semibold)
                }
            }
        }
        if let chart = answer.chart {
            Section { ScreenChartView(chart: chart) }
        }
        if !answer.actions.isEmpty {
            Section {
                ForEach(answer.actions) { action in
                    GCActionButton(action: action, ask: { acting = $0.once() }, run: { picked in Task { await run(picked) } })
                        .disabled(running)
                }
            }
        }
        if answer.sections.isEmpty, let empty = answer.empty {
            Section { Text(empty).foregroundStyle(.secondary) }
        }
        ForEach(answer.sections) { section in
            Section {
                if let text = section.text {
                    Text(text).font(.footnote)
                }
                if section.rows.isEmpty, section.text == nil, let empty = section.empty {
                    Text(empty).foregroundStyle(.secondary)
                }
                ForEach(section.rows) { row in
                    if section.read {
                        reading(row)
                    } else if row.hasMore {
                        NavigationLink {
                            GovernanceRecordView(stack: stack, screen: screen, row: row, isPrivate: answer.isPrivate, district: district, student: student) { words in
                                note = words
                                Task { await load() }
                            }
                        } label: {
                            GCRowView(row: row)
                        }
                    } else if let open = row.open {
                        GCOpenLink(stack: stack, district: district, student: student, open: open, current: screen) { GCRowView(row: row) }
                    } else {
                        GCRowView(row: row)
                    }
                }
                if !answer.isPrivate {
                    ShareListButton(stack: stack, screen: screen, records: section.rows.map { row in
                        ListDownload.Record(title: row.title, detail: row.detail, value: row.value, status: row.status, facts: row.facts.map { [$0.label, $0.value] })
                    })
                }
                ForEach(section.actions) { action in
                    GCActionButton(action: action, ask: { acting = $0.once() }, run: { picked in Task { await run(picked) } })
                        .disabled(running)
                }
            } header: {
                Text(section.title)
            } footer: {
                if let footer = section.footer { Text(footer) }
            }
        }
    }

    /// A message, directions or a notice, whole, with its files and its steps beside it.
    private func reading(_ row: GovernanceScreens.Row) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GCRowView(row: row)
            if let words = row.body {
                Text(words).textSelection(.enabled)
                // Families and students can have it read to them, by a voice on this phone (0682).
                if FamilyApp.Kind(rawValue: stack) != nil { AloudButton(lines: words.components(separatedBy: "\n")) }
                if let other = row.translate { MessageTranslation(words: words, reading: other) }
            }
            CLFiles(files: row.files.compactMap(\.classFile))
            ForEach(row.actions) { action in
                GCActionButton(action: action, ask: { acting = $0.once() }, run: { picked in Task { await run(picked) } })
                    .buttonStyle(.borderless)
                    .disabled(running)
            }
        }
        .padding(.vertical, 4)
    }

    private func load() async {
        guard let reader = GovernanceScreens.reader(stack) else { return }
        let wanted = chosen
        let key = OfflineCopy.screenKey(stack, screen, wanted)
        do {
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            let reply: JSONValue
            if FamilyApp.Kind(rawValue: stack) != nil {
                reply = try await Backend.shared.call(reader, FamilyApp.args(stack: stack, student: student, screen: screen, ref: wanted, q: q))
            } else if let district {
                reply = try await Backend.shared.publicPage(reader, GovernanceScreens.portalArgs(district: district, screen: screen, ref: wanted, q: q))
            } else {
                reply = try await Backend.shared.call(reader, GovernanceScreens.args(screen: screen, ref: wanted, q: q.isEmpty ? nil : q, stack: stack))
            }
            // A slow answer for a record someone has moved on from is dropped
            guard wanted == chosen else { return }
            let read = GovernanceScreens.Screen(json: schoolScreen(reply, stack: stack))
            answer = read
            problem = nil
            if q.isEmpty { model.keepScreen(reply, for: key) }
            if await lookOver(reply) { return await load() }
            // The one asked for was put away: the server showed the first one, so its steps and the list agree
            if wanted != nil, GovernanceScreens.shared[stack] != nil, let ref = read.ref, ref != wanted { chosen = ref }
        } catch where Outbox.isOffline(error) && model.keptScreen(key) != nil {
            guard wanted == chosen else { return }
            if let (kept, at) = model.keptScreen(key) {
                answer = GovernanceScreens.Screen(json: schoolScreen(kept, stack: stack))
                problem = "You're offline. This is what K12 Stack sent at \(at.formatted(date: .abbreviated, time: .shortened))."
            }
        } catch {
            guard wanted == chosen else { return }
            problem = Assistant.message(error)
            if answer == nil, let before {
                chosen = before.ref
                answer = before.answer
                problem = "That one could not be opened, so this is still the one you had. \(Assistant.message(error))"
            }
        }
    }

    /// PDFs nobody has opened yet are opened here, a few at a time, to see whether they have words (0682). True when the
    /// list should be read again.
    private func lookOver(_ reply: JSONValue) async -> Bool {
        guard stack == "learning", screen == "Easy for everyone" else { return false }
        var any = false
        for file in EasyForEveryone.looks(reply).filter({ !looked.contains($0.id) }).prefix(8) {
            looked.insert(file.id)
            if await PdfLook.look(file) { any = true }
        }
        return any
    }

    /// A step with nothing to ask, such as Mark ready: run it, read the screen again, and say what happened after that,
    /// so the reason the server gave stays on the screen.
    private func run(_ action: GovernanceScreens.Action) async {
        running = true
        defer { running = false }
        var refused: String?
        do {
            let reply = try await Backend.shared.call(action.call, try GovernanceScreens.arguments(action, [:]))
            refused = GovernanceScreens.refusal(reply)
            if refused == nil, action.kind == .launch {
                // Nothing changes here: the address opens, or the reason it doesn't is said
                place = Outside.place(reply)
                note = nil
                problem = place == nil ? Outside.unsafeWords : nil
                return
            }
            if refused == nil, action.givesPaper { paper = try await gcPaper(reply, for: action) }
            note = refused == nil ? schoolWords(GovernanceScreens.doneWords(action, reply: reply)) : nil
        } catch let said as GovernanceScreens.Problem {
            refused = said.words
        } catch {
            refused = Assistant.message(error)
        }
        await load()
        if let refused { problem = refused }
    }
}

// MARK: - A record

/// One record of a screen: its facts, its own lines, its full text, and the website's steps for it.
struct GovernanceRecordView: View {
    let stack: String
    let screen: String
    let row: GovernanceScreens.Row
    var isPrivate = false
    var district: String? = nil
    var student: String? = nil
    let changed: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var acting: GovernanceScreens.Action?
    @State private var running = false
    @State private var problem: String?
    @State private var paper: URL?
    @State private var place: Outside.Place?

    var body: some View {
        List {
            GlassRows {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).font(.headline)
                        if let detail = row.detail {
                            Text(detail).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let status = row.status {
                            Text(status).font(.footnote).foregroundStyle(gcTone(row.tone))
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let value = row.value {
                        LabeledContent("Amount", value: value)
                    }
                    if let link = row.link {
                        Link(destination: link) {
                            Label(row.linkLabel, systemImage: "arrow.up.right.square")
                        }
                    }
                    if let open = row.open {
                        GCOpenLink(stack: stack, district: district, student: student, open: open, current: screen) {
                            Label("Open \(schoolWords(open.screen ?? screen))", systemImage: "arrow.right.circle")
                        }
                    }
                }
                if let problem {
                    Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if !row.actions.isEmpty {
                    Section {
                        ForEach(row.actions) { action in
                            GCActionButton(action: action, ask: { acting = $0.once() }, run: { picked in Task { await run(picked) } })
                                .disabled(running)
                        }
                    }
                }
                if !row.facts.isEmpty {
                    Section {
                        ForEach(row.facts) { fact in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(fact.label).font(.footnote).foregroundStyle(.secondary)
                                Text(fact.value)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Details")
                    }
                }
                if !row.lines.isEmpty {
                    Section {
                        ForEach(row.lines) { line in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(line.title)
                                    Spacer(minLength: 8)
                                    if let value = line.value { Text(value).monospacedDigit() }
                                }
                                if let detail = line.detail {
                                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                if let text = row.body {
                    Section {
                        Text(text).font(.callout).textSelection(.enabled)
                        if FamilyApp.Kind(rawValue: stack) != nil { AloudButton(lines: text.components(separatedBy: "\n")) }
                    }
                }
                if !row.files.isEmpty {
                    RecordFilesSection(files: row.files, header: "Photos and files")
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(row.title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(GCPaperPreview(paper: $paper))
        .modifier(OutsideOpening(place: $place))
        .sheet(item: $acting) { picked in
            NavigationStack {
                GovernanceActionForm(action: picked) { words in
                    acting = nil
                    changed(words)
                    dismiss()
                }
            }
        }
    }

    private func run(_ action: GovernanceScreens.Action) async {
        running = true
        defer { running = false }
        do {
            let reply = try await Backend.shared.call(action.call, try GovernanceScreens.arguments(action, [:]))
            if let refused = GovernanceScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            if action.kind == .launch {
                place = Outside.place(reply)
                if place == nil { problem = Outside.unsafeWords }
                return
            }
            if action.givesPaper {
                paper = try await gcPaper(reply, for: action)
                return
            }
            changed(GovernanceScreens.doneWords(action, reply: reply))
            dismiss()
        } catch let said as GovernanceScreens.Problem {
            problem = said.words
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - A step's form

/// A text file chosen on the phone, such as a project schedule.
private struct TextFile {
    let name: String
    let words: String
}

/// The website's dialog as a phone form. Nothing runs until the last button. A step that publishes, sends or reaches
/// people says what it does first; a message or an alert names its audience and counts the people before that.
struct GovernanceActionForm: View {
    let action: GovernanceScreens.Action
    let finished: (String) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var started = false
    @State private var problem: String?
    @State private var working = false
    @State private var confirming = false
    @State private var confirmWords = ""
    @State private var document: PickedDocument?
    @State private var captions: Captions.Parsed?
    @State private var captionName = ""
    @State private var pickingText = false
    @State private var textFile: TextFile?
    @State private var pickingCaptions = false
    @State private var revealed: JSONValue?
    @State private var revealedWords = ""
    @State private var paper: URL?
    /// What was last sent, so a step kept for a signal is the very one the server may already have done.
    @State private var tried: JSONValue?

    var body: some View {
        Form {
            if let revealed {
                GCRevealSection(action: action, reply: revealed, words: revealedWords)
                Section {
                    Button("Done") { finished(revealedWords) }
                }
            } else {
                formBody
            }
        }
        .privacySensitive()
        .navigationTitle(action.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(revealed == nil ? "Cancel" : "Close") {
                    if revealed != nil { finished(revealedWords) } else { dismiss() }
                }
            }
        }
        .onAppear {
            if !started {
                values = GovernanceScreens.values(action.fields, today: gcToday())
                started = true
            }
        }
        .confirmationDialog(action.title, isPresented: $confirming, titleVisibility: .visible) {
            Button(action.submit, role: action.destructive ? ButtonRole.destructive : nil) { Task { await send() } }
            Button("Not now", role: .cancel) {}
        } message: {
            Text(confirmWords)
        }
        .modifier(GCPaperPreview(paper: $paper) { finished(revealedWords) })
        .fileImporter(isPresented: $pickingCaptions, allowedContentTypes: Self.captionTypes) { picked in
            readCaptions(picked)
        }
    }

    static let captionTypes: [UTType] = [.plainText, .text] + ["vtt", "srt"].compactMap { UTType(filenameExtension: $0) }

    @ViewBuilder private var formBody: some View {
        if let intro = action.intro {
            Section {
                Text(GovernanceScreens.plain(intro))
                    .font(action.readsFirst ? .body : .footnote)
                    .foregroundStyle(action.readsFirst ? Color.primary : Color.secondary)
            }
        }
        if let link = action.link {
            Section {
                Link(destination: link) { Label(action.linkLabel ?? "Open the source", systemImage: "arrow.up.right.square") }
            }
        }
        if action.kind == .attach {
            DocumentPickerSection(title: "The document", document: $document) { _ in }
        }
        if action.kind == .upload {
            DocumentPickerSection(title: "The file", document: $document, office: true) { _ in }
        }
        if action.kind == .textfile {
            Section {
                if model.me?.visitor == true {
                    NoFilesOfYourOwn()
                } else {
                    Button {
                        pickingText = true
                    } label: {
                        Label(textFile?.name ?? "Choose the \(action.fileLabel.lowercased())", systemImage: "doc.badge.arrow.up")
                    }
                }
            } footer: {
                Text("The file is read on the phone, and its words are sent to K12 Stack.")
            }
            .fileImporter(isPresented: $pickingText, allowedContentTypes: [.item]) { readText($0) }
        }
        if action.kind == .captions {
            Section {
                if model.me?.visitor == true {
                    NoFilesOfYourOwn()
                } else {
                    Button {
                        pickingCaptions = true
                    } label: {
                        Label(captions == nil ? "Choose the caption file" : "Choose another file", systemImage: "doc.text")
                    }
                }
                if let captions {
                    if captions.cues.isEmpty {
                        Text("That file has no timed captions. WebVTT, SubRip and a list of timestamps and lines are read.")
                            .foregroundStyle(Color.red)
                    } else if let first = captions.cues.first, let last = captions.cues.last {
                        Text("\(captionName): \(captions.format ?? "Captions"), \(captions.cues.count) captions, from \(GovernanceScreens.clock(first.start)) to \(GovernanceScreens.clock(last.end))\(captions.skipped > 0 ? ". \(captions.skipped) blocks that were not captions were skipped" : "").")
                            .font(.footnote)
                    }
                }
            } footer: {
                Text("The file is read on the phone; only the captions are sent.")
            }
        }
        if !action.fields.isEmpty {
            Section {
                ForEach(action.fields.filter { $0.asked(values) }) { field in
                    GCFieldRow(field: field, value: binding(field.name))
                }
            }
        }
        if let problem {
            Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        }
        Section {
            Button(role: action.destructive ? ButtonRole.destructive : nil) {
                Task { await press() }
            } label: {
                if working { ProgressView() } else { Text(action.submit).fontWeight(.semibold) }
            }
            .disabled(working || !ready)
        } footer: {
            if let disabled = action.disabled {
                Text(disabled)
            } else {
                let missing = GovernanceScreens.missing(action.fields, values)
                if !missing.isEmpty {
                    Text("Still needed: \(missing.joined(separator: ", ")).")
                } else if action.kind == .attach && document == nil {
                    Text("Still needed: the document.")
                } else if action.kind == .upload && document == nil {
                    Text("Still needed: the file.")
                } else if action.kind == .captions && (captions?.cues.isEmpty ?? true) {
                    Text("Still needed: a caption file.")
                } else if action.kind == .textfile && textFile == nil {
                    Text("Still needed: the \(action.fileLabel.lowercased()).")
                }
            }
        }
    }

    private var ready: Bool {
        if action.disabled != nil { return false }
        if !GovernanceScreens.missing(action.fields, values).isEmpty { return false }
        if (action.kind == .attach || action.kind == .upload) && document == nil { return false }
        if action.kind == .captions && (captions?.cues.isEmpty ?? true) { return false }
        if action.kind == .textfile && textFile == nil { return false }
        return true
    }

    private func binding(_ name: String) -> Binding<String> {
        Binding(get: { values[name] ?? "" }, set: { values[name] = $0 })
    }

    /// The last button: count the people first when the step reaches them, then ask once more, then send.
    private func press() async {
        problem = nil
        do {
            _ = try GovernanceScreens.arguments(action, values)
        } catch let said as GovernanceScreens.Problem {
            problem = said.words
            return
        } catch {
            problem = Assistant.message(error)
            return
        }
        var reply: JSONValue = .null
        if let check = action.check {
            working = true
            do {
                reply = try await Backend.shared.call(check.call, GovernanceScreens.checkArguments(check, values))
            } catch {
                reply = .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))])
            }
            working = false
            if let refused = GovernanceScreens.refusal(reply) {
                // The count could not be taken: say so plainly, and don't send without it.
                problem = "K12 Stack could not count the people in this audience: \(refused) Nothing was sent."
                return
            }
        }
        if let confirm = action.confirm {
            confirmWords = GovernanceScreens.fill(confirm, reply: reply, values: values, fields: action.fields)
            confirming = true
        } else {
            await send()
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        do {
            var args = try GovernanceScreens.arguments(action, values)
            if action.kind == .attach, let document {
                args = try await attach(document, to: args)
            }
            if action.kind == .upload, let document, let place = action.place {
                args = try await store(document, place, into: args)
            }
            if action.kind == .erase, let file = action.file, file.sampleName == nil {
                guard try await Backend.shared.removeStored(file) else {
                    throw GovernanceScreens.Problem("The stored file is still there, so nothing was recorded. Try again, or ask your technology office.")
                }
            }
            if action.kind == .captions, let captions {
                var object = args.object ?? [:]
                for (k, v) in Captions.args(captions) { object[k] = v }
                args = .object(object)
            }
            if action.kind == .textfile, let textFile {
                var object = args.object ?? [:]
                object[action.textArg] = .string(textFile.words)
                object[action.nameArg] = .string(textFile.name)
                args = .object(object)
            }
            tried = args
            let reply = try await Backend.shared.call(action.call, args)
            if let refused = GovernanceScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            if action.kind == .classHere {
                guard let word = PictureClass.word(reply["device"]?.string) else {
                    problem = "The class didn't open. Try again."
                    return
                }
                await model.openClassHere(word)
                return
            }
            let words = GovernanceScreens.doneWords(action, reply: reply)
            if action.kind == .reveal {
                revealedWords = words
                revealed = reply
            } else if action.givesPaper {
                revealedWords = words
                paper = try await gcPaper(reply, for: action)
            } else {
                finished(words)
            }
        } catch let said as GovernanceScreens.Problem {
            problem = said.words
        } catch UploadProblem.said(let words) {
            problem = words
        } catch where action.offline && action.kind == .form && Outbox.isOffline(error) {
            keepForLater()
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// No signal on the job site: the report or the item stays on the phone and goes out by itself.
    private func keepForLater() {
        guard let args = tried else { return }
        if let stopped = model.keepForLater(action.call, args) {
            problem = stopped
        } else {
            problem = nil
            finished(Outbox.savedWords)
        }
    }

    /// The website's attach: the document is stored (the phone's own document upload), filed as a document, and its
    /// id given to the step.
    private func attach(_ document: PickedDocument, to args: JSONValue) async throws -> JSONValue {
        let stored = try await model.storeDocument(document)
        let path = try await Backend.shared.call(.document_upload_path, stored.pathArgs)
        let filed = try await Backend.shared.call(.file_document, .object([
            "p_title": .string(document.name), "p_kind": .string(action.documentKind ?? "board_item"),
            "p_sha256": .string(stored.sha256), "p_storage_path": path.string.map { JSONValue.string($0) } ?? JSONValue.null, "p_links": .array([]),
        ]))
        if let refused = GovernanceScreens.refusal(filed) { throw GovernanceScreens.Problem(refused) }
        guard let id = filed["id"]?.string else { throw GovernanceScreens.Problem("K12 Stack did not file the document.") }
        var object = args.object ?? [:]
        object["p_document"] = .string(id)
        return .object(object)
    }

    /// A file for one of the Board's private places: the server names the place, the file goes there as the person, and
    /// the step is given its fingerprint and where it is.
    private func store(_ document: PickedDocument, _ place: GovernanceScreens.Action.Place, into args: JSONValue) async throws -> JSONValue {
        guard !document.isTooLarge else { throw GovernanceScreens.Problem("That file is too large to send. Send a smaller copy.") }
        if place.kind == "personnel", document.data.count > StoredFile.mostPersonnelBytes {
            throw GovernanceScreens.Problem("That file is over 10 MB. Save it smaller, or scan it in black and white.")
        }
        let (call, asks) = place.asks(sha256: document.sha256, ext: document.ext)
        let reply = try await Backend.shared.call(call, asks)
        if let refused = GovernanceScreens.refusal(reply) { throw GovernanceScreens.Problem(refused) }
        guard let file = StoredFile(reply), file.isStored else { throw GovernanceScreens.Problem("K12 Stack did not give a place for the file.") }
        try await Backend.shared.putStored(file, data: document.data)
        var object = args.object ?? [:]
        object["p_sha256"] = .string(document.sha256)
        object["p_path"] = .string(file.path)
        return .object(object)
    }

    private func readText(_ picked: Result<URL, Error>) {
        switch picked {
        case let .failure(error):
            problem = error.localizedDescription
        case let .success(url):
            let opened = url.startAccessingSecurityScopedResource()
            defer { if opened { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                problem = "That file could not be read."
                return
            }
            guard data.count <= 12_000_000 else {
                problem = "That file is larger than 12 MB. Ask for one project's schedule by itself."
                return
            }
            textFile = TextFile(name: url.lastPathComponent, words: String(decoding: data, as: UTF8.self))
            problem = nil
        }
    }

    private func readCaptions(_ picked: Result<URL, Error>) {
        switch picked {
        case let .failure(error):
            problem = error.localizedDescription
        case let .success(url):
            let opened = url.startAccessingSecurityScopedResource()
            defer { if opened { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                problem = "That file could not be read."
                return
            }
            captionName = url.lastPathComponent
            captions = Captions.parse(String(decoding: data, as: UTF8.self))
            problem = nil
        }
    }
}

/// What an opened record shows, such as a closed-session record: the facts from the reply, and a check of a file
/// against its fingerprint, worked out on the phone. The file goes nowhere.
private struct GCRevealSection: View {
    let action: GovernanceScreens.Action
    let reply: JSONValue
    let words: String

    @State private var checking = false
    @State private var checked: String?

    var body: some View {
        Section {
            Label(words, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
            ForEach(action.reveal, id: \.key) { fact in
                let value = GovernanceScreens.words(reply[fact.key])
                if !value.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fact.label).font(.footnote).foregroundStyle(.secondary)
                        Text(value).textSelection(.enabled)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if let sha = reply["sha256"]?.string {
            Section {
                Button("Check a file against the fingerprint") { checking = true }
                if let checked { Text(checked).font(.footnote) }
            } footer: {
                Text("The file is read on the phone and goes nowhere. This look was logged.")
            }
            .fileImporter(isPresented: $checking, allowedContentTypes: [.item]) { picked in
                guard case let .success(url) = picked else { return }
                let opened = url.startAccessingSecurityScopedResource()
                defer { if opened { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else { checked = "That file could not be read."; return }
                let hash = WorkOrderPhotos.hex(SHA256.hash(data: data))
                checked = hash == sha.lowercased() ? "Matches: this is the file that was filed." : "Does not match: this is not the file that was filed."
            }
        }
    }
}

/// One field of a form.
private struct GCFieldRow: View {
    let field: GovernanceScreens.Field
    @Binding var value: String
    @State private var hashing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            control
            if !field.help.isEmpty {
                Text(field.help).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var prompt: String { field.required ? field.label : schoolWords("\(field.label) (optional)") }
    private var noChoice: String { field.none ?? schoolWords(field.required ? "Choose" : "None") }

    @ViewBuilder private var control: some View {
        switch field.kind {
        case .text:
            TextField(prompt, text: $value)
        case .url:
            TextField(prompt, text: $value).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
        case .email:
            TextField(prompt, text: $value).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
        case .long:
            TextField(prompt, text: $value, axis: .vertical).lineLimit(3...12)
        case .number:
            TextField(prompt, text: $value).keyboardType(.decimalPad)
        case .yesno:
            Picker(field.label, selection: $value) {
                if !field.required { Text("Not answered").tag("") }
                Text("Yes").tag("Yes")
                Text("No").tag("No")
            }
        case .choice:
            Picker(field.label, selection: $value) {
                Text(noChoice).tag("")
                ForEach(field.options) { option in
                    Text(GovernanceScreens.plain(option.label)).tag(option.value)
                }
            }
        case .sha256:
            TextField(prompt, text: $value).textInputAutocapitalization(.never).autocorrectionDisabled().font(.footnote.monospaced())
            Button("Choose the file: its fingerprint is worked out on the phone") { hashing = true }
                .font(.footnote)
                .fileImporter(isPresented: $hashing, allowedContentTypes: [.item]) { picked in
                    guard case let .success(url) = picked else { return }
                    let opened = url.startAccessingSecurityScopedResource()
                    defer { if opened { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url) { value = WorkOrderPhotos.hex(SHA256.hash(data: data)) }
                }
        case .date:
            optionalPicker(.date)
        case .datetime:
            optionalPicker([.date, .hourAndMinute])
        case .time:
            optionalPicker(.hourAndMinute)
        }
    }

    @ViewBuilder private func optionalPicker(_ parts: DatePickerComponents) -> some View {
        if value.isEmpty && !field.required {
            Button("Add: \(field.label)") { value = written(Date(), parts) }
        } else {
            HStack {
                DatePicker(field.label, selection: dateBinding(parts), displayedComponents: parts)
                if !field.required {
                    Button {
                        value = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear \(field.label)")
                }
            }
        }
    }

    private func written(_ date: Date, _ parts: DatePickerComponents) -> String {
        if parts == .hourAndMinute { return SafetyScreens.time(date) }
        if parts == .date { return SafetyScreens.day(date) }
        return SafetyScreens.timestamp(date)
    }

    private func dateBinding(_ parts: DatePickerComponents) -> Binding<Date> {
        Binding(get: {
            if parts == .hourAndMinute { return SafetyScreens.date(time: value) ?? Date() }
            if parts == .date { return SafetyScreens.date(day: value) ?? Date() }
            return SafetyScreens.date(timestamp: value) ?? Date()
        }, set: { value = written($0, parts) })
    }
}
