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
    /// When what is shown is the copy kept on this phone, because there is no signal (0680).
    @State private var keptAt: Date?
    @State private var kept = SchoolStore.shared

    var body: some View {
        if mine?.work.assignment.isQuiz == true {
            StudentQuizView(id: id)
        } else {
            List {
                GlassRows {
                    if let note { Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
                    if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                    if let keptAt {
                        Section { Label("No signal. This is what your phone kept \(keptAt.formatted(date: .abbreviated, time: .shortened)).", systemImage: "wifi.slash").foregroundStyle(Color.orange) }
                    }
                    if let mine, mine.work.allowed {
                        content(mine)
                    } else if let mine {
                        LEClosed(text: mine.work.reason ?? "This assignment isn't open to you.")
                    } else if problem == nil {
                        Section { ProgressView("Loading") }
                    }
                }
            }
            .glassList()
            .privacySensitive()
            .navigationTitle(mine?.work.assignment.title ?? "Work")
            .navigationBarTitleDisplayMode(.inline)
            .task { if mine == nil { await load() } }
            .refreshable { await load() }
        }
    }

    @ViewBuilder private func content(_ m: FamilyApp.MyWork) -> some View {
        let w = m.work, a = w.assignment
        Section {
            LERow(title: Classroom.stateWords(w.state), detail: a.headerWords, tone: Classroom.stateTone(w.state))
            if let back = w.returnedNote, m.canTurnIn { LERow(title: "Your teacher sent this back", detail: back, tone: "warn") }
        }
        Section("What to do") {
            if a.instructions == nil { Text("No written instructions.").foregroundStyle(.secondary) } else { CLRichText(text: a.instructions) }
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
                Text(grade).font(.headline)
                ForEach(m.gradeNotes, id: \.self) { Text($0).font(.footnote).foregroundStyle(.secondary) }
                if let feedback = w.feedback { Text(feedback) }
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
        if let waiting = kept.unsent(id), waiting.pressedAt != nil || waiting.refused != nil || waiting.needsChoice(serverSavedAt: m.savedAt, serverBody: w.work.body) {
            StudentKeptSection(waiting: waiting, theirs: w.work.body, canTurnIn: m.canTurnIn) { words in
                note = words
                Task { await load() }
            }
        } else if m.canTurnIn {
            StudentTurnInSections(assignment: id, title: a.title, start: w.work, seen: m.savedAt, kept: kept.unsent(id)) { words in
                note = words
                Task { await load() }
            }
            if let before = w.earlier.first { turnedIn(before, w, title: "What you turned in before") }
        } else if w.work.submittedAt != nil {
            turnedIn(w.work, w, title: "What you turned in")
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
                if let elsewhere = m.elsewhereWords { Text(elsewhere) }
                Text("Work your teacher hasn't graded yet never counts against you.")
            }
        }
    }

    private func place(_ c: Classroom.WorkComment, _ w: Classroom.StudentWork) -> String {
        guard let file = c.file else { return "The whole piece" }
        let name = (w.work.files + w.earlier.flatMap(\.files)).first { $0.id == file }?.name ?? "An earlier file"
        return c.page.map { "\(name), page \($0)" } ?? name
    }

    @ViewBuilder private func turnedIn(_ t: Classroom.Try, _ w: Classroom.StudentWork, title: LocalizedStringKey) -> some View {
        Section(title) {
            Text(t.turnedInWords).font(.footnote).foregroundStyle(.secondary)
            if let both = t.saidWords { Text(both).font(.footnote).foregroundStyle(.secondary) }
            if let said = t.note { LERow(title: "Your note", detail: said) }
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
            keptAt = nil
        } catch where Outbox.isOffline(error) && kept.copies?.school?.detail(id) != nil {
            if let school = kept.copies?.school, let copy = school.detail(id) {
                mine = FamilyApp.MyWork(json: copy)
                keptAt = school.keptAt
                problem = nil
            }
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
    let title: String
    let start: Classroom.Try
    /// What the school had when this was read, and what this phone kept since.
    let seen: String?
    let kept: ClassOffline.Unsent?
    let done: (String) -> Void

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
    /// Photos and files with no signal to go by yet, and when the school last saved this work.
    @State private var onPhone: [ClassOffline.LocalFile] = []
    @State private var lastSeen: String?

    var body: some View {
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
            // What this phone kept is the newer of the two: the school's was not changed since
            words = kept?.body ?? start.body ?? ""
            note = kept?.note ?? start.note ?? ""
            files = kept?.files ?? start.files
            links = kept?.classLinks ?? start.links
            onPhone = kept?.localFiles ?? []
            lastSeen = kept?.seen ?? seen
            started = true
            if kept != nil { saved = LocalizedStringKey(ClassOffline.keptWords) }
        }
        .onChange(of: words) { old, new in if old != new { soon() } }
        .onChange(of: note) { _, _ in soon() }
        .onChange(of: files) { _, _ in soon() }
        .onChange(of: links) { _, _ in soon() }
        .onChange(of: onPhone) { _, _ in soon() }
        .onChange(of: scenePhase) { _, phase in if phase == .background { flush() } }
        .onDisappear { flush() }
        CLGather(classID: "", assignment: assignment, files: $files, links: $links, busy: $busy, waiting: $onPhone)
        Section {
            if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            Button { confirming = true } label: {
                if working { ProgressView() } else { Text("Turn it in").fontWeight(.semibold) }
            }
            .disabled(working || busy)
            .confirmationDialog("Turn this in?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Turn it in") { Task { await turnIn() } }
                Button("Not now", role: .cancel) {}
            } message: {
                Text("Your teacher sees it then. You can take it back until it is graded.")
            }
        }
    }

    private var args: JSONValue { FamilyApp.workArgs(assignment, body: words, files: files, links: links, note: note) }

    private var changed: Bool { kept != nil || !onPhone.isEmpty || words != (start.body ?? "") || note != (start.note ?? "") || files != start.files || links != start.links }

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
        guard !working else { return }
        do {
            let reply = try await leCall(.save_draft, args)
            if let refused = LearningScreens.refusal(reply) {
                saved = "Not saved: \(refused)"
                return
            }
            lastSeen = reply["saved_at"]?.string ?? lastSeen
            if onPhone.isEmpty {
                SchoolStore.shared.drop(assignment)
                saved = "Saved. Not turned in yet."
            } else {
                // The words are with the school; a photo is not, so the copy here stays
                keepHere()
            }
        } catch where Outbox.isOffline(error) {
            keepHere()
        } catch {
            saved = "Not saved: \(Assistant.message(error))"
        }
    }

    /// Keeps it on this phone, and says exactly that.
    @discardableResult private func keepHere(pressed: Bool = false) -> Bool {
        let work = ClassOffline.Unsent(assignment: assignment, title: title, body: words, note: note, files: files, links: links, localFiles: onPhone,
                                       seen: lastSeen, pressedAt: pressed ? Date() : nil)
        let ok = SchoolStore.shared.put(work)
        saved = ok ? LocalizedStringKey(ClassOffline.keptWords) : "There is no signal, and this phone could not keep your work. Leave this page open."
        return ok
    }

    private func turnIn() async {
        waiting?.cancel()
        waiting = nil
        working = true
        defer { working = false }
        // A photo that is only on this phone goes with the work, by the way that waits for a signal
        if !onPhone.isEmpty {
            guard keepHere(pressed: true) else { return }
            await SchoolStore.shared.sendAll()
            if let words = SchoolStore.shared.said, SchoolStore.shared.unsent(assignment) == nil {
                SchoolStore.shared.said = nil
                done(words)
            }
            return
        }
        do {
            let reply = try await leCall(.submit_work, args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            SchoolStore.shared.drop(assignment)
            done(FamilyApp.turnedInWords(reply))
        } catch where Outbox.isOffline(error) {
            keepHere(pressed: true)
        } catch {
            problem = "\(Assistant.message(error)) Your work is still here."
        }
    }
}

