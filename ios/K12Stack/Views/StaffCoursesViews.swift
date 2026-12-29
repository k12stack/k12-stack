import K12StackCore
import SwiftUI

// Courses for staff on the phone (0409): My courses, where everyone takes theirs, and Staff courses, where Human
// Resources writes them. The website has the same two screens (app/pages/staff-courses.js). A person's score is Human
// Resources' to see, so nothing here goes to Siri, Spotlight, a widget or a notification.

struct CampusMyCoursesView: View {
    var body: some View {
        SafetyPage("My courses", closed: "Staff courses open for staff.", load: { () async throws -> StaffCourses.Mine? in
            StaffCourses.Mine(json: try await leCall(.my_staff_courses))
        }) { r, _ in
            if let reason = r.reason {
                LEClosed(text: reason)
            } else {
                LEIntro(text: r.intro)
                Section {
                    if r.courses.isEmpty { Text("There are no courses to take right now.").foregroundStyle(.secondary) }
                    ForEach(r.courses) { c in
                        NavigationLink { StaffCourseTakeView(id: c.id, title: c.title) } label: {
                            LERow(title: c.title, detail: c.stateWords, more: c.moreWords, tone: c.tone)
                        }
                    }
                }
            }
        }
    }
}

/// One course: what is done, then the page or question to do now.
struct StaffCourseTakeView: View {
    let id: String
    let title: String
    @State private var course: StaffCourses.Taking?
    @State private var picked: Int?
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                if let course {
                    content(course)
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { if course == nil { await run(.staff_course, StaffCourses.openArgs(id)) } }
    }

