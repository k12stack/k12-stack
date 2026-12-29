import SwiftUI
import K12StackCore

// Elevate appraisal steps on the phone (0191). The appraiser agrees goals, schedules and records conferences, finishes
// and shares a visit's feedback, rates each dimension with its reason and shares the summative. The employee answers a
// visit or the appraisal, asks for a second appraisal and acknowledges the summative. Each step runs Elevate's own
// function, which checks again who may and holds the Texas rules. Nothing here suggests or calculates a rating.
// An appraisal is a confidential personnel record (Educ. Code 21.355), so these screens stay off the app switcher's
// snapshot.

// MARK: An appraisal

struct AppraisalView: View {
    @Environment(AppModel.self) private var model
    /// The appraisal; for the employee's own, nil reads the current one.
    let id: String?
    let mine: Bool

    @State private var card: Appraisal?
    @State private var missing: String?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var rating: Appraisal.Dimension?
    @State private var asking: Ask?
    @State private var scheduling = false
    @State private var writingGoal = false
    @State private var recording: Appraisal.Conference?
    @State private var confirmShare = false
    @State private var confirmAcknowledge = false

    /// A written answer or a second appraisal, of a visit or of the appraisal itself.
    enum Ask: Identifiable {
        case answer(visit: String?)
        case second(visit: String?)
        var id: String {
            switch self {
            case let .answer(visit): return "answer:\(visit ?? "")"
            case let .second(visit): return "second:\(visit ?? "")"
            }
        }
    }

