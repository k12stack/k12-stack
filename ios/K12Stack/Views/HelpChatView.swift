import K12StackCore
import PhotosUI
import SwiftUI
import UIKit

/// Help on one work order: the technician asks in words, by voice or with a photo, and ChatGPT or Claude answers
/// through the district's wo-help service, with the district's key or the person's own. The service sends the work
/// order's facts, never who asked for it or who has it. The answers are ideas: the technician decides what is safe.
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

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(order.id): \(order.title)")
                                .font(.headline)
                            Text("Ask what to check, or add a photo of the equipment. Don't photograph students or anything with a name on it.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(turns) { turn in
                        bubble(turn)
                            .id(turn.id)
                            .listRowSeparator(.hidden)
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
                    if let credit, !turns.isEmpty {
                        Text("Answers by \(credit). They are only ideas: you decide what is safe and right, and lock out and tag out before you open equipment.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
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
                if turn.hasPhoto {
                    Label("Photo sent", systemImage: "photo")
                        .font(.footnote)
                }
                Text(turn.text)
                    .textSelection(.enabled)
            }
            .padding(10)
            .background(mine ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 14))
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

    private func send() async {
        if speech.listening { speech.stop() }
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return }
        problem = nil
        let withPhoto = photo
        turns.append(HelpTurn(role: .technician, text: question, hasPhoto: withPhoto != nil))
        draft = ""
        before = ""
        asking = true
        defer { asking = false }
        switch await model.askForHelp(workOrder: order.id, turns: turns, photoJPEG: withPhoto) {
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
