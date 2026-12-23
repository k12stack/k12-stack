import Foundation
import K12StackCore
import PDFKit
import UIKit
import Vision

/// A district's own file, read into a sheet on the phone (0542). Nothing here talks to the server: only the names of the
/// columns and the shapes under them are sent, by the screen that asks what the file is.
enum SetupFileReader {
    static let mostBytes = 25 * 1024 * 1024
    static let mostPages = 200
    /// Pages with no words of their own, read as pictures.
    static let mostScannedPages = 20

    /// The sheets in the file, or what to tell the person.
    static func tables(_ url: URL) async -> (tables: [SetupTable], problem: String?) {
        let opened = url.startAccessingSecurityScopedResource()
        defer { if opened { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > mostBytes {
            return ([], String(localized: "That file is too large to read on the phone. Load it on the website."))
        }
        guard let data = try? Data(contentsOf: url) else {
            return ([], String(localized: "That file could not be read. Choose it again, or save it to Files first."))
        }
        let ext = url.pathExtension.lowercased()
        if ext == "xls" || ext == "doc" {
            return ([], String(localized: "That is an older kind of file. Open it and save it as Excel (.xlsx), Word (.docx) or CSV, then choose it again."))
        }
        return await Task.detached(priority: .userInitiated) { () -> (tables: [SetupTable], problem: String?) in
            do {
                let found = try ext == "pdf" ? [pdf(data)] : SetupFiles.tables(data, ext: ext)
                for table in found { try SetupFiles.check(table) }
                return (found, nil)
            } catch let problem as SetupFiles.Problem {
                return ([], String(localized: String.LocalizationValue(problem.words)))
            } catch {
                return ([], String(localized: String.LocalizationValue(SetupFiles.Problem.empty.words)))
            }
        }.value
    }

    /// A PDF's table, from where each word stands on the page. A scanned page is read as a picture.
    private static func pdf(_ data: Data) throws -> SetupTable {
        guard let pdf = PDFDocument(data: data) else { throw SetupFiles.Problem.empty }
        guard !pdf.isLocked else { throw SetupFiles.Problem.office(.locked) }
        var words: [SetupFiles.Word] = []
        var scanned = 0
        for index in 0..<min(pdf.pageCount, mostPages) {
            guard let page = pdf.page(at: index) else { continue }
            let found = Self.words(of: page, at: index)
            if found.count >= 3 {
                words += found
            } else if scanned < mostScannedPages {
                scanned += 1
                words += seen(on: page, at: index)
            }
        }
        return try SetupFiles.table(words: words)
    }

    private static func words(of page: PDFPage, at index: Int) -> [SetupFiles.Word] {
        guard let text = page.string, !text.isEmpty else { return [] }
        let whole = text as NSString
        let height = page.bounds(for: .mediaBox).maxY
        var out: [SetupFiles.Word] = []
        var start = 0
        func take(_ end: Int) {
            guard end > start else { return }
            let range = NSRange(location: start, length: end - start)
            guard let bounds = page.selection(for: range)?.bounds(for: page), bounds.width > 0 else { return }
            out.append(SetupFiles.Word(whole.substring(with: range), page: index, left: Double(bounds.minX), right: Double(bounds.maxX),
                                       middle: Double(height - bounds.midY), height: Double(bounds.height)))
        }
        for at in 0..<whole.length {
            guard let scalar = Unicode.Scalar(whole.character(at: at)), CharacterSet.whitespacesAndNewlines.contains(scalar) else { continue }
            take(at)
            start = at + 1
        }
        take(whole.length)
        return out
    }

    /// The words on a scanned page, read on the phone. Each line Vision finds is one cell.
    private static func seen(on page: PDFPage, at index: Int) -> [SetupFiles.Word] {
        let box = page.bounds(for: .mediaBox)
        let scale = min(2, 2400 / max(box.width, box.height, 1))
        let picture = page.thumbnail(of: CGSize(width: box.width * scale, height: box.height * scale), for: .mediaBox)
        guard let jpeg = picture.jpegData(compressionQuality: 0.9) else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(data: jpeg).perform([request])
        return (request.results ?? []).compactMap { line in
            guard let text = line.topCandidates(1).first?.string else { return nil }
            // Vision counts from the bottom left, in parts of the page
            let b = line.boundingBox
            return SetupFiles.Word(text, page: index, left: Double(b.minX) * 1000, right: Double(b.maxX) * 1000,
                                   middle: Double(1 - b.midY) * 1300, height: Double(b.height) * 1300)
        }
    }
}
