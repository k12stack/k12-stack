import K12StackCore
import SwiftUI
import UIKit
import VisionKit

// The picture view for young children (0692): a badge or a picture, then today's class work, one thing at a time. Nobody is
// signed in on these screens. Every call goes through Backend.childCall, which sends no one's sign-in, and the child's word is
// held in memory alone, so leaving the app signs them out. The website has the same view at /class (app/class/class.js).

/// What a child is looking at, and what they have done since they came in.
@MainActor
@Observable
final class PictureClassModel {
    enum Step: Equatable {
        case loading, door, camera, work, quiz, sending, done, teachers
        /// The two secret pictures, after a child tapped theirs.
        case two(String)
        case making(PictureClass.Way)
        /// Look at it before it goes.
        case sure(PictureClass.Way)
    }

    private(set) var step: Step = .loading
    private(set) var faces: [PictureClass.Icon] = []
    private(set) var pictures: [PictureClass.Icon] = []
    private(set) var today: PictureClass.Today?
    private(set) var index = 0
    private(set) var questions: [PictureClass.Question] = []
    private(set) var asked = 0
    private(set) var answers: [String: JSONValue] = [:]
    private(set) var made: Data?
    private(set) var seconds: Int?
    private(set) var problem: String?
    var two: [String] = []
    var language: AppLanguage

    /// The device's word, when a teacher opened a class here. A badge works without one.
    let device: String?
    private var session: String?
    private var images: [String: UIImage] = [:]
    private var idle: Task<Void, Never>?

    init(device: String?, language: AppLanguage) {
        self.device = device
        self.language = language
    }

    var signedIn: Bool { session != nil }
    var item: PictureClass.Item? {
        guard let today, today.items.indices.contains(index) else { return nil }
        return today.items[index]
    }
    var question: PictureClass.Question? { questions.indices.contains(asked) ? questions[asked] : nil }

    func say(_ key: String) -> String { PictureClass.say(key, language) }

    // MARK: Asking

    private func ask(_ call: ServerCall, _ args: JSONValue) async -> (PictureClass.Answer, JSONValue) {
        let reply: JSONValue
        do {
            reply = try await Backend.shared.childCall(call, args)
        } catch {
            reply = .object(["allowed": .bool(false), "reason": .string(say("no_signal"))])
        }
        return (PictureClass.Answer(json: reply), reply)
    }

    /// Back to the first screen when the device or the session is worth nothing any more.
    private func over(_ answer: PictureClass.Answer) async -> Bool {
        guard answer.over else { return false }
        await door(saying: answer.reason)
        return true
    }

    // MARK: Coming in

    func door(saying words: String? = nil) async {
        session = nil
        today = nil
        made = nil
        seconds = nil
        images = [:]
        questions = []
        answers = [:]
        two = []
        idle?.cancel()
        if let device {
            let (answer, _) = await ask(.public_picture_faces, PictureClass.faces(device))
            faces = answer.faces
            problem = (words ?? (answer.allowed ? nil : answer.reason)).map { PictureClass.reason($0, language) }
        } else {
            problem = words.map { PictureClass.reason($0, language) }
        }
        step = .door
    }

    func look() {
        problem = nil
        step = .camera
    }

    func badge(_ read: String) async {
        guard step == .camera || step == .door, let code = PictureClass.badge(in: read) else { return }
        step = .loading
        let (answer, _) = await ask(.public_picture_badge, PictureClass.badge(code, device: device))
        await letIn(answer)
    }

    func tap(_ icon: String, with two: [String]? = nil) async {
        guard let device else { return }
        let (answer, _) = await ask(.public_picture_tap, PictureClass.tap(device, icon: icon, two: two))
        if answer.needsTwo || answer.stays {
            if answer.needsTwo { pictures = answer.pictures }
            self.two = []
            problem = answer.stays ? PictureClass.reason(answer.reason, language) : nil
            step = .two(icon)
            return
        }
        await letIn(answer)
    }

