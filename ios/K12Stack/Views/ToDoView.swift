import K12StackCore
import SwiftUI

/// Everything waiting on the person, not only the first few on the home screen.
struct WaitingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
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

/// One thing waiting on the person: the stack's own checks and advice (my_work_review), and the decision when
/// the phone can make it. A leave request is approved or denied with the HR stack's own functions; a work order
/// opens its own screen. Anything else is finished in K12 Stack on the web, for now.
struct ToDoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let itemID: String

    @State private var review: ToDoReview?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var note = ""
    @State private var askApprove = false
    @State private var askDeny = false

    private var item: WorkItem? { model.work.first { $0.id == itemID } }

    var body: some View {
        List {
            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } else if let item {
                Section {
                    WorkItemRow(item: item)
                }
                if let card = review?.card {
                    Section {
                        CheckCardView(card: card)
                            .listRowInsets(EdgeInsets())
                    }
                } else if let review, !review.allowed {
                    Section {
                        Text(review.reason ?? "This is not on your list any more.")
                            .foregroundStyle(.secondary)
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                decide(item)
            } else {
                Section {
                    Text("This is not waiting on you any more.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Waiting on you")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(working)
        .task { await load() }
        .confirmationDialog("Approve this leave request?", isPresented: $askApprove, titleVisibility: .visible) {
            Button("Approve") { Task { await approve() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Human Resource's leave rules are checked again before it is approved.")
        }
        .confirmationDialog("Deny this leave request?", isPresented: $askDeny, titleVisibility: .visible) {
            Button("Deny", role: .destructive) { Task { await deny() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your reason: \(note.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
    }

    @ViewBuilder private func decide(_ item: WorkItem) -> some View {
        switch ToDoReview.action(for: item) {
        case let .workOrder(id):
            Section {
                NavigationLink(value: Route.workOrder(id)) {
                    Label("Open the work order", systemImage: "wrench.and.screwdriver")
                }
            }
        case .leave:
            Section {
                TextField("A note for the employee (needed to deny)", text: $note, axis: .vertical)
                    .lineLimit(2...5)
                HStack {
                    Button("Approve") { askApprove = true }
                        .buttonStyle(.borderedProminent)
                    Spacer()
                    Button("Deny", role: .destructive) {
                        if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            problem = "Say why in the note, so the employee knows what to do next."
                        } else {
                            askDeny = true
                        }
                    }
                    .buttonStyle(.bordered)
                }
            } header: {
                Text("Your decision")
            } footer: {
                Text("Human Resource's own checks run again when you decide.")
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
                    Text("This kind of decision is not on the phone yet.")
                }
            }
        }
    }

    private func load() async {
        guard let item else { return }
        do {
            let reply = try await Backend.shared.call(.my_work_review, ToDoReview.reviewArgs(item))
            review = ToDoReview(json: reply, title: item.title)
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func approve() async {
        guard let item else { return }
        working = true
        defer { working = false }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        problem = await model.act(.approve_absence, ToDoReview.approveArgs(item.key, note: trimmed.isEmpty ? nil : trimmed))
        if problem == nil { done = "Approved." }
    }

    private func deny() async {
        guard let item else { return }
        working = true
        defer { working = false }
        problem = await model.act(.deny_absence, ToDoReview.denyArgs(item.key, note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
        if problem == nil { done = "Denied, with your reason." }
    }
}
