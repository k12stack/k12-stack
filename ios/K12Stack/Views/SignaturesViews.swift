import K12StackCore
import PDFKit
import PencilKit
import SwiftUI
import UIKit

// Signatures on the phone (Core 0204). A signature waits in the signer's own work list (0299; Thomas, Dec 22: "If a
// signature is needed it shows up in the task list and you can sign with face ID"), not on a screen of its own in
// every stack: the to-do opens SignatureToDoView. The envelope list (SignaturesView) is reached from the work list and
// from each envelope, so a sender can still remind or void what they sent. "Sign now" and the to-do ask for the
// person's own fresh signing link and run the signing page's steps with it, up to the signature itself, which takes
// Face ID checked by the district (signature_challenge, then the payment-release service). The server decides who may
// see, sign, remind or void. Signing is the person's own act: nothing here signs or agrees for them.

private func signatureTone(_ status: String) -> Color {
    switch status {
    case "Completed": return Color.green
    case "Sent": return Color.orange
    case "Declined", "Voided", "Expired": return Color.red
    default: return Color.secondary
    }
}

// MARK: - The list

/// Every envelope the person sent or is named on (a chief sees the district's), grouped as the website groups them.
struct SignaturesView: View {
    @State private var listing: Signatures.Listing?
    @State private var templates: Signatures.TemplateListing?
    @State private var problem: String?

    init() {}

