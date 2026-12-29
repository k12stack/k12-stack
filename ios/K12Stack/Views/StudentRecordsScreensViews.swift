import K12StackCore
import SwiftUI
import UniformTypeIdentifiers

// The Student Records screens on the phone (0294), rebuilt for the phone from the website's Student Records menu:
// Students, Families, Enrollment, Attendance, Scheduling, Report cards, Discipline, Special programs and Data
// protection. Each reads the very function the website reads, so a person sees exactly what the website shows them:
// restricted fields arrive masked, a reveal asks why and is logged, and highly restricted text opens only for the
// people named on it. The district's record notice comes first, as on the website. Every change goes through the
// function the website calls for that screen, which checks again who may. Anything that releases records outside the
// district, or sends a family a welcome email, stays on the website. An action is decided here since 0367, because the
// server checks each one against the district's limits. A letter or a file is printed, never shared. Every screen is
// privacy sensitive, and nothing here is given to Siri, Spotlight, a widget or a notification: it is about students.

// MARK: - Shared pieces

private func srTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

@MainActor private func srCall(_ call: ServerCall, _ args: [String: JSONValue] = [:]) async throws -> JSONValue {
    try await Backend.shared.call(call, .object(args))
}

private func srToday() -> String { SafetyScreens.day(Date()) }

