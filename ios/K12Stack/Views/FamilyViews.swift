import AuthenticationServices
import K12StackCore
import SwiftUI

// Students and families on the phone (0550 to 0553): the same screens as the website's family and student pages, described
// by the server and drawn by GovernanceScreenView. A parent sees only the children the campus has linked to them, one at a
// time; a student sees only their own record. The server checks every screen and every step again. Nothing here is given to Siri,
// Spotlight or a widget, or shown in the app switcher. A student's phone keeps what is due for when there is no signal (0686,
// SchoolStore.swift); nothing about a child is kept on a parent's phone.

// MARK: - Their home

struct FamilyRootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var home: FamilyApp.Home?
    @State private var problem: String?
    @State private var childID: String?
    @State private var tab = ""
    @State private var kept = SchoolStore.shared

    private var kind: FamilyApp.Kind { model.lens?.kind ?? .family }

    var body: some View {
        Group {
            if let home, home.allowed, kind == .student || !home.children.isEmpty {
                tabs(home, child: home.child(childID))
            } else {
                NavigationStack {
                    List {
                        GlassRows {
                            if let problem {
                                Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                            } else if let home {
                                Section { Text(home.reason.map(schoolWords) ?? closed).foregroundStyle(.secondary) }
                            } else {
                                Section { ProgressView("Loading") }
                            }
                            FamilyYouSection(home: home)
                        }
                    }
                    .glassList()
                    .navigationTitle("K12 Stack")
                    .refreshable { await load() }
                }
            }
        }
        .privacySensitive()
        // Another person's children, or another child's screens, never stay under a new sign-in.
        .task(id: model.lens) {
            home = nil
            childID = nil
            tab = ""
            await load()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await load() } }
        }
        .onChange(of: tab) { _, _ in Task { await load() } }
        .alert("Your work went in", isPresented: Binding(get: { kept.said != nil }, set: { if !$0 { kept.said = nil } })) {
            Button("OK") { kept.said = nil }
        } message: {
            Text(kept.said ?? "")
        }
    }

    private var closed: String {
        kind == .family ? String(localized: "No child is linked to you yet. Ask your campus office.") : String(localized: "Your school hasn't opened student sign-ins yet.")
    }

    private func tabs(_ home: FamilyApp.Home, child: FamilyApp.Child?) -> some View {
        let split = FamilyApp.bar(child?.screens ?? home.screens, first: kind == .family ? FamilyApp.familyBar : FamilyApp.studentBar)
        return TabView(selection: $tab) {
            ForEach(split.bar) { item in
                NavigationStack {
                    GovernanceScreenView(stack: kind.stack, screen: item.screen, title: item.screen, ref: nil, student: child?.id)
                        .toolbar { picker(home, child) }
                }
                .id("\(child?.id ?? "")/\(item.screen)")
                .tabItem { Label(LocalizedStringKey(item.screen), systemImage: item.symbol) }
                .badge(item.screen == "Messages" ? child?.unread ?? 0 : 0)
                .tag(item.screen)
            }
            NavigationStack {
                List {
                    GlassRows {
                        if let child {
                            Section {
                                Text(child.name).font(.headline)
                                Text(schoolWords(child.placeWords)).foregroundStyle(.secondary)
                            }
                        }
                        if let work = kept.outgoing?.work, !work.isEmpty {
                            Section("On this phone") {
                                ForEach(work) { w in
                                    NavigationLink { StudentWorkView(id: w.assignment) } label: { LERow(title: w.title, detail: w.refused ?? String(localized: "Kept on this phone. Not turned in yet."), tone: "warn") }
                                }
                            }
                        }
                        if !split.more.isEmpty {
                            Section { ForEach(split.more) { item in link(item, student: child?.id) } }
                        }
                        if child != nil, !home.screens.isEmpty {
                            Section("For every family") { ForEach(home.screens) { item in link(item, student: nil) } }
                        }
                        FamilyYouSection(home: home)
                    }
                }
                .glassList()
                .navigationTitle("More")
                .toolbar { picker(home, child) }
            }
            .id(child?.id ?? "more")
            .tabItem { Label("More", systemImage: "ellipsis") }
            .badge(kept.outgoing?.work.count ?? 0)
            .tag("More")
        }
        // Every screen is drawn again in the other language
        .id(model.language)
        .onAppear { if tab.isEmpty { tab = split.bar.first?.screen ?? "More" } }
    }

    private func link(_ item: FamilyApp.Tab, student: String?) -> some View {
        NavigationLink {
            GovernanceScreenView(stack: kind.stack, screen: item.screen, title: item.screen, ref: nil, student: student)
        } label: {
            Label(LocalizedStringKey(item.screen), systemImage: item.symbol)
        }
    }

    /// Which child is showing, at the top of every screen, so a parent of two always knows whose record it is.
    @ToolbarContentBuilder private func picker(_ home: FamilyApp.Home, _ child: FamilyApp.Child?) -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            if let child, home.children.count > 1 {
                Menu {
                    Picker("Child", selection: Binding(get: { child.id }, set: { childID = $0 })) {
                        ForEach(home.children) { c in
                            Text(verbatim: c.unread > 0 ? "\(c.first), \(schoolWords("\(c.unread) new"))" : c.first).tag(c.id)
                        }
                    }
                } label: {
                    Label(child.first, systemImage: "person.crop.circle").labelStyle(.titleAndIcon)
                }
                .accessibilityLabel("Showing \(child.first). Choose another child")
            }
        }
    }

    private func load() async {
        let asked = model.lens
        do {
            let json = try await Backend.shared.call(kind.reader, .object([:]))
            let reply = FamilyApp.Home(json: json)
            guard asked == model.lens else { return }   // someone else is signed in by now
            home = reply
            problem = nil
            // A parent who picked Spanish on the website finds it here too, until they pick on this phone (0683)
            if reply.language == .spanish, !LocalSettings.languageChosen, model.language != .spanish { model.setLanguage(.spanish) }
            LocalSettings.schoolSeenAt = Date()
            if kind == .student, reply.allowed { await kept.takeSchool(whoami: model.schoolWho, home: json) }
        } catch where Outbox.isOffline(error) && kind == .student && home == nil {
            guard asked == model.lens else { return }
            if let school = kept.openKept() { home = FamilyApp.Home(json: school.home) } else { problem = Assistant.message(error) }
        } catch {
            guard asked == model.lens else { return }
            problem = Assistant.message(error)
        }
    }
}

