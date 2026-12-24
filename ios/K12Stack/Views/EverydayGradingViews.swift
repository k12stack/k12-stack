import CryptoKit
import K12StackCore
import QuickLook
import SwiftUI

// Everyday grading on the phone (0590 to 0593): choosing who gets a piece of work, who still waits for a step, a voice
// comment, and drawing on a page a student turned in. The website's same screens are in app/class-steps.js,
// app/voice-note.js and app/work-ink.js. Nothing here is given to Siri, Spotlight, a widget or a notification.

// MARK: - Who gets it

/// Everyone in the class, or the students the teacher ticks.
struct CLWhoView: View {
    let assignment: String
    let title: String
    let classID: String
    let finished: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var students: [LearningScreens.Student] = []
    @State private var some = false
    @State private var chosen: Set<String> = []
    @State private var loaded = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            if !loaded, problem == nil { Section { ProgressView("Loading") } }
            if loaded {
                Section {
                    Picker("Who gets it", selection: $some) {
                        Text("Everyone in the class").tag(false)
                        Text("Only the students I choose").tag(true)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } footer: {
                    Text(Classroom.whoHelp)
                }
                if some {
                    Section("Students") {
                        ForEach(students) { s in
                            Toggle(s.name, isOn: Binding(get: { chosen.contains(s.id) }, set: { on in
                                if on { chosen.insert(s.id) } else { chosen.remove(s.id) }
                            }))
                        }
                    }
                }
                Section {
                    Button { Task { await save() } } label: { if working { ProgressView() } else { Text("Save").fontWeight(.semibold) } }
                        .disabled(working || step == nil)
                } footer: {
                    if step == nil { Text("Choose at least one student, or give it to everyone.") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .privacySensitive()
        .task { if !loaded { await load() } }
    }

    private var step: SafetyScreens.Step? { Classroom.whoStep(assignment, only: some ? chosen : nil, of: students) }

    private func load() async {
        do {
            let book = LearningScreens.Gradebook(json: try await leCall(.class_gradebook, .object(["p_class": .string(classID)])))
            guard book.allowed else {
                problem = book.reason
                return
            }
            students = book.students
            if let work = book.assignments.first(where: { $0.id == assignment }), work.onlySome {
                some = true
                chosen = Set(work.chosen)
            }
            loaded = true
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save() async {
        guard let step else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(step.call, step.args)
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            finished(some ? "For \(chosen.count == 1 ? "1 student" : "\(chosen.count) students")." : "For everyone.")
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A piece of work whose students are being chosen, for a sheet.
struct CLWho: Identifiable {
    let id: String
    let title: String
    let classID: String
}

// MARK: - Who still waits

/// One step of a course page, for a sheet.
struct CLStep: Identifiable {
    var item: Classroom.Item?
    var unit: Classroom.Unit?
    let after: Classroom.After
    var id: String { item?.id ?? unit?.id ?? "" }
    var title: String { item?.title ?? unit?.title ?? "" }
}

/// Who still waits for a step. A teacher can let one of them go on, and take it back.
struct CLWaitingView: View {
    let step: CLStep
    @Environment(\.dismiss) private var dismiss
    @State private var turn = 0
    @State private var problem: String?

    var body: some View {
        SafetyPage(step.title, key: "\(turn)", closed: "Only the class's teachers see who is waiting.", load: { () async throws -> Classroom.Waiting? in
            Classroom.Waiting(json: try await leCall(.who_waits, Classroom.waitingArgs(item: step.item, unit: step.unit)))
        }) { w, _ in
            if !w.allowed {
                LEClosed(text: w.reason ?? "Only the class's teachers see who is waiting.")
            } else {
                Section { Text(step.after.words) }
                if let problem { Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) } }
                Section("Still waiting") {
                    if w.waiting.isEmpty { Text("Nobody. It is open to the whole class.").foregroundStyle(.secondary) }
                    ForEach(w.waiting) { s in row(s, "Let them go on", true) }
                }
                if !w.letOn.isEmpty {
                    Section("You let these go on") { ForEach(w.letOn) { s in row(s, "Take it back", false) } }
                }
            }
        }
        .privacySensitive()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
    }

    private func row(_ s: Classroom.Waiter, _ label: LocalizedStringKey, _ yes: Bool) -> some View {
        HStack {
            LERow(title: s.name, detail: s.score.map { "\(LearningScreens.figure($0))%" } ?? "")
            Spacer()
            Button(label) { Task { await run(Classroom.letOnStep(step.after.item, student: s.id, yes)) } }.buttonStyle(.borderless)
        }
    }

    private func run(_ made: SafetyScreens.Step) async {
        do {
            problem = LearningScreens.refusal(try await leCall(made.call, made.args))
        } catch {
            problem = Assistant.message(error)
        }
        turn += 1
    }
}

// MARK: - A voice comment

/// Plays a comment's recording in the phone's own viewer. Shown only on a comment that has one.
struct CLListen: View {
    let comment: Classroom.WorkComment
    @State private var preview: URL?
    @State private var opening = false
    @State private var problem: String?

    var body: some View {
        if let audio = comment.audio {
            VStack(alignment: .leading, spacing: 4) {
                Button { Task { await open(audio) } } label: {
                    Label("Listen, \(FamilyApp.clock(comment.seconds ?? 0))", systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(.borderless)
                .disabled(opening)
                if let problem { Text(schoolWords(problem)).font(.footnote).foregroundStyle(.secondary) }
            }
            .quickLookPreview($preview)
            .onChange(of: preview) { old, new in
                // The copy on the phone lasts only while it is open.
                if new == nil, let old { try? FileManager.default.removeItem(at: old) }
            }
        }
    }

    private func open(_ audio: Classroom.ClassFile) async {
        opening = true
        defer { opening = false }
        do {
            let data = try await Backend.shared.downloadClassFile(audio)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(audio.ext)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            problem = nil
            preview = url
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The work a voice comment is for, for a sheet.
struct CLVoice: Identifiable {
    let work: Classroom.StudentWork
    var id: String { work.studentID }
}

/// Record, listen, and put it on the work with a line of words.
struct CLVoiceView: View {
    let work: Classroom.StudentWork
    let finished: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var recorder = VoiceRecorder()
    @State private var words = ""
    @State private var file = ""
    @State private var visitor = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                if recorder.recording {
                    LabeledContent("Recording", value: FamilyApp.clock(recorder.elapsed)).monospacedDigit()
                    Button { recorder.stop() } label: { Label("Stop", systemImage: "stop.circle.fill") }.foregroundStyle(Color.red)
                } else if let take = recorder.take {
                    LabeledContent("Your recording", value: FamilyApp.clock(take.seconds))
                    Button { recorder.play() } label: { Label("Listen to it", systemImage: "play.circle.fill") }
                    if !visitor { Button("Record it again") { Task { await recorder.start() } } }
                } else if visitor {
                    Button { Task { await sample() } } label: { Label("Use our sample recording", systemImage: "waveform") }
                } else {
                    Button { Task { await recorder.start() } } label: { Label("Record your voice", systemImage: "mic.circle.fill") }
                }
                if let said = recorder.problem ?? problem {
                    Label(said, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                }
            } footer: {
                if visitor { Text("The demo never records you. This is a computer's voice reading made-up words.") } else { Text(Classroom.voiceHelp) }
            }
            Section {
                TextField("The main point in a line", text: $words, axis: .vertical).lineLimit(1...4)
                if !work.work.files.isEmpty {
                    Picker("Where", selection: $file) {
                        Text("The whole piece").tag("")
                        ForEach(work.work.files) { f in Text(f.name).tag(f.id) }
                    }
                }
            }
            Section {
                Button { Task { await send() } } label: { if working { ProgressView() } else { Text("Add it").fontWeight(.semibold) } }
                    .disabled(working || recorder.recording || recorder.take == nil || words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .glassList()
        .navigationTitle("Voice comment for \(work.groupName ?? work.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .privacySensitive()
        .interactiveDismissDisabled(recorder.recording || recorder.take != nil)
        .task { visitor = await Backend.shared.session()?.isAnonymous == true }
        .onDisappear { recorder.discard() }
    }

    private func sample() async {
        let ours = Classroom.ClassFile(id: "sample", name: "Voice comment.wav", ext: "wav", sample: "/app/samples/class-voice-comment.wav")
        do {
            recorder.use(sample: try await Backend.shared.downloadClassFile(ours), seconds: 10)
        } catch {
            recorder.say(Assistant.message(error))
        }
    }

    private func send() async {
        guard let take = recorder.take else { return }
        working = true
        defer { working = false }
        do {
            let sha = WorkOrderPhotos.hex(SHA256.hash(data: take.data)), asg = work.assignment.id
            let place = try await leCall(.voice_comment_path, Classroom.voicePlaceArgs(assignment: asg, student: work.studentID, ext: take.ext, sha256: sha, bytes: take.data.count))
            if let refused = LearningScreens.refusal(place) {
                problem = refused
                return
            }
            guard let path = place["path"]?.string else { throw ServerError.unreadable }
            try await Backend.shared.uploadClassFile(take.data, path: path)
            let reply = try await leCall(.add_voice_comment, Classroom.voiceArgs(assignment: asg, student: work.studentID, path: path, bytes: take.data.count, seconds: take.seconds,
                                                                              words: words.trimmingCharacters(in: .whitespacesAndNewlines), file: file.isEmpty ? nil : file))
            if let refused = LearningScreens.refusal(reply) {
                problem = refused
                return
            }
            finished()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Drawing on a page

/// The teacher's pen and highlighter over a page, wherever the page is shown.
struct CLInk: View {
    let strokes: [Classroom.Stroke]

    var body: some View {
        Canvas { context, size in
            for s in strokes {
                var line = Path()
                let spots = s.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                guard let first = spots.first else { continue }
                line.move(to: first)
                if spots.count == 1 { line.addLine(to: CGPoint(x: first.x + 0.1, y: first.y)) }
                for p in spots.dropFirst() { line.addLine(to: p) }
                var layer = context
                if s.light {
                    layer.opacity = 0.45
                    layer.blendMode = .multiply
                }
                layer.stroke(line, with: .color(Self.color(s.color)), style: StrokeStyle(lineWidth: s.width * size.width, lineCap: .round, lineJoin: .round))
            }
        }
        .allowsHitTesting(false)
    }

    /// The website's six colors (app/work-ink.js).
    nonisolated static func color(_ name: String) -> Color {
        switch name {
        case "blue": return Color(red: 0.114, green: 0.306, blue: 0.847)
        case "green": return Color(red: 0.082, green: 0.502, blue: 0.239)
        case "black": return Color(red: 0.067, green: 0.094, blue: 0.153)
        case "yellow": return Color(red: 0.98, green: 0.8, blue: 0.082)
        case "pink": return Color(red: 0.957, green: 0.447, blue: 0.714)
        default: return Color(red: 0.784, green: 0.118, blue: 0.118)
        }
    }

    static func name(_ color: String) -> LocalizedStringKey {
        switch color {
        case "blue": return "Blue"
        case "green": return "Green"
        case "black": return "Black"
        case "yellow": return "Yellow"
        case "pink": return "Pink"
        default: return "Red"
        }
    }
}

/// One page being drawn on.
struct CLDrawing: Identifiable {
    let page: Int
    let image: UIImage
    let strokes: [Classroom.Stroke]
    var id: Int { page }
}

/// A page by itself with a pen, a highlighter and an eraser. A finger or a pencil draws. The student's file is never changed:
/// what is drawn is kept beside it.
struct CLDrawView: View {
    let drawing: CLDrawing
    /// Saves the page's strokes, and answers what went wrong, or nil.
    let save: @MainActor ([Classroom.Stroke]) async -> String?
    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [Classroom.Stroke]
    @State private var now: Classroom.Stroke?
    @State private var tool = Tool.pen
    @State private var color = "red"
    @State private var working = false
    @State private var leaving = false
    @State private var problem: String?

    enum Tool: String, CaseIterable, Identifiable {
        case pen, light, rub
        var id: String { rawValue }
    }

    init(drawing: CLDrawing, save: @escaping @MainActor ([Classroom.Stroke]) async -> String?) {
        self.drawing = drawing
        self.save = save
        _strokes = State(initialValue: drawing.strokes)
    }

    var body: some View {
        VStack(spacing: 12) {
            if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(Color.orange).padding(.horizontal) }
            GeometryReader { space in
                let fit = min(space.size.width / max(drawing.image.size.width, 1), space.size.height / max(drawing.image.size.height, 1))
                let size = CGSize(width: drawing.image.size.width * fit, height: drawing.image.size.height * fit)
                Image(uiImage: drawing.image)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .overlay { CLInk(strokes: strokes + (now.map { [$0] } ?? [])) }
                    .contentShape(Rectangle())
                    .gesture(!working ? draw(size) : nil)
                    .accessibilityLabel("Page \(drawing.page)")
                    .accessibilityHint("Draw with a finger or a pencil")
                    .frame(width: space.size.width, height: space.size.height)
            }
            tools
        }
        .padding(.vertical, 8)
        .navigationTitle("Page \(drawing.page)")
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { if strokes == drawing.strokes { dismiss() } else { leaving = true } } }
            ToolbarItem(placement: .confirmationAction) {
                Button { Task { await finish() } } label: { if working { ProgressView() } else { Text("Save") } }.disabled(working)
            }
        }
        .confirmationDialog("Leave without saving?", isPresented: $leaving, titleVisibility: .visible) {
            Button("Leave without saving", role: .destructive) { dismiss() }
            Button("Keep drawing", role: .cancel) {}
        }
    }

    private var tools: some View {
        VStack(spacing: 10) {
            Picker("Tool", selection: $tool) {
                Text("Pen").tag(Tool.pen)
                Text("Highlighter").tag(Tool.light)
                Text("Eraser").tag(Tool.rub)
            }
            .pickerStyle(.segmented)
            .onChange(of: tool) { _, picked in
                if picked == .light, !["yellow", "pink", "green", "blue"].contains(color) { color = "yellow" }
                if picked == .pen, ["yellow", "pink"].contains(color) { color = "red" }
            }
            HStack(spacing: 6) {
                if tool != .rub {
                    ForEach(Classroom.Stroke.colors, id: \.self) { c in
                        Button { color = c } label: {
                            Circle().fill(CLInk.color(c)).frame(width: 28, height: 28)
                                .overlay(Circle().stroke(Color.primary, lineWidth: color == c ? 3 : 0).padding(-4))
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel(CLInk.name(c))
                        .accessibilityAddTraits(color == c ? .isSelected : [])
                    }
                }
                Spacer(minLength: 0)
            }
            HStack {
                Button("Undo") { strokes.removeLast() }.disabled(strokes.isEmpty)
                Spacer()
                Button("Clear this page", role: .destructive) { strokes = [] }.disabled(strokes.isEmpty)
            }
        }
        .padding(.horizontal)
    }

    private func draw(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                let at = Classroom.Spot(value.location.x / size.width, value.location.y / size.height)
                if tool == .rub {
                    strokes.removeAll { $0.touches(at) }
                } else {
                    var line = now ?? Classroom.Stroke(light: tool == .light, color: color)
                    line.points.append(at)
                    now = line
                }
            }
            .onEnded { _ in
                guard let line = now else { return }
                now = nil
                if strokes.count >= Classroom.strokesMost {
                    problem = String(localized: "That page is full. Clear some of it first.")
                } else {
                    strokes.append(line.thin)
                }
            }
    }

    private func finish() async {
        if strokes == drawing.strokes { return dismiss() }
        working = true
        defer { working = false }
        problem = await save(strokes)
        if problem == nil { dismiss() }
    }
}

// MARK: - What a family opens

/// A child's marked work, to look at: the pages with the teacher's drawing on them, and the comments.
struct FamilyMarkedWorkView: View {
    let student: String
    let assignment: String

    var body: some View {
        SafetyPage(schoolWords("Marked work"), closed: schoolWords("This work isn't open to you."), load: { () async throws -> Classroom.StudentWork? in
            Classroom.StudentWork(json: try await leCall(.family_work_detail, .object(["p_student": .string(student), "p_assignment": .string(assignment)])))
        }) { w, _ in
            if !w.allowed {
                LEClosed(text: schoolWords(w.reason ?? "This work isn't open to you."))
            } else {
                Section { LERow(title: w.assignment.title, detail: schoolWords(w.assignment.headerWords), more: schoolWords(w.gradeWords)) }
                if let group = w.group, group.isShared {
                    Section {
                        Text(group.others == 1 ? "Done in a group with 1 other student." : "Done in a group with \(group.others) other students.")
                        if w.work.submittedAt != nil, let by = group.turnedInBy { Text(by == "someone in the group" ? "Turned in by someone in the group." : "Turned in by \(by).").font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if w.work.body != nil { Section("What they wrote") { CLRichText(text: w.work.body) } }
                ForEach(w.work.files) { file in
                    Section { CLPages(file: file, pins: clPins(w.comments, on: file.id), press: nil, ink: w.ink) }
                }
                if !w.comments.isEmpty {
                    Section("Comments on the work") {
                        ForEach(Array(w.comments.enumerated()), id: \.element.id) { i, c in
                            VStack(alignment: .leading, spacing: 6) {
                                LERow(title: "\(i + 1). \(c.body)", detail: c.by)
                                CLListen(comment: c)
                            }
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

/// The comments that point to a spot on one file, numbered as they are listed.
func clPins(_ comments: [Classroom.WorkComment], on file: String) -> [CLPin] {
    comments.enumerated().compactMap { i, c in
        guard c.file == file, let x = c.x, let y = c.y else { return nil }
        return CLPin(id: c.id, number: i + 1, page: c.page ?? 1, x: x, y: y)
    }
}
