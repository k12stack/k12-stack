import K12StackCore
import SwiftUI

// Safety and Security on the phone, the rest of the website's menu (0287). Every screen reads the stack's own
// functions and every change goes through the function the website calls, which checks again who may. The threat
// process log and the reunification roster open only by a grant given by name; nothing on these screens is given to
// Siri, Spotlight, a widget or a notification.

// MARK: - Shared pieces

/// A form the website asks in a dialog, asked on the phone: its fields, what it says first, and the stack's own calls.
struct SafetyAction: Identifiable {
    let id = UUID()
    let title: String
    var intro: String = ""
    let fields: [SafetyScreens.Field]
    var submit: String = "Save"
    /// Said before anything runs, for a step that ends, cancels, removes or reaches people.
    var confirm: String?
    let steps: ([String: String]) -> [SafetyScreens.Step]?
    var done: (JSONValue) -> String = { _ in "Saved." }
    /// A button that writes a first draft into one of the fields, for the person to read and change.
    var helper: SafetyHelper?
}

/// Fills one field with a draft. It saves nothing. Gives the words, or why there are none.
struct SafetyHelper {
    let button: String
    let note: String
    let field: String
    let draft: @MainActor ([String: String]) async -> (words: String?, problem: String?)
}

/// One screen: what it is for, then the server's reply, or why it isn't open, with the form that changes it.
struct SafetyPage<Model: Sendable, Top: View, Content: View>: View {
    let title: String
    let key: String
    let closed: String
    let load: @MainActor () async throws -> Model?
    let top: () -> Top
    let content: (Model, @escaping (SafetyAction) -> Void) -> Content

    @State private var model: Model?
    @State private var loaded = false
    @State private var problem: String?
    @State private var note: String?
    @State private var action: SafetyAction?

    init(_ title: String, key: String = "", closed: String, load: @escaping @MainActor () async throws -> Model?,
         @ViewBuilder top: @escaping () -> Top,
         @ViewBuilder content: @escaping (Model, @escaping (SafetyAction) -> Void) -> Content) {
        self.title = title
        self.key = key
        self.closed = closed
        self.load = load
        self.top = top
        self.content = content
    }

