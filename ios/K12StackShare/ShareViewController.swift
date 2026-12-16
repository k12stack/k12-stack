import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// K12 Stack in the Share sheet, for one photo. It keeps a smaller copy for the app and says to open K12 Stack,
/// which starts a new work order with it. It sends nothing itself and holds no sign-in.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let state = ShareState()
        let host = UIHostingController(rootView: ShareCard(state: state) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        host.didMove(toParent: self)

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) else {
            state.outcome = .failed
            return
        }
        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
            let kept = data.flatMap(SharedPhoto.jpeg(from:)).map(SharedPhoto.leave) ?? false
            Task { @MainActor in state.outcome = kept ? .saved : .failed }
        }
    }
}

@MainActor @Observable
final class ShareState {
    enum Outcome { case working, saved, failed }
    var outcome: Outcome = .working
}

private struct ShareCard: View {
    let state: ShareState
    var done: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            switch state.outcome {
            case .working:
                ProgressView("Getting the photo ready")
            case .saved:
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.tint)
                Text("Ready for a new work order")
                    .font(.headline)
                Text("Open K12 Stack to describe the problem and send it. Nothing is sent until you do.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
                Text("That photo could not be opened.")
                    .font(.headline)
            }
            Button("Done", action: done)
                .buttonStyle(.borderedProminent)
                .disabled(state.outcome == .working)
        }
        .padding(28)
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
