import K12StackCore
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Send a pay application, an invoice or a quote from the phone (Capital 0238). Each screen walks the person through
/// it: the file, what was read off it, the stack's own checks, then who is next. Nothing is sent until they press
/// the last button, and the server runs every rule again.
struct UploadView: View {
    @Environment(AppModel.self) private var model
    @State private var contracts: [GuidedStep] = []
    @State private var problem: String?
    @State private var loaded = false

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("Choose what you have. You'll pick the file next, check what K12 Stack read off it, and see who it goes to before anything is sent.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section {
                    NavigationLink(value: Route.invoiceUpload) { kindRow(.invoice, symbol: "doc.text") }
                    NavigationLink(value: Route.quoteUpload) { kindRow(.quote, symbol: "tag") }
                }
                Section {
                    if !loaded {
                        ProgressView()
                    } else if contracts.isEmpty {
                        Text(problem ?? String(localized: "There are no construction contracts for you to bill."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(contracts) { step in
                        NavigationLink(value: Route.payApp(step.ref)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(step.title.isEmpty ? step.ref : step.title)
                                Text(step.step)
                                    .font(.footnote)
                                    .foregroundStyle(step.decide?.source == "capital.pay_app_entry" ? Color.accentColor : Color.secondary)
                            }
                        }
                    }
                } header: {
                    Label(UploadKind.payApp.title, systemImage: "building.2")
                } footer: {
                    Text(UploadKind.payApp.detail)
                }
            }
        }
        .glassList()
        .navigationTitle("Send a document")
        .task {
            guard !loaded else { return }
            let found = await model.contractsToBill()
            contracts = found.steps
            problem = found.problem
            loaded = true
        }
    }

    private func kindRow(_ kind: UploadKind, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(kind.title, systemImage: symbol)
            Text(kind.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: The file

/// Pick the document: scan it with the camera, choose a PDF from Files, or choose a photo.
struct DocumentPickerSection: View {
    let title: LocalizedStringKey
    @Binding var document: PickedDocument?
    let read: (PickedDocument) -> Void

    @State private var scanning = false
    @State private var importing = false
    @State private var photo: PhotosPickerItem?
    @State private var reading = false
    @State private var problem: String?

    var body: some View {
        Section {
            if let document {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(document.name)
                        Text(document.pages == 1 ? String(localized: "1 page") : String(localized: "\(document.pages) pages"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: document.ext == "pdf" ? "doc.richtext" : "photo")
                }
            }
            if reading {
                ProgressView("Reading the page")
            }
            HStack {
                if VNDocumentCameraViewController.isSupported {
                    Button { scanning = true } label: { Label("Scan", systemImage: "doc.viewfinder") }
                }
                Spacer()
                Button { importing = true } label: { Label("Files", systemImage: "folder") }
                Spacer()
                PhotosPicker(selection: $photo, matching: .images) { Label("Photo", systemImage: "photo") }
            }
            .buttonStyle(.borderless)
            .disabled(reading)
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text(title)
        } footer: {
            Text("The page is read on your phone to fill in the form. The file is kept with the record in your district's K12 Stack.")
        }
        .fullScreenCover(isPresented: $scanning) {
            DocumentCamera { pages in Task { await take(await DocumentReader.scan(pages)) } }
                .ignoresSafeArea()
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .png, .jpeg, .heic, .webP]) { result in
            guard case let .success(url) = result else { return }
            Task { await take(await DocumentReader.file(url)) }
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                photo = nil
                reading = true
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await take(await DocumentReader.photo(image))
                } else {
                    await take(nil)
                }
            }
        }
    }

    private func take(_ picked: PickedDocument?) async {
        reading = false
        guard let picked else {
            problem = String(localized: "That file could not be opened. Choose a PDF or a photo.")
            return
        }
        guard !picked.isTooLarge else {
            problem = String(localized: "That file is too large to send. Send a smaller copy.")
            return
        }
        problem = nil
        document = picked
        read(picked)
    }
}

/// The last step of every upload: what happened, and who is next.
struct UploadOutcome: View {
    let result: UploadResult

