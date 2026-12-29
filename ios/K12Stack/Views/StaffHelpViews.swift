import K12StackCore
import SwiftUI

// Help for every employee (0358, 0359), as the website shows it (app/staff-help.js): the tickets a person sent to IT, how-to
// guides, the staff directory, and the links to the district's other systems, on the home screen and as Technology keeps
// them. Each screen reads one server function, which returns only what this person may see, and every change goes through
// the website's own function, which checks again who may. A link opens the other system's own page and sends it nothing.

private func helpProblem(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
}

private func helpDone(_ text: String) -> some View {
    Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
}

private let helpGuidesScreen = AppArea.Screen(stack: "campus", screen: "How-to guides", title: "How-to guides", symbol: "questionmark.circle")

/// Runs one of the website's functions and says how it went.
@MainActor private func helpDo(_ call: ServerCall, _ args: JSONValue, _ words: String) async -> (ok: Bool, words: String) {
    do {
        return CampusScreens.outcome(try await Backend.shared.call(call, args), words)
    } catch {
        return (false, Assistant.message(error))
    }
}

// MARK: - My tickets

/// What was said on a ticket, oldest first.
struct TicketRepliesSection: View {
    let replies: [StaffHelp.Reply]

    var body: some View {
        Section("Replies") {
            if replies.isEmpty {
                Text("No replies yet.").foregroundStyle(.secondary)
            }
            ForEach(replies) { reply in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(reply.who).fontWeight(.semibold)
                        Spacer()
                        if let at = reply.at {
                            Text(at.formatted(date: .abbreviated, time: .shortened)).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Text(reply.body)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct SentTicketRow: View {
    let ticket: StaffHelp.SentTicket

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(ticket.title).fontWeight(.semibold)
            Text([ticket.id, ticket.place, ticket.status].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(ticket.next)
                .font(.footnote)
                .foregroundStyle(ticket.waitingOnMe ? Color.orange : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct MyTicketsView: View {
    @State private var tickets: StaffHelp.SentTickets?
    @State private var day: CampusScreens.MyDay?
    @State private var problem: String?
    @State private var note: String?
    @State private var writing = false

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("What you asked IT for, where each one stands, and what was said. You are told when IT answers or fixes it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        writing = true
                    } label: {
                        Label("New tech ticket", systemImage: "plus.bubble")
                    }
                    NavigationLink(value: Route.screen(helpGuidesScreen)) {
                        Label("Look in the how-to guides first", systemImage: "questionmark.circle")
                    }
                }
                if let note {
                    Section { helpDone(note) }
                }
                if let problem {
                    Section { helpProblem(problem) }
                }
                if let tickets, tickets.allowed {
                    Section("Open") {
                        if tickets.open.isEmpty {
                            Text("Nothing open.").foregroundStyle(.secondary)
                        }
                        ForEach(tickets.open) { ticket in
                            NavigationLink(value: Route.myTicket(ticket.id)) { SentTicketRow(ticket: ticket) }
                        }
                    }
                    if !tickets.done.isEmpty {
                        Section("Fixed or closed") {
                            ForEach(tickets.done) { ticket in
                                NavigationLink(value: Route.myTicket(ticket.id)) { SentTicketRow(ticket: ticket) }
                            }
                        }
                    }
                } else if let tickets {
                    Section { Text(tickets.reason ?? "Tickets are for district staff.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading your tickets") }
                }
            }
        }
        .glassList()
        .navigationTitle("My tickets")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $writing) {
            NavigationStack {
                CampusQuickRequestForm(kind: .ticket, campusId: day?.campusId, requestedBy: day?.name) { words in
                    note = words
                    writing = false
                    Task { await load() }
                }
            }
        }
    }

    private func load() async {
        do {
            tickets = StaffHelp.SentTickets(json: try await Backend.shared.call(.my_it_tickets, .object([:])))
            problem = nil
            if day == nil { day = CampusScreens.MyDay(json: try await Backend.shared.call(.my_day, .object([:]))) }
        } catch {
            if tickets == nil { problem = Assistant.message(error) }
        }
    }
}

/// One ticket the person sent: read it, answer, close it, or say it isn't fixed.
struct MyTicketView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var ticket: StaffHelp.SentTicket?
    @State private var loaded = false
    @State private var reply = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var closing = false

    var body: some View {
        List {
            GlassRows {
                if let ticket {
                    content(ticket)
                } else if loaded {
                    Section { Text(problem ?? "\(id) isn't one of the tickets you sent.").foregroundStyle(.secondary) }
                } else {
                    Section { ProgressView("Loading the ticket") }
                }
            }
        }
        .glassList()
        .disabled(working)
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Close \(id)?", isPresented: $closing, titleVisibility: .visible) {
            Button("Close it") { Task { await run(.close_my_ticket, StaffHelp.closeArgs(id, note: reply), "\(id) is closed.") } }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("A closed ticket stays closed. If the problem comes back, send a new one.")
        }
    }

    @ViewBuilder private func content(_ ticket: StaffHelp.SentTicket) -> some View {
        Section {
            Text(ticket.title).font(.title3.weight(.semibold))
            Label(ticket.next, systemImage: ticket.waitingOnMe ? "arrow.right.circle.fill" : "person.crop.circle")
                .foregroundStyle(ticket.waitingOnMe ? Color.orange : Color.primary)
            LabeledContent("Status", value: ticket.status)
            if !ticket.place.isEmpty { LabeledContent("Where", value: ticket.place) }
            if let sent = ticket.sent { LabeledContent("Sent", value: sent.formatted(date: .abbreviated, time: .shortened)) }
            if !ticket.detail.isEmpty { Text(ticket.detail) }
            if !ticket.resolution.isEmpty { LabeledContent("What was done", value: ticket.resolution) }
        }
        if let done {
            Section { helpDone(done) }
        }
        if let problem {
            Section { helpProblem(problem) }
        }
        WorkOrderPhotosSection(id: ticket.id)
        TicketRepliesSection(replies: ticket.replies)
        if ticket.mayReply {
            Section {
                TextField(ticket.mayReopen ? "Say what still happens" : "Your reply", text: $reply, axis: .vertical)
                Button("Send reply") { Task { await send(nil) } }
                    .disabled(StaffHelp.replyArgs(id, body: reply) == nil)
                if ticket.mayReopen {
                    Button("It isn't fixed") { Task { await send(.reopen) } }
                        .disabled(StaffHelp.replyArgs(id, body: reply) == nil)
                }
                if ticket.mayClose {
                    Button(ticket.mayReopen ? "It's fixed, close it" : "I don't need this any more") { closing = true }
                }
            } footer: {
                Text(ticket.mayReopen ? "To open it again, write what still happens first, so IT knows where to look. Never put a password in a reply." : "Never put a password in a reply.")
            }
        }
    }

    private func send(_ then: StaffHelp.After?) async {
        guard let args = StaffHelp.replyArgs(id, body: reply, then: then) else { return }
        await run(.reply_it_ticket, args, then == .reopen ? "Opened again. IT was told." : "Sent to IT.")
    }

    private func run(_ call: ServerCall, _ args: JSONValue, _ words: String) async {
        working = true
        defer { working = false }
        problem = await model.act(call, args)
        done = problem == nil ? words : nil
        if problem == nil { reply = "" }
        await load()
    }

    private func load() async {
        defer { loaded = true }
        do {
            ticket = StaffHelp.SentTickets(json: try await Backend.shared.call(.my_it_tickets, .object([:]))).tickets.first { $0.id == id }
        } catch {
            if ticket == nil { problem = Assistant.message(error) }
        }
    }
}

// MARK: - How-to guides

/// A guide's steps, a line at a time, so a person with VoiceOver moves through them one by one.
private struct GuideSteps: View {
    let guide: StaffHelp.Guide

