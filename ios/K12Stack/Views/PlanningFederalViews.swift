import QuickLook
import SwiftUI
import K12StackCore

// Planning, federal programs and governance on the phone (0255). Plans, action steps, federal documentation and
// Board directives are decided on the to-do's own decision card; an objective's review and filing federal
// documentation have screens of their own here. Each step runs the stack's own function, which checks again who may.

// MARK: Files

/// The files filed with a record, each opened on the phone in a preview. A file with no stored copy (a sample record)
/// says so instead of pretending.
struct RecordFilesSection: View {
    let files: [RecordFile]
    var header: LocalizedStringKey = "Files"
    var footer: LocalizedStringKey? = nil

    @State private var opening: RecordFile?
    @State private var preview: URL?
    @State private var problem: String?

    var body: some View {
        Section {
            if files.isEmpty {
                Text("Nothing is filed yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(files) { file in
                Button {
                    Task { await open(file) }
                } label: {
                    HStack {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.title)
                                    .foregroundStyle(.primary)
                                if let words = file.words { Text(words).font(.footnote).foregroundStyle(.secondary) }
                                if !file.canOpen {
                                    Text("No copy of this file is stored in K12 Stack.")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                } else if let dated = file.datedOn {
                                    Text("Dated \(dated)")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        } icon: {
                            Image(systemName: file.ext == "pdf" ? "doc.richtext" : file.canOpen ? "photo" : "doc")
                        }
                        Spacer()
                        if opening == file { ProgressView() }
                    }
                }
                .disabled(!file.canOpen || opening != nil)
                .accessibilityHint(file.canOpen ? "Opens the file" : "")
            }
            if let problem {
                Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text(header)
        } footer: {
            if let footer { Text(footer) }
        }
        .quickLookPreview($preview)
        .onChange(of: preview) { old, new in
            // The copy on the phone lasts only while it is open.
            if new == nil, let old { try? FileManager.default.removeItem(at: old) }
        }
    }

    private func open(_ file: RecordFile) async {
        guard let path = file.path, let ext = file.ext else { return }
        opening = file
        defer { opening = nil }
        do {
            let data = try await Backend.shared.downloadDocument(path: path)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            problem = nil
            preview = url
        } catch {
            problem = String(localized: "That file could not be opened. \(Assistant.message(error))")
        }
    }
}

/// Who is on first, in the stack's own words.
struct WhoIsNextSection: View {
    let next: WhoIsNext

    var body: some View {
        Section {
            Label(next.text, systemImage: next.mine ? "person.fill.checkmark" : "person.fill.questionmark")
        } header: {
            Text("Who's on first")
        } footer: {
            if !next.who.isEmpty { Text(next.mine ? "It's yours." : "With \(next.who).") }
        }
    }
}

// MARK: An objective's review

struct PlanningReviewView: View {
    @Environment(AppModel.self) private var model
    let objective: String
    let window: String

    @State private var form: PlanningReviewForm?
    @State private var fields = PlanningReviewForm.Fields()
    @State private var nextReview = Date()
    @State private var hasNextReview = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var document: PickedDocument?
    @State private var title = ""
    @State private var outcome: UploadResult?