    private func letIn(_ answer: PictureClass.Answer) async {
        guard answer.allowed, let word = answer.session else { return await door(saying: answer.reason) }
        session = word
        await work()
        stir()
    }

    func bye() async {
        if let session { _ = await ask(.public_picture_bye, PictureClass.session(session)) }
        await door()
    }

    func teachers() { step = .teachers }

    /// On a device children share, the next child must not find the last one's work open.
    func stir() {
        idle?.cancel()
        guard device != nil, session != nil else { return }
        idle = Task { [weak self] in
            try? await Task.sleep(for: .seconds(300))
            guard !Task.isCancelled else { return }
            await self?.bye()
        }
    }

    // MARK: Today's work

    func work(saying words: String? = nil) async {
        guard let session else { return await door() }
        let (answer, json) = await ask(.public_picture_today, PictureClass.session(session))
        if await over(answer) { return }
        guard answer.allowed else { return await door(saying: answer.reason) }
        let read = PictureClass.Today(json: json)
        today = read
        index = read.first
        show(saying: words)
    }

    private func show(saying words: String? = nil) {
        problem = words.map { PictureClass.reason($0, language) }
        made = nil
        seconds = nil
        step = .work
    }

    func back() { show() }

    func move(_ by: Int) {
        guard let count = today?.items.count, count > 0 else { return }
        index = (index + by + count) % count
        show()
    }

    func nextPiece() {
        if let next = today?.next(after: index) { index = next }
        show()
    }

    /// A picture on the work: one of the demo's own, or read with the child's word.
    func image(_ picture: PictureClass.Picture) async -> UIImage? {
        if let have = images[picture.id] { return have }
        guard let session else { return nil }
        let data: Data?
        if let sample = picture.sample {
            data = try? await Backend.shared.readStored(StoredFile(bucket: "", path: sample))
        } else {
            data = try? await Backend.shared.childFile(.pictureFilesSee, PictureClass.see(session, picture: picture.id))
        }
        guard let data, let image = UIImage(data: data) else { return nil }
        images[picture.id] = image
        return image
    }

    // MARK: Making something

    func start(_ way: PictureClass.Way) async {
        problem = nil
        // The demo never uses a visitor's camera or microphone: it shows our own photo and our own tune (0548)
        guard today?.madeUp == true, way != .draw else {
            step = .making(way)
            return
        }
        step = .loading
        if let data = try? await Backend.shared.readStored(StoredFile(bucket: "", path: way.sample.path)) {
            keep(data, way: way, seconds: way == .voice ? 3 : nil)
        } else {
            show(saying: say("no_signal"))
        }
    }

    func keep(_ data: Data, way: PictureClass.Way, seconds: Int? = nil) {
        made = data
        self.seconds = seconds
        step = .sure(way)
    }

    func turnIn(_ way: PictureClass.Way) async {
        guard let session, let item, let made else { return }
        step = .sending
        let kept: PictureClass.Answer
        if today?.madeUp == true {
            // Our own file goes in place of what a visitor drew, and theirs is not sent
            guard let ours = try? await Backend.shared.readStored(StoredFile(bucket: "", path: way.sample.path)) else { return show(saying: say("no_signal")) }
            kept = await ask(.public_picture_add, PictureClass.sample(session, item: item.id, way: way, sha256: PhotoPrep.sha256(ours), bytes: ours.count)).0
        } else {
            do {
                let reply = try await Backend.shared.childFile(.pictureFilesAdd, PictureClass.made(session, item: item.id, way: way, data: made, seconds: way == .voice ? seconds : nil))
                kept = PictureClass.Answer(json: try JSONValue.parse(reply))
            } catch {
                return show(saying: say("no_signal"))
            }
        }
        if await over(kept) { return }
        guard kept.allowed, let file = kept.id else { return show(saying: kept.reason) }
        let (answer, _) = await ask(.public_picture_turn_in, PictureClass.turnIn(session, item: item.id, file: file))
        if await over(answer) { return }
        guard answer.allowed else { return show(saying: answer.reason) }
        finished()
    }