    var body: some View {
        ForEach(Array(guide.lines.enumerated()), id: \.offset) { _, line in
            Text(verbatim: line).frame(maxWidth: .infinity, alignment: .leading)
        }
        if let link = guide.link {
            Link(destination: link) { Label("Watch or read more", systemImage: "arrow.up.right.square") }
        }
    }
}

/// Offered on the Tech ticket and Work order forms: guides on the same subject, before anything is sent. The form keeps the
/// list and asks for it (look) as the person types.
struct GuideSuggestionsSection: View {
    let guides: [StaffHelp.Guide]
    let onSolved: @MainActor () -> Void

    var body: some View {
        if !guides.isEmpty {
            Section {
                ForEach(guides) { guide in
                    DisclosureGroup(guide.title) {
                        GuideSteps(guide: guide)
                        Button("This helped, I don't need to send it") { Task { await solved(guide) } }
                    }
                }
            } header: {
                Text("This may fix it now")
            }
        }
    }

    /// The guides that fit what is written, half a second after the last letter. Nil: more was typed, or there was no answer.
    @MainActor static func look(title: String, detail: String, workOrder: Bool) async -> [StaffHelp.Guide]? {
        try? await Task.sleep(for: .milliseconds(500))
        guard !Task.isCancelled else { return nil }
        guard let args = StaffHelp.offerArgs(title: title, detail: detail, workOrder: workOrder) else { return [] }
        guard let reply = try? await Backend.shared.call(.guides_for_request, args), !Task.isCancelled else { return nil }
        return StaffHelp.offered(reply)
    }

