import K12StackCore
import SwiftUI

// Group work on the phone (0599): putting students in groups, who shares a piece of work on the grading desk, and what a
// student sees of their group. The website's same screens are in app/class-groups.js. Students see each other as a first name
// and a last initial, which is all the server sends them, and nothing here lets one student write to another.

// MARK: - Putting students in groups

/// A piece of work whose groups are being made, for a sheet.
struct CLGroups: Identifiable {
    let id: String
    let title: String
}

/// A group for each student: by hand, shuffled, or the ones used before.
struct CLGroupsView: View {
    let assignment: String
    let title: String
    let finished: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Classroom.GroupSheet?
    @State private var now = Classroom.Arrangement()
    @State private var size = 3
    @State private var earlier = ""
    @State private var working = false
    @State private var ending = false
    @State private var problem: String?

    var body: some View {
        Form {
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            if let sheet { content(sheet) } else if problem == nil { Section { ProgressView("Loading") } }
        }
        .glassList()
        .navigationTitle("Groups for \(title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .privacySensitive()
        .task { if sheet == nil { await load() } }
    }

    @ViewBuilder private func content(_ s: Classroom.GroupSheet) -> some View {
        LEIntro(text: Classroom.groupsHelp)
        Section {
            Stepper("\(size) students in a group", value: $size, in: 2...10)
            Button("Shuffle") { Task { await suggest(Classroom.shuffleArgs(assignment, size: size)) } }.disabled(working)
            if !s.earlier.isEmpty {
                Picker("Groups from", selection: $earlier) {
                    ForEach(s.earlier) { e in Text(e.title).tag(e.id) }
                }
                Button("Use them") { Task { await suggest(Classroom.reuseArgs(assignment, from: earlier)) } }.disabled(working || earlier.isEmpty)
            }
        } footer: {
            if let begun = s.begunWords { Text(begun) }
        }
        Section("Groups") {
            if now.groups.isEmpty { Text("No groups yet. Shuffle, or add one.").foregroundStyle(.secondary) }
            ForEach(Array(now.groups.enumerated()), id: \.element.id) { i, g in
                VStack(alignment: .leading, spacing: 2) {
                    TextField("Name of group \(i + 1)", text: Binding(get: { g.name }, set: { now.rename(g.id, $0) }))
                    if let state = g.state { Text(state).font(.footnote).foregroundStyle(.secondary) }
                }
            }
            Button("Add a group") { now.add() }
        }
        Section {
            ForEach(s.students) { student in
                Picker(student.name, selection: Binding(get: { now.place(of: student.id) }, set: { now.put(student.id, in: $0) })) {
                    Text("No group").tag("")
                    ForEach(Array(now.groups.enumerated()), id: \.element.id) { i, g in
                        Text(g.name.isEmpty ? "Group \(i + 1)" : g.name).tag(g.id)
                    }
                }
            }
        } header: {
            Text("Students")
        } footer: {
            Text(now.aloneWords(s.students))
        }
        Section {
            Button { Task { await save(now.step(assignment, s.students)) } } label: { if working { ProgressView() } else { Text("Save the groups").fontWeight(.semibold) } }
                .disabled(working || now.step(assignment, s.students) == nil)
            if s.groupWork {
                Button("No groups") { ending = true }
                    .disabled(working)
                    .confirmationDialog("Everyone works alone?", isPresented: $ending, titleVisibility: .visible) {
                        Button("No groups") { Task { await save(Classroom.noGroupsStep(assignment)) } }
                        Button("Not now", role: .cancel) {}
                    } message: {
                        Text("Each student keeps the copy of the work they have.")
                    }
            }
        }
    }

    private func load() async {
        do {
            let s = Classroom.GroupSheet(json: try await leCall(.assignment_groups_of, .object(["p_assignment": .string(assignment)])))
            guard s.allowed else {
                problem = s.reason ?? "Groups aren't open to you."
                return
            }
            now = Classroom.Arrangement(s.groups)
            earlier = s.earlier.first?.id ?? ""
            sheet = s
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func suggest(_ args: JSONValue) async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.suggest_groups, args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            now = Classroom.suggested(reply, now: sheet?.groups ?? [])
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save(_ step: SafetyScreens.Step?) async {
        guard let step else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(step.call, step.args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            finished(Classroom.groupsSaved(reply))
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - On the grading desk

/// Who is in the group and where each one stands. Pressing a name opens that student.
struct CLGroupSection: View {
    let group: Classroom.WorkGroup
    let student: String
    let open: (String) -> Void

    var body: some View {
        if group.isShared {
            Section {
                ForEach(group.members) { m in
                    Button { open(m.id) } label: { LERow(title: m.name, detail: m.detailWords) }
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(m.id == student ? .isSelected : [])
                }
            } header: {
                Text(group.name)
            } footer: {
                if let done = group.doneWords { Text(done) }
            }
        } else {
            Section { Text("Not in a group yet. This student works alone until you choose one.").foregroundStyle(.secondary) }
        }
    }
}

// MARK: - A student's own group

/// The others by first name and last initial, and who changed the work last.
struct StudentGroupSection: View {
    let group: Classroom.WorkGroup
    let submitted: Bool

    var body: some View {
        Section {
            if !group.isShared {
                Text("This is group work, and you aren't in a group yet. You can start on your own, or ask your teacher.")
            } else if group.mates.isEmpty {
                Text("Nobody else is in your group yet.")
            } else {
                Text("You and \(group.mates.joined(separator: ", ")) share this work. Any of you can add to it and turn it in.")
            }
            if let line { Text(line).font(.footnote).foregroundStyle(.secondary) }
        } header: {
            Text(verbatim: group.isShared ? group.name : String(localized: "Group work"))
        }
    }

    /// The server says "You" for the student's own.
    private var line: LocalizedStringKey? {
        guard group.isShared else { return nil }
        if submitted, let by = group.turnedInBy { return by == "You" ? "Turned in by you." : "Turned in by \(by)." }
        return group.changedBy.map { by in by == "You" ? "Last changed by you." : "Last changed by \(by)." }
    }
}

/// Who added each file of the group's work.
struct StudentAddedBySection: View {
    let group: Classroom.WorkGroup
    let files: [Classroom.ClassFile]

    var body: some View {
        let theirs = files.filter { group.added[$0.id] != nil }
        if !theirs.isEmpty {
            Section("Who added what") {
                ForEach(theirs) { file in
                    let by = group.added[file.id] ?? ""
                    VStack(alignment: .leading, spacing: 2) {
                        Text(file.name)
                        Text(by == "You" ? "Added by you" : "Added by \(by)").font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// A groupmate saved first. Nothing is written over: the group's work comes in, and this student's words stay here to copy.
struct StudentMetSection: View {
    let met: FamilyApp.Met
    let words: String?
    let see: () -> Void

    var body: some View {
        Section {
            Text(headline).fontWeight(.semibold)
            if met.turnedIn {
                Text("It is turned in for the group. You can take it back until it is graded.")
            } else {
                Text("The group's work is here now. Your words weren't saved. Copy in what you still want.")
            }
            if let words {
                VStack(alignment: .leading, spacing: 4) {
                    Text("What you had written").font(.footnote).foregroundStyle(.secondary)
                    Text(verbatim: words).textSelection(.enabled)
                }
            }
            if met.turnedIn { Button("See what was turned in") { see() } }
        }
    }

    private var headline: LocalizedStringKey {
        if met.mine { return met.turnedIn ? "You turned this in somewhere else." : "You changed this somewhere else." }
        return met.turnedIn ? "\(met.by) turned this in while you were writing." : "\(met.by) changed this while you were writing."
    }
}

/// A student's own draft from before they joined the group.
struct StudentPutAsideSection: View {
    let draft: Classroom.PutAside

    var body: some View {
        Section {
            DisclosureGroup("Your own draft from before you joined this group") {
                VStack(alignment: .leading, spacing: 8) {
                    if !draft.atWords.isEmpty { Text(draft.atWords).font(.footnote).foregroundStyle(.secondary) }
                    if draft.body != nil { CLRichText(text: draft.body) }
                    CLFiles(files: draft.files, links: draft.links)
                }
            }
        } footer: {
            Text("Only you and your teacher see this. Add what you want to the group's work yourself.")
        }
    }
}
