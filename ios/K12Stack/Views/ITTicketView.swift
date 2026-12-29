import K12StackCore
import SwiftUI

/// One IT ticket, worked from assigned to resolved on the phone: who is on first, directions to the campus, the
/// timer, minutes, supplies from stock, a note, and resolving it on the decision card. A dispatcher assigns it here,
/// with the stack's recommended technician. Each change runs the Technology Stack's own function as the signed-in
/// person; the buttons shown are the ones the server says this person may use.
struct ITTicketView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: ITTicketCard?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var note = ""
    @State private var reply = ""
    @State private var logMinutes = 15
    @State private var supplyKey = ""
    @State private var supplyCount = 1
    @State private var askSupply = false
    @State private var assignTo: TeamMember?
    @State private var newPriority: String?
    @State private var newStatus: String?
    /// The resolving card, built when the person asks to resolve so it holds still while they read it.
    @State private var resolving: (card: CheckCard, decision: Decision)?

    var body: some View {
        Group {
            if let card, let ticket = card.ticket {
                form(ticket, card)
            } else if let card, !card.allowed {
                ContentUnavailableView("Can't open this ticket", systemImage: "desktopcomputer",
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

    @ViewBuilder private func form(_ ticket: ITTicket, _ card: ITTicketCard) -> some View {
        List {
            GlassRows {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(ticket.title)
                            .font(.title3.weight(.semibold))
                        Text([ticket.priority + " priority", ticket.status, ticket.category].filter { !$0.isEmpty }.joined(separator: " · "))
                            .foregroundStyle(.secondary)
                        if !ticket.isDone, !ticket.deadline.isEmpty {
                            Label(ticket.deadline, systemImage: Tone.symbol(ticket.tone))
                                .foregroundStyle(Tone.color(ticket.tone))
                        }
                        if !ticket.detail.isEmpty {
                            Text(ticket.detail)
                                .padding(.top, 4)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if !ticket.place.isEmpty {
                        CampusPlaceRow(label: "Where", place: ticket.place, campus: ticket.campus)
                    }
                    if let device = ticket.device, !device.isEmpty {
                        LabeledContent("Device", value: device)
                    }
                    if !ticket.requester.isEmpty {
                        LabeledContent("Asked by", value: ticket.requester)
                    }
                    LabeledContent("Assigned to", value: ticket.mine ? "You" : (ticket.assignee ?? "Nobody yet"))
                    if let rule = card.ruleWords {
                        Text(rule).font(.footnote).foregroundStyle(.secondary)
                    }
                }

                if let next = card.next {
                    Section("Who's on first") {
                        Label(next.text, systemImage: next.mine ? "arrow.right.circle.fill" : "person.crop.circle")
                            .foregroundStyle(next.mine ? Color.accentColor : Color.primary)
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

                if let words = card.loanerWords {
                    Section("Loaner") {
                        NavigationLink {
                            GovernanceScreenView(stack: "technology", screen: "Loaners", title: "Loaner for \(ticket.id)", ref: ticket.id)
                        } label: {
                            Label(words, systemImage: "arrow.left.arrow.right")
                                .foregroundStyle(card.loanerLate ? Color.red : Color.primary)
                        }
                    }
                }
                WorkOrderPhotosSection(id: ticket.id)
                if !card.replies.isEmpty || card.mayReply {
                    TicketRepliesSection(replies: card.replies)
                }
                if card.mayReply {
                    replySection(ticket, card)
                }

                if card.mayAssign {
                    assignSection(ticket, card)
                } else if card.mayTake {
                    Section {
                        Button {
                            Task { await take(ticket) }
                        } label: {
                            Label("Take it myself", systemImage: "hand.raised.fill")
                        }
                    }
                }

                if ticket.isDone {
                    Section("Resolved") {
                        Text(ticket.resolution.isEmpty ? ticket.note : ticket.resolution)
                    }
                    costSection(card)
                } else if card.mayWork || card.mayClose {
                    workSection(ticket, card)
                } else {
                    Section {
                        Text("You can follow this ticket here. Only the Technology department can change it.")
                            .foregroundStyle(.secondary)
                    }
                    if !ticket.note.isEmpty {
                        Section("Latest note") { Text(ticket.note) }
                    }
                }
            }
        }
        .glassList()
        .disabled(working)
        .onChange(of: note) { resolving = nil }
        .overlay {
            if working { ProgressView() }
        }
        .confirmationDialog("Take \(supplyCount) \(supplyName(card)) from stock for \(ticket.id)?",
                            isPresented: $askSupply, titleVisibility: .visible) {
            Button("Take \(supplyCount)") { Task { await useSupply(ticket) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It is counted against this ticket's cost and taken off the stock count. If stock falls to its reorder point, a restock request goes to the IT Director.")
        }
        .confirmationDialog("Assign \(ticket.id) to \(assignTo?.name ?? "")?",
                            isPresented: Binding(get: { assignTo != nil }, set: { if !$0 { assignTo = nil } }),
                            titleVisibility: .visible) {
            Button("Assign") { Task { await assign(ticket) } }
            Button("Cancel", role: .cancel) { assignTo = nil }
        } message: {
            Text("They see it on their phone's to-do list.")
        }
        .confirmationDialog("Make \(ticket.id) \(newPriority ?? "") priority?",
                            isPresented: Binding(get: { newPriority != nil }, set: { if !$0 { newPriority = nil } }),
                            titleVisibility: .visible) {
            Button("Make it \(newPriority ?? "")") { Task { await setPriority(ticket) } }
            Button("Cancel", role: .cancel) { newPriority = nil }
        } message: {
            Text("When it is due follows the new priority.")
        }
        .confirmationDialog("Mark \(ticket.id) \(newStatus ?? "")?",
                            isPresented: Binding(get: { newStatus != nil }, set: { if !$0 { newStatus = nil } }),
                            titleVisibility: .visible) {
            Button("Mark it \(newStatus ?? "")") { Task { await setStatus(ticket) } }
            Button("Cancel", role: .cancel) { newStatus = nil }
        } message: {
            Text(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                 ? "The requester sees the new status."
                 : "Your note goes with it, and the requester sees the new status.")
        }
    }

    @ViewBuilder private func workSection(_ ticket: ITTicket, _ card: ITTicketCard) -> some View {
        if let campus = ticket.campus, campus.canGiveDirections {
            Section {
                Button {
                    Directions.open(to: campus)
                } label: {
                    Label("Directions to \(campus.name)", systemImage: "car.fill")
                }
            }
        }
        if card.mayWork {
            Section {
                if card.timerRunning {
                    Button {
                        Task { await stopTimer(ticket) }
                    } label: {
                        Label("Stop the timer", systemImage: "stop.circle.fill")
                    }
                } else {
                    Button {
                        Task { await startTimer(ticket) }
                    } label: {
                        Label(ticket.isStarted ? "Start the timer" : "Start work", systemImage: "play.circle.fill")
                    }
                }
                Stepper("Or log \(logMinutes) minutes", value: $logMinutes, in: 5...720, step: 5)
                Button("Log \(logMinutes) minutes") { Task { await logTime(ticket) } }
                ForEach(card.time) { entry in
                    LabeledContent(entry.mine ? "You" : entry.who,
                                   value: entry.running ? "Running" : "\(Int(entry.minutes ?? 0)) min")
                }
            } header: {
                Text("Time")
            } footer: {
                Text("Starting work marks it In progress, so the requester sees someone is on it.")
            }
        }
        if card.mayUseSupplies || !card.supplies.isEmpty {
            Section("Supplies") {
                ForEach(card.supplies) { supply in
                    LabeledContent(supply.name, value: JSONValue.number(supply.quantity).text ?? "")
                }
                if card.mayUseSupplies, !card.stock.isEmpty {
                    Picker("Supply", selection: $supplyKey) {
                        Text("Choose a supply").tag("")
                        ForEach(card.stock) { item in
                            Text("\(item.name) (\(JSONValue.number(item.onHand).text ?? "0") on hand)").tag(item.key)
                        }
                    }
                    if !supplyKey.isEmpty {
                        Stepper("How many: \(supplyCount)", value: $supplyCount, in: 1...maxCount(card))
                        Button {
                            askSupply = true
                        } label: {
                            Label("Take from stock", systemImage: "shippingbox")
                        }
                    }
                }
            }
        }
        costSection(card)
        Section {
            NoteComposer(note: $note)
            HStack {
                Button("Save note") { Task { await saveNote(ticket) } }
                    .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
                if card.mayWork, !card.otherStatuses.isEmpty {
                    Menu("Status: \(ticket.status)") {
                        ForEach(card.otherStatuses, id: \.self) { status in
                            Button(status) { newStatus = status }
                        }
                    }
                }
            }
            .buttonStyle(.borderless)
        } header: {
            Text("Say what fixed it")
        } footer: {
            Text("Type it or tap Speak. You need a note to resolve it.")
        }
        Section {
            if resolving == nil {
                Button {
                    problem = nil
                    let english = NoteText.english(of: note)
                    withAnimation {
                        resolving = (ResolveReview.card(for: ticket, card: card, note: english),
                                     ResolveReview.decision(for: ticket, card: card, note: english))
                    }
                } label: {
                    Label("Check and resolve", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                }
            }
        }
        if let resolving {
            Section {
                DecisionCardView(card: resolving.card, decision: resolving.decision, busy: working) { option, _ in
                    Task { await resolve(ticket, option) }
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    @ViewBuilder private func costSection(_ card: ITTicketCard) -> some View {
        if card.jobCost > 0 {
            Section {
                LabeledContent("Job cost", value: card.jobCost.formatted(.currency(code: "USD")))
                LabeledContent("Labor", value: "\(Int(card.minutes)) min, \(card.laborCost.formatted(.currency(code: "USD")))")
                LabeledContent("Supplies", value: card.supplyCost.formatted(.currency(code: "USD")))
            }
        }
    }

    @ViewBuilder private func assignSection(_ ticket: ITTicket, _ card: ITTicketCard) -> some View {
        if let rec = card.recommendation, let person = card.recommendedPerson,
           let member = card.team.first(where: { $0.id == person }) {
            Section {
                CheckCardView(card: rec)
                Button {
                    assignTo = member
                } label: {
                    Label(rec.verdict, systemImage: "person.fill.checkmark")
                        .font(.headline)
                }
            } header: {
                Text("Recommended")
            }
        }
        Section {
            if card.team.isEmpty {
                Text("No one in the Technology department was found to assign.")
                    .foregroundStyle(.secondary)
            } else {
                Menu {
                    ForEach(card.team) { member in
                        Button("\(member.name), \(member.open) open") { assignTo = member }
                    }
                } label: {
                    Label(ticket.assignee == nil ? "Assign it" : "Assign it to someone else", systemImage: "person.badge.plus")
                }
            }
            if !card.priorities.isEmpty {
                Menu {
                    ForEach(card.priorities, id: \.self) { level in
                        Button(level) { newPriority = level }
                            .disabled(level == ticket.priority)
                    }
                } label: {
                    Label("Priority: \(ticket.priority)", systemImage: "flag.fill")
                }
            }
        } header: {
            Text("Assign")
        }
    }

    /// A reply the person who sent the ticket reads (0358). A note stays IT's own.
    @ViewBuilder private func replySection(_ ticket: ITTicket, _ card: ITTicketCard) -> some View {
        Section {
            TextField("Reply to \(CampusScreens.plain(ticket.requester))", text: $reply, axis: .vertical)
            Button("Send reply") { Task { await sendReply(ticket, then: nil) } }
                .disabled(StaffHelp.replyArgs(ticket.id, body: reply) == nil)
            if !ticket.isDone, !card.sentByMe {
                Button("Send and wait for their answer") { Task { await sendReply(ticket, then: .wait) } }
                    .disabled(StaffHelp.replyArgs(ticket.id, body: reply) == nil)
            }
        }
    }

    // MARK: Doing

    private func sendReply(_ ticket: ITTicket, then: StaffHelp.After?) async {
        guard let args = StaffHelp.replyArgs(ticket.id, body: reply, then: then) else { return }
        await run(.reply_it_ticket, args, saying: "Sent. They are told.")
        if problem == nil { reply = "" }
    }

    private func supplyName(_ card: ITTicketCard) -> String {
        card.stock.first { $0.key == supplyKey }?.name ?? "supplies"
    }

    private func maxCount(_ card: ITTicketCard) -> Int {
        let onHand = card.stock.first { $0.key == supplyKey }?.onHand ?? 1
        return max(1, min(50, Int(onHand)))
    }

    private func load() async {
        card = await model.itTicketCard(id)
    }

    private func run(_ call: ServerCall, _ args: JSONValue, saying success: String) async {
        working = true
        defer { working = false }
        done = nil
        problem = await model.act(call, args)
        if problem == nil { done = success }
        await load()
        await model.loadITTickets()
    }

    /// A Spanish note is translated before it is saved, so every reader of the ticket can follow it.
    private func needsEnglish() -> Bool {
        guard NoteComposer.needsEnglish(note) else { return false }
        problem = "Tap Translate to English first, so the ticket has your note in English too."
        return true
    }

    private func startTimer(_ ticket: ITTicket) async {
        await run(.start_it_timer, ITTicketArgs.timer(ticket.id), saying: "The timer is running on \(ticket.id).")
    }

    private func stopTimer(_ ticket: ITTicket) async {
        await run(.stop_it_timer, ITTicketArgs.stopTimer(ticket.id, note: nil), saying: "Your time on \(ticket.id) is logged.")
    }

    private func logTime(_ ticket: ITTicket) async {
        await run(.log_it_time, ITTicketArgs.logTime(ticket.id, minutes: logMinutes, note: nil),
                  saying: "\(logMinutes) minutes logged on \(ticket.id).")
    }

    private func saveNote(_ ticket: ITTicket) async {
        if needsEnglish() { return }
        await run(.update_it_ticket, ITTicketArgs.note(ticket.id, NoteText.english(of: note)), saying: "Your note is saved.")
    }

    private func setStatus(_ ticket: ITTicket) async {
        guard let status = newStatus else { return }
        newStatus = nil
        if needsEnglish() { return }
        await run(.update_it_ticket, ITTicketArgs.status(ticket.id, status, note: NoteText.english(of: note)),
                  saying: "\(ticket.id) is now \(status).")
    }

    private func setPriority(_ ticket: ITTicket) async {
        guard let level = newPriority else { return }
        newPriority = nil
        await run(.update_it_ticket, ITTicketArgs.priority(ticket.id, level), saying: "\(ticket.id) is now \(level) priority.")
    }

    private func take(_ ticket: ITTicket) async {
        guard let me = card?.myID else { return }
        await run(.update_it_ticket, ITTicketArgs.assign(ticket.id, to: me), saying: "\(ticket.id) is yours.")
    }

    private func assign(_ ticket: ITTicket) async {
        guard let member = assignTo else { return }
        assignTo = nil
        await run(.update_it_ticket, ITTicketArgs.assign(ticket.id, to: member.id), saying: "\(ticket.id) is assigned to \(member.name).")
    }

    private func useSupply(_ ticket: ITTicket) async {
        let name = card.map(supplyName) ?? "supplies"
        let count = supplyCount
        await run(.use_it_supply, ITTicketArgs.useSupply(ticket.id, item: supplyKey, quantity: Double(count)),
                  saying: "\(count) \(name) taken for \(ticket.id).")
        if problem == nil {
            supplyKey = ""
            supplyCount = 1
        }
    }

    private func resolve(_ ticket: ITTicket, _ option: Decision.Option) async {
        if needsEnglish() { return }
        let english = NoteText.english(of: note)
        switch option.choice {
        case .approve:
            await run(.update_it_ticket, ITTicketArgs.resolve(ticket.id, note: english), saying: "\(ticket.id) is resolved. Nice work.")
        case .hold:
            await run(.update_it_ticket, ITTicketArgs.status(ticket.id, "Waiting on parts", note: english),
                      saying: "\(ticket.id) is waiting on parts.")
        case .decline: break
        }
        withAnimation { resolving = nil }
    }
}

/// The technician's tickets, and for a dispatcher the new ones nobody has yet (my_it_tickets).
struct ITTicketsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            // Each row on its own pane, with its due color on the edge (0299): red past due, yellow due within 24
            // hours, green with time to do it.
            Group {
                if let list = model.itTickets {
                    Section {
                        NavigationLink { TechnologyTicketsView() } label: {
                            Label("Search every ticket", systemImage: "magnifyingglass")
                        }
                        .listRowBackground(RowPane())
                    }
                    if list.open.isEmpty {
                        Section {
                            Text("No tickets are assigned to you right now.")
                                .foregroundStyle(.secondary)
                                .listRowBackground(RowPane())
                        }
                    } else {
                        Section("Assigned to you") {
                            ForEach(list.open) { ticket in
                                NavigationLink(value: Route.ticket(ticket.id)) { ITTicketRow(ticket: ticket) }
                                    .listRowBackground(RowPane(due: ticket.dueStatus()))
                            }
                        }
                    }
                    if list.mayAssign, !list.waiting.isEmpty {
                        Section {
                            ForEach(list.waiting) { ticket in
                                NavigationLink(value: Route.ticket(ticket.id)) { ITTicketRow(ticket: ticket) }
                                    .listRowBackground(RowPane(due: ticket.dueStatus()))
                            }
                        } header: {
                            Text("New, nobody has them")
                        } footer: {
                            Text("Open one to assign it. The card recommends who should take it.")
                        }
                    }
                    if !list.finished.isEmpty {
                        Section("Resolved this week") {
                            ForEach(list.finished) { ticket in
                                NavigationLink(value: Route.ticket(ticket.id)) { ITTicketRow(ticket: ticket) }
                                    .listRowBackground(RowPane(due: ticket.dueStatus()))
                            }
                        }
                    }
                } else {
                    Section {
                        Text("IT tickets are not part of your job here.")
                            .foregroundStyle(.secondary)
                            .listRowBackground(RowPane())
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("IT tickets")
        .refreshable { await model.loadITTickets() }
        .task { await model.loadITTickets() }
    }
}

/// One ticket in a list: what, where, and how urgent, with a shape as well as a color.
struct ITTicketRow: View {
    let ticket: ITTicket

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: ticket.isDone ? "checkmark.circle.fill" : Tone.symbol(ticket.tone))
                .foregroundStyle(ticket.isDone ? .green : Tone.color(ticket.tone))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(ticket.title)
                    .multilineTextAlignment(.leading)
                Text([ticket.id, ticket.place, ticket.priority, ticket.status].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if !ticket.isDone, ticket.sla == "Breached" || ticket.sla == "At risk" {
                    Text(ticket.deadline)
                        .font(.footnote)
                        .foregroundStyle(Tone.color(ticket.tone))
                }
                if let due = ticket.dueStatus() {
                    DueBadge(status: due, due: nil)
                        .padding(.top, 2)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