    private func solved(_ guide: StaffHelp.Guide) async {
        _ = try? await Backend.shared.call(.mark_guide, StaffHelp.markArgs(guide.id, helped: true, beforeTicket: true))
        onSolved()
    }
}

struct GuidesView: View {
    @State private var words = ""
    @State private var department = ""
    @State private var results: StaffHelp.GuideResults?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let results, results.allowed {
                    if results.mayWrite {
                        Section {
                            NavigationLink {
                                GuideDeskView()
                            } label: {
                                Label("Write and approve guides", systemImage: "square.and.pencil")
                            }
                        }
                    }
                    if results.departments.count > 1 {
                        Section {
                            Picker("Department", selection: $department) {
                                Text("All departments").tag("")
                                ForEach(results.departments) { unit in
                                    Text(unit.name).tag(unit.id)
                                }
                            }
                        }
                    }
                    Section {
                        if results.guides.isEmpty {
                            Text("No guide matches. Try other words, or send a tech ticket.").foregroundStyle(.secondary)
                        }
                        ForEach(results.guides) { guide in
                            NavigationLink {
                                GuideView(id: guide.id, title: guide.title)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(guide.title).fontWeight(.semibold)
                                    Text(guide.summary).font(.footnote).lineLimit(2)
                                    Text(guide.footWords).font(.footnote).foregroundStyle(.secondary)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    } footer: {
                        Text("Each guide is approved by a second person in its department.")
                    }
                } else if let results {
                    Section { Text(results.reason ?? "Guides are for district staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { helpProblem(problem) }
                } else {
                    Section { ProgressView("Loading the guides") }
                }
            }
        }
        .glassList()
        .navigationTitle("How-to guides")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $words, prompt: "projector, password, printer")
        .task(id: "\(words)|\(department)") {
            if results != nil { try? await Task.sleep(for: .milliseconds(400)) }
            guard !Task.isCancelled else { return }
            await load()
        }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            let reply = try await Backend.shared.call(.find_guides, StaffHelp.findArgs(words, department: department))
            guard !Task.isCancelled else { return }
            results = StaffHelp.GuideResults(json: reply)
            problem = nil
        } catch {
            if results == nil { problem = Assistant.message(error) }
        }
    }
}

struct GuideView: View {
    let id: String
    let title: String

    @State private var page: StaffHelp.GuidePage?
    @State private var mark: Bool?
    @State private var problem: String?
    @State private var note: String?
    @State private var editing: StaffHelp.Guide?
    @State private var retiring = false

