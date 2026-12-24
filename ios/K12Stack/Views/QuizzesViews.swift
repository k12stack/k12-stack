import K12StackCore
import SwiftUI

// Quizzes and question banks on the phone (0402), the website's Quizzes screen (app/pages/quizzes.js). The key does the
// marking, on the server. A teacher writes a quiz, tries it, marks written answers, and gives extra time; a campus
// leader reads the results, and the reading is logged. Nothing here is given to Siri, Spotlight, a widget or a
// notification: it is about students.

// MARK: - The list

struct LearningQuizzesView: View {
    @State private var turn = 0
    @State private var writing: QZWriting?
    @State private var choosing = false
    @State private var teaching: [LearningScreens.ClassCard] = []

    var body: some View {
        LENoticeGate(title: "Quizzes") {
            SafetyPage("Quizzes", key: "\(turn)", closed: "Quizzes are for teachers.", load: { try await load() }) { r, _ in
                if !r.allowed {
                    LEClosed(text: r.reason ?? "Quizzes are for teachers.")
                } else {
                    LEIntro(text: "The answer key does the marking. Written answers wait for you, and nothing counts until every answer is marked.")
                    Section {
                        if !teaching.isEmpty {
                            Button("New quiz") {
                                if teaching.count == 1 { writing = QZWriting(quiz: Quizzes.Editor(classID: teaching[0].id, master: teaching[0].isMaster)) } else { choosing = true }
                            }
                        }
                        NavigationLink("Question banks") { QZBanksView() }
                    }
                    Section {
                        if r.quizzes.isEmpty { Text("No quizzes yet. Make one, or bring one in with a course on Course pages.").foregroundStyle(.secondary) }
                        ForEach(r.quizzes) { q in
                            NavigationLink { QZResultsView(id: q.id, title: q.title) } label: {
                                LERow(title: q.title, detail: q.stateWords, more: "\(q.district ? "District test · " : "")\(q.className) · \(q.detailWords)", tone: q.toMark > 0 ? "warn" : "")
                            }
                        }
                    } footer: {
                        Text(Quizzes.watchesNothing)
                    }
                }
            }
        }
        .privacySensitive()
        .confirmationDialog("Which class?", isPresented: $choosing, titleVisibility: .visible) {
            ForEach(teaching) { c in Button(c.name) { writing = QZWriting(quiz: Quizzes.Editor(classID: c.id, master: c.isMaster)) } }
        }
        .sheet(item: $writing) { w in
            NavigationStack {
                QZEditorView(quiz: w.quiz) { _ in
                    writing = nil
                    turn += 1
                }
            }
        }
    }

    private func load() async throws -> Quizzes.Mine? {
        let mine = Quizzes.Mine(json: try await leCall(.my_quizzes))
        teaching = ((try? await leClasses())?.teaching) ?? []
        return mine
    }
}

private struct QZWriting: Identifiable {
    let id = UUID()
    let quiz: Quizzes.Editor
}

// MARK: - Results and marking

struct QZResultsView: View {
    let id: String
    let title: String
    @State private var turn = 0
    @State private var writing: QZWriting?
    @State private var who: CLWho?
    @State private var problem: String?

