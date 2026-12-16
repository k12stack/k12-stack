import K12StackCore
import SwiftUI

/// Release a payment run with Face ID (Finance 0251). The screen shows the run, every invoice in it and who approved
/// each, and anything that holds it. Face ID is offered only when the district says the run is ready and every
/// approval is in place. Face ID is the last step, and it names the run and its total; the district checks the
/// phone's signature and releases as the person, with every rule a release has on the website.
struct ReleaseView: View {
    let run: String
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var state: ReleaseState?
    @State private var working = false
    @State private var outcome: UploadResult?

    @State private var released = false

    var body: some View {
        List {
            GlassRows {
                if let outcome { UploadOutcome(result: outcome) }
                if !released { content }
            }
        }
        .glassList()
        .navigationTitle("Release \(run)")
        .navigationBarTitleDisplayMode(.inline)
        .task { if state == nil { await load() } }
        .refreshable { if !released { await load() } }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case nil:
            Section { ProgressView() }
        case let .notAllowed(words):
            Section { Label(words, systemImage: "lock") }
        case let .setUp(hours):
            setUp(hours)
        case let .waiting(until):
            Section {
                if let until {
                    Label {
                        Text("This phone can release payment runs from \(until, format: .dateTime.weekday(.wide).month().day().hour().minute()).")
                    } icon: {
                        Image(systemName: "clock")
                    }
                } else {
                    Label("This phone was just added and can't release yet.", systemImage: "clock")
                }
            } footer: {
                Text("A newly added phone waits before it can release, in case someone else added it. Until then, release the run on the website.")
            }
            website
        case let .ready(challenge):
            facts(challenge.facts)
            Section {
                Button {
                    Task { await release(challenge) }
                } label: {
                    if working {
                        ProgressView()
                    } else {
                        Label("Release with \(ReleaseSigner.biometryName)", systemImage: "faceid")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            } footer: {
                Text("\(ReleaseSigner.biometryName) confirms it's you. Releasing marks these invoices paid and issues the payments. If one has to be taken back, Business and Finance voids it on the website.")
            }
        case let .stopped(words, facts):
            Section {
                Label(words, systemImage: "pause.circle")
            } footer: {
                Text("Nothing was released.")
            }
            if let facts { self.facts(facts) }
            website
        }
    }

    @ViewBuilder private func setUp(_ hours: Int) -> some View {
        if ReleaseSigner.isAvailable {
            Section {
                Text("Add this phone to release payment runs with \(ReleaseSigner.biometryName).")
                Button {
                    Task { await addPhone() }
                } label: {
                    if working { ProgressView() } else { Label("Add this phone", systemImage: "iphone.badge.plus") }
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            } footer: {
                Text("The key is made inside this phone and never leaves it, and it signs only after \(ReleaseSigner.biometryName). You'll get a notice that a phone was added. This phone can release \(hours) hours after you add it.")
            }
        } else {
            Section {
                Label("Set up Face ID on this phone to release payment runs from it.", systemImage: "faceid")
            } footer: {
                Text("Until then, release the run on the website.")
            }
        }
        website
    }

    @ViewBuilder private func facts(_ facts: ReleaseFacts) -> some View {
        Section("Payment run") {
            LabeledContent("Total", value: facts.totalText)
            LabeledContent("Invoices", value: "\(facts.invoices.count)")
            if !facts.runDate.isEmpty { LabeledContent("Run date", value: facts.runDate) }
            if let madeBy = facts.madeBy { LabeledContent("Made by", value: madeBy) }
        }
        Section {
            ForEach(facts.invoices) { invoice in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("\(invoice.vendor) · \(invoice.invoiceNumber)")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(invoice.amountText)
                            .font(.subheadline.monospacedDigit())
                    }
                    Label(invoice.approvals, systemImage: invoice.isApproved ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(invoice.isApproved ? Color.green : Color.orange)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Approvals")
        } footer: {
            Text(facts.approvalsInPlace ? "Every approval is in place." : "Not every approval is in place yet.")
        }
        if !facts.holds.isEmpty {
            Section("Held") {
                ForEach(facts.holds, id: \.self) { hold in
                    Label(hold, systemImage: "hand.raised.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    @ViewBuilder private var website: some View {
        if let link = model.webLink("#/business_office/payments") {
            Section {
                Button {
                    openURL(link)
                } label: {
                    Label("Open payment runs in K12 Stack", systemImage: "safari")
                }
            }
        }
    }

    private func load() async {
        state = await model.releaseState(run)
    }

    private func addPhone() async {
        working = true
        defer { working = false }
        outcome = await model.addReleasePhone()
        await load()
    }

    private func release(_ challenge: ReleaseChallenge) async {
        working = true
        defer { working = false }
        let result = await model.release(challenge)
        outcome = result
        if result.allowed { released = true } else { await load() }
    }
}
