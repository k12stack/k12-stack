import K12StackCore
import SwiftUI

// Forms any department makes (0376), as the website's app/forms.js shows them. Fill in what was sent to you, approve what waits
// for you, make a form, and read who answered. Each screen reads one server function, which returns only what this person may
// see, and every change goes through the website's own function, which checks again who may. Families answer in the family
// portal. A student's answers are read here and never downloaded.

private func formProblem(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
}

private func formDone(_ text: String) -> some View {
    Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
}

private func formTime(_ date: Date?) -> String {
    date?.formatted(date: .abbreviated, time: .shortened) ?? ""
}

/// Runs one of the website's functions and says how it went.
@MainActor private func formDo(_ call: ServerCall, _ args: JSONValue, _ words: String) async -> (ok: Bool, words: String) {
    do {
        return CampusScreens.outcome(try await Backend.shared.call(call, args), words)
    } catch {
        return (false, Assistant.message(error))
    }
}

/// What a to-do opens: a form to fill in, an answer to approve, or a form to approve before it goes out.
struct FormOpenView: View {
    let open: DistrictForms.Open

    var body: some View {
        switch open {
        case let .fill(id): FormFillView(id: id)
        case let .answer(id): FormAnswerView(id: id)
        case let .version(id): FormVersionView(id: id)
        }
    }
}

// MARK: - The first screen

