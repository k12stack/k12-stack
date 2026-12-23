import CryptoKit
import K12StackCore
import PDFKit
import SwiftUI
import UIKit

// Marking what to take out of a record, and making the copy that goes out, on the phone (Public Information › Release, 0371). The
// same steps as the website's marker: draw a box on the page or find words, choose the reason, then make the copy. The phone draws
// each page as a picture, paints the marked boxes black in the picture itself, and writes a new PDF of nothing but those pictures
// (PicturePdf), so the words under a mark are not in it. The likely personal details are found on the phone
// (PersonalDetails); no word of the record is sent anywhere. The database checks the marks, and the district's service
// checks the copy again before it ever leaves.

private enum ReleaseCopy {
    /// Dots an inch in the copy, as on the website, kept under what a phone can hold in memory for one page.
    static let dotsPerInch: CGFloat = 200
    static let mostDots: CGFloat = 16_000_000
    static let mostBytes = 52_428_800

    /// A page this phone draws the way the website does. A turned page or one cut from a larger sheet is marked there.
    static func isPlain(_ page: PDFPage) -> Bool {
        let box = page.bounds(for: .cropBox)
        return page.rotation == 0 && abs(box.minX) < 0.01 && abs(box.minY) < 0.01 && box.width > 0 && box.height > 0
    }

    static func scale(_ page: PDFPage) -> CGFloat {
        let box = page.bounds(for: .cropBox)
        return min(dotsPerInch / 72, (mostDots / (box.width * box.height)).squareRoot())
    }

