import K12StackCore
import SwiftUI

// A student's own work on the phone (0400, 0402): what to do, writing it, a photo of a paper or a file, turning it in, taking
// it back, and quizzes. The website's page for the same (app/student-class.js) uses the same server functions, which decide
// again whether this student may. A teacher's comment shows here once the work is graded or sent back; there is no messaging
// between a student and one adult anywhere in the app, on purpose. A quiz's key never reaches the phone unless the server
// decided this student may see it.

struct StudentWorkView: View {
    let id: String
    @State private var mine: FamilyApp.MyWork?
    @State private var problem: String?
    @State private var note: String?
    @State private var working = false
    /// Goes up when the work is read again on purpose, so the boxes start from what is there now.
    @State private var turn = 0

    var body: some View {
        if mine?.work.assignment.isQuiz == true {
            StudentQuizView(id: id)
        } else {
            List {
                GlassRows {
                    if let note { Section { Label(schoolWords(note), systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
                    if let problem { Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                    if let mine, mine.work.allowed {
                        content(mine)
                    } else if let mine {
                        LEClosed(text: schoolWords(mine.work.reason ?? "This assignment isn't open to you."))
                    } else if problem == nil {
                        Section { ProgressView("Loading") }
                    }
                }
            }
            .glassList()
            .privacySensitive()
            .navigationTitle(mine?.work.assignment.title ?? schoolWords("Work"))
            .navigationBarTitleDisplayMode(.inline)
            .task { if mine == nil { await load() } }
            .refreshable { await load() }
        }
    }

    @ViewBuilder private func content(_ m: FamilyApp.MyWork) -> some View {
        let w = m.work, a = w.assignment
        Section {
            LERow(title: schoolWords(Classroom.stateWords(w.state)), detail: schoolWords(a.headerWords), tone: Classroom.stateTone(w.state))
            if let back = w.returnedNote, m.canTurnIn { LERow(title: String(localized: "Your teacher sent this back"), detail: back, tone: "warn") }
        }
        if let group = w.group { StudentGroupSection(group: group, submitted: w.work.submittedAt != nil && w.state != "draft") }
        Section("What to do") {
            if a.instructions == nil { Text("No written instructions.").foregroundStyle(.secondary) } else { AloudRichText(text: a.instructions) }
            CLFiles(files: a.files, links: a.links)
        }
        if !a.rubric.isEmpty {
            Section("How it is scored") {
                ForEach(a.rubric) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).fontWeight(.semibold)
                        ForEach(row.levels, id: \.self) { level in
                            let got = w.marks[row.id] == level.points
                            Label(level.words, systemImage: got ? "checkmark.circle.fill" : "circle").font(.footnote).foregroundStyle(got ? Color.primary : Color.secondary)
                                .accessibilityAddTraits(got ? .isSelected : [])
                        }
                        if let said = w.markNotes[row.id] { Text(said).font(.footnote) }
                    }
                }
            }
        }
        if let grade = m.gradeWords {
            Section("Grade") {
                Text(schoolWords(grade)).font(.headline)
                ForEach(m.gradeNotes, id: \.self) { Text(schoolWords($0)).font(.footnote).foregroundStyle(.secondary) }
                if let feedback = w.feedback {
                    Text(feedback)
                    AloudButton(lines: [feedback])
                }
            }
        }
        if !w.comments.isEmpty {
            Section("Comments on the work") {
                ForEach(Array(w.comments.enumerated()), id: \.element.id) { i, c in
                    VStack(alignment: .leading, spacing: 6) {
                        LERow(title: "\(i + 1). \(c.body)", detail: place(c, w))
                        CLListen(comment: c)
                    }
                }
            }
        }
        if m.canTurnIn {
            // A new turn is a new form
            ForEach([turn], id: \.self) { _ in
                StudentTurnInSections(assignment: id, start: w.work, group: w.group) { words in
                    note = words
                    Task {
                        await load()
                        turn += 1
                    }
                }
            }
            if let aside = w.putAside { StudentPutAsideSection(draft: aside) }
            if let before = w.earlier.first { turnedIn(before, w, title: "What you turned in before") }
        } else if w.work.submittedAt != nil {
            turnedIn(w.work, w, title: "What you turned in")
            if let group = w.group { StudentAddedBySection(group: group, files: w.work.files) }
        }
        if m.canTakeBack {
            Section {
                Button("Take it back to change it") { Task { await takeBack() } }.disabled(working)
            } footer: {
                Text("You can do this until your teacher grades it.")
            }
        }
        Section {
            EmptyView()
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if let elsewhere = m.elsewhereWords { Text(schoolWords(elsewhere)) }
                Text("Work your teacher hasn't graded yet never counts against you.")
            }
        }
    }