/// A row's title over one or two quieter lines.
private struct StudentRecordsRow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(tone.isEmpty ? Color.secondary : srTone(tone))
            }
            if !more.isEmpty {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct StudentRecordsIntro: View {
    let text: String

    var body: some View {
        Section { Text(text).font(.footnote).foregroundStyle(.secondary) }
    }
}

/// "Who's on first": the one thing to know about the screen.
private struct StudentRecordsFirst: View {
    let text: String

    var body: some View {
        Section {
            Text(text)
        } header: {
            Text("Who's on first")
        }
    }
}

/// The district's notice before a student education record, as the website shows it before each of these screens.
/// When the notice can't be read the screen opens, as on the website, and the server still holds each read.
struct StudentRecordsNoticeGate<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    @State private var notice: TRRecordNotice?
    @State private var checked = false
    @State private var open = false
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        Group {
            if open || (checked && notice?.needsAck != true) {
                content()
            } else {
                List {
                    GlassRows {
                        if let notice, checked {
                            Section {
                                Text(notice.text)
                                Button {
                                    Task { await acknowledge() }
                                } label: {
                                    if working { ProgressView() } else { Text("I understand. Open the screen").fontWeight(.semibold) }
                                }
                                .disabled(working)
                            } header: {
                                Text(notice.title)
                            } footer: {
                                Text(notice.footer)
                            }
                            if let problem {
                                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                            }
                        } else {
                            Section { ProgressView("Reading the district's notice") }
                        }
                    }
                }
                .glassList()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .task { await load() }
            }
        }
        .privacySensitive()
    }

    private func load() async {
        guard !checked else { return }
        if let reply = try? await Backend.shared.call(.record_notice, StudentRecordsScreens.noticeArgs) {
            notice = TRRecordNotice(json: reply)
        }
        checked = true
    }

    private func acknowledge() async {
        working = true
        defer { working = false }
        do {
            if let refused = StudentRecordsScreens.refusal(try await Backend.shared.call(.acknowledge_record_notice, StudentRecordsScreens.noticeArgs)) {
                problem = refused
            } else {
                open = true
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A masked field, shown once after the person says why. The server logs the reveal with the reason.
private struct StudentRecordsRevealView: View {
    let masked: StudentRecordsScreens.Masked
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @State private var shown: StudentRecordsScreens.Revealed?
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        Form {
            if let shown, shown.allowed {
                Section {
                    Text(shown.value).font(.title2.weight(.semibold)).textSelection(.disabled)
                } header: {
                    Text(shown.label)
                } footer: {
                    Text("Shown once. This was logged.")
                }
            } else {
                Section {
                    TextField("Why do you need it?", text: $reason, axis: .vertical).lineLimit(2...4)
                } footer: {
                    Text("Masked fields are shown one at a time, to people whose role needs them. The reason is kept with the access log.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                Section {
                    Button {
                        Task { await reveal() }
                    } label: {
                        if working { ProgressView() } else { Text("Show") }
                    }
                    .disabled(working || StudentRecordsScreens.revealArgs(masked, reason: reason) == nil)
                }
            }
        }
        .privacySensitive()
        .navigationTitle("Show \(masked.label)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private func reveal() async {
        guard let args = StudentRecordsScreens.revealArgs(masked, reason: reason) else { return }
        working = true
        defer { working = false }
        do {
            let r = StudentRecordsScreens.Revealed(json: try await Backend.shared.call(.reveal_student_field, args))
            if r.allowed { shown = r; problem = nil } else { problem = r.reason }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private extension View {
    func studentRecordsReveal(_ masked: Binding<StudentRecordsScreens.Masked?>) -> some View {
        sheet(item: masked) { m in
            NavigationStack { StudentRecordsRevealView(masked: m) }
        }
    }
}

// MARK: - Students

struct StudentRecordsStudentsView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Students") {
            SafetyPage("Students", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.Roster? in
                StudentRecordsScreens.Roster(json: try await srCall(.student_roster))
            }) { r, _ in
                StudentRecordsIntro(text: "The district's students, and the adults recorded against each one. Dates of birth, phones and addresses are masked. Showing one needs a reason and is logged.")
                StudentRecordsFirst(text: r.nextWords)
                Section("The numbers") {
                    LabeledContent("Students", value: "\(r.students.count)")
                    LabeledContent("Adults on file", value: "\(r.adultsOnFile)")
                    LabeledContent("Verified in person", value: "\(r.verified)")
                    LabeledContent("Not cleared for pickup", value: "\(r.noPickup)").foregroundStyle(r.noPickup > 0 ? Color.orange : Color.primary)
                }
                Section("Students") {
                    if r.students.isEmpty { Text("No students loaded yet.").foregroundStyle(.secondary) }
                    ForEach(r.students) { s in
                        NavigationLink {
                            StudentRecordsStudentView(student: s)
                        } label: {
                            StudentRecordsRow(title: s.name, detail: s.line,
                                              more: s.adults.isEmpty ? "No adults recorded" : s.adults.map(\.name).joined(separator: ", "))
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsStudentView: View {
    let student: StudentRecordsScreens.Student
    @State private var masked: StudentRecordsScreens.Masked?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(student.name).font(.headline)
                    if !student.line.isEmpty { Text(student.line).foregroundStyle(.secondary) }
                    Button("Show the date of birth") {
                        masked = StudentRecordsScreens.Masked(table: "students", column: "birth_date", row: student.id, label: "date of birth")
                    }
                }
                Section {
                    if student.adults.isEmpty { Text("None recorded.").foregroundStyle(.secondary) }
                    ForEach(student.adults) { a in
                        VStack(alignment: .leading, spacing: 6) {
                            StudentRecordsRow(title: a.name, detail: a.marks, more: [a.phone, a.email].compactMap { $0 }.joined(separator: " · "),
                                              tone: a.pickup ? "" : "warn")
                            if a.phone != nil {
                                Button("Show the phone number") {
                                    masked = StudentRecordsScreens.Masked(table: "guardians", column: "phone", row: a.guardian, label: "phone number")
                                }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                            }
                        }
                    }
                } header: {
                    Text("Adults on file")
                } footer: {
                    Text("No pickup means not cleared to collect the student, by court order or district record.")
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Student")
        .navigationBarTitleDisplayMode(.inline)
        .studentRecordsReveal($masked)
    }
}

// MARK: - Families

struct StudentRecordsFamiliesView: View {
    @State private var only = "All"

    var body: some View {
        StudentRecordsNoticeGate(title: "Families") {
            SafetyPage("Families", closed: "Only campus staff who verify families see this.", load: { () async throws -> StudentRecordsScreens.FamiliesScreen? in
                let f = StudentRecordsScreens.FamiliesScreen(json: try await srCall(.family_registration_status))
                return f.allowed ? f : nil
            }) { f, _ in
                StudentRecordsIntro(text: "Verified parents and guardians, and whether they have registered for the family portal. Parents can also sign in with the email on file.")
                StudentRecordsFirst(text: f.nextWords)
                Section("The numbers") {
                    ForEach(StudentRecordsScreens.FamiliesScreen.statuses, id: \.self) { s in
                        LabeledContent(s, value: "\(f.count(s))")
                    }
                }
                Section {
                    if let link = f.link { Text(link).textSelection(.enabled) }
                    LabeledContent("Welcome emails", value: f.modeWords)
                } header: {
                    Text("Family portal")
                } footer: {
                    Text("Put the link on the campus and district websites. \(StudentRecordsScreens.familiesOnWebsite)")
                }
                Section {
                    Picker("Show", selection: $only) {
                        Text("All").tag("All")
                        ForEach(StudentRecordsScreens.FamiliesScreen.statuses, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    let shown = only == "All" ? f.families : f.families.filter { $0.status == only }
                    if shown.isEmpty { Text("No families to show.").foregroundStyle(.secondary) }
                    ForEach(shown) { x in
                        StudentRecordsRow(title: x.name, detail: x.status,
                                          more: x.line,
                                          tone: StudentRecordsScreens.tone(x.status))
                    }
                } header: {
                    Text("Families")
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Enrollment

struct StudentRecordsEnrollmentView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Enrollment") {
            SafetyPage("Enrollment", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.EnrollmentScreen? in
                var e = StudentRecordsScreens.EnrollmentScreen(json: try await srCall(.enrollment_overview))
                if e.canManage { e.twins = StudentRecordsScreens.Twin.list(try await srCall(.same_students)) }
                return e.allowed ? e : nil
            }) { e, ask in
                StudentRecordsIntro(text: "Who is enrolled where, registrations waiting for the campus office, and records moving between schools. Every entry and exit is kept as history.")
                StudentRecordsFirst(text: e.nextWords)
                Section("The numbers") {
                    LabeledContent("Enrolled", value: "\(e.enrolled)")
                    Text(e.current?.name ?? "No current year").font(.footnote).foregroundStyle(.secondary)
                    LabeledContent("Registrations to decide", value: "\(e.waiting.count)")
                    LabeledContent("Records requests open", value: "\(e.requests.filter { $0.status == "Open" }.count)")
                    LabeledContent("Students with no enrollment row", value: "\(e.notEnrolled)")
                    if e.notEnrolled > 0 && e.canCalendar {
                        Button("Give each one a row") { ask(SafetyAction(StudentRecordsScreens.backfillForm(e.notEnrolled))) }
                    }
                }
                Section("By campus") {
                    ForEach(e.campuses) { c in LabeledContent(c.name, value: "\(c.enrolled)") }
                }
                if !e.byGrade.isEmpty {
                    Section("By grade") {
                        ForEach(Array(e.byGrade.enumerated()), id: \.offset) { _, g in LabeledContent(g.grade.isEmpty ? "Not set" : g.grade, value: "\(g.n)") }
                    }
                }
                Section {
                    if e.registrations.isEmpty { Text("No registrations waiting.").foregroundStyle(.secondary) }
                    ForEach(e.registrations) { r in
                        NavigationLink {
                            StudentRecordsRegistrationView(id: r.id)
                        } label: {
                            StudentRecordsRow(title: r.name, detail: r.status, more: "\(r.kindWords) · \(r.line)", tone: StudentRecordsScreens.tone(r.status))
                        }
                    }
                    if e.canManage {
                        Button("Register a student") { ask(SafetyAction(StudentRecordsScreens.registerForm(campuses: e.campusOptions))) }
                    }
                } header: {
                    Text("Registrations")
                } footer: {
                    Text("Online registration is \(e.registrationOpen ? "open" : "closed") (Settings › Enrollment). Whoever enters a registration can't approve it.")
                }
                if !e.twins.isEmpty {
                    Section {
                        ForEach(e.twins) { t in
                            Button {
                                ask(SafetyAction(StudentRecordsScreens.differForm(t)))
                            } label: {
                                StudentRecordsRow(title: t.name, detail: t.why, more: "\(t.oneLine)\n\(t.otherLine)", tone: "warn")
                            }
                            .foregroundStyle(Color.primary)
                        }
                    } header: {
                        Text("Could these be the same student?")
                    } footer: {
                        Text("Records are never joined automatically. If it is one student, withdraw the extra record and keep working on the other one.")
                    }
                }
                Section {
                    if e.moves.isEmpty { Text("No one entered or left in the last 30 days.").foregroundStyle(.secondary) }
                    ForEach(e.moves) { m in
                        StudentRecordsRow(title: m.student, detail: m.place, more: m.dates)
                    }
                    if e.canManage {
                        Button("Withdraw a student") { ask(SafetyAction(StudentRecordsScreens.withdrawForm(e, today: srToday()))) }
                        Button("Transfer inside the district") { ask(SafetyAction(StudentRecordsScreens.transferForm(e, today: srToday()))) }
                    }
                } header: {
                    Text("Entries and exits, last 30 days")
                }
                Section {
                    if e.requests.isEmpty { Text("No records requests.").foregroundStyle(.secondary) }
                    ForEach(e.requests) { q in
                        VStack(alignment: .leading, spacing: 6) {
                            StudentRecordsRow(title: q.student, detail: "\(q.directionWords) · \(q.otherSchool)",
                                              more: q.dates,
                                              tone: q.late ? "bad" : "")
                            if e.canManage, let done = StudentRecordsScreens.completeRequestForm(q) {
                                Button("Mark done") { ask(SafetyAction(done)) }.buttonStyle(.borderless).font(.footnote)
                            }
                        }
                    }
                    if e.canManage {
                        Button("Log a records request") { ask(SafetyAction(StudentRecordsScreens.recordsRequestForm(e, today: srToday()))) }
                    }
                } header: {
                    Text("Records requests")
                } footer: {
                    Text("The due date counts working days from the request (Settings › Enrollment). The transfer file format (TREx) is not built: ask Student Services. \(StudentRecordsScreens.outgoingOnWebsite)")
                }
                Section {
                    if e.years.isEmpty { Text("No school year yet.").foregroundStyle(.secondary) }
                    ForEach(e.years) { y in
                        VStack(alignment: .leading, spacing: 6) {
                            StudentRecordsRow(title: y.name, detail: y.datesWords, more: y.daysWords, tone: StudentRecordsScreens.tone(y.status))
                            if e.canCalendar {
                                HStack {
                                    if y.instructionDays == 0 {
                                        Button("Build calendar") { ask(SafetyAction(StudentRecordsScreens.buildCalendarForm(y))) }
                                    }
                                    Button("Mark a day") { ask(SafetyAction(StudentRecordsScreens.dayForm(y))) }
                                    if y.status == "Planning" {
                                        if e.current == nil {
                                            Button("Make current") { ask(SafetyAction(StudentRecordsScreens.makeCurrentForm(y))) }
                                        }
                                        Button("Re-registration") { ask(SafetyAction(StudentRecordsScreens.reregistrationForm(y))) }
                                    }
                                }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                            }
                        }
                    }
                    if e.canCalendar {
                        Button("Add a school year") { ask(SafetyAction(StudentRecordsScreens.yearForm())) }
                    }
                } header: {
                    Text("School year")
                }
                Section {
                    if e.requirements.isEmpty { Text("Nothing entered. The district enters its own list, with the law or policy behind each item.").foregroundStyle(.secondary) }
                    ForEach(e.requirements) { q in
                        StudentRecordsRow(title: q.label, detail: "\(q.forWords) · \(q.required ? "required" : "not required")", more: q.basis ?? "")
                    }
                    if e.canCalendar {
                        Button("Add a document") { ask(SafetyAction(StudentRecordsScreens.requirementForm())) }
                    }
                } header: {
                    Text("What registration asks for")
                }
                Section {
                    if e.codes.isEmpty { Text("No codes entered yet.").foregroundStyle(.secondary) }
                    ForEach(e.codes) { c in
                        StudentRecordsRow(title: "\(c.code) \(c.label)", detail: c.kind, more: c.stateWords)
                    }
                    if e.canCalendar {
                        Button("Add a code") { ask(SafetyAction(StudentRecordsScreens.enrollmentCodeForm())) }
                    }
                } header: {
                    Text("Entry and exit codes")
                } footer: {
                    Text("State codes come from the state's published list, entered by the district. None are built in.")
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsRegistrationView: View {
    let id: String
    @State private var masked: StudentRecordsScreens.Masked?

    var body: some View {
        SafetyPage("Registration", closed: "This registration isn't open to you any more.", load: { () async throws -> StudentRecordsScreens.EnrollmentScreen? in
            var e = StudentRecordsScreens.EnrollmentScreen(json: try await srCall(.enrollment_overview))
            guard e.allowed, let r = e.registrations.first(where: { $0.id == id }) else { return nil }
            if e.canManage && r.status == "Submitted" && !r.mine {
                e.matches = StudentRecordsScreens.Match.list(try await srCall(.registration_matches, ["p_id": .string(id)]))
            }
            return e
        }) { e, ask in
            if let r = e.registrations.first(where: { $0.id == id }) {
                Section {
                    Text(r.name).font(.headline)
                    Text(r.line).foregroundStyle(.secondary)
                    LabeledContent("Kind", value: r.kindWords)
                    LabeledContent("Status", value: r.status).foregroundStyle(srTone(StudentRecordsScreens.tone(r.status)))
                }
                if !e.matches.isEmpty {
                    Section("This may be a student we already have") {
                        ForEach(e.matches) { m in StudentRecordsRow(title: m.name, detail: m.why, more: m.line, tone: "warn") }
                    }
                }
                Section("Parent or guardian") {
                    Text(r.adult ?? "Not given")
                    if let phone = r.adultPhone {
                        LabeledContent("Phone", value: phone)
                        Button("Show the phone number") {
                            masked = StudentRecordsScreens.Masked(table: "registrations", column: "adult_phone", row: r.id, label: "phone number")
                        }
                    }
                }
                Section {
                    if r.documents.isEmpty { Text("None asked for.").foregroundStyle(.secondary) }
                    ForEach(r.documents) { d in
                        if e.canManage {
                            Button {
                                ask(SafetyAction(StudentRecordsScreens.documentForm(r, d)))
                            } label: {
                                StudentRecordsRow(title: d.label, detail: d.status, more: d.required ? "Required" : "", tone: StudentRecordsScreens.tone(d.status))
                            }
                            .foregroundStyle(Color.primary)
                        } else {
                            StudentRecordsRow(title: d.label, detail: d.status, more: d.required ? "Required" : "", tone: StudentRecordsScreens.tone(d.status))
                        }
                    }
                } header: {
                    Text("Documents")
                }
                if e.canManage {
                    Section {
                        if r.status == "Draft" {
                            Button("Send in") { ask(SafetyAction(StudentRecordsScreens.submitForm(r))) }
                        } else if r.status == "Submitted" {
                            if r.mine {
                                Text("You entered this registration. Someone else decides it.").foregroundStyle(.secondary)
                            } else {
                                Button("Decide") { ask(SafetyAction(StudentRecordsScreens.decideForm(r, alike: e.matches))) }
                            }
                        } else {
                            Text("Decided: \(r.status).").foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .privacySensitive()
        .studentRecordsReveal($masked)
    }
}

// MARK: - Attendance

struct StudentRecordsAttendanceView: View {
    @State private var day = srToday()
    @State private var masked: StudentRecordsScreens.Masked?

    private var pickedDay: Binding<Date> {
        Binding(get: { SafetyScreens.date(day: day) ?? Date() }, set: { day = SafetyScreens.day($0) })
    }

    var body: some View {
        StudentRecordsNoticeGate(title: "Attendance") {
            SafetyPage("Attendance", key: day, closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.AttendanceScreen? in
                let a = StudentRecordsScreens.AttendanceScreen(json: try await srCall(.attendance_overview, ["p_day": .string(day)]))
                return a.allowed ? a : nil
            }, top: {
                Section {
                    DatePicker("Day", selection: pickedDay, in: ...Date(), displayedComponents: .date)
                }
            }) { a, ask in
                StudentRecordsIntro(text: "Teachers take roll for their classes. The office enters daily attendance and corrects any entry with a reason. Every change is kept.")
                StudentRecordsFirst(text: a.nextWords)
                if a.codes.isEmpty {
                    Section { Text("No attendance codes yet. Student Services enters the district's list.").foregroundStyle(Color.orange) }
                }
                if !a.myClasses.isEmpty {
                    Section("My classes") {
                        ForEach(a.myClasses) { c in
                            NavigationLink {
                                StudentRecordsRollView(classID: c.id, day: a.day)
                            } label: {
                                StudentRecordsRow(title: c.name, detail: c.rollWords,
                                                  more: [c.period.map { "Period \($0)" }, "\(c.students) students"].compactMap { $0 }.joined(separator: " · "),
                                                  tone: c.taken ? "ok" : "warn")
                            }
                        }
                    }
                }
                if a.canManage {
                    Section("The numbers") {
                        LabeledContent("Enrolled", value: "\(a.enrolled)")
                        LabeledContent("Absent", value: "\(a.absent)")
                        if !a.presentWords.isEmpty { Text(a.presentWords).font(.footnote).foregroundStyle(.secondary) }
                        LabeledContent("Tardy", value: "\(a.tardy)")
                        LabeledContent("Rolls not taken", value: "\(a.rollsDue)").foregroundStyle(a.rollsDue > 0 ? Color.orange : Color.primary)
                        let closed = a.campuses.filter { !$0.schoolDay }.map(\.name)
                        if !closed.isEmpty {
                            Text("Not a school day on the calendar for: \(closed.joined(separator: ", ")).").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Section {
                        if a.exceptions.isEmpty { Text("Everyone is marked present.").foregroundStyle(.secondary) }
                        ForEach(a.exceptions) { x in
                            Button {
                                ask(SafetyAction(StudentRecordsScreens.correctForm(a, student: x.student, name: x.name)))
                            } label: {
                                StudentRecordsRow(title: x.name, detail: x.label, more: x.grade.map { "Grade \($0) · Correct" } ?? "Correct", tone: x.tone)
                            }
                            .foregroundStyle(Color.primary)
                        }
                        Button("Enter daily attendance") { ask(SafetyAction(StudentRecordsScreens.correctForm(a))) }
                    } header: {
                        Text("Absent or tardy")
                    } footer: {
                        Text(a.officialWords)
                    }
                    Section("Absence notes from parents") {
                        if a.notes.isEmpty { Text("No notes waiting.").foregroundStyle(.secondary) }
                        ForEach(a.notes) { n in
                            VStack(alignment: .leading, spacing: 6) {
                                StudentRecordsRow(title: n.student, detail: n.days, more: n.by.map { "From \($0)" } ?? "")
                                HStack {
                                    Button("Show the reason") {
                                        masked = StudentRecordsScreens.Masked(table: "absence_notes", column: "reason", row: n.id, label: "the reason")
                                    }
                                    Button("Accept") { ask(SafetyAction(StudentRecordsScreens.noteForm(n, accept: true))) }
                                    Button("Don't accept") { ask(SafetyAction(StudentRecordsScreens.noteForm(n, accept: false))) }
                                }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                            }
                        }
                    }
                    Section("Rolls not taken") {
                        if a.notTaken.isEmpty { Text("Every roll is in.").foregroundStyle(.secondary) }
                        ForEach(a.notTaken) { c in
                            NavigationLink {
                                StudentRecordsRollView(classID: c.id, day: a.day)
                            } label: {
                                StudentRecordsRow(title: c.name, detail: [c.period.map { "Period \($0)" }, c.teacher].compactMap { $0 }.joined(separator: " · "), more: c.campus)
                            }
                        }
                    }
                    Section {
                        if a.watch.isEmpty { Text("No one is on the watch list.").foregroundStyle(.secondary) }
                        ForEach(a.watch) { w in
                            StudentRecordsRow(title: w.name, detail: "\(w.unexcused) unexcused absences", more: "Last \(StudentRecordsScreens.day(w.last))", tone: "warn")
                        }
                    } header: {
                        Text("Watch list")
                    } footer: {
                        Text("\(a.watchAbsences) or more unexcused absences in \(a.watchDays) days (Settings › Attendance). This is the district's own early warning, before any count in Attendance follow-up.")
                    }
                    Section {
                        NavigationLink("Attendance follow-up") { StudentRecordsFollowUpView() }
                    } footer: {
                        Text("Who reached one of the district's counts, what was done, letters and the referral file.")
                    }
                    Section("Corrections") {
                        if a.changes.isEmpty { Text("No corrections.").foregroundStyle(.secondary) }
                        ForEach(a.changes) { c in
                            StudentRecordsRow(title: c.student, detail: c.what, more: c.more)
                        }
                    }
                }
                Section("Attendance codes") {
                    if a.codes.isEmpty { Text("None entered.").foregroundStyle(.secondary) }
                    ForEach(a.codes) { c in
                        StudentRecordsRow(title: "\(c.code) \(c.label)", detail: c.kind + (c.excused ? ", excused" : ""), more: c.stateWords)
                    }
                    if a.canCodes {
                        Button("Add an attendance code") { ask(SafetyAction(StudentRecordsScreens.attendanceCodeForm())) }
                    }
                }
            }
            .studentRecordsReveal($masked)
        }
        .privacySensitive()
    }
}

/// One class's roll for one day: mark only who is absent or late, then save it with the website's take_attendance.
private struct StudentRecordsRollView: View {
    let classID: String
    let day: String
    @State private var roll: StudentRecordsScreens.Roll?
    @State private var marks: [String: String] = [:]
    @State private var loaded = false
    @State private var problem: String?
    @State private var note: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let note {
                    Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let roll, roll.allowed {
                    Section {
                        Text(roll.className).font(.headline)
                        Text(StudentRecordsScreens.day(roll.day) + (roll.period.map { " · period \($0)" } ?? "")).foregroundStyle(.secondary)
                        if !roll.schoolDay {
                            Text("This isn't a school day on the calendar.").foregroundStyle(Color.orange)
                        }
                    } footer: {
                        Text(roll.takenWords)
                    }
                    Section("Students") {
                        if roll.students.isEmpty { Text("No students on this roll.").foregroundStyle(.secondary) }
                        ForEach(roll.students) { s in
                            Picker(selection: mark(s.id)) {
                                ForEach(roll.markOptions) { o in Text(o.label).tag(o.value) }
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.name)
                                    if let office = s.office { Text("Office: \(office)").font(.footnote).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }
                    Section {
                        Button {
                            Task { await save() }
                        } label: {
                            if working { ProgressView() } else { Text("Save roll").fontWeight(.semibold) }
                        }
                        .disabled(working)
                    }
                } else if loaded {
                    Section { Text("That roll isn't yours to take.").foregroundStyle(.secondary) }
                } else {
                    Section { ProgressView("Loading the roll") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle("Roll")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func mark(_ student: String) -> Binding<String> {
        Binding(get: { marks[student] ?? "" }, set: { marks[student] = $0 })
    }

    private func load() async {
        do {
            let r = StudentRecordsScreens.Roll(json: try await srCall(.attendance_roll, ["p_class": .string(classID), "p_day": .string(day)]))
            roll = r
            marks = r.marks
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
        loaded = true
    }

    private func save() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.take_attendance, StudentRecordsScreens.rollArgs(classID: classID, day: day, marks: marks))
            if let refused = StudentRecordsScreens.refusal(reply) {
                problem = refused
            } else {
                problem = nil
                note = "Roll saved. \(reply["marked"]?.number.map { Int($0) } ?? 0) marked."
                await load()
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Attendance follow-up (0366)

/// Prints on the campus's own printer. Nothing is shared or saved, and the job's name says nothing about the student.
@MainActor private func srPrint(_ words: String) {
    let info = UIPrintInfo(dictionary: nil)
    info.outputType = .general
    info.jobName = "K12 Stack"
    let formatter = UISimpleTextPrintFormatter(text: words)
    formatter.font = UIFont.systemFont(ofSize: 12)
    formatter.perPageContentInsets = UIEdgeInsets(top: 72, left: 72, bottom: 72, right: 72)
    let printer = UIPrintInteractionController.shared
    printer.printInfo = info
    printer.printFormatter = formatter
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if UIDevice.current.userInterfaceIdiom == .pad, let window = scenes.compactMap({ $0.keyWindow }).first {
        printer.present(from: CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 1, height: 1), in: window, animated: true, completionHandler: nil)
    } else {
        printer.present(animated: true, completionHandler: nil)
    }
}

/// One of the district's own counts or limits, where it was read, and whether it is in force.
private struct StudentRecordsLimitRow: View {
    let limit: StudentRecordsScreens.Limit
    let canChange: Bool
    let ask: (SafetyAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StudentRecordsRow(title: limit.words, detail: limit.statusWords, more: limit.moreWords, tone: limit.inForce ? "ok" : "warn")
            if canChange {
                HStack {
                    if !limit.inForce && !limit.mine {
                        Button("Confirm") { ask(SafetyAction(StudentRecordsScreens.confirmLimitForm(limit))) }
                    }
                    Button("Take out") { ask(SafetyAction(StudentRecordsScreens.retireLimitForm(limit))) }
                }
                .buttonStyle(.borderless)
                .font(.footnote)
                if !limit.inForce && limit.mine {
                    Text("You entered this one, so someone else confirms it.").font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct StudentRecordsReachedRow: View {
    let reached: StudentRecordsScreens.Reached

    var body: some View {
        StudentRecordsRow(title: reached.words, detail: reached.line, tone: reached.answeredOn == nil ? "warn" : "ok")
    }
}

/// Who reached one of the district's counts, what was done for each, and what is next.
private struct StudentRecordsFollowUpView: View {
    @State private var other = ""

    var body: some View {
        SafetyPage("Attendance follow-up", closed: "The campus attendance office works this list.", load: { () async throws -> StudentRecordsScreens.FollowUpScreen? in
            let f = StudentRecordsScreens.FollowUpScreen(json: try await srCall(.attendance_follow_up))
            return f.allowed ? f : nil
        }) { f, ask in
            StudentRecordsFirst(text: f.nextWords)
            Section {
                if f.list.isEmpty { Text("Nobody has reached a count, and no follow-up is open.").foregroundStyle(.secondary) }
                ForEach(f.list) { s in
                    NavigationLink {
                        StudentRecordsFollowUpStudentView(student: s.id)
                    } label: {
                        StudentRecordsRow(title: s.name, detail: s.nextWords, more: s.line, tone: s.late ? "bad" : s.done.isEmpty ? "warn" : "")
                    }
                }
            } header: {
                Text("Students")
            } footer: {
                Text("Counted from the official record since the first day of this school year. A corrected or excused absence comes off by itself.")
            }
            Section("Start for another student") {
                Picker("Student", selection: $other) {
                    Text("Choose").tag("")
                    ForEach(f.students) { s in Text(s.label).tag(s.value) }
                }
                if !other.isEmpty {
                    NavigationLink("Open this student") { StudentRecordsFollowUpStudentView(student: other) }
                }
            }
            if !f.letters.isEmpty || !f.packets.isEmpty {
                Section("Letters and files to finish") {
                    ForEach(f.letters) { l in
                        NavigationLink {
                            StudentRecordsLetterView(id: l.id)
                        } label: {
                            StudentRecordsRow(title: l.title, detail: l.line)
                        }
                    }
                    ForEach(f.packets) { p in
                        NavigationLink {
                            StudentRecordsReferralFileView(id: p.id)
                        } label: {
                            StudentRecordsRow(title: p.title, detail: p.line)
                        }
                    }
                }
            }
            Section {
                if f.limits.isEmpty { Text("None entered. Nothing is built in.").foregroundStyle(.secondary) }
                ForEach(f.limits) { l in StudentRecordsLimitRow(limit: l, canChange: f.canRules, ask: ask) }
                if f.canRules {
                    ForEach(Array(StudentRecordsScreens.attendanceLimitForms(today: srToday()).enumerated()), id: \.offset) { _, form in
                        Button(form.title) { ask(SafetyAction(form)) }
                    }
                }
            } header: {
                Text("Counts and papers")
            } footer: {
                Text("How many unexcused absences ask for which step, and what a referral file must hold. One counts nothing until a second person confirms it.")
            }
            Section {
                if f.templates.isEmpty { Text("No letter yet. Student Services writes the wording.").foregroundStyle(.secondary) }
                ForEach(f.templates) { t in
                    VStack(alignment: .leading, spacing: 6) {
                        StudentRecordsRow(title: "\(t.name), \(t.language)", detail: t.title, more: t.counsel ?? StudentRecordsScreens.unverified)
                        if f.canRules {
                            Button("Change") { ask(SafetyAction(StudentRecordsScreens.templateForm(t))) }
                                .buttonStyle(.borderless).font(.footnote)
                        }
                    }
                }
                if f.canRules {
                    Button("Add a letter") { ask(SafetyAction(StudentRecordsScreens.templateForm(nil))) }
                }
            } header: {
                Text("Letters the district wrote")
            } footer: {
                Text("Email to parents is \(f.emailOn ? "on" : "off") (Settings › Attendance). The email says a letter is waiting and names no student.")
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsFollowUpStudentView: View {
    let student: String

    var body: some View {
        SafetyPage("Follow-up", closed: "Attendance follow-up for that student isn't part of your role.", load: { () async throws -> StudentRecordsScreens.FollowUpDetail? in
            let s = StudentRecordsScreens.FollowUpDetail(json: try await srCall(.attendance_follow_up_student, ["p_student": .string(student)]))
            return s.allowed ? s : nil
        }) { s, ask in
            Section {
                Text(s.name).font(.headline)
                Text(s.line).font(.footnote).foregroundStyle(.secondary)
                Button("Record a step") { ask(SafetyAction(StudentRecordsScreens.stepForm(s, today: srToday()))) }
                if !s.adults.isEmpty && !s.templates.isEmpty {
                    Button("Write a letter") { ask(SafetyAction(StudentRecordsScreens.letterForm(s))) }
                }
                if let why = s.noAdults { Text(why).font(.footnote).foregroundStyle(Color.orange) }
            }
            Section("Unexcused absences: \(s.absences.count)") {
                Text(s.absenceWords)
                ForEach(s.reached) { r in StudentRecordsReachedRow(reached: r) }
            }
            Section("What was done") {
                if s.steps.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
                ForEach(s.steps) { x in StudentRecordsRow(title: x.kind, detail: x.line, more: x.note ?? "") }
            }
            if !s.letters.isEmpty || !s.packets.isEmpty {
                Section("Letters and files") {
                    ForEach(s.letters) { l in
                        NavigationLink {
                            StudentRecordsLetterView(id: l.id)
                        } label: {
                            StudentRecordsRow(title: l.title, detail: l.line)
                        }
                    }
                    ForEach(s.packets) { p in
                        NavigationLink {
                            StudentRecordsReferralFileView(id: p.id)
                        } label: {
                            StudentRecordsRow(title: p.title, detail: p.line)
                        }
                    }
                }
            }
            if s.open {
                Section {
                    Button("Put together a referral file") { ask(SafetyAction(StudentRecordsScreens.fileForm(s))) }
                    Button("Close the follow-up") { ask(SafetyAction(StudentRecordsScreens.closeFollowUpForm(s))) }
                } footer: {
                    Text("K12 Stack never files anything with a court.")
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsLetterView: View {
    let id: String

    var body: some View {
        SafetyPage("Letter", closed: "That letter isn't yours to open.", load: { () async throws -> StudentRecordsScreens.Letter? in
            let l = StudentRecordsScreens.Letter(json: try await srCall(.attendance_letter, ["p_id": .string(id)]))
            return l.allowed ? l : nil
        }) { l, ask in
            Section {
                Text(l.title).font(.headline)
                Text(l.line).font(.footnote).foregroundStyle(.secondary)
                if l.isUnverified { Text("This wording: \(StudentRecordsScreens.unverified).").foregroundStyle(Color.orange) }
                if let why = l.sentBack { Text("Sent back: \(why)").foregroundStyle(Color.orange) }
                if let note = l.addressNote { Text(note).foregroundStyle(Color.orange) }
            }
            Section("To \(l.parent)") {
                if let address = l.address { Text(address) }
                Text(l.body)
            }
            Section {
                if l.canApprove {
                    Button("Approve") { ask(SafetyAction(StudentRecordsScreens.approveLetterForm(l))) }
                    Button("Send back") { ask(SafetyAction(StudentRecordsScreens.sendBackLetterForm(l))) }
                }
                if l.canEdit { Button("Change the words") { ask(SafetyAction(StudentRecordsScreens.editLetterForm(l))) } }
                if l.canGoOut { Button("Print") { srPrint(l.printed) } }
                if l.canDeliver { Button("Record delivery") { ask(SafetyAction(StudentRecordsScreens.deliverLetterForm(l, today: srToday()))) } }
                if l.canEmail { Button("Email that it is waiting") { ask(SafetyAction(StudentRecordsScreens.emailLetterForm(l))) } }
                if l.canWithdraw { Button("Withdraw", role: .destructive) { ask(SafetyAction(StudentRecordsScreens.withdrawLetterForm(l))) } }
            } footer: {
                if l.status == "Draft" && l.mine { Text("You wrote it, so someone else approves it.") }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsReferralFileView: View {
    let id: String

    var body: some View {
        SafetyPage("Referral file", closed: "That file isn't yours to open.", load: { () async throws -> StudentRecordsScreens.ReferralFile? in
            let f = StudentRecordsScreens.ReferralFile(json: try await srCall(.attendance_packet, ["p_id": .string(id)]))
            return f.allowed ? f : nil
        }) { f, ask in
            Section {
                Text(f.student).font(.headline)
                Text(f.about).foregroundStyle(.secondary)
                Text(f.line).font(.footnote).foregroundStyle(.secondary)
                Text(f.warning).font(.footnote).foregroundStyle(Color.orange)
            }
            Section("Unexcused absences: \(f.absences.count)") {
                Text(f.absences.map { StudentRecordsScreens.day($0) }.joined(separator: "; "))
                ForEach(f.counts) { r in StudentRecordsReachedRow(reached: r) }
            }
            Section("What was tried") {
                ForEach(f.steps) { x in StudentRecordsRow(title: x.kind, detail: x.line, more: x.note ?? "") }
            }
            Section("Letters delivered") {
                if f.letters.isEmpty { Text("None.").foregroundStyle(.secondary) }
                ForEach(Array(f.letters.enumerated()), id: \.offset) { _, l in Text(l) }
            }
            Section("Papers") {
                if f.papers.isEmpty { Text("The district lists none.").foregroundStyle(.secondary) }
                ForEach(f.papers) { p in StudentRecordsRow(title: p.label, detail: p.line, tone: p.keptAt == nil ? "bad" : "") }
                if f.status == "Draft" && !f.missing.isEmpty {
                    Button("Add a paper") { ask(SafetyAction(StudentRecordsScreens.filePaperForm(f, today: srToday()))) }
                }
            }
            Section {
                Button("Print") { srPrint(f.printed) }
                if f.canReview { Button("Mark reviewed") { ask(SafetyAction(StudentRecordsScreens.reviewFileForm(f))) } }
                if f.status == "Reviewed" { Button("Record what happened") { ask(SafetyAction(StudentRecordsScreens.fileResultForm(f, today: srToday()))) } }
            } footer: {
                if f.status == "Draft" && f.mine { Text("You put it together, so someone else reviews it.") }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Scheduling

struct StudentRecordsSchedulingView: View {
    @State private var year = ""

    var body: some View {
        StudentRecordsNoticeGate(title: "Scheduling") {
            SafetyPage("Scheduling", key: year, closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.ScheduleScreen? in
                let s = StudentRecordsScreens.ScheduleScreen(json: try await srCall(.schedule_overview, ["p_year": year.isEmpty ? .null : .string(year)]))
                return s.allowed ? s : nil
            }) { s, ask in
                StudentRecordsIntro(text: "Course requests become a master schedule. The scheduler fills first choices first and keeps sections balanced. " + (s.alone ? "Publishing makes the classes, so teachers can take roll and enter grades." : "Publishing sends classes, teachers and rosters to Teaching and Learning."))
                StudentRecordsFirst(text: s.nextWords)
                if s.yearID != nil {
                    Section {
                        if s.years.count > 1 {
                            Picker("School year", selection: $year) {
                                ForEach(s.years) { y in Text(y.label).tag(y.value) }
                            }
                        } else {
                            LabeledContent("School year", value: s.yearName ?? "")
                        }
                        LabeledContent("Sections", value: "\(s.sections.count)")
                        LabeledContent("Seats filled", value: "\(s.filledSeats) of \(s.seats)")
                        LabeledContent("Requests unfilled", value: "\(s.unfilled.count)")
                        LabeledContent("Courses short of seats", value: "\(s.short)")
                    }
                    Section("What you can do") {
                        Button("Run the scheduler") { ask(SafetyAction(StudentRecordsScreens.runSchedulerForm(s))) }
                        Button("Publish the schedule") { ask(SafetyAction(StudentRecordsScreens.publishForm(s))) }
                        if s.canAddCourse {
                            Button("Add a course") { ask(SafetyAction(StudentRecordsScreens.courseForm())) }
                        }
                        NavigationLink("Schedule one student") { StudentRecordsWalkInView(year: s.yearID ?? "") }
                        Button("Add a section") { ask(SafetyAction(StudentRecordsScreens.sectionForm(s))) }
                        Button("Add a course request") { ask(SafetyAction(StudentRecordsScreens.courseRequestForm(s))) }
                        Button("Change a schedule") { ask(SafetyAction(StudentRecordsScreens.changeScheduleForm(s))) }
                    }
                    if !s.clashes.isEmpty {
                        Section("Double-booked") {
                            ForEach(s.clashes) { c in StudentRecordsRow(title: c.what, detail: c.line, more: c.kindWords, tone: "bad") }
                        }
                    }
                    Section("Master schedule") {
                        if s.sections.isEmpty { Text("No sections yet. Add one, or look at demand below to see what is needed.").foregroundStyle(.secondary) }
                        ForEach(s.sections) { x in
                            if x.status == "Draft" {
                                Button {
                                    ask(SafetyAction(StudentRecordsScreens.sectionForm(s, x)))
                                } label: {
                                    sectionRow(x)
                                }
                                .foregroundStyle(Color.primary)
                            } else {
                                sectionRow(x)
                            }
                        }
                    }
                    Section("Demand by course") {
                        if s.demand.isEmpty { Text("No course requests entered.").foregroundStyle(.secondary) }
                        ForEach(s.demand) { d in
                            StudentRecordsRow(title: d.course, detail: "\(d.requests) requests · \(d.sections) sections · \(d.seats) seats",
                                              more: d.short > 0 ? "\(d.short) short" : "", tone: d.short > 0 ? "bad" : "")
                        }
                    }
                    Section("Conflict report") {
                        if s.unfilled.isEmpty { Text("Every first-choice request is scheduled.").foregroundStyle(.secondary) }
                        ForEach(s.unfilled) { u in StudentRecordsRow(title: u.student, detail: u.course, more: u.why) }
                    }
                    Section {
                        if s.terms.isEmpty { Text("Every class runs all year. Add semesters to run half-year classes, two to a room and period.").foregroundStyle(.secondary) }
                        ForEach(s.terms) { t in
                            VStack(alignment: .leading, spacing: 6) {
                                StudentRecordsRow(title: t.name, detail: t.line)
                                if s.canTerms {
                                    HStack {
                                        Button("Change") { ask(SafetyAction(StudentRecordsScreens.termForm(s, t))) }
                                        if t.sections == 0 {
                                            Button("Remove") { ask(SafetyAction(StudentRecordsScreens.removeTermForm(t))) }
                                        }
                                    }
                                    .buttonStyle(.borderless)
                                    .font(.footnote)
                                }
                            }
                        }
                        if s.canTerms {
                            Button("Add a term") { ask(SafetyAction(StudentRecordsScreens.termForm(s, nil))) }
                        }
                    } header: {
                        Text("Terms")
                    }
                    Section {
                        if s.changes.isEmpty { Text("No changes.").foregroundStyle(.secondary) }
                        ForEach(s.changes) { c in
                            StudentRecordsRow(title: c.student, detail: c.what, more: c.more)
                        }
                    } header: {
                        Text("Schedule changes")
                    } footer: {
                        Text("Class-size limits in law, certification for a course and state course codes are not built in: ask Student Services.")
                    }
                }
            }
        }
        .privacySensitive()
    }

    private func sectionRow(_ x: StudentRecordsScreens.ClassSection) -> some View {
        StudentRecordsRow(title: "\(x.course) · section \(x.section)", detail: x.seatsWords, more: x.more, tone: x.teacher == nil || x.full ? "warn" : "")
    }
}

// One student, all at once (0408): pick the courses, see the classes that fit together, then place them.
private struct StudentRecordsWalkInView: View {
    let year: String
    @State private var student = ""
    @State private var picked: Set<String> = []
    @State private var fit: StudentRecordsScreens.Suggested?
    @State private var problem: String?
    @State private var working = false
    @State private var shownYear: String?

    var body: some View {
        SafetyPage("Schedule one student", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.ScheduleScreen? in
            let s = StudentRecordsScreens.ScheduleScreen(json: try await srCall(.schedule_overview, ["p_year": year.isEmpty ? .null : .string(year)]))
            shownYear = s.yearID
            return s.allowed ? s : nil
        }) { s, ask in
            StudentRecordsIntro(text: "Pick the courses. K12 Stack finds classes with a seat that fit together, and nothing is saved until you place the student.")
            Section {
                Picker("Student", selection: $student) {
                    Text("Choose").tag("")
                    ForEach(s.students) { o in Text(o.label).tag(o.value) }
                }
            }
            if !student.isEmpty {
                Section("Courses") {
                    ForEach(s.courses) { c in Toggle(c.label, isOn: ticked(c.value)) }
                }
                Section {
                    Button {
                        Task { await find(s) }
                    } label: {
                        if working { ProgressView() } else { Text("Find classes that fit").fontWeight(.semibold) }
                    }
                    .disabled(working || picked.isEmpty)
                    if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let fit {
                    Section("Classes that fit") {
                        if fit.classes.isEmpty { Text("None of these fit.").foregroundStyle(.secondary) }
                        ForEach(fit.classes) { c in StudentRecordsRow(title: c.course, detail: c.line) }
                        if !fit.classes.isEmpty {
                            Button("Place the student") { ask(SafetyAction(StudentRecordsScreens.placeForm(fit))) }
                        }
                    }
                    if !fit.leftOut.isEmpty {
                        Section("Left out") {
                            ForEach(fit.leftOut) { c in StudentRecordsRow(title: c.course, detail: c.why, tone: "warn") }
                        }
                    }
                }
            }
        }
        .privacySensitive()
        .task(id: student) { await asked() }
    }

    private func ticked(_ course: String) -> Binding<Bool> {
        Binding(get: { picked.contains(course) }, set: { on in
            if on { picked.insert(course) } else { picked.remove(course) }
            fit = nil
        })
    }

    /// The courses the student asked for are ticked already.
    private func asked() async {
        fit = nil
        problem = nil
        picked = []
        guard !student.isEmpty, let reply = try? await srCall(.student_schedule, ["p_student": .string(student)]), !Task.isCancelled else { return }
        picked = StudentRecordsScreens.requestedCourses(reply, year: shownYear)
    }

    private func find(_ s: StudentRecordsScreens.ScheduleScreen) async {
        let who = student
        working = true
        problem = nil
        fit = nil
        defer { working = false }
        do {
            let reply = try await srCall(.suggest_schedule, StudentRecordsScreens.suggestArgs(s, student: who, courses: picked))
            guard who == student else { return }
            if let refused = StudentRecordsScreens.refusal(reply) { problem = refused } else { fit = StudentRecordsScreens.Suggested(json: reply) }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Next year

struct StudentRecordsNextYearView: View {
    @State private var show = "changed"
    @State private var typed = ""
    @State private var find = ""

    var body: some View {
        StudentRecordsNoticeGate(title: "Next year") {
            SafetyPage("Next year", key: show + "|" + find, closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.NextYearScreen? in
                let y = StudentRecordsScreens.NextYearScreen(json: try await srCall(.next_year_overview, StudentRecordsScreens.nextYearArgs(show: show, find: find)))
                return y.allowed ? y : nil
            }) { y, ask in
                StudentRecordsIntro(text: "Moves every student up a grade, or to the next campus, at once. Rehearse it as often as you like: a rehearsal saves nothing.")
                StudentRecordsFirst(text: y.nextWords)
                if y.yearID != nil {
                    if y.canPlan { steps(y, ask) }
                    if !y.problems.isEmpty {
                        Section("To settle") {
                            ForEach(y.problems, id: \.self) { p in Label(p, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                        }
                    }
                    if y.status != nil { plan(y, ask) }
                }
            }
        }
        .privacySensitive()
    }

    @ViewBuilder private func steps(_ y: StudentRecordsScreens.NextYearScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section("What you can do") {
            if y.status == nil {
                Button("Make the plan") { ask(SafetyAction(StudentRecordsScreens.planYearForm(y))) }
            } else if y.open {
                Button("Refresh the plan") { ask(SafetyAction(StudentRecordsScreens.planYearForm(y))) }
            }
            if y.mayRehearse { Button("Rehearse") { ask(SafetyAction(StudentRecordsScreens.rehearseForm(y))) } }
            if y.mayApprove { Button("Approve") { ask(SafetyAction(StudentRecordsScreens.approveYearForm(y))) } }
            if y.mayStart { Button("Start the year") { ask(SafetyAction(StudentRecordsScreens.startYearForm(y))) } }
            if y.mayUndo { Button("Undo the start") { ask(SafetyAction(StudentRecordsScreens.undoYearForm(y))) } }
        }
    }

    @ViewBuilder private func plan(_ y: StudentRecordsScreens.NextYearScreen, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section("The numbers") {
            LabeledContent("Moving up", value: "\(y.movingUp)")
            LabeledContent("Same grade again", value: "\(y.sameGrade)")
            LabeledContent("Finishing", value: "\(y.finishing)")
            LabeledContent("Leaving", value: "\(y.leaving)")
        }
        if !y.firstThings.isEmpty {
            Section("Worth finishing first") {
                ForEach(y.firstThings, id: \.self) { t in Text(t) }
            }
        }
        if y.open && !y.paths.isEmpty {
            Section("Where each grade goes") {
                ForEach(y.paths) { p in
                    if y.canPlan {
                        Button {
                            ask(SafetyAction(StudentRecordsScreens.pathForm(y, p)))
                        } label: {
                            StudentRecordsRow(title: "Grade \(p.grade) next year", detail: p.goes, more: p.line, tone: p.toID == nil ? "bad" : "")
                        }
                        .foregroundStyle(Color.primary)
                    } else {
                        StudentRecordsRow(title: "Grade \(p.grade) next year", detail: p.goes, more: p.line, tone: p.toID == nil ? "bad" : "")
                    }
                }
            }
        }
        Section {
            Picker("Show", selection: $show) {
                ForEach(StudentRecordsScreens.yearLists) { o in Text(o.label).tag(o.value) }
            }
            TextField("Name or student number", text: $typed)
                .submitLabel(.search)
                .onSubmit { find = typed }
            if y.students.isEmpty { Text(find.isEmpty ? "Nobody in this list." : "Nobody by that name in the plan.").foregroundStyle(.secondary) }
            ForEach(y.students) { m in
                if y.open && y.canChange {
                    Button {
                        ask(SafetyAction(StudentRecordsScreens.moveForm(y, m)))
                    } label: {
                        StudentRecordsRow(title: m.name, detail: m.next, more: m.now, tone: m.needsCampus ? "bad" : "")
                    }
                    .foregroundStyle(Color.primary)
                } else {
                    StudentRecordsRow(title: m.name, detail: m.next, more: m.now, tone: m.needsCampus ? "bad" : "")
                }
            }
        } header: {
            Text("Students")
        } footer: {
            Text("The first 300 are shown. The rules for keeping a student in a grade, and for who may decide it, come from state law and board policy: ask Student Services.")
        }
    }
}

// MARK: - Compare

struct StudentRecordsCompareView: View {
    @Environment(AppModel.self) private var model
    @State private var picking = false
    @State private var fileName = ""
    @State private var file: [[String: String]] = []
    @State private var heads: [String] = []
    @State private var map: [String: String] = [:]
    @State private var working = false
    @State private var sent = ""
    @State private var problem: String?
    @State private var result: StudentRecordsScreens.Comparison?
    @State private var done = 0

    var body: some View {
        StudentRecordsNoticeGate(title: "Compare") {
            SafetyPage("Compare", key: "\(done)", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.CompareScreen? in
                let c = StudentRecordsScreens.CompareScreen(json: try await srCall(.comparison_history))
                return c.allowed ? c : nil
            }) { c, _ in
                StudentRecordsIntro(text: "While two systems run side by side, bring each week's student list from the old one. You see what differs, student by student. Nothing is changed, and the file isn't kept.")
                fileSection
                if let result { answers(result) }
                Section {
                    if c.checks.isEmpty { Text("No checks yet.").foregroundStyle(.secondary) }
                    ForEach(c.checks) { x in
                        StudentRecordsRow(title: StudentRecordsScreens.moment(x.at), detail: x.line, more: x.more, tone: x.same == x.rows ? "ok" : "warn")
                    }
                } header: {
                    Text("Earlier checks")
                } footer: {
                    Text("Names, birth date, grade, campus, status and credits are compared. Accents, spaces and capitals don't count as a difference.")
                }
            }
        }
        .privacySensitive()
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { picked in read(picked) }
    }

    @ViewBuilder private var fileSection: some View {
        Section {
            if model.me?.visitor == true {
                NoFilesOfYourOwn()
            } else {
                Button {
                    picking = true
                } label: {
                    Label(fileName.isEmpty ? "Choose a CSV file" : fileName, systemImage: "doc.badge.plus")
                }
            }
            if !file.isEmpty {
                Text("\(file.count) rows read. Check which column is which.").font(.footnote)
                ForEach(StudentRecordsScreens.Comparison.columns) { column in
                    Picker(column.label, selection: heading(column.key)) {
                        Text("Not in this file").tag("")
                        ForEach(heads, id: \.self) { h in Text(h).tag(h) }
                    }
                }
                Button {
                    Task { await compare() }
                } label: {
                    if working { ProgressView() } else { Text("Compare").fontWeight(.semibold) }
                }
                .disabled(working || (map["student_number"] ?? "").isEmpty)
            }
            if !sent.isEmpty { Text(sent).font(.footnote) }
            if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        } header: {
            Text("This week's file")
        } footer: {
            Text("Save an Excel sheet as CSV first. The phone reads CSV files.")
        }
    }

    @ViewBuilder private func answers(_ r: StudentRecordsScreens.Comparison) -> some View {
        Section("What differs") {
            Text(r.words).fontWeight(.semibold)
            ForEach(r.lines) { l in StudentRecordsRow(title: l.title, detail: l.what, more: l.detail) }
        }
    }

    private func heading(_ key: String) -> Binding<String> {
        Binding(get: { map[key] ?? "" }, set: { map[key] = $0 })
    }

    private func read(_ picked: Result<URL, Error>) {
        result = nil
        sent = ""
        switch picked {
        case let .failure(error):
            problem = error.localizedDescription
        case let .success(url):
            let opened = url.startAccessingSecurityScopedResource()
            defer { if opened { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), let rows = try? CSV.rows(String(decoding: data, as: UTF8.self)), !rows.isEmpty else {
                problem = "That file could not be read. The first line names the columns, and each line after it is one student."
                return
            }
            file = rows
            heads = Set(rows.flatMap(\.keys)).sorted()
            map = StudentRecordsScreens.Comparison.match(heads)
            fileName = url.lastPathComponent
            problem = nil
        }
    }

    private func compare() async {
        let all = StudentRecordsScreens.Comparison.rows(file, map)
        guard !all.isEmpty else {
            problem = "There are no student numbers in that column."
            return
        }
        working = true
        problem = nil
        result = nil
        defer { working = false }
        var sum = StudentRecordsScreens.Comparison()
        do {
            var at = 0
            while at < all.count {
                let end = min(at + StudentRecordsScreens.Comparison.piece, all.count)
                let reply = try await srCall(.compare_students, StudentRecordsScreens.Comparison.compareArgs(Array(all[at..<end])))
                if let refused = StudentRecordsScreens.refusal(reply) {
                    problem = refused
                    return
                }
                sum.take(reply)
                at = end
                sent = "\(end) of \(all.count) compared."
            }
            let last = try await srCall(.finish_comparison, sum.finishArgs(numbers: all.compactMap { $0["student_number"] }, filename: fileName))
            if let refused = StudentRecordsScreens.refusal(last) {
                problem = refused
                return
            }
            sum.finish(last)
            sent = ""
            result = sum
            done += 1
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Report cards

struct StudentRecordsReportCardsView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Report cards") {
            SafetyPage("Report cards", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.GradesScreen? in
                let g = StudentRecordsScreens.GradesScreen(json: try await srCall(.grades_overview))
                return g.allowed ? g : nil
            }) { g, ask in
                StudentRecordsIntro(text: g.gradebook
                    ? "Teachers post each grading period from their gradebook. Closing a period shows report cards to families in the family portal. Final grades, credit and the transcript follow from what was posted."
                    : "Teachers type each class's grades here, or the office loads them on Import. Closing a period sends report cards to families. Final grades, credit and the transcript follow from what was posted.")
                StudentRecordsFirst(text: g.nextWords)
                if !g.gradebook, let open = g.openName {
                    Section("Enter grades: \(open)") {
                        if g.toEnter.isEmpty { Text("No classes yet. Publish a schedule, or load Grading period grades on Import.").foregroundStyle(.secondary) }
                        ForEach(g.toEnter) { c in
                            VStack(alignment: .leading, spacing: 6) {
                                StudentRecordsRow(title: c.name, detail: c.enteredWords, more: c.teacher, tone: c.posted >= c.students.count ? "ok" : "warn")
                                if let form = StudentRecordsScreens.enterGradesForm(c, g) {
                                    Button("Enter grades") { ask(SafetyAction(form)) }.buttonStyle(.borderless)
                                }
                            }
                        }
                        if g.canManage, let form = StudentRecordsScreens.enterOneGradeForm(g) {
                            Button("Enter one grade") { ask(SafetyAction(form)) }
                        }
                    }
                }
                if g.gradebook, !g.myClasses.isEmpty {
                    Section {
                        ForEach(g.myClasses) { c in
                            if let form = StudentRecordsScreens.postForm(c, g) {
                                Button {
                                    ask(SafetyAction(form))
                                } label: {
                                    StudentRecordsRow(title: c.name, detail: c.posted > 0 ? "\(c.posted) posted · post again" : "Not posted · post grades",
                                                      more: "\(c.students) students", tone: c.posted > 0 ? "ok" : "warn")
                                }
                                .foregroundStyle(Color.primary)
                            } else {
                                StudentRecordsRow(title: c.name, detail: "No period is open", more: "\(c.students) students")
                            }
                        }
                    } header: {
                        Text("My classes" + (g.openName.map { ": \($0)" } ?? ""))
                    } footer: {
                        Text("Posting copies each student's average for the period's own work from your gradebook, with a comment if you write one. You can post again until the period closes.")
                    }
                }
                Section {
                    if g.periods.isEmpty { Text("None yet. \(g.canSetup ? "Add them below." : "Student Services sets them up.")").foregroundStyle(.secondary) }
                    ForEach(g.periods) { p in
                        VStack(alignment: .leading, spacing: 6) {
                            StudentRecordsRow(title: p.name, detail: "\(p.status) · \(p.posted) grades posted",
                                              more: "\(StudentRecordsScreens.day(p.startsOn)) to \(StudentRecordsScreens.day(p.endsOn))",
                                              tone: p.status == "Open" ? "warn" : p.status == "Closed" ? "ok" : "")
                            if g.canManage {
                                let form = StudentRecordsScreens.periodForm(p)
                                Button(form.submit) { ask(SafetyAction(form)) }.buttonStyle(.borderless).font(.footnote)
                            }
                        }
                    }
                    if g.canSetup {
                        Button("Add a grading period") { ask(SafetyAction(StudentRecordsScreens.addPeriodForm(g))) }
                    }
                    if g.canManage {
                        Button("Finalize the year") { ask(SafetyAction(StudentRecordsScreens.finalizeYearForm(g))) }
                    }
                } header: {
                    Text("Grading periods")
                }
                if g.canManage {
                    if let open = g.openName {
                        Section("Posting: \(open)") {
                            if g.classes.isEmpty { Text("No classes.").foregroundStyle(.secondary) }
                            ForEach(g.classes) { c in
                                StudentRecordsRow(title: c.name, detail: c.postedWords, more: [c.teacher, c.campus].compactMap { $0 }.joined(separator: " · "),
                                                  tone: c.posted >= c.students ? "ok" : c.posted > 0 ? "warn" : "bad")
                            }
                        }
                    }
                    Section {
                        if g.failing.isEmpty { Text("Nobody is below passing.").foregroundStyle(.secondary) }
                        ForEach(g.failing) { f in
                            VStack(alignment: .leading, spacing: 6) {
                                NavigationLink {
                                    StudentRecordsTranscriptView(student: f.studentID)
                                } label: {
                                    StudentRecordsRow(title: f.student, detail: "\(f.course): \(f.grade.map { StudentRecordsScreens.figure($0) } ?? "No grade")",
                                                      more: f.teacher ?? "", tone: "bad")
                                }
                                Button("Change the grade") { ask(SafetyAction(StudentRecordsScreens.changeGradeForm(f))) }.buttonStyle(.borderless).font(.footnote)
                            }
                        }
                    } header: {
                        Text("Below passing" + (g.lastPeriod.map { ": \($0)" } ?? ""))
                    } footer: {
                        Text(g.passingWords)
                    }
                    Section("Grade changes") {
                        if g.changes.isEmpty { Text("No grade has been changed after posting.").foregroundStyle(.secondary) }
                        ForEach(g.changes) { c in
                            StudentRecordsRow(title: c.student, detail: c.what, more: c.more)
                        }
                    }
                    Section {
                        if g.requirements.isEmpty { Text("No plan entered. The district enters its own requirements; the state programs are not built in.").foregroundStyle(.secondary) }
                        ForEach(Array(g.requirements.enumerated()), id: \.offset) { _, q in
                            StudentRecordsRow(title: "\(q.plan): \(q.subject)", detail: "\(StudentRecordsScreens.figure(q.credits)) credits", more: q.basis ?? "")
                        }
                        if g.canSetup {
                            Button("Add a requirement") { ask(SafetyAction(StudentRecordsScreens.graduationRequirementForm())) }
                        }
                        if !g.plans.isEmpty {
                            Button("Put a student on a plan") { ask(SafetyAction(StudentRecordsScreens.gradPlanForm(g))) }
                        }
                        Button("Enter transfer credit") { ask(SafetyAction(StudentRecordsScreens.transferCreditForm(g))) }
                    } header: {
                        Text("Graduation plans")
                    }
                    Section {
                        StudentRecordsTranscriptPicker(students: g.students)
                    } header: {
                        Text("Transcripts")
                    } footer: {
                        Text(StudentRecordsScreens.transcriptOnWebsite)
                    }
                }
                if let w = g.weights {
                    Section {
                        if w.weighted.isEmpty { Text("No course carries extra points.").foregroundStyle(.secondary) }
                        ForEach(w.weighted) { c in
                            StudentRecordsRow(title: c.name, detail: "\(StudentRecordsScreens.figure(c.extra)) extra points", more: c.label ?? "")
                        }
                        Button("Set extra points") { ask(SafetyAction(StudentRecordsScreens.courseWeightForm(w))) }
                    } header: {
                        Text("Course weights")
                    } footer: {
                        Text(w.words)
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsTranscriptPicker: View {
    let students: [StudentRecordsScreens.Option]
    @State private var student = ""

    var body: some View {
        Picker("Student", selection: $student) {
            Text("Choose").tag("")
            ForEach(students) { s in Text(s.label).tag(s.value) }
        }
        if !student.isEmpty {
            NavigationLink("Open the transcript") { StudentRecordsTranscriptView(student: student) }
        }
    }
}

private struct StudentRecordsTranscriptView: View {
    let student: String

    var body: some View {
        SafetyPage("Transcript", closed: "That transcript isn't yours to open.", load: { () async throws -> StudentRecordsScreens.Transcript? in
            let t = StudentRecordsScreens.Transcript(json: try await srCall(.student_transcript, ["p_student": .string(student)]))
            return t.allowed ? t : nil
        }) { t, _ in
            Section {
                Text(t.name).font(.headline)
                Text([t.number, t.campus, t.grade.map { "Grade \($0)" }].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(.secondary)
                Text(t.summary)
            }
            if t.years.isEmpty {
                Section { Text("No final grades yet.").foregroundStyle(.secondary) }
            }
            ForEach(Array(t.years.enumerated()), id: \.offset) { _, y in
                Section(y.year) {
                    ForEach(y.entries) { e in StudentRecordsRow(title: e.title, detail: e.line) }
                }
            }
            if let plan = t.plan {
                Section("Graduation plan: \(plan)") {
                    ForEach(Array(t.planSubjects.enumerated()), id: \.offset) { _, q in
                        LabeledContent(q.subject, value: "\(StudentRecordsScreens.figure(q.earned)) of \(StudentRecordsScreens.figure(q.required)) credits")
                    }
                }
            }
            Section {
                Text("District transcript. The state's Academic Achievement Record format is not built: ask Student Services. \(StudentRecordsScreens.transcriptOnWebsite)")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .privacySensitive()
    }
}

// MARK: - Discipline

struct StudentRecordsDisciplineView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Discipline") {
            SafetyPage("Discipline", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.DisciplineScreen? in
                let d = StudentRecordsScreens.DisciplineScreen(json: try await srCall(.discipline_overview))
                return d.allowed ? d : nil
            }) { d, ask in
                StudentRecordsIntro(text: "Any staff member files a referral. An administrator reads it, decides, and records how the parent was told. Narratives are encrypted, and each time one is opened it is logged against every student in it.")
                StudentRecordsFirst(text: d.nextWords)
                Section {
                    if d.behaviors.isEmpty {
                        Text("No behaviors entered yet. Student Services enters the district's list from the Student Code of Conduct.").foregroundStyle(Color.orange)
                    } else {
                        Button("File a referral") { ask(SafetyAction(StudentRecordsScreens.referralForm(d))) }
                    }
                }
                if d.canManage {
                    Section("The numbers") {
                        LabeledContent("Open incidents", value: "\(d.open)")
                        LabeledContent("Parent notice to record", value: "\(d.noticeDue)").foregroundStyle(d.noticeDue > 0 ? Color.red : Color.primary)
                        LabeledContent("On the removal watch list", value: "\(d.removals.count)")
                        LabeledContent("Restraints and time-outs", value: "\(d.restraints.count)")
                    }
                    Section {
                        NavigationLink("Limits and reminders") { StudentRecordsLimitsView() }
                    } footer: {
                        Text("Removals waiting for an answer, what is due, and the district's limits.")
                    }
                    Section {
                        if d.incidents.isEmpty { Text("No incidents.").foregroundStyle(.secondary) }
                        ForEach(d.incidents) { i in
                            NavigationLink {
                                StudentRecordsIncidentView(id: i.id)
                            } label: {
                                StudentRecordsRow(title: i.behavior ?? "Incident", detail: i.when, more: i.more,
                                                  tone: i.noticeDue > 0 ? "bad" : i.status == "Open" ? "warn" : "ok")
                            }
                        }
                    } header: {
                        Text("Incidents")
                    } footer: {
                        Text("Opening an incident decrypts it and is logged. Which behavior requires which action, hearings and appeals come from the Student Code of Conduct and Tex. Educ. Code ch. 37: not built in, pause and confirm.")
                    }
                    Section {
                        if d.removals.isEmpty { Text("Nobody is at the watch level.").foregroundStyle(.secondary) }
                        ForEach(d.removals) { r in
                            StudentRecordsRow(title: r.name, detail: "\(r.unexcused) days removed", more: r.grade.map { "Grade \($0)" } ?? "", tone: "warn")
                        }
                    } header: {
                        Text("Removal watch list")
                    } footer: {
                        Text("\(StudentRecordsScreens.figure(d.watchDays)) days or more this year (Settings › Discipline). The limits on removing a student with a disability are not built in: ask Student Services.")
                    }
                    if !d.byBehavior.isEmpty {
                        Section("By behavior, this year") {
                            ForEach(d.byBehavior) { b in LabeledContent(b.course, value: "\(b.requests)") }
                        }
                    }
                    Section {
                        if d.restraints.isEmpty { Text("No entries this year.").foregroundStyle(.secondary) }
                        ForEach(d.restraints) { r in
                            VStack(alignment: .leading, spacing: 6) {
                                NavigationLink {
                                    StudentRecordsRestraintView(id: r.id)
                                } label: {
                                    StudentRecordsRow(title: r.student, detail: r.detail, more: r.notices,
                                                      tone: r.parentNotifiedOn == nil ? "bad" : r.writtenNoticeOn == nil ? "warn" : "")
                                }
                                Button("Record notice") { ask(SafetyAction(StudentRecordsScreens.restraintNoticeForm(r, today: srToday()))) }
                                    .buttonStyle(.borderless).font(.footnote)
                            }
                        }
                        Button("Add an entry") { ask(SafetyAction(StudentRecordsScreens.restraintForm(d))) }
                    } header: {
                        Text("Restraint and time-out log")
                    } footer: {
                        Text("What must be documented, and by when the parent must be told, is set by state law and rule that are not in the legal baseline yet. The deadlines are not built in: ask Student Services.")
                    }
                } else {
                    Section {
                        if d.mine.isEmpty { Text("You haven't filed a referral in the last 90 days.").foregroundStyle(.secondary) }
                        ForEach(d.mine) { m in
                            StudentRecordsRow(title: "Filed \(StudentRecordsScreens.moment(m.filed))", detail: m.status, more: "Happened \(StudentRecordsScreens.moment(m.occurredAt))",
                                              tone: m.status == "Open" ? "warn" : "ok")
                        }
                    } header: {
                        Text("Your referrals")
                    } footer: {
                        Text("An administrator decides what happens next. You see the status, not the decision.")
                    }
                }
                Section {
                    if d.codes.isEmpty { Text("None entered.").foregroundStyle(.secondary) }
                    ForEach(d.codes) { c in
                        StudentRecordsRow(title: "\(c.code) \(c.label)", detail: c.kind + (c.kind == "action" ? (c.removal ? " · removes from class" : " · stays in class") : ""),
                                          more: c.stateWords)
                    }
                    if d.canCodes {
                        Button("Add a behavior or action") { ask(SafetyAction(StudentRecordsScreens.disciplineCodeForm())) }
                    }
                } header: {
                    Text("Behaviors and actions")
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsIncidentView: View {
    let id: String

    var body: some View {
        SafetyPage("Incident", closed: "Reading discipline records at that campus isn't part of your role.", load: { () async throws -> StudentRecordsScreens.IncidentDetail? in
            let i = StudentRecordsScreens.IncidentDetail(json: try await srCall(.incident_detail, ["p_id": .string(id)]))
            return i.allowed ? i : nil
        }) { i, ask in
            Section {
                Text(i.behavior ?? "Incident").font(.headline)
                Text("\(StudentRecordsScreens.moment(i.occurredAt)) · \(i.status)").foregroundStyle(.secondary)
                Text(i.line).font(.footnote).foregroundStyle(.secondary)
            }
            Section("What happened") {
                Text(i.narrative ?? "Nothing written.")
            }
            Section("Students") {
                ForEach(i.students) { s in
                    StudentRecordsRow(title: s.name, detail: s.roleWords + (s.grade.map { " · grade \($0)" } ?? ""),
                                      more: "\(StudentRecordsScreens.figure(s.removedDays)) days removed this year")
                }
            }
            Section {
                if i.actions.isEmpty { Text("No action decided yet.").foregroundStyle(.secondary) }
                ForEach(i.actions) { a in
                    VStack(alignment: .leading, spacing: 6) {
                        StudentRecordsRow(title: "\(a.student): \(a.action)", detail: "From \(StudentRecordsScreens.day(a.startsOn)) · \(StudentRecordsScreens.figure(a.days)) days",
                                          more: a.notes ?? "")
                        if let who = a.approvedBy { Text("Approved by \(who)").font(.footnote).foregroundStyle(.secondary) }
                        if let on = a.parentNotifiedOn {
                            Text("Parent told \(StudentRecordsScreens.day(on))\(a.parentNotifiedHow.map { ": \($0)" } ?? "")").font(.footnote).foregroundStyle(.secondary)
                        } else {
                            Button("Record the parent's notice") { ask(SafetyAction(StudentRecordsScreens.disciplineNoticeForm(a, today: srToday()))) }
                                .buttonStyle(.borderless).font(.footnote)
                        }
                    }
                }
            } header: {
                Text("Actions")
            }
            if !i.waiting.isEmpty || !i.due.isEmpty {
                Section("Waiting and due") {
                    ForEach(i.waiting) { r in StudentRecordsRow(title: "\(r.student): \(r.asked)", detail: r.line, more: r.why, tone: r.status == "Refused" ? "bad" : "warn") }
                    ForEach(i.due) { r in StudentRecordsReminderRow(reminder: r, ask: ask) }
                }
            }
            Section {
                if i.mine {
                    Text("You filed this one, so another administrator decides it.").foregroundStyle(.secondary)
                } else if i.canDecide {
                    Button("Decide an action") { ask(SafetyAction(StudentRecordsScreens.decideActionForm(i, today: srToday()))) }
                    Button("Close the incident") { ask(SafetyAction(StudentRecordsScreens.closeIncidentForm(i))) }
                } else {
                    Text("This incident is closed.").foregroundStyle(.secondary)
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsRestraintView: View {
    let id: String

    var body: some View {
        SafetyPage("Restraint log", closed: "That entry isn't yours to open.", load: { () async throws -> StudentRecordsScreens.RestraintDetail? in
            let r = StudentRecordsScreens.RestraintDetail(json: try await srCall(.restraint_detail, ["p_id": .string(id)]))
            return r.allowed ? r : nil
        }) { r, _ in
            Section {
                Text(r.student).font(.headline)
                Text(StudentRecordsScreens.moment(r.occurredAt)).foregroundStyle(.secondary)
                Text(r.line).font(.footnote).foregroundStyle(.secondary)
            }
            Section("What happened") {
                Text(r.description ?? "Nothing written.")
            }
        }
        .privacySensitive()
    }
}

// MARK: - Discipline limits (0367)

/// Removals waiting for an answer, what is due, and the district's own limits.
private struct StudentRecordsLimitsView: View {
    var body: some View {
        SafetyPage("Limits and reminders", closed: "Campus administrators and Student Services see this.", load: { () async throws -> StudentRecordsScreens.LimitsScreen? in
            let d = StudentRecordsScreens.LimitsScreen(json: try await srCall(.discipline_limits))
            return d.allowed ? d : nil
        }) { d, ask in
            StudentRecordsFirst(text: d.nextWords)
            if let words = d.unboundedWords {
                Section { Text(words).foregroundStyle(Color.orange) }
            }
            Section {
                if d.waiting.isEmpty { Text("Nothing is waiting.").foregroundStyle(.secondary) }
                ForEach(d.waiting) { r in
                    VStack(alignment: .leading, spacing: 6) {
                        NavigationLink {
                            StudentRecordsIncidentView(id: r.incident)
                        } label: {
                            StudentRecordsRow(title: "\(r.student): \(r.asked)", detail: r.line, more: r.why, tone: "warn")
                        }
                        if r.canDecide {
                            Button("Answer") { ask(SafetyAction(StudentRecordsScreens.answerRemovalForm(r))) }
                                .buttonStyle(.borderless).font(.footnote)
                        } else if r.mine {
                            Button("Withdraw") { ask(SafetyAction(StudentRecordsScreens.withdrawRemovalForm(r))) }
                                .buttonStyle(.borderless).font(.footnote)
                        }
                    }
                }
            } header: {
                Text("Removals waiting for an answer")
            } footer: {
                Text("The student stays in class until someone answers.")
            }
            Section {
                if d.due.isEmpty { Text("Nothing is due.").foregroundStyle(.secondary) }
                ForEach(d.due) { r in StudentRecordsReminderRow(reminder: r, ask: ask) }
            } header: {
                Text("Reminders")
            } footer: {
                Text("Reminders come only from the limits in force below.")
            }
            Section {
                if d.limits.isEmpty { Text("None entered. Nothing is built in.").foregroundStyle(.secondary) }
                ForEach(d.limits) { l in StudentRecordsLimitRow(limit: l, canChange: d.canConfirm, ask: ask) }
                if d.canRules {
                    ForEach(Array(StudentRecordsScreens.disciplineLimitForms(d, today: srToday()).enumerated()), id: \.offset) { _, form in
                        Button(form.title) { ask(SafetyAction(form)) }
                    }
                }
            } header: {
                Text("Limits on removing a student")
            } footer: {
                Text("Checked when an action is decided. Hearings, alternative placements, and the rules for a student with a disability are not built in.")
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsReminderRow: View {
    let reminder: StudentRecordsScreens.Reminder
    let ask: (SafetyAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            StudentRecordsRow(title: "\(reminder.label), \(reminder.student)", detail: reminder.line, more: reminder.basis ?? "", tone: reminder.late ? "bad" : "")
            if reminder.doneOn == nil {
                Button("Mark done") { ask(SafetyAction(StudentRecordsScreens.reminderForm(reminder, today: srToday()))) }
                    .buttonStyle(.borderless).font(.footnote)
            }
        }
    }
}

// MARK: - Special programs

/// The programs screen and, for a teacher, the accommodations to deliver in their own classes.
struct StudentRecordsProgramsBoth: Sendable {
    let screen: StudentRecordsScreens.ProgramsScreen
    let accommodations: [StudentRecordsScreens.Accommodation]
}

struct StudentRecordsSpecialProgramsView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Special programs") {
            SafetyPage("Special programs", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsProgramsBoth? in
                let p = StudentRecordsScreens.ProgramsScreen(json: try await srCall(.programs_overview))
                guard p.allowed else { return nil }
                // As on the website: a teacher's accommodations come after the screen, and none is shown if they can't be read.
                let acc = (try? await srCall(.my_accommodations)).map { StudentRecordsScreens.accommodations($0) } ?? []
                return StudentRecordsProgramsBoth(screen: p, accommodations: acc)
            }) { both, ask in
                let p = both.screen
                StudentRecordsIntro(text: "Special education, Section 504, emergent bilingual and gifted, in one case file. A case is open only to the people named on it and the administrators over the campus. Teachers see the accommodations to deliver, nothing else.")
                StudentRecordsFirst(text: p.nextWords)
                Section {
                    Button("Refer a student") { ask(SafetyAction(StudentRecordsScreens.referForm(p))) }
                }
                if !both.accommodations.isEmpty {
                    Section {
                        ForEach(both.accommodations) { a in
                            StudentRecordsRow(title: a.student, detail: a.className, more: a.items.joined(separator: "\n"))
                        }
                    } header: {
                        Text("Accommodations for my students")
                    } footer: {
                        Text("From each student's plan. Reading this list is logged.")
                    }
                }
                if p.seesCases {
                    Section("The numbers") {
                        LabeledContent("Open cases", value: "\(p.openCases)")
                        LabeledContent("Deadlines past due", value: "\(p.late)").foregroundStyle(p.late > 0 ? Color.red : Color.primary)
                        LabeledContent("Waiting for a case manager", value: "\(p.unstaffed)")
                    }
                    Section {
                        if p.cases.isEmpty { Text("No cases.").foregroundStyle(.secondary) }
                        ForEach(p.cases) { c in
                            NavigationLink {
                                StudentRecordsCaseView(id: c.id, staff: p.staff)
                            } label: {
                                StudentRecordsRow(title: c.student, detail: c.detail, more: c.more,
                                                  tone: c.late ? "bad" : c.caseManager == nil ? "warn" : "")
                            }
                        }
                    } header: {
                        Text("Cases")
                    } footer: {
                        Text("Opening a case decrypts it and is logged on the student's record.")
                    }
                    if !p.byProgram.isEmpty {
                        Section("By program") {
                            ForEach(Array(p.byProgram.enumerated()), id: \.offset) { _, x in
                                LabeledContent(x.program, value: "\(x.open) open, \(x.active) with a plan in force")
                            }
                        }
                    }
                    Section {
                        if p.rules.isEmpty { Text("No clocks entered. The district enters each timeline with the law behind it. None are built in.").foregroundStyle(.secondary) }
                        ForEach(p.rules) { r in
                            StudentRecordsRow(title: r.label, detail: "\(r.program) · \(r.days) \(r.dayKind) days", more: r.basis ?? "")
                        }
                        if p.canRules {
                            Button("Add a deadline clock") { ask(SafetyAction(StudentRecordsScreens.clockForm())) }
                        }
                    } header: {
                        Text("Deadline clocks")
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsCaseView: View {
    let id: String
    let staff: [StudentRecordsScreens.Option]

    var body: some View {
        SafetyPage("Case", closed: "This case is open only to the people named on it and the administrators over that campus.",
                   load: { () async throws -> StudentRecordsScreens.CaseDetail? in
            let c = StudentRecordsScreens.CaseDetail(json: try await srCall(.program_case_detail, ["p_case": .string(id)]))
            return c.allowed ? c : nil
        }) { c, ask in
            Section {
                Text("\(c.student) · \(c.program)").font(.headline)
                Text(c.line).font(.footnote).foregroundStyle(.secondary)
                ForEach(c.deadlines) { d in
                    Text(d.words + (d.basis.map { " (\($0))" } ?? "")).foregroundStyle(d.late ? Color.red : Color.primary)
                }
            }
            Section("Referral") {
                Text(c.referralReason ?? "Not written.")
                if let source = c.referralSource { Text(source).font(.footnote).foregroundStyle(.secondary) }
                Text("Team: \(c.team.isEmpty ? "nobody else" : c.team.joined(separator: ", "))").font(.footnote)
            }
            if c.canWrite || c.canStaff {
                Section("What you can do") {
                    if c.canWrite {
                        Button("Record a step") { ask(SafetyAction(StudentRecordsScreens.stepForm(c, today: srToday()))) }
                    }
                    if c.canStaff && !staff.isEmpty {
                        Button("Staff the case") { ask(SafetyAction(StudentRecordsScreens.teamForm(c, staff: staff))) }
                    }
                    if c.canPlan {
                        Button(c.planButton) { ask(SafetyAction(StudentRecordsScreens.planForm(c, today: srToday()))) }
                    }
                }
            }
            if let draft = c.draft {
                StudentRecordsPlanSections(plan: draft, editable: c.canWrite, canProgress: false, ask: ask)
                if c.canWrite {
                    Section {
                        Button("Add to the draft") { ask(SafetyAction(StudentRecordsScreens.itemForm(draft))) }
                        Button("Make the plan final") { ask(SafetyAction(StudentRecordsScreens.finalizePlanForm(draft))) }
                    } footer: {
                        Text(StudentRecordsScreens.signatureOnWebsite)
                    }
                }
            }
            if let plan = c.inForce {
                StudentRecordsPlanSections(plan: plan, editable: false, canProgress: c.canWrite, ask: ask)
            }
            if let plan = c.lastPlan {
                StudentRecordsPlanSections(plan: plan, editable: false, canProgress: false, ask: ask)
            }
            Section {
                if c.events.isEmpty { Text("Nothing recorded yet.").foregroundStyle(.secondary) }
                ForEach(c.events) { e in
                    StudentRecordsRow(title: e.kind.capitalized, detail: StudentRecordsScreens.day(e.on), more: [e.notes, e.by].compactMap { $0 }.joined(separator: " · "))
                }
            } header: {
                Text("Timeline")
            } footer: {
                Text("The district's record. State forms, required committee members, notices and timelines are not built in: ask Student Services.")
            }
        }
        .privacySensitive()
    }
}

/// A plan's parts: the draft with its items to remove, or the plan in force with its goals' progress.
private struct StudentRecordsPlanSections: View {
    let plan: StudentRecordsScreens.Plan
    let editable: Bool
    let canProgress: Bool
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            Text(plan.presentLevels.map { "Present levels. \($0)" } ?? "Present levels not written yet.")
            if let notes = plan.meetingNotes { Text("Meeting notes. \(notes)").font(.footnote) }
        } header: {
            Text(plan.heading)
        }
        Section("Goals") {
            if plan.goals.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
            ForEach(plan.goals) { g in
                VStack(alignment: .leading, spacing: 6) {
                    StudentRecordsRow(title: g.title, detail: g.details, more: g.progressWords, tone: StudentRecordsScreens.tone(g.progress ?? ""))
                    if canProgress {
                        Button("Record progress") { ask(SafetyAction(StudentRecordsScreens.progressForm(g))) }.buttonStyle(.borderless).font(.footnote)
                    }
                    if editable {
                        Button("Remove", role: .destructive) {
                            ask(SafetyAction(StudentRecordsScreens.removeItemForm(plan, g.asItem)))
                        }
                        .buttonStyle(.borderless).font(.footnote)
                    }
                }
            }
        }
        itemSection("Services", plan.services)
        itemSection("Accommodations", plan.accommodations, footer: "Teachers of the student's classes see these, and only these.")
        itemSection("Signatures", plan.signatures)
    }

    @ViewBuilder private func itemSection(_ title: String, _ items: [StudentRecordsScreens.PlanItem], footer: String = "") -> some View {
        Section {
            if items.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
            ForEach(items) { item in
                HStack {
                    Text(item.words)
                    if editable {
                        Spacer()
                        Button("Remove", role: .destructive) { ask(SafetyAction(StudentRecordsScreens.removeItemForm(plan, item))) }
                            .buttonStyle(.borderless).font(.footnote)
                    }
                }
            }
        } header: {
            Text(title)
        } footer: {
            if !footer.isEmpty { Text(footer) }
        }
    }
}

// MARK: - Data protection

struct StudentRecordsDataProtectionView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Data protection") {
            SafetyPage("Data protection", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.ProtectionScreen? in
                let d = StudentRecordsScreens.ProtectionScreen(json: try await srCall(.sis_protection_overview))
                return d.allowed ? d : nil
            }) { d, ask in
                StudentRecordsIntro(text: "Every student field has a class. Restricted fields are masked until someone with the role asks, with a reason. Exports state a purpose and a destination, and large or sensitive ones wait for a second person.")
                StudentRecordsFirst(text: d.nextWords)
                Section("The numbers") {
                    LabeledContent("Exports waiting", value: "\(d.waiting)")
                    LabeledContent("Shares turned on", value: "\(d.sharesOn) of \(d.shares.count)")
                    LabeledContent("Restricted fields", value: "\(d.restricted)")
                    LabeledContent("Sensitive acts logged", value: d.manager ? "\(d.log.count)" : "Visible to Student Services")
                }
                Section {
                    if d.exports.isEmpty { Text("No exports yet.").foregroundStyle(.secondary) }
                    ForEach(d.exports) { x in
                        StudentRecordsRow(title: x.what, detail: x.detail, more: x.more, tone: StudentRecordsScreens.tone(x.status))
                    }
                } header: {
                    Text("Exports")
                } footer: {
                    Text(StudentRecordsScreens.exportsOnWebsite)
                }
                Section {
                    if d.shares.isEmpty { Text("No shares defined.").foregroundStyle(.secondary) }
                    ForEach(d.shares) { s in
                        StudentRecordsRow(title: s.label, detail: "\(s.enabled ? "On" : "Off") · to the \(s.consumer) stack", more: s.fields.joined(separator: ", "),
                                          tone: s.enabled ? "ok" : "")
                    }
                } header: {
                    Text("What other stacks may read")
                } footer: {
                    Text("A stack never reads student tables. It gets a named share with the fewest fields it needs, and never program or disability detail. \(StudentRecordsScreens.sharesOnWebsite)")
                }
                Section("Field classes") {
                    ForEach(d.fields) { f in
                        StudentRecordsRow(title: f.label, detail: "\(f.classWords) · \(f.maskWords)", more: f.id,
                                          tone: f.cls == "high" ? "bad" : f.cls == "restricted" ? "warn" : "")
                    }
                }
                if d.manager {
                    Section {
                        if let review = d.reviewID {
                            Text("Due \(StudentRecordsScreens.day(d.reviewDue)). Anything not confirmed by then lapses.").font(.footnote)
                            ForEach(d.reviewItems) { i in
                                if i.confirmed {
                                    StudentRecordsRow(title: i.name, detail: i.label, more: "Confirmed", tone: "ok")
                                } else {
                                    Button {
                                        ask(SafetyAction(StudentRecordsScreens.confirmAccessForm(reviewID: review, i)))
                                    } label: {
                                        StudentRecordsRow(title: i.name, detail: i.label, more: "Confirm", tone: "warn")
                                    }
                                    .foregroundStyle(Color.primary)
                                }
                            }
                        } else {
                            Text("No review is open.").foregroundStyle(.secondary)
                            Button("Start an access review") { ask(SafetyAction(StudentRecordsScreens.openReviewForm())) }
                        }
                    } header: {
                        Text("Access review")
                    }
                    Section("Access log") {
                        if d.log.isEmpty { Text("Nothing logged yet.").foregroundStyle(.secondary) }
                        ForEach(d.log) { l in
                            StudentRecordsRow(title: l.title, detail: l.detail, more: l.more, tone: l.action == "break_glass" ? "bad" : "")
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Transfers (0374)

struct StudentRecordsTransfersView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Transfers") {
            SafetyPage("Transfers", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.TransfersScreen? in
                let t = StudentRecordsScreens.TransfersScreen(json: try await srCall(.transfers_overview))
                return t.allowed ? t : nil
            }) { t, ask in
                StudentRecordsIntro(text: "Families ask for another campus in the family portal. Someone who covers both campuses decides, with a reason the family reads. The student moves only after the family says yes.")
                StudentRecordsFirst(text: t.nextWords)
                Section {
                    if t.requests.isEmpty { Text("No transfer requests.").foregroundStyle(.secondary) }
                    ForEach(t.requests) { r in
                        VStack(alignment: .leading, spacing: 6) {
                            NavigationLink {
                                StudentRecordsTransferView(id: r.id)
                            } label: {
                                StudentRecordsRow(title: r.student, detail: r.statusWords, more: "\(r.move) · \(r.year) · \(r.room.words)", tone: r.tone)
                            }
                            if r.canAnswer {
                                Button("Record the family's answer") { ask(SafetyAction(StudentRecordsScreens.answerTransferForm(r))) }
                                    .buttonStyle(.borderless)
                                    .font(.footnote)
                                    .accessibilityLabel("Record the answer for \(r.student)")
                            }
                        }
                    }
                    if t.canManage {
                        Button("Enter a paper request") { ask(SafetyAction(StudentRecordsScreens.enterTransferForm(t))) }
                    }
                } header: {
                    Text("Requests")
                } footer: {
                    Text("Opening a request shows why the family asked, to the people who decide it, and each opening is logged.")
                }
                Section {
                    if t.seats.isEmpty { Text("No campus has entered seats.").foregroundStyle(.secondary) }
                    ForEach(t.seats) { s in
                        StudentRecordsRow(title: "\(s.campus), grade \(s.grade)", detail: s.room.words, more: s.year, tone: s.room.left > 0 ? "ok" : "warn")
                    }
                    if t.canManage {
                        Button("Set seats") { ask(SafetyAction(StudentRecordsScreens.seatsForm(t))) }
                    }
                } header: {
                    Text("Seats open to transfers")
                } footer: {
                    Text("Each campus enters its own. K12 Stack puts no family ahead of another. Transfers a law requires are not built: UNVERIFIED — LEGAL REVIEW REQUIRED.")
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsTransferView: View {
    let id: String

    var body: some View {
        SafetyPage("Transfer request", closed: "This request isn't open to you.", load: { () async throws -> StudentRecordsScreens.TransferDetail? in
            StudentRecordsScreens.TransferDetail(json: try await srCall(.transfer_detail, ["p_id": .string(id)]))
        }) { d, ask in
            if let t = d.transfer, d.allowed {
                Section {
                    Text(t.student).font(.headline)
                    Text("\(t.move) · \(t.year)").foregroundStyle(.secondary)
                    LabeledContent("Where it stands", value: t.statusWords)
                    LabeledContent("Seats", value: t.room.words)
                }
                if d.checkOrders {
                    Section { Label("A court order is on file for this student. Read it on Students before you decide.", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                Section {
                    Text(d.why)
                } header: {
                    Text("What the family wrote")
                } footer: {
                    Text("\(d.from). Opening this was logged.")
                }
                if let decision = d.decision {
                    Section {
                        Text(decision)
                        if let by = d.decidedBy { LabeledContent("Decided by", value: by) }
                        if let starts = t.startsOn { LabeledContent("First day", value: StudentRecordsScreens.day(starts)) }
                        if let how = d.answeredHow { LabeledContent("Answered", value: how) }
                    } header: {
                        Text("What the family was told")
                    }
                }
                if let note = d.officeNote {
                    Section("Office note") { Text(note) }
                }
                if t.canDecide {
                    Section { Button("Decide") { ask(SafetyAction(StudentRecordsScreens.decideTransferForm(t, today: srToday()))) } }
                }
            } else {
                Section { Text(d.refused ?? "This request isn't open to you.").foregroundStyle(.secondary) }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Athletics (0374)

struct StudentRecordsAthleticsView: View {
    var body: some View {
        StudentRecordsNoticeGate(title: "Athletics") {
            SafetyPage("Athletics", closed: StudentRecordsScreens.notYours, load: { () async throws -> StudentRecordsScreens.AthleticsScreen? in
                let a = StudentRecordsScreens.AthleticsScreen(json: try await srCall(.athletics_overview))
                return a.allowed ? a : nil
            }) { a, ask in
                StudentRecordsIntro(text: "Teams, who is on them, and what is on file for each student. \(StudentRecordsScreens.athleticsNote)")
                Section("Teams") {
                    if a.teams.isEmpty { Text(a.canManage ? "No teams yet." : "You are not on a team yet. A campus leader adds coaches.").foregroundStyle(.secondary) }
                    ForEach(a.teams) { t in
                        VStack(alignment: .leading, spacing: 6) {
                            NavigationLink {
                                StudentRecordsTeamView(id: t.id)
                            } label: {
                                StudentRecordsRow(title: t.name, detail: t.line, more: t.status == "Closed" ? "Closed" : t.readyWords)
                            }
                            if a.canManage {
                                Button("Change the team") { ask(SafetyAction(StudentRecordsScreens.changeTeamForm(t))) }.buttonStyle(.borderless).font(.footnote)
                            }
                        }
                    }
                    if a.canManage {
                        Button("Add a team") { ask(SafetyAction(StudentRecordsScreens.teamForm(a))) }
                    }
                }
                Section {
                    Text("Physical")
                    ForEach(a.forms) { f in
                        VStack(alignment: .leading, spacing: 6) {
                            StudentRecordsRow(title: f.label, detail: f.line)
                            if a.canManage {
                                Button("Change the form") { ask(SafetyAction(StudentRecordsScreens.changeAthleticForm(f))) }.buttonStyle(.borderless).font(.footnote)
                            }
                        }
                    }
                    if a.canManage {
                        Button("Add a form") { ask(SafetyAction(StudentRecordsScreens.athleticFormForm())) }
                    }
                } header: {
                    Text("What the district asks for")
                } footer: {
                    Text("\(a.physicalWords) \(StudentRecordsScreens.physicalNote)")
                }
            }
        }
        .privacySensitive()
    }
}

private struct StudentRecordsTeamView: View {
    let id: String

    var body: some View {
        SafetyPage("Team", closed: "This team isn't open to you.", load: { () async throws -> StudentRecordsScreens.TeamScreen? in
            let t = StudentRecordsScreens.TeamScreen(json: try await srCall(.athletic_team, ["p_team": .string(id)]))
            return t.allowed ? t : nil
        }) { t, ask in
            Section {
                Text(t.name).font(.headline)
                Text(t.line).foregroundStyle(.secondary)
                Text(t.nextWords)
                LabeledContent("Coaches", value: t.coaches.isEmpty ? "None yet" : t.coaches.map(\.label).joined(separator: ", "))
                if t.canManage {
                    Button("Change coaches") { ask(SafetyAction(StudentRecordsScreens.coachForm(t))) }
                    Button("Add a student") { ask(SafetyAction(StudentRecordsScreens.addPlayerForm(t))) }
                }
            } footer: {
                Text(StudentRecordsScreens.athleticsNote)
            }
            ForEach(t.players) { p in
                Section {
                    ForEach(p.items) { i in
                        HStack {
                            Text(i.words).foregroundStyle(srTone(i.tone))
                            Spacer()
                            if t.canManage {
                                Menu {
                                    Button("Record the date") { ask(SafetyAction(StudentRecordsScreens.recordItemForm(p, i, today: srToday()))) }
                                    Button("Not on file") { ask(SafetyAction(StudentRecordsScreens.clearItemForm(p, i))) }
                                } label: {
                                    Image(systemName: "square.and.pencil")
                                }
                                .accessibilityLabel("Record \(i.label) for \(p.name)")
                            }
                        }
                    }
                    Text(p.passingWords)
                    if t.canManage {
                        Button("Take off the team") { ask(SafetyAction(StudentRecordsScreens.removePlayerForm(t, p))) }
                    }
                } header: {
                    Text(p.grade.map { "\(p.name), grade \($0)" } ?? p.name)
                } footer: {
                    Text(p.ready ? "Checklist complete." : "Checklist not complete.")
                }
            }
        }
        .privacySensitive()
    }
}
