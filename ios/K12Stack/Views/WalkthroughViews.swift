import QuickLook
import SwiftUI
import K12StackCore

// A walkthrough written in the classroom (0833): who, what was seen with the dimensions it shows, the district's own form,
// photos or a file, and a voice note. It works without a signal: everything typed is kept on the phone as it is written, and
// a saved walkthrough waits in the outbox with its files (AppModel.sendWalk). It is saved as a draft only the observer sees,
// and is shared from the visit's own screen. An answer on a form is never a rating. An appraisal record is confidential
// (Educ. Code 21.355), so these screens stay off the app switcher's snapshot. The website has the same on a visit's page.

struct WalkthroughView: View {
    @Environment(AppModel.self) private var model
    /// Set to add to a visit already saved. Nil for a new one.
    let visit: String?

    @State private var draft = Walkthrough.Draft()
    /// What it was before anything was written here, so an untouched one is never kept over what the server has.
    @State private var opening = Walkthrough.Draft()
    @State private var kit: Walkthrough.Kit?
    @State private var card: VisitFeedback?
    @State private var kept = false
    @State private var started = false
    @State private var busy = false
    @State private var problem: String?
    @State private var note: Walkthrough.Note?
    @State private var talking = false
    @State private var document: PickedDocument?
    @State private var sent: AppModel.WalkSent?
    @State private var confirmDiscard = false

