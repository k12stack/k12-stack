import K12StackCore
import SwiftUI
import UIKit

// What the person does with a scanned document (0310, 0311): a receipt to be reimbursed or put with a card charge, a
// delivery to count, a vendor's paper, a contract to review, or a document to keep. Each opens already filled in from
// the page. The person checks it, and the last button asks once more. Only then does the file leave the phone. The
// district's server runs every rule again and says who is next. Nothing here pays anyone.

/// A document and what K12 Stack said about it, handed to the next screen so nobody picks the file twice.
struct ScannedDocument: Hashable, Sendable {
    let document: PickedDocument
    let recognized: RecognizedDocument
}

/// The screen for the action the person chose.
struct DocumentStepView: View {
    let scanned: ScannedDocument
    let action: RecognizedDocument.Action

    var body: some View {
        switch action.id {
        case "invoice": InvoiceUploadView(scanned: scanned)
        case "requisition": QuoteUploadView(scanned: scanned)
        case "pay_app": PayAppChooserView(scanned: scanned)
        case "reimburse": ReceiptStepView(scanned: scanned)
        case "card": CardReceiptStepView(scanned: scanned, action: action)
        case "delivery": DeliveryStepView(scanned: scanned, order: action.po)
        case "vendor_file": VendorPaperStepView(scanned: scanned, item: action.item ?? scanned.recognized.kind)
        case "contract": ContractStepView(start: scanned.document)
        case "utility_bill": UtilityBillStepView(scanned: scanned)
        default: KeepDocumentStepView(scanned: scanned, order: action.po)
        }
    }
}

// MARK: - Shared pieces

/// A second way to finish a step, such as keeping a receipt as a draft.
private struct OtherWay {
    let label: LocalizedStringKey
    let run: @MainActor () async -> UploadResult
}

/// The frame every step shares: its fields, what is still missing, one button that asks before it sends, and what
/// happened. After it goes through, only the outcome and Done are left, so nothing is sent twice.
private struct DocumentStepForm<Fields: View>: View {
    let title: LocalizedStringKey
    let button: LocalizedStringKey
    /// The question asked before it goes, and what saying yes does.
    let ask: LocalizedStringKey
    let does: String
    /// What the person still has to fill in, or "" when the screen above already says why it can't go. Nil when it can.
    let missing: String?
    var other: OtherWay? = nil
    var after: @MainActor (UploadResult) -> Void = { _ in }
    let run: @MainActor () async -> UploadResult
    @ViewBuilder var fields: Fields

    @Environment(AppModel.self) private var model
    @State private var confirming = false
    @State private var sending = false
    @State private var result: UploadResult?