    private func finished() {
        if today?.items.indices.contains(index) == true { today?.items[index].finish() }
        made = nil
        seconds = nil
        step = .done
    }

    // MARK: A quiz of taps

    func quiz() async {
        guard let session, let item else { return }
        problem = nil
        let (answer, json) = await ask(.public_picture_quiz, PictureClass.session(session, item: item.id))
        if await over(answer) { return }
        let read = PictureClass.Question.list(json)
        guard answer.allowed, !read.isEmpty else {
            if json["done"]?.bool == true, today?.items.indices.contains(index) == true { today?.items[index].finish() }
            return show(saying: answer.reason)
        }
        questions = read
        answers = [:]
        asked = 0
        step = .quiz
    }

    func choose(_ choice: PictureClass.Choice) {
        guard let question else { return }
        answers[question.id] = choice.value
    }

    func earlier() { asked = max(0, asked - 1) }

    func later() async {
        if asked + 1 < questions.count {
            asked += 1
            return
        }
        if let missing = questions.firstIndex(where: { answers[$0.id] == nil }) {
            asked = missing
            return
        }
        guard let session, let item else { return }
        step = .sending
        let (answer, _) = await ask(.public_picture_quiz_in, PictureClass.answers(session, item: item.id, answers))
        if await over(answer) { return }
        guard answer.allowed else { return show(saying: answer.reason) }
        finished()
    }
}

// MARK: - The screens

struct PictureClassView: View {
    @State private var model: PictureClassModel
    /// Closes the class on this device. Nil on a child's own device, where there is nothing to close.
    private let close: (() -> Void)?
    @Environment(\.scenePhase) private var scenePhase

    init(device: String?, language: AppLanguage, close: (() -> Void)? = nil) {
        _model = State(initialValue: PictureClassModel(device: device, language: language))
        self.close = close
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                PCTop(model: model)
                if let problem = model.problem {
                    Label { Text(verbatim: problem) } icon: { Image(systemName: "exclamationmark.bubble.fill") }
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .pane()
                }
                screen
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemBackground))
        .privacySensitive()
        .simultaneousGesture(TapGesture().onEnded { model.stir() })
        .task { if model.step == .loading { await model.door() } }
        .onChange(of: scenePhase) { _, phase in
            // Put away: the next person to pick it up starts at the first screen
            if phase == .background, model.signedIn { Task { await model.bye() } }
        }
        .onDisappear { ReadAloud.shared.stop() }
    }

    @ViewBuilder private var screen: some View {
        switch model.step {
        case .loading:
            ProgressView().controlSize(.large).padding(60)
        case .sending:
            PCTitle(text: model.say("sending"))
            ProgressView().controlSize(.large).padding(40)
        case .door:
            PCDoor(model: model, close: close)
        case .camera:
            PCCamera(model: model)
        case .two(let icon):
            PCTwo(model: model, icon: icon)
        case .work:
            PCWork(model: model)
        case .making(.draw):
            PCDraw(model: model)
        case .making(.photo):
            PCPhoto(model: model)
        case .making(.voice):
            PCVoice(model: model)
        case .sure(let way):
            PCSure(model: model, way: way)
        case .quiz:
            PCQuiz(model: model)
        case .done:
            PCDone(model: model)
        case .teachers:
            PCTitle(text: model.say("teachers"))
            Text(verbatim: model.say("teachers_say")).font(.title3)
            PCButton(text: model.say("stay"), symbol: "checkmark", strong: true) { Task { await model.door() } }
            PCButton(text: model.say("close"), symbol: "xmark") { close?() }
        }
    }
}

// MARK: Pieces every screen uses

