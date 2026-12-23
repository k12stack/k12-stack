import CryptoKit
import K12StackCore
import SwiftUI
import UIKit

// A paper on the phone (0365): an approved plan as a PDF to print, save or send, and a grant's requirement list with every
// file on it as one zip. The server writes the paper and decides who may have it; the phone only draws it. What is made
// here is kept in the app's temporary folder and taken away when the screen closes.

/// A step that makes a paper.
struct PaperButton: View {
    let action: PlanningPublicScreens.Action
    @State private var showing = false

    var body: some View {
        Button {
            showing = true
        } label: {
            Label(action.label, systemImage: "square.and.arrow.up")
        }
        .sheet(isPresented: $showing) {
            NavigationStack {
                PaperSheet(action: action)
            }
        }
    }
}

private struct PaperSheet: View {
    let action: PlanningPublicScreens.Action
    @Environment(\.dismiss) private var dismiss
    @State private var made: URL?
    @State private var folder: URL?
    @State private var title: String?
    @State private var progress: String?
    @State private var problems: [String] = []
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let made {
                    Section {
                        ShareLink(item: made) {
                            Label("Print, save or send", systemImage: "square.and.arrow.up")
                        }
                    } header: {
                        Text(title ?? action.label)
                    } footer: {
                        Text("Choose Print to print it. Once it leaves K12 Stack, whoever has the copy can read it.")
                    }
                    if !problems.isEmpty {
                        Section {
                            ForEach(problems, id: \.self) { Text($0) }
                        } header: {
                            Text("Files to look at")
                        }
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView(progress ?? String(localized: "Making it")) }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(action.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task { await make() }
        .onDisappear {
            if let folder { try? FileManager.default.removeItem(at: folder) }
        }
    }

    private func make() async {
        guard made == nil, let wanted = action.paper else { return }
        do {
            let paper = Paper(json: try await Backend.shared.call(wanted.call, .object(wanted.args)))
            guard paper.allowed else {
                problem = paper.reason ?? String(localized: "K12 Stack did not allow that.")
                return
            }
            let place = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            folder = place
            title = paper.title
            let file: URL
            let data: Data
            if let name = paper.name {
                data = try await zip(paper, name: name)
                file = place.appendingPathComponent(name).appendingPathExtension("zip")
            } else {
                data = PaperPDF.data(paper.html())
                file = place.appendingPathComponent(paper.fileName).appendingPathExtension("pdf")
            }
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            made = file
        } catch PaperProblem.tooLarge {
            problem = String(localized: "These files are too large for one download on the phone. Choose one campus at a time, or use the website.")
        } catch {
            problem = Assistant.message(error)
        }
    }

    private enum PaperProblem: Error { case tooLarge }

    /// The list and its files. A file that is missing or changed is named in the list, never skipped quietly.
    private func zip(_ paper: Paper, name: String) async throws -> Data {
        var got: [String: Data] = [:]
        var files: [(name: String, data: Data)] = []
        var wrong: [String] = []
        var size = 0
        for (index, file) in paper.files.enumerated() {
            progress = String(localized: "Getting file \(index + 1) of \(paper.files.count)")
            guard let path = file.path else {
                wrong.append("\(file.name): no file is stored for it.")
                continue
            }
            if got[file.document] == nil, let data = try? await Backend.shared.downloadDocument(path: path) {
                got[file.document] = data
                if WorkOrderPhotos.hex(SHA256.hash(data: data)) != file.sha256 {
                    wrong.append("\(file.name): what is stored does not match its fingerprint. It is in this download; have someone look at it.")
                }
            }
            guard let data = got[file.document] else {
                wrong.append("\(file.name): it could not be opened.")
                continue
            }
            size += data.count
            if size > Paper.limit { throw PaperProblem.tooLarge }
            files.append((name: "\(name)/\(file.name)", data: data))
        }
        problems = wrong
        let list = Data(paper.html(problems: wrong).utf8)
        return Zip.store([(name: "\(name)/00 Requirement list.html", data: list)] + files)
    }
}

/// Makes a paper's HTML a PDF.
enum PaperPDF {
    /// The paper as a PDF on US Letter, drawn by iOS's own printing.
    @MainActor static func data(_ html: String) -> Data {
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(UIMarkupTextPrintFormatter(markupText: html), startingAtPageAt: 0)
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        renderer.setValue(NSValue(cgRect: page), forKey: "paperRect")
        renderer.setValue(NSValue(cgRect: page.insetBy(dx: 54, dy: 54)), forKey: "printableRect")
        let out = NSMutableData()
        UIGraphicsBeginPDFContextToData(out, page, nil)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: renderer.numberOfPages))
        for index in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: index, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        return out as Data
    }
}

/// Another screen a record opens: one of the same stack's, or the other half of the same record in Business and Finance.
struct PPOpenView: View {
    let stack: String
    let open: PlanningPublicScreens.Open
    var title: String?

    var body: some View {
        if (open.stack ?? stack) == "business_office" {
            BusinessScreenView(screen: AppArea.Screen(stack: "business_office", screen: open.screen, title: open.screen, symbol: "building.columns"))
        } else {
            PPScreenView(stack: open.stack ?? stack, screen: open.screen, title: title ?? open.screen, args: open.args)
        }
    }
}
