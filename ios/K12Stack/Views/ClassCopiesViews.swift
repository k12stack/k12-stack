import AuthenticationServices
import K12StackCore
import SwiftUI

// A copy of a Google or Microsoft file for each student, on the phone (0688): choosing the file, going through the list, who can open
// what, and the student's own copy. The website's same screens are in app/class-copies.js. Signing in happens in the system's own sheet,
// at Google or Microsoft, and the phone keeps nothing of it.

/// A piece of work whose copies are looked after, for a sheet.
struct CLCopies: Identifiable {
    let id: String
    let title: String
}

struct CLCopiesView: View {
    let assignment: String
    let title: String
    @Environment(\.dismiss) private var dismiss
    @Environment(\.webAuthenticationSession) private var webSignIn
    @State private var sheet: Classroom.CopySheet?
    @State private var files: [Classroom.DriveFile]?
    @State private var search = ""
    @State private var working = false
    @State private var running = false
    @State private var closed = false
    @State private var stopping = false
    @State private var problem: String?

    var body: some View {
        Form {
            if let problem {
                Section { Label(staffWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            if let sheet {
                if !sheet.allowed {
                    LEClosed(text: staffWords(sheet.reason ?? "Only the class's teachers make copies for it."))
                } else if let made = sheet.copies {
                    list(made, posted: sheet.posted)
                } else {
                    choose(sheet)
                }
            } else if problem == nil {
                Section { ProgressView("Loading") }
            }
        }
        .glassList()
        .navigationTitle("A copy for each student")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        .privacySensitive()
        .task { if sheet == nil { await load() } }
        .onDisappear { closed = true }
    }

    // MARK: Choosing the file

    @ViewBuilder private func choose(_ s: Classroom.CopySheet) -> some View {
        Section {
            Text(title).fontWeight(.semibold)
            Text(staffWords(Classroom.copiesHelp)).font(.footnote).foregroundStyle(.secondary)
            if let no = s.notHere { Text(staffWords(no)) }
        }
        if s.notHere == nil {
            ForEach(s.services) { service in
                Section {
                    if service.open {
                        Button { Task { await start(service) } } label: { if working { ProgressView() } else { Text(staffWords("Choose a file from \(service.name)")) } }
                            .disabled(working)
                        if service.signedIn {
                            Button(staffWords("Disconnect \(service.name)")) { Task { await disconnect(service.id) } }.disabled(working)
                        }
                    } else {
                        Text(staffWords(service.why ?? "Not connected in this demo.")).foregroundStyle(.secondary)
                    }
                } header: {
                    Text(service.name)
                } footer: {
                    if service.open { Text(staffWords(service.sends + " " + service.staysWords)) }
                }
            }
            if let files { own(files) }
        }
    }

    /// Microsoft has no picker that works the same on a phone, so the service lists the teacher's own files by name.
    @ViewBuilder private func own(_ files: [Classroom.DriveFile]) -> some View {
        Section {
            TextField(staffWords("Find a file by name"), text: $search)
                .submitLabel(.search)
                .onSubmit { Task { await find() } }
            if files.isEmpty { Text(staffWords("No Word, Excel or PowerPoint file here by that name.")).foregroundStyle(.secondary) }
            ForEach(files) { f in
                Button { Task { await use(f) } } label: { LERow(title: f.name, detail: staffWords(f.atWords)) }
                    .foregroundStyle(.primary)
                    .disabled(working)
            }
        }
    }

    // MARK: The copies

    @ViewBuilder private func list(_ c: Classroom.CopySet, posted: Bool) -> some View {
        Section {
            LERow(title: c.source, detail: staffWords(c.farWords), more: c.serviceName, tone: c.left == 0 ? "ok" : "")
            if running { ProgressView(staffWords("Working…")) }
            if let why = c.why { Label(staffWords(why), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            if c.paused { Text(staffWords(Classroom.copiesPaused)) }
            if c.signIn {
                Button(staffWords("Sign in to \(c.serviceName)")) { Task { await signIn(c.service) } }.disabled(working)
            } else if !running, c.paused || c.left > 0 {
                Button(staffWords(c.isStuck && !c.paused ? "Try again" : "Go on")) { Task { await change("go") } }.disabled(working)
            }
            if !c.paused, c.made < c.total { Button(staffWords("Pause")) { Task { await change("pause") } }.disabled(working) }
            if c.mine, let folder = c.folder { Link(staffWords("Open the folder"), destination: folder) }
        } footer: {
            if !posted {
                Text(staffWords("Students can open their copies once you post this work."))
            } else if c.left > 0, !c.paused {
                Text(staffWords(Classroom.copiesGoOn))
            }
        }
        Section("Copies") {
            ForEach(c.items) { i in
                VStack(alignment: .leading, spacing: 2) {
                    Text(i.title)
                    ForEach(Array(i.lines.enumerated()), id: \.offset) { _, line in
                        Text(staffWords(line)).font(.footnote).foregroundStyle(i.isBad ? Color.orange : Color.secondary)
                    }
                    if let address = i.address {
                        Link(staffWords("Open the copy"), destination: address).font(.footnote).accessibilityLabel(staffWords("Open copy \(i.number)"))
                    }
                }
            }
        }
        Section {
            if c.mine, !c.signIn { Button(staffWords("Disconnect \(c.serviceName)")) { Task { await disconnect(c.service) } }.disabled(working) }
            Button(staffWords("Stop using these copies"), role: .destructive) { stopping = true }
                .disabled(working)
                .confirmationDialog(staffWords("Stop using these copies"), isPresented: $stopping, titleVisibility: .visible) {
                    Button(staffWords("Stop using these copies"), role: .destructive) { Task { await change("remove") } }
                    Button(staffWords("Keep them"), role: .cancel) {}
                } message: {
                    Text(staffWords(Classroom.copiesStop))
                }
        } footer: {
            Text(staffWords(c.whereWords))
        }
    }

    // MARK: Asking

    private func load() async {
        do {
            sheet = Classroom.CopySheet(json: try await leCall(.class_copies_state, .object(["p_assignment": .string(assignment)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func ask(_ route: String, _ more: [String: String] = [:]) async throws -> JSONValue {
        try await Backend.shared.call(EdgeFunction.classCopies, route: route, Classroom.copiesBody(assignment, more))
    }

    private func start(_ service: Classroom.CopyService) async {
        if service.isMicrosoft, service.signedIn { await find() } else { await signIn(service.id) }
    }

    private func signIn(_ service: String) async {
        working = true
        defer { working = false }
        problem = nil
        do {
            guard let page = Classroom.copiesSignIn(try await ask("start", ["provider": service, "from": "phone"])) else {
                problem = "The sign-in didn't finish. Try again."
                return
            }
            let callback = try await webSignIn.authenticate(
                using: page,
                callback: .customScheme(ServerRequests.callbackScheme),
                preferredBrowserSession: .ephemeral,
                additionalHeaderFields: [:]
            )
            switch Classroom.copiesReturn(callback) {
            case let .said(words):
                problem = words
            case let .handle(handle):
                let reply = try await ask("finish", ["handle": handle])
                await load()
                if reply["choose"]?.bool == true { await look() } else { Task { await run() } }
            }
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // The person closed the sheet. Nothing to say.
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func find() async {
        working = true
        defer { working = false }
        await look()
    }

    private func look() async {
        do {
            files = Classroom.driveFiles(try await ask("files", ["q": search]))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func use(_ file: Classroom.DriveFile) async {
        working = true
        defer { working = false }
        do {
            _ = try await ask("choose", ["provider": "microsoft_files", "file": file.id])
            files = nil
            await load()
            Task { await run() }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func change(_ what: String) async {
        working = true
        defer { working = false }
        do {
            let step = Classroom.copiesStep(assignment, what)
            if let refused = LearningScreens.refusal(try await leCall(step.call, step.args)) {
                problem = refused
                return
            }
            await load()
            if what == "go" { Task { await run() } }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func disconnect(_ service: String) async {
        working = true
        defer { working = false }
        do {
            let step = Classroom.disconnectStep(service)
            _ = try await leCall(step.call, step.args)
            files = nil
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// Goes through the list while this sheet is open. The service goes on by itself afterwards.
    private func run() async {
        guard !running else { return }
        running = true
        defer { running = false }
        var idle = 0
        while !closed, idle < 3, let c = sheet?.copies, !c.paused, !c.signIn, c.left > 0 {
            do {
                let next = Classroom.CopySheet(json: try await ask("go"))
                guard next.allowed else { return }
                sheet = next
                if next.done > 0 {
                    idle = 0
                } else {
                    idle += 1
                    try await Task.sleep(for: .seconds(5))
                }
            } catch {
                problem = Assistant.message(error)
                return
            }
        }
    }
}

/// On the grading desk: the student's copy, and the plain truth about whether it is closed.
struct CLCopySection: View {
    let copy: Classroom.StudentCopy

    var body: some View {
        Section("The student's copy") {
            LERow(title: copy.name, detail: staffWords(copy.said), tone: copy.behind ? "warn" : "")
            if let address = copy.address { Link(staffWords("Open the copy"), destination: address) }
        }
    }
}

/// A student's own copy, or their group's.
struct StudentCopySection: View {
    let copy: Classroom.StudentCopy

    var body: some View {
        Section {
            LERow(title: copy.name, detail: schoolWords(copy.said))
            if let address = copy.address {
                Link(destination: address) { Label("Open your copy", systemImage: "doc.text") }
            }
        } header: {
            Text(copy.shared ? "Your group's copy" : "Your copy")
        }
    }
}