    var body: some View {
        Group {
            if let done {
                List {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
            } else if let form, form.allowed {
                editor(form)
            } else if let form {
                ContentUnavailableView("Can't open this review", systemImage: "chart.line.uptrend.xyaxis",
                                       description: Text(form.reason ?? "It may already be filed."))
            } else {
                ProgressView("Reading the review")
            }
        }
        .glassList()
        .navigationTitle(form?.windowName ?? String(localized: "Review"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func editor(_ form: PlanningReviewForm) -> some View {
        List {
            GlassRows {
                Section {
                    Text(form.statement)
                    LabeledContent("Plan", value: form.planTitle)
                    LabeledContent("Started at", value: form.show(form.baseline))
                    LabeledContent("Target", value: form.show(form.target))
                    LabeledContent("Expected by now", value: form.show(form.expected))
                    LabeledContent("Latest measure", value: form.show(form.actual))
                } header: {
                    Text("Objective")
                } footer: {
                    if let onTrack = form.onTrack { Text(onTrack) }
                }
                if let next = form.next { WhoIsNextSection(next: next) }
                Section {
                    Picker("Implementation", selection: $fields.implementation) {
                        Text("Choose").tag("")
                        ForEach(form.implementations, id: \.self) { Text($0).tag($0) }
                    }
                    TextField("Evidence the review rests on", text: $fields.evidence, axis: .vertical)
                        .lineLimit(2...5)
                    TextField("Obstacles", text: $fields.obstacles, axis: .vertical)
                        .lineLimit(1...4)
                    TextField("Corrective action", text: $fields.corrective, axis: .vertical)
                        .lineLimit(1...4)
                    TextField("Changes to the plan", text: $fields.changes, axis: .vertical)
                        .lineLimit(1...4)
                    Toggle("Set the next review date", isOn: $hasNextReview)
                    if hasNextReview {
                        DatePicker("Next review", selection: $nextReview, displayedComponents: .date)
                    }
                } header: {
                    Text("Your review")
                } footer: {
                    Text("Filing needs where implementation stands and the evidence. Once filed, it is part of the plan's record and is not edited.")
                }
                .disabled(!form.mayWrite || working)
                RecordFilesSection(files: form.files.map(\.file), header: "Files on this review")
                if form.mayWrite {
                    if !form.files.isEmpty {
                        Section("Take a file off") {
                            ForEach(form.files) { (item: PlanningReviewForm.ReviewFile) in
                                Button(role: .destructive) {
                                    Task { await remove(item) }
                                } label: {
                                    Label(item.file.title, systemImage: "minus.circle")
                                }
                                .disabled(working)
                            }
                        }
                    }
                    DocumentPickerSection(title: "Add a file", document: $document) { picked in
                        if title.isEmpty { title = picked.name }
                    }
                    if document != nil {
                        Section {
                            TextField("What the file is", text: $title)
                            Button {
                                Task { await attach() }
                            } label: {
                                if working { ProgressView() } else { Label("Add it to the review", systemImage: "tray.and.arrow.up") }
                            }
                            .disabled(working)
                        } footer: {
                            Text("Do not add a file that names a student.")
                        }
                    }
                    if let outcome { UploadOutcome(result: outcome) }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if form.mayWrite {
                    Section {
                        Button {
                            Task { await save(file: true) }
                        } label: {
                            Label("File the review", systemImage: "checkmark.seal")
                        }
                        .disabled(working || PlanningReviewForm.fileProblem(current) != nil)
                        Button {
                            Task { await save(file: false) }
                        } label: {
                            Label("Save the draft", systemImage: "square.and.arrow.down")
                        }
                        .disabled(working)
                    } footer: {
                        if let reason = PlanningReviewForm.fileProblem(current) { Text(reason) }
                    }
                }
            }
        }
    }

    private var current: PlanningReviewForm.Fields {
        var f = fields
        f.nextReviewOn = hasNextReview ? Self.day.string(from: nextReview) : ""
        return f
    }

    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private func load() async {
        do {
            let read = PlanningReviewForm(json: try await Backend.shared.call(.planning_review_form,
                                                                            PlanningReviewForm.formArgs(objective: objective, window: window)))
            fields = read.fields
            if let day = Self.day.date(from: read.fields.nextReviewOn) {
                nextReview = day
                hasNextReview = true
            }
            form = read
        } catch {
            form = PlanningReviewForm(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// The files change on the server at once; what is typed on this screen stays as it is.
    private func refreshFiles() async {
        guard let json = try? await Backend.shared.call(.planning_review_form,
                                                       PlanningReviewForm.formArgs(objective: objective, window: window)) else { return }
        form = PlanningReviewForm(json: json)
    }

    private func attach() async {
        guard let document else { return }
        working = true
        defer { working = false }
        let result = await model.attachReviewFile(objective: objective, window: window, title: title, document: document)
        outcome = result
        if result.allowed {
            self.document = nil
            title = ""
            await refreshFiles()
        }
    }

    private func remove(_ file: PlanningReviewForm.ReviewFile) async {
        working = true
        defer { working = false }
        problem = await model.act(.pf_remove_review_file, PlanningReviewForm.removeArgs(file))
        if problem == nil { await refreshFiles() }
    }

    private func save(file: Bool) async {
        working = true
        defer { working = false }
        problem = await model.act(.pf_save_review, PlanningReviewForm.saveArgs(objective: objective, window: window, fields: current, file: file))
        if problem == nil {
            withAnimation {
                done = file ? String(localized: "Filed. Planning and Accountability sees it with the plan.")
                            : String(localized: "Draft saved. File it when it's ready.")
            }
        }
    }
}

// MARK: Federal documentation

struct FederalEvidenceView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: FederalRequirement?
    @State private var document: PickedDocument?
    @State private var title = ""
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?
    @State private var outcome: UploadResult?
    @State private var done: String?

    var body: some View {
        Group {
            if let done {
                List {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
            } else if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open this requirement", systemImage: "checklist",
                                       description: Text(card.reason ?? "It may already be submitted."))
            } else {
                ProgressView("Reading the requirement")
            }
        }
        .glassList()
        .navigationTitle(card?.grantName ?? String(localized: "Federal programs"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: FederalRequirement) -> some View {
        List {
            GlassRows {
                Section {
                    Text(card.asks)
                    LabeledContent("Status", value: card.flag.map { "\(card.status), \($0.lowercased())" } ?? card.status)
                    if let due = card.dueOn { LabeledContent("Due", value: due) }
                    if let unit = card.unitName { LabeledContent("For", value: unit) }
                    if let citation = card.citation { LabeledContent("Citation", value: citation) }
                } header: {
                    Text(card.name)
                }
                if let note = card.returnNote {
                    Section {
                        Label(note, systemImage: "arrow.uturn.backward.circle")
                    } header: {
                        Text("What the reviewer asked for")
                    }
                }
                if let next = card.next { WhoIsNextSection(next: next) }
                RecordFilesSection(files: card.evidence, header: "Filed so far")
                if card.mayAttach {
                    DocumentPickerSection(title: "Add a file", document: $document) { picked in
                        if title.isEmpty { title = picked.name }
                    }
                    if document != nil {
                        Section {
                            TextField("What the file is", text: $title)
                            Button {
                                Task { await attach() }
                            } label: {
                                if working { ProgressView() } else { Label("File it", systemImage: "tray.and.arrow.up") }
                            }
                            .disabled(working)
                        }
                    }
                    if !card.myFiles.isEmpty {
                        Section {
                            ForEach(card.myFiles) { file in
                                Button {
                                    Task { await reuse(file) }
                                } label: {
                                    Label(file.title, systemImage: "doc.on.doc")
                                }
                                .disabled(working)
                            }
                        } header: {
                            Text("Or reuse a file you filed")
                        } footer: {
                            Text("The same file can answer more than one requirement in this grant.")
                        }
                    }
                }
                if let outcome { UploadOutcome(result: outcome) }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if card.maySubmit {
                    Section {
                        TextField("A note for the reviewer (optional)", text: $note, axis: .vertical)
                            .lineLimit(1...4)
                        Button {
                            Task { await submit() }
                        } label: {
                            Label("Submit for review", systemImage: "paperplane")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(working)
                    } footer: {
                        Text("Federal Programs reviews it and accepts it or returns it with what is missing. You're told either way.")
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            card = FederalRequirement(json: try await Backend.shared.call(.federal_requirement_card, FederalRequirement.cardArgs(id)))
        } catch {
            card = FederalRequirement(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    private func attach() async {
        guard let document else { return }
        working = true
        defer { working = false }
        let result = await model.attachFederalEvidence(requirement: id, title: title, document: document)
        outcome = result
        if result.allowed {
            self.document = nil
            title = ""
            await load()
        }
    }

    private func reuse(_ file: FederalRequirement.MyFile) async {
        working = true
        defer { working = false }
        problem = await model.act(.fp_attach_evidence, FederalRequirement.reuseArgs(id, file: file))
        if problem == nil { await load() }
    }

    private func submit() async {
        working = true
        defer { working = false }
        problem = await model.act(.fp_submit, FederalRequirement.submitArgs(id, note: note))
        if problem == nil {
            withAnimation { done = String(localized: "Submitted. Federal Programs reviews it next, and you're told when it's accepted or returned.") }
        }
    }
}