private struct PCTitle: View {
    let text: String
    var body: some View {
        Text(verbatim: text)
            .font(.largeTitle.weight(.bold))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A big button with a picture and a word. Strong is the next thing to do.
private struct PCButton: View {
    let text: String
    let symbol: String
    var strong = false
    var disabled = false
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            Label { Text(verbatim: text) } icon: { Image(systemName: symbol) }
                .font(.title2.weight(.bold))
                .frame(maxWidth: .infinity, minHeight: 72)
        }
        .modifier(PCShape(strong: strong))
        .disabled(disabled)
    }
}

private struct PCShape: ViewModifier {
    let strong: Bool
    func body(content: Content) -> some View {
        if strong { content.buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 20)) } else { content.buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 20)) }
    }
}

/// Something to pick: a thick edge and a check mark say it is picked, never the color alone.
private struct PCPick<Content: View>: View {
    let picked: Bool
    let press: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        Button(action: press) {
            content()
                .frame(maxWidth: .infinity, minHeight: 110)
                .padding(8)
                .overlay(alignment: .topTrailing) {
                    if picked { Image(systemName: "checkmark.circle.fill").font(.title).padding(8).accessibilityHidden(true) }
                }
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.primary, lineWidth: picked ? 7 : 2) }
                .contentShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

/// Who is here, reading out loud, and the other language.
private struct PCTop: View {
    let model: PictureClassModel
    @State private var reading: Task<Void, Never>?

