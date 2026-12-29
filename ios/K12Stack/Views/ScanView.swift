import K12StackCore
import PhotosUI
import SwiftUI
import VisionKit

/// The scanner. Point the camera at:
/// - an equipment tag (a QR code, a barcode or the printed tag number): the equipment, its campus and its recent
///   work orders come up, with a button to start a new one;
/// - a maker's plate: Live Text reads the model and serial number, which find the equipment or go into a new work order;
/// - a printed invoice: Live Text reads its number, purchase order and total, and the matching invoice waiting on
///   the person opens on the decision card.
///
/// What the camera sees stays on the phone. Only a tag or a serial number is sent, to the district's own server,
/// and only an invoice already on the person's own list is ever matched. Phones without the live scanner (or with
/// the camera turned off for the app) can type the tag or choose a photo instead.
struct ScanView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case equipment, invoice
        var id: String { rawValue }
        var label: LocalizedStringKey { self == .equipment ? "Equipment" : "Invoice" }
    }

    @Environment(AppModel.self) private var model

    @State private var mode: Mode = .equipment
    @State private var lastCode: String?
    @State private var plate = PlateText()
    @State private var invoice = InvoiceText()
    @State private var found: ScannedAsset?
    @State private var looking = false
    @State private var problem: String?
    @State private var notFound: String?
    @State private var typed = ""
    @State private var photo: PhotosPickerItem?
    @State private var starting: NewWorkOrderDraft?

    private var liveScanner: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Picker("What to scan", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                if liveScanner {
                    LiveScanner(mode: mode, onCode: take(code:), onText: read(text:))
                        .id(mode)
                        .frame(height: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityLabel(mode == .equipment
                                            ? LocalizedStringKey("Camera. Point it at an equipment tag or plate.")
                                            : LocalizedStringKey("Camera. Point it at a printed invoice."))
                } else {
                    Text(mode == .equipment
                         ? LocalizedStringKey("This iPhone can't scan live. Type the tag number, or choose a photo of the tag or plate.")
                         : LocalizedStringKey("This iPhone can't scan live. Choose a photo of the invoice."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .pane()
                }

                manualEntry

                if looking { ProgressView() }
                if let problem { message(problem, systemImage: "exclamationmark.triangle") }
                if let notFound { message(notFound, systemImage: "questionmark.circle") }

                switch mode {
                case .equipment:
                    if let found { AssetPanel(asset: found) { starting = draft(for: found) } }
                    if !plate.isEmpty, found == nil { platePanel }
                case .invoice:
                    invoicePanel
                }
            }
            .padding()
        }
        .background(Backdrop())
        .navigationTitle("Scan")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: mode) { _, _ in reset() }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task { await readPhoto(item) }
        }
        .sheet(item: $starting) { draft in
            NewWorkOrderSheet(draft: draft) { id in
                starting = nil
                model.path.append(.workOrder(id))
            }
            .environment(model)
        }
    }

    // MARK: Typing or a photo

    private var manualEntry: some View {
        HStack(spacing: 10) {
            if mode == .equipment {
                TextField("Tag or serial number", text: $typed)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { take(code: typed) }
                    .padding(10)
                    .pane(radius: 12)
            }
            PhotosPicker(selection: $photo, matching: .images) {
                Label("Photo", systemImage: "photo")
            }
            .buttonStyle(.bordered)
        }
    }

    // MARK: What was read

    private var platePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("From the plate").font(.headline)
            if let model = plate.model { LabeledContent("Model", value: model) }
            if let serial = plate.serial { LabeledContent("Serial", value: serial) }
            HStack {
                if let serial = plate.serial {
                    Button("Find it") { Task { await lookUp(serial) } }
                        .buttonStyle(.borderedProminent)
                }
                Button("Start a work order") {
                    starting = NewWorkOrderDraft(title: "", detail: plate.detail ?? "", campusKey: nil, asset: nil)
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .pane()
    }

    @ViewBuilder private var invoicePanel: some View {
        if !invoice.isEmpty {
            let match = invoice.match(in: model.work)
            VStack(alignment: .leading, spacing: 10) {
                Text("From the invoice").font(.headline)
                if let number = invoice.number { LabeledContent("Invoice", value: number) }
                if let po = invoice.purchaseOrder { LabeledContent("Purchase order", value: po) }
                if let total = invoice.total {
                    LabeledContent("Total", value: total.formatted(.currency(code: "USD")))
                }
                if let match {
                    Button {
                        model.path.append(.toDo(match.id))
                    } label: {
                        Label("Open \(match.title)", systemImage: "checkmark.seal")
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Text("No invoice waiting on you matches this one yet. Keep the whole invoice in view, or it may not be on your list.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .pane()
        }
    }

    private func message(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .pane()
    }

    // MARK: Acting on it

    private func take(code payload: String) {
        guard mode == .equipment, let tag = ScanCode.tag(from: payload), tag != lastCode else { return }
        lastCode = tag
        Task { await lookUp(tag) }
    }

    private func read(text: String) {
        switch mode {
        case .equipment:
            let read = PlateText.parse(text)
            if !read.isEmpty, read != plate { plate = read }
        case .invoice:
            let read = InvoiceText.parse(text)
            if !read.isEmpty, read != invoice { invoice = read }
        }
    }

    private func lookUp(_ code: String) async {
        looking = true
        problem = nil
        notFound = nil
        let answer = await model.asset(code: code)
        looking = false
        if let problem = answer.problem {
            self.problem = problem
        } else if let asset = answer.asset {
            found = asset
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else {
            found = nil
            notFound = String(localized: "Nothing in K12 Stack has the tag or serial number \(code).")
        }
    }

    private func readPhoto(_ item: PhotosPickerItem) async {
        defer { photo = nil }
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            problem = String(localized: "That photo couldn't be opened.")
            return
        }
        guard ImageAnalyzer.isSupported else {
            problem = String(localized: "This iPhone can't read text in photos.")
            return
        }
        do {
            let analysis = try await ImageAnalyzer().analyze(image, configuration: ImageAnalyzer.Configuration([.text]))
            let text = analysis.transcript
            if mode == .equipment, let tag = ScanCode.tag(from: text), !text.contains("\n") {
                take(code: tag)
            } else {
                read(text: text)
            }
        } catch {
            problem = String(localized: "No text could be read in that photo.")
        }
    }

    private func draft(for asset: ScannedAsset) -> NewWorkOrderDraft {
        NewWorkOrderDraft(title: "", detail: plate.detail ?? "", campusKey: asset.campus?.key, asset: asset)
    }

    private func reset() {
        lastCode = nil
        plate = PlateText()
        invoice = InvoiceText()
        found = nil
        problem = nil
        notFound = nil
    }
}

/// One piece of equipment from a scan: what and where it is, its open and recent work orders, and a button to start one.
private struct AssetPanel: View {
    let asset: ScannedAsset
    var start: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(asset.name).font(.headline)
            LabeledContent("Tag", value: asset.key)
            if let model = asset.model { LabeledContent("Model", value: model) }
            if let serial = asset.serial { LabeledContent("Serial", value: serial) }
            if let next = asset.nextService { LabeledContent("Next service", value: next) }
            if let warranty = asset.warrantyEnds { LabeledContent("Warranty ends", value: PlainDay.words(warranty)) }
            if let retired = asset.retiredOn {
                Label("Retired \(PlainDay.words(retired))", systemImage: "archivebox").foregroundStyle(Color.orange)
            }
            if let campus = asset.campus {
                CampusPlaceRow(label: "Where", place: campus.name, campus: campus)
            }
            if asset.mayOpen {
                NavigationLink {
                    GovernanceScreenView(stack: "work_orders", screen: "Assets and PM", title: asset.name, ref: asset.key)
                } label: {
                    Label("Upkeep, history and cost", systemImage: "clock.arrow.circlepath")
                }
            }
            Button(action: start) {
                Label("Start a work order", systemImage: "plus.circle")
            }
            .buttonStyle(.borderedProminent)

            if asset.history.isEmpty {
                Text("No work orders on this equipment yet.").font(.callout).foregroundStyle(.secondary)
            } else {
                Group {
                    if asset.openCount == 1 { Text("1 open work order") } else { Text("\(asset.openCount) open work orders") }
                }
                .font(.subheadline.weight(.semibold))
                ForEach(asset.history) { past in
                    NavigationLink(value: Route.workOrder(past.id)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(past.title).lineLimit(2)
                            Text([past.id, past.status, past.opened].compactMap { $0 }.joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .pane()
    }
}

/// What a new work order starts with.
struct NewWorkOrderDraft: Identifiable {
    let id = UUID()
    var title: String
    var detail: String
    var campusKey: String?
    var asset: ScannedAsset?
    /// A photo to keep on the work order once it is opened (from the Share sheet), already made smaller.
    var photoJPEG: Data?
}

/// A short form to open a work order: what is wrong, where, and any detail. Sent as the signed-in person with
/// create_work_order; one reference is made when the form opens, so sending twice opens one work order.
struct NewWorkOrderSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let draft: NewWorkOrderDraft
    var opened: (String) -> Void

    @State private var title = ""
    @State private var detail = ""
    @State private var campusKey: String?
    @State private var campuses: [CampusList.Item] = []
    @State private var sending = false
    @State private var problem: String?
    @State private var clientRef = UUID().uuidString
    @State private var savedOffline = false

    var body: some View {
        NavigationStack {
            Form {
                Section("What's wrong") {
                    TextField("For example: No cooling in room 104", text: $title, axis: .vertical)
                }
                Section("Where") {
                    Picker("Campus", selection: $campusKey) {
                        Text("Not set").tag(String?.none)
                        ForEach(campuses) { item in
                            Text(item.campus.name).tag(Optional(item.campus.key))
                        }
                    }
                    if let asset = draft.asset {
                        LabeledContent("Equipment", value: "\(asset.name) (\(asset.key))")
                    }
                }
                Section("Detail") {
                    TextField("Anything that helps the technician", text: $detail, axis: .vertical)
                        .lineLimit(3...8)
                }
                if let jpeg = draft.photoJPEG, let image = UIImage(data: jpeg) {
                    Section {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel(Text("The shared photo"))
                    } header: {
                        Text("Photo")
                    } footer: {
                        Text("Kept on the work order once it is sent. Anyone in the district who can open the work order can see it.")
                    }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle") }
                }
            }
            .glassList()
            .background(Backdrop())
            .navigationTitle("New work order")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") { Task { await send() } }
                        .disabled(sending || savedOffline || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task {
                title = draft.title
                detail = draft.detail
                campusKey = draft.campusKey
                campuses = await model.campuses().items
            }
        }
    }

    private func send() async {
        sending = true
        defer { sending = false }
        let answer = await model.createWorkOrder(title: title, detail: detail, campusKey: campusKey,
                                                 assetKey: draft.asset?.key, clientRef: clientRef)
        if let id = answer.id {
            if let jpeg = draft.photoJPEG, let stopped = await model.addPhoto(jpeg, to: id) {
                // The work order is open; only the photo didn't go. It can be added again from the work order.
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
                problem = String(localized: "\(id) is open, but the photo wasn't kept: \(stopped)")
                try? await Task.sleep(for: .seconds(2))
                opened(id)
                return
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            opened(id)
        } else if answer.problem == nil, model.lastActWaited, draft.photoJPEG != nil {
            // No signal: the work order waits on the phone, but a photo needs a signal.
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            savedOffline = true
            problem = String(localized: "Saved on this phone. It opens when you're back online. Add the photo from the work order then.")
        } else if answer.problem == nil, model.lastActWaited {
            // No signal: it is kept on the phone and opens when the phone is back online.
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            dismiss()
        } else {
            problem = answer.problem ?? String(localized: "The work order wasn't opened.")
        }
    }
}

/// The live camera scanner (VisionKit). Codes come through `onCode`; for plates and invoices, everything the
/// camera reads as text comes through `onText` and is worked out on the phone. Check-out (0378) scans with it too.
struct LiveScanner: UIViewControllerRepresentable {
    let mode: ScanView.Mode
    var onCode: (String) -> Void
    var onText: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let types: Set<DataScannerViewController.RecognizedDataType> = mode == .equipment ? [.barcode(), .text()] : [.text()]
        let scanner = DataScannerViewController(recognizedDataTypes: types, qualityLevel: .accurate,
                                                recognizesMultipleItems: true, isHighFrameRateTrackingEnabled: false,
                                                isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if !scanner.isScanning { try? scanner.startScanning() }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: LiveScanner

        init(parent: LiveScanner) { self.parent = parent }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            take(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            take(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case let .barcode(code) = item, let payload = code.payloadStringValue { parent.onCode(payload) }
            if case let .text(text) = item { parent.onCode(text.transcript) }
        }

        private func take(_ items: [RecognizedItem]) {
            var lines: [String] = []
            for item in items {
                switch item {
                case let .barcode(code):
                    if let payload = code.payloadStringValue { parent.onCode(payload) }
                case let .text(text):
                    lines.append(text.transcript)
                @unknown default:
                    break
                }
            }
            if !lines.isEmpty { parent.onText(lines.joined(separator: "\n")) }
        }
    }
}