    var body: some View {
        SafetyPage(title, key: "\(turn)", closed: "This quiz isn't open to you.", load: { () async throws -> Quizzes.Results? in
            Quizzes.Results(json: try await leCall(.quiz_results, .object(["p_assignment": .string(id)])))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "This quiz isn't open to you.")
            } else {
                results(r, ask)
            }
        }
        .privacySensitive()
        .sheet(item: $writing) { w in
            NavigationStack {
                QZEditorView(quiz: w.quiz) { _ in
                    writing = nil
                    turn += 1
                }
            }
        }
        .sheet(item: $who) { w in
            NavigationStack {
                CLWhoView(assignment: w.id, title: w.title, classID: w.classID) { _ in
                    who = nil
                    turn += 1
                }
            }
        }
    }

    @ViewBuilder private func results(_ r: Quizzes.Results, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            LERow(title: r.className, detail: Classroom.dueWords(r.dueAt), more: r.isDraft ? "This quiz is a draft. Students can't see it yet." : r.isTeacher ? "" : "Read-only and logged.")
            LabeledContent("Turned in", value: "\(r.done) of \(r.students.count)")
            LabeledContent("Average", value: r.average.map { "\($0)%" } ?? "None yet")
            NavigationLink("Try it yourself") { QZPreviewView(id: r.id) }
            if r.isTeacher {
                if r.district == nil { Button("Edit the quiz") { Task { await edit() } } }
                Button("Extra time or tries") { ask(SafetyAction(Quizzes.moreForm(r))) }
                if r.district == nil { Button("Who gets it") { who = CLWho(id: r.id, title: r.title, classID: r.classID) } }
            }
            if let words = r.district?.copyWords { Text(words).font(.footnote).foregroundStyle(.secondary) }
            if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        }
        if r.isTeacher, !r.toMark.isEmpty {
            Section("Written answers to mark") {
                ForEach(r.toMark) { m in
                    Button { ask(SafetyAction(Quizzes.markForm(m))) } label: {
                        LERow(title: m.name, detail: m.answer, more: RichText.plain(m.prompt), tone: "warn")
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
        Section("Students") {
            ForEach(r.students) { s in
                VStack(alignment: .leading, spacing: 6) {
                    LERow(title: s.name, detail: r.words(s), more: [s.extraTime.map { "\($0)% more time" }, s.readAloud ? "Always read aloud" : nil].compactMap { $0 }.joined(separator: " · "))
                    ForEach(s.attempts) { a in
                        if a.submittedAt != nil {
                            NavigationLink { QZPaperView(id: a.id) } label: { Text(a.words).font(.footnote) }
                        } else {
                            Text(a.words).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        if !r.teks.isEmpty {
            Section("By TEKS") {
                ForEach(r.teks, id: \.self) { t in LERow(title: t.code, detail: t.words, more: t.statement, tone: t.percent < 70 ? "bad" : "") }
            }
        }
        if !r.questions.isEmpty {
            Section("By question") {
                ForEach(r.questions) { q in
                    VStack(alignment: .leading, spacing: 4) {
                        LERow(title: "\(q.number). \(q.prompt)", detail: q.words, tone: (q.percent ?? 100) < 60 ? "bad" : "")
                        ForEach(q.choices, id: \.self) { c in
                            HStack {
                                Text(c.right ? "\(c.text) (right)" : c.text)
                                Spacer()
                                Text(verbatim: "\(c.count)")
                            }
                            .font(.footnote)
                            .foregroundStyle(c.right ? Color.primary : Color.secondary)
                        }
                        if let wrong = q.commonWrong { Text("Common wrong answers: \(wrong)").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }

    private func edit() async {
        do {
            let quiz = Quizzes.Editor(json: try await leCall(.quiz_editor, .object(["p_assignment": .string(id)])))
            if quiz.allowed { writing = QZWriting(quiz: quiz) } else { problem = quiz.reason ?? "This quiz can't be opened." }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One marked question: the answer, the right one when it was missed, and why.
struct QZMarked: View {
    let number: Int
    let question: Quizzes.Question
    let answer: JSONValue?

    var body: some View {
        if question.kind == .passage { QZPassage(question: question) } else { marked }
    }

    private var marked: some View {
        VStack(alignment: .leading, spacing: 6) {
            LERow(title: String(localized: "Question \(number)"), detail: schoolWords(question.markWords), tone: question.tone)
            CLRichText(text: question.shownPrompt)
            CLFiles(files: question.files)
            Text("Answer: \(shown(question.words(answer)))")
            if let key = question.keyWords { Text("Right answer: \(shown(key))").foregroundStyle(Color.green) }
            if question.kind != .essay, let why = question.feedback { Text(why).font(.footnote).foregroundStyle(.secondary) }
            if let note = question.note { Text("Note: \(note)").font(.footnote) }
        }
    }

    /// An answer is the student's or the teacher's own words, except the few this app says itself.
    private func shown(_ words: String) -> String { ["No answer", "True", "False"].contains(words) ? schoolWords(words) : words }
}

/// Something to read before the questions after it.
struct QZPassage: View {
    let question: Quizzes.Question
    /// Offers to read it aloud: for the student taking the quiz, unless the teacher turned it off (0682).
    var aloud = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(Quizzes.passageWords)).font(.footnote).foregroundStyle(.secondary)
            CLRichText(text: question.shownPrompt)
            if aloud { AloudButton(lines: SchoolReading.lines(question.shownPrompt)) }
            CLFiles(files: question.files)
        }
    }
}

private struct QZPaperView: View {
    let id: String

    var body: some View {
        SafetyPage("One try", closed: "This try isn't open to you.", load: { () async throws -> Quizzes.Paper? in
            Quizzes.Paper(json: try await leCall(.quiz_attempt, .object(["p_attempt": .string(id)])))
        }) { t, ask in
            if !t.allowed {
                LEClosed(text: t.reason ?? "This try isn't open to you.")
            } else {
                Section { LERow(title: "\(t.student), try \(t.number)", detail: t.headerWords) }
                ForEach(Array(t.questions.enumerated()), id: \.element.id) { i, q in
                    Section {
                        QZMarked(number: Quizzes.number(t.questions, at: i), question: q, answer: t.answers[q.id])
                        if t.isTeacher && q.kind != .passage { Button("Change the points") { ask(SafetyAction(Quizzes.changeForm(t, q))) } }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

// MARK: - Trying a quiz

/// The quiz as a student sees it. Nothing answered here is saved.
struct QZPreviewView: View {
    let id: String
    @State private var paper: Quizzes.Preview?
    @State private var answers: [String: JSONValue] = [:]
    @State private var marked: [Quizzes.Question] = []
    @State private var score: String?
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                if let score {
                    Section { Text(score).font(.headline) }
                    ForEach(Array(marked.enumerated()), id: \.element.id) { i, q in
                        Section { QZMarked(number: Quizzes.number(marked, at: i), question: q, answer: answers[q.id]) }
                    }
                    Section { Button("Try again") { restart() } }
                } else if let paper {
                    Section {
                        Text("This is what a student sees. Nothing you answer is saved.").font(.footnote).foregroundStyle(.secondary)
                        if paper.instructions != nil { CLRichText(text: paper.instructions) }
                    }
                    ForEach(Array(paper.questions.enumerated()), id: \.element.id) { i, q in
                        if q.kind == .passage {
                            Section { QZPassage(question: q) }
                        } else {
                            Section {
                                CLRichText(text: q.shownPrompt)
                                CLFiles(files: q.files)
                                QZAnswer(question: q, answer: Binding(get: { answers[q.id] }, set: { answers[q.id] = $0 }))
                            } header: {
                                Text("Question \(Quizzes.number(paper.questions, at: i)) · \(q.pointsWords)")
                            }
                        }
                    }
                    Section {
                        Button { Task { await check() } } label: { if working { ProgressView() } else { Text("Check it").fontWeight(.semibold) } }
                            .disabled(working)
                    }
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .navigationTitle(paper?.title ?? "Try it")
        .navigationBarTitleDisplayMode(.inline)
        .task { if paper == nil { await load() } }
    }

    private func restart() {
        score = nil
        marked = []
        answers = [:]
    }

    private func load() async {
        do {
            let p = Quizzes.Preview(json: try await leCall(.preview_quiz, .object(["p_assignment": .string(id)])))
            if p.allowed { paper = p } else { problem = p.reason ?? "This quiz isn't open to you." }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func check() async {
        guard let paper else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.check_quiz_preview, .object(["p_assignment": .string(id), "p_answers": .object(answers)]))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            marked = paper.marked(reply)
            score = Quizzes.Preview.scoreWords(reply)
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The answer to one question, in the control that fits its kind.
struct QZAnswer: View {
    let question: Quizzes.Question
    @Binding var answer: JSONValue?

    var body: some View {
        switch question.kind {
        case .choice:
            ForEach(question.choices) { c in
                pick(c.text, on: answer?.string == c.id, circle: true) { answer = .string(c.id) }
            }
        case .true_false:
            pick(schoolWords("True"), on: answer?.bool == true, circle: true) { answer = .bool(true) }
            pick(schoolWords("False"), on: answer?.bool == false, circle: true) { answer = .bool(false) }
        case .multi:
            Text("Pick every one that is right.").font(.footnote).foregroundStyle(.secondary)
            ForEach(question.choices) { c in
                pick(c.text, on: picked.contains(c.id), circle: false) { toggle(c.id) }
            }
        case .number:
            TextField("Your answer", text: words)
        case .essay:
            TextField("Your answer", text: words, axis: .vertical).lineLimit(3...10)
        case .passage:
            EmptyView()
        case .blank:
            ForEach(0..<question.blanks, id: \.self) { i in
                TextField("Blank \(i + 1)", text: blank(i))
            }
        case .match:
            ForEach(question.choices) { c in
                Picker(c.text, selection: match(c.id)) {
                    Text("Choose").tag("")
                    ForEach(question.options) { o in Text(o.text).tag(o.id) }
                }
            }
        case .order:
            Text("Move each one up or down until the order is right.").font(.footnote).foregroundStyle(.secondary)
            ForEach(Array(order.enumerated()), id: \.element) { i, id in
                HStack {
                    Text("\(i + 1). \(question.choices.first { $0.id == id }?.text ?? "")")
                    Spacer()
                    Button { shift(i, -1) } label: { Image(systemName: "arrow.up") }.disabled(i == 0).accessibilityLabel("Move up")
                    Button { shift(i, 1) } label: { Image(systemName: "arrow.down") }.disabled(i == order.count - 1).accessibilityLabel("Move down")
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func pick(_ words: String, on: Bool, circle: Bool, _ choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            Label(words, systemImage: on ? (circle ? "largecircle.fill.circle" : "checkmark.square.fill") : (circle ? "circle" : "square"))
        }
        .foregroundStyle(.primary)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var picked: [String] { (answer?.array ?? []).compactMap(\.string) }

    private func toggle(_ id: String) {
        let now = picked.contains(id) ? picked.filter { $0 != id } : picked + [id]
        answer = now.isEmpty ? nil : .array(now.map { .string($0) })
    }

    private var words: Binding<String> {
        Binding(get: { answer?.string ?? "" }, set: { answer = $0.isEmpty ? nil : .string($0) })
    }

    private func blank(_ i: Int) -> Binding<String> {
        Binding(get: { picked.indices.contains(i) ? picked[i] : "" }, set: { typed in
            var all = (0..<question.blanks).map { picked.indices.contains($0) ? picked[$0] : "" }
            if all.indices.contains(i) { all[i] = typed }
            answer = all.allSatisfy(\.isEmpty) ? nil : .array(all.map { .string($0) })
        })
    }

    private func match(_ left: String) -> Binding<String> {
        Binding(get: { answer?[left]?.string ?? "" }, set: { right in
            var all = answer?.object ?? [:]
            all[left] = right.isEmpty ? nil : .string(right)
            answer = all.isEmpty ? nil : .object(all)
        })
    }

    private var order: [String] { picked.count == question.choices.count ? picked : question.choices.map(\.id) }

    private func shift(_ i: Int, _ by: Int) {
        var now = order
        guard now.indices.contains(i), now.indices.contains(i + by) else { return }
        now.swapAt(i, i + by)
        answer = .array(now.map { .string($0) })
    }
}

// MARK: - A first draft with AI

/// Asks the district's own service for a draft, after the server says the help is on (0687). Gives the draft or why there is none.
@MainActor func leDraft(_ body: JSONValue) async -> TeacherDrafts.Reply {
    func nothing(_ why: String) -> TeacherDrafts.Reply { TeacherDrafts.Reply(json: .object(["reason": .string(why)])) }
    do {
        let ready = TeacherDrafts.Ready(json: try await leCall(.teacher_draft_ready))
        guard ready.on else { return nothing(ready.why) }
        return TeacherDrafts.Reply(json: try await Backend.shared.call(.teacherDraft, body))
    } catch {
        return nothing("\(TeacherDrafts.none) \(Assistant.message(error))")
    }
}

/// What the questions are about. They open in the quiz for the teacher to read and change.
private struct QZAskDraftView: View {
    @State var ask: TeacherDrafts.QuizAsk
    let standards: [LearningScreens.Standard]
    let finished: ([Quizzes.Draft]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var pages: [Classroom.Item] = []
    @State private var closed: String?
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            if let closed {
                Section { Text(closed) } footer: { Text("Everything else in the quiz works without it.") }
            } else {
                Section {
                    TextField("What it is about", text: $ask.topic, axis: .vertical).lineLimit(1...4)
                    CLTeksPicker(standards: standards, pick: $ask.teks)
                } footer: {
                    Text("The model gets what you choose here and nothing about a student.")
                }
                Section("Ask only about") {
                    if !pages.isEmpty {
                        Picker("A page of yours", selection: $ask.page) {
                            Text("No page").tag("")
                            ForEach(pages) { p in Text(p.title).tag(p.id) }
                        }
                    }
                    TextField("Or paste your own words", text: $ask.text, axis: .vertical).lineLimit(2...8)
                }
                Section("Questions") {
                    Stepper("How many: \(ask.count)", value: $ask.count, in: 1...15)
                    ForEach(TeacherDrafts.QuizAsk.offered) { k in
                        Toggle(k.words, isOn: Binding(get: { ask.kinds.contains(k) }, set: { if $0 { ask.kinds.insert(k) } else { ask.kinds.remove(k) } }))
                    }
                }
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                Section {
                    Button { Task { await write() } } label: {
                        if working { HStack { ProgressView(); Text("Writing. This can take a minute.") } } else { Text("Write a draft").fontWeight(.semibold) }
                    }
                    .disabled(working || ask.problem != nil)
                } footer: {
                    if let needed = ask.problem { Text(needed) }
                }
            }
        }
        .glassList()
        .navigationTitle("Draft questions with AI")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .interactiveDismissDisabled(working)
        .task { await load() }
    }

    private func load() async {
        let ready: TeacherDrafts.Ready
        do { ready = TeacherDrafts.Ready(json: try await leCall(.teacher_draft_ready)) } catch { closed = Assistant.message(error); return }
        guard ready.on else { closed = ready.why; return }
        let page = Classroom.Page(json: (try? await leCall(.class_page, .object(["p_class": .string(ask.classID)]))) ?? .null)
        pages = (page.top + page.units.flatMap(\.items)).filter { $0.kind == "page" }
    }

    private func write() async {
        working = true
        defer { working = false }
        let got = await leDraft(ask.body)
        if got.questions.isEmpty { problem = got.problem ?? TeacherDrafts.none } else { finished(got.questions) }
    }
}

// MARK: - Writing a quiz

/// A quiz being written or changed: its settings, its questions, and a bank to take from.
struct QZEditorView: View {
    @State var quiz: Quizzes.Editor
    let finished: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var categories: [LearningScreens.Category] = []
    @State private var standards: [LearningScreens.Standard] = []
    @State private var banks: [Quizzes.Bank] = []
    @State private var picking: Quizzes.Bank?
    @State private var saving: SafetyAction?
    @State private var asking = false
    @State private var working = false
    @State private var problem: String?
    @State private var note: String?

    var body: some View {
        Form {
            if let begun = quiz.begunWords { Section { Text(begun).font(.footnote) } }
            if let words = quiz.district?.testWords { Section { Text(words).font(.footnote) } }
            Section {
                TextField("Title", text: $quiz.title)
                TextField("Instructions (optional)", text: $quiz.instructions, axis: .vertical).lineLimit(1...6)
                if quiz.district == nil {
                    Picker("Category", selection: $quiz.category) {
                        Text("None").tag("")
                        ForEach(categories, id: \.self) { c in Text("\(c.name) (\(LearningScreens.figure(c.weight))%)").tag(c.name) }
                    }
                    SafetyFieldRow(field: SafetyScreens.Field("due", "Due date", .date), value: $quiz.due)
                }
            }
            Section("How it runs") {
                number("Time limit, in minutes", "No limit", $quiz.minutes)
                number("Tries", "As many as they like", $quiz.attempts)
                Picker("Which try counts", selection: $quiz.keep) { ForEach(Quizzes.Editor.keepChoices) { o in Text(o.label).tag(o.value) } }
                Picker("After it is marked, students see", selection: $quiz.show) { ForEach(Quizzes.Editor.showChoices) { o in Text(o.label).tag(o.value) } }
                number("Points in the gradebook", "Same as the questions", $quiz.points)
                TextField("A word to open it (optional)", text: $quiz.code)
                Toggle("Mix the questions", isOn: $quiz.mixQuestions)
                Toggle("Mix the choices", isOn: $quiz.mixChoices)
                Toggle("Turn reading aloud off, because this quiz tests reading", isOn: $quiz.readAloudOff)
                if quiz.district == nil {
                    if quiz.id.isEmpty {
                        Text(staffWords("Locked-down test: save the quiz first, and then see whether your district has connected one.")).font(.footnote).foregroundStyle(.secondary)
                    } else {
                        NavigationLink(staffWords("Locked-down test")) { OutsideCheckView(assignment: quiz.id) }
                    }
                }
            }
            Section {
                if quiz.items.isEmpty { Text("No questions yet.").foregroundStyle(.secondary) }
                if quiz.begun > 0 {
                    ForEach($quiz.items) { $q in question($q) }
                } else {
                    ForEach($quiz.items, editActions: [.move, .delete]) { $q in question($q) }
                    Menu("Add a question") {
                        ForEach(Quizzes.Kind.allCases) { k in Button(k.words) { quiz.items.append(Quizzes.Draft(kind: k, id: quiz.newQuestionID)) } }
                    }
                    if !banks.isEmpty {
                        Menu("Take from a bank") {
                            ForEach(banks) { b in Button("\(b.title) (\(b.questions))") { picking = b } }
                        }
                    }
                    Button("Draft questions with AI") { asking = true }
                }
            } header: {
                Text("Questions")
            } footer: {
                Text(quiz.begun > 0 ? quiz.sumWords : "\(quiz.sumWords). Hold a question to move it, or swipe it to take it out.")
            }
            if quiz.hasDrafts {
                Section {
                    Label(TeacherDrafts.note, systemImage: "exclamationmark.bubble").font(.footnote)
                    Toggle("I read every question and its right answer", isOn: $quiz.readDrafts)
                } header: {
                    Text("Draft by AI")
                } footer: {
                    Text("Nothing is saved or posted until you turn this on and save.")
                }
            }
            if let note { Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
            if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
            Section {
                if quiz.isDraft, quiz.district == nil { Button("Post to students") { Task { await save(post: true) } }.fontWeight(.semibold) }
                Button(quiz.isDraft && quiz.district == nil ? "Save as a draft" : "Save") { Task { await save(post: false) } }
                Button("Save the questions to a bank") { saving = bankAction }
                    .disabled(!quiz.items.contains { $0.draw == nil })
            }
            .disabled(working || quiz.mustRead || quiz.title.trimmingCharacters(in: .whitespaces).isEmpty || quiz.items.isEmpty)
        }
        .navigationTitle(quiz.id.isEmpty ? "New quiz" : "Edit the quiz")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .task { await load() }
        .sheet(item: $picking) { bank in
            NavigationStack { QZPickView(bank: bank) { choose in
                let more = choose(quiz.items)
                quiz.items.append(contentsOf: more)
                picking = nil
            } }
        }
        .sheet(isPresented: $asking) {
            NavigationStack { QZAskDraftView(ask: TeacherDrafts.QuizAsk(classID: quiz.classID), standards: standards) { drafts in
                quiz.add(drafts: drafts)
                asking = false
            } }
        }
        .sheet(item: $saving) { action in
            NavigationStack {
                SafetyFormView(action: action) { words in
                    note = words
                    saving = nil
                }
            }
        }
    }

    private func number(_ label: String, _ empty: String, _ value: Binding<String>) -> some View {
        LabeledContent(label) { TextField(empty, text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
    }

    private func question(_ q: Binding<Quizzes.Draft>) -> some View {
        NavigationLink { QZDraftView(draft: q, standards: standards, classID: quiz.classID) } label: {
            LERow(title: q.wrappedValue.title, detail: q.wrappedValue.detailWords)
        }
    }

    /// Into one of the person's own banks. A new bank is made under Question banks.
    private var bankAction: SafetyAction {
        let mine = banks.filter(\.mine).map { Quizzes.Option($0.id, $0.title) }
        let items = quiz.items
        return SafetyAction(title: "Save to a bank", intro: mine.isEmpty ? "Make a bank first, under Question banks." : "Pictures stay with the quiz.",
                            fields: [SafetyScreens.Field("b", "Bank", .choice(mine), required: true)],
                            steps: { v in
                                guard let bank = SafetyScreens.answer(v, "b") else { return nil }
                                return [SafetyScreens.Step(.save_questions, Quizzes.saveQuestionsArgs(bank: bank, items, fromQuiz: true))]
                            },
                            done: { r in "\(LearningScreens.count(Int(r["saved"]?.number ?? 0), "question", "questions")) saved to the bank." })
    }

    private func load() async {
        if standards.isEmpty { standards = LearningScreens.Teks(json: (try? await leCall(.learning_app_teks)) ?? .null).standards.filter(\.active) }
        if banks.isEmpty { banks = Quizzes.Banks(json: (try? await leCall(.my_question_banks)) ?? .null).banks }
        if categories.isEmpty { categories = LearningScreens.Gradebook(json: (try? await leCall(.class_gradebook, .object(["p_class": .string(quiz.classID)]))) ?? .null).categories }
    }

    private func save(post: Bool) async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.save_quiz, quiz.saveArgs(post: post))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
            } else {
                finished(Quizzes.Editor.savedWords(reply, post: post))
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A quiz the office writes for every class, opened from District tests by its number (0680): the same editor, in place.
struct QZOpenEditorView: View {
    let id: String
    @Environment(\.dismiss) private var dismiss
    @State private var quiz: Quizzes.Editor?
    @State private var problem: String?

    var body: some View {
        Group {
            if let quiz, quiz.allowed, quiz.district?.role != .copy {
                QZEditorView(quiz: quiz) { _ in dismiss() }
            } else if let quiz {
                List { LEClosed(text: quiz.reason ?? quiz.district?.copyWords ?? "This quiz can't be opened.") }
                    .glassList()
            } else if let problem {
                List { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                    .glassList()
            } else {
                ProgressView("Loading the questions")
            }
        }
        .privacySensitive()
        .task {
            guard quiz == nil else { return }
            do {
                quiz = Quizzes.Editor(json: try await leCall(.quiz_editor, .object(["p_assignment": .string(id)])))
            } catch {
                problem = Assistant.message(error)
            }
        }
    }
}

/// Questions chosen from a bank, or a number for each student to draw.
private struct QZPickView: View {
    let bank: Quizzes.Bank
    /// Answers what to add, given what the quiz already has.
    let add: (@escaping ([Quizzes.Draft]) -> [Quizzes.Draft]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var questions: [Quizzes.Draft] = []
    @State private var picked: Set<String> = []
    @State private var count = ""
    @State private var points = "1"
    @State private var problem: String?

    var body: some View {
        Form {
            if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
            Section("Choose the questions") {
                ForEach(questions) { q in
                    Button {
                        if picked.contains(q.id) { picked.remove(q.id) } else { picked.insert(q.id) }
                    } label: {
                        HStack {
                            LERow(title: q.title, detail: q.detailWords)
                            Spacer()
                            if picked.contains(q.id) { Image(systemName: "checkmark") }
                        }
                    }
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(picked.contains(q.id) ? .isSelected : [])
                }
                Button("Add these") {
                    let chosen = questions.filter { picked.contains($0.id) }
                    add { items in Quizzes.copies(chosen, into: items) }
                }
                .disabled(picked.isEmpty)
            }
            Section {
                LabeledContent("How many") { TextField("5", text: $count).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
                LabeledContent("Points each") { TextField("1", text: $points).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                Button("Let each student draw them") {
                    guard let n = Int(count), n > 0, n <= bank.questions else {
                        problem = "That bank has \(LearningScreens.count(bank.questions, "question", "questions"))."
                        return
                    }
                    let draw = Quizzes.Draft.Draw(bank: bank.id, title: bank.title, count: String(n), points: points.isEmpty ? "1" : points)
                    add { items in Quizzes.copies([Quizzes.Draft(draw: draw, id: "")], into: items) }
                }
                .disabled(count.isEmpty)
            } header: {
                Text("Or a different set for each student")
            }
        }
        .navigationTitle(bank.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .task {
            do {
                questions = Quizzes.BankQuestions(json: try await leCall(.question_bank, .object(["p_id": .string(bank.id)]))).drafts
            } catch {
                problem = Assistant.message(error)
            }
        }
    }
}

/// One question being written, for a quiz or a bank.
struct QZDraftView: View {
    @Binding var draft: Quizzes.Draft
    let standards: [LearningScreens.Standard]
    /// The class a picture is kept with. Nil in a bank, where questions have no pictures.
    var classID: String?
    @State private var document: PickedDocument?
    @State private var uploading = false
    @State private var problem: String?

    var body: some View {
        Form {
            if draft.draw != nil {
                drawing
            } else {
                Section(draft.kind.words) {
                    TextField(draft.kind == .passage ? "What students read" : "Question", text: $draft.prompt, axis: .vertical).lineLimit(2...10)
                }
                answers
                if draft.kind != .passage {
                    Section {
                        LabeledContent("Points") { TextField("1", text: $draft.points).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
                        CLTeksPicker(standards: standards, pick: $draft.standard)
                        TextField(draft.kind == .essay ? "What to look for (only you see it)" : "Why (shown with the right answer)", text: $draft.feedback, axis: .vertical)
                        if [.multi, .blank, .match, .order].contains(draft.kind) { Toggle("Part right earns part of the points", isOn: $draft.partial) }
                    }
                }
                if let classID { pictures(classID) }
            }
        }
        .navigationTitle("Question")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var drawing: some View {
        Section {
            LabeledContent("How many questions") { TextField("1", text: drawCount).keyboardType(.numberPad).multilineTextAlignment(.trailing) }
            LabeledContent("Points each") { TextField("1", text: drawPoints).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
        } header: {
            Text("Draw from \(draft.draw?.title ?? "a bank")")
        } footer: {
            Text("Each student gets their own set.")
        }
    }

    private var drawCount: Binding<String> {
        Binding(get: { draft.draw?.count ?? "" }, set: { draft.draw?.count = $0 })
    }

    private var drawPoints: Binding<String> {
        Binding(get: { draft.draw?.points ?? "" }, set: { draft.draw?.points = $0 })
    }

    @ViewBuilder private var answers: some View {
        switch draft.kind {
        case .choice, .multi:
            Section {
                ForEach($draft.choices) { $c in
                    HStack {
                        Button { mark(c.id) } label: { Image(systemName: draft.right.contains(c.id) ? "checkmark.circle.fill" : "circle").font(.title3) }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(draft.right.contains(c.id) ? "This one is right" : "Mark it right")
                        TextField("Choice", text: $c.text)
                    }
                }
                .onDelete { draft.choices.remove(atOffsets: $0) }
                Button("Add a choice") { draft.addChoice() }
            } header: {
                Text(draft.kind == .choice ? "Mark the right one" : "Mark every right one")
            }
        case .order:
            Section {
                ForEach($draft.choices, editActions: [.move, .delete]) { $c in TextField("Next", text: $c.text) }
                Button("Add one more") { draft.addChoice() }
            } header: {
                Text("Write them in the right order")
            } footer: {
                Text("Students get them mixed.")
            }
        case .match:
            Section {
                ForEach($draft.choices) { $c in
                    VStack {
                        TextField("Item", text: $c.text)
                        TextField("What it goes with", text: Binding(get: { draft.matches[c.id] ?? "" }, set: { draft.matches[c.id] = $0 }))
                    }
                }
                .onDelete { draft.choices.remove(atOffsets: $0) }
                Button("Add one more") { draft.addChoice() }
                TextField("Extra wrong matches, one on a line (optional)", text: $draft.extra, axis: .vertical)
            } header: {
                Text("Each item and what it goes with")
            }
        case .true_false:
            Section {
                Picker("The right answer", selection: $draft.truth) {
                    Text("Choose").tag(Bool?.none)
                    Text("True").tag(Bool?.some(true))
                    Text("False").tag(Bool?.some(false))
                }
            }
        case .blank:
            Section {
                ForEach(draft.blanks.indices, id: \.self) { i in
                    TextField("Blank \(i + 1)", text: Binding(get: { draft.blanks.indices.contains(i) ? draft.blanks[i] : "" },
                                                             set: { if draft.blanks.indices.contains(i) { draft.blanks[i] = $0 } }))
                }
                .onDelete { draft.blanks.remove(atOffsets: $0) }
                Button("Another blank") { draft.blanks.append("") }
                Toggle("Capital letters count", isOn: $draft.exactCase)
            } footer: {
                Text("Put [[1]], [[2]] in the question where each blank goes. Separate answers that are both right with a semicolon.")
            }
        case .number:
            Section {
                TextField("The number: 12, 0.75 or 3/4", text: $draft.number)
                LabeledContent("Also right within") { TextField("0", text: $draft.within).keyboardType(.decimalPad).multilineTextAlignment(.trailing) }
            }
        case .essay:
            Section { Text("You mark this one.").foregroundStyle(.secondary) }
        case .passage:
            Section { Text("The questions after this one, up to the next thing to read, are about it. It has no points.").foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private func pictures(_ classID: String) -> some View {
        let files = Classroom.files(draft.files)
        if !files.isEmpty {
            Section("With the question") {
                ForEach(files) { f in LERow(title: f.name, detail: f.detailWords) }
                    .onDelete { gone in
                        var kept = draft.files.array ?? []
                        kept.remove(atOffsets: gone)
                        draft.files = .array(kept)
                    }
            }
        }
        DocumentPickerSection(title: "Add a picture", document: $document, says: "Students see it with the question.") { picked in
            Task {
                uploading = true
                defer { uploading = false }
                do {
                    let file = try await clStore(picked, classID: classID)
                    draft.files = .array((draft.files.array ?? []) + [file.whole])
                    problem = nil
                } catch {
                    problem = Assistant.message(error)
                }
                document = nil
            }
        }
        if uploading { Section { ProgressView("Uploading") } }
        if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
    }

    private func mark(_ id: String) {
        if draft.kind == .choice {
            draft.right = [id]
        } else if draft.right.contains(id) {
            draft.right.remove(id)
        } else {
            draft.right.insert(id)
        }
    }
}

// MARK: - Question banks

struct QZBanksView: View {
    var body: some View {
        SafetyPage("Question banks", closed: "Question banks are for teachers and Curriculum and Instruction.", load: { () async throws -> Quizzes.Banks? in
            Quizzes.Banks(json: try await leCall(.my_question_banks))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Question banks are for teachers and Curriculum and Instruction.")
            } else {
                LEIntro(text: "Questions you keep and use again, with their keys and TEKS.")
                Section {
                    Button("New bank") {
                        Task { ask(SafetyAction(Quizzes.bankForm(nil, courses: await qzCourses()))) }
                    }
                }
                Section {
                    if r.banks.isEmpty { Text("No banks yet. Make one here.").foregroundStyle(.secondary) }
                    ForEach(r.banks) { b in
                        NavigationLink { QZBankView(id: b.id, title: b.title) } label: { LERow(title: b.title, detail: b.detailWords) }
                    }
                }
            }
        }
    }
}

@MainActor private func qzCourses() async -> [LearningScreens.Course] {
    LearningScreens.Courses(json: (try? await leCall(.learning_app_courses)) ?? .null).courses
}

private struct QZBankView: View {
    let id: String
    let title: String
    @State private var turn = 0
    @State private var writing: Quizzes.Draft?

    var body: some View {
        SafetyPage(title, key: "\(turn)", closed: "This question bank isn't on your list.", load: { () async throws -> Quizzes.BankQuestions? in
            Quizzes.BankQuestions(json: try await leCall(.question_bank, .object(["p_id": .string(id)])))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "This question bank isn't on your list.")
            } else {
                Section {
                    if let b = r.bank {
                        LERow(title: LearningScreens.count(r.questions.count, "question", "questions"), detail: b.usersWords)
                        if b.mine {
                            Menu("Add a question") {
                                ForEach(Quizzes.Kind.forBanks) { k in Button(k.words) { writing = Quizzes.Draft(kind: k, id: "") } }
                            }
                            Button("Bank settings") { Task { ask(SafetyAction(Quizzes.bankForm(b, courses: await qzCourses()))) } }
                            Button("Retire this bank") { ask(SafetyAction(Quizzes.retireBankForm(b))) }
                        }
                    }
                }
                ForEach(r.questions) { q in
                    Section {
                        LERow(title: q.kind.words, detail: ([q.pointsWords] + q.teks).joined(separator: " · "))
                        CLRichText(text: q.shownPrompt)
                        if q.kind != .essay { Text("Right answer: \(q.words(q.answer))") }
                        if r.bank?.mine == true {
                            HStack {
                                Button("Edit") { writing = r.drafts.first { $0.id == q.id } }
                                Spacer()
                                Button("Take it out") { ask(SafetyAction(Quizzes.retireQuestionForm(q))) }
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
        .sheet(item: $writing) { draft in
            NavigationStack {
                QZBankQuestionView(bank: id, draft: draft) {
                    writing = nil
                    turn += 1
                }
            }
        }
    }
}

private struct QZBankQuestionView: View {
    let bank: String
    @State var draft: Quizzes.Draft
    let finished: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var standards: [LearningScreens.Standard] = []
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        QZDraftView(draft: $draft, standards: standards)
            .safeAreaInset(edge: .bottom) {
                if let problem { Text(problem).font(.footnote).padding().frame(maxWidth: .infinity).background(.thinMaterial) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(working) }
            }
            .task { standards = LearningScreens.Teks(json: (try? await leCall(.learning_app_teks)) ?? .null).standards.filter(\.active) }
    }

    private func save() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.save_questions, Quizzes.saveQuestionsArgs(bank: bank, [draft], fromQuiz: false))
            if let refused = LearningScreens.refusal(reply) {
                problem = reply["problems"]?.array?.first?["reason"]?.string ?? refused
            } else {
                finished()
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
