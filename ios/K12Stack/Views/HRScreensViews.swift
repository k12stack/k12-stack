import K12StackCore
import SwiftUI

// The Human Resources screens on the phone (0290), rebuilt for the phone from the website's HR menu. Each reads one
// server function that returns only what the person sees on the website, and every change goes through the function
// the website calls for that screen, which checks again who may. Entering or approving a pay rate and saving a work
// calendar change what people are paid, so they stay on the website. Nothing here is given to Siri, Spotlight, a
// widget or a notification: it is about people.

// MARK: - Shared pieces

extension SafetyAction {
    /// An HR form, asked on the phone with the same form as Safety's.
    init(_ form: HRScreens.Form) {
        self.init(title: form.title, intro: form.intro, fields: form.fields, submit: form.submit, confirm: form.confirm,
                  steps: form.steps, done: form.done)
    }
}

private func hrTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

/// A row's title over one or two quieter lines.
private struct HRRow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(tone.isEmpty ? Color.secondary : hrTone(tone))
            }
            if !more.isEmpty {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HRIntro: View {
    let text: String

    var body: some View {
        Section { Text(text).font(.footnote).foregroundStyle(.secondary) }
    }
}

private struct HRTabs: View {
    let tabs: [String]
    @Binding var tab: String

    var body: some View {
        if tabs.count <= 4 {
            Picker("Show", selection: $tab) {
                ForEach(tabs, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
        } else {
            Picker("Show", selection: $tab) {
                ForEach(tabs, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.menu)
        }
    }
}

/// The buttons for a list of forms, each opening its own form.
private struct HRFormButtons: View {
    let forms: [HRScreens.Form]
    let ask: (SafetyAction) -> Void

    var body: some View {
        ForEach(Array(forms.enumerated()), id: \.offset) { _, form in
            Button(form.title) { ask(SafetyAction(form)) }
        }
    }
}

/// How a pay rate, an absence or a week adds up, read from the website's own explainer.
struct HRExplain: Identifiable {
    let id = UUID()
    let title: String
    let call: ServerCall
    let args: JSONValue
    var footer: String = ""
}

private struct HRExplainView: View {
    let explain: HRExplain
    @Environment(\.dismiss) private var dismiss
    @State private var lines: [String] = []
    @State private var loaded = false
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else if !loaded {
                    Section { ProgressView("Loading") }
                } else {
                    Section {
                        ForEach(Array(lines.enumerated()), id: \.offset) { n, line in
                            Text("\(n + 1). \(line)")
                        }
                    } footer: {
                        if !explain.footer.isEmpty { Text(explain.footer) }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(explain.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task {
            do {
                lines = HRScreens.explained(try await Backend.shared.call(explain.call, explain.args))
                problem = nil
            } catch {
                problem = Assistant.message(error)
            }
            loaded = true
        }
    }
}

extension View {
    func hrExplainSheet(_ explain: Binding<HRExplain?>) -> some View {
        sheet(item: explain) { e in
            NavigationStack { HRExplainView(explain: e) }
        }
    }
}

@MainActor private func hrRead(_ call: ServerCall) async throws -> JSONValue {
    try await Backend.shared.call(call, .object([:]))
}

private func hrToday() -> String { SafetyScreens.day(Date()) }

// MARK: - Overview

struct HROverviewView: View {
    var body: some View {
        SafetyPage("Human Resources", closed: "The Human Resources overview is for Human Resources staff and the cabinet. Your own pay, leave and time are under My HR.",
                   load: { () async throws -> HRScreens.Overview? in
            let o = HRScreens.Overview(json: try await hrRead(.hr_app_overview))
            return o.allowed ? o : nil
        }) { o, _ in
            HRIntro(text: o.purpose)
            Section {
                Text(o.nextWords)
                NavigationLink { HRLeaveView() } label: { Label("Leave waiting for a decision", systemImage: "calendar.badge.clock") }
            } header: {
                Text("Who's on first")
            }
            Section("The numbers") {
                LabeledContent("Employees", value: "\(o.employees)")
                LabeledContent("Vacant positions", value: "\(o.vacant) of \(o.positions)")
                NavigationLink { HRCredentialsView() } label: {
                    LabeledContent("Credentials expiring", value: "\(o.expiring)")
                }
                if o.critical > 0 {
                    Text("\(o.critical) within 30 days.").font(.footnote).foregroundStyle(Color.orange)
                }
                LabeledContent("Expired", value: "\(o.expired)").foregroundStyle(o.expired > 0 ? Color.red : Color.primary)
                NavigationLink { HRPositionsView() } label: {
                    LabeledContent("Missing a required certificate", value: "\(o.missingCredential)")
                }
                if o.notAllowed > 0 {
                    Text("\(o.notAllowed) not allowed (TEC 21.0032).").font(.footnote).foregroundStyle(Color.red)
                }
                NavigationLink { HRPeopleView() } label: {
                    LabeledContent("No contract recorded", value: "\(o.noContract)")
                }
                NavigationLink { HRPayRatesView() } label: {
                    LabeledContent("Pay rates waiting", value: "\(o.payRatesWaiting)")
                }
                NavigationLink { HROnboardingView() } label: {
                    LabeledContent("Onboarding items open", value: "\(o.onboardingOpen)")
                }
            }
            Section {
                if o.attention.isEmpty { Text("Nothing expiring in the next 90 days.").foregroundStyle(.secondary) }
                ForEach(o.attention) { a in
                    HRRow(title: a.name, detail: "\(a.credential): \(a.status), \(HRScreens.day(a.expires))", tone: HRScreens.credentialTone(a.status))
                }
            } header: {
                Text("Credentials needing attention")
            }
            if !o.calendars.isEmpty {
                Section("Work calendars") {
                    ForEach(o.calendars) { c in
                        HRRow(title: "\(c.code) \(c.name)", detail: "\(c.schoolYear). \(c.contractDays) days, \(c.checks) checks.",
                              more: c.nextPay.map { "Next payday \(HRScreens.day($0))" } ?? "")
                    }
                }
            }
        }
    }
}

// MARK: - People

struct HRPeopleView: View {
    var body: some View {
        SafetyPage("People", closed: "People is for Human Resources staff and the cabinet. Your own record is under My HR.",
                   load: { () async throws -> HRScreens.PeopleScreen? in
            let p = HRScreens.PeopleScreen(json: try await hrRead(.hr_app_people))
            return p.allowed ? p : nil
        }) { p, _ in
            HRIntro(text: "Employees, the position each holds, and what needs attention. Open a name for their record.")
            Section {
                if p.people.isEmpty { Text("No employees yet. Hire into a position from Positions.").foregroundStyle(.secondary) }
                ForEach(p.people) { e in
                    NavigationLink {
                        HREmployeeView(person: e.person)
                    } label: {
                        HRRow(title: e.name + (e.employeeID.map { " · \($0)" } ?? ""), detail: e.positionWords,
                              more: e.nextWords, tone: e.isGone ? "" : (e.nextWords == "Nothing needs attention." ? "" : "warn"))
                    }
                }
            }
        }
    }
}

private struct HREmployeeView: View {
    let person: String
    @State private var explain: HRExplain?

    var body: some View {
        SafetyPage("Employee", closed: "This record isn't yours to see.", load: { () async throws -> HRScreens.PeopleScreen? in
            var p = HRScreens.PeopleScreen(json: try await hrRead(.hr_app_people))
            p.people = p.people.filter { $0.person == person }
            return p.allowed && !p.people.isEmpty ? p : nil
        }) { p, ask in
            if let e = p.people.first {
                Section {
                    Text(e.name).font(.headline)
                    Text(e.positionWords)
                    if let s = e.supervisor { LabeledContent("Supervisor", value: s) }
                    if let h = e.hireDate { LabeledContent("Hired", value: HRScreens.day(h)) }
                    LabeledContent("Employment", value: [e.employmentType, e.payType, e.flsa].compactMap { $0 }.joined(separator: ", "))
                    LabeledContent("Status", value: e.status)
                } footer: {
                    Text(e.nextWords)
                }
                Section {
                    if e.contracts.isEmpty {
                        Text("No contract recorded. Until one is, the system assumes a Chapter 21 contract when the position requires an SBEC certificate.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(e.contracts, id: \.self) { k in
                        HRRow(title: k.type, detail: k.spanWords, more: k.boardWords)
                    }
                    if p.canEdit && !e.isGone {
                        Button("Record a contract") { ask(SafetyAction(HRScreens.contractForm(e, types: p.contractTypes))) }
                    }
                } header: {
                    Text("Contract")
                }
                Section("Credentials") {
                    if e.credentials.isEmpty { Text("None on file.").foregroundStyle(.secondary) }
                    ForEach(e.credentials, id: \.self) { c in
                        HRRow(title: c.credential, detail: "\(c.status)\(c.expires.map { ", \(HRScreens.day($0))" } ?? "")",
                              more: c.verified ? "Verified" : "Not verified yet", tone: HRScreens.credentialTone(c.status))
                    }
                }
                Section("Clearance") {
                    if e.clearances.isEmpty { Text("None on file.").foregroundStyle(.secondary) }
                    ForEach(e.clearances, id: \.self) { c in
                        HRRow(title: c.result, detail: [c.kind, HRScreens.day(c.checkedOn)].compactMap { $0 }.joined(separator: ", "),
                              tone: c.result == "Cleared" ? "ok" : "warn")
                    }
                    ForEach(e.registry, id: \.self) { r in
                        HRRow(title: "Do Not Hire Registry: \(r.result)", detail: HRScreens.day(r.checkedOn), tone: r.result == "Not listed" ? "ok" : "bad")
                    }
                }
                Section {
                    if e.pay.isEmpty { Text("No pay rate on file, or you can't see pay.").foregroundStyle(.secondary) }
                    ForEach(e.pay) { x in
                        Button {
                            explain = HRExplain(title: "How this pay was figured", call: .pay_explainer, args: HRScreens.payExplainerArgs(x.id),
                                                footer: "HR sets the rate and the calendar. Payroll in the Business Office pays it and takes out deductions.")
                        } label: {
                            HRRow(title: "\(x.status), from \(HRScreens.day(x.effective))", detail: x.words, more: "Tap to see how it was figured.")
                        }
                    }
                } header: {
                    Text("Pay")
                } footer: {
                    Text(HRScreens.payOnWebsite)
                }
            }
        }
        .hrExplainSheet($explain)
    }
}

// MARK: - Positions

/// The positions, and who is leaving. People leaving is Human Resources' own; the cabinet reads the positions without it.
private struct HRPositionsModel: Sendable {
    var positions: HRScreens.PositionsScreen
    var leaving: HRScreens.LeavingScreen?

    @MainActor static func read() async throws -> HRPositionsModel? {
        let s = HRScreens.PositionsScreen(json: try await hrRead(.hr_app_positions))
        guard s.allowed else { return nil }
        let people = (try? await hrRead(.people_leaving)).map { HRScreens.LeavingScreen(json: $0) }
        return HRPositionsModel(positions: s, leaving: people?.allowed == true ? people : nil)
    }
}

struct HRPositionsView: View {
    var body: some View {
        SafetyPage("Positions", closed: "Positions is for Human Resources staff and the cabinet.", load: { () async throws -> HRPositionsModel? in
            try await HRPositionsModel.read()
        }) { m, ask in
            let s = m.positions
            HRIntro(text: "Budgeted positions by campus, filled or vacant, with the account that pays each and the certificate it requires (TEC 21.003).")
            Section {
                LabeledContent("Positions", value: "\(s.count)")
                LabeledContent("Filled", value: "\(s.filled)")
                LabeledContent("Vacant", value: "\(s.vacant)")
                LabeledContent("Missing a required certificate", value: "\(s.missingCredential)")
                    .foregroundStyle(s.missingCredential > 0 ? Color.red : Color.primary)
                if s.canEdit {
                    Button("Hire into a position") { ask(SafetyAction(HRScreens.hireForm(s))) }
                    Button("Add a position") { ask(SafetyAction(HRScreens.addPositionForm(s))) }
                }
            }
            if let people = m.leaving { HRLeavingSections(s: people, ask: ask) }
            Section {
                ForEach(s.positions) { p in
                    NavigationLink {
                        HRPositionView(id: p.id)
                    } label: {
                        HRRow(title: "\(p.code) \(p.title)", detail: p.stateWords, more: [p.campus, p.heldWords, m.leaving?.lastDay(of: p.holder).map { "leaving \(HRScreens.day($0))" }].compactMap { $0 }.joined(separator: " · "),
                              tone: p.tone)
                    }
                }
            }
        }
    }
}

private struct HRPositionView: View {
    let id: String

    var body: some View {
        SafetyPage("Position", closed: "This position isn't yours to see.", load: { () async throws -> HRPositionsModel? in
            guard let m = try await HRPositionsModel.read() else { return nil }
            let found = m.positions.positions.contains(where: { $0.id == id })
            return found ? m : nil
        }) { m, ask in
            let s = m.positions
            if let p = s.positions.first(where: { $0.id == id }) {
                Section {
                    Text("\(p.code) \(p.title)").font(.headline)
                    LabeledContent("Held by", value: p.heldWords)
                    if let c = p.campus { LabeledContent("Campus", value: c) }
                    if let c = p.calendarCode { LabeledContent("Calendar", value: c) }
                    if let a = p.account { LabeledContent("Account", value: a) }
                    if let g = p.payGrade { LabeledContent("Pay grade", value: g) }
                }
                Section {
                    LabeledContent("Requires", value: p.credential ?? "Nothing")
                    if let subject = p.subjectArea {
                        LabeledContent("Subject", value: subject + (p.gradeBand.map { ", \($0)" } ?? ""))
                    }
                    if p.missingCredential {
                        Text(p.stateWords).foregroundStyle(hrTone(p.tone))
                        if let reason = p.certReason { Text(reason).font(.footnote) }
                    }
                    if s.canEdit {
                        if p.credential != nil {
                            Button("Set the subject and grades") { ask(SafetyAction(HRScreens.subjectForm(p, s))) }
                        }
                        if p.missingCredential {
                            Button("Record a permit or waiver") { ask(SafetyAction(HRScreens.exceptionForm(p, s))) }
                        }
                    }
                } header: {
                    Text("Certificate (TEC 21.003)")
                }
                if let people = m.leaving, people.canAct, let person = p.holder {
                    HRLeavingActions(p: p, person: person, s: people, ask: ask)
                }
            }
        }
    }
}

/// What Human Resources can do about the person who holds a position: their last day, a pause, or the end right now.
private struct HRLeavingActions: View {
    let p: HRScreens.Position
    let person: String
    let s: HRScreens.LeavingScreen
    let ask: (SafetyAction) -> Void

    private var name: String { p.holderName ?? "this employee" }

    var body: some View {
        Section {
            if let last = s.lastDay(of: person) { LabeledContent("Last day", value: HRScreens.day(last)) }
            if let form = HRScreens.leavingForm(p, s) {
                Button("Record their last day") { ask(SafetyAction(form)) }
            }
            Button("Pause access") { ask(SafetyAction(HRScreens.pauseAccessForm(person: person, name: name))) }
            Button("End access now", role: .destructive) { ask(SafetyAction(HRScreens.endAccessNowForm(person: person, name: name, s))) }
        } header: {
            Text("Leaving")
        } footer: {
            Text("Until their last day nothing changes. After it, their access ends by itself, the position opens and payroll has the day.")
        }
    }
}

/// People leaving, people whose access is paused, and people who left.
private struct HRLeavingSections: View {
    let s: HRScreens.LeavingScreen
    let ask: (SafetyAction) -> Void

    var body: some View {
        if !s.leaving.isEmpty {
            Section("People leaving") {
                ForEach(s.leaving) { p in
                    VStack(alignment: .leading, spacing: 4) {
                        HRRow(title: p.name, detail: p.whenWords, more: p.moreWords, tone: "warn")
                        Text("Access ends \(p.accessEnds)").font(.footnote).foregroundStyle(.secondary)
                        ForEach(p.flags, id: \.self) { Text($0).font(.footnote).foregroundStyle(Color.orange) }
                        if s.canAct {
                            HStack {
                                Button("Change last day") { ask(SafetyAction(HRScreens.changeLastDayForm(p))) }
                                Spacer()
                                Button("They are staying") { ask(SafetyAction(HRScreens.stayingForm(p))) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        if !s.paused.isEmpty {
            Section("Access paused") {
                ForEach(s.paused) { p in
                    VStack(alignment: .leading, spacing: 4) {
                        HRRow(title: p.name, detail: p.title, more: p.moreWords, tone: "warn")
                        if s.canAct {
                            Button("Turn access back on") { ask(SafetyAction(HRScreens.resumeAccessForm(p))) }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        if !s.left.isEmpty {
            Section("People who left") {
                ForEach(s.left) { p in
                    HRRow(title: p.name, detail: p.lastDay.map { "Last day \(HRScreens.day($0))" } ?? p.title, more: p.moreWords,
                          tone: p.wasStillOn || p.endedNow ? "warn" : "")
                    if let list = p.checklist {
                        DisclosureGroup(list.doneWords) {
                            ForEach(list.lines) { line in
                                Button {
                                    ask(SafetyAction(HRScreens.tickForm(line, list, name: p.name)))
                                } label: {
                                    HRRow(title: line.item, detail: line.done ? "Done" : "Not done", more: line.more, tone: line.done ? "ok" : "")
                                }
                                .buttonStyle(.plain)
                                .disabled(!s.canAct)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Hiring

struct HRHiringView: View {
    @State private var tab = "Postings"

    var body: some View {
        SafetyPage("Hiring", closed: "Hiring is for Human Resources staff and the cabinet. Applicants sent to you are under My hiring.",
                   load: { () async throws -> HRScreens.HiringScreen? in
            let s = HRScreens.HiringScreen(json: try await hrRead(.hr_app_hiring))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "Job descriptions, postings that fill budgeted vacancies, and every applicant. HR screens, the hiring manager reviews, references and interviews come before any offer. Open an applicant to screen them, schedule interviews and check references. Postings, offers and hires are worked on the website.")
            Section {
                LabeledContent("Open postings", value: "\(s.openPostings)")
                if s.pendingPostings > 0 { Text("\(s.pendingPostings) waiting for approval.").font(.footnote).foregroundStyle(Color.orange) }
                LabeledContent("New applications", value: "\(s.newApplications)")
                LabeledContent("With hiring managers", value: "\(s.managerReview)")
                LabeledContent("Interviews this week", value: "\(s.interviewsThisWeek)")
                LabeledContent("Offers out", value: "\(s.offers)")
                LabeledContent("Hired", value: "\(s.hired)")
                if let affidavits = s.affidavitsToReview { LabeledContent("Affidavits to review (TEC 22A.055)", value: "\(affidavits)") }
            }
            Section { HRTabs(tabs: ["Postings", "Applicants", "Job descriptions"], tab: $tab) }
            switch tab {
            case "Applicants":
                Section {
                    if s.applicants.isEmpty { Text("No applications yet.").foregroundStyle(.secondary) }
                    ForEach(s.applicants) { a in
                        HRApplicantLink(id: a.id, name: a.name) {
                            HRRow(title: "\(a.name) · \(a.appNo)", detail: "\(a.status): \(a.job ?? "")",
                                  more: [a.flagWords, a.nextWords].filter { !$0.isEmpty }.joined(separator: ". "), tone: HRScreens.statusTone(a.status))
                        }
                    }
                }
            case "Job descriptions":
                Section {
                    if s.jobDescriptions.isEmpty { Text("No job descriptions yet.").foregroundStyle(.secondary) }
                    ForEach(s.jobDescriptions) { d in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: "\(d.code) \(d.title)", detail: "Version \(d.version). \(d.status).", more: d.moreWords,
                                  tone: HRScreens.statusTone(d.status))
                            if s.canApprove && d.status == "Draft" {
                                Button("Approve") { ask(SafetyAction(HRScreens.approveDescriptionForm(d))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            default:
                Section {
                    if s.postings.isEmpty { Text("No postings yet. Start one on the website.").foregroundStyle(.secondary) }
                    ForEach(s.postings) { p in
                        HRRow(title: "\(p.title) · \(p.jobNo)", detail: "\(p.status). \(HRScreens.count(p.applicants, "applicant", "applicants")).",
                              more: p.moreWords, tone: HRScreens.statusTone(p.status))
                    }
                }
            }
        }
    }
}

// MARK: - Credentials

struct HRCredentialsView: View {
    @State private var tab = "Needs attention"

    var body: some View {
        SafetyPage("Credentials", closed: "Credentials is for Human Resources staff and the cabinet. Your own are under My HR.",
                   load: { () async throws -> HRScreens.CredentialsScreen? in
            let s = HRScreens.CredentialsScreen(json: try await hrRead(.hr_app_credentials))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "Certificates, licenses and trainings. Expiring within 90 days, Critical within 30. The hourly sweep gives the employee and their supervisor a task at each stage.")
            if s.canEdit {
                Section {
                    Button("Add a credential") { ask(SafetyAction(HRScreens.addCredentialForm(s))) }
                    Button("Add a credential type") { ask(SafetyAction(HRScreens.addCredentialTypeForm(s))) }
                }
            }
            Section { HRTabs(tabs: ["Needs attention", "Not verified", "All", "Catalog"], tab: $tab) }
            if tab == "Catalog" {
                Section {
                    ForEach(s.types) { t in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: t.name, detail: t.detailWords, more: t.moreWords)
                            if s.canEdit && t.kind == "Certificate" {
                                Button(t.sbec ? "Mark it not SBEC" : "It is an SBEC certificate") { ask(SafetyAction(HRScreens.sbecForm(t))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                } footer: {
                    Text("An SBEC certificate is one issued under TEC chapter 21, subchapter B. It decides whether a misconduct report goes to SBEC or to TEA (TEC 22A.051, 22A.052).")
                }
            } else {
                Section {
                    let shown = s.shown(tab)
                    if shown.isEmpty { Text(tab == "Needs attention" ? "Nothing expiring in the next 90 days." : "Nothing here.").foregroundStyle(.secondary) }
                    ForEach(shown) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: "\(c.name): \(c.credential)", detail: "\(c.status). \(c.expiresWords).",
                                  more: c.verified ? "Verified" : "Not verified yet", tone: HRScreens.credentialTone(c.status))
                            if s.canEdit && !c.verified {
                                Button("Verify") { ask(SafetyAction(HRScreens.verifyForm(c))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Clearances

struct HRClearancesView: View {
    var body: some View {
        SafetyPage("Clearances", closed: "Clearances is for Human Resources staff and the cabinet.", load: { () async throws -> HRScreens.ClearancesScreen? in
            let s = HRScreens.ClearancesScreen(json: try await hrRead(.hr_app_clearances))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "The date and result of each fingerprint check. The criminal history record itself stays in DPS's system (TEC 22.083); only Cleared or Needs review is kept here.")
            if s.canEdit {
                Section {
                    Button("Record a clearance") { ask(SafetyAction(HRScreens.clearanceForm(s))) }
                    Button("Record a registry check") { ask(SafetyAction(HRScreens.registryForm(s))) }
                }
            }
            Section("Fingerprint checks") {
                if s.checks.isEmpty { Text("No clearances recorded.").foregroundStyle(.secondary) }
                ForEach(s.checks) { c in
                    HRRow(title: c.name, detail: "\(c.result), \(HRScreens.day(c.checkedOn))", more: c.kind ?? "", tone: c.good ? "ok" : "warn")
                }
            }
            Section {
                if s.registry.isEmpty { Text("No registry checks recorded.").foregroundStyle(.secondary) }
                ForEach(s.registry) { c in
                    HRRow(title: c.name, detail: "\(c.result), \(HRScreens.day(c.checkedOn))", more: c.enteredBy.map { "Recorded by \($0)" } ?? "",
                          tone: c.good ? "ok" : "bad")
                }
            } header: {
                Text("Do Not Hire Registry checks")
            } footer: {
                Text("A person on the Texas Education Agency's registry can't be hired, and a listed employee must be discharged (TEC 22A.151). Only HR sees these.")
            }
        }
    }
}

// MARK: - Work calendars

struct HRCalendarsView: View {
    var body: some View {
        SafetyPage("Work calendars", closed: "Work calendars are for Human Resources staff and the cabinet. Your own paydays are under My HR.",
                   load: { () async throws -> HRScreens.CalendarsScreen? in
            let s = HRScreens.CalendarsScreen(json: try await hrRead(.hr_app_calendars))
            return s.allowed ? s : nil
        }) { s, _ in
            HRIntro(text: "Which days each group works (contract days) and which days they are paid. Payroll loads the pay dates from here.")
            Section {
                if s.calendars.isEmpty { Text("No calendars yet.").foregroundStyle(.secondary) }
                ForEach(s.calendars) { c in
                    NavigationLink {
                        HRCalendarView(calendar: c)
                    } label: {
                        HRRow(title: "\(c.code) \(c.name)", detail: "\(c.schoolYear). \(c.contractDays) contract days, \(c.checks) checks.",
                              more: c.nextPay.map { "Next payday \(HRScreens.day($0))" } ?? "")
                    }
                }
                ShareListButton(stack: "hr", screen: "Calendars", records: ListDownload.records(s.calendars))
            } footer: {
                Text(HRScreens.calendarOnWebsite)
            }
        }
    }
}

private struct HRCalendarView: View {
    let calendar: HRScreens.WorkCalendar

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("\(calendar.code) \(calendar.name)").font(.headline)
                    LabeledContent("School year", value: calendar.schoolYear)
                    Text(calendar.spanWords)
                    LabeledContent("Contract days", value: "\(calendar.contractDays)")
                    LabeledContent("Checks", value: "\(calendar.checks)")
                    if let f = calendar.payFrequency { LabeledContent("Paid", value: f) }
                }
                Section("Workdays by month") {
                    ForEach(calendar.months) { m in
                        LabeledContent(HRScreens.monthWords(m.month), value: "\(m.workdays)")
                    }
                }
                Section("Paydays") {
                    ForEach(calendar.payDates, id: \.self) { d in
                        Text(HRScreens.day(d))
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(calendar.code)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Pay rates (to read)

struct HRPayRatesView: View {
    @State private var tab = "Waiting for approval"
    @State private var explain: HRExplain?

    var body: some View {
        SafetyPage("Pay rates", closed: "Pay rates are for Human Resources staff and the cabinet. How your own pay is figured is under My HR.",
                   load: { () async throws -> HRScreens.PayRatesScreen? in
            let s = HRScreens.PayRatesScreen(json: try await hrRead(.hr_app_pay_rates))
            return s.allowed ? s : nil
        }) { s, _ in
            Section {
                Text("HR sets the rate; payroll in the Business and Finance Stack pays it. Someone who starts after the first day is paid the daily rate for the days left, spread over the checks left.")
                    .font(.footnote).foregroundStyle(.secondary)
                Label(HRScreens.payOnWebsite, systemImage: "lock.shield").font(.footnote)
            }
            Section {
                LabeledContent("Waiting for approval", value: "\(s.waiting)").foregroundStyle(s.waiting > 0 ? Color.orange : Color.primary)
                LabeledContent("Approved", value: "\(s.approved)")
            }
            Section { HRTabs(tabs: ["Waiting for approval", "Approved", "All"], tab: $tab) }
            Section {
                let shown = s.shown(tab)
                if shown.isEmpty { Text(tab == "Waiting for approval" ? "Nothing waiting for approval." : "No pay rates yet.").foregroundStyle(.secondary) }
                ForEach(shown) { r in
                    Button {
                        explain = HRExplain(title: "How \(r.name)'s pay was figured", call: .pay_explainer, args: HRScreens.payExplainerArgs(r.id),
                                            footer: "HR sets the rate and the calendar. Payroll in the Business Office pays it and takes out deductions.")
                    } label: {
                        HRRow(title: "\(r.name): \(r.rateWords)", detail: r.detailWords, more: r.moreWords,
                              tone: r.status == "Pending" ? "warn" : "")
                    }
                }
            } footer: {
                Text("Tap a rate to see how it was figured.")
            }
        }
        .hrExplainSheet($explain)
    }
}

// MARK: - Leave

struct HRLeaveView: View {
    @State private var tab = "Waiting for a decision"

    var body: some View {
        SafetyPage("Leave and absences", closed: "Leave is for Human Resources staff and the cabinet. Your own leave is under My HR.",
                   load: { () async throws -> HRScreens.LeaveScreen? in
            let s = HRScreens.LeaveScreen(json: try await hrRead(.hr_app_leave))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "Balances, requests and what each absence costs. Sick and personal leave count workdays on the employee's calendar; when every balance is used, the rest is unpaid at the daily rate and payroll docks it.")
            Section {
                LabeledContent("Waiting for a decision", value: "\(s.waiting)").foregroundStyle(s.waiting > 0 ? Color.orange : Color.primary)
                LabeledContent("Out today", value: "\(s.outToday)")
                LabeledContent("Days used", value: HRScreens.hours(s.daysUsed))
                LabeledContent("Docked", value: HRScreens.cents(s.docked)).foregroundStyle(s.dockedCount > 0 ? Color.orange : Color.primary)
                LabeledContent("On FMLA (29 U.S.C. 2612)", value: "\(s.onFMLA)")
                if s.canEdit {
                    Button("Record an absence") { ask(SafetyAction(HRScreens.requestAbsenceForm(types: s.types, people: s.people, me: nil))) }
                    Button("Carry in or adjust a balance") { ask(SafetyAction(HRScreens.adjustLeaveForm(types: s.types, people: s.people))) }
                    if !s.schoolYears.isEmpty {
                        Button("Grant the year's leave") { ask(SafetyAction(HRScreens.grantLeaveForm(years: s.schoolYears))) }
                    }
                }
            }
            Section { HRTabs(tabs: ["Waiting for a decision", "Approved", "All", "Balances", "Leave types"], tab: $tab) }
            switch tab {
            case "Balances":
                Section {
                    if s.balances.isEmpty { Text("No leave granted yet. Use Grant the year's leave.").foregroundStyle(.secondary) }
                    ForEach(s.balances) { b in
                        HRRow(title: "\(b.name): \(b.leaveName)", detail: "Balance \(HRScreens.hours(b.balance))",
                              more: "Granted and carried in \(HRScreens.hours(b.added)), used \(HRScreens.hours(b.used))", tone: b.balance > 0 ? "" : "warn")
                    }
                }
            case "Leave types":
                Section {
                    ForEach(s.types) { t in
                        HRRow(title: "\(t.name) (\(t.id))", detail: t.detailWords, more: t.basis ?? "")
                    }
                }
            default:
                Section {
                    let shown = s.shown(tab)
                    if shown.isEmpty { Text(tab == "Waiting for a decision" ? "Nothing waiting for a decision." : "No absences yet.").foregroundStyle(.secondary) }
                    ForEach(shown) { a in
                        NavigationLink {
                            HRAbsenceView(id: a.id)
                        } label: {
                            HRRow(title: "\(a.name): \(a.leaveName)", detail: "\(a.status). \(a.whenWords), \(a.countWords).",
                                  more: a.dockWords ?? a.fmlaWords ?? a.chargedWords, tone: a.dockAmount > 0 ? "bad" : HRScreens.statusTone(a.status))
                        }
                    }
                }
            }
        }
    }
}

private struct HRAbsenceView: View {
    let id: String
    @State private var explain: HRExplain?

    var body: some View {
        SafetyPage("Absence", closed: "This absence isn't yours to see.", load: { () async throws -> HRScreens.LeaveScreen? in
            var s = HRScreens.LeaveScreen(json: try await hrRead(.hr_app_leave))
            s.absences = s.absences.filter { $0.id == id }
            return s.allowed && !s.absences.isEmpty ? s : nil
        }) { s, ask in
            if let a = s.absences.first {
                Section {
                    Text("\(a.name): \(a.leaveName)").font(.headline)
                    LabeledContent("Status", value: a.status)
                    LabeledContent("Dates", value: a.whenWords)
                    LabeledContent("Counts as", value: a.countWords)
                    LabeledContent("Charged to", value: a.chargedWords)
                    if let dock = a.dockWords { Text(dock).foregroundStyle(Color.red) }
                    if let note = a.note { Text(note).font(.footnote) }
                    if let d = a.decisionNote { Text("Decision: \(d)").font(.footnote).foregroundStyle(.secondary) }
                    Button("How this absence was counted") {
                        explain = HRExplain(title: "How this absence was counted", call: .leave_explainer, args: .object(["p_id": .string(a.id)]),
                                            footer: "HR counts the days and charges the balances. Payroll in the Business Office takes any unpaid days out of the next check.")
                    }
                }
                if let fmla = a.fmlaWords {
                    Section {
                        Text(fmla)
                        if s.canEdit, let form = HRScreens.fmlaNoticeForm(a, today: s.today) {
                            Button(form.title) { ask(SafetyAction(form)) }
                        }
                    } header: {
                        Text("Family and medical leave")
                    } footer: {
                        Text("29 CFR 825.300: the eligibility notice within five business days of the request, then the designation notice.")
                    }
                }
                if s.canEdit {
                    Section {
                        if a.status == "Requested" {
                            Button("Approve") { ask(SafetyAction(HRScreens.approveAbsenceForm(a))) }
                            Button("Deny") { ask(SafetyAction(HRScreens.denyAbsenceForm(a))) }
                        } else if a.status == "Approved" {
                            Button("Cancel the absence", role: .destructive) { ask(SafetyAction(HRScreens.cancelAbsenceForm(a))) }
                        }
                    } footer: {
                        Text("No one approves their own. Payroll is told of every decision.")
                    }
                }
            }
        }
        .hrExplainSheet($explain)
    }
}

// MARK: - Substitutes

struct HRSubstitutesView: View {
    var body: some View {
        SafetyPage("Substitutes", closed: "The substitute pool is for the people who manage substitutes.", load: { () async throws -> HRScreens.SubsScreen? in
            let s = HRScreens.SubsScreen(json: try await hrRead(.hr_subs))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "The substitute pool. Subs sign in with their email and get offers by email, and by a phone notice if they turned those on; the first to accept gets the job.")
            Section {
                LabeledContent("Active subs", value: "\(s.active)")
                LabeledContent("Fill rate, last 30 days", value: s.fillRate.map { "\($0)%" } ?? "No jobs yet")
                Text("\(s.filled) of \(s.jobs) jobs filled.").font(.footnote).foregroundStyle(.secondary)
                LabeledContent("Booked ahead", value: "\(s.bookedAhead)")
                Button("Add a substitute") { ask(SafetyAction(HRScreens.subForm(nil))) }
                TimeSubDaysLink()
            }
            Section("Pool") {
                if s.subs.isEmpty { Text("No substitutes yet. Load the Substitutes sheet, or add one person.").foregroundStyle(.secondary) }
                ForEach(s.subs) { sub in
                    VStack(alignment: .leading, spacing: 4) {
                        HRRow(title: sub.name, detail: "\(sub.status). \(sub.clearedWords).", more: sub.moreWords, tone: sub.tone)
                        Button("Edit") { ask(SafetyAction(HRScreens.subForm(sub))) }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

// MARK: - Time

struct HRTimeView: View {
    @State private var tab = "Waiting for approval"

    var body: some View {
        SafetyPage("Time", closed: "Time is for Human Resources staff and the cabinet. Your own time is under My HR.", load: { () async throws -> HRScreens.TimeScreen? in
            let s = HRScreens.TimeScreen(json: try await hrRead(.hr_app_time))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "Hourly and other nonexempt staff clock in at a kiosk or from My HR. The supervisor approves each workweek and payroll pays the regular and overtime hours. Overtime is hours over 40 in the workweek (29 U.S.C. 207).")
            Section {
                LabeledContent("On the clock now", value: "\(s.onClock)")
                LabeledContent("Waiting for approval", value: "\(s.waiting)").foregroundStyle(s.waiting > 0 ? Color.orange : Color.primary)
                LabeledContent("Needs a fix", value: "\(s.needsFix)").foregroundStyle(s.needsFix > 0 ? Color.red : Color.primary)
                LabeledContent("Overtime waiting", value: "\(HRScreens.hours(s.overtimeWaiting)) h")
                LabeledContent("Kiosks", value: "\(s.kiosks)")
                if s.canEdit {
                    Button("Add a missing punch") { ask(SafetyAction(HRScreens.addPunchForm(people: s.people, person: nil, today: hrToday()))) }
                }
            }
            Section { HRTabs(tabs: ["Waiting for approval", "Needs a fix", "Approved", "Punches", "Time clocks"], tab: $tab) }
            switch tab {
            case "Punches":
                Section {
                    if s.punches.isEmpty { Text("No punches yet.").foregroundStyle(.secondary) }
                    ForEach(s.punches) { p in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: "\(p.name): \(p.kind)", detail: HRScreens.moment(p.punchedAt), more: p.moreWords,
                                  tone: p.voided ? "bad" : (p.kind == "In" ? "ok" : ""))
                            if s.canEdit && !p.voided {
                                Button("Remove") { ask(SafetyAction(HRScreens.voidPunchForm(p))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            case "Time clocks":
                Section {
                    if s.clocks.isEmpty { Text("No kiosks yet.").foregroundStyle(.secondary) }
                    ForEach(s.clocks) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: c.name, detail: c.active ? "Active" : "Retired", more: c.moreWords, tone: c.active ? "ok" : "")
                            if s.canEdit && c.active {
                                Button("Retire") { ask(SafetyAction(HRScreens.retireClockForm(c))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                    if s.canEdit {
                        Button("Register a kiosk") { ask(SafetyAction(HRScreens.registerClockForm(campuses: s.campuses))) }
                    }
                }
            default:
                Section {
                    let shown = s.shown(tab)
                    if shown.isEmpty {
                        Text(tab == "Waiting for approval" ? "Nothing waiting. Weeks show here after they end." : tab == "Needs a fix" ? "No missing punches." : "No approved weeks yet.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(shown) { t in
                        NavigationLink {
                            HRTimesheetView(id: t.id)
                        } label: {
                            HRRow(title: "\(t.name): \(t.weekWords)", detail: t.hoursWords, more: (t.exceptions + t.flags).joined(separator: " "),
                                  tone: t.needsFix ? "bad" : (t.overtimeHours > 0 ? "warn" : ""))
                        }
                    }
                }
            }
        }
    }
}

private struct HRTimesheetView: View {
    let id: String
    @State private var explain: HRExplain?

    var body: some View {
        SafetyPage("Timesheet", closed: "This week isn't yours to see.", load: { () async throws -> HRScreens.TimeScreen? in
            var s = HRScreens.TimeScreen(json: try await hrRead(.hr_app_time))
            s.timesheets = s.timesheets.filter { $0.id == id }
            return s.allowed && !s.timesheets.isEmpty ? s : nil
        }) { s, ask in
            if let t = s.timesheets.first {
                Section {
                    Text(t.name).font(.headline)
                    LabeledContent("Week", value: t.weekWords)
                    LabeledContent("Status", value: t.status)
                    LabeledContent("Regular hours", value: HRScreens.hours(t.regularHours))
                    LabeledContent("Overtime hours", value: HRScreens.hours(t.overtimeHours))
                    if t.compHours > 0 { LabeledContent("Comp time", value: HRScreens.hours(t.compHours)) }
                    if t.leaveDays > 0 { LabeledContent("Leave days", value: HRScreens.hours(t.leaveDays)) }
                    if let note = t.decisionNote { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    Button("How this week adds up") {
                        explain = HRExplain(title: "How this week adds up", call: .timesheet_explainer, args: .object(["p_id": .string(t.id)]),
                                            footer: "The supervisor approves the week. Payroll in the Business Office pays approved hours on the next check.")
                    }
                }
                if !t.exceptions.isEmpty {
                    Section("To fix") {
                        ForEach(t.exceptions, id: \.self) { Text($0).foregroundStyle(Color.red) }
                    }
                }
                if !t.flags.isEmpty {
                    Section {
                        ForEach(t.flags, id: \.self) { Text($0) }
                    } header: {
                        Text("To look at")
                    } footer: {
                        Text("Ask about it. Pay follows the punches.")
                    }
                }
                if s.canEdit {
                    Section {
                        if t.status == "Approved" {
                            Button("Reopen") { ask(SafetyAction(HRScreens.reopenWeekForm(t))) }
                        } else if t.waiting {
                            Button("Approve") { ask(SafetyAction(HRScreens.approveWeekForm(t))) }
                            Button("Send back") { ask(SafetyAction(HRScreens.returnWeekForm(t))) }
                        } else if t.needsFix {
                            Button("Add a missing punch") {
                                ask(SafetyAction(HRScreens.addPunchForm(people: s.people, person: t.person, today: hrToday())))
                            }
                        }
                    } footer: {
                        Text("No one approves or corrects their own time.")
                    }
                }
            }
        }
        .hrExplainSheet($explain)
    }
}

// MARK: - Relations

struct HRRelationsView: View {
    @State private var tab = "Discipline"

    var body: some View {
        SafetyPage("Employee relations", closed: "Employee relations is for Human Resources staff and the cabinet. Your own records are under My HR.",
                   load: { () async throws -> HRScreens.RelationsScreen? in
            let s = HRScreens.RelationsScreen(json: try await hrRead(.hr_app_relations))
            return s.allowed ? s : nil
        }) { s, ask in
            HRIntro(text: "Progressive discipline, investigations, grievances and accommodations. Confidential: HR sees every case, an investigator sees what they're assigned, and employees see their own records except investigations.")
            Section {
                LabeledContent("Waiting to be acknowledged", value: "\(s.toAcknowledge)")
                LabeledContent("Waiting on the Board", value: "\(s.board)")
                LabeledContent("Open investigations", value: "\(s.investigationsOpen)")
                    .foregroundStyle(s.investigationsOverdue > 0 ? Color.red : Color.primary)
                LabeledContent("Misconduct reports due", value: "\(s.reportsDue)")
                    .foregroundStyle(s.reportsOverdue > 0 ? Color.red : (s.reportsDue > 0 ? Color.orange : Color.primary))
                LabeledContent("Grievances open", value: "\(s.grievancesOpen)")
                LabeledContent("Accommodations to decide", value: "\(s.accommodationsOpen)")
            }
            Section { HRTabs(tabs: HRScreens.relationTabs, tab: $tab) }
            Section {
                let shown = s.shown(tab)
                if shown.isEmpty { Text("No \(tab.lowercased()) yet.").foregroundStyle(.secondary) }
                ForEach(shown) { c in
                    NavigationLink {
                        HRCaseView(id: c.id)
                    } label: {
                        HRRow(title: "\(c.caseNo) · \(c.name)", detail: "\(c.status). \(c.whatWords)", more: c.nextWords,
                              tone: c.reportOverdue || c.overdue ? "bad" : HRScreens.statusTone(c.status))
                    }
                }
            } footer: {
                Text(HRScreens.RelationsScreen.rule(tab))
            }
            if s.canAct {
                Section {
                    switch tab {
                    case "Investigations":
                        Button("Open an investigation") { ask(SafetyAction(HRScreens.openInvestigationForm(people: s.people))) }
                    case "Grievances":
                        Button("File a grievance for an employee") { ask(SafetyAction(HRScreens.grievanceForm(people: s.people))) }
                    case "Accommodations":
                        Button("Record a request for an employee") { ask(SafetyAction(HRScreens.accommodationForm(people: s.people))) }
                    default:
                        Button("Issue discipline") { ask(SafetyAction(HRScreens.issueDisciplineForm(people: s.people))) }
                    }
                }
            }
        }
    }
}

private struct HRCaseView: View {
    let id: String

    var body: some View {
        SafetyPage("Case", closed: "This case isn't yours to see.", load: { () async throws -> HRScreens.RelationsScreen? in
            var s = HRScreens.RelationsScreen(json: try await hrRead(.hr_app_relations))
            s.cases = s.cases.filter { $0.id == id }
            return s.allowed && !s.cases.isEmpty ? s : nil
        }) { s, ask in
            if let c = s.cases.first {
                Section {
                    Text("\(c.caseNo) · \(c.name)").font(.headline)
                    Text(c.title)
                    LabeledContent("Status", value: c.status)
                    LabeledContent("Opened", value: HRScreens.day(c.openedOn))
                    if let due = c.due { LabeledContent("Due", value: HRScreens.day(due)).foregroundStyle(c.overdue ? Color.red : Color.primary) }
                    if let a = c.assignedName { LabeledContent("Assigned to", value: a) }
                    Text(c.whatWords).font(.footnote)
                    if c.boardAction { Text("Board action required (Chapter 21 contract).").font(.footnote) }
                    if let dock = c.dockAmount, dock > 0 { LabeledContent("Docked", value: HRScreens.cents(dock)) }
                    if let f = c.finding { LabeledContent("Finding", value: f) }
                    if let g = c.granted { LabeledContent("Provided", value: g) }
                    if let r = c.reviewOn { LabeledContent("Review", value: HRScreens.day(r)) }
                } footer: {
                    Text(c.nextWords)
                }
                if let report = c.reportWords {
                    Section {
                        Text(report).foregroundStyle(c.reportOverdue ? Color.red : (c.reportedAt == nil ? Color.orange : Color.primary))
                    } header: {
                        Text("Misconduct report (TEC 22A.051, 22A.052)")
                    }
                }
                Section("Record") {
                    if c.notes.isEmpty { Text("No notes yet.").foregroundStyle(.secondary) }
                    ForEach(Array(c.notes.enumerated()), id: \.offset) { _, n in
                        HRRow(title: n.kind, detail: n.metaWords, more: n.body)
                    }
                }
                if s.canAct {
                    let forms = HRScreens.caseForms(c, people: s.people)
                    if !forms.isEmpty {
                        Section { HRFormButtons(forms: forms, ask: ask) }
                    }
                }
            }
        }
    }
}

// MARK: - Onboarding

struct HROnboardingBoth: Sendable {
    var screen: HRScreens.OnboardingScreen
    var checklist: HRScreens.HireChecklist?
}

struct HROnboardingView: View {
    var body: some View {
        SafetyPage("Onboarding", closed: "Onboarding is for Human Resources staff and the cabinet. Your own checklist is under My HR.",
                   load: { () async throws -> HROnboardingBoth? in
            let s = HRScreens.OnboardingScreen(json: try await hrRead(.hr_app_onboarding))
            guard s.allowed else { return nil }
            return HROnboardingBoth(screen: s, checklist: (try? await hrRead(.onboarding_checklist)).flatMap(HRScreens.HireChecklist.init(json:)))
        }) { both, ask in
            let s = both.screen
            HRIntro(text: "A checklist for each new hire. Clearance and credential items close themselves when HR records them; the employee checks off their own items in My HR.")
            if s.people.isEmpty {
                Section {
                    Text(both.checklist?.steps.isEmpty == false ? "No one is onboarding right now. Hire someone and their checklist starts here." : "No one is onboarding right now.")
                        .foregroundStyle(.secondary)
                }
            }
            if let list = both.checklist {
                Section {
                    if list.steps.isEmpty {
                        Text("No steps yet, so hiring someone starts nothing. Add a step, or load the New hire checklist sheet on Import.").foregroundStyle(.secondary)
                    }
                    ForEach(list.steps) { step in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: step.title, detail: "\(step.whoWords). \(step.dueWords)", more: step.closesItself ? "Closes by itself when HR records it" : "")
                            if list.canChange {
                                HStack {
                                    Button("Change") { ask(SafetyAction(HRScreens.checklistForm(step))) }
                                    Button("Take away", role: .destructive) { ask(SafetyAction(HRScreens.takeStepAwayForm(step))) }
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                    if list.canChange { Button("Add a step") { ask(SafetyAction(HRScreens.checklistForm(nil))) } }
                } header: {
                    Text("The new hire checklist")
                } footer: {
                    Text("Everyone hired from now on gets these steps. People already onboarding keep the steps they have.")
                }
            }
            ForEach(s.people) { h in
                Section {
                    ForEach(h.items) { i in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: i.label, detail: "\(i.whoWords)\(i.due.map { ", due \(HRScreens.day($0))" } ?? "")",
                                  more: i.done ? "Done" : i.openWords, tone: i.done ? "ok" : "warn")
                            if s.canEdit && i.hrMarks {
                                Button("Mark it done") { ask(SafetyAction(HRScreens.completeItemForm(i))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                } header: {
                    Text("\(h.name) · \(h.done) of \(h.total) done")
                }
            }
        }
    }
}

/// Where new hire papers are filled in and signed (0870).
struct MyPapersLink: View {
    var body: some View {
        NavigationLink {
            GovernanceScreenView(stack: "campus", screen: "My papers", title: "My papers")
        } label: {
            Label("Open My papers", systemImage: "doc.text")
        }
    }
}

// MARK: - My HR

struct HRMyHRView: View {
    @State private var explain: HRExplain?
    @State private var settingPIN = false
    /// Counts the changes made on this screen outside its forms (a punch, a signature), so it reads itself again.
    @State private var changes = 0
    @State private var said: String?

    private func changed(_ words: String) {
        said = words
        changes += 1
    }

    var body: some View {
        SafetyPage("My HR", key: "\(changes)", closed: "Your HR record isn't set up yet. Ask Human Resources.", load: { () async throws -> HRScreens.MyHR? in
            let hr = try await hrRead(.my_hr)
            // Leave, time and employee relations may not be set up; the website skips what isn't.
            let leave = try? await hrRead(.my_leave)
            let time = try? await hrRead(.my_time)
            let relations = try? await hrRead(.my_relations)
            let m = HRScreens.MyHR(hr: hr, leave: leave, time: time, relations: relations)
            return m.allowed ? m : nil
        }, top: { TimeSaid(words: said) }) { m, ask in
            let today = hrToday()
            Section {
                Text(m.headWords).font(.headline)
                Text(m.nextWords(today: today))
            } header: {
                Text("Who's on first")
            }
            if let last = m.lastDay {
                Section {
                    Label("Your last day is \(HRScreens.day(last)). Save your pay stubs before then: your staff access ends that day.", systemImage: "calendar")
                }
            }
            Section {
                LabeledContent("Next payday", value: m.nextPay.map { HRScreens.day($0) } ?? "Not set")
                if let worked = m.daysWorked, let total = m.contractDays {
                    LabeledContent("Days worked this year", value: "\(worked) of \(total)")
                }
                if let check = m.checkAmount { LabeledContent("Per check, before deductions", value: HRScreens.cents(check)) }
                LabeledContent("Cleared fingerprint check", value: m.clearance.map { HRScreens.day($0) } ?? "Not yet")
            }
            let todo = m.onboarding.filter { !$0.done }
            if !todo.isEmpty {
                Section("To do") {
                    ForEach(todo) { i in
                        VStack(alignment: .leading, spacing: 4) {
                            HRRow(title: i.label, detail: i.due.map { "Due \(HRScreens.day($0))" } ?? "", more: i.owner == "employee" ? "" : "HR does this one")
                            if i.isPaper {
                                MyPapersLink()
                            } else if i.owner == "employee" {
                                Button("Done") { ask(SafetyAction(HRScreens.myItemForm(i))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
            Section {
                if m.payLines.isEmpty { Text("No approved pay rate yet.").foregroundStyle(.secondary) }
                ForEach(Array(m.payLines.enumerated()), id: \.offset) { n, line in
                    Text("\(n + 1). \(line)").font(.subheadline)
                }
            } header: {
                Text("How my pay is figured")
            } footer: {
                Text("Questions about your rate or calendar go to Human Resources; questions about deductions go to payroll in the Business Office.")
            }
            MyNumbersSection()
            let paydays = m.nextPaydays(today: today)
            if !paydays.isEmpty {
                Section {
                    ForEach(paydays, id: \.self) { Text(HRScreens.day($0)) }
                } header: {
                    Text("My paydays")
                } footer: {
                    Text("\(m.payDates.count) paydays on your \(m.calendarCode ?? "") calendar this year.")
                }
            }
            if m.tracked, let mine = m.mine {
                TimeClockSection(clock: mine) { words in changed(words) }
            }
            if m.tracked {
                Section {
                    Button(m.hasPIN ? "Change my kiosk PIN" : "Set my kiosk PIN") { settingPIN = true }
                    ForEach(m.weeks) { w in
                        VStack(alignment: .leading, spacing: 4) {
                            Button {
                                explain = HRExplain(title: "How this week adds up", call: .timesheet_explainer, args: .object(["p_id": .string(w.id)]),
                                                    footer: "Your supervisor approves the week. Payroll in the Business Office pays approved hours on the next check.")
                            } label: {
                                HRRow(title: "Week of \(HRScreens.day(w.weekStart))",
                                      detail: "\(w.status). \(HRScreens.hours(w.hours)) hours\(w.overtimeHours > 0 ? ", \(HRScreens.hours(w.overtimeHours)) overtime" : "").",
                                      tone: HRScreens.statusTone(w.status))
                            }
                            if m.canSign(w, today: today) {
                                // Signed in the work list with Face ID, like every signature (0299).
                                NavigationLink(value: Route.toDo(Signatures.ToDo.timesheetID(week: w.weekStart))) {
                                    Label("Sign with Face ID", systemImage: "faceid")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                } header: {
                    Text("My time")
                }
            }
            if let mine = m.mine {
                TimeMineSections(time: mine, person: m.me, ask: ask) { words in changed(words) }
            }
            Section {
                ForEach(m.balances) { b in
                    HRRow(title: b.name, detail: "\(HRScreens.hours(b.balance)) left", more: "\(HRScreens.hours(b.used)) used of \(HRScreens.hours(b.granted)) this year")
                }
                if m.balances.isEmpty { Text("No leave granted yet this year.").foregroundStyle(.secondary) }
                ForEach(m.otherLeave, id: \.self) { Text($0).font(.footnote) }
                ForEach(m.absences) { a in
                    VStack(alignment: .leading, spacing: 4) {
                        Button {
                            explain = HRExplain(title: "How this absence was counted", call: .leave_explainer, args: .object(["p_id": .string(a.id)]),
                                                footer: "HR counts the days and charges your balances. Payroll in the Business Office takes any unpaid days out of your next check.")
                        } label: {
                            HRRow(title: "\(m.leaveName(a.leaveType)): \(a.whenWords)", detail: "\(a.status). \(HRScreens.days(a.workdays)).",
                                  more: a.dockAmount > 0 ? "Docked \(HRScreens.cents(a.dockAmount))" : "",
                                  tone: a.dockAmount > 0 ? "bad" : HRScreens.statusTone(a.status))
                        }
                        if a.status == "Requested" {
                            Button("Withdraw") { ask(SafetyAction(HRScreens.withdrawMyLeaveForm(a, name: m.leaveName(a.leaveType)))) }
                                .buttonStyle(.borderless)
                        }
                    }
                }
                if let me = m.me, !m.leaveTypes.isEmpty {
                    Button("Request leave") { ask(SafetyAction(HRScreens.requestAbsenceForm(types: m.leaveTypes, people: [], me: me))) }
                }
            } header: {
                Text("My leave")
            }
            Section {
                if m.cases.isEmpty { Text("No discipline, grievances or accommodation requests.").foregroundStyle(.secondary) }
                ForEach(m.cases) { c in
                    VStack(alignment: .leading, spacing: 4) {
                        HRRow(title: "\(c.caseNo): \(c.whatWords)", detail: "\(c.status). \(c.title)", more: c.moreWords,
                              tone: HRScreens.statusTone(c.status))
                        ForEach(Array(c.notes.enumerated()), id: \.offset) { _, n in
                            Text("\(n.kind), \(HRScreens.day(n.at)): \(n.body)").font(.footnote).foregroundStyle(.secondary)
                        }
                        if c.kind == "Discipline" && c.acknowledgedAt == nil && c.status != "Rescinded" {
                            Button("Acknowledge") { ask(SafetyAction(HRScreens.acknowledgeForm(c))) }
                                .buttonStyle(.borderless)
                        }
                        if c.kind == "Grievance" && c.status == "Decided", let due = c.due, due >= today {
                            Button("Appeal") { ask(SafetyAction(HRScreens.appealForm(c))) }
                                .buttonStyle(.borderless)
                        }
                    }
                }
                Button("File a grievance") { ask(SafetyAction(HRScreens.grievanceForm(people: nil))) }
                Button("Ask for an accommodation") { ask(SafetyAction(HRScreens.accommodationForm(people: nil))) }
            } header: {
                Text("My records")
            }
            Section("My credentials") {
                if m.credentials.isEmpty { Text("None on file.").foregroundStyle(.secondary) }
                ForEach(m.credentials, id: \.self) { c in
                    HRRow(title: c.credential, detail: "\(c.status)\(c.expires.map { ", \(HRScreens.day($0))" } ?? "")",
                          more: c.verified ? "Verified" : "Not verified yet", tone: HRScreens.credentialTone(c.status))
                }
            }
        }
        .hrExplainSheet($explain)
        .sheet(isPresented: $settingPIN) {
            NavigationStack { HRPinView() }
        }
    }
}

/// The kiosk PIN, typed where it isn't shown, and kept nowhere on the phone (set_time_pin).
private struct HRPinView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var again = ""
    @State private var working = false
    @State private var said: String?
    @State private var saved = false

    var body: some View {
        Form {
            Section {
                SecureField("PIN, 4 to 8 digits", text: $pin).keyboardType(.numberPad)
                SecureField("The same PIN again", text: $again).keyboardType(.numberPad)
            } footer: {
                Text("Use it with your employee ID at any kiosk. Don't share it. Five wrong tries lock it for 15 minutes.")
            }
            if let said {
                Section {
                    Label(said, systemImage: saved ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(saved ? Color.green : Color.orange)
                }
            }
            Section {
                if saved {
                    Button("Done") { dismiss() }
                } else {
                    Button {
                        Task { await save() }
                    } label: {
                        if working { ProgressView() } else { Text("Save my PIN") }
                    }
                    .disabled(working || pin != again || HRScreens.pinArgs(pin) == nil)
                }
            }
        }
        .navigationTitle("Kiosk PIN")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func save() async {
        guard let args = HRScreens.pinArgs(pin) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.set_time_pin, args)
            if let refused = HRScreens.refusal(reply) {
                said = refused
            } else {
                saved = true
                said = "Saved. Use it with your employee ID at any kiosk."
            }
        } catch {
            said = Assistant.message(error)
        }
        pin = ""
        again = ""
    }
}

// MARK: - Jobs

struct HRJobsView: View {
    var body: some View {
        SafetyPage("Jobs in our district", closed: "No internal openings right now.", load: { () async throws -> [HRScreens.Job]? in
            let json = try await hrRead(.internal_jobs)
            return HRScreens.jobs(json)
        }) { jobs, _ in
            HRIntro(text: "Openings for current employees, including some posted inside the district before the public sees them. Applying uses your K12 Stack profile and is done on the website's careers page for now.")
            Section {
                if jobs.isEmpty { Text("No internal openings right now.").foregroundStyle(.secondary) }
                ForEach(jobs) { j in
                    HRRow(title: j.title, detail: j.detailWords, more: j.moreWords, tone: j.applied ? "ok" : "")
                }
                ShareListButton(stack: "hr", screen: "Jobs", records: ListDownload.records(jobs))
            }
        }
    }
}

// MARK: - My hiring

/// Opens one applicant (0875): the application, its interviews, references and record, and the website's own steps.
private struct HRApplicantLink<Content: View>: View {
    let id: String
    let name: String
    @ViewBuilder let label: () -> Content

    var body: some View {
        NavigationLink {
            GovernanceScreenView(stack: "hiring", screen: "Applicant", title: name, ref: id)
        } label: {
            label()
        }
    }
}

struct HRMyHiringView: View {
    var body: some View {
        SafetyPage("My hiring", closed: "My hiring is for hiring managers and interview panels.", load: { () async throws -> HRScreens.MyHiringScreen? in
            let s = HRScreens.MyHiringScreen(json: try await hrRead(.hr_app_my_hiring))
            return s.allowed ? s : nil
        }) { s, _ in
            HRIntro(text: "Applicants HR sent you, the interviews you sit on, and the jobs you're hiring for. Ask every candidate the same questions; check references before you recommend anyone.")
            Section {
                Text(s.nextWords)
                LabeledContent("Jobs I'm hiring for", value: "\(s.jobsOpen)")
                LabeledContent("Waiting on my review", value: "\(s.toReview)").foregroundStyle(s.toReview > 0 ? Color.orange : Color.primary)
                LabeledContent("Recommended", value: "\(s.recommended)")
            } header: {
                Text("Who's on first")
            }
            Section("My interviews") {
                if s.interviews.isEmpty { Text("No interviews on your calendar.").foregroundStyle(.secondary) }
                ForEach(s.interviews) { i in
                    if let application = i.application {
                        HRApplicantLink(id: application, name: i.candidate) {
                            HRRow(title: i.candidate, detail: HRScreens.moment(i.startsAt), more: i.moreWords)
                        }
                    } else {
                        HRRow(title: i.candidate, detail: HRScreens.moment(i.startsAt), more: i.moreWords)
                    }
                }
            }
            Section {
                if s.applicants.isEmpty { Text("No applicants have been sent to you yet. HR screens new applications first.").foregroundStyle(.secondary) }
                ForEach(s.applicants) { a in
                    HRApplicantLink(id: a.id, name: a.name) {
                        HRRow(title: "\(a.name) · \(a.appNo)", detail: "\(a.status): \(a.job ?? "")", more: a.nextWords, tone: HRScreens.statusTone(a.status))
                    }
                }
            } header: {
                Text("My applicants")
            } footer: {
                Text("Open an applicant to read the application, schedule and score interviews, ask for references and add notes.")
            }
            if !s.jobs.isEmpty {
                Section("Jobs I'm hiring for") {
                    ForEach(s.jobs) { j in
                        HRRow(title: "\(j.title) · \(j.jobNo)", detail: "\(j.status). \(HRScreens.count(j.applicants, "applicant", "applicants")).", more: j.closesWords)
                    }
                }
            }
        }
    }
}
