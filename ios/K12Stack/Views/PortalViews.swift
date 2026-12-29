import K12StackCore
import SwiftUI

// A district's public pages on the phone (0362, 0363, 0787): the Board's meetings with their agendas and approved minutes,
// the policies it adopted, how to file a grievance and follow your own, the trustee's portal with its packets and their
// papers, and public information requests. The same pages as the district's own (#/d/<district>/board, policies,
// grievance, trustee and records on the website), from the same server functions. Only grievances and the trustee's
// portal need a sign-in. A person with no staff account signs in with a code emailed to them, as on the website.

/// Which district, and which of its public pages are open.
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
                        Text("This district has no public pages open yet. Ask the district.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(pages) { page in
                        NavigationLink {
                            if page.key == "records" {
                                PublicRecordsView(district: chosen)
                            } else {
                                GovernanceScreenView(stack: "portal", screen: page.screen, title: page.name, ref: nil, district: chosen)
                            }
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
        .navigationTitle("District pages")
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

/// Asking a district for its records, and seeing where a request stands (0372). Nobody signs in or says why they ask.
struct PublicRecordsView: View {
    let district: String

    @State private var page: PublicRecords.Page?
    @State private var ask = PublicRecords.Ask()
    @State private var filed: PublicRecords.Filed?
    @State private var number = ""
    @State private var code = ""
    @State private var standing: PublicRecords.Standing?
    @State private var problem: String?
    @State private var askProblem: String?
    @State private var lookProblem: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let page, page.open {
                    if let filed { filedSection(filed, sample: page.sample) } else { askSection }
                    followSection
                    if let ways = page.ways {
                        Section("Other ways to ask") { Text(ways) }
                    }
                } else if page != nil {
                    Section { Text("This district doesn't take requests here. Write to the district, or bring your request in.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle("Public information requests")
        .navigationBarTitleDisplayMode(.inline)
        .task { if page == nil { await load() } }
        .refreshable { await load() }
    }

    private var askSection: some View {
        Section {
            TextField("What records are you asking for?", text: $ask.text, axis: .vertical)
                .lineLimit(4...12)
            Picker("How do you want them?", selection: $ask.delivery) {
                Text("No preference").tag(PublicRecords.Delivery.none)
                Text("Electronic copies").tag(PublicRecords.Delivery.electronic)
                Text("Paper copies").tag(PublicRecords.Delivery.paper)
                Text("See them in person").tag(PublicRecords.Delivery.inPerson)
            }
            TextField("Email (optional)", text: $ask.email)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Name (optional)", text: $ask.name)
                .textContentType(.name)
            TextField("Phone (optional)", text: $ask.phone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
            TextField("Mailing address (optional)", text: $ask.address)
                .textContentType(.fullStreetAddress)
            Button {
                Task { await send() }
            } label: {
                if working { ProgressView() } else { Text("Send my request") }
            }
            .disabled(working || ask.text.isEmpty)
            if let askProblem {
                Label(schoolWords(askProblem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        } header: {
            Text("Ask for records")
        } footer: {
            Text("Say what the records are about, and the dates if you know them. We keep your words exactly as you write them. Don't include private details, such as a Social Security number. You don't need an account, and you don't have to say why. Electronic copies need an email.")
        }
    }

    private func filedSection(_ filed: PublicRecords.Filed, sample: Bool) -> some View {
        Section {
            LabeledContent("Your number is") { Text(filed.number).fontWeight(.semibold).textSelection(.enabled) }
            LabeledContent("Your follow code is") { Text(filed.code).fontWeight(.semibold).monospaced().textSelection(.enabled) }
            ShareLink(item: "\(filed.number)  \(filed.code)") {
                Label("Keep a copy", systemImage: "square.and.arrow.up")
            }
        } header: {
            Text("Your request is in")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Write both down. They are the only way to see where your request stands here.")
                if filed.emailed { Text("We sent them to your email too.") }
                if sample { Text("This is a sample district. Nobody will work on this request, and no email is sent.") }
            }
        }
    }

    private var followSection: some View {
        Section {
            TextField("Request number", text: $number)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            TextField("Follow code", text: $code)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Look it up") { Task { await look() } }
                .disabled(working || number.isEmpty || code.isEmpty)
            if let standing {
                VStack(alignment: .leading, spacing: 4) {
                    Text(standing.number).fontWeight(.semibold)
                    Text(schoolWords(standing.says))
                    if let got = standing.received { LabeledContent("Received", value: PlainDay.words(got)) }
                    if let sent = standing.sent {
                        LabeledContent("Records sent to your email", value: PlainDay.words(sent))
                        Text("Look for a message with a private link. It opens on the website.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if let lookProblem {
                Label(schoolWords(lookProblem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        } header: {
            Text("See where your request stands")
        } footer: {
            Text("You got it when you sent the request, and by email if you gave one.")
        }
    }

    private func load() async {
        do {
            page = PublicRecords.Page(json: try await Backend.shared.publicPage(.public_request_page, .object(["p_district": .string(district)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.publicPage(.public_request_submit, ask.args(district: district))
            askProblem = PublicRecords.reason(reply)
            guard let made = PublicRecords.Filed(json: reply) else { return }
            filed = made
            number = made.number
            code = made.code
            ask = PublicRecords.Ask()
        } catch {
            askProblem = Assistant.message(error)
        }
    }

    private func look() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.publicPage(.public_request_status, PublicRecords.lookUp(district: district, number: number, code: code))
            lookProblem = PublicRecords.reason(reply)
            standing = PublicRecords.Standing(json: reply)
        } catch {
            lookProblem = Assistant.message(error)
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