    var body: some View {
        Group {
            if let missing {
                ContentUnavailableView("No appraisal to open", systemImage: "person.text.rectangle", description: Text(missing))
            } else if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open this appraisal", systemImage: "person.text.rectangle",
                                       description: Text(card.reason ?? "It may be closed or not yours."))
            } else {
                ProgressView("Reading the appraisal")
            }
        }
        .glassList()
        .navigationTitle(mine ? String(localized: "My appraisal") : (card?.employee ?? String(localized: "Appraisal")))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .sheet(item: $rating) { dimension in
            if let card { RateSheet(card: card, dimension: dimension) { await saved(String(localized: "Recorded under your name. The employee sees it when you share the summative.")) } }
        }
        .sheet(item: $asking) { ask in
            if let card { askSheet(ask, card: card) }
        }
        .sheet(isPresented: $scheduling) {
            if let card { ScheduleSheet(card: card) { await saved(String(localized: "Scheduled.")) } }
        }
        .sheet(isPresented: $writingGoal) {
            if let card { GoalSheet(card: card) { await saved(String(localized: "Written. It waits for the appraiser to agree it.")) } }
        }
        .sheet(item: $recording) { conference in
            HeldSheet(title: conference.kind, id: conference.id) { await saved(String(localized: "Recorded as held.")) }
        }
    }

    @ViewBuilder private func form(_ card: Appraisal) -> some View {
        List {
            GlassRows {
                Section {
                    if !mine { LabeledContent("Employee", value: card.employee) }
                    LabeledContent("Appraiser", value: card.appraiser)
                    if !card.campus.isEmpty { LabeledContent("Campus", value: card.campus) }
                    LabeledContent("Year", value: card.cycle)
                    if !card.framework.isEmpty { LabeledContent("Framework", value: card.framework) }
                    LabeledContent("Status", value: card.status)
                }
                WhoIsNextSection(next: card.next)
                if let done {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                if !card.deadlines.isEmpty {
                    Section {
                        ForEach(card.deadlines) { DeadlineRow(deadline: $0) }
                    } header: {
                        Text("Dates the rules set")
                    } footer: {
                        Text("Counted on the district's instructional calendar. Tap a date for the rule behind it.")
                    }
                }
                if !card.steps.isEmpty {
                    Section("The year's steps") {
                        ForEach(card.steps) { step in
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.step)
                                    Text([step.who, step.detail].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: step.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(step.done ? Color.green : Color.secondary)
                            }
                        }
                    }
                }
                goals(card)
                conferences(card)
                visits(card)
                if !card.answers.isEmpty {
                    Section("The employee's answers") {
                        ForEach(card.answers) { answer in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(answer.body)
                                if let at = TransportTimes.shown(answer.at) {
                                    Text(at).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                ratings(card)
                summative(card)
            }
        }
        .privacySensitive()
        .confirmationDialog("Share the summative?", isPresented: $confirmShare, titleVisibility: .visible) {
            Button("Share with \(card.employee)") { Task { await run(.elevate_summative_share, Appraisal.evaluationArgs(card.id), String(localized: "Shared. The employee can now read every rating and its reason.")) } }
        } message: {
            Text("The employee will see every rating with its reason. Ratings are not changed afterwards. There is no overall score: each dimension stands with its own evidence.")
        }
        .confirmationDialog("Acknowledge receipt?", isPresented: $confirmAcknowledge, titleVisibility: .visible) {
            Button("I have received it") { Task { await run(.elevate_acknowledge, Appraisal.evaluationArgs(card.id), String(localized: "Acknowledged.")) } }
        } message: {
            Text("Acknowledging says you received the summative. It does not say you agree. You can write an answer before or after, and it is kept with the record.")
        }
    }

    @ViewBuilder private func goals(_ card: Appraisal) -> some View {
        let writes = card.open && (card.isAppraiser || card.isEmployee)
        if !card.goals.isEmpty || writes {
            Section {
                ForEach(card.goals) { goal in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(goal.statement)
                        Text([goal.kind, goal.status, goal.measure].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if card.isAppraiser, card.open, goal.status == "Draft" {
                            Button {
                                Task { await run(.elevate_goal_save, Appraisal.agreeArgs(goal: goal.id), String(localized: "Agreed. The goal is part of this year's plan.")) }
                            } label: {
                                Label("Agree to it", systemImage: "checkmark.circle")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(working)
                        }
                    }
                }
                if writes {
                    Button {
                        writingGoal = true
                    } label: {
                        Label("Write a goal", systemImage: "plus.circle")
                    }
                }
            } header: {
                Text("Goals")
            } footer: {
                if card.isAppraiser { Text("A goal in draft is agreed by the appraiser. An agreed goal is not reworded.") }
            }
        }
    }

    @ViewBuilder private func conferences(_ card: Appraisal) -> some View {
        let records = card.isAppraiser && card.status != "Closed"
        if !card.conferences.isEmpty || records {
            Section {
                ForEach(card.conferences) { conference in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(conference.kind)
                        if let held = TransportTimes.shown(conference.heldAt) {
                            Text("Held \(held)").font(.caption).foregroundStyle(.secondary)
                        } else if let when = TransportTimes.shown(conference.scheduledAt) {
                            Text("Scheduled \(when)").font(.caption).foregroundStyle(.secondary)
                        }
                        if let notes = conference.notes { Text(notes).font(.callout) }
                        if records, conference.heldAt == nil {
                            Button {
                                recording = conference
                            } label: {
                                Label("Record it as held", systemImage: "checkmark.circle")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
                if records {
                    Button {
                        scheduling = true
                    } label: {
                        Label("Schedule a conference", systemImage: "calendar.badge.plus")
                    }
                }
            } header: {
                Text("Conferences")
            } footer: {
                if records, let due = card.postConferenceDue {
                    Text("\(due.what) is due \(due.due ?? "soon"). Schedule it here; it follows the formal observation.")
                }
            }
        }
    }

    @ViewBuilder private func visits(_ card: Appraisal) -> some View {
        if !card.visits.isEmpty {
            Section("Visits") {
                ForEach(card.visits) { visit in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(visit.kind), \(visit.purpose.lowercased())")
                        Text([TransportTimes.shown(visit.startedAt), visit.status].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if card.isAppraiser, visit.mine, visit.status == "Draft" {
                            NavigationLink(value: Route.visitFeedback(visit.id)) {
                                Label("Finish and share the feedback", systemImage: "square.and.pencil")
                            }
                        }
                        if card.isEmployee, visit.status == "Shared", card.status != "Closed" {
                            HStack {
                                Button("Answer it") { asking = .answer(visit: visit.id) }
                                if visit.inAppraisal {
                                    Button("Ask for a second appraisal") { asking = .second(visit: visit.id) }
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func ratings(_ card: Appraisal) -> some View {
        let rates = card.isAppraiser && card.open
        let shown = rates || !card.open
        if shown, !card.dimensions.isEmpty {
            Section {
                ForEach(card.dimensions) { dimension in
                    Button {
                        if rates { rating = dimension }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(dimension.code) \(dimension.name)")
                                Spacer()
                                Text(dimension.notApplicable ? String(localized: "Does not apply") : (dimension.level ?? String(localized: "Not rated")))
                                    .foregroundStyle(dimension.rated ? Color.primary : Color.secondary)
                            }
                            if let why = dimension.rationale {
                                Text(why).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(.primary)
                    .disabled(!rates)
                }
            } header: {
                Text("Ratings")
            } footer: {
                if rates {
                    Text("\(card.unrated.count) still to rate. Each rating is your judgment against the published descriptors, with its reason; nothing here suggests or calculates it.")
                }
            }
        }
    }

    @ViewBuilder private func summative(_ card: Appraisal) -> some View {
        if card.isAppraiser, card.open {
            Section {
                Button {
                    confirmShare = true
                } label: {
                    Label("Share the summative", systemImage: "paperplane")
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            } footer: {
                Text("Elevate checks again before it shares: every dimension rated, student performance rated, and the observation the rules require.")
            }
        }
        if card.isEmployee, card.status != "Closed" {
            Section {
                if card.status == "Summative shared" {
                    Button {
                        confirmAcknowledge = true
                    } label: {
                        Label("I have received it", systemImage: "checkmark.seal")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(working)
                }
                Button("Write an answer") { asking = .answer(visit: nil) }
                if card.summativeSharedAt != nil {
                    Button("Ask for a second appraisal of the summative") { asking = .second(visit: nil) }
                }
            } header: {
                Text(card.status == "Summative shared" ? "Your summative" : "Your answer")
            } footer: {
                Text("Your answer is kept exactly as written and stays with this appraisal.")
            }
        }
    }

    @ViewBuilder private func askSheet(_ ask: Ask, card: Appraisal) -> some View {
        switch ask {
        case let .answer(visit):
            TextSheet(title: visit == nil ? String(localized: "Answer the appraisal") : String(localized: "Answer the visit"),
                      field: String(localized: "Your answer"), button: String(localized: "Save my answer"),
                      footer: String(localized: "Kept exactly as written. The rules give 10 working days after you receive a summary; an answer after that is kept and marked late."),
                      problem: Appraisal.answerProblem) { body in
                await model.act(.elevate_respond, Appraisal.answerArgs(evaluation: card.id, visit: visit, body: body))
            } saved: { await saved(String(localized: "Saved as written.")) }
        case let .second(visit):
            TextSheet(title: String(localized: "Ask for a second appraisal"),
                      field: String(localized: "What you disagree with"), button: String(localized: "Ask for it"),
                      footer: String(localized: "The Educator Effectiveness office assigns a second appraiser. The window the rules set is shown with the request."),
                      problem: Appraisal.secondProblem) { reason in
                await model.act(.elevate_second_request, Appraisal.secondArgs(evaluation: card.id, visit: visit, reason: reason))
            } saved: { await saved(String(localized: "Asked. The office assigns a second appraiser.")) }
        }
    }

    private func load() async {
        do {
            var evaluation = id
            if evaluation == nil {
                evaluation = MyAppraisals.current(try await Backend.shared.call(.elevate_my, .object([:])))
            }
            guard let evaluation else {
                missing = String(localized: "There's no appraisal of yours this year yet.")
                return
            }
            card = Appraisal(json: try await Backend.shared.call(.elevate_evaluation, Appraisal.cardArgs(evaluation)))
        } catch {
            card = Appraisal(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    private func run(_ call: ServerCall, _ args: JSONValue, _ message: String) async {
        working = true
        defer { working = false }
        problem = await model.act(call, args)
        if problem == nil { await saved(message) }
    }

    private func saved(_ message: String) async {
        problem = nil
        withAnimation { done = message }
        await load()
    }
}

/// One date the rules set, with the rule behind it.
private struct DeadlineRow: View {
    let deadline: Appraisal.Deadline

    var body: some View {
        DisclosureGroup {
            if let says = deadline.ruleSays { Text(says).font(.callout) }
            if let citation = deadline.citation { Text(citation).font(.caption).foregroundStyle(.secondary) }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(deadline.what)
                HStack(spacing: 6) {
                    Text(deadline.status)
                        .foregroundStyle(color)
                    if let done = deadline.done {
                        Text("Done \(done)")
                    } else if let due = deadline.due {
                        Text("Due \(due)")
                    }
                    Text(deadline.who)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private var color: Color {
        switch deadline.status {
        case "Overdue": return .red
        case "Due soon": return .orange
        case "Met", "Closed": return .green
        default: return .secondary
        }
    }
}

// MARK: Sheets

/// A rating for one dimension: a level, or "does not apply" where the framework allows it, and the reason.
private struct RateSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let card: Appraisal
    let dimension: Appraisal.Dimension
    let saved: () async -> Void

    @State private var rank: Int?
    @State private var rationale = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Performance level", selection: $rank) {
                        Text(dimension.appliesNote == nil ? String(localized: "Choose") : String(localized: "Does not apply to this employee")).tag(Int?.none)
                        ForEach(card.levels) { level in Text(level.name).tag(Int?.some(level.rank)) }
                    }
                    TextField("The reason, pointing at the evidence", text: $rationale, axis: .vertical)
                        .lineLimit(4...10)
                } header: {
                    Text("\(dimension.code) \(dimension.name)")
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(dimension.evidence) pieces of appraisal evidence are filed under it. The rating is your judgment against the published descriptors; nothing here suggests or calculates it.")
                        if let note = dimension.appliesNote { Text(note) }
                    }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .privacySensitive()
            .navigationTitle("Rating")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Record") { Task { await save() } }.disabled(working)
                }
            }
            .onAppear {
                rank = dimension.rank
                rationale = dimension.rationale ?? ""
            }
        }
    }

    private func save() async {
        if let first = Appraisal.rateProblem(dimension, rank: rank, rationale: rationale) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.elevate_rate, Appraisal.rateArgs(evaluation: card.id, code: dimension.code, rank: rank, rationale: rationale))
        if problem == nil {
            dismiss()
            await saved()
        }
    }
}

/// Words to send: an answer, or what a second appraisal is asked for.
private struct TextSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let field: String
    let button: String
    let footer: String
    let problem: (String) -> String?
    let send: (String) async -> String?
    let saved: () async -> Void

    @State private var text = ""
    @State private var working = false
    @State private var shown: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(field, text: $text, axis: .vertical)
                        .lineLimit(4...12)
                } footer: {
                    Text(footer)
                }
                if let shown {
                    Section { Label(shown, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .privacySensitive()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(button) { Task { await go() } }.disabled(working)
                }
            }
        }
    }

    private func go() async {
        if let first = problem(text) {
            shown = first
            return
        }
        working = true
        defer { working = false }
        shown = await send(text)
        if shown == nil {
            dismiss()
            await saved()
        }
    }
}

/// A new conference: which one, when, and for a post-conference the formal observation it follows.
private struct ScheduleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let card: Appraisal
    let saved: () async -> Void

    @State private var kind = "Post-conference"
    @State private var at = Date().addingTimeInterval(86_400)
    @State private var observation = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Conference", selection: $kind) {
                        ForEach(Appraisal.conferenceKinds, id: \.self) { Text($0).tag($0) }
                    }
                    DatePicker("When", selection: $at)
                    if kind == "Post-conference" {
                        Picker("After the observation of", selection: $observation) {
                            Text("Choose").tag("")
                            ForEach(card.visits.filter { $0.kind == "Formal observation" && $0.status == "Shared" }) { visit in
                                Text(TransportTimes.shown(visit.startedAt) ?? visit.kind).tag(visit.id)
                            }
                        }
                    }
                } footer: {
                    Text("Under T-TESS a post-conference is held within 10 working days of the observation (19 TAC 150.1003(b)(5)).")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("Schedule a conference")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Schedule") { Task { await save() } }.disabled(working)
                }
            }
            .onAppear {
                if let due = card.postConferenceDue?.observation { observation = due }
            }
        }
    }

    private func save() async {
        working = true
        defer { working = false }
        problem = await model.act(.elevate_conference_save, Appraisal.scheduleArgs(
            evaluation: card.id, kind: kind, at: at, observation: observation.isEmpty ? nil : observation))
        if problem == nil {
            dismiss()
            await saved()
        }
    }
}

/// A conference recorded as held, with notes the employee can read.
private struct HeldSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let title: String
    let id: String
    let saved: () async -> Void

    @State private var at = Date()
    @State private var notes = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Held on", selection: $at, in: ...Date())
                    TextField("Notes the employee can read", text: $notes, axis: .vertical)
                        .lineLimit(3...10)
                } header: {
                    Text(title)
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .privacySensitive()
            .navigationTitle("Record it as held")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Record") { Task { await save() } }.disabled(working)
                }
            }
        }
    }

    private func save() async {
        if let first = Appraisal.heldProblem(at) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.elevate_conference_save, Appraisal.heldArgs(conference: id, at: at, notes: notes))
        if problem == nil {
            dismiss()
            await saved()
        }
    }
}

/// A new goal, written by the employee or the appraiser.
private struct GoalSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let card: Appraisal
    let saved: () async -> Void

    @State private var kind = ""
    @State private var statement = ""
    @State private var measure = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Kind of goal", selection: $kind) {
                        ForEach(card.goalKinds, id: \.self) { Text($0).tag($0) }
                    }
                    TextField("The goal", text: $statement, axis: .vertical)
                        .lineLimit(3...8)
                    TextField("How it will be measured", text: $measure, axis: .vertical)
                        .lineLimit(2...5)
                } footer: {
                    Text(card.kind == "Principal"
                         ? "At least one of a principal's goals is about the principal's own practice (19 TAC 150.1022(c))."
                         : "A professional growth goal and a student growth goal are not the same thing.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("Write a goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(working)
                }
            }
            .onAppear { if kind.isEmpty { kind = card.goalKinds.first ?? "" } }
        }
    }

    private func save() async {
        if let first = Appraisal.goalProblem(statement) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.elevate_goal_save, Appraisal.newGoalArgs(evaluation: card.id, kind: kind, statement: statement, measure: measure))
        if problem == nil {
            dismiss()
            await saved()
        }
    }
}