    var body: some View {
        List {
            GlassRows {
                if let result, result.allowed {
                    UploadOutcome(result: result)
                    Section { Button("Done") { model.path = [] } }
                } else {
                    fields
                    if let result { UploadOutcome(result: result) }
                    Section {
                        Button {
                            confirming = true
                        } label: {
                            if sending { ProgressView() } else { Text(button).font(.headline) }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(sending || missing != nil)
                        if let other {
                            Button {
                                Task { await finish(other.run) }
                            } label: {
                                Text(other.label)
                            }
                            .disabled(sending || missing != nil)
                        }
                    } footer: {
                        Text(missing ?? does)
                    }
                    .confirmationDialog(ask, isPresented: $confirming, titleVisibility: .visible) {
                        Button(button) { Task { await finish(run) } }
                        Button("Not yet", role: .cancel) {}
                    } message: {
                        Text(does)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }

    private func finish(_ step: @MainActor () async -> UploadResult) async {
        guard !sending else { return }
        sending = true
        defer { sending = false }
        let answer = await step()
        result = answer
        after(answer)
        if answer.allowed { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

/// The file the step is about.
private struct DocumentRow: View {
    let document: PickedDocument

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(document.name)
                Text(document.pages == 1 ? String(localized: "1 page") : String(localized: "\(document.pages) pages"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: document.isPicture ? "photo" : "doc.richtext")
        }
        .accessibilityElement(children: .combine)
    }
}

/// A day that may not have been readable. Until the person sets it, the form says it is missing and never guesses today.
private struct DayField: View {
    let label: LocalizedStringKey
    @Binding var day: Date?

    var body: some View {
        if let chosen = day {
            DatePicker(label, selection: Binding(get: { chosen }, set: { day = $0 }), displayedComponents: .date)
        } else {
            LabeledContent(label) {
                Button("Set the date") { day = Date() }
                    .buttonStyle(.borderless)
            }
        }
    }
}

private func day(_ iso: String?) -> Date? { iso.flatMap { UploadDates.date($0) } }

// MARK: - A receipt to be reimbursed

private struct ReceiptStepView: View {
    let scanned: ScannedDocument

    @Environment(AppModel.self) private var model
    @State private var form: ReceiptForm?
    @State private var merchant = ""
    @State private var on: Date?
    @State private var amount = ""
    @State private var tax = ""
    @State private var kind = "Other"
    @State private var purpose = ""
    @State private var account: String?
    /// One of the person's open reports to add to. Nil starts a new one.
    @State private var report: String?
    @State private var different = false
    @State private var asksDifferent = false
    /// The server's words when this same receipt is already on a report still in draft.
    @State private var asksReplace: String?
    @State private var replaces = false
    @State private var filled = false

    private var paid: Decimal? { Money.parse(amount) }
    private var iso: String? { on.map { UploadDates.iso($0) } }
    private var twin: Bool { asksDifferent || form?.duplicate != nil }

    private var missing: String? {
        guard let form else { return String(localized: "Checking what you can file.") }
        guard form.allowed else { return "" }
        if merchant.trimmingCharacters(in: .whitespaces).isEmpty { return String(localized: "Say who you paid.") }
        if on == nil { return String(localized: "Set the date on the receipt.") }
        if (paid ?? 0) <= 0 { return String(localized: "Enter what you paid.") }
        if purpose.trimmingCharacters(in: .whitespaces).isEmpty { return String(localized: "Say what it was for. Whoever approves it reads this.") }
        if report == nil, account == nil { return String(localized: "Choose the account it is charged to.") }
        if asksReplace != nil, !replaces { return String(localized: "Turn on the switch to correct that line, or go back.") }
        if twin, !different { return String(localized: "Check that this is not the same receipt, then turn on the switch.") }
        return nil
    }

    var body: some View {
        DocumentStepForm(title: "Receipt", button: "Send for approval", ask: "Send this receipt for approval?", does: form?.next ?? "",
                         missing: missing,
                         other: OtherWay(label: "Save it as a draft to add more", run: { await submit(send: false) }),
                         after: { answer in
                             if answer.needs == "duplicate_ok" { asksDifferent = true }
                             if answer.needs == "replace_ok" { asksReplace = answer.say }
                         },
                         run: { await submit(send: true) }) {
            Section {
                DocumentRow(document: scanned.document)
            } header: {
                Text("1. The receipt")
            }
            if let form, !form.allowed {
                Section {
                    Text(form.reason ?? String(localized: "You can't file expense reports.")).foregroundStyle(.secondary)
                }
            } else {
                facts
                charge
            }
        }
        .task {
            guard !filled else { return }
            let read = scanned.recognized
            merchant = read.field("merchant") ?? ""
            on = day(read.field("date"))
            amount = read.amount("amount") ?? ""
            tax = read.amount("tax") ?? ""
            filled = true
        }
        // The amount and the day decide whether it looks like one already sent, so the form asks again as they change.
        .task(id: "\(filled)|\(amount)|\(tax)|\(iso ?? "")") {
            guard filled else { return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            different = false
            asksDifferent = false
            let found = await model.receiptForm(amount: paid, tax: Money.parse(tax), date: iso)
            guard !Task.isCancelled else { return }
            form = found
        }
    }

    @ViewBuilder private var facts: some View {
        Section {
            TextField("Who you paid", text: $merchant)
            DayField(label: "Date", day: $on)
            MoneyField(label: "What you paid", text: $amount)
            MoneyField(label: "Sales tax in it", text: $tax)
            Picker("What kind", selection: $kind) {
                ForEach(form?.kinds ?? ["Other"], id: \.self) { name in Text(name).tag(name) }
            }
            TextField("What it was for", text: $purpose, axis: .vertical)
                .lineLimit(1...4)
        } header: {
            Text("2. What it says")
        } footer: {
            Text("Filled in from the page. Change anything it read wrong.")
        }
        if let words = form?.tax {
            Section {
                Label(words, systemImage: "info.circle")
                    .font(.subheadline)
            }
        }
        if let words = asksReplace {
            Section {
                Label(words, systemImage: "arrow.triangle.2.circlepath")
                    .foregroundStyle(.orange)
                Toggle("Put this in its place", isOn: $replaces)
            }
        }
        if twin {
            Section {
                Label(form?.duplicate ?? String(localized: "You already have a line for this amount on this day."), systemImage: "doc.on.doc")
                    .foregroundStyle(.orange)
                Toggle("This is a different receipt", isOn: $different)
            }
        }
    }

    @ViewBuilder private var charge: some View {
        Section {
            if let form, !form.reports.isEmpty {
                Picker("Expense report", selection: $report) {
                    Text("Start a new one").tag(String?.none)
                    ForEach(form.reports) { item in
                        Text("\(item.id), \(Money.text(item.total)) so far").tag(Optional(item.id))
                    }
                }
            }
            if report == nil {
                Picker("Account", selection: $account) {
                    Text("Choose").tag(String?.none)
                    ForEach(form?.accounts ?? []) { item in Text(item.name).tag(Optional(item.key)) }
                }
                .pickerStyle(.navigationLink)
            }
        } header: {
            Text("3. Where it goes")
        } footer: {
            Text("Ask your supervisor or business office if you are not sure which account pays for it.")
        }
    }

    private func submit(send: Bool) async -> UploadResult {
        await model.submitReceipt(scanned.document) { stored in
            ReceiptForm.submitArgs(merchant: merchant, date: iso ?? "", amount: paid ?? 0, tax: Money.parse(tax), kind: kind, purpose: purpose,
                                   account: account, report: report, duplicateOK: different, replaceOK: replaces, send: send, document: stored)
        }
    }
}

// MARK: - A receipt paid with a district card

private struct CardReceiptStepView: View {
    let scanned: ScannedDocument
    let action: RecognizedDocument.Action

    @Environment(AppModel.self) private var model

    var body: some View {
        DocumentStepForm(title: "Card receipt", button: "Add it", ask: "Add this receipt to the charge?", does: action.does,
                         missing: action.statement == nil || action.line == nil ? String(localized: "K12 Stack could not find the charge.") : nil,
                         run: { await model.attachCardReceipt(scanned.document, statement: action.statement ?? "", line: action.line ?? 0) }) {
            Section {
                DocumentRow(document: scanned.document)
                if let merchant = scanned.recognized.field("merchant") { LabeledContent("Paid to", value: merchant) }
                if let amount = scanned.recognized.amount("amount").flatMap(Money.parse) { LabeledContent("Amount", value: Money.text(amount)) }
                if let statement = action.statement { LabeledContent("Card statement", value: statement) }
            } header: {
                Text("The receipt")
            } footer: {
                Text("The district already paid this one, so it is not reimbursed.")
            }
        }
    }
}

// MARK: - A delivery to count

private struct DeliveryStepView: View {
    let scanned: ScannedDocument
    let order: String?

    @Environment(AppModel.self) private var model
    @State private var form: DeliveryForm?
    @State private var counts: [String: String] = [:]
    @State private var allHere = false
    @State private var note = ""
    @State private var loading = false

    /// An order with nothing to count line by line: the person says whether all of it came.
    private var asksAllHere: Bool { form?.po != nil && form?.stop == nil && form?.lines.isEmpty == true }

    private var missing: String? {
        guard let form, !loading else { return String(localized: "Getting the order.") }
        guard form.allowed else { return "" }
        if let stop = form.stop { return stop }
        if counts.values.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty && Quantity.parse($0) == nil }) {
            return String(localized: "Each count is a number.")
        }
        if let line = form.over(counts).first {
            return String(localized: "\(line.name) has \(Quantity.text(line.left)) left to come. Count that many, and ask Purchasing what to do with the rest.")
        }
        if form.counted(counts) || (asksAllHere && allHere) { return nil }
        if form.po == nil, !form.stock.contains(where: \.may) { return String(localized: "Choose the order this came from.") }
        return asksAllHere ? String(localized: "Say whether everything on the order came. If something is short, tell Purchasing and receive it when the rest comes.")
            : String(localized: "Count what came.")
    }

    var body: some View {
        DocumentStepForm(title: "Delivery", button: "Record what came", ask: "Record this delivery?", does: form?.next ?? "", missing: missing,
                         run: { await record() }) {
            Section {
                DocumentRow(document: scanned.document)
            } header: {
                Text("1. The packing slip")
            }
            if let form {
                if form.allowed {
                    chooser(form)
                    if form.stop == nil { lines(form) }
                } else {
                    Section { Text(form.reason ?? String(localized: "You can't receive orders.")).foregroundStyle(.secondary) }
                }
            } else {
                Section { ProgressView("Getting the order") }
            }
        }
        .task {
            guard form == nil else { return }
            await load(order)
        }
    }

    @ViewBuilder private func chooser(_ form: DeliveryForm) -> some View {
        Section {
            if let words = form.notFound {
                Label(words, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
            Picker("Order", selection: Binding(get: { form.po ?? "" }, set: { chosen in
                guard !chosen.isEmpty, chosen != form.po else { return }
                Task { await load(chosen) }
            })) {
                Text("Choose").tag("")
                if let po = form.po, !form.orders.contains(where: { $0.id == po }) { Text(po).tag(po) }
                ForEach(form.orders) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(item.id), \(item.vendor)")
                        if let what = item.what {
                            Text(what)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(item.id)
                }
            }
            .pickerStyle(.navigationLink)
            .disabled(loading)
            if let vendor = form.vendor { LabeledContent("Vendor", value: vendor) }
            if let amount = form.amount { LabeledContent("Order total", value: Money.text(amount)) }
            if loading { ProgressView() }
            if let stop = form.stop {
                Label(stop, systemImage: "hand.raised.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("2. The order it belongs to")
        }
    }

    @ViewBuilder private func lines(_ form: DeliveryForm) -> some View {
        if !form.lines.isEmpty {
            Section {
                ForEach(form.lines) { line in
                    countRow(line.name, detail: detail(line), key: "line:\(line.id)", most: line.left)
                }
            } header: {
                Text("3. Count each item")
            } footer: {
                Text("Count what is in the box, not what the slip says. Leave an item empty if none came. The order stays open for the rest.")
            }
        } else if asksAllHere {
            Section {
                Toggle("Everything on the order is here", isOn: $allHere)
            } header: {
                Text("3. Check the box")
            } footer: {
                Text("This order has no items to count one by one. Turn it on only when all of it came.")
            }
        }
        if !form.stock.isEmpty {
            Section {
                ForEach(form.stock) { item in
                    if item.may {
                        countRow(item.name, detail: String(localized: "\(item.location), \(Quantity.text(item.onHand)) there now"), key: "stock:\(item.id)", most: nil)
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name)
                            Text("Purchasing adds this one to stock.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Other stock on the slip")
            } footer: {
                Text("These are in your inventory but are not lines on the order. What you count is added to stock.")
            }
        }
        Section {
            TextField("Damage, or anything short", text: $note, axis: .vertical)
                .lineLimit(1...4)
        } header: {
            Text("Note, if there is one")
        }
    }

    private func detail(_ line: DeliveryForm.Line) -> String {
        var words = [String(localized: "\(Quantity.text(line.left)) left of \(Quantity.text(line.ordered))")]
        if let slip = line.slip { words.append(String(localized: "the slip says \(Quantity.text(slip))")) }
        if let place = line.location { words.append(place) }
        return words.joined(separator: ", ")
    }

    private func countRow(_ name: String, detail: String, key: String, most: Decimal?) -> some View {
        let typed = counts[key] ?? ""
        let count = Quantity.parse(typed)
        let wrong = (!typed.isEmpty && count == nil) || (most.map { (count ?? 0) > $0 } ?? false)
        return LabeledContent {
            TextField("0", text: Binding(get: { counts[key] ?? "" }, set: { counts[key] = $0 }))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.title3.monospacedDigit())
                .foregroundStyle(wrong ? Color.red : Color.primary)
                .frame(minWidth: 70)
                .accessibilityLabel("How many \(name) came")
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func load(_ po: String?) async {
        loading = true
        defer { loading = false }
        let found = await model.deliveryForm(text: scanned.document.text, po: po)
        form = found
        counts = found.startingCounts()
        allHere = false
    }

    private func record() async -> UploadResult {
        guard let form else { return UploadResult(json: .object(["allowed": .bool(false)])) }
        return await model.recordDelivery(scanned.document, po: form.po, lines: form.lineArgs(counts), note: note, allHere: asksAllHere && allHere)
    }
}

// MARK: - A vendor's paper

private struct VendorPaperStepView: View {
    let scanned: ScannedDocument
    let item: String

    @Environment(AppModel.self) private var model
    @State private var matches: VendorMatches?
    @State private var vendor: String?
    @State private var expires: Date?

    private var missing: String? {
        guard let matches else { return String(localized: "Getting the vendors.") }
        guard matches.allowed else { return "" }
        if vendor == nil { return String(localized: "Choose the vendor. If it is not on the list, Purchasing adds it first.") }
        if item == "insurance", expires == nil { return String(localized: "Set the day the policy ends. It is on the certificate.") }
        return nil
    }

    var body: some View {
        DocumentStepForm(title: "Vendor document", button: "Send it", ask: "Send this for the vendor's file?",
                         does: String(localized: "Purchasing checks it before it counts."), missing: missing,
                         run: { await model.fileVendorPaper(scanned.document, vendor: vendor ?? "", item: item,
                                                            expires: item == "insurance" ? expires.map { UploadDates.iso($0) } : nil) }) {
            Section {
                DocumentRow(document: scanned.document)
                LabeledContent("What it is", value: VendorMatches.itemName(item))
            } header: {
                Text("1. The document")
            }
            Section {
                if let matches {
                    if matches.allowed {
                        VendorPicker(fits: matches.fits, vendors: matches.vendors, vendor: $vendor)
                    } else {
                        Text(matches.reason ?? String(localized: "You can't send in vendor documents.")).foregroundStyle(.secondary)
                    }
                } else {
                    ProgressView()
                }
                if item == "insurance" { DayField(label: "Policy ends", day: $expires) }
            } header: {
                Text("2. Check it")
            }
        }
        .task {
            guard matches == nil else { return }
            expires = day(scanned.recognized.field("expires"))
            let found = await model.vendorMatches(scanned.document.text)
            vendor = found.fits.first?.key
            matches = found
        }
    }
}

/// The district's vendors, with those the page names first.
private struct VendorPicker: View {
    var fits: [KeyedName] = []
    let vendors: [KeyedName]
    @Binding var vendor: String?

    var body: some View {
        Picker("Vendor", selection: $vendor) {
            Text("Choose").tag(String?.none)
            ForEach(fits) { item in Text(item.name).tag(Optional(item.key)) }
            ForEach(vendors.filter { !fits.contains($0) }) { item in Text(item.name).tag(Optional(item.key)) }
        }
        .pickerStyle(.navigationLink)
    }
}

// MARK: - A utility bill

/// Energy Management's own staff send the bill to Energy bills, the same intake as on the Energy screens.
private struct UtilityBillStepView: View {
    let scanned: ScannedDocument

    @Environment(AppModel.self) private var model

    var body: some View {
        DocumentStepForm(title: "Utility bill", button: "Send it to Energy bills", ask: "Send this bill to Energy bills?",
                         does: String(localized: "It waits there until a person checks it and enters it. The same file is never taken twice."),
                         missing: nil, run: { await model.sendUtilityBill(scanned.document) }) {
            Section {
                DocumentRow(document: scanned.document)
                if let amount = scanned.recognized.amount("amount").flatMap(Money.parse) { LabeledContent("Total it shows", value: Money.text(amount)) }
            } header: {
                Text("The bill")
            }
        }
    }
}

// MARK: - A document to keep

private struct KeepDocumentStepView: View {
    let scanned: ScannedDocument
    /// The order it is kept with. Nil keeps it under the person's own name.
    let order: String?

    @Environment(AppModel.self) private var model
    @State private var title = ""
    @State private var filled = false

    var body: some View {
        DocumentStepForm(title: "Keep a document", button: "Keep it",
                         ask: order == nil ? "Keep this in K12 Stack?" : "Keep this with \(order ?? "")?",
                         does: order == nil ? String(localized: "It is filed once under your name. Nothing is sent to anyone.")
                             : String(localized: "It is filed with the order. Nothing else changes."),
                         missing: title.trimmingCharacters(in: .whitespaces).isEmpty ? String(localized: "Give it a name you will recognize later.") : nil,
                         run: { await model.keepDocument(scanned.document, kind: scanned.recognized.kind, title: title, po: order) }) {
            Section {
                DocumentRow(document: scanned.document)
                TextField("Name", text: $title, axis: .vertical)
                    .lineLimit(1...3)
                if !scanned.recognized.name.isEmpty { LabeledContent("What it is", value: scanned.recognized.name) }
                if let order { LabeledContent("Order", value: order) }
            } header: {
                Text("The document")
            }
        }
        .task {
            guard !filled else { return }
            title = scanned.recognized.field("title") ?? scanned.recognized.field("merchant") ?? scanned.recognized.name
            filled = true
        }
    }
}

// MARK: - A pay application: which contract

/// The contracts the person follows. Choosing one opens its pay application with the document already in it.
private struct PayAppChooserView: View {
    let scanned: ScannedDocument

    @Environment(AppModel.self) private var model
    @State private var contracts: [GuidedStep] = []
    @State private var problem: String?
    @State private var loaded = false

    var body: some View {
        List {
            GlassRows {
                Section {
                    if !loaded {
                        ProgressView()
                    } else if contracts.isEmpty {
                        Text(problem ?? String(localized: "There are no construction contracts for you to bill."))
                            .foregroundStyle(.secondary)
                    }
                    ForEach(contracts) { step in
                        NavigationLink {
                            PayAppUploadView(cc: step.ref, scanned: scanned)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.title.isEmpty ? step.ref : step.title)
                                Text(step.step)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Which contract is it for?")
                }
            }
        }
        .glassList()
        .navigationTitle("Pay application")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard !loaded else { return }
            let found = await model.contractsToBill()
            contracts = found.steps
            problem = found.problem
            loaded = true
        }
    }
}

// MARK: - A contract to review

/// Sends a contract to review before anyone signs it, or the corrected copy of one that was sent back.
struct ContractStepView: View {
    /// What the person already scanned. Nil asks for it here.
    var start: PickedDocument? = nil
    /// The review this copy takes the place of.
    var replacing: String? = nil

    @Environment(AppModel.self) private var model
    @State private var document: PickedDocument?
    @State private var form: ContractForm?
    @State private var facts = ContractForm.Facts()
    @State private var starts: Date?
    @State private var ends: Date?
    @State private var loading = false

    private var missing: String? {
        if document == nil { return String(localized: "Scan or choose the contract first.") }
        guard let form, !loading else { return String(localized: "Reading the contract.") }
        guard form.allowed else { return "" }
        if let words = facts.missing { return words }
        guard let starts, let ends else { return String(localized: "Set when it starts and when it ends.") }
        if ends < starts { return String(localized: "It ends before it starts. Check the dates.") }
        return nil
    }

    /// The district's board sees contracts this large.
    private var reachesBoard: Bool {
        guard let limit = form?.boardAt, let amount = Money.parse(facts.amount) else { return false }
        return amount >= limit
    }

    var body: some View {
        DocumentStepForm(title: replacing == nil ? "Contract" : "Corrected contract", button: "Send it for review",
                         ask: "Send this contract for review?", does: form?.next ?? "", missing: missing, run: { await submit() }) {
            DocumentPickerSection(title: "1. The contract", document: $document, office: true) { picked in
                Task { await load(picked) }
            }
            if let document { pages(document) }
            if loading { Section { ProgressView("Reading the contract") } }
            if let form, !loading {
                if form.allowed {
                    what(form)
                    questions(form)
                    Section {
                        Label(form.about, systemImage: "info.circle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section { Text(form.reason ?? String(localized: "You can't send in contracts.")).foregroundStyle(.secondary) }
                }
            }
        }
        .task {
            guard document == nil, let start else { return }
            document = start
            await load(start)
        }
    }

    /// Pages nobody could read, and changes still in a Word file, said before it goes.
    @ViewBuilder private func pages(_ document: PickedDocument) -> some View {
        if document.unread > 0 || document.tracked > 0 || document.comments > 0 {
            Section {
                if document.unread > 0 {
                    Label(document.unread == 1 ? "1 page could not be read, so nothing on it is checked. Scan it again if you can."
                        : "\(document.unread) pages could not be read, so nothing on them is checked. Scan them again if you can.",
                          systemImage: "eye.slash")
                }
                if document.tracked > 0 {
                    Label("The file still has tracked changes. Accept or reject them, then send the clean copy.", systemImage: "pencil.and.outline")
                }
                if document.comments > 0 {
                    Label("The file still has comments. Take them out before anyone signs it.", systemImage: "text.bubble")
                }
            }
            .foregroundStyle(.orange)
        }
    }

    @ViewBuilder private func what(_ form: ContractForm) -> some View {
        Section {
            TextField("Name people will recognize", text: $facts.title, axis: .vertical)
                .lineLimit(1...3)
            VendorPicker(vendors: form.vendors, vendor: $facts.vendor)
            choice("Kind of contract", form.types, $facts.type)
            MoneyField(label: "The most it can cost", text: $facts.amount)
            DayField(label: "Starts", day: $starts)
            DayField(label: "Ends", day: $ends)
        } header: {
            Text("2. What it says")
        } footer: {
            Text("Filled in from the page. Change anything it read wrong. The review compares these with the words in the contract.")
        }
    }

    @ViewBuilder private func questions(_ form: ContractForm) -> some View {
        Section {
            choice("How the vendor was chosen", form.methods, $facts.method)
            Picker("What the vendor is", selection: $facts.vendorKind) {
                ForEach(form.vendorKinds, id: \.self) { name in Text(name).tag(name) }
            }
            yesNo("Does the vendor have 10 or more full-time employees?", $facts.employees)
            yesNo("Does federal money pay for any of it?", $facts.federal)
            yesNo("Will anyone from the vendor work around students?", $facts.students)
            let existing = form.contracts.filter { $0.vendor == facts.vendor }
            if !existing.isEmpty {
                Picker("Does it renew or change one the district has?", selection: $facts.contract) {
                    Text("It is new").tag(String?.none)
                    ForEach(existing) { item in Text(item.name).tag(Optional(item.key)) }
                }
            }
            if reachesBoard || !facts.boardAction.isEmpty {
                TextField("Board action, such as the meeting date", text: $facts.boardAction, axis: .vertical)
                    .lineLimit(1...3)
            }
        } header: {
            Text("3. What the page can't say")
        } footer: {
            if reachesBoard, let limit = form.boardAt {
                Text("Your district sends contracts of \(Money.text(limit)) or more to the board. If it has not gone yet, leave the board action empty.")
            } else {
                Text("Choose Not sure when you are not sure. Purchasing finds out.")
            }
        }
    }

    private func choice(_ label: LocalizedStringKey, _ names: [String], _ chosen: Binding<String?>) -> some View {
        Picker(label, selection: chosen) {
            Text("Choose").tag(String?.none)
            ForEach(names, id: \.self) { name in Text(name).tag(Optional(name)) }
        }
    }

    private func yesNo(_ question: LocalizedStringKey, _ answer: Binding<String>) -> some View {
        Picker(question, selection: answer) {
            ForEach(ContractForm.answers, id: \.self) { name in Text(name).tag(name) }
        }
    }

    private func load(_ picked: PickedDocument) async {
        loading = true
        form = nil
        let found = await model.contractForm(picked, replacing: replacing)
        // Another file was picked while this one was being read, and that one is still loading.
        guard document == picked else { return }
        loading = false
        form = found
        facts = found.guess
        starts = day(found.guess.starts)
        ends = day(found.guess.ends)
    }

    private func submit() async -> UploadResult {
        guard let document, let starts, let ends else { return UploadResult(json: .object(["allowed": .bool(false)])) }
        return await model.submitContract(document, facts: facts.json(starts: UploadDates.iso(starts), ends: UploadDates.iso(ends)), replacing: replacing)
    }
}

/// A contract that was sent back: what to change, then the corrected copy.
struct ContractFixView: View {
    let id: String

    var body: some View { ContractStepView(replacing: id) }
}

// MARK: - A contract in review, to read

/// Every check on one contract, with what it found, the rule and its official page, and the answer a person gave. To
/// read: Purchasing answers and clears on the website, and the signature waits for that.
struct ContractReviewView: View {
    let id: String

    @Environment(AppModel.self) private var model
    @State private var review: ContractReview?

    var body: some View {
        List {
            GlassRows {
                if let review {
                    if review.allowed {
                        content(review)
                    } else {
                        Section { Text(review.reason ?? String(localized: "That contract is not one you can see.")).foregroundStyle(.secondary) }
                    }
                } else {
                    Section { ProgressView("Getting the review") }
                }
            }
        }
        .glassList()
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .refreshable { review = await model.contractReview(id) }
        .task {
            guard review == nil else { return }
            review = await model.contractReview(id)
        }
    }

    @ViewBuilder private func content(_ review: ContractReview) -> some View {
        Section {
            Text(review.title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            LabeledContent("Status", value: review.status)
            LabeledContent("Vendor", value: review.vendor)
            if let type = review.type { LabeledContent("Kind", value: type) }
            if let amount = review.amount { LabeledContent("The most it can cost", value: Money.text(amount)) }
            if review.version > 1 { LabeledContent("Copy", value: "\(review.version)") }
            if let sender = review.sentBy { LabeledContent("Sent in by", value: sender) }
            if let person = review.decidedBy { LabeledContent("Decided by", value: person) }
            if let note = review.note {
                Label(note, systemImage: "text.bubble")
                    .foregroundStyle(review.status == "Sent back" ? Color.orange : Color.primary)
            }
        } footer: {
            Text(review.about)
        }
        if review.mayReplace {
            Section {
                NavigationLink(value: Route.contractFix(review.id)) {
                    Label("Send a corrected copy", systemImage: "doc.viewfinder")
                }
            }
        }
        if !review.waiting.isEmpty {
            Section {
                ForEach(review.waiting) { finding in ContractFindingRow(finding: finding) }
            } header: {
                Text("Still open: \(review.waiting.count)")
            } footer: {
                Text(review.whyNot ?? OnTheWebsite.contractReview)
            }
        }
        ForEach(review.areas) { area in
            Section {
                ForEach(area.findings) { finding in ContractFindingRow(finding: finding) }
            } header: {
                Text(area.name)
            }
        }
        if !review.doNotApply.isEmpty {
            Section {
                DisclosureGroup("Rules that don't reach this contract: \(review.doNotApply.count)") {
                    ForEach(review.doNotApply) { finding in ContractFindingRow(finding: finding) }
                }
            }
        }
    }
}

private struct ContractFindingRow: View {
    let finding: ContractReview.Finding

    private var look: (symbol: String, color: Color) {
        if finding.answer != nil, !finding.open { return ("checkmark.circle.fill", .green) }
        switch finding.state {
        case "Found", "None found": return ("checkmark.circle.fill", .green)
        case "Missing", "Problem": return ("exclamationmark.triangle.fill", .red)
        case "A person decides": return ("person.fill.questionmark", .orange)
        default: return ("minus.circle", .secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(finding.name)
                .font(.headline)
            Label(finding.state, systemImage: look.symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(look.color)
            Text(finding.says)
            if let words = finding.found {
                Text("In the contract: \(words)")
                    .font(.subheadline)
                    .italic()
                    .foregroundStyle(.secondary)
            }
            if finding.open, let fix = finding.fix {
                Label(fix, systemImage: "wrench.adjustable")
                    .font(.subheadline)
            }
            if finding.forCounsel {
                Label("Your counsel answers this one.", systemImage: "building.columns")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
            if let answer = finding.answer {
                Text([answer, finding.answerBy, finding.answerNote].compactMap { $0 }.joined(separator: ". "))
                    .font(.subheadline)
            }
            if let note = finding.note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let cite = finding.cite {
                if let page = finding.source {
                    Link(destination: page) { Label(cite, systemImage: "safari") }
                        .font(.footnote)
                        .buttonStyle(.borderless)
                        .accessibilityHint("Opens the official text")
                } else {
                    Text(cite)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let read = finding.readOn {
                    Text("Read on \(PlainDay.words(read))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }
}
