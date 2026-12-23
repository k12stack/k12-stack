import CryptoKit
import K12StackCore
import PDFKit
import SwiftUI
import UIKit
import Vision
import VisionKit

/// A document picked on the phone: a PDF or an Office file from Files, a photo, or pages scanned with the camera. Its
/// text is read on the phone (PDFKit, Vision for pictures, OfficeText for Word, Excel and PowerPoint) only to fill in
/// the form; the file itself goes to the district as it is.
struct PickedDocument: Equatable, Hashable, Sendable {
    let data: Data
    let ext: String
    let name: String
    let text: String
    let pages: Int
    /// Pages with no words the phone could read.
    var unread = 0
    /// Changes nobody accepted, and comments, still in a Word file.
    var tracked = 0
    var comments = 0

    var sha256: String { WorkOrderPhotos.hex(SHA256.hash(data: data)) }
    var uploaded: UploadedDocument? { UploadedDocument(sha256: sha256, ext: ext) }
    var isTooLarge: Bool { data.count > UploadedDocument.mostBytes }
    var isPicture: Bool { UploadedDocument.pictures.contains(ext) }
    var isOffice: Bool { OfficeText.extensions.contains(ext) }
    var pagesRead: DocumentPages { DocumentPages(count: pages, unread: unread, tracked: tracked, comments: comments) }
}

enum DocumentReader {
    /// The most pages of one PDF read as pictures. Past this, a page without a text layer counts as not read.
    static let mostScannedPages = 40

    /// A file chosen in Files. Only kinds the district bucket takes are read. Throws UploadProblem with what to tell
    /// the person when the file can't be used.
    static func file(_ url: URL) async throws -> PickedDocument {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let unreadable = UploadProblem.said(String(localized: "That file could not be opened. Choose a PDF, a photo, or a Word, Excel or PowerPoint file."))
        // The size is checked before the file is opened, so a huge one is never loaded.
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > UploadedDocument.mostBytes {
            throw UploadProblem.said(String(localized: "That file is too large to send. Send a smaller copy."))
        }
        guard let data = try? Data(contentsOf: url) else { throw unreadable }
        let ext = url.pathExtension.lowercased()
        let name = url.lastPathComponent
        if ext == "pdf" {
            guard let pdf = PDFDocument(data: data) else { throw unreadable }
            guard !pdf.isLocked else { throw UploadProblem.said(String(localized: "That PDF has a password. Save a copy without one and choose it again.")) }
            let read = await words(of: pdf)
            return PickedDocument(data: data, ext: "pdf", name: name, text: read.text, pages: pdf.pageCount, unread: read.unread)
        }
        if OfficeText.extensions.contains(ext) {
            do {
                let office = try OfficeText.read(data, ext: ext)
                return PickedDocument(data: data, ext: ext, name: name, text: office.text, pages: office.pages,
                                      unread: office.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? office.pages : 0,
                                      tracked: office.tracked, comments: office.comments)
            } catch let problem as OfficeText.Problem {
                throw UploadProblem.said(problem.words)
            }
        }
        guard UploadedDocument.pictures.contains(ext), let image = UIImage(data: data), let picked = await photo(image, name: name) else { throw unreadable }
        return picked
    }

    /// The words of a PDF, page by page. A page with no text layer is a scan, so it is read as a picture.
    private static func words(of pdf: PDFDocument) async -> (text: String, unread: Int) {
        var parts: [String] = []
        var unread = 0
        var scanned = 0
        for index in 0..<pdf.pageCount {
            var text = pdf.page(at: index)?.string ?? ""
            if tooFewWords(text), scanned < mostScannedPages, let image = pageImage(pdf, index) {
                scanned += 1
                text = await recognize([image])
            }
            if tooFewWords(text) { unread += 1 }
            parts.append(text)
        }
        return (parts.joined(separator: "\n"), unread)
    }

    private static func tooFewWords(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count < 20
    }

    /// A photo of the page. Redrawn as a JPEG, so nothing of the original file goes along (no place, no camera).
    /// One of our made-up papers (0548), exactly as it is: its fingerprint is how the server knows it.
    static func madeUp(_ paper: MadeUpFile, _ data: Data) async throws -> PickedDocument {
        if UploadedDocument.pictures.contains(paper.ext), let image = UIImage(data: data) {
            let text = await recognize([image])
            return PickedDocument(data: data, ext: paper.ext, name: paper.title, text: text, pages: 1, unread: tooFewWords(text) ? 1 : 0)
        }
        let place = FileManager.default.temporaryDirectory.appendingPathComponent(paper.file)
        try data.write(to: place, options: .atomic)
        defer { try? FileManager.default.removeItem(at: place) }
        return try await file(place)
    }

    static func photo(_ image: UIImage, name: String = "Photo") async -> PickedDocument? {
        guard let jpeg = PhotoPrep.jpeg(from: image, longest: 3000) else { return nil }
        let text = await recognize([image])
        return PickedDocument(data: jpeg, ext: "jpg", name: name, text: text, pages: 1, unread: tooFewWords(text) ? 1 : 0)
    }

    /// Pages from the document camera, kept together as one PDF.
    static func scan(_ pages: [UIImage]) async -> PickedDocument? {
        guard !pages.isEmpty else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let pdf = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            for page in pages {
                context.beginPage()
                let scale = min(bounds.width / max(page.size.width, 1), bounds.height / max(page.size.height, 1))
                let size = CGSize(width: page.size.width * scale, height: page.size.height * scale)
                page.draw(in: CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                                     width: size.width, height: size.height))
            }
        }
        var parts: [String] = []
        for page in pages { parts.append(await recognize([page])) }
        return PickedDocument(data: pdf, ext: "pdf", name: "Scan", text: parts.joined(separator: "\n"), pages: pages.count,
                              unread: parts.filter(tooFewWords).count)
    }

    private static func pageImage(_ pdf: PDFDocument, _ index: Int) -> UIImage? {
        guard let page = pdf.page(at: index) else { return nil }
        let box = page.bounds(for: .mediaBox)
        // A page drawn on a huge sheet is read at a size the phone can hold.
        let scale = min(2, 2400 / max(box.width, box.height, 1))
        return page.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .mediaBox)
    }

    /// The words on the pictures, top to bottom, read on the phone. Each picture goes over as JPEG bytes, which
    /// keep its orientation, so the reading runs off the main thread.
    static func recognize(_ images: [UIImage]) async -> String {
        let pages = images.compactMap { $0.jpegData(compressionQuality: 0.9) }
        return await Task.detached(priority: .userInitiated) { () -> String in
            pages.compactMap { page -> String? in
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = false
                try? VNImageRequestHandler(data: page).perform([request])
                return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
            }
            .joined(separator: "\n")
        }.value
    }
}

/// The document camera: finds the page's edges and straightens it.
struct DocumentCamera: UIViewControllerRepresentable {
    let done: ([UIImage]) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let camera = VNDocumentCameraViewController()
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(done: done, dismiss: { dismiss() })
    }

    // VisionKit calls the delegate on the main thread but does not mark it so; @preconcurrency says that.
    @MainActor
    final class Coordinator: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
        let done: ([UIImage]) -> Void
        let dismiss: () -> Void

        init(done: @escaping ([UIImage]) -> Void, dismiss: @escaping () -> Void) {
            self.done = done
            self.dismiss = dismiss
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            done((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
            dismiss()
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            dismiss()
        }
    }
}