/// Work this phone kept: not turned in yet, or not taken, with why. Nothing is thrown away unless the student says so.
private struct StudentKeptSection: View {
    let waiting: ClassOffline.Unsent
    let theirs: String?
    let canTurnIn: Bool
    let done: (String) -> Void
    @State private var working = false
    @State private var throwing = false
    @State private var kept = SchoolStore.shared

    private var choice: Bool { waiting.why == "changed" || (waiting.refused == nil && waiting.pressedAt == nil) }

    var body: some View {
        Section {
            Label(LocalizedStringKey(ClassOffline.keptWords), systemImage: "iphone").fontWeight(.semibold).foregroundStyle(Color.orange)
            if let why = waiting.refused {
                Text(why)
            } else if let pressed = waiting.pressedAt {
                Text("You pressed Turn it in \(pressed.formatted(date: .abbreviated, time: .shortened)). It goes in by itself when there is a signal and this app is open. The time you pressed goes with it.")
            } else {
                Text("You changed this work somewhere else after you wrote it here. Look at both, then choose.")
            }
            if !waiting.body.isEmpty {
                DisclosureGroup("What you wrote here") { CLRichText(text: waiting.body) }
            }
            ForEach(waiting.localFiles) { file in LERow(title: file.name, detail: file.asFile.detailWords) }
            CLFiles(files: waiting.files, links: waiting.classLinks)
            if choice, let other = waiting.theirs ?? theirs, !other.isEmpty {
                DisclosureGroup("What your school has") { CLRichText(text: other) }
            }
            if waiting.pressedAt != nil {
                Button { Task { await send() } } label: {
                    if working { ProgressView() } else { Text(waiting.why == "changed" ? "Turn in this one" : waiting.refused == nil ? "Send it now" : "Try again").fontWeight(.semibold) }
                }
                .disabled(working)
            }
            if canTurnIn {
                Button("Go on writing with this one") { goOn() }.disabled(working)
            }
            Button("Throw this copy away", role: .destructive) { throwing = true }
                .disabled(working)
                .confirmationDialog("Throw this copy away?", isPresented: $throwing, titleVisibility: .visible) {
                    Button("Throw it away", role: .destructive) { kept.drop(waiting.assignment) }
                    Button("Keep it", role: .cancel) {}
                } message: {
                    Text("What you wrote here is deleted. What your school already has stays.")
                }
        } header: {
            Text("On this phone")
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        let words = await kept.send(waiting, anyway: waiting.why == "changed")
        if let words, !words.isEmpty { done(words) }
    }

    /// Back to writing, with these words. Choosing them counts as having seen the other copy.
    private func goOn() {
        var open = waiting
        open.pressedAt = nil
        open.refused = nil
        open.why = nil
        open.theirs = nil
        open.seen = "9999-12-31T00:00:00"
        _ = kept.put(open)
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
                if let note { Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                if let paper {
                    taking(paper)
                } else if let quiz, quiz.allowed {
                    about(quiz)
                } else if let quiz {
                    LEClosed(text: quiz.reason ?? "This quiz isn't open to you.")
                } else if problem == nil {
                    Section { ProgressView("Loading") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(quiz?.title ?? "Quiz")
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
            Text(q.headerWords).foregroundStyle(.secondary)
            if q.instructions != nil { CLRichText(text: q.instructions) }
            ForEach(q.rules, id: \.self) { Label($0, systemImage: "info.circle").font(.footnote) }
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
                Text(why)
            }
        }
        if let score = q.score {
            Section("Grade") {
                Text(q.points.map { "\(LearningScreens.figure(score)) of \(LearningScreens.figure($0))" } ?? LearningScreens.figure(score)).font(.headline)
                if let late = q.lateWords { Text(late).font(.footnote).foregroundStyle(.secondary) }
                if let feedback = q.feedback { Text(feedback) }
            }
        }
        ForEach(q.past) { past in
            Section("Try \(past.number)") {
                Text(past.words).font(.footnote).foregroundStyle(.secondary)
                if !past.questions.isEmpty {
                    DisclosureGroup("See your answers and the key") {
                        ForEach(Array(past.questions.enumerated()), id: \.element.id) { i, k in
                            QZMarked(number: i + 1, question: k, answer: past.answers[k.id])
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func taking(_ t: FamilyApp.QuizTry) -> some View {
        ForEach(Array(t.questions.enumerated()), id: \.element.id) { i, k in
            Section {
                CLRichText(text: k.shownPrompt)
                CLFiles(files: k.files)
                QZAnswer(question: k, answer: Binding(get: { answers[k.id] }, set: { given in
                    answers[k.id] = given
                    unsaved.insert(k.id)
                    soon()
                }))
            } header: {
                Text("Question \(i + 1) · \(k.pointsWords)")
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
                Text(none.isEmpty ? "Every question has an answer." : "You haven't answered \(none.count == 1 ? "question" : "questions") \(none.map(String.init).joined(separator: ", ")).")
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
        } catch where Outbox.isOffline(error) && quiz == nil {
            problem = String(localized: "A quiz can't be taken without a signal. Its clock and its questions stay with your school.")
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
