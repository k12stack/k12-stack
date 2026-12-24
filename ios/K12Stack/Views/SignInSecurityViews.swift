import CoreImage.CIFilterBuiltins
import K12StackCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// A second sign-in step on the phone (Core 0288, docs/design/backups-and-mfa.md): setting up an authenticator app,
// entering its code at sign-in, a spare app, removing one, entering a code again before a sensitive step, the district's
// rule to read, and resets that two administrators approve. And the district's backups: status, history and Run now
// (0289). Backup keys, where copies go, approvals and downloads stay on the website. The server decides every one of
// these again; the phone only shows what it says.

// MARK: - At sign-in

/// Shown while the server says this sign-in still owes the second step. The person is not signed out.
struct SecondStepView: View {
    @Environment(AppModel.self) private var model
    @State private var apps: [MFAFactor]?
    @State private var problem: String?

    private var lead: String {
        switch model.secondStep {
        case let .verify(words)?, let .enroll(words)?: return words
        default: return String(localized: "Enter the code from your authenticator app.")
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let apps, !apps.isEmpty {
                    CodeCheckForm(lead: lead, apps: apps) {
                        Task { await model.finishSecondStep() }
                    }
                } else if apps != nil {
                    AppSetupView(lead: lead) {
                        Task { await model.finishSecondStep() }
                    }
                } else if let problem {
                    Form {
                        GlassRows {
                            Section {
                                Label(problem, systemImage: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                                Button("Try again") { Task { await load() } }
                            }
                        }
                    }
                    .glassList()
                } else {
                    ProgressView("Opening K12 Stack")
                }
            }
            .navigationTitle("Second sign-in step")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Sign out") { Task { await model.signOut() } }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        problem = nil
        let found = await model.mfaFactors()
        if let why = found.problem {
            problem = why
            return
        }
        // A sign-in service app that checked out counts, even if the server has not heard of it yet: enter its code.
        apps = MFAFactor.verifiedApps(found.factors)
    }
}

/// Six digits, from the keyboard or the code iOS offers above it.
struct CodeField: View {
    @Binding var code: String

    var body: some View {
        TextField("6-digit code", text: $code)
            .keyboardType(.numberPad)
            .textContentType(.oneTimeCode)
            .font(.title2.monospacedDigit())
            .onChange(of: code) { _, typed in
                let digits = String(typed.filter { $0.isASCII && $0.isNumber }.prefix(6))
                if digits != typed { code = digits }
            }
    }
}

/// Enter the code from one of the person's apps. Used at sign-in and when a sensitive step asks again.
struct CodeCheckForm: View {
    let lead: String
    let apps: [MFAFactor]
    let onChecked: @MainActor () -> Void

    @Environment(AppModel.self) private var model
    @State private var chosen = ""
    @State private var code = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            GlassRows {
                Section {
                    Label(lead, systemImage: "lock.shield")
                    if apps.count > 1 {
                        Picker("Authenticator app", selection: $chosen) {
                            ForEach(apps) { app in
                                Text(verbatim: app.label).tag(app.id)
                            }
                        }
                    }
                    CodeField(code: $code)
                    Button {
                        Task { await check() }
                    } label: {
                        if working { ProgressView() } else { Text("Check the code") }
                    }
                    .disabled(working || SignInSecurity.code(code) == nil)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                } footer: {
                    Text("Lost your phone? Use your spare app. With no spare, ask your System Architect, Superintendent, a chief or the Director of IT for a reset.")
                }
            }
        }
        .glassList()
        .onAppear {
            if chosen.isEmpty { chosen = apps.first?.id ?? "" }
        }
    }

    private func check() async {
        let factor = chosen.isEmpty ? (apps.first?.id ?? "") : chosen
        working = true
        defer { working = false }
        problem = await model.checkCode(factor: factor, code: code)
        if problem == nil {
            onChecked()
        } else {
            code = ""
        }
    }
}

/// Adding an authenticator app: the QR code and the link for this phone's own password app, then its first code.
/// Right after the person's first app, it offers a spare one on another device, which they may skip.
struct AppSetupView: View {
    var lead: String?
    let onDone: @MainActor () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var enrollment: MFAEnrollment?
    @State private var qr: UIImage?
    @State private var firstApp = false
    @State private var added = false
    @State private var code = ""
    @State private var working = false
    @State private var setupProblem: String?
    @State private var codeProblem: String?
    @State private var copied = false