    var body: some View {
        List {
            GlassRows {
                if let sent {
                    outcome(sent)
                } else if started {
                    writing
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Getting ready") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(visit == nil ? "Walkthrough" : "Add to the visit")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onChange(of: draft) { _, now in keep(now) }
        .sheet(item: $note) { n in
            WalkNoteSheet(note: n, dimensions: dimensions) { saved in put(saved) }
        }
        .sheet(isPresented: $talking) {
            WalkVoiceSheet { take in keepVoice(take) }
        }
        .confirmationDialog("Throw this away?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Throw it away", role: .destructive) { discard() }
        } message: {
            Text("What you wrote here, and its photos and voice notes, are deleted from this phone.")
        }
    }

    // MARK: What it is made of

    private var dimensions: [Walkthrough.Dimension] {
        if let card { return card.dimensions }
        return kit?.dimensions(for: draft.employee) ?? []
    }

    /// The form on it. A form the visit already has stays.
    private var form: Walkthrough.Form? {
        if let own = card?.form { return own }
        return forms.first { $0.id == draft.form }
    }

    private var forms: [Walkthrough.Form] { card?.forms ?? kit?.forms ?? [] }

    /// A shared visit takes more notes and files, and nothing else.
    private var takesForm: Bool { card?.isDraft ?? true }

    @ViewBuilder private var writing: some View {
        if kept {
            Section {
                Label("There is no signal. Write as usual: it is kept on this phone and sent when there is one.", systemImage: "wifi.slash")
                    .foregroundStyle(Color.secondary)
            }
        }
        if let card {
            Section {
                LabeledContent("Employee", value: card.employee)
                LabeledContent("For", value: card.purpose)
            }
        } else {
            who
        }
        notes
        if takesForm { formSections }
        files
        Section {
            Button { Task { await save() } } label: {
                if busy { ProgressView() } else { Label("Save the walkthrough", systemImage: "checkmark.circle") }
            }
            .buttonStyle(.borderedProminent)
            .disabled(busy)
            if draft != opening {
                Button("Throw it away", role: .destructive) { confirmDiscard = true }.disabled(busy)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        } footer: {
            let left = takesForm ? draft.unanswered(form) : []
            if left.isEmpty {
                Text("It is saved as a draft only you can see. You share it from the visit.")
            } else {
                Text("You can save it now. Before you share it, answer: \(left.joined(separator: "; "))")
            }
        }
    }

    @ViewBuilder private var who: some View {
        Section {
            Picker("Who", selection: $draft.employee) {
                Text("Choose").tag("")
                ForEach(kit?.people ?? []) { p in Text(p.label).tag(p.id) }
            }
            .pickerStyle(.navigationLink)
            .onChange(of: draft.employee) { _, now in settle(now) }
            Picker("What the visit is for", selection: $draft.purpose) {
                ForEach(purposes, id: \.self) { Text($0).tag($0) }
            }
            .onChange(of: draft.purpose) { _, now in
                let allowed = Walkthrough.kinds(for: now)
                if !allowed.contains(draft.kind) { draft.kind = allowed[0] }
            }
            Picker("Kind of visit", selection: $draft.kind) {
                ForEach(Walkthrough.kinds(for: draft.purpose), id: \.self) { Text($0).tag($0) }
            }
            DatePicker("When it began", selection: $draft.startedAt, in: ...Date())
            TextField("Minutes (optional)", text: $draft.minutes).keyboardType(.numberPad)
            TextField("Class and lesson (optional)", text: $draft.setting)
        } header: {
            Text("The visit")
        } footer: {
            Text("What the visit is for cannot be changed afterwards. A coaching visit is for growth and is kept apart from appraisal.")
        }
    }

    private var purposes: [String] { kit?.purposes(for: draft.employee) ?? ElevateScreens.visitPurposes }

    @ViewBuilder private var notes: some View {
        Section {
            ForEach(draft.notes) { n in
                Button { note = n } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n.body).foregroundStyle(Color.primary)
                        Text(line(n)).font(.footnote).foregroundStyle(Color.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
            .onDelete { draft.notes.remove(atOffsets: $0) }
            Button { note = Walkthrough.Note(body: "") } label: { Label("Add a note", systemImage: "square.and.pencil") }
                .disabled(draft.notes.count >= Walkthrough.mostNotes)
        } header: {
            Text("What you saw")
        } footer: {
            Text("Each note is evidence. Say what was seen or heard, and pick the dimensions it shows. Never name a student: write \"a student\".")
        }
    }

    private func line(_ n: Walkthrough.Note) -> String {
        let time = n.at.formatted(date: .omitted, time: .shortened)
        return ([time] + n.codes).joined(separator: ", ")
    }

    @ViewBuilder private var formSections: some View {
        if card?.form == nil, !forms.isEmpty {
            Section {
                Picker("Walkthrough form", selection: $draft.form) {
                    Text("None").tag("")
                    ForEach(forms) { f in Text(f.name).tag(f.id) }
                }
            } footer: {
                Text("Your district's own questions for a visit. \(Walkthrough.rule)")
            }
        }
        if let form {
            Section {
                ForEach(form.questions) { q in
                    WalkQuestionRow(question: q, answer: answer(q.id), words: told(q.id))
                }
            } header: {
                Text(form.name)
            } footer: {
                Text("\(Walkthrough.rule) What you write is kept as evidence under the dimensions the question looks at.")
            }
        }
    }

    private func answer(_ id: String) -> Binding<String> {
        Binding(get: { draft.answers[id] ?? "" }, set: { draft.answers[id] = $0 })
    }

    private func told(_ id: String) -> Binding<String> {
        Binding(get: { draft.words[id] ?? "" }, set: { draft.words[id] = $0 })
    }

    @ViewBuilder private var files: some View {
        if draft.files.count < Walkthrough.mostFiles {
            DocumentPickerSection(title: "Photos and files", document: $document,
                                  says: "A photo of the board or of work on a wall, or a PDF. Leave faces and student names out. It is kept with the visit.") { picked in
                keepFile(picked)
            }
        }
        Section {
            ForEach(draft.files) { f in
                Label(f.name, systemImage: f.seconds == nil ? "paperclip" : "waveform")
            }
            .onDelete { spots in
                for i in spots { OfflineStore.dropWalkFile(draft.files[i].id) }
                draft.files.remove(atOffsets: spots)
            }
            if draft.files.count < Walkthrough.mostFiles {
                Button { talking = true } label: { Label("Record a voice note", systemImage: "mic.circle") }
            }
        } footer: {
            Text(draft.files.isEmpty ? "Record your own voice after the lesson, not the class." : "Swipe a file to take it off.")
        }
    }

    // MARK: Once it is saved

    @ViewBuilder private func outcome(_ sent: AppModel.WalkSent) -> some View {
        Section {
            switch sent {
            case let .saved(_, left):
                Label("Saved. It is a draft only you can see.", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                ForEach(left, id: \.self) { why in
                    Label(why, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                }
            case .waiting:
                Label(Outbox.savedWords, systemImage: "clock.arrow.circlepath").foregroundStyle(Color.primary)
            case let .stopped(why):
                Label(why, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        }
        Section {
            if visit == nil {
                if case let .saved(id, _) = sent {
                    NavigationLink(value: Route.visitFeedback(id)) { Label("Write the feedback and share it", systemImage: "paperplane") }
                }
                Button { again() } label: { Label("Start another walkthrough", systemImage: "plus.circle") }
            }
        } footer: {
            if case .waiting = sent {
                Text("Open the visit under Visits once it is sent, to write the feedback and share it.")
            }
        }
    }

    // MARK: Steps

    private func load() async {
        guard !started, sent == nil else { return }
        let owner = model.me?.person
        do {
            if let visit {
                let found = VisitFeedback(json: try await Backend.shared.call(.elevate_observation, VisitFeedback.cardArgs(visit)))
                guard found.allowed, found.mayAdd else {
                    problem = found.reason ?? String(localized: "Only the person who made this visit adds to it.")
                    return
                }
                card = found
            } else {
                let (read, old) = try await model.walkKit()
                guard read.allowed else {
                    problem = read.reason
                    return
                }
                guard !read.people.isEmpty else {
                    problem = String(localized: "There is nobody here for you to visit.")
                    return
                }
                kit = read
                kept = old
            }
            problem = nil
        } catch {
            problem = Outbox.isOffline(error)
                ? String(localized: "There is no signal. Open this once with a signal, and after that a walkthrough can be written without one for three days.")
                : Assistant.message(error)
            return
        }
        opening = blank()
        draft = Walkthrough.Draft.decoded(OfflineStore.walkDraft(visit: visit), for: owner, observation: visit) ?? opening
        started = true
    }

    /// Kept on the phone after every change, so a call or a dead battery loses nothing.
    private func keep(_ now: Walkthrough.Draft) {
        guard started, sent == nil, now.owner != nil else { return }
        OfflineStore.setWalkDraft(now == opening ? nil : now.encoded, visit: visit)
    }

    /// Nothing written yet, but for what the visit's form already says.
    private func blank() -> Walkthrough.Draft {
        var next = Walkthrough.Draft(observation: visit, owner: model.me?.person)
        if let own = card?.form, card?.isDraft == true { next.fill(from: own) }
        return next
    }

    /// Another person may have another framework, and may not be this observer's to appraise.
    private func settle(_ person: String) {
        if !purposes.contains(draft.purpose) { draft.purpose = purposes.first ?? "Formative coaching" }
        let codes = Set((kit?.dimensions(for: person) ?? []).map(\.code))
        for i in draft.notes.indices { draft.notes[i].codes = draft.notes[i].codes.filter { codes.contains($0) } }
    }

    private func put(_ saved: Walkthrough.Note) {
        if let i = draft.notes.firstIndex(where: { $0.id == saved.id }) {
            draft.notes[i] = saved
        } else {
            draft.notes.append(saved)
        }
    }

    private func keepFile(_ picked: PickedDocument) {
        document = nil
        guard Walkthrough.takes(picked.ext) else {
            problem = String(localized: "Choose a PDF or a photo.")
            return
        }
        add(picked.data, name: picked.name, ext: picked.ext, seconds: nil)
    }

    private func keepVoice(_ take: VoiceRecorder.Take) {
        let time = Date().formatted(date: .omitted, time: .shortened)
        add(take.data, name: String(localized: "Voice note, \(time)"), ext: take.ext, seconds: take.seconds)
    }

    private func add(_ data: Data, name: String, ext: String, seconds: Int?) {
        let file = Walkthrough.LocalFile(client: draft.client, observation: visit, name: name, ext: ext, sha256: PhotoPrep.sha256(data),
                                         bytes: data.count, seconds: seconds)
        guard !draft.files.contains(where: { $0.sha256 == file.sha256 }) else { return }
        guard OfflineStore.keepWalkFile(data, id: file.id) else {
            problem = String(localized: "The phone could not keep that file. Make some room and add it again.")
            return
        }
        problem = nil
        draft.files.append(file)
    }

    private func save() async {
        if let first = draft.problem {
            problem = first
            return
        }
        busy = true
        defer { busy = false }
        let result = await model.sendWalk(draft, form: takesForm ? form : nil)
        if case let .stopped(why) = result {
            problem = why
            return
        }
        problem = nil
        withAnimation { sent = result }
    }

    private func discard() {
        for f in draft.files { OfflineStore.dropWalkFile(f.id) }
        OfflineStore.setWalkDraft(nil, visit: visit)
        opening = blank()
        draft = opening
        problem = nil
    }

    private func again() {
        opening = blank()
        draft = opening
        sent = nil
    }
}

// MARK: - One question of the district's form

private struct WalkQuestionRow: View {
    let question: Walkthrough.Question
    @Binding var answer: String
    @Binding var words: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question.label)
            if !question.codes.isEmpty {
                Text("Looks at \(question.codes.joined(separator: ", "))").font(.footnote).foregroundStyle(Color.secondary)
            }
            if question.inWords {
                TextField("Your answer", text: $words, axis: .vertical).lineLimit(2...6)
            } else {
                Picker("Answer", selection: $answer) {
                    Text("Not answered").tag("")
                    ForEach(question.answers, id: \.self) { Text($0).tag($0) }
                }
                .accessibilityLabel(question.ask)
                TextField("What you saw (optional)", text: $words, axis: .vertical).lineLimit(1...5)
            }
        }
    }
}

// MARK: - One note

private struct WalkNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let note: Walkthrough.Note
    let dimensions: [Walkthrough.Dimension]
    let saved: (Walkthrough.Note) -> Void

    @State private var words = ""
    @State private var source = "Direct observation"
    @State private var codes: Set<String> = []
    @State private var problem: String?
    @State private var opened = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What was seen or heard", text: $words, axis: .vertical).lineLimit(4...12)
                    Picker("Where it comes from", selection: $source) {
                        ForEach(Walkthrough.sources, id: \.self) { Text($0).tag($0) }
                    }
                } footer: {
                    Text("Never name a student: write \"a student\".")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                Section {
                    ForEach(dimensions) { d in
                        Toggle(d.label, isOn: on(d.code))
                    }
                    if dimensions.isEmpty {
                        Text("No dimensions to pick: this person has no open appraisal to take them from.").foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Dimensions it shows")
                }
            }
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Keep") { keep() } }
            }
            .privacySensitive()
            .interactiveDismissDisabled(words != note.body)
            .onAppear {
                guard !opened else { return }
                words = note.body
                source = note.source
                codes = Set(note.codes)
                opened = true
            }
        }
    }

    private func on(_ code: String) -> Binding<Bool> {
        Binding(get: { codes.contains(code) }, set: { yes in
            if yes { codes.insert(code) } else { codes.remove(code) }
        })
    }

    private func keep() {
        let picked = dimensions.map(\.code).filter { codes.contains($0) }
        let next = Walkthrough.Note(id: note.id, body: words, source: source, codes: picked, at: note.at)
        if let first = next.problem {
            problem = first
            return
        }
        saved(next)
        dismiss()
    }
}

// MARK: - A voice note

private struct WalkVoiceSheet: View {
    @Environment(\.dismiss) private var dismiss
    let keep: (VoiceRecorder.Take) -> Void

