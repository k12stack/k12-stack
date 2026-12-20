import SwiftUI
import K12StackCore

// Safety and Security on the phone, first part (0275): Today, the weekly door walk, re-checks and reporting a door or
// lock. Each calls the stack's own functions (0261, 0262), which check again who may and keep the read log.

struct SafetyTodayView: View {
    @State private var today: Safety.Today?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let today, today.allowed {
                    content(today)
                } else if today != nil {
                    Section { Text("Safety and Security opens for the district's safety team and each campus's principals.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading Safety") }
                }
            }
        }
        .glassList()
        .navigationTitle("Safety today")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ today: Safety.Today) -> some View {
        if let district = today.district {
            Section {
                LabeledContent("Overdue", value: "\(district.overdue)")
                    .foregroundStyle(district.overdue > 0 ? Color.red : Color.primary)
                LabeledContent("Due in 30 days", value: "\(district.dueSoon)")
                ForEach(district.next) { item in
                    DutyRow(item: item)
                }
            } header: {
                Text("The district's own duties, \(today.year)")
            }
        }
        ForEach(today.campuses) { campus in
            Section {
                if campus.overdue > 0 || campus.dueSoon > 0 {
                    Text("\(campus.overdue) overdue, \(campus.dueSoon) due in the next 30 days.")
                        .foregroundStyle(campus.overdue > 0 ? Color.red : Color.primary)
                }
                ForEach(campus.next) { item in
                    DutyRow(item: item)
                }
                if campus.doors > 0 {
                    NavigationLink(value: Route.safetyDoors(campus.id)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("\(campus.doors) exterior doors", systemImage: "door.left.hand.closed")
                            Text(campus.doorLine).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if campus.toRecheck > 0 || campus.openReports > 0 {
                    NavigationLink(value: Route.safetyReports(campus.id)) {
                        Label("Door and lock reports", systemImage: "lock.trianglebadge.exclamationmark")
                    }
                }
                if let drill = campus.nextDrill {
                    Label("Next drill: \(drill)", systemImage: "figure.walk.motion")
                }
                if campus.drillsToLog > 0 {
                    Label(Self.drillsWords(campus.drillsToLog), systemImage: "square.and.pencil")
                        .foregroundStyle(Color.orange)
                }
                if campus.reunifying {
                    Label("A reunification is under way", systemImage: "person.2.wave.2.fill").foregroundStyle(Color.red)
                } else if campus.openIncidents > 0 {
                    Label(Self.incidentWords(campus.openIncidents), systemImage: "exclamationmark.bubble")
                }
            } header: {
                Text(campus.name)
            } footer: {
                if let principal = campus.principal {
                    Text("Principal: \(principal)")
                }
            }
        }
    }

    private static func drillsWords(_ n: Int) -> String {
        n == 1 ? "1 planned drill waits to be logged on the website" : "\(n) planned drills wait to be logged on the website"
    }

    private static func incidentWords(_ n: Int) -> String {
        n == 1 ? "1 open incident" : "\(n) open incidents"
    }

    private func load() async {
        do {
            today = Safety.Today(json: try await Backend.shared.call(.ss_today, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct DutyRow: View {
    let item: Safety.DutyItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
            HStack {
                Text(item.state)
                    .foregroundStyle(item.state == "Overdue" ? Color.red : Color.secondary)
                if let due = item.due {
                    Text("· due \(PlainDay.words(due))").foregroundStyle(.secondary)
                }
                if let owner = item.owner {
                    Text("· \(owner)").foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The weekly walk of every exterior door in use. With no campus, the campuses the person may walk.
struct SafetyDoorsView: View {
    let campus: String?
    @State private var campuses: [Safety.WalkCampus]?
    @State private var problem: String?

    var body: some View {
        Group {
            if let campus {
                DoorWalkView(campus: campus)
            } else {
                List {
                    GlassRows {
                        if let campuses {
                            if campuses.isEmpty {
                                Section { Text("You aren't named to walk the doors at any campus.").foregroundStyle(.secondary) }
                            }
                            Section {
                                ForEach(campuses) { c in
                                    NavigationLink(value: Route.safetyDoors(c.id)) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(c.name).fontWeight(.semibold)
                                            Text("\(c.doors) doors. This week: \(c.week.lowercased()).")
                                                .font(.footnote)
                                                .foregroundStyle(c.week == "Due this week" ? Color.orange : Color.secondary)
                                        }
                                    }
                                }
                            }
                        } else if let problem {
                            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                        } else {
                            Section { ProgressView("Loading the campuses") }
                        }
                    }
                }
                .glassList()
                .navigationTitle("Door inspection")
                .navigationBarTitleDisplayMode(.inline)
                .task { await load() }
                .refreshable { await load() }
            }
        }
    }

    private func load() async {
        do {
            campuses = Safety.walkCampuses(try await Backend.shared.call(.ss_door_walk, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct DoorWalkView: View {
    let campus: String
    @Environment(\.dismiss) private var dismiss
    @State private var walk: Safety.Walk?
    @State private var answers: [String: Safety.DoorAnswer] = [:]
    @State private var duringSchoolHours = true
    @State private var note = ""
    @State private var problem: String?
    @State private var done: String?
    @State private var working = false

    var body: some View {
        Form {
            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    Button("Done") { dismiss() }
                }
            } else if let walk, walk.allowed {
                form(walk)
            } else if walk != nil {
                Section { Text("You aren't named to walk the doors at this campus.").foregroundStyle(.secondary) }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else {
                Section { ProgressView("Loading the doors") }
            }
        }
        .navigationTitle(walk?.name ?? "Door inspection")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ walk: Safety.Walk) -> some View {
        Section {
            Text("This week: \(walk.week.lowercased()).")
            Toggle("During school hours", isOn: $duringSchoolHours)
        } footer: {
            Text("Check that every exterior door is closed, latched and locked. A door with a problem becomes a report that goes to repair, then a re-check.")
        }
        ForEach(walk.doors) { door in
            let binding = Binding<Safety.DoorAnswer>(
                get: { answers[door.id] ?? Safety.DoorAnswer() },
                set: { answers[door.id] = $0 })
            Section {
                Picker("Door \(door.number)", selection: binding.ok) {
                    Text("Not yet").tag(Bool?.none)
                    Text("Secure").tag(Bool?.some(true))
                    Text("Problem").tag(Bool?.some(false))
                }
                .pickerStyle(.segmented)
                if binding.wrappedValue.ok == false {
                    Picker("What's wrong", selection: binding.problem) {
                        Text("Choose").tag("")
                        ForEach(walk.problems, id: \.self) { p in
                            Text(p).tag(p)
                        }
                    }
                    TextField("Note (optional, name no one)", text: binding.note, axis: .vertical)
                }
            } header: {
                if door.primaryEntrance {
                    Text("Door \(door.number), main entrance")
                } else {
                    Text("Door \(door.number)")
                }
            } footer: {
                if let open = door.openReport {
                    Text("\(door.location). Already reported: \(open).")
                } else {
                    Text(door.location)
                }
            }
        }
        Section {
            TextField("Note on the walk (optional)", text: $note, axis: .vertical)
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        Section {
            Button {
                Task { await save(walk) }
            } label: {
                if working { ProgressView() } else { Text("Record the walk") }
            }
            .disabled(working || Safety.walkArgs(walk, answers: answers, duringSchoolHours: duringSchoolHours, note: note) == nil)
        } footer: {
            Text("Answer for every door to record the walk.")
        }
    }

    private func load() async {
        do {
            walk = Safety.Walk(json: try await Backend.shared.call(.ss_door_walk, .object(["p_campus": .string(campus)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save(_ walk: Safety.Walk) async {
        guard let args = Safety.walkArgs(walk, answers: answers, duringSchoolHours: duringSchoolHours, note: note) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.ss_record_inspection, args)
            if reply["allowed"]?.bool == true {
                done = Safety.walkRecorded(reply)
                problem = nil
            } else {
                problem = Safety.walkRecorded(reply)
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A campus's open door and lock reports; with an id, the one report, to re-check or mark fixed.
struct SafetyReportsView: View {
    let campus: String?
    var report: String? = nil
    @State private var reports: [Safety.Report]?
    @State private var canWork = false
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let reports {
                    let shown = report.map { id in reports.filter { $0.id == id } } ?? reports
                    if shown.isEmpty {
                        let none: String = report == nil ? "No open reports." : "This report is closed or isn't yours to see."
                        Section { Text(none).foregroundStyle(.secondary) }
                    }
                    ForEach(shown) { r in
                        ReportSection(report: r, canWork: canWork) { await load() }
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the reports") }
                }
            }
        }
        .glassList()
        .navigationTitle("Door and lock reports")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            var args: [String: JSONValue] = ["p_show": .string("Open")]
            if let campus { args["p_campus"] = .string(campus) }
            let result = Safety.reports(try await Backend.shared.call(.ss_deficiencies, .object(args)))
            reports = result.reports
            canWork = result.canWork
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct ReportSection: View {
    let report: Safety.Report
    let canWork: Bool
    let reload: () async -> Void
    @State private var note = ""
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(report.what): \(report.problem)").fontWeight(.semibold)
                if let detail = report.detail { Text(detail).font(.subheadline) }
                if let place = report.place { Text(place).font(.footnote).foregroundStyle(.secondary) }
            }
            LabeledContent("Status", value: report.status)
            if let wo = report.workOrder {
                NavigationLink(value: Route.workOrder(wo)) {
                    Label("Work order \(wo)", systemImage: "wrench.and.screwdriver")
                }
            }
            if let fixedBy = report.fixedBy {
                Text("Fixed by \(fixedBy)\(report.fixNote.map { ": " + $0 } ?? "")").font(.footnote)
            }
            if report.awaitingRecheck, let due = report.recheckDue {
                Text("Re-check due \(PlainDay.words(due))")
                    .font(.footnote)
                    .foregroundStyle(report.recheckLate ? Color.red : Color.secondary)
            }
            if canWork && (report.awaitingRecheck && report.mineToRecheck || report.status == "Reported") {
                let prompt: String = report.awaitingRecheck ? "What you found (needed if it fails)" : "What was done to fix it"
                TextField(prompt, text: $note, axis: .vertical)
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                if report.awaitingRecheck {
                    HStack {
                        Button("It passes") { Task { await send(.ss_recheck_deficiency, Safety.recheckArgs(id: report.id, passed: true, note: note)) } }
                            .buttonStyle(.borderedProminent)
                        Button("It still fails") { Task { await send(.ss_recheck_deficiency, Safety.recheckArgs(id: report.id, passed: false, note: note)) } }
                            .buttonStyle(.bordered)
                    }
                    .disabled(working)
                } else {
                    Button("Mark it fixed") { Task { await send(.ss_mark_fixed, Safety.markFixedArgs(id: report.id, note: note)) } }
                        .buttonStyle(.bordered)
                        .disabled(working)
                }
            }
            ForEach(report.steps) { step in
                Text("\(PlainDay.words(step.at)), \(step.by): \(step.step)\(step.note.map { ". " + $0 } ?? "")")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(report.campus)
        } footer: {
            if report.awaitingRecheck && !report.mineToRecheck {
                Text("No one re-checks their own fix, so someone else checks this one.")
            }
        }
    }

    private func send(_ call: ServerCall, _ args: JSONValue) async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(call, args)
            if reply["allowed"]?.bool == true {
                problem = nil
                note = ""
                await reload()
            } else {
                problem = reply["reason"]?.string ?? "K12 Stack did not take it."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Any member of staff reports a door or lock that isn't right. They say where; they don't see the register.
struct SafetyReportProblemView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var options: Safety.ReportOptions?
    @State private var campus = ""
    @State private var kind = ""
    @State private var detail = ""
    @State private var place = ""
    @State private var problem: String?
    @State private var done = false
    @State private var working = false

    var body: some View {
        Form {
            if done {
                Section {
                    Label("Reported. The campus is told, and a repair is opened when it needs one.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                    Button("Done") { dismiss() }
                }
            } else if let options, options.allowed {
                Section {
                    Picker("Campus", selection: $campus) {
                        Text("Choose one").tag("")
                        ForEach(options.campuses) { c in
                            Text(c.name).tag(c.id)
                        }
                    }
                    Picker("What's wrong", selection: $kind) {
                        Text("Choose one").tag("")
                        ForEach(options.problems, id: \.self) { p in
                            Text(p).tag(p)
                        }
                    }
                    TextField("Where (the door, the hall, the room)", text: $place)
                    TextField("What's wrong, in a sentence", text: $detail, axis: .vertical)
                } footer: {
                    Text("Don't name anyone.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
                Section {
                    Button {
                        Task { await send() }
                    } label: {
                        if working { ProgressView() } else { Text("Send the report") }
                    }
                    .disabled(working || Safety.reportArgs(campus: campus, problem: kind, detail: detail, place: place) == nil)
                }
            } else if options != nil {
                Section { Text("Reporting a door or lock isn't open to you in K12 Stack.").foregroundStyle(.secondary) }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else {
                Section { ProgressView() }
            }
        }
        .navigationTitle("Report a door or lock")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            options = Safety.ReportOptions(json: try await Backend.shared.call(.ss_report_options, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        guard let args = Safety.reportArgs(campus: campus, problem: kind, detail: detail, place: place) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.ss_report_deficiency, args)
            if reply["allowed"]?.bool == true {
                done = true
                problem = nil
            } else {
                problem = reply["reason"]?.string ?? "K12 Stack did not take the report."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
