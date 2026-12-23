import K12StackCore
import SwiftUI

/// Everything waiting on the person, not only the first few on the home screen. Each card's edge says how close it is
/// to its due date (0299): red past due, yellow due within 24 hours, green with time to do it, and none without a date.
struct WaitingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            if model.checkingWork {
                ProgressView { Text(model.work.isEmpty ? "Getting your to-dos" : "Checking for changes") }
                    .listRowBackground(RowPane())
            } else if model.work.isEmpty {
                Text("Nothing is waiting on you.")
                    .foregroundStyle(.secondary)
                    .listRowBackground(RowPane())
            }
            // Each row on its own pane, with its due color on the edge.
            ForEach(model.work) { item in
                NavigationLink(value: Route.toDo(item.id)) {
                    WorkItemRow(item: item)
                }
                .listRowBackground(RowPane(due: item.dueStatus()))
            }
            // Signatures wait in this list (0299). The envelopes a person sent, to remind or void, are one step away.
            Section {
                SignaturesListLink()
                    .listRowBackground(RowPane())
            }
        }
        .glassList()
        .navigationTitle("Waiting on you")
        .refreshable { await model.reload() }
    }
}

struct WorkItemRow: View {
    let item: WorkItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
                .multilineTextAlignment(.leading)
            if !item.detail.isEmpty {
                Text(item.detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            if let status = item.dueStatus() {
                DueBadge(status: status, due: item.due)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One thing waiting on the person, walked through the decision card: the stack's own checks (my_work_review) tick
/// in one at a time, then the recommendation with its evidence, then Approve, Hold or Decline where the phone can
/// decide it. Each choice runs the stack's own function. A work order is assigned, updated or closed right on the
/// card; anything else the phone can't decide yet is finished in K12 Stack on the web.
struct ToDoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let itemID: String
    /// The item as a guided answer gave it, for when the list has not loaded it yet.
    var fallback: WorkItem? = nil

    @State private var review: ToDoReview?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var loaded = false
    /// Kept once loaded, so the card stays while the list reloads after a decision.
    @State private var held: WorkItem?
    /// This phone has no Face ID key yet: the hours a newly added phone waits (0273).
    @State private var faceIDSetUp: Int?
    @State private var addingPhone = false

    private var item: WorkItem? { model.work.first { $0.id == itemID } ?? held ?? fallback }

    var body: some View {
        List {
            GlassRows {
                if let done {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                } else if let item {
                    if let card = review?.card {
                        Section {
                            DecisionCardView(card: card, decision: decision(item), busy: working) { option, reason in
                                Task { await decide(option, reason: reason, item: item) }
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                        if let review, !review.files.isEmpty {
                            RecordFilesSection(files: review.files, header: "Open before you decide")
                        }
                        if let next = review?.next {
                            WhoIsNextSection(next: next)
                        }
                    } else {
                        Section {
                            WorkItemRow(item: item)
                        }
                        if !loaded {
                            Section {
                                ProgressView("Running the checks")
                            }
                        } else if let review, !review.allowed {
                            Section {
                                Text(review.reason ?? "This is not on your list any more.")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    if let problem {
                        Section {
                            Label(problem, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    if let hours = faceIDSetUp {
                        Section {
                            Button {
                                Task { await addPhone() }
                            } label: {
                                Label("Add this phone for Face ID approvals", systemImage: "faceid")
                            }
                            .disabled(addingPhone)
                        } footer: {
                            Text("Approving money takes Face ID on this phone. A newly added phone can approve after \(hours) hours, in case someone else added it, and you're told when a phone is added. Until then, approve it on the website.")
                        }
                    }
                    if decision(item) == nil || review?.card == nil {
                        next(item)
                    }
                } else {
                    Section {
                        Text("This is not waiting on you any more.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Waiting on you")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func decision(_ item: WorkItem) -> Decision? {
        Decision.make(for: item, tone: review?.card?.tone, recommend: review?.recommend)
    }

    /// Where the to-do goes when the card can't decide it on the phone.
    @ViewBuilder private func next(_ item: WorkItem) -> some View {
        switch ToDoReview.action(for: item) {
        case let .workOrder(id):
            // Assign, update or close it right here, by what the server says this person may do.
            WorkOrderQuickActions(id: id)
        case .leave:
            EmptyView()
        case let .payApp(cc):
            Section {
                NavigationLink(value: Route.payApp(cc)) {
                    Label("Upload the pay application", systemImage: "doc.badge.plus")
                }
            } footer: {
                Text("Scan it or choose the PDF, check the lines, and send it to the construction manager.")
            }
        case let .release(run):
            Section {
                NavigationLink(value: Route.release(run)) {
                    Label("Release with Face ID", systemImage: "faceid")
                }
            } footer: {
                Text("See every invoice in the run and who approved it, then confirm it's you with Face ID.")
            }
        case let .inspection(vehicle, kind):
            Section {
                NavigationLink(value: Route.inspection(vehicle, kind)) {
                    Label("Start the \(kind.title.lowercased())", systemImage: "checklist")
                }
            } footer: {
                Text("Pass or fail each item on the checklist. A failed critical item takes the bus out of service.")
            }
        case let .ticket(id):
            Section {
                NavigationLink(value: Route.ticket(id)) {
                    Label("Open \(id)", systemImage: "desktopcomputer")
                }
            } footer: {
                Text("See who's on it, start the timer, take supplies, add a note and resolve it, all on the phone.")
            }
        case let .coding(id):
            Section {
                NavigationLink(value: Route.coding(id)) {
                    Label("Choose the account", systemImage: "list.bullet.rectangle")
                }
            } footer: {
                Text("See what the contract, procurement and budget checks say for each account before you code it.")
            }
        case let .invoiceException(id):
            Section {
                NavigationLink(value: Route.invoiceException(id)) {
                    Label("Resolve \(id)", systemImage: "doc.text.magnifyingglass")
                }
            } footer: {
                Text("See the invoice beside its order, what each way pays, and resolve it or put it on hold.")
            }
        case let .planningReview(objective, window):
            Section {
                NavigationLink(value: Route.planningReview(objective, window)) {
                    Label("Write the review", systemImage: "chart.line.uptrend.xyaxis")
                }
            } footer: {
                Text("See where the objective stands against its target, say where implementation stands, and file it.")
            }
        case let .federalEvidence(id):
            Section {
                NavigationLink(value: Route.federalEvidence(id)) {
                    Label("File the documentation", systemImage: "tray.and.arrow.up")
                }
            } footer: {
                Text("Scan or choose the file, or reuse one you filed, then submit it for review.")
            }
        case let .tripSchedule(id):
            Section {
                NavigationLink(value: Route.tripSchedule(id)) {
                    Label("Put a bus on it", systemImage: "bus.fill")
                }
            } footer: {
                Text("Pick the buses and drivers and see what the district's checks say before the trip goes to its approver.")
            }
        case let .busIncident(id):
            Section {
                NavigationLink(value: Route.busIncident(id)) {
                    Label("Open the incident", systemImage: "exclamationmark.bubble")
                }
            } footer: {
                Text("Read what happened, pick the behavior and file it in Student Records.")
            }
        case let .elevate(step):
            Section {
                NavigationLink(value: Route.elevate(step, item: item)) {
                    Label(Self.elevateLabel(step), systemImage: "person.text.rectangle")
                }
            } footer: {
                Text("Each step runs under Elevate's own rules, with the dates they set and who acts next.")
            }
        case let .cleanliness(location):
            Section {
                NavigationLink(value: Route.cleanlinessInspect(location)) {
                    Label("Start the inspection", systemImage: "sparkles")
                }
            } footer: {
                Text("Rate each area from 1, the cleanest, to 5. Areas at the district's follow-up level go to the custodial team as a work order.")
            }
        case let .doorWalk(campus):
            Section {
                NavigationLink(value: Route.safetyDoors(campus)) {
                    Label("Start the door walk", systemImage: "door.left.hand.closed")
                }
            } footer: {
                Text("Check that each exterior door is closed, latched and locked. A door with a problem goes to repair, then a re-check.")
            }
        case let .recheck(id):
            Section {
                NavigationLink(value: Route.safetyReport(id)) {
                    Label("Re-check it", systemImage: "lock.rotation")
                }
            } footer: {
                Text("See what was wrong and what was done, then say whether it passes.")
            }
        case let .contract(id, fix):
            Section {
                NavigationLink(value: Route.contractReview(id)) {
                    Label("See what was found", systemImage: "doc.text.magnifyingglass")
                }
                if fix {
                    NavigationLink(value: Route.contractFix(id)) {
                        Label("Send the corrected copy", systemImage: "doc.viewfinder")
                    }
                } else if let link = model.webLink(item.link) {
                    Button {
                        openURL(link)
                    } label: {
                        Label("Finish in K12 Stack", systemImage: "safari")
                    }
                }
            } footer: {
                Text(fix ? "Purchasing sent it back. Read what to change, then scan or choose the corrected copy." : LocalizedStringKey(OnTheWebsite.contractReview))
            }
        case .signature:
            Section {
                NavigationLink(value: Route.signing(item)) {
                    Label("Read and sign with Face ID", systemImage: "signature")
                }
            } footer: {
                Text("Read the document and the district's words on signing electronically, fill in your part, then sign. Face ID confirms it's you.")
            }
        case .subDays:
            Section {
                NavigationLink {
                    TimeSubDaysView()
                } label: {
                    Label("Confirm the days", systemImage: "checkmark.circle")
                }
            } footer: {
                Text("Say who worked. A confirmed day goes to payroll at the substitute's daily rate.")
            }
        case let .myTicket(id):
            Section {
                NavigationLink(value: Route.myTicket(id)) {
                    Label("Read it and answer", systemImage: "bubble.left.and.bubble.right")
                }
            } footer: {
                Text("IT can't go on until you answer. Your reply puts the ticket back to work.")
            }
        case .guideDesk:
            Section {
                NavigationLink {
                    GuideDeskView()
                } label: {
                    Label("Open the guides on the way", systemImage: "text.book.closed")
                }
            } footer: {
                Text("Read each one, then approve it or say what to change. Never one you wrote.")
            }
        case let .form(open):
            Section {
                NavigationLink {
                    FormOpenView(open: open)
                } label: {
                    Label("Open it", systemImage: "list.clipboard")
                }
            } footer: {
                Text("Fill it in or decide it here. Nobody approves their own.")
            }
        case .myTeam:
            Section {
                NavigationLink {
                    TimeTeamView()
                } label: {
                    Label("Open My team", systemImage: "person.2.badge.gearshape")
                }
            } footer: {
                Text("Enter the day the work was finished. It goes on the next check once you confirm it.")
            }
        case .web:
            if let open = GovernanceScreens.desk(item.link), let screen = open.screen {
                // A grievance to hear, records to sign for, a legal hold to read or review (0363, 0364).
                Section {
                    NavigationLink {
                        GovernanceScreenView(stack: "governance", screen: screen, title: screen, ref: open.ref)
                    } label: {
                        Label("Open \(screen)", systemImage: "arrow.right.circle")
                    }
                }
            } else if let link = model.webLink(item.link) {
                Section {
                    Button {
                        openURL(link)
                    } label: {
                        Label("Finish in K12 Stack", systemImage: "safari")
                    }
                } footer: {
                    if let why = OnTheWebsite.reason(for: item.source, key: item.key) {
                        // The district keeps these on the website on purpose (a state filing; Business and Finance).
                        Text(LocalizedStringKey(why))
                    } else {
                        Text("This kind of decision is not on the phone yet.")
                    }
                }
            }
        }
    }

    private func load() async {
        guard let item, review == nil else { return }
        held = item
        defer { loaded = true }
        do {
            let reply = try await Backend.shared.call(.my_work_review, ToDoReview.reviewArgs(item))
            review = ToDoReview(json: reply, title: item.title)
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func decide(_ option: Decision.Option, reason: String, item: WorkItem) async {
        guard let call = option.call, let args = Decision.args(option, item: item, reason: reason) else {
            withAnimation { done = Decision.done(option) }
            return
        }
        working = true
        defer { working = false }
        if option.faceID {
            // A department's money approval: Face ID, checked by the district, then the stack's own approval (0273).
            switch await model.approveWithFaceID(item, note: reason) {
            case .done:
                withAnimation { done = Decision.done(option) }
            case let .setUp(hours):
                faceIDSetUp = hours
                problem = nil
            case let .waiting(until):
                problem = Self.waitWords(until)
            case let .stopped(words):
                problem = words
            }
            return
        }
        problem = await model.act(call, args)
        if problem == nil {
            withAnimation { done = Decision.done(option) }
        }
    }

    private func addPhone() async {
        addingPhone = true
        defer { addingPhone = false }
        let result = await model.addReleasePhone()
        if result.allowed { faceIDSetUp = nil }
        problem = result.say
    }

    private static func waitWords(_ until: Date?) -> String {
        guard let until else { return String(localized: "This phone can't approve with Face ID yet. Until it can, approve it on the website.") }
        return String(localized: "This phone can approve with Face ID from \(until.formatted(date: .abbreviated, time: .shortened)). Until then, approve it on the website.")
    }

    private static func elevateLabel(_ step: ElevateStep) -> LocalizedStringKey {
        switch step {
        case .mine: return "Open my appraisal"
        case .appraisal: return "Open the appraisal"
        case .visit: return "Finish and share the feedback"
        case .conference: return "Record the conference"
        }
    }

}