    var body: some View {
        List {
            GlassRows {
                if let page, let guide = page.guide {
                    Section {
                        Text(guide.title).font(.title3.weight(.semibold))
                        GuideSteps(guide: guide)
                    } footer: {
                        Text(guide.footWords)
                    }
                    Section {
                        Button {
                            Task { await say(true) }
                        } label: {
                            Label("This helped", systemImage: mark == true ? "hand.thumbsup.fill" : "hand.thumbsup")
                        }
                        .accessibilityAddTraits(mark == true ? .isSelected : [])
                        Button {
                            Task { await say(false) }
                        } label: {
                            Label("It didn't", systemImage: mark == false ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                        }
                        .accessibilityAddTraits(mark == false ? .isSelected : [])
                    }
                    if let note {
                        Section { helpDone(note) }
                    }
                    if page.mayEdit || page.mayRetire {
                        Section {
                            if page.mayEdit {
                                Button("Change it") { editing = page.next ?? guide }
                            }
                            if page.mayRetire {
                                Button("Take it down", role: .destructive) { retiring = true }
                            }
                        } footer: {
                            Text("It didn't help \(StaffHelp.people(guide.notHelped)). \(StaffHelp.people(guide.savedTickets)) read it instead of sending a request.")
                        }
                    }
                } else if let page {
                    Section { Text(page.reason ?? "That guide isn't up any more.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading the guide") }
                }
                if let problem {
                    Section { helpProblem(problem) }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { guide in
            NavigationStack {
                GuideForm(draft: StaffHelp.GuideDraft(guide), departments: [], sentBack: guide.reason) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
        .confirmationDialog("Take this guide down?", isPresented: $retiring, titleVisibility: .visible) {
            Button("Take it down", role: .destructive) { Task { await retire() } }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("Staff no longer find it. What was written stays on record.")
        }
    }

    private func load() async {
        do {
            let found = StaffHelp.GuidePage(json: try await Backend.shared.call(.read_guide, .object(["p_id": .string(id)])))
            page = found
            mark = found.myMark
            problem = nil
        } catch {
            if page == nil { problem = Assistant.message(error) }
        }
    }

    private func say(_ helped: Bool) async {
        let result = await helpDo(.mark_guide, StaffHelp.markArgs(id, helped: helped),
                                  helped ? "Thanks. That is counted." : "Thanks. The department sees that. Send a tech ticket if you still need a hand.")
        if result.ok {
            mark = helped
            note = result.words
            problem = nil
        } else {
            problem = result.words
        }
    }

    private func retire() async {
        let result = await helpDo(.retire_guide, .object(["p_id": .string(id)]), "Taken down.")
        if result.ok { note = result.words } else { problem = result.words }
        await load()
    }
}

/// What a department has on the way: written, waiting, sent back. A second person approves each one.
struct GuideDeskView: View {
    @State private var desk: StaffHelp.GuideDesk?
    @State private var problem: String?
    @State private var note: String?
    @State private var writing = false
    @State private var editing: StaffHelp.Guide?
    @State private var returning: StaffHelp.Guide?
    @State private var reason = ""
    @State private var approvingAll = false
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let note {
                    Section { helpDone(note) }
                }
                if let problem {
                    Section { helpProblem(problem) }
                }
                if let desk, desk.allowed {
                    if !desk.departments.isEmpty {
                        Section {
                            Button {
                                writing = true
                            } label: {
                                Label("Write a guide", systemImage: "square.and.pencil")
                            }
                        } footer: {
                            Text("A second person in the department approves it before staff see it.")
                        }
                    }
                    if desk.toDecide.count > 1 {
                        Section {
                            Button("Approve all \(desk.toDecide.count)") { approvingAll = true }
                        } footer: {
                            Text("Read each one below first.")
                        }
                    }
                    if desk.coming.isEmpty {
                        Section { Text("Nothing is waiting.").foregroundStyle(.secondary) }
                    }
                    ForEach(desk.coming, id: \.version) { guide in
                        Section {
                            DisclosureGroup {
                                GuideSteps(guide: guide)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(guide.title).fontWeight(.semibold)
                                    Text([guide.departmentName, guide.by, guide.status].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            if let why = guide.reason {
                                Text("Sent back: \(why)").font(.footnote)
                            }
                            if guide.mayDecide {
                                Button("Approve") { Task { await decide([guide], approve: true) } }
                                Button("Send back") {
                                    reason = ""
                                    returning = guide
                                }
                            }
                            if guide.mayEdit {
                                Button("Change it") { editing = guide }
                            }
                        }
                    }
                } else if let desk {
                    Section { Text(desk.reason ?? "Guides are written by the people in a department.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .disabled(working)
        .navigationTitle("Guides on the way")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $writing) {
            NavigationStack {
                GuideForm(draft: StaffHelp.GuideDraft(), departments: desk?.departments ?? [], sentBack: nil) { words in
                    note = words
                    writing = false
                    Task { await load() }
                }
            }
        }
        .sheet(item: $editing) { guide in
            NavigationStack {
                GuideForm(draft: StaffHelp.GuideDraft(guide), departments: [], sentBack: guide.reason) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
        .alert("What should change?", isPresented: Binding(get: { returning != nil }, set: { if !$0 { returning = nil } })) {
            TextField("Say where the card is kept", text: $reason)
            Button("Send back") {
                if let guide = returning { Task { await decide([guide], approve: false) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The writer sees it and can fix the guide.")
        }
        .confirmationDialog("Approve all \(desk?.toDecide.count ?? 0) guides?", isPresented: $approvingAll, titleVisibility: .visible) {
            Button("Approve them") { Task { await decide(desk?.toDecide ?? [], approve: true) } }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("Staff can find them at once. Any you wrote are left for someone else.")
        }
    }

    private func load() async {
        do {
            desk = StaffHelp.GuideDesk(json: try await Backend.shared.call(.guide_desk, .object([:])))
        } catch {
            if desk == nil { problem = Assistant.message(error) }
        }
    }

    private func decide(_ guides: [StaffHelp.Guide], approve: Bool) async {
        guard !guides.isEmpty else { return }
        working = true
        defer { working = false }
        let result = await helpDo(.decide_guides, StaffHelp.decideArgs(guides, approve: approve, reason: reason),
                                  approve ? "Approved. Staff can find it now." : "Sent back to the writer.")
        note = result.ok ? result.words : nil
        problem = result.ok ? nil : result.words
        await load()
    }
}

private struct GuideForm: View {
    let departments: [StaffHelp.Unit]
    let sentBack: String?
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: StaffHelp.GuideDraft
    @State private var working = false
    @State private var problem: String?

    init(draft: StaffHelp.GuideDraft, departments: [StaffHelp.Unit], sentBack: String?, onSaved: @escaping @MainActor (String) -> Void) {
        self.departments = departments
        self.sentBack = sentBack
        self.onSaved = onSaved
        _draft = State(initialValue: draft)
    }

    var body: some View {
        Form {
            if let sentBack {
                Section { Text("Sent back: \(sentBack)") }
            }
            Section {
                if draft.id == nil {
                    Picker("Department", selection: $draft.department) {
                        Text("Choose one").tag("")
                        ForEach(departments) { unit in
                            Text(unit.name).tag(unit.id)
                        }
                    }
                }
                TextField("Title, the way someone would ask for it", text: $draft.title, axis: .vertical)
                TextField("Other words people use for it (projector, screen)", text: $draft.keywords, axis: .vertical)
                TextField("A video or longer page, https (optional)", text: $draft.link)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section {
                TextField("1. Open the page.", text: $draft.body, axis: .vertical)
                    .lineLimit(6...20)
            } header: {
                Text("Steps, one to a line")
            } footer: {
                Text("Plain text. No passwords, and no names of students.")
            }
            let problems = draft.problems
            if !problems.isEmpty {
                Section {
                    ForEach(problems, id: \.self) { line in
                        Text(line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if let problem {
                Section { helpProblem(problem) }
            }
            Section {
                Button("Send for approval") { Task { await save(send: true) } }
                    .disabled(working || draft.args(send: true) == nil)
                Button("Keep as a draft") { Task { await save(send: false) } }
                    .disabled(working || draft.args(send: false) == nil)
            }
        }
        .navigationTitle(draft.id == nil ? "Write a guide" : "Change the guide")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func save(send: Bool) async {
        guard let args = draft.args(send: send) else { return }
        working = true
        defer { working = false }
        let result = await helpDo(.save_guide, args, send ? "Sent. Someone else in the department approves it before staff see it." : "Kept as a draft.")
        if result.ok { onSaved(result.words) } else { problem = result.words }
    }
}

// MARK: - The directory

struct DirectoryView: View {
    @State private var words = ""
    @State private var unit = ""
    @State private var directory: StaffHelp.Directory?
    @State private var people: [StaffHelp.DirectoryPerson] = []
    @State private var problem: String?
    @State private var note: String?
    @State private var editing: StaffHelp.DirectoryPerson?

    var body: some View {
        List {
            GlassRows {
                if let note {
                    Section { helpDone(note) }
                }
                if let problem {
                    Section { helpProblem(problem) }
                }
                if let directory, directory.allowed {
                    if directory.imLeftOut {
                        Section { Text("You don't show in the directory. Human Resources can change that.") }
                    }
                    Section {
                        Picker("Department or campus", selection: $unit) {
                            Text("All of them").tag("")
                            ForEach(directory.campuses + directory.departments) { place in
                                Text(place.name).tag(place.id)
                            }
                        }
                    }
                    Section {
                        if people.isEmpty {
                            Text("No one matches. Try part of a name, or fewer words.").foregroundStyle(.secondary)
                        }
                        ForEach(people) { person in
                            row(person, directory)
                        }
                        if people.count < directory.count {
                            Button("Show more (\(directory.count - people.count) left)") { Task { await more() } }
                        }
                    } header: {
                        Text(StaffHelp.people(directory.count))
                    } footer: {
                        Text("Work email, work phone and place only.")
                    }
                    if !directory.leftOut.isEmpty {
                        Section {
                            ForEach(directory.leftOut) { person in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(person.name)
                                        Text(person.title).font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button("Put back") { Task { await leaveOut(person, out: false) } }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Put \(person.name) back")
                                }
                            }
                        } header: {
                            Text("Left out of the directory")
                        } footer: {
                            Text("Only Human Resources sees this list. Names on work itself, such as a ticket or an approval, still show.")
                        }
                    }
                } else if let directory {
                    Section { Text(directory.reason ?? "The directory is for district employees.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading the directory") }
                }
            }
        }
        .glassList()
        .navigationTitle("Directory")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $words, prompt: "name, job, department or campus")
        .task(id: "\(words)|\(unit)") {
            if directory != nil { try? await Task.sleep(for: .milliseconds(400)) }
            guard !Task.isCancelled else { return }
            await load()
        }
        .refreshable { await load() }
        .sheet(item: $editing) { person in
            NavigationStack {
                ContactForm(person: person, mayLeaveOut: directory?.mayLeaveOut ?? false) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func row(_ person: StaffHelp.DirectoryPerson, _ directory: StaffHelp.Directory) -> some View {
        DisclosureGroup {
            if let phone = person.phoneWords {
                if let call = person.call {
                    Link(destination: call) { Label(phone, systemImage: "phone.fill") }
                } else {
                    LabeledContent("Work phone", value: phone)
                }
            }
            if let email = person.email {
                if let mail = person.mail {
                    Link(destination: mail) { Label(email, systemImage: "envelope.fill") }
                } else {
                    LabeledContent("Work email", value: email)
                }
            }
            if person.phoneWords == nil, person.email == nil {
                Text("No work phone or email on file.").foregroundStyle(.secondary)
            }
            if directory.mayEdit {
                Button("Change phone and room") { editing = person }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).fontWeight(.semibold)
                if !person.title.isEmpty { Text(person.title).font(.footnote) }
                if !person.whereWords.isEmpty { Text(person.whereWords).font(.footnote).foregroundStyle(.secondary) }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func load() async {
        do {
            let found = StaffHelp.Directory(json: try await Backend.shared.call(.staff_directory, StaffHelp.directoryArgs(words, unit: unit)))
            guard !Task.isCancelled else { return }
            directory = found
            people = found.people
            problem = nil
        } catch {
            if directory == nil { problem = Assistant.message(error) }
        }
    }

    private func more() async {
        do {
            let next = StaffHelp.Directory(json: try await Backend.shared.call(.staff_directory, StaffHelp.directoryArgs(words, unit: unit, from: people.count)))
            let have = Set(people.map(\.id))
            people += next.people.filter { !have.contains($0.id) }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func leaveOut(_ person: StaffHelp.DirectoryPerson, out: Bool) async {
        let result = await helpDo(.leave_out_of_directory, StaffHelp.leaveOutArgs(person.id, out: out), "Back in the directory.")
        note = result.ok ? result.words : nil
        problem = result.ok ? nil : result.words
        await load()
    }
}

/// Human Resources and Technology keep work phones and rooms. Human Resources can leave a person out.
private struct ContactForm: View {
    let person: StaffHelp.DirectoryPerson
    let mayLeaveOut: Bool
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var phone: String
    @State private var ext: String
    @State private var room: String
    @State private var problem: String?
    @State private var working = false
    @State private var leavingOut = false

    init(person: StaffHelp.DirectoryPerson, mayLeaveOut: Bool, onSaved: @escaping @MainActor (String) -> Void) {
        self.person = person
        self.mayLeaveOut = mayLeaveOut
        self.onSaved = onSaved
        _phone = State(initialValue: person.phone ?? "")
        _ext = State(initialValue: person.ext ?? "")
        _room = State(initialValue: person.room ?? "")
    }

    var body: some View {
        Form {
            Section {
                TextField("Work phone", text: $phone).keyboardType(.phonePad)
                TextField("Extension", text: $ext).keyboardType(.numberPad)
                TextField("Room or office", text: $room)
                Button("Save") {
                    Task { await run(.save_staff_contact, StaffHelp.contactArgs(person.id, phone: phone, ext: ext, room: room), "Saved.") }
                }
                .disabled(working)
            } footer: {
                Text("Work numbers only. Never a home or personal phone, or a home address.")
            }
            if let problem {
                Section { helpProblem(problem) }
            }
            if mayLeaveOut {
                Section {
                    Button("Leave out of the directory", role: .destructive) { leavingOut = true }
                        .disabled(working)
                } footer: {
                    Text("For someone it could put at risk to be found here. They won't show to anyone but Human Resources. No reason is asked for or kept.")
                }
            }
        }
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog("Leave \(person.name) out of the directory?", isPresented: $leavingOut, titleVisibility: .visible) {
            Button("Leave them out") {
                Task { await run(.leave_out_of_directory, StaffHelp.leaveOutArgs(person.id, out: true), "\(person.name) no longer shows in the directory.") }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func run(_ call: ServerCall, _ args: JSONValue, _ words: String) async {
        working = true
        defer { working = false }
        let result = await helpDo(call, args, words)
        if result.ok { onSaved(result.words) } else { problem = result.words }
    }
}

// MARK: - Links to other systems

/// The district's other systems on the home screen, as the App's home on the web shows them. Each opens its own page.
struct OtherSystemsSection: View {
    let links: [StaffHelp.SystemLink]

    var body: some View {
        if !links.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading("Other systems")
                ForEach(links) { link in
                    if link.isSample {
                        row(link)
                            .accessibilityElement(children: .combine)
                    } else {
                        Link(destination: link.address) { row(link) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens another site.")
                    }
                }
            }
        }
    }

    private func row(_ link: StaffHelp.SystemLink) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: link.name)
                if !link.about.isEmpty {
                    Text(verbatim: link.about).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if link.isSample {
                Text("Sample").font(.footnote).foregroundStyle(.secondary)
            } else {
                Image(systemName: "arrow.up.right.square")
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .pane(radius: 18)
    }
}

/// The list as Technology keeps it.
struct SystemLinksView: View {
    @State private var kept: StaffHelp.LinksKept?
    @State private var problem: String?
    @State private var note: String?
    @State private var editing: StaffHelp.LinkDraft?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("The systems your district keeps beside K12 Stack. They show on the home screen, on the web and the phone, to the people you choose.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if kept?.mayEdit == true {
                        Button {
                            editing = StaffHelp.LinkDraft()
                        } label: {
                            Label("Add a link", systemImage: "plus")
                        }
                    }
                }
                if let note {
                    Section { helpDone(note) }
                }
                if let problem {
                    Section { helpProblem(problem) }
                }
                if let kept, kept.allowed {
                    Section {
                        if kept.links.isEmpty {
                            Text("No links yet.").foregroundStyle(.secondary)
                        }
                        ForEach(kept.links) { link in
                            Button {
                                editing = link
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(verbatim: link.name).fontWeight(.semibold)
                                    Text(verbatim: link.address).font(.footnote)
                                    Text(link.active ? link.who : "Off. \(link.who)").font(.footnote).foregroundStyle(.secondary)
                                }
                                .accessibilityElement(children: .combine)
                            }
                            .buttonStyle(.plain)
                            .disabled(!kept.mayEdit)
                        }
                    } footer: {
                        Text("A link only opens the other system's own page. People sign in there as they do today, and K12 Stack sends it nothing.")
                    }
                } else if let kept {
                    Section { Text(kept.reason ?? "A manager in Technology keeps these links.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading the links") }
                }
            }
        }
        .glassList()
        .navigationTitle("Links to other systems")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { link in
            NavigationStack {
                SystemLinkForm(draft: link, kept: kept) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
    }

    private func load() async {
        do {
            kept = StaffHelp.LinksKept(json: try await Backend.shared.call(.links_kept, .object([:])))
        } catch {
            if kept == nil { problem = Assistant.message(error) }
        }
    }
}

private struct SystemLinkForm: View {
    let kept: StaffHelp.LinksKept?
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: StaffHelp.LinkDraft
    @State private var problem: String?
    @State private var working = false

    init(draft: StaffHelp.LinkDraft, kept: StaffHelp.LinksKept?, onSaved: @escaping @MainActor (String) -> Void) {
        self.kept = kept
        self.onSaved = onSaved
        _draft = State(initialValue: draft)
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $draft.name)
                TextField("https://", text: $draft.address)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Address")
                TextField("A few words about it", text: $draft.about)
                Stepper("Order: \(draft.sort)", value: $draft.sort, in: 0...1000, step: 5)
                Toggle("Shows", isOn: $draft.active)
            } footer: {
                Text("Low numbers come first.")
            }
            Section {
                DisclosureGroup("Departments: \(count(draft.departments))") {
                    ForEach(kept?.departments ?? []) { unit in
                        Toggle(unit.name, isOn: on(\.departments, unit.id))
                    }
                }
                DisclosureGroup("Campuses: \(count(draft.campuses))") {
                    ForEach(kept?.campuses ?? []) { unit in
                        Toggle(unit.name, isOn: on(\.campuses, unit.id))
                    }
                }
                DisclosureGroup("Jobs: \(count(draft.jobs))") {
                    ForEach(kept?.jobs ?? [], id: \.self) { job in
                        Toggle(job, isOn: on(\.jobs, job))
                    }
                }
            } header: {
                Text("Who sees it")
            } footer: {
                Text("Choose nothing for all staff. If you choose a campus and a job, a person needs both.")
            }
            ForEach(draft.problems, id: \.self) { line in
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
            if let problem {
                Section { helpProblem(problem) }
            }
            Section {
                Button("Save") { Task { await save() } }
                    .disabled(working || draft.args == nil)
            }
        }
        .navigationTitle(draft.id.isEmpty ? "Add a link" : "Change the link")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func count(_ chosen: Set<String>) -> String { chosen.isEmpty ? "all" : "\(chosen.count)" }

    private func on(_ list: WritableKeyPath<StaffHelp.LinkDraft, Set<String>>, _ id: String) -> Binding<Bool> {
        Binding(get: { draft[keyPath: list].contains(id) },
                set: { chosen in
                    var all = draft[keyPath: list]
                    if chosen { all.insert(id) } else { all.remove(id) }
                    draft[keyPath: list] = all
                })
    }

    private func save() async {
        guard let args = draft.args else { return }
        working = true
        defer { working = false }
        let result = await helpDo(.save_link, args, "Saved.")
        if result.ok { onSaved(result.words) } else { problem = result.words }
    }
}
