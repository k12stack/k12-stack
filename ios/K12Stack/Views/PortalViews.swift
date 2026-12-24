import K12StackCore
import SwiftUI

// A district's public Board pages on the phone (0362, 0363): the policies the Board adopted, how to file a grievance and
// follow your own, and the trustee's portal with its packets and their papers. The same pages as the district's own
// (#/d/<district>/policies, grievance and trustee on the website), from the same server function. Policies and the
// grievance steps need no sign-in. A person with no staff account signs in with a code emailed to them, as on the website.

/// Which district, and which of its Board pages are open.
struct PortalHomeView: View {
    @Environment(AppModel.self) private var model
    @State private var districts: [PublicDistrict] = []
    @State private var chosen = ""
    @State private var pages: [BoardPage] = []
    @State private var email: String?
    @State private var loading = true
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if districts.count > 1 {
                    Section {
                        Picker("District", selection: $chosen) {
                            ForEach(districts) { district in
                                Text(district.name).tag(district.slug)
                            }
                        }
                    }
                }
                Section {
                    if loading {
                        ProgressView()
                    } else if pages.isEmpty && problem == nil {
                        Text("This district has no Board pages open yet. Ask its Board office.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(pages) { page in
                        NavigationLink {
                            GovernanceScreenView(stack: "portal", screen: page.screen, title: page.name, ref: nil, district: chosen)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(page.name)
                                Text(page.blurb).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    if let one = districts.first(where: { $0.slug == chosen }) { Text(one.name) }
                } footer: {
                    if districts.first(where: { $0.slug == chosen })?.sample == true {
                        Text("Sample district. Everything here is made up.")
                    }
                }
                if model.me == nil, let email {
                    Section {
                        LabeledContent("Signed in as", value: email)
                        Button("Sign out", role: .destructive) {
                            Task {
                                await Backend.shared.signOut()
                                self.email = nil
                            }
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Board pages")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: chosen) { _, _ in Task { await loadPages() } }
    }

    private func load() async {
        do {
            districts = PublicDistrict.list(from: try await Backend.shared.publicPage(.public_districts, .object([:])))
            problem = nil
            if chosen.isEmpty, let first = districts.first { chosen = first.slug }
        } catch {
            problem = Assistant.message(error)
        }
        await loadPages()
        email = await Backend.shared.session().flatMap { $0.isAnonymous ? nil : $0.email }
    }

    private func loadPages() async {
        defer { loading = false }
        guard !chosen.isEmpty else { return }
        do {
            pages = BoardPage.list(from: try await Backend.shared.publicPage(.public_portals, .object(["p_district": .string(chosen)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Signing in with a code emailed to any address, for a parent, a trustee or anyone else with no staff account. The
/// app never asks for a password.
struct EmailCodeSection: View {
    let why: String
    let signedIn: () async -> Void

    @Environment(AppModel.self) private var model
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Section {
            Text(schoolWords(why))
            if let me = model.me {
                // Staff and the demo keep the sign-in they have: another one here would end it.
                Text(me.signedIn ? "This opens for the address you are signed in with. To use another, sign out in Settings, then open this page from the sign-in screen."
                                 : "Leave the demo in Settings, then open this page from the sign-in screen to use your own email.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(sent)
                if sent {
                    TextField("Code from the email", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                }
                Button {
                    Task { await press() }
                } label: {
                    if working { ProgressView() } else { Text(sent ? "Sign in" : "Email me a sign-in code") }
                }
                .disabled(working || (sent ? code.isEmpty : email.isEmpty))
                if sent {
                    Button("Use another address") {
                        sent = false
                        code = ""
                    }
                    .disabled(working)
                }
                if let problem {
                    Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                }
            }
        } header: {
            Text("Sign in")
        } footer: {
            if sent { Text("If the code isn't there in a minute, check your spam folder.") }
        }
    }

    private func press() async {
        guard ServerRequests.wholeEmail(email) != nil else {
            problem = String(localized: "Enter a whole email address, like name@example.com.")
            return
        }
        working = true
        defer { working = false }
        do {
            if sent {
                try await Backend.shared.checkEmailCode(email, code: code)
                problem = nil
                await signedIn()
            } else {
                try await Backend.shared.emailCode(email)
                problem = nil
                sent = true
            }
        } catch {
            problem = sent ? String(localized: "That code didn't work or has expired.") : Assistant.message(error)
        }
    }
}
