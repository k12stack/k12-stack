import CoreImage.CIFilterBuiltins
import K12StackCore
import PassKit
import SwiftUI
import UIKit
import Vision
import VisionKit

// Game tickets as Apple Wallet passes (Facility Rental Stack 0280). Facility Rentals staff set up an event at a campus,
// hand out tickets at no charge, and add each ticket to Apple Wallet or show its QR code. At the gate, staff and the
// campus's principal scan the code, and the phone says plainly whether to let them in. The same server functions as
// the website, which check again who may. The pass is signed by the district's wallet-pass service, never on the phone.
// Refunds send money out, so a sold ticket's void and refund stay on the website.

private func ticketStatusColor(_ status: String) -> Color {
    switch status {
    case "Open": return Color.green
    case "Cancelled": return Color.red
    default: return Color.secondary
    }
}

// MARK: - The events list

struct GameTicketsView: View {
    @State private var home: GameTickets.Home?
    @State private var problem: String?
    @State private var note: String?
    @State private var editing: GameTickets.Draft?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    Section {
                        Text(home.reason ?? "Game tickets are run by Facility Rentals. A principal scans tickets for their own campus's events.")
                            .foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading game tickets") }
                }
            }
        }
        .glassList()
        .navigationTitle("Game tickets")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { draft in
            NavigationStack {
                TicketEventForm(draft: draft, campuses: home?.campuses ?? []) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ home: GameTickets.Home) -> some View {
        Section {
            NavigationLink {
                TicketGateView(eventTitle: nil)
            } label: {
                Label("Scan tickets at the gate", systemImage: "qrcode.viewfinder")
            }
            if home.canManage {
                Button {
                    editing = GameTickets.Draft.new()
                } label: {
                    Label("New event", systemImage: "plus.circle")
                }
            }
        } footer: {
            Text("Each ticket lets one person in once. The phone says whether to let them in.")
        }
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        let groups = home.groups()
        if groups.isEmpty {
            Section {
                Text("No events are set up yet.").foregroundStyle(.secondary)
            }
        }
        ForEach(groups) { group in
            Section {
                ForEach(group.events) { event in
                    NavigationLink {
                        TicketEventView(id: event.id, campuses: home.campuses)
                    } label: {
                        TicketEventRow(event: event)
                    }
                }
            } header: {
                Text(group.title)
            }
        }
    }

    private func load() async {
        do {
            home = GameTickets.Home(json: try await Backend.shared.call(.ticket_events_list, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TicketEventRow: View {
    let event: GameTickets.Event

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(event.title).fontWeight(.semibold)
                Spacer()
                if event.sample {
                    Text("Demo").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                Text(event.status)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ticketStatusColor(event.status))
            }
            Text(event.placeWords).font(.footnote).foregroundStyle(.secondary)
            Text(event.whenWords()).font(.footnote)
            Text(line).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var line: String {
        "\(event.priceWords). \(event.handedOutWords). \(event.scannedWords)."
    }
}

// MARK: - One event

private struct TicketEventView: View {
    let id: String
    let campuses: [Choice]
    @State private var card: GameTickets.EventCard?
    @State private var problem: String?
    @State private var note: String?
    @State private var editing: GameTickets.Draft?
    @State private var handingOut = false
    @State private var opened: GameTickets.Ticket?

    var body: some View {
        List {
            GlassRows {
                if let card, card.allowed, let event = card.event {
                    content(card, event)
                } else if let card {
                    Section {
                        Text(card.reason ?? "This event opens for Facility Rentals and the principal of its campus.")
                            .foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the event") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if card?.canManage == true, let event = card?.event {
                ToolbarItem(placement: .primaryAction) {
                    Button("Edit") { editing = GameTickets.Draft(event: event) }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { draft in
            NavigationStack {
                TicketEventForm(draft: draft, campuses: campuses) { words in
                    note = words
                    editing = nil
                    Task { await load() }
                }
            }
        }
        .sheet(isPresented: $handingOut) {
            if let event = card?.event {
                NavigationStack {
                    HandOutTicketsForm(event: event) { words in
                        note = words
                        handingOut = false
                        Task { await load() }
                    }
                }
            }
        }
        .sheet(item: $opened) { ticket in
            NavigationStack {
                TicketSheet(ticket: ticket, eventTitle: card?.event?.title ?? "") { words in
                    note = words
                    opened = nil
                    Task { await load() }
                }
            }
        }
    }

    private var title: String { card?.event?.title ?? "Event" }

    @ViewBuilder private func content(_ card: GameTickets.EventCard, _ event: GameTickets.Event) -> some View {
        Section {
            LabeledContent("When", value: event.whenWords())
            LabeledContent("Where", value: event.placeWords)
            if let address = event.address {
                LabeledContent("Address", value: address)
            }
            LabeledContent("Kind", value: event.kind)
            LabeledContent("Price at the gate", value: event.priceWords)
            LabeledContent("Seats", value: "\(event.capacity)")
            LabeledContent("Handed out", value: "\(event.issued)")
            LabeledContent("Scanned", value: "\(event.scanned)")
            LabeledContent("Status") {
                Text(event.status).foregroundStyle(ticketStatusColor(event.status))
            }
            if let eventNote = event.note {
                Text(eventNote).font(.footnote)
            }
        } footer: {
            if event.sample {
                Text("This event is demo data.")
            }
        }
        if card.canScan {
            Section {
                NavigationLink {
                    TicketGateView(eventTitle: event.title)
                } label: {
                    Label("Scan tickets", systemImage: "qrcode.viewfinder")
                }
            }
        }
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        if card.canManage {
            Section {
                if event.isOpen {
                    Button {
                        handingOut = true
                    } label: {
                        Label("Hand out tickets", systemImage: "ticket")
                    }
                } else {
                    Text(closedWords(event)).foregroundStyle(.secondary)
                }
            } footer: {
                Text(GameTickets.noCharge)
            }
            Section {
                if card.tickets.isEmpty {
                    Text("No tickets are handed out yet.").foregroundStyle(.secondary)
                }
                ForEach(card.tickets) { ticket in
                    Button {
                        opened = ticket
                    } label: {
                        TicketRow(ticket: ticket)
                    }
                }
            } header: {
                Text("Tickets")
            } footer: {
                if !card.tickets.isEmpty {
                    Text(ticketsFooter(card))
                }
            }
        }
    }

    private func closedWords(_ event: GameTickets.Event) -> String {
        "The event is \(event.status.lowercased()). Open it again to hand out tickets."
    }

    private func ticketsFooter(_ card: GameTickets.EventCard) -> String {
        "\(card.ticketsWords). Open a ticket to add it to Apple Wallet or show its code."
    }

    private func load() async {
        do {
            card = GameTickets.EventCard(json: try await Backend.shared.call(.ticket_event, GameTickets.eventArgs(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TicketRow: View {
    let ticket: GameTickets.Ticket

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(ticket.holder).fontWeight(.semibold).foregroundStyle(Color.primary)
                Spacer()
                if ticket.isSold {
                    Text("Sold").font(.caption.weight(.semibold)).foregroundStyle(Color.secondary)
                }
            }
            Text(ticket.spacedSerial).font(.footnote.monospaced()).foregroundStyle(Color.secondary)
            Text(ticket.stateWords()).font(.footnote).foregroundStyle(stateColor)
        }
        .accessibilityElement(children: .combine)
    }

    private var stateColor: Color {
        if ticket.voided { return Color.red }
        if ticket.scannedAt != nil { return Color.green }
        return Color.secondary
    }
}

// MARK: - Setting up an event

private struct TicketEventForm: View {
    let campuses: [Choice]
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GameTickets.Draft
    @State private var problem: String?
    @State private var saving = false

    init(draft: GameTickets.Draft, campuses: [Choice], done: @escaping (String) -> Void) {
        _draft = State(initialValue: draft)
        self.campuses = campuses
        self.done = done
    }

    var body: some View {
        Form {
            Section {
                TextField("Title, such as Varsity basketball", text: $draft.title)
                Picker("Kind", selection: $draft.kind) {
                    ForEach(GameTickets.kinds, id: \.self) { kind in
                        Text(kind).tag(kind)
                    }
                }
                Picker("Campus", selection: $draft.campus) {
                    Text("Choose").tag("")
                    ForEach(campuses, id: \.valueText) { campus in
                        Text(campus.label).tag(campus.valueText)
                    }
                }
                TextField("Where on campus, such as Main gym", text: $draft.venue)
                DatePicker("Starts", selection: $draft.startsAt, displayedComponents: [.date, .hourAndMinute])
            }
            Section {
                LabeledContent("Price") {
                    TextField("0 for free", text: $draft.price)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Seats") {
                    TextField("How many", text: $draft.seats)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            } footer: {
                Text("The price is shown at the gate. Tickets stop at the number of seats. \(GameTickets.noCharge)")
            }
            if !draft.isNew {
                Section {
                    Picker("Status", selection: $draft.status) {
                        ForEach(GameTickets.statuses, id: \.self) { status in
                            Text(status).tag(status)
                        }
                    }
                } footer: {
                    Text("A closed event hands out no more tickets. A cancelled event lets no one in. People who gave an email with their tickets are told when it moves or is cancelled.")
                }
            }
            Section("Note") {
                TextField("Anything staff at the gate should know (optional)", text: $draft.note, axis: .vertical)
                    .lineLimit(2...5)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else if let missing = draft.problem {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle(formTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || draft.args() == nil)
            }
        }
    }

    private var formTitle: String { draft.isNew ? "New event" : "Change event" }

    private func save() async {
        guard let args = draft.args() else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.ticket_event_save, args)
            if reply["allowed"]?.bool == true {
                let words: String = draft.isNew ? "The event is set up. Open it to hand out tickets." : "The event is saved.\(GameTickets.toldWords(reply))"
                done(words)
            } else {
                problem = reply["reason"]?.string ?? "The event was not saved."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Handing out tickets

private struct HandOutTicketsForm: View {
    let event: GameTickets.Event
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var holder = ""
    @State private var email = ""
    @State private var count = 1
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                TextField("Whose tickets, such as Garcia family", text: $holder)
                    .textInputAutocapitalization(.words)
                Stepper(value: $count, in: 1...GameTickets.maxAtOnce) {
                    Text(countWords)
                }
                TextField("Email (optional)", text: $email)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.emailAddress)
            } header: {
                Text(event.title)
            } footer: {
                Text(footerWords)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .glassList()
        .navigationTitle("Hand out tickets")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Hand out") { Task { await save() } }
                    .disabled(saving || GameTickets.issueArgs(event: event.id, holder: holder, count: count) == nil)
            }
        }
    }

    private var countWords: String { GameTickets.count(count, "ticket", "tickets") }

    private var footerWords: String {
        "\(GameTickets.noCharge) \(GameTickets.count(event.seatsLeft, "seat is left.", "seats are left.")) The name shows at the gate. \(GameTickets.emailHelp)"
    }

    private func save() async {
        guard let args = GameTickets.issueArgs(event: event.id, holder: holder, count: count, email: email) else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.ticket_issue, args)
            let words = GameTickets.issuedWords(reply, holder: holder)
            if reply["allowed"]?.bool == true {
                done(words)
            } else {
                problem = words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - One ticket: its code, its Wallet pass, and Void

private struct TicketSheet: View {
    let ticket: GameTickets.Ticket
    let eventTitle: String
    let changed: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var passData: Data?
    @State private var passReason: String?
    @State private var loadingPass = false
    @State private var pass: PKPass?
    @State private var addingPass = false
    @State private var why = ""
    @State private var confirmingVoid = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    if let image = TicketCode.image(ticket.serial) {
                        Image(uiImage: image)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 220, height: 220)
                            .padding(12)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel("QR code for this ticket")
                    }
                    Text(ticket.spacedSerial).font(.title2.monospaced().weight(.semibold))
                    Text(ticket.holder).font(.title3.weight(.semibold))
                    if let email = ticket.email {
                        Text(email).font(.footnote).foregroundStyle(.secondary)
                    }
                    if !eventTitle.isEmpty {
                        Text(eventTitle).font(.body).foregroundStyle(.secondary)
                    }
                    Text(ticket.stateWords()).font(.footnote).foregroundStyle(stateColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } footer: {
                Text("Staff at the gate can scan this code on screen, or type the 12 characters.")
            }
            if !ticket.voided {
                walletSection
            }
            if ticket.isSold {
                Section { Text(GameTickets.soldVoid).foregroundStyle(.secondary) }
            } else if ticket.canVoidOnPhone {
                voidSection
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .glassList()
        .navigationTitle("Ticket")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
        .task { await loadPass() }
        .sheet(isPresented: $addingPass) {
            if let pass {
                AddPassSheet(pass: pass) { addingPass = false }
                    .ignoresSafeArea()
            }
        }
        .confirmationDialog("Void this ticket?", isPresented: $confirmingVoid, titleVisibility: .visible) {
            Button("Void the ticket", role: .destructive) { Task { await voidTicket() } }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text(voidQuestion)
        }
    }

    private var stateColor: Color {
        if ticket.voided { return Color.red }
        if ticket.scannedAt != nil { return Color.green }
        return Color.secondary
    }

    private var voidQuestion: String {
        "The ticket for \(ticket.holder) will let no one in. This can't be undone."
    }

    @ViewBuilder private var walletSection: some View {
        Section {
            if loadingPass {
                ProgressView("Getting the Wallet pass")
            } else if passData != nil {
                if PKAddPassesViewController.canAddPasses() {
                    AddPassButton { openPass() }
                        .frame(height: 50)
                        .accessibilityLabel("Add to Apple Wallet")
                } else {
                    Text("Apple Wallet isn't available on this device. Show the code on this screen instead.")
                        .foregroundStyle(.secondary)
                }
            } else if let passReason {
                Label(passReason, systemImage: "wallet.pass").foregroundStyle(.secondary)
            }
        } header: {
            Text("Apple Wallet")
        }
    }

    @ViewBuilder private var voidSection: some View {
        Section {
            TextField("Why it is being voided", text: $why, axis: .vertical)
                .lineLimit(1...3)
            Button(role: .destructive) {
                confirmingVoid = true
            } label: {
                if working { ProgressView() } else { Text("Void this ticket") }
            }
            .disabled(working || GameTickets.voidArgs(ticket: ticket.id, reason: why) == nil)
        } header: {
            Text("Void")
        } footer: {
            Text("A void ticket lets no one in. The record keeps why.")
        }
    }

    private func loadPass() async {
        guard !ticket.voided, passData == nil else { return }
        loadingPass = true
        defer { loadingPass = false }
        do {
            let reply = try await Backend.shared.call(.walletPass, GameTickets.passArgs(ticket: ticket.id))
            switch GameTickets.passReply(reply) {
            case let .pass(data):
                passData = data
                passReason = nil
            case let .refused(reason):
                passReason = reason
            }
        } catch {
            passReason = Assistant.message(error)
        }
    }

    private func openPass() {
        guard let passData else { return }
        do {
            pass = try PKPass(data: passData)
            addingPass = true
        } catch {
            problem = "This Wallet pass couldn't be opened. Show the code on this screen instead."
        }
    }

    private func voidTicket() async {
        guard let args = GameTickets.voidArgs(ticket: ticket.id, reason: why) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.ticket_void, args)
            if reply["allowed"]?.bool == true {
                changed("The ticket for \(ticket.holder) is void.")
            } else {
                problem = reply["reason"]?.string ?? "The ticket was not voided."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A ticket's serial, or a class badge (0692), as a QR code, drawn on the phone.
enum TicketCode {
    static func image(_ text: String) -> UIImage? {
        guard !text.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// Apple's own "Add to Apple Wallet" button.
private struct AddPassButton: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> PKAddPassButton {
        let button = PKAddPassButton(addPassButtonStyle: .black)
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: PKAddPassButton, context: Context) {
        context.coordinator.action = action
    }

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    @MainActor
    final class Coordinator: NSObject {
        var action: () -> Void

        init(action: @escaping () -> Void) { self.action = action }

        @objc func tapped() { action() }
    }
}

/// Wallet's own sheet for adding the signed pass.
private struct AddPassSheet: UIViewControllerRepresentable {
    let pass: PKPass
    let finished: () -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        guard let controller = PKAddPassesViewController(pass: pass) else { return UIViewController() }
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        context.coordinator.finished = finished
    }

    func makeCoordinator() -> Coordinator { Coordinator(finished: finished) }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency PKAddPassesViewControllerDelegate {
        var finished: () -> Void

        init(finished: @escaping () -> Void) { self.finished = finished }

        func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
            finished()
        }
    }
}

// MARK: - Scanning at the gate

private struct TicketGateView: View {
    let eventTitle: String?
    @State private var gate = GameTickets.ScanGate()
    @State private var result: GameTickets.ScanResult?
    @State private var checking = false
    @State private var typed = ""
    @State private var problem: String?
    @State private var admitted = 0

    private var liveScanner: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if liveScanner {
                    TicketScanner { code in take(code, byHand: false) }
                        .frame(height: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .accessibilityLabel("Camera. Point it at the QR code on the ticket.")
                } else {
                    Text("This iPhone can't scan live. Type the 12 characters under the ticket's QR code.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .pane()
                }

                if checking { ProgressView("Checking the ticket") }
                if let result { TicketScanResultPanel(result: result) }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .pane()
                }

                typedEntry

                if admitted > 0 {
                    Text(admittedWords)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
        }
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var navTitle: String { eventTitle ?? "Scan tickets" }

    private var admittedWords: String {
        "\(GameTickets.count(admitted, "person", "people")) let in on this phone since the scanner opened."
    }

    private var typedEntry: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Or type the code").font(.headline)
            HStack {
                TextField("12-character code", text: $typed)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.body.monospaced())
                    .submitLabel(.go)
                    .onSubmit { take(typed, byHand: true) }
                Button("Check") { take(typed, byHand: true) }
                    .buttonStyle(.borderedProminent)
                    .disabled(checking || GameTickets.serial(from: typed) == nil)
            }
        }
        .padding()
        .pane()
    }

    /// Each code is checked once. The camera sees one ticket many times, so the same code is ignored for 3 seconds.
    private func take(_ raw: String, byHand: Bool) {
        guard !checking else { return }
        guard let code = GameTickets.serial(from: raw), let args = GameTickets.scanArgs(code) else {
            if byHand {
                problem = "A ticket's code is 12 letters and digits, with no 0, O, 1 or I. Check it and try again."
            }
            return
        }
        if !byHand {
            guard gate.take(code) else { return }
        }
        checking = true
        problem = nil
        Task { await check(args, byHand: byHand) }
    }

    private func check(_ args: JSONValue, byHand: Bool) async {
        defer { checking = false }
        do {
            let outcome = GameTickets.ScanResult(json: try await Backend.shared.call(.ticket_scan, args))
            result = outcome
            if outcome.admits {
                admitted += 1
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            } else {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            if byHand { typed = "" }
        } catch {
            problem = Assistant.message(error)
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }
}

private struct TicketScanResultPanel: View {
    let result: GameTickets.ScanResult

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 76, weight: .bold))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(result.title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(color)
                .multilineTextAlignment(.center)
            Text(result.detail)
                .font(.title3)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .pane(tint: color.opacity(0.18))
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        switch result.tone {
        case .admit: return Color.green
        case .deny: return Color.red
        case .refused: return Color.orange
        }
    }

    private var symbol: String {
        switch result.tone {
        case .admit: return "checkmark.circle.fill"
        case .deny: return "xmark.octagon.fill"
        case .refused: return "exclamationmark.triangle.fill"
        }
    }
}

/// The live camera scanner (VisionKit), for QR codes only: tickets at the gate, and class badges (0692). Each new code comes
/// through `onCode`.
struct TicketScanner: UIViewControllerRepresentable {
    var onCode: @MainActor (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let types: Set<DataScannerViewController.RecognizedDataType> = [.barcode(symbologies: [.qr])]
        let scanner = DataScannerViewController(recognizedDataTypes: types, qualityLevel: .balanced,
                                                recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false,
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
        var parent: TicketScanner

        init(parent: TicketScanner) { self.parent = parent }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            take(addedItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            take([item])
        }

        private func take(_ items: [RecognizedItem]) {
            for item in items {
                if case let .barcode(code) = item, let payload = code.payloadStringValue {
                    parent.onCode(payload)
                }
            }
        }
    }
}
