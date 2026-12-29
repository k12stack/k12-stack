import K12StackCore
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

// The Teaching and Learning screens on the phone (0293), rebuilt for the phone from the website's Teaching and Learning
// menu. Each reads the server function the website reads, which returns only what the person sees there: a teacher
// their own classes and students, a campus leader their campus. Every change goes through the function the website
// calls for that screen, which checks again who may. Screens that open a student record show the district's record
// notice first, as the website does (0224). Sending a progress notice emails parents outside K12 Stack, so it stays on
// the website. Nothing here is given to Siri, Spotlight, a widget or a notification: it is about students.

// MARK: - Shared pieces

func leTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

/// A row's title over one or two quieter lines.
struct LERow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(tone.isEmpty ? Color.secondary : leTone(tone))
            }
            if !more.isEmpty {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct LEIntro: View {
    let text: String

    var body: some View {
        Section { Text(staffWords(text)).font(.footnote).foregroundStyle(.secondary) }
    }
}

/// Why a screen isn't open to this person, in the server's own words.
struct LEClosed: View {
    let text: String

    var body: some View {
        Section { Text(staffWords(text)).foregroundStyle(.secondary) }
    }
}

/// A step the district keeps on the website, said where the button would be.
struct LEOnWebsite: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "globe").font(.footnote).foregroundStyle(.secondary)
    }
}

@MainActor func leCall(_ call: ServerCall, _ args: JSONValue = .object([:])) async throws -> JSONValue {
    try await Backend.shared.call(call, args)
}

/// The classes the person teaches and, for a campus leader, the rest of the campus (my_classes).
@MainActor func leClasses() async throws -> LearningScreens.MyClasses {
    LearningScreens.MyClasses(json: try await leCall(.my_classes))
}

/// A picker of classes, shown when there is more than one.
struct LEClassPicker: View {
    let classes: [LearningScreens.ClassCard]
    @Binding var pick: String

    var body: some View {
        if classes.count > 1 {
            Section {
                Picker("Class", selection: $pick) {
                    ForEach(classes) { c in Text(c.name).tag(c.id) }
                }
            }
        }
    }
}

// MARK: - The record notice before a student record

