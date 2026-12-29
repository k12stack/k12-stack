import K12StackCore
import SwiftUI

// The Project Management Stack on the phone (0284): the bond program's Overview, Projects, Change orders, Pay
// applications, RFIs and submittals, the monthly Board report and Funding, rebuilt for the phone. The readers answer
// only what the website shows the same person. Logging and answering an RFI, logging and reviewing a submittal, and
// adding a project run the stack's own functions, which check everything again. Certifying and approving a pay
// application open the Face ID card the phone already has. Payment, recording a bond sale and deciding a change order
// are done on the website.

private func capitalTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

private func capitalStatusColor(_ status: String) -> Color {
    switch status {
    case "Approved", "Paid", "Closed", "Answered", "Approved as noted", "Complete", "Final accepted": return Color.green
    case "Rejected", "Needs board approval", "Returned": return Color.red
    case "Pending approval", "Submitted", "Certified", "Open", "Revise and resubmit": return Color.orange
    default: return Color.secondary
    }
}

/// The loading, refusal and problem states every Projects screen shares.
private struct CapitalStates<Content: View>: View {
    let loaded: Bool
    let allowed: Bool
    let reason: String?
    let problem: String?
    let loading: String
    @ViewBuilder var content: Content

    var body: some View {
        if loaded && allowed {
            content
        } else if loaded {
            Section {
                Label(reason ?? ProjectsScreens.readFallback, systemImage: "lock.fill")
                    .foregroundStyle(.secondary)
            }
        } else if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        } else {
            Section { ProgressView(loading) }
        }
    }
}

private struct CapitalFigure: View {
    let label: String
    let value: String
    var detail: String? = nil
    var tone: String = ""

    var body: some View {
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).fontWeight(.semibold).foregroundStyle(tone.isEmpty ? Color.primary : capitalTone(tone))
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
        } label: {
            Text(label)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CapitalNextSteps: View {
    let sentences: [String]

    var body: some View {
        if !sentences.isEmpty {
            Section {
                ForEach(Array(sentences.enumerated()), id: \.offset) { _, sentence in
                    Label(sentence, systemImage: "arrow.right.circle")
                }
            } header: {
                Text("What's next")
            }
        }
    }
}

/// The files on a question, a submittal or a pay application, and adding one (0783). The contractor's are here too.
private struct CapitalFilesSection: View {
    let about: String
    let ref: String
    let files: [RecordFile]
    let mayAdd: Bool
    @State private var added: [RecordFile] = []
    @State private var adding = false

    var body: some View {
        Group {
            RecordFilesSection(files: files + added, header: "Files")
            if mayAdd {
                Section {
                    Button {
                        adding = true
                    } label: {
                        Label("Add a file", systemImage: "paperclip")
                    }
                }
            }
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                CapitalFileForm(about: about, ref: ref) { file in
                    added.append(file)
                    adding = false
                }
            }
        }
    }
}

private struct CapitalFileForm: View {
    let about: String
    let ref: String
    let done: (RecordFile) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var document: PickedDocument?
    @State private var caption = ""
    @State private var problem: String?
    @State private var sending = false