    var body: some View {
        List {
            GlassRows {
                top()
                if let note {
                    Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let model {
                    content(model) { picked in action = picked }
                } else if loaded {
                    if problem == nil {
                        Section { Text(closed).foregroundStyle(.secondary) }
                    }
                } else {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: key) { await reload() }
        .refreshable { await reload() }
        .sheet(item: $action) { picked in
            NavigationStack {
                SafetyFormView(action: picked) { words in
                    note = words
                    action = nil
                    Task { await reload() }
                }
            }
        }
    }

    private func reload() async {
        do {
            model = try await load()
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
        loaded = true
    }
}

extension SafetyPage where Top == EmptyView {
    init(_ title: String, key: String = "", closed: String, load: @escaping @MainActor () async throws -> Model?,
         @ViewBuilder content: @escaping (Model, @escaping (SafetyAction) -> Void) -> Content) {
        self.init(title, key: key, closed: closed, load: load, top: { EmptyView() }, content: content)
    }
}

/// The website's dialog as a phone form. Nothing runs until the last button, and a step that ends or reaches people
/// says what it does first.
struct SafetyFormView: View {
    let action: SafetyAction
    let finished: (String) -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var started = false
    @State private var problem: String?
    @State private var working = false
    @State private var confirming = false
    @State private var drafting = false
    /// What the person had typed before a draft took its place.
    @State private var before: String?
    @State private var helperProblem: String?

    var body: some View {
        Form {
            if !action.intro.isEmpty {
                Section { Text(staffWords(said(action.intro))).font(.footnote).foregroundStyle(.secondary) }
            }
            Section {
                ForEach(action.fields) { field in
                    SafetyFieldRow(field: field, value: binding(field.name))
                }
            }
            if let helper = action.helper { helping(helper) }
            if let problem {
                Section { Label(staffWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            Section {
                Button {
                    if action.confirm != nil {
                        confirming = true
                    } else {
                        Task { await send() }
                    }
                } label: {
                    if working { ProgressView() } else { Text(staffWords(action.submit)) }
                }
                .disabled(working || drafting || action.steps(values) == nil)
            } footer: {
                let missing = SafetyScreens.missing(action.fields, values)
                if !missing.isEmpty {
                    Text("Still needed: \(missing.joined(separator: ", ")).")
                }
            }
        }
        .navigationTitle(staffWords(action.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .onAppear {
            if !started {
                values = SafetyScreens.values(action.fields)
                started = true
            }
        }
        .confirmationDialog(staffWords(action.title), isPresented: $confirming, titleVisibility: .visible) {
            Button(staffWords(action.submit)) { Task { await send() } }
            Button("Not now", role: .cancel) {}
        } message: {
            Text(staffWords(said(action.confirm ?? "")))
        }
    }

    @ViewBuilder private func helping(_ helper: SafetyHelper) -> some View {
        Section {
            Button {
                Task { await fill(helper) }
            } label: {
                if drafting { HStack { ProgressView(); Text("Writing. This can take a minute.") } } else { Text(helper.button) }
            }
            .disabled(drafting || working)
            if let before {
                Label(TeacherDrafts.note, systemImage: "exclamationmark.bubble").font(.footnote)
                if !before.isEmpty {
                    Button("Put my words back") {
                        values[helper.field] = before
                        self.before = nil
                    }
                }
            }
            if let helperProblem { Text(helperProblem).font(.footnote).foregroundStyle(Color.orange) }
        } footer: {
            Text(helper.note)
        }
    }

    private func fill(_ helper: SafetyHelper) async {
        drafting = true
        helperProblem = nil
        let typed = values[helper.field] ?? ""
        let got = await helper.draft(values)
        drafting = false
        if let words = got.words {
            // Drafting twice keeps the person's own words, not the first draft
            if before == nil { before = typed }
            values[helper.field] = words
        } else {
            helperProblem = got.problem ?? TeacherDrafts.none
        }
    }

    /// Where payroll is done somewhere else, the person is asked to tell that office instead of being told it knows.
    private func said(_ words: String) -> String {
        app.me?.isOff("business_office") == true ? HRScreens.payrollElsewhere(words) : words
    }

    private func binding(_ name: String) -> Binding<String> {
        Binding(get: { values[name] ?? "" }, set: { values[name] = $0 })
    }

    private func send() async {
        guard let steps = action.steps(values) else { return }
        working = true
        defer { working = false }
        var last: JSONValue = .null
        do {
            for step in steps {
                // A grade or a comment on work kept on this phone waits for a signal (0686). Everything else needs one
                let reply = try await SchoolStore.shared.callOrKeep(step.call, step.args)
                if let refused = SafetyScreens.refusal(reply) {
                    problem = refused
                    return
                }
                last = reply
            }
            problem = nil
            finished(staffWords(said(action.done(last))))
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct SafetyFieldRow: View {
    let field: SafetyScreens.Field
    @Binding var value: String

    private var label: String { staffWords(field.label) }
    private var helpWords: String { staffWords(field.help) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // A field's own prompt goes away once something is in it, so its name stays above
            if typed, !value.isEmpty {
                Text(label).font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            control
            if !field.help.isEmpty {
                Text(helpWords).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var typed: Bool {
        switch field.kind {
        case .text, .longText, .number: return true
        default: return false
        }
    }

    private var prompt: String {
        field.required ? label : staffWords("\(label) (optional)")
    }

    private var noAnswer: String { field.required ? staffWords("Choose") : staffWords("Not answered") }
    private var noChoice: String { field.required ? staffWords("Choose") : staffWords("None") }

    @ViewBuilder private var control: some View {
        switch field.kind {
        case .text:
            TextField(prompt, text: $value)
        case .longText:
            TextField(prompt, text: $value, axis: .vertical).lineLimit(2...6)
        case .number:
            TextField(prompt, text: $value).keyboardType(.decimalPad)
        case .yesNo:
            Picker(label, selection: $value) {
                Text(noAnswer).tag("")
                Text("Yes").tag("Yes")
                Text("No").tag("No")
            }
        case let .choice(options):
            Picker(label, selection: $value) {
                Text(noChoice).tag("")
                ForEach(options) { option in
                    Text(option.label).tag(option.value)
                }
            }
        case .date:
            optionalPicker(.date)
        case .dateTime:
            optionalPicker([.date, .hourAndMinute])
        case .time:
            optionalPicker(.hourAndMinute)
        }
    }

    @ViewBuilder private func optionalPicker(_ parts: DatePickerComponents) -> some View {
        if value.isEmpty && !field.required {
            Button("Add: \(label)") { value = written(Date(), parts) }
        } else {
            HStack {
                DatePicker(label, selection: dateBinding(parts), displayedComponents: parts)
                if !field.required {
                    Button {
                        value = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear \(label)")
                }
            }
        }
    }

    private func written(_ date: Date, _ parts: DatePickerComponents) -> String {
        if parts == .hourAndMinute { return SafetyScreens.time(date) }
        if parts == .date { return SafetyScreens.day(date) }
        return SafetyScreens.timestamp(date)
    }

    private func dateBinding(_ parts: DatePickerComponents) -> Binding<Date> {
        Binding(get: {
            if parts == .hourAndMinute { return SafetyScreens.date(time: value) ?? Date() }
            if parts == .date { return SafetyScreens.date(day: value) ?? Date() }
            return SafetyScreens.date(timestamp: value) ?? Date()
        }, set: { value = written($0, parts) })
    }
}

/// The lines of what a rule asks, its source and what to confirm first.
private struct SafetyRuleLines: View {
    let rule: SafetyScreens.Rule

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(rule.label).fontWeight(.semibold)
            if !rule.asks.isEmpty { Text(rule.asks).font(.subheadline) }
            if !rule.source.isEmpty { Text(rule.source).font(.footnote).foregroundStyle(.secondary) }
            if let confirm = rule.confirm {
                Text("Confirm first: \(confirm)").font(.footnote).foregroundStyle(Color.orange)
            }
            if let link = rule.url, let url = URL(string: link) {
                Link("Read the source", destination: url).font(.footnote)
            }
        }
    }
}

private struct SafetyRulesSection: View {
    let rules: [SafetyScreens.Rule]
    var title: String = "What the rules ask"

    var body: some View {
        if !rules.isEmpty {
            Section {
                DisclosureGroup(title) {
                    ForEach(rules) { rule in
                        SafetyRuleLines(rule: rule)
                    }
                }
            }
        }
    }
}

private struct SafetyIntro: View {
    let text: String

    var body: some View {
        Section { Text(text).font(.footnote).foregroundStyle(.secondary) }
    }
}

private struct SafetyStampSection: View {
    let stamp: SafetyScreens.Stamp?

    var body: some View {
        if let stamp {
            Section {
                Label(stamp.label, systemImage: "lock.doc").fontWeight(.semibold)
                Text(stamp.says).font(.footnote)
                if let counsel = stamp.counsel {
                    Text(counsel).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A row's title over one or two quieter lines.
private struct SafetyRow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var warn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(warn ? Color.orange : Color.secondary)
            }
            if !more.isEmpty {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Founders High. Open, due Dec 31, 2026." from the parts there are.
private func safetyJoin(_ parts: [String?]) -> String {
    let words = parts.compactMap { $0 }.filter { !$0.isEmpty }
    return words.isEmpty ? "" : words.joined(separator: ", ") + "."
}

private func safetyDay(_ iso: String?) -> String {
    guard let iso, !iso.isEmpty else { return "" }
    return PlainDay.words(iso)
}

@MainActor private func safetyCampuses() async throws -> [SafetyScreens.Option] {
    SafetyScreens.campuses(fromToday: try await Backend.shared.call(.ss_today, .object([:])))
}

@MainActor private func safetyPeople() async -> [SafetyScreens.Option] {
    SafetyScreens.people((try? await Backend.shared.call(.ss_app_people, .object([:]))) ?? .null)
}

private struct SafetyCampusPicker: View {
    let campuses: [SafetyScreens.Option]
    @Binding var campus: String
    var every: String?

    var body: some View {
        if campuses.count > 1 || every != nil {
            Picker("Campus", selection: $campus) {
                if let every { Text(every).tag("") }
                ForEach(campuses) { c in
                    Text(c.label).tag(c.value)
                }
            }
        }
    }
}

private struct SafetyTabs: View {
    let tabs: [String]
    @Binding var tab: String

    var body: some View {
        Picker("Show", selection: $tab) {
            ForEach(tabs, id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - Calendar

struct SafetyCalendarView: View {
    @State private var show = "Open"
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Safety calendar", key: show + campus, closed: "Your role has no duties on the safety calendar.",
                   load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Open", "Done", "All"], tab: $show)
                SafetyCampusPicker(campuses: campuses, campus: $campus, every: "Every campus and the district")
            } footer: {
                Text("Every duty the rules put on a date this school year: who owns it, when it's due and what proves it was done. A drill, a door check and other records close their own duty when they're logged.")
            }
        }) { cal, ask in
            if cal.canManage {
                Section {
                    Button("Add what is missing for this year") {
                        ask(SafetyAction(title: "Add what is missing", intro: "Adds each duty the rules ask of every campus and the district for the \(cal.year) school year that isn't on the calendar yet. Nothing already there changes.",
                                         fields: [], submit: "Add them", steps: { _ in [SafetyScreens.Step(.ss_build_calendar, .object([:]))] },
                                         done: SafetyScreens.built))
                    }
                }
            }
            if cal.items.isEmpty {
                let none: String = show == "Open" ? "Nothing is open." : "Nothing here yet."
                Section { Text(none).foregroundStyle(.secondary) }
            }
            ForEach(cal.byMonth) { group in
                Section(group.month) {
                    ForEach(group.items) { duty in
                        NavigationLink {
                            SafetyDutyView(id: duty.id)
                        } label: {
                            SafetyRow(title: duty.title, detail: safetyJoin(["\(duty.campusName). \(duty.state)", duty.dueOn.map { "due \(safetyDay($0))" }]),
                                      more: duty.ownerName.map { "Owner: \($0)" } ?? "Nobody owns it yet", warn: duty.state == "Overdue")
                        }
                    }
                }
            }
        }
    }

    private func load() async throws -> SafetyScreens.CalendarScreen? {
        if campuses.isEmpty { campuses = try await safetyCampuses() }
        let c = SafetyScreens.CalendarScreen(json: try await Backend.shared.call(.ss_calendar, .object([
            "p_campus": SafetyScreens.opt(campus.isEmpty ? nil : campus), "p_show": .string(show)])))
        return c.allowed ? c : nil
    }
}

private struct SafetyDutyView: View {
    let id: String

    var body: some View {
        SafetyPage("Duty", closed: "This duty isn't yours to see.", load: { () async throws -> SafetyScreens.CalendarScreen? in
            var c = SafetyScreens.CalendarScreen(json: try await Backend.shared.call(.ss_calendar, .object(["p_show": .string("All")])))
            c.items = c.items.filter { $0.id == id }
            return c.items.isEmpty ? nil : c
        }) { cal, ask in
            if let duty = cal.items.first {
                Section {
                    Text(duty.title).font(.headline)
                    LabeledContent("For", value: duty.campusName)
                    LabeledContent("Period", value: duty.period)
                    if let due = duty.dueOn { LabeledContent("Due", value: safetyDay(due)) }
                    LabeledContent("State", value: duty.state)
                    LabeledContent("Owner", value: duty.ownerName ?? "Nobody yet")
                    if duty.status == "Done" {
                        Text("Done \(safetyDay(duty.doneOn))\(duty.doneBy.map { " by \($0)" } ?? ""). What proves it: \(duty.evidence ?? "")")
                            .font(.footnote)
                    } else if duty.status == "Not applicable" {
                        Text("Does not apply: \(duty.note ?? "")").font(.footnote).foregroundStyle(.secondary)
                    }
                } footer: {
                    Text(SafetyDutyView.next(duty, cal))
                }
                if cal.canComplete(duty) || cal.canManage {
                    Section {
                        if cal.canComplete(duty) {
                            Button("Mark it done") {
                                ask(SafetyAction(title: "Mark done", intro: duty.rule.map { "\($0.label): \($0.asks)" } ?? "",
                                                 fields: SafetyScreens.doneFields(today: cal.today), submit: "Mark done",
                                                 steps: { SafetyScreens.doneSteps(duty, $0) }, done: { _ in "Marked done." }))
                            }
                        }
                        if cal.canManage {
                            Button("Change the due day or state") {
                                ask(SafetyAction(title: "Change: \(duty.title)", fields: SafetyScreens.changeDutyFields(duty),
                                                 steps: { SafetyScreens.changeDutySteps(duty, $0) }))
                            }
                        }
                    }
                }
                if let rule = duty.rule {
                    Section("What the rule asks") { SafetyRuleLines(rule: rule) }
                }
            }
        }
    }

    static func next(_ duty: SafetyScreens.Duty, _ cal: SafetyScreens.CalendarScreen) -> String {
        if duty.status != "Open" { return "Nothing more is needed." }
        let who = duty.ownerName ?? "the campus"
        return cal.canComplete(duty)
            ? "Next: \(who) does it, then it's marked done here with what proves it."
            : "Next: \(who) does it. The district's own duties are marked done by Safety and Security."
    }
}

// MARK: - Drills

struct SafetyDrillsView: View {
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Drills", key: campus, closed: "You don't see drills at this campus.", load: { try await load() }, top: {
            Section {
                SafetyCampusPicker(campuses: campuses, campus: $campus)
            } footer: {
                Text("Each drill the rules ask of the campus this year, the ones planned, and the ones held. Counts and what was learned only: never a student's name or whose accommodation it was.")
            }
        }) { both, ask in
            let x = both.drills
            Section("This year, \(x.year)") {
                ForEach(x.asks) { a in
                    SafetyRow(title: "\(a.kind) drill", detail: a.line, more: a.next ?? "", warn: a.overdue > 0)
                }
            }
            if x.canRecord {
                Section {
                    Button("Log a drill") {
                        ask(SafetyAction(title: "Log a drill", intro: "Counts and what was learned only. Never a student's name or whose accommodation it was.",
                                         fields: SafetyScreens.logDrillFields(x, planned: nil), submit: "Log it",
                                         steps: { SafetyScreens.logDrillSteps(x, planned: nil, $0) }, done: SafetyScreens.drillLogged))
                    }
                    Button("Plan a drill") {
                        ask(SafetyAction(title: "Plan a drill", fields: SafetyScreens.planDrillFields(kinds: x.kinds, today: x.today), submit: "Plan it",
                                         steps: { SafetyScreens.planDrillSteps(campus: x.campus, drill: nil, $0) }, done: { _ in "Drill planned." }))
                    }
                }
            }
            Section("Planned") {
                if x.planned.isEmpty { Text("No drill is planned.").foregroundStyle(.secondary) }
                ForEach(x.planned) { d in
                    NavigationLink {
                        SafetyDrillView(campus: x.campus, id: d.id)
                    } label: {
                        SafetyRow(title: "\(d.kind) drill", detail: d.when, more: d.ledByName.map { "Led by \($0)" } ?? "Nobody named to lead it yet")
                    }
                }
            }
            Section("Held and cancelled") {
                if x.logged.isEmpty { Text("No drill is logged yet.").foregroundStyle(.secondary) }
                ForEach(x.logged) { d in
                    NavigationLink {
                        SafetyDrillView(campus: x.campus, id: d.id)
                    } label: {
                        SafetyRow(title: "\(d.kind) drill", detail: d.when, more: d.countedFor.map { "Counts for \($0)" } ?? "",
                                  warn: d.followups.contains { $0.open })
                    }
                }
            }
            SafetyExercisesSection(exercises: both.exercises, campus: x.campus, ask: ask)
            SafetyRulesSection(rules: x.asks.compactMap(\.rule))
        }
    }

    private func load() async throws -> SafetyDrillsBoth? {
        if campuses.isEmpty {
            campuses = try await safetyCampuses()
            if campus.isEmpty, let first = campuses.first { campus = first.value }
        }
        guard !campus.isEmpty else { return nil }
        let x = SafetyScreens.DrillsScreen(json: try await Backend.shared.call(.ss_drills, .object(["p_campus": .string(campus)])))
        guard x.allowed else { return nil }
        let e = SafetyScreens.Exercises(json: (try? await Backend.shared.call(.ss_exercises, .object(["p_campus": .string(campus)]))) ?? .null)
        return SafetyDrillsBoth(drills: x, exercises: e)
    }
}

struct SafetyDrillsBoth: Sendable {
    var drills: SafetyScreens.DrillsScreen
    var exercises: SafetyScreens.Exercises
}

private struct SafetyExercisesSection: View {
    let exercises: SafetyScreens.Exercises
    let campus: String
    let ask: (SafetyAction) -> Void

    var body: some View {
        if exercises.allowed {
            Section {
                if exercises.exercises.isEmpty { Text("No active threat exercise is planned.").foregroundStyle(.secondary) }
                ForEach(exercises.exercises) { e in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(e.campusName): \(e.state)").fontWeight(.semibold)
                        let when: String = e.heldOn.map { "Held \(safetyDay($0))" } ?? "Planned for \(safetyDay(e.plannedOn))"
                        Text(when).font(.footnote)
                        ForEach(Array(e.checks.enumerated()), id: \.offset) { _, c in
                            let ok = c.ok ?? false
                            Label("\(c.asks): \(c.shows)", systemImage: ok ? "checkmark.circle" : "circle")
                                .font(.footnote)
                                .foregroundStyle(ok ? Color.secondary : Color.orange)
                        }
                        if exercises.canManage {
                            Button("Change it") {
                                ask(SafetyAction(title: "Exercise at \(e.campusName)", intro: exercises.notices ?? "",
                                                 fields: SafetyScreens.exerciseFields(e),
                                                 steps: { SafetyScreens.exerciseSteps(e, campus: campus, $0) }, done: { _ in "Exercise saved." }))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                if exercises.canManage {
                    Button("Plan an active threat exercise") {
                        ask(SafetyAction(title: "Plan an exercise", intro: "Nothing is sent to parents from here. The notice's wording waits for the district's counsel to approve it.",
                                         fields: SafetyScreens.exerciseFields(nil),
                                         steps: { SafetyScreens.exerciseSteps(nil, campus: campus, $0) }, done: { _ in "Exercise saved." }))
                    }
                }
            } header: {
                Text("Active threat exercises")
            } footer: {
                if let rule = exercises.rule { Text(rule.asks) }
            }
        }
    }
}

private struct SafetyDrillView: View {
    let campus: String
    let id: String

    var body: some View {
        SafetyPage("Drill", closed: "This drill isn't yours to see.", load: { () async throws -> SafetyScreens.DrillsScreen? in
            var x = SafetyScreens.DrillsScreen(json: try await Backend.shared.call(.ss_drills, .object(["p_campus": .string(campus)])))
            x.drills = x.drills.filter { $0.id == id }
            return x.drills.isEmpty ? nil : x
        }) { x, ask in
            if let d = x.drills.first {
                Section {
                    Text("\(d.kind) drill").font(.headline)
                    LabeledContent("State", value: d.status)
                    Text(d.when)
                    if let led = d.ledByName { LabeledContent("Led by", value: led) }
                    if let m = d.minutes { LabeledContent("Minutes it took", value: String(m)) }
                    if let p = d.participants { LabeledContent("Took part", value: String(p)) }
                    if d.status == "Held" {
                        LabeledContent("Told beforehand", value: SafetyScreens.yesNo(d.announced))
                        LabeledContent("Accommodations reviewed", value: SafetyScreens.yesNo(d.accommodationsReviewed))
                    }
                    if let n = d.accommodationsCount { LabeledContent("Accommodations planned for", value: String(n)) }
                    if let counted = d.countedFor { LabeledContent("Counts for", value: counted) }
                    if let notes = d.notes { Text(notes).font(.footnote) }
                    if let why = d.cancelledReason { Text("Cancelled: \(why)").font(.footnote).foregroundStyle(.secondary) }
                    if let by = d.loggedBy { Text("Logged by \(by).").font(.footnote).foregroundStyle(.secondary) }
                } footer: {
                    if d.status == "Planned" {
                        Text("Next: \(d.ledByName ?? "the campus") holds it, then logs it here. Logging it closes the year's duty it counts for.")
                    }
                }
                if !d.followups.isEmpty {
                    Section("Something to fix") {
                        ForEach(d.followups) { f in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(f.kind): \(f.issue)")
                                if f.report != nil {
                                    Text("A report went to Maintenance: \((f.reportStatus ?? "").lowercased()).").font(.footnote).foregroundStyle(.secondary)
                                } else if !f.open {
                                    Text("Done\(f.doneNote.map { ": \($0)" } ?? "").").font(.footnote).foregroundStyle(.secondary)
                                }
                                if f.open && f.report == nil && x.canRecord {
                                    Button("Close it") {
                                        ask(SafetyAction(title: "Close the follow-up", fields: SafetyScreens.reasonField("What was done"), submit: "Close it",
                                                         steps: { SafetyScreens.reasonSteps(.ss_close_followup, id: f.id, reasonKey: "p_note", $0) },
                                                         done: { _ in "Follow-up closed." }))
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
                actions(x, d, ask)
            }
        }
    }

    @ViewBuilder private func actions(_ x: SafetyScreens.DrillsScreen, _ d: SafetyScreens.Drill, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        if x.canRecord && d.status == "Planned" {
            Section {
                Button("Log it") {
                    ask(SafetyAction(title: "Log the \(d.kind.lowercased()) drill", intro: "Counts and what was learned only. Never a student's name or whose accommodation it was.",
                                     fields: SafetyScreens.logDrillFields(x, planned: d), submit: "Log it",
                                     steps: { SafetyScreens.logDrillSteps(x, planned: d, $0) }, done: SafetyScreens.drillLogged))
                }
                Button("Move it") {
                    ask(SafetyAction(title: "Move the drill", fields: [SafetyScreens.Field("day", "Day", .date, required: true, value: d.plannedOn)],
                                     submit: "Move it", steps: { SafetyScreens.planDrillSteps(campus: x.campus, drill: d, $0) }, done: { _ in "Drill moved." }))
                }
                Button("Cancel it", role: .destructive) {
                    ask(SafetyAction(title: "Cancel the drill", fields: SafetyScreens.reasonField(), submit: "Cancel the drill",
                                     confirm: "The drill stays on the record as cancelled, and the duty it was for stays open.",
                                     steps: { SafetyScreens.reasonSteps(.ss_cancel_drill, id: d.id, $0) }, done: { _ in "Drill cancelled." }))
                }
            }
        }
        if x.canTakeBack && d.status == "Held" {
            Section {
                Button("Take it back", role: .destructive) {
                    ask(SafetyAction(title: "Take back a logged drill", fields: SafetyScreens.reasonField("Why it should not count"), submit: "Take it back",
                                     confirm: "The drill stops counting, and the duty it counted for is open again.",
                                     steps: { SafetyScreens.reasonSteps(.ss_void_drill, id: d.id, $0) },
                                     done: { _ in "Taken back. The duty it counted for is open again." }))
                }
            }
        }
    }
}

// MARK: - Plans

struct SafetyPlansView: View {
    @State private var tab = "Plans"
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Emergency plans", key: tab + campus, closed: closedWords, load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Plans", "Site plans", "Center review"], tab: $tab)
                if tab == "Site plans" { SafetyCampusPicker(campuses: campuses, campus: $campus) }
            } footer: {
                Text("The district's and each campus's emergency operations plan, its annexes and yearly review, each campus's site plan, and requests from the Texas School Safety Center. The plan itself stays in its signed copy.")
            }
        }) { both, ask in
            switch tab {
            case "Site plans":
                if let s = both.sites { SafetySitePlansSections(s: s, ask: ask) }
            case "Center review":
                SafetyRequestsSections(x: both.plans, ask: ask)
            default:
                SafetyPlanListSections(x: both.plans, campuses: campuses, ask: ask)
            }
        }
    }

    private var closedWords: String {
        tab == "Site plans" ? "You have no campus's site plan to open." : "The plans are kept by Safety and Security staff and each campus's principals."
    }

    private func load() async throws -> SafetyPlansBoth? {
        if campuses.isEmpty {
            campuses = try await safetyCampuses()
            if campus.isEmpty, let first = campuses.first { campus = first.value }
        }
        let x = SafetyScreens.PlansScreen(json: try await Backend.shared.call(.ss_plans, .object(["p_campus": .null])))
        var sites: SafetyScreens.SitePlans?
        if tab == "Site plans" {
            guard !campus.isEmpty else { return nil }
            let s = SafetyScreens.SitePlans(json: try await Backend.shared.call(.ss_site_plans, .object(["p_campus": .string(campus)])))
            guard s.allowed else { return nil }
            sites = s
        } else if !x.allowed {
            return nil
        }
        return SafetyPlansBoth(plans: x, sites: sites)
    }
}

struct SafetyPlansBoth: Sendable {
    var plans: SafetyScreens.PlansScreen
    var sites: SafetyScreens.SitePlans?
}

private struct SafetyPlanListSections: View {
    let x: SafetyScreens.PlansScreen
    let campuses: [SafetyScreens.Option]
    let ask: (SafetyAction) -> Void

    var body: some View {
        SafetyStampSection(stamp: x.stamp)
        if !x.withoutPlan.isEmpty {
            Section {
                Text("No campus plan yet: \(x.withoutPlan.joined(separator: ", ")).").foregroundStyle(Color.orange)
            }
        }
        if x.canAdd {
            Section {
                Button("Add a plan") {
                    ask(SafetyAction(title: "Add a plan", intro: "The plan itself stays in its signed copy. This record keeps its version, adoption, yearly review and what it covers.",
                                     fields: SafetyScreens.planFields(x, campuses: campuses, plan: nil, parent: nil),
                                     steps: { SafetyScreens.planSteps(x, campuses: campuses, plan: nil, parent: nil, $0) }, done: { _ in "Plan saved." }))
                }
            }
        }
        Section("Plans") {
            if x.plans.isEmpty { Text("No plan is recorded.").foregroundStyle(.secondary) }
            ForEach(x.plans) { p in
                NavigationLink {
                    SafetyPlanView(id: p.id)
                } label: {
                    SafetyRow(title: p.title, detail: safetyJoin(["\(p.campusName). \(p.status)", p.version.map { "version \($0)" }]),
                              more: p.reviewedThisYear ? "Reviewed this year." : "Not reviewed this year yet.",
                              warn: p.missing > 0)
                }
            }
        }
        if x.restrictedHidden > 0 {
            Section {
                Text("\(SafetyScreens.count(x.restrictedHidden, "restricted annex is", "restricted annexes are")) not shown. They open only to people the district named.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        SafetyRulesSection(rules: x.rules)
    }
}

private struct SafetyPlanView: View {
    let id: String

    var body: some View {
        SafetyPage("Plan", closed: "This plan isn't yours to see.", load: { try await load() }) { both, ask in
            let x = both.screen
            let p = both.plan
            Section {
                Text(p.title).font(.headline)
                LabeledContent("Kind", value: p.kind)
                LabeledContent("For", value: p.campusName)
                LabeledContent("State", value: p.status)
                if let v = p.version { LabeledContent("Version", value: v) }
                if let on = p.adoptedOn { LabeledContent("Adopted", value: safetyDay(on)) }
                if let by = p.adoptedBy { LabeledContent("Adopted by", value: by) }
                if let at = p.heldAt { LabeledContent("Signed copy kept at", value: at) }
                LabeledContent("Reviewed this year", value: p.reviewedThisYear ? "Yes" : "No")
                if let r = p.lastReview { LabeledContent("Last review", value: safetyDay(r)) }
                if p.restricted { Label("Restricted: only people the district named may open it.", systemImage: "lock").font(.footnote) }
                if let note = p.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            } footer: {
                if p.status == "Adopted" && !p.reviewedThisYear {
                    Text("Next: the yearly review, recorded here with what changed.")
                }
            }
            if !p.covers.isEmpty {
                Section("What it covers") {
                    ForEach(x.covers) { c in
                        let has: Bool?? = p.covers[c.key]
                        let words = SafetyPlanView.coverWords(has)
                        LabeledContent(c.label, value: words)
                    }
                }
            }
            if p.canManage {
                Section {
                    Button("Change it") {
                        ask(SafetyAction(title: "Change: \(p.title)", fields: SafetyScreens.planFields(x, campuses: both.campuses, plan: p, parent: nil),
                                         steps: { SafetyScreens.planSteps(x, campuses: both.campuses, plan: p, parent: nil, $0) }, done: { _ in "Plan saved." }))
                    }
                    if p.status == "Adopted" {
                        Button("Record a review") {
                            ask(SafetyAction(title: "Record a review", fields: SafetyScreens.reviewFields(today: x.today),
                                             steps: { SafetyScreens.reviewSteps(plan: p.id, $0) }, done: { _ in "Review recorded." }))
                        }
                    }
                    if p.kind != "Annex" {
                        Button("Add an annex") {
                            ask(SafetyAction(title: "Add an annex to \(p.title)", fields: SafetyScreens.planFields(x, campuses: both.campuses, plan: nil, parent: p),
                                             steps: { SafetyScreens.planSteps(x, campuses: both.campuses, plan: nil, parent: p, $0) }, done: { _ in "Annex saved." }))
                        }
                    }
                }
            }
            if !p.annexes.isEmpty {
                Section("Annexes") {
                    ForEach(p.annexes) { a in
                        NavigationLink {
                            SafetyPlanView(id: a.id)
                        } label: {
                            SafetyRow(title: a.title, detail: a.status + (a.restricted ? ". Restricted." : "."))
                        }
                    }
                }
            }
        }
    }

    static func coverWords(_ has: Bool??) -> String {
        guard case let .some(.some(b)) = has else { return "Not answered" }
        return b ? "Yes" : "No"
    }

    private func load() async throws -> SafetyPlanOne? {
        let x = SafetyScreens.PlansScreen(json: try await Backend.shared.call(.ss_plans, .object(["p_campus": .null])))
        let all = x.plans.flatMap { [$0] + $0.annexes }
        guard x.allowed, let p = all.first(where: { $0.id == id }) else { return nil }
        return SafetyPlanOne(screen: x, plan: p, campuses: try await safetyCampuses())
    }
}

struct SafetyPlanOne: Sendable {
    var screen: SafetyScreens.PlansScreen
    var plan: SafetyScreens.Plan
    var campuses: [SafetyScreens.Option]
}

private struct SafetyRequestsSections: View {
    let x: SafetyScreens.PlansScreen
    let ask: (SafetyAction) -> Void

    static func days(_ r: SafetyScreens.Request) -> String {
        var words = "Came \(safetyDay(r.receivedOn))"
        if let sent = r.sentOn { words += ". Sent \(safetyDay(sent))" }
        if let due = r.dueOn { words += ". Due \(safetyDay(due))" }
        return words + "."
    }

    var body: some View {
        if !x.canRequests {
            Section { Text("Requests from the Texas School Safety Center are kept by Safety and Security staff.").foregroundStyle(.secondary) }
        } else {
            Section {
                Button("Record a request from the Center") {
                    ask(SafetyAction(title: "Record a request", fields: SafetyScreens.requestFields(nil, today: x.today),
                                     steps: { SafetyScreens.requestSteps(nil, today: x.today, $0) }, done: { _ in "Saved." }))
                }
            } footer: {
                Text("When the Center asks for the plan, record the day it came, the day it was sent, what the Center found and when it was corrected.")
            }
            Section("Requests") {
                if x.requests.isEmpty { Text("No request has come.").foregroundStyle(.secondary) }
                ForEach(x.requests) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(r.state).fontWeight(.semibold)
                        Text(SafetyRequestsSections.days(r)).font(.footnote)
                        if let f = r.findings {
                            let fixed: String = r.fixedOn.map { ", corrected \(safetyDay($0))" } ?? ""
                            Text(SafetyScreens.count(f, "finding", "findings") + fixed + ".").font(.footnote)
                        }
                        if let e = r.escalation { Text(e).font(.footnote).foregroundStyle(Color.orange) }
                        if let n = r.note { Text(n).font(.footnote).foregroundStyle(.secondary) }
                        Button("Change it") {
                            ask(SafetyAction(title: "Change the request", fields: SafetyScreens.requestFields(r, today: x.today),
                                             steps: { SafetyScreens.requestSteps(r, today: x.today, $0) }, done: { _ in "Saved." }))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

private struct SafetySitePlansSections: View {
    let s: SafetyScreens.SitePlans
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            if let cur = s.current {
                let heading: String = cur.version.map { "Current site plan, version \($0)" } ?? "Current site plan"
                Text(heading).fontWeight(.semibold)
                LabeledContent("Drawn or corrected", value: safetyDay(cur.drawnOn))
                LabeledContent("Oriented to true north", value: SafetyScreens.yesNo(cur.trueNorth))
                LabeledContent("Door numbers shown", value: SafetyScreens.yesNo(cur.doorNumbers))
                LabeledContent("A copy in the main office", value: SafetyScreens.yesNo(cur.inMainOffice))
                if let f = cur.fileRef { LabeledContent("File", value: f) }
                if cur.doorsChangedSince > 0 {
                    Text("\(SafetyScreens.count(cur.doorsChangedSince, "door has", "doors have")) changed on the register since it was drawn. Check the plan still matches.")
                        .font(.footnote).foregroundStyle(Color.orange)
                }
                if !cur.notSent.isEmpty {
                    Text("Not sent yet to: \(cur.notSent.joined(separator: ", ")).").font(.footnote).foregroundStyle(Color.orange)
                }
                ForEach(cur.shares) { sh in
                    let walk: String = sh.walkthroughOn.map { ". Walk-through \(safetyDay($0))" } ?? ""
                    Text("Sent to \(sh.agencyName ?? sh.agency) \(safetyDay(sh.sentOn))" + walk + ".")
                        .font(.footnote)
                }
                if s.canManage {
                    Button("Change it") {
                        ask(SafetyAction(title: "Change the site plan", fields: SafetyScreens.sitePlanFields(s, plan: cur),
                                         steps: { SafetyScreens.sitePlanSteps(s, plan: cur, $0) }, done: { _ in "Site plan saved." }))
                    }
                    Button("Record a copy sent") {
                        ask(SafetyAction(title: "Record a copy sent", fields: SafetyScreens.shareFields(s),
                                         steps: { SafetyScreens.shareSteps(s, sitePlan: cur.id, $0) }, done: { _ in "Recorded." }))
                    }
                }
            } else {
                Text("No site plan is recorded for \(s.name).").foregroundStyle(.secondary)
            }
            if s.canManage {
                let record: String = s.current == nil ? "Record the site plan" : "Record a new plan"
                Button(record) {
                    ask(SafetyAction(title: "Record the site plan", intro: "A new plan replaces the one before it.", fields: SafetyScreens.sitePlanFields(s, plan: nil),
                                     steps: { SafetyScreens.sitePlanSteps(s, plan: nil, $0) }, done: { _ in "Site plan saved." }))
                }
            }
        } header: {
            Text(s.name)
        } footer: {
            if let counsel = s.storageCounsel { Text(counsel) }
        }
        Section {
            if s.spaces.isEmpty { Text("No new space is recorded.").foregroundStyle(.secondary) }
            ForEach(s.spaces) { v in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(v.space) (\(v.kind.lowercased()))")
                    let reviewed: String = v.reviewedOn.map { "Reviewed \(safetyDay($0))." } ?? "Not reviewed yet."
                    Text("Students first use it \(safetyDay(v.occupancyOn)). " + reviewed)
                        .font(.footnote).foregroundStyle(v.reviewedOn == nil ? Color.orange : Color.secondary)
                    if s.canManage {
                        Button("Change it") {
                            ask(SafetyAction(title: "Change: \(v.space)", fields: SafetyScreens.spaceFields(v),
                                             steps: { SafetyScreens.spaceSteps(v, campus: s.campus, $0) }, done: { _ in "Saved." }))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            if s.canManage {
                Button("Add a space") {
                    ask(SafetyAction(title: "Add a space", fields: SafetyScreens.spaceFields(nil),
                                     steps: { SafetyScreens.spaceSteps(nil, campus: s.campus, $0) }, done: { _ in "Saved." }))
                }
            }
        } header: {
            Text("New and renovated spaces")
        } footer: {
            Text("A new, acquired or substantially renovated space has a security review before students use it.")
        }
        SafetyRulesSection(rules: s.rules)
    }
}

// MARK: - Committee

struct SafetyCommitteeView: View {
    var body: some View {
        SafetyPage("Safety committee", closed: "The committee's records are kept by Safety and Security staff.", load: { () async throws -> SafetyScreens.CommitteeScreen? in
            let c = SafetyScreens.CommitteeScreen(json: try await Backend.shared.call(.ss_committee, .object([:])))
            return c.allowed ? c : nil
        }) { c, ask in
            SafetyIntro(text: "The district's school safety and security committee: who sits on it, its meetings each term, and their minutes.")
            Section {
                ForEach(c.seats) { s in
                    LabeledContent(s.seat, value: s.holder)
                }
                if !c.vacant.isEmpty {
                    Text("Vacant: \(c.vacant.joined(separator: ", ")).").font(.footnote).foregroundStyle(Color.orange)
                }
                if c.canManage {
                    Button("Change the seats") {
                        ask(SafetyAction(title: "Change the seats", intro: "A seat left out ends today.", fields: SafetyScreens.seatFields(c),
                                         steps: { SafetyScreens.seatSteps(c, $0) }, done: { _ in "Seats saved." }))
                    }
                }
            } header: {
                Text("Seats")
            }
            Section("Terms") {
                ForEach(c.terms) { t in
                    let words: String = t.held ? "Met" : (t.scheduled ? "Meeting scheduled" : "No meeting yet")
                    LabeledContent(t.term, value: words)
                        .foregroundStyle(t.held || t.scheduled ? Color.primary : Color.orange)
                }
            }
            Section {
                if c.meetings.isEmpty { Text("No meeting is recorded.").foregroundStyle(.secondary) }
                ForEach(c.meetings) { m in
                    NavigationLink {
                        SafetyMeetingView(id: m.id)
                    } label: {
                        SafetyRow(title: "\(m.term) \(m.year): \(safetyDay(m.meetsOn))", detail: m.status,
                                  more: m.status == "Held" && m.minutesApprovedOn == nil ? "Minutes not approved yet" : "",
                                  warn: m.noNotice && m.status == "Scheduled")
                    }
                }
                if c.canManage {
                    Button("Schedule a meeting") {
                        ask(SafetyAction(title: "Schedule a meeting", intro: c.noticeCounsel ?? "", fields: SafetyScreens.meetingFields(nil),
                                         steps: { SafetyScreens.meetingSteps(nil, $0) }, done: { _ in "Meeting saved." }))
                    }
                }
            } header: {
                Text("Meetings")
            } footer: {
                if let notice = c.notice { Text("Notice: \(notice).") }
            }
            SafetyRulesSection(rules: c.rules)
        }
    }
}

private struct SafetyMeetingView: View {
    let id: String

    var body: some View {
        SafetyPage("Meeting", closed: "This meeting isn't yours to see.", load: { () async throws -> SafetyScreens.CommitteeScreen? in
            var c = SafetyScreens.CommitteeScreen(json: try await Backend.shared.call(.ss_committee, .object([:])))
            c.meetings = c.meetings.filter { $0.id == id }
            return c.allowed && !c.meetings.isEmpty ? c : nil
        }) { c, ask in
            if let m = c.meetings.first {
                Section {
                    Text("\(m.term) \(m.year)").font(.headline)
                    LabeledContent("Day", value: safetyDay(m.meetsOn))
                    LabeledContent("State", value: m.status)
                    LabeledContent("Notice posted", value: m.noticePostedOn.map { safetyDay($0) } ?? "Not yet")
                    if let held = m.heldOn { LabeledContent("Held", value: safetyDay(held)) }
                    if m.status == "Held" { LabeledContent("Minutes approved", value: m.minutesApprovedOn.map { safetyDay($0) } ?? "Not yet") }
                    if let note = m.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                } footer: {
                    Text(SafetyMeetingView.next(m))
                }
                Section("Agenda") {
                    if m.items.isEmpty { Text("No item yet.").foregroundStyle(.secondary) }
                    ForEach(m.items) { i in
                        SafetyRow(title: i.title, detail: i.session == "Closed" ? "Closed session: \(i.closedBasis ?? "")" : "Open session",
                                  more: i.outcome.map { "Outcome: \($0)" } ?? "")
                    }
                }
                if c.canManage {
                    Section {
                        if m.status == "Scheduled" {
                            Button("Change the meeting") {
                                ask(SafetyAction(title: "Change the meeting", intro: c.noticeCounsel ?? "", fields: SafetyScreens.meetingFields(m),
                                                 steps: { SafetyScreens.meetingSteps(m, $0) }, done: { _ in "Meeting saved." }))
                            }
                            Button("Record what happened") {
                                ask(SafetyAction(title: "What happened on \(safetyDay(m.meetsOn))", fields: SafetyScreens.closeMeetingFields(m),
                                                 steps: { SafetyScreens.closeMeetingSteps(m, $0) }, done: { _ in "Recorded." }))
                            }
                        }
                        if m.status == "Held" && m.minutesApprovedOn == nil {
                            Button("Minutes approved") {
                                ask(SafetyAction(title: "Minutes approved", fields: SafetyScreens.minutesFields(today: c.today),
                                                 steps: { SafetyScreens.minutesSteps(meeting: m.id, $0) }, done: { _ in "Recorded." }))
                            }
                        }
                    }
                }
            }
        }
    }

    static func next(_ m: SafetyScreens.Meeting) -> String {
        switch m.status {
        case "Scheduled": return m.noticePostedOn == nil ? "Next: post the notice, then hold the meeting and record what happened." : "Next: hold the meeting and record what happened."
        case "Held": return m.minutesApprovedOn == nil ? "Next: the committee approves the minutes." : "Nothing more is needed."
        default: return ""
        }
    }
}

// MARK: - Audits and findings

struct SafetyAuditsView: View {
    @State private var tab = "Findings"
    @State private var show = "Open"

    var body: some View {
        SafetyPage("Audits and findings", key: tab + show, closed: closedWords, load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Findings", "Audits", "Certification"], tab: $tab)
                if tab == "Findings" { SafetyTabs(tabs: ["Open", "Closed", "All"], tab: $show) }
            } footer: {
                Text("Audits, what each one found, and every finding followed to its proof.")
            }
        }) { both, ask in
            switch tab {
            case "Audits":
                if let a = both.audits { SafetyAuditListSections(a: a, campuses: both.campuses, people: both.people, ask: ask) }
            case "Certification":
                if let a = both.audits { SafetyCertificationSections(a: a) }
            default:
                if let x = both.findings { SafetyFindingListSections(x: x, show: show) }
            }
        }
    }

    private var closedWords: String {
        tab == "Findings" ? "No finding is yours to see." : "Audits and the yearly certification are kept by Safety and Security staff."
    }

    private func load() async throws -> SafetyAuditsBoth? {
        if tab == "Findings" {
            let x = SafetyScreens.FindingsScreen(json: try await Backend.shared.call(.ss_findings, .object(["p_campus": .null, "p_show": .string(show)])))
            return x.allowed ? SafetyAuditsBoth(findings: x, audits: nil, campuses: [], people: []) : nil
        }
        let a = SafetyScreens.AuditsScreen(json: try await Backend.shared.call(.ss_audits, .object([:])))
        guard a.allowed else { return nil }
        var campuses: [SafetyScreens.Option] = []
        var people: [SafetyScreens.Option] = []
        if tab == "Audits" && a.canManage {
            campuses = try await safetyCampuses()
            people = await safetyPeople()
        }
        return SafetyAuditsBoth(findings: nil, audits: a, campuses: campuses, people: people)
    }
}

struct SafetyAuditsBoth: Sendable {
    var findings: SafetyScreens.FindingsScreen?
    var audits: SafetyScreens.AuditsScreen?
    var campuses: [SafetyScreens.Option]
    var people: [SafetyScreens.Option]
}

private struct SafetyFindingListSections: View {
    let x: SafetyScreens.FindingsScreen
    let show: String

    var body: some View {
        SafetyStampSection(stamp: x.stamp)
        Section {
            let none: String = show == "Open" ? "No finding is open." : "No finding to show."
            if x.findings.isEmpty { Text(none).foregroundStyle(.secondary) }
            ForEach(x.findings) { f in
                NavigationLink {
                    SafetyFindingView(id: f.id)
                } label: {
                    SafetyRow(title: f.summary, detail: "\(f.campusName). \(f.area). \(f.when).",
                              more: f.openSteps.isEmpty ? "" : "Still to do: \(f.openSteps.joined(separator: "; ")).", warn: f.late)
                }
            }
        } header: {
            Text("Findings")
        } footer: {
            if let rule = x.rule { Text(rule.asks) }
        }
    }
}

private struct SafetyFindingView: View {
    let id: String

    var body: some View {
        SafetyPage("Finding", closed: "This finding isn't yours to see.", load: { try await load() }) { both, ask in
            let x = both.screen
            if let f = x.findings.first {
                Section {
                    Text(f.summary).font(.headline)
                    LabeledContent("Where", value: f.campusName)
                    LabeledContent("Area", value: f.area)
                    LabeledContent("From", value: f.auditKind)
                    LabeledContent("Found", value: safetyDay(f.foundOn))
                    LabeledContent("Due", value: safetyDay(f.dueOn))
                    LabeledContent("State", value: f.status)
                    Text(f.when).foregroundStyle(f.late ? Color.red : Color.secondary)
                    LabeledContent("Owner", value: f.ownerName ?? "The campus principal")
                    if f.stateFinding { Text("A state finding: it goes on a board agenda.").font(.footnote) }
                    if let proof = f.proof { Text("Proof: \(proof)").font(.footnote) }
                    if let status = f.deficiencyStatus { Text("The door report: \(status.lowercased()).").font(.footnote) }
                } footer: {
                    if f.status == "Open" {
                        let next: String = f.openSteps.isEmpty ? "Next: close it with what proves it is corrected." : "Next: \(f.openSteps.joined(separator: "; "))."
                        Text(next)
                    }
                }
                Section("Steps done") {
                    if f.doneSteps.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
                    ForEach(f.doneSteps, id: \.key) { s in
                        LabeledContent(SafetyScreens.stepWords(s.key), value: safetyDay(s.on))
                    }
                }
                Section("Corrective actions") {
                    if f.actions.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
                    ForEach(f.actions) { a in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.what)
                            Text(SafetyFindingView.actionWords(a)).font(.footnote).foregroundStyle(.secondary)
                            if a.doneOn == nil && x.canWork && f.status == "Open" {
                                Button("Done") {
                                    ask(SafetyAction(title: "Mark the action done", fields: SafetyScreens.reasonField("What was done"), submit: "Mark done",
                                                     steps: { SafetyScreens.finishActionSteps(action: a.id, today: x.today, $0) }, done: { _ in "Done." }))
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
                if x.canWork && f.status == "Open" {
                    Section {
                        Button("Record a step") {
                            ask(SafetyAction(title: "Record a step", fields: SafetyScreens.findingStepFields(today: x.today),
                                             steps: { SafetyScreens.findingStepSteps(finding: f.id, $0) }, done: { _ in "Step recorded." }))
                        }
                        Button("Add an action") {
                            ask(SafetyAction(title: "Add a corrective action", fields: SafetyScreens.actionFields(people: both.people), submit: "Add it",
                                             steps: { SafetyScreens.actionSteps(finding: f.id, $0) }, done: { _ in "Action added." }))
                        }
                        Button("Close the finding") {
                            ask(SafetyAction(title: "Close the finding", fields: SafetyScreens.reasonField("What proves it is corrected"), submit: "Close it",
                                             confirm: "The finding closes with this proof. It stays on the record.",
                                             steps: { SafetyScreens.reasonSteps(.ss_close_finding, id: f.id, reasonKey: "p_proof", $0) },
                                             done: { _ in "Finding closed." }))
                        }
                    }
                }
            }
        }
    }

    static func actionWords(_ a: SafetyScreens.Action) -> String {
        var words: String
        if let done = a.doneOn {
            words = "Done \(safetyDay(done))"
            if let note = a.note { words += ": \(note)" }
        } else {
            words = "Open"
            if let due = a.dueOn { words += ", due \(safetyDay(due))" }
        }
        if let owner = a.owner { words += ". \(owner)" }
        return words + "."
    }

    private func load() async throws -> SafetyFindingOne? {
        var x = SafetyScreens.FindingsScreen(json: try await Backend.shared.call(.ss_findings, .object(["p_campus": .null, "p_show": .string("All")])))
        x.findings = x.findings.filter { $0.id == id }
        guard x.allowed, !x.findings.isEmpty else { return nil }
        var people: [SafetyScreens.Option] = []
        if x.canWork { people = await safetyPeople() }
        return SafetyFindingOne(screen: x, people: people)
    }
}

struct SafetyFindingOne: Sendable {
    var screen: SafetyScreens.FindingsScreen
    var people: [SafetyScreens.Option]
}

private struct SafetyAuditListSections: View {
    let a: SafetyScreens.AuditsScreen
    let campuses: [SafetyScreens.Option]
    let people: [SafetyScreens.Option]
    let ask: (SafetyAction) -> Void

    var body: some View {
        SafetyStampSection(stamp: a.stamp)
        if a.canManage {
            Section {
                Button("Record an audit") {
                    ask(SafetyAction(title: "Record an audit", fields: SafetyScreens.auditFields(a, campuses: campuses, audit: nil),
                                     steps: { SafetyScreens.auditSteps(a, campuses: campuses, audit: nil, $0) }, done: { _ in "Audit saved." }))
                }
            }
        }
        Section {
            if a.audits.isEmpty { Text("No audit is recorded.").foregroundStyle(.secondary) }
            ForEach(a.audits) { x in
                VStack(alignment: .leading, spacing: 4) {
                    Text(x.title ?? x.kind).fontWeight(.semibold)
                    Text("\(x.campusName). \(SafetyScreens.count(x.findings.count, "finding", "findings")).").font(.footnote)
                    ForEach(x.dates.filter { $0.on != nil }, id: \.key) { d in
                        Text("\(d.label): \(safetyDay(d.on))").font(.footnote).foregroundStyle(.secondary)
                    }
                    if let kept = x.keptAt { Text("Report kept at \(kept).").font(.footnote).foregroundStyle(.secondary) }
                    if a.canManage {
                        HStack {
                            Button("Change it") {
                                ask(SafetyAction(title: "Change the audit", fields: SafetyScreens.auditFields(a, campuses: campuses, audit: x),
                                                 steps: { SafetyScreens.auditSteps(a, campuses: campuses, audit: x, $0) }, done: { _ in "Audit saved." }))
                            }
                            Button("Add a finding") {
                                ask(SafetyAction(title: "Add a finding", fields: SafetyScreens.findingFields(a, campuses: campuses, people: people, audit: x),
                                                 submit: "Add it", steps: { SafetyScreens.findingSteps(a, campuses: campuses, people: people, audit: x, $0) },
                                                 done: { _ in "Finding added. A state finding goes on a board agenda." }))
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            Text("Audits")
        } footer: {
            if let cycle = a.cycle { Text(cycle) }
        }
        SafetyRulesSection(rules: a.rules)
    }
}

private struct SafetyCertificationSections: View {
    let a: SafetyScreens.AuditsScreen

    var body: some View {
        Section {
            let certified: String = a.certifiedThisYear ? "Certified this year" : "Not certified this year"
            let symbol: String = a.certifiedThisYear ? "checkmark.seal" : "exclamationmark.circle"
            Label(certified, systemImage: symbol)
                .foregroundStyle(a.certifiedThisYear ? Color.green : Color.orange)
            ForEach(a.certifications) { c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.year).fontWeight(.semibold)
                    Text("Certified \(safetyDay(c.certifiedOn))\(c.certifiedBy.map { " by \($0)" } ?? "").").font(.footnote)
                    Text("Allotment used as the law allows: \(SafetyScreens.yesNo(c.allotmentUsed)).").font(.footnote)
                    if let kept = c.keptAt { Text("Kept at \(kept).").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            if a.certifications.isEmpty { Text("No certification is recorded.").foregroundStyle(.secondary) }
        } footer: {
            Text(SafetyScreens.certifyOnWebsite)
        }
        SafetyRulesSection(rules: a.rules.filter { $0.code.hasPrefix("cert") || $0.code.hasPrefix("money") })
    }
}

// MARK: - People

struct SafetyPeopleView: View {
    var body: some View {
        SafetyPage("Officers and training", closed: "Officers and training are kept by Safety and Security staff.", load: { () async throws -> SafetyPeopleBoth? in
            let p = SafetyScreens.PeopleScreen(json: try await Backend.shared.call(.ss_people, .object([:])))
            guard p.allowed else { return nil }
            var people: [SafetyScreens.Option] = []
            if p.canManage { people = await safetyPeople() }
            return SafetyPeopleBoth(screen: p, people: people)
        }) { both, ask in
            let p = both.screen
            SafetyIntro(text: "How each campus is covered by an armed officer, staff training, the public information officer and the sheriff's meetings, for \(p.year).")
            Section("Officers at each campus") {
                ForEach(p.coverage) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.name).fontWeight(.semibold)
                        Text(c.how ?? "Not recorded").font(.footnote)
                        if let kind = c.officerKind { Text("\(kind): \(c.officers ?? 0)").font(.footnote) }
                        if let alt = c.alternativeStandard { Text("Alternative standard: \(alt)").font(.footnote).foregroundStyle(.secondary) }
                        Text(c.state).font(.footnote).foregroundStyle(c.state == "Covered" ? Color.secondary : Color.orange)
                        if p.canManage {
                            Button("Change it") {
                                ask(SafetyAction(title: "Officers at \(c.name), \(p.year)", fields: SafetyScreens.coverageFields(c),
                                                 steps: { SafetyScreens.coverageSteps(c, year: p.year, $0) }, done: { _ in "Saved." }))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
            Section {
                Text(p.trainingLine ?? "No training count is recorded.")
                if p.trainingShort > 0 {
                    Text("\(p.trainingShort) more to reach the target.").font(.footnote).foregroundStyle(Color.orange)
                }
                if p.canManage {
                    Button("Record a training count") {
                        ask(SafetyAction(title: "Record a training count", fields: SafetyScreens.trainingFields(today: p.today),
                                         steps: { SafetyScreens.trainingSteps($0) }, done: { _ in "Count recorded." }))
                    }
                }
            } header: {
                Text("Staff training")
            } footer: {
                Text("The names stay in the training system. This keeps only the count.")
            }
            Section("Public information officer and the sheriff") {
                ForEach(p.pio, id: \.label) { line in
                    LabeledContent(line.label, value: line.value)
                }
                if let regs = p.marshalRegsOn { LabeledContent("Marshal regulations adopted", value: safetyDay(regs)) }
                ForEach(Array(p.sheriffMeetings.enumerated()), id: \.offset) { _, m in
                    Text(safetyJoin(["Sheriff meeting \(safetyDay(m.on))", m.person, m.note.isEmpty ? nil : m.note])).font(.footnote)
                }
                if p.canManage {
                    Button("Record an appointment or meeting") {
                        ask(SafetyAction(title: "Record an appointment or meeting", fields: SafetyScreens.logPeopleFields(today: p.today, people: both.people),
                                         steps: { SafetyScreens.logPeopleSteps($0) }, done: { _ in "Recorded." }))
                    }
                }
            }
            SafetyRulesSection(rules: p.rules)
        }
    }
}

struct SafetyPeopleBoth: Sendable {
    var screen: SafetyScreens.PeopleScreen
    var people: [SafetyScreens.Option]
}

// MARK: - Equipment

struct SafetyEquipmentView: View {
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Safety equipment", key: campus, closed: "You don't see safety equipment here.", load: { try await load() }, top: {
            Section {
                SafetyCampusPicker(campuses: campuses, campus: $campus, every: "Every campus")
            } footer: {
                Text("Panic alerts, radios, key boxes and the rest at each campus, with each one's tests. A test that fails opens a report, and a repair opens in Maintenance.")
            }
        }) { e, ask in
            if !e.manageable.isEmpty {
                Section {
                    Button("Add equipment") {
                        ask(SafetyAction(title: "Add equipment", fields: SafetyScreens.equipmentFields(e, item: nil, campus: campus.isEmpty ? nil : campus),
                                         steps: { SafetyScreens.equipmentSteps(e, item: nil, $0) }, done: { _ in "Saved." }))
                    }
                }
            }
            ForEach(e.campuses) { c in
                Section {
                    if c.items.isEmpty { Text("No equipment is recorded.").foregroundStyle(.secondary) }
                    ForEach(c.items) { i in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(i.name)
                            Text([i.location, i.state, i.lastTest.map { "Last test \(safetyDay($0))" }].compactMap { $0 }.joined(separator: ". ") + ".")
                                .font(.footnote)
                                .foregroundStyle(i.state.contains("due") || i.state.contains("Never") || i.state.contains("Failed") ? Color.orange : Color.secondary)
                            HStack {
                                if c.canTest && i.status == "In service" {
                                    Button("Record a test") {
                                        ask(SafetyAction(title: "Test: \(i.name)", fields: SafetyScreens.testFields(today: e.today), submit: "Record the test",
                                                         steps: { SafetyScreens.testSteps(item: i.id, $0) },
                                                         done: { _ in "Recorded. A failed test opens a report, and a repair opens in Maintenance." }))
                                    }
                                }
                                if c.canManage {
                                    Button("Change it") {
                                        ask(SafetyAction(title: "Change: \(i.name)", fields: SafetyScreens.equipmentFields(e, item: i, campus: nil),
                                                         steps: { SafetyScreens.equipmentSteps(e, item: i, $0) }, done: { _ in "Saved." }))
                                    }
                                }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                } header: {
                    Text(c.name)
                } footer: {
                    Text("\(c.panicAlerts) of \(SafetyScreens.count(c.classrooms, "classroom has", "classrooms have")) a silent panic alert.")
                }
            }
            SafetyRulesSection(rules: e.rules)
        }
    }

    private func load() async throws -> SafetyScreens.EquipmentScreen? {
        if campuses.isEmpty { campuses = try await safetyCampuses() }
        let e = SafetyScreens.EquipmentScreen(json: try await Backend.shared.call(.ss_equipment, .object([
            "p_campus": SafetyScreens.opt(campus.isEmpty ? nil : campus)])))
        return e.allowed ? e : nil
    }
}

// MARK: - Threat teams

struct SafetyThreatTeamsView: View {
    @State private var tab = "Teams"

    var body: some View {
        SafetyPage("Threat teams", key: tab, closed: "Threat teams are kept by Safety and Security staff and each campus's principals.",
                   load: { () async throws -> SafetyTeamsBoth? in
            let t = SafetyScreens.TeamsScreen(json: try await Backend.shared.call(.ss_teams, .object(["p_campus": .null])))
            guard t.allowed else { return nil }
            var people: [SafetyScreens.Option] = []
            if tab == "Teams" && t.teams.contains(where: \.canManage) { people = await safetyPeople() }
            return SafetyTeamsBoth(screen: t, people: people)
        }, top: {
            Section {
                SafetyTabs(tabs: ["Teams", "Process log"], tab: $tab)
            } footer: {
                Text("Each campus's behavioral threat assessment team, its training, and the process log the team keeps. The case itself is in Sentinel.")
            }
        }) { both, ask in
            let t = both.screen
            if tab == "Process log" {
                Section {
                    ForEach(t.teams) { team in
                        NavigationLink {
                            SafetyThreatLogView(campus: team.campus, name: team.campusName)
                        } label: {
                            SafetyRow(title: team.campusName, detail: team.canOpenLog ? "Open the process log" : "The log opens only to people named for this campus")
                        }
                    }
                } footer: {
                    Text("The log holds the days each required step happened, and nothing about the student or the threat. Every opening is written down.")
                }
            } else {
                if let counsel = t.counsel { SafetyIntro(text: counsel) }
                ForEach(t.teams) { team in
                    SafetyTeamSection(t: t, team: team, people: both.people, ask: ask)
                }
                SafetyRulesSection(rules: t.rules)
            }
        }
    }
}

private struct SafetyTeamSection: View {
    let t: SafetyScreens.TeamsScreen
    let team: SafetyScreens.Team
    let people: [SafetyScreens.Option]
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            if team.members.isEmpty { Text("No member is recorded.").foregroundStyle(.secondary) }
            ForEach(team.members) { m in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(m.name), \(m.role)")
                    let trained: String = m.trainedOn.map { safetyJoin(["Trained \(safetyDay($0))", m.trainedBy.map { "by \($0)" }]) } ?? "Not trained yet."
                    Text(trained).font(.footnote).foregroundStyle(m.trainedOn == nil ? Color.orange : Color.secondary)
                    if team.canManage {
                        HStack {
                            Button("Change") {
                                ask(SafetyAction(title: "Change: \(m.name)", intro: "Serving on the team does not open the process log. The Director names who may open it on Setup.",
                                                 fields: SafetyScreens.memberFields(t, member: m, people: []),
                                                 steps: { SafetyScreens.memberSteps(t, campus: team.campus, member: m, people: [], $0) }, done: { _ in "Member saved." }))
                            }
                            Button("Left the team") {
                                ask(SafetyAction(title: "Left the team", fields: SafetyScreens.dayFields("Left on", today: t.today),
                                                 confirm: "\(m.name) leaves the team on that day. Any grant to the log stays until the Director ends it.",
                                                 steps: { SafetyScreens.daySteps(.ss_end_team_member, id: m.id, dayKey: "p_left_on", $0) },
                                                 done: { _ in "Recorded. Any grant to the log stays until the Director ends it." }))
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            if team.canManage {
                Button("Add a member") {
                    ask(SafetyAction(title: "Add a member: \(team.campusName)", intro: "Serving on the team does not open the process log. The Director names who may open it on Setup.",
                                     fields: SafetyScreens.memberFields(t, member: nil, people: people),
                                     steps: { SafetyScreens.memberSteps(t, campus: team.campus, member: nil, people: people, $0) },
                                     done: { _ in "Member saved." }))
                }
                .disabled(people.isEmpty)
                Button("Board action") {
                    ask(SafetyAction(title: "Board action: \(team.campusName)", fields: SafetyScreens.boardActionFields(team),
                                     steps: { SafetyScreens.boardActionSteps(team, $0) }, done: { _ in "Saved." }))
                }
            }
        } header: {
            Text(team.campusName)
        } footer: {
            Text(SafetyTeamSection.footer(team))
        }
    }

    static func footer(_ team: SafetyScreens.Team) -> String {
        var words = team.hasChair ? "The team has a chair." : "The team has no chair yet."
        if team.untrained > 0 { words += " \(SafetyScreens.count(team.untrained, "member is", "members are")) not trained." }
        words += team.boardActionOn.map { " The board established it \(safetyDay($0))." } ?? " No board action is recorded."
        return words
    }
}

/// One campus's process log: days and outcome categories only. It opens only by a grant given by name, or for the
/// superintendent after the student-record notice; nothing from it leaves this screen.
private struct SafetyThreatLogView: View {
    let campus: String
    let name: String
    @State private var show = "Open"

    var body: some View {
        SafetyPage("Process log", key: show, closed: "This log opens only to people the district named for \(name). Ask the Safety and Security Director.",
                   load: { () async throws -> SafetyThreatBoth? in
            let x = SafetyScreens.ThreatLog(json: try await Backend.shared.call(.ss_threat_log, .object(["p_campus": .string(campus), "p_show": .string(show)])))
            if x.needsNotice {
                return SafetyThreatBoth(log: x, notice: SafetyScreens.RecordNotice(json: try await Backend.shared.call(.record_notice, .object(["p_class": .string("student")]))))
            }
            return x.allowed ? SafetyThreatBoth(log: x, notice: nil) : nil
        }, top: {
            Section {
                SafetyTabs(tabs: ["Open", "Closed", "All"], tab: $show)
            }
        }) { both, ask in
            let x = both.log
            if let notice = both.notice {
                Section {
                    Text(notice.title).font(.headline)
                    Text(notice.text)
                    Text(notice.logged).font(.footnote).foregroundStyle(.secondary)
                    Button("I understand. Open it") {
                        ask(SafetyAction(title: notice.title, intro: notice.text, fields: [], submit: "Acknowledge", confirm: notice.logged,
                                         steps: { _ in [SafetyScreens.Step(.acknowledge_record_notice, .object(["p_class": .string("student")]))] },
                                         done: { _ in "Acknowledged. The log opens now." }))
                    }
                }
            } else {
                SafetyIntro(text: x.says)
                if let counsel = x.counsel { SafetyIntro(text: counsel) }
                if x.canRecord {
                    Section {
                        Button("Open an entry") {
                            ask(SafetyAction(title: "Open an entry", intro: "The log holds days and outcome categories only: no student, no narrative.",
                                             fields: SafetyScreens.openEntryFields(today: x.today), submit: "Open it",
                                             steps: { SafetyScreens.openEntrySteps(campus: campus, $0) }, done: { _ in "Entry opened." }))
                        }
                    }
                }
                Section {
                    if x.entries.isEmpty { Text("No entry to show.").foregroundStyle(.secondary) }
                    ForEach(x.entries) { e in
                        NavigationLink {
                            SafetyThreatEntryView(campus: campus, id: e.id)
                        } label: {
                            SafetyRow(title: e.sentinelRef.map { "Sentinel \($0)" } ?? "Entry", detail: e.line, warn: e.late > 0)
                        }
                    }
                } footer: {
                    Text("A step still open \(SafetyScreens.count(x.stepDays, "day", "days")) after the entry opened shows late. That is the district's practice; the law sets no number of days except that a serious risk is reported to the superintendent at once.")
                }
                SafetyRulesSection(rules: x.rules)
            }
        }
    }
}

struct SafetyTeamsBoth: Sendable {
    var screen: SafetyScreens.TeamsScreen
    var people: [SafetyScreens.Option]
}

struct SafetyThreatBoth: Sendable {
    var log: SafetyScreens.ThreatLog
    var notice: SafetyScreens.RecordNotice?
}

private struct SafetyThreatEntryView: View {
    let campus: String
    let id: String

    var body: some View {
        SafetyPage("Log entry", closed: "This entry isn't yours to open.", load: { () async throws -> SafetyScreens.ThreatLog? in
            var x = SafetyScreens.ThreatLog(json: try await Backend.shared.call(.ss_threat_log, .object(["p_campus": .string(campus), "p_show": .string("All")])))
            x.entries = x.entries.filter { $0.id == id }
            return x.allowed && !x.entries.isEmpty ? x : nil
        }) { x, ask in
            if let e = x.entries.first {
                Section {
                    Text(e.line)
                    if let ref = e.sentinelRef { LabeledContent("Sentinel case", value: ref) }
                    LabeledContent("Special education", value: SafetyScreens.yesNo(e.specialEducation))
                    LabeledContent("Threat to a campus", value: SafetyScreens.yesNo(e.threatToCampus))
                    LabeledContent("Outcome", value: e.outcome ?? "Not decided")
                } footer: {
                    Text("The case is in Sentinel. Nothing about the student or the threat is kept here.")
                }
                Section("Steps") {
                    ForEach(e.steps) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.label)
                            let words: String = s.doneOn.map { "\(s.state), \(safetyDay($0))" } ?? s.state
                            Text(words).font(.footnote).foregroundStyle(s.state == "Late" ? Color.red : Color.secondary)
                            if x.canRecord && e.closedOn == nil && s.needed {
                                let verb: String = s.doneOn == nil ? "Record" : "Change"
                                Button(verb) {
                                    ask(SafetyAction(title: s.label, fields: [SafetyScreens.Field("on", "Done on", .date, required: true, value: s.doneOn ?? x.today)],
                                                     steps: { SafetyScreens.threatStepSteps(entry: e.id, step: s.step, $0) }, done: { _ in "Step recorded." }))
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
                if x.canRecord && e.closedOn == nil {
                    Section {
                        Button("Outcome and answers") {
                            ask(SafetyAction(title: "Outcome and answers", intro: "A serious risk is reported to the superintendent at once. Record that day on the step.",
                                             fields: SafetyScreens.outcomeFields(e), steps: { SafetyScreens.outcomeSteps(e, $0) }, done: { _ in "Saved." }))
                        }
                        Button("Close the entry") {
                            ask(SafetyAction(title: "Close the entry", fields: SafetyScreens.dayFields("Closed on", today: x.today), submit: "Close it",
                                             confirm: "The entry closes. It stays in the log; nothing is deleted.",
                                             steps: { SafetyScreens.daySteps(.ss_close_threat_entry, id: e.id, dayKey: "p_closed_on", $0) },
                                             done: { _ in "Entry closed." }))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Events

struct SafetyEventsView: View {
    @State private var show = "Coming"
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Events", key: show + campus, closed: "Events are kept by Safety and Security staff and each campus's principals.",
                   load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Coming", "Past", "All"], tab: $show)
                SafetyCampusPicker(campuses: campuses, campus: $campus, every: "Every campus")
            } footer: {
                Text("Games, festivals and other events: the security and medical plan, the incident commander, equipment and officers each one needs.")
            }
        }) { both, ask in
            let x = both.screen
            if x.canManage {
                Section {
                    Button("Plan an event") {
                        ask(SafetyAction(title: "Plan an event", fields: SafetyScreens.eventFields(nil, campuses: campuses, campus: campus.isEmpty ? nil : campus, people: both.people),
                                         steps: { SafetyScreens.eventSteps(nil, campuses: campuses, people: both.people, $0) }, done: SafetyScreens.eventSaved))
                    }
                }
            }
            Section {
                if x.events.isEmpty { Text("No event to show.").foregroundStyle(.secondary) }
                ForEach(x.events) { v in
                    NavigationLink {
                        SafetyEventView(id: v.id)
                    } label: {
                        SafetyRow(title: v.title, detail: "\(v.campusName), \(safetyDay(v.eventOn)). \(v.state).",
                                  more: v.problems.joined(separator: " "), warn: !v.problems.isEmpty)
                    }
                }
            } footer: {
                if let rule = x.rule { Text(rule.asks) }
            }
        }
    }

    private func load() async throws -> SafetyEventsBoth? {
        if campuses.isEmpty { campuses = try await safetyCampuses() }
        let x = SafetyScreens.EventsScreen(json: try await Backend.shared.call(.ss_events, .object([
            "p_campus": SafetyScreens.opt(campus.isEmpty ? nil : campus), "p_show": .string(show)])))
        guard x.allowed else { return nil }
        var people: [SafetyScreens.Option] = []
        if x.canManage { people = await safetyPeople() }
        return SafetyEventsBoth(screen: x, people: people)
    }
}

struct SafetyEventsBoth: Sendable {
    var screen: SafetyScreens.EventsScreen
    var people: [SafetyScreens.Option]
}

private struct SafetyEventView: View {
    let id: String

    var body: some View {
        SafetyPage("Event", closed: "This event isn't yours to see.", load: { () async throws -> SafetyEventsBoth? in
            var x = SafetyScreens.EventsScreen(json: try await Backend.shared.call(.ss_events, .object(["p_campus": .null, "p_show": .string("All")])))
            x.events = x.events.filter { $0.id == id }
            guard x.allowed, !x.events.isEmpty else { return nil }
            var people: [SafetyScreens.Option] = []
            if x.canManage { people = await safetyPeople() }
            return SafetyEventsBoth(screen: x, people: people)
        }) { both, ask in
            let x = both.screen
            if let v = x.events.first {
                Section {
                    Text(v.title).font(.headline)
                    LabeledContent("Campus", value: v.campusName)
                    LabeledContent("Day", value: safetyDay(v.eventOn))
                    if let venue = v.venue { LabeledContent("Where", value: venue) }
                    if let n = v.expected { LabeledContent("People expected", value: String(n)) }
                    if let n = v.attended { LabeledContent("People who came", value: String(n)) }
                    LabeledContent("Incident commander", value: v.commanderName ?? "Not named yet")
                    LabeledContent("Security and medical plan", value: v.planKeptAt ?? (v.planNeeded ? "Needed, not recorded" : "Not needed"))
                    LabeledContent("Safety equipment checked", value: v.equipmentReady ? "Yes" : "No")
                    LabeledContent("Officers", value: "\(v.officers ?? 0) of \(v.officersNeeded) needed")
                    LabeledContent("State", value: v.status)
                    if let note = v.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                } footer: {
                    let still: String = v.problems.isEmpty ? "Nothing more is needed for this event." : "Still to do: \(v.problems.joined(separator: " "))"
                    Text(still)
                }
                if x.canManage {
                    Section {
                        Button("Change it") {
                            ask(SafetyAction(title: "Change: \(v.title)", fields: SafetyScreens.eventFields(v, campuses: [], campus: nil, people: both.people),
                                             steps: { SafetyScreens.eventSteps(v, campuses: [], people: both.people, $0) }, done: SafetyScreens.eventSaved))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Incidents

struct SafetyIncidentsView: View {
    @State private var tab = "Incidents"
    @State private var show = "Open"
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Incidents", key: tab + show + campus, closed: closedWords, load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Incidents", "Reunification", "Notice templates"], tab: $tab)
                if tab == "Incidents" {
                    SafetyTabs(tabs: ["Open", "Closed", "All"], tab: $show)
                    SafetyCampusPicker(campuses: campuses, campus: $campus, every: "Every campus")
                }
            } footer: {
                Text("What happened in a line, the reports and notices it calls for, the after-action review, and reunification. This is not an alerting tool: alerts and lockdowns go through the district's own systems.")
            }
        }) { both, ask in
            if let t = both.templates {
                SafetyTemplatesSections(t: t, ask: ask)
            } else if let x = both.incidents {
                if tab == "Reunification" {
                    SafetyReunificationSections(x: x, campuses: campuses, ask: ask)
                } else {
                    SafetyIncidentListSections(x: x, campuses: campuses, campus: campus, events: both.events, ask: ask)
                }
            }
        }
    }

    private var closedWords: String {
        tab == "Notice templates" ? "The notice templates aren't yours to see." : "Incidents are kept by Safety and Security staff and each campus's principals."
    }

    private func load() async throws -> SafetyIncidentsBoth? {
        if campuses.isEmpty { campuses = try await safetyCampuses() }
        if tab == "Notice templates" {
            let t = SafetyScreens.Templates(json: try await Backend.shared.call(.ss_notice_templates, .object([:])))
            return t.allowed ? SafetyIncidentsBoth(incidents: nil, templates: t, events: []) : nil
        }
        let x = SafetyScreens.IncidentsScreen(json: try await Backend.shared.call(.ss_incidents, .object([
            "p_campus": SafetyScreens.opt(tab == "Incidents" && !campus.isEmpty ? campus : nil),
            "p_show": .string(tab == "Reunification" ? "All" : show)])))
        guard x.allowed else { return nil }
        var events: [SafetyScreens.Option] = []
        if x.canRecord && tab == "Incidents" {
            let e = SafetyScreens.EventsScreen(json: (try? await Backend.shared.call(.ss_events, .object(["p_campus": .null, "p_show": .string("All")]))) ?? .null)
            events = e.events.map { SafetyScreens.Option($0.id, "\($0.title), \(safetyDay($0.eventOn))") }
        }
        return SafetyIncidentsBoth(incidents: x, templates: nil, events: events)
    }
}

struct SafetyIncidentsBoth: Sendable {
    var incidents: SafetyScreens.IncidentsScreen?
    var templates: SafetyScreens.Templates?
    var events: [SafetyScreens.Option]
}

private struct SafetyIncidentListSections: View {
    let x: SafetyScreens.IncidentsScreen
    let campuses: [SafetyScreens.Option]
    let campus: String
    let events: [SafetyScreens.Option]
    let ask: (SafetyAction) -> Void

    var body: some View {
        if x.canRecord {
            Section {
                Button("Log an incident") {
                    ask(SafetyAction(title: "Log an incident", intro: "This records what happened. It sends no alert and no message.",
                                     fields: SafetyScreens.logIncidentFields(x, campuses: campuses, campus: campus.isEmpty ? nil : campus, events: events),
                                     submit: "Log it", steps: { SafetyScreens.logIncidentSteps($0) }, done: SafetyScreens.incidentLogged))
                }
            }
        }
        Section {
            if x.incidents.isEmpty { Text("No incident to show.").foregroundStyle(.secondary) }
            ForEach(x.incidents) { i in
                NavigationLink {
                    SafetyIncidentView(id: i.id)
                } label: {
                    SafetyRow(title: "\(i.kind), \(i.campusName)", detail: "\(SafetyScreens.moment(i.occurredAt)). \(i.state).",
                              more: i.what, warn: i.state == "Reports due")
                }
            }
        } footer: {
            if let police = x.police { Text(police) }
        }
        if let rule = x.rule { SafetyRulesSection(rules: [rule]) }
    }
}

private struct SafetyIncidentView: View {
    let id: String

    var body: some View {
        SafetyPage("Incident", closed: "This incident isn't yours to see.", load: { () async throws -> SafetyScreens.IncidentsScreen? in
            var x = SafetyScreens.IncidentsScreen(json: try await Backend.shared.call(.ss_incidents, .object(["p_campus": .null, "p_show": .string("All")])))
            x.incidents = x.incidents.filter { $0.id == id }
            return x.allowed && !x.incidents.isEmpty ? x : nil
        }) { x, ask in
            if let i = x.incidents.first {
                Section {
                    Text("\(i.kind), \(i.campusName)").font(.headline)
                    LabeledContent("When", value: SafetyScreens.moment(i.occurredAt))
                    Text(i.what)
                    if let ev = i.eventTitle { LabeledContent("At", value: ev) }
                    LabeledContent("State", value: i.state)
                    if let on = i.afterActionOn { Text("After-action review \(safetyDay(on))\(i.afterActionKeptAt.map { ", kept at \($0)" } ?? "").").font(.footnote) }
                    if let closed = i.closedOn { Text("Closed \(safetyDay(closed)).").font(.footnote) }
                } footer: {
                    Text(SafetyIncidentView.next(i))
                }
                Section {
                    if i.notices.isEmpty { Text("No report or notice yet.").foregroundStyle(.secondary) }
                    ForEach(i.notices) { n in
                        SafetyNoticeRow(x: x, incident: i, notice: n, ask: ask)
                    }
                } header: {
                    Text("Reports and notices")
                } footer: {
                    let approved: String = x.templatesApproved ? "The notice templates are approved by counsel." : "The notice templates are not yet approved by counsel. Every draft says so."
                    Text(approved)
                }
                if i.closedOn == nil && x.canRecord {
                    Section {
                        Button("Add a report or notice") {
                            ask(SafetyAction(title: "Add a report or notice", fields: SafetyScreens.addNoticeFields(x), submit: "Add it",
                                             steps: { SafetyScreens.addNoticeSteps(incident: i.id, $0) },
                                             done: { _ in "Added. A parent or staff notice starts as a draft from the template." }))
                        }
                        if i.afterActionOn == nil {
                            Button("After-action review") {
                                let fields = SafetyScreens.afterActionFields(today: x.today)
                                ask(SafetyAction(title: "After-action review", fields: fields,
                                                 steps: { SafetyScreens.updateIncidentSteps(incident: i.id, fields: fields, $0) }, done: { _ in "Review recorded." }))
                            }
                        }
                        Button("Start reunification") {
                            ask(SafetyAction(title: "Start reunification", intro: "The roster shows only to the person the district named for this campus. No copy is kept on the phone.",
                                             fields: SafetyScreens.startReunificationFields(campuses: [], campus: i.campus), submit: "Start it",
                                             confirm: "Reunification starts at \(i.campusName). The person named for the campus can open the roster.",
                                             steps: { SafetyScreens.startReunificationSteps(campus: i.campus, incident: i.id, $0) },
                                             done: { _ in "Started. The person named for the campus can open the roster." }))
                        }
                        if i.state == "Ready to close" {
                            Button("Close the incident") {
                                let fields = SafetyScreens.closeIncidentFields(today: x.today)
                                ask(SafetyAction(title: "Close the incident", fields: fields, submit: "Close it",
                                                 confirm: "The incident closes. Its reports and notices stay on the record.",
                                                 steps: { SafetyScreens.updateIncidentSteps(incident: i.id, fields: fields, $0) }, done: { _ in "Incident closed." }))
                            }
                        }
                    }
                }
            }
        }
    }

    static func next(_ i: SafetyScreens.Incident) -> String {
        if i.closedOn != nil { return "Nothing more is needed." }
        let due = i.notices.filter { $0.required && $0.doneAt == nil }.map(\.kind)
        if !due.isEmpty { return "Next: \(due.joined(separator: ", ")). Record each one here once it is made or sent." }
        if i.afterActionOn == nil { return "Next: the after-action review." }
        return "Next: close it."
    }
}

private struct SafetyNoticeRow: View {
    let x: SafetyScreens.IncidentsScreen
    let incident: SafetyScreens.Incident
    let notice: SafetyScreens.Notice
    let ask: (SafetyAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            let heading: String = notice.required ? "\(notice.kind), required" : notice.kind
            let waiting: String = notice.drafted ? "A draft waits." : "Not made yet."
            let record: String = notice.drafted ? "Record it sent" : "Record it made"
            Text(heading).fontWeight(.semibold)
            if let at = notice.doneAt {
                Text("Done \(SafetyScreens.moment(at))\(notice.doneBy.map { " by \($0)" } ?? "")\(notice.how.map { ": \($0)" } ?? "").").font(.footnote)
            } else {
                Text(waiting).font(.footnote).foregroundStyle(Color.orange)
            }
            if let title = notice.title { Text(title).font(.footnote) }
            if let body = notice.body { Text(body).font(.footnote).foregroundStyle(.secondary).lineLimit(6) }
            if let counsel = notice.counsel { Text(counsel).font(.footnote).foregroundStyle(Color.orange) }
            HStack {
                if notice.drafted && notice.doneAt == nil && x.canRecord && incident.closedOn == nil {
                    Button("Edit the draft") {
                        ask(SafetyAction(title: "Draft: \(notice.kind)", intro: notice.counsel ?? "Send it through the district's own messaging, then record it sent here.",
                                         fields: SafetyScreens.draftFields(notice), submit: "Save the draft",
                                         steps: { SafetyScreens.draftSteps(notice, $0) }, done: { _ in "Draft saved. Nothing was sent." }))
                    }
                }
                if x.canRecordNotice(notice, in: incident) {
                    Button(record) {
                        ask(SafetyAction(title: "Record: \(notice.kind)", intro: SafetyScreens.noticeWho(notice, campus: incident.campusName),
                                         fields: SafetyScreens.noticeDoneFields(notice), submit: "Record it",
                                         confirm: SafetyScreens.noticeWho(notice, campus: incident.campusName),
                                         steps: { SafetyScreens.noticeDoneSteps(notice, $0) }, done: { _ in "Recorded." }))
                    }
                }
            }
            .buttonStyle(.borderless)
        }
    }
}

private struct SafetyReunificationSections: View {
    let x: SafetyScreens.IncidentsScreen
    let campuses: [SafetyScreens.Option]
    let ask: (SafetyAction) -> Void

    var body: some View {
        if x.canRecord {
            Section {
                Button("Start a practice reunification") {
                    ask(SafetyAction(title: "Start a practice reunification", intro: "The roster shows only to the person the district named for the campus. No copy is kept on the phone.",
                                     fields: SafetyScreens.startReunificationFields(campuses: campuses, campus: nil), submit: "Start it",
                                     steps: { SafetyScreens.startReunificationSteps(campus: nil, incident: nil, $0) },
                                     done: { _ in "Started. The person named for the campus can open the roster." }))
                }
            }
        }
        Section {
            if x.reunifications.isEmpty { Text("No reunification is recorded.").foregroundStyle(.secondary) }
            ForEach(x.reunifications) { r in
                VStack(alignment: .leading, spacing: 3) {
                    NavigationLink {
                        SafetyRosterView(id: r.id)
                    } label: {
                        SafetyRow(title: r.practice ? "\(r.campusName), practice" : r.campusName, detail: r.site,
                                  more: safetyJoin(["Started \(SafetyScreens.moment(r.startedAt))", r.endedAt.map { "ended \(SafetyScreens.moment($0))" } ?? "under way"]),
                                  warn: r.endedAt == nil)
                    }
                    if r.endedAt == nil && x.canRecord {
                        Button("End it", role: .destructive) {
                            ask(SafetyAction(title: "End the reunification", fields: [], submit: "End it",
                                             confirm: "Reunification at \(r.campusName) ends now. The roster closes to new releases.",
                                             steps: { _ in [SafetyScreens.Step(.ss_end_reunification, .object(["p_id": .string(r.id), "p_ended_at": .null]))] },
                                             done: { _ in "Reunification ended." }))
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        } footer: {
            Text("The roster opens only to the person the district named for the campus. Every opening is written down.")
        }
    }
}

/// The reunification roster, for the one person named for the campus. Students' names show here and nowhere else on
/// the phone: not in Siri, Spotlight, a widget or a notification.
private struct SafetyRosterView: View {
    let id: String

    var body: some View {
        SafetyPage("Reunification", closed: "This reunification isn't yours to open.", load: { () async throws -> SafetyScreens.Roster? in
            let r = SafetyScreens.Roster(json: try await Backend.shared.call(.ss_reunification, .object(["p_id": .string(id)])))
            return r.allowed ? r : nil
        }) { r, ask in
            Section {
                Text(r.site).font(.headline)
                let ended: String = r.ended ? " It has ended." : ""
                Text("\(r.campusName). \(SafetyScreens.count(r.released, "student", "students")) released." + ended)
            }
            if let students = r.students {
                Section("Roster") {
                    if students.isEmpty { Text("No student on the roster.").foregroundStyle(.secondary) }
                    ForEach(students) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.name).fontWeight(.semibold)
                            Text("Grade \(s.grade). May go with: \(s.pickupAdults.isEmpty ? "no one listed" : s.pickupAdults.joined(separator: ", ")).")
                                .font(.footnote)
                            if !s.askFirst.isEmpty {
                                Text("Ask the office first: \(s.askFirst.joined(separator: ", ")).").font(.footnote).foregroundStyle(Color.orange)
                            }
                            if !s.notAllowed.isEmpty {
                                Text("Not allowed, by court order: \(s.notAllowed.joined(separator: ", ")).").font(.footnote).foregroundStyle(Color.red)
                            }
                            if let at = s.releasedAt {
                                Text("Released to \(s.releasedTo ?? "") \(SafetyScreens.moment(at))\(s.releasedBy.map { " by \($0)" } ?? "").")
                                    .font(.footnote).foregroundStyle(Color.green)
                            } else if r.canRelease {
                                Button("Release") {
                                    ask(SafetyAction(title: "Release \(s.name)", intro: "Check the adult's photo identification first. An adult not on the pickup list needs a reason.",
                                                     fields: SafetyScreens.releaseFields(s), submit: "Release",
                                                     confirm: "\(s.name) is recorded as released to the adult you named.",
                                                     steps: { SafetyScreens.releaseSteps(reunification: id, s, $0) }, done: { _ in "Released." }))
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            } else {
                Section { Text(r.says ?? "The roster is closed.").foregroundStyle(.secondary) }
            }
        }
    }
}

private struct SafetyTemplatesSections: View {
    let t: SafetyScreens.Templates
    let ask: (SafetyAction) -> Void

    var body: some View {
        SafetyIntro(text: t.says)
        Section {
            let approved: String = t.approved ? "Approved by counsel" : "Not yet approved by counsel"
            let symbol: String = t.approved ? "checkmark.seal" : "exclamationmark.circle"
            Label(approved, systemImage: symbol)
                .foregroundStyle(t.approved ? Color.green : Color.orange)
        } footer: {
            if !t.approved { Text("Every draft says so until the district records counsel's approval in Settings.") }
        }
        ForEach(t.templates) { x in
            Section(x.kind) {
                Text(x.title).fontWeight(.semibold)
                Text(x.body).font(.footnote)
                if let at = x.updatedAt {
                    Text("Changed \(safetyDay(at))\(x.updatedBy.map { " by \($0)" } ?? "").").font(.footnote).foregroundStyle(.secondary)
                }
                if t.canEdit {
                    Button("Change it") {
                        ask(SafetyAction(title: "Template: \(x.kind)", intro: "Counsel reviews these before the district relies on them. Nothing is sent from here.",
                                         fields: SafetyScreens.templateFields(x), steps: { SafetyScreens.templateSteps(x, $0) }, done: { _ in "Template saved." }))
                    }
                }
            }
        }
    }
}

// MARK: - Evidence

struct SafetyEvidenceView: View {
    @State private var tab = "Reports"
    @State private var show = "Filed"
    @State private var campus = ""
    @State private var campuses: [SafetyScreens.Option] = []

    var body: some View {
        SafetyPage("Evidence and reports", key: tab + show + campus, closed: closedWords, load: { try await load() }, top: {
            Section {
                SafetyTabs(tabs: ["Reports", "Binder index", "Public sheet"], tab: $tab)
                if tab == "Binder index" {
                    SafetyTabs(tabs: ["Filed", "Removed"], tab: $show)
                    SafetyCampusPicker(campuses: campuses, campus: $campus, every: "District")
                }
            } footer: {
                Text("The binder index, the reports monitors, the board and the superintendent ask for, and the facts the public may verify. A report shows what is on file, what is missing and what is due. Nothing is sent from here.")
            }
        }) { both, ask in
            switch tab {
            case "Binder index":
                if let b = both.binder { SafetyBinderSections(b: b, show: show, campus: campus, ask: ask) }
            case "Public sheet":
                if let s = both.sheet { SafetyPublicSheetSections(s: s) }
            default:
                if let list = both.reports { SafetyReportListSections(list: list) }
            }
        }
    }

    private var closedWords: String {
        switch tab {
        case "Binder index": return "The binder index isn't yours to see."
        case "Public sheet": return "The public verification sheet isn't yours to see."
        default: return "No report is yours to make."
        }
    }

    private func load() async throws -> SafetyEvidenceBoth? {
        if campuses.isEmpty { campuses = try await safetyCampuses() }
        switch tab {
        case "Binder index":
            let b = SafetyScreens.Binder(json: try await Backend.shared.call(.ss_evidence, .object([
                "p_campus": SafetyScreens.opt(campus.isEmpty ? nil : campus), "p_show": .string(show)])))
            return b.allowed ? SafetyEvidenceBoth(reports: nil, binder: b, sheet: nil) : nil
        case "Public sheet":
            let s = SafetyScreens.PublicSheet(json: try await Backend.shared.call(.ss_public_sheet, .object(["p_year": .null])))
            return s.allowed ? SafetyEvidenceBoth(reports: nil, binder: nil, sheet: s) : nil
        default:
            let l = SafetyScreens.ReportList(json: try await Backend.shared.call(.ss_report_list, .object([:])))
            return l.allowed ? SafetyEvidenceBoth(reports: l, binder: nil, sheet: nil) : nil
        }
    }
}

struct SafetyEvidenceBoth: Sendable {
    var reports: SafetyScreens.ReportList?
    var binder: SafetyScreens.Binder?
    var sheet: SafetyScreens.PublicSheet?
}

private struct SafetyReportListSections: View {
    let list: SafetyScreens.ReportList
    @State private var campus: String
    @State private var year: String

    init(list: SafetyScreens.ReportList) {
        self.list = list
        _campus = State(initialValue: list.campuses.first?.value ?? "")
        _year = State(initialValue: list.year)
    }

    var body: some View {
        SafetyIntro(text: list.says)
        Section {
            if !list.campuses.isEmpty {
                Picker("Campus, for a campus's report", selection: $campus) {
                    ForEach(list.campuses) { c in Text(c.label).tag(c.value) }
                }
            }
            if list.years.count > 1 {
                Picker("Year", selection: $year) {
                    ForEach(list.years, id: \.self) { Text($0).tag($0) }
                }
            }
        }
        Section("Reports") {
            ForEach(list.reports) { r in
                NavigationLink {
                    SafetyReportView(kind: r.kind, campus: r.oneCampus ? campus : nil, year: year)
                } label: {
                    SafetyRow(title: r.kind, detail: safetyJoin(["For \(r.forWhom)", r.oneCampus ? "one campus" : nil]), more: r.about)
                }
            }
        }
    }
}

private struct SafetyReportView: View {
    let kind: String
    let campus: String?
    let year: String

    var body: some View {
        SafetyPage(kind, closed: "This report isn't yours to make.", load: { () async throws -> SafetyScreens.Report? in
            let r = SafetyScreens.Report(json: try await Backend.shared.call(.ss_report, .object([
                "p_kind": .string(kind), "p_campus": SafetyScreens.opt(campus?.isEmpty == false ? campus : nil),
                "p_year": SafetyScreens.opt(year.isEmpty ? nil : year)])))
            return r.allowed ? r : nil
        }) { r, _ in
            Section {
                Text(r.kind).font(.headline)
                if let name = r.campusName { LabeledContent("For", value: name) }
                LabeledContent("Year", value: r.year)
                if !r.forWhom.isEmpty { LabeledContent("Made for", value: r.forWhom) }
                if !r.says.isEmpty { Text(r.says).font(.footnote) }
                if let by = r.madeBy { Text("Made \(SafetyScreens.moment(r.madeAt)) by \(by).").font(.footnote).foregroundStyle(.secondary) }
            } footer: {
                if let w = r.watermark { Text(w) }
            }
            SafetyStampSection(stamp: r.stamp)
            ForEach(r.sections) { s in
                Section(s.title) {
                    ForEach(Array(s.lines.enumerated()), id: \.offset) { _, line in
                        if line.label.isEmpty {
                            Text(line.value).font(.footnote)
                        } else {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(line.label)
                                if !line.value.isEmpty { Text(line.value).font(.footnote).foregroundStyle(.secondary) }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct SafetyBinderSections: View {
    let b: SafetyScreens.Binder
    let show: String
    let campus: String
    let ask: (SafetyAction) -> Void

    var body: some View {
        SafetyStampSection(stamp: b.stamp)
        if b.canFile && show == "Filed" {
            Section {
                Button("File a paper") {
                    ask(SafetyAction(title: "File a paper: \(b.campusName)",
                                     intro: "A line says what the paper is and where it is kept. Never copy a paper's text here, and never a student's name. To file a scanned copy in Documents, file it on the website.",
                                     fields: SafetyScreens.fileFields(b), submit: "File it",
                                     steps: { SafetyScreens.fileSteps(b, campus: campus.isEmpty ? nil : campus, $0) }, done: { _ in "Filed in the binder index." }))
                }
            } footer: {
                Text("Pick the duty it answers, or a topic when it answers no one duty.")
            }
        }
        Section(b.campusName) {
            if b.lines.isEmpty { Text(show == "Filed" ? "Nothing is filed yet." : "Nothing was removed.").foregroundStyle(.secondary) }
            ForEach(b.lines) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.title)
                    Text([p.requirementLabel ?? p.topic, p.datedOn.map { "Dated \(safetyDay($0))" }, p.heldAt.map { "Kept at \($0)" },
                          p.documentTitle.map { "In Documents: \($0)" }].compactMap { $0 }.joined(separator: ". ") + ".")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let removed = p.removedOn {
                        Text("Removed \(safetyDay(removed))\(p.removedBy.map { " by \($0)" } ?? "")\(p.removedReason.map { ": \($0)" } ?? "").")
                            .font(.footnote)
                    } else if b.canFile {
                        Button("Remove it", role: .destructive) {
                            ask(SafetyAction(title: "Remove from the binder index", fields: SafetyScreens.reasonField(), submit: "Remove it",
                                             confirm: "The line stays on record as removed, with your reason.",
                                             steps: { SafetyScreens.reasonSteps(.ss_remove_evidence, id: p.id, $0) },
                                             done: { _ in "Removed. The line stays on record as removed." }))
                        }
                        .buttonStyle(.borderless)
                    } else if let by = p.filedBy {
                        Text("Filed by \(by).").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct SafetyPublicSheetSections: View {
    let s: SafetyScreens.PublicSheet

    var body: some View {
        SafetyIntro(text: s.says)
        if let counsel = s.counsel { SafetyIntro(text: counsel) }
        Section("What the public may verify, \(s.year)") {
            ForEach(s.items) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(item.n). \(item.asks)")
                    Text(item.answer).fontWeight(.semibold)
                    if let d = item.detail { Text(d).font(.footnote).foregroundStyle(.secondary) }
                }
            }
        }
        if let rule = s.rule { SafetyRulesSection(rules: [rule]) }
    }
}

// MARK: - What the rules ask

struct SafetyRulesView: View {
    var body: some View {
        SafetyPage("What the rules ask", closed: "Nothing to show.", load: { () async throws -> SafetyScreens.RulesScreen? in
            let r = SafetyScreens.RulesScreen(json: try await Backend.shared.call(.ss_rules, .object([:])))
            return r.allowed ? r : nil
        }) { r, _ in
            SafetyIntro(text: "Each duty this stack tracks, the law, rule or guidance it comes from, and the day that source was read. \(r.note)")
            ForEach(Array(r.topics.enumerated()), id: \.offset) { _, t in
                Section(t.topic) {
                    ForEach(t.rules) { rule in
                        VStack(alignment: .leading, spacing: 2) {
                            SafetyRuleLines(rule: rule)
                            Text(rule.cadence.map { "How often: \($0)" } ?? "Not on a date").font(.footnote).foregroundStyle(.secondary)
                            Text(rule.readOn.map { "Read \(safetyDay($0))" } ?? "Not yet read").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Section("Sources") {
                ForEach(r.sources) { s in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.citation.isEmpty ? s.title : s.citation).fontWeight(.semibold)
                        if !s.title.isEmpty { Text(s.title).font(.footnote) }
                        Text(s.read ?? "Not read at its source. Nothing is built on it until it is.")
                            .font(.footnote).foregroundStyle(s.read == nil ? Color.orange : Color.secondary)
                        if let link = s.url, let url = URL(string: link) {
                            Link("Read the source", destination: url).font(.footnote)
                        }
                    }
                }
                ShareListButton(stack: "safety", screen: "What the rules ask", records: ListDownload.records(r.sources))
            }
            Section("How long records are kept") {
                ForEach(r.retention) { k in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.what)
                        Text("\(k.series): \(k.period) \(k.basis)").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