    var body: some View {
        HStack(spacing: 12) {
            if let today = model.today, let me = today.me {
                Text(verbatim: me.icon).font(.system(size: 44)).accessibilityHidden(true)
                Text(verbatim: today.name ?? me.word(model.language)).font(.title2.weight(.bold))
            }
            Spacer(minLength: 0)
            Button {
                if reading == nil { read() } else { stop() }
            } label: {
                Label { Text(verbatim: model.say(reading == nil ? "listen" : "stop")) } icon: { Image(systemName: reading == nil ? "speaker.wave.2.fill" : "stop.fill") }
                    .frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
            Button {
                stop()
                model.language = model.language == .spanish ? .english : .spanish
            } label: {
                Text(verbatim: model.language == .spanish ? "English" : "Español").frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
        .font(.headline)
        .onChange(of: model.step) { _, _ in stop() }
    }

    private func read() {
        let words = lines
        let languages = words.map { SchoolReading.language($0) ?? model.language }
        reading = Task {
            await ReadAloud.shared.read(words, in: languages) { _ in }
            guard !Task.isCancelled else { return }
            reading = nil
        }
    }

    private func stop() {
        guard let reading else { return }
        reading.cancel()
        self.reading = nil
        ReadAloud.shared.stop()
    }

    /// What is on the screen, in the order a child would point at it.
    private var lines: [String] {
        var out: [String] = []
        if let problem = model.problem { out.append(problem) }
        switch model.step {
        case .door:
            out.append(model.say(model.faces.isEmpty ? "badge" : "tap"))
            out += model.faces.map { $0.label(model.language) }
        case .camera: out.append(model.say("hold"))
        case .two:
            out.append(model.say("two"))
            out += model.pictures.map { $0.word(model.language) }
        case .work:
            guard let item = model.item else { return out + [model.say("none")] }
            if model.today?.allDone == true { out.append(model.say("all_done")) }
            out.append(item.title)
            if let note = item.note { out.append(model.say("teacher_said") + ": " + note) }
            out += item.pictures.compactMap(\.words)
            if let words = item.words { out.append(words) }
            if item.done { out.append(model.say("did")) } else if !item.isQuiz { out += (model.today?.ways ?? []).map { model.say($0.rawValue) } }
        case .quiz:
            guard let question = model.question else { return out }
            out.append(question.words)
            out += question.pictures.compactMap(\.words)
            out += question.choices(model.language).map(\.words)
        case .making(let way): out.append(model.say(way.rawValue))
        case .sure: out.append(model.say("turn_in"))
        case .done: out.append(model.say("done"))
        case .teachers: out.append(model.say("teachers_say"))
        case .loading, .sending: break
        }
        return out.filter { !$0.isEmpty }
    }
}

private struct PCBye: View {
    let model: PictureClassModel
    var body: some View {
        if model.signedIn {
            Button { Task { await model.bye() } } label: {
                Label { Text(verbatim: model.say("bye")) } icon: { Image(systemName: "hand.wave.fill") }.font(.headline).frame(minHeight: 44)
            }
            .buttonStyle(.bordered)
        }
    }
}

private let pcColumns = [GridItem(.adaptive(minimum: 130), spacing: 14)]

// MARK: The door

private struct PCDoor: View {
    let model: PictureClassModel
    let close: (() -> Void)?

    var body: some View {
        PCTitle(text: model.say(model.faces.isEmpty ? "badge" : "tap"))
        if !model.faces.isEmpty {
            LazyVGrid(columns: pcColumns, spacing: 14) {
                ForEach(model.faces) { face in
                    PCPick(picked: false) { Task { await model.tap(face.key) } } content: {
                        VStack {
                            Text(verbatim: face.icon).font(.system(size: 64)).accessibilityHidden(true)
                            Text(verbatim: face.label(model.language)).font(.title3.weight(.bold))
                        }
                    }
                }
            }
        }
        PCButton(text: model.say(model.faces.isEmpty ? "camera" : "badge"), symbol: "qrcode.viewfinder", strong: model.faces.isEmpty) { model.look() }
        if model.device == nil {
            Text(verbatim: model.say("teachers_open")).font(.callout).foregroundStyle(.secondary)
        } else if close != nil {
            Button { model.teachers() } label: { Text(verbatim: model.say("teachers")).font(.headline).frame(minHeight: 44) }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

/// The camera, only after a press. It looks for a class badge and takes no picture.
private struct PCCamera: View {
    let model: PictureClassModel
    @State private var started = false

    private var live: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    var body: some View {
        if !started {
            PCTitle(text: model.say("badge"))
            Text(verbatim: model.say("camera_says")).font(.title3)
            PCButton(text: model.say("start"), symbol: "camera.fill", strong: true) { started = true }
        } else if live {
            PCTitle(text: model.say("hold"))
            TicketScanner { read in Task { await model.badge(read) } }
                .frame(height: 380)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .accessibilityLabel(Text(verbatim: model.say("hold")))
        } else {
            PCTitle(text: model.say("badge"))
            Text(verbatim: model.say(DataScannerViewController.isSupported ? "no_camera" : "no_reader")).font(.title3)
        }
        PCButton(text: model.say("back"), symbol: "chevron.left") { Task { await model.door() } }
    }
}

private struct PCTwo: View {
    let model: PictureClassModel
    let icon: String

    var body: some View {
        PCTitle(text: model.say("two"))
        LazyVGrid(columns: pcColumns, spacing: 14) {
            ForEach(model.pictures) { p in
                PCPick(picked: model.two.contains(p.key)) { model.two = PictureClass.pick(model.two, p.key) } content: {
                    VStack {
                        Text(verbatim: p.icon).font(.system(size: 56)).accessibilityHidden(true)
                        Text(verbatim: p.word(model.language)).font(.title3.weight(.bold))
                    }
                }
            }
        }
        PCButton(text: model.say("start"), symbol: "arrow.right", strong: true, disabled: model.two.count < 2) { Task { await model.tap(icon, with: model.two) } }
        PCButton(text: model.say("back"), symbol: "chevron.left") { Task { await model.door() } }
    }
}

// MARK: Today's work

private struct PCPictures: View {
    let model: PictureClassModel
    let pictures: [PictureClass.Picture]

    var body: some View {
        ForEach(pictures) { picture in PCPicture(model: model, picture: picture) }
    }
}

private struct PCPicture: View {
    let model: PictureClassModel
    let picture: PictureClass.Picture
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 340)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel(Text(verbatim: picture.words ?? model.say("picture")))
            } else if let words = picture.words {
                Text(verbatim: words).font(.title3)
            } else {
                ProgressView()   // an empty view would never ask for the picture
            }
        }
        .task(id: picture.id) { image = await model.image(picture) }
    }
}

private struct PCWork: View {
    let model: PictureClassModel

    private func symbol(_ way: PictureClass.Way) -> String {
        switch way {
        case .draw: return "pencil.and.scribble"
        case .photo: return "camera.fill"
        case .voice: return "mic.fill"
        }
    }

    var body: some View {
        if let item = model.item, let today = model.today {
            if today.allDone { Label { Text(verbatim: model.say("all_done")) } icon: { Image(systemName: "checkmark.circle.fill") }.font(.title3.weight(.bold)) }
            PCTitle(text: item.title)
            if item.done { Label { Text(verbatim: model.say("did")) } icon: { Image(systemName: "checkmark") }.font(.title2.weight(.bold)) }
            if let note = item.note { Text(verbatim: model.say("teacher_said") + ": " + note).font(.title3) }
            PCPictures(model: model, pictures: item.pictures)
            if let words = item.words { Text(verbatim: words).font(.title2) }
            if !item.done {
                if item.isQuiz {
                    PCButton(text: model.say("start"), symbol: "hand.point.up.left.fill", strong: true) { Task { await model.quiz() } }
                } else {
                    ForEach(today.ways) { way in
                        PCButton(text: model.say(way.rawValue), symbol: symbol(way)) { Task { await model.start(way) } }
                    }
                }
            }
            if today.items.count > 1 {
                HStack {
                    PCButton(text: model.say("back"), symbol: "chevron.left") { model.move(-1) }
                    Text(verbatim: "\(model.index + 1) / \(today.items.count)").font(.headline).monospacedDigit()
                    PCButton(text: model.say("next"), symbol: "chevron.right") { model.move(1) }
                }
            }
        } else {
            PCTitle(text: model.say("none"))
        }
        PCBye(model: model)
    }
}

private struct PCDone: View {
    let model: PictureClassModel
    var body: some View {
        Image(systemName: "checkmark.seal.fill").font(.system(size: 110)).accessibilityHidden(true)
        PCTitle(text: model.say("done"))
        if model.today?.allDone == true {
            Text(verbatim: model.say("all_done")).font(.title2)
        } else {
            PCButton(text: model.say("next"), symbol: "chevron.right", strong: true) { model.nextPiece() }
        }
        PCBye(model: model)
    }
}

// MARK: Making something

/// A page to draw on with a finger or a pencil. The strokes are the classroom's own (0592), kept here until they are turned in.
private struct PCDraw: View {
    let model: PictureClassModel
    @State private var strokes: [Classroom.Stroke] = []
    @State private var now: Classroom.Stroke?
    @State private var color = "black"

    private static let colors = ["black", "red", "blue", "green", "pink"]

    var body: some View {
        PCTitle(text: model.say("draw"))
        if model.today?.madeUp == true { Text(verbatim: model.say("sample_draw")).font(.callout) }
        GeometryReader { space in
            CLInk(strokes: strokes + (now.map { [$0] } ?? []))
                .frame(width: space.size.width, height: space.size.height)
                .background(Color.white)
                .contentShape(Rectangle())
                .gesture(draw(space.size))
        }
        .aspectRatio(4 / 3, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.secondary, lineWidth: 3) }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: model.say("draw")))
        .accessibilityAddTraits(.allowsDirectInteraction)
        HStack(spacing: 10) {
            ForEach(Self.colors, id: \.self) { c in
                Button { color = c } label: {
                    Circle().fill(CLInk.color(c)).frame(width: 36, height: 36)
                        .overlay { if color == c { Image(systemName: "checkmark").font(.headline.weight(.heavy)).foregroundStyle(Color.white) } }
                        .overlay(Circle().stroke(Color.primary, lineWidth: color == c ? 4 : 1).padding(-4))
                        .frame(minWidth: 52, minHeight: 52)
                }
                .accessibilityLabel(CLInk.name(c))
                .accessibilityAddTraits(color == c ? .isSelected : [])
            }
        }
        HStack {
            PCButton(text: model.say("undo"), symbol: "arrow.uturn.backward", disabled: strokes.isEmpty) { strokes.removeLast() }
            PCButton(text: model.say("clear"), symbol: "trash", disabled: strokes.isEmpty) { strokes = [] }
        }
        PCButton(text: model.say("next"), symbol: "chevron.right", strong: true, disabled: strokes.isEmpty) {
            if let picture = Self.picture(strokes) { model.keep(picture, way: .draw) }
        }
        PCButton(text: model.say("back"), symbol: "chevron.left") { model.back() }
    }

    private func draw(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard size.width > 0, size.height > 0 else { return }
                var line = now ?? Classroom.Stroke(color: color, width: 0.012)
                line.points.append(Classroom.Spot(min(max(value.location.x / size.width, 0), 1), min(max(value.location.y / size.height, 0), 1)))
                now = line
            }
            .onEnded { _ in
                guard let line = now else { return }
                now = nil
                model.stir()
                if strokes.count < Classroom.strokesMost { strokes.append(line.thin) }
            }
    }

    /// The drawing as a picture, on white, with nothing in it but the drawing.
    @MainActor static func picture(_ strokes: [Classroom.Stroke]) -> Data? {
        let size = CGSize(width: 1200, height: 900)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            for s in strokes {
                let line = UIBezierPath()
                let spots = s.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                guard let first = spots.first else { continue }
                line.move(to: first)
                if spots.count == 1 { line.addLine(to: CGPoint(x: first.x + 0.1, y: first.y)) }
                for p in spots.dropFirst() { line.addLine(to: p) }
                line.lineWidth = s.width * size.width
                line.lineCapStyle = .round
                line.lineJoinStyle = .round
                UIColor(CLInk.color(s.color)).setStroke()
                line.stroke()
            }
        }
    }
}

