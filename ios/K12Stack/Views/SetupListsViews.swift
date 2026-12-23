import K12StackCore
import SwiftUI

// Lists that leave the app and work waiting for another program (0543). A list is only what the person may already see.
// When it names people the screen says so first and asks who it is for and why, and the server writes that down.

struct ExportListsView: View {
    /// One stack's lists, or every list this person may take.
    let app: String?

    @State private var lists: [ExportList]?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                SetupNote(problem: problem)
                if let lists {
                    if lists.isEmpty { Section { Text("There is no list for you to send here.").foregroundStyle(.secondary) } }
                    Section {
                        ForEach(lists) { list in
                            NavigationLink { ExportListView(list: list) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: list.title)
                                    if list.namesPeople { Text("Has columns about people").font(.footnote).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }
                    Section { NavigationLink { ExportHistoryView() } label: { Label("What was sent before", systemImage: "clock") } }
                } else if problem == nil {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("Lists to send")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let (reply, why) = await SetupServer.ask(.my_exports, .object(["p_app": app.map { .string($0) } ?? .null]))
            if let reply { lists = ExportList.list(reply) }
            problem = why
        }
    }
}

/// On a screen whose lists can name or describe people there is no file to share (ListDownload). Someone with lists of that
/// stack to take out finds them in the screen's menu instead, where a list that names people asks who it is for and why.
struct ListsToSendMenu: ViewModifier {
    let screen: AppArea.Screen
    let person: String?

    @MainActor private static var known: [String: Bool] = [:]
    @State private var has = false
    @State private var showing = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if has {
                    ToolbarItem(placement: .secondaryAction) {
                        Button("Lists to send", systemImage: "square.and.arrow.up") { showing = true }
                    }
                }
            }
            .navigationDestination(isPresented: $showing) { ExportListsView(app: screen.stack) }
            .task {
                guard let person, !["Settings", "Import"].contains(screen.screen),
                      !ListDownload.offered(stack: screen.stack, screen: screen.screen) else { return }
                let key = "\(person) \(screen.stack)"
                if Self.known[key] == nil {
                    let (reply, why) = await SetupServer.ask(.my_exports, .object(["p_app": .string(screen.stack)]))
                    guard why == nil, let reply else { return }
                    Self.known[key] = !ExportList.list(reply).isEmpty
                }
                has = Self.known[key] ?? false
            }
    }
}

private struct ExportListView: View {
    let list: ExportList

    @State private var withPeople = false
    @State private var reason = ""
    @State private var file: SheetFile?
    @State private var rows = 0
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            GlassRows {
                if list.namesPeople {
                    Section {
                        Label("This list names or describes people", systemImage: "person.crop.circle.badge.exclamationmark").fontWeight(.semibold)
                        Text("Left out unless you ask for them: \(list.privateColumns.map(SetupWords.plain).joined(separator: ", ")).").font(.footnote)
                        Toggle("Put those columns in", isOn: $withPeople)
                        if withPeople {
                            TextField("Who is it for, and why?", text: $reason, axis: .vertical)
                        }
                    } footer: {
                        if withPeople { Text("Your answer is kept with your name and today's date. Send only what they need.") }
                    }
                }
                Section {
                    Button("Make the file") { Task { await make() } }
                        .buttonStyle(.borderedProminent)
                        .disabled(working || (withPeople && reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 5))
                    if working { ProgressView() }
                    if let file {
                        Text(rows == 0 ? "The list is empty right now." : "\(rows) rows are ready.")
                        if rows > 0 {
                            ShareLink(item: file, preview: SharePreview(file.name)) { Label("Send the file", systemImage: "square.and.arrow.up") }
                        }
                    }
                } footer: {
                    Text("A CSV file that Excel and most programs open. It is made on this phone and not kept here.")
                }
                SetupNote(problem: problem)
            }
        }
        .glassList()
        .navigationTitle(list.title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: withPeople) { _, _ in file = nil }
    }

    private func make() async {
        working = true
        defer { working = false }
        file = nil
        var all: [JSONValue] = []
        while true {
            let (reply, why) = await SetupServer.ask(.export_list, list.args(withPeople: withPeople, reason: reason, from: all.count), patiently: true)
            guard why == nil, let reply else {
                problem = why
                return
            }
            let page = reply["rows"]?.array ?? []
            all += page
            guard reply["more"]?.bool == true, !page.isEmpty else { break }
        }
        problem = nil
        rows = all.count
        file = SheetFile(name: list.fileName(day: UploadDates.iso(Date())), text: ExportList.csv(all))
    }
}

private struct ExportHistoryView: View {
    @State private var records: [ExportRecord]?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                SetupNote(problem: problem)
                if let records {
                    Section {
                        if records.isEmpty { Text("Nothing has been sent yet.").foregroundStyle(.secondary) }
                        ForEach(records) { record in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: record.title).fontWeight(.semibold)
                                Text(verbatim: [record.by, SetupWords.day(record.at)].filter { !$0.isEmpty }.joined(separator: ", ")).font(.footnote)
                                Text(record.namedPeople ? "\(record.rows) rows, with columns about people" : "\(record.rows) rows")
                                    .font(.footnote).foregroundStyle(.secondary)
                                if let reason = record.reason, !reason.isEmpty { Text("Why: \(reason)").font(.footnote) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                } else if problem == nil {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("What was sent before")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let (reply, why) = await SetupServer.ask(.export_history, .object([:]))
            if let reply { records = ExportRecord.list(reply) }
            problem = why
        }
    }
}

// MARK: Work for another program

struct HandOversView: View {
    /// The stacks the work comes from. Those whose office this person is not in are left out by the server.
    let apps: [String]