    var body: some View {
        Section {
            Label(result.say, systemImage: result.allowed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(result.allowed ? Color.green : Color.orange)
            if let next = result.next, !next.isEmpty {
                Label(next, systemImage: "person.fill.questionmark")
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A dollar field that reads "$1,234.50" and keeps it as text until it is checked.
struct MoneyField: View {
    let label: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        LabeledContent(label) {
            TextField("0.00", text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(text.isEmpty || Money.parse(text) != nil ? Color.primary : Color.red)
        }
    }
}

// MARK: Pay application

struct PayAppUploadView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let cc: String

    @State private var form: PayAppForm?
    @State private var document: PickedDocument?
    @State private var page = PayAppText()
    @State private var period = Date()
    @State private var thisPeriod: [Int: String] = [:]
    @State private var stored: [Int: String] = [:]
    @State private var confirming = false
    @State private var sending = false
    @State private var result: UploadResult?

    var body: some View {
        List {
            GlassRows {
                if let form {
                    if !form.allowed {
                        Section { Text(form.reason ?? String(localized: "You can't enter a pay application on this contract.")).foregroundStyle(.secondary) }
                    } else if let stopped = form.stopped {
                        Section {
                            Text(form.title).font(.headline)
                            Text(stopped).foregroundStyle(.secondary)
                        }
                    } else if let result, result.allowed {
                        UploadOutcome(result: result)
                        Section { Button("Done") { dismiss() } }
                    } else {
                        steps(form)
                    }
                } else {
                    Section { ProgressView("Getting the contract") }
                }
            }
        }
        .glassList()
        .navigationTitle("Pay application")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard form == nil else { return }
            let loaded = await model.payAppForm(cc)
            if let date = UploadDates.date(loaded.periodTo) { period = date }
            for line in loaded.billable where line.stored > 0 { stored[line.id] = "\(line.stored)" }
            form = loaded
        }
    }

    private func amounts(_ texts: [Int: String]) -> [Int: Decimal] {
        texts.compactMapValues { Money.parse($0) }
    }

    @ViewBuilder private func steps(_ form: PayAppForm) -> some View {
        let math = PayAppMath(form: form, thisPeriod: amounts(thisPeriod), stored: amounts(stored))
        Section {
            Text(form.title).font(.headline)
            Text("Pay application \(form.number), \(form.cc). Retainage \(NSDecimalNumber(decimal: form.retainagePercent).stringValue) percent.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        DocumentPickerSection(title: "1. The contractor's pay application", document: $document) { picked in
            page = PayAppText.parse(picked.text)
            if let iso = page.periodTo, let date = UploadDates.date(iso) { period = date }
        }
        if let number = page.number, number != form.number {
            Section {
                Label("The page says application \(number). K12 Stack expects number \(form.number). Check it's the right one.",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
        Section {
            DatePicker("Period to", selection: $period, displayedComponents: .date)
        } header: {
            Text("2. The billing period")
        }
        Section {
            ForEach(form.billable) { line in
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(line.line). \(line.description)")
                    Text("\(Money.text(line.left)) left of \(Money.text(line.scheduled))")
                        .font(.footnote)
                        .foregroundStyle(line.left == 0 ? Color.secondary : Color.primary)
                    if line.left > 0 {
                        MoneyField(label: "This period", text: Binding(get: { thisPeriod[line.id] ?? "" },
                                                                       set: { thisPeriod[line.id] = $0 }))
                    }
                    MoneyField(label: "Stored on site", text: Binding(get: { stored[line.id] ?? "" },
                                                                     set: { stored[line.id] = $0 }))
                }
            }
        } header: {
            Text("3. Work this period, line by line")
        } footer: {
            Text("Type what the contractor billed on each line. Stored materials are the total on site now, not just this month.")
        }
        Section {
            LabeledContent("Work to date", value: Money.text(math.workToDate))
            LabeledContent("Stored to date", value: Money.text(math.storedToDate))
            LabeledContent("Retainage held", value: Money.text(math.retainage))
            LabeledContent("Already due on earlier ones", value: Money.text(form.previousDue))
            LabeledContent("Due this time", value: Money.text(math.due))
                .font(.headline)
            if !math.overBilled.isEmpty {
                Label("Line \(math.overBilled.map(String.init).joined(separator: ", ")) bills more than it has left.",
                      systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
            }
            if let words = math.compare(withPage: page.due) {
                Label(words, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else if page.due != nil {
                Label("Matches the contractor's page.", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        } header: {
            Text("4. Check it")
        } footer: {
            Text("Worked out the way K12 Stack does it. It checks every line again when you send it.")
        }
        if let result, !result.allowed { UploadOutcome(result: result) }
        Section {
            Button {
                confirming = true
            } label: {
                if sending { ProgressView() } else { Text("Send for certification") }
            }
            .buttonStyle(.borderedProminent)
            .disabled(sending || document == nil || math.due <= 0 || !math.overBilled.isEmpty)
        } footer: {
            Text(document == nil ? "Add the contractor's pay application first." : "It goes to the construction manager to certify.")
        }
        .confirmationDialog("Send pay application \(form.number) for \(Money.text(math.due))?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Send it") { Task { await send(form) } }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("It goes to the construction manager to certify, then the construction director to approve, then Accounts Payable to pay.")
        }
    }

    private func send(_ form: PayAppForm) async {
        sending = true
        defer { sending = false }
        let lines = PayAppMath.lines(form, thisPeriod: amounts(thisPeriod), stored: amounts(stored))
        result = await model.submitPayApp(cc: form.cc, periodTo: UploadDates.iso(period), lines: lines, document: document)
        if result?.allowed == true { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

// MARK: Invoice

struct InvoiceUploadView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var document: PickedDocument?
    @State private var vendorText = ""
    @State private var number = ""
    @State private var po = ""
    @State private var date = Date()
    @State private var total = ""
    @State private var tax = ""
    @State private var form: InvoiceForm?
    @State private var vendorKey: String?
    @State private var order: String?
    @State private var looking = false
    @State private var confirming = false
    @State private var sending = false
    @State private var result: UploadResult?

    private var amount: Decimal? { Money.parse(total) }
    private var taxAmount: Decimal { Money.parse(tax) ?? 0 }

    var body: some View {
        List {
            GlassRows {
                if let result, result.allowed {
                    UploadOutcome(result: result)
                    Section { Button("Done") { dismiss() } }
                } else {
                    DocumentPickerSection(title: "1. The invoice", document: $document) { picked in
                        let read = InvoiceText.parse(picked.text)
                        if let value = read.number { number = value }
                        if let value = read.purchaseOrder { po = value }
                        if let value = read.total { total = "\(value)" }
                        vendorText = VendorText.header(picked.text)
                        Task { await look() }
                    }
                    Section {
                        TextField("Vendor", text: $vendorText, axis: .vertical)
                            .lineLimit(1...3)
                        TextField("Invoice number", text: $number)
                        TextField("Purchase order, if it shows one", text: $po)
                        DatePicker("Invoice date", selection: $date, displayedComponents: .date)
                        MoneyField(label: "Total", text: $total)
                        MoneyField(label: "Sales tax", text: $tax)
                        Button {
                            Task { await look() }
                        } label: {
                            if looking { ProgressView() } else { Text("Find the purchase order") }
                        }
                        .disabled(looking || (vendorText.isEmpty && po.isEmpty))
                    } header: {
                        Text("2. What it says")
                    } footer: {
                        Text("Filled in from the page. Change anything it read wrong.")
                    }
                    if let form { match(form) }
                    if let result, !result.allowed { UploadOutcome(result: result) }
                }
            }
        }
        .glassList()
        .navigationTitle("Invoice")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func match(_ form: InvoiceForm) -> some View {
        if !form.allowed {
            Section { Text(form.reason ?? String(localized: "You can't send invoices.")).foregroundStyle(.secondary) }
        } else {
            Section {
                if form.vendors.count > 1 {
                    Picker("Vendor", selection: $vendorKey) {
                        Text("Choose").tag(String?.none)
                        ForEach(form.vendors) { vendor in Text(vendor.name).tag(Optional(vendor.key)) }
                    }
                    .onChange(of: vendorKey) { _, key in
                        guard let key, let name = form.vendors.first(where: { $0.key == key })?.name else { return }
                        vendorText = name
                        Task { await look() }
                    }
                } else if let name = form.vendor {
                    LabeledContent("Vendor", value: name)
                } else {
                    Text("No vendor in K12 Stack matches. Check the name, or ask Purchasing to add the vendor first.")
                        .foregroundStyle(.secondary)
                }
                ForEach(form.problems, id: \.self) { words in
                    Label(words, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                if form.vendorKey != nil, form.orders.isEmpty {
                    Text("There is no open purchase order for this vendor that you can see. Accounts Payable can still enter it, but it won't be paid until it is matched to an order.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(form.orders) { item in
                    Button {
                        order = item.id
                    } label: {
                        HStack(alignment: .top) {
                            Image(systemName: order == item.id ? "largecircle.fill.circle" : "circle")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(item.id) · \(item.department)")
                                Text(item.note)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                if let fit = InvoiceForm.fitWords(item) {
                                    Text(fit)
                                        .font(.footnote)
                                        .foregroundStyle(item.fit == "matches" ? Color.green : Color.orange)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("3. The purchase order it goes against")
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if sending { ProgressView() } else { Text(form.mayEnter ? "Enter the invoice" : "Send to Accounts Payable") }
                }
                .buttonStyle(.borderedProminent)
                .disabled(sending || form.vendorKey == nil || number.trimmingCharacters(in: .whitespaces).isEmpty || (amount ?? 0) <= 0)
            } header: {
                Text("4. Send it")
            } footer: {
                Text(form.next)
            }
            .confirmationDialog(form.mayEnter ? "Enter invoice \(number)?" : "Send invoice \(number) to Accounts Payable?",
                                isPresented: $confirming, titleVisibility: .visible) {
                Button(form.mayEnter ? "Enter it" : "Send it") { Task { await send(form) } }
                Button("Not yet", role: .cancel) {}
            } message: {
                Text("\(form.vendor ?? vendorText), \(Money.text(amount ?? 0))\(order.map { ", against \($0)" } ?? ", with no purchase order").")
            }
        }
    }

    private func look() async {
        looking = true
        defer { looking = false }
        let vendor = vendorKey.flatMap { key in form?.vendors.first { $0.key == key }?.name } ?? vendorText
        let found = await model.invoiceForm(InvoiceForm.args(vendor: vendor, po: po, invoiceNo: number, amount: amount, tax: taxAmount))
        form = found
        vendorKey = found.vendorKey
        if order == nil || !found.orders.contains(where: { $0.id == order }) { order = found.best }
    }

    private func send(_ form: InvoiceForm) async {
        guard let key = form.vendorKey, let amount else { return }
        sending = true
        defer { sending = false }
        result = await model.uploadInvoice(vendorKey: key, invoiceNo: number, invoiceDate: UploadDates.iso(date), amount: amount,
                                           tax: taxAmount, po: order, document: document)
        if result?.allowed == true { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

// MARK: Quote

struct QuoteUploadView: View {
    @Environment(AppModel.self) private var model

    @State private var document: PickedDocument?
    @State private var vendorText = ""
    @State private var what = ""
    @State private var total = ""
    @State private var form: QuoteForm?
    @State private var vendorKey: String?
    @State private var starting = false
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                DocumentPickerSection(title: "1. The quote", document: $document) { picked in
                    if let value = QuoteText.total(picked.text) { total = "\(value)" }
                    vendorText = VendorText.header(picked.text)
                    Task { await look() }
                }
                Section {
                    TextField("Vendor", text: $vendorText, axis: .vertical)
                        .lineLimit(1...3)
                        .onSubmit { Task { await look() } }
                    TextField("What it's for", text: $what)
                    MoneyField(label: "Total", text: $total)
                } header: {
                    Text("2. What it says")
                } footer: {
                    Text("Filled in from the page. Change anything it read wrong.")
                }
                if let form {
                    Section {
                        if !form.allowed {
                            Text(form.reason ?? String(localized: "You can't request purchases.")).foregroundStyle(.secondary)
                        } else if form.vendors.count > 1 {
                            Picker("Vendor", selection: $vendorKey) {
                                Text("Choose").tag(String?.none)
                                ForEach(form.vendors) { vendor in Text(vendor.name).tag(Optional(vendor.key)) }
                            }
                        } else if let only = form.vendors.first {
                            LabeledContent("Vendor", value: only.name)
                        }
                    } header: {
                        Text("3. The vendor in K12 Stack")
                    } footer: {
                        Text(form.next)
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
                Section {
                    Button {
                        Task { await start() }
                    } label: {
                        if starting { ProgressView() } else { Text("Start the requisition") }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(starting || document == nil || form?.allowed != true)
                } header: {
                    Text("4. Build the requisition")
                } footer: {
                    Text("I'll ask for the account and department, show K12 Stack's checks, and send it only when you say so. The quote stays with the requisition.")
                }
            }
        }
        .glassList()
        .navigationTitle("Quote")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func look() async {
        let found = await model.quoteForm(vendor: vendorText, amount: Money.parse(total))
        form = found
        vendorKey = found.vendorKey ?? (found.vendors.contains(where: { $0.key == vendorKey }) ? vendorKey : nil)
    }

    private func start() async {
        starting = true
        defer { starting = false }
        problem = await model.startRequisition(title: what, amount: Money.parse(total), vendorKey: vendorKey, quote: document)
    }
}
