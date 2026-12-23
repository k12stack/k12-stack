import K12StackCore
import SwiftUI

// The Planning and Funding screens and the Public Information screens on the phone (0300). One native screen draws
// each of the twenty from the server's answer (planning_app_screen and pir_app_screen), which reads the website's
// own function for the screen after the website's menu rule. Every step the website offers a person on these screens
// is offered here, with the same form, and runs the website's own function for it, which checks again who may.
//
// Nothing here sends money: planned funding is a plan, and a grant's amounts are the compliance record's, as entered.
// Requestors' names and contact details, committee members, and the records under review are on these screens, so
// every one is hidden from screenshots of the app switcher, and nothing goes to Siri, Spotlight, a widget or a
// notification. A connector's client secret is entered on the website by the System Architect; the phone never asks.

// MARK: - Shared pieces

private func ppTone(_ tone: PlanningPublicScreens.Tone) -> Color {
    switch tone {
    case .ok: return Color.green
    case .warn: return Color.orange
    case .bad: return Color.red
    case .none: return Color.secondary
    }
}

private func ppDueColor(_ status: DueStatus) -> Color {
    switch status {
    case .pastDue: return Color.red
    case .dueSoon: return Color.yellow
    case .onTrack: return Color.green
    }
}

/// A record's due day, in a word and a color (never the color alone).
private struct PPDue: View {
    let due: String?

    var body: some View {
        if let status = DueStatus.of(due: due, in: .current), let words = DueStatus.label(status, due: due) {
            Label(words, systemImage: status.symbol)
                .font(.footnote)
                .foregroundStyle(ppDueColor(status))
        }
    }
}