    @ViewBuilder private func content(_ c: StaffCourses.Taking) -> some View {
        Section {
            Text(c.headWords).font(.footnote).foregroundStyle(.secondary)
            if let words = c.resultWords {
                Label(words, systemImage: c.passed ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill").foregroundStyle(c.passed ? Color.green : Color.orange)
            }
            if !c.started { Text(c.startWords) }
            if c.now == nil {
                Button(c.startLabel) { Task { await run(.start_staff_course, StaffCourses.openArgs(id)) } }.disabled(working)
            }
        }
        ForEach(c.shown) { p in
            Section("\(c.number(p)). \(p.isQuestion ? "Question" : "Page")") {
                Text(p.title).font(.headline)
                if p.isQuestion {
                    if p.done { answered(p) } else { asking(c, p) }
                } else {
                    if p.body != nil { CLRichText(text: p.body) }
                    if let url = p.address { Link("Open the link", destination: url) }
                    if !p.done { Button("I've read this") { Task { await run(.do_course_step, StaffCourses.stepArgs(course: id, page: p.id, choice: nil)) } }.disabled(working) }
                }
            }
        }
    }

    @ViewBuilder private func answered(_ p: StaffCourses.Page) -> some View {
        Label("\(p.right ? "Right" : "Not right"). You answered: \(p.choice(p.chose))", systemImage: p.right ? "checkmark.circle.fill" : "xmark.circle.fill")
            .foregroundStyle(p.right ? Color.green : Color.red)
        if !p.right { Text("The right answer: \(p.choice(p.answer))") }
        if let why = p.why { Text(why).font(.footnote).foregroundStyle(.secondary) }
    }

    @ViewBuilder private func asking(_ c: StaffCourses.Taking, _ p: StaffCourses.Page) -> some View {
        ForEach(Array(p.choices.enumerated()), id: \.offset) { i, words in
            Button { picked = i + 1 } label: { Label(words, systemImage: picked == i + 1 ? "largecircle.fill.circle" : "circle") }
                .foregroundStyle(.primary)
                .accessibilityAddTraits(picked == i + 1 ? .isSelected : [])
        }
        Button("Answer") { Task { await run(.do_course_step, StaffCourses.stepArgs(course: id, page: p.id, choice: picked)) } }
            .disabled(working || picked == nil)
    }

    private func run(_ call: ServerCall, _ args: JSONValue) async {
        working = true
        defer { working = false }
        do {
            let next = StaffCourses.Taking(json: try await leCall(call, args))
            if let reason = next.reason {
                problem = reason
            } else {
                problem = nil
                picked = nil
                course = next
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Human Resources

struct HRStaffCoursesView: View {
    var body: some View {
        SafetyPage("Staff courses", closed: "Staff courses are kept by Human Resources.", load: { () async throws -> StaffCourses.Overview? in
            StaffCourses.Overview(json: try await leCall(.staff_courses_overview))
        }) { r, ask in
            if let reason = r.reason {
                LEClosed(text: reason)
            } else {
                LEIntro(text: "Short courses your own staff take here. Finishing one counts for the required training you tie it to.")
                if r.canEdit {
                    Section { Button("New course") { ask(SafetyAction(StaffCourses.detailsForm(StaffCourses.Editor(), requirements: r.requirements))) } }
                }
                Section {
                    if r.courses.isEmpty { Text("No courses yet.").foregroundStyle(.secondary) }
                    ForEach(r.courses) { c in
                        NavigationLink { HRStaffCourseView(course: c, requirements: r.requirements, canEdit: r.canEdit) } label: {
                            LERow(title: c.title, detail: c.detail, more: c.more, tone: c.tone)
                        }
                    }
                } footer: {
                    Text("Where the law names who must provide or approve a training, leave the course untied and record that provider's certificate instead.")
                }
            }
        }
    }
}

/// One course: its pages and questions for whoever may write it, and who has taken it.
struct HRStaffCourseView: View {
    let course: StaffCourses.Overview.Course
    let requirements: [SafetyScreens.Option]
    let canEdit: Bool

    private struct Both: Sendable {
        var editor: StaffCourses.Editor?
        var takers: [StaffCourses.Taker]
        var note: String?
        var notStarted: String?
    }

    @State private var typed = ""
    @State private var find = ""

    var body: some View {
        SafetyPage(course.title, key: find, closed: "This course isn't open to you.", load: { () async throws -> Both? in
            let args = StaffCourses.openArgs(course.id)
            let people = try await leCall(.staff_course_people, StaffCourses.peopleArgs(course.id, find: find))
            return Both(editor: canEdit ? StaffCourses.Editor(json: try await leCall(.staff_course_edit, args)) : nil,
                        takers: StaffCourses.takers(people), note: StaffCourses.takersNote(people),
                        notStarted: StaffCourses.notStartedWords(people))
        }) { both, ask in
            if let e = both.editor {
                if let reason = e.reason { LEClosed(text: reason) } else { writing(e, ask) }
            }
            Section("Who has taken it") {
                if let waiting = both.notStarted { Text(waiting) }
                TextField("Find a person", text: $typed)
                    .submitLabel(.search)
                    .onSubmit { find = typed.trimmingCharacters(in: .whitespacesAndNewlines) }
                if both.takers.isEmpty { Text(find.isEmpty ? "Nobody has started it yet." : "Nobody by that name has started it.").foregroundStyle(.secondary) }
                ForEach(both.takers) { t in LERow(title: t.name, detail: t.status, more: t.detail, tone: t.tone) }
                if let note = both.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .privacySensitive()
    }

    @ViewBuilder private func writing(_ e: StaffCourses.Editor, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            LabeledContent("Status", value: e.status)
            Button("Change the details") { ask(SafetyAction(StaffCourses.detailsForm(e, requirements: requirements))) }
            Button(e.status == "Open" ? "Close the course" : "Open to staff") { ask(SafetyAction(StaffCourses.statusForm(course.id, title: e.title, opening: e.status != "Open"))) }
        }
        Section("Pages and questions") {
            ForEach(Array(e.steps.indices), id: \.self) { i in
                VStack(alignment: .leading, spacing: 8) {
                    LERow(title: e.stepTitle(i), detail: e.stepDetail(i))
                    HStack(spacing: 20) {
                        Button("Change") { ask(SafetyAction(e.isQuestion(i) ? StaffCourses.questionForm(e, at: i) : StaffCourses.pageForm(e, at: i))) }
                        if i > 0 { Button("Move up") { ask(SafetyAction(StaffCourses.moveUpForm(e, at: i))) } }
                        Button("Remove", role: .destructive) { ask(SafetyAction(StaffCourses.removeForm(e, at: i))) }
                    }
                    .font(.footnote)
                    .buttonStyle(.borderless)
                }
            }
            Button("Add a page") { ask(SafetyAction(StaffCourses.pageForm(e, at: nil))) }
            Button("Add a question") { ask(SafetyAction(StaffCourses.questionForm(e, at: nil))) }
        }
    }
}
