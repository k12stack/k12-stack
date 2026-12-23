import CoreImage.CIFilterBuiltins
import K12StackCore
import SwiftUI
import UIKit

// Time and pay on the phone (0320 to 0323): the clock-in card, extra duty, comp time and grant time records on My day
// and My HR, My team, Jobs and shifts, a substitute's days, and the kiosk. Each reads the same server function as the
// website, and every change goes through the website's own function, which checks again who may. Approving hours, extra
// duty or a time record takes Face ID, from the same card as the work list. Splitting someone's pay and paying out
// comp time stay on the website. Nothing here is given to Siri, Spotlight, a widget or a notification.

private func timeTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

private func timeToday() -> String { SafetyScreens.day(Date()) }

@MainActor private func timeRead(_ call: ServerCall) async throws -> JSONValue {
    try await Backend.shared.call(call, .object([:]))
}

/// A row's title over a status line and quieter lines.
private struct TimeRow: View {
    let title: String
    var status: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).fontWeight(.semibold)
            if !status.isEmpty { Text(status).font(.footnote).foregroundStyle(timeTone(tone)) }
            if !more.isEmpty { Text(more).font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// What just happened, above a screen that has read itself again.
struct TimeSaid: View {
    let words: String?

    var body: some View {
        if let words {
            Section { Label(words, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
    }
}

// MARK: - The clock-in card

/// Clock in, clock out or change jobs (punch). Asks for Face ID or the phone's place only when the district does.
struct TimeClockSection: View {
    let clock: TimeScreens.MyTime
    let onPunched: @MainActor (String) -> Void

    @State private var picked = ""
    @State private var kind = "In"
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    /// The job in the picker, or the first one offered when the last pick no longer is.
    private var job: String {
        clock.choices.contains { $0.id == picked } ? picked : (clock.choices.first?.id ?? "")
    }

    var body: some View {
        Section {
            LabeledContent(clock.onClock ? "On the clock" : "Off the clock", value: clock.onClock ? (clock.jobs.isEmpty ? "In" : clock.currentTitle ?? "In") : "Out")
                .foregroundStyle(clock.onClock ? Color.green : Color.primary)
            Text(clock.weekWords).font(.footnote).foregroundStyle(.secondary)
            if let comp = clock.comp {
                LabeledContent("Comp time", value: "\(HRScreens.hours(comp.balance)) hours")
            }
            ForEach(clock.exceptions, id: \.self) { line in
                Text(line + " Ask your supervisor to fix it.").font(.footnote).foregroundStyle(Color.orange)
            }
            if clock.webPunch {
                if !clock.jobs.isEmpty {
                    Picker(clock.onClock ? "Change to" : "Clock in to", selection: Binding(get: { job }, set: { picked = $0 })) {
                        ForEach(clock.choices) { choice in Text(choice.title).tag(choice.id) }
                    }
                }
                if clock.onClock && !clock.jobs.isEmpty {
                    Button {
                        ask("Switch")
                    } label: {
                        Label("Change jobs", systemImage: "arrow.left.arrow.right")
                    }
                    .disabled(working)
                }
                Button {
                    ask(clock.onClock ? "Out" : "In")
                } label: {
                    if working {
                        ProgressView()
                    } else {
                        Label(clock.onClock ? "Clock out" : "Clock in", systemImage: clock.onClock ? "stop.circle" : "play.circle")
                    }
                }
                .disabled(working)
                .confirmationDialog(clock.readBack(kind, job: job), isPresented: $confirming, titleVisibility: .visible) {
                    Button(kind == "Out" ? "Clock out" : kind == "Switch" ? "Change jobs" : "Clock in") {
                        Task { await punch() }
                    }
                    Button("Not yet", role: .cancel) {}
                }
            } else {
                Text("Clock in at a kiosk.").foregroundStyle(.secondary)
            }
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        } header: {
            Text("Time clock")
        } footer: {
            if clock.webPunch && clock.asksPlace {
                Text("Your district compares a clock-in with its listed places. It keeps the place's name and whether the phone was there, not where the phone is.")
            }
        }
    }

    private func ask(_ next: String) {
        kind = next
        confirming = true
    }

    private func punch() async {
        working = true
        defer { working = false }
        var face = false
        if clock.faceID {
            face = await FaceCheck.confirm(kind == "Out" ? "Clock out" : "Clock in")
            guard face else {
                problem = "Face ID didn't confirm it was you, so nothing was recorded. Try again, or use a kiosk."
                return
            }
        }
        let place = clock.asksPlace ? await PhonePlace.shared.now() : nil
        do {
            let result = CampusScreens.punched(try await Backend.shared.call(.punch, TimeScreens.punchArgs(kind: kind, job: job, place: place, face: face)))
            if result.ok {
                problem = nil
                onPunched(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Outbox.isOffline(error)
                ? "There's no connection, so nothing was recorded. Use a kiosk, or tell your supervisor the time so it's added. All time worked is paid."
                : Assistant.message(error)
        }
    }
}

// MARK: - My HR: extra duty, comp time and grant time records

struct TimeMineSections: View {
    let time: TimeScreens.MyTime
    let person: String?
    let ask: (SafetyAction) -> Void
    let onChanged: @MainActor (String) -> Void

    var body: some View {
        if !time.grantRecords.isEmpty {
            Section {
                ForEach(time.grantRecords) { g in
                    if g.toSign {
                        NavigationLink {
                            TimeGrantSignView(record: g, onSigned: onChanged)
                        } label: {
                            TimeRow(title: g.periodWords, status: "Check it and sign with Face ID", more: g.note.map { "Sent back: \($0)" } ?? g.linesWords, tone: "warn")
                        }
                    } else {
                        TimeRow(title: g.periodWords, status: g.statusWords, more: g.linesWords, tone: g.tone)
                    }
                }
            } header: {
                Text("My time records for grants")
            } footer: {
                Text("A grant pays part of your work, so you sign for how you spent your time and your supervisor confirms it.")
            }
        }
        if time.canAsk || !time.extraDuty.isEmpty {
            Section("Extra duty") {
                if time.extraDuty.isEmpty { Text("Nothing asked for or approved.").foregroundStyle(.secondary) }
                ForEach(time.extraDuty) { j in
                    VStack(alignment: .leading, spacing: 4) {
                        TimeRow(title: j.title, status: j.status, more: j.moreWords(mine: true), tone: j.tone)
                        if j.canCancel {
                            Button(j.stopWords) { ask(SafetyAction(TimeScreens.stopForm(j))) }.buttonStyle(.borderless)
                        }
                    }
                }
                if time.canAsk, let person {
                    Button("Ask for extra duty") {
                        ask(SafetyAction(TimeScreens.askForm(people: [], person: person, accounts: [], hr: false, today: timeToday())))
                    }
                }
            }
        }
        if let comp = time.comp {
            Section("My comp time") {
                LabeledContent("Hours held", value: HRScreens.hours(comp.balance))
                Text(comp.agreementWords).font(.footnote).foregroundStyle(.secondary)
                ForEach(comp.entries, id: \.self) { e in
                    TimeRow(title: HRScreens.day(e.day), status: e.words, more: e.note ?? "")
                }
            }
        }
    }
}

/// A person's own grant time record: the percents, what signing says, and Face ID.
private struct TimeGrantSignView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let record: TimeScreens.GrantRecord
    let onSigned: @MainActor (String) -> Void

    @State private var percents: [String: String] = [:]
    @State private var working = false
    @State private var problem: String?
    @State private var setUpHours: Int?

    var body: some View {
        Form {
            Section {
                Text(record.signIntro)
                if let note = record.note { Text("Sent back: \(note)").foregroundStyle(Color.orange) }
            } header: {
                Text(record.periodWords)
            }
            Section {
                ForEach(record.lines) { line in
                    LabeledContent(line.name) {
                        TextField("Percent", text: Binding(get: { percents[line.account] ?? "" }, set: { percents[line.account] = $0 }))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
            } header: {
                Text("Percent of my time")
            } footer: {
                if let wrong = record.problem(percents) { Text(wrong) }
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            if let hours = setUpHours {
                Section {
                    Button {
                        Task { await addPhone() }
                    } label: {
                        Label("Add this phone for Face ID", systemImage: "faceid")
                    }
                    .disabled(working)
                } footer: {
                    Text("Signing on the phone takes Face ID on this phone. A newly added phone can sign after \(hours) hours, in case someone else added it. Until then, sign on the website.")
                }
            }
            Section {
                Button {
                    Task { await sign() }
                } label: {
                    if working { ProgressView() } else { Label("Sign with Face ID", systemImage: "faceid") }
                }
                .disabled(working || record.problem(percents) != nil)
            } footer: {
                Text("By signing you say: \u{201C}\(TimeScreens.GrantRecord.statement)\u{201D} Your supervisor confirms it next.")
            }
        }
        .glassList()
        .navigationTitle("My time record")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if percents.isEmpty { percents = record.startingEntries } }
    }

    private func sign() async {
        working = true
        defer { working = false }
        switch await model.signGrantTime(record, percents: percents) {
        case .done:
            onSigned("Signed with Face ID. Your supervisor confirms it next.")
            dismiss()
        case let .setUp(hours):
            setUpHours = hours
            problem = nil
        case let .waiting(until):
            problem = until.map { "This phone can sign with Face ID from \($0.formatted(date: .abbreviated, time: .shortened)). Until then, sign on the website." }
                ?? "This phone can't sign with Face ID yet. Until it can, sign on the website."
        case let .stopped(words):
            problem = words
        }
    }

    private func addPhone() async {
        working = true
        defer { working = false }
        let result = await model.addReleasePhone()
        if result.allowed { setUpHours = nil }
        problem = Signatures.ToDo.words(result.say)
    }
}

// MARK: - Extra duty rows, for whoever runs it

/// One request with what this person may do about it. Deciding opens the work list's card, which asks for Face ID.
private struct TimeJobRow: View {
    @Environment(AppModel.self) private var model
    let job: TimeScreens.Job
    let ask: (SafetyAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TimeRow(title: "\(job.name): \(job.title)", status: job.status, more: job.moreWords(mine: false), tone: job.tone)
            if job.canDecide {
                if model.work.contains(where: { $0.id == job.decideID }) {
                    NavigationLink(value: Route.toDo(job.decideID)) {
                        Label("Decide with Face ID", systemImage: "faceid")
                    }
                } else {
                    Text(TimeScreens.decideOnWebsite).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if job.canConfirm {
                Button("The work is done") { ask(SafetyAction(TimeScreens.workDoneForm(job, today: timeToday()))) }.buttonStyle(.borderless)
            }
            if job.canCancel {
                Button(job.stopWords) { ask(SafetyAction(TimeScreens.stopForm(job))) }.buttonStyle(.borderless)
            }
        }
    }
}

// MARK: - My team

struct TimeTeamView: View {
    @Environment(AppModel.self) private var model
    @State private var explain: HRExplain?

    var body: some View {
        SafetyPage("My team", closed: "My team is for someone who supervises people or a job. No one reports to you in Human Resources' positions.",
                   load: { () async throws -> TimeScreens.Team? in
            let t = TimeScreens.Team(json: try await timeRead(.team_time_app))
            return t.allowed ? t : nil
        }) { t, ask in
            Section {
                Text(t.nextWords)
                LabeledContent("On the clock now", value: "\(t.now.count) of \(t.people.count)")
                Button("Ask for extra duty") {
                    ask(SafetyAction(TimeScreens.askForm(people: t.people, person: nil, accounts: t.accounts, hr: false, today: timeToday())))
                }
                Button("Add a missing punch") {
                    ask(SafetyAction(HRScreens.addPunchForm(people: t.clockers, person: nil, today: timeToday(), jobs: t.extraDuty)))
                }
            } header: {
                Text("Who's on first")
            } footer: {
                Text("The time and extra work of the people who report to you, and of anyone whose second job you run. Payroll pays from approved weeks.")
            }
            Section {
                if t.weeks.isEmpty { Text("Nothing waiting. Weeks show here after they end.").foregroundStyle(.secondary) }
                ForEach(t.weeks) { w in
                    VStack(alignment: .leading, spacing: 4) {
                        TimeRow(title: "\(w.name): \(w.weekWords)", status: w.hoursWords, more: w.lookWords, tone: w.tone)
                        if w.ready {
                            NavigationLink(value: Route.toDo(w.approveID)) {
                                Label("Approve with Face ID", systemImage: "faceid")
                            }
                        } else {
                            Button("Add a missing punch") {
                                ask(SafetyAction(HRScreens.addPunchForm(people: t.clockers, person: w.person, today: timeToday(), jobs: t.extraDuty)))
                            }
                            .buttonStyle(.borderless)
                        }
                        Button("Send back") { ask(SafetyAction(TimeScreens.returnWeekForm(w))) }.buttonStyle(.borderless)
                        Button("How this week adds up") {
                            explain = HRExplain(title: "How this week adds up", call: .timesheet_explainer, args: .object(["p_id": .string(w.id)]),
                                                footer: "You approve the week. Payroll in the Business Office pays approved hours on the next check.")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("Weeks to approve")
            }
            if !t.jobHours.isEmpty {
                Section {
                    ForEach(t.jobHours) { h in
                        NavigationLink(value: Route.toDo(h.confirmID)) {
                            TimeRow(title: "\(h.name): \(h.title)", status: "\(HRScreens.hours(h.hours)) hours to confirm with Face ID", more: "Week of \(HRScreens.day(h.week))", tone: "warn")
                        }
                    }
                } header: {
                    Text("Second job hours to confirm")
                } footer: {
                    Text("You confirm the hours of the job you run. Their own supervisor approves the week after you.")
                }
            }
            Section("Extra duty") {
                if t.extraDuty.isEmpty { Text("No extra duty.").foregroundStyle(.secondary) }
                ForEach(t.extraDuty) { j in TimeJobRow(job: j, ask: ask) }
            }
            if !t.grantRecords.isEmpty {
                Section("Grant time records to confirm") {
                    ForEach(t.grantRecords) { g in
                        NavigationLink(value: Route.toDo(g.confirmID)) {
                            TimeRow(title: "\(g.name): \(g.periodWords)", status: "Confirm it with Face ID, or send it back", more: g.linesWords, tone: "warn")
                        }
                    }
                }
            }
            Section("On the clock now") {
                if t.now.isEmpty { Text("No one is on the clock.").foregroundStyle(.secondary) }
                ForEach(t.now) { n in
                    TimeRow(title: n.name, status: n.away ? "Away from the listed places" : "", more: n.words, tone: n.away ? "warn" : "")
                }
            }
        }
        .hrExplainSheet($explain)
        // Deciding opens the work list's cards, so the list is read fresh with the team.
        .task { await model.reload() }
    }
}

// MARK: - A substitute's days

/// The way to a substitute's days, from Sub jobs to fill and from Substitutes.
struct TimeSubDaysLink: View {
    var body: some View {
        NavigationLink {
            TimeSubDaysView()
        } label: {
            Label("Substitutes' days to confirm for pay", systemImage: "checkmark.circle")
        }
    }
}

struct TimeSubDaysView: View {
    var body: some View {
        SafetyPage("Substitutes' days", closed: "A substitute's days are confirmed by the campus office or Human Resources.", load: { () async throws -> TimeScreens.SubDays? in
            let s = TimeScreens.SubDays(json: try await timeRead(.sub_days_app))
            return s.allowed ? s : nil
        }) { s, ask in
            Section {
                if s.waiting.isEmpty { Text("Every day is confirmed.").foregroundStyle(.secondary) }
                ForEach(s.waiting) { d in
                    VStack(alignment: .leading, spacing: 4) {
                        TimeRow(title: "\(d.name), \(HRScreens.day(d.day))", more: d.words)
                        Button("Worked") { ask(SafetyAction(TimeScreens.workedForm(d))) }.buttonStyle(.borderless)
                        Button("Something else") { ask(SafetyAction(TimeScreens.otherDayForm(d))) }.buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("Days to confirm for pay")
            } footer: {
                Text("A confirmed day goes to payroll at the substitute's daily rate.")
            }
            if !s.confirmed.isEmpty {
                Section("Confirmed in the last 30 days") {
                    ForEach(s.confirmed) { d in
                        VStack(alignment: .leading, spacing: 4) {
                            TimeRow(title: d.name, more: d.words)
                            Button("Undo") { ask(SafetyAction(TimeScreens.undoDayForm(d))) }.buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Jobs and shifts (Human Resources)

struct TimeJobsView: View {
    @State private var tab = TimeScreens.tabs[0]
    @State private var finding = false

    var body: some View {
        SafetyPage("Jobs and shifts", closed: "Jobs and shifts is for Human Resources staff. Your own extra duty is under My HR, and your team's is on My team.",
                   load: { () async throws -> TimeScreens.JobsScreen? in
            let s = TimeScreens.JobsScreen(json: try await timeRead(.hr_jobs_app))
            return s.allowed ? s : nil
        }) { s, ask in
            Section {
                LabeledContent("Extra duty waiting", value: "\(s.waiting)").foregroundStyle(s.waiting > 0 ? Color.orange : Color.primary)
                LabeledContent("Comp time held", value: "\(HRScreens.hours(s.compHeld)) hours")
                LabeledContent("Time records to sign or confirm", value: "\(s.recordsOut)")
                LabeledContent("Charges to correct", value: "\(s.toCorrect)").foregroundStyle(s.toCorrect > 0 ? Color.red : Color.primary)
                Picker("Show", selection: $tab) {
                    ForEach(TimeScreens.tabs, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
            }
            switch tab {
            case "Accounts": accounts(s)
            case "Shifts": shifts(s, ask)
            case "Places and badges": placesAndBadges(s, ask)
            case "Comp time": comp(s, ask)
            case "Grant time": grants(s, ask)
            default: extraDuty(s, ask)
            }
        }
    }

    @ViewBuilder private func extraDuty(_ s: TimeScreens.JobsScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section("Extra duty and second jobs") {
            if s.jobs.isEmpty { Text("No extra duty or second jobs.").foregroundStyle(.secondary) }
            ForEach(s.jobs) { j in TimeJobRow(job: j, ask: ask) }
            if s.mayJobs {
                Button("Add extra duty or a second job") {
                    ask(SafetyAction(TimeScreens.askForm(people: s.people, person: nil, accounts: s.accounts, hr: true, campuses: s.campuses, today: timeToday())))
                }
            }
        }
    }

    @ViewBuilder private func accounts(_ s: TimeScreens.JobsScreen) -> some View {
        Section {
            if s.splits.isEmpty { Text("Everyone is charged to their position's account.").foregroundStyle(.secondary) }
            ForEach(s.splits) { x in
                TimeRow(title: x.name, status: x.accounts, more: ["From \(HRScreens.day(x.starts))", x.note].compactMap { $0 }.joined(separator: " · "))
            }
        } header: {
            Text("Where regular pay is charged")
        } footer: {
            Text(TimeScreens.moneyOnWebsite)
        }
    }

    @ViewBuilder private func shifts(_ s: TimeScreens.JobsScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            if s.shifts.isEmpty { Text("No shifts yet.").foregroundStyle(.secondary) }
            ForEach(s.shifts) { w in
                VStack(alignment: .leading, spacing: 4) {
                    TimeRow(title: w.who, status: "\(w.days), \(w.hours)", more: w.datesWords)
                    if s.mayJobs && w.ends == nil {
                        Button("End it") { ask(SafetyAction(TimeScreens.endShiftForm(w))) }.buttonStyle(.borderless)
                    }
                }
            }
            if s.mayJobs {
                Button("Add a shift") { ask(SafetyAction(TimeScreens.shiftForm(clockers: s.clockers, positions: s.positions, today: timeToday()))) }
            }
        } header: {
            Text("Shifts")
        } footer: {
            Text("A shift says when someone is expected. Late, early and missed punches show to their supervisor. Pay always follows the punches.")
        }
    }

    @ViewBuilder private func placesAndBadges(_ s: TimeScreens.JobsScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section { Text(s.placesWords).font(.footnote).foregroundStyle(.secondary) }
        Section {
            if s.places.isEmpty { Text("No places yet. Until there is one, nothing is compared.").foregroundStyle(.secondary) }
            ForEach(s.places) { p in
                VStack(alignment: .leading, spacing: 4) {
                    TimeRow(title: p.name, more: "Within \(p.radius) meters")
                    if s.mayJobs {
                        Button("Remove") { ask(SafetyAction(TimeScreens.removePlaceForm(p))) }.buttonStyle(.borderless)
                    }
                }
            }
            if s.mayJobs {
                Button("Add a place") { ask(SafetyAction(TimeScreens.placeForm(campuses: s.campuses, here: nil))) }
                Button {
                    Task {
                        finding = true
                        let here = await PhonePlace.shared.now()
                        finding = false
                        ask(SafetyAction(TimeScreens.placeForm(campuses: s.campuses, here: here)))
                    }
                } label: {
                    if finding { ProgressView() } else { Label("Add where I'm standing", systemImage: "location") }
                }
                .disabled(finding)
            }
        } header: {
            Text("Places")
        } footer: {
            Text("Only the place's name and whether the phone was there are kept. The phone's own location is not.")
        }
        Section {
            if s.badges.isEmpty { Text("No badges yet.").foregroundStyle(.secondary) }
            ForEach(s.badges) { b in
                VStack(alignment: .leading, spacing: 4) {
                    TimeRow(title: b.name, more: "Made \(HRScreens.moment(b.madeAt))")
                    if s.mayJobs {
                        Button("Stop it") { ask(SafetyAction(TimeScreens.stopBadgeForm(b))) }.buttonStyle(.borderless)
                    }
                }
            }
            if s.mayJobs {
                NavigationLink("Make a badge") { TimeBadgeView(people: s.clockers) }
            }
        } header: {
            Text("Badges")
        } footer: {
            Text("A badge holds a random code, not the employee number. A new one stops the old one, so a lost badge is replaced here.")
        }
    }

    @ViewBuilder private func comp(_ s: TimeScreens.JobsScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section { Text(s.compWords).font(.footnote).foregroundStyle(.secondary) }
        if !s.payoutsWaiting.isEmpty {
            Section {
                ForEach(s.payoutsWaiting) { p in TimeRow(title: p.name, status: "Waiting for approval", more: p.words, tone: "warn") }
            } header: {
                Text("Payouts to approve")
            } footer: {
                Text(TimeScreens.moneyOnWebsite)
            }
        }
        Section {
            if s.comp.isEmpty { Text("No agreements yet.").foregroundStyle(.secondary) }
            ForEach(s.comp) { c in
                VStack(alignment: .leading, spacing: 4) {
                    TimeRow(title: c.name, status: "\(HRScreens.hours(c.balance)) hours", more: c.agreementWords)
                    if s.mayComp {
                        Button("Correct the hours") { ask(SafetyAction(TimeScreens.correctCompForm(c))) }.buttonStyle(.borderless)
                        if c.agreedOn != nil {
                            Button("End the agreement") { ask(SafetyAction(TimeScreens.endAgreementForm(c))) }.buttonStyle(.borderless)
                        }
                    }
                }
            }
            if s.mayComp {
                Button("Record an agreement") { ask(SafetyAction(TimeScreens.agreementForm(clockers: s.clockers, today: timeToday()))) }
            }
        } header: {
            Text("Comp time")
        } footer: {
            Text("Paying out comp time is done on the website.")
        }
    }

    @ViewBuilder private func grants(_ s: TimeScreens.JobsScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            if s.grantRecords.isEmpty { Text("No records yet.").foregroundStyle(.secondary) }
            ForEach(s.grantRecords) { g in
                VStack(alignment: .leading, spacing: 4) {
                    TimeRow(title: "\(g.name): \(g.periodWords)", status: g.statusWords, more: g.linesWords, tone: g.tone)
                    if g.needsCorrecting && s.mayGrants {
                        Button("Charge corrected") { ask(SafetyAction(TimeScreens.chargeCorrectedForm(g))) }.buttonStyle(.borderless)
                    }
                }
            }
            if s.mayGrants {
                Button("Draft records for a period") { ask(SafetyAction(TimeScreens.draftRecordsForm())) }
            }
        } header: {
            Text("Grant time records")
        } footer: {
            Text("Pay charged to a federal grant has to rest on records of the work that was done; a planned split alone isn't enough (2 CFR 200.430(g)). Each person corrects and signs their own, and their supervisor confirms it.")
        }
    }
}

/// Makes a badge and shows it once, to print or share (make_time_badge).
private struct TimeBadgeView: View {
    let people: [HRScreens.Option]
    @State private var person = ""
    @State private var badge: TimeScreens.NewBadge?
    @State private var picture: UIImage?
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            if let badge {
                Section {
                    if let picture {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 340)
                            .accessibilityLabel("Time badge for \(badge.name)")
                        ShareLink(item: Image(uiImage: picture), preview: SharePreview("Time badge", image: Image(uiImage: picture))) {
                            Label("Print or share it", systemImage: "printer")
                        }
                    } else {
                        Text(badge.code).font(.title3.weight(.semibold))
                    }
                } footer: {
                    Text("The code is shown only now. Any badge \(badge.name) had stops working.")
                }
            } else {
                Section {
                    Picker("Who", selection: $person) {
                        Text("Choose").tag("")
                        ForEach(people) { p in Text(p.label).tag(p.value) }
                    }
                    Button {
                        Task { await make() }
                    } label: {
                        if working { ProgressView() } else { Text("Make the badge") }
                    }
                    .disabled(working || person.isEmpty)
                } footer: {
                    Text("Making a new badge stops the one this person has now.")
                }
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
        }
        .glassList()
        .navigationTitle("Time badge")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func make() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.make_time_badge, .object(["p_person": .string(person)]))
            guard let made = TimeScreens.NewBadge(json: reply) else {
                problem = HRScreens.refusal(reply) ?? "The badge couldn't be made. Try again."
                return
            }
            problem = nil
            picture = Self.picture(of: made)
            badge = made
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The name over a Code 128 barcode, which a kiosk's scanner types as the badge's code. White paper in any mode.
    private static func picture(of badge: TimeScreens.NewBadge) -> UIImage? {
        let filter = CIFilter.code128BarcodeGenerator()
        filter.message = Data(badge.code.utf8)
        filter.quietSpace = 10
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 4, y: 5)),
              let bars = CIContext().createCGImage(output, from: output.extent) else { return nil }
        let size = CGSize(width: 1012, height: 638)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let name = NSAttributedString(string: badge.name, attributes: [.font: UIFont.boldSystemFont(ofSize: 64), .foregroundColor: UIColor.black])
            name.draw(in: CGRect(x: 50, y: 50, width: size.width - 100, height: 90))
            let width = min(CGFloat(bars.width), size.width - 60)
            UIImage(cgImage: bars).draw(in: CGRect(x: (size.width - width) / 2, y: 190, width: width, height: 260))
            let code = NSAttributedString(string: badge.code, attributes: [.font: UIFont.systemFont(ofSize: 48), .foregroundColor: UIColor.black, .kern: 6])
            let wide = code.size().width
            code.draw(at: CGPoint(x: (size.width - wide) / 2, y: 490))
        }
    }
}

// MARK: - The kiosk

/// A shared iPhone or iPad by the door: a scanned badge, or an employee ID and a PIN. Someone with a second job is
/// asked which one. With no connection, the punch is kept in the Keychain and sent when the connection is back.
struct TimeKioskView: View {
    @State private var screen: HRScreens.KioskScreen?
    @State private var problem: String?
    @State private var clock = ""
    @State private var key = ""
    @State private var entry = ""
    @State private var pin = ""
    @State private var said: String?
    @State private var saidOK = true
    @State private var working = false
    @State private var kept = 0
    /// Someone the kiosk is asking which job, or whose punch is in or out while there is no connection.
    @State private var visitor: TimeScreens.Visitor?
    @State private var question = ""
    @State private var choices: [TimeScreens.KioskChoice] = []
    @State private var offline = false
    @FocusState private var focus: Box?

    private enum Box: Hashable { case entry, pin }

    var body: some View {
        Form {
            if let screen, screen.allowed {
                if screen.clocks.isEmpty {
                    Section { Text("Register a kiosk in Time › Time clocks first.").foregroundStyle(.secondary) }
                } else {
                    setUp(screen)
                    if let visitor {
                        choose(visitor)
                    } else {
                        ask
                    }
                    if let said {
                        Section {
                            Label(said, systemImage: saidOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .font(.title3)
                                .foregroundStyle(saidOK ? Color.green : Color.orange)
                        }
                    }
                    if let words = TimeScreens.keptWords(kept) {
                        Section { Label(words, systemImage: "tray.full").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
            } else if let screen {
                Section { Text(screen.reason ?? "The kiosk is set up by Human Resources. Clock in or out from My HR.").foregroundStyle(.secondary) }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            } else {
                Section { ProgressView("Loading the kiosk") }
            }
        }
        .glassList()
        .navigationTitle("Kiosk")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
            // Punches kept without a connection go out on their own once there is one.
            while !Task.isCancelled {
                await send()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func setUp(_ screen: HRScreens.KioskScreen) -> some View {
        Section {
            Picker("Kiosk", selection: $clock) {
                ForEach(screen.clocks) { c in Text(c.name).tag(c.id) }
            }
            SecureField("Kiosk key, from HR", text: $key)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            if let hint = screen.clocks.first(where: { $0.id == clock })?.demoHint {
                Text(hint).font(.footnote).foregroundStyle(.secondary)
            }
        } footer: {
            Text("Put this screen on a shared device by the door. It doesn't keep the key. A punch made with no connection is kept in this device's Keychain until it's sent.")
        }
    }

    private var ask: some View {
        Section {
            TextField("Badge or employee ID", text: $entry)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focus, equals: .entry)
                .onSubmit { scanned() }
            SecureField("PIN", text: $pin)
                .keyboardType(.numberPad)
                .focused($focus, equals: .pin)
            Button {
                Task { await punch(nil) }
            } label: {
                if working { ProgressView() } else { Text("Clock in or out").font(.title3.weight(.semibold)) }
            }
            .disabled(working || key.isEmpty || TimeScreens.Visitor(entry: entry, pin: pin) == nil)
        } footer: {
            Text("Scan a badge, or enter your employee ID and PIN. The kiosk knows whether you are clocking in or out.")
        }
    }

    private func choose(_ who: TimeScreens.Visitor) -> some View {
        Section {
            ForEach(choices) { choice in
                Button {
                    Task {
                        if offline { keep(who, choice) } else { await punch(choice) }
                    }
                } label: {
                    Text(choice.label).font(.title3.weight(.semibold))
                }
                .disabled(working)
            }
            Button("Cancel", role: .cancel) { reset() }
        } header: {
            Text(question)
        }
    }

    /// A badge scanner types the code and presses return. An employee ID goes on to the PIN.
    private func scanned() {
        if TimeScreens.Visitor(entry: entry, pin: pin) != nil, !key.isEmpty {
            Task { await punch(nil) }
        } else {
            focus = .pin
        }
    }

    private func load() async {
        kept = KioskKeep.all().count
        do {
            let s = HRScreens.KioskScreen(json: try await timeRead(.hr_app_kiosk))
            screen = s
            if clock.isEmpty, let first = s.clocks.first { clock = first.id }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func punch(_ choice: TimeScreens.KioskChoice?) async {
        guard let who = visitor ?? TimeScreens.Visitor(entry: entry, pin: pin),
              let args = TimeScreens.kioskArgs(clock: clock, key: key, who: who, choice: choice) else { return }
        working = true
        defer { working = false }
        do {
            switch TimeScreens.kioskAnswer(try await Backend.shared.call(.kiosk_punch, args)) {
            case let .done(words): say(words, true)
            case let .refused(words): say(words, false)
            case let .needsPIN(words):
                said = words
                saidOK = false
                visitor = nil
                focus = .pin
            case let .choose(words, offered):
                said = nil
                offline = false
                question = words
                choices = offered
                visitor = who
            }
        } catch {
            guard Outbox.isOffline(error) else {
                say(Assistant.message(error), false)
                return
            }
            // With no connection the kiosk can't tell whether they are in or out, so it asks, and keeps the punch.
            said = nil
            offline = true
            question = "No connection right now"
            choices = TimeScreens.offlineChoices
            visitor = who
        }
    }

    private func keep(_ who: TimeScreens.Visitor, _ choice: TimeScreens.KioskChoice) {
        let now = Date()
        if KioskKeep.add(TimeScreens.KeptPunch(clock: clock, at: now, kind: choice.kind, who: who)) {
            say("\(choice.kind == "In" ? "Clocked in" : "Clocked out") at \(now.formatted(date: .omitted, time: .shortened)). Kept on this device until the connection is back.", true)
        } else {
            say("This device couldn't keep the punch. Tell your supervisor the time.", false)
        }
        kept = KioskKeep.all().count
    }

    private func send() async {
        guard let args = TimeScreens.syncArgs(clock: clock, key: key, now: Date(), punches: KioskKeep.all()) else { return }
        guard let reply = try? await Backend.shared.call(.kiosk_sync, args) else { return }
        let result = TimeScreens.synced(reply)
        KioskKeep.remove(result.answered)
        kept = KioskKeep.all().count
        if visitor == nil, let words = result.words {
            said = words
            saidOK = result.ok
        }
    }

    private func say(_ words: String, _ ok: Bool) {
        said = words
        saidOK = ok
        reset()
    }

    private func reset() {
        visitor = nil
        choices = []
        offline = false
        entry = ""
        pin = ""
        focus = .entry
    }
}