// MARK: A visit's feedback

struct VisitFeedbackView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: VisitFeedback?
    @State private var observed = ""
    @State private var working = ""
    @State private var improve = ""
    @State private var matters = ""
    @State private var busy = false
    @State private var problem: String?
    @State private var done: String?
    @State private var confirmShare = false

    var body: some View {
        Group {
            if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open this visit", systemImage: "eye",
                                       description: Text(card.reason ?? "It may be shared already or not yours."))
            } else {
                ProgressView("Reading the visit")
            }
        }
        .glassList()
        .navigationTitle(card.map { "\($0.kind)" } ?? String(localized: "Visit"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: VisitFeedback) -> some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Employee", value: card.employee)
                    LabeledContent("For", value: card.purpose)
                    if let setting = card.setting { LabeledContent("Where", value: setting) }
                    if let when = TransportTimes.shown(card.startedAt) { LabeledContent("When", value: when) }
                    LabeledContent("Status", value: card.status)
                }
                WhoIsNextSection(next: card.next)
                if let done {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
                if !card.notes.isEmpty, card.mayShare {
                    Section("Before you share") {
                        ForEach(card.notes, id: \.self) { Label($0, systemImage: "lightbulb") }
                    }
                }
                VisitEvidenceSections(card: card) { await load() }
                Section {
                    field("What was observed", text: $observed, edits: card.mayShare)
                    field("What is working", text: $working, edits: card.mayShare)
                    field("What to improve", text: $improve, edits: card.mayShare)
                    field("Why it matters for students", text: $matters, edits: card.mayShare)
                } header: {
                    Text("Feedback")
                } footer: {
                    Text("Never name a student: write \"a student\".")
                }
                if card.mayShare {
                    Section {
                        Button {
                            Task { await save(then: nil) }
                        } label: {
                            Label("Save the draft", systemImage: "square.and.arrow.down")
                        }
                        .disabled(busy)
                        Button {
                            confirmShare = true
                        } label: {
                            Label("Share with \(card.employee)", systemImage: "paperplane")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(busy)
                    } footer: {
                        if let days = card.targetDays {
                            Text("The district's target is to share within \(days) days of the visit. Once shared, the employee can read and answer it, and it is not edited.")
                        }
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .privacySensitive()
        .confirmationDialog("Share it with \(card.employee)?", isPresented: $confirmShare, titleVisibility: .visible) {
            Button("Share it") { Task { await save(then: .elevate_observation_share) } }
        } message: {
            Text("Once shared, the employee can read and answer it, and it is not edited.")
        }
    }

    @ViewBuilder private func field(_ label: LocalizedStringKey, text: Binding<String>, edits: Bool) -> some View {
        if edits {
            TextField(label, text: text, axis: .vertical).lineLimit(2...8)
        } else if !text.wrappedValue.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                Text(text.wrappedValue)
            }
        }
    }

    /// fresh: the words on the server replace the ones here. Coming back from adding a note must not lose what was typed.
    private func load(fresh: Bool = false) async {
        do {
            let next = VisitFeedback(json: try await Backend.shared.call(.elevate_observation, VisitFeedback.cardArgs(id)))
            let first = card?.allowed != true
            card = next
            guard first || fresh else { return }
            observed = next.observed
            working = next.working
            improve = next.improve
            matters = next.matters
        } catch {
            card = VisitFeedback(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    private func save(then share: ServerCall?) async {
        guard let card else { return }
        if share != nil, let first = card.shareProblem(observed: observed) {
            problem = first
            return
        }
        busy = true
        defer { busy = false }
        problem = await model.act(.elevate_observation_save, VisitFeedback.saveArgs(id, observed: observed, working: working, improve: improve, matters: matters))
        if problem == nil, let share {
            problem = await model.act(share, VisitFeedback.cardArgs(id))
        }
        if problem == nil {
            withAnimation { done = share == nil ? String(localized: "Saved. It is still a draft.") : String(localized: "Shared with \(card.employee).") }
            await load(fresh: true)
        }
    }
}

// MARK: A scheduled conference

struct ConferenceView: View {
    @Environment(AppModel.self) private var model
    let item: WorkItem

    @State private var heldAt = Date()
    @State private var notes = ""
    @State private var moveTo = Date().addingTimeInterval(86_400)
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    private var id: String? {
        if case let .conference(id)? = ElevateStep.from(key: item.key) { return id }
        return nil
    }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(item.detail)
                    if let due = item.due { LabeledContent("Scheduled", value: due) }
                } header: {
                    Text(item.title)
                }
                WhoIsNextSection(next: WhoIsNext(mine: true, text: String(localized: "Record it once it's held, or move it.")))
                if let done {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                } else if let id {
                    Section {
                        DatePicker("Held on", selection: $heldAt, in: ...Date())
                        TextField("Notes the employee can read", text: $notes, axis: .vertical)
                            .lineLimit(3...10)
                        Button {
                            Task { await record(id) }
                        } label: {
                            Label("Record it as held", systemImage: "checkmark.circle")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(working)
                    } header: {
                        Text("It was held")
                    }
                    Section {
                        DatePicker("New time", selection: $moveTo, in: Date()...)
                        Button {
                            Task { await move(id) }
                        } label: {
                            Label("Move it", systemImage: "calendar")
                        }
                        .disabled(working)
                    } header: {
                        Text("Or move it")
                    } footer: {
                        Text("A post-conference is held within 10 working days of the observation (19 TAC 150.1003(b)(5)). Moving it does not move that date.")
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .privacySensitive()
        .glassList()
        .navigationTitle("Conference")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func record(_ id: String) async {
        if let first = Appraisal.heldProblem(heldAt) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.elevate_conference_save, Appraisal.heldArgs(conference: id, at: heldAt, notes: notes))
        if problem == nil { withAnimation { done = String(localized: "Recorded as held. The employee can read your notes.") } }
    }

    private func move(_ id: String) async {
        working = true
        defer { working = false }
        problem = await model.act(.elevate_conference_save, Appraisal.moveArgs(conference: id, to: moveTo))
        if problem == nil { withAnimation { done = String(localized: "Moved.") } }
    }
}
