import K12StackCore
import SwiftUI

// The Employee Stack (app id `campus`) on the phone (0291): the website's My day, My HR, Absences, Subs, Staff, Access,
// Sub jobs, My schedule and My profile, rebuilt for the phone. Each reads the same server functions the website reads,
// which return only what the person sees there. Every change is read back first and then goes through the website's
// own function, which checks again who may. A time punch is the employee's own; nothing here sends money out or
// changes a payroll step or bank details, and none of it is offered to Siri, Spotlight or a widget.

private func campusTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

private func campusProblem(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
}

private func campusDone(_ text: String) -> some View {
    Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
}

private func campusToday() -> String { CampusScreens.isoDay(Date()) }

private func campusGreeting() -> String {
    let hour = Calendar.current.component(.hour, from: Date())
    return hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
}

private let campusAbsencesScreen = AppArea.Screen(stack: "campus", screen: "Absences", title: "Absences", symbol: "calendar.badge.minus")
private let campusSubsScreen = AppArea.Screen(stack: "campus", screen: "Subs", title: "Sub jobs to fill", symbol: "person.badge.clock")
private let campusMyHRScreen = AppArea.Screen(stack: "campus", screen: "My HR", title: "My HR", symbol: "person.text.rectangle")
private let campusSubJobsScreen = AppArea.Screen(stack: "campus", screen: "Sub jobs", title: "Sub jobs", symbol: "calendar")
private let campusScheduleScreen = AppArea.Screen(stack: "campus", screen: "My schedule", title: "My schedule", symbol: "calendar.badge.clock")

