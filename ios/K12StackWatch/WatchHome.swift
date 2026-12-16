import K12StackCore
import SwiftUI

struct WatchHome: View {
    @Environment(WatchModel.self) private var desk

    var body: some View {
        NavigationStack {
            List {
                if !desk.message.isEmpty {
                    Text(LocalizedStringKey(desk.message))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let snapshot = desk.snapshot {
                    Section("Urgent work orders") {
                        if snapshot.jobs.isEmpty {
                            Text("Nothing urgent is assigned to you.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(snapshot.jobs) { job in
                            NavigationLink(value: Destination.job(job)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(job.title).lineLimit(2)
                                    Text("\(job.id) · \(job.priority)")
                                        .font(.footnote)
                                        .foregroundStyle(job.priority == "Emergency" ? .red : .orange)
                                }
                            }
                        }
                    }
                    Section("Waiting on you") {
                        if !snapshot.approvalsOn {
                            Text("Turn on Approve from Apple Watch in K12 Stack Settings on your iPhone.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else if snapshot.approvals.isEmpty {
                            Text("Nothing the watch can approve.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(snapshot.approvals) { item in
                            NavigationLink(value: Destination.approval(item)) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.heading).font(.footnote).foregroundStyle(.secondary)
                                    Text(item.title).lineLimit(2)
                                }
                            }
                        }
                    }
                }
                Button {
                    Task { await desk.look() }
                } label: {
                    Label(desk.working ? "Checking…" : "Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(desk.working)
            }
            .navigationTitle("K12 Stack")
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case let .job(job): JobView(job: job)
                case let .approval(item): ApprovalView(item: item)
                }
            }
        }
        .task { await desk.look() }
    }
}

enum Destination: Hashable {
    case job(WatchJob)
    case approval(WatchApproval)
}

/// One urgent work order: a tap starts it, and a spoken note closes it.
struct JobView: View {
    @Environment(WatchModel.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let job: WatchJob
    @State private var note = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(job.title).font(.headline)
                Text([job.campus, job.room].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote).foregroundStyle(.secondary)
                Text("\(job.id) · \(job.status)").font(.footnote)
                if !job.started {
                    Button("Start") {
                        Task { if await desk.send(.start(workOrder: job.id)) { dismiss() } }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(desk.working)
                }
                // The watch's own dictation fills this in when the person taps it and speaks.
                TextField("Say what you did", text: $note)
                Button("Close work order") {
                    Task { if await desk.send(.close(workOrder: job.id, note: note)) { dismiss() } }
                }
                .disabled(desk.working || WatchDesk.cleanNote(note) == nil)
                if !desk.message.isEmpty {
                    Text(LocalizedStringKey(desk.message)).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle(job.id)
    }
}

/// One to-do: Approve goes ahead only when the stack's own checks all pass, read fresh on the iPhone.
struct ApprovalView: View {
    @Environment(WatchModel.self) private var desk
    @Environment(\.dismiss) private var dismiss
    let item: WatchApproval

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.heading).font(.footnote).foregroundStyle(.secondary)
                Text(item.title).font(.headline)
                if !item.detail.isEmpty { Text(item.detail) }
                Button("Approve") {
                    Task { if await desk.send(.approve(item: item.id)) { dismiss() } }
                }
                .buttonStyle(.borderedProminent)
                .disabled(desk.working)
                Text("Approves only when every check passes. Anything else waits for you on your iPhone.")
                    .font(.footnote).foregroundStyle(.secondary)
                if !desk.message.isEmpty {
                    Text(LocalizedStringKey(desk.message)).font(.footnote)
                }
            }
        }
    }
}