    @State private var recorder = VoiceRecorder()
    @State private var visitor = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if recorder.recording {
                        LabeledContent("Recording", value: FamilyApp.clock(recorder.elapsed)).monospacedDigit()
                        Button { recorder.stop() } label: { Label("Stop", systemImage: "stop.circle.fill") }.foregroundStyle(Color.red)
                    } else if let take = recorder.take {
                        LabeledContent("Your recording", value: FamilyApp.clock(take.seconds))
                        Button { recorder.play() } label: { Label("Listen to it", systemImage: "play.circle.fill") }
                        if !visitor { Button("Record it again") { Task { await recorder.start() } } }
                    } else if visitor {
                        Button { Task { await sample() } } label: { Label("Use our sample recording", systemImage: "waveform") }
                    } else {
                        Button { Task { await recorder.start() } } label: { Label("Record your voice", systemImage: "mic.circle.fill") }
                    }
                    if let said = recorder.problem {
                        Label(said, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                    }
                } footer: {
                    if visitor {
                        Text("The demo never records you. This is a computer's voice reading made-up words.")
                    } else {
                        Text("Up to three minutes. Speak your own notes after the lesson: don't record the class. It is shared with the visit, and nothing is written down from it unless you type it on the website.")
                    }
                }
            }
            .navigationTitle("Voice note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Keep") {
                        if let take = recorder.take { keep(take) }
                        dismiss()
                    }
                    .disabled(recorder.recording || recorder.take == nil)
                }
            }
            .privacySensitive()
            .interactiveDismissDisabled(recorder.recording || recorder.take != nil)
            .task { visitor = await Backend.shared.isVisitor() }
            .onDisappear { recorder.discard() }
        }
    }

    private func sample() async {
        let ours = Classroom.ClassFile(id: "sample", name: "Voice comment.wav", ext: "wav", sample: "/app/samples/class-voice-comment.wav")
        do {
            recorder.use(sample: try await Backend.shared.downloadClassFile(ours), seconds: 10)
        } catch {
            recorder.say(Assistant.message(error))
        }
    }
}

