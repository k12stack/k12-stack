import K12StackCore
import PDFKit
import QuickLook
import SwiftUI

// Course pages, Grade work and Rubrics on the phone (0400, 0401, 0403), the website's screens of the same names
// (app/pages/classroom.js). A teacher runs the class page, opens what students turned in, presses a spot on a photo or
// a page to comment there, and scores with a rubric. A campus leader reads, and the reading is logged. Every change
// goes through the function the website calls, which checks again who may. Reading a course file from Schoology or
// another system stays on the website. Nothing here is given to Siri, Spotlight, a widget or a notification: it is
// about students.

// MARK: - Shared pieces

/// The words of a page, with their headings, lists and links.
struct CLRichText: View {
    let text: String?
    /// The line being read aloud (0682).
    var reading: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(RichText.blocks(text).enumerated()), id: \.offset) { i, block in
                row(block)
                    .background(i == reading ? Color.accentColor.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func row(_ block: RichText.Block) -> some View {
        switch block.kind {
        case let .heading(level):
            Text(styled(block.runs))
                .font(level == 1 ? .title3.weight(.semibold) : .headline)
                .accessibilityAddTraits(.isHeader)
        case .paragraph:
            Text(styled(block.runs))
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "•").accessibilityHidden(true)
                Text(styled(block.runs))
            }
        case let .numbered(n):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(n).")
                Text(styled(block.runs))
            }
        }
    }

    private func styled(_ runs: [RichText.Run]) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            var piece = AttributedString(run.text)
            if run.bold { piece.inlinePresentationIntent = .stronglyEmphasized }
            if run.italic { piece.inlinePresentationIntent = .emphasized }
            if let link = run.link { piece.link = link }
            out.append(piece)
        }
        return out
    }
}

/// The files and links that go with something, each opened on the phone. One row of a list.
struct CLFiles: View {
    let files: [Classroom.ClassFile]
    var links: [Classroom.ClassLink] = []
    @State private var opening: String?
    @State private var preview: URL?
    /// A video from another site, playing in a window over the app (0695).
    @State private var place: Outside.Place?
    @State private var problem: String?

    var body: some View {
        if !files.isEmpty || !links.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(files) { file in
                    Button { Task { await open(file) } } label: {
                        HStack {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(file.name).foregroundStyle(.primary)
                                    Text(schoolWords(file.detailWords)).font(.footnote).foregroundStyle(.secondary)
                                }
                            } icon: {
                                Image(systemName: file.isPicture ? "photo" : file.isPDF ? "doc.richtext" : "doc")
                            }
                            Spacer()
                            if opening == file.id { ProgressView() }
                        }
                    }
                    .disabled(opening != nil)
                    .accessibilityHint("Opens the file")
                    // What the teacher wrote about a picture, a recording or a page, for everyone (0682).
                    if let words = file.words { Text(words).font(.footnote).textSelection(.enabled) }
                }
                ForEach(links, id: \.self) { link in
                    if let address = link.address {
                        VStack(alignment: .leading, spacing: 4) {
                            Link(destination: address) { Label(link.label, systemImage: "link") }
                            if link.hasCaptions { Text(schoolWords("Video, with captions")).font(.footnote).foregroundStyle(.secondary) }
                            if let from = link.playsFrom {
                                Button { place = Outside.Place(url: address, away: false) } label: { Label(schoolWords("Play here"), systemImage: "play.rectangle") }
                                    .accessibilityLabel(schoolWords("Play here: \(link.label)"))
                                Text(schoolWords("It plays from \(from).")).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let problem {
                    Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").font(.footnote).foregroundStyle(Color.orange)
                }
            }
            .buttonStyle(.borderless)
            .modifier(OutsideOpening(place: $place))
            .quickLookPreview($preview)
            .onChange(of: preview) { old, new in
                // The copy on the phone lasts only while it is open.
                if new == nil, let old { try? FileManager.default.removeItem(at: old) }
            }
        }
    }

    private func open(_ file: Classroom.ClassFile) async {
        opening = file.id
        defer { opening = nil }
        do {
            let data = try await SchoolStore.file(file)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(file.ext)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            problem = nil
            preview = url
        } catch {
            problem = "That file could not be opened. \(Assistant.message(error))"
        }
    }
}

/// Where a comment points on a page.
struct CLPin: Identifiable {
    let id: String
    let number: Int
    let page: Int
    let x: Double
    let y: Double
}

/// A photo or a PDF that was turned in, page by page, with the comments' places on it. Pressing a spot starts a
/// comment there. Anything else opens in its own viewer.
struct CLPages: View {
    let file: Classroom.ClassFile
    let pins: [CLPin]
    /// The page and the spot, each from 0 to 1. Nil when the person only reads.
    let press: ((Int, Double, Double) -> Void)?
    /// What the teacher drew on this student's pages.
    var ink: [Classroom.InkPage] = []
    /// Saves one page's strokes, and answers what went wrong, or nil. Set only for the class's teacher.
    var draw: (@MainActor (Int, [Classroom.Stroke]) async -> String?)? = nil
    /// Pages drawn on since they were read.
    @State private var drawn: [Int: [Classroom.Stroke]] = [:]
    @State private var drawing: CLDrawing?
    @State private var pages: [UIImage] = []
    @State private var problem: String?
    @State private var loaded = false