    var body: some View {
        Form {
            GlassRows {
                if added {
                    spareOffer
                } else {
                    if let lead {
                        Section {
                            Label(lead, systemImage: "lock.shield")
                        }
                    }
                    if let enrollment {
                        steps(enrollment)
                    } else if let setupProblem {
                        Section {
                            Label(setupProblem, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Button("Try again") { Task { await start() } }
                        }
                    } else {
                        Section { ProgressView("Getting a code ready") }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(added ? "Authenticator app added" : "Set up an authenticator app")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if enrollment == nil, !added { await start() }
        }
    }

    @ViewBuilder private func steps(_ enrollment: MFAEnrollment) -> some View {
        Section {
            if let link = enrollment.link {
                Button {
                    openURL(link)
                } label: {
                    Label("Add to Passwords on this iPhone", systemImage: "key.fill")
                }
            }
            if let qr {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 200, maxHeight: 200)
                    .padding(12)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("QR code to scan with an authenticator app on another device")
            }
            LabeledContent("Setup key") {
                Text(verbatim: enrollment.spacedSecret)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            Button {
                copySecret(enrollment.secret)
            } label: {
                Label(copied ? "Copied for 2 minutes" : "Copy the setup key", systemImage: "doc.on.doc")
            }
        } header: {
            Text("1. Add K12 Stack to an authenticator app")
        } footer: {
            Text("On this iPhone, Add to Passwords puts the codes in Apple's Passwords app. On another device, scan the QR code. Google Authenticator, Microsoft Authenticator and 1Password work too. Keep the setup key private: anyone with it can make your codes.")
        }
        Section {
            CodeField(code: $code)
            Button {
                Task { await verify(enrollment) }
            } label: {
                if working { ProgressView() } else { Text("Check the code") }
            }
            .disabled(working || SignInSecurity.code(code) == nil)
            if let codeProblem {
                Label(codeProblem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("2. Enter the code it shows")
        }
    }

    @ViewBuilder private var spareOffer: some View {
        Section {
            Label("Your authenticator app is set up.", systemImage: "checkmark.seal.fill")
                .foregroundStyle(.green)
            Button("Add a spare app") {
                added = false
                Task { await start() }
            }
            Button("Not now") { onDone() }
        } header: {
            Text("Add a spare")
        } footer: {
            Text("A spare is a second authenticator app on another device, such as an iPad or a password manager. If you lose this phone, the spare signs you in. Without one, two administrators must approve a reset.")
        }
    }

    private func start() async {
        setupProblem = nil
        codeProblem = nil
        code = ""
        enrollment = nil
        qr = nil
        let apps = await model.mfaFactors()
        firstApp = MFAFactor.verifiedApps(apps.factors).isEmpty
        let made = await model.startMFASetup()
        guard let enrollment = made.enrollment else {
            setupProblem = made.problem ?? String(localized: "The sign-in service did not start the set-up. Try again.")
            return
        }
        self.enrollment = enrollment
        qr = SetupCode.image(enrollment.uri)
    }

    private func verify(_ enrollment: MFAEnrollment) async {
        working = true
        defer { working = false }
        codeProblem = await model.checkCode(factor: enrollment.id, code: code)
        guard codeProblem == nil else {
            code = ""
            return
        }
        self.enrollment = nil
        qr = nil
        code = ""
        if firstApp {
            firstApp = false
            added = true
        } else {
            onDone()
        }
    }

    /// The key goes on this phone's clipboard only, and leaves it after two minutes.
    private func copySecret(_ secret: String) {
        UIPasteboard.general.setItems([[UTType.plainText.identifier: secret]],
                                      options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(120)])
        copied = true
    }
}

/// The otpauth link as a QR code, drawn on the phone.
private enum SetupCode {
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

// MARK: - Enter a code again before a sensitive step

/// Asked for when the server answers "Enter a code from your authenticator app again". The step is tried once more
/// after the code checks out.
struct CodeAgainSheet: View {
    let why: String

    @Environment(AppModel.self) private var model
    @State private var apps: [MFAFactor]?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Group {
                if let apps, !apps.isEmpty {
                    CodeCheckForm(lead: why, apps: apps) { model.finishCodeAsk(true) }
                } else if apps != nil || problem != nil {
                    Form {
                        GlassRows {
                            Section {
                                Text(problem ?? String(localized: "No authenticator app is set up on this account, so this step can't be confirmed. Set one up in Settings, Sign-in security."))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .glassList()
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Enter a code again")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { model.finishCodeAsk(false) }
                }
            }
        }
        .task {
            let found = await model.mfaFactors()
            problem = found.problem
            apps = found.problem == nil ? MFAFactor.verifiedApps(found.factors) : nil
        }
    }
}

private struct FreshCodePrompt: ViewModifier {
    let active: Bool
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.sheet(isPresented: Binding(get: { active && model.codeAsk != nil },
                                           set: { showing in if !showing { model.finishCodeAsk(false) } })) {
            CodeAgainSheet(why: model.codeAsk ?? "")
                .environment(model)
        }
    }
}

extension View {
    /// Where the "Enter a code again" sheet shows from. One place at a time: the home screen, or Settings while it is open.
    func freshCodePrompt(active: Bool = true) -> some View {
        modifier(FreshCodePrompt(active: active))
    }
}

// MARK: - Settings: Sign-in security

/// The person's second step in Settings: its status, their apps, a spare, removing one, entering a code again, and
/// the way to the district's rule, resets and backups for the people the server shows them to.
struct SignInSecuritySection: View {
    @Binding var settingUp: Bool
    let reloadToken: Int

    @Environment(AppModel.self) private var model
    @State private var status: MFAStatus?
    @State private var apps: [MFAFactor] = []
    @State private var loaded = false
    @State private var problem: String?
    @State private var note: String?
    @State private var removing: MFAFactor?
    @State private var working = false
    @State private var rules: MFARules?
    @State private var resetsShown = false
    @State private var backupsShown = false

    var body: some View {
        Section {
            if model.me?.signedIn != true {
                Text("The demo district doesn't use a second sign-in step.")
                    .foregroundStyle(.secondary)
            } else if !loaded {
                ProgressView()
            } else {
                if let status {
                    LabeledContent("Second sign-in step", value: status.summary())
                }
                ForEach(apps) { app in
                    HStack {
                        Label(app.label, systemImage: "lock.iphone")
                        Spacer(minLength: 8)
                        Button("Remove", role: .destructive) { removing = app }
                            .buttonStyle(.borderless)
                            .disabled(working)
                    }
                }
                Button(apps.isEmpty ? "Set up an authenticator app" : "Add a spare app") { settingUp = true }
                if !apps.isEmpty {
                    Button("Enter a code again") {
                        Task {
                            note = nil
                            if await model.enterCodeAgain() {
                                note = String(localized: "Done. Sensitive steps won't ask for a code for a few minutes.")
                            }
                        }
                    }
                }
                if let rules {
                    NavigationLink {
                        MFARulesView(rules: rules)
                            .environment(model)
                    } label: {
                        Label("Your district's rule", systemImage: "checklist")
                    }
                }
                if resetsShown {
                    NavigationLink {
                        MFAResetsView()
                            .environment(model)
                    } label: {
                        Label("Sign-in resets", systemImage: "person.badge.key")
                    }
                }
                if backupsShown {
                    NavigationLink {
                        BackupsView()
                            .environment(model)
                    } label: {
                        Label("Backups", systemImage: "externaldrive.badge.checkmark")
                    }
                }
                if let note {
                    Label(note, systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } header: {
            Text("Sign-in security")
        } footer: {
            Text("After you sign in, K12 Stack asks for a 6-digit code from an authenticator app. A stolen password alone can't get in. Add a spare on another device in case you lose this phone.")
        }
        .task(id: reloadToken) { await load() }
        .confirmationDialog(apps.count == 1 ? "Remove your only authenticator app?" : "Remove this authenticator app?",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible,
                            presenting: removing) { app in
            Button("Remove", role: .destructive) {
                removing = nil
                Task { await remove(app) }
            }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: { _ in
            Text(apps.count == 1
                 ? "This turns the second sign-in step off. If your role needs it, K12 Stack says no and nothing changes. You may be asked for a code first."
                 : "Your other app keeps working. Remove the entry from the app on that device too.")
        }
    }

    private func load() async {
        guard model.me?.signedIn == true else { return }
        status = await model.mfaStatus()
        let found = await model.mfaFactors()
        apps = MFAFactor.verifiedApps(found.factors)
        problem = found.problem
        rules = await model.mfaRules()
        let backups = await model.backupOverview()
        backupsShown = backups.overview?.allowed == true
        let resets = await model.mfaResets()
        // The server shows resets only to the people who may act on them, and checks again on every step.
        resetsShown = !(resets.list?.items.isEmpty ?? true) || backupsShown || rules != nil
        loaded = true
    }

    private func remove(_ app: MFAFactor) async {
        working = true
        defer { working = false }
        note = nil
        problem = await model.removeFactor(app, isLast: apps.count == 1)
        if problem == nil { note = String(localized: "Removed.") }
        await load()
    }
}

// MARK: - The district's rule, to read

struct MFARulesView: View {
    let rules: MFARules

    var body: some View {
        Form {
            GlassRows {
                Section {
                    ForEach(rules.groups) { group in
                        HStack(alignment: .firstTextBaseline) {
                            Image(systemName: group.required ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(group.required ? Color.accentColor : Color.secondary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: group.label)
                                if !group.help.isEmpty {
                                    Text(verbatim: group.help)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(group.required ? "Required" : "Not required")
                    }
                } header: {
                    Text("Who must use it")
                }
                Section {
                    LabeledContent("Time to set it up",
                                   value: rules.enrollBy.map { String(localized: "Until \(SignInSecurity.dayWords($0))") }
                                       ?? String(localized: "None: required now"))
                    LabeledContent("Ask again for a code after", value: String(localized: "\(rules.freshMinutes) minutes"))
                    LabeledContent("Turned on", value: "\(rules.turnedOn)")
                    LabeledContent("Required but not set up yet", value: "\(rules.mustButNotOn)")
                } footer: {
                    Text("The System Architect changes this rule on the website. Administrators always need a second sign-in step.")
                }
            }
        }
        .glassList()
        .navigationTitle("Your district's rule")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Resets: a lost phone with no spare

struct MFAResetsView: View {
    @Environment(AppModel.self) private var model
    @State private var list: MFAResetList?
    @State private var problem: String?
    @State private var note: String?
    @State private var busy: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("When someone loses their phone and has no spare, one administrator asks for a reset after checking who they are, and a different one approves it. Then every authenticator app on their account is removed, and they set up a new one at their next sign-in.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                NavigationLink {
                    MFAResetRequestView(people: list?.people ?? []) { words in
                        note = words
                        Task { await load() }
                    }
                    .environment(model)
                } label: {
                    Label("Ask for a reset", systemImage: "plus.circle")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .pane(radius: 16)
                }
                .buttonStyle(.plain)
                if let note {
                    Label(note, systemImage: "checkmark.circle")
                        .font(.subheadline)
                }
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                if let list {
                    if !list.waiting.isEmpty {
                        SectionHeading("Waiting")
                        ForEach(list.waiting) { reset in
                            ResetCard(reset: reset, busy: busy == reset.id) { approve in
                                Task { await decide(reset, approve: approve) }
                            }
                        }
                    }
                    if !list.earlier.isEmpty {
                        SectionHeading("Last 90 days")
                        ForEach(list.earlier) { reset in
                            ResetCard(reset: reset, busy: false) { _ in }
                        }
                    }
                    if list.items.isEmpty {
                        Text("No resets in the last 90 days.")
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                    }
                } else if problem == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }
            .padding()
        }
        .background(Backdrop())
        .navigationTitle("Sign-in resets")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        let found = await model.mfaResets()
        list = found.list
        problem = found.problem
    }

    private func decide(_ reset: MFAReset, approve: Bool) async {
        busy = reset.id
        defer { busy = nil }
        note = nil
        problem = await model.decideReset(reset.id, approve: approve)
        if problem == nil {
            note = approve ? String(localized: "Approved. Their authenticator apps are being removed.") : String(localized: "Declined. Nothing changed on their account.")
        }
        await load()
    }
}

/// One reset, in the decision card's style: the facts, then Approve or Decline, then what the choice does and Confirm.
private struct ResetCard: View {
    let reset: MFAReset
    let busy: Bool
    let onDecide: @MainActor (Bool) -> Void

    @State private var chosen: Bool?

    private var lines: [(label: LocalizedStringKey, value: String)] {
        var out: [(label: LocalizedStringKey, value: String)] = [
            ("Why", reset.reason),
            ("Who they are was checked", reset.checkedWords),
            ("Asked by", reset.requestedBy),
        ]
        if let at = reset.requestedAt { out.append(("Asked", SignInSecurity.whenWords(at))) }
        return out
    }

    var body: some View {
        CardFrame(title: reset.person) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(alignment: .firstTextBaseline) {
                    Text(line.label)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text(verbatim: line.value)
                        .multilineTextAlignment(.trailing)
                }
                .font(.subheadline)
                .stripe(index)
                .accessibilityElement(children: .combine)
            }
            Text(verbatim: reset.statusWords)
                .font(.footnote)
                .foregroundStyle(.secondary)
            if reset.canDecide {
                Divider()
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy) { chosen = true }
                    } label: {
                        Text("Approve").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    Button(role: .destructive) {
                        withAnimation(.snappy) { chosen = false }
                    } label: {
                        Text("Decline").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }
                .controlSize(.large)
                if let chosen {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(chosen
                             ? "Approving removes every authenticator app on \(reset.person)'s account, and they set up a new one at their next sign-in. Approve only if you trust how their identity was checked."
                             : "Declining closes this request. Nothing changes on their account.")
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(role: chosen ? nil : .destructive) {
                            onDecide(chosen)
                        } label: {
                            Text(chosen ? "Confirm approve" : "Confirm decline")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent)
                        .tint(chosen ? Color.accentColor : Color.red)
                        .disabled(busy)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

/// Asking for someone's reset, after checking who they are.
struct MFAResetRequestView: View {
    let people: [MFAResetList.Person]
    let onSent: @MainActor (String) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var person = ""
    @State private var reason = ""
    @State private var checkedHow = ""
    @State private var asking = false
    @State private var working = false
    @State private var problem: String?

    private var chosenName: String { people.first { $0.id == person }?.name ?? "" }
    private var ready: Bool { !person.isEmpty && !checkedHow.isEmpty && MFAResetList.reasonIsLongEnough(reason) }

    var body: some View {
        Form {
            GlassRows {
                Section {
                    if people.isEmpty {
                        Text("The phone can ask again for someone with an earlier reset. To ask for anyone else, use Core › Security on the website.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("Person", selection: $person) {
                            Text("Choose").tag("")
                            ForEach(people) { one in
                                Text(verbatim: one.name).tag(one.id)
                            }
                        }
                    }
                } footer: {
                    Text("No one resets their own sign-in.")
                }
                Section {
                    Picker("How you checked who they are", selection: $checkedHow) {
                        Text("Choose").tag("")
                        ForEach(MFAResetList.checkedChoices, id: \.id) { choice in
                            Text(LocalizedStringKey(choice.label)).tag(choice.id)
                        }
                    }
                    TextField("Why the reset is needed", text: $reason, axis: .vertical)
                        .lineLimit(2...5)
                } footer: {
                    Text("Check in person, on a video call, or by calling back the number on file. Never on the word of an email or a text.")
                }
                Section {
                    Button("Ask for the reset") { asking = true }
                        .disabled(!ready || working)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Ask for a reset")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Ask for a reset for \(chosenName)?", isPresented: $asking, titleVisibility: .visible) {
            Button("Ask for the reset") { Task { await send() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A different administrator must approve it within a day. Then every authenticator app on their account is removed.")
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        problem = await model.askForReset(person: person, reason: reason, checkedHow: checkedHow)
        guard problem == nil else { return }
        onSent(String(localized: "Asked. A second administrator approves it."))
        dismiss()
    }
}

// MARK: - Backups: status, history and Run now

struct BackupsView: View {
    @Environment(AppModel.self) private var model
    @State private var overview: BackupOverview?
    @State private var problem: String?
    @State private var note: String?
    @State private var asking = false
    @State private var running = false

    var body: some View {
        Form {
            GlassRows {
                if let overview, overview.allowed {
                    content(overview)
                } else if let overview {
                    Section {
                        Text(overview.reason ?? String(localized: "Only the System Architect, the Superintendent, the CTO and the Director of IT see backups."))
                            .foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                } else {
                    Section { ProgressView("Loading backups") }
                }
            }
        }
        .glassList()
        .navigationTitle("Backups")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Run a backup now?", isPresented: $asking, titleVisibility: .visible) {
            Button("Run now") { Task { await runNow() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It copies the district's records and seals the copy so only the district's backup keys can open it. Up to four can be run by hand each day.")
        }
    }

    @ViewBuilder private func content(_ overview: BackupOverview) -> some View {
        Section {
            if let last = overview.lastReady {
                LabeledContent("Last backup", value: SignInSecurity.whenWords(last.finishedAt ?? last.requestedAt))
            } else {
                LabeledContent("Last backup", value: String(localized: "None yet"))
            }
            LabeledContent("Schedule", value: overview.scheduleWords())
            LabeledContent("Where copies go") {
                Text(verbatim: overview.copyWords)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("On the server", value: overview.keepWords)
            LabeledContent("Keys", value: overview.keyWords)
        } header: {
            Text("Status")
        } footer: {
            Text(LocalizedStringKey(BackupOverview.websiteOnly))
        }
        Section {
            Button {
                asking = true
            } label: {
                if running { ProgressView() } else { Label("Run now", systemImage: "arrow.clockwise.circle") }
            }
            .disabled(running || overview.runBlocked != nil)
            if let blocked = overview.runBlocked {
                Text(verbatim: blocked)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let note {
                Label(note, systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
        if !overview.places.isEmpty {
            Section {
                ForEach(overview.places) { place in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(verbatim: place.label)
                            Spacer(minLength: 8)
                            Text(verbatim: place.stateWords)
                                .foregroundStyle(place.tone == "bad" ? Color.red : (place.tone == "ok" ? Color.green : (place.tone == "warn" ? Color.orange : Color.secondary)))
                        }
                        Text(verbatim: "\(place.kindWords) · \(place.howWords)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(verbatim: place.lastCopyAt.map { "Last good copy " + SignInSecurity.whenWords($0) } ?? String(localized: "No copy there yet"))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if place.state == "failing", let error = place.lastError {
                            Text(verbatim: error)
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Where copies go")
            } footer: {
                Text("Each copy is sealed with the district's keys before it leaves, so these places hold files only the district can open.")
            }
        }
        if !overview.notIncluded.isEmpty {
            Section {
                ForEach(overview.notIncluded, id: \.self) { line in
                    Text(verbatim: line)
                        .font(.footnote)
                }
            } header: {
                Text("Not in a backup")
            }
        }
        Section {
            if overview.runs.isEmpty {
                Text("No backups yet.")
                    .foregroundStyle(.secondary)
            }
            ForEach(overview.runs) { run in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: SignInSecurity.whenWords(run.finishedAt ?? run.requestedAt))
                        Spacer(minLength: 8)
                        Text(verbatim: run.statusWords)
                            .foregroundStyle(run.status == "failed" ? Color.red : (run.status == "ready" ? Color.green : Color.secondary))
                    }
                    Text(verbatim: run.kindWords)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if !run.sizeWords.isEmpty {
                        Text(verbatim: run.sizeWords)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if let copy = run.copyWords {
                        Text(verbatim: copy)
                            .font(.footnote)
                            .foregroundStyle(run.copiesFailed == 0 && run.copyError == nil ? Color.secondary : Color.orange)
                    }
                    if let error = run.error {
                        Text(verbatim: error)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("History")
        }
        CopiesSection()
    }

    private func load() async {
        let found = await model.backupOverview()
        overview = found.overview
        problem = found.problem
    }

    private func runNow() async {
        running = true
        defer { running = false }
        note = nil
        problem = await model.runBackupNow()
        if problem == nil { note = String(localized: "On its way. Pull down to see it finish.") }
        await load()
    }
}