// MARK: - What a visit holds, on the visit's own screen

struct VisitEvidenceSections: View {
    let card: VisitFeedback
    let changed: () async -> Void

    var body: some View {
        if card.mayAdd {
            Section {
                NavigationLink(value: Route.walkthrough(card.id)) {
                    Label(card.isDraft ? "Add notes, the form, photos or a voice note" : "Add a note, a photo or a voice note", systemImage: "plus.circle")
                }
            }
        }
        if !card.seen.isEmpty {
            Section("Evidence") {
                ForEach(card.seen) { e in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.body)
                        if !e.detail.isEmpty { Text(e.detail).font(.footnote).foregroundStyle(Color.secondary) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if let form = card.form, !card.answered.isEmpty {
            Section {
                ForEach(card.answered) { q in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(q.ask).font(.subheadline).foregroundStyle(Color.secondary)
                        if !q.answer.isEmpty { Text(q.answer) }
                        if !q.words.isEmpty { Text(q.words) }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text(form.name)
            } footer: {
                Text(Walkthrough.rule)
            }
        }
        if !card.files.isEmpty {
            Section {
                ForEach(card.files) { f in VisitFileRow(file: f, mayRemove: card.mayShare, changed: changed) }
            } header: {
                Text("Files")
            } footer: {
                if card.mayShare { Text("Swipe a file to remove it. Once a visit is shared, its files are kept.") }
            }
        }
    }
}

/// One photo, paper or voice note: press to open it, swipe to remove it from a draft.
private struct VisitFileRow: View {
    let file: VisitFeedback.VisitFile
    let mayRemove: Bool
    let changed: () async -> Void
    @State private var preview: URL?
    @State private var problem: String?
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { Task { await open() } } label: {
                Label(file.name, systemImage: file.isVoice ? "waveform" : "paperclip")
            }
            .disabled(file.stored == nil)
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(Color.orange)
            }
        }
        .swipeActions {
            if mayRemove { Button("Remove", role: .destructive) { asking = true } }
        }
        .quickLookPreview($preview)
        .onChange(of: preview) { old, new in
            if new == nil, let old { try? FileManager.default.removeItem(at: old.deletingLastPathComponent()) }
        }
        .confirmationDialog("Remove this file?", isPresented: $asking, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { Task { await remove() } }
        } message: {
            Text("It is removed from the draft and from storage.")
        }
    }

    private func open() async {
        guard let stored = file.stored, let ext = stored.ext else { return }
        do {
            let data = try await Backend.shared.readStored(stored)
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let place = folder.appendingPathComponent(file.isVoice ? "Voice note" : "Visit file").appendingPathExtension(ext)
            try data.write(to: place, options: [.atomic, .completeFileProtection])
            problem = nil
            preview = place
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The stored file goes first, so a visit never says a file is gone while it is still there.
    private func remove() async {
        do {
            if let stored = file.stored, await !Backend.shared.isVisitor() {
                guard try await Backend.shared.removeStored(stored) else {
                    problem = String(localized: "That file could not be removed. Nothing changed. Try again in a moment.")
                    return
                }
            }
            let reply = try await Backend.shared.call(.elevate_visit_file_remove, VisitFeedback.removeFileArgs(file.id))
            problem = reply["allowed"]?.bool == false ? (reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.")) : nil
            await changed()
        } catch {
            problem = Assistant.message(error)
        }
    }
}