/// Who is signed in, the language, notices, and the way out. In the demo, Change user, as staff have it in Settings.
private struct FamilyYouSection: View {
    let home: FamilyApp.Home?
    @Environment(AppModel.self) private var model
    @State private var language = AppLanguage.english
    @State private var notices = false
    @State private var startingOver = false
    @State private var leaving = false

    var body: some View {
        Section("You") {
            if let name = home?.name ?? model.lens?.name, !name.isEmpty { LabeledContent("Name", value: name) }
            if let place = home?.district ?? model.lens?.district, !place.isEmpty { LabeledContent("District", value: place) }
            Picker("Language", selection: $language) {
                ForEach(AppLanguage.allCases) { choice in Text(verbatim: choice.name).tag(choice) }
            }
            .onChange(of: language) { _, chosen in model.setLanguage(chosen) }
            if notices {
                Label("Notices are on", systemImage: "bell")
            } else {
                Button {
                    Task { notices = await ApprovalNotifier.allowSchoolNotices() }
                } label: {
                    Label("Tell me when there's something new", systemImage: "bell.badge")
                }
            }
            if model.inDemo {
                NavigationLink {
                    ChangeUserView()
                } label: {
                    Label("Change user", systemImage: "person.2")
                }
                if model.lens?.privateCopy == true {
                    Button {
                        startingOver = true
                    } label: {
                        Label("Start over", systemImage: "arrow.counterclockwise")
                    }
                    .confirmationDialog("Start over with a fresh copy of the demo district?", isPresented: $startingOver, titleVisibility: .visible) {
                        Button("Start over", role: .destructive) { Task { await model.startOver() } }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Everything you changed will be deleted.")
                    }
                }
            }
            Button(model.inDemo ? "Leave the demo" : "Sign out", role: .destructive) {
                if SchoolStore.shared.outgoing?.isEmpty ?? true { Task { await model.signOut() } } else { leaving = true }
            }
            .confirmationDialog("Work here is not turned in", isPresented: $leaving, titleVisibility: .visible) {
                Button("Sign out and delete it", role: .destructive) { Task { await model.signOut() } }
                Button("Stay signed in", role: .cancel) {}
            } message: {
                Text(schoolWords(SchoolStore.shared.outgoing?.leavingWords ?? ""))
            }
        }
        .onAppear { language = model.language }
        .task { notices = await ApprovalNotifier.schoolNoticesAllowed() }
        Section {
            EmptyView()
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("A notice says only that there is something new. It never names a child, a grade or an amount.")
                if model.inDemo { Text("The demo district is made up. Nothing in it is a real person or a real record.") }
            }
        }
    }
}

