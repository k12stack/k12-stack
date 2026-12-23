import K12StackCore
import PDFKit
import SwiftUI

// Reading a file of a set of records to release (Public Information › Release, 0371) on the phone, with PDFKit: the
// original as it arrived, or exactly what goes out. It comes from the district's pir-release service, which asks the database
// as this person and logs the opening; an approver opens each file that goes out before the database lets them approve.
// Nothing is kept on the phone, and it is hidden from screenshots of the app switcher.

/// What a file's link opens: reading it, marking it, or adding a record to the set.
struct ReleaseFileDestination: View {
    let file: PlanningPublicScreens.FileLink
    let title: String

    var body: some View {
        switch file.which {
        case .original, .released: ReleaseFileView(file: file, title: title)
        case .mark: ReleaseMarkView(request: file.request ?? "", file: file.file, title: title)
        case .add: ReleaseAddView(request: file.request ?? "", found: file.file == "new" ? nil : file.file, title: file.file == "new" ? "" : title)
        }
    }
}

struct ReleaseFileView: View {
    let file: PlanningPublicScreens.FileLink
    let title: String
    @State private var document: PDFDocument?
    @State private var problem: String?

    var body: some View {
        Group {
            if let document {
                ReleasePages(document: document)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityLabel(Text(title))
            } else if let problem {
                ContentUnavailableView("The file could not be opened", systemImage: "exclamationmark.triangle", description: Text(problem))
            } else {
                ProgressView("Opening the file")
            }
        }
        .privacySensitive()
        .navigationTitle(file.label)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        guard document == nil else { return }
        do {
            let bytes = try await Backend.shared.downloadReleaseFile(file.file, which: file.which.rawValue)
            if let pdf = PDFDocument(data: bytes) {
                document = pdf
                problem = nil
            } else {
                problem = String(localized: "The file isn't a PDF this phone can read.")
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct ReleasePages: UIViewRepresentable {
    let document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.document = document
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}