struct FormsView: View {
    @State private var home: DistrictForms.Home?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { formProblem(problem) }
                }
                if let home, home.allowed {
                    waiting(home)
                    fill(home)
                    sent(home)
                    departments(home)
                } else if let home {
                    Section { Text(home.reason ?? "Forms are for district staff.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Loading your forms") }
                }
            }
        }
        .glassList()
        .navigationTitle("Forms")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onAppear { if home != nil { Task { await load() } } }
    }

    @ViewBuilder private func waiting(_ home: DistrictForms.Home) -> some View {
        if !home.decide.isEmpty || !home.approve.isEmpty {
            Section("Waiting for you") {
                ForEach(home.decide) { answer in
                    NavigationLink {
                        FormAnswerView(id: answer.id)
                    } label: {
                        row("Approve an answer: \(answer.title)", "From \(answer.from)")
                    }
                }
                ForEach(home.approve) { form in
                    NavigationLink {
                        FormVersionView(id: form.version)
                    } label: {
                        row("Approve a form: \(form.title)", form.flags > 0 ? "\(form.unitName). Asks for private facts" : form.unitName)
                    }
                }
            }
        }
    }

    @ViewBuilder private func fill(_ home: DistrictForms.Home) -> some View {
        Section("For you to fill in") {
            if home.fill.isEmpty {
                Text("Nobody has sent you a form.").foregroundStyle(.secondary)
            }
            ForEach(home.fill) { form in
                NavigationLink {
                    FormFillView(id: form.form)
                } label: {
                    row(form.title, "\(form.unitName). \(form.mineWords)")
                }
            }
        }
    }

    @ViewBuilder private func sent(_ home: DistrictForms.Home) -> some View {
        if !home.sent.isEmpty {
            Section("What you sent") {
                ForEach(home.sent) { answer in
                    NavigationLink {
                        if answer.needsFix {
                            FormFillView(id: answer.form, replaces: answer.id)
                        } else {
                            FormAnswerView(id: answer.id)
                        }
                    } label: {
                        row(answer.title, "\(formTime(answer.at)). \(answer.words)")
                    }
                }
            }
        }
    }

    @ViewBuilder private func departments(_ home: DistrictForms.Home) -> some View {
        if !home.build.isEmpty || !home.forms.isEmpty {
            Section {
                ForEach(home.forms) { form in
                    NavigationLink {
                        FormVersionView(id: form.version)
                    } label: {
                        row(form.title, "\(form.unitName), version \(form.number). \(form.state)")
                    }
                }
                ForEach(home.build) { unit in
                    NavigationLink {
                        FormBuildView(unit: unit, version: nil)
                    } label: {
                        Label("New form for \(unit.name)", systemImage: "plus")
                    }
                }
            } header: {
                Text("Forms your departments send")
            } footer: {
                Text("A second person in the department approves a form before it goes out.")
            }
        }
    }

    private func row(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).fontWeight(.semibold)
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        do {
            home = DistrictForms.Home(json: try await Backend.shared.call(.forms_home, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Filling one in

struct FormFillView: View {
    let id: String
    var replaces: String?

    @Environment(AppModel.self) private var model
    @State private var form: DistrictForms.ToFill?
    @State private var answers: [String: String] = [:]
    @State private var files: [String: PickedDocument] = [:]
    @State private var says = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Form {
            if let done {
                Section { formDone(done) }
            } else if let form, form.allowed {
                about(form)
                if form.open {
                    questions(form)
                    sendSection(form)
                }
            } else if let form {
                Section { Text(form.reason ?? "That form isn't for you.").foregroundStyle(.secondary) }
            } else if problem == nil {
                Section { ProgressView("Opening the form") }
            }
            if let problem {
                Section { formProblem(problem) }
            }
        }
        .navigationTitle(form?.title ?? "Form")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func about(_ form: DistrictForms.ToFill) -> some View {
        Section {
            Text("From \(form.unit)")
            if let closes = form.closes {
                Text("Answer by \(PlainDay.words(closes))")
            }
            if let intro = form.intro {
                Text(intro)
            }
            if !form.open {
                Text("This form is closed.").foregroundStyle(.secondary)
            }
            if !form.many, let at = form.lastAt {
                Text("You answered \(formTime(at)). Answer again only to change it. Both answers are kept.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if form.lastStatus == "Sent back", let note = form.lastNote {
                Text("Sent back: \(note)")
            }
        }
        if form.open, let consent = form.consent {
            Section {
                Text(consent).fontWeight(.semibold)
                Picker("Your answer", selection: $says) {
                    Text("Choose").tag("")
                    Text("Yes").tag("yes")
                    Text("No").tag("no")
                }
            } footer: {
                Text("This is a record of your answer, not a signature.")
            }
        }
    }

    @ViewBuilder private func questions(_ form: DistrictForms.ToFill) -> some View {
        if !(form.consent != nil && says == "no") {
            let on = DistrictForms.showing(form.parts, answers)
            ForEach(form.parts) { part in
                Section(part.title) {
                    if !part.help.isEmpty {
                        Text(part.help).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(part.questions.filter { on.contains($0.id) && $0.kind != "file" }) { question in
                        FormQuestionRow(question: question, answer: answer(question.id))
                    }
                }
            }
            ForEach(form.parts.flatMap(\.questions).filter { on.contains($0.id) && $0.kind == "file" }) { question in
                DocumentPickerSection(title: LocalizedStringKey(question.label), document: file(question.id), office: true) { _ in }
            }
        }
    }

    private func answer(_ id: String) -> Binding<String> {
        Binding(get: { answers[id] ?? "" }, set: { answers[id] = $0 })
    }

    private func file(_ id: String) -> Binding<PickedDocument?> {
        Binding(get: { files[id] }, set: { files[id] = $0 })
    }

    private func sendSection(_ form: DistrictForms.ToFill) -> some View {
        Section {
            Button(working ? "Sending" : "Send") { Task { await deliver(form) } }
                .disabled(working)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let route = form.routeWords {
                    Text(route)
                }
                if form.isPrivate {
                    Text("Some of these questions are private. Your answers are stored locked, and each time someone opens them it is recorded.")
                }
            }
        }
    }

    private func load() async {
        guard form == nil else { return }
        do {
            form = DistrictForms.ToFill(json: try await Backend.shared.call(.form_to_answer, .object(["p_form": .string(id)])))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func deliver(_ form: DistrictForms.ToFill) async {
        let no = form.consent != nil && says == "no"
        if form.consent != nil, says.isEmpty {
            problem = "Say yes or no first."
            return
        }
        if !no, let gap = DistrictForms.missing(form.parts, answers, files: Set(files.keys)) {
            problem = gap
            return
        }
        working = true
        problem = nil
        defer { working = false }
        do {
            var stored: [String: JSONValue] = [:]
            if !no {
                let on = DistrictForms.showing(form.parts, answers)
                for (key, document) in files where on.contains(key) {
                    stored[key] = DistrictForms.file(try await model.storeDocument(document), name: document.name)
                }
            }
            let yes: Bool? = form.consent == nil ? nil : !no
            let reply = try await Backend.shared.call(.send_form_answer, form.args(answers, files: stored, says: yes, replaces: replaces))
            let result = CampusScreens.outcome(reply, DistrictForms.sentWords(reply))
            if result.ok { done = result.words } else { problem = result.words }
        } catch UploadProblem.said(let words) {
            problem = words
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One question: its words, its help, and a field of its own kind.
private struct FormQuestionRow: View {
    let question: DistrictForms.Question
    @Binding var answer: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(question.required ? "\(question.label) (required)" : question.label)
            if !question.help.isEmpty {
                Text(question.help).font(.footnote).foregroundStyle(.secondary)
            }
            field
        }
    }

    @ViewBuilder private var field: some View {
        switch question.kind {
        case "yesno", "choice":
            Picker(question.label, selection: $answer) {
                Text("Choose").tag("")
                ForEach(question.answers, id: \.self) { choice in
                    Text(choice).tag(choice)
                }
            }
            .labelsHidden()
        case "date":
            FormDayField(label: question.label, day: $answer)
        case "number":
            TextField("Number", text: $answer)
                .keyboardType(.decimalPad)
                .accessibilityLabel(question.label)
        case "long":
            TextField("Your answer", text: $answer, axis: .vertical)
                .lineLimit(3...10)
                .accessibilityLabel(question.label)
        default:
            TextField("Your answer", text: $answer)
                .accessibilityLabel(question.label)
        }
    }
}

/// A day that may be left empty, kept as the server takes it ("2026-12-21").
private struct FormDayField: View {
    let label: String
    @Binding var day: String
    @State private var picked = Date()

    var body: some View {
        if day.isEmpty {
            Button("Choose a day") { day = CampusScreens.isoDay(picked) }
                .accessibilityLabel("Choose a day for \(label)")
        } else {
            HStack {
                DatePicker(label, selection: $picked, displayedComponents: .date)
                    .labelsHidden()
                    .onAppear { picked = DistrictForms.date(day) ?? picked }
                    .onChange(of: picked) { _, new in day = CampusScreens.isoDay(new) }
                Text(PlainDay.words(day)).foregroundStyle(.secondary)
                Spacer()
                Button("Clear") { day = "" }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear the day for \(label)")
            }
        }
    }
}

// MARK: - One answer

struct FormAnswerView: View {
    let id: String

    @State private var answer: DistrictForms.Answer?
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        List {
            GlassRows {
                if let done {
                    Section { formDone(done) }
                }
                if let problem {
                    Section { formProblem(problem) }
                }
                if let answer, answer.allowed {
                    about(answer)
                    steps(answer)
                    if answer.mayDecide, done == nil {
                        decision(answer)
                    }
                } else if let answer {
                    Section { Text(answer.reason ?? "That answer isn't yours to read.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Opening the answer") }
                }
            }
        }
        .glassList()
        .navigationTitle(answer?.title ?? "Answer")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func about(_ answer: DistrictForms.Answer) -> some View {
        Section {
            LabeledContent("From", value: answer.from)
            if let student = answer.student {
                LabeledContent("Student", value: student)
            }
            LabeledContent("Sent", value: formTime(answer.at))
            LabeledContent("Status", value: answer.status)
            if let consent = answer.consent {
                LabeledContent(consent, value: answer.says == true ? "Yes" : "No")
            }
            if let who = answer.enteredBy {
                LabeledContent(answer.how, value: "entered by \(who)")
            }
        } footer: {
            if answer.student != nil {
                Text("Opening this was logged.")
            }
        }
        if !answer.lines.isEmpty {
            Section("The answer") {
                ForEach(answer.lines) { line in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(line.isPrivate ? "\(line.label) (private)" : line.label).font(.footnote).foregroundStyle(.secondary)
                        Text(line.value)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder private func steps(_ answer: DistrictForms.Answer) -> some View {
        if !answer.steps.isEmpty {
            Section("Approval") {
                ForEach(answer.steps) { step in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(step.person): \(step.status)")
                        Text(step.role).font(.footnote).foregroundStyle(.secondary)
                        if let note = step.note {
                            Text(note).font(.footnote)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if !answer.earlier.isEmpty {
            Section("Earlier answers") {
                ForEach(answer.earlier) { old in
                    NavigationLink("\(formTime(old.at)). \(old.status)") { FormAnswerView(id: old.id) }
                }
            }
        }
    }

    private func decision(_ answer: DistrictForms.Answer) -> some View {
        Section {
            TextField("A note. Needed when you send it back", text: $note, axis: .vertical)
            Button("Approve") { Task { await decide(answer, approve: true) } }
                .disabled(working)
            Button("Send back") { Task { await decide(answer, approve: false) } }
                .disabled(working || DistrictForms.decideAnswerArgs(answer.id, approve: false, note: note) == nil)
        } header: {
            Text("Your decision")
        }
    }

    private func load() async {
        do {
            answer = DistrictForms.Answer(json: try await Backend.shared.call(.form_answer, .object(["p_answer": .string(id)])))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func decide(_ answer: DistrictForms.Answer, approve: Bool) async {
        guard let args = DistrictForms.decideAnswerArgs(answer.id, approve: approve, note: note) else { return }
        working = true
        defer { working = false }
        let result = await formDo(.decide_form_answer, args, approve ? "Approved." : "Sent back.")
        if result.ok {
            done = result.words
            problem = nil
            await load()
        } else {
            problem = result.words
        }
    }
}

// MARK: - A version

struct FormVersionView: View {
    let id: String

    @State private var version: DistrictForms.Version?
    @State private var note = ""
    @State private var readFlags = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        List {
            GlassRows {
                if let done {
                    Section { formDone(done) }
                }
                if let problem {
                    Section { formProblem(problem) }
                }
                if let version, version.allowed {
                    about(version)
                    ForEach(version.parts) { part in
                        questions(part, version)
                    }
                    if version.mayDecide {
                        decision(version)
                    }
                    actions(version)
                } else if let version {
                    Section { Text(version.reason ?? "That form belongs to another department.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Opening the form") }
                }
            }
        }
        .glassList()
        .navigationTitle(version?.title ?? "Form")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .onAppear { if version != nil { Task { await load() } } }
    }

    @ViewBuilder private func about(_ version: DistrictForms.Version) -> some View {
        Section {
            LabeledContent("From", value: version.unitName)
            LabeledContent("Version", value: "\(version.number), written by \(version.by)")
            LabeledContent("Status", value: version.state)
            LabeledContent("Who answers", value: version.toWords)
            LabeledContent("Open", value: version.datesWords)
            LabeledContent("After an answer", value: version.routeWords)
            if let note = version.note, version.status == "Sent back" {
                Text("Sent back: \(note)")
            }
        } footer: {
            if let who = version.approvedBy {
                Text("Approved by \(who) and sealed. A change starts a new version.")
            }
        }
        if !version.intro.isEmpty || !version.consent.isEmpty {
            Section("What people see") {
                if !version.intro.isEmpty {
                    Text(version.intro)
                }
                if !version.consent.isEmpty {
                    Text("\(version.consent) Yes or no").fontWeight(.semibold)
                }
            }
        }
    }

    private func questions(_ part: DistrictForms.Part, _ version: DistrictForms.Version) -> some View {
        Section(part.title.isEmpty ? "Questions" : part.title) {
            ForEach(part.questions) { question in
                VStack(alignment: .leading, spacing: 3) {
                    Text(question.required ? "\(question.label) (required)" : question.label)
                    Text(detail(question, version)).font(.footnote).foregroundStyle(.secondary)
                    if let why = version.flags[question.id] {
                        Label("Private: \(why.lowercased())", systemImage: "lock.fill").font(.footnote).foregroundStyle(Color.orange)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func detail(_ question: DistrictForms.Question, _ version: DistrictForms.Version) -> String {
        var words = DistrictForms.kindWords(question.kind)
        if !question.choices.isEmpty { words += ": " + question.choices.joined(separator: ", ") }
        if !question.after.isEmpty {
            let other = version.parts.flatMap(\.questions).first { $0.id == question.after }?.label ?? "another question"
            words += ". Shows only when \"\(other)\" is \(question.equals)"
        }
        return words
    }

    private func decision(_ version: DistrictForms.Version) -> some View {
        Section {
            if !version.flags.isEmpty {
                Toggle("I read the private questions, and this form needs them", isOn: $readFlags)
            }
            TextField("A note. Needed when you send it back", text: $note, axis: .vertical)
            Button("Approve and send it out") { Task { await decide(version, approve: true) } }
                .disabled(working || version.decideArgs(approve: true, note: note, readFlags: readFlags) == nil)
            Button("Send back") { Task { await decide(version, approve: false) } }
                .disabled(working || version.decideArgs(approve: false, note: note, readFlags: readFlags) == nil)
        } header: {
            Text("Your decision")
        }
    }

    @ViewBuilder private func actions(_ version: DistrictForms.Version) -> some View {
        if version.mayChange || version.status == "Approved" {
            Section {
                if version.status == "Approved" {
                    NavigationLink("Who answered") { FormResultsView(id: version.form) }
                }
                if version.maySend {
                    Button("Send for approval") { Task { await submit(version) } }
                        .disabled(working)
                }
                if version.mayChange {
                    NavigationLink(version.status == "Approved" ? "Start a new version" : "Change it") {
                        FormBuildView(unit: DistrictForms.Place(id: version.unit, name: version.unitName), version: version)
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            version = DistrictForms.Version(json: try await Backend.shared.call(.form_version, .object(["p_version": .string(id)])))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func submit(_ version: DistrictForms.Version) async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.submit_form, .object(["p_version": .string(version.version)]))
            let result = CampusScreens.outcome(reply, DistrictForms.submittedWords(reply))
            if result.ok {
                done = result.words
                problem = nil
                await load()
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func decide(_ version: DistrictForms.Version, approve: Bool) async {
        guard let args = version.decideArgs(approve: approve, note: note, readFlags: readFlags) else { return }
        await run(.decide_form, args, approve ? "Approved. It is on its way." : "Sent back.")
    }

    private func run(_ call: ServerCall, _ args: JSONValue, _ words: String) async {
        working = true
        defer { working = false }
        let result = await formDo(call, args, words)
        if result.ok {
            done = result.words
            problem = nil
            await load()
        } else {
            problem = result.words
        }
    }
}

// MARK: - Who answered

struct FormResultsView: View {
    let id: String

    @State private var results: DistrictForms.Results?
    @State private var problem: String?
    @State private var note: String?
    @State private var closing = false

    var body: some View {
        List {
            GlassRows {
                if let note {
                    Section { formDone(note) }
                }
                if let problem {
                    Section { formProblem(problem) }
                }
                if let results, results.allowed {
                    families(results)
                    staff(results)
                    run(results)
                } else if let results {
                    Section { Text(results.reason ?? "Those answers belong to another department.").foregroundStyle(.secondary) }
                } else if problem == nil {
                    Section { ProgressView("Counting the answers") }
                }
            }
        }
        .glassList()
        .navigationTitle(results?.title ?? "Who answered")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Close the form?", isPresented: $closing, titleVisibility: .visible) {
            Button("Close it") { Task { await act(.close_form, "Closed.") } }
        } message: {
            Text("Nobody can answer after this. A family can still take back a yes. The answers stay.")
        }
    }

    @ViewBuilder private func families(_ results: DistrictForms.Results) -> some View {
        if results.forFamilies {
            Section {
                number("Students asked about", results.asked, "asked", results)
                number("Answered", results.answered, "answered", results)
                if !results.many {
                    number("No answer", results.asked - results.answered, "No answer", results)
                }
                if results.consent, let yes = results.yes, let no = results.no, let mixed = results.mixed {
                    number("Yes", yes, "Yes", results)
                    number("No", no, "No", results)
                    number("Two adults, two answers", mixed, "Two answers", results)
                }
            } header: {
                Text("Families")
            } footer: {
                Text(footer(results))
            }
        }
    }

    private func footer(_ results: DistrictForms.Results) -> String {
        var words = ["Student answers are read here and not downloaded."]
        if results.countsHidden { words.append("How families chose shows once \(results.smallGroup) have answered, so nobody can be picked out.") }
        if results.hiddenNames > 0 { words.append("\(results.hiddenNames) counted without a name, because their records aren't part of your work.") }
        return words.joined(separator: " ")
    }

    /// A count that opens the students behind it, when this person may see them.
    @ViewBuilder private func number(_ label: String, _ count: Int, _ which: String, _ results: DistrictForms.Results) -> some View {
        if results.students.isEmpty {
            LabeledContent(label, value: "\(count)")
        } else {
            NavigationLink {
                FormStudentsView(form: id, title: label, students: results.students(which), mayEnter: results.consent && results.isOpen)
            } label: {
                LabeledContent(label, value: "\(count)")
            }
        }
    }

    @ViewBuilder private func staff(_ results: DistrictForms.Results) -> some View {
        if results.forStaff {
            Section("Staff: \(results.staffAnswered) of \(results.staffAsked) answered") {
                ForEach(results.staff) { person in
                    if let answer = person.answer {
                        NavigationLink {
                            FormAnswerView(id: answer)
                        } label: {
                            staffRow(person)
                        }
                    } else {
                        staffRow(person)
                    }
                }
            }
        }
    }

    private func staffRow(_ person: DistrictForms.Person) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(person.name).fontWeight(.semibold)
            Text([person.title, person.words].filter { !$0.isEmpty }.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func run(_ results: DistrictForms.Results) -> some View {
        if results.mayRun, results.isOpen {
            Section {
                if !results.many {
                    Button("Remind who hasn't answered") { Task { await act(.remind_form, "Reminders sent.") } }
                }
                Button("Close the form") { closing = true }
            }
        }
    }

    private func load() async {
        do {
            results = DistrictForms.Results(json: try await Backend.shared.call(.form_answers_list, .object(["p_form": .string(id)])))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func act(_ call: ServerCall, _ words: String) async {
        let result = await formDo(call, .object(["p_form": .string(id)]), words)
        if result.ok {
            note = result.words
            problem = nil
            await load()
        } else {
            problem = result.words
        }
    }
}

private struct FormStudentsView: View {
    let form: String
    let title: String
    let students: [DistrictForms.Student]
    let mayEnter: Bool

    var body: some View {
        List {
            GlassRows {
                if students.isEmpty {
                    Section { Text("Nobody here.").foregroundStyle(.secondary) }
                }
                ForEach(students) { student in
                    Section {
                        LabeledContent("Grade \(student.grade)", value: student.state)
                        if student.checkOrders {
                            Label("A court order is on file: check it", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                        }
                        ForEach(student.said) { said in
                            NavigationLink(said.words) { FormAnswerView(id: said.id) }
                        }
                        if mayEnter {
                            NavigationLink("Enter a paper answer") { FormPaperView(form: form, student: student) }
                        }
                    } header: {
                        Text(student.name)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// An answer that came in on paper, for a family that doesn't use the portal.
private struct FormPaperView: View {
    let form: String
    let student: DistrictForms.Student

    @State private var adults: [DistrictForms.Place]?
    @State private var adult = ""
    @State private var says = true
    @State private var how = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Form {
            if let done {
                Section { formDone(done) }
            } else if let adults {
                if adults.isEmpty {
                    Section { Text("No adult on file may answer for this student. Check the student's adults and orders.") }
                } else {
                    entry(adults)
                }
            } else if problem == nil {
                Section { ProgressView("Looking up the adults") }
            }
            if let problem {
                Section { formProblem(problem) }
            }
        }
        .navigationTitle(student.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func entry(_ adults: [DistrictForms.Place]) -> some View {
        Section {
            Picker("Who signed", selection: $adult) {
                Text("Choose one").tag("")
                ForEach(adults) { person in
                    Text(person.name).tag(person.id)
                }
            }
            Picker("What it says", selection: $says) {
                Text("Yes").tag(true)
                Text("No").tag(false)
            }
            TextField("How it came in, such as a signed slip and its date", text: $how, axis: .vertical)
            Button("Record it") { Task { await record() } }
                .disabled(working || args == nil)
        } footer: {
            Text("Your name is kept with it. Keep the paper.")
        }
    }

    private var args: JSONValue? {
        DistrictForms.paperArgs(form: form, student: student.id, adult: adult, says: says, how: how)
    }

    private func load() async {
        do {
            let reply = try await Backend.shared.call(.form_adults, .object(["p_form": .string(form), "p_student": .string(student.id)]))
            let result = CampusScreens.outcome(reply, "")
            if result.ok { adults = DistrictForms.adults(reply) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func record() async {
        guard let args else { return }
        working = true
        defer { working = false }
        let result = await formDo(.record_paper_answer, args, "Recorded.")
        if result.ok {
            done = result.words
            problem = nil
        } else {
            problem = result.words
        }
    }
}

// MARK: - Making one

struct FormBuildView: View {
    let unit: DistrictForms.Place
    let version: DistrictForms.Version?

    @State private var choices: DistrictForms.Choices?
    @State private var draft: DistrictForms.Draft?
    @State private var working = false
    @State private var problem: String?
    @State private var saved: String?

    var body: some View {
        Form {
            if let saved {
                Section {
                    formDone("Saved. Read it, then send it for approval.")
                    NavigationLink("Read it") { FormVersionView(id: saved) }
                }
            } else if let choices, choices.allowed, let bound = Binding($draft) {
                FormBuildFields(draft: bound, choices: choices)
                Section {
                    Button(working ? "Saving" : "Save the draft") { Task { await save() } }
                        .disabled(working || draft?.args == nil)
                } footer: {
                    Text("A form never collects a Social Security number, a bank account, a card or a password. Questions about health, immigration and other private facts are marked for the person who approves the form.")
                }
            } else if let choices {
                Section { Text(choices.reason ?? "Making forms for that department isn't part of your role.").foregroundStyle(.secondary) }
            } else if problem == nil {
                Section { ProgressView("Getting ready") }
            }
            if let problem {
                Section { formProblem(problem) }
            }
        }
        .navigationTitle(version == nil ? "New form" : "Change the form")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        guard choices == nil else { return }
        do {
            let got = DistrictForms.Choices(json: try await Backend.shared.call(.form_choices, .object(["p_unit": .string(unit.id)])))
            draft = version.map { DistrictForms.Draft($0) } ?? DistrictForms.Draft(unit: unit.id, choices: got)
            choices = got
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save() async {
        guard let args = draft?.args else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.save_form, args)
            let result = CampusScreens.outcome(reply, "")
            if result.ok {
                saved = reply["version"]?.string
                problem = nil
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct FormBuildFields: View {
    @Binding var draft: DistrictForms.Draft
    let choices: DistrictForms.Choices

    var body: some View {
        about
        who
        if draft.forStaff { staff }
        if draft.forFamilies { families }
        after
        ForEach($draft.parts) { $part in
            Section {
                TextField("Section title", text: $part.title)
                ForEach($part.questions) { $question in
                    FormQuestionEditor(question: $question, before: draft.before(question.id), files: !draft.forFamilies) { draft.remove(question.id) }
                }
                Button("Add a question") {
                    if let at = draft.parts.firstIndex(where: { $0.id == part.id }) { draft.addQuestion(to: at) }
                }
            } header: {
                Text("Questions")
            }
        }
        Section {
            Button("Add a section") { draft.addPart() }
        }
    }

    private var about: some View {
        Section {
            TextField("Title", text: $draft.title, axis: .vertical)
            TextField("What people should know first", text: $draft.intro, axis: .vertical)
                .lineLimit(2...8)
            TextField("A sentence to say yes or no to, if you need permission", text: $draft.consent, axis: .vertical)
        } footer: {
            Text("A yes is a record of the answer, not a signature. When you need a signature, send a PDF under Signatures on the website.")
        }
    }

    private var who: some View {
        Section("Who answers") {
            Picker("Who", selection: $draft.audience) {
                Text("Staff").tag("staff")
                if choices.familiesOn {
                    Text("Families, for one of their children").tag("families")
                    Text("Staff and families").tag("both")
                }
            }
            Picker("How often", selection: $draft.many) {
                Text("One answer each").tag(false)
                Text("As many as they need").tag(true)
            }
            FormEdgeDay(label: "First day", day: $draft.opens)
            FormEdgeDay(label: "Last day", day: $draft.closes)
        }
    }

    private var staff: some View {
        Section("Which staff") {
            Toggle("Everyone on staff", isOn: $draft.everyone)
            if !draft.everyone {
                FormTicks(title: "Departments and campuses", places: choices.units, on: $draft.units)
                FormTicks(title: "Jobs (none means every job there)", places: choices.jobs, on: $draft.jobs)
            }
        }
    }

    private var families: some View {
        Section("Which families") {
            FormTicks(title: "Campuses", places: choices.campuses, on: $draft.campuses)
            if !choices.ownClassesOnly {
                FormTicks(title: "Grades (none means every grade)", places: choices.grades, on: $draft.grades)
            }
            if !choices.classes.isEmpty {
                FormTicks(title: choices.ownClassesOnly ? "Which of your classes" : "Only these classes", places: choices.classes, on: $draft.classes)
            }
        }
    }

    private var after: some View {
        Section {
            role("Who approves an answer first", $draft.first, none: "Nobody has to")
            role("And then", $draft.second, none: "Nobody else")
        } header: {
            Text("After someone answers")
        } footer: {
            Text("Nobody approves their own answer. It goes to the next person up instead.")
        }
    }

    private func role(_ label: String, _ value: Binding<String>, none: String) -> some View {
        Picker(label, selection: value) {
            Text(none).tag("")
            ForEach(DistrictForms.roles.filter { !draft.forFamilies || $0.id != "supervisor" }) { role in
                Text(role.name).tag(role.id)
            }
        }
    }
}

private struct FormQuestionEditor: View {
    @Binding var question: DistrictForms.Question
    let before: [DistrictForms.Question]
    let files: Bool
    let remove: @MainActor () -> Void

    var body: some View {
        DisclosureGroup(question.label.isEmpty ? "New question" : question.label) {
            TextField("The question", text: $question.label, axis: .vertical)
            Picker("Kind of answer", selection: $question.kind) {
                ForEach(DistrictForms.kinds.filter { files || $0.id != "file" }) { kind in
                    Text(kind.name).tag(kind.id)
                }
            }
            Toggle("They must answer it", isOn: $question.required)
            if question.kind == "choice" {
                TextField("The choices, one on each line", text: lines, axis: .vertical)
                    .lineLimit(3...12)
            }
            TextField("Help under the question", text: $question.help, axis: .vertical)
            if !before.isEmpty {
                Picker("Show it", selection: $question.after) {
                    Text("Always").tag("")
                    ForEach(before) { other in
                        Text("Depending on \"\(other.label)\"").tag(other.id)
                    }
                }
                if let other = before.first(where: { $0.id == question.after }) {
                    Picker("Only when the answer is", selection: $question.equals) {
                        Text("Choose one").tag("")
                        ForEach(other.answers, id: \.self) { answer in
                            Text(answer).tag(answer)
                        }
                    }
                }
            }
            Button("Take out this question", role: .destructive) { remove() }
        }
    }

    private var lines: Binding<String> {
        Binding(get: { question.choices.joined(separator: "\n") }, set: { question.choices = $0.components(separatedBy: "\n") })
    }
}

/// A day that may be left empty.
private struct FormEdgeDay: View {
    let label: String
    @Binding var day: String?

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            FormDayField(label: label, day: Binding(get: { day ?? "" }, set: { day = $0.isEmpty ? nil : $0 }))
        }
    }
}

private struct FormTicks: View {
    let title: String
    let places: [DistrictForms.Place]
    @Binding var on: Set<String>

    var body: some View {
        DisclosureGroup("\(title): \(on.count) chosen") {
            ForEach(places) { place in
                Toggle(place.name, isOn: Binding(get: { on.contains(place.id) }, set: { if $0 { on.insert(place.id) } else { on.remove(place.id) } }))
            }
        }
    }
}