/// A record's row: its title, value, state, due day and badge.
private struct PPRowView: View {
    let row: PlanningPublicScreens.Row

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
                Text(status).font(.footnote).foregroundStyle(ppTone(row.tone))
            }
            PPDue(due: row.due)
            if let badge = row.badge {
                Text(badge).font(.caption).foregroundStyle(.orange)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A step's button: a sheet with its form, or a link to another screen.
private struct PPActionButton: View {
    let stack: String
    let action: PlanningPublicScreens.Action
    let onDone: (String, PlanningPublicScreens.Open?) -> Void
    @State private var showing = false

    var body: some View {
        Button(role: action.style == .destructive ? .destructive : nil) {
            showing = true
        } label: {
            Label(action.label, systemImage: action.style == .destructive ? "xmark.circle" : action.fileField != nil ? "tray.and.arrow.up" : "square.and.pencil")
        }
        .sheet(isPresented: $showing) {
            NavigationStack {
                PPActionSheet(stack: stack, action: action, onDone: onDone)
            }
        }
    }
}

/// A group of steps under one menu ("Record a step"), each opening its own form.
private struct PPActionMenu: View {
    let stack: String
    let group: String
    let actions: [PlanningPublicScreens.Action]
    let onDone: (String, PlanningPublicScreens.Open?) -> Void
    @State private var chosen: PlanningPublicScreens.Action?

    var body: some View {
        Menu {
            ForEach(actions) { action in
                Button(action.label) { chosen = action }
            }
        } label: {
            Label(group, systemImage: "ellipsis.circle")
        }
        .sheet(item: $chosen) { action in
            NavigationStack {
                PPActionSheet(stack: stack, action: action, onDone: onDone)
            }
        }
    }
}

/// The steps of a screen or a record: one button each, a menu for a group of them, and the screens they lead to.
private struct PPActions: View {
    let stack: String
    let actions: [PlanningPublicScreens.Action]
    let onDone: (String, PlanningPublicScreens.Open?) -> Void

    var body: some View {
        let groups = PlanningPublicScreens.grouped(actions)
        ForEach(Array(groups.enumerated()), id: \.offset) { _, entry in
            if let group = entry.group, entry.actions.count > 1 {
                PPActionMenu(stack: stack, group: group, actions: entry.actions, onDone: onDone)
            } else {
                ForEach(entry.actions) { action in
                    if action.paper != nil {
                        PaperButton(action: action)
                    } else {
                        PPActionButton(stack: stack, action: action, onDone: onDone)
                    }
                }
            }
        }
        ForEach(actions.filter(\.isLink)) { link in
            if let open = link.open {
                NavigationLink {
                    PPOpenView(stack: stack, open: open, title: link.label)
                } label: {
                    Label(link.label, systemImage: "arrow.right.circle")
                }
            }
        }
    }
}

// MARK: - A screen

/// One of the Planning and Funding or Public Information screens, natively: the screen itself, or one record on it
/// (a plan, a committee, a grant, a requirement, a request, a search asked of a department).
struct PPScreenView: View {
    let stack: String
    let screen: String
    var title: String
    var args: [String: JSONValue] = [:]

    @State private var answer: PlanningPublicScreens.Screen?
    @State private var problem: String?
    @State private var said: String?
    @State private var current: [String: JSONValue]?
    @State private var search = ""
    @State private var opened: PlanningPublicScreens.Open?

    var body: some View {
        List {
            GlassRows {
                if let answer, answer.allowed {
                    content(answer)
                } else if let answer {
                    Section {
                        Text(answer.reason ?? "This screen is not one your role opens.").foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading \(title)") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(answer?.title.map(PlanningPublicScreens.plain) ?? title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(PPSearch(search: answer?.search, text: $search, submit: { Task { await set(answer?.search?.key, search) } }))
        .navigationDestination(item: $opened) { open in
            PPOpenView(stack: stack, open: open)
        }
        .task { if answer == nil { await load() } }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ answer: PlanningPublicScreens.Screen) -> some View {
        if answer.intro != nil || said != nil {
            Section {
                if let said {
                    Label(said, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .symbolEffect(.bounce, value: said)
                }
                if let intro = answer.intro {
                    Text(PlanningPublicScreens.plain(intro)).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        if let choices = answer.choices, !choices.options.isEmpty {
            Section {
                Picker("Show", selection: Binding(get: { choices.value }, set: { value in Task { await set(choices.key, value) } })) {
                    ForEach(choices.options) { option in
                        Text(option.label).tag(option.value.string ?? "")
                    }
                }
                .pickerStyle(.menu)
            }
        }
        if !answer.actions.isEmpty {
            Section {
                PPActions(stack: stack, actions: answer.actions, onDone: done)
            }
        }
        if !answer.tiles.isEmpty {
            Section {
                ForEach(answer.tiles) { tile in
                    VStack(alignment: .leading, spacing: 2) {
                        LabeledContent(tile.label) {
                            Text(tile.value).monospacedDigit().foregroundStyle(tile.tone == .none ? Color.primary : ppTone(tile.tone))
                        }
                        if let detail = tile.detail {
                            Text(detail).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        ForEach(answer.sections) { section in
            Section {
                if section.rows.isEmpty {
                    Text(section.empty).foregroundStyle(.secondary)
                }
                ForEach(section.rows) { row in
                    if row.hasMore {
                        NavigationLink {
                            PPRecordView(stack: stack, row: row, onDone: done)
                        } label: {
                            PPRowView(row: row)
                        }
                    } else if let open = row.open {
                        NavigationLink {
                            PPOpenView(stack: stack, open: open, title: row.title)
                        } label: {
                            PPRowView(row: row)
                        }
                    } else {
                        PPRowView(row: row)
                    }
                }
                ShareListButton(stack: stack, screen: screen, records: section.rows.map { row in
                    ListDownload.Record(title: row.title, detail: row.detail, value: row.value, status: row.status, facts: row.facts.map { [$0.label, $0.value] })
                })
            } header: {
                Text(PlanningPublicScreens.plain(section.title))
            } footer: {
                if let footer = section.footer { Text(footer) }
            }
        }
        if let note = answer.note {
            Section {
                Label(note, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// A step was taken: say so, read the screen again, and open what it made.
    private func done(_ words: String, _ open: PlanningPublicScreens.Open?) {
        withAnimation { said = words }
        Task {
            await load()
            if let open { opened = open }
        }
    }

    /// A tab or a search changed what the list shows.
    private func set(_ key: String?, _ value: String) async {
        guard let key else { return }
        var next = current ?? args
        next[key] = value.isEmpty ? nil : .string(value)
        current = next
        await load()
    }

    private func load() async {
        guard let reader = PlanningPublicScreens.reader(stack) else {
            problem = String(localized: "This screen is not on the phone.")
            return
        }
        do {
            answer = PlanningPublicScreens.Screen(json: try await Backend.shared.call(reader, PlanningPublicScreens.readArgs(screen: screen, args: current ?? args)))
            if search.isEmpty, let value = answer?.search?.value { search = value }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The screen's search, when it has one.
private struct PPSearch: ViewModifier {
    let search: PlanningPublicScreens.Search?
    @Binding var text: String
    let submit: () -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if let search {
            content
                .searchable(text: $text, prompt: Text(search.prompt))
                .onSubmit(of: .search, submit)
        } else {
            content
        }
    }
}

// MARK: - A record

/// One record: its words, facts and lines, the screen it opens, and the steps the person may take on it.
struct PPRecordView: View {
    let stack: String
    let row: PlanningPublicScreens.Row
    let onDone: (String, PlanningPublicScreens.Open?) -> Void
    @Environment(\.dismiss) private var dismiss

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
                            Text(status).font(.footnote).foregroundStyle(ppTone(row.tone))
                        }
                        PPDue(due: row.due)
                        if let badge = row.badge {
                            Text(badge).font(.caption).foregroundStyle(.orange)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let value = row.value {
                        LabeledContent("Amount", value: value)
                    }
                }
                if let text = row.text {
                    Section {
                        Text(text).textSelection(.enabled)
                    }
                }
                if !row.actions.isEmpty || row.open != nil {
                    Section {
                        PPActions(stack: stack, actions: row.actions, onDone: { words, open in
                            onDone(words, open)
                            dismiss()
                        })
                        if let open = row.open {
                            NavigationLink {
                                PPOpenView(stack: stack, open: open)
                            } label: {
                                Label(open.label ?? String(localized: "Open"), systemImage: "arrow.right.circle")
                            }
                        }
                    }
                }
                if !row.files.isEmpty {
                    Section {
                        ForEach(row.files) { file in
                            NavigationLink {
                                ReleaseFileDestination(file: file, title: row.title)
                            } label: {
                                Label(file.label, systemImage: file.which == .mark ? "highlighter" : file.which == .add ? "doc.badge.plus" : "doc.richtext")
                            }
                        }
                    } header: {
                        Text("Files")
                    }
                }
                if !row.facts.isEmpty {
                    Section {
                        ForEach(row.facts) { fact in
                            LabeledContent(fact.label) {
                                Text(fact.value).multilineTextAlignment(.trailing)
                            }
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
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(row.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - A step

/// One step's form, as the website's: fill it in, confirm where the website asks, and the website's own function
/// takes the step.
struct PPActionSheet: View {
    let stack: String
    let action: PlanningPublicScreens.Action
    let onDone: (String, PlanningPublicScreens.Open?) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: JSONValue] = [:]
    @State private var document: PickedDocument?
    @State private var working = false
    @State private var problem: String?
    @State private var confirming = false

    var body: some View {
        Form {
            if let help = action.help {
                Section {
                    Text(help).font(.footnote).foregroundStyle(.secondary)
                }
            }
            ForEach(action.fields) { field in
                if field.kind == .file {
                    DocumentPickerSection(title: LocalizedStringKey(field.label), document: $document) { _ in }
                } else {
                    Section {
                        PPFieldView(field: field, value: binding(field))
                    } footer: {
                        if let help = field.help { Text(help) }
                    }
                }
            }
            if let problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
        }
        .privacySensitive()
        .navigationTitle(action.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                if working {
                    ProgressView()
                } else {
                    Button(action.fields.isEmpty ? "Go" : "Save") { start() }
                        .fontWeight(.semibold)
                }
            }
        }
        .confirmationDialog(action.confirm ?? action.label, isPresented: $confirming, titleVisibility: .visible) {
            Button(action.label, role: action.style == .destructive ? .destructive : nil) { Task { await take() } }
        }
        .onAppear { if values.isEmpty { values = action.startingValues } }
    }

    private func binding(_ field: PlanningPublicScreens.Field) -> Binding<JSONValue> {
        Binding(get: { values[field.id] ?? field.value }, set: { values[field.id] = $0 })
    }

    private func start() {
        var filled = values
        if let file = action.fileField, document != nil { filled[file.id] = .object(["picked": .bool(true)]) }
        if let missing = action.problem(filled) {
            problem = missing
            return
        }
        problem = nil
        if action.confirm != nil { confirming = true } else { Task { await take() } }
    }

    /// Stores the file first when there is one, then takes the step: the district's service first where the
    /// website asks it first, the step's own function, then the service that runs after it.
    private func take() async {
        working = true
        defer { working = false }
        var filled = values
        do {
            if let file = action.fileField, let document {
                filled[file.id] = try await model.storeDocument(document).json
            }
            var reply: JSONValue?
            if let service = action.service, service.first || action.call == nil {
                do {
                    reply = try await Backend.shared.call(service.function, service.body(after: nil))
                } catch where action.call != nil {
                    reply = nil
                }
            }
            if reply == nil, let call = action.call {
                reply = try await Backend.shared.call(call, action.arguments(filled))
                if reply?["allowed"]?.bool == false {
                    problem = reply?["reason"]?.string ?? String(localized: "K12 Stack did not allow that.")
                    return
                }
                if let service = action.service, service.after {
                    do {
                        let ran = try await Backend.shared.call(service.function, service.body(after: reply))
                        if ran["status"]?.string == "Failed" {
                            problem = String(localized: "The search failed. Nothing from it was kept.")
                            await model.reload()
                            onDone(String(localized: "The search failed. Nothing from it was kept."), nil)
                            dismiss()
                            return
                        }
                    } catch {
                        await model.reload()
                        onDone(String(localized: "Asked. The connector service did not answer, so the search is waiting; cancel it if it stays that way."), nil)
                        dismiss()
                        return
                    }
                }
            }
            if reply?["allowed"]?.bool == false || (reply?["error"]?.string != nil && action.call == nil) {
                problem = reply?["reason"]?.string ?? reply?["error"]?.string ?? String(localized: "K12 Stack did not allow that.")
                return
            }
            await model.reload()
            onDone(PlanningPublicScreens.said(action, reply: reply), reply.flatMap { action.opens?.open($0) })
            dismiss()
        } catch UploadProblem.said(let words) {
            problem = words
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One field of a step's form, drawn for its kind.
private struct PPFieldView: View {
    let field: PlanningPublicScreens.Field
    @Binding var value: JSONValue

    var body: some View {
        switch field.kind {
        case .text:
            TextField(field.label, text: text)
        case .long, .list:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label).font(.footnote).foregroundStyle(.secondary)
                TextField(field.label, text: text, axis: .vertical).lineLimit(3...8)
            }
        case .number:
            TextField(field.label, text: number).keyboardType(.decimalPad)
        case .date:
            Toggle(field.label, isOn: Binding(get: { !(value.string ?? "").isEmpty }, set: { on in
                value = on ? .string(PPFieldView.day(Date())) : (field.required ? .string(PPFieldView.day(Date())) : .null)
            }))
            if !(value.string ?? "").isEmpty {
                DatePicker(field.label, selection: Binding(get: { PPFieldView.date(value.string) ?? Date() },
                                                           set: { value = .string(PPFieldView.day($0)) }), displayedComponents: .date)
                    .labelsHidden()
            }
        case .time:
            DatePicker(field.label, selection: Binding(get: { PPFieldView.clock(value.string) ?? Date() },
                                                       set: { value = .string(PPFieldView.hhmm($0)) }), displayedComponents: .hourAndMinute)
        case .datetime:
            DatePicker(field.label, selection: Binding(get: { PPFieldView.moment(value.string) ?? Date() },
                                                       set: { value = .string(ISO8601DateFormatter().string(from: $0)) }))
        case .select:
            Picker(field.label, selection: Binding(get: { field.options.first { $0.value == value }?.index ?? -1 },
                                                   set: { i in value = field.options.first { $0.index == i }?.value ?? .null })) {
                if !field.options.contains(where: { $0.value == value }) {
                    Text("Choose").tag(-1)
                }
                ForEach(field.options) { option in
                    Text(PlanningPublicScreens.plain(option.label)).tag(option.index)
                }
            }
        case .multi:
            VStack(alignment: .leading, spacing: 6) {
                Text(field.label).font(.footnote).foregroundStyle(.secondary)
                ForEach(field.options) { option in
                    Toggle(PlanningPublicScreens.plain(option.label), isOn: Binding(
                        get: { (value.array ?? []).contains(option.value) },
                        set: { on in
                            var list = (value.array ?? []).filter { $0 != option.value }
                            if on { list.append(option.value) }
                            value = .array(list)
                        }))
                }
            }
        case .toggle:
            Toggle(field.label, isOn: Binding(get: { value.bool ?? false }, set: { value = .bool($0) }))
        case .file:
            EmptyView()
        }
    }

    private var text: Binding<String> {
        Binding(get: { value.string ?? value.text ?? "" }, set: { value = .string($0) })
    }

    private var number: Binding<String> {
        Binding(get: { value.string ?? value.number.map { PPFieldView.plainNumber($0) } ?? "" }, set: { value = .string($0) })
    }

    static func plainNumber(_ n: Double) -> String {
        n == n.rounded() && abs(n) < 1e15 ? String(Int64(n)) : String(n)
    }

    static func day(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func date(_ text: String?) -> Date? {
        guard let text, text.count >= 10 else { return nil }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(text.prefix(10)))
    }

    static func hhmm(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    static func clock(_ text: String?) -> Date? {
        guard let text, text.count >= 5 else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.date(from: String(text.prefix(5)))
    }

    static func moment(_ text: String?) -> Date? {
        guard let text else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }
}
