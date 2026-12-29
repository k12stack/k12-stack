import K12StackCore
import SwiftUI

// The Elevate Stack's website screens on the phone (0292): Overview, Command center, Visits, Calendar, Growth plan,
// Resources, Student growth, Calibration, Instruction, Frameworks, Assignments, Incentive allotment, Reports and Rules,
// rebuilt for the phone. Each reads the same server function the website reads, which returns only what the person
// sees there: an appraiser their own people, a teacher their own appraisal and plan, the office stages and dates. Every
// change is the stack's own function, read back in a form first, and checked again on the server. An appraisal is a
// confidential personnel record (Educ. Code 21.355), so these screens stay off the app switcher's snapshot. Nothing here
// scores or ranks anyone, no student is named, and none of it is offered to Siri, Spotlight or a widget. The Teacher
// Incentive Allotment is shown here and changed on the website; so is approving a framework.

// MARK: - Shared pieces

private func elTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

/// The phone's own entry for an Elevate screen, as 0292 registers it.
private func elScreen(_ name: String) -> AppArea.Screen {
    let known: [String: (String, String)] = [
        "Overview": ("Elevate overview", "rectangle.3.group"), "Command center": ("Command center", "person.3.sequence"),
        "Visits": ("Visits", "eye"), "Calendar": ("Appraisal calendar", "calendar"), "Growth plan": ("Growth plan", "leaf"),
        "Resources": ("Learning resources", "books.vertical"), "Student growth": ("Student growth measures", "chart.line.uptrend.xyaxis"),
        "Calibration": ("Calibration", "scope"), "Instruction": ("Instruction", "graduationcap"), "Frameworks": ("Frameworks", "square.stack.3d.up"),
        "Assignments": ("Assignments", "person.2.badge.gearshape"), "Incentive allotment": ("Incentive allotment", "rosette"),
        "Reports": ("Reports", "doc.text.magnifyingglass"), "Rules": ("What the rules ask", "books.vertical.fill"),
    ]
    let entry = known[name] ?? (name, "rectangle.3.group")
    return AppArea.Screen(stack: "elevate", screen: name, title: entry.0, symbol: entry.1)
}

/// A day the server sent ("2026-12-15"), as a date on the phone's calendar.
private func elDate(_ iso: String?) -> Date? {
    guard let iso, iso.count >= 10 else { return nil }
    let format = DateFormatter()
    format.calendar = Calendar(identifier: .gregorian)
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = .current
    format.dateFormat = "yyyy-MM-dd"
    return format.date(from: String(iso.prefix(10)))
}

private struct ElProblemRow: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
    }
}

private struct ElDoneSection: View {
    let text: String?

    var body: some View {
        if let text {
            Section {
                Label(text, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.green)
                    .symbolEffect(.bounce, value: text)
            }
        }
    }
}

private struct ElSampleNote: View {
    let sample: Bool

    var body: some View {
        if sample {
            Text("Sample data").font(.caption).foregroundStyle(Color.orange)
        }
    }
}

/// A line of words under a heading, small and secondary.
private struct ElSmall: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text).font(.footnote).foregroundStyle(.secondary)
    }
}

/// A rule behind a date or a screen: its words, and where it comes from.
private struct ElRuleRow: View {
    let rule: ElevateScreens.Rule

    var body: some View {
        DisclosureGroup {
            if !rule.says.isEmpty { Text(rule.says).font(.callout) }
            if let note = rule.note { ElSmall(note) }
            if let url = rule.url {
                Link(rule.citation.isEmpty ? "The source" : rule.citation, destination: url).font(.footnote)
            } else if !rule.citation.isEmpty {
                ElSmall(rule.citation)
            }
        } label: {
            Text(rule.title.isEmpty ? rule.citation : rule.title)
        }
    }
}

/// A count that opens the Elevate screen behind it.
private struct ElCountLink: View {
    let screen: String
    let label: String
    let value: String
    var tone = ""

    var body: some View {
        NavigationLink(value: Route.screen(elScreen(screen))) {
            LabeledContent(label) {
                Text(value).foregroundStyle(tone.isEmpty ? Color.primary : elTone(tone))
            }
        }
    }
}

// MARK: - One form for every change

private struct ElChoice: Identifiable, Hashable {
    let id: String
    let label: String
}

private enum ElField: Identifiable {
    case text(String, String)
    case long(String, String)
    case number(String, String)
    case pick(String, String, [ElChoice])
    case day(String, String)
    case maybeDay(String, String)
    case moment(String, String)

    var key: String {
        switch self {
        case let .text(key, _), let .long(key, _), let .number(key, _), let .pick(key, _, _), let .day(key, _),
             let .maybeDay(key, _), let .moment(key, _):
            return key
        }
    }

    var id: String { key }
}

/// What the person has filled in.
private struct ElValues {
    var texts: [String: String] = [:]
    var dates: [String: Date] = [:]
    var setDates: Set<String> = []

    func text(_ key: String) -> String { texts[key] ?? "" }
    func date(_ key: String) -> Date { dates[key] ?? Date() }
    func maybeDate(_ key: String) -> Date? { setDates.contains(key) ? (dates[key] ?? Date()) : nil }
}

/// A change to make: the form, the stack's own function, and what the phone says when it is done.
private struct ElSheet: Identifiable {
    let id = UUID()
    var title: String
    var intro: String?
    var fields: [ElField]
    var start = ElValues()
    var submit: String
    var footer: String?
    var call: ServerCall
    var check: (ElValues) -> String?
    var build: (ElValues) -> JSONValue?
    var said: String
}

private struct ElFormSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let sheet: ElSheet
    let done: @MainActor (String) -> Void

    @State private var values: ElValues
    @State private var problem: String?
    @State private var working = false

    init(sheet: ElSheet, done: @escaping @MainActor (String) -> Void) {
        self.sheet = sheet
        self.done = done
        _values = State(initialValue: sheet.start)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let intro = sheet.intro {
                    Section { ElSmall(intro) }
                }
                Section {
                    ForEach(sheet.fields) { field in
                        row(field)
                    }
                } footer: {
                    if let footer = sheet.footer { Text(footer) }
                }
                if let problem {
                    Section { ElProblemRow(text: problem) }
                }
                Section {
                    Button {
                        Task { await send() }
                    } label: {
                        if working { ProgressView() } else { Text(sheet.submit).fontWeight(.semibold) }
                    }
                    .disabled(working)
                } footer: {
                    Text("K12 Stack checks it again before anything changes.")
                }
            }
            .privacySensitive()
            .navigationTitle(sheet.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    @ViewBuilder private func row(_ field: ElField) -> some View {
        switch field {
        case let .text(key, label):
            TextField(label, text: text(key))
        case let .long(key, label):
            TextField(label, text: text(key), axis: .vertical).lineLimit(3...10)
        case let .number(key, label):
            TextField(label, text: text(key)).keyboardType(.decimalPad)
        case let .pick(key, label, choices):
            Picker(label, selection: text(key)) {
                if !choices.contains(where: { $0.id.isEmpty }) {
                    Text("Choose one").tag("")
                }
                ForEach(choices) { choice in
                    Text(choice.label).tag(choice.id)
                }
            }
        case let .day(key, label):
            DatePicker(label, selection: date(key), displayedComponents: .date)
        case let .maybeDay(key, label):
            Toggle(label, isOn: isSet(key))
            if values.setDates.contains(key) {
                DatePicker(label, selection: date(key), displayedComponents: .date)
            }
        case let .moment(key, label):
            DatePicker(label, selection: date(key))
        }
    }

    private func text(_ key: String) -> Binding<String> {
        Binding(get: { values.texts[key] ?? "" }, set: { values.texts[key] = $0 })
    }

    private func date(_ key: String) -> Binding<Date> {
        Binding(get: { values.dates[key] ?? Date() }, set: { values.dates[key] = $0 })
    }

    private func isSet(_ key: String) -> Binding<Bool> {
        Binding(get: { values.setDates.contains(key) }, set: { on in
            if on { values.setDates.insert(key) } else { values.setDates.remove(key) }
        })
    }

    private func send() async {
        if let first = sheet.check(values) {
            problem = first
            return
        }
        guard let args = sheet.build(values) else {
            problem = String(localized: "Fill in what is missing.")
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(sheet.call, args)
        if problem == nil {
            done(sheet.said)
            dismiss()
        }
    }
}

/// A one-tap change, read back before it is made.
private struct ElConfirm: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var button: String
    var call: ServerCall
    var args: JSONValue
    var said: String
}

private struct ElConfirming: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var confirm: ElConfirm?
    let finished: @MainActor (String?, String?) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(confirm?.title ?? "", isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } }),
                                   titleVisibility: .visible, presenting: confirm) { item in
            Button(item.button) {
                Task { @MainActor in
                    let problem = await model.act(item.call, item.args)
                    finished(problem == nil ? item.said : nil, problem)
                }
            }
            Button("Not yet", role: .cancel) {}
        } message: { item in
            Text(item.message)
        }
    }
}

// MARK: - Overview

