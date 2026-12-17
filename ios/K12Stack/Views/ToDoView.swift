import K12StackCore
import SwiftUI

/// Everything waiting on the person, not only the first few on the home screen.
struct WaitingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            GlassRows {
                if model.work.isEmpty {
                    Text("Nothing is waiting on you.")
                        .foregroundStyle(.secondary)
                }
                ForEach(model.work) { item in
                    NavigationLink(value: Route.toDo(item.id)) {
                        WorkItemRow(item: item)
                    }
                }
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
        case .web:
            if let link = model.webLink(item.link) {
                Section {
                    Button {
                        openURL(link)
                    } label: {
                        Label("Finish in K12 Stack", systemImage: "safari")
                    }
                } footer: {
                    if item.source == "transportation.reports" {
                        // The district keeps this one on the website: it is filed in the State's own system.
                        Text("A state report is filed in the State's own system, so it stays on the website. The worksheet is there, and you mark it filed when it's in.")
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
        problem = await model.act(call, args)
        if problem == nil {
            withAnimation { done = Decision.done(option) }
        }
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