    var body: some View {
        List {
            GlassRows {
                if let listing, listing.allowed {
                    content(listing)
                } else if let listing {
                    Section { Text(listing.reason ?? "Signatures are for district staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading signatures") }
                }
            }
        }
        .glassList()
        .navigationTitle("Signatures")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ listing: Signatures.Listing) -> some View {
        if listing.buckets.isEmpty {
            Section {
                ContentUnavailableView("No envelopes yet", systemImage: "signature",
                                       description: Text("Documents you send or are asked to sign show here."))
            }
        }
        ForEach(listing.buckets) { bucket in
            let heading = "\(bucket.group.rawValue), \(bucket.rows.count)"
            Section {
                ForEach(bucket.rows) { row in
                    NavigationLink {
                        EnvelopeView(id: row.id)
                    } label: {
                        EnvelopeRowView(row: row)
                    }
                }
            } header: {
                Text(heading)
            }
        }
        if let templates, templates.allowed {
            SignatureTemplateSections(listing: templates)
        }
        Section {
            let scope: String = listing.oversee ? "You see every envelope in the district." : "You see the envelopes you sent or are named on."
            Text(scope).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func load() async {
        do {
            listing = Signatures.Listing(json: try await Backend.shared.call(.signature_envelopes, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
        if let reply = try? await Backend.shared.call(.signature_templates, .object([:])) {
            templates = Signatures.TemplateListing(json: reply)
        }
    }
}

private struct EnvelopeRowView: View {
    let row: Signatures.EnvelopeRow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.title).fontWeight(.semibold)
                Spacer(minLength: 8)
                if row.sample {
                    Text("Demo").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Text(row.status).foregroundStyle(signatureTone(row.status))
                if row.myTurn {
                    Text("Your turn").fontWeight(.semibold).foregroundStyle(Color.orange)
                }
                if let signed = row.signedLine {
                    Text(signed).foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
            if let waiting = row.waitingLine {
                Text(waiting).font(.footnote).foregroundStyle(.secondary)
            }
            if let line = fromLine {
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var fromLine: String? {
        var parts: [String] = []
        if let from = row.from { parts.append("From \(from)") }
        if let sent = row.sentAt { parts.append("sent \(PlainDay.words(sent))") }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

// MARK: - One envelope

private struct SigningLink: Identifiable {
    let token: String
    var id: String { token }
}

/// One envelope, opened from a send to many people.
struct SignatureEnvelopeLink: View {
    let id: String

    var body: some View { EnvelopeView(id: id) }
}

private struct EnvelopeView: View {
    let id: String
    @Environment(AppModel.self) private var model
    @State private var envelope: Signatures.Envelope?
    @State private var problem: String?
    @State private var actionProblem: String?
    @State private var notice: String?
    @State private var working = false
    @State private var signing: SigningLink?
    @State private var askingVoid = false
    @State private var fixing: Signatures.Recipient?
    @State private var voidReason = ""

    var body: some View {
        List {
            GlassRows {
                if let envelope, envelope.allowed {
                    content(envelope)
                } else if let envelope {
                    Section {
                        Text(envelope.reason ?? "You can see envelopes you sent or are named on.").foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the envelope") }
                }
            }
        }
        .glassList()
        .navigationTitle(envelope?.title ?? "Signatures")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $signing, onDismiss: { Task { await load() } }) { link in
            NavigationStack {
                SigningView(token: link.token, item: Signatures.ToDo.item(envelope: id, title: envelope?.title ?? "this document"))
            }
            .environment(model)
        }
        .sheet(item: $fixing) { recipient in
            NavigationStack {
                FixSignerView(recipient: recipient) { words in
                    fixing = nil
                    actionProblem = nil
                    notice = words
                    Task { await load() }
                }
            }
        }
        .alert("Void this envelope?", isPresented: $askingVoid) {
            TextField("Reason (signers see it)", text: $voidReason)
            Button("Void", role: .destructive) { Task { await voidNow() } }
            Button("Keep it", role: .cancel) { voidReason = "" }
        } message: {
            Text(Signatures.voidWarning)
        }
    }

    @ViewBuilder private func content(_ envelope: Signatures.Envelope) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(envelope.title).font(.headline)
                if let from = envelope.from {
                    Text("From \(from)").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            LabeledContent("Status") {
                Text(envelope.status).foregroundStyle(signatureTone(envelope.status))
            }
            if envelope.myTurn {
                Label("It's your turn to sign.", systemImage: "signature").foregroundStyle(Color.orange)
            }
            if let reason = envelope.closeReason {
                Text(reason)
            }
            if let message = envelope.message {
                Text(message).font(.subheadline).italic()
            }
            if envelope.sample {
                Text("This is a demo envelope.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        if envelope.isOwnDraft {
            facts(envelope)
            Section {
                Text(Signatures.draftOnWebsite).foregroundStyle(.secondary)
            }
        } else {
            if envelope.canSign || envelope.canRemind || envelope.canVoid || notice != nil || actionProblem != nil {
                actions(envelope)
            }
            if !envelope.recipients.isEmpty {
                Section {
                    ForEach(envelope.recipients) { recipient in
                        RecipientRow(recipient: recipient)
                        if Signatures.canFix(recipient, in: envelope) {
                            Button("Change who signs: \(recipient.name)") { fixing = recipient }
                                .font(.footnote)
                        }
                    }
                } header: {
                    Text("Recipients")
                }
            }
            facts(envelope)
        }
    }

    @ViewBuilder private func actions(_ envelope: Signatures.Envelope) -> some View {
        Section {
            if envelope.canSign {
                Button {
                    Task { await signNow() }
                } label: {
                    Label("Sign now", systemImage: "signature")
                }
                .buttonStyle(.borderedProminent)
            }
            if envelope.canRemind {
                Button {
                    Task { await remind() }
                } label: {
                    Label("Send a reminder", systemImage: "bell")
                }
            }
            if envelope.canVoid {
                Button(role: .destructive) {
                    voidReason = ""
                    askingVoid = true
                } label: {
                    Label("Void", systemImage: "xmark.octagon")
                }
            }
            if working {
                ProgressView()
            }
            if let notice {
                Label(notice, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
            }
            if let actionProblem {
                Label(actionProblem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
        }
        .disabled(working)
    }

    @ViewBuilder private func facts(_ envelope: Signatures.Envelope) -> some View {
        Section {
            fact("Sent", Signatures.when(envelope.sentAt))
            fact("Signing closes", Signatures.when(envelope.expiresAt))
            fact("Completed", Signatures.when(envelope.completedAt))
            fact("Original file", envelope.fileName)
            if envelope.signers > 0 {
                LabeledContent("Signed", value: "\(envelope.signed) of \(envelope.signers)")
            }
            if !envelope.isOwnDraft {
                LabeledContent("Audit trail") {
                    Text(envelope.auditWords).foregroundStyle(envelope.chainOK ? Color.green : Color.red)
                }
            }
        } header: {
            Text("Facts")
        } footer: {
            if !envelope.isOwnDraft {
                Text("Each entry in the audit trail holds the hash of the one before, so any change would show.")
            }
        }
    }

    @ViewBuilder private func fact(_ title: String, _ value: String?) -> some View {
        if let value {
            LabeledContent(title, value: value)
        }
    }

    private func load() async {
        do {
            envelope = Signatures.Envelope(json: try await Backend.shared.call(.signature_envelope, Signatures.envelopeArgs(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func signNow() async {
        working = true
        defer { working = false }
        do {
            let link = Signatures.signLink(try await Backend.shared.call(.signature_sign_link, Signatures.envelopeOnly(id)))
            if let token = link.token {
                actionProblem = nil
                notice = nil
                signing = SigningLink(token: token)
            } else {
                actionProblem = link.reason
            }
        } catch {
            actionProblem = Assistant.message(error)
        }
    }

    private func remind() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.signature_remind, Signatures.envelopeOnly(id))
            if let refused = Signatures.refusal(reply, otherwise: "K12 Stack did not send the reminder.") {
                actionProblem = refused
                notice = nil
            } else {
                actionProblem = nil
                notice = Signatures.remindedWords(reply)
            }
        } catch {
            actionProblem = Assistant.message(error)
        }
    }

    private func voidNow() async {
        guard let args = Signatures.voidArgs(envelope: id, reason: voidReason) else {
            actionProblem = "Say why it is being voided. The signers see the reason."
            return
        }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.signature_void, args)
            if let refused = Signatures.refusal(reply, otherwise: "K12 Stack did not void the envelope.") {
                actionProblem = refused
                notice = nil
            } else {
                actionProblem = nil
                voidReason = ""
                notice = "Voided. Everyone who was asked to sign has been told."
                await load()
            }
        } catch {
            actionProblem = Assistant.message(error)
        }
    }
}

private struct RecipientRow: View {
    let recipient: Signatures.Recipient

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title = recipient.title {
                Text("\(recipient.name), \(title)").fontWeight(.semibold)
            } else {
                Text(recipient.name).fontWeight(.semibold)
            }
            Text(line)
                .font(.footnote)
                .foregroundStyle(recipient.status == "Declined" ? Color.red : Color.secondary)
            if let reason = recipient.declineReason {
                Text("Declined: \(reason)").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var line: String {
        var parts: [String] = [recipient.roleWords]
        if recipient.isSigner && !recipient.status.isEmpty {
            if let when = Signatures.when(recipient.when) {
                parts.append("\(recipient.status) \(when)")
            } else {
                parts.append(recipient.status)
            }
        }
        return parts.joined(separator: ". ")
    }
}

// MARK: - Signing

private enum MarkKind: String, Identifiable {
    case signature = "Signature"
    case initials = "Initials"

    var id: String { rawValue }
}

/// The signing page's steps, run with the person's own signing link: prove who they are when the sender asked for it,
/// agree to sign electronically, fill in their own fields, then sign with Face ID (0299), or decline.
private struct SigningView: View {
    let token: String
    /// The to-do this signature is: Face ID names it, and the district checks it is the person's turn.
    let item: WorkItem
    /// Opened from the work list, inside its own navigation, rather than as a sheet.
    var embedded = false
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// This phone has no Face ID key yet: the hours a newly added phone waits (0273).
    @State private var faceIDSetUp: Int?
    @State private var addingPhone = false
    @State private var opened: Signatures.Opened?
    @State private var problem: String?
    @State private var stepProblem: String?
    @State private var notice: String?
    @State private var working = false
    @State private var code = ""
    @State private var codeWait = false
    @State private var agreed = false
    @State private var entries = Signatures.Entries()
    @State private var adopting: MarkKind?
    @State private var askingDecline = false
    @State private var declineReason = ""

    var body: some View {
        Form {
            if let opened, opened.allowed {
                content(opened)
            } else if let opened {
                Section {
                    Text(opened.title).font(.headline)
                    Text(opened.reason ?? "This link can't be used now.")
                }
                if let notice {
                    Section { Label(notice, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else {
                Section { ProgressView("Opening the document") }
            }
        }
        .glassList()
        .navigationTitle("Sign")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !embedded {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task { await load() }
        .sheet(item: $adopting) { kind in
            NavigationStack {
                AdoptMarkView(kind: kind.rawValue) { png, method, typed in
                    entries.adopt(kind: kind.rawValue, png: png, method: method, typed: typed)
                }
            }
        }
        .alert("Decline to sign?", isPresented: $askingDecline) {
            TextField("Why are you declining?", text: $declineReason)
            Button("Decline", role: .destructive) { Task { await decline() } }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("The sender is told, with your reason, and the document stops here. You can't sign it after declining.")
        }
    }

    @ViewBuilder private func content(_ v: Signatures.Opened) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                if let district = v.district {
                    Text(district).font(.caption).foregroundStyle(.secondary)
                }
                Text(v.title).font(.title3.weight(.semibold))
                if v.state != "prove" {
                    Text(fromLine(v)).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            if let message = v.message, v.state != "prove" {
                Text(message).italic()
            }
        }
        if let notice {
            Section { Label(notice, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        if let stepProblem {
            Section { Label(stepProblem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        if let hours = faceIDSetUp {
            Section {
                Button {
                    Task { await addPhone() }
                } label: {
                    Label("Add this phone for Face ID", systemImage: "faceid")
                }
                .disabled(addingPhone)
            } footer: {
                Text("Signing on the phone takes Face ID on this phone. A newly added phone can sign after \(hours) hours, in case someone else added it, and you're told when a phone is added. Until then, sign on the website.")
            }
        }
        switch v.state {
        case "prove":
            prove(v)
        case "sign":
            if v.consented {
                signForm(v)
            } else {
                consent(v)
            }
        default:
            if let standing = v.standing {
                Section { Text(standing) }
            }
            documentSection(v)
        }
    }

    private func fromLine(_ v: Signatures.Opened) -> String {
        if let role = v.signsAs { return "From \(v.from). You sign as \(role)." }
        return "From \(v.from)."
    }

    // Proving who they are

    @ViewBuilder private func prove(_ v: Signatures.Opened) -> some View {
        Section {
            Text(v.greeting)
            Text(v.proveWords)
            if v.needs == "Email code" {
                Button("Email me a code") { Task { await sendCode() } }
                    .disabled(working || codeWait)
            }
            if v.takesCode {
                TextField("Code", text: $code)
                    .keyboardType(v.needs == "Email code" ? UIKeyboardType.numberPad : UIKeyboardType.default)
                    .textContentType(.oneTimeCode)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button {
                    Task { await proveNow() }
                } label: {
                    if working { ProgressView() } else { Text("Continue") }
                }
                .disabled(working || Signatures.proveArgs(token: token, code: code) == nil)
            }
        } header: {
            Text("Confirm it's you")
        }
    }

    // Agreeing to sign electronically

    @ViewBuilder private func consent(_ v: Signatures.Opened) -> some View {
        let words: String = v.consentText.isEmpty ? "You agree to use electronic records and signatures for this document." : v.consentText
        Section {
            Text(words)
            Toggle("I agree to use electronic records and signatures", isOn: $agreed)
            Button {
                Task { await consentNow() }
            } label: {
                if working { ProgressView() } else { Text("Continue") }
            }
            .disabled(!agreed || working)
        } header: {
            Text("Before you sign")
        }
        documentSection(v)
        declineSection
    }

    // Filling in their own fields

    @ViewBuilder private func signForm(_ v: Signatures.Opened) -> some View {
        let mine = v.mine
        let pages = Array(Set(mine.map(\.page))).sorted()
        Section {
            Text(Signatures.faceIDProgressWords(entries, v.fields)).fontWeight(.semibold)
            Text("Fill in each box below. Your signature goes where it is asked for, and the date fills itself in.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        documentSection(v)
        ForEach(pages, id: \.self) { page in
            Section {
                ForEach(mine.filter { $0.page == page }) { field in
                    fieldRow(field, v)
                }
            } header: {
                Text("Page \(page)")
            }
        }
        Section {
            Button {
                Task { await finish(v) }
            } label: {
                if working { ProgressView() } else { Label("Sign with Face ID", systemImage: "faceid") }
            }
            .buttonStyle(.borderedProminent)
            .disabled(working || entries.payload(fields: v.fields) == nil)
        } footer: {
            Text("By choosing Sign with Face ID, you sign this document electronically. Face ID confirms it's you, and the district checks it before your signature is recorded.")
        }
        declineSection
    }

    @ViewBuilder private func fieldRow(_ field: Signatures.Field, _ v: Signatures.Opened) -> some View {
        switch field.kind {
        case "Signature", "Initials":
            MarkRow(field: field, png: entries.png(for: field.kind)) {
                adopting = field.kind == "Initials" ? MarkKind.initials : MarkKind.signature
            }
        case "Name":
            LabeledContent(field.title, value: v.myName)
        case "Date signed":
            LabeledContent(field.title, value: Signatures.today())
        case "Text":
            TextField(textPrompt(field), text: textBinding(field.id), axis: .vertical)
        case "Checkbox":
            Toggle(field.title, isOn: checkBinding(field.id))
        default:
            Text(field.title).foregroundStyle(.secondary)
        }
    }

    private func textPrompt(_ field: Signatures.Field) -> String {
        field.required ? field.title : field.title + " (optional)"
    }

    private func textBinding(_ id: String) -> Binding<String> {
        Binding(get: { entries.values[id] ?? "" }, set: { entries.setText(id, $0) })
    }

    private func checkBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { entries.isChecked(id) }, set: { entries.setChecked(id, $0) })
    }

    @ViewBuilder private func documentSection(_ v: Signatures.Opened) -> some View {
        let read: String = v.state == "completed" && v.sealed ? "Read the signed copy" : "Read the document"
        Section {
            if v.isDemoFile {
                Text(Signatures.demoDocument).foregroundStyle(.secondary)
            } else {
                NavigationLink {
                    SignatureDocumentView(token: token, title: v.fileName ?? v.title)
                } label: {
                    Label(read, systemImage: "doc.text.magnifyingglass")
                }
            }
            if embedded, let envelope = Signatures.ToDo.step(item)?.envelope {
                NavigationLink {
                    EnvelopeView(id: envelope)
                } label: {
                    Label("Who signs, and the audit trail", systemImage: "person.2.badge.gearshape")
                }
            }
        } header: {
            Text("The document")
        } footer: {
            if let name = v.fileName {
                Text(name)
            }
        }
    }

    private var declineSection: some View {
        Section {
            Button("Decline to sign", role: .destructive) {
                declineReason = ""
                askingDecline = true
            }
            .disabled(working)
        }
    }

    // The server's steps

    private func load() async {
        do {
            opened = Signatures.Opened(json: try await Backend.shared.call(.public_signature_open, Signatures.tokenArgs(token)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func sendCode() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.public_signature_send_code, Signatures.tokenArgs(token))
            if let refused = Signatures.refusal(reply, otherwise: "The code could not be sent.") {
                stepProblem = refused
            } else {
                stepProblem = nil
                notice = Signatures.codeSentWords(reply)
                codeWait = true
                Task {
                    try? await Task.sleep(for: .seconds(60))
                    codeWait = false
                }
            }
        } catch {
            stepProblem = Assistant.message(error)
        }
    }

    private func proveNow() async {
        guard let args = Signatures.proveArgs(token: token, code: code) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.public_signature_prove, args)
            if let refused = Signatures.refusal(reply, otherwise: "That code isn't right.") {
                stepProblem = refused
            } else {
                stepProblem = nil
                notice = nil
                code = ""
                await load()
            }
        } catch {
            stepProblem = Assistant.message(error)
        }
    }

    private func consentNow() async {
        guard agreed else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.public_signature_consent, Signatures.tokenArgs(token))
            if let refused = Signatures.refusal(reply, otherwise: "This link can't be used to sign now.") {
                stepProblem = refused
            } else {
                stepProblem = nil
                await load()
            }
        } catch {
            stepProblem = Assistant.message(error)
        }
    }

    /// The signature takes Face ID, checked by the district, before it is recorded (0299).
    private func finish(_ v: Signatures.Opened) async {
        guard entries.payload(fields: v.fields) != nil, let envelope = Signatures.ToDo.step(item)?.envelope else { return }
        working = true
        defer { working = false }
        switch await model.signWithFaceID(item, envelope: envelope, entries: entries, fields: v.fields) {
        case .done:
            stepProblem = nil
            faceIDSetUp = nil
            notice = String(localized: "Signed with Face ID. Thank you.")
            entries = Signatures.Entries()
            await load()
        case let .setUp(hours):
            faceIDSetUp = hours
            stepProblem = nil
        case let .waiting(until):
            if let until {
                stepProblem = String(localized: "This phone can sign with Face ID from \(until.formatted(date: .abbreviated, time: .shortened)). Until then, sign on the website.")
            } else {
                stepProblem = String(localized: "This phone can't sign with Face ID yet. Until it can, sign on the website.")
            }
        case let .stopped(words):
            stepProblem = words
        }
    }

    private func addPhone() async {
        addingPhone = true
        defer { addingPhone = false }
        let result = await model.addReleasePhone()
        if result.allowed { faceIDSetUp = nil }
        stepProblem = Signatures.ToDo.words(result.say)
    }

    private func decline() async {
        guard let args = Signatures.declineArgs(token: token, reason: declineReason) else {
            stepProblem = "Say why you are declining, in a few words. The sender sees it."
            return
        }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.public_signature_decline, args)
            if let refused = Signatures.refusal(reply, otherwise: "This link can't be used now.") {
                stepProblem = refused
            } else {
                stepProblem = nil
                declineReason = ""
                notice = "Declined. The sender has been told."
                await load()
            }
        } catch {
            stepProblem = Assistant.message(error)
        }
    }
}

/// One Signature or Initials box: what the person adopted, or a button to sign.
private struct MarkRow: View {
    let field: Signatures.Field
    let png: String?
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(field.title).foregroundStyle(Color.primary)
                    if let picture {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 60)
                            .padding(4)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .accessibilityLabel(doneWords)
                    } else {
                        Text(askWords).fontWeight(.semibold)
                    }
                }
                Spacer()
                Image(systemName: png == nil ? "pencil.and.scribble" : "checkmark.circle.fill")
                    .foregroundStyle(png == nil ? Color.accentColor : Color.green)
            }
        }
    }

    private var picture: UIImage? {
        guard let png, let data = Signatures.pngData(fromDataURL: png) else { return nil }
        return UIImage(data: data)
    }

    private var askWords: String {
        field.kind == "Initials" ? "Initial here" : "Sign here"
    }

    private var doneWords: String {
        field.kind == "Initials" ? "Your initials" : "Your signature"
    }
}

/// Adopting a signature or initials: drawn with a finger or Apple Pencil, or typed. Nothing is filled in for the
/// person; the picture is made only when they choose Adopt and sign.
private struct AdoptMarkView: View {
    let kind: String
    let adopted: (String, String, String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var mode = "drawn"
    @State private var canvas = PKCanvasView()
    @State private var inked = false
    @State private var typed = ""
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker("How", selection: $mode) {
                    Text("Draw").tag("drawn")
                    Text("Type").tag("typed")
                }
                .pickerStyle(.segmented)
            }
            if mode == "drawn" {
                Section {
                    SignaturePad(canvas: canvas, inked: $inked)
                        .frame(height: 200)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityLabel(drawWords)
                    Button("Clear") {
                        canvas.drawing = PKDrawing()
                        inked = false
                    }
                    .disabled(!inked)
                } footer: {
                    Text("Use your finger or Apple Pencil in the box.")
                }
            } else {
                Section {
                    TextField(typePrompt, text: $typed)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .onChange(of: typed) { _, new in
                            let limit = Signatures.typedLimit(for: kind)
                            if new.count > limit { typed = String(new.prefix(limit)) }
                        }
                    if !trimmed.isEmpty {
                        Text(trimmed)
                            .font(.custom(SignatureArt.scriptFont, size: 40))
                            .foregroundStyle(Color(uiColor: SignatureArt.ink))
                            .lineLimit(1)
                            .minimumScaleFactor(0.4)
                            .frame(maxWidth: .infinity, minHeight: 80)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
            Section {
                Text(agreeWords).font(.footnote).foregroundStyle(.secondary)
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .glassList()
        .scrollDisabled(mode == "drawn")
        .navigationTitle(titleWords)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Adopt and sign") { adopt() }
                    .disabled(!ready)
            }
        }
    }

    private var isInitials: Bool { kind == "Initials" }
    private var trimmed: String { typed.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var ready: Bool { mode == "drawn" ? inked : !trimmed.isEmpty }
    private var titleWords: String { isInitials ? "Add your initials" : "Add your signature" }
    private var drawWords: String { isInitials ? "Draw your initials here" : "Draw your signature here" }
    private var typePrompt: String { isInitials ? "Your initials" : "Your full name" }
    private var agreeWords: String {
        let what: String = isInitials ? "initials" : "signature"
        return "By choosing Adopt and sign, you agree this is your electronic \(what) and it has the same effect as signing by hand."
    }

    private func adopt() {
        let size = Signatures.pixels(for: kind)
        let png: Data?
        if mode == "drawn" {
            png = SignatureArt.drawn(canvas.drawing, width: size.width, height: size.height)
        } else {
            png = SignatureArt.typed(trimmed, width: size.width, height: size.height)
        }
        guard let png else {
            let missing: String = mode == "drawn" ? "Draw in the box first." : "Type it first."
            problem = missing
            return
        }
        let typedName: String? = mode == "typed" ? trimmed : nil
        adopted(Signatures.pngDataURL(png), mode, typedName)
        dismiss()
    }
}

/// The drawing box: PencilKit, any finger or pencil, dark ink on white, in light mode so the ink never flips.
private struct SignaturePad: UIViewRepresentable {
    let canvas: PKCanvasView
    @Binding var inked: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.drawingPolicy = .anyInput
        canvas.tool = PKInkingTool(.pen, color: SignatureArt.ink, width: 4)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.overrideUserInterfaceStyle = .light
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(inked: $inked)
    }

    @MainActor
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let inked: Binding<Bool>

        init(inked: Binding<Bool>) {
            self.inked = inked
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            inked.wrappedValue = !canvasView.drawing.strokes.isEmpty
        }
    }
}

/// Turns an adopted mark into the PNG the server takes: a transparent background, about 600x200 for a signature and
/// 300x200 for initials.
@MainActor
private enum SignatureArt {
    static let ink = UIColor(red: 0.05, green: 0.10, blue: 0.25, alpha: 1)
    static let scriptFont = "SnellRoundhand-Bold"

    static func drawn(_ drawing: PKDrawing, width: Int, height: Int) -> Data? {
        guard !drawing.strokes.isEmpty else { return nil }
        let bounds = drawing.bounds.insetBy(dx: -8, dy: -8)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        var picture = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            picture = drawing.image(from: bounds, scale: 2)
        }
        return fit(picture, width: width, height: height)
    }

    static func typed(_ text: String, width: Int, height: Int) -> Data? {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return nil }
        let target = CGSize(width: width, height: height)
        let line = words as NSString
        var size: CGFloat = 110
        var attributes = textAttributes(size)
        while line.size(withAttributes: attributes).width > target.width - 30 && size > 24 {
            size -= 4
            attributes = textAttributes(size)
        }
        let measured = line.size(withAttributes: attributes)
        let origin = CGPoint(x: 15, y: max(0, (target.height - measured.height) / 2))
        return renderer(target).pngData { _ in
            line.draw(at: origin, withAttributes: attributes)
        }
    }

    private static func textAttributes(_ size: CGFloat) -> [NSAttributedString.Key: Any] {
        let font = UIFont(name: scriptFont, size: size) ?? UIFont.italicSystemFont(ofSize: size)
        return [.font: font, .foregroundColor: ink]
    }

    private static func fit(_ image: UIImage, width: Int, height: Int) -> Data? {
        let target = CGSize(width: width, height: height)
        let w = image.size.width
        let h = image.size.height
        guard w > 0, h > 0 else { return nil }
        let scale = min(target.width / w, target.height / h)
        let drawnSize = CGSize(width: w * scale, height: h * scale)
        let origin = CGPoint(x: (target.width - drawnSize.width) / 2, y: (target.height - drawnSize.height) / 2)
        return renderer(target).pngData { _ in
            image.draw(in: CGRect(origin: origin, size: drawnSize))
        }
    }

    private static func renderer(_ size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format)
    }
}

// MARK: - From the work list

/// A document waiting on the person, opened from their work list (0299): the person's own fresh signing link, then
/// the signing steps on this screen, with Face ID for the signature itself.
struct SignatureToDoView: View {
    let item: WorkItem
    @State private var token: String?
    @State private var problem: String?

    var body: some View {
        Group {
            if let token {
                SigningView(token: token, item: item, embedded: true)
            } else {
                List {
                    GlassRows {
                        Section {
                            Text(item.title).font(.headline)
                            if let problem {
                                Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                            } else {
                                ProgressView("Opening the document")
                            }
                        }
                    }
                }
                .glassList()
                .navigationTitle("Sign")
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard token == nil else { return }
        guard let step = Signatures.ToDo.step(item), step.onPhone else {
            problem = Signatures.ToDo.website
            return
        }
        do {
            let link = Signatures.signLink(try await Backend.shared.call(.signature_sign_link, Signatures.envelopeOnly(step.envelope)))
            token = link.token
            problem = link.reason
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Every envelope the person sent or is named on, from the work list: where a sender reminds or voids (0299).
struct SignaturesListLink: View {
    var body: some View {
        NavigationLink {
            SignaturesView()
        } label: {
            Label("Documents you sent or signed", systemImage: "signature")
        }
    }
}

// MARK: - The document

/// The document itself, read on the phone with PDFKit. The file comes from the district's signatures service by the
/// signing link, which decides what the link may open.
private struct SignatureDocumentView: View {
    let token: String
    let title: String
    @State private var document: PDFDocument?
    @State private var unreadable = false
    @State private var problem: String?

    var body: some View {
        Group {
            if let document {
                PDFPages(document: document)
                    .ignoresSafeArea(edges: .bottom)
            } else if unreadable {
                ContentUnavailableView("The document could not be opened", systemImage: "doc.questionmark",
                                       description: Text("The file isn't a PDF this phone can read."))
            } else if let problem {
                ContentUnavailableView("The document could not be opened", systemImage: "exclamationmark.triangle",
                                       description: Text(problem))
            } else {
                ProgressView("Opening the document")
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        guard document == nil else { return }
        do {
            let bytes = try await Backend.shared.downloadSignatureFile(token: token)
            if let pdf = PDFDocument(data: bytes) {
                document = pdf
                unreadable = false
            } else {
                unreadable = true
            }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct PDFPages: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = document
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}