/// A photo of the page. It is redrawn before it leaves the device, so nothing goes with it but the picture.
private struct PCPhoto: View {
    let model: PictureClassModel
    @State private var taking = false

    var body: some View {
        PCTitle(text: model.say("photo"))
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            PCButton(text: model.say("take"), symbol: "camera.fill", strong: true) { taking = true }
                .fullScreenCover(isPresented: $taking) {
                    CameraPicker { image in
                        if let data = PhotoPrep.jpeg(from: image, longest: 1600) { model.keep(data, way: .photo) }
                    }
                    .ignoresSafeArea()
                }
        } else {
            Text(verbatim: model.say("no_camera")).font(.title3)
        }
        PCButton(text: model.say("back"), symbol: "chevron.left") { model.back() }
    }
}

/// Up to a minute of the child's voice, only where the district and the family allow it.
private struct PCVoice: View {
    let model: PictureClassModel
    @State private var recorder = VoiceRecorder()

    var body: some View {
        PCTitle(text: model.say("voice"))
        if recorder.recording {
            Text(verbatim: "● " + Duration.seconds(recorder.elapsed).formatted(.time(pattern: .minuteSecond))).font(.title.monospacedDigit())
            PCButton(text: model.say("stop"), symbol: "stop.fill", strong: true) { recorder.stop() }
        } else {
            if recorder.problem != nil { Text(verbatim: model.say("no_mic")).font(.title3) }
            PCButton(text: model.say("record"), symbol: "mic.fill", strong: true) {
                recorder.most = PictureClass.voiceMost
                Task { await recorder.start() }
            }
        }
        PCButton(text: model.say("back"), symbol: "chevron.left") { model.back() }
            .onChange(of: recorder.take) { _, take in
                if let take { model.keep(take.data, way: .voice, seconds: take.seconds) }
            }
            .onDisappear { recorder.discard() }
    }
}