    static let most = 20

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CLFiles(files: [file])
            if file.isPicture || file.isPDF {
                if !loaded { ProgressView("Opening") }
                if let problem { Text(schoolWords(problem)).font(.footnote).foregroundStyle(.secondary) }
                ForEach(Array(pages.enumerated()), id: \.offset) { index, image in
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay { CLInk(strokes: strokes(index + 1)) }
                        .overlay { spots(index + 1) }
                        .accessibilityLabel("\(file.name), page \(index + 1)")
                        .accessibilityValue(strokes(index + 1).isEmpty ? Text(verbatim: "") : Text("The teacher drew on this page"))
                    if draw != nil {
                        Button("Draw on page \(index + 1)") { drawing = CLDrawing(page: index + 1, image: image, strokes: strokes(index + 1)) }
                            .buttonStyle(.borderless)
                    }
                }
            }
        }
        .task(id: file.id) { await load() }
        .fullScreenCover(item: $drawing) { d in
            NavigationStack {
                CLDrawView(drawing: d) { strokes in
                    let refused = await draw?(d.page, strokes)
                    if refused == nil { drawn[d.page] = strokes }
                    return refused
                }
            }
        }
    }

    private func strokes(_ page: Int) -> [Classroom.Stroke] {
        drawn[page] ?? ink.first { $0.file == file.id && $0.page == page }?.strokes ?? []
    }

    private func spots(_ page: Int) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 1, coordinateSpace: .local) { point in
                        guard let press, geo.size.width > 0, geo.size.height > 0 else { return }
                        press(page, min(max(point.x / geo.size.width, 0), 1), min(max(point.y / geo.size.height, 0), 1))
                    }
                ForEach(pins.filter { $0.page == page }) { pin in
                    Text(verbatim: "\(pin.number)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.accentColor))
                        .overlay(Circle().stroke(Color.white, lineWidth: 2))
                        .position(x: geo.size.width * pin.x, y: geo.size.height * pin.y)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private func load() async {
        guard !loaded, file.isPicture || file.isPDF else { return }
        do {
            let data = try await SchoolStore.file(file)
            if file.isPicture {
                pages = [UIImage(data: data)].compactMap { $0 }
            } else if let pdf = PDFDocument(data: data) {
                pages = (0..<min(pdf.pageCount, Self.most)).compactMap { i in
                    guard let page = pdf.page(at: i) else { return nil }
                    let box = page.bounds(for: .cropBox)
                    guard box.width > 0 else { return nil }
                    return page.thumbnail(of: CGSize(width: 1200, height: 1200 * box.height / box.width), for: .cropBox)
                }
            }
            problem = pages.isEmpty ? "This file can't be shown here. Open it instead." : nil
        } catch {
            problem = Assistant.message(error)
        }
        loaded = true
    }
}

/// Store a picked file with a class: the server names the place, the file goes there, and the server records it.
@MainActor func clStore(_ picked: PickedDocument, classID: String, assignment: String? = nil) async throws -> Classroom.ClassFile {
    let plain = (picked.name as NSString).deletingPathExtension
    let name = "\(plain.isEmpty ? "File" : plain).\(picked.ext)"
    let asked = assignment.map { FamilyApp.filePlaceArgs(name: name, sha256: picked.sha256, bytes: picked.data.count, assignment: $0) }
        ?? Classroom.placeArgs(name: name, sha256: picked.sha256, bytes: picked.data.count, classID: classID)
    let place = try await leCall(.learning_file_path, asked)
    if let refused = LearningScreens.refusal(place) { throw ServerError.rejected(status: 400, code: "P0001", message: refused) }
    guard let path = place["path"]?.string else { throw ServerError.unreadable }
    try await Backend.shared.uploadClassFile(picked.data, path: path)
    let kept = try await leCall(.add_learning_file, .object(["p_path": .string(path), "p_name": .string(name), "p_bytes": .number(Double(picked.data.count))]))
    if let refused = LearningScreens.refusal(kept) { throw ServerError.rejected(status: 400, code: "P0001", message: refused) }
    guard let file = Classroom.files(.array([kept["file"] ?? .null])).first else { throw ServerError.unreadable }
    return file
}

/// Files, photos and links being gathered for a page, an update, an assignment, or a student's own work.
struct CLGather: View {
    let classID: String
    /// Set for a student's own work: the assignment the file is turned in with, which has a place of its own.
    var assignment: String? = nil
    @Binding var files: [Classroom.ClassFile]
    @Binding var links: [Classroom.ClassLink]
    @Binding var busy: Bool
    /// Set for a student's own work: files on this phone only, waiting for a signal (0686).
    var waiting: Binding<[ClassOffline.LocalFile]>? = nil
    @State private var document: PickedDocument?
    @State private var address = ""
    @State private var words = ""
    @State private var problem: String?

    var body: some View {
        if !files.isEmpty || !links.isEmpty {
            Section("With it") {
                ForEach(files) { file in LERow(title: file.name, detail: schoolWords(file.detailWords)) }
                    .onDelete { files.remove(atOffsets: $0) }
                ForEach(links, id: \.self) { link in LERow(title: link.label, detail: schoolWords("Link")) }
                    .onDelete { links.remove(atOffsets: $0) }
            }
        }
        if let waiting, !waiting.wrappedValue.isEmpty {
            Section {
                ForEach(waiting.wrappedValue) { file in LERow(title: file.name, detail: file.asFile.detailWords) }
                    .onDelete { spots in
                        for i in spots { SchoolStore.shared.dropFile(waiting.wrappedValue[i].id) }
                        waiting.wrappedValue.remove(atOffsets: spots)
                    }
            } header: {
                Text("Only on this phone")
            } footer: {
                Text("These wait for a signal. They go in with your work.")
            }
        }
        DocumentPickerSection(title: "Add a file or a photo", document: $document, office: true,
                              says: "It is kept with the class in your district's K12 Stack. Swipe a file to take it off.") { picked in
            Task { await add(picked) }
        }
        if busy { Section { ProgressView("Uploading") } }
        Section {
            TextField("https://", text: $address)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("What to call it", text: $words)
            Button("Add the link") {
                guard let link = Classroom.link(address, words) else {
                    problem = "A link starts with https:// and has no spaces."
                    return
                }
                links.append(link)
                address = ""
                words = ""
                problem = nil
            }
            .disabled(address.isEmpty)
            if let problem {
                Label(schoolWords(problem), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
            }
        } header: {
            Text("Add a link")
        }
    }

    private func add(_ picked: PickedDocument) async {
        busy = true
        defer { busy = false }
        do {
            let file = try await clStore(picked, classID: classID, assignment: assignment)
            if !files.contains(where: { $0.id == file.id }) { files.append(file) }
            problem = nil
        } catch where waiting != nil && Outbox.isOffline(error) {
            if let kept = SchoolStore.shared.keepFile(picked) {
                waiting?.wrappedValue.append(kept)
                problem = nil
            } else {
                problem = String(localized: "There is no signal, and the phone could not keep that file. Add it again later.")
            }
        } catch {
            problem = "\(picked.name): \(Assistant.message(error))"
        }
        document = nil
    }
}

/// A form with files and links beside its answers.
struct CLCompose: Identifiable {
    let id = UUID()
    let title: String
    let classID: String
    var intro: String = ""
    var fields: [SafetyScreens.Field] = []
    var files: [Classroom.ClassFile] = []
    var links: [Classroom.ClassLink] = []
    var submit: String = "Save"
    /// The field that holds the words students read, so they can be looked over (0682).
    var words: String? = nil
    let steps: ([String: String], [Classroom.ClassFile], [Classroom.ClassLink]) -> [SafetyScreens.Step]?
    var done: (JSONValue) -> String = { _ in "Saved." }
}

struct CLComposeView: View {
    let compose: CLCompose
    let finished: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]
    @State private var files: [Classroom.ClassFile] = []
    @State private var links: [Classroom.ClassLink] = []
    @State private var busy = false
    @State private var working = false
    @State private var started = false
    @State private var problem: String?

    var body: some View {
        Form {
            if !compose.intro.isEmpty {
                Section { Text(compose.intro).font(.footnote).foregroundStyle(.secondary) }
            }
            if !compose.fields.isEmpty {
                Section {
                    ForEach(compose.fields) { field in
                        SafetyFieldRow(field: field, value: Binding(get: { values[field.name] ?? "" }, set: { values[field.name] = $0 }))
                    }
                }
            }
            CLGather(classID: compose.classID, files: $files, links: $links, busy: $busy)
            EasyAdvice(classID: compose.classID, text: compose.words.flatMap { values[$0] }, files: files, links: links,
                       put: compose.words.map { name -> ((String) -> Void) in { fixed in values[name] = fixed } })
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            Section {
                Button { Task { await send() } } label: {
                    if working { ProgressView() } else { Text(compose.submit).fontWeight(.semibold) }
                }
                .disabled(working || busy || compose.steps(values, files, links) == nil || !SafetyScreens.missing(compose.fields, values).isEmpty)
            } footer: {
                let missing = SafetyScreens.missing(compose.fields, values)
                if !missing.isEmpty { Text("Still needed: \(missing.joined(separator: ", ")).") }
            }
        }
        .navigationTitle(compose.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        }
        .onAppear {
            guard !started else { return }
            values = SafetyScreens.values(compose.fields)
            files = compose.files
            links = compose.links
            started = true
        }
    }

    private func send() async {
        guard let steps = compose.steps(values, files, links) else { return }
        working = true
        defer { working = false }
        do {
            var last: JSONValue = .null
            for step in steps {
                last = try await leCall(step.call, step.args)
                if let refused = LearningScreens.refusal(last) {
                    problem = refused
                    return
                }
            }
            problem = nil
            finished(compose.done(last))
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Course pages

struct LearningCoursePagesView: View {
    @State private var pick: String
    @State private var classes = LearningScreens.MyClasses(json: .object([:]))
    @State private var asStudent = false
    @State private var turn = 0
    @State private var compose: CLCompose?
    @State private var who: CLWho?
    @State private var waiting: CLStep?
    @State private var said: String?

    init(start: String? = nil) {
        _pick = State(initialValue: start ?? "")
    }

    var body: some View {
        LENoticeGate(title: "Course pages") {
            SafetyPage("Course pages", key: "\(pick)/\(turn)", closed: "You don't have a class this term.", load: { try await load() }, top: {
                LEClassPicker(classes: classes.all, pick: $pick)
                if let said { Section { Label(said, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
            }) { p, ask in
                if !p.allowed {
                    LEClosed(text: p.reason ?? "This class page isn't open to you.")
                } else {
                    page(p, ask)
                }
            }
        }
        .privacySensitive()
        .sheet(item: $compose) { picked in
            NavigationStack {
                CLComposeView(compose: picked) { words in
                    said = words
                    compose = nil
                    turn += 1
                }
            }
        }
        .sheet(item: $who) { w in
            NavigationStack {
                CLWhoView(assignment: w.id, title: w.title, classID: w.classID) { words in
                    said = words
                    who = nil
                    turn += 1
                }
            }
        }
        .sheet(item: $waiting) { s in NavigationStack { CLWaitingView(step: s) } }
    }

    @ViewBuilder private func page(_ p: Classroom.Page, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        let edit = p.isTeacher && !asStudent
        Section {
            LERow(title: p.name, detail: p.headerWords, more: p.familyWords)
            if p.isTeacher { Toggle("See it as a student", isOn: $asStudent) }
            if edit {
                if !p.isMaster { Button("Post an update") { compose = update(p) } }
                Button("Page settings") { ask(SafetyAction(Classroom.settingsForm(p))) }
                NavigationLink("Bring in a course") { CLBringView(classID: p.classID) }
            }
        }
        if !p.isMaster {
            Section("Updates") {
                if p.updates.isEmpty { Text("No updates yet. Students and families see what you post here.").foregroundStyle(.secondary) }
                ForEach(p.updates) { u in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(u.byWords).font(.footnote).foregroundStyle(.secondary)
                        CLRichText(text: u.body)
                        CLFiles(files: u.files, links: u.links)
                        if edit { Button("Take it down") { ask(SafetyAction(Classroom.takeDownForm(u))) }.font(.footnote).buttonStyle(.borderless) }
                    }
                }
            }
        }
        if p.isTeacher, !p.doors.isEmpty { Section(staffWords("Live class and tools")) { OutsideDoors(doors: p.doors) } }
        if let intro = p.intro { Section { CLRichText(text: intro) } }
        if !p.top.isEmpty { Section { ForEach(shown(p.top)) { item($0, p, edit, ask) } } }
        if edit {
            Section {
                Button("Add a unit") { ask(SafetyAction(Classroom.unitForm(p.classID))) }
                addMenu(p, unit: nil, ask)
            }
        }
        ForEach(p.units.filter { !asStudent || $0.open }) { u in
            Section {
                if let summary = u.summary { Text(summary).font(.footnote).foregroundStyle(.secondary) }
                if u.items.isEmpty { Text("Nothing in it yet.").foregroundStyle(.secondary) }
                ForEach(shown(u.items)) { item($0, p, edit, ask) }
                if edit {
                    if u.canPost, !p.isMaster { Button("Post it to students") { ask(SafetyAction(Classroom.postUnitForm(u))) } }
                    addMenu(p, unit: u.id, ask)
                    Menu("Change this unit") {
                        Button("Edit") { ask(SafetyAction(Classroom.unitForm(p.classID, u))) }
                        Button("When it opens") { ask(SafetyAction(Classroom.stepForm(p, unit: u))) }
                        if let after = u.after { Button("Who is still waiting") { waiting = CLStep(unit: u, after: after) } }
                        if let step = Classroom.move(p, unit: u, by: -1) { Button("Move up") { run(step) } }
                        if let step = Classroom.move(p, unit: u, by: 1) { Button("Move down") { run(step) } }
                        Button("Remove", role: .destructive) { ask(SafetyAction(Classroom.removeUnitForm(u))) }
                    }
                }
            } header: {
                Text(u.title)
            } footer: {
                if edit {
                    let words = [u.hiddenWords, u.after?.words].compactMap { $0 }.joined(separator: ". ")
                    if !words.isEmpty { Text(words) }
                }
            }
        }
        let loose = p.otherWork.filter { !asStudent || !$0.isDraft }
        if !loose.isEmpty {
            Section("Work not in a unit") {
                ForEach(loose) { w in
                    if p.isTeacher && !asStudent {
                        NavigationLink { CLWorkLink(work: w) } label: { LERow(title: w.title, detail: w.detailWords, more: w.isDraft ? "Draft" : "") }
                    } else {
                        LERow(title: w.title, detail: w.detailWords)
                    }
                }
                if edit, !p.units.isEmpty { Button("Put one in a unit") { ask(SafetyAction(Classroom.placeWorkForm(p, work: loose.first))) } }
            }
        }
    }

    private func shown(_ items: [Classroom.Item]) -> [Classroom.Item] { asStudent ? items.filter(\.isOpen) : items }

    @ViewBuilder private func item(_ i: Classroom.Item, _ p: Classroom.Page, _ edit: Bool, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        if i.kind == "heading" {
            HStack {
                Text(i.title).font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                if edit { itemMenu(i, p, ask) }
            }
        } else {
            NavigationLink {
                if let w = i.work, p.isTeacher && !asStudent {
                    CLWorkLink(work: w)
                } else {
                    CLItemView(item: i)
                }
            } label: {
                HStack {
                    LERow(title: i.title, detail: i.detailWords, more: edit ? [i.hiddenWords, i.after?.words].compactMap { $0 }.joined(separator: " · ") : (i.after?.words ?? ""))
                    Spacer()
                    if edit { itemMenu(i, p, ask) }
                }
            }
        }
    }

    private func itemMenu(_ i: Classroom.Item, _ p: Classroom.Page, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Menu {
            if i.kind == "page" { Button("Edit") { compose = editor(p, i) } }
            if i.kind == "heading" { Button("Edit") { ask(SafetyAction(Classroom.headingForm(p, i))) } }
            if i.kind == "material" { Button("Edit") { ask(SafetyAction(Classroom.materialForm(p, library: [], i))) } }
            if let w = i.work, !p.isMaster { Button("Who gets it") { who = CLWho(id: w.id, title: w.title, classID: p.classID) } }
            if i.kind != "heading" {
                Button("When it opens") { ask(SafetyAction(Classroom.stepForm(p, item: i))) }
                if let after = i.after { Button("Who is still waiting") { waiting = CLStep(item: i, after: after) } }
            }
            if let step = Classroom.move(p, item: i, by: -1) { Button("Move up") { run(step) } }
            if let step = Classroom.move(p, item: i, by: 1) { Button("Move down") { run(step) } }
            Button("Take off the page", role: .destructive) { ask(SafetyAction(Classroom.takeOffForm(i))) }
        } label: {
            Image(systemName: "ellipsis.circle").frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Change \(i.title)")
    }

    private func addMenu(_ p: Classroom.Page, unit: String?, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Menu(unit == nil ? "Add to the page" : "Add to this unit") {
            Button("A page to read") { compose = editor(p, nil, unit: unit) }
            Button("A heading") { ask(SafetyAction(Classroom.headingForm(p, unit: unit))) }
            if !p.otherWork.isEmpty { Button("Work or a quiz you already made") { ask(SafetyAction(Classroom.placeWorkForm(p, unit: unit))) } }
            Button("Something from the library") {
                Task {
                    let library = LearningScreens.Library(json: (try? await leCall(.curriculum_library)) ?? .null).items.filter { $0.status == "active" || $0.mine }
                    ask(SafetyAction(Classroom.materialForm(p, library: library.map { Classroom.Option($0.id, $0.title) }, unit: unit)))
                }
            }
        }
    }

    private func editor(_ p: Classroom.Page, _ i: Classroom.Item?, unit: String? = nil) -> CLCompose {
        CLCompose(title: i == nil ? "Add a page" : "Edit the page", classID: p.classID, fields: Classroom.pageFields(p, i, unit: unit),
                  files: i?.files ?? [], links: i?.links ?? [], words: "b", steps: { v, files, links in Classroom.pageSteps(p, i, v, files: files, links: links) })
    }

    private func update(_ p: Classroom.Page) -> CLCompose {
        let teaching = classes.teaching.filter { !$0.isMaster }.map(\.id)
        return CLCompose(title: "Post an update", classID: p.classID, fields: Classroom.updateFields(teaching: teaching.count), submit: "Post", words: "b",
                         steps: { v, files, links in Classroom.updateSteps(p.classID, teaching: teaching, v, files: files, links: links) }, done: Classroom.updateDone)
    }

    private func run(_ step: SafetyScreens.Step) {
        Task {
            do {
                let reply = try await leCall(step.call, step.args)
                said = LearningScreens.refusal(reply) ?? "Moved."
            } catch {
                said = Assistant.message(error)
            }
            turn += 1
        }
    }

    private func load() async throws -> Classroom.Page? {
        if classes.all.isEmpty { classes = try await leClasses() }
        guard let first = classes.all.first else { return nil }
        if !classes.all.contains(where: { $0.id == pick }) { pick = first.id }
        return Classroom.Page(json: try await leCall(.class_page, .object(["p_class": .string(pick)])))
    }
}

/// A piece of work opens on its desk, and a quiz on its results.
struct CLWorkLink: View {
    let work: Classroom.WorkRef

    var body: some View {
        if work.isQuiz { QZResultsView(id: work.id, title: work.title) } else { CLDeskView(id: work.id, title: work.title) }
    }
}

/// One page to read, or one material.
private struct CLItemView: View {
    let item: Classroom.Item

    var body: some View {
        List {
            GlassRows {
                Section {
                    if let work = item.work { Text(work.detailWords).foregroundStyle(.secondary) }
                    if let summary = item.materialSummary { Text(summary) }
                    if item.body != nil { CLRichText(text: item.body) }
                    CLFiles(files: item.files, links: item.links)
                }
                if !item.doors.isEmpty { Section(staffWords("Live class and tools")) { OutsideDoors(doors: item.doors) } }
            }
        }
        .glassList()
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Copy one of your classes, and undo a course that was brought in.
private struct CLBringView: View {
    let classID: String

    var body: some View {
        SafetyPage("Bring in a course", closed: "This class isn't open to you.", load: { () async throws -> Classroom.Sources? in
            Classroom.Sources(json: try await leCall(.course_sources, .object(["p_class": .string(classID)])))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "This class isn't open to you.")
            } else {
                Section {
                    if r.sources.isEmpty { Text("You have no other class to copy yet.").foregroundStyle(.secondary) }
                    ForEach(r.sources) { s in
                        Button { ask(SafetyAction(Classroom.copyForm(s, to: classID))) } label: { LERow(title: s.name, detail: s.session, more: s.tally) }
                            .foregroundStyle(.primary)
                    }
                } header: {
                    Text("Copy one of your classes")
                } footer: {
                    Text("Units, pages, assignments, quizzes and rubrics come across as drafts. Students, work and grades never do.")
                }
                Section("From Schoology or another system") { LEOnWebsite(text: Classroom.courseFileOnWebsite) }
                if !r.brought.isEmpty {
                    Section("Brought in before") {
                        ForEach(r.brought) { b in
                            HStack {
                                LERow(title: b.source, detail: b.detailWords)
                                Spacer()
                                if b.canUndo { Button("Undo") { ask(SafetyAction(Classroom.undoForm(b))) }.buttonStyle(.borderless) }
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Grade work

struct LearningGradeWorkView: View {
    var body: some View {
        LENoticeGate(title: "Grade work") {
            SafetyPage("Grade work", closed: "Grading is for teachers.", load: { () async throws -> Classroom.Queue? in
                Classroom.Queue(json: try await leCall(.my_grading_queue))
            }, top: { CLKeptSections() }) { q, _ in
                if !q.allowed {
                    LEClosed(text: q.reason ?? "Grading is for teachers.")
                } else {
                    LEIntro(text: q.purpose)
                    Section("Waiting for a grade") {
                        if q.waiting.isEmpty { Text("Nothing is waiting for a grade. Thank you.").foregroundStyle(.secondary) }
                        ForEach(q.waiting) { row($0) }
                    }
                    if !q.rest.isEmpty {
                        Section("Everything else, last 45 days") { ForEach(q.rest) { row($0) } }
                    }
                }
            }
        }
        .privacySensitive()
    }

    private func row(_ w: Classroom.QueueItem) -> some View {
        NavigationLink {
            if w.isQuiz { QZResultsView(id: w.id, title: w.title) } else { CLDeskView(id: w.id, title: w.title) }
        } label: {
            LERow(title: w.title, detail: w.detailWords, more: w.placeWords, tone: w.tone)
        }
    }
}

/// Work kept on this phone, and what waits to be sent, at the top of Grade work whether or not there is a signal (0686).
private struct CLKeptSections: View {
    @State private var kept = SchoolStore.shared

    var body: some View {
        CLWaitingSection(waiting: kept.waiting, noSignal: false, named: true) {}
        let desks = kept.copies?.desks ?? []
        if !desks.isEmpty {
            Section("Kept on this phone") {
                ForEach(desks) { d in
                    NavigationLink { CLDeskView(id: d.id, title: d.title) } label: {
                        LERow(title: d.title, detail: "\(d.countWords), \(d.keptAt.formatted(date: .abbreviated, time: .shortened))")
                    }
                }
            }
        }
    }
}

/// Scores and comments not sent yet. One the school did not take shows why, and what is there now, and the teacher chooses.
private struct CLWaitingSection: View {
    let waiting: [ClassOffline.Waiting]
    let noSignal: Bool
    var named = false
    let changed: () -> Void
    @State private var kept = SchoolStore.shared
    @State private var working = false

    var body: some View {
        if !waiting.isEmpty {
            Section {
                ForEach(waiting) { w in
                    VStack(alignment: .leading, spacing: 8) {
                        LERow(title: "\(w.kind == .grade ? "Grade" : "Comment")\(named ? " for \(w.name)" : ""): \(w.mineWords)", detail: named ? w.title : "",
                              more: w.refused ?? "Kept on this phone. Not sent yet.", tone: w.refused == nil ? "warn" : "bad")
                        if let theirs = w.theirsWords { Text("There now: \(theirs)").font(.footnote) }
                        if w.refused != nil {
                            HStack {
                                Button(w.theirs == nil && w.why != "newer_work" ? "Try again" : "Send mine anyway") { Task { await go(w) } }
                                Spacer()
                                Button("Throw mine away", role: .destructive) {
                                    kept.dropWaiting(w.id)
                                    changed()
                                }
                            }
                            .buttonStyle(.borderless)
                            .disabled(working)
                        }
                    }
                }
                if waiting.contains(where: { $0.refused == nil }) {
                    Button { Task { await all() } } label: { if working { ProgressView() } else { Text("Send now") } }.disabled(working)
                }
            } header: {
                Text("Waiting on this phone")
            }
        } else if noSignal {
            Section { Text("No signal. This is what your phone kept. What you give here waits, and goes when the signal is back.").font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private func go(_ w: ClassOffline.Waiting) async {
        working = true
        await kept.send(w, anyway: w.theirs != nil || w.why == "newer_work")
        working = false
        changed()
    }

    private func all() async {
        working = true
        await kept.sendAll()
        working = false
        changed()
    }
}

/// One assignment: who turned in what, a column of scores, and what goes with the assignment.
struct CLDeskView: View {
    let id: String
    let title: String
    @State private var turn = 0
    @State private var compose: CLCompose?
    @State private var who: CLWho?
    @State private var groups: CLGroups?
    @State private var copies: CLCopies?
    @State private var drafting: CLDraftAsk?
    @State private var keeping = false
    @State private var keepProblem: String?
    @State private var noSignal = false
    @State private var kept = SchoolStore.shared

    var body: some View {
        SafetyPage(title, key: "\(turn)", closed: "This assignment isn't open to you.", load: { () async throws -> Classroom.Desk? in
            do {
                let reply = try await leCall(.grading_desk, .object(["p_assignment": .string(id)]))
                noSignal = false
                return Classroom.Desk(json: reply)
            } catch where Outbox.isOffline(error) {
                guard let copy = kept.desk(id) else { throw error }
                noSignal = true
                return Classroom.Desk(json: copy.deskJSON(waiting: kept.waiting))
            }
        }) { d, ask in
            if d.allowed, d.isTeacher { keepSection(d) }
            if !d.allowed {
                LEClosed(text: d.reason ?? "This assignment isn't open to you.")
            } else {
                Section {
                    LERow(title: d.assignment.headerWords, detail: d.waitingWords, more: d.isTeacher ? "" : "Read-only and logged.")
                    if d.assignment.instructions != nil { CLRichText(text: d.assignment.instructions) }
                    CLFiles(files: d.assignment.files, links: d.assignment.links)
                }
                if d.isTeacher {
                    Section {
                        Button("Enter a column of scores") { ask(SafetyAction(Classroom.scoresForm(d))) }
                        Button("Choose its rubric") {
                            Task {
                                let r = Classroom.Rubrics(json: (try? await leCall(.my_rubrics)) ?? .null)
                                ask(SafetyAction(Classroom.rubricChoiceForm(d, r.rubrics)))
                            }
                        }
                        Button("Draft a rubric with AI") { drafting = CLDraftAsk(id: d.assignment.id, title: d.assignment.title) }
                        Button("Files and links to hand out") { compose = handout(d.assignment) }
                        Button("Who gets it") { who = CLWho(id: d.assignment.id, title: d.assignment.title, classID: d.assignment.classID) }
                        Button("Groups") { groups = CLGroups(id: d.assignment.id, title: d.assignment.title) }
                        if d.assignment.turnedInOnline { Button("A copy for each student") { copies = CLCopies(id: d.assignment.id, title: d.assignment.title) } }
                        if d.assignment.turnedInOnline, !d.assignment.isQuiz {
                            NavigationLink(staffWords("Check for copying")) { OutsideCheckView(assignment: d.assignment.id) }
                        }
                    }
                }
                Section("Students") {
                    if d.students.isEmpty { Text("No students in this class yet.").foregroundStyle(.secondary) }
                    ForEach(d.students) { s in
                        NavigationLink { CLStudentWorkView(assignment: id, start: s.id) } label: {
                            LERow(title: s.name, detail: s.detailWords, more: d.groupWords(s), tone: Classroom.stateTone(s.state))
                        }
                    }
                }
                if d.isTeacher, !d.saved.isEmpty {
                    Section {
                        ForEach(d.saved) { c in
                            HStack {
                                Text(c.body)
                                Spacer()
                                Button("Forget") { ask(SafetyAction(Classroom.forgetCommentForm(c))) }.buttonStyle(.borderless)
                            }
                        }
                    } header: {
                        Text("Comments you use often")
                    }
                }
            }
        }
        .privacySensitive()
        .sheet(item: $compose) { picked in
            NavigationStack {
                CLComposeView(compose: picked) { _ in
                    compose = nil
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
        .sheet(item: $drafting) { a in
            NavigationStack {
                CLDraftRubricView(ask: a) {
                    drafting = nil
                    turn += 1
                }
            }
        }
    }

    /// Keep this work on the phone to grade where there is no signal, or take it off again.
    @ViewBuilder private func keepSection(_ d: Classroom.Desk) -> some View {
        Section {
            if let copy = kept.desk(id) {
                LERow(title: noSignal ? "No signal. This is what your phone kept" : "Kept on this phone", detail: "\(copy.countWords), \(copy.keptAt.formatted(date: .abbreviated, time: .shortened))",
                      tone: noSignal ? "warn" : "ok")
                if !noSignal { Button("Bring it up to date") { Task { await keep() } }.disabled(keeping) }
                Button("Take it off the phone", role: .destructive) { kept.dropDesk(id) }
            } else {
                Button { Task { await keep() } } label: { if keeping { ProgressView() } else { Text("Keep this work on the phone") } }.disabled(keeping)
            }
            if let keepProblem { Label(keepProblem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        } footer: {
            Text("Grade it where there is no signal. Scores and comments wait on the phone and go when the signal is back. Files over 5 MB are not kept. It is deleted when you sign out.")
        }
    }

    private func keep() async {
        keeping = true
        keepProblem = await kept.takeDesk(id)
        keeping = false
    }

    private func handout(_ a: Classroom.Assignment) -> CLCompose {
        CLCompose(title: "Hand out with it", classID: a.classID, files: a.files, links: a.links,
                  steps: { _, files, links in [Classroom.handoutStep(a, files: files, links: links)] })
    }
}

private struct CLDeskAndWork: Sendable {
    var desk: Classroom.Desk
    var work: Classroom.StudentWork
}

/// One student's work: the pages they turned in, the comments on them, and the grade.
struct CLStudentWorkView: View {
    let assignment: String
    @State private var student: String
    @State private var turn = 0
    @State private var voice: CLVoice?
    @State private var kept = SchoolStore.shared
    @State private var noSignal = false

    init(assignment: String, start: String) {
        self.assignment = assignment
        _student = State(initialValue: start)
    }

    var body: some View {
        SafetyPage("Student work", key: "\(student)/\(turn)", closed: "This work isn't open to you.", load: { () async throws -> CLDeskAndWork? in
            do {
                let desk = Classroom.Desk(json: try await leCall(.grading_desk, .object(["p_assignment": .string(assignment)])))
                let work = Classroom.StudentWork(json: try await leCall(.student_work, .object(["p_assignment": .string(assignment), "p_student": .string(student)])))
                noSignal = false
                return CLDeskAndWork(desk: desk, work: work)
            } catch where Outbox.isOffline(error) {
                guard let copy = kept.desk(assignment), let one = copy.workJSON(student, waiting: kept.waiting) else { throw error }
                noSignal = true
                return CLDeskAndWork(desk: Classroom.Desk(json: copy.deskJSON(waiting: kept.waiting)), work: Classroom.StudentWork(json: one))
            }
        }) { both, ask in
            CLWaitingSection(waiting: kept.waiting.filter { $0.assignment == assignment && $0.student == student }, noSignal: noSignal) { turn += 1 }
            if !both.work.allowed {
                LEClosed(text: both.work.reason ?? "This work isn't open to you.")
            } else {
                work(both.desk, both.work, ask)
            }
        }
        .privacySensitive()
        .sheet(item: $voice) { v in
            NavigationStack {
                CLVoiceView(work: v.work) {
                    voice = nil
                    turn += 1
                }
            }
        }
    }

    @ViewBuilder private func work(_ d: Classroom.Desk, _ w: Classroom.StudentWork, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        Section {
            Picker("Student", selection: $student) {
                ForEach(d.students) { s in Text("\(s.name) · \(s.detailWords)").tag(s.id) }
            }
            LERow(title: Classroom.stateWords(w.state), detail: w.work.turnedInWords, more: w.assignment.title, tone: Classroom.stateTone(w.state))
            if let both = w.work.saidWords { Text(both).font(.footnote).foregroundStyle(.secondary) }
            if let back = w.returnedNote, w.state == "returned" { LERow(title: "Sent back", detail: back) }
            if let note = w.work.note { LERow(title: w.groupName == nil ? "A note from the student" : "A note from the group", detail: note) }
            if w.work.body != nil { CLRichText(text: w.work.body) }
            if !w.work.links.isEmpty { CLFiles(files: [], links: w.work.links) }
            if let next = d.next(after: w.studentID), next.id != w.studentID {
                Button("Next one waiting: \(next.name)") { student = next.id }
            }
        }
        if let group = w.group { CLGroupSection(group: group, student: w.studentID) { student = $0 } }
        if let copy = w.copy { CLCopySection(copy: copy) }
        ForEach(w.work.files) { file in
            let on = w.comments(on: file.id)
            Section {
                if let by = w.group?.added[file.id] { Text("Added by \(by)").font(.footnote).foregroundStyle(.secondary) }
                CLPages(file: file, pins: pins(on), press: d.isTeacher ? { page, x, y in
                    ask(SafetyAction(Classroom.commentForm(d, w, file: file.id, page: page, x: x, y: y)))
                } : nil, ink: w.ink, draw: d.isTeacher ? { page, strokes in await save(strokes, page, file.id, w) } : nil)
                    .id("\(w.studentID)/\(file.id)")
                ForEach(Array(on.enumerated()), id: \.element.id) { i, c in comment(c, number: c.x == nil ? nil : i + 1, d.isTeacher, ask) }
            } footer: {
                if d.isTeacher, file.isPicture || file.isPDF { Text("Press a spot on a page to comment there.") }
            }
        }
        Section {
            let whole = w.comments(on: nil)
            if whole.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
            ForEach(whole) { c in comment(c, number: nil, d.isTeacher, ask) }
            if d.isTeacher {
                Button("Add a comment") { ask(SafetyAction(Classroom.commentForm(d, w))) }
                Button("Say a comment") { voice = CLVoice(work: w) }
            }
        } header: {
            Text("Comments on the whole piece")
        } footer: {
            if w.groupName != nil { Text(Classroom.groupComments) }
        }
        Section {
            LabeledContent("Grade", value: w.gradeWords)
            ForEach(w.assignment.rubric) { c in
                LabeledContent(c.title, value: w.marks[c.id].map { p in c.levels.first { $0.points == p }?.words ?? LearningScreens.figure(p) } ?? "Not scored")
            }
            if let feedback = w.feedback { Text(feedback) }
            if d.isTeacher {
                Button("Grade it") { ask(gradeAction(d, w)) }.fontWeight(.semibold)
                if w.work.attempt > 0 { Button("Send it back") { ask(SafetyAction(Classroom.sendBackForm(w))) } }
            }
        } header: {
            Text("Grade")
        } footer: {
            Text(d.isTeacher ? d.releaseWords : "Read-only and logged.")
        }
        if let aside = w.putAside {
            Section("Their own draft from before they joined the group") {
                if aside.body != nil { CLRichText(text: aside.body) }
                CLFiles(files: aside.files, links: aside.links)
            }
        }
        if !w.earlier.isEmpty {
            Section("Earlier tries") {
                ForEach(Array(w.earlier.enumerated()), id: \.offset) { _, t in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(t.turnedInWords).font(.footnote).foregroundStyle(.secondary)
                        if t.body != nil { CLRichText(text: t.body) }
                        CLFiles(files: t.files, links: t.links)
                    }
                }
            }
        }
    }

    private func save(_ strokes: [Classroom.Stroke], _ page: Int, _ file: String, _ w: Classroom.StudentWork) async -> String? {
        let step = Classroom.inkStep(assignment: w.assignment.id, student: w.studentID, file: file, page: page, strokes: strokes)
        do {
            return LearningScreens.refusal(try await leCall(step.call, step.args))
        } catch {
            return Assistant.message(error)
        }
    }

    private func pins(_ comments: [Classroom.WorkComment]) -> [CLPin] {
        comments.enumerated().compactMap { i, c in
            guard let x = c.x, let y = c.y else { return nil }
            return CLPin(id: c.id, number: i + 1, page: c.page ?? 1, x: x, y: y)
        }
    }

    private func comment(_ c: Classroom.WorkComment, number: Int?, _ teacher: Bool, _ ask: @escaping (SafetyAction) -> Void) -> some View {
        HStack(alignment: .firstTextBaseline) {
            if let number { Text(verbatim: "\(number)").font(.footnote.weight(.bold)) }
            VStack(alignment: .leading, spacing: 6) {
                LERow(title: c.body, detail: c.by)
                CLListen(comment: c)
            }
            Spacer()
            if teacher { Button("Remove") { ask(SafetyAction(Classroom.removeCommentForm(c))) }.font(.footnote).buttonStyle(.borderless) }
        }
    }
}

// MARK: - Rubrics

struct LearningRubricsView: View {
    @State private var turn = 0
    @State private var editing: CLRubricDraft?

    var body: some View {
        SafetyPage("Rubrics", key: "\(turn)", closed: "Rubrics are for teachers and Curriculum and Instruction.", load: { () async throws -> Classroom.Rubrics? in
            Classroom.Rubrics(json: try await leCall(.my_rubrics))
        }) { r, ask in
            if !r.allowed {
                LEClosed(text: r.reason ?? "Rubrics are for teachers and Curriculum and Instruction.")
            } else {
                LEIntro(text: r.purpose)
                Section { Button("New rubric") { editing = CLRubricDraft(rubric: Classroom.Rubric()) } }
                if r.rubrics.isEmpty { Section { Text("No rubrics yet. Make one, then put it on an assignment from Grade work.").foregroundStyle(.secondary) } }
                ForEach(r.rubrics) { x in
                    Section {
                        LERow(title: x.title, detail: x.detailWords)
                        ForEach(x.criteria) { c in
                            LERow(title: c.title, detail: c.levels.map { "\(LearningScreens.figure($0.points)) \($0.label)" }.joined(separator: " · "), more: c.about)
                        }
                        HStack {
                            Button("Copy") { editing = CLRubricDraft(rubric: x.copy) }
                            if x.mine {
                                Spacer()
                                Button("Edit") { editing = CLRubricDraft(rubric: x) }
                                Spacer()
                                Button("Retire") { ask(SafetyAction(Classroom.retireRubricForm(x))) }
                            }
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
        .sheet(item: $editing) { draft in
            NavigationStack {
                CLRubricEditor(rubric: draft.rubric) {
                    editing = nil
                    turn += 1
                }
            }
        }
    }
}

private struct CLRubricDraft: Identifiable {
    let id = UUID()
    let rubric: Classroom.Rubric
}

private struct CLDraftAsk: Identifiable {
    let id: String
    let title: String
}

/// The grade form, with a button that drafts the feedback from the rubric's marks and the teacher's words (0687).
@MainActor private func gradeAction(_ d: Classroom.Desk, _ w: Classroom.StudentWork) -> SafetyAction {
    var action = SafetyAction(Classroom.gradeForm(d, w))
    let assignment = d.assignment.id, student = w.studentID, rows = w.assignment.rubric.map(\.id)
    action.helper = SafetyHelper(button: "Draft feedback with AI", note: "From your rubric marks and your words. The student's work is not sent. It never gives a score.", field: "fb") { values in
        let got = await leDraft(TeacherDrafts.feedbackBody(assignment: assignment, student: student, rows: rows, values: values))
        return (got.feedback, got.problem)
    }
    return action
}

/// A rubric AI drafts from one assignment's directions (0687). It opens in the rubric editor, and nothing is saved until the
/// teacher reads it and saves it there.
private struct CLDraftRubricView: View {
    let ask: CLDraftAsk
    let finished: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var got: Classroom.Rubric?
    @State private var problem: String?

    var body: some View {
        if let got {
            CLRubricEditor(rubric: got, byAI: true, finished: finished)
        } else {
            Form {
                Section {
                    if let problem { Text(problem) } else { HStack { ProgressView(); Text("Writing. This can take a minute.") } }
                } footer: {
                    Text("The model gets this assignment's directions and its TEKS, and nothing about a student.")
                }
            }
            .glassList()
            .navigationTitle("Draft a rubric with AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task {
                let reply = await leDraft(TeacherDrafts.rubricBody(assignment: ask.id))
                if let rubric = reply.rubric { got = rubric } else { problem = reply.problem ?? TeacherDrafts.none }
            }
        }
    }
}

/// The TEKS a row or a question shows, picked from the district's list.
struct CLTeksPicker: View {
    let standards: [LearningScreens.Standard]
    @Binding var pick: String

    var body: some View {
        Picker("TEKS", selection: $pick) {
            Text("None").tag("")
            if !pick.isEmpty, !standards.contains(where: { $0.id == pick }) { Text("The one it has").tag(pick) }
            ForEach(standards) { s in Text(s.pickerWords).tag(s.id) }
        }
        .pickerStyle(.navigationLink)
    }
}

private struct CLRubricEditor: View {
    @State var rubric: Classroom.Rubric
    /// AI drafted it, so it has to be read before it can be saved.
    var byAI = false
    let finished: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var standards: [LearningScreens.Standard] = []
    @State private var read = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            if byAI {
                Section {
                    Label(TeacherDrafts.note, systemImage: "exclamationmark.bubble").font(.footnote)
                    Toggle("I read every row", isOn: $read)
                } footer: {
                    Text("Nothing is saved yet. Once you save it, choose it under Choose its rubric.")
                }
            }
            Section {
                TextField("Name", text: $rubric.title)
                Toggle("Every teacher in the district may use and copy it", isOn: $rubric.shared)
            }
            ForEach(rubric.criteria.indices, id: \.self) { i in
                row(i)
            }
            Section {
                Button("Add a row") {
                    let same = (rubric.criteria.last?.levels ?? Classroom.fourLevels).map { Classroom.Level(points: $0.points, label: $0.label) }
                    rubric.criteria.append(Classroom.Criterion(levels: same))
                }
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            Section {
                Button { Task { await save() } } label: { if working { ProgressView() } else { Text("Save").fontWeight(.semibold) } }
                    .disabled(working || rubric.problem != nil || (byAI && !read))
            } footer: {
                if let needed = rubric.problem { Text(needed) }
            }
        }
        .navigationTitle(rubric.id.isEmpty ? "New rubric" : "Edit the rubric")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .task { standards = LearningScreens.Teks(json: (try? await leCall(.learning_app_teks)) ?? .null).standards.filter(\.active) }
    }

    /// A row or a level that may just have been removed: a field still on the screen reads an empty one.
    private func criterion(_ i: Int) -> Binding<Classroom.Criterion> {
        Binding(get: { rubric.criteria.indices.contains(i) ? rubric.criteria[i] : Classroom.Criterion(levels: []) },
                set: { if rubric.criteria.indices.contains(i) { rubric.criteria[i] = $0 } })
    }

    private func level(_ i: Int, _ j: Int) -> Binding<Classroom.Level> {
        let row = criterion(i)
        return Binding(get: { row.wrappedValue.levels.indices.contains(j) ? row.wrappedValue.levels[j] : Classroom.Level(points: 0, label: "") },
                       set: { if row.wrappedValue.levels.indices.contains(j) { row.wrappedValue.levels[j] = $0 } })
    }

    private func row(_ i: Int) -> some View {
        let row = criterion(i)
        return Section {
            TextField("What you look at", text: row.title)
            TextField("More about it (optional)", text: row.about, axis: .vertical)
            CLTeksPicker(standards: standards, pick: Binding(get: { row.wrappedValue.standard ?? "" }, set: { row.wrappedValue.standard = $0.isEmpty ? nil : $0 }))
            ForEach(row.wrappedValue.levels.indices, id: \.self) { j in
                let shown = level(i, j)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField("Points", value: shown.points, format: .number)
                            .keyboardType(.decimalPad)
                            .frame(width: 64)
                            .accessibilityLabel("Points, level \(j + 1)")
                        TextField("Name of the level", text: shown.label)
                        Button {
                            if row.wrappedValue.levels.indices.contains(j) { row.wrappedValue.levels.remove(at: j) }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove level \(j + 1)")
                    }
                    TextField("What it looks like (optional)", text: shown.about, axis: .vertical).font(.footnote)
                }
            }
            Button("Add a level") { row.wrappedValue.levels.append(Classroom.Level(points: 0, label: "")) }
            if rubric.criteria.count > 1 {
                Button("Remove the row", role: .destructive) { if rubric.criteria.indices.contains(i) { rubric.criteria.remove(at: i) } }
            }
        } header: {
            Text("Row \(i + 1)")
        }
    }

    private func save() async {
        working = true
        defer { working = false }
        do {
            let reply = try await leCall(.save_rubric, rubric.saveArgs)
            if let refused = LearningScreens.refusal(reply) { problem = refused } else { finished() }
        } catch {
            problem = Assistant.message(error)
        }
    }
}