/// One absence in a list.
private struct CampusAbsenceRow: View {
    let absence: CampusScreens.Absence
    var showWho = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if showWho, let name = absence.name {
                Text(name).fontWeight(.semibold)
                if let title = absence.title {
                    Text(title).font(.footnote).foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                Text(absence.whenWords)
                Spacer()
                Text(absence.status)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(campusTone(absence.statusTone))
            }
            Text(absence.leaveWords).font(.footnote).foregroundStyle(.secondary)
            Text(absence.subWords()).font(.footnote).foregroundStyle(campusTone(absence.subTone))
            if let note = absence.note {
                Text("“\(note)”").font(.footnote)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - My day

struct CampusMyDayView: View {
    @State private var day: CampusScreens.MyDay?
    @State private var problem: String?
    @State private var note: String?
    @State private var requesting = false
    @State private var quick: CampusScreens.QuickRequest.Kind?
    @State private var removing: CampusScreens.Person?

    var body: some View {
        List {
            GlassRows {
                if let day, day.allowed {
                    if day.isSub && day.positionTitle == nil {
                        Section {
                            Text("Your sub jobs, schedule and profile are under Sub jobs.")
                            NavigationLink(value: Route.screen(campusSubJobsScreen)) {
                                Label("Open Sub jobs", systemImage: "calendar")
                            }
                        }
                    } else {
                        content(day)
                    }
                } else if let day {
                    Section { Text(day.reason ?? "My day is for district staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading your day") }
                }
            }
        }
        .glassList()
        .navigationTitle("My day")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $requesting) {
            NavigationStack {
                CampusLeaveForm(favorites: day?.favorites ?? []) { words in
                    note = words
                    requesting = false
                    Task { await load() }
                }
            }
        }
        .sheet(item: quickBinding) { kind in
            NavigationStack {
                CampusQuickRequestForm(kind: kind.kind, campusId: day?.campusId, requestedBy: day?.name) { words in
                    note = words
                    quick = nil
                }
            }
        }
        .confirmationDialog("Remove from your favorite subs?", isPresented: removingShown, titleVisibility: .visible,
                            presenting: removing) { person in
            Button("Remove \(person.name)", role: .destructive) {
                Task { await unfavorite(person) }
            }
            Button("Not yet", role: .cancel) {}
        } message: { _ in
            Text("Your favorites get the first look at your sub jobs before they go to every sub.")
        }
    }

    /// A sheet needs an identifiable item; the kind of quick form is wrapped in one.
    private struct QuickSheet: Identifiable {
        var kind: CampusScreens.QuickRequest.Kind
        var id: String { kind.rawValue }
    }

    private var quickBinding: Binding<QuickSheet?> {
        Binding(get: { quick.map { QuickSheet(kind: $0) } }, set: { quick = $0?.kind })
    }

    private var removingShown: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }

    @ViewBuilder private func content(_ d: CampusScreens.MyDay) -> some View {
        let today = campusToday()
        Section {
            Text("\(campusGreeting()), \(d.firstName)").font(.title2.weight(.semibold))
            if !d.subtitle.isEmpty {
                Text(d.subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        if let note {
            Section { campusDone(note) }
        }
        Section {
            Text(d.nextWords(today: today))
            Button {
                requesting = true
            } label: {
                Label("Request leave", systemImage: "calendar.badge.plus")
            }
            Button {
                quick = .workOrder
            } label: {
                Label("Work order for Maintenance", systemImage: "wrench.and.screwdriver")
            }
            Button {
                quick = .ticket
            } label: {
                Label("Tech ticket for IT", systemImage: "desktopcomputer")
            }
        } header: {
            Text("Who's on first")
        }
        Section {
            LabeledContent("Next payday", value: d.nextPay.map { CampusScreens.dayWords($0) } ?? "Not set yet")
            if let pay = d.payWords {
                LabeledContent("Pay", value: pay)
            } else if let type = d.payType {
                LabeledContent("Pay", value: type)
            }
            if let trs = d.trsYears {
                LabeledContent("TRS service", value: "\(MaintenanceScreens.quantity(trs)) years")
            }
            if let here = d.yearsHere {
                LabeledContent("With the district", value: "\(MaintenanceScreens.quantity(here)) years")
            }
            if !d.training.isEmpty {
                LabeledContent("Required training", value: "\(d.trainingDone) of \(d.training.count) done")
                    .foregroundStyle(d.trainingOverdue.isEmpty ? Color.primary : Color.red)
            }
            LabeledContent("Certificates", value: d.credentials.isEmpty ? "None on file" : "\(d.credentials.count)")
                .foregroundStyle(d.renewals.isEmpty ? Color.primary : Color.red)
            NavigationLink(value: Route.screen(campusMyHRScreen)) {
                Label("How my pay is figured", systemImage: "person.text.rectangle")
            }
        } header: {
            Text("The numbers")
        }
        if let leader = d.leader {
            Section {
                Text(leader.nextWords)
                LabeledContent("Out today", value: "\(leader.out.count) of \(leader.staff) staff")
                if leader.jobs > 0 {
                    LabeledContent("Subs today", value: "\(leader.filled) of \(leader.jobs)")
                        .foregroundStyle(leader.open > 0 || leader.unfilled > 0 ? Color.orange : Color.green)
                }
                ForEach(leader.out) { absence in
                    CampusAbsenceRow(absence: absence, showWho: true)
                }
                if leader.mayApprove || d.has("campus.absence.view") {
                    NavigationLink(value: Route.screen(campusAbsencesScreen)) {
                        Label(leader.mayApprove ? "Waiting for you: \(leader.pending.count)" : "Who is out", systemImage: "calendar.badge.minus")
                    }
                }
                if d.has("campus.sub.fill") {
                    NavigationLink(value: Route.screen(campusSubsScreen)) {
                        Label("Open sub jobs, next 2 weeks: \(leader.openNextTwoWeeks)", systemImage: "person.badge.clock")
                    }
                }
            } header: {
                Text(leader.heading)
            }
        }
        if let clock = d.mine {
            TimeClockSection(clock: clock) { words in
                note = words
                Task { await load() }
            }
        }
        Section {
            let shown = d.upcoming(today: today)
            if shown.isEmpty {
                Text("Nothing coming up.").foregroundStyle(.secondary)
            }
            ForEach(shown) { absence in
                CampusAbsenceRow(absence: absence)
            }
            NavigationLink(value: Route.screen(campusAbsencesScreen)) {
                Label("All my absences", systemImage: "calendar")
            }
        } header: {
            Text("My absences")
        }
        Section {
            if d.balances.isEmpty {
                Text("No leave granted yet this year.").foregroundStyle(.secondary)
            }
            ForEach(d.balances) { balance in
                LabeledContent(balance.name, value: balance.words)
            }
        } header: {
            Text("My leave")
        } footer: {
            Text("State personal leave carries over (TEC 22.003).")
        }
        Section {
            if d.stubs.isEmpty {
                Text("No paychecks loaded yet. They come from the payroll system.").foregroundStyle(.secondary)
            }
            ForEach(d.stubs) { stub in
                NavigationLink {
                    CampusStubView(stub: stub)
                } label: {
                    LabeledContent(CampusScreens.dayWords(stub.payDate), value: "\(CampusScreens.money(stub.net)) net")
                }
            }
        } header: {
            Text("Paychecks")
        } footer: {
            Text("Loaded from payroll after each pay run. Questions about deductions go to payroll; questions about your rate go to Human Resources.")
        }
        Section {
            if d.training.isEmpty {
                Text("No required training set up.").foregroundStyle(.secondary)
            }
            ForEach(d.training) { training in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(training.title)
                        Spacer()
                        Text(training.status).font(.footnote.weight(.semibold)).foregroundStyle(campusTone(training.tone))
                    }
                    Text(training.dueWords).font(.footnote).foregroundStyle(.secondary)
                    if let basis = training.basis {
                        Text(basis).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            NavigationLink("My courses") { CampusMyCoursesView() }
        } header: {
            Text("Required training")
        }
        Section {
            if d.credentials.isEmpty {
                Text("None on file.").foregroundStyle(.secondary)
            }
            ForEach(d.credentials) { credential in
                VStack(alignment: .leading, spacing: 3) {
                    Text(credential.credential)
                    if let number = credential.number {
                        Text("Number \(number)").font(.footnote).foregroundStyle(.secondary)
                    }
                    Text(credential.expiresWords).font(.footnote).foregroundStyle(campusTone(credential.tone))
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("My certificates and licenses")
        }
        if !d.favorites.isEmpty {
            Section {
                ForEach(d.favorites) { person in
                    HStack {
                        Text(person.name)
                        Spacer()
                        Button("Remove", role: .destructive) {
                            removing = person
                        }
                        .buttonStyle(.borderless)
                    }
                }
            } header: {
                Text("My favorite subs")
            } footer: {
                Text("Your favorites get the first look at your sub jobs before they go to every sub.")
            }
        }
    }

    private func load() async {
        do {
            day = CampusScreens.MyDay(json: try await Backend.shared.call(.my_day, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func unfavorite(_ person: CampusScreens.Person) async {
        do {
            let args: JSONValue = .object(["p_sub": .string(person.id), "p_scope": .string("me"), "p_on": .bool(false)])
            let result = CampusScreens.outcome(try await Backend.shared.call(.sub_favorite, args), "Removed \(person.name) from your favorites.")
            note = result.ok ? result.words : nil
            problem = result.ok ? nil : result.words
            removing = nil
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One paycheck: earnings, what came out, and what the district paid for the person.
struct CampusStubView: View {
    let stub: CampusScreens.Stub

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Gross", value: CampusScreens.money(stub.gross))
                    LabeledContent("Taken out", value: CampusScreens.money(stub.takenOut))
                    LabeledContent("Net pay", value: CampusScreens.money(stub.net)).foregroundStyle(Color.green)
                    if let start = stub.periodStart {
                        Text("Pay period \(CampusScreens.span(start, stub.periodEnd))").font(.footnote).foregroundStyle(.secondary)
                    }
                    if let hours = stub.hours {
                        LabeledContent("Hours", value: MaintenanceScreens.quantity(hours))
                    }
                }
                Section {
                    ForEach(Array(stub.earnings.enumerated()), id: \.offset) { _, line in
                        LabeledContent(line.name, value: CampusScreens.money(line.amount))
                    }
                } header: {
                    Text("Earnings")
                }
                Section {
                    ForEach(Array(stub.mine.enumerated()), id: \.offset) { _, line in
                        LabeledContent(line.pretax ? "\(line.name) (before tax)" : line.name, value: CampusScreens.money(line.amount))
                    }
                } header: {
                    Text("Taken out of your pay")
                }
                if !stub.districtPaid.isEmpty {
                    Section {
                        ForEach(Array(stub.districtPaid.enumerated()), id: \.offset) { _, line in
                            LabeledContent(line.name, value: CampusScreens.money(line.amount))
                        }
                    } header: {
                        Text("Paid by the district for you")
                    }
                }
                Section {
                    Text("From \(stub.source). Questions about deductions go to payroll; questions about your rate go to Human Resources. Texas districts in TRS usually don't withhold Social Security; Medicare applies to staff hired after March 1986.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .glassList()
        .navigationTitle("Paycheck, \(CampusScreens.dayWords(stub.payDate))")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// My day's Work order for Maintenance and Tech ticket for IT, read back before they are sent.
struct CampusQuickRequestForm: View {
    let kind: CampusScreens.QuickRequest.Kind
    let campusId: String?
    let requestedBy: String?
    let onSent: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var draft: CampusScreens.QuickRequest
    @State private var options: CampusScreens.RequestOptions?
    @State private var guides: [StaffHelp.Guide] = []
    @State private var jpeg: Data?
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    init(kind: CampusScreens.QuickRequest.Kind, campusId: String?, requestedBy: String?, onSent: @escaping @MainActor (String) -> Void) {
        self.kind = kind
        self.campusId = campusId
        self.requestedBy = requestedBy
        self.onSent = onSent
        _draft = State(initialValue: CampusScreens.QuickRequest(kind: kind))
    }

    var body: some View {
        Form {
            if let options, !options.allowed {
                Section { Text(options.reason ?? "Work orders and tech tickets are sent by district staff.").foregroundStyle(.secondary) }
            } else {
                Section {
                    TextField(kind == .workOrder ? "What's wrong (Room 118 is too warm)" : "What's wrong (projector won't turn on)",
                              text: $draft.title, axis: .vertical)
                    Picker("Campus", selection: $draft.campusKey) {
                        Text("Choose one").tag("")
                        ForEach(options?.campuses ?? []) { place in
                            Text(place.name).tag(place.key)
                        }
                    }
                    TextField(kind == .workOrder ? "Room or area" : "Room or area (optional)", text: $draft.room)
                    Picker("Kind of problem", selection: $draft.category) {
                        Text("Choose one").tag("")
                        ForEach(categories, id: \.self) { category in
                            Text(category).tag(category)
                        }
                    }
                    Picker("How urgent", selection: $draft.priority) {
                        ForEach(draft.urgencies, id: \.self) { level in
                            Text(level).tag(level)
                        }
                    }
                    TextField("Details (optional)", text: $draft.detail, axis: .vertical)
                } footer: {
                    Text(kind == .workOrder
                         ? "Emergency means a safety problem: water, gas, power, a broken lock on an outside door. Maintenance sets the response time from how urgent it is."
                         : "Never put a password in a ticket. For a locked account, choose Account and access.")
                }
                PhotoToSendSection(jpeg: $jpeg)
                GuideSuggestionsSection(guides: guides) {
                    onSent("Glad that worked. Nothing was sent.")
                }
                let problems = draft.problems
                if !problems.isEmpty {
                    Section {
                        ForEach(problems, id: \.self) { line in
                            Text(line).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if let problem {
                    Section { campusProblem(problem) }
                }
                Section {
                    Button {
                        confirming = true
                    } label: {
                        if working { ProgressView() } else { Text(kind == .workOrder ? "Send to Maintenance" : "Send to IT") }
                    }
                    .disabled(working || draft.args(requestedBy: requestedBy) == nil)
                }
            }
        }
        .navigationTitle(kind == .workOrder ? "Work order" : "Tech ticket")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .task { await loadOptions() }
        .task(id: "\(draft.title)|\(draft.detail)") {
            if let found = await GuideSuggestionsSection.look(title: draft.title, detail: draft.detail, workOrder: kind == .workOrder) { guides = found }
        }
        .confirmationDialog(draft.readBack(campusName: campusName), isPresented: $confirming, titleVisibility: .visible) {
            Button(kind == .workOrder ? "Send to Maintenance" : "Send to IT") {
                Task { await send() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var categories: [String] {
        kind == .workOrder ? (options?.workOrderCategories ?? []) : (options?.ticketCategories ?? [])
    }

    private var campusName: String? {
        options?.campuses.first { $0.key == draft.campusKey }?.name
    }

    private func loadOptions() async {
        guard options == nil else { return }
        do {
            let loaded = CampusScreens.RequestOptions(json: try await Backend.shared.call(.campus_app_request_options, .object([:])))
            options = loaded
            if draft.campusKey.isEmpty, let key = loaded.key(forCampus: campusId) { draft.campusKey = key }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        guard let args = draft.args(requestedBy: requestedBy) else { return }
        working = true
        defer { working = false }
        do {
            let call: ServerCall = kind == .workOrder ? .create_work_order : .create_it_ticket
            let answer = try await Backend.shared.call(call, args)
            let result = CampusScreens.quickSent(answer, kind: kind)
            if result.ok {
                // It is sent either way; only the photo can fail, and it can be added again from the request.
                if let jpeg, let id = answer["id"]?.string, let stopped = await model.addPhoto(jpeg, to: id) {
                    onSent("\(result.words) The photo wasn't kept: \(stopped)")
                } else {
                    onSent(result.words)
                }
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's Request leave form, for the person, or for a staff member when the campus office enters it.
struct CampusLeaveForm: View {
    let favorites: [CampusScreens.Person]
    let staff: [CampusScreens.StaffMember]?
    let onSent: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: CampusScreens.LeaveRequest
    @State private var types: [CampusScreens.LeaveType] = []
    @State private var typesProblem: String?
    @State private var hasEnd = false
    @State private var ends = Date()
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    init(favorites: [CampusScreens.Person] = [], staff: [CampusScreens.StaffMember]? = nil,
         onSent: @escaping @MainActor (String) -> Void) {
        self.favorites = favorites
        self.staff = staff
        self.onSent = onSent
        var request = CampusScreens.LeaveRequest(forStaff: staff != nil)
        request.starts = CampusLeaveForm.nextWeekday()
        _draft = State(initialValue: request)
    }

    /// The next school weekday after today, as the website's form starts.
    static func nextWeekday(calendar: Calendar = .current) -> Date {
        var day = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        while calendar.isDateInWeekend(day) {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return day
    }

    var body: some View {
        Form {
            if let staff {
                Section {
                    Picker("Staff member", selection: $draft.person) {
                        Text("Choose one").tag("")
                        ForEach(staff) { member in
                            Text("\(member.name) · \(member.title)").tag(member.id)
                        }
                    }
                }
            }
            Section {
                Picker("Leave", selection: $draft.leaveType) {
                    Text("Choose one").tag("")
                    ForEach(types) { type in
                        Text(type.name).tag(type.id)
                    }
                }
                if let typesProblem {
                    campusProblem(typesProblem)
                }
                DatePicker("First day", selection: $draft.starts, displayedComponents: .date)
                Toggle("More than one day", isOn: $hasEnd)
                if hasEnd {
                    DatePicker("Last day", selection: $ends, in: draft.starts..., displayedComponents: .date)
                }
                Picker("Part of the day", selection: $draft.portion) {
                    ForEach(CampusScreens.portions, id: \.self) { portion in
                        Text(portion).tag(portion)
                    }
                }
            } header: {
                Text("When")
            } footer: {
                Text("Weekends and holidays on the work calendar don't count. A half day is for a single date and takes half a day of leave.")
            }
            Section {
                Toggle("Find a sub", isOn: $draft.needsSub)
                if draft.needsSub {
                    if staff == nil && !favorites.isEmpty {
                        Picker("A sub already agreed to come", selection: $draft.prearranged) {
                            Text("No, send it to subs").tag("")
                            ForEach(favorites) { person in
                                Text(person.name).tag(person.id)
                            }
                        }
                    }
                    TextField("Notes for the sub: where the plans are, duties", text: $draft.subNotes, axis: .vertical)
                }
            } header: {
                Text("Sub")
            } footer: {
                Text("The sub job goes out right away so subs can plan, and it's cancelled if the request is denied.")
            }
            Section {
                TextField(staff == nil ? "Note for your supervisor (optional)" : "Note (optional)", text: $draft.note, axis: .vertical)
            } footer: {
                Text("A supervisor or a campus administrator approves it; no one approves their own.")
            }
            let problems = current.problems()
            if !problems.isEmpty {
                Section {
                    ForEach(problems, id: \.self) { line in
                        Text(line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text(staff == nil ? "Send the request" : "Enter the absence") }
                }
                .disabled(working || current.args() == nil)
            }
        }
        .navigationTitle(staff == nil ? "Request leave" : "Enter an absence")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .task { await loadTypes() }
        .confirmationDialog(current.readBack(leaveName: leaveName, personName: personName), isPresented: $confirming,
                            titleVisibility: .visible) {
            Button(staff == nil ? "Send the request" : "Enter the absence") {
                Task { await send() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    /// The draft with the last day the person chose.
    private var current: CampusScreens.LeaveRequest {
        var request = draft
        request.ends = hasEnd ? ends : nil
        return request
    }

    private var leaveName: String? { types.first { $0.id == draft.leaveType }?.name }
    private var personName: String? { staff?.first { $0.id == draft.person }?.name }

    private func loadTypes() async {
        guard types.isEmpty else { return }
        do {
            let loaded = CampusScreens.leaveTypes(try await Backend.shared.call(.campus_app_leave_types, .object([:])))
            types = loaded.types
            typesProblem = loaded.allowed ? nil : loaded.reason
        } catch {
            typesProblem = Assistant.message(error)
        }
    }

    private func send() async {
        guard let args = current.args() else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.requestSent(try await Backend.shared.call(.campus_request_absence, args))
            if result.ok {
                onSent(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My HR

struct CampusMyHRView: View {
    @State private var hr: CampusScreens.MyHR?
    @State private var problem: String?
    @State private var note: String?
    @State private var requesting = false
    @State private var filing = false
    @State private var accommodating = false
    @State private var settingPin = false
    @State private var confirmItem: CampusScreens.OnboardingItem?
    @State private var withdrawing: CampusScreens.LeaveRecord?
    @State private var timeAction: SafetyAction?

    var body: some View {
        List {
            GlassRows {
                if let hr, hr.allowed {
                    content(hr)
                } else if let hr {
                    Section { Text(hr.reason ?? "My HR is for district staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading your HR record") }
                }
            }
        }
        .glassList()
        .navigationTitle("My HR")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $requesting) {
            NavigationStack {
                CampusLeaveForm { words in
                    done(words)
                    requesting = false
                }
            }
        }
        .sheet(isPresented: $filing) {
            NavigationStack {
                CampusGrievanceForm { words in
                    done(words)
                    filing = false
                }
            }
        }
        .sheet(isPresented: $accommodating) {
            NavigationStack {
                CampusAccommodationForm { words in
                    done(words)
                    accommodating = false
                }
            }
        }
        .sheet(isPresented: $settingPin) {
            NavigationStack {
                CampusPinForm(hasPin: hr?.time?.hasPin ?? false) { words in
                    done(words)
                    settingPin = false
                }
            }
        }
        .sheet(item: $timeAction) { action in
            NavigationStack {
                SafetyFormView(action: action) { words in
                    done(words)
                    timeAction = nil
                }
            }
        }
        .sheet(item: $withdrawing) { record in
            NavigationStack {
                CampusWithdrawForm(id: record.id, words: "\(record.leaveName), \(record.whenWords)") { words in
                    done(words)
                    withdrawing = nil
                }
            }
        }
        .confirmationDialog("Mark it done?", isPresented: confirmShown, titleVisibility: .visible, presenting: confirmItem) { item in
            Button("Mark \(item.label) done") {
                Task { await complete(item) }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var confirmShown: Binding<Bool> {
        Binding(get: { confirmItem != nil }, set: { if !$0 { confirmItem = nil } })
    }

    @ViewBuilder private func content(_ h: CampusScreens.MyHR) -> some View {
        let today = campusToday()
        Section {
            Text(h.name).font(.title3.weight(.semibold))
            let line = [h.positionTitle, h.supervisor.map { "reports to \($0)" }].compactMap { $0 }.joined(separator: " · ")
            if !line.isEmpty {
                Text(line).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        if let note {
            Section { campusDone(note) }
        }
        Section {
            Text(h.nextWords(today: today))
        } header: {
            Text("Who's on first")
        }
        if !h.toDo.isEmpty {
            Section {
                ForEach(h.toDo) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.label)
                            if let due = item.due {
                                Text("Due \(CampusScreens.dayWords(due))").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if item.isPaper {
                            Text("On My papers").font(.footnote).foregroundStyle(Color.secondary)
                        } else if item.isMine {
                            Button("Done") { confirmItem = item }
                                .buttonStyle(.borderless)
                        } else {
                            Text("HR").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if h.toDo.contains(where: { $0.isPaper }) { MyPapersLink() }
            } header: {
                Text("To do")
            }
        }
        Section {
            LabeledContent("Next payday", value: h.nextPay.map { CampusScreens.dayWords($0) } ?? "Not set yet")
            if let days = h.daysWords {
                LabeledContent("Days worked this year", value: days)
            }
            if let check = h.checkAmount {
                LabeledContent("Per check, before deductions", value: CampusScreens.money(check))
            }
            let paydays = h.paydays(from: today)
            if !paydays.isEmpty {
                Text("Coming paydays: " + paydays.map { CampusScreens.dayWords($0) }.joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("My paydays")
        }
        Section {
            if h.payLines.isEmpty {
                Text("No approved pay rate yet.").foregroundStyle(.secondary)
            }
            ForEach(Array(h.payLines.enumerated()), id: \.offset) { index, line in
                Text("\(index + 1). \(line)")
            }
        } header: {
            Text("How my pay is figured")
        }
        MyNumbersSection()
        if h.time != nil, let mine = h.mine {
            TimeClockSection(clock: mine) { words in done(words) }
        }
        if let clock = h.time {
            Section {
                Button {
                    settingPin = true
                } label: {
                    Label(clock.hasPin ? "Change my kiosk PIN" : "Set my kiosk PIN", systemImage: "number.square")
                }
                if clock.timesheets.isEmpty {
                    Text("No timesheets yet.").foregroundStyle(.secondary)
                }
                let weekAgo = CampusScreens.isoDay(Date(), plus: -7)
                ForEach(clock.timesheets) { sheet in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Week of \(CampusScreens.dayWords(sheet.weekStart))")
                            Spacer()
                            Text(sheet.status).font(.footnote.weight(.semibold)).foregroundStyle(campusTone(sheet.tone))
                        }
                        Text(sheet.hoursWords).font(.footnote).foregroundStyle(.secondary)
                        if let sheetNote = sheet.note {
                            Text(sheetNote).font(.footnote)
                        }
                        HStack {
                            NavigationLink {
                                CampusExplainView(title: "How this week adds up", call: .timesheet_explainer, id: sheet.id)
                            } label: {
                                Text("Explain").font(.footnote)
                            }
                            if sheet.canSign(weekAgo: weekAgo) {
                                Spacer()
                                // Signed in the work list with Face ID, like every signature (0299).
                                NavigationLink(value: Route.toDo(Signatures.ToDo.timesheetID(week: sheet.weekStart))) {
                                    Label("Sign with Face ID", systemImage: "faceid").font(.footnote)
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            } header: {
                Text("My timesheets")
            } footer: {
                Text("Each workweek becomes a timesheet. Overtime is hours over 40 in the workweek (29 U.S.C. 207).")
            }
        }
        if let mine = h.mine {
            TimeMineSections(time: mine, person: h.personId, ask: { timeAction = $0 }) { words in done(words) }
        }
        Section {
            if h.balances.isEmpty {
                Text("No leave granted yet this year.").foregroundStyle(.secondary)
            }
            ForEach(h.balances) { balance in
                LabeledContent(balance.name, value: "\(CampusScreens.daysWords(balance.balance)) of \(MaintenanceScreens.quantity(balance.granted))")
            }
            if let other = h.otherLeaveWords {
                Text(other).font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(h.leave) { record in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(record.leaveName)
                        Spacer()
                        Text(record.status).font(.footnote.weight(.semibold)).foregroundStyle(campusTone(record.tone))
                    }
                    Text("\(record.whenWords) · counts as \(CampusScreens.daysWords(record.workdays))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if record.dock > 0 {
                        Text("Docked \(CampusScreens.money(record.dock))").font(.footnote).foregroundStyle(Color.red)
                    }
                    HStack {
                        NavigationLink {
                            CampusExplainView(title: "How this absence was counted", call: .leave_explainer, id: record.id)
                        } label: {
                            Text("Explain").font(.footnote)
                        }
                        if record.status == "Requested" {
                            Spacer()
                            Button("Withdraw") { withdrawing = record }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
            Button {
                requesting = true
            } label: {
                Label("Request leave", systemImage: "calendar.badge.plus")
            }
        } header: {
            Text("My leave")
        }
        Section {
            if h.cases.isEmpty {
                Text("No discipline, grievances or accommodation requests.").foregroundStyle(.secondary)
            }
            ForEach(h.cases) { item in
                NavigationLink {
                    CampusCaseView(item: item) { words in
                        done(words)
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.caseNo).fontWeight(.semibold)
                            Text(item.whatWords)
                            Spacer()
                            Text(item.status).font(.footnote.weight(.semibold)).foregroundStyle(campusTone(item.tone))
                        }
                        Text(item.title).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Button {
                filing = true
            } label: {
                Label("File a grievance", systemImage: "doc.text")
            }
            Button {
                accommodating = true
            } label: {
                Label("Ask for an accommodation", systemImage: "hand.raised")
            }
        } header: {
            Text("My records")
        }
        Section {
            if h.credentials.isEmpty {
                Text("None on file.").foregroundStyle(.secondary)
            }
            ForEach(h.credentials) { credential in
                VStack(alignment: .leading, spacing: 3) {
                    Text(credential.credential)
                    Text(credential.expiresWords).font(.footnote).foregroundStyle(campusTone(credential.tone))
                    Text(credential.verified ? "Verified" : "Not verified yet")
                        .font(.footnote)
                        .foregroundStyle(credential.verified ? Color.green : Color.orange)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("My credentials")
        } footer: {
            Text("Questions about your rate or calendar go to Human Resources; questions about deductions go to payroll in the Business Office. Cleared fingerprint check on file: \(h.clearance.map { CampusScreens.dayWords($0) } ?? "not yet").")
        }
    }

    private func done(_ words: String) {
        note = words
        problem = nil
        Task { await load() }
    }

    private func load() async {
        do {
            let record = try await Backend.shared.call(.my_hr, .object([:]))
            // Leave, time and employee relations are read as the website reads them; one the district hasn't set up is left out.
            let leave = try? await Backend.shared.call(.my_leave, .object([:]))
            let time = try? await Backend.shared.call(.my_time, .object([:]))
            let relations = try? await Backend.shared.call(.my_relations, .object([:]))
            hr = CampusScreens.MyHR(hr: record, leave: leave, time: time, relations: relations)
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func complete(_ item: CampusScreens.OnboardingItem) async {
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.complete_onboarding_item, .object(["p_id": .string(item.id)])),
                                               "Checked off.")
            confirmItem = nil
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }

}

/// How an absence was counted, or how a week adds up, line by line (leave_explainer, timesheet_explainer).
struct CampusExplainView: View {
    let title: String
    let call: ServerCall
    let id: String

    @State private var lines: [String]?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let lines {
                    Section {
                        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                            Text("\(index + 1). \(line)")
                        }
                    }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView() }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            let result = CampusScreens.explainer(try await Backend.shared.call(call, .object(["p_id": .string(id)])))
            if result.ok { lines = result.lines } else { problem = result.lines.first }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Withdrawing an absence (withdraw_absence), with an optional note.
struct CampusWithdrawForm: View {
    let id: String
    let words: String
    let onDone: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var note = ""
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Text(words)
                TextField("Note (optional)", text: $note, axis: .vertical)
            } footer: {
                Text("Any sub job for it is cancelled and the sub is told.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button("Withdraw the absence", role: .destructive) {
                    confirming = true
                }
                .disabled(working)
            }
        }
        .navigationTitle("Withdraw")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog("Withdraw \(words)?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Withdraw it", role: .destructive) {
                Task { await withdraw() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func withdraw() async {
        working = true
        defer { working = false }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let args: JSONValue = .object(["p_id": .string(id), "p_note": trimmed.isEmpty ? JSONValue.null : JSONValue.string(trimmed)])
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.withdraw_absence, args),
                                               "Withdrawn. Any sub job was cancelled and the sub was told.")
            if result.ok { onDone(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A discipline, grievance or accommodation case of the person's own, with Acknowledge and Appeal where they apply.
struct CampusCaseView: View {
    let item: CampusScreens.RelationsCase
    let onChanged: @MainActor (String) -> Void

    @State private var response = ""
    @State private var appeal = ""
    @State private var confirmingAck = false
    @State private var confirmingAppeal = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Form {
            Section {
                Text(item.title).fontWeight(.semibold)
                LabeledContent("Status", value: item.status)
                if let opened = item.openedOn {
                    LabeledContent("Opened", value: CampusScreens.dayWords(opened))
                }
                if let summary = item.summary { Text(summary) }
                if let expectations = item.expectations { Text("Expected from now on: \(expectations)") }
                if let requested = item.requested { Text("Asked for: \(requested)") }
                if let granted = item.granted { Text("Provided: \(granted)") }
            } header: {
                Text("\(item.caseNo) · \(item.whatWords)")
            }
            if !item.notes.isEmpty {
                Section {
                    ForEach(Array(item.notes.enumerated()), id: \.offset) { _, entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.kind) · \(CampusScreens.dayWords(String(entry.at.prefix(10))))").font(.footnote.weight(.semibold))
                            Text(entry.body).font(.footnote)
                        }
                    }
                } header: {
                    Text("What happened")
                }
            }
            if let done {
                Section { campusDone(done) }
            } else if item.canAcknowledge {
                Section {
                    TextField("Your written response (optional)", text: $response, axis: .vertical)
                    Button("Acknowledge receipt") { confirmingAck = true }
                        .disabled(working)
                } footer: {
                    Text("Acknowledging means you received this notice, not that you agree with it. Your response is kept with it.")
                }
            } else if item.canAppeal(today: campusToday()) {
                Section {
                    TextField("Why the decision should change", text: $appeal, axis: .vertical)
                    Button("Appeal to the next level") { confirmingAppeal = true }
                        .disabled(working || appeal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } footer: {
                    Text("The next level decides in writing.")
                }
            }
            if let problem {
                Section { campusProblem(problem) }
            }
        }
        .navigationTitle(item.caseNo)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Acknowledge that you received \(item.caseNo)?", isPresented: $confirmingAck, titleVisibility: .visible) {
            Button("Acknowledge") {
                Task { await acknowledge() }
            }
            Button("Not yet", role: .cancel) {}
        }
        .confirmationDialog("Appeal \(item.caseNo) to the next level?", isPresented: $confirmingAppeal, titleVisibility: .visible) {
            Button("Appeal") {
                Task { await sendAppeal() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func acknowledge() async {
        working = true
        defer { working = false }
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
        let args: JSONValue = .object(["p_id": .string(item.id), "p_response": trimmed.isEmpty ? JSONValue.null : JSONValue.string(trimmed)])
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.acknowledge_discipline, args),
                                               "Acknowledged. Your response is kept with the notice.")
            if result.ok {
                done = result.words
                onChanged(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func sendAppeal() async {
        working = true
        defer { working = false }
        let trimmed = appeal.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let result = CampusScreens.outcome(
                try await Backend.shared.call(.appeal_grievance, .object(["p_id": .string(item.id), "p_reason": .string(trimmed)])),
                "Appealed. The next level decides in writing.")
            if result.ok {
                done = result.words
                onChanged(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's File a grievance form (file_grievance).
struct CampusGrievanceForm: View {
    let onFiled: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = CampusScreens.GrievanceDraft()
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                DatePicker("Date of what you're grieving", selection: $draft.eventDate, in: ...Date(), displayedComponents: .date)
                TextField("Title", text: $draft.title)
                TextField("What happened", text: $draft.summary, axis: .vertical)
                TextField("What you are asking for", text: $draft.relief, axis: .vertical)
            } footer: {
                Text("File within 15 business days of the event (DGBA(LOCAL)). You may appeal each decision.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text("File the grievance") }
                }
                .disabled(working || draft.args() == nil)
            }
        }
        .navigationTitle("File a grievance")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog("File this grievance? Your supervisor decides it first.", isPresented: $confirming, titleVisibility: .visible) {
            Button("File it") {
                Task { await file() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func file() async {
        guard let args = draft.args() else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.grievanceFiled(try await Backend.shared.call(.file_grievance, args))
            if result.ok { onFiled(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's Ask for an accommodation form (request_accommodation).
struct CampusAccommodationForm: View {
    let onSent: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var basis = CampusScreens.accommodationBases[0]
    @State private var requested = ""
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker("Basis", selection: $basis) {
                    ForEach(CampusScreens.accommodationBases, id: \.self) { item in
                        Text(item).tag(item)
                    }
                }
                TextField("What change at work would help", text: $requested, axis: .vertical)
            } footer: {
                Text("Don't include a diagnosis or medical details. If HR needs medical information, they'll ask for it separately and keep it in a confidential file.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text("Send to HR") }
                }
                .disabled(working || CampusScreens.accommodationArgs(basis: basis, requested: requested) == nil)
            }
        }
        .navigationTitle("Accommodation")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog("Send this request to Human Resources?", isPresented: $confirming, titleVisibility: .visible) {
            Button("Send to HR") {
                Task { await send() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func send() async {
        guard let args = CampusScreens.accommodationArgs(basis: basis, requested: requested) else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.request_accommodation, args),
                                               "Sent. HR will contact you to talk it through.")
            if result.ok { onSent(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Setting the person's own kiosk PIN (set_time_pin). The PIN is typed here and never shown again.
struct CampusPinForm: View {
    let hasPin: Bool
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                SecureField("PIN (4 to 8 digits)", text: $pin)
                    .keyboardType(.numberPad)
            } footer: {
                Text("Use it with your employee ID at any kiosk. Don't share it. Five wrong tries lock it for 15 minutes.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text("Save the PIN") }
                }
                .disabled(working || CampusScreens.pinProblem(pin) != nil)
            }
        }
        .navigationTitle(hasPin ? "Change my PIN" : "Set my PIN")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func save() async {
        guard CampusScreens.pinProblem(pin) == nil else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.set_time_pin, .object(["p_pin": .string(pin)])),
                                               "Saved. Use it with your employee ID at any kiosk.")
            pin = ""
            if result.ok { onSaved(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Absences

struct CampusAbsencesView: View {
    @State private var day: CampusScreens.MyDay?
    @State private var campus: [CampusScreens.Absence] = []
    @State private var staff: [CampusScreens.StaffMember]?
    @State private var problem: String?
    @State private var note: String?
    @State private var requesting = false
    @State private var entering = false
    @State private var withdrawing: CampusScreens.Absence?

    var body: some View {
        List {
            GlassRows {
                if let day, day.allowed {
                    content(day)
                } else if let day {
                    Section { Text(day.reason ?? "Absences are for district staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading absences") }
                }
            }
        }
        .glassList()
        .navigationTitle("Absences")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $requesting) {
            NavigationStack {
                CampusLeaveForm(favorites: day?.favorites ?? []) { words in
                    changed(words)
                    requesting = false
                }
            }
        }
        .sheet(isPresented: $entering) {
            NavigationStack {
                CampusLeaveForm(staff: staff ?? []) { words in
                    changed(words)
                    entering = false
                }
            }
        }
        .sheet(item: $withdrawing) { absence in
            NavigationStack {
                CampusWithdrawForm(id: absence.id, words: "\(absence.leave), \(absence.whenWords)") { words in
                    changed(words)
                    withdrawing = nil
                }
            }
        }
    }

    @ViewBuilder private func content(_ d: CampusScreens.MyDay) -> some View {
        let today = campusToday()
        let leader = d.has("campus.absence.view")
        Section {
            Text(leader
                 ? "Requests waiting for you, who is out, and patterns worth a conversation. Leave that protects the job (FMLA, assault leave, jury duty, military) never counts toward a pattern."
                 : "Your absences and their subs.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button {
                requesting = true
            } label: {
                Label("Request leave", systemImage: "calendar.badge.plus")
            }
            if staff != nil {
                Button {
                    entering = true
                } label: {
                    Label("Enter an absence for staff", systemImage: "person.badge.plus")
                }
            }
        }
        if let note {
            Section { campusDone(note) }
        }
        if leader, let l = d.leader, l.mayApprove {
            Section {
                if l.pending.isEmpty {
                    Text("Nothing waiting for you.").foregroundStyle(.secondary)
                }
                ForEach(l.pending) { absence in
                    NavigationLink {
                        CampusApprovalView(absence: absence) { words in
                            changed(words)
                        }
                    } label: {
                        CampusAbsenceRow(absence: absence, showWho: true)
                    }
                }
            } header: {
                Text("Waiting for your approval (\(l.pending.count))")
            }
        }
        if leader {
            Section {
                if campus.isEmpty {
                    Text("No absences in these dates.").foregroundStyle(.secondary)
                }
                ForEach(campus) { absence in
                    CampusAbsenceRow(absence: absence, showWho: true)
                }
            } header: {
                Text("Who is out, last week through the next two weeks")
            }
            if let l = d.leader {
                Section {
                    if l.patterns.isEmpty {
                        Text("No patterns: no one has three or more absences this year.").foregroundStyle(.secondary)
                    }
                    ForEach(l.patterns) { pattern in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pattern.name).fontWeight(.semibold)
                            if let title = pattern.title {
                                Text(title).font(.footnote).foregroundStyle(.secondary)
                            }
                            Text(pattern.words).font(.footnote)
                                .foregroundStyle(pattern.weekendHeavy ? Color.orange : Color.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Patterns this school year")
                } footer: {
                    Text("A pattern is a reason to check in, not a finding. Before any action, talk with HR about leave the person may be entitled to (FMLA, 29 U.S.C. 2612; ADA).")
                }
            }
        }
        Section {
            if d.absences.isEmpty {
                Text("No absences in the last 90 days.").foregroundStyle(.secondary)
            }
            ForEach(d.absences) { absence in
                VStack(alignment: .leading, spacing: 4) {
                    CampusAbsenceRow(absence: absence)
                    if absence.canWithdraw(today: today) {
                        Button("Withdraw") { withdrawing = absence }
                            .buttonStyle(.borderless)
                            .font(.footnote)
                    }
                }
            }
        } header: {
            Text("My absences")
        }
    }

    private func changed(_ words: String) {
        note = words
        problem = nil
        Task { await load() }
    }

    private func load() async {
        do {
            let loaded = CampusScreens.MyDay(json: try await Backend.shared.call(.my_day, .object([:])))
            day = loaded
            problem = nil
            if loaded.has("campus.absence.view") {
                let today = Date()
                let args: JSONValue = .object(["p_from": .string(CampusScreens.isoDay(today, plus: -7)),
                                               "p_to": .string(CampusScreens.isoDay(today, plus: 14))])
                let rows = try? await Backend.shared.call(.campus_absences, args)
                campus = rows.map { CampusScreens.campusAbsences($0) } ?? []
            }
            if loaded.has("campus.absence.enter") {
                if let list = try? await Backend.shared.call(.campus_staff_list, .object([:])) {
                    let rows = CampusScreens.StaffList(json: list)
                    staff = rows.allowed ? rows.rows.filter { $0.id != loaded.personId } : nil
                }
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One leave request waiting for the campus leader: Approve, or Deny with the reason the employee reads.
struct CampusApprovalView: View {
    let absence: CampusScreens.Absence
    let onDecided: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var confirmingApprove = false
    @State private var confirmingDeny = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Form {
            Section {
                CampusAbsenceRow(absence: absence, showWho: true)
            } header: {
                Text("The request")
            }
            if let done {
                Section {
                    campusDone(done)
                    Button("Done") { dismiss() }
                }
            } else {
                Section {
                    Button("Approve") { confirmingApprove = true }
                        .disabled(working)
                } footer: {
                    Text("Human Resource's leave rules are checked again first. Days not covered by leave are docked by payroll.")
                }
                Section {
                    TextField("Why (the employee sees this)", text: $reason, axis: .vertical)
                    Button("Deny", role: .destructive) { confirmingDeny = true }
                        .disabled(working || reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } footer: {
                    Text("Any sub job for it is cancelled and the sub is told.")
                }
            }
            if let problem {
                Section { campusProblem(problem) }
            }
        }
        .navigationTitle(absence.name ?? "Leave request")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Approve \(absence.name ?? "this") leave, \(absence.whenWords)?", isPresented: $confirmingApprove,
                            titleVisibility: .visible) {
            Button("Approve") {
                Task { await decide(approve: true) }
            }
            Button("Not yet", role: .cancel) {}
        }
        .confirmationDialog("Deny \(absence.name ?? "this") leave, \(absence.whenWords)?", isPresented: $confirmingDeny,
                            titleVisibility: .visible) {
            Button("Deny", role: .destructive) {
                Task { await decide(approve: false) }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func decide(approve: Bool) async {
        working = true
        defer { working = false }
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            let result: (ok: Bool, words: String)
            if approve {
                result = CampusScreens.approved(try await Backend.shared.call(.approve_absence,
                                                                              .object(["p_id": .string(absence.id), "p_note": .null])))
            } else {
                guard !trimmed.isEmpty else { return }
                result = CampusScreens.outcome(try await Backend.shared.call(.deny_absence,
                                                                             .object(["p_id": .string(absence.id), "p_note": .string(trimmed)])),
                                               "Denied. Any sub job for it was cancelled and the sub was told.")
            }
            if result.ok {
                done = result.words
                problem = nil
                onDecided(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Subs (the fill board)

struct CampusSubsView: View {
    @Environment(AppModel.self) private var model
    @State private var board: CampusScreens.FillBoard?
    @State private var problem: String?
    @State private var note: String?
    @State private var from = Date()
    @State private var to = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()
    @State private var posting = false

    /// Human Resource is off here, so this stack keeps the substitutes too.
    private var hrOff: Bool { model.me?.isOff("hr") == true }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("Every sub job for your campus. Jobs go out by email, and as a phone notice to subs who turned those on: favorites first, then everyone else in groups until someone takes it. If a job is still open close to the day, call down the list: eligible subs, with phone numbers, favorites first.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    DatePicker("From", selection: $from, displayedComponents: .date)
                    DatePicker("To", selection: $to, in: from..., displayedComponents: .date)
                }
                if let board, board.allowed {
                    content(board)
                } else if let board {
                    Section { Text(board.reason ?? "Filling sub jobs is for the campus office.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading sub jobs") }
                }
            }
        }
        .glassList()
        .navigationTitle("Sub jobs to fill")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(CampusScreens.isoDay(from))/\(CampusScreens.isoDay(to))") { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $posting) {
            NavigationStack {
                CampusPostJobForm(positions: board?.positions ?? []) { words in
                    note = words
                    posting = false
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ b: CampusScreens.FillBoard) -> some View {
        let today = campusToday()
        if let note {
            Section { campusDone(note) }
        }
        Section {
            Text(b.nextWords(today: today))
            Button {
                posting = true
            } label: {
                Label("Post a sub job", systemImage: "plus.circle")
            }
            .disabled(b.positions.isEmpty)
            if b.positions.isEmpty {
                Text(hrOff ? "No positions yet that a sub can fill. Load the Positions sheet first." : "No positions with a sub type yet. HR sets the sub type on each position.").font(.footnote).foregroundStyle(.secondary)
            }
            TimeSubDaysLink()
            if hrOff {
                NavigationLink { HRSubstitutesView() } label: { Label("Your substitutes", systemImage: "person.2") }
            }
        } header: {
            Text("Who's on first")
        }
        Section {
            LabeledContent("Open now", value: "\(b.openCount)").foregroundStyle(b.openCount > 0 ? Color.orange : Color.green)
            LabeledContent("Filled", value: "\(b.filledCount)")
            let now = b.today(today)
            LabeledContent("Today", value: "\(now.filter { $0.status == "Filled" }.count) of \(now.count) filled")
            LabeledContent("Missed (unfilled)", value: "\(b.unfilledCount)").foregroundStyle(b.unfilledCount > 0 ? Color.red : Color.primary)
        }
        if b.jobs.isEmpty {
            Section { Text("No sub jobs in these dates.").foregroundStyle(.secondary) }
        }
        ForEach(b.byDay) { group in
            Section {
                ForEach(group.jobs) { job in
                    NavigationLink {
                        CampusJobView(job: job) { words in
                            note = words
                            Task { await load() }
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(job.title).fontWeight(.semibold)
                                Spacer()
                                Text(job.status).font(.footnote.weight(.semibold)).foregroundStyle(campusTone(job.tone))
                            }
                            Text("\(job.jobNo) · \(job.campus)").font(.footnote).foregroundStyle(.secondary)
                            Text(job.whenWords).font(.footnote)
                            Text(job.forWords).font(.footnote).foregroundStyle(.secondary)
                            Text(job.progressWords).font(.footnote).foregroundStyle(campusTone(job.tone))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text(CampusScreens.dayWords(group.day))
            }
        }
    }

    private func load() async {
        let args: JSONValue = .object(["p_from": .string(CampusScreens.isoDay(from)), "p_to": .string(CampusScreens.isoDay(to))])
        do {
            board = CampusScreens.FillBoard(json: try await Backend.shared.call(.campus_fill_board, args))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One sub job on the fill board: call a sub, resend, reopen when the sub can't come, or cancel.
struct CampusJobView: View {
    let job: CampusScreens.SubJob
    let onChanged: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var releaseNote = ""
    @State private var cancelAction = "no_sub_needed"
    @State private var cancelNote = ""
    @State private var confirming: String?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Form {
            Section {
                Text(job.whenWords)
                Text(job.forWords).foregroundStyle(.secondary)
                Text(job.progressWords).foregroundStyle(campusTone(job.tone))
                if let notes = job.notes {
                    Text("Notes for the sub: \(notes)").font(.footnote)
                }
                if let pay = job.payWords {
                    LabeledContent("Pay", value: pay)
                }
                if job.status == "Filled", let url = CampusScreens.telephone(job.subPhone) {
                    Link(destination: url) {
                        Label("Call \(job.sub ?? "the sub")", systemImage: "phone")
                    }
                }
            } header: {
                Text("\(job.jobNo) · \(job.campus)")
            }
            if let done {
                Section {
                    campusDone(done)
                    Button("Done") { dismiss() }
                }
            } else {
                if job.status == "Open" {
                    Section {
                        NavigationLink {
                            CampusCallListView(job: job) { words in
                                done = words
                                onChanged(words)
                            }
                        } label: {
                            Label("Call a sub", systemImage: "phone.arrow.up.right")
                        }
                        Button("Send it to more subs") { confirming = "resend" }
                            .disabled(working)
                    } footer: {
                        Text("Favorites first, then subs who've worked here. When someone says yes on the phone, assign them; they get an email, and a phone notice if they turned those on.")
                    }
                }
                if job.status == "Filled" {
                    Section {
                        TextField("What happened", text: $releaseNote, axis: .vertical)
                        Button("The sub can't come") { confirming = "release" }
                            .disabled(working || releaseNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    } footer: {
                        Text("The job goes back out to every eligible sub right away.")
                    }
                }
                if job.status == "Open" || job.status == "Filled" {
                    Section {
                        Picker("Why", selection: $cancelAction) {
                            Text("No sub needed after all").tag("no_sub_needed")
                            Text("Cancel the job").tag("cancel")
                        }
                        TextField("Note", text: $cancelNote, axis: .vertical)
                        Button("Cancel the sub job", role: .destructive) { confirming = cancelAction }
                            .disabled(working || cancelNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    } footer: {
                        Text("A booked sub is told by email, and by a phone notice if they turned those on.")
                    }
                }
            }
            if let problem {
                Section { campusProblem(problem) }
            }
        }
        .navigationTitle(job.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(confirmWords, isPresented: confirmShown, titleVisibility: .visible, presenting: confirming) { action in
            Button(action == "resend" ? "Send it" : (action == "release" ? "Reopen the job" : "Cancel the job"),
                   role: (action == "resend" || action == "release") ? nil : ButtonRole.destructive) {
                Task { await act(action) }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var confirmShown: Binding<Bool> {
        Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } })
    }

    private var confirmWords: String {
        switch confirming {
        case "resend": return "Send \(job.jobNo) to the next group of subs now?"
        case "release": return "Reopen \(job.jobNo) because \(job.sub ?? "the sub") can't come?"
        default: return "Cancel \(job.jobNo)? A booked sub is told."
        }
    }

    private func act(_ action: String) async {
        let note = action == "release" ? releaseNote : (action == "resend" ? "" : cancelNote)
        guard let args = CampusScreens.jobActionArgs(job: job.id, action: action, note: note) else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.jobActionDone(try await Backend.shared.call(.campus_job_action, args), action: action)
            confirming = nil
            if result.ok {
                done = result.words
                problem = nil
                onChanged(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Call down the list for an open job: eligible subs with phone numbers, favorites first; assign the one who says yes.
struct CampusCallListView: View {
    let job: CampusScreens.SubJob
    let onBooked: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var subs: CampusScreens.JobSubs?
    @State private var problem: String?
    @State private var assigning: CampusScreens.Candidate?
    @State private var stopping: CampusScreens.Candidate?
    @State private var why = ""
    @State private var said: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("\(job.whenWords) at \(job.campus)")
                    Text("When someone says yes on the phone, assign them here; they get an email, and a phone notice if they turned those on.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if let subs, subs.allowed {
                    if !subs.contact {
                        Section { Text("You can't see phone numbers; ask a campus administrator.").foregroundStyle(.secondary) }
                    }
                    Section {
                        if subs.eligible.isEmpty {
                            Text("No eligible subs. Check the ones below.").foregroundStyle(.secondary)
                        }
                        ForEach(subs.eligible) { sub in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(sub.name).fontWeight(.semibold)
                                    if sub.favorite {
                                        Text("Favorite").font(.caption.weight(.semibold)).foregroundStyle(Color.green)
                                    }
                                    Spacer()
                                    Text(sub.offerWords).font(.footnote).foregroundStyle(.secondary)
                                }
                                Text(sub.kinds.joined(separator: ", ") + (sub.certified ? " · certified" : ""))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                if sub.workedHere > 0 {
                                    Text("Worked here \(sub.workedHere) time\(sub.workedHere == 1 ? "" : "s")").font(.footnote)
                                }
                                HStack {
                                    if let url = CampusScreens.telephone(sub.phone) {
                                        Link(destination: url) {
                                            Label(sub.phone ?? "Call", systemImage: "phone")
                                        }
                                        .buttonStyle(.borderless)
                                    }
                                    Spacer()
                                    Button("They said yes") { assigning = sub }
                                        .buttonStyle(.borderless)
                                        .disabled(working)
                                }
                                Button("Don't offer here") { why = ""; stopping = sub }
                                    .font(.footnote)
                                    .buttonStyle(.borderless)
                                    .disabled(working)
                            }
                        }
                    } header: {
                        Text("Can take it")
                    }
                    if !subs.cannot.isEmpty {
                        Section {
                            ForEach(subs.cannot) { sub in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sub.name)
                                    Text(sub.whyNot ?? "").font(.footnote).foregroundStyle(.secondary)
                                    if let reason = sub.keptAwayWhy {
                                        Text("The reason given: \(reason)").font(.footnote).foregroundStyle(.secondary)
                                    }
                                    if sub.keptAway {
                                        Button("Offer here again") { Task { await keepAway(sub, on: false) } }
                                            .font(.footnote)
                                            .buttonStyle(.borderless)
                                            .disabled(working)
                                    }
                                }
                            }
                        } header: {
                            Text("Can't take it, and why")
                        }
                    }
                } else if let subs {
                    Section { Text(subs.reason ?? "Filling sub jobs is for the campus office.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading subs") }
                }
                if let said { Section { Text(said).foregroundStyle(Color.green) } }
                if let problem {
                    Section { campusProblem(problem) }
                }
            }
        }
        .glassList()
        .navigationTitle("Call a sub")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Book this sub?", isPresented: assigningShown, titleVisibility: .visible, presenting: assigning) { sub in
            Button("Book \(sub.name) for \(job.jobNo)") {
                Task { await assign(sub) }
            }
            Button("Not yet", role: .cancel) {}
        } message: { sub in
            Text("\(sub.name) gets an email, and a phone notice if they turned those on.")
        }
        .alert("Don't offer jobs here?", isPresented: stoppingShown, presenting: stopping) { sub in
            TextField("Why", text: $why)
            Button("Stop offers", role: .destructive) { Task { await keepAway(sub, on: true) } }
            Button("Not now", role: .cancel) {}
        } message: { sub in
            Text("\(sub.name) gets no more offers from \(job.campus). Say why. The campus office and Human Resources can read it; the substitute can't.")
        }
    }

    private var stoppingShown: Binding<Bool> {
        Binding(get: { stopping != nil }, set: { if !$0 { stopping = nil } })
    }

    private func keepAway(_ sub: CampusScreens.Candidate, on: Bool) async {
        guard let args = CampusScreens.keepAwayArgs(job: job.id, sub: sub.id, on: on, why: why) else {
            problem = "Say why, in a few words."
            return
        }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.keptAway(try await Backend.shared.call(.sub_keep_away, args))
            stopping = nil
            if result.ok {
                await load()
                said = result.words
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private var assigningShown: Binding<Bool> {
        Binding(get: { assigning != nil }, set: { if !$0 { assigning = nil } })
    }

    private func load() async {
        do {
            subs = CampusScreens.JobSubs(json: try await Backend.shared.call(.campus_job_subs, .object(["p_job": .string(job.id)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func assign(_ sub: CampusScreens.Candidate) async {
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.booked(try await Backend.shared.call(.campus_assign_sub, CampusScreens.assignArgs(job: job.id, sub: sub.id)),
                                              name: sub.name)
            assigning = nil
            if result.ok {
                onBooked(result.words)
                dismiss()
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's Post a sub job form, for a vacancy or extra coverage.
struct CampusPostJobForm: View {
    let positions: [CampusScreens.Position]
    let onPosted: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = CampusScreens.PostJob()
    @State private var hasEnd = false
    @State private var ends = Date()
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker("Position", selection: $draft.position) {
                    Text("Choose one").tag("")
                    ForEach(positions) { position in
                        Text(position.words).tag(position.id)
                    }
                }
                Picker("Why", selection: $draft.reason) {
                    ForEach(CampusScreens.postReasons, id: \.self) { reason in
                        Text(reason).tag(reason)
                    }
                }
                DatePicker("First day", selection: $draft.starts, in: Date()..., displayedComponents: .date)
                Toggle("More than one day", isOn: $hasEnd)
                if hasEnd {
                    DatePicker("Last day", selection: $ends, in: draft.starts..., displayedComponents: .date)
                }
                Picker("Part of the day", selection: $draft.portion) {
                    ForEach(CampusScreens.portions, id: \.self) { portion in
                        Text(portion).tag(portion)
                    }
                }
                TextField("Notes for the sub", text: $draft.notes, axis: .vertical)
            } footer: {
                Text("For a vacancy or extra coverage. Staff absences post their own sub jobs. Any position can have a sub: teacher, aide, custodian, cafeteria, office, nurse.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text("Post and send to subs") }
                }
                .disabled(working || current.args() == nil)
            }
        }
        .navigationTitle("Post a sub job")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog(current.readBack(positionWords: positions.first { $0.id == draft.position }?.words),
                            isPresented: $confirming, titleVisibility: .visible) {
            Button("Post and send to subs") {
                Task { await post() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var current: CampusScreens.PostJob {
        var job = draft
        job.ends = hasEnd ? ends : nil
        return job
    }

    private func post() async {
        guard let args = current.args() else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.jobPosted(try await Backend.shared.call(.campus_post_job, args))
            if result.ok { onPosted(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Staff

struct CampusStaffView: View {
    @State private var list: CampusScreens.StaffList?
    @State private var problem: String?
    @State private var search = ""

    var body: some View {
        List {
            GlassRows {
                if let list, list.allowed {
                    Section {
                        Text("Everyone assigned to a position at your campus, with who is out today.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        LabeledContent("Staff", value: "\(list.rows.count)")
                        LabeledContent("Out today", value: "\(list.outToday.count)")
                            .foregroundStyle(list.outToday.isEmpty ? Color.primary : Color.orange)
                    }
                    Section {
                        let shown = list.matching(search)
                        if shown.isEmpty {
                            Text("No one matches.").foregroundStyle(.secondary)
                        }
                        ForEach(shown) { member in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(member.name).fontWeight(.semibold)
                                    Spacer()
                                    Text(member.out ? "Out" : "In")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(member.out ? Color.orange : Color.green)
                                }
                                Text(member.title).font(.footnote).foregroundStyle(.secondary)
                                if !member.roles.isEmpty {
                                    Text("Campus role: " + member.roles.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
                                }
                                if let email = member.email, let url = URL(string: "mailto:\(email)") {
                                    Link(email, destination: url).font(.footnote)
                                }
                            }
                        }
                    }
                } else if let list {
                    Section { Text(list.reason ?? "The campus staff list is for campus staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading campus staff") }
                }
            }
        }
        .glassList()
        .navigationTitle("Campus staff")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Name or position")
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            list = CampusScreens.StaffList(json: try await Backend.shared.call(.campus_staff_list, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Access

struct CampusAccessView: View {
    @State private var team: CampusScreens.Team?
    @State private var problem: String?
    @State private var note: String?
    @State private var adding = false
    @State private var search = ""

    var body: some View {
        List {
            GlassRows {
                if let team, team.allowed {
                    Section {
                        Text("What each person on your campus can do here. A campus role gives a set of permissions; you can allow or block single permissions for one person. The System Architect sets the defaults for each role.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if team.canAdd {
                            Button {
                                adding = true
                            } label: {
                                Label("Add someone to the team", systemImage: "person.badge.plus")
                            }
                        }
                    }
                    if let note {
                        Section { campusDone(note) }
                    }
                    Section {
                        let shown = search.isEmpty ? team.team : team.team.filter { $0.name.localizedCaseInsensitiveContains(search) }
                        if shown.isEmpty {
                            Text("No one to manage yet.").foregroundStyle(.secondary)
                        }
                        ForEach(shown) { member in
                            NavigationLink {
                                CampusPersonAccessView(person: member, canManage: team.canManage, department: team.department, departmentName: team.departmentName)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(member.name).fontWeight(.semibold)
                                    let line = member.roles.isEmpty ? (member.title ?? "") : member.roles.joined(separator: ", ")
                                    if !line.isEmpty {
                                        Text(line).font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text(team.heading)
                    }
                } else if let team {
                    Section { Text(team.reason ?? "Campus access is for the principal.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading the campus team") }
                }
            }
        }
        .glassList()
        .navigationTitle("Campus access")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Find a person")
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            NavigationStack {
                CampusAddToTeamForm(team: team) { words in
                    note = words
                    adding = false
                    Task { await load() }
                }
            }
        }
    }

    private func load() async {
        do {
            team = CampusScreens.Team(json: try await Backend.shared.call(.campus_app_access, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// What one person can do in the Employee Stack, with Allow, Block or the job title's default for each permission.
struct CampusPersonAccessView: View {
    let person: CampusScreens.TeamMember
    let canManage: Bool
    /// The stack whose access this is: the Employee Stack here, the Information Technology Stack on its Team screen.
    let app: String
    /// The campus or department whose role can be ended here (0351), or nil when every staff member is listed.
    let department: String?
    let departmentName: String?

    init(person: CampusScreens.TeamMember, canManage: Bool, app: String = "campus", department: String? = nil, departmentName: String? = nil) {
        self.person = person
        self.canManage = canManage
        self.app = app
        self.department = department
        self.departmentName = departmentName
    }

    @State private var endingRole = false

    @State private var matrix: CampusScreens.Matrix?
    @State private var problem: String?
    @State private var note: String?
    @State private var pending: PendingChange?
    @State private var reason = ""
    @State private var askingReason = false
    @State private var working = false

    struct PendingChange: Identifiable, Equatable {
        var capability: CampusScreens.Capability
        var effect: String?
        var id: String { capability.key + (effect ?? "default") }
    }

    var body: some View {
        List {
            GlassRows {
                if let matrix, matrix.allowed {
                    Section {
                        Text(matrix.rolesWords).font(.subheadline).foregroundStyle(.secondary)
                        if canManage {
                            Text("Start from the job title's defaults, then allow or block single permissions. Sensitive ones need a reason. Every change is audited.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let note {
                        Section { campusDone(note) }
                    }
                    ForEach(matrix.areas) { area in
                        Section {
                            ForEach(area.capabilities) { capability in
                                row(capability)
                            }
                        } header: {
                            Text(area.area)
                        }
                    }
                    if canManage, department != nil {
                        Section {
                            Button("End their role here", role: .destructive) { endingRole = true }
                                .disabled(working)
                        } footer: {
                            Text("They stop working here today. Their account and everything they did stay. If they are leaving the district, Human Resources records their last day.")
                        }
                    }
                } else if let matrix {
                    Section { Text(matrix.reason ?? "Only someone who manages this team can see another person's access.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading access") }
                }
                if let problem, matrix != nil {
                    Section { campusProblem(problem) }
                }
            }
        }
        .glassList()
        .navigationTitle(person.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog(changeWords, isPresented: pendingShown, titleVisibility: .visible, presenting: pending) { change in
            Button(change.effect == "grant" ? "Allow" : (change.effect == "deny" ? "Block" : "Use the default")) {
                Task { await apply(change, reason: "") }
            }
            Button("Not yet", role: .cancel) {}
        }
        .confirmationDialog("End \(person.name)'s role at \(departmentName ?? "this place")?", isPresented: $endingRole, titleVisibility: .visible) {
            Button("End the role", role: .destructive) {
                Task { await endRole() }
            }
            Button("Not yet", role: .cancel) {}
        }
        .sheet(isPresented: $askingReason) {
            NavigationStack {
                Form {
                    Section {
                        Text("“\(pending?.capability.label ?? "")” is a sensitive permission. The reason is kept with the change.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        TextField("Why does \(person.name) need it?", text: $reason, axis: .vertical)
                    }
                    Section {
                        Button("Allow") {
                            if let change = pending {
                                Task { await apply(change, reason: reason) }
                            }
                        }
                        .disabled(working || reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .navigationTitle("Allow a sensitive permission")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            askingReason = false
                            pending = nil
                        }
                    }
                }
            }
        }
    }

    private var pendingShown: Binding<Bool> {
        Binding(get: { pending != nil && !askingReason }, set: { if !$0 && !askingReason { pending = nil } })
    }

    private var changeWords: String {
        guard let pending else { return "" }
        let label = pending.capability.label
        switch pending.effect {
        case "grant": return "Allow \(person.name) to \(label.lowercased())?"
        case "deny": return "Block \(person.name) from \(label.lowercased())?"
        default: return "Put \(label) back to \(person.name)'s job title default?"
        }
    }

    @ViewBuilder private func row(_ capability: CampusScreens.Capability) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(capability.label).fontWeight(.semibold)
                if capability.sensitive {
                    Text("Sensitive").font(.caption.weight(.semibold)).foregroundStyle(Color.orange)
                }
                Spacer()
                Text(capability.effective ? "Can" : "Can't")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(capability.effective ? Color.green : Color.secondary)
            }
            if !capability.description.isEmpty {
                Text(capability.description).font(.footnote).foregroundStyle(.secondary)
            }
            Text("Job title: \(capability.fromRole ? "yes" : "no")").font(.caption).foregroundStyle(.secondary)
            if let words = capability.overrideWords {
                Text(words).font(.footnote)
            }
            if canManage {
                Menu {
                    Button("Job title default") { choose(capability, effect: nil) }
                    Button("Allow") { choose(capability, effect: "grant") }
                    Button("Block") { choose(capability, effect: "deny") }
                } label: {
                    Label(capability.override == "grant" ? "Allowed" : (capability.override == "deny" ? "Blocked" : "Job title default"),
                          systemImage: "slider.horizontal.3")
                        .font(.footnote)
                }
                .disabled(working)
            }
        }
    }

    private func choose(_ capability: CampusScreens.Capability, effect: String?) {
        guard effect != capability.override else { return }
        reason = ""
        pending = PendingChange(capability: capability, effect: effect)
        if effect == "grant" && capability.sensitive { askingReason = true }
    }

    private func load() async {
        do {
            let args: JSONValue = .object(["p_person": .string(person.id), "p_app": .string(app)])
            matrix = CampusScreens.Matrix(json: try await Backend.shared.call(.capability_matrix, args))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func endRole() async {
        guard let department else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.end_staff_role, CampusScreens.endRoleArgs(person: person.id, department: department))
            let result = CampusScreens.roleEnded(reply)
            if result.ok {
                note = result.words
                problem = nil
            } else {
                problem = result.words
            }
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func apply(_ change: PendingChange, reason: String) async {
        guard let args = CampusScreens.capabilityArgs(person: person.id, capability: change.capability, effect: change.effect, reason: reason)
        else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.capabilitySet(try await Backend.shared.call(.set_person_capability, args),
                                                     label: change.capability.label, effect: change.effect)
            askingReason = false
            pending = nil
            if result.ok {
                note = result.words
                problem = nil
            } else {
                problem = result.words
            }
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's Add someone to the team form (staff_department): the person starts with the job title's permissions.
struct CampusAddToTeamForm: View {
    let team: CampusScreens.Team?
    let onAdded: @MainActor (String) -> Void

    init(team: CampusScreens.Team?, onAdded: @escaping @MainActor (String) -> Void) {
        self.team = team
        self.onAdded = onAdded
    }

    @Environment(\.dismiss) private var dismiss
    @State private var person = ""
    @State private var role = ""
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker("Person", selection: $person) {
                    Text("Choose one").tag("")
                    ForEach(team?.candidates ?? []) { member in
                        Text(member.name).tag(member.id)
                    }
                }
                Picker("Job title", selection: $role) {
                    Text("Choose one").tag("")
                    ForEach(team?.roles ?? []) { choice in
                        Text(choice.words).tag(choice.name)
                    }
                }
            } footer: {
                Text("The person starts with their job title's permissions. Adjust single permissions after. New people are created in Core.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text("Add to the team") }
                }
                .disabled(working || args == nil)
            }
        }
        .navigationTitle("Add to the team")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog(readBack, isPresented: $confirming, titleVisibility: .visible) {
            Button("Add to the team") {
                Task { await add() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var args: JSONValue? {
        guard let department = team?.department else { return nil }
        return CampusScreens.addToTeamArgs(person: person, department: department, role: role, supervisor: nil)
    }

    private var readBack: String {
        let name = team?.candidates.first { $0.id == person }?.name ?? "this person"
        return "Add \(name) to \(team?.departmentName ?? "the campus team") as \(role)? They start with the job title's permissions."
    }

    private func add() async {
        guard let args else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.staff_department, args),
                                               "Added. They start with the job title's defaults.")
            if result.ok { onAdded(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Sub jobs (a substitute's calendar)

struct CampusSubJobsView: View {
    @State private var home: CampusScreens.SubHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var month: String?
    @State private var picked: String?
    @State private var choosing = false
    @State private var chosen: Set<String> = []
    @State private var savingDays = false
    @State private var accepting: CampusScreens.SubJob?
    @State private var working = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    Section { Text(home.reason ?? "Sub jobs are for substitutes.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading sub jobs") }
                }
            }
        }
        .glassList()
        .navigationTitle("Sub jobs")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: month ?? "now") { await load() }
        .refreshable { await load() }
        .confirmationDialog("Save \(chosen.count) day\(chosen.count == 1 ? "" : "s")?", isPresented: $savingDays, titleVisibility: .visible) {
            Button("I can work these days") {
                Task { await saveDays(available: true) }
            }
            Button("Mark these days off") {
                Task { await saveDays(available: false) }
            }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text(chosen.sorted().map { CampusScreens.dayWords($0) }.joined(separator: ", "))
        }
        .confirmationDialog("Accept this job?", isPresented: acceptingShown, titleVisibility: .visible, presenting: accepting) { job in
            Button("Accept \(job.jobNo)") {
                Task { await accept(job) }
            }
            Button("Not yet", role: .cancel) {}
        } message: { job in
            Text("\(job.title) at \(job.campus), \(job.whenWords). The first sub to accept gets it.")
        }
    }

    private var acceptingShown: Binding<Bool> {
        Binding(get: { accepting != nil }, set: { if !$0 { accepting = nil } })
    }

    @ViewBuilder private func content(_ h: CampusScreens.SubHome) -> some View {
        let today = campusToday()
        Section {
            Text(h.nextWords)
        } header: {
            Text("Who's on first")
        }
        if let note {
            Section { campusDone(note) }
        }
        Section {
            LabeledContent("Open for you", value: "\(h.openJobs.count)")
            NavigationLink(value: Route.screen(campusScheduleScreen)) {
                LabeledContent("Booked", value: "\(h.upcoming.count)")
            }
            LabeledContent("Earned this school year", value: CampusScreens.dollars(h.earned))
        }
        Section {
            HStack {
                Button {
                    month = CampusScreens.month(h.month, plus: -1)
                    picked = nil
                } label: {
                    Image(systemName: "chevron.left")
                }
                .accessibilityLabel("Previous month")
                Spacer()
                Text(h.monthWords).font(.headline)
                Spacer()
                Button {
                    month = CampusScreens.month(h.month, plus: 1)
                    picked = nil
                } label: {
                    Image(systemName: "chevron.right")
                }
                .accessibilityLabel("Next month")
            }
            .buttonStyle(.borderless)
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(CampusScreens.weekdays, id: \.self) { name in
                    Text(name).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
                ForEach(0..<h.leadingBlanks, id: \.self) { _ in
                    Color.clear.frame(height: 44)
                }
                ForEach(h.days) { day in
                    dayCell(day, today: today)
                }
            }
            if choosing {
                HStack {
                    Button("Start over") {
                        chosen = []
                        choosing = false
                    }
                    Spacer()
                    Button("Save \(chosen.count) day\(chosen.count == 1 ? "" : "s")") { savingDays = true }
                        .disabled(chosen.isEmpty || working)
                }
                .buttonStyle(.borderless)
            } else {
                Button("Set my availability") {
                    choosing = true
                    chosen = []
                    picked = nil
                }
                .buttonStyle(.borderless)
            }
        } header: {
            Text("My calendar")
        } footer: {
            Text(choosing
                 ? "Tap the days to change, then save them as off or as days you can work."
                 : "Gray days are off. A number means jobs are open for you that day; tap the day to see them.")
        }
        Section {
            if picked != nil {
                Button("Show every open job") { picked = nil }
                    .buttonStyle(.borderless)
            }
            let shown = h.jobs(on: picked)
            if shown.isEmpty {
                Text("No open jobs you can take. You'll get an email when one comes in.").foregroundStyle(.secondary)
            }
            ForEach(shown) { job in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(job.title).fontWeight(.semibold)
                        Spacer()
                        if let pay = job.payWords {
                            Text(pay).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Text("\(job.jobNo) · \(job.campus)").font(.footnote).foregroundStyle(.secondary)
                    Text(job.whenWords).font(.footnote)
                    Text(job.forWords).font(.footnote).foregroundStyle(.secondary)
                    if let notes = job.notes {
                        Text(notes).font(.footnote)
                    }
                    Button("Accept") { accepting = job }
                        .buttonStyle(.borderedProminent)
                        .disabled(working)
                }
            }
        } header: {
            Text(picked.map { "Open jobs on \(CampusScreens.dayWords($0))" } ?? "Open jobs for you")
        }
    }

    @ViewBuilder private func dayCell(_ day: CampusScreens.SubDay, today: String) -> some View {
        let past = day.day < today
        let selected = choosing ? chosen.contains(day.day) : picked == day.day
        Button {
            if choosing {
                if chosen.contains(day.day) { chosen.remove(day.day) } else { chosen.insert(day.day) }
            } else {
                picked = picked == day.day ? nil : day.day
            }
        } label: {
            VStack(spacing: 2) {
                Text("\(day.dayNumber)")
                    .font(.footnote.weight(day.day == today ? .bold : .regular))
                if !day.booked.isEmpty {
                    Image(systemName: "checkmark.circle.fill").font(.caption2).foregroundStyle(Color.green)
                } else if day.open > 0 {
                    Text("\(day.open)").font(.caption2.weight(.semibold)).foregroundStyle(Color.orange)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(selected ? Color.accentColor.opacity(0.25) : (day.off ? Color.secondary.opacity(0.15) : Color.clear))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .opacity(past ? 0.4 : 1)
        }
        .buttonStyle(.plain)
        .disabled(past)
        .accessibilityLabel(dayLabel(day))
    }

    private func dayLabel(_ day: CampusScreens.SubDay) -> String {
        var words = CampusScreens.dayWords(day.day)
        if day.off { words += ", off" }
        if !day.booked.isEmpty { words += ", booked: " + day.booked.map { "\($0.title) at \($0.campus)" }.joined(separator: "; ") }
        if day.open > 0 { words += ", \(day.open) job\(day.open == 1 ? "" : "s") open" }
        return words
    }

    private func load() async {
        let args: JSONValue = .object(["p_month": month.map { JSONValue.string($0) } ?? JSONValue.null])
        do {
            home = CampusScreens.SubHome(json: try await Backend.shared.call(.my_sub_home, args))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func saveDays(available: Bool) async {
        guard let args = CampusScreens.setDaysArgs(chosen, available: available) else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.sub_set_days, args),
                                               available ? "Saved. Jobs on those days will come to you." : "Saved. You won't get offers for those days.")
            if result.ok {
                note = result.words
                problem = nil
                chosen = []
                choosing = false
                await load()
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func accept(_ job: CampusScreens.SubJob) async {
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.booked(try await Backend.shared.call(.sub_accept, .object(["p_job": .string(job.id)])), name: nil)
            accepting = nil
            if result.ok {
                note = result.words
                problem = nil
            } else {
                problem = result.words
            }
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My schedule (a substitute's bookings)

struct CampusMyScheduleView: View {
    @State private var home: CampusScreens.SubHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var dropping: CampusScreens.SubJob?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    Section {
                        Text("Jobs you've accepted. You can cancel here up to \(home.cancelHours) hours before a job starts; after that, call the campus.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        LabeledContent("Booked", value: "\(home.upcoming.count)")
                        LabeledContent("Worked, last 4 months", value: "\(home.workedDays) days")
                        LabeledContent("Earned this school year", value: CampusScreens.dollars(home.earned))
                    } footer: {
                        Text("Paid through district payroll.")
                    }
                    if let note {
                        Section { campusDone(note) }
                    }
                    Section {
                        if home.upcoming.isEmpty {
                            Text("Nothing booked.").foregroundStyle(.secondary)
                            NavigationLink(value: Route.screen(campusSubJobsScreen)) {
                                Label("Find a job", systemImage: "calendar")
                            }
                        }
                        ForEach(home.upcoming) { job in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(job.title).fontWeight(.semibold)
                                Text("\(job.jobNo) · \(job.campus)").font(.footnote).foregroundStyle(.secondary)
                                Text(job.whenWords).font(.footnote)
                                Text(job.forWords).font(.footnote).foregroundStyle(.secondary)
                                if let notes = job.notes {
                                    Text(notes).font(.footnote)
                                }
                                if let code = job.confirmCode {
                                    Text("Confirmation \(code)").font(.footnote.weight(.semibold))
                                }
                                if let pay = job.payWords {
                                    Text(pay).font(.footnote).foregroundStyle(.secondary)
                                }
                                Button("Cancel this job", role: .destructive) { dropping = job }
                                    .buttonStyle(.borderless)
                                    .font(.footnote)
                            }
                        }
                    } header: {
                        Text("Coming up")
                    }
                    Section {
                        if home.history.isEmpty {
                            Text("No jobs worked yet.").foregroundStyle(.secondary)
                        }
                        ForEach(home.history) { worked in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(worked.title).fontWeight(.semibold)
                                Text("\(worked.jobNo) · \(worked.campus)").font(.footnote).foregroundStyle(.secondary)
                                LabeledContent(CampusScreens.span(worked.starts, worked.ends),
                                               value: "\(worked.days) day\(worked.days == 1 ? "" : "s") · \(CampusScreens.money(worked.earned))")
                                    .font(.footnote)
                            }
                        }
                    } header: {
                        Text("Worked")
                    }
                } else if let home {
                    Section { Text(home.reason ?? "My schedule is for substitutes.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { campusProblem(problem) }
                } else {
                    Section { ProgressView("Loading your schedule") }
                }
                if let problem, home != nil {
                    Section { campusProblem(problem) }
                }
            }
        }
        .glassList()
        .navigationTitle("My schedule")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $dropping) { job in
            NavigationStack {
                CampusDropForm(job: job) { words in
                    note = words
                    problem = nil
                    dropping = nil
                    Task { await load() }
                }
            }
        }
    }

    private func load() async {
        do {
            home = CampusScreens.SubHome(json: try await Backend.shared.call(.my_sub_home, .object(["p_month": .null])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Cancelling a booked job (sub_drop), with the reason the campus sees.
struct CampusDropForm: View {
    let job: CampusScreens.SubJob
    let onDropped: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Text("\(job.title) at \(job.campus)")
                Text(job.whenWords).foregroundStyle(.secondary)
                TextField("Why (the campus sees this)", text: $reason, axis: .vertical)
            } footer: {
                Text("Cancel as early as you can. Late cancellations leave a class without a teacher.")
            }
            if let problem {
                Section { campusProblem(problem) }
            }
            Section {
                Button("Cancel the job", role: .destructive) { confirming = true }
                    .disabled(working || CampusScreens.dropArgs(job: job.id, reason: reason) == nil)
            }
        }
        .navigationTitle("Cancel \(job.jobNo)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Keep it") { dismiss() }
            }
        }
        .confirmationDialog("Cancel \(job.jobNo)? The campus is told and the job goes back out to other subs.", isPresented: $confirming,
                            titleVisibility: .visible) {
            Button("Cancel the job", role: .destructive) {
                Task { await drop() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private func drop() async {
        guard let args = CampusScreens.dropArgs(job: job.id, reason: reason) else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.sub_drop, args),
                                               "Cancelled. The campus was told and the job went back out to other subs.")
            if result.ok { onDropped(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My profile (a substitute's contact and preferences)

struct CampusMyProfileView: View {
    @State private var home: CampusScreens.SubHome?
    @State private var profile: CampusScreens.SubProfile?
    @State private var problem: String?
    @State private var note: String?
    @State private var confirming = false
    @State private var working = false

    var body: some View {
        Form {
            if let home, home.allowed, let profile {
                Section {
                    Text("How the district reaches you, and which days and campuses you want offers for. HR sets which kinds of jobs you can take.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let note {
                    Section { campusDone(note) }
                }
                Section {
                    TextField("Mobile phone", text: phoneBinding)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    TextField("Email", text: emailBinding)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("Text me job offers, when the district sends texts", isOn: smsBinding)
                    Toggle("Email me job offers", isOn: emailOKBinding)
                } header: {
                    Text("How to reach me")
                } footer: {
                    Text("Messages say who they're from and never ask for a password. Reply STOP to any text to turn texts off.")
                }
                Section {
                    ForEach(Array(CampusScreens.weekdays.enumerated()), id: \.offset) { index, name in
                        Toggle(name, isOn: weekdayBinding(index + 1))
                    }
                } header: {
                    Text("Days I work")
                }
                Section {
                    ForEach(home.campuses) { campus in
                        Toggle(campus.name, isOn: campusBinding(campus.id))
                    }
                } header: {
                    Text("Campuses")
                } footer: {
                    Text("Leave them all off for any campus.")
                }
                Section {
                    Text("Jobs you can take: \(profile.kindsWords)").font(.footnote).foregroundStyle(.secondary)
                }
                ForEach(profile.problems, id: \.self) { line in
                    Text(line).font(.footnote).foregroundStyle(.secondary)
                }
                if let problem {
                    Section { campusProblem(problem) }
                }
                Section {
                    Button {
                        confirming = true
                    } label: {
                        if working { ProgressView() } else { Text("Save") }
                    }
                    .disabled(working || profile.args == nil)
                }
            } else if let home, !home.allowed {
                Section { Text(home.reason ?? "My profile is for substitutes.").foregroundStyle(.secondary) }
            } else if let problem {
                Section { campusProblem(problem) }
            } else {
                Section { ProgressView("Loading your profile") }
            }
        }
        .navigationTitle("My profile")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .confirmationDialog("Save your profile? Offers come by the ways and on the days you chose.", isPresented: $confirming,
                            titleVisibility: .visible) {
            Button("Save") {
                Task { await save() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    private var phoneBinding: Binding<String> {
        Binding(get: { profile?.phone ?? "" }, set: { profile?.phone = $0 })
    }

    private var emailBinding: Binding<String> {
        Binding(get: { profile?.email ?? "" }, set: { profile?.email = $0 })
    }

    private var smsBinding: Binding<Bool> {
        Binding(get: { profile?.smsOK ?? false }, set: { profile?.smsOK = $0 })
    }

    private var emailOKBinding: Binding<Bool> {
        Binding(get: { profile?.emailOK ?? false }, set: { profile?.emailOK = $0 })
    }

    private func weekdayBinding(_ day: Int) -> Binding<Bool> {
        Binding(get: { profile?.weekdays.contains(day) ?? false },
                set: { on in
                    if on { profile?.weekdays.insert(day) } else { profile?.weekdays.remove(day) }
                })
    }

    private func campusBinding(_ id: String) -> Binding<Bool> {
        Binding(get: { profile?.campuses.contains(id) ?? false },
                set: { on in
                    if on { profile?.campuses.insert(id) } else { profile?.campuses.remove(id) }
                })
    }

    private func load() async {
        do {
            let loaded = CampusScreens.SubHome(json: try await Backend.shared.call(.my_sub_home, .object(["p_month": .null])))
            home = loaded
            profile = loaded.profile
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save() async {
        guard let args = profile?.args else { return }
        working = true
        defer { working = false }
        do {
            let result = CampusScreens.outcome(try await Backend.shared.call(.sub_save_profile, args), "Saved.")
            if result.ok {
                note = result.words
                problem = nil
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
