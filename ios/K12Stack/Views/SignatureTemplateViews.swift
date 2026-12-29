import K12StackCore
import SwiftUI

// Signature templates on the phone (Core 0843): start from a template, fill in who signs, and send; send one document to
// a group of staff and see who has signed; change a signer's name or email after sending. A template is made on the
// website, where the boxes are placed on the PDF, and a sheet of names is sent from there too.

// MARK: - The two lists on the Signatures screen

struct SignatureTemplateSections: View {
    let listing: Signatures.TemplateListing

    var body: some View {
        if !listing.templates.isEmpty {
            Section {
                ForEach(listing.templates) { template in
                    if template.websiteOnly {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(template.name).fontWeight(.semibold)
                            Text("For a paper that moves money. Use it on the website.").font(.footnote).foregroundStyle(.secondary)
                        }
                    } else {
                        NavigationLink {
                            TemplateSendView(template: template, mayMany: listing.mayMany)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(template.name).fontWeight(.semibold)
                                Text("Signed by: \(template.signsWords)").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } header: {
                Text("Send from a template")
            } footer: {
                Text("Templates are made on the website: open an envelope of yours and choose Save as a template.")
            }
        }
        if !listing.sends.isEmpty {
            Section {
                ForEach(listing.sends) { send in
                    NavigationLink {
                        ManySendView(id: send.id, title: send.title)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(send.title).fontWeight(.semibold)
                            Text("\(send.forWhom). \(send.signedWords).").font(.footnote).foregroundStyle(.secondary)
                            Text(send.state).font(.footnote).foregroundStyle(manyTone(send.state))
                        }
                    }
                }
            } header: {
                Text("Sent to many people")
            }
        }
    }
}

private func manyTone(_ state: String) -> Color {
    switch state {
    case "Finished", "Signed": return Color.green
    case "Sending", "Out for signature": return Color.orange
    case "Stopped", "Not sent", "Declined", "Expired", "Voided": return Color.red
    default: return Color.secondary
    }
}

// MARK: - Who fills a role

/// One role: a member of staff found by name, or someone outside by name and email.
private struct RoleFields: View {
    let title: String
    let needsCode: Bool
    @Binding var answer: Signatures.RoleAnswer
    @State private var finding = false

    var body: some View {
        Section {
            if let name = answer.personName, answer.person != nil {
                LabeledContent("Member of staff", value: name)
                Button("Someone else") {
                    answer.person = nil
                    answer.personName = nil
                }
            } else {
                Button {
                    finding = true
                } label: {
                    Label("Choose a member of staff", systemImage: "person.crop.circle.badge.plus")
                }
                TextField("Or a name from outside", text: $answer.name)
                    .textContentType(.name)
                TextField("Email", text: $answer.email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            if needsCode {
                TextField("Access code", text: $answer.code)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        } header: {
            Text(title)
        } footer: {
            if needsCode {
                Text("At least 4 characters. Tell the code to them yourself, not by email.")
            }
        }
        .sheet(isPresented: $finding) {
            NavigationStack {
                StaffFinder { person in
                    answer.person = person.id
                    answer.personName = person.name
                    finding = false
                }
            }
        }
    }
}

private struct StaffFinder: View {
    let onPick: @MainActor (StaffHelp.DirectoryPerson) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var people: [StaffHelp.DirectoryPerson] = []
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
                Section {
                    ForEach(people) { person in
                        Button {
                            onPick(person)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(person.name).fontWeight(.semibold)
                                Text(person.title).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(person.email == nil)
                    }
                } footer: {
                    Text("Someone with no email address can't be sent a document.")
                }
            }
        }
        .glassList()
        .navigationTitle("Choose a person")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "name, job, department or campus")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .task(id: search) {
            if !people.isEmpty { try? await Task.sleep(for: .milliseconds(400)) }
            guard !Task.isCancelled else { return }
            await load()
        }
    }

