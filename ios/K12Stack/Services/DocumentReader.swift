import CryptoKit
import K12StackCore
import PDFKit
import SwiftUI
import UIKit
import Vision
import VisionKit

/// A document picked on the phone: a PDF from Files, a photo, or pages scanned with the camera. Its text is read on
/// the phone (PDFKit, or Vision for pictures) only to fill in the form; the file itself goes to the district as it is.
struct PickedDocument: Equatable, Sendable {
    let data: Data
    let ext: String
    let name: String
    let text: String
    let pages: Int

    var sha256: String { WorkOrderPhotos.hex(SHA256.hash(data: data)) }
    var uploaded: UploadedDocument? { UploadedDocument(sha256: sha256, ext: ext) }
    var isTooLarge: Bool { data.count > UploadedDocument.mostBytes }
}

enum DocumentReader {
    /// A file chosen in Files. Only kinds the district bucket takes are read.
    static func file(_ url: URL) async -> PickedDocument? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let ext = url.pathExtension.lowercased()
        if ext == "pdf" {
            guard let pdf = PDFDocument(data: data) else { return nil }
            var text = pdf.string ?? ""
            // A scanned PDF has no text layer: read its first pages as pictures.
            if text.trimmingCharacters(in: .whitespacesAndNewlines).count < 20 {
                text = await recognize(pageImages(pdf, most: 3))
            }
            return PickedDocument(data: data, ext: "pdf", name: url.lastPathComponent, text: text, pages: pdf.pageCount)
        }
        guard UploadedDocument.extensions.contains(ext), let image = UIImage(data: data) else { return nil }
        return await photo(image, name: url.lastPathComponent)
    }

    /// A photo of the page. Redrawn as a JPEG, so nothing of the original file goes along (no place, no camera).
    static func photo(_ image: UIImage, name: String = "Photo") async -> PickedDocument? {
        guard let jpeg = PhotoPrep.jpeg(from: image, longest: 3000) else { return nil }
        return PickedDocument(data: jpeg, ext: "jpg", name: name, text: await recognize([image]), pages: 1)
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
        return PickedDocument(data: pdf, ext: "pdf", name: "Scan", text: await recognize(pages), pages: pages.count)
    }

    static func pageImages(_ pdf: PDFDocument, most: Int) -> [UIImage] {
        (0..<min(pdf.pageCount, most)).compactMap { index in
            guard let page = pdf.page(at: index) else { return nil }
            let box = page.bounds(for: .mediaBox)
            return page.thumbnail(of: CGSize(width: box.width * 2, height: box.height * 2), for: .mediaBox)
        }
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