// MARK: - Signing in

/// A parent signs in with a code sent to the email the campus has for them, or the account it belongs to; a student with
/// their school account. The app never asks for a password.
struct FamilySignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webSignIn
    @State private var kind = FamilyApp.Kind.family
    @State private var districts: [PublicDistrict] = []
    @State private var chosen = ""
    @State private var loading = true
    @State private var working = false
    @State private var problem: String?

    /// What the chosen district lists for its students; nil when it lists nothing. Parents aren't held to it.
    @State private var ways: [FamilyApp.SignInWay]?

    private var listed: [FamilyApp.SignInWay]? { kind == .student ? ways : nil }
    private var buttons: [FamilyApp.SignInWay] { FamilyApp.signInButtons(listed, serverHas: model.providers) }

    private func label(_ way: FamilyApp.SignInWay) -> LocalizedStringKey {
        switch way.id {
        case "google": "Sign in with Google"
        case "azure": "Sign in with Microsoft"
        default: "Sign in with \(way.label)"
        }
    }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Picker("Who are you?", selection: $kind) {
                        Text("Parent or guardian").tag(FamilyApp.Kind.family)
                        Text("Student").tag(FamilyApp.Kind.student)
                    }
                    .pickerStyle(.segmented)
                    if districts.count > 1 {
                        Picker("District", selection: $chosen) {
                            ForEach(districts) { district in Text(district.name).tag(district.slug) }
                        }
                    } else if let one = districts.first {
                        LabeledContent("District", value: one.name)
                    } else if loading {
                        ProgressView()
                    }
                } footer: {
                    Text(kind == .family ? "Use the email your child's campus has for you. If it doesn't work, the campus office can check it."
                         : "Use your school account. Your district sets the youngest age for a student's own sign-in.")
                }
                if let problem {
                    Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if !chosen.isEmpty {
                    if !buttons.isEmpty {
                        Section {
                            ForEach(buttons) { way in
                                Button(label(way)) { Task { await signIn(way.provider) } }.disabled(working)
                            }
                            if working { ProgressView() }
                        }
                    }
                    if FamilyApp.signInByEmail(listed) {
                        EmailCodeSection(why: kind == .family ? String(localized: "We'll email you a code. There is no password.")
                                         : String(localized: "Or we'll send a code to your school email. There is no password.")) {
                            problem = await model.joinDistrict(chosen, as: kind)
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Students and families")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .task(id: chosen) { await loadWays() }
    }

    /// If the district's answer doesn't come, the usual ways are offered and the server still decides.
    private func loadWays() async {
        ways = nil
        guard !chosen.isEmpty else { return }
        let reply = try? await Backend.shared.publicPage(.public_student_sign_in, .object(["p_district": .string(chosen)]))
        guard !Task.isCancelled, let reply else { return }
        ways = FamilyApp.signInWays(reply)
    }

    private func load() async {
        defer { loading = false }
        do {
            districts = PublicDistrict.list(from: try await Backend.shared.publicPage(.public_districts, .object([:])))
            if chosen.isEmpty, let first = districts.first { chosen = first.slug }
            problem = districts.isEmpty ? String(localized: "No district is open here yet.") : nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func signIn(_ provider: String) async {
        working = true
        defer { working = false }
        guard let start = await model.beginSignIn(provider: provider) else { return }
        do {
            let callback = try await webSignIn.authenticate(
                using: start.url,
                callback: .customScheme(ServerRequests.callbackScheme),
                preferredBrowserSession: .ephemeral,
                additionalHeaderFields: [:]
            )
            problem = await model.finishFamilySignIn(callback: callback, verifier: start.verifier, district: chosen, as: kind)
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // The person closed the sheet. Nothing to say.
        } catch {
            problem = String(localized: "Sign-in did not finish. Try again.")
        }
    }
}
