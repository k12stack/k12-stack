import K12StackCore
import PhotosUI
import SwiftUI
import UIKit

/// Help on one work order: the technician asks in words, by voice or with a photo. Apple Intelligence answers first,
/// on this phone, when it can and the person hasn't turned that off; nothing leaves the phone for that answer. With a
/// photo, when the phone can't answer, or when the person asks for it, ChatGPT or Claude answers through the
/// district's wo-help service, with the district's key or the person's own. The service sends the work order's facts,
/// never who asked for it or who has it, and filters personal details first. The answers are ideas: the technician
/// decides what is safe.
struct HelpChatView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let order: WorkOrder

    @State private var turns: [HelpTurn] = []
    @State private var draft = ""
    @State private var photo: Data?
    @State private var preview: UIImage?
    @State private var picked: PhotosPickerItem?
    @State private var camera = false
    @State private var asking = false
    @State private var problem: String?
    @State private var notSetUp: String?
    @State private var credit: String?
    @State private var speech = SpeechNotes()
    @State private var before = ""
    @State private var phoneProblem: String?

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(order.id): \(order.title)")
                                .font(.headline)
                            Text(model.helpOnPhoneFirst
                                 ? "Ask what to check, or add a photo of the equipment. Apple Intelligence answers first on this iPhone; a photo goes to ChatGPT or Claude. Don't photograph students or anything with a name on it."
                                 : "Ask what to check, or add a photo of the equipment. Don't photograph students or anything with a name on it.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(turns) { turn in
                        bubble(turn)
                            .id(turn.id)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                    }
                    if asking {
                        ProgressView("Thinking")
                            .id("thinking")
                    }
                    if let notSetUp {
                        Section {
                            Label(notSetUp, systemImage: "key.fill")
                                .foregroundStyle(.secondary)
                            Button("Open Settings") {
                                dismiss()
                                model.settingsOpen = true
                            }
                        }
                    }
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    if let last = turns.last, last.role == .helper, last.onPhone, !asking {
                        Button {
                            Task { await askService(PhoneHelp.forService(turns)) }
                        } label: {
                            Label("Ask ChatGPT or Claude", systemImage: "arrow.up.forward.circle")
                        }
                        .buttonStyle(.glass)
                        .listRowBackground(Color.clear)
                    }
                    if let phoneProblem, credit == nil {
                        Text(phoneProblem)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !turns.isEmpty, turns.contains(where: { $0.role == .helper }) {
                        Text(creditLine)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .glassList()
                .onChange(of: turns.count) {
                    if let last = turns.last { withAnimation { scroller.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            .safeAreaInset(edge: .bottom) { composer }
            .navigationTitle("Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: picked) { _, item in
                guard let item else { return }
                Task { await load(item) }
            }
            .onChange(of: speech.heard) { _, heard in
                guard !heard.isEmpty else { return }
                draft = before.isEmpty ? heard : before + " " + heard
            }
            .fullScreenCover(isPresented: $camera) {
                CameraPicker { image in take(image) }
                    .ignoresSafeArea()
            }
        }
    }

    private func bubble(_ turn: HelpTurn) -> some View {
        let mine = turn.role == .technician
        return HStack {
            if mine { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 4) {
                if !mine, turn.onPhone {
                    Label("Apple Intelligence on this iPhone", systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if turn.hasPhoto {
                    Label("Photo sent", systemImage: "photo")
                        .font(.footnote)
                }
                Text(turn.text)
                    .textSelection(.enabled)
            }
            .padding(12)
            .pane(radius: 18, tint: mine ? .accentColor : nil)
            if !mine { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(mine ? "You said" : "Help said")
        .accessibilityValue(turn.text)
    }

    private var composer: some View {
        VStack(spacing: 8) {
            if let preview {
                HStack {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                    Text("This photo goes with your next question.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Remove", role: .destructive) {
                        photo = nil
                        self.preview = nil
                        picked = nil
                    }
                    .font(.footnote)
                }
            }
            if let why = speech.problem {
                Text(why)
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
            HStack(alignment: .bottom, spacing: 10) {
                if model.me?.visitor != true {
                    Menu {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                camera = true
                            } label: {
                                Label("Take a photo", systemImage: "camera")
                            }
                        }
                        PhotosPicker(selection: $picked, matching: .images) {
                            Label("Choose a photo", systemImage: "photo.on.rectangle")
                        }
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.title3)
                    }
                    .accessibilityLabel("Add a photo")
                }
                TextField("Ask about this work order", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)
                Button {
                    if !speech.listening { before = draft }
                    Task { await speech.toggle(model.language) }
                } label: {
                    Image(systemName: speech.listening ? "stop.circle.fill" : "mic.fill")
                        .font(.title3)
                }
                .accessibilityLabel(speech.listening ? "Stop listening" : "Speak")
                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .disabled(asking || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Send")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    /// Who wrote the answers on screen. They are only ideas either way.
    private var creditLine: String {
        let phone = turns.contains { $0.role == .helper && $0.onPhone }
        let who: String
        switch (phone, credit) {
        case let (true, service?): who = String(localized: "Apple Intelligence on this iPhone and \(service)")
        case let (false, service?): who = service
        default: who = String(localized: "Apple Intelligence on this iPhone")
        }
        return String(localized: "Answers by \(who). They are only ideas: you decide what is safe and right, and lock out and tag out before you open equipment.")
    }

    private func send() async {
        if speech.listening { speech.stop() }
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        problem = nil
        let withPhoto = photo
        turns.append(HelpTurn(role: .technician, text: question, hasPhoto: withPhoto != nil))
        draft = ""
        before = ""
        // The phone answers first when it can: no photo (the phone's model reads words, not pictures), and the
        // person hasn't turned it off. Only the district's yes-or-no check goes to the server for this answer.
        if withPhoto == nil, model.helpOnPhoneFirst {
            asking = true
            do {
                let text = try await AppleIntelligence.helpAnswer(for: order, turns: turns, language: model.language)
                asking = false
                turns.append(HelpTurn(role: .helper, text: text, onPhone: true))
                phoneProblem = nil
                return
            } catch let AppleIntelligence.Problem.unavailable(why) {
                phoneProblem = why
            } catch {
                phoneProblem = nil
            }
            asking = false
        }
        await askService(turns)
    }

    /// ChatGPT or Claude, through the district's wo-help service.
    private func askService(_ sent: [HelpTurn]) async {
        guard !sent.isEmpty else { return }
        problem = nil
        asking = true
        defer { asking = false }
        let withPhoto = photo
        switch await model.askForHelp(workOrder: order.id, turns: sent, photoJPEG: withPhoto) {
        case let .answer(text, vendor, _, ownKey):
            turns.append(HelpTurn(role: .helper, text: text))
            credit = HelpChat.credit(vendor: vendor, ownKey: ownKey)
            notSetUp = nil
            photo = nil
            preview = nil
            picked = nil
        case let .notSetUp(why):
            notSetUp = why
        case let .refused(why):
            problem = why
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
            problem = "That photo could not be opened."
            return
        }
        take(image)
    }

    /// Made smaller before it goes anywhere: about 1,024 points on the long side, as a JPEG.
    private func take(_ image: UIImage) {
        let longest = max(image.size.width, image.size.height)
        let scale = longest > 1024 ? 1024 / longest : 1
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        photo = small.jpegData(compressionQuality: 0.7)
        preview = small
    }
}

/// The camera, for a photo of the equipment. The photo is not saved to the phone's library.
struct CameraPicker: UIViewControllerRepresentable {
    let taken: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(taken: taken, dismiss: { dismiss() })
    }

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let taken: (UIImage) -> Void
        let dismiss: () -> Void

        init(taken: @escaping (UIImage) -> Void, dismiss: @escaping () -> Void) {
            self.taken = taken
            self.dismiss = dismiss
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { taken(image) }
            dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}