    private func load() async {
        do {
            let found = StaffHelp.Directory(json: try await Backend.shared.call(.staff_directory, StaffHelp.directoryArgs(search)))
            guard !Task.isCancelled else { return }
            people = found.people
            problem = found.allowed ? nil : found.reason
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Send from a template

private struct TemplateSendView: View {
    let template: Signatures.Template
    let mayMany: Bool
    @State private var title: String
    @State private var message: String
    @State private var answers: [String: Signatures.RoleAnswer]
    @State private var key = UUID().uuidString.lowercased()
    @State private var problem: String?
    @State private var sent = false
    @State private var working = false
    @State private var asking = false

    init(template: Signatures.Template, mayMany: Bool) {
        self.template = template
        self.mayMany = mayMany
        _title = State(initialValue: template.title)
        _message = State(initialValue: template.message)
        let filled: [(String, Signatures.RoleAnswer)] = template.roles.map { ($0.key, Signatures.RoleAnswer(role: $0)) }
        _answers = State(initialValue: Dictionary(uniqueKeysWithValues: filled))
    }

    var body: some View {
        Form {
            if sent {
                Section {
                    Label("Sent. The first to sign has the link now.", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                }
            } else {
                Section {
                    TextField("What is being signed", text: $title, axis: .vertical)
                    TextField("Message to signers", text: $message, axis: .vertical)
                    if let file = template.fileName {
                        LabeledContent("Document", value: file)
                    }
                }
                ForEach(template.roles) { role in
                    RoleFields(title: role.heading, needsCode: role.needsCode, answer: binding(role.key))
                }
                Section {
                    Button {
                        problem = Signatures.missing(template.roles, answers)
                        asking = problem == nil
                    } label: {
                        if working { ProgressView() } else { Label("Send for signature", systemImage: "paperplane.fill") }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(working)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                } footer: {
                    Text("Check each address. A link goes to whoever holds it.")
                }
                if mayMany && template.canGoToMany {
                    Section {
                        NavigationLink {
                            ManyStartView(template: template)
                        } label: {
                            Label("Send it to a group of staff", systemImage: "person.3.fill")
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(template.name)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Send it for signature?", isPresented: $asking, titleVisibility: .visible) {
            Button("Send") { Task { await send() } }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func binding(_ role: String) -> Binding<Signatures.RoleAnswer> {
        Binding(get: { answers[role] ?? Signatures.RoleAnswer() }, set: { answers[role] = $0 })
    }

    private func send() async {
        guard let args = Signatures.fromTemplateArgs(template, title: title, message: message, answers: answers, key: key) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.signature_from_template, args)
            problem = Signatures.refusal(reply, otherwise: "K12 Stack did not send it.")
            sent = problem == nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - One document to a group of staff

private struct ManyStartView: View {
    let template: Signatures.Template
    @State private var groups: Signatures.Groups?
    @State private var role: String
    @State private var picked: Signatures.StaffGroup?
    @State private var answers: [String: Signatures.RoleAnswer]
    @State private var key = UUID().uuidString.lowercased()
    @State private var look: Signatures.Look?
    @State private var problem: String?
    @State private var working = false
    @State private var asking = false
    @State private var started: String?

    init(template: Signatures.Template) {
        self.template = template
        let open: Signatures.TemplateRole? = template.signers.first { $0.person == nil } ?? template.signers.first
        _role = State(initialValue: open?.key ?? "")
        let filled: [(String, Signatures.RoleAnswer)] = template.roles.map { ($0.key, Signatures.RoleAnswer(role: $0)) }
        _answers = State(initialValue: Dictionary(uniqueKeysWithValues: filled))
    }

    var body: some View {
        Form {
            if let started {
                Section {
                    Label("On its way.", systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    NavigationLink("See who has signed") {
                        ManySendView(id: started, title: template.title)
                    }
                }
            } else if let groups, groups.allowed {
                chooser(groups)
            } else if let groups {
                Section { Text(groups.reason ?? "Sending to many people takes a manager or above.").foregroundStyle(.secondary) }
            } else if problem == nil {
                Section { ProgressView("Loading the groups") }
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        .glassList()
        .navigationTitle("Send to a group")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onChange(of: role) { look = nil }
        .onChange(of: picked) { look = nil }
        .onChange(of: answers) { look = nil }
        .confirmationDialog(look?.words ?? "Send it?", isPresented: $asking, titleVisibility: .visible) {
            Button("Send") { Task { await go(look: false) } }
            Button("Not yet", role: .cancel) {}
        }
    }

    @ViewBuilder private func chooser(_ groups: Signatures.Groups) -> some View {
        Section {
            if template.signers.count > 1 {
                Picker("Who signs many times", selection: $role) {
                    ForEach(template.signers) { signer in
                        Text(signer.name).tag(signer.key)
                    }
                }
            }
            Picker("Send it to", selection: $picked) {
                Text("Choose").tag(Signatures.StaffGroup?.none)
                ForEach(Signatures.Groups.kinds, id: \.self) { kind in
                    ForEach(groups.of(kind)) { group in
                        Text(group.label).tag(Signatures.StaffGroup?.some(group))
                    }
                }
            }
            .pickerStyle(.navigationLink)
        } footer: {
            Text("Each person gets an envelope of their own. Up to \(groups.limit) people in one send. Anyone who has it already is left out. A sheet of names is sent from the website.")
        }
        ForEach(template.roles.filter { $0.key != role }) { other in
            RoleFields(title: other.heading, needsCode: other.needsCode, answer: binding(other.key))
        }
        Section {
            Button {
                Task { await go(look: true) }
            } label: {
                if working { ProgressView() } else { Label("Check the list", systemImage: "list.bullet.clipboard") }
            }
            .disabled(working || picked == nil)
            if let look {
                Text(look.words)
                Button {
                    asking = true
                } label: {
                    Label("Send", systemImage: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(working || look.people == 0)
            }
        }
    }

    private func binding(_ role: String) -> Binding<Signatures.RoleAnswer> {
        Binding(get: { answers[role] ?? Signatures.RoleAnswer() }, set: { answers[role] = $0 })
    }

    private func load() async {
        guard groups == nil else { return }
        do {
            groups = Signatures.Groups(json: try await Backend.shared.call(.signature_groups, .object([:])))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func go(look only: Bool) async {
        guard let picked else { return }
        let others: [Signatures.TemplateRole] = template.roles.filter { $0.key != role }
        problem = Signatures.missing(others, answers)
        guard let args = Signatures.manyArgs(template, role: role, group: picked, title: template.title, message: template.message,
                                             answers: answers, key: key, look: only) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.signature_batch_start, args)
            if let refused = Signatures.refusal(reply, otherwise: "K12 Stack did not send it.") {
                problem = refused
                look = nil
            } else if only {
                look = Signatures.Look(json: reply)
            } else {
                started = reply["id"]?.text
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - How far a send to many is

private struct ManySendView: View {
    let id: String
    let title: String
    @State private var send: Signatures.ManySend?
    @State private var problem: String?
    @State private var asking = false
    @State private var reason = ""

    var body: some View {
        List {
            GlassRows {
                if let send {
                    Section {
                        LabeledContent("Sent to", value: send.forWhom)
                        LabeledContent("State") {
                            Text(send.state).foregroundStyle(manyTone(send.state))
                        }
                        LabeledContent("Signed", value: "\(send.signed) of \(send.people)")
                        if send.out > 0 { LabeledContent("Out for signature", value: "\(send.out)") }
                        if send.closed > 0 { LabeledContent("Closed without signing", value: "\(send.closed)") }
                        if send.notSent > 0 { LabeledContent("Not sent", value: "\(send.notSent)") }
                        if let words = send.waitingWords { Text(words).font(.footnote).foregroundStyle(.secondary) }
                        if let stopped = send.stopReason { Text("Stopped: \(stopped)").font(.footnote).foregroundStyle(.secondary) }
                        if send.waiting > 0 {
                            Button("Stop the rest", role: .destructive) {
                                reason = ""
                                asking = true
                            }
                        }
                    }
                    Section {
                        ForEach(send.list) { person in
                            row(person)
                        }
                    } header: {
                        Text("Each person")
                    }
                } else if problem == nil {
                    Section { ProgressView("Loading the list") }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .alert("Stop the rest?", isPresented: $asking) {
            TextField("Why", text: $reason)
            Button("Stop", role: .destructive) { Task { await stop() } }
            Button("Keep sending", role: .cancel) {}
        } message: {
            Text("What has gone out stays out for signature. Void an envelope to take it back.")
        }
    }

    @ViewBuilder private func row(_ person: Signatures.ManySend.Person) -> some View {
        if let envelope = person.envelope {
            NavigationLink {
                SignatureEnvelopeLink(id: envelope)
            } label: {
                words(person)
            }
        } else {
            words(person)
        }
    }

    private func words(_ person: Signatures.ManySend.Person) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(person.name).fontWeight(.semibold)
            Text(person.status).font(.footnote).foregroundStyle(manyTone(person.status))
            if let waiting = person.waitingOn { Text("Waiting on \(waiting)").font(.footnote).foregroundStyle(.secondary) }
            if let why = person.why { Text(why).font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        do {
            let reply = try await Backend.shared.call(.signature_batch, Signatures.batchArgs(id))
            problem = Signatures.refusal(reply, otherwise: "You can see what you sent yourself.")
            if problem == nil { send = Signatures.ManySend(json: reply) }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func stop() async {
        guard let args = Signatures.stopArgs(id, reason: reason) else {
            problem = "Say why it is being stopped."
            return
        }
        do {
            let reply = try await Backend.shared.call(.signature_batch_stop, args)
            let refused: String? = Signatures.refusal(reply, otherwise: "K12 Stack did not stop it.")
            await load()
            if let refused { problem = refused }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - A signer put right after sending

struct FixSignerView: View {
    let recipient: Signatures.Recipient
    let onDone: @MainActor (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var answer: Signatures.RoleAnswer
    @State private var problem: String?
    @State private var working = false

    init(recipient: Signatures.Recipient, onDone: @escaping @MainActor (String) -> Void) {
        self.recipient = recipient
        self.onDone = onDone
        let start = recipient.person == nil
            ? Signatures.RoleAnswer(name: recipient.name, email: recipient.email)
            : Signatures.RoleAnswer(person: recipient.person, personName: recipient.name)
        _answer = State(initialValue: start)
    }

    var body: some View {
        Form {
            RoleFields(title: "Who should sign", needsCode: recipient.verify == "Access code", answer: $answer)
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text(recipient.status == "Waiting" ? "Save" : "Save and send a new link") }
                }
                .disabled(working || Signatures.fixArgs(recipient: recipient, answer: answer) == nil)
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            } footer: {
                Text("The link sent before stops working. The change is kept in the audit trail.")
            }
        }
        .glassList()
        .navigationTitle("Change who signs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func save() async {
        guard let args = Signatures.fixArgs(recipient: recipient, answer: answer) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.signature_fix_recipient, args)
            if let refused = Signatures.refusal(reply, otherwise: "K12 Stack did not change who signs.") {
                problem = refused
            } else {
                onDone(Signatures.fixedWords(reply))
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