/// The district's notice, before a screen that opens student records, as the website shows it (app/menu-rules.js
/// marks My classes, Gradebook, Grading alerts, Progress notices, Campus, Notice tracker, Eligibility, Class tools and
/// Rosters). The yes is logged; the screen then opens.
struct LENoticeGate<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    @State private var notice: TRRecordNotice?
    @State private var checked = false
    @State private var open = false
    @State private var problem: String?
    @State private var working = false

    var body: some View {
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

    private func load() async {
        guard !checked else { return }
        // As on the website: when the notice can't be read, the screen opens, and the server still holds each read.
        if let reply = try? await leCall(.record_notice, TRRecordNotice.args) {
            notice = TRRecordNotice(json: reply)
        }
        checked = true
    }

    private func acknowledge() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.acknowledge_record_notice, TRRecordNotice.args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
            } else {
                problem = nil
                open = true
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My classes

struct LearningMyClassesView: View {
    var body: some View {
        LENoticeGate(title: "My classes") {
            SafetyPage("My classes", closed: "You don't teach any classes this term.", load: { () async throws -> LearningScreens.MyClasses? in
                let classes = try await leCall(.my_classes)
                let alerts = try? await leCall(.my_grading_alerts)
                return LearningScreens.MyClasses(json: classes, alerts: alerts)
            }) { m, _ in
                if !m.allowed {
                    LEClosed(text: m.reason ?? m.emptyWords)
                } else {
                    LEIntro(text: "Post, collect and grade from here. \(LearningScreens.neverZero)")
                    if let alert = m.alertWords {
                        Section {
                            NavigationLink { LearningGradingAlertsView() } label: {
                                Label(alert, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.red)
                            }
                        }
                    }
                    Section("Classes I teach") {
                        if m.teaching.isEmpty { Text(m.emptyWords).foregroundStyle(.secondary) }
                        ForEach(m.teaching) { c in
                            NavigationLink { LearningGradebookView(start: c.id) } label: {
                                LERow(title: c.name, detail: c.countWords, more: c.placeWords, tone: c.toGrade > 0 ? "warn" : "")
                            }
                        }
                    }
                    if !m.campus.isEmpty {
                        Section {
                            ForEach(m.campus) { c in
                                NavigationLink { LearningGradebookView(start: c.id) } label: {
                                    LERow(title: c.name, detail: c.teacher ?? "", more: c.placeWords)
                                }
                            }
                        } header: {
                            Text("Every class at your campus")
                        } footer: {
                            Text("Opening a class you don't teach is read-only and logged (FERPA, 34 CFR 99.32).")
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Gradebook

struct LearningGradebookBoth: Sendable {
    var book: LearningScreens.Gradebook
    /// The periods to post for, when Student Records is off and this person teaches the class.
    var posting: [LearningScreens.PostingPeriod]? = nil
    var standards: [LearningScreens.Standard]
}

struct LearningGradebookView: View {
    @State private var pick: String
    @State private var classes: [LearningScreens.ClassCard] = []

    init(start: String? = nil) {
        _pick = State(initialValue: start ?? "")
    }

    var body: some View {
        LENoticeGate(title: "Gradebook") {
            SafetyPage("Gradebook", key: pick, closed: "No classes yet. Campus schedulers assign teachers to classes.",
                       load: { try await load() }, top: {
                LEClassPicker(classes: classes, pick: $pick)
            }) { both, ask in
                let g = both.book
                if !g.allowed {
                    LEClosed(text: g.reason ?? "This gradebook isn't open to you.")
                } else {
                    Section {
                        Text(g.headerWords)
                        if let overdue = g.overdueWords {
                            Label(overdue, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.red).font(.footnote)
                        }
                    }
                    Section("The numbers") {
                        LabeledContent("Students", value: "\(g.students.count)")
                        LabeledContent("Assignments", value: "\(g.assignments.count)")
                        NavigationLink { LEBelowPassingView(book: g) } label: {
                            LabeledContent("Below passing", value: "\(g.belowPassing.count)")
                        }
                        NavigationLink { LEMissingWorkView(book: g) } label: {
                            LabeledContent("Missing work", value: "\(g.missingCount)")
                        }
                    }
                    if !g.students.isEmpty {
                        Section { LEGradebookFile(classID: g.classID) } footer: { Text("Opens as a spreadsheet you can share or save. Scores in it are what counts after lateness. Each file is recorded.") }
                    }
                    if g.isTeacher {
                        Section {
                            Button("New assignment") { ask(SafetyAction(LearningScreens.newAssignmentForm(g, standards: both.standards))) }
                            NavigationLink("Categories and weights") { LEWeightsView(classID: g.classID) }
                            if g.categories.contains(where: { $0.id != nil }) {
                                Button("Leave out lowest scores") { ask(SafetyAction(LearningScreens.dropForm(g))) }
                            }
                            if let periods = both.posting {
                                if periods.isEmpty {
                                    Text("Load School year and grading periods on Import first.").font(.footnote).foregroundStyle(.secondary)
                                } else {
                                    Button("Post grades") { ask(SafetyAction(LearningScreens.postAloneForm(g.classID, periods))) }
                                }
                            }
                        }
                    }
                    Section("Assignments") {
                        if g.assignments.isEmpty { Text("No assignments yet.").foregroundStyle(.secondary) }
                        ForEach(g.assignments) { a in
                            NavigationLink { LEAssignmentView(classID: g.classID, assignmentID: a.id, title: a.title) } label: {
                                LERow(title: a.title, detail: a.overdue ? "Grading overdue" : a.dueWords, more: a.detailWords, tone: a.overdue ? "bad" : "")
                            }
                        }
                    }
                    Section {
                        ForEach(g.students) { s in
                            NavigationLink { LEStudentView(classID: g.classID, studentID: s.id, name: s.name) } label: {
                                LERow(title: s.name, detail: s.averageWords, more: s.missing > 0 ? "\(s.missing) missing" : "",
                                      tone: (s.average ?? 100) < g.passing ? "bad" : "")
                            }
                        }
                    } header: {
                        Text("Students")
                    } footer: {
                        Text([g.footer, g.ruleWords].filter { !$0.isEmpty }.joined(separator: " "))
                    }
                }
            }
        }
        .privacySensitive()
    }

    private func load() async throws -> LearningGradebookBoth? {
        if classes.isEmpty { classes = try await leClasses().all }
        guard let first = classes.first else { return nil }
        if !classes.contains(where: { $0.id == pick }) { pick = first.id }
        let book = LearningScreens.Gradebook(json: try await leCall(.class_gradebook, .object(["p_class": .string(pick)])))
        var standards: [LearningScreens.Standard] = []
        if book.isTeacher {
            standards = LearningScreens.Teks(json: (try? await leCall(.learning_app_teks)) ?? .null).standards
        }
        var posting: [LearningScreens.PostingPeriod]?
        if book.isTeacher, let reply = try? await leCall(.grade_posting, .object(["p_class": .string(pick)])) {
            posting = LearningScreens.postingPeriods(reply)
        }
        return LearningGradebookBoth(book: book, posting: posting, standards: standards)
    }
}

/// The gradebook as a spreadsheet file (0832), written by the server. The copy on the phone lasts only while it is open.
private struct LEGradebookFile: View {
    let classID: String
    @State private var file: URL?
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Button { Task { await get() } } label: {
            if working { ProgressView() } else { Label("Download the gradebook", systemImage: "square.and.arrow.down") }
        }
        .disabled(working)
        .quickLookPreview($file)
        .onChange(of: file) { old, new in
            if new == nil, let old { try? FileManager.default.removeItem(at: old.deletingLastPathComponent()) }
        }
        if let problem { Text(schoolWords(problem)).font(.footnote).foregroundStyle(Color.orange) }
    }

    private func get() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.gradebook_file, .object(["p_class": .string(classID)]))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            guard let written = GovernanceScreens.Action.written(reply) else { throw ServerError.unreadable }
            let place = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            let made = place.appendingPathComponent(written.name)
            try Data(written.words.utf8).write(to: made, options: [.atomic, .completeFileProtection])
            problem = nil
            file = made
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The class's grading categories and what percent of the average each is (0831).
private struct LEWeightsView: View {
    let classID: String

    var body: some View {
        SafetyPage("Categories and weights", closed: "Only the class's teachers change how it is graded.", load: { () async throws -> LearningScreens.Weights? in
            let w = LearningScreens.Weights(json: try await leCall(.class_categories, .object(["p_class": .string(classID)])))
            return w.allowed ? w : nil
        }) { w, ask in
            Section {
                ForEach(w.rows, id: \.id) { r in
                    LERow(title: r.name, detail: "\(LearningScreens.figure(r.weight))%", more: "Assignments: \(r.work)")
                }
                if !w.locked { Button("Change the categories") { ask(SafetyAction(LearningScreens.categoriesForm(w, classID: classID))) } }
            } footer: {
                if w.locked { Text("Your district sets these for every class.") } else { Text("Each student's average is made of these. Work you haven't graded never counts, and a category with no grades yet is left out until it has some.") }
            }
            if w.noCategory > 0 {
                Section { Text(schoolWords("Work with no category: \(w.noCategory). It counts in no average until you choose one for it.")).font(.footnote) }
            }
            Section {
                if !w.same { Button("Use the district's categories") { ask(SafetyAction(LearningScreens.districtCategoriesForm(w, classID: classID))) } }
            } footer: {
                Text(schoolWords("The district's categories: \(w.districtWords)."))
            }
        }
    }
}

/// The students below passing, as the website's dialog lists them.
private struct LEBelowPassingView: View {
    let book: LearningScreens.Gradebook

    var body: some View {
        List {
            GlassRows {
                Section {
                    if book.belowPassing.isEmpty { Text("No student is below passing.").foregroundStyle(.secondary) }
                    ForEach(book.belowPassing) { s in
                        LabeledContent(s.name, value: s.averageWords)
                    }
                } footer: {
                    Text("Below \(LearningScreens.figure(book.passing)). Only grades entered count.")
                }
            }
        }
        .glassList()
        .navigationTitle("Below passing")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }
}

/// Each piece of missing work, as the website's dialog lists it.
private struct LEMissingWorkView: View {
    let book: LearningScreens.Gradebook

    var body: some View {
        List {
            GlassRows {
                Section {
                    let rows = book.missingWork
                    if rows.isEmpty { Text("No missing work.").foregroundStyle(.secondary) }
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, r in
                        LERow(title: r.student, detail: r.assignment, more: r.due.isEmpty ? "" : "Due \(r.due)")
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Missing work")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }
}

/// The gradebook an assignment is in, and, for its teacher, what may be changed (0830).
private struct LEAssignmentPage: Sendable {
    var book: LearningScreens.Gradebook
    var editor: LearningScreens.WorkEditor?
    var standards: [LearningScreens.Standard] = []
}

/// One assignment: every student's work, graded from here by the class's teacher (grade_work).
private struct LEAssignmentView: View {
    let classID: String
    let assignmentID: String
    let title: String
    @State private var who: CLWho?
    @State private var groups: CLGroups?
    @State private var copies: CLCopies?
    @State private var turn = 0

    var body: some View {
        SafetyPage(title, key: "\(turn)", closed: "This assignment isn't in the gradebook any more.", load: { () async throws -> LEAssignmentPage? in
            try await load()
        }) { page, ask in
            let g: LearningScreens.Gradebook = page.book
            if let a = g.assignments.first(where: { $0.id == assignmentID }) {
                Section {
                    LERow(title: a.dueWords, detail: a.detailWords, more: a.teks.isEmpty ? "" : "TEKS: \(a.teks.joined(separator: ", "))")
                    if a.overdue { Text("Grading overdue").font(.footnote).foregroundStyle(Color.red) }
                    if a.released { Text("Grades released to students and families").font(.footnote).foregroundStyle(.secondary) }
                }
                if g.isTeacher {
                    Section {
                        Button("Who gets it") { who = CLWho(id: a.id, title: a.title, classID: classID) }
                        if !a.isQuiz { Button("Groups") { groups = CLGroups(id: a.id, title: a.title) } }
                        if !a.isQuiz, a.submissionType == "online" { Button("A copy for each student") { copies = CLCopies(id: a.id, title: a.title) } }
                        if a.isDraft { Button("Post to students") { ask(SafetyAction(LearningScreens.publishForm(a))) } }
                        if !a.released { Button("Release grades to students and families") { ask(SafetyAction(LearningScreens.releaseForm(a))) } }
                    }
                    if let e = page.editor { changes(e, page.standards, ask) }
                }
                Section {
                    ForEach(g.students) { s in
                        let cell = g.cell(s, a)
                        if g.isTeacher, a.isFor(s.id) {
                            Button { ask(SafetyAction(LearningScreens.gradeForm(g, a, s))) } label: {
                                LERow(title: s.name, detail: cell.words, tone: cell.tone)
                            }
                            .foregroundStyle(.primary)
                        } else {
                            LERow(title: s.name, detail: cell.words, tone: cell.tone)
                        }
                    }
                } header: {
                    Text("Students")
                } footer: {
                    Text(g.isTeacher ? "Tap a student to grade. \(a.groupWork ? "A score given here is for that student alone. Grade the whole group in Grade work. " : "")\(LearningScreens.neverZero)" : "Read-only and logged.")
                }
            }
        }
        .privacySensitive()
        .sheet(item: $who) { w in
            NavigationStack {
                CLWhoView(assignment: w.id, title: w.title, classID: w.classID) { _ in
                    who = nil
                    turn += 1
                }
            }
        }
        .sheet(item: $copies) { c in
            NavigationStack { CLCopiesView(assignment: c.id, title: c.title) }
        }
        .sheet(item: $groups) { g in
            NavigationStack {
                CLGroupsView(assignment: g.id, title: g.title) { _ in
                    groups = nil
                    turn += 1
                }
            }
        }
    }
}

/// The steps that change an assignment after it was saved.
extension LEAssignmentView {
    private func load() async throws -> LEAssignmentPage? {
        let g = LearningScreens.Gradebook(json: try await leCall(.class_gradebook, .object(["p_class": .string(classID)])))
        guard g.allowed, g.assignments.contains(where: { $0.id == assignmentID }) else { return nil }
        var page = LEAssignmentPage(book: g)
        if g.isTeacher, let reply = try? await leCall(.assignment_editor, .object(["p_id": .string(assignmentID)])) {
            let e = LearningScreens.WorkEditor(json: reply)
            if e.allowed, e.locked == nil { page.editor = e }
            if page.editor != nil, !e.isQuiz { page.standards = LearningScreens.Teks(json: (try? await leCall(.learning_app_teks)) ?? .null).standards }
        }
        return page
    }

    @ViewBuilder private func changes(_ e: LearningScreens.WorkEditor, _ standards: [LearningScreens.Standard], _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            if !e.isQuiz { Button("Change it") { ask(SafetyAction(LearningScreens.changeForm(e, standards: standards))) } }
            if e.stopped { Button("Give it again") { ask(SafetyAction(LearningScreens.giveAgainForm(e))) } }
            Button("Another due date for one student") { ask(SafetyAction(LearningScreens.studentDateForm(e))) }
            Button("Copy it") { ask(SafetyAction(LearningScreens.copyWorkForm(e))) }
            if let form = LearningScreens.takeBackForm(e) {
                Button(e.canDelete ? "Delete it" : "Stop giving it", role: .destructive) { ask(SafetyAction(form)) }
            }
        }
        if !e.ownDates.isEmpty {
            Section("Dates you have given") {
                ForEach(e.ownDates) { s in
                    HStack {
                        LERow(title: s.name, detail: "Due \(LearningScreens.day(s.dueOn))")
                        Spacer()
                        Button("Take it back") { ask(SafetyAction(LearningScreens.dateBackForm(e, s))) }.buttonStyle(.borderless)
                    }
                }
            }
        }
    }
}

/// One student in one class: their average, mastery and each piece of work.
private struct LEStudentView: View {
    let classID: String
    let studentID: String
    let name: String

    var body: some View {
        SafetyPage(name, closed: "This student isn't in the class any more.", load: { () async throws -> LearningScreens.Gradebook? in
            let g = LearningScreens.Gradebook(json: try await leCall(.class_gradebook, .object(["p_class": .string(classID)])))
            return g.allowed && g.students.contains(where: { $0.id == studentID }) ? g : nil
        }) { g, ask in
            if let s = g.students.first(where: { $0.id == studentID }) {
                Section {
                    LabeledContent("Average", value: s.averageWords)
                    LabeledContent("Missing work", value: "\(s.missing)")
                    if let local = s.localID { LabeledContent("Student ID", value: local) }
                }
                if !s.mastery.isEmpty {
                    Section("TEKS mastery") {
                        ForEach(s.mastery, id: \.code) { m in Text(m.words) }
                    }
                }
                Section {
                    ForEach(g.assignments) { a in
                        let cell = g.cell(s, a)
                        if g.isTeacher, a.isFor(s.id) {
                            Button { ask(SafetyAction(LearningScreens.gradeForm(g, a, s))) } label: {
                                LERow(title: a.title, detail: cell.words, more: a.dueWords, tone: cell.tone)
                            }
                            .foregroundStyle(.primary)
                        } else {
                            LERow(title: a.title, detail: cell.words, more: a.dueWords, tone: cell.tone)
                        }
                    }
                } header: {
                    Text("Work")
                } footer: {
                    Text(LearningScreens.neverZero)
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Grading alerts

struct LearningGradingAlertsView: View {
    var body: some View {
        LENoticeGate(title: "Grading alerts") {
            SafetyPage("Grading alerts", closed: "Grading alerts are for teachers.", load: { () async throws -> LearningScreens.Alerts? in
                LearningScreens.Alerts(json: try await leCall(.my_grading_alerts))
            }) { r, _ in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "Grading alerts are for teachers.")
                } else {
                    LEIntro(text: r.purpose)
                    Section {
                        if r.items.isEmpty { Text("Nothing waiting past the window. Thank you.").foregroundStyle(.secondary) }
                        ForEach(r.items) { i in
                            NavigationLink { LearningGradebookView(start: i.classID) } label: {
                                LERow(title: i.title, detail: "\(i.stateWords) · \(i.detailWords)", more: i.className, tone: i.high ? "bad" : "warn")
                            }
                        }
                    } footer: {
                        Text(r.basis)
                    }
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Progress notices (the teacher's)

struct LearningProgressNoticesView: View {
    var body: some View {
        LENoticeGate(title: "Progress notices") {
            SafetyPage("Progress notices", closed: "Progress notices are for teachers.", load: { () async throws -> LearningScreens.ProgressNotices? in
                LearningScreens.ProgressNotices(json: try await leCall(.my_progress_notices))
            }) { r, ask in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "Progress notices are for teachers.")
                } else {
                    LEIntro(text: r.purpose)
                    Section {
                        if r.needed.isEmpty { Text("No student needs a notice right now.").foregroundStyle(.secondary) }
                        ForEach(Array(r.neededByClass.enumerated()), id: \.offset) { _, n in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: n.className, detail: n.students, tone: "bad")
                                Button("Draft notices") { ask(SafetyAction(LearningScreens.draftNoticesForm(classID: n.classID, className: n.className))) }
                                    .buttonStyle(.borderless)
                            }
                        }
                    } header: {
                        Text("Need a notice")
                    } footer: {
                        Text("Drafts go nowhere until they're sent. Add a comment first if you like.")
                    }
                    Section {
                        if r.notices.isEmpty { Text("No notices in the last 120 days.").foregroundStyle(.secondary) }
                        ForEach(r.notices) { n in
                            LENoticeRow(notice: n, ask: ask, teacher: true)
                        }
                        if !r.drafts.isEmpty { LEOnWebsite(text: LearningScreens.sendOnWebsite) }
                    } header: {
                        Text("Notices")
                    } footer: {
                        Text(r.footer)
                    }
                }
            }
        }
        .privacySensitive()
    }
}

/// A notice and what may be done with it here: a comment on a draft (the teacher's), a paper notice returned, and for
/// the campus office an exemption.
private struct LENoticeRow: View {
    let notice: LearningScreens.Notice
    let ask: (SafetyAction) -> Void
    var teacher: Bool = false
    var office: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LERow(title: notice.student, detail: notice.statusWords, more: notice.detailWords, tone: notice.tone)
            if !notice.historyWords.isEmpty { Text(notice.historyWords).font(.footnote).foregroundStyle(.secondary) }
            if let c = notice.comment { Text("Your comment: \(c)").font(.footnote).foregroundStyle(.secondary) }
            if let p = notice.parentComment { Text("Parent: \"\(p)\"").font(.footnote) }
            HStack {
                if teacher && notice.status == "draft" {
                    Button("Comment") { ask(SafetyAction(LearningScreens.commentForm(notice))) }
                }
                if notice.status == "sent" {
                    Button("Paper returned") { ask(SafetyAction(LearningScreens.paperForm(notice))) }
                    if office { Button("Exempt") { ask(SafetyAction(LearningScreens.exemptForm(notice))) } }
                }
            }
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Library

struct LearningLibraryView: View {
    @State private var tab = "All"
    @State private var typed = ""
    @State private var search = ""

    var body: some View {
        SafetyPage("Curriculum library", key: tab + "|" + search, closed: "The library isn't open to you.", load: { () async throws -> LearningScreens.Library? in
            LearningScreens.Library(json: try await leCall(.curriculum_library, LearningScreens.libraryArgs(tab: tab, search: search)))
        }, top: {
            Section {
                Picker("Show", selection: $tab) {
                    ForEach(LearningScreens.libraryTabs, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
                TextField("Search titles, courses or TEKS codes", text: $typed)
                    .submitLabel(.search)
                    .onSubmit { search = typed }
            }
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "The library isn't open to you.")
            } else {
                LEIntro(text: "District Approved materials, what your campus shares, and your own. Fork anything to make it yours; lineage is kept.")
                if r.canWrite || r.canApprove || r.canManage {
                    Section {
                        if r.canWrite { Button("New material") { ask(SafetyAction(LearningScreens.itemForm(nil))) } }
                        if r.canApprove || r.canManage {
                            Button("Ask for materials") { ask(SafetyAction(LearningScreens.askForMaterialsForm())) }
                            Button("Offer an agreement") { ask(SafetyAction(LearningScreens.offerAgreementForm())) }
                        }
                    }
                }
                if !r.toSign.isEmpty {
                    Section {
                        ForEach(r.toSign) { a in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: a.description, detail: a.detailWords, more: a.extraDuties.map { "Extra duties: \($0)" } ?? "")
                                HStack {
                                    // Signed in the work list with Face ID, like every signature (0299).
                                    NavigationLink(value: Route.toDo(Signatures.ToDo.agreementID(a.id))) {
                                        Label("Sign with Face ID", systemImage: "faceid")
                                    }
                                    Button("Decline") { ask(SafetyAction(LearningScreens.declineForm(a))) }
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    } header: {
                        Text("Supplemental agreement to sign")
                    } footer: {
                        Text("TEC 21.4045: you can't be required to use planning time to create or select materials that first cover the TEKS unless you sign an agreement like this. You may always choose to share your own work.")
                    }
                }
                if !r.running.isEmpty {
                    Section("Supplemental agreements") {
                        ForEach(r.running) { a in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: a.description, detail: a.detailWords,
                                      more: "\(a.teacher) · \(a.status == "active" ? "signed" : "waiting for the teacher")")
                                Button("End it") { ask(SafetyAction(LearningScreens.endAgreementForm(a))) }.buttonStyle(.borderless)
                            }
                        }
                    }
                }
                if !r.toApprove.isEmpty {
                    Section("Waiting for your approval (\(r.toApprove.count))") {
                        ForEach(r.toApprove) { i in
                            VStack(alignment: .leading, spacing: 4) {
                                NavigationLink { LELibraryItemView(id: i.id, title: i.title, canWrite: r.canWrite, classes: r.myClasses) } label: {
                                    LERow(title: i.title, detail: "From \(i.owner) · for \(i.requestedTier == "district" ? "District Approved" : "Campus Shared")",
                                          more: i.teks.joined(separator: ", "))
                                }
                                HStack {
                                    Button("Approve") { ask(SafetyAction(LearningScreens.approveForm(i))) }
                                    Button("Return") { ask(SafetyAction(LearningScreens.returnForm(i))) }
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
                if !r.minePending.isEmpty {
                    Section("Your submissions") {
                        ForEach(r.minePending) { i in
                            NavigationLink { LELibraryItemView(id: i.id, title: i.title, canWrite: r.canWrite, classes: r.myClasses) } label: {
                                LERow(title: i.title, detail: i.tierWords, tone: i.tone)
                            }
                        }
                    }
                }
                if !r.requests.isEmpty {
                    Section("Requests for materials") {
                        ForEach(r.requests) { x in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: x.title, detail: x.detailWords, more: x.note ?? "")
                                if x.status == "open" && x.mine {
                                    Button("Done") { ask(SafetyAction(LearningScreens.finishRequestForm(x))) }.buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
                Section(tab) {
                    if r.items.isEmpty { Text("Nothing in the library matches.").foregroundStyle(.secondary) }
                    ForEach(r.items) { i in
                        NavigationLink { LELibraryItemView(id: i.id, title: i.title, canWrite: r.canWrite, classes: r.myClasses) } label: {
                            LERow(title: i.title, detail: i.tierWords + (i.sboeApproved ? " · SBOE approved" : ""),
                                  more: [i.detailWords, i.teksWords].filter { !$0.isEmpty }.joined(separator: "\n"), tone: i.tone)
                        }
                    }
                }
            }
        }
    }
}

/// One material: what it holds, its seal, lineage and history, and what this person may do with it.
private struct LELibraryItemView: View {
    let id: String
    let title: String
    let canWrite: Bool
    let classes: [LearningScreens.Option]

    var body: some View {
        SafetyPage(title, closed: "This material isn't open to you.", load: { () async throws -> LearningScreens.ItemDetail? in
            LearningScreens.ItemDetail(json: try await leCall(.curriculum_item, .object(["p_id": .string(id)])))
        }) { d, ask in
            if !d.allowed || d.item == nil {
                LEClosed(text: d.reason ?? "This material isn't open to you.")
            } else if let i = d.item {
                Section {
                    LERow(title: i.tierWords + (i.sboeApproved ? " · SBOE approved (IMRA)" : ""), detail: LearningScreens.sourceWord(i.source), tone: i.tone)
                    Text(i.detailWords + (i.campus.map { " · \($0)" } ?? "")).font(.footnote).foregroundStyle(.secondary)
                    Text(i.parentWords).font(.footnote).foregroundStyle(.secondary)
                }
                if i.summary != nil || i.body != nil {
                    Section {
                        if let summary = i.summary { Text(summary) }
                        if let body = i.body { Text(body).font(.callout) }
                    }
                }
                if !i.links.isEmpty {
                    Section("Links") {
                        ForEach(i.links, id: \.url) { l in
                            if let address = l.address {
                                Link(destination: address) { Label(l.label, systemImage: "arrow.up.right.square") }
                            } else {
                                LERow(title: l.label, detail: l.url)
                            }
                        }
                    }
                }
                Section {
                    Text("TEKS: \(i.teks.isEmpty ? "none tagged" : i.teks.joined(separator: ", "))").font(.footnote)
                    if let seal = d.sealWords { Text(seal).font(.footnote).foregroundStyle(d.sealedMatches ? Color.secondary : Color.orange) }
                    if let lineage = d.lineageWords { Text(lineage).font(.footnote).foregroundStyle(.secondary) }
                    if let forks = d.forkWords { Text(forks).font(.footnote).foregroundStyle(.secondary) }
                }
                Section {
                    if canWrite { Button("Fork") { ask(SafetyAction(LearningScreens.forkForm(i))) } }
                    if !classes.isEmpty && i.status == "active" { Button("Use in class") { ask(SafetyAction(LearningScreens.useForm(i, classes: classes))) } }
                    if i.mayEdit { Button("Edit") { ask(SafetyAction(LearningScreens.itemForm(i))) } }
                    if i.mayShareWithCampus { Button("Share with my campus") { ask(SafetyAction(LearningScreens.submitForm(i, tier: "campus"))) } }
                    if i.maySubmitToDistrict { Button("Submit for District Approved") { ask(SafetyAction(LearningScreens.submitForm(i, tier: "district"))) } }
                    if i.canApprove {
                        Button("Approve") { ask(SafetyAction(LearningScreens.approveForm(i))) }
                        Button("Return to the author") { ask(SafetyAction(LearningScreens.returnForm(i))) }
                    }
                    if i.canRetire {
                        Button("Take it off the list", role: .destructive) { ask(SafetyAction(LearningScreens.retireForm(i))) }
                    }
                    if i.mayEdit { LEOnWebsite(text: LearningScreens.attachOnWebsite) }
                }
                if !d.history.isEmpty {
                    Section("History") {
                        ForEach(Array(d.history.enumerated()), id: \.offset) { _, h in
                            Text(h.words).font(.footnote)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Campus (grading timeliness)

struct LearningCampusView: View {
    var body: some View {
        LENoticeGate(title: "Campus grading") {
            SafetyPage("Campus grading", closed: "Campus leaders see grading timeliness for their campuses.", load: { () async throws -> LearningScreens.Campus? in
                LearningScreens.Campus(json: try await leCall(.campus_grading_timeliness))
            }) { r, _ in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "Campus leaders see grading timeliness for their campuses.")
                } else {
                    LEIntro(text: r.purpose)
                    Section("The numbers") {
                        LabeledContent("Teachers", value: "\(r.teachers.count)")
                        LabeledContent("Teachers with overdue grading", value: "\(r.late.count)").foregroundStyle(r.late.isEmpty ? Color.primary : Color.orange)
                        LabeledContent("Assignments overdue", value: "\(r.overdueItems)")
                        LabeledContent("Students waiting", value: "\(r.studentsWaiting)")
                    }
                    Section {
                        if r.teachers.isEmpty {
                            Text("No teachers to show. You see the campuses you work at or lead. If you should see one, ask the Curriculum and Instruction office or your district admin to add you.").foregroundStyle(.secondary)
                        }
                        ForEach(r.teachers) { t in
                            if t.items.isEmpty {
                                LERow(title: t.teacher, detail: t.detailWords)
                            } else {
                                NavigationLink { LECampusTeacherView(teacher: t) } label: {
                                    LERow(title: t.teacher, detail: t.detailWords, tone: "bad")
                                }
                            }
                        }
                    } header: {
                        Text("By teacher")
                    } footer: {
                        Text("The window is a district setting (Settings, Teaching and Learning). Texas sets no statewide deadline for entering grades.")
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct LECampusTeacherView: View {
    let teacher: LearningScreens.TeacherTimeliness

    var body: some View {
        List {
            GlassRows {
                Section {
                    ForEach(teacher.items) { i in
                        NavigationLink { LearningGradebookView(start: i.classID) } label: {
                            LERow(title: i.title, detail: "Waiting \(LearningScreens.count(i.days, "day", "days"))", more: i.className, tone: "bad")
                        }
                    }
                } footer: {
                    Text("Opening a class you don't teach is read-only and logged.")
                }
            }
        }
        .glassList()
        .navigationTitle("\(teacher.teacher): overdue grading")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Notice tracker

struct LearningNoticeTrackerView: View {
    var body: some View {
        LENoticeGate(title: "Notice tracker") {
            SafetyPage("Notice tracker", closed: "The notice tracker is for campus leaders and the campus office.", load: { () async throws -> LearningScreens.Tracker? in
                LearningScreens.Tracker(json: try await leCall(.notice_tracker))
            }) { r, ask in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "The notice tracker is for campus leaders and the campus office.")
                } else {
                    LEIntro(text: "Three-week notices by teacher and the 12-week notices for every student (TEC 28.022). Every count opens the notices behind it.")
                    Section("The numbers") {
                        LabeledContent("Students needing a notice", value: "\(r.total(\.needed))")
                        LabeledContent("Waiting for signature", value: "\(r.total(\.sent))")
                        LabeledContent("Signature overdue", value: "\(r.total(\.overdue))").foregroundStyle(r.total(\.overdue) > 0 ? Color.orange : Color.primary)
                        LabeledContent("Signed", value: "\(r.total(\.signed))")
                    }
                    if !r.campuses.isEmpty {
                        Section {
                            ForEach(r.campuses) { c in
                                Button("Draft 12-week notices: \(c.label)") { ask(SafetyAction(LearningScreens.twelveWeekForm(c))) }
                            }
                        }
                    }
                    Section("By teacher") {
                        ForEach(r.teachers) { t in
                            if t.items.isEmpty {
                                LERow(title: t.teacher, detail: t.detailWords, tone: t.needed > 0 || t.overdue > 0 ? "bad" : "")
                            } else {
                                NavigationLink { LETrackerTeacherView(teacher: t) } label: {
                                    LERow(title: t.teacher, detail: t.detailWords, tone: t.needed > 0 || t.overdue > 0 ? "bad" : "")
                                }
                            }
                        }
                    }
                    Section {
                        if r.twelveWeek.isEmpty { Text("None in the last 120 days.").foregroundStyle(.secondary) }
                        ForEach(r.twelveWeek) { n in
                            LENoticeRow(notice: n, ask: ask, office: true)
                        }
                    } header: {
                        Text("12-week notices")
                    } footer: {
                        Text(LearningScreens.sendOnWebsite)
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct LETrackerTeacherView: View {
    let teacher: LearningScreens.TeacherNotices

    var body: some View {
        List {
            GlassRows {
                Section {
                    ForEach(teacher.items) { n in
                        LERow(title: n.student, detail: n.statusWords, more: [n.detailWords, n.historyWords].filter { !$0.isEmpty }.joined(separator: "\n"), tone: n.tone)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("\(teacher.teacher): notices")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }
}

// MARK: - Eligibility

struct LearningEligibilityView: View {
    @State private var period = ""
    @State private var periods: [LearningScreens.Period] = []

    var body: some View {
        LENoticeGate(title: "Eligibility") {
            SafetyPage("Eligibility", key: period, closed: "Campus leaders see the eligibility watch for their campuses.", load: { try await load() }, top: {
                if periods.count > 1 {
                    Section {
                        Picker("Grading period", selection: $period) {
                            ForEach(periods) { p in Text(p.name).tag(p.id) }
                        }
                    }
                }
            }) { r, ask in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "Campus leaders see the eligibility watch for their campuses.")
                } else {
                    LEIntro(text: r.basis)
                    Section { Text(r.periodWords).fontWeight(r.mayDecide ? .semibold : .regular) }
                    Section {
                        if r.students.isEmpty { Text("No student is below 70 in an academic class.").foregroundStyle(.secondary) }
                        ForEach(r.students) { s in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: s.name, detail: s.below.joined(separator: "\n"), more: s.detailWords, tone: "bad")
                                if let d = s.decisionWords { Text(d).font(.footnote).foregroundStyle(s.decision == "ineligible" ? Color.red : Color.green) }
                                if r.mayDecide, let p = r.period {
                                    Button(s.decision == nil ? "Decide" : "Change") { ask(SafetyAction(LearningScreens.eligibilityForm(s, period: p))) }
                                        .buttonStyle(.borderless)
                                }
                            }
                        }
                    } header: {
                        Text("Below 70")
                    } footer: {
                        Text(r.footer)
                    }
                }
            }
        }
        .privacySensitive()
    }

    private func load() async throws -> LearningScreens.Eligibility? {
        let args: JSONValue = .object(["p_session": period.isEmpty ? .null : .string(period)])
        let r = LearningScreens.Eligibility(json: try await leCall(.eligibility_watch, args))
        if periods.isEmpty { periods = r.periods }
        if period.isEmpty, let p = r.period { period = p.id }
        return r
    }
}

// MARK: - TEKS coverage

struct LearningCoverageView: View {
    var body: some View {
        SafetyPage("TEKS coverage", closed: "Curriculum and Instruction and campus leaders see TEKS coverage.", load: { () async throws -> LearningScreens.Coverage? in
            LearningScreens.Coverage(json: try await leCall(.materials_coverage))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Curriculum and Instruction and campus leaders see TEKS coverage.")
            } else {
                LEIntro(text: r.basis)
                Section {
                    Button("Record the certification") { ask(SafetyAction(LearningScreens.certificationForm(r))) }
                }
                Section(r.schoolYear.map { "The numbers, \($0)" } ?? "The numbers") {
                    LabeledContent("Courses with standards", value: "\(r.courses.count)")
                    LabeledContent("Fully covered", value: "\(r.fullyCovered)")
                    LabeledContent("TEKS not covered", value: "\(r.notCovered)").foregroundStyle(r.notCovered > 0 ? Color.orange : Color.primary)
                }
                Section("Courses") {
                    ForEach(r.courses) { c in
                        NavigationLink { LECoverageCourseView(course: c) } label: {
                            LERow(title: c.title, detail: c.coveredWords, more: c.detailWords, tone: c.full ? "ok" : "bad")
                        }
                    }
                }
                Section {
                    if r.certifications.isEmpty { Text("None recorded this year.").foregroundStyle(.secondary) }
                    ForEach(Array(r.certifications.enumerated()), id: \.offset) { _, x in
                        Text(x.words).font(.footnote)
                    }
                } header: {
                    Text("Certifications on record")
                } footer: {
                    Text(r.footer)
                }
            }
        }
    }
}

private struct LECoverageCourseView: View {
    let course: LearningScreens.CoverageCourse

    var body: some View {
        List {
            GlassRows {
                Section("District Approved materials") {
                    if course.materials.isEmpty { Text("None").foregroundStyle(.secondary) }
                    ForEach(course.materials, id: \.self) { Text($0) }
                }
                Section("TEKS not covered") {
                    if course.missing.isEmpty { Text("Every standard for this course is tagged in a District Approved material.").foregroundStyle(.secondary) }
                    ForEach(course.missing) { m in
                        LERow(title: m.code, detail: m.statement)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(course.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Material reviews

struct LearningMaterialReviewsView: View {
    var body: some View {
        SafetyPage("Material reviews", closed: "Curriculum and Instruction and campus leaders see review requests.", load: { () async throws -> LearningScreens.Reviews? in
            LearningScreens.Reviews(json: try await leCall(.material_reviews))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Curriculum and Instruction and campus leaders see review requests.")
            } else {
                LEIntro(text: r.basis)
                if r.canDecide {
                    Section { Button("Record a petition") { ask(SafetyAction(LearningScreens.petitionForm(r))) } }
                }
                Section("Requests") {
                    if r.requests.isEmpty { Text("No review requests.").foregroundStyle(.secondary) }
                    ForEach(r.requests) { x in
                        VStack(alignment: .leading, spacing: 4) {
                            LERow(title: "No. \(x.no) · \(x.fromWords)", detail: x.statusWords, more: x.detailWords, tone: x.tone)
                            if let reason = x.reason { Text(reason).font(.footnote) }
                            ForEach(x.notes, id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
                            if r.canDecide && x.status == "received" {
                                Button("Board decision") { ask(SafetyAction(LearningScreens.boardDecisionForm(x))) }.buttonStyle(.borderless)
                            }
                            if r.canDecide && x.status == "granted" {
                                Button("Record result") { ask(SafetyAction(LearningScreens.reviewResultForm(x))) }.buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Class tools

struct LearningToolsBoth: Sendable {
    var classID: String
    var tools: LearningScreens.ClassTools
}

struct LearningClassToolsView: View {
    @State private var pick = ""
    /// Goes up when a tool's window closes, to read what was picked in it.
    @State private var turn = 0
    @State private var classes: [LearningScreens.ClassCard] = []

    var body: some View {
        LENoticeGate(title: "Class tools") {
            SafetyPage("Class tools", key: "\(pick)/\(turn)", closed: "You don't teach a class yet.", load: { try await load() }, top: {
                LEClassPicker(classes: classes, pick: $pick)
            }) { both, ask in
                let t = both.tools
                if !t.allowed {
                    LEClosed(text: t.reason ?? "Class tools are for the class's teachers.")
                } else {
                    LEIntro(text: t.purpose)
                    if let off = t.off { Section { Label(staffWords(off), systemImage: "info.circle").foregroundStyle(.secondary) } }
                    Section {
                        if !t.available.isEmpty { Button(staffWords("Add a tool")) { ask(SafetyAction(LearningScreens.addToolForm(t, classID: both.classID))) } }
                        ForEach(t.pickers) { tool in
                            OutsideButton(label: "Pick something in \(tool.name)", call: .lti_begin_pick, args: .object(["p_class": .string(both.classID), "p_tool": .string(tool.id)])) { turn += 1 }
                        }
                        NavigationLink(staffWords("Approved tools, and ask for one")) {
                            GovernanceScreenView(stack: "learning", screen: "Outside tools", title: staffWords("Outside tools"))
                        }
                    }
                    if !t.picks.isEmpty {
                        Section(staffWords("Picked, and waiting for you")) {
                            ForEach(t.picks) { p in
                                VStack(alignment: .leading, spacing: 4) {
                                    LERow(title: p.title, detail: p.detailWords)
                                    HStack {
                                        Button(staffWords("Put it in the class")) { ask(SafetyAction(LearningScreens.placePickForm(p, units: t.units))) }
                                        Button(staffWords("Leave it out")) { ask(SafetyAction(LearningScreens.dropPickForm(p))) }
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                    if !t.pending.isEmpty {
                        Section {
                            ForEach(t.pending) { p in
                                LERow(title: p.student, detail: [p.link, p.scoreWords].filter { !$0.isEmpty }.joined(separator: " · "),
                                      more: [p.gradebookWords, p.comment ?? "", p.look.map { staffWords($0) } ?? ""].filter { !$0.isEmpty }.joined(separator: "\n"))
                                if p.look != nil { Button(staffWords("Accept this one")) { ask(SafetyAction(LearningScreens.scoreForm(p))) }.buttonStyle(.borderless) }
                            }
                            HStack {
                                Button("Accept all") { ask(SafetyAction(LearningScreens.scoresForm(t, accept: true))) }
                                Button("Dismiss all") { ask(SafetyAction(LearningScreens.scoresForm(t, accept: false))) }
                            }
                            .buttonStyle(.borderless)
                        } header: {
                            Text("Scores waiting for you (\(t.pending.count))")
                        } footer: {
                            Text("Scores never enter the gradebook until you accept them. One that goes above the points, isn't final or replaces a grade is taken on its own.")
                        }
                    }
                    Section("Tools in this class") {
                        if t.links.isEmpty { Text("No tools in this class yet.").foregroundStyle(.secondary) }
                        ForEach(t.links) { l in
                            VStack(alignment: .leading, spacing: 4) {
                                LERow(title: l.title, detail: l.detailWords, more: l.why.map { staffWords($0) } ?? "")
                                HStack {
                                    if l.why == nil { OutsideButton(label: "Open", call: .lti_begin_launch, args: .object(["p_link": .string(l.id)])) }
                                    Button("Remove") { ask(SafetyAction(LearningScreens.removeToolForm(l))) }
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }

    private func load() async throws -> LearningToolsBoth? {
        if classes.isEmpty { classes = try await leClasses().teaching }
        guard let first = classes.first else { return nil }
        if !classes.contains(where: { $0.id == pick }) { pick = first.id }
        let tools = LearningScreens.ClassTools(json: try await leCall(.class_tools, .object(["p_class": .string(pick)])))
        return LearningToolsBoth(classID: pick, tools: tools)
    }
}

// MARK: - Rosters (OneRoster 1.2 CSV)

struct LearningRostersView: View {
    @Environment(AppModel.self) private var model
    @State private var files: [String: [[String: String]]] = [:]
    @State private var picking = false
    @State private var report: LearningScreens.RosterReport?
    @State private var previewed = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        LENoticeGate(title: "Rosters") {
            List {
                GlassRows {
                    LEIntro(text: "Load classes and rosters from your student information system in OneRoster 1.2 CSV form. Unzip the bundle and choose its CSV files. Campuses and staff are matched, never created; load students first.")
                    Section {
                        if model.me?.visitor == true {
                            NoFilesOfYourOwn()
                        } else {
                            Button {
                                picking = true
                            } label: {
                                Label(files.isEmpty ? "Choose the CSV files" : "Choose again", systemImage: "doc.badge.plus")
                            }
                        }
                        Text("Reads \(LearningScreens.rosterFiles.joined(separator: ", ")). Other files are ignored.")
                            .font(.footnote).foregroundStyle(.secondary)
                        if !files.isEmpty {
                            Text(LearningScreens.rosterFilesWords(files)).font(.footnote)
                            HStack {
                                Button("Preview") { Task { await run(preview: true) } }
                                    .buttonStyle(.bordered)
                                    .disabled(working)
                                Button("Load") { Task { await run(preview: false) } }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(working || !previewed)
                            }
                        }
                    } header: {
                        Text("Files")
                    }
                    if working {
                        Section { ProgressView("Working") }
                    }
                    if let problem {
                        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                    }
                    if let report {
                        if !report.allowed {
                            LEClosed(text: report.reason ?? "Curriculum and Instruction staff who also build schedules load OneRoster files.")
                        } else {
                            Section(report.title) {
                                Text(report.loadedWords.isEmpty ? "Nothing to load." : report.loadedWords)
                                if report.problems.isEmpty { Text("No problems.").foregroundStyle(.secondary) }
                                ForEach(Array(report.problems.enumerated()), id: \.offset) { _, p in
                                    LERow(title: p.problem, detail: "\(p.file), row \(p.row)", tone: "bad")
                                }
                            }
                        }
                    }
                    Section {
                        Text("For a nightly feed from the SIS (OneRoster REST), the System Architect sets it up in Core, Integrations.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .glassList()
            .navigationTitle("Rosters")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText], allowsMultipleSelection: true) { picked in
                read(picked)
            }
        }
        .privacySensitive()
    }

    private func read(_ picked: Result<[URL], Error>) {
        report = nil
        previewed = false
        switch picked {
        case let .failure(error):
            problem = error.localizedDescription
        case let .success(urls):
            var found: [String: [[String: String]]] = [:]
            for url in urls where LearningScreens.isRosterFile(url.lastPathComponent) {
                let opened = url.startAccessingSecurityScopedResource()
                defer { if opened { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else { continue }
                let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
                if let rows = try? CSV.rows(text) { found[url.lastPathComponent] = rows }
            }
            if found.isEmpty {
                problem = "None of those are OneRoster files with rows. Choose orgs.csv, users.csv, classes.csv and the rest from the unzipped bundle."
            } else {
                files = found
                problem = nil
            }
        }
    }

    private func run(preview: Bool) async {
        working = true
        defer { working = false }
        do {
            let r = LearningScreens.RosterReport(json: try await leCall(.oneroster_import, LearningScreens.rosterArgs(files, preview: preview)))
            report = r
            previewed = preview && r.allowed
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Connections

struct LearningConnectionsView: View {
    var body: some View {
        SafetyPage("Connections", closed: "Sign in to see what your district has connected.", load: { () async throws -> LearningScreens.Connections? in
            LearningScreens.Connections(json: try await leCall(.my_connections))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Sign in to see what your district has connected.")
            } else {
                LEIntro(text: "What your district has connected. The System Architect turns each on, and district policy says what data it may receive.")
                Section {
                    ForEach(r.connections) { c in
                        LERow(title: c.name, detail: c.statusWords, more: c.what, tone: c.open ? "ok" : "")
                        if c.signedIn { Button("Disconnect") { ask(SafetyAction(LearningScreens.disconnectForm(c))) } }
                    }
                }
                if r.claudeOpen {
                    Section {
                        ForEach(Array(LearningScreens.claudeSteps.enumerated()), id: \.offset) { n, step in
                            Text("\(n + 1). \(step)")
                        }
                        if let server = LocalSettings.serverAddress?.url {
                            Text(LearningScreens.mcpAddress(server)).font(.footnote.monospaced()).textSelection(.enabled)
                        }
                    } header: {
                        Text("Use Claude with K12 Stack")
                    } footer: {
                        Text(LearningScreens.claudeNote)
                    }
                }
            }
        }
    }
}

// MARK: - TEKS

struct LearningTeksView: View {
    @State private var search = ""

    var body: some View {
        SafetyPage("TEKS", closed: "Sign in to see the TEKS.", load: { () async throws -> LearningScreens.Teks? in
            LearningScreens.Teks(json: try await leCall(.learning_app_teks))
        }, top: {
            Section {
                TextField("Search codes, courses or text", text: $search)
            }
        }) { r, _ in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Sign in to see the TEKS.")
            } else {
                LEIntro(text: r.purpose)
                Section {
                    let shown = r.standards.filter { $0.matches(search) }
                    if r.standards.isEmpty { Text(r.emptyWords).foregroundStyle(.secondary) }
                    ForEach(shown) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.code).fontWeight(.semibold)
                            if !s.detailWords.isEmpty { Text(s.detailWords).font(.footnote).foregroundStyle(.secondary) }
                            Text(s.statement).font(.callout)
                            if let source = s.source {
                                Link("Source", destination: source).font(.footnote)
                            }
                        }
                    }
                } footer: {
                    Text("Load the official text with its 19 TAC section and, when TEA publishes one, its CASE identifier. STAAR readiness and supporting designations come from TEA's assessed curriculum documents. \(LearningScreens.teaOnWebsite)")
                }
            }
        }
    }
}

// MARK: - Courses

struct LearningCoursesView: View {
    @State private var search = ""

    var body: some View {
        SafetyPage("Course catalog", closed: "Sign in to see the course catalog.", load: { () async throws -> LearningScreens.Courses? in
            LearningScreens.Courses(json: try await leCall(.learning_app_courses))
        }, top: {
            Section {
                TextField("Search courses", text: $search)
            }
        }) { r, _ in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Sign in to see the course catalog.")
            } else {
                LEIntro(text: r.purpose)
                Section {
                    if r.courses.isEmpty { Text("No courses yet.").foregroundStyle(.secondary) }
                    ForEach(r.courses.filter { $0.matches(search) }) { c in
                        LERow(title: "\(c.code) · \(c.title)", detail: c.detailWords)
                    }
                } footer: {
                    Text("Courses load under Import, from a spreadsheet.")
                }
            }
        }
    }
}
