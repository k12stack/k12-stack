import K12StackCore
import SwiftUI

/// Today's runs of the driver or aide, on My bus. A run whose riders have needs from a plan opens them.
struct BusRunsSection: View {
    let runs: [MyBus.Run]

    var body: some View {
        if !runs.isEmpty {
            Section("Today's runs") {
                ForEach(runs) { run in
                    if run.needs > 0 {
                        NavigationLink {
                            BusRunNeedsView(run: run)
                        } label: {
                            row(run)
                        }
                    } else {
                        row(run)
                    }
                }
            }
        }
    }

    private func row(_ run: MyBus.Run) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(run.name)
            Text(run.words).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What the riders of one run need today (tr_my_run_needs), for its driver and aide only. The opening is on record, and the
/// kind of plan is never shown. A note opens with a reason (tr_need_reveal), as on the website.
struct BusRunNeedsView: View {
    let run: MyBus.Run
    @State private var needs: RunNeeds?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let needs, needs.allowed {
                    Section {
                        if needs.riders.isEmpty {
                            Text("No rider on this run has needs from a plan today.").foregroundStyle(.secondary)
                        }
                        ForEach(needs.riders) { rider in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(rider.name).font(.headline)
                                Text(rider.need.words)
                                if rider.hasNote {
                                    NavigationLink("Open the note") { BusRiderNoteView(rider: rider) }.font(.footnote)
                                }
                            }
                        }
                    } footer: {
                        Text("Opening this is on record. Keep it to yourself and the people on the bus.")
                    }
                } else if let said = needs?.reason ?? problem {
                    Section { Label(said, systemImage: "lock") }
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("What riders need")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .task { if needs == nil { await load() } }
    }

    private func load() async {
        do {
            needs = RunNeeds(json: try await Backend.shared.call(.tr_my_run_needs, RunNeeds.args(run: run.id)))
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One rider's note from the plan: it opens with a reason, and the opening is kept.
private struct BusRiderNoteView: View {
    let rider: RunNeeds.Rider
    @State private var reason = ""
    @State private var need: TRNeed?
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let need {
                    Section {
                        Text(need.note ?? "No note.")
                    } header: {
                        Text(rider.name)
                    } footer: {
                        Text("Opened for: \(reason). This opening is on record.")
                    }
                } else {
                    Section {
                        TextField("Why are you opening it?", text: $reason, axis: .vertical).lineLimit(2...5)
                        Button {
                            Task { await open() }
                        } label: {
                            if working { ProgressView() } else { Text("Open").fontWeight(.semibold) }
                        }
                        .disabled(working)
                    } header: {
                        Text("Open the note for \(rider.name)")
                    } footer: {
                        Text("A few words someone could read later. Your name, the time and this reason are kept.")
                    }
                }
                if let problem {
                    Section { Text(problem).foregroundStyle(Color.red) }
                }
            }
        }
        .glassList()
        .navigationTitle("Note")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }

    private func open() async {
        if let missing = TRRidersHome.reasonProblem(reason) {
            problem = missing
            return
        }
        working = true
        defer { working = false }
        do {
            let opened = TRNeed(json: try await Backend.shared.call(.tr_need_reveal, TRSpecialHome.revealArgs(rider: rider.rider, reason: reason)))
            if opened.allowed {
                need = opened
                problem = nil
            } else {
                problem = opened.reason ?? "K12 Stack did not open it."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