private struct PCSure: View {
    let model: PictureClassModel
    let way: PictureClass.Way
    @State private var player = VoiceRecorder()

    var body: some View {
        PCTitle(text: model.say("turn_in") + "?")
        if model.today?.madeUp == true { Text(verbatim: model.say(way == .draw ? "sample_draw" : way == .photo ? "sample_photo" : "sample_voice")).font(.title3) }
        if let data = model.made {
            if way == .voice {
                PCButton(text: model.say("listen"), symbol: "play.fill") {
                    player.use(sample: data, seconds: model.seconds ?? 1)
                    player.play()
                }
                .onDisappear { player.discard() }
            } else if let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel(Text(verbatim: model.say("picture")))
            }
        }
        PCButton(text: model.say("turn_in"), symbol: "checkmark", strong: true) { Task { await model.turnIn(way) } }
        PCButton(text: model.say("again"), symbol: "arrow.counterclockwise") {
            if model.today?.madeUp == true, way != .draw { model.back() } else { Task { await model.start(way) } }
        }
    }
}

// MARK: A quiz of taps

private struct PCQuiz: View {
    let model: PictureClassModel

    var body: some View {
        if let question = model.question {
            PCTitle(text: question.words.isEmpty ? model.say("pick") : question.words)
            PCPictures(model: model, pictures: question.pictures)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 14)], spacing: 14) {
                ForEach(question.choices(model.language)) { choice in
                    PCPick(picked: model.answers[question.id] == choice.value) { model.choose(choice) } content: {
                        HStack(spacing: 12) {
                            if let symbol = choice.symbol { Image(systemName: symbol).font(.largeTitle).accessibilityHidden(true) }
                            Text(verbatim: choice.words).font(.title.weight(.bold)).multilineTextAlignment(.center)
                        }
                    }
                }
            }
            let last = model.asked + 1 == model.questions.count
            HStack {
                if model.asked > 0 { PCButton(text: model.say("back"), symbol: "chevron.left") { model.earlier() } }
                PCButton(text: model.say(last ? "turn_in" : "next"), symbol: last ? "checkmark" : "chevron.right", strong: true, disabled: model.answers[question.id] == nil) {
                    Task { await model.later() }
                }
            }
            Text(verbatim: "\(model.asked + 1) / \(model.questions.count)").font(.headline).monospacedDigit()
        }
        PCBye(model: model)
    }
}