    var body: some View {
        List {
            GlassRows {
                DocumentPickerSection(title: "The file", document: $document, office: true, says: "The file is kept with the project. The contractor on the contract can open it too.") { _ in }
                Section { TextField("What it is", text: $caption) }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
            }
        }
        .glassList()
        .navigationTitle("Add a file to \(ref)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Add it") { Task { await send() } }
                    .disabled(sending || document == nil)
            }
        }
    }

    private func send() async {
        guard let document else { return }
        sending = true
        defer { sending = false }
        do {
            let stored = try await model.storeDocument(document)
            let path = try await Backend.shared.call(.document_upload_path, stored.pathArgs)
            let place: JSONValue = path.string.map { JSONValue.string($0) } ?? JSONValue.null
            let filed = try await Backend.shared.call(.file_document, .object([
                "p_title": .string(document.name), "p_kind": .string("project_file"), "p_sha256": .string(stored.sha256),
                "p_storage_path": place, "p_links": .array([]),
            ]))
            if let refused = SafetyScreens.refusal(filed) { problem = refused; return }
            guard let id = filed["id"]?.string else { problem = "K12 Stack did not file the document."; return }
            let reply = try await Backend.shared.call(.add_project_file, ProjectsScreens.fileArgs(about: about, ref: ref, document: id, caption: caption))
            if let refused = SafetyScreens.refusal(reply) { problem = refused; return }
            let title: String = caption.isEmpty ? document.name : caption
            done(RecordFile(title: title, path: path.string))
        } catch UploadProblem.said(let words) {
            problem = words
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalSaved: View {
    let words: String?

    var body: some View {
        if let words {
            Section { Label(words, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
    }
}

// MARK: - Overview

struct CapitalOverviewView: View {
    @State private var overview: ProjectsScreens.Overview?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: overview != nil, allowed: overview?.allowed ?? false, reason: overview?.reason,
                              problem: problem, loading: "Loading the bond program") {
                    if let overview { content(overview) }
                }
            }
        }
        .glassList()
        .navigationTitle("Bond program")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ o: ProjectsScreens.Overview) -> some View {
        Section {
            CapitalFigure(label: "Authorized by voters", value: ProjectsScreens.big(o.authorized))
            CapitalFigure(label: "Bonds sold", value: ProjectsScreens.big(o.sold), detail: "\(o.soldPercent)% of authorization")
            CapitalFigure(label: "Budgeted to projects", value: ProjectsScreens.big(o.budgeted))
            CapitalFigure(label: "Committed", value: ProjectsScreens.big(o.committed), detail: "\(o.committedPercent)% of budgets")
            CapitalFigure(label: "Spent", value: ProjectsScreens.big(o.spent), detail: "\(o.spentPercent)% of budgets", tone: "ok")
        } footer: {
            Text("From what voters authorized to what is spent. Bond money stays with the proposition it was approved for.")
        }
        CapitalNextSteps(sentences: o.waiting.sentences)
        Section {
            ForEach(o.propositions) { p in
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).fontWeight(.semibold)
                    Text("Authorized \(ProjectsScreens.big(p.authorized)) · sold \(ProjectsScreens.big(p.sold)) · budgeted \(ProjectsScreens.big(p.budgeted))")
                        .font(.footnote)
                    Text("Committed \(ProjectsScreens.big(p.committed)) · spent \(ProjectsScreens.big(p.spent)), \(p.spentOfAuthorized)% of authorized")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ProgressView(value: min(max(p.spent, 0), max(p.authorized, 1)), total: max(p.authorized, 1))
                        .accessibilityHidden(true)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "projects", screen: "Overview", records: ListDownload.records(o.propositions))
        } header: {
            Text("By proposition")
        }
        Section {
            if o.projects.isEmpty {
                Text("No projects are set up yet.").foregroundStyle(.secondary)
            }
            ForEach(o.projects) { project in
                NavigationLink {
                    CapitalProjectView(id: project.id)
                } label: {
                    CapitalProjectRow(project: project)
                }
            }
            ShareListButton(stack: "projects", screen: "Overview", records: ListDownload.records(o.projects))
        } header: {
            Text("Projects")
        }
    }

    private func load() async {
        do {
            overview = ProjectsScreens.Overview(json: try await Backend.shared.call(.capital_app_overview, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalProjectRow: View {
    let project: ProjectsScreens.Project

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(project.id) · \(project.name)").fontWeight(.semibold)
            Text(project.line).font(.footnote)
            Text("Budget \(ProjectsScreens.big(project.budget)) · spent \(ProjectsScreens.big(project.spent))")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if let done = project.substantialCompletion {
                Text("Substantial completion \(ProjectsScreens.day(done))").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Projects

struct CapitalProjectsView: View {
    @State private var list: ProjectsScreens.ProjectList?
    @State private var problem: String?
    @State private var adding = false
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: list != nil, allowed: list?.allowed ?? false, reason: list?.reason,
                              problem: problem, loading: "Loading projects") {
                    if let list { content(list) }
                }
            }
        }
        .glassList()
        .navigationTitle("Projects")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            if let list {
                NavigationStack {
                    CapitalProjectForm(list: list) { words in
                        note = words
                        adding = false
                        Task { await load() }
                    }
                }
            }
        }
    }

    @ViewBuilder private func content(_ list: ProjectsScreens.ProjectList) -> some View {
        Section {
            Text("Open a project for its budget by cost code, contracts, change orders, pay applications, RFIs and submittals.")
                .font(.footnote)
            if list.mayAdd {
                Button {
                    adding = true
                } label: {
                    Label("Add a project", systemImage: "plus.circle")
                }
            }
        }
        CapitalSaved(words: note)
        if list.projects.isEmpty {
            Section { Text("No projects are set up yet.").foregroundStyle(.secondary) }
        }
        ForEach(list.byPhase) { group in
            Section {
                ForEach(group.projects) { project in
                    NavigationLink {
                        CapitalProjectView(id: project.id)
                    } label: {
                        CapitalProjectRow(project: project)
                    }
                }
                ShareListButton(stack: "projects", screen: "Projects", records: ListDownload.records(group.projects))
            } header: {
                Text(group.phase)
            }
        }
    }

    private func load() async {
        do {
            list = ProjectsScreens.ProjectList(json: try await Backend.shared.call(.capital_app_projects, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalProjectForm: View {
    let list: ProjectsScreens.ProjectList
    let onDone: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ProjectsScreens.ProjectDraft
    @State private var hasStart = false
    @State private var start = Date()
    @State private var hasEnd = false
    @State private var end = Date()
    @State private var problem: String?
    @State private var working = false

    init(list: ProjectsScreens.ProjectList, onDone: @escaping (String) -> Void) {
        self.list = list
        self.onDone = onDone
        _draft = State(initialValue: ProjectsScreens.ProjectDraft(list: list))
    }

    private var current: ProjectsScreens.ProjectDraft {
        var d = draft
        d.starts = hasStart ? UploadDates.iso(start) : nil
        d.substantialCompletion = hasEnd ? UploadDates.iso(end) : nil
        return d
    }

    var body: some View {
        Form {
            Section {
                Picker("Program", selection: $draft.program) {
                    Text("Choose one").tag("")
                    ForEach(list.programs) { p in Text(p.label).tag(p.id) }
                }
                TextField("Name", text: $draft.name)
                Picker("Campus", selection: $draft.campus) {
                    Text("Choose one").tag("")
                    ForEach(list.campuses) { c in Text(c.label).tag(c.id) }
                }
                Picker("Delivery method", selection: $draft.deliveryMethod) {
                    Text("Choose one").tag("")
                    ForEach(list.deliveryMethods, id: \.self) { m in Text(m).tag(m) }
                }
            } footer: {
                Text("Delivery methods are the ones Gov't Code 2269 allows, as the district set them.")
            }
            Section {
                Toggle("Start date", isOn: $hasStart)
                if hasStart { DatePicker("Starts", selection: $start, displayedComponents: .date) }
                Toggle("Substantial completion", isOn: $hasEnd)
                if hasEnd { DatePicker("Substantial completion", selection: $end, displayedComponents: .date) }
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text("Save the project") }
                }
                .disabled(working || current.args == nil)
            } footer: {
                Text(current.problem ?? "The project starts in Planning. Its budget is set on the website, from the Board-approved amounts.")
            }
        }
        .navigationTitle("Add a project")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
    }

    private func save() async {
        guard let args = current.args else { return }
        working = true
        defer { working = false }
        do {
            let result = ProjectsScreens.saved(try await Backend.shared.call(.save_capital_project, args), done: "saved.")
            if result.ok { onDone(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - One project

struct CapitalProjectView: View {
    let id: String
    @State private var card: ProjectsScreens.ProjectCard?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: card != nil, allowed: card?.allowed ?? false, reason: card?.reason,
                              problem: problem, loading: "Loading the project") {
                    if let card, let project = card.project { content(card, project) }
                }
            }
        }
        .glassList()
        .navigationTitle(card?.project?.name ?? id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ card: ProjectsScreens.ProjectCard, _ project: ProjectsScreens.Project) -> some View {
        Section {
            LabeledContent("Project", value: project.id)
            if !project.location.isEmpty { LabeledContent("Campus", value: project.location) }
            if !project.deliveryMethod.isEmpty { LabeledContent("Delivery", value: project.deliveryMethod) }
            if let manager = project.manager { LabeledContent("Managed by", value: manager) }
            if let done = project.substantialCompletion {
                LabeledContent("Substantial completion", value: ProjectsScreens.day(done))
            }
            HStack(spacing: 6) {
                ForEach(ProjectsScreens.phases, id: \.self) { phase in
                    CapitalPhaseDot(phase: phase, state: ProjectsScreens.phaseState(phase, current: project.phase))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Phase: \(project.phase)")
        }
        Section {
            CapitalFigure(label: "Budget", value: ProjectsScreens.dollars(project.budget))
            CapitalFigure(label: "Committed", value: ProjectsScreens.dollars(project.committed), detail: "\(project.committedPercent)% of budget")
            CapitalFigure(label: "Spent", value: ProjectsScreens.dollars(project.spent), detail: "\(project.spentPercent)% of budget")
            CapitalFigure(label: "Uncommitted", value: ProjectsScreens.dollars(project.uncommitted), tone: "ok")
        } footer: {
            Text("Transfers between cost codes, commitments and capital requisitions are entered on the website.")
        }
        CapitalNextSteps(sentences: card.nextSteps)
        Group {
            Section {
                ForEach(card.lines) { line in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(line.costCode) \(line.codeName)").fontWeight(.semibold)
                        Text("\(line.fund) · budget \(ProjectsScreens.dollars(line.budget))").font(.footnote)
                        Text("Committed \(ProjectsScreens.dollars(line.committed)) · spent \(ProjectsScreens.dollars(line.spent)) · \(ProjectsScreens.dollars(line.uncommitted)) uncommitted")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Budget by cost code and funding source")
            }
            if !card.contracts.isEmpty {
                Section {
                    ForEach(card.contracts) { contract in
                        NavigationLink {
                            CapitalContractView(contract: contract)
                        } label: {
                            CapitalContractRow(contract: contract)
                        }
                    }
                } header: {
                    Text("Contracts")
                }
            }
            if !card.changeOrders.isEmpty {
                Section {
                    ForEach(card.changeOrders) { co in
                        NavigationLink {
                            CapitalChangeOrderView(co: co)
                        } label: {
                            CapitalChangeOrderRow(co: co, showProject: false)
                        }
                    }
                } header: {
                    Text("Change orders")
                }
            }
            if !card.payApps.isEmpty {
                Section {
                    ForEach(card.payApps) { pa in
                        NavigationLink {
                            CapitalPayAppView(pa: pa)
                        } label: {
                            CapitalPayAppRow(pa: pa, showProject: false)
                        }
                    }
                } header: {
                    Text("Pay applications")
                }
            }
            if !card.rfis.isEmpty {
                Section {
                    ForEach(card.rfis) { rfi in
                        NavigationLink {
                            CapitalRFIView(rfi: rfi, reload: { await load() })
                        } label: {
                            CapitalRFIRow(rfi: rfi)
                        }
                    }
                } header: {
                    Text("RFIs")
                }
            }
            if !card.submittals.isEmpty {
                Section {
                    ForEach(card.submittals) { sub in
                        NavigationLink {
                            CapitalSubmittalView(submittal: sub, reviews: [], reload: { await load() })
                        } label: {
                            CapitalSubmittalRow(submittal: sub)
                        }
                    }
                } header: {
                    Text("Submittals")
                }
            }
        }
        Group {
            CapitalEntries(title: "Commitments", entries: card.commitments, empty: "No commitments yet.")
            CapitalEntries(title: "Budget history", entries: card.history, empty: "No budget changes yet.")
            CapitalEntries(title: "Spending posted", entries: card.spending, empty: "Nothing spent yet.")
        }
    }

    private func load() async {
        do {
            card = ProjectsScreens.ProjectCard(json: try await Backend.shared.call(.capital_app_project, ProjectsScreens.projectArgs(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalPhaseDot: View {
    let phase: String
    let state: String

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .foregroundStyle(color)
            Text(phase).font(.caption2).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    private var symbol: String {
        switch state {
        case "done": return "checkmark.circle.fill"
        case "now": return "circle.inset.filled"
        default: return "circle"
        }
    }

    private var color: Color {
        switch state {
        case "done": return Color.green
        case "now": return Color.accentColor
        default: return Color.secondary
        }
    }
}

private struct CapitalEntries: View {
    let title: String
    let entries: [ProjectsScreens.Entry]
    let empty: String

    var body: some View {
        Section {
            if entries.isEmpty {
                Text(empty).foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.title).fontWeight(.semibold)
                        if !entry.detail.isEmpty {
                            Text(entry.detail).font(.footnote).foregroundStyle(.secondary)
                        }
                        if let on = entry.on {
                            Text(ProjectsScreens.day(on)).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(ProjectsScreens.dollars(entry.amount)).font(.footnote)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text(title)
        }
    }
}

// MARK: - Contracts

private struct CapitalContractRow: View {
    let contract: ProjectsScreens.Contract

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(contract.id) · \(contract.vendor)").fontWeight(.semibold)
            Text("\(contract.kind) · \(contract.status)").font(.footnote).foregroundStyle(capitalStatusColor(contract.status))
            Text("Revised \(ProjectsScreens.dollars(contract.revised)) · billed \(Int(contract.percentComplete))%")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CapitalContractView: View {
    let contract: ProjectsScreens.Contract

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Contract", value: "\(contract.contractKey) · \(contract.kind)")
                    LabeledContent("Status") { Text(contract.status).foregroundStyle(capitalStatusColor(contract.status)) }
                    CapitalFigure(label: "Original", value: ProjectsScreens.dollars(contract.original))
                    CapitalFigure(label: "Approved changes", value: ProjectsScreens.dollars(contract.approvedChanges))
                    if contract.pendingChanges != 0 {
                        CapitalFigure(label: "Changes waiting", value: ProjectsScreens.dollars(contract.pendingChanges), tone: "warn")
                    }
                    CapitalFigure(label: "Revised", value: ProjectsScreens.dollars(contract.revised))
                    CapitalFigure(label: "Billed to date", value: ProjectsScreens.dollars(contract.billed), detail: "\(Int(contract.percentComplete))% complete")
                    CapitalFigure(label: "Retainage held", value: ProjectsScreens.dollars(contract.retainageHeld),
                                  detail: String(format: "%.0f%% held", contract.retainagePercent))
                    CapitalFigure(label: "Paid", value: ProjectsScreens.dollars(contract.paid))
                } footer: {
                    Text(contract.capWords).foregroundStyle(contract.capTone.isEmpty ? Color.secondary : capitalTone(contract.capTone))
                }
                if !contract.lines.isEmpty {
                    Section {
                        ForEach(contract.lines) { line in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(line.line). \(line.description)").fontWeight(.semibold)
                                Text("Scheduled \(ProjectsScreens.dollars(line.scheduled)) · billed \(ProjectsScreens.dollars(line.billed))")
                                    .font(.footnote)
                                if line.scheduled > 0 {
                                    ProgressView(value: min(max(line.billed, 0), line.scheduled), total: line.scheduled)
                                        .accessibilityHidden(true)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Schedule of values")
                    }
                }
                Section {
                    Text("Marking substantial completion, accepting the work and releasing retainage are done on the website. Releasing retainage sends money out.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .glassList()
        .navigationTitle(contract.id)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Change orders

struct CapitalChangeOrdersView: View {
    @State private var board: ProjectsScreens.ChangeOrderBoard?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: board != nil, allowed: board?.allowed ?? false, reason: board?.reason,
                              problem: problem, loading: "Loading change orders") {
                    if let board { content(board) }
                }
            }
        }
        .glassList()
        .navigationTitle("Change orders")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ board: ProjectsScreens.ChangeOrderBoard) -> some View {
        Section {
            CapitalFigure(label: "Waiting for approval", value: "\(board.waiting)", detail: ProjectsScreens.dollars(board.waitingAmount),
                          tone: board.waiting > 0 ? "warn" : "")
            CapitalFigure(label: "Needs the Board", value: "\(board.needsBoard)", tone: board.needsBoard > 0 ? "bad" : "")
            CapitalFigure(label: "Approved", value: "\(board.approved)", detail: "Net \(ProjectsScreens.dollars(board.approvedAmount))")
        } footer: {
            Text(ProjectsScreens.changeOrderRule)
        }
        Section {
            if board.changeOrders.isEmpty {
                Text("No change orders yet.").foregroundStyle(.secondary)
            }
            ForEach(board.waitingFirst) { co in
                NavigationLink {
                    CapitalChangeOrderView(co: co)
                } label: {
                    CapitalChangeOrderRow(co: co, showProject: true)
                }
            }
            ShareListButton(stack: "projects", screen: "Change orders", records: ListDownload.records(board.waitingFirst))
        } header: {
            Text("Change orders, waiting first")
        } footer: {
            Text(ProjectsScreens.changeOrderDecideWords)
        }
        if !board.contracts.isEmpty {
            Section {
                ForEach(board.contracts) { contract in
                    NavigationLink {
                        CapitalContractView(contract: contract)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(contract.id) · \(contract.vendor)").fontWeight(.semibold)
                            Text("Approved \(ProjectsScreens.dollars(contract.approvedChanges)) · waiting \(ProjectsScreens.dollars(contract.pendingChanges))")
                                .font(.footnote)
                            Text(contract.capWords).font(.footnote)
                                .foregroundStyle(contract.capTone.isEmpty ? Color.secondary : capitalTone(contract.capTone))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("By contract, against the 25 percent rule")
            }
        }
    }

    private func load() async {
        do {
            board = ProjectsScreens.ChangeOrderBoard(json: try await Backend.shared.call(.capital_app_change_orders, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalChangeOrderRow: View {
    let co: ProjectsScreens.ChangeOrder
    let showProject: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("\(co.id) · \(co.title)").fontWeight(.semibold)
                Spacer()
                Text(co.amountWords).font(.footnote)
            }
            if showProject && !co.projectName.isEmpty {
                Text(co.projectName).font(.footnote)
            }
            Text(co.status).font(.footnote).foregroundStyle(capitalStatusColor(co.status))
            if co.waiting {
                Text(co.next).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CapitalChangeOrderView: View {
    let co: ProjectsScreens.ChangeOrder

    var body: some View {
        List {
            GlassRows {
                Section {
                    Label(co.next, systemImage: co.waiting ? "hourglass" : "checkmark.circle")
                        .foregroundStyle(capitalTone(co.tone))
                    if let told = co.told {
                        Label(told, systemImage: "envelope")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Where it stands")
                } footer: {
                    if co.waiting { Text(ProjectsScreens.changeOrderDecideWords) }
                }
                Section {
                    Group {
                        LabeledContent("Change order", value: "#\(co.number) on \(co.cc)")
                        if !co.projectName.isEmpty { LabeledContent("Project", value: co.projectName) }
                        if !co.vendor.isEmpty { LabeledContent("Contractor", value: co.vendor) }
                        LabeledContent("Amount", value: co.amountWords)
                        if co.days != 0 { LabeledContent("Days added", value: "\(co.days)") }
                        LabeledContent("Reason", value: co.reason)
                    }
                    if let code = co.costCode { LabeledContent("Cost code", value: code) }
                    if let fund = co.fund { LabeledContent("Fund", value: fund) }
                    LabeledContent("Status") { Text(co.status).foregroundStyle(capitalStatusColor(co.status)) }
                    if let board = co.boardAction { LabeledContent("Board action", value: board) }
                    if let by = co.enteredBy { LabeledContent("Entered by", value: "\(by), \(ProjectsScreens.day(co.enteredOn))") }
                    if let by = co.decidedBy { LabeledContent("Decided by", value: "\(by), \(ProjectsScreens.day(co.decidedOn))") }
                }
                if let description = co.description {
                    Section { Text(description) } header: { Text("Description") }
                }
                if let note = co.note {
                    Section { Text(note) } header: { Text("Note") }
                }
            }
        }
        .glassList()
        .navigationTitle(co.id)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Pay applications

struct CapitalPayAppsView: View {
    @State private var board: ProjectsScreens.PayAppBoard?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: board != nil, allowed: board?.allowed ?? false, reason: board?.reason,
                              problem: problem, loading: "Loading pay applications") {
                    if let board { content(board) }
                }
            }
        }
        .glassList()
        .navigationTitle("Pay applications")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ board: ProjectsScreens.PayAppBoard) -> some View {
        Section {
            CapitalFigure(label: "To certify", value: "\(board.toCertify)", tone: board.toCertify > 0 ? "warn" : "")
            CapitalFigure(label: "To approve", value: "\(board.toApprove)", tone: board.toApprove > 0 ? "warn" : "")
            CapitalFigure(label: "In Accounts Payable", value: "\(board.inAP)", detail: ProjectsScreens.dollars(board.inAPAmount))
            CapitalFigure(label: "Past the prompt-pay date", value: "\(board.pastDue)", tone: board.pastDue > 0 ? "bad" : "ok")
            CapitalFigure(label: "Retainage held", value: ProjectsScreens.dollars(board.retainageHeld))
        } footer: {
            Text(ProjectsScreens.payAppRule)
        }
        Section {
            if board.payApps.isEmpty {
                Text("No pay applications yet.").foregroundStyle(.secondary)
            }
            ForEach(board.mineFirst) { pa in
                NavigationLink {
                    CapitalPayAppView(pa: pa)
                } label: {
                    CapitalPayAppRow(pa: pa, showProject: true)
                }
            }
            ShareListButton(stack: "projects", screen: "Pay applications", records: ListDownload.records(board.mineFirst))
        } header: {
            Text("Yours to decide first, then the rest")
        } footer: {
            Text(ProjectsScreens.paymentOnWebsite)
        }
        if board.mayEnter && !board.openContracts.isEmpty {
            Section {
                ForEach(board.openContracts) { contract in
                    NavigationLink(value: Route.payApp(contract.id)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(contract.id) · \(contract.vendor)").fontWeight(.semibold)
                            Text("Billed \(Int(contract.percentComplete))% of \(ProjectsScreens.dollars(contract.revised))")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Enter a contractor's pay application")
            } footer: {
                Text("Add the contractor's application and check the lines. It goes to a construction manager to certify.")
            }
        }
        if !board.contracts.isEmpty {
            Section {
                ForEach(board.contracts) { contract in
                    NavigationLink {
                        CapitalContractView(contract: contract)
                    } label: {
                        CapitalContractRow(contract: contract)
                    }
                }
            } header: {
                Text("Contracts")
            }
        }
    }

    private func load() async {
        do {
            board = ProjectsScreens.PayAppBoard(json: try await Backend.shared.call(.capital_app_pay_apps, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalPayAppRow: View {
    let pa: ProjectsScreens.PayApp
    let showProject: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("\(pa.id) · \(pa.vendor)").fontWeight(.semibold)
                Spacer()
                Text(ProjectsScreens.dollars(pa.amountDue, cents: true)).font(.footnote)
            }
            if showProject && !pa.projectName.isEmpty {
                Text(pa.projectName).font(.footnote)
            }
            HStack {
                Text(pa.status).foregroundStyle(capitalStatusColor(pa.status))
                if let prompt = pa.promptPay {
                    Text("· \(prompt)").foregroundStyle(pa.promptTone.isEmpty ? Color.secondary : capitalTone(pa.promptTone))
                }
            }
            .font(.footnote)
            if let label = pa.decideLabel {
                Label("\(label): it's your step", systemImage: "faceid")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CapitalPayAppView: View {
    let pa: ProjectsScreens.PayApp

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(pa.next)
                    if let told = pa.told {
                        Label(told, systemImage: "envelope")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                    if let item = pa.decide, let label = pa.decideLabel {
                        NavigationLink(value: Route.decide(item)) {
                            Label(label, systemImage: "faceid")
                                .font(.headline)
                        }
                    }
                } header: {
                    Text("Who's on first")
                } footer: {
                    if pa.decide != nil {
                        Text("The checks run first, then you confirm with Face ID. Returning it needs no Face ID.")
                    } else if pa.status == "Approved" {
                        Text(ProjectsScreens.paymentOnWebsite)
                    }
                }
                Section {
                    LabeledContent("Pay application", value: "#\(pa.number) · \(pa.kind)")
                    if !pa.projectName.isEmpty { LabeledContent("Project", value: pa.projectName) }
                    if !pa.vendor.isEmpty { LabeledContent("Contractor", value: pa.vendor) }
                    LabeledContent("Contract", value: pa.cc)
                    if let period = pa.periodTo { LabeledContent("Period to", value: ProjectsScreens.day(period)) }
                    if pa.isProgress {
                        LabeledContent("Work to date", value: ProjectsScreens.dollars(pa.workToDate + pa.storedToDate))
                        LabeledContent("Retainage", value: ProjectsScreens.dollars(pa.retainageToDate))
                    }
                    LabeledContent("Amount due", value: ProjectsScreens.dollars(pa.amountDue, cents: true))
                    LabeledContent("Status") { Text(pa.status).foregroundStyle(capitalStatusColor(pa.status)) }
                    if let invoice = pa.invoice {
                        LabeledContent("Invoice", value: [invoice, pa.invoiceStatus].compactMap { $0 }.joined(separator: ", "))
                    }
                    if let prompt = pa.promptPay {
                        LabeledContent("Prompt pay") {
                            Text(prompt).foregroundStyle(pa.promptTone.isEmpty ? Color.primary : capitalTone(pa.promptTone))
                        }
                    }
                } footer: {
                    Text("Prompt payment: Gov't Code 2251.021.")
                }
                Section {
                    if let by = pa.enteredBy { LabeledContent("Entered by", value: by) }
                    if let by = pa.certifiedBy { LabeledContent("Certified by", value: by) }
                    if let by = pa.approvedBy { LabeledContent("Approved by", value: by) }
                } header: {
                    Text("Who did each step")
                }
                if let note = pa.note {
                    Section { Text(note) } header: { Text("Note") }
                }
                CapitalFilesSection(about: "pay_app", ref: pa.id, files: pa.files, mayAdd: pa.mayAdd)
            }
        }
        .glassList()
        .navigationTitle(pa.id)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - RFIs and submittals

struct CapitalRFIsView: View {
    @State private var board: ProjectsScreens.RFIBoard?
    @State private var problem: String?
    @State private var newRFI = false
    @State private var newSubmittal = false
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: board != nil, allowed: board?.allowed ?? false, reason: board?.reason,
                              problem: problem, loading: "Loading RFIs and submittals") {
                    if let board { content(board) }
                }
            }
        }
        .glassList()
        .navigationTitle("RFIs and submittals")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $newRFI) {
            if let board {
                NavigationStack {
                    CapitalRFIForm(board: board) { words in
                        note = words
                        newRFI = false
                        Task { await load() }
                    }
                }
            }
        }
        .sheet(isPresented: $newSubmittal) {
            if let board {
                NavigationStack {
                    CapitalSubmittalForm(board: board) { words in
                        note = words
                        newSubmittal = false
                        Task { await load() }
                    }
                }
            }
        }
    }

    @ViewBuilder private func content(_ board: ProjectsScreens.RFIBoard) -> some View {
        Section {
            CapitalFigure(label: "Open RFIs", value: "\(board.openRFIs)")
            CapitalFigure(label: "RFIs past due", value: "\(board.overdueRFIs)", tone: board.overdueRFIs > 0 ? "bad" : "ok")
            CapitalFigure(label: "Submittals in review", value: "\(board.inReview)")
            CapitalFigure(label: "Back with the contractor", value: "\(board.returned)", tone: board.returned > 0 ? "warn" : "")
        } footer: {
            Text("Questions to the design team and the contractor's product submittals, with who has the ball and when it is due.")
        }
        if board.mayLog {
            Section {
                Button {
                    newRFI = true
                } label: {
                    Label("Log an RFI", systemImage: "questionmark.bubble")
                }
                Button {
                    newSubmittal = true
                } label: {
                    Label("Log a submittal", systemImage: "doc.badge.plus")
                }
            }
        }
        CapitalSaved(words: note)
        Section {
            if board.rfis.isEmpty {
                Text("No RFIs yet.").foregroundStyle(.secondary)
            }
            ForEach(board.rfisInOrder) { rfi in
                NavigationLink {
                    CapitalRFIView(rfi: rfi, reload: { await load() })
                } label: {
                    CapitalRFIRow(rfi: rfi)
                }
            }
            ShareListButton(stack: "projects", screen: "RFIs and submittals", records: ListDownload.records(board.rfisInOrder))
        } header: {
            Text("RFIs, past due first")
        }
        Section {
            if board.submittals.isEmpty {
                Text("No submittals yet.").foregroundStyle(.secondary)
            }
            ForEach(board.submittalsInOrder) { sub in
                NavigationLink {
                    CapitalSubmittalView(submittal: sub, reviews: board.reviews, reload: { await load() })
                } label: {
                    CapitalSubmittalRow(submittal: sub)
                }
            }
            ShareListButton(stack: "projects", screen: "RFIs and submittals", records: ListDownload.records(board.submittalsInOrder))
        } header: {
            Text("Submittals, past due first")
        }
    }

    private func load() async {
        do {
            board = ProjectsScreens.RFIBoard(json: try await Backend.shared.call(.capital_app_rfis, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalRFIRow: View {
    let rfi: ProjectsScreens.RFI

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(rfi.id) · \(rfi.subject)").fontWeight(.semibold)
            if !rfi.projectName.isEmpty { Text(rfi.projectName).font(.footnote) }
            Text(rfi.next).font(.footnote).foregroundStyle(rfi.overdue ? Color.red : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CapitalSubmittalRow: View {
    let submittal: ProjectsScreens.Submittal

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(submittal.spec) · \(submittal.title)").fontWeight(.semibold)
            Text(revisionWords).font(.footnote)
            Text(submittal.next).font(.footnote).foregroundStyle(submittal.overdue ? Color.red : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var revisionWords: String {
        let rev = submittal.revision > 0 ? ", revision \(submittal.revision)" : ""
        return "\(submittal.id)\(rev) · \(submittal.status)"
    }
}

private struct CapitalRFIView: View {
    let rfi: ProjectsScreens.RFI
    let reload: @MainActor () async -> Void
    @State private var answer = ""
    @State private var close = false
    @State private var checking: (card: CheckCard, decision: Decision)?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(rfi.next).foregroundStyle(rfi.overdue ? Color.red : Color.primary)
                    if let told = rfi.told {
                        Label(told, systemImage: "envelope")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Who has the ball")
                }
                Section {
                    LabeledContent("Project", value: rfi.projectName)
                    LabeledContent("Status") { Text(rfi.status).foregroundStyle(capitalStatusColor(rfi.status)) }
                    if let due = rfi.dueOn { LabeledContent("Answer needed by", value: ProjectsScreens.day(due)) }
                    if let impacts = rfi.impacts { LabeledContent("Impact", value: impacts) }
                    if let by = rfi.askedBy { LabeledContent("Asked by", value: by) }
                } header: {
                    Text(rfi.subject)
                }
                Section { Text(rfi.question) } header: { Text("Question") }
                CapitalFilesSection(about: "question", ref: rfi.id, files: rfi.files, mayAdd: rfi.mayAdd)
                if let given = rfi.answer {
                    Section {
                        Text(given)
                        if let by = rfi.answeredBy { Text("Recorded by \(by), \(ProjectsScreens.day(rfi.answeredOn))").font(.footnote).foregroundStyle(.secondary) }
                    } header: {
                        Text("Answer")
                    }
                }
                CapitalSaved(words: done)
                if done == nil && rfi.mayAnswer {
                    answerSection
                }
            }
        }
        .glassList()
        .navigationTitle(rfi.id)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var answerHeader: String {
        rfi.answer == nil ? "Record the answer" : "Update the answer"
    }

    @ViewBuilder private var answerSection: some View {
        Section {
            TextField("The design team's answer", text: $answer, axis: .vertical)
                .lineLimit(3...8)
                .onChange(of: answer) { checking = nil }
            Toggle("Close it", isOn: $close)
                .onChange(of: close) { checking = nil }
        } header: {
            Text(answerHeader)
        } footer: {
            Text("Construction staff record answers. The server checks who may.")
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        if let checking {
            Section {
                DecisionCardView(card: checking.card, decision: checking.decision, busy: working) { option, _ in
                    Task { await decide(option) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                Button {
                    let card = ProjectsScreens.answerCard(rfi, answer: answer, close: close)
                    withAnimation { checking = (card, ProjectsScreens.answerDecision(ready: card.ready, close: close)) }
                } label: {
                    Label("Check and record", systemImage: "checkmark.seal.fill").font(.headline)
                }
            }
        }
    }

    private func decide(_ option: Decision.Option) async {
        guard option.call != nil, let args = ProjectsScreens.answerArgs(id: rfi.id, answer: answer, close: close) else {
            checking = nil
            return
        }
        working = true
        defer { working = false }
        do {
            let result = ProjectsScreens.saved(try await Backend.shared.call(.answer_rfi, args), done: "Answer recorded.")
            if result.ok {
                done = result.words
                checking = nil
                problem = nil
                await reload()
            } else {
                problem = result.words
                checking = nil
            }
        } catch {
            problem = Assistant.message(error)
            checking = nil
        }
    }
}

private struct CapitalSubmittalView: View {
    let submittal: ProjectsScreens.Submittal
    let reviews: [String]
    let reload: @MainActor () async -> Void
    @State private var status = ""
    @State private var note = ""
    @State private var checking: (card: CheckCard, decision: Decision)?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    private var actions: [String] {
        reviews.isEmpty ? ["Approved", "Approved as noted", "Revise and resubmit", "Rejected"] : reviews
    }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(submittal.next).foregroundStyle(submittal.overdue ? Color.red : Color.primary)
                    if let told = submittal.told {
                        Label(told, systemImage: "envelope")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Who has the ball")
                }
                Section {
                    LabeledContent("Project", value: submittal.projectName)
                    LabeledContent("Spec section", value: submittal.spec)
                    LabeledContent("Revision", value: "\(submittal.revision)")
                    LabeledContent("Status") { Text(submittal.status).foregroundStyle(capitalStatusColor(submittal.status)) }
                    if let due = submittal.dueOn { LabeledContent("Review due", value: ProjectsScreens.day(due)) }
                    if let by = submittal.reviewedBy { LabeledContent("Reviewed by", value: by) }
                } header: {
                    Text(submittal.title)
                }
                if let n = submittal.note {
                    Section { Text(n) } header: { Text("Comments") }
                }
                CapitalFilesSection(about: "submittal", ref: submittal.id, files: submittal.files, mayAdd: submittal.mayAdd)
                CapitalSaved(words: done)
                if done == nil && submittal.inReview {
                    reviewSection
                }
                if done == nil && submittal.returned {
                    Section {
                        Button {
                            Task { await resubmitted() }
                        } label: {
                            if working { ProgressView() } else { Label("The contractor resubmitted it", systemImage: "arrow.uturn.forward") }
                        }
                        .disabled(working)
                    } footer: {
                        Text("Logs the next revision and gives the architect 14 days to review it.")
                    }
                    if let problem {
                        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(submittal.id)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var reviewSection: some View {
        Section {
            Picker("Action", selection: $status) {
                Text("Choose one").tag("")
                ForEach(actions, id: \.self) { a in Text(a).tag(a) }
            }
            .onChange(of: status) { checking = nil }
            TextField("Comments", text: $note, axis: .vertical)
                .lineLimit(2...6)
                .onChange(of: note) { checking = nil }
        } header: {
            Text("Record the review")
        } footer: {
            Text("Revise and resubmit or Rejected sends it back to the contractor with your comments.")
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        if let checking {
            Section {
                DecisionCardView(card: checking.card, decision: checking.decision, busy: working) { option, _ in
                    Task { await decide(option) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        } else {
            Section {
                Button {
                    let card = ProjectsScreens.reviewCard(submittal, status: status, note: note)
                    withAnimation { checking = (card, ProjectsScreens.reviewDecision(ready: card.ready, status: status)) }
                } label: {
                    Label("Check and record", systemImage: "checkmark.seal.fill").font(.headline)
                }
            }
        }
    }

    private func decide(_ option: Decision.Option) async {
        guard option.call != nil, let args = ProjectsScreens.reviewArgs(id: submittal.id, status: status, note: note) else {
            checking = nil
            return
        }
        await run(args, done: "Review recorded.")
    }

    private func resubmitted() async {
        guard let args = ProjectsScreens.reviewArgs(id: submittal.id, status: "Submitted", note: "") else { return }
        await run(args, done: "Resubmittal logged as the next revision.")
    }

    private func run(_ args: JSONValue, done words: String) async {
        working = true
        defer { working = false }
        do {
            let result = ProjectsScreens.saved(try await Backend.shared.call(.review_submittal, args), done: words)
            checking = nil
            if result.ok {
                done = result.words
                problem = nil
                await reload()
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
            checking = nil
        }
    }
}

private struct CapitalRFIForm: View {
    let board: ProjectsScreens.RFIBoard
    let onDone: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ProjectsScreens.RFIDraft()
    @State private var hasDue = false
    @State private var due = Date()
    @State private var problem: String?
    @State private var working = false

    private var current: ProjectsScreens.RFIDraft {
        var d = draft
        d.dueOn = hasDue ? UploadDates.iso(due) : nil
        return d
    }

    var body: some View {
        Form {
            Section {
                Picker("Project", selection: $draft.project) {
                    Text("Choose one").tag("")
                    ForEach(board.projects) { p in Text("\(p.id) \(p.name)").tag(p.id) }
                }
                TextField("Subject", text: $draft.subject)
                TextField("Question", text: $draft.question, axis: .vertical)
                    .lineLimit(3...8)
                Picker("Ball in court", selection: $draft.ball) {
                    ForEach(board.balls, id: \.self) { b in Text(b).tag(b) }
                }
            }
            Section {
                Toggle("Answer needed by a date", isOn: $hasDue)
                if hasDue { DatePicker("Answer needed by", selection: $due, displayedComponents: .date) }
                Toggle("Possible cost impact", isOn: $draft.costImpact)
                Toggle("Possible schedule impact", isOn: $draft.scheduleImpact)
            } footer: {
                Text("Without a date, the answer is due in 7 days.")
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text("Log the RFI") }
                }
                .disabled(working || current.args(cc: board.contract(for: draft.project)) == nil)
            } footer: {
                Text(current.problem ?? "It goes on the project's first contract, as on the website.")
            }
        }
        .navigationTitle("New RFI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
    }

    private func save() async {
        guard let args = current.args(cc: board.contract(for: draft.project)) else { return }
        working = true
        defer { working = false }
        do {
            let result = ProjectsScreens.saved(try await Backend.shared.call(.save_rfi, args), done: "logged.")
            if result.ok { onDone(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CapitalSubmittalForm: View {
    let board: ProjectsScreens.RFIBoard
    let onDone: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ProjectsScreens.SubmittalDraft()
    @State private var hasDue = false
    @State private var due = Date()
    @State private var problem: String?
    @State private var working = false

    private var current: ProjectsScreens.SubmittalDraft {
        var d = draft
        d.dueOn = hasDue ? UploadDates.iso(due) : nil
        return d
    }

    var body: some View {
        Form {
            Section {
                Picker("Project", selection: $draft.project) {
                    Text("Choose one").tag("")
                    ForEach(board.projects) { p in Text("\(p.id) \(p.name)").tag(p.id) }
                }
                TextField("Spec section, like 08 71 00", text: $draft.spec)
                TextField("Item", text: $draft.title)
            }
            Section {
                Toggle("Review due by a date", isOn: $hasDue)
                if hasDue { DatePicker("Review due", selection: $due, displayedComponents: .date) }
            } footer: {
                Text("Without a date, the review is due in 14 days.")
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text("Log the submittal") }
                }
                .disabled(working || current.args(cc: board.contract(for: draft.project)) == nil)
            } footer: {
                Text(current.problem ?? "The architect reviews it next.")
            }
        }
        .navigationTitle("New submittal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
    }

    private func save() async {
        guard let args = current.args(cc: board.contract(for: draft.project)) else { return }
        working = true
        defer { working = false }
        do {
            let result = ProjectsScreens.saved(try await Backend.shared.call(.save_submittal, args), done: "logged.")
            if result.ok { onDone(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Board report

struct CapitalBoardReportView: View {
    @State private var report: ProjectsScreens.BoardReport?
    @State private var problem: String?
    @State private var month: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: report != nil, allowed: report?.allowed ?? false, reason: report?.reason,
                              problem: problem, loading: "Loading the board report") {
                    if let report { content(report) }
                }
            }
        }
        .glassList()
        .navigationTitle("Board report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let report, report.months.count > 1 {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ForEach(report.months, id: \.self) { m in
                            Button(ProjectsScreens.BoardReport.monthWords(m)) {
                                month = m
                                Task { await load() }
                            }
                        }
                    } label: {
                        Label("Month", systemImage: "calendar")
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ report: ProjectsScreens.BoardReport) -> some View {
        Section {
            Text(report.title).fontWeight(.semibold)
        } footer: {
            Text(ProjectsScreens.boardReportRule)
        }
        if report.sections.isEmpty {
            Section { Text("Nothing to report this month.").foregroundStyle(.secondary) }
        }
        ForEach(report.sections) { section in
            Section {
                ForEach(section.items) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(item.ref) · \(item.projectName)").fontWeight(.semibold)
                            Spacer()
                            Text(ProjectsScreens.dollars(item.amount)).font(.footnote)
                        }
                        Text(item.description).font(.footnote)
                        Text(ProjectsScreens.day(item.on)).font(.footnote).foregroundStyle(.secondary)
                        if let board = item.boardAction {
                            Text("Board action \(board)").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                ShareListButton(stack: "projects", screen: "Board report", records: ListDownload.records(section.items))
            } header: {
                Text(section.title)
            } footer: {
                Text("Total: \(ProjectsScreens.dollars(section.total))").fontWeight(.semibold)
            }
        }
    }

    private func load() async {
        do {
            report = ProjectsScreens.BoardReport(json: try await Backend.shared.call(.capital_app_board_report,
                                                                                    ProjectsScreens.boardReportArgs(month: month)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Funding

struct CapitalFundingView: View {
    @State private var funding: ProjectsScreens.Funding?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                CapitalStates(loaded: funding != nil, allowed: funding?.allowed ?? false, reason: funding?.reason,
                              problem: problem, loading: "Loading funding") {
                    if let funding { content(funding) }
                }
            }
        }
        .glassList()
        .navigationTitle("Funding")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ f: ProjectsScreens.Funding) -> some View {
        Section {
            Label(f.recordSale, systemImage: "globe")
                .font(.footnote)
        } footer: {
            Text("Sales can't exceed what voters authorized for the proposition. The finance chief records them.")
        }
        Section {
            ForEach(f.programs) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).fontWeight(.semibold)
                    Text(programWords(p)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "projects", screen: "Funding", records: ListDownload.records(f.programs))
        } header: {
            Text("Programs")
        }
        Section {
            ForEach(f.sources) { s in
                VStack(alignment: .leading, spacing: 3) {
                    Text(s.name).fontWeight(.semibold)
                    if let purpose = s.purpose { Text(purpose).font(.footnote) }
                    Text("Authorized \(ProjectsScreens.dollars(s.authorized)) · sold \(ProjectsScreens.dollars(s.sold)) · not yet sold \(ProjectsScreens.dollars(s.unsold))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "projects", screen: "Funding", records: ListDownload.records(f.sources))
        } header: {
            Text("Funding sources")
        }
        Section {
            if f.sales.isEmpty {
                Text("No bond sales are recorded yet.").foregroundStyle(.secondary)
            }
            ForEach(f.sales) { sale in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Series \(sale.id)").fontWeight(.semibold)
                        Text("\(sale.fund) · sold \(ProjectsScreens.day(sale.saleDate))").font(.footnote).foregroundStyle(.secondary)
                        if let note = sale.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Text(ProjectsScreens.dollars(sale.par)).font(.footnote)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "projects", screen: "Funding", records: ListDownload.records(f.sales))
        } header: {
            Text("Bond sales")
        }
    }

    private func programWords(_ p: ProjectsScreens.Program) -> String {
        var parts = [p.kind]
        if let election = p.electionDate { parts.append("election \(ProjectsScreens.day(election))") }
        if let board = p.boardAction { parts.append("Board action \(board)") }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func load() async {
        do {
            funding = ProjectsScreens.Funding(json: try await Backend.shared.call(.capital_app_funding, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