    /// The page as a picture, with the boxes painted black into it.
    static func picture(_ page: PDFPage, scale: CGFloat, black: [ReleaseMarking.Box] = []) -> UIImage {
        let box = page.bounds(for: .cropBox)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: box.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: box.size))
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: box.height)
            cg.scaleBy(x: 1, y: -1)
            page.draw(with: .cropBox, to: cg)
            cg.restoreGState()
            UIColor.black.setFill()
            for b in black {
                let rect = CGRect(x: b.x * box.width, y: b.y * box.height, width: b.width * box.width, height: b.height * box.height)
                context.fill(rect.insetBy(dx: -1, dy: -1).intersection(CGRect(origin: .zero, size: box.size)))
            }
        }
    }

    /// Whether every box is black in a drawn page: read back from the finished file, dot by dot.
    static func isBlack(_ image: UIImage, under boxes: [ReleaseMarking.Box]) -> Bool {
        guard let cg = image.cgImage else { return false }
        let width = cg.width
        let height = cg.height
        var dots = [UInt8](repeating: 255, count: width * height * 4)
        let drawn: Bool = dots.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return false }
        for b in boxes {
            let left = Int((b.x * Double(width)).rounded(.up)) + 1
            let right = Int(((b.x + b.width) * Double(width)).rounded(.down)) - 1
            let top = Int((b.y * Double(height)).rounded(.up)) + 1
            let bottom = Int(((b.y + b.height) * Double(height)).rounded(.down)) - 1
            guard left < right, top < bottom else { continue }
            for y in max(top, 0)..<min(bottom, height) {
                for x in max(left, 0)..<min(right, width) {
                    let at = (y * width + x) * 4
                    if Int(dots[at]) + Int(dots[at + 1]) + Int(dots[at + 2]) > 180 { return false }
                }
            }
        }
        return true
    }

    static func hash(_ data: Data) -> String { WorkOrderPhotos.hex(SHA256.hash(data: data)) }

    /// Stores a PDF under the request and its own fingerprint, and gives the fingerprint back.
    static func store(_ data: Data, request: String, madeHere: Bool = false) async throws -> String {
        guard data.count <= mostBytes else { throw UploadProblem.said(String(localized: "This file is over 50 MB. Split the record into smaller files.")) }
        let sha = hash(data)
        let reply = try await Backend.shared.call(.pir_file_path, .object(["p_request": .string(request), "p_sha256": .string(sha)]))
        guard let path = reply.string, ServerRequests.isReleasePath(path) else {
            throw UploadProblem.said(String(localized: "Your role does not prepare records to go out."))
        }
        try await Backend.shared.uploadRelease(data, path: path, madeHere: madeHere)
        return sha
    }

    /// Takes a step, or says why not in the server's own words.
    static func ask(_ call: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        let reply = try await Backend.shared.call(call, args)
        if reply["allowed"]?.bool == false { throw UploadProblem.said(reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.")) }
        return reply
    }

    static func words(_ error: Error) -> String {
        if case let UploadProblem.said(words) = error { return words }
        return Assistant.message(error)
    }
}

/// A place a person may want to mark: a likely personal detail, or words they looked for.
private struct ReleaseHint: Identifiable, Equatable {
    let id: String
    let kind: String?
    let words: String
    let box: ReleaseMarking.Box
}

struct ReleaseMarkView: View {
    let request: String
    let file: String
    let title: String

    @State private var document: PDFDocument?
    @State private var marking: ReleaseMarking?
    @State private var number = 1
    @State private var image: UIImage?
    @State private var likely: [ReleaseHint] = []
    @State private var looked: [ReleaseHint] = []
    @State private var search = ""
    @State private var reason = ""
    @State private var dragging: CGRect?
    @State private var working: String?
    @State private var said: String?
    @State private var problem: String?

    var body: some View {
        Group {
            if let document, let marking {
                VStack(spacing: 0) {
                    pageView(marking)
                        .frame(maxHeight: .infinity)
                    pager(document)
                    List {
                        GlassRows { panel(document, marking) }
                    }
                    .glassList()
                    .frame(maxHeight: .infinity)
                }
            } else if let problem {
                ContentUnavailableView("The file could not be opened", systemImage: "exclamationmark.triangle", description: Text(problem))
            } else {
                ProgressView("Opening the original")
            }
        }
        .privacySensitive()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await open() }
    }

    // MARK: The page

    private func pageView(_ marking: ReleaseMarking) -> some View {
        GeometryReader { space in
            if let image {
                let fit = min(space.size.width / image.size.width, space.size.height / image.size.height)
                let size = CGSize(width: image.size.width * fit, height: image.size.height * fit)
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                        .accessibilityLabel(Text("Page \(number) of \(title)"))
                    ForEach(hints(marking).filter { $0.box.page == number }) { hint in
                        cover(hint.box, size).foregroundStyle(Color.orange.opacity(0.35))
                    }
                    ForEach(marking.standing.filter { $0.box.page == number }) { mark in
                        cover(mark.box, size).foregroundStyle(Color.black.opacity(0.65))
                    }
                    if let dragging {
                        Rectangle()
                            .stroke(Color.accentColor, lineWidth: 2)
                            .frame(width: dragging.width, height: dragging.height)
                            .offset(x: dragging.minX, y: dragging.minY)
                    }
                }
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
                .gesture(marking.canMark && working == nil ? drawing(size) : nil)
                .frame(width: space.size.width, height: space.size.height)
            } else {
                Text("Mark this page on the website. It is turned, or cut from a larger sheet, and this phone could draw it wrong.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding()
                    .frame(width: space.size.width, height: space.size.height)
            }
        }
    }

    private func cover(_ box: ReleaseMarking.Box, _ size: CGSize) -> some View {
        Rectangle()
            .frame(width: box.width * size.width, height: box.height * size.height)
            .offset(x: box.x * size.width, y: box.y * size.height)
            .accessibilityHidden(true)
    }

    private func drawing(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in dragging = rect(value.startLocation, value.location, size) }
            .onEnded { value in
                let r = rect(value.startLocation, value.location, size)
                dragging = nil
                let box = ReleaseMarking.Box(page: number, x: r.minX / size.width, y: r.minY / size.height, width: r.width / size.width, height: r.height / size.height)
                if let box = box.onThePage { Task { await mark([(box: box, kind: nil)]) } }
            }
    }

    private func rect(_ a: CGPoint, _ b: CGPoint, _ size: CGSize) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
            .intersection(CGRect(origin: .zero, size: size))
    }

    private func pager(_ document: PDFDocument) -> some View {
        HStack {
            Button { turn(to: number - 1) } label: { Label("Page before", systemImage: "chevron.left").labelStyle(.iconOnly) }
                .disabled(number <= 1)
            Spacer()
            Text("Page \(number) of \(document.pageCount)").monospacedDigit()
            Spacer()
            Button { turn(to: number + 1) } label: { Label("Next page", systemImage: "chevron.right").labelStyle(.iconOnly) }
                .disabled(number >= document.pageCount)
        }
        .padding(.horizontal)
        .frame(minHeight: 44)
    }

    // MARK: The panel

    @ViewBuilder private func panel(_ document: PDFDocument, _ marking: ReleaseMarking) -> some View {
        let waiting = hints(marking)
        if said != nil || problem != nil || working != nil {
            Section {
                if let working { ProgressView(working) }
                if let said { Label(said, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
                if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
        }
        if marking.canMark {
            Section {
                Picker("Reason", selection: $reason) {
                    Text("Choose").tag("")
                    ForEach(marking.reasons) { r in Text("\(r.label) (\(r.citation))").tag(r.key) }
                }
                Button("Mark this whole page") { Task { await mark([(box: ReleaseMarking.Box(page: number, x: 0, y: 0, width: 1, height: 1), kind: nil)]) } }
            } header: {
                Text("Mark a part")
            } footer: {
                Text(says(marking))
            }
            Section {
                TextField("Find words on every page", text: $search)
                    .autocorrectionDisabled()
                    .onSubmit { find(document) }
                Button("Find") { find(document) }
            }
            Section {
                ForEach(waiting) { hint in
                    VStack(alignment: .leading, spacing: 8) {
                        Button("Page \(hint.box.page): \(label(hint))") { turn(to: hint.box.page) }
                        Text(hint.words)
                        HStack {
                            Button("Mark it") { Task { await mark([(box: hint.box, kind: hint.kind)]) } }.buttonStyle(.bordered)
                            Button("Leave it in") { Task { await leave(hint) } }.buttonStyle(.bordered)
                        }
                    }
                    .buttonStyle(.borderless)
                }
                if waiting.count > 1 {
                    Button("Mark all \(waiting.count)") { Task { await mark(waiting.map { (box: $0.box, kind: $0.kind) }) } }
                }
            } header: {
                Text("Likely personal details (\(waiting.count))")
            } footer: {
                Text("Found by word patterns on this phone; nothing was sent anywhere. They miss things, and a picture of words has no words to read. Read every page yourself.")
            }
        }
        Section {
            ForEach(marking.standing) { mark in
                VStack(alignment: .leading, spacing: 4) {
                    Button("Page \(mark.box.page): \(label(mark, marking))") { turn(to: mark.box.page) }
                    if let by = mark.by { Text("Marked by \(by)").font(.footnote).foregroundStyle(.secondary) }
                    if marking.canMark {
                        Button("Remove this mark", role: .destructive) { Task { await remove(mark) } }
                    }
                }
                .buttonStyle(.borderless)
            }
            if marking.canMark {
                if marking.copy == "ready" && marking.treatment == "Pictures" {
                    Label("The copy is made", systemImage: "checkmark.seal")
                } else {
                    Button("Make the released copy") { Task { await makeCopy(document) } }
                        .fontWeight(.semibold)
                        .disabled(working != nil)
                }
            }
        } header: {
            Text("Marked to take out (\(marking.standing.count))")
        } footer: {
            Text("The copy is pictures of the pages with these parts painted black. The words under them are not in it.")
        }
    }

    private func label(_ hint: ReleaseHint) -> String { PersonalDetails.label(hint.kind ?? "") }

    private func label(_ mark: ReleaseMarking.Mark, _ marking: ReleaseMarking) -> String {
        let known = marking.reasons.first(where: { $0.key == mark.reason })
        return known?.label ?? String(localized: "A retired reason")
    }

    private func says(_ marking: ReleaseMarking) -> String {
        let chosen = marking.reasons.first(where: { $0.key == reason })
        return chosen?.says ?? String(localized: "Drag over a part of the page to mark it. Only reasons from the legal baseline, or entered by the district's counsel, are listed.")
    }

    /// What is still offered: not already marked, and not turned down.
    private func hints(_ marking: ReleaseMarking) -> [ReleaseHint] {
        guard marking.canMark else { return [] }
        return (looked + likely).filter { hint in
            !marking.marks.contains { $0.box.isNear(hint.box) && !($0.isSetAside && hint.kind == nil) }
        }
    }

    // MARK: Steps

    private func open() async {
        guard document == nil else { return }
        do {
            let bytes = try await Backend.shared.downloadReleaseFile(file, which: "original")
            guard let pdf = PDFDocument(data: bytes), !pdf.isLocked else {
                problem = String(localized: "The file isn't a PDF this phone can read.")
                return
            }
            try await reload()
            document = pdf
            turn(to: 1)
            likely = details(pdf)
            if let only = marking?.reasons.first, marking?.reasons.count == 1 { reason = only.key }
        } catch {
            problem = ReleaseCopy.words(error)
        }
    }

    private func reload() async throws {
        let answer = try await ReleaseCopy.ask(.pir_release, .object(["p_request": .string(request)]))
        guard let read = ReleaseMarking(answer, file: file) else { throw UploadProblem.said(String(localized: "That file is not in a set.")) }
        marking = read
    }

    private func turn(to page: Int) {
        guard let document, page >= 1, page <= document.pageCount, let shown = document.page(at: page - 1) else { return }
        number = page
        image = ReleaseCopy.isPlain(shown) ? ReleaseCopy.picture(shown, scale: 2) : nil
    }

    /// A selection's words as a box on their page, a little wider than the words.
    private func around(_ selection: PDFSelection, on page: PDFPage, number: Int) -> ReleaseMarking.Box? {
        let area = page.bounds(for: .cropBox)
        let r = selection.bounds(for: page).insetBy(dx: -1.5, dy: -1)
        guard ReleaseCopy.isPlain(page), r.width > 0, r.height > 0 else { return nil }
        return ReleaseMarking.Box(page: number, x: r.minX / area.width, y: (area.height - r.maxY) / area.height, width: r.width / area.width, height: r.height / area.height).onThePage
    }

    private func details(_ document: PDFDocument) -> [ReleaseHint] {
        var out: [ReleaseHint] = []
        for i in 0..<document.pageCount {
            guard let page = document.page(at: i), let text = page.string else { continue }
            for (n, match) in PersonalDetails.findInLines(text).enumerated() {
                guard let selection = page.selection(for: match.range), let box = around(selection, on: page, number: i + 1) else { continue }
                out.append(ReleaseHint(id: "s\(i)-\(n)", kind: match.kind, words: selection.string ?? "", box: box))
            }
        }
        return out
    }

    private func find(_ document: PDFDocument) {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines)
        looked = []
        said = nil
        problem = nil
        guard words.count >= 2 else { return }
        for (n, selection) in document.findString(words, withOptions: .caseInsensitive).enumerated() {
            guard let page = selection.pages.first else { continue }
            let i = document.index(for: page)
            if let box = around(selection, on: page, number: i + 1) {
                looked.append(ReleaseHint(id: "w\(n)-\(words)", kind: nil, words: selection.string ?? words, box: box))
            }
        }
        if looked.isEmpty { problem = String(localized: "Not found on any page whose words can be read.") }
    }

    private func take(_ step: () async throws -> Void) async {
        problem = nil
        said = nil
        do { try await step() } catch { problem = ReleaseCopy.words(error) }
    }

    private func mark(_ boxes: [(box: ReleaseMarking.Box, kind: String?)]) async {
        await take {
            guard let marking else { return }
            guard !reason.isEmpty else { throw UploadProblem.said(String(localized: "Choose the reason first.")) }
            _ = try await ReleaseCopy.ask(.pir_mark_add, marking.addArgs(boxes, reason: reason))
            try await reload()
        }
    }

    private func leave(_ hint: ReleaseHint) async {
        guard hint.kind != nil else {
            looked.removeAll { $0.id == hint.id }
            return
        }
        await take {
            guard let marking else { return }
            _ = try await ReleaseCopy.ask(.pir_mark_add, marking.addArgs([(box: hint.box, kind: hint.kind)], reason: nil))
            try await reload()
        }
    }

    private func remove(_ mark: ReleaseMarking.Mark) async {
        await take {
            guard let marking else { return }
            _ = try await ReleaseCopy.ask(.pir_mark_change, marking.removeArgs(mark))
            try await reload()
        }
    }

    private func makeCopy(_ document: PDFDocument) async {
        working = String(localized: "Making the copy")
        defer { working = nil }
        await take {
            if marking?.treatment != "Pictures" {
                _ = try await ReleaseCopy.ask(.pir_file_treat, .object(["p_file": .string(file), "p_treatment": .string("Pictures")]))
            }
            try await reload()
            guard let marking else { return }
            var pages: [PicturePdf.Page] = []
            for i in 0..<document.pageCount {
                working = String(localized: "Drawing page \(i + 1) of \(document.pageCount)")
                await Task.yield()
                guard let page = document.page(at: i), ReleaseCopy.isPlain(page) else {
                    throw UploadProblem.said(String(localized: "Page \(i + 1) is turned, or cut from a larger sheet. Make this copy on the website. Nothing was made."))
                }
                let area = page.bounds(for: .cropBox)
                let boxes = marking.standing.map(\.box).filter { $0.page == i + 1 }
                let made: Data? = try autoreleasepool {
                    guard let jpeg = ReleaseCopy.picture(page, scale: ReleaseCopy.scale(page), black: boxes).jpegData(compressionQuality: 0.82) else { return nil }
                    return try PicturePdf.clean(jpeg)
                }
                guard let jpeg = made else { throw UploadProblem.said(String(localized: "Page \(i + 1) could not be drawn. Nothing was made.")) }
                pages.append(PicturePdf.Page(jpeg: jpeg, width: Double(area.width), height: Double(area.height)))
            }
            let copy = try PicturePdf.build(pages)
            // Read the finished file back: every page is there, and every mark is black.
            working = String(localized: "Checking the new file")
            await Task.yield()
            guard let again = PDFDocument(data: copy), again.pageCount == document.pageCount else {
                throw UploadProblem.said(String(localized: "The copy did not pass its check. Nothing was made."))
            }
            for i in 0..<again.pageCount {
                let boxes = marking.standing.map(\.box).filter { $0.page == i + 1 }
                if boxes.isEmpty { continue }
                guard let page = again.page(at: i), ReleaseCopy.isBlack(ReleaseCopy.picture(page, scale: 1), under: boxes) else {
                    throw UploadProblem.said(String(localized: "A marked part of page \(i + 1) is not black in the copy. Nothing was made."))
                }
            }
            working = String(localized: "Storing the copy")
            let sha = try await ReleaseCopy.store(copy, request: request, madeHere: true)
            _ = try await ReleaseCopy.ask(.pir_released_copy, marking.copyArgs(sha256: sha, bytes: copy.count))
            try await reload()
            said = String(localized: "The copy is made and checked: only pictures, every mark black.")
        }
    }
}

/// Adding a record's PDF to the request's open set. The original is kept exactly as it is added.
struct ReleaseAddView: View {
    let request: String
    let found: String?
    let title: String

    @Environment(\.dismiss) private var dismiss
    @State private var document: PickedDocument?
    @State private var name = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            DocumentPickerSection(title: "The record, as a PDF", document: $document) { picked in
                if name.isEmpty { name = picked.name }
            }
            Section {
                TextField("What to call it", text: $name)
            } footer: {
                Text("The requestor sees this name. Leave out anyone's private details.")
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }
            Section {
                Button("Add it") { Task { await add() } }
                    .fontWeight(.semibold)
                    .disabled(working || document == nil || name.trimmingCharacters(in: .whitespaces).isEmpty)
            } footer: {
                Text("The original is kept exactly as you add it. Work happens on a copy.")
            }
        }
        .privacySensitive()
        .navigationTitle("Add a PDF")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if name.isEmpty { name = title } }
    }

    private func add() async {
        guard let document else { return }
        working = true
        problem = nil
        defer { working = false }
        do {
            guard document.ext == "pdf", let pdf = PDFDocument(data: document.data), !pdf.isLocked, pdf.pageCount > 0 else {
                throw UploadProblem.said(String(localized: "Add a PDF. Save another kind of file as a PDF first."))
            }
            let pages: [JSONValue] = (0..<pdf.pageCount).compactMap { i in
                guard let page = pdf.page(at: i) else { return nil }
                let box = page.bounds(for: .cropBox)
                let turned = page.rotation % 180 != 0
                return .object(["w": .number(Double(turned ? box.height : box.width)), "h": .number(Double(turned ? box.width : box.height))])
            }
            let sha = try await ReleaseCopy.store(document.data, request: request)
            var fields: [String: JSONValue] = ["title": .string(name), "sha256": .string(sha), "bytes": .number(Double(document.data.count)), "pages": .array(pages)]
            if let found { fields["found"] = .string(found) }
            _ = try await ReleaseCopy.ask(.pir_file_add, .object(["p_request": .string(request), "p_fields": .object(fields)]))
            dismiss()
        } catch {
            problem = ReleaseCopy.words(error)
        }
    }
}