// MARK: - Badges on paper

/// A sheet of class badges as a PDF on US Letter, twelve to a page: a picture, its word, the square code, and a first name only
/// when the district shows names. The website draws the same sheet (app/paper.js).
enum BadgePDF {
    @MainActor static func data(_ paper: Paper) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let badges = paper.badges
        let across = 3
        let down = 4
        let cell = CGSize(width: (page.width - 72) / CGFloat(across), height: (page.height - 72) / CGFloat(down))
        let middle = NSMutableParagraphStyle()
        middle.alignment = .center
        func write(_ words: String, _ font: UIFont, in box: CGRect) {
            (words as NSString).draw(in: box, withAttributes: [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: middle])
        }
        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            for (n, badge) in badges.enumerated() {
                let place = n % (across * down)
                if place == 0 { context.beginPage() }
                let box = CGRect(x: 36 + CGFloat(place % across) * cell.width, y: 36 + CGFloat(place / across) * cell.height, width: cell.width, height: cell.height).insetBy(dx: 5, dy: 5)
                let edge = UIBezierPath(roundedRect: box, cornerRadius: 8)
                edge.setLineDash([4, 4], count: 2, phase: 0)
                UIColor.gray.setStroke()
                edge.stroke()
                write(badge.icon, .systemFont(ofSize: 34), in: CGRect(x: box.minX, y: box.minY + 4, width: box.width, height: 42))
                write(badge.name ?? badge.word, .boldSystemFont(ofSize: 13), in: CGRect(x: box.minX, y: box.minY + 46, width: box.width, height: 18))
                if let code = TicketCode.image(badge.code) {
                    let side = min(box.width - 24, box.height - 72)
                    code.draw(in: CGRect(x: box.midX - side / 2, y: box.minY + 67, width: side, height: side))
                }
            }
        }
    }
}
