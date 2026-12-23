import K12StackCore
import SwiftUI
import UIKit

// Receiving an order on the dock, line by line (0379): the open orders the person can see, one order with what is still
// to come and who counted the rest, a count, and goods that go back. The district's server checks who may receive, and
// an order's approver never can. Changing an order, billing and paying stay on the K12 Stack website.

/// The open orders this person can see, to receive without scanning a packing slip.
struct ReceiveOrdersView: View {
    @Environment(AppModel.self) private var model
    @State private var form: DeliveryForm?

    var body: some View {
        List {
            GlassRows {
                if let form {
                    if form.allowed {
                        Section {
                            if form.orders.isEmpty {
                                Text("No open order is waiting to come in.").foregroundStyle(.secondary)
                            }
                            ForEach(form.orders) { order in
                                NavigationLink {
                                    OrderLinesView(order: order.id)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(order.id), \(order.vendor)").fontWeight(.semibold)
                                        if let what = order.what {
                                            Text(what).font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        if let stop = order.stop {
                                            Text(stop).font(.footnote).foregroundStyle(.secondary)
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        } footer: {
                            Text("With a packing slip, use Scan a document: it reads the order number and the counts for you.")
                        }
                    } else {
                        Section { Text(form.reason ?? String(localized: "You can't receive orders.")).foregroundStyle(.secondary) }
                    }
                } else {
                    Section { ProgressView("Getting the orders") }
                }
            }
        }
        .glassList()
        .navigationTitle("Receive an order")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .task { form = await model.deliveryForm(text: nil, po: nil) }
        .refreshable { form = await model.deliveryForm(text: nil, po: nil) }
    }
}

/// One order: its lines, what has come in, and a count of what came now or goes back.
struct OrderLinesView: View {
    let order: String

    @Environment(AppModel.self) private var model
    @State private var answer: OrderLines?
    @State private var counts: [Int: String] = [:]
    @State private var returning = false
    @State private var allHere = false
    @State private var note = ""
    @State private var confirming = false
    @State private var sending = false
    @State private var result: UploadResult?

    var body: some View {
        List {
            GlassRows {
                if let answer {
                    if answer.allowed {
                        about(answer)
                        if let result { UploadOutcome(result: result) }
                        count(answer)
                        lines(answer)
                        history(answer)
                    } else {
                        Section { Text(answer.reason ?? String(localized: "This order isn't open to you.")).foregroundStyle(.secondary) }
                    }
                } else {
                    Section { ProgressView("Getting the order") }
                }
            }
        }
        .glassList()
        .navigationTitle(order)
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .task { answer = await model.orderLines(order) }
        .refreshable { answer = await model.orderLines(order) }
    }

    @ViewBuilder private func about(_ answer: OrderLines) -> some View {
        Section {
            if let title = answer.title { Text(title).font(.headline) }
            LabeledContent("Vendor", value: answer.vendor)
            LabeledContent("Order total", value: Money.text(answer.amount))
            LabeledContent("Status", value: answer.status)
            if let stop = answer.stop, answer.status == "Issued" {
                Label(stop, systemImage: "hand.raised.fill").foregroundStyle(.orange)
            }
        }
    }

    private func missing(_ answer: OrderLines) -> String? {
        if counts.values.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty && Quantity.parse($0) == nil }) {
            return String(localized: "Each count is a number.")
        }
        if let line = answer.over(counts, returning: returning).first {
            return returning ? String(localized: "Only \(Quantity.text(line.received)) of \(line.name) came in.")
                : String(localized: "\(line.name) has \(Quantity.text(line.toCome)) left to come. Count that many, and ask Purchasing what to do with the rest.")
        }
        if !OrderLines.counted(counts) && !(answer.lines.isEmpty && allHere) {
            return returning ? String(localized: "Count what goes back.") : String(localized: "Count what came.")
        }
        if returning && note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return String(localized: "Say why it goes back.") }
        return nil
    }

    @ViewBuilder private func count(_ answer: OrderLines) -> some View {
        if answer.canReceive || answer.canReturn {
            Section {
                if answer.canReceive && answer.canReturn {
                    Picker("What happened", selection: $returning) {
                        Text("Something came").tag(false)
                        Text("Something goes back").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: returning) { _, _ in counts = [:] }
                }
                if answer.lines.isEmpty {
                    Toggle("Everything on the order is here", isOn: $allHere)
                }
                ForEach(returning ? answer.returnable : answer.open) { line in
                    countRow(line)
                }
                TextField(returning ? LocalizedStringKey("Why it goes back") : LocalizedStringKey("Damage, or anything short"), text: $note, axis: .vertical)
                    .lineLimit(1...4)
                Button {
                    confirming = true
                } label: {
                    if sending { ProgressView() } else { Text(returning ? LocalizedStringKey("Send it back") : LocalizedStringKey("Record what came")).font(.headline) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(sending || missing(answer) != nil)
            } header: {
                Text(returning ? LocalizedStringKey("What goes back") : LocalizedStringKey("Count what came"))
            } footer: {
                Text(missing(answer) ?? (returning ? String(localized: "The order opens again for a replacement. If none is coming, Purchasing takes it off the order on the website.")
                                         : String(localized: "Leave a line empty if none came. The order stays open for the rest.")))
            }
            .confirmationDialog(returning ? LocalizedStringKey("Send these back?") : LocalizedStringKey("Record this delivery?"), isPresented: $confirming, titleVisibility: .visible) {
                Button(returning ? LocalizedStringKey("Send it back") : LocalizedStringKey("Record what came")) { Task { await send(answer) } }
                Button("Not yet", role: .cancel) {}
            }
        }
    }

    private func countRow(_ line: OrderLines.Line) -> some View {
        let wrong = Quantity.parse(counts[line.id] ?? "") == nil && !(counts[line.id] ?? "").isEmpty
        let most = returning ? line.received : line.toCome
        return LabeledContent {
            TextField("0", text: Binding(get: { counts[line.id] ?? "" }, set: { counts[line.id] = $0 }))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.monospacedDigit())
                .foregroundStyle(wrong ? Color.red : Color.primary)
                .frame(minWidth: 70)
                .accessibilityLabel(returning ? LocalizedStringKey("How many \(line.name) go back") : LocalizedStringKey("How many \(line.name) came"))
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(line.name)
                Text(returning ? LocalizedStringKey("\(Quantity.text(most)) \(line.unit) came in") : LocalizedStringKey("\(Quantity.text(most)) \(line.unit) to come"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func lines(_ answer: OrderLines) -> some View {
        if !answer.lines.isEmpty {
            Section {
                ForEach(answer.lines) { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(line.number). \(line.name)")
                        Text("\(Quantity.text(line.ordered)) \(line.unit) ordered, \(Quantity.text(line.received)) received")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if let place = line.place {
                            Text(place).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Lines")
            }
        }
    }

    @ViewBuilder private func history(_ answer: OrderLines) -> some View {
        if !answer.deliveries.isEmpty {
            Section {
                ForEach(answer.deliveries) { delivery in
                    VStack(alignment: .leading, spacing: 2) {
                        Label(delivery.what, systemImage: delivery.isReturn ? "arrow.uturn.backward" : "shippingbox")
                        Text([delivery.day, delivery.by ?? "", delivery.note ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if let flag = delivery.flag {
                            Text(flag).font(.footnote).foregroundStyle(.orange)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Deliveries and returns")
            }
        }
    }

    private func send(_ order: OrderLines) async {
        guard !sending else { return }
        sending = true
        defer { sending = false }
        let done = returning ? await model.returnOrder(order, counts: counts, reason: note)
            : await model.receiveOrder(order, counts: counts, note: note, allHere: allHere)
        result = done
        guard done.allowed else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        counts = [:]
        note = ""
        allHere = false
        returning = false
        answer = await model.orderLines(self.order)
    }
}