    private func place(_ c: Classroom.WorkComment, _ w: Classroom.StudentWork) -> String {
        guard let file = c.file else { return schoolWords("The whole piece") }
        let name = (w.work.files + w.earlier.flatMap(\.files)).first { $0.id == file }?.name ?? schoolWords("An earlier file")
        return c.page.map { "\(name), \(schoolWords("page \($0)"))" } ?? name
    }

    @ViewBuilder private func turnedIn(_ t: Classroom.Try, _ w: Classroom.StudentWork, title: LocalizedStringKey) -> some View {
        Section(title) {
            Text(schoolWords(t.turnedInWords)).font(.footnote).foregroundStyle(.secondary)
            if let said = t.note { LERow(title: String(localized: "Your note"), detail: said) }
            if t.body != nil { CLRichText(text: t.body) }
            if !t.links.isEmpty { CLFiles(files: [], links: t.links) }
            ForEach(t.files) { file in
                CLPages(file: file, pins: clPins(w.comments, on: file.id), press: nil, ink: w.ink)
            }
        }
    }

    private func load() async {
        do {
            mine = FamilyApp.MyWork(json: try await leCall(.my_work_detail, .object(["p_assignment": .string(id)])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func takeBack() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.unsubmit_work, .object(["p_assignment": .string(id)]))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            note = String(localized: "You have it back. Turn it in again when it is ready.")
            await load()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Writing, photos, files and links for one assignment. It saves by itself a moment after each change, and when the student
/// leaves, until it is turned in.
private struct StudentTurnInSections: View {
    let assignment: String
    let start: Classroom.Try
    /// Set for group work, whoever the student shares it with.
    let group: Classroom.WorkGroup?
    /// Reads the work again, with something to say above it or nil.
    let done: (String?) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var words = ""
    @State private var note = ""
    @State private var files: [Classroom.ClassFile] = []
    @State private var links: [Classroom.ClassLink] = []
    @State private var busy = false
    @State private var working = false
    @State private var confirming = false
    @State private var started = false
    @State private var saved = LocalizedStringKey("Your work saves by itself until you turn it in.")
    @State private var problem: String?
    @State private var waiting: Task<Void, Never>?
    /// The save on its way. One goes at a time, so this phone never meets its own last change.
    @State private var going: Task<Void, Never>?
    /// The work as it was last read or saved, to tell what this student changed since.
    @State private var kept: Classroom.Try?
    @State private var edits = 0
    @State private var met: FamilyApp.Met?
    @State private var unsaved: String?

    private var shared: Bool { group?.isShared == true }

    @ViewBuilder var body: some View {
        if let met { StudentMetSection(met: met, words: unsaved) { done(nil) } }
        if met?.turnedIn != true { form }
    }

    @ViewBuilder private var form: some View {
        Section {
            TextField("Write here, if you want to", text: $words, axis: .vertical).lineLimit(4...20)
            TextField("A note to go with it", text: $note)
        } header: {
            Text("Your work")
        } footer: {
            Text(saved)
        }
        .onAppear {
            guard !started else { return }
            words = start.body ?? ""
            note = start.note ?? ""
            files = start.files
            links = start.links
            kept = start
            edits = group?.edits ?? 0
            started = true
        }
        .onChange(of: words) { old, new in if old != new { soon() } }
        .onChange(of: note) { _, _ in soon() }
        .onChange(of: files) { _, _ in soon() }
        .onChange(of: links) { _, _ in soon() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { flush() } }
        .onDisappear { flush() }
        CLGather(classID: "", assignment: assignment, files: $files, links: $links, busy: $busy)
        if let group, shared {
            StudentAddedBySection(group: group, files: files)
            if met == nil {
                Section { Button("See if anyone changed it") { Task { await look() } }.disabled(working || busy) }
            }
        }
        Section {
            if let problem { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            Button { confirming = true } label: {
                if working { ProgressView() } else { Text(shared ? "Turn it in for the group" : "Turn it in").fontWeight(.semibold) }
            }
            .disabled(working || busy)
            .confirmationDialog(shared ? "Turn this in for the group?" : "Turn this in?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Turn it in") { Task { await turnIn() } }
                Button("Not now", role: .cancel) {}
            } message: {
                Text("Your teacher sees it then. You can take it back until it is graded.")
            }
        }
    }

    private var base: Classroom.Try { kept ?? start }

    private var changed: Bool { words != (base.body ?? "") || note != (base.note ?? "") || files != base.files || links != base.links }

    /// Saves what is here now, or turns it in. A group's work goes with the number it came with.
    private func send(turnIn: Bool) async throws -> JSONValue {
        if shared {
            return try await leCall(.save_group_work, FamilyApp.groupArgs(assignment, edits: edits, body: words, files: files, links: links, note: note, turnIn: turnIn))
        }
        return try await leCall(turnIn ? .submit_work : .save_draft, FamilyApp.workArgs(assignment, body: words, files: files, links: links, note: note))
    }

    private func soon() {
        guard started, changed || waiting != nil, !working else { return }
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            waiting = nil
            await save()
        }
    }

    /// The student is leaving: what is still waiting to be saved goes now.
    private func flush() {
        guard let waiting, !working else { return }
        waiting.cancel()
        self.waiting = nil
        Task { await save() }
    }

    private func save() async {
        let before = going
        let mine = Task {
            _ = await before?.value
            await saveOnce()
        }
        going = mine
        await mine.value
    }

    private func saveOnce() async {
        guard !working, met?.turnedIn != true else { return }
        var now = base
        now.body = words
        now.note = note
        now.files = files
        now.links = links
        do {
            let reply = try await send(turnIn: false)
            if let refused = LearningScreens.refusal(reply) {
                saved = "Not saved: \(schoolWords(refused))"
            } else if let first = FamilyApp.Met(reply) {
                meet(first)
            } else {
                edits = FamilyApp.edits(reply) ?? edits
                kept = now
                saved = "Saved. Not turned in yet."
            }
        } catch {
            saved = "Not saved: \(schoolWords(Assistant.message(error)))"
        }
    }

    /// A groupmate saved first. Their work comes in, the files added here go with it, and the words typed here stay to copy.
    private func meet(_ first: FamilyApp.Met) {
        waiting?.cancel()
        waiting = nil
        unsaved = first.unsaved(words) ?? unsaved
        edits = first.edits
        met = first
        guard !first.turnedIn else { return }
        let old = base
        var now = old
        now.body = first.body
        now.note = first.note
        now.files = first.files
        now.links = first.links
        kept = now
        words = first.body
        note = first.note
        files = first.together(files, since: old.files)
        links = first.together(links, since: old.links)
    }

    /// Saves what is waiting, then reads the group's work again.
    private func look() async {
        if waiting != nil {
            waiting?.cancel()
            waiting = nil
            await save()
        } else {
            _ = await going?.value
        }
        if met == nil { done(nil) }
    }

    private func turnIn() async {
        waiting?.cancel()
        waiting = nil
        working = true
        defer { working = false }
        let last = met
        _ = await going?.value
        // A groupmate's change came in while the last save was on its way: the student looks at it first
        if met != last { return }
        do {
            let reply = try await send(turnIn: true)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            if let first = FamilyApp.Met(reply) {
                meet(first)
                return
            }
            problem = nil
            done(FamilyApp.turnedInWords(reply))
        } catch {
            problem = "\(Assistant.message(error)) Your work is still here."
        }
    }
}

// MARK: - A quiz

struct StudentQuizView: View {
    let id: String
    @Environment(\.scenePhase) private var scenePhase
    @State private var quiz: FamilyApp.MyQuiz?
    @State private var paper: FamilyApp.QuizTry?
    @State private var answers: [String: JSONValue] = [:]
    /// The questions answered since the last save.
    @State private var unsaved: Set<String> = []
    @State private var waiting: Task<Void, Never>?
    @State private var endsAt: Date?
    @State private var left: Int?
    @State private var code = ""
    @State private var problem: String?
    @State private var note: String?
    @State private var saved = LocalizedStringKey("Your answers save as you go.")
    @State private var working = false
    @State private var confirming = false

    var body: some View {
        List {
            GlassRows {
                if let note { Section { Label(schoolWords(note), systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
                if let problem { Section { Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                if let paper {
                    taking(paper)
                } else if let quiz, quiz.allowed {
                    about(quiz)
                } else if let quiz {
                    LEClosed(text: schoolWords(quiz.reason ?? "This quiz isn't open to you."))
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(quiz?.title ?? schoolWords("Quiz"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if paper != nil, let left {
                    Text(FamilyApp.clock(left)).monospacedDigit().fontWeight(.semibold).foregroundStyle(left <= 300 ? Color.orange : Color.primary)
                        .accessibilityLabel("\(left / 60) minutes left")
                }
            }
        }
        .task { if quiz == nil { await load() } }
        .task(id: paper?.id) { await runClock() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { flush() }
        }
        .onDisappear { flush() }
    }

    @ViewBuilder private func about(_ q: FamilyApp.MyQuiz) -> some View {
        Section {
            Text(schoolWords(q.headerWords)).foregroundStyle(.secondary)
            if q.instructions != nil { AloudRichText(text: q.instructions) }
            ForEach(q.rules, id: \.self) { Label(schoolWords($0), systemImage: "info.circle").font(.footnote) }
        }
        Section {
            if q.mayStart {
                if q.needsCode {
                    TextField("The word your teacher gave you", text: $code).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Button { Task { await start() } } label: {
                    if working { ProgressView() } else { Text(q.used > 0 ? "Try again" : "Start").fontWeight(.semibold) }
                }
                .disabled(working || q.needsCode && code.trimmingCharacters(in: .whitespaces).isEmpty)
            } else if let why = q.whyNot {
                Text(schoolWords(why))
            }
        }
        if let score = q.score {
            Section("Grade") {
                Text(schoolWords(q.points.map { "\(LearningScreens.figure(score)) of \(LearningScreens.figure($0))" } ?? LearningScreens.figure(score))).font(.headline)
                if let late = q.lateWords { Text(schoolWords(late)).font(.footnote).foregroundStyle(.secondary) }
                if let feedback = q.feedback {
                    Text(feedback)
                    AloudButton(lines: [feedback])
                }
            }
        }
        ForEach(q.past) { past in
            Section("Try \(past.number)") {
                Text(schoolWords(past.words)).font(.footnote).foregroundStyle(.secondary)
                if !past.questions.isEmpty {
                    DisclosureGroup("See your answers and the key") {
                        ForEach(Array(past.questions.enumerated()), id: \.element.id) { i, k in
                            QZMarked(number: Quizzes.number(past.questions, at: i), question: k, answer: past.answers[k.id])
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func taking(_ t: FamilyApp.QuizTry) -> some View {
        ForEach(Array(t.questions.enumerated()), id: \.element.id) { i, k in
            if k.kind == .passage {
                Section { QZPassage(question: k) }
            } else {
                Section {
                    CLRichText(text: k.shownPrompt)
                    // Unless the teacher turned it off because the quiz tests reading (0596).
                    if quiz?.readAloud ?? true { AloudButton(lines: SchoolReading.lines(k.shownPrompt) + k.choices.map(\.text)) }
                    CLFiles(files: k.files)
                    QZAnswer(question: k, answer: Binding(get: { answers[k.id] }, set: { given in
                        answers[k.id] = given
                        unsaved.insert(k.id)
                        soon()
                    }))
                } header: {
                    Text("Question \(Quizzes.number(t.questions, at: i)) · \(schoolWords(k.pointsWords))")
                }
            }
        }
        Section {
            Button { confirming = true } label: {
                if working { ProgressView() } else { Text("Turn it in").fontWeight(.semibold) }
            }
            .disabled(working)
            .confirmationDialog("Turn it in?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Turn it in") { Task { await hand() } }
                Button("Keep working", role: .cancel) {}
            } message: {
                let none = FamilyApp.unanswered(t.questions, answers)
                Text(schoolWords(none.isEmpty ? "Every question has an answer." : "You haven't answered \(none.count == 1 ? "question" : "questions") \(none.map(String.init).joined(separator: ", "))."))
            }
        } footer: {
            Text(saved)
        }
    }

    private func load() async {
        do {
            let q = FamilyApp.MyQuiz(json: try await leCall(.my_quiz, .object(["p_assignment": .string(id)])))
            quiz = q
            problem = nil
            if let open = q.open { begin(open) }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func begin(_ t: FamilyApp.QuizTry) {
        answers = t.answers
        unsaved = []
        note = nil
        endsAt = t.secondsLeft.map { Date().addingTimeInterval(Double($0)) }
        left = t.secondsLeft
        paper = t
    }

    private func start() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.start_quiz, .object(["p_assignment": .string(id), "p_code": code.isEmpty ? .null : .string(code)]))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            guard let t = FamilyApp.QuizTry(attempt: reply) else { throw ServerError.unreadable }
            problem = nil
            begin(t)
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The server's clock decides: this one follows it, and hands in what is written when it runs out. If the phone is off,
    /// the server turns in what was saved.
    private func runClock() async {
        while !Task.isCancelled, paper != nil, let end = endsAt {
            left = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
            if left == 0 {
                Task { await hand() }
                return
            }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func soon() {
        waiting?.cancel()
        waiting = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            waiting = nil
            await save()
        }
    }

    private func flush() {
        guard paper != nil, !unsaved.isEmpty else { return }
        waiting?.cancel()
        waiting = nil
        Task { await save() }
    }

    private func save() async {
        guard let t = paper, !working, !unsaved.isEmpty else { return }
        let sending = unsaved
        unsaved = []
        do {
            let reply = try await leCall(.save_quiz_answers, FamilyApp.answersArgs(t.id, t.questions, answers, only: sending))
            if let refused = LearningScreens.refusal(reply) {
                // Turned in already, by the clock or from another place: show what it came to.
                paper = nil
                await load()
                problem = refused
                return
            }
            if let seconds = reply["seconds_left"]?.number { endsAt = Date().addingTimeInterval(seconds) }
            saved = "Saved."
        } catch {
            unsaved.formUnion(sending)
            saved = "Not saved yet. Check your connection. We will keep trying."
            soon()
        }
    }

    private func hand() async {
        guard let t = paper, !working else { return }
        waiting?.cancel()
        waiting = nil
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.hand_in_quiz, FamilyApp.answersArgs(t.id, t.questions, answers))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            paper = nil
            endsAt = nil
            left = nil
            await load()
            note = reply["ran_out"]?.bool == true ? String(localized: "Time is up. Your answers are turned in.") : FamilyApp.turnedInWords(reply)
        } catch {
            problem = "\(Assistant.message(error)) Your answers are still here. Try again."
        }
    }
}
