import K12StackCore
import SwiftUI

/// A work order's actions right on the "Waiting on you" card, so a to-do is done where it is read. A director or
/// supervisor (the server's may_assign) assigns it, sets its priority, starts, holds, notes and closes it; the
/// technician it is assigned to (may_update) starts, holds, notes and closes it. Closing needs a typed or spoken
/// note and walks through the same decision card as every other to-do. Each change runs the Work Orders stack's
/// own function, which checks the person's role again.
struct WorkOrderQuickActions: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: WorkOrderCard?
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var assignTo: TeamMember?
    @State private var newPriority: String?
    @State private var askHold = false
    @State private var helping = false
    @State private var closing: (card: CheckCard, decision: Decision)?

    var body: some View {
        Group {
            if let card, let order = card.order {
                actions(order, card)
            } else if let card, !card.allowed {
                Section {
                    Text(card.reason ?? "This work order can't be opened.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section { ProgressView("Opening the work order") }
            }
            Section {
                NavigationLink(value: Route.workOrder(id)) {
                    Label("Open the full work order", systemImage: "wrench.and.screwdriver")
                }
            } footer: {
                Text("Directions, ideas to check and parts are on the full work order.")
            }
        }
        .task { await load() }
        .onChange(of: note) { closing = nil }
        .sheet(isPresented: $helping) {
            if let order = card?.order { HelpChatView(order: order) }
        }
        .confirmationDialog("Assign \(id) to \(assignTo?.name ?? "")?",
                            isPresented: Binding(get: { assignTo != nil }, set: { if !$0 { assignTo = nil } }),
                            titleVisibility: .visible) {
            Button("Assign") { Task { await assign() } }
            Button("Cancel", role: .cancel) { assignTo = nil }
        }
        .confirmationDialog("Make \(id) \(newPriority ?? "") priority?",
                            isPresented: Binding(get: { newPriority != nil }, set: { if !$0 { newPriority = nil } }),
                            titleVisibility: .visible) {
            Button("Make it \(newPriority ?? "")") { Task { await setPriority() } }
            Button("Cancel", role: .cancel) { newPriority = nil }
        } message: {
            Text("The response deadline follows the new priority.")
        }
        .confirmationDialog("Put \(id) on hold?", isPresented: $askHold, titleVisibility: .visible) {
            Button("Put on hold") {
                Task { await withNote { await run(.update_work_order, WorkOrderArgs.hold(id, note: note), saying: "\(id) is on hold.") } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your note says why.")
        }
    }

    @ViewBuilder private func actions(_ order: WorkOrder, _ card: WorkOrderCard) -> some View {
        let can = WorkOrderAction.available(for: order)
        Section {
            LabeledContent("Status", value: order.status)
            LabeledContent("Priority", value: order.priority)
            if !order.place.isEmpty { CampusPlaceRow(label: "Where", place: order.place, campus: order.campus) }
            LabeledContent("Assigned to", value: order.assignee ?? "Nobody yet")
            if let done {
                Label(done, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .symbolEffect(.bounce, value: done)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text(order.id)
        }

        if can.isEmpty, !order.isDone {
            Section {
                Text("You can read this work order. Only the person it is assigned to, or a Facilities manager, can change it.")
                    .foregroundStyle(.secondary)
            }
        }

        if can.contains(.assign) || can.contains(.priority) {
            Section("Assign and set priority") {
                if can.contains(.assign) {
                    if card.team.isEmpty {
                        Text("No one on the maintenance team was found to assign.")
                            .foregroundStyle(.secondary)
                    } else {
                        Menu {
                            ForEach(card.team) { member in
                                Button(member.title.isEmpty ? "\(member.name) (\(member.open) open)" : "\(member.name), \(member.title) (\(member.open) open)") {
                                    assignTo = member
                                }
                            }
                        } label: {
                            Label(order.assignee == nil ? "Assign it" : "Assign it to someone else", systemImage: "person.badge.plus")
                        }
                    }
                }
                if can.contains(.priority) {
                    Menu {
                        ForEach(WorkOrderAction.priorities, id: \.self) { level in
                            Button(level) { newPriority = level }
                                .disabled(level == order.priority)
                        }
                    } label: {
                        Label("Change the priority", systemImage: "flag.fill")
                    }
                }
            }
        }

        if can.contains(.note) {
            Section {
                if can.contains(.start) {
                    Button {
                        Task { await run(.update_work_order, WorkOrderArgs.start(order.id), saying: "\(order.id) is in progress.") }
                    } label: {
                        Label(order.isOnHold ? "Start again" : "Start the work", systemImage: "play.fill")
                    }
                }
                NoteComposer(note: $note)
                HStack {
                    Button("Save note") {
                        Task { await withNote { await run(.update_work_order, WorkOrderArgs.note(order.id, note), saying: "Your note is saved.") } }
                    }
                    .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Spacer()
                    if can.contains(.hold) {
                        Button("Put on hold") {
                            if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                problem = "Say in your note why it is on hold, then try again."
                            } else {
                                askHold = true
                            }
                        }
                    }
                }
                .buttonStyle(.borderless)
            } header: {
                Text("Update it")
            } footer: {
                Text("Type it or tap Speak, in English or Spanish. You need a note to close it.")
            }
        }

        if can.contains(.close) {
            Section {
                if closing == nil {
                    Button {
                        problem = nil
                        let english = NoteText.english(of: note)
                        withAnimation {
                            closing = (CloseOutReview.card(for: order, partsUsed: card.parts.count, note: english),
                                       CloseOutReview.decision(for: order, partsUsed: card.parts.count, note: english))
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

        if can.contains(.help) {
            Section {
                Button {
                    helping = true
                } label: {
                    Label("Ask for help", systemImage: "questionmark.bubble.fill")
                }
            } footer: {
                Text("Chat with ChatGPT or Claude about this work order, with a photo or by voice.")
            }
        }
    }

    private func load() async {
        let fresh = await model.workOrderCard(id)
        card = fresh
        if note.isEmpty, let saved = fresh.order?.note { note = saved }
    }

    /// A Spanish note is translated first, so every reader of the work order can follow it.
    private func withNote(_ action: () async -> Void) async {
        if NoteComposer.needsEnglish(note) {
            problem = "Tap Translate to English first, so the work order has your note in English too."
            return
        }
        await action()
    }

    private func run(_ call: ServerCall, _ args: JSONValue, saying success: String) async {
        working = true
        defer { working = false }
        done = nil
        problem = await model.act(call, args)
        if problem == nil { done = model.lastActWaited ? String(localized: "Saved on this phone. It will send when you're back online.") : success }
        await load()
    }

    private func assign() async {
        guard let member = assignTo else { return }
        assignTo = nil
        await run(.update_work_order, WorkOrderArgs.assign(id, to: member.id), saying: "\(id) is assigned to \(member.name).")
    }

    private func setPriority() async {
        guard let level = newPriority else { return }
        newPriority = nil
        await run(.update_work_order, WorkOrderArgs.priority(id, level), saying: "\(id) is now \(level) priority.")
    }

    private func close(_ order: WorkOrder, _ option: Decision.Option) async {
        switch option.choice {
        case .approve:
            await withNote { await run(.update_work_order, WorkOrderArgs.complete(order.id, note: note), saying: "\(order.id) is closed. Nice work.") }
        case .hold:
            await withNote { await run(.update_work_order, WorkOrderArgs.hold(order.id, note: note), saying: "\(order.id) is on hold.") }
        case .decline:
            break
        }
        withAnimation { closing = nil }
    }
}
