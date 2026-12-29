import K12StackCore
import SwiftUI

/// One work order, worked from start to close on the phone: directions to the campus, ideas to check from Apple
/// Intelligence, parts from the warehouse, a note, and closing it. Each change runs the Work Orders stack's own
/// function as the signed-in person; the buttons shown are the ones the server says this person may use.
struct WorkOrderView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: WorkOrderCard?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var note = ""
    @State private var ideas: [String] = []
    @State private var tried: Set<String> = []
    @State private var thinking = false
    @State private var ideasProblem: String?
    @State private var partKey = ""
    @State private var partCount = 1
    @State private var askPart = false
    @State private var askHold = false
    @State private var assignTo: TeamMember?
    @State private var newPriority: String?
    @State private var helping = false
    /// The closing card, built when the person asks to close so it holds still while they read it.
    @State private var closing: (card: CheckCard, decision: Decision)?

    var body: some View {
        Group {
            if let card, let order = card.order {
                form(order, card)
            } else if let card, !card.allowed {
                ContentUnavailableView("Can't open this work order", systemImage: "wrench.and.screwdriver",
                                       description: Text(card.reason ?? "It may have been closed or moved."))
            } else {
                ProgressView()
            }
        }
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    // MARK: The form

    @ViewBuilder private func form(_ order: WorkOrder, _ card: WorkOrderCard) -> some View {
        let progress = CloseOutStep.progress(for: order, partsUsed: card.parts.count, note: note)
        List {
            GlassRows {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(order.title)
                            .font(.title3.weight(.semibold))
                        Text([order.priority, order.status, order.kind].filter { !$0.isEmpty }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                        if !order.isDone, !order.deadline.isEmpty {
                            Label(order.deadline, systemImage: Tone.symbol(order.tone))
                                .foregroundStyle(Tone.color(order.tone))
                        }
                        if !order.detail.isEmpty {
                            Text(order.detail)
                                .padding(.top, 4)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if !order.place.isEmpty {
                        CampusPlaceRow(label: "Where", place: order.place, campus: order.campus)
                    }
                    if let asset = order.assetName, !asset.isEmpty {
                        LabeledContent("Equipment", value: asset)
                    }
                    if !order.category.isEmpty {
                        LabeledContent("Category", value: order.category)
                    }
                    if let who = order.assignee, !who.isEmpty, !(order.mine && order.leads) {
                        LabeledContent("Assigned to", value: who)
                    }
                    if let others = order.crewWords {
                        LabeledContent("Also on it", value: others)
                    }
                    ReadOutRow(label: "Summarize and read it to me") {
                        await AppleIntelligence.summary(of: order, partsUsed: card.parts.count, language: model.language)
                    }
                }

                stepsSection(order, card)

                WorkOrderPhotosSection(id: order.id)

                Section {
                    NavigationLink {
                        WorkOrderJobView(id: order.id)
                    } label: {
                        Label("Messages, plan, hours, vendors and cost", systemImage: "text.bubble")
                    }
                }

                if let done {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                if order.mayAssign {
                    assignSection(order, card)
                }

                if order.isDone {
                    Section("Closed") {
                        if !order.note.isEmpty { Text(order.note) }
                        partsList(card)
                    }
                } else if order.mayUpdate {
                    walkThrough(order, card, progress: progress)
                } else {
                    Section {
                        Text("You can read this work order. Only the person it is assigned to, or a Facilities manager, can change it.")
                            .foregroundStyle(.secondary)
                    }
                    if order.campus?.canGiveDirections == true {
                        Section { directionsButton(order) }
                    }
                }
            }
        }
        .glassList()
        .disabled(working)
        .onChange(of: note) { closing = nil }
        .overlay {
            if working { ProgressView() }
        }
        .confirmationDialog("Take \(partCount) \(stockName(card)) from the warehouse for \(order.id)?",
                            isPresented: $askPart, titleVisibility: .visible) {
            Button("Take \(partCount)") { Task { await issue(order) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It is counted against this work order and taken off the warehouse count.")
        }
        .confirmationDialog("Put \(order.id) on hold?", isPresented: $askHold, titleVisibility: .visible) {
            Button("Put on hold") { Task { await hold(order) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your note says why: \(note.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        .sheet(isPresented: $helping) {
            HelpChatView(order: order)
        }
        .confirmationDialog("Make \(order.id) \(newPriority ?? "") priority?",
                            isPresented: Binding(get: { newPriority != nil }, set: { if !$0 { newPriority = nil } }),
                            titleVisibility: .visible) {
            Button("Make it \(newPriority ?? "")") { Task { await setPriority(order) } }
            Button("Cancel", role: .cancel) { newPriority = nil }
        } message: {
            Text("The response deadline follows the new priority.")
        }
        .confirmationDialog("Assign \(order.id) to \(assignTo?.name ?? "")?",
                            isPresented: Binding(get: { assignTo != nil }, set: { if !$0 { assignTo = nil } }),
                            titleVisibility: .visible) {
            Button("Assign") { Task { await assign(order) } }
            Button("Cancel", role: .cancel) { assignTo = nil }
        }
    }

    /// The job's steps (0820): a tap marks one done, a swipe or a long press says it doesn't apply. With no signal the
    /// answers wait on the phone in order, ahead of closing it.
    @ViewBuilder private func stepsSection(_ order: WorkOrder, _ card: WorkOrderCard) -> some View {
        if let checklist = card.checklist {
            Section {
                ForEach(checklist.safety, id: \.self) { words in
                    Label(words, systemImage: "exclamationmark.shield.fill").foregroundStyle(Color.orange)
                }
                ForEach(checklist.steps) { step in
                    stepRow(order, step, mayAnswer: checklist.mayAnswer)
                }
            } header: {
                Text(checklist.title)
            } footer: {
                Text(checklist.mayAnswer ? "\(checklist.leftWords). Hold a step to say it doesn't apply." : checklist.leftWords)
            }
        }
        if !card.procedures.isEmpty {
            Section {
                Menu {
                    ForEach(card.procedures) { procedure in
                        Button(procedure.title) {
                            Task { await run(.put_work_order_steps, WorkOrderArgs.putSteps(order.id, procedure: procedure.id), saying: "The steps are on \(order.id).") }
                        }
                    }
                } label: {
                    Label(card.checklist == nil ? "Put a procedure's steps on it" : "Use another procedure", systemImage: "list.number")
                }
            }
        }
    }

    @ViewBuilder private func stepRow(_ order: WorkOrder, _ step: WorkOrderChecklist.Step, mayAnswer: Bool) -> some View {
        let symbol = step.isDone ? "checkmark.circle.fill" : (step.isSkipped ? "minus.circle" : "circle")
        let said = step.isDone ? "Done" : (step.isSkipped ? "Does not apply" : "Not answered")
        let label = VStack(alignment: .leading, spacing: 2) {
            Label(step.words, systemImage: symbol)
                .foregroundStyle(step.isDone ? Color.green : Color.primary)
            if step.state != nil {
                Text([said, step.by].compactMap { $0 }.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        if mayAnswer {
            Button {
                Task { await mark(order, step, step.state == nil ? "Done" : "Not done") }
            } label: {
                label
            }
            .accessibilityValue(said)
            .contextMenu {
                Button("Done") { Task { await mark(order, step, "Done") } }
                Button("Does not apply") { Task { await mark(order, step, "Does not apply") } }
                Button("Not done") { Task { await mark(order, step, "Not done") } }
            }
            .swipeActions {
                Button("Does not apply") { Task { await mark(order, step, "Does not apply") } }
            }
        } else {
            label.accessibilityElement(children: .combine)
        }
    }

    private func mark(_ order: WorkOrder, _ step: WorkOrderChecklist.Step, _ state: String) async {
        await run(.set_work_order_step, WorkOrderArgs.step(order.id, step.number, state: state), saying: state == "Done" ? "Step \(step.number) is done." : "Saved.")
    }

    @ViewBuilder private func walkThrough(_ order: WorkOrder, _ card: WorkOrderCard,
                                          progress: (done: Set<CloseOutStep>, next: CloseOutStep?)) -> some View {
        Section {
            stepHeader(.getThere, progress)
            directionsButton(order)
        }
        Section {
            stepHeader(.start, progress)
            if !order.isStarted {
                Button {
                    Task { await start(order) }
                } label: {
                    Label(order.isOnHold ? "Start again" : "Start the work", systemImage: "play.fill")
                }
            } else {
                Text("In progress.")
                    .foregroundStyle(.secondary)
            }
        }
        Section {
            stepHeader(.troubleshoot, progress)
            if ideas.isEmpty {
                Button {
                    Task { await think(order) }
                } label: {
                    Label(thinking ? "Thinking…" : "Ideas to check", systemImage: "sparkles")
                }
                .disabled(thinking)
            }
            ForEach(ideas, id: \.self) { idea in
                Button {
                    if tried.contains(idea) { tried.remove(idea) } else { tried.insert(idea) }
                } label: {
                    Label(idea, systemImage: tried.contains(idea) ? "checkmark.square.fill" : "square")
                        .foregroundStyle(.primary)
                }
                .accessibilityValue(tried.contains(idea) ? "Checked" : "Not checked")
            }
            Button {
                helping = true
            } label: {
                Label("Ask for help", systemImage: "questionmark.bubble.fill")
            }
            if !ideas.isEmpty {
                Text("Written by Apple Intelligence on this iPhone. They are only ideas: you decide what is safe and right.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let ideasProblem {
                Text(ideasProblem)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        Section {
            stepHeader(.parts, progress)
            partsList(card)
            if card.mayIssueParts, !card.stock.isEmpty {
                Picker("Part", selection: $partKey) {
                    Text("Choose a part").tag("")
                    ForEach(card.stock) { item in
                        Text("\(item.name) (\(JSONValue.number(item.onHand).text ?? "0") on hand)").tag(item.key)
                    }
                }
                if !partKey.isEmpty {
                    Stepper("How many: \(partCount)", value: $partCount, in: 1...maxCount(card))
                    Button {
                        askPart = true
                    } label: {
                        Label("Take from the warehouse", systemImage: "shippingbox")
                    }
                }
            }
        }
        Section {
            stepHeader(.note, progress)
            NoteComposer(note: $note)
            if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !tried.isEmpty || !card.parts.isEmpty {
                Button("Start my note from what I checked") {
                    note = Troubleshoot.draftNote(ideasTried: ideas.filter { tried.contains($0) }, partsUsed: card.parts)
                }
            }
            HStack {
                Button("Save note") { Task { await saveNote(order) } }
                    .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
                Button("Put on hold") {
                    if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        problem = "Say in your note why it is on hold, then try again."
                    } else {
                        askHold = true
                    }
                }
                .disabled(order.isOnHold)
            }
            .buttonStyle(.borderless)
        } footer: {
            Text("Type it or tap Speak, in English or Spanish. A Spanish note is kept with its English. You need a note to close it.")
        }
        Section {
            stepHeader(.complete, progress)
            if closing == nil {
                Button {
                    problem = nil
                    withAnimation {
                        closing = (CloseOutReview.card(for: order, partsUsed: card.parts.count, note: NoteText.english(of: note)),
                                   CloseOutReview.decision(for: order, partsUsed: card.parts.count, note: NoteText.english(of: note)))
                    }
                } label: {
                    Label("Check and close", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                }
            }
        }
        if let closing {
            Section {
                DecisionCardView(card: closing.card, decision: closing.decision, busy: working) { option, _ in
                    Task { await close(order, option) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    private func stepHeader(_ step: CloseOutStep, _ progress: (done: Set<CloseOutStep>, next: CloseOutStep?)) -> some View {
        let isDone = progress.done.contains(step)
        let isNext = progress.next == step
        return VStack(alignment: .leading, spacing: 2) {
            Label(step.title, systemImage: isDone ? "checkmark.circle.fill" : (isNext ? "arrow.right.circle.fill" : "circle"))
                .font(.headline)
                .foregroundStyle(isDone ? Color.green : (isNext ? Color.accentColor : Color.primary))
            Text(step.help)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(isDone ? "Done" : (isNext ? "Next" : ""))
    }

    @ViewBuilder private func directionsButton(_ order: WorkOrder) -> some View {
        if let campus = order.campus, campus.canGiveDirections {
            Button {
                Directions.open(to: campus)
            } label: {
                Label("Directions to \(campus.name)", systemImage: "car.fill")
            }
        } else {
            Text("No campus location is on record for this work order, so the phone can't give directions.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func partsList(_ card: WorkOrderCard) -> some View {
        ForEach(card.parts) { part in
            LabeledContent(part.name, value: JSONValue.number(part.quantity).text ?? "")
        }
    }

    @ViewBuilder private func assignSection(_ order: WorkOrder, _ card: WorkOrderCard) -> some View {
        Section {
            if card.team.isEmpty {
                Text("No one on the maintenance team was found to assign.")
                    .foregroundStyle(.secondary)
            } else {
                Menu {
                    ForEach(card.team) { member in
                        Button(member.title.isEmpty ? member.name : "\(member.name), \(member.title)") {
                            assignTo = member
                        }
                    }
                } label: {
                    Label(order.assignee == nil ? "Assign it" : "Assign it to someone else", systemImage: "person.badge.plus")
                }
            }
            Menu {
                ForEach(WorkOrderAction.priorities, id: \.self) { level in
                    Button(level) { newPriority = level }
                        .disabled(level == order.priority)
                }
            } label: {
                Label("Priority: \(order.priority)", systemImage: "flag.fill")
            }
            NavigationLink {
                GovernanceScreenView(stack: "work_orders", screen: "Give out work", title: order.id, ref: order.id)
            } label: {
                Label("Add people, or join a request", systemImage: "person.2")
            }
        } header: {
            Text("Assign")
        } footer: {
            Text(order.assignee.map { "Now with \($0)." } ?? "Nobody has this work order yet.")
        }
    }

    // MARK: Doing

    private func stockName(_ card: WorkOrderCard) -> String {
        card.stock.first { $0.key == partKey }?.name ?? "parts"
    }

    private func maxCount(_ card: WorkOrderCard) -> Int {
        let onHand = card.stock.first { $0.key == partKey }?.onHand ?? 1
        return max(1, min(50, Int(onHand)))
    }

    private func load() async {
        let fresh = await model.workOrderCard(id)
        card = fresh
        if note.isEmpty, let saved = fresh.order?.note { note = saved }
    }

    private func run(_ call: ServerCall, _ args: JSONValue, saying success: String) async {
        working = true
        defer { working = false }
        done = nil
        problem = await model.act(call, args)
        if problem == nil { done = model.lastActWaited ? String(localized: "Saved on this phone. It will send when you're back online.") : success }
        await load()
    }

    private func start(_ order: WorkOrder) async {
        await run(.update_work_order, WorkOrderArgs.start(order.id), saying: "\(order.id) is in progress.")
    }

    /// A Spanish note is translated before it is saved, so every reader of the work order can follow it.
    private func needsEnglish() -> Bool {
        guard NoteComposer.needsEnglish(note) else { return false }
        problem = "Tap Translate to English first, so the work order has your note in English too."
        return true
    }

    private func setPriority(_ order: WorkOrder) async {
        guard let level = newPriority else { return }
        newPriority = nil
        await run(.update_work_order, WorkOrderArgs.priority(order.id, level), saying: "\(order.id) is now \(level) priority.")
    }

    private func saveNote(_ order: WorkOrder) async {
        if needsEnglish() { return }
        await run(.update_work_order, WorkOrderArgs.note(order.id, note), saying: "Your note is saved.")
    }

    private func hold(_ order: WorkOrder) async {
        if needsEnglish() { return }
        await run(.update_work_order, WorkOrderArgs.hold(order.id, note: note), saying: "\(order.id) is on hold.")
    }

    private func close(_ order: WorkOrder, _ option: Decision.Option) async {
        switch option.choice {
        case .approve: await complete(order)
        case .hold: await hold(order)
        case .decline: break
        }
        withAnimation { closing = nil }
    }

    private func complete(_ order: WorkOrder) async {
        if needsEnglish() { return }
        await run(.update_work_order, WorkOrderArgs.complete(order.id, note: note), saying: "\(order.id) is closed. Nice work.")
    }

    private func issue(_ order: WorkOrder) async {
        let name = card.map(stockName) ?? "parts"
        let count = partCount
        await run(.issue_part, WorkOrderArgs.issuePart(order.id, item: partKey, quantity: Double(count)),
                  saying: "\(count) \(name) taken for \(order.id).")
        if problem == nil {
            partKey = ""
            partCount = 1
        }
    }

    private func assign(_ order: WorkOrder) async {
        guard let member = assignTo else { return }
        assignTo = nil
        await run(.update_work_order, WorkOrderArgs.assign(order.id, to: member.id), saying: "\(order.id) is assigned to \(member.name).")
    }

    private func think(_ order: WorkOrder) async {
        thinking = true
        defer { thinking = false }
        ideasProblem = nil
        do {
            ideas = try await AppleIntelligence.troubleshootingIdeas(for: order)
        } catch let AppleIntelligence.Problem.unavailable(why) {
            ideasProblem = why
        } catch {
            ideasProblem = "Apple Intelligence could not write ideas this time. Try again."
        }
    }
}