struct ElevateOverviewView: View {
    @State private var overview: ElevateScreens.Overview?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let overview, overview.allowed {
                    content(overview)
                } else if let overview {
                    Section { Text(overview.reason ?? "Nothing here is yours to see with this role.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading Elevate") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Elevate")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ o: ElevateScreens.Overview) -> some View {
        Section {
            if let name = o.name { Text(name).font(.headline) }
            if !o.roles.isEmpty { ElSmall("What needs you, as \(o.partWords.lowercased()).") }
            ElSmall(o.cycleWords)
        }
        WhoIsNextSection(next: o.next)
        if let e = o.employee {
            Section {
                NavigationLink(value: Route.myAppraisal(e.evaluationID)) {
                    LabeledContent("My appraisal", value: e.evaluationStatus ?? "None open")
                }
                if let framework = e.framework, let appraiser = e.appraiser {
                    ElSmall("\(framework), with \(appraiser)")
                }
                ElCountLink(screen: "Visits", label: "Feedback to answer", value: "\(e.toAnswer.count)", tone: e.toAnswer.isEmpty ? "" : "warn")
                ElCountLink(screen: "Growth plan", label: "Growth plan steps", value: "\(e.planOpen)", tone: e.planDue > 0 ? "warn" : "")
                if e.planDue > 0 { ElSmall("\(e.planDue) due within two weeks.") }
                LabeledContent("My coach", value: e.coaches.isEmpty ? "None" : e.coaches.joined(separator: ", "))
                if !e.coaches.isEmpty { ElSmall(o.coachWords) }
            } header: {
                Text("Being appraised")
            }
            Section {
                if e.todo.isEmpty {
                    Text("Nothing is waiting on you. Your appraiser and the dates are under My appraisal.").foregroundStyle(.secondary)
                }
                ForEach(e.todo) { step in
                    stepLink(step, mine: true)
                }
            } header: {
                Text("What is mine to do")
            }
        }
        if let a = o.appraiser {
            Section {
                ElCountLink(screen: "Command center", label: "People I appraise", value: "\(a.people)")
                ElCountLink(screen: "Calendar", label: "Overdue steps", value: "\(a.overdue)", tone: a.overdue > 0 ? "bad" : "")
                ElCountLink(screen: "Calendar", label: "Due soon", value: "\(a.dueSoon)", tone: a.dueSoon > 0 ? "warn" : "")
                ElCountLink(screen: "Visits", label: "Draft visits", value: "\(a.drafts)", tone: a.draftsLate > 0 ? "bad" : "")
                if a.draftsLate > 0 { ElSmall("\(a.draftsLate) past the \(o.targetDays)-day district target.") }
                ElCountLink(screen: "Command center", label: "Waiting on acknowledgment", value: "\(a.awaitingAck)")
            } header: {
                Text("Appraiser")
            }
            Section {
                if a.queue.isEmpty {
                    Text("Nothing is overdue or due soon in the appraisals you do.").foregroundStyle(.secondary)
                }
                ForEach(a.queue) { step in
                    stepLink(step, mine: false)
                }
            } header: {
                Text("Do next")
            }
        }
        if let teachers = o.coach {
            Section {
                if teachers.isEmpty {
                    Text("No one is assigned to you for coaching today.").foregroundStyle(.secondary)
                }
                ForEach(teachers) { t in
                    NavigationLink {
                        ElevateGrowthPlanView(employee: t.employeeID)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(t.employee).font(.subheadline.weight(.semibold))
                            if let focus = t.focus { ElSmall(focus) }
                            Text(t.lastVisitWords).font(.footnote).foregroundStyle(t.lastVisit == nil ? Color.orange : Color.secondary)
                            if t.planOpen > 0 { ElSmall("\(t.planOpen) growth plan steps open") }
                            if t.drafts > 0 { ElSmall("\(t.drafts) draft visits") }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Coach")
            } footer: {
                Text("Longest since a visit first. \(o.coachingWords) Record a coaching visit under Visits.")
            }
        }
        if let l = o.lead {
            Section {
                ElCountLink(screen: "Command center", label: "Appraisals this cycle", value: "\(l.total)")
                if !l.byStatus.isEmpty { ElSmall(ElevateScreens.Count.words(l.byStatus)) }
                ElCountLink(screen: "Calendar", label: "Overdue steps", value: "\(l.overdue)", tone: l.overdue > 0 ? "bad" : "")
                ElCountLink(screen: "Instruction", label: "Visits shared, last 30 days", value: "\(l.visitsShared30)")
                ForEach(l.byAppraiser) { x in
                    LabeledContent {
                        Text(x.overdue > 0 ? "\(x.overdue) overdue" : "None overdue").foregroundStyle(x.overdue > 0 ? Color.red : Color.green)
                    } label: {
                        Text(x.mine ? "\(x.appraiser) (you)" : x.appraiser)
                        Text("\(x.appraisals) appraisals")
                    }
                }
            } header: {
                Text("Campus leader: \(l.campuses.joined(separator: ", "))")
            }
        }
        if let campuses = o.instruction {
            Section {
                ForEach(campuses) { c in
                    NavigationLink(value: Route.screen(elScreen("Instruction"))) {
                        LabeledContent {
                            Text("\(c.appraisals)")
                        } label: {
                            Text(c.campus)
                            Text("\(c.visitsShared30) visits shared in the last 30 days")
                        }
                    }
                }
            } header: {
                Text("Instruction")
            } footer: {
                Text("Campuses as groups; no one is named or ranked.")
            }
        }
        if let f = o.office {
            Section {
                ElCountLink(screen: "Assignments", label: "Appraisals this cycle", value: "\(f.total)")
                if !f.byStatus.isEmpty { ElSmall(ElevateScreens.Count.words(f.byStatus)) }
                ElCountLink(screen: "Calendar", label: "Appraisals with an overdue step", value: "\(f.appraisalsOverdue)", tone: f.appraisalsOverdue > 0 ? "bad" : "")
                ElSmall("\(f.overdueSteps) steps in all.")
                ElCountLink(screen: "Assignments", label: "Coaching assignments", value: "\(f.coaching)")
                if f.needs.isEmpty {
                    Text("Nothing is waiting on the office.").foregroundStyle(.secondary)
                }
                ForEach(f.needs) { need in
                    ElCountLink(screen: need.screen, label: need.what, value: "\(need.count)", tone: "warn")
                }
            } header: {
                Text("Educator Effectiveness office")
            } footer: {
                Text("The office tracks each appraisal's stage and dates, not its content (Educ. Code 21.355).")
            }
        }
        if o.roles.isEmpty {
            Section {
                NavigationLink(value: Route.screen(elScreen("Resources"))) { Label("Resources: professional learning, filed by dimension", systemImage: "books.vertical") }
                NavigationLink(value: Route.screen(elScreen("Rules"))) { Label("Rules: where each rule comes from", systemImage: "books.vertical.fill") }
            } header: {
                Text("Where to go")
            }
        }
        Section {
            ElSmall("Elevate scores no one: no overall number, no ranking of teachers or campuses. A rating is the appraiser's judgment, with its reason and evidence.")
        }
    }

    @ViewBuilder private func stepLink(_ step: ElevateScreens.Step, mine: Bool) -> some View {
        let label = VStack(alignment: .leading, spacing: 3) {
            Text(step.what)
            if let employee = step.employee { ElSmall(employee) }
            Text(step.dueWords).font(.footnote).foregroundStyle(elTone(ElevateScreens.statusTone(step.status)))
        }
        .accessibilityElement(children: .combine)
        if let observation = step.observation {
            NavigationLink(value: Route.visitFeedback(observation)) { label }
        } else if let evaluation = step.evaluation {
            NavigationLink(value: mine ? Route.myAppraisal(evaluation) : Route.appraisal(evaluation)) { label }
        } else {
            label
        }
    }

    private func load() async {
        do {
            overview = ElevateScreens.Overview(json: try await Backend.shared.call(.elevate_home, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Command center

struct ElevateCommandCenterView: View {
    @State private var center: ElevateScreens.CommandCenter?
    @State private var problem: String?
    @State private var filter = ElevateScreens.CommandCenter.Filter.everyone

    var body: some View {
        List {
            GlassRows {
                if let center, center.allowed {
                    content(center)
                } else if let center {
                    Section {
                        Text(center.reason).foregroundStyle(.secondary)
                        NavigationLink(value: Route.myAppraisal(nil)) { Text("My appraisal") }
                    }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the people you appraise") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Command center")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ c: ElevateScreens.CommandCenter) -> some View {
        Section {
            ElSmall("The people you appraise in open cycles, with what needs you first at the top.")
            NavigationLink(value: Route.screen(elScreen("Visits"))) { Label("Record a visit, or open my visits", systemImage: "eye") }
        }
        WhoIsNextSection(next: c.next)
        Section {
            ForEach(ElevateScreens.CommandCenter.Filter.allCases) { f in
                Button {
                    withAnimation { filter = f }
                } label: {
                    LabeledContent {
                        Text("\(c.count(f))")
                    } label: {
                        Label(f.title, systemImage: filter == f ? "checkmark.circle.fill" : "circle")
                    }
                }
                .foregroundStyle(Color.primary)
            }
        } header: {
            Text("Show")
        } footer: {
            Text("The district aims to share feedback within \(c.targetDays) days of a visit. That is a district target, not a statutory date.")
        }
        Section {
            let rows = c.filtered(filter)
            if rows.isEmpty {
                Text(filter == .everyone ? "You are not assigned to appraise anyone in an open cycle." : "No one matches.").foregroundStyle(.secondary)
            }
            ForEach(rows) { r in
                NavigationLink(value: Route.appraisal(r.id)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(r.employee).font(.subheadline.weight(.semibold))
                        let place = [r.roleLabel, r.campus].compactMap { $0 }.joined(separator: ", ")
                        if !place.isEmpty { ElSmall(place) }
                        Text(r.status).font(.footnote).foregroundStyle(elTone(ElevateScreens.stageTone(r.status)))
                        Text(r.next).font(.footnote)
                        if let at = r.nextConference { ElSmall("Conference \(ElevateScreens.whenWords(at))") }
                        ElSmall("Visits: \(r.visitWords). Rated \(r.rated) of \(r.dimensions).")
                        if r.drafts > 0 {
                            Text(ElevateScreens.plural(r.drafts, "draft", "drafts")).font(.footnote).foregroundStyle(r.lateDrafts > 0 ? Color.red : Color.orange)
                        }
                        if let last = r.lastVisit { ElSmall("Last visit \(ElevateScreens.dayWords(last))") }
                        ElSampleNote(sample: r.sample)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text(filter == .everyone ? "My people" : filter.title)
        }
        if !c.upcoming.isEmpty {
            Section {
                ForEach(c.upcoming) { u in
                    NavigationLink(value: Route.appraisal(u.evaluation)) {
                        LabeledContent {
                            Text(ElevateScreens.whenWords(u.at))
                        } label: {
                            Text(u.kind)
                            Text(u.employee)
                        }
                    }
                }
            } header: {
                Text("Conferences ahead")
            }
        }
        if !c.workload.isEmpty {
            Section {
                ForEach(c.workload) { w in
                    LabeledContent {
                        Text("\(w.people)")
                    } label: {
                        Text(w.appraiser)
                        Text("\(w.summativeShared) summatives shared")
                    }
                }
            } header: {
                Text("How the work is spread at the campuses you lead")
            } footer: {
                Text("A count of work, to balance it. It measures no one.")
            }
        }
    }

    private func load() async {
        do {
            center = ElevateScreens.CommandCenter(json: try await Backend.shared.call(.elevate_command_center, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Visits

struct ElevateVisitsView: View {
    @Environment(AppModel.self) private var model
    @State private var visits: ElevateScreens.Visits?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?

    var body: some View {
        List {
            GlassRows {
                if let visits, visits.allowed {
                    content(visits)
                } else if let visits {
                    Section { Text(visits.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    // Without a signal the list does not load, and a walkthrough can still be written (0833)
                    if model.keptScreen(Walkthrough.kitKey) != nil {
                        Section {
                            NavigationLink(value: Route.walkthrough(nil)) { Label("Start a walkthrough", systemImage: "figure.walk") }
                        }
                    }
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading visits") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Visits")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ v: ElevateScreens.Visits) -> some View {
        Section {
            ElSmall("Walkthroughs, coaching visits and formal observations. Each says what it is for when it is made.")
            if v.mayRecord {
                NavigationLink(value: Route.walkthrough(nil)) { Label("Start a walkthrough", systemImage: "figure.walk") }
                Button {
                    sheet = newVisit(v)
                } label: {
                    Label("Record a visit", systemImage: "plus.circle")
                }
            }
        }
        WhoIsNextSection(next: v.next)
        ElDoneSection(text: done)
        if v.mayRecord || !v.recorded.isEmpty {
            Section {
                if v.recorded.isEmpty {
                    Text("You have not recorded a visit.").foregroundStyle(.secondary)
                }
                ForEach(v.recorded) { r in
                    NavigationLink(value: Route.visitFeedback(r.id)) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(r.employee).font(.subheadline.weight(.semibold))
                            ElSmall("\(r.kind), \(ElevateScreens.whenWords(r.startedAt))")
                            ElSmall(ElevateScreens.purposeWords(purpose: r.purpose, inAppraisal: r.inAppraisal))
                            Text(r.stateWords(target: v.targetDays)).font(.footnote)
                                .foregroundStyle(r.late(target: v.targetDays) ? Color.red : (r.isDraft ? Color.orange : Color.secondary))
                            ElSmall("\(ElevateScreens.plural(r.evidence, "piece", "pieces")) of evidence")
                            ElSampleNote(sample: r.sample)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Visits I recorded")
            } footer: {
                Text("The district aims to share feedback within \(v.targetDays) days. That is a district target, not a statutory date.")
            }
        }
        Section {
            if v.shared.isEmpty {
                Text("No visit has been shared with you.").foregroundStyle(.secondary)
            }
            ForEach(v.shared) { s in
                NavigationLink(value: Route.visitFeedback(s.id)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.kind).font(.subheadline.weight(.semibold))
                        ElSmall("\(ElevateScreens.whenWords(s.startedAt)), by \(s.observer)")
                        ElSmall(ElevateScreens.purposeWords(purpose: s.purpose, inAppraisal: s.inAppraisal))
                        if s.answered { ElSmall("You answered") }
                        ElSampleNote(sample: s.sample)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("Visits shared with me")
        }
        if !v.toAnswer.isEmpty {
            Section {
                ForEach(v.toAnswer) { s in
                    Button {
                        sheet = answer(s)
                    } label: {
                        Label("Answer the \(s.kind.lowercased()) by \(s.observer)", systemImage: "text.bubble")
                    }
                }
            } header: {
                Text("Answer a visit")
            } footer: {
                Text("An answer is kept exactly as written and is part of the record.")
            }
        }
    }

    private func newVisit(_ v: ElevateScreens.Visits) -> ElSheet {
        var start = ElValues()
        start.dates["started"] = Date()
        return ElSheet(
            title: String(localized: "Record a visit"),
            intro: String(localized: "A formal appraisal visit is recorded only by the assigned appraiser. A coaching visit is for growth and is kept apart from appraisal. It is saved as a draft only you can see."),
            fields: [.pick("employee", String(localized: "Who"), v.mayVisit.map { ElChoice(id: $0.id, label: $0.label) }),
                     .pick("purpose", String(localized: "What the visit is for"), ElevateScreens.visitPurposes.map { ElChoice(id: $0, label: $0) }),
                     .pick("kind", String(localized: "Kind of visit"), ElevateScreens.visitKinds.map { ElChoice(id: $0, label: $0) }),
                     .moment("started", String(localized: "When it began")),
                     .number("minutes", String(localized: "Minutes (optional)")),
                     .text("setting", String(localized: "Class and lesson (optional)"))],
            start: start,
            submit: String(localized: "Start the visit"),
            footer: String(localized: "What the visit is for cannot be changed afterwards. \(ElevateScreens.noNames)"),
            call: .elevate_observation_save,
            check: { x in
                ElevateScreens.Visits.newProblem(employee: x.text("employee"), purpose: x.text("purpose"), kind: x.text("kind"), minutes: x.text("minutes"))
            },
            build: { x in
                ElevateScreens.Visits.newArgs(employee: x.text("employee"), purpose: x.text("purpose"), kind: x.text("kind"),
                                              startedAt: x.date("started"), minutes: x.text("minutes"), setting: x.text("setting"))
            },
            said: String(localized: "Started. It is saved as a draft only you can see. Open it under Visits I recorded to finish the feedback."))
    }

    private func answer(_ s: ElevateScreens.Visits.Shared) -> ElSheet {
        ElSheet(
            title: String(localized: "Answer the visit"),
            intro: String(localized: "Your answer to the \(s.kind.lowercased()) by \(s.observer)."),
            fields: [.long("body", String(localized: "Your answer"))],
            submit: String(localized: "Save my answer"),
            footer: String(localized: "Kept exactly as written. \(ElevateScreens.noNames)"),
            call: .elevate_respond,
            check: { x in Appraisal.answerProblem(x.text("body")) },
            build: { x in ElevateScreens.Visits.answerArgs(visit: s.id, body: x.text("body")) },
            said: String(localized: "Saved as written."))
    }

    private func load() async {
        do {
            let next = ElevateScreens.Visits(json: try await Backend.shared.call(.elevate_observations, .object([:])))
            visits = next
            problem = nil
            // What a walkthrough needs where there is no signal, kept now while there is one
            if next.mayRecord { _ = try? await model.walkKit() }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Calendar

struct ElevateCalendarView: View {
    @State private var calendar: ElevateScreens.AppraisalCalendar?
    @State private var people: [ElevateScreens.Person] = []
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?

    var body: some View {
        List {
            GlassRows {
                if let calendar, calendar.allowed {
                    content(calendar)
                } else if let calendar {
                    Section { Text(calendar.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Counting the dates") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Appraisal calendar")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ c: ElevateScreens.AppraisalCalendar) -> some View {
        if let says = c.says {
            Section { ElSmall(says) }
        }
        WhoIsNextSection(next: c.next)
        ElDoneSection(text: done)
        if let problem {
            Section { ElProblemRow(text: problem) }
        }
        Section {
            if c.due.isEmpty {
                Text("Nothing is due in an open T-TESS appraisal.").foregroundStyle(.secondary)
            }
            ForEach(c.due) { d in
                NavigationLink(value: d.mine ? Route.myAppraisal(d.evaluation) : Route.appraisal(d.evaluation)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(d.what).font(.subheadline.weight(.semibold))
                        ElSmall("\(d.employee), appraised by \(d.appraiser)")
                        Text(d.dateWords).font(.footnote).foregroundStyle(elTone(ElevateScreens.statusTone(d.status)))
                        ElSmall(d.who)
                        if let citation = d.rule?.citation, !citation.isEmpty { ElSmall(citation) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("What is due")
        } footer: {
            Text("Counted on the district's instructional calendar. A late step is marked, never refused.")
        }
        if c.office {
            Section {
                ForEach(c.cycles) { cycle in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(cycle.name).font(.subheadline.weight(.semibold))
                        ElSmall("\(ElevateScreens.dayWords(cycle.starts)) to \(ElevateScreens.dayWords(cycle.ends))")
                        if let year = cycle.schoolYear {
                            ElSmall("Instructional calendar \(year): \(ElevateScreens.dayWords(cycle.firstInstruction)) to \(ElevateScreens.dayWords(cycle.lastInstruction))\(cycle.instructionDays.map { ", \($0) instruction days" } ?? "")")
                        } else {
                            Text("Instructional calendar not set up").font(.footnote).foregroundStyle(Color.orange)
                        }
                        Text("Appraisal calendar to teachers: \(cycle.givenWords)").font(.footnote)
                            .foregroundStyle(cycle.calendarLate ? Color.red : Color.primary)
                        Button("Record the day given") { sheet = given(cycle) }
                            .buttonStyle(.bordered)
                    }
                }
            } header: {
                Text("Cycle calendars")
            } footer: {
                Text("Student Records keeps the one calendar every module uses (School year). The appraisal calendar is given to teachers within three weeks of the first day of instruction (19 TAC 150.1003(d)).")
            }
            Section {
                if c.orientation.isEmpty {
                    Text("No teacher new to T-TESS this year.").foregroundStyle(.secondary)
                }
                ForEach(c.orientation) { x in
                    LabeledContent {
                        if let held = x.heldOn {
                            Text(ElevateScreens.dayWords(held))
                        } else {
                            Button("Record") { Task { await orientation(x) } }
                        }
                    } label: {
                        Text(x.employee)
                        Text(x.framework)
                    }
                }
            } header: {
                Text("Orientation needed")
            }
            Section {
                if c.seconds.isEmpty {
                    Text("None open.").foregroundStyle(.secondary)
                }
                ForEach(c.seconds) { s in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(s.employee).font(.subheadline.weight(.semibold))
                        ElSmall("First appraiser \(s.firstAppraiser). Of \(s.scope)\(s.late ? ", after the window" : "").")
                        if let second = s.secondAppraiser { ElSmall("Second appraiser \(second)") }
                        if s.status == "Requested" {
                            Button("Assign a second appraiser") { sheet = assign(s) }
                                .buttonStyle(.bordered)
                        } else {
                            ElSmall(s.status)
                        }
                    }
                }
            } header: {
                Text("Second appraisals asked for")
            } footer: {
                Text("Not the first appraiser and not the employee (Educ. Code 21.352(c)).")
            }
            Section {
                if c.administrators.isEmpty {
                    Text("Every administrator has a closed appraisal in the last 15 months.").foregroundStyle(.secondary)
                }
                ForEach(c.administrators) { a in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(a.name).font(.subheadline.weight(.semibold))
                        if let title = a.title { ElSmall(title) }
                        ElSmall("Last closed appraisal: \(a.lastClosed.map { ElevateScreens.dayWords($0) } ?? "None")")
                        if let rule = a.rule { ElRuleRow(rule: rule) }
                    }
                }
            } header: {
                Text("Administrators not appraised in 15 months")
            } footer: {
                Text("District funds may not pay an administrator not appraised in the preceding 15 months (Educ. Code 21.354(d)). The list is a check for the office and the chief, not a payroll decision.")
            }
        }
    }

    private func given(_ cycle: ElevateScreens.AppraisalCalendar.Cycle) -> ElSheet {
        var start = ElValues()
        start.dates["given"] = elDate(cycle.calendarGivenOn) ?? Date()
        return ElSheet(
            title: String(localized: "Appraisal calendar for \(cycle.name)"),
            fields: [.day("given", String(localized: "Given to teachers on"))],
            start: start,
            submit: String(localized: "Save"),
            call: .elevate_cycle_calendar,
            check: { _ in nil },
            build: { x in ElevateScreens.AppraisalCalendar.givenArgs(cycle: cycle.id, on: x.date("given")) },
            said: String(localized: "Saved."))
    }

    private func assign(_ s: ElevateScreens.AppraisalCalendar.Second) -> ElSheet {
        ElSheet(
            title: String(localized: "Assign a second appraiser"),
            intro: String(localized: "For \(s.employee). The first appraiser was \(s.firstAppraiser)."),
            fields: [.pick("who", String(localized: "Second appraiser"), people.map { ElChoice(id: $0.id, label: $0.label) })],
            submit: String(localized: "Assign"),
            footer: String(localized: "Not the first appraiser and not the employee (Educ. Code 21.352(c))."),
            call: .elevate_second_assign,
            check: { x in x.text("who").isEmpty ? String(localized: "Choose the second appraiser.") : nil },
            build: { x in ElevateScreens.AppraisalCalendar.assignArgs(second: s.id, appraiser: x.text("who")) },
            said: String(localized: "Assigned."))
    }

    /// The orientation needs the teacher, which the appraisal names.
    private func orientation(_ x: ElevateScreens.AppraisalCalendar.Orientation) async {
        do {
            let card = try await Backend.shared.call(.elevate_evaluation, Appraisal.cardArgs(x.evaluation))
            guard let employee = card["employee_id"]?.text, !employee.isEmpty else {
                problem = String(localized: "The appraisal didn't say who the teacher is, so the orientation can't be recorded here.")
                return
            }
            var start = ElValues()
            start.dates["held"] = Date()
            start.texts["how"] = ElevateScreens.orientationWays[0]
            sheet = ElSheet(
                title: String(localized: "Orientation: \(x.employee)"),
                fields: [.day("held", String(localized: "Held on")),
                         .pick("how", String(localized: "How"), ElevateScreens.orientationWays.map { ElChoice(id: $0, label: $0) })],
                start: start,
                submit: String(localized: "Record"),
                footer: String(localized: "A teacher new to T-TESS has no formal observation until two weeks after it (19 TAC 150.1003(d)(1))."),
                call: .elevate_orientation_record,
                check: { _ in nil },
                build: { v in
                    ElevateScreens.AppraisalCalendar.orientationArgs(employee: employee, framework: x.framework, heldOn: v.date("held"), how: v.text("how"))
                },
                said: String(localized: "Recorded."))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func load() async {
        do {
            let next = ElevateScreens.AppraisalCalendar(json: try await Backend.shared.call(.elevate_calendar, .object([:])))
            calendar = next
            if next.office {
                let office = try? await Backend.shared.call(.elevate_office, .object([:]))
                people = ElevateScreens.Assignments(office: office ?? .null, coaches: nil).people
            }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Growth plan

struct ElevateGrowthPlanView: View {
    /// The educator whose plan this is; nil is the person's own.
    var employee: String? = nil

    @State private var plan: ElevateScreens.GrowthPlan?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?

    init(employee: String? = nil) {
        self.employee = employee
    }

    var body: some View {
        List {
            GlassRows {
                if let plan, plan.allowed {
                    content(plan)
                } else if let plan {
                    Section { Text(plan.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the growth plan") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(plan.map { $0.mine ? String(localized: "My growth plan") : $0.employeeName } ?? String(localized: "Growth plan"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ p: ElevateScreens.GrowthPlan) -> some View {
        Section {
            if !p.mine { Text(p.employeeName).font(.headline) }
            ElSmall(p.readingWords)
            if let framework = p.appraisalFramework, let appraiser = p.appraiser {
                ElSmall("Appraised under \(framework) by \(appraiser).")
            }
            if let employeeID = p.employeeID {
                Button {
                    sheet = need(p, employee: employeeID, goal: nil)
                } label: {
                    Label("Add a need", systemImage: "plus.circle")
                }
            }
            if p.mine {
                Button {
                    Task { await learning(p) }
                } label: {
                    Label("Record learning", systemImage: "book.closed")
                }
            }
            if p.mayClose, let employeeID = p.employeeID {
                Button {
                    sheet = close(employee: employeeID)
                } label: {
                    Label("Close the plan", systemImage: "archivebox")
                }
            }
        }
        WhoIsNextSection(next: p.next)
        ElDoneSection(text: done)
        if let problem {
            Section { ElProblemRow(text: problem) }
        }
        Section {
            LabeledContent("Needs being worked on", value: "\(p.openItems.count)")
            LabeledContent("Done", value: "\(p.doneCount)")
            LabeledContent("Learning recorded this year", value: p.hoursWords)
            LabeledContent("Coaching", value: p.coaches.isEmpty ? String(localized: "None assigned") : p.coaches.map(\.name).joined(separator: ", "))
            ForEach(p.coaches.compactMap(\.focus), id: \.self) { focus in ElSmall(focus) }
        } footer: {
            if let says = p.says { Text(says) }
        }
        if p.items.isEmpty {
            Section {
                Text("Nothing in the plan yet. A need can come from feedback on a visit, from a goal, or from you.").foregroundStyle(.secondary)
            } header: {
                Text("Needs and what will be done")
            }
        }
        ForEach(p.items) { item in
            Section {
                itemRows(item, plan: p)
            } header: {
                Text(item.status)
            }
        }
        if !p.goals.isEmpty, let employeeID = p.employeeID {
            Section {
                ForEach(p.goals) { g in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(g.kind).font(.subheadline.weight(.semibold))
                        Text(g.statement)
                        Button("Add to the plan") { sheet = need(p, employee: employeeID, goal: g) }
                            .buttonStyle(.bordered)
                    }
                }
            } header: {
                Text("Goals not yet in the plan")
            }
        }
        Section {
            if p.learning.isEmpty {
                Text("No learning recorded.").foregroundStyle(.secondary)
            }
            ForEach(p.learning) { l in
                VStack(alignment: .leading, spacing: 2) {
                    Text(l.title)
                    ElSmall("\(l.kind), \(ElevateScreens.dayWords(l.onDate))\(l.hours.map { ", \(String(format: "%g", $0)) hours" } ?? "")")
                    if let note = l.note { ElSmall(note) }
                }
            }
        } header: {
            Text("Learning recorded")
        } footer: {
            Text("A record that the learning took place. It does not count as evidence and does not change any rating, goal or line in the plan.")
        }
        if !p.closed.isEmpty {
            Section {
                ForEach(p.closed) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(ElevateScreens.dayWords(c.openedAt)) to \(ElevateScreens.dayWords(c.closedAt))")
                        ElSmall("\(c.done) done of \(c.items)")
                        if let note = c.note { ElSmall(note) }
                    }
                }
            } header: {
                Text("Earlier plans")
            }
        }
        if !p.people.isEmpty {
            Section {
                ForEach(p.people) { person in
                    NavigationLink {
                        ElevateGrowthPlanView(employee: person.id)
                    } label: {
                        LabeledContent {
                            Text("\(person.open)")
                        } label: {
                            Text(person.name)
                            Text([person.asWords, person.title].compactMap { $0 }.joined(separator: " · "))
                        }
                    }
                }
            } header: {
                Text("People whose growth you support")
            } footer: {
                Text("The number is their needs being worked on.")
            }
        }
    }

    @ViewBuilder private func itemRows(_ item: ElevateScreens.GrowthPlan.Item, plan p: ElevateScreens.GrowthPlan) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.need).font(.subheadline.weight(.semibold))
            ElSmall(item.fromWords)
            if let code = item.code { ElSmall("\(code) \(item.dimension ?? "")") }
            if let action = item.action { Text(action).font(.callout) }
            if let due = item.dueOn { ElSmall("Look again by \(ElevateScreens.dayWords(due))") }
            if let note = item.statusNote { ElSmall(note) }
            if let reflection = item.reflection { ElSmall("\(p.mine ? "My" : "Their") reflection: \(reflection)") }
            ElSampleNote(sample: item.sample)
        }
        if let observation = item.observation {
            NavigationLink(value: Route.visitFeedback(observation)) { Label("The visit it came from", systemImage: "eye") }
        }
        if let resource = item.resource {
            resourceRow(resource, prefix: String(localized: "Using: "))
        }
        if item.suggested.isEmpty {
            ElSmall(item.code == nil ? "File it under a dimension to see resources." : "Nothing in the library is filed under it yet.")
        }
        ForEach(item.suggested) { s in
            resourceRow(s, prefix: "")
        }
        ForEach(item.learning) { l in
            ElSmall("\(l.kind): \(l.title), \(ElevateScreens.dayWords(l.onDate))")
        }
        Button {
            sheet = update(item, plan: p)
        } label: {
            Label("Update", systemImage: "pencil")
        }
    }

    @ViewBuilder private func resourceRow(_ r: ElevateScreens.GrowthPlan.Suggested, prefix: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let url = r.url {
                Link(prefix + r.title, destination: url)
            } else {
                Text(prefix + r.title)
            }
            let about = [r.kind, r.why].compactMap { $0 }.joined(separator: ". ")
            if !about.isEmpty { ElSmall(about) }
        }
    }

    private func dimensionChoices(_ p: ElevateScreens.GrowthPlan) -> [ElChoice] {
        [ElChoice(id: "", label: p.dimensions.isEmpty ? String(localized: "No open appraisal to file under") : String(localized: "Not filed under a dimension"))]
            + p.dimensions.map { ElChoice(id: $0.code, label: $0.label) }
    }

    private func need(_ p: ElevateScreens.GrowthPlan, employee: String, goal: ElevateScreens.GrowthPlan.Goal?) -> ElSheet {
        var start = ElValues()
        if let goal { start.texts["need"] = goal.statement }
        return ElSheet(
            title: String(localized: "Add to the growth plan"),
            intro: String(localized: "The plan belongs to the educator. Where the need came from is kept with it. Nothing in a plan is a rating."),
            fields: [.long("need", String(localized: "The need, in plain words")),
                     .pick("code", String(localized: "The dimension it speaks to"), dimensionChoices(p)),
                     .long("action", String(localized: "What will be done")),
                     .maybeDay("due", String(localized: "Look at it again by"))],
            start: start,
            submit: String(localized: "Add to the plan"),
            footer: ElevateScreens.noNames,
            call: .elevate_plan_item_save,
            check: { x in ElevateScreens.GrowthPlan.needProblem(x.text("need")) },
            build: { x in
                ElevateScreens.GrowthPlan.needArgs(employee: employee, need: x.text("need"), code: x.text("code"), action: x.text("action"),
                                                   dueOn: x.maybeDate("due"), goal: goal?.id)
            },
            said: String(localized: "Added. Resources filed under the same dimension are suggested beside it."))
    }

    private func update(_ item: ElevateScreens.GrowthPlan.Item, plan p: ElevateScreens.GrowthPlan) -> ElSheet {
        var start = ElValues()
        start.texts["status"] = item.status
        start.texts["note"] = item.statusNote ?? ""
        start.texts["action"] = item.action ?? ""
        start.texts["resource"] = item.resource?.id ?? ""
        start.texts["reflection"] = item.reflection ?? ""
        if let due = elDate(item.dueOn) {
            start.dates["due"] = due
            start.setDates.insert("due")
        }
        var fields: [ElField] = [
            .pick("status", String(localized: "Status"), ElevateScreens.planStatuses.map { ElChoice(id: $0, label: $0) }),
            .text("note", String(localized: "Note (needed to set it aside)")),
            .long("action", String(localized: "What will be done")),
            .pick("resource", String(localized: "Resource"), [ElChoice(id: "", label: String(localized: "None"))] + item.resourceChoices.map { ElChoice(id: $0.id, label: $0.title) }),
            .maybeDay("due", String(localized: "Look at it again by")),
        ]
        if item.code == nil, !p.dimensions.isEmpty {
            fields.append(.pick("code", String(localized: "File under a dimension"), dimensionChoices(p)))
        }
        if p.mine {
            fields.append(.long("reflection", String(localized: "My reflection")))
        }
        let mine = p.mine
        return ElSheet(
            title: String(localized: "Update this line"),
            intro: item.need,
            fields: fields,
            start: start,
            submit: String(localized: "Save"),
            footer: String(localized: "\"Done\" means the planned action took place. Whether practice changed is seen in visits and evidence. \(ElevateScreens.noNames)"),
            call: .elevate_plan_item_save,
            check: { x in ElevateScreens.GrowthPlan.updateProblem(status: x.text("status"), note: x.text("note")) },
            build: { x in
                ElevateScreens.GrowthPlan.updateArgs(item: item.id, status: x.text("status"), note: x.text("note"), action: x.text("action"),
                                                     resource: x.text("resource"), dueOn: x.maybeDate("due"), code: x.text("code"),
                                                     reflection: mine ? x.text("reflection") : nil)
            },
            said: String(localized: "Saved."))
    }

    /// Learning can come from the library, so the library is read first.
    private func learning(_ p: ElevateScreens.GrowthPlan) async {
        let library = (try? await Backend.shared.call(.elevate_resources, ElevateScreens.Resources.readArgs(search: "", code: ""))).map {
            ElevateScreens.Resources(json: $0).resources
        } ?? []
        var start = ElValues()
        start.dates["on"] = Date()
        start.texts["kind"] = ElevateScreens.learningKinds[0]
        sheet = ElSheet(
            title: String(localized: "Record learning"),
            intro: String(localized: "This records that the learning took place. It is not counted as evidence and changes nothing on its own."),
            fields: [.pick("resource", String(localized: "From the library"),
                           [ElChoice(id: "", label: String(localized: "Something not in the library"))] + library.map { ElChoice(id: $0.id, label: $0.title) }),
                     .text("title", String(localized: "Or name it")),
                     .pick("kind", String(localized: "Attended or completed"), ElevateScreens.learningKinds.map { ElChoice(id: $0, label: $0) }),
                     .day("on", String(localized: "When")),
                     .number("hours", String(localized: "Hours (optional)")),
                     .pick("item", String(localized: "For this line in my plan"),
                           [ElChoice(id: "", label: String(localized: "Not for a line"))] + p.openItems.map { ElChoice(id: $0.id, label: String($0.need.prefix(80))) }),
                     .text("note", String(localized: "Note (optional)"))],
            start: start,
            submit: String(localized: "Record"),
            call: .elevate_learning_record,
            check: { x in ElevateScreens.GrowthPlan.learningProblem(resource: x.text("resource"), title: x.text("title"), hours: x.text("hours")) },
            build: { x in
                ElevateScreens.GrowthPlan.learningArgs(resource: x.text("resource"), title: x.text("title"), kind: x.text("kind"), on: x.date("on"),
                                                       hours: x.text("hours"), planItem: x.text("item"), note: x.text("note"))
            },
            said: String(localized: "Recorded."))
    }

    private func close(employee: String) -> ElSheet {
        ElSheet(
            title: String(localized: "Close the plan"),
            fields: [.text("note", String(localized: "Why it is closed"))],
            submit: String(localized: "Close"),
            footer: String(localized: "A new plan starts with the next need."),
            call: .elevate_plan_close,
            check: { x in x.text("note").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? String(localized: "Say why it is closed.") : nil },
            build: { x in ElevateScreens.GrowthPlan.closeArgs(employee: employee, note: x.text("note")) },
            said: String(localized: "Closed. A new plan starts with the next need."))
    }

    private func load() async {
        do {
            plan = ElevateScreens.GrowthPlan(json: try await Backend.shared.call(.elevate_plan, ElevateScreens.GrowthPlan.readArgs(employee: employee)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Resources

struct ElevateResourcesView: View {
    @State private var library: ElevateScreens.Resources?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?
    @State private var search = ""
    @State private var code = ""

    var body: some View {
        List {
            GlassRows {
                if let library, library.allowed {
                    content(library)
                } else if let library {
                    Section { Text(library.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the library") }
                }
            }
        }
        .glassList()
        .navigationTitle("Learning resources")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Title, description or source")
        .onSubmit(of: .search) { Task { await load() } }
        .onChange(of: code) { _, _ in Task { await load() } }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ r: ElevateScreens.Resources) -> some View {
        Section {
            ElSmall("Professional learning the district offers, filed under the dimensions and priorities it speaks to.")
            if let says = r.says { ElSmall(says) }
            Picker("Dimension", selection: $code) {
                Text("Any").tag("")
                ForEach(r.codes, id: \.self) { c in Text(c).tag(c) }
            }
            if r.canManage {
                Button {
                    sheet = add()
                } label: {
                    Label("Add a resource", systemImage: "plus.circle")
                }
            }
        }
        ElDoneSection(text: done)
        Section {
            if r.resources.isEmpty {
                Text("Nothing matches.").foregroundStyle(.secondary)
            }
            ForEach(r.resources) { item in
                VStack(alignment: .leading, spacing: 4) {
                    if let url = item.url {
                        Link(item.title, destination: url).font(.subheadline.weight(.semibold))
                    } else {
                        Text(item.title).font(.subheadline.weight(.semibold))
                    }
                    ElSmall("\(item.kind), from \(item.source)\(item.owner.map { ". Kept by \($0)" } ?? "")")
                    if item.status == "Retired" { Text("Retired").font(.caption).foregroundStyle(.secondary) }
                    if item.reviewDue { Text("Review due").font(.caption).foregroundStyle(Color.orange) }
                    if let description = item.description { Text(description).font(.callout) }
                    ElSmall(item.speaksTo.isEmpty ? "Not filed yet" : "Speaks to: \(item.speaksTo.joined(separator: "; "))")
                    ElSmall("For: \(item.roles.isEmpty ? "Anyone" : item.roles.joined(separator: ", "))")
                    if let licence = item.licence { ElSmall(licence) }
                    if let accessibility = item.accessibility { ElSmall(accessibility) }
                    ElSmall("In \(ElevateScreens.plural(item.inPlans, "plan", "plans"))")
                    ElSampleNote(sample: item.sample)
                    if r.canManage {
                        Button("File under") { sheet = file(item, library: r) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        } header: {
            Text(ElevateScreens.plural(r.resources.count, "resource", "resources"))
        }
        if !r.alignment.isEmpty {
            Section {
                ForEach(r.alignment) { a in
                    LabeledContent {
                        Text("\(a.resources)")
                    } label: {
                        Text("\(a.framework) \(a.code) \(a.name)")
                        Text(a.hidden ? String(localized: "Fewer than \(r.minGroup) people. Not shown.") : String(localized: "\(a.needs) needs from \(a.people) people"))
                    }
                }
            } header: {
                Text("Needs and the library, by dimension")
            } footer: {
                Text("The number is the resources filed there. Needs are named in growth plans, not ratings, and no one is named.")
            }
        }
    }

    private func add() -> ElSheet {
        ElSheet(
            title: String(localized: "Add a resource"),
            intro: String(localized: "Link to the work rather than copying it, and say any limit on its use."),
            fields: [.text("title", String(localized: "Title")),
                     .pick("kind", String(localized: "Kind"), ElevateScreens.resourceKinds.map { ElChoice(id: $0, label: $0) }),
                     .text("source", String(localized: "Where it comes from")),
                     .text("url", String(localized: "Link (optional)")),
                     .long("description", String(localized: "What it is (optional)")),
                     .text("roles", String(localized: "Who it is for, separated by ;")),
                     .text("licence", String(localized: "Licence or limits on use (optional)")),
                     .text("accessibility", String(localized: "Accessibility (optional)"))],
            submit: String(localized: "Add"),
            call: .elevate_resource_save,
            check: { x in ElevateScreens.Resources.addProblem(title: x.text("title"), kind: x.text("kind"), source: x.text("source")) },
            build: { x in
                ElevateScreens.Resources.addArgs(title: x.text("title"), kind: x.text("kind"), source: x.text("source"), url: x.text("url"),
                                                 description: x.text("description"), roles: x.text("roles"), licence: x.text("licence"),
                                                 accessibility: x.text("accessibility"))
            },
            said: String(localized: "Saved."))
    }

    private func file(_ item: ElevateScreens.Resources.Resource, library r: ElevateScreens.Resources) -> ElSheet {
        let dims = r.frameworks.flatMap { f in f.dimensions.map { ElChoice(id: "\(f.short)|\($0.code)", label: "\(f.short) \($0.label)") } }
        return ElSheet(
            title: String(localized: "File this resource"),
            intro: item.title,
            fields: [.pick("at", String(localized: "Under a dimension"), [ElChoice(id: "", label: String(localized: "None"))] + dims),
                     .pick("priority", String(localized: "Or beside a district priority"),
                           [ElChoice(id: "", label: String(localized: "None"))] + r.priorities.map { ElChoice(id: $0.id, label: $0.name) })],
            submit: String(localized: "File"),
            footer: String(localized: "Filed by the framework's short name and the dimension's code, so it stays filed when the framework gets a new version."),
            call: .elevate_resource_link,
            check: { x in x.text("at").isEmpty && x.text("priority").isEmpty ? String(localized: "Choose a dimension or a priority.") : nil },
            build: { x in ElevateScreens.Resources.fileArgs(resource: item.id, dimension: x.text("at"), priority: x.text("priority")) },
            said: String(localized: "Filed."))
    }

    private func load() async {
        do {
            library = ElevateScreens.Resources(json: try await Backend.shared.call(.elevate_resources, ElevateScreens.Resources.readArgs(search: search, code: code)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Student growth

struct ElevateStudentGrowthView: View {
    @State private var growth: ElevateScreens.StudentGrowth?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?
    @State private var confirm: ElConfirm?

    var body: some View {
        List {
            GlassRows {
                if let growth, growth.allowed {
                    content(growth)
                } else if let growth {
                    Section { Text(growth.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the growth measures") }
                }
            }
        }
        .glassList()
        .navigationTitle("Student growth")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
        .modifier(ElConfirming(confirm: $confirm) { words, issue in
            done = words
            problem = issue
            Task { await load() }
        })
    }

    @ViewBuilder private func content(_ g: ElevateScreens.StudentGrowth) -> some View {
        Section {
            if let says = g.says { ElSmall(says) }
            if g.canManage {
                Button {
                    sheet = draft()
                } label: {
                    Label("Draft a measure", systemImage: "plus.circle")
                }
            }
        }
        WhoIsNextSection(next: g.next)
        ElDoneSection(text: done)
        if let problem {
            Section { ElProblemRow(text: problem) }
        }
        Section {
            LabeledContent("Measures", value: "\(g.measures.count)")
            LabeledContent("Results entered on appraisals", value: "\(g.resultsEntered)")
        } footer: {
            Text("Results are two counts on an appraisal: how many students, and how many met expected growth. No student is named in Elevate.")
        }
        ForEach(g.measures) { m in
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.name).font(.subheadline.weight(.semibold))
                    ElSmall("\(m.kind), for \(m.forKind.lowercased())s\(m.appliesTo.map { ". \($0)" } ?? "")")
                    Text("How growth is determined: \(m.method)").font(.callout)
                    ElSmall("Expected growth: \(m.expected). Source: \(m.source).")
                    Text(m.statusWords).font(.footnote).foregroundStyle(elTone(ElevateScreens.statusTone(m.status)))
                    ElSmall(m.approvedBy.map { "Approved by \($0)" } ?? "Drafted by \(m.draftedBy ?? "")")
                    ElSmall("\(ElevateScreens.plural(m.results, "result", "results")) entered")
                    ElSampleNote(sample: m.sample)
                }
                if g.mayApprove(m) {
                    Button {
                        confirm = ElConfirm(title: String(localized: "Approve \(m.name)?"),
                                            message: String(localized: "Approved and sealed. Appraisers can then enter results under it."),
                                            button: String(localized: "Approve"), call: .elevate_measure_approve,
                                            args: ElevateScreens.StudentGrowth.idArgs(m.id), said: String(localized: "Approved and sealed."))
                    } label: {
                        Label("Approve", systemImage: "checkmark.seal")
                    }
                }
                if g.mayRetire(m) {
                    Button {
                        confirm = ElConfirm(title: String(localized: "Retire \(m.name)?"),
                                            message: String(localized: "No new result is entered under it. Results already entered stay."),
                                            button: String(localized: "Retire"), call: .elevate_measure_retire,
                                            args: ElevateScreens.StudentGrowth.idArgs(m.id), said: String(localized: "Retired. Results already entered stay."))
                    } label: {
                        Label("Retire", systemImage: "archivebox")
                    }
                }
            }
        }
        if !g.terms.isEmpty {
            Section {
                ForEach(g.terms) { t in
                    LabeledContent(t.level, value: t.expectation)
                }
            } header: {
                Text("The terms for student performance")
            } footer: {
                Text("Each teacher is evaluated \"using one of the terms\" of these five categories (19 TAC 150.1002(g)). The district's setting chooses which its screens show.")
            }
        }
        if !g.rules.isEmpty {
            Section {
                ForEach(g.rules) { ElRuleRow(rule: $0) }
            } header: {
                Text("The rules")
            }
        }
    }

    private func draft() -> ElSheet {
        var start = ElValues()
        start.texts["for"] = "Teacher"
        return ElSheet(
            title: String(localized: "Draft a growth measure"),
            intro: String(localized: "Saved as a draft. Someone other than you approves it."),
            fields: [.text("name", String(localized: "Name")),
                     .pick("kind", String(localized: "Kind"), ElevateScreens.measureKinds.map { ElChoice(id: $0, label: $0) }),
                     .pick("for", String(localized: "For"), ["Teacher", "Principal"].map { ElChoice(id: $0, label: $0) }),
                     .long("method", String(localized: "How growth is determined")),
                     .long("expected", String(localized: "What \"met expected growth\" means")),
                     .text("source", String(localized: "Where the data come from")),
                     .text("applies", String(localized: "Subjects and grades (optional)"))],
            start: start,
            submit: String(localized: "Save the draft"),
            footer: ElevateScreens.noNames,
            call: .elevate_measure_save,
            check: { x in
                ElevateScreens.StudentGrowth.draftProblem(name: x.text("name"), kind: x.text("kind"), method: x.text("method"),
                                                          expected: x.text("expected"), source: x.text("source"))
            },
            build: { x in
                ElevateScreens.StudentGrowth.draftArgs(name: x.text("name"), kind: x.text("kind"), forKind: x.text("for"), method: x.text("method"),
                                                       expected: x.text("expected"), source: x.text("source"), appliesTo: x.text("applies"))
            },
            said: String(localized: "Saved as a draft. Someone other than you approves it."))
    }

    private func load() async {
        do {
            growth = ElevateScreens.StudentGrowth(json: try await Backend.shared.call(.elevate_growth, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Calibration

struct ElevateCalibrationView: View {
    @State private var calibration: ElevateScreens.Calibration?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?
    @State private var confirm: ElConfirm?

    var body: some View {
        List {
            GlassRows {
                if let calibration, calibration.allowed {
                    content(calibration)
                } else if let calibration {
                    Section { Text(calibration.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading calibration sets") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Calibration")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
        .modifier(ElConfirming(confirm: $confirm) { words, issue in
            done = words
            problem = issue
            Task { await load() }
        })
    }

    @ViewBuilder private func content(_ c: ElevateScreens.Calibration) -> some View {
        Section {
            if let says = c.says { ElSmall(says) }
            if c.canManage, !c.frameworks.isEmpty {
                Button {
                    sheet = build(c)
                } label: {
                    Label("Build a set", systemImage: "plus.circle")
                }
            }
        }
        WhoIsNextSection(next: c.next)
        ElDoneSection(text: done)
        if let problem {
            Section { ElProblemRow(text: problem) }
        }
        if c.sets.isEmpty {
            Section { Text("No set yet.").foregroundStyle(.secondary) }
        }
        ForEach(c.sets) { s in
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.description).font(.callout)
                    if let url = s.url { Link("Open the lesson", destination: url).font(.footnote) }
                    ElSmall("\(s.framework). \(s.status). Expert: \(s.expert ?? "not named")\(s.rated ? "" : ", not rated yet").")
                    if let tried = s.peopleTried { ElSmall("\(ElevateScreens.plural(tried, "person", "people")) tried it.") }
                    ElSampleNote(sample: s.sample)
                }
                ForEach(s.myLast) { x in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(x.code) \(x.name)")
                        ElSmall("You: \(x.mine). Expert: \(x.expert).")
                        Text(x.apart).font(.footnote).foregroundStyle(x.apart == "Same level" ? Color.green : (x.apart == "One level apart" ? Color.secondary : Color.orange))
                        if let why = x.why { ElSmall("The expert's reason: \(why)") }
                    }
                }
                if !s.group.isEmpty {
                    ForEach(s.group) { g in
                        LabeledContent(g.code, value: "\(g.same) same, \(g.oneApart) one apart, \(g.further) further")
                    }
                } else if s.peopleTried != nil {
                    ElSmall("How the group did is shown once \(c.minGroup) people have tried it.")
                }
                if c.mayTry(s) {
                    Button {
                        sheet = rate(s, expert: false)
                    } label: {
                        Label(s.myAttempts > 0 ? "Try again" : "Try it", systemImage: "pencil.and.list.clipboard")
                    }
                }
                if c.mayRateAsExpert(s) {
                    Button {
                        sheet = rate(s, expert: true)
                    } label: {
                        Label("Rate it as the expert", systemImage: "star")
                    }
                }
                if c.mayOpen(s) {
                    Button {
                        confirm = ElConfirm(title: String(localized: "Open \(s.name)?"),
                                            message: String(localized: "Appraisers can then try it and see how their ratings compare with the expert's."),
                                            button: String(localized: "Open it"), call: .elevate_calibration_open,
                                            args: ElevateScreens.Calibration.setArgs(s.id), said: String(localized: "Opened."))
                    } label: {
                        Label("Open it", systemImage: "lock.open")
                    }
                }
                if c.mayClose(s) {
                    Button {
                        confirm = ElConfirm(title: String(localized: "Close \(s.name)?"),
                                            message: String(localized: "No one tries it after it is closed. Attempts already made stay."),
                                            button: String(localized: "Close it"), call: .elevate_calibration_save,
                                            args: ElevateScreens.Calibration.closeArgs(s.id), said: String(localized: "Closed."))
                    } label: {
                        Label("Close it", systemImage: "lock")
                    }
                }
            } header: {
                Text(s.name)
            }
        }
    }

    private func rate(_ s: ElevateScreens.Calibration.CalibrationSet, expert: Bool) -> ElSheet {
        let levels = s.levels.map { ElChoice(id: String($0.rank), label: $0.name) }
        var fields: [ElField] = []
        for d in s.dimensions {
            fields.append(.pick("r" + d.code, d.label, levels))
            if expert { fields.append(.long("w" + d.code, String(localized: "Why, for \(d.code)"))) }
        }
        func ranks(_ x: ElValues) -> [String: Int] {
            var out: [String: Int] = [:]
            for d in s.dimensions { if let rank = Int(x.text("r" + d.code)) { out[d.code] = rank } }
            return out
        }
        func reasons(_ x: ElValues) -> [String: String] {
            var out: [String: String] = [:]
            for d in s.dimensions { out[d.code] = x.text("w" + d.code) }
            return out
        }
        return ElSheet(
            title: expert ? String(localized: "Rate the set as the expert") : String(localized: "Try: \(s.name)"),
            intro: expert ? nil : String(localized: "Only you see how your attempt compares."),
            fields: fields,
            submit: expert ? String(localized: "Save") : String(localized: "See how it compares"),
            call: expert ? .elevate_calibration_expert : .elevate_calibration_attempt,
            check: { x in ElevateScreens.Calibration.ratingsProblem(s, ranks: ranks(x), reasons: expert ? reasons(x) : nil) },
            build: { x in
                expert
                    ? ElevateScreens.Calibration.expertArgs(set: s.id, ranks: ranks(x), reasons: reasons(x))
                    : ElevateScreens.Calibration.attemptArgs(set: s.id, ranks: ranks(x))
            },
            said: expert ? String(localized: "Saved.") : String(localized: "Saved. Your attempt is set beside the expert's."))
    }

    private func build(_ c: ElevateScreens.Calibration) -> ElSheet {
        ElSheet(
            title: String(localized: "Build a calibration set"),
            intro: String(localized: "The expert rates it; someone other than the expert and you opens it. Name the expert on the website."),
            fields: [.pick("framework", String(localized: "Framework"), c.frameworks.map { ElChoice(id: $0.id, label: $0.label) }),
                     .text("name", String(localized: "Name")),
                     .long("description", String(localized: "What appraisers look at")),
                     .text("url", String(localized: "Link to the recording or lesson (optional)")),
                     .text("codes", String(localized: "Dimensions it asks about, by code, separated by commas"))],
            submit: String(localized: "Save"),
            footer: ElevateScreens.noNames,
            call: .elevate_calibration_save,
            check: { x in
                ElevateScreens.Calibration.buildProblem(framework: x.text("framework"), name: x.text("name"), description: x.text("description"),
                                                        codes: x.text("codes"))
            },
            build: { x in
                ElevateScreens.Calibration.buildArgs(framework: x.text("framework"), name: x.text("name"), description: x.text("description"),
                                                     url: x.text("url"), codes: x.text("codes"), expert: "")
            },
            said: String(localized: "Saved. The expert rates it; someone else opens it."))
    }

    private func load() async {
        do {
            calibration = ElevateScreens.Calibration(json: try await Backend.shared.call(.elevate_calibration, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Instruction

struct ElevateInstructionView: View {
    @State private var instruction: ElevateScreens.Instruction?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?
    @State private var onlyNotStarted = false

    var body: some View {
        List {
            GlassRows {
                if let instruction, instruction.allowed {
                    content(instruction)
                } else if let instruction {
                    Section { Text(instruction.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading instruction") }
                }
            }
        }
        .glassList()
        .navigationTitle("Instruction")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ i: ElevateScreens.Instruction) -> some View {
        Section {
            ElSmall(i.office ? "Across the district: where appraisers are looking, how feedback is moving, and the district's instructional priorities." : "For the campus you lead.")
            if let says = i.says { ElSmall(says) }
        }
        WhoIsNextSection(next: i.next)
        ElDoneSection(text: done)
        Section {
            LabeledContent("Appraisals this cycle", value: "\(i.appraisals)")
            ElSmall("\(i.summativeShared) with the summative shared")
            LabeledContent("Not started") {
                Text("\(i.notStarted)").foregroundStyle(i.notStarted > 0 ? Color.orange : Color.primary)
            }
            LabeledContent("Visits shared", value: "\(i.visits)")
            ElSmall("\(i.coachingVisits) of them coaching")
            LabeledContent("Shared within the target", value: i.inTargetWords ?? String(localized: "No visits"))
            ElSmall("\(i.sharedInTarget) of \(i.visits), target \(i.targetDays) days")
        } header: {
            Text("The numbers")
        }
        Section {
            Toggle("Only campuses with appraisals not started", isOn: $onlyNotStarted)
            let list = onlyNotStarted ? i.notStartedCampuses : i.campuses
            if list.isEmpty {
                Text("No appraisal is assigned in an open cycle.").foregroundStyle(.secondary)
            }
            ForEach(list) { c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.campus).font(.subheadline.weight(.semibold))
                    ElSmall("\(c.appraisals) appraisals: \(c.notStarted) not started, \(c.inProgress) in progress, \(c.summativeShared) summative shared")
                    ElSmall("\(c.coachingVisits) coaching visits, \(c.appraisalVisits) appraisal visits\(c.visits > 0 ? ", \(c.sharedInTarget) of \(c.visits) shared within the target" : "")")
                }
            }
        } header: {
            Text("By campus")
        } footer: {
            Text("Listed by name. These are counts of the process, to see where support is needed. They do not rank campuses.")
        }
        Section {
            if i.dimensions.isEmpty {
                Text("No appraisal is under way.").foregroundStyle(.secondary)
            }
            ForEach(i.dimensions) { d in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(d.code) \(d.name)").font(.subheadline.weight(.semibold))
                    ElSmall("\(d.domain), \(d.framework)")
                    ElSmall("\(d.evidence) pieces of evidence filed; \(d.people) of \(d.of) educators have evidence here")
                    ForEach(d.priorities, id: \.self) { p in ElSmall("District context: \(p)") }
                    if let ratings = d.ratings {
                        ElSmall("Shared ratings: " + ratings.map { "\($0.level) \($0.n)" }.joined(separator: ", "))
                    } else {
                        ElSmall("Fewer than \(i.minGroup) shared. Ratings not shown.")
                    }
                }
            }
        } header: {
            Text("By dimension")
        } footer: {
            Text("A dimension with little evidence is one appraisers have not yet looked at closely. Ratings are shown only for \(i.minGroup) or more shared summatives, and never for a person.")
        }
        Section {
            if i.canManage {
                Button {
                    sheet = addPriority(i)
                } label: {
                    Label("Add a priority", systemImage: "plus.circle")
                }
            }
            if i.priorities.isEmpty {
                Text("No priority is entered.").foregroundStyle(.secondary)
            }
            ForEach(i.priorities) { p in
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.name).font(.subheadline.weight(.semibold))
                    ElSmall("\(p.kind), \(p.campus ?? String(localized: "district"))\(p.active ? "" : String(localized: ". Not active"))")
                    if let description = p.description { Text(description).font(.callout) }
                    ElSmall(p.links.isEmpty ? String(localized: "Beside no dimension yet") : String(localized: "Beside \(p.links.joined(separator: ", "))"))
                    ElSmall("\(p.evidence) pieces of evidence under them")
                    ElSampleNote(sample: p.sample)
                    if i.canManage {
                        Button("Put beside a dimension") { sheet = link(p, instruction: i) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        } header: {
            Text("Instructional priorities")
        } footer: {
            Text("A priority is context an appraiser and a teacher see beside a dimension. It is never an appraisal criterion: only the approved framework's own dimensions are rated.")
        }
    }

    private func addPriority(_ i: ElevateScreens.Instruction) -> ElSheet {
        ElSheet(
            title: String(localized: "Add an instructional priority"),
            intro: String(localized: "From the district's instructional model, its adopted materials, a campus improvement plan or the strategic plan."),
            fields: [.text("name", String(localized: "Priority")),
                     .pick("kind", String(localized: "Kind"), ElevateScreens.priorityKinds.map { ElChoice(id: $0, label: $0) }),
                     .pick("campus", String(localized: "For"), [ElChoice(id: "", label: String(localized: "The whole district"))] + i.campusList.map { ElChoice(id: $0.id, label: $0.name) }),
                     .long("description", String(localized: "Where it comes from (optional)"))],
            submit: String(localized: "Add"),
            call: .elevate_priority_save,
            check: { x in ElevateScreens.Instruction.priorityProblem(name: x.text("name"), kind: x.text("kind")) },
            build: { x in
                ElevateScreens.Instruction.priorityArgs(name: x.text("name"), kind: x.text("kind"), campus: x.text("campus"), description: x.text("description"))
            },
            said: String(localized: "Added."))
    }

    private func link(_ p: ElevateScreens.Instruction.Priority, instruction i: ElevateScreens.Instruction) -> ElSheet {
        let dims = i.frameworks.flatMap { f in f.dimensions.map { ElChoice(id: "\(f.id)|\($0.code)", label: "\(f.label): \($0.label)") } }
        return ElSheet(
            title: String(localized: "Put this priority beside a dimension"),
            intro: p.name,
            fields: [.pick("at", String(localized: "Dimension"), dims)],
            submit: String(localized: "Put it there"),
            footer: String(localized: "It adds nothing to what is rated."),
            call: .elevate_priority_link,
            check: { x in x.text("at").isEmpty ? String(localized: "Choose the dimension.") : nil },
            build: { x in ElevateScreens.Instruction.linkArgs(priority: p.id, at: x.text("at")) },
            said: String(localized: "Done. It is shown as context only."))
    }

    private func load() async {
        do {
            instruction = ElevateScreens.Instruction(json: try await Backend.shared.call(.elevate_instruction, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Frameworks

struct ElevateFrameworksView: View {
    @State private var frameworks: ElevateScreens.Frameworks?
    @State private var problem: String?
    @State private var done: String?
    @State private var confirm: ElConfirm?

    var body: some View {
        List {
            GlassRows {
                if let frameworks, frameworks.allowed {
                    content(frameworks)
                } else if let frameworks {
                    Section { Text(frameworks.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading frameworks") }
                }
            }
        }
        .glassList()
        .navigationTitle("Frameworks")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .modifier(ElConfirming(confirm: $confirm) { words, issue in
            done = words
            problem = issue
            Task { await load() }
        })
    }

    @ViewBuilder private func content(_ f: ElevateScreens.Frameworks) -> some View {
        Section {
            ElSmall("The rubrics the district appraises with. Each is data with a version; none is built into the system.")
            if let says = f.says { ElSmall(says) }
        }
        WhoIsNextSection(next: f.next)
        ElDoneSection(text: done)
        if let problem {
            Section { ElProblemRow(text: problem) }
        }
        Section {
            if f.district.isEmpty {
                Text("The district has no framework yet. Adopt one from the library below.").foregroundStyle(.secondary)
            }
            ForEach(f.district) { d in
                NavigationLink {
                    ElevateFrameworkView(id: d.id)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(d.short), version \(d.version)").font(.subheadline.weight(.semibold))
                        ElSmall(d.name)
                        ElSmall("For \(d.kind.lowercased()). From \(d.origin.lowercased()). \(d.partsWords).")
                        Text(d.statusWords).font(.footnote).foregroundStyle(d.status == "Active" ? Color.green : (d.status == "Draft" ? Color.orange : Color.secondary))
                        if d.status == "Draft", !d.gaps.isEmpty { ElSmall("\(ElevateScreens.plural(d.gaps.count, "thing", "things")) before approval") }
                        if let who = d.whoApproves { ElSmall(who) }
                        if d.status != "Draft", let from = d.effectiveFrom {
                            ElSmall("From \(ElevateScreens.dayWords(from))\(d.effectiveTo.map { " to \(ElevateScreens.dayWords($0))" } ?? "")")
                        }
                        ElSmall("\(ElevateScreens.plural(d.appraisals, "appraisal", "appraisals"))")
                        ElSampleNote(sample: d.sample)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("The district's frameworks")
        } footer: {
            Text(ElevateScreens.frameworkOnWebsite)
        }
        Section {
            ForEach(f.library) { l in
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(l.short), version \(l.version)").font(.subheadline.weight(.semibold))
                    ElSmall(l.name)
                    ElSmall(l.status)
                    if let note = l.note { Text(note).font(.callout) }
                    if let url = l.url {
                        Link(l.source ?? String(localized: "The source"), destination: url).font(.footnote)
                    }
                    if let read = l.readOn { ElSmall("Read \(ElevateScreens.dayWords(read))") }
                    if l.adopted {
                        ElSmall("In the district's list")
                    } else if !l.adoptable {
                        Text("Pause and confirm").font(.footnote).foregroundStyle(Color.orange)
                    } else if f.mayAdopt(l) {
                        Button("Make a draft copy") {
                            confirm = ElConfirm(title: String(localized: "Make a draft copy of \(l.short)?"),
                                                message: String(localized: "A draft decides nothing until it is approved, with its governance record, on the website."),
                                                button: String(localized: "Make a draft copy"), call: .elevate_framework_adopt,
                                                args: ElevateScreens.Frameworks.adoptArgs(l.key),
                                                said: String(localized: "A draft copy was made. It decides nothing until it is approved."))
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        } header: {
            Text("The State library")
        } footer: {
            Text("The library holds the names of domains, dimensions and indicators as each source lists them. It does not hold the State's descriptor text: read that in the published rubric.")
        }
    }

    private func load() async {
        do {
            frameworks = ElevateScreens.Frameworks(json: try await Backend.shared.call(.elevate_frameworks, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One framework, as the district adopted it.
struct ElevateFrameworkView: View {
    let id: String

    @State private var framework: ElevateScreens.Framework?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let framework, framework.allowed {
                    content(framework)
                } else if let framework {
                    Section { Text(framework.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the framework") }
                }
            }
        }
        .glassList()
        .navigationTitle(framework.map { "\($0.short), version \($0.version)" } ?? String(localized: "Framework"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ f: ElevateScreens.Framework) -> some View {
        Section {
            Text(f.name)
            LabeledContent("For", value: f.kind)
            LabeledContent("From", value: f.origin)
            LabeledContent("Status", value: f.status == "Active" ? String(localized: "Approved") : f.status)
            LabeledContent("Appraisals", value: "\(f.appraisals)")
        }
        if f.isDraft {
            Section {
                if f.gaps.isEmpty {
                    Text("Nothing is missing. Someone other than the person who drafted it approves it, on the website.")
                }
                ForEach(f.gaps, id: \.self) { Text($0) }
                if let by = f.draftedBy { ElSmall("Drafted by \(by). A draft decides no rating.") }
                if let who = f.whoApproves { ElSmall(who) }
            } header: {
                Text("Before it can be approved")
            }
        } else {
            Section {
                Text("Approved by \(f.approvedBy ?? "") on \(ElevateScreens.dayWords(f.approvedAt)). In effect from \(ElevateScreens.dayWords(f.effectiveFrom))\(f.effectiveTo.map { " to \(ElevateScreens.dayWords($0))" } ?? "").")
                if let fingerprint = f.fingerprint { ElSmall("Fingerprint (SHA-256): \(fingerprint)") }
            } header: {
                Text("Approved and sealed")
            } footer: {
                Text("An approved framework is never edited. A change is a new version, and appraisals already under this one finish under it.")
            }
        }
        Section {
            if f.governance.isEmpty {
                Text("Not entered").foregroundStyle(.secondary)
            }
            ForEach(f.governance) { row in
                LabeledContent(row.label, value: row.value)
            }
        } header: {
            Text("Governance record")
        } footer: {
            Text(ElevateScreens.frameworkOnWebsite)
        }
        Section {
            Text(f.levels.isEmpty ? String(localized: "None entered.") : f.levels.joined(separator: ", "))
        } header: {
            Text("Performance levels, highest first")
        }
        ForEach(f.structure) { d in
            Section {
                ForEach(d.dimensions) { m in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(m.code) \(m.name)").font(.subheadline.weight(.semibold))
                        if let guiding = m.guiding { Text(guiding).font(.callout) }
                        if let note = m.appliesNote { ElSmall(note) }
                        ForEach(m.indicators, id: \.self) { ElSmall($0) }
                        ElSmall(m.descriptors > 0 ? "Descriptors entered for \(m.descriptors) levels" : "Descriptors not loaded. Read them in the published rubric.")
                    }
                }
            } header: {
                Text("\(d.code). \(d.name)")
            }
        }
    }

    private func load() async {
        do {
            framework = ElevateScreens.Framework(json: try await Backend.shared.call(.elevate_framework, ElevateScreens.Frameworks.readArgs(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Assignments

struct ElevateAssignmentsView: View {
    @State private var office: ElevateScreens.Assignments?
    @State private var problem: String?
    @State private var done: String?
    @State private var sheet: ElSheet?

    var body: some View {
        List {
            GlassRows {
                if let office, office.allowed {
                    content(office)
                } else if let office {
                    Section { Text(office.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading assignments") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Assignments")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { s in
            ElFormSheet(sheet: s) { words in
                done = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ a: ElevateScreens.Assignments) -> some View {
        Section {
            ElSmall("Cycles, who is authorized to appraise, and who appraises whom.")
            if a.canManage {
                Button { sheet = assign(a) } label: { Label("Assign an appraisal", systemImage: "person.badge.plus") }
                Button { sheet = authorize(a) } label: { Label("Record an authorization", systemImage: "checkmark.seal") }
                Button { sheet = cycle() } label: { Label("Add a cycle", systemImage: "calendar.badge.plus") }
            }
            if a.canAssignCoach {
                Button { sheet = coach(a) } label: { Label("Assign a coach", systemImage: "figure.2") }
            }
        }
        WhoIsNextSection(next: a.next)
        ElDoneSection(text: done)
        Section {
            if a.cycles.isEmpty { Text("No cycle yet.").foregroundStyle(.secondary) }
            ForEach(a.cycles) { c in
                LabeledContent {
                    Text(c.status).foregroundStyle(c.status == "Open" ? Color.green : Color.secondary)
                } label: {
                    Text(c.name)
                    Text("\(ElevateScreens.dayWords(c.starts)) to \(ElevateScreens.dayWords(c.ends)). \(c.appraisals) appraisals, \(c.closed) closed.")
                }
            }
        } header: {
            Text("Cycles")
        }
        Section {
            if a.appraisals.isEmpty { Text("No appraisal is assigned.").foregroundStyle(.secondary) }
            ForEach(a.appraisals) { e in
                VStack(alignment: .leading, spacing: 3) {
                    Text(e.employee).font(.subheadline.weight(.semibold))
                    let place = [e.role, e.campus].compactMap { $0 }.joined(separator: ", ")
                    if !place.isEmpty { ElSmall(place) }
                    ElSmall("Appraiser \(e.appraiser). \(e.framework). \(e.cycle).")
                    Text(e.status).font(.footnote).foregroundStyle(elTone(ElevateScreens.stageTone(e.status)))
                    ElSampleNote(sample: e.sample)
                    if a.canManage, e.status != "Closed" {
                        Button("Change appraiser") { sheet = change(e, office: a) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        } header: {
            Text("Appraisals")
        } footer: {
            Text("The office assigns and tracks. It does not read visits, evidence or ratings from this screen.")
        }
        Section {
            if a.appraisers.isEmpty { Text("None on file.").foregroundStyle(.secondary) }
            ForEach(a.appraisers) { x in
                VStack(alignment: .leading, spacing: 2) {
                    Text(x.person).font(.subheadline.weight(.semibold))
                    ElSmall("\(x.framework): \(x.credential). Earned \(ElevateScreens.dayWords(x.certifiedOn)).")
                    Text(x.currentWords).font(.footnote).foregroundStyle(x.current ? Color.green : Color.red)
                    ElSmall("Appraising \(x.assigned)")
                }
            }
        } header: {
            Text("Authorizations to appraise")
        } footer: {
            Text(a.requireAuthorization
                ? "The district's setting assigns only appraisers with a current authorization on file. Who may appraise is set by the adopted rule and district policy: pause and confirm."
                : "The district's setting does not require an authorization on file. Who may appraise is set by the adopted rule and district policy: pause and confirm.")
        }
        if let coaching = a.coaching {
            Section {
                if coaching.isEmpty { Text("No coach is assigned.").foregroundStyle(.secondary) }
                ForEach(coaching) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(c.coach) coaches \(c.employee)").font(.subheadline.weight(.semibold))
                        if let focus = c.focus { ElSmall(focus) }
                        ElSmall("\(ElevateScreens.dayWords(c.starts))\(c.ends.map { " to \(ElevateScreens.dayWords($0))" } ?? ""). \(c.current ? "Current" : "Ended"). \(c.visits) visits shared.")
                        if a.canAssignCoach, c.current {
                            Button("End") { sheet = endCoach(c) }
                                .buttonStyle(.bordered)
                        }
                    }
                }
            } header: {
                Text("Instructional coaching")
            } footer: {
                Text(a.coachVisitsToAppraiser
                    ? "A coach makes coaching visits, never appraisal visits. The district's setting lets the appraiser read a coach's visits; they are still never appraisal evidence unless the appraiser marks one, where the district allows."
                    : "A coach makes coaching visits, never appraisal visits. The district's setting keeps what a coach sees between the coach and the teacher.")
            }
        }
    }

    private func people(_ a: ElevateScreens.Assignments) -> [ElChoice] {
        a.people.map { ElChoice(id: $0.id, label: $0.label) }
    }

    private func assign(_ a: ElevateScreens.Assignments) -> ElSheet {
        var start = ElValues()
        if let first = a.openCycles.first { start.texts["cycle"] = first.id }
        return ElSheet(
            title: String(localized: "Assign an appraisal"),
            intro: String(localized: "Only an approved framework that is in effect during the cycle can be chosen. The appraisal keeps this framework version."),
            fields: [.pick("cycle", String(localized: "Cycle"), a.openCycles.map { ElChoice(id: $0.id, label: $0.name) }),
                     .pick("employee", String(localized: "Employee"), people(a)),
                     .pick("appraiser", String(localized: "Appraiser"), people(a)),
                     .pick("framework", String(localized: "Framework"), a.activeFrameworks.map { ElChoice(id: $0.id, label: $0.label) })],
            start: start,
            submit: String(localized: "Assign"),
            call: .elevate_assign,
            check: { x in
                ElevateScreens.Assignments.assignProblem(cycle: x.text("cycle"), employee: x.text("employee"), appraiser: x.text("appraiser"),
                                                         framework: x.text("framework"))
            },
            build: { x in
                ElevateScreens.Assignments.assignArgs(cycle: x.text("cycle"), employee: x.text("employee"), appraiser: x.text("appraiser"),
                                                      framework: x.text("framework"))
            },
            said: String(localized: "Assigned. The appraisal keeps this framework version."))
    }

    private func change(_ e: ElevateScreens.Assignments.Row, office a: ElevateScreens.Assignments) -> ElSheet {
        ElSheet(
            title: String(localized: "Change the appraiser"),
            intro: String(localized: "\(e.employee), now appraised by \(e.appraiser)."),
            fields: [.pick("appraiser", String(localized: "New appraiser"), people(a)),
                     .long("reason", String(localized: "Why"))],
            submit: String(localized: "Change"),
            footer: ElevateScreens.noNames,
            call: .elevate_assign,
            check: { x in ElevateScreens.Assignments.changeProblem(appraiser: x.text("appraiser"), reason: x.text("reason")) },
            build: { x in ElevateScreens.Assignments.changeArgs(evaluation: e.id, appraiser: x.text("appraiser"), reason: x.text("reason")) },
            said: String(localized: "Changed. The reason is in the history."))
    }

    private func authorize(_ a: ElevateScreens.Assignments) -> ElSheet {
        var start = ElValues()
        start.dates["earned"] = Date()
        return ElSheet(
            title: String(localized: "Record an authorization to appraise"),
            intro: String(localized: "Enter what the district holds on file. This screen does not decide what the State requires."),
            fields: [.pick("person", String(localized: "Person"), people(a)),
                     .pick("framework", String(localized: "Framework"), a.frameworkShorts.map { ElChoice(id: $0, label: $0) }),
                     .text("credential", String(localized: "The certificate or training on file")),
                     .day("earned", String(localized: "Earned on")),
                     .maybeDay("expires", String(localized: "It expires"))],
            start: start,
            submit: String(localized: "Record"),
            call: .elevate_appraiser_save,
            check: { x in
                ElevateScreens.Assignments.authorizationProblem(person: x.text("person"), framework: x.text("framework"), credential: x.text("credential"))
            },
            build: { x in
                ElevateScreens.Assignments.authorizationArgs(person: x.text("person"), framework: x.text("framework"), credential: x.text("credential"),
                                                             certifiedOn: x.date("earned"), expiresOn: x.maybeDate("expires"))
            },
            said: String(localized: "Recorded."))
    }

    private func cycle() -> ElSheet {
        var start = ElValues()
        start.dates["starts"] = Date()
        start.dates["ends"] = Date().addingTimeInterval(300 * 86_400)
        return ElSheet(
            title: String(localized: "Add a cycle"),
            fields: [.text("name", String(localized: "Name, such as 2027-28")),
                     .day("starts", String(localized: "First day")),
                     .day("ends", String(localized: "Last day"))],
            start: start,
            submit: String(localized: "Add"),
            call: .elevate_cycle_save,
            check: { x in ElevateScreens.Assignments.cycleProblem(name: x.text("name"), starts: x.date("starts"), ends: x.date("ends")) },
            build: { x in ElevateScreens.Assignments.cycleArgs(name: x.text("name"), starts: x.date("starts"), ends: x.date("ends")) },
            said: String(localized: "Added."))
    }

    private func coach(_ a: ElevateScreens.Assignments) -> ElSheet {
        var start = ElValues()
        start.dates["starts"] = Date()
        return ElSheet(
            title: String(localized: "Assign a coach"),
            intro: String(localized: "The coach can then record coaching visits for this person and add to their growth plan."),
            fields: [.pick("coach", String(localized: "Coach"), people(a)),
                     .pick("employee", String(localized: "Coaches"), people(a)),
                     .day("starts", String(localized: "From")),
                     .maybeDay("ends", String(localized: "It ends")),
                     .text("focus", String(localized: "Focus (optional)"))],
            start: start,
            submit: String(localized: "Assign"),
            call: .elevate_coach_assign,
            check: { x in ElevateScreens.Assignments.coachProblem(coach: x.text("coach"), employee: x.text("employee")) },
            build: { x in
                ElevateScreens.Assignments.coachArgs(coach: x.text("coach"), employee: x.text("employee"), starts: x.date("starts"),
                                                     ends: x.maybeDate("ends"), focus: x.text("focus"))
            },
            said: String(localized: "Assigned."))
    }

    private func endCoach(_ c: ElevateScreens.Assignments.Coaching) -> ElSheet {
        var start = ElValues()
        start.dates["on"] = Date()
        return ElSheet(
            title: String(localized: "End this coaching"),
            intro: String(localized: "\(c.coach) coaches \(c.employee)."),
            fields: [.day("on", String(localized: "Last day"))],
            start: start,
            submit: String(localized: "End"),
            call: .elevate_coach_end,
            check: { _ in nil },
            build: { x in ElevateScreens.Assignments.endCoachArgs(c.id, on: x.date("on")) },
            said: String(localized: "Ended."))
    }

    private func load() async {
        do {
            let json = try await Backend.shared.call(.elevate_office, .object([:]))
            let coaches = try? await Backend.shared.call(.elevate_coaches, .object([:]))
            office = ElevateScreens.Assignments(office: json, coaches: coaches)
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Incentive allotment (shown here, changed on the website)

struct ElevateIncentiveView: View {
    @State private var incentive: ElevateScreens.Incentive?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let incentive, incentive.allowed {
                    content(incentive)
                } else if let incentive {
                    Section {
                        Text(incentive.reason).foregroundStyle(.secondary)
                        ElSmall("A designation is not an appraisal. Districts with a local designation system approved by TEA keep their records here (Educ. Code 21.3521).")
                    }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading designation records") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Incentive allotment")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ t: ElevateScreens.Incentive) -> some View {
        Section {
            Label(ElevateScreens.incentiveOnWebsite, systemImage: "desktopcomputer").font(.footnote)
            if let says = t.says { ElSmall(says) }
        }
        WhoIsNextSection(next: t.next)
        Section {
            if t.records.isEmpty { Text("No record yet.").foregroundStyle(.secondary) }
            ForEach(t.records) { r in
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.employee).font(.subheadline.weight(.semibold))
                    ElSmall("\(r.schoolYear), \(r.assignment)")
                    ElSmall("From the latest T-TESS appraisal: \(r.appraisalWords)")
                    ElSmall("Students meeting growth: \(r.growthWords)")
                    ElSmall("Conditions attested: \(r.attested) of 4")
                    Text(r.status).font(.footnote).foregroundStyle(r.status == "Designated" ? Color.green : Color.orange)
                    ElSmall(r.nextWords)
                    ElSampleNote(sample: r.sample)
                }
            }
        } header: {
            Text("Records")
        } footer: {
            Text("The two figures beside each teacher are computed for the committee and shown nowhere else. Student growth is two counts; no student is named.")
        }
        if !t.standards.isEmpty {
            Section {
                ForEach(t.standards) { s in
                    LabeledContent(s.designation, value: "Domains II and III at least \(s.domainMeanMin); \(s.growthShareMin)% meeting growth")
                }
            } header: {
                Text("The standards")
            }
        }
        if !t.rules.isEmpty {
            Section {
                ForEach(t.rules) { ElRuleRow(rule: $0) }
            } header: {
                Text("The rules")
            }
        }
    }

    private func load() async {
        do {
            incentive = ElevateScreens.Incentive(json: try await Backend.shared.call(.elevate_tia, .object([:])))
            problem = nil
        } catch {
            incentive = ElevateScreens.Incentive(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }
}

// MARK: - Reports

struct ElevateReportsView: View {
    @State private var reports: ElevateScreens.Reports?
    @State private var problem: String?
    @State private var cycle = ""
    @State private var trends: JSONValue?
    @State private var retention: JSONValue?
    @State private var calendar: JSONValue?

    var body: some View {
        List {
            GlassRows {
                if let reports, reports.anything {
                    content(reports)
                } else if reports != nil {
                    Section { Text("Reports are for the Educator Effectiveness office and the chiefs.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading reports") }
                }
            }
        }
        .glassList()
        .navigationTitle("Reports")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: cycle) { _, _ in Task { await summary() } }
    }

    @ViewBuilder private func content(_ r: ElevateScreens.Reports) -> some View {
        Section {
            ElSmall("Group counts for the office and the chiefs, a draft for the service center, and how the records are kept. No total, average or ranking anywhere.")
        }
        if r.trendsShown {
            Section {
                if let says = r.trendsSays { ElSmall(says) }
                if r.series.isEmpty {
                    Text("No summative has been shared yet.").foregroundStyle(.secondary)
                }
                ForEach(r.series) { s in
                    if s.hidden {
                        Text("\(s.cycle), \(s.framework): fewer than \(r.minGroup) appraisals, not shown.")
                    } else {
                        DisclosureGroup("\(s.cycle), \(s.framework): \(s.appraisals) appraisals") {
                            ForEach(s.dimensions) { d in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(d.name).font(.subheadline)
                                    ElSmall(d.words)
                                }
                            }
                        }
                    }
                }
            } header: {
                Text("Ratings over the years")
            }
        }
        if !r.cycles.isEmpty {
            Section {
                Picker("Cycle", selection: $cycle) {
                    ForEach(r.cycles) { c in Text(c.name).tag(c.id) }
                }
                if let says = r.escSays { ElSmall(says) }
                if let rule = r.escRule { ElRuleRow(rule: rule) }
                if r.escShown, r.escCampuses.isEmpty {
                    Text("No summative shared in this cycle.").foregroundStyle(.secondary)
                }
                ForEach(r.escCampuses) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.campus).font(.subheadline.weight(.semibold))
                        ElSmall("\(c.kind)s, \(c.appraisals) appraisals")
                        ElSmall(c.levels)
                    }
                }
            } header: {
                Text("Summary for the service center")
            }
        }
        if r.keptShown {
            Section {
                if let says = r.keptSays { ElSmall(says) }
                ForEach(r.kept) { k in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.what).font(.subheadline)
                        ElSmall("\(k.series)\(k.description.map { ": \($0)" } ?? "")")
                        Text("Kept: \(k.period)").font(.footnote)
                        if let note = k.note { ElSmall(note) }
                        if let classified = k.classified { ElSmall("\(classified) classified") }
                    }
                }
                if let unscheduled = r.unscheduled { ElSmall(unscheduled) }
            } header: {
                Text("How the records are kept")
            }
        }
    }

    private func load() async {
        trends = try? await Backend.shared.call(.elevate_trends, .object([:]))
        retention = try? await Backend.shared.call(.elevate_retention, .object([:]))
        do {
            calendar = try await Backend.shared.call(.elevate_calendar, .object([:]))
            problem = nil
        } catch {
            calendar = nil
            if trends == nil, retention == nil { problem = Assistant.message(error) }
        }
        let first = ElevateScreens.Reports(trends: trends, retention: retention, calendar: calendar, esc: nil)
        if cycle.isEmpty || !first.cycles.contains(where: { $0.id == cycle }) {
            cycle = first.cycles.first?.id ?? ""
        }
        await summary()
    }

    private func summary() async {
        var esc: JSONValue?
        if !cycle.isEmpty {
            esc = try? await Backend.shared.call(.elevate_esc_summary, ElevateScreens.Reports.escArgs(cycle))
        }
        reports = ElevateScreens.Reports(trends: trends, retention: retention, calendar: calendar, esc: esc)
    }
}

// MARK: - Rules

struct ElevateRulesView: View {
    @State private var rules: ElevateScreens.Rules?
    @State private var problem: String?
    @State private var search = ""

    var body: some View {
        List {
            GlassRows {
                if let rules, rules.allowed {
                    content(rules)
                } else if let rules {
                    Section { Text(rules.reason).foregroundStyle(.secondary) }
                } else if let problem {
                    Section { ElProblemRow(text: problem) }
                } else {
                    Section { ProgressView("Loading the rules") }
                }
            }
        }
        .glassList()
        .navigationTitle("What the rules ask")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search the rules")
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ r: ElevateScreens.Rules) -> some View {
        Section {
            ElSmall("Where each rule behind educator appraisal comes from, whether it is in effect, and what this system actually read.")
            if let says = r.says { ElSmall(says) }
        }
        if search.isEmpty, !r.timeline.isEmpty {
            Section {
                ForEach(r.timeline) { t in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.year).font(.subheadline.weight(.semibold))
                        Text(t.what).font(.callout)
                        ElSmall(t.status)
                    }
                }
            } header: {
                Text("T-TESS 2: the three years")
            } footer: {
                if let source = r.timelineSource { Text("Source: \(source).") }
            }
        }
        if search.isEmpty {
            Section {
                ForEach(r.sources) { s in
                    DisclosureGroup {
                        Text(s.title).font(.callout)
                        if let applies = s.appliesTo { ElSmall(applies) }
                        ElSmall("\(s.status). \(s.kind).")
                        if let read = s.read { ElSmall("What was read: \(read)") }
                        if let readOn = s.readOn { ElSmall("Read \(ElevateScreens.dayWords(readOn))") } else { Text("Not read").font(.footnote).foregroundStyle(Color.orange) }
                        if let says = s.says { ElSmall("What the system takes from it: \(says)") }
                        if let url = s.url { Link("Open the source", destination: url).font(.footnote) }
                    } label: {
                        Text(s.citation)
                    }
                }
            } header: {
                Text("Sources")
            }
        }
        Section {
            let list = r.rules(matching: search)
            if list.isEmpty { Text("No rule matches.").foregroundStyle(.secondary) }
            ForEach(list) { rule in
                DisclosureGroup {
                    Text(rule.says).font(.callout)
                    if let note = rule.note { ElSmall(note) }
                    if let applies = rule.applies { ElSmall("Applies to \(applies)") }
                    if let since = rule.inForceSince { ElSmall("In force since \(ElevateScreens.dayWords(since))") }
                    if let url = rule.url {
                        Link(rule.citation, destination: url).font(.footnote)
                    } else {
                        ElSmall(rule.citation)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rule.title)
                        ElSmall("\(rule.id) · \(rule.use)")
                    }
                }
            }
        } header: {
            Text("The rules in the legal baseline\(r.baseline.map { " (\($0))" } ?? "")")
        } footer: {
            Text("Every number Elevate counts comes from these rules, never from code. A proposed rule requires nothing. No attorney has reviewed these readings.")
        }
    }

    private func load() async {
        do {
            rules = ElevateScreens.Rules(json: try await Backend.shared.call(.elevate_rules, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