    @State private var found: [(app: String, items: [HandOver])]?
    @State private var all = false
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Toggle("Show the finished ones too", isOn: $all)
                } footer: {
                    Text("When a stack is off here, the work it would have done waits on this list. Send it to whoever does that work, and write down their answer.")
                }
                SetupNote(problem: problem, done: note)
                if let found {
                    if found.allSatisfy({ $0.items.isEmpty }) {
                        Section { Text("Nothing is waiting for another program.").foregroundStyle(.secondary) }
                    }
                    ForEach(found.filter { !$0.items.isEmpty }, id: \.app) { group in section(group.items) }
                } else if problem == nil {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("Work for another program")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: all) { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func section(_ items: [HandOver]) -> some View {
        let names = Array(Set(items.map(\.toApp))).sorted()
        ForEach(names, id: \.self) { to in
            let lines = items.filter { $0.toApp == to }
            let waiting = lines.filter { $0.status == "To send" }
            Section {
                if lines.contains(where: { $0.backOn && ["To send", "Sent"].contains($0.status) }) {
                    Text("That stack is on now, so this work can go to it.").font(.footnote)
                    Button("Take in what waited") { Task { await takeIn(to) } }
                        .buttonStyle(.borderedProminent)
                        .disabled(working)
                }
                if !waiting.isEmpty {
                    Text("These lines may name people. Send them only to the office that does the work.").font(.footnote)
                    ShareLink(item: SheetFile(name: "k12-stack-work-\(UploadDates.iso(Date())).csv", text: HandOver.csv(waiting)),
                              preview: SharePreview("k12-stack-work-\(UploadDates.iso(Date())).csv")) {
                        Label("Send \(waiting.count) lines as a file", systemImage: "square.and.arrow.up")
                    }
                    Button("Mark them all as sent") { Task { await mark(waiting.map(\.id), "Sent") } }
                        .disabled(working)
                }
                ForEach(lines) { line in
                    NavigationLink { HandOverView(line: line) { await load() } } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: "\(line.number) \(line.what)").fontWeight(.semibold)
                            Text(verbatim: line.details.map { "\($0.name): \($0.value)" }.joined(separator: ", ")).font(.footnote).lineLimit(3)
                            Text(LocalizedStringKey(line.status)).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("For \(lines.first?.to ?? "")")
            }
        }
    }

    private func load() async {
        var out: [(app: String, items: [HandOver])] = []
        var why: String?
        for app in apps {
            let (reply, problem) = await SetupServer.ask(.hand_over_list, HandOver.args(app: app, all: all))
            if let reply {
                if let items = HandOver.list(reply) { out.append((app, items)) } else if apps.count == 1 { why = problem }
            } else {
                why = problem
                break
            }
        }
        guard !Task.isCancelled else { return }
        problem = why
        found = out
    }

    private func mark(_ ids: [Int], _ status: String) async {
        working = true
        defer { working = false }
        note = nil
        problem = await SetupServer.ask(.mark_handed, HandOver.markArgs(ids, status: status)).problem
        if problem == nil { note = String(localized: "Marked as sent. Write their answer here when it comes.") }
        await load()
    }

    private func takeIn(_ app: String) async {
        working = true
        defer { working = false }
        note = nil
        let (reply, why) = await SetupServer.ask(.take_in_hand_overs, .object(["p_app": .string(app)]), patiently: true)
        problem = why
        if why == nil { note = String(localized: "\(Int(reply?["taken"]?.number ?? 0)) lines went to that stack.") }
        await load()
    }
}

private struct HandOverView: View {
    let line: HandOver
    let changed: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reference = ""
    @State private var status = ""
    @State private var on = Date()
    @State private var words = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Text(verbatim: "\(line.number) \(line.what)").fontWeight(.semibold)
                    ForEach(line.details, id: \.name) { detail in
                        LabeledContent { Text(verbatim: detail.value) } label: { Text(verbatim: detail.name) }
                    }
                    LabeledContent("Status") { Text(LocalizedStringKey(line.status)) }
                    if let theirs = line.theirReference { LabeledContent("Their number", value: theirs) }
                    if let theirs = line.theirStatus { LabeledContent("How it stands", value: theirs) }
                }
                Section {
                    TextField("Their number", text: $reference)
                    TextField("How it stands, such as Finished", text: $status)
                    DatePicker("Day", selection: $on, displayedComponents: .date)
                    TextField("Note", text: $words, axis: .vertical)
                    Button("Save their answer") {
                        Task { await step(.answer_hand_over, line.answerArgs(reference: reference, status: status, on: UploadDates.iso(on), note: words)) }
                    }
                    .disabled(working || (reference.isEmpty && status.isEmpty))
                } header: {
                    Text("Their answer")
                }
                if line.status == "To send" || line.status == "Sent" {
                    Section {
                        if line.status == "To send" {
                            Button("Mark it as sent") { Task { await step(.mark_handed, HandOver.markArgs([line.id], status: "Sent")) } }
                        }
                        Button("It is not needed") { Task { await step(.mark_handed, HandOver.markArgs([line.id], status: "Not needed")) } }
                    }
                    .disabled(working)
                }
                SetupNote(problem: problem)
            }
        }
        .glassList()
        .navigationTitle(line.number)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reference = line.theirReference ?? ""
            status = line.theirStatus ?? ""
            words = line.note ?? ""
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
