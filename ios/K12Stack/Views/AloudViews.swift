import K12StackCore
import PDFKit
import SwiftUI

// Reading aloud for students and families, and the advice beside Save for a teacher (0682). The voice is one installed on
// this phone, so the words go nowhere. The website has the same (app/read-aloud.js, app/easy-check.js).

/// A button that reads some words out loud, and the language to read them in. `line` says which one is being read, so the
/// words on the screen can show it.
struct AloudButton: View {
    let lines: [String]
    var line: Binding<Int?>?
    @Environment(AppModel.self) private var model
    @State private var reading: Task<Void, Never>?
    @State private var picked = LocalSettings.readAloudLanguage

    var body: some View {
        if lines.contains(where: { !$0.isEmpty }) {
            HStack {
                Button {
                    if reading == nil { start() } else { stop() }
                } label: {
                    Label(reading == nil ? "Read aloud" : "Stop reading", systemImage: reading == nil ? "speaker.wave.2" : "stop.circle")
                }
                Spacer()
                Picker("Read it in", selection: $picked) {
                    Text("As written").tag(AppLanguage?.none)
                    ForEach(AppLanguage.allCases) { choice in Text(verbatim: choice.name).tag(AppLanguage?.some(choice)) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .accessibilityLabel("Read it in")
            }
            .buttonStyle(.borderless)
            .font(.footnote)
            .onChange(of: picked) { _, new in
                LocalSettings.readAloudLanguage = new
                if reading != nil {
                    stop()
                    start()
                }
            }
            .onDisappear { stop() }
        }
    }

    private func start() {
        let words = lines
        let languages = SchoolReading.voices(words, picked: picked, otherwise: model.language)
        let shown = line
        reading = Task {
            await ReadAloud.shared.read(words, in: languages) { shown?.wrappedValue = $0 }
            guard !Task.isCancelled else { return }
            shown?.wrappedValue = nil
            reading = nil
        }
    }

    private func stop() {
        guard let reading else { return }
        reading.cancel()
        self.reading = nil
        line?.wrappedValue = nil
        ReadAloud.shared.stop()
    }
}

/// A page's words with a button that reads them aloud, line by line, showing which line it is on.
struct AloudRichText: View {
    let text: String?
    @State private var line: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CLRichText(text: text, reading: line)
            AloudButton(lines: SchoolReading.lines(text), line: $line)
        }
    }
}

/// Opens a PDF of the class to see whether it has words in it, or is a picture of a page. Only yes or no goes to the server.
@MainActor enum PdfLook {
    static func look(_ file: Classroom.ClassFile) async -> Bool {
        guard let data = try? await Backend.shared.downloadClassFile(file), let pdf = PDFDocument(data: data) else { return false }
        var words = ""
        for page in 0..<min(pdf.pageCount, 5) where !EasyForEveryone.hasWords(words) { words += pdf.page(at: page)?.string ?? "" }
        let args = EasyForEveryone.lookedArgs(file.id, hasText: EasyForEveryone.hasWords(words))
        guard let reply = try? await leCall(.note_file_text, args) else { return false }
        return LearningScreens.refusal(reply) == nil
    }
}

/// Advice beside Save, for what a teacher is writing. It never stops a save, and says nothing when the check can't run.
struct EasyAdvice: View {
    let classID: String
    let text: String?
    let files: [Classroom.ClassFile]
    let links: [Classroom.ClassLink]
    /// Puts the words the server fixed back in the form. Nil when they can't be.
    var put: ((String) -> Void)?
    @State private var advice: EasyForEveryone.Advice?
    @State private var words: [String: String] = [:]
    @State private var tried: Set<String> = []
    @State private var again = 0
    @State private var problem: String?

    /// What the check is about; a change waits a moment, so it isn't asked at every letter.
    private struct Asked: Hashable {
        var text: String?
        var files: [String]
        var links: [Classroom.ClassLink]
        var again: Int
    }

    var body: some View {
        Section {
            if let advice, !advice.findings.isEmpty {
                DisclosureGroup {
                    ForEach(advice.findings) { finding in row(finding, advice) }
                    if let problem { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                    Text("You can save without this. It finds only what a machine can tell.").font(.footnote).foregroundStyle(.secondary)
                } label: {
                    Label(advice.words, systemImage: "accessibility")
                }
            } else {
                Text("If something would help more students, it shows here as you write.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .task(id: Asked(text: text, files: files.map(\.id), links: links, again: again)) { await check() }
    }

    @ViewBuilder private func row(_ finding: EasyForEveryone.Finding, _ advice: EasyForEveryone.Advice) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(finding.say)
            Text(finding.how).font(.footnote).foregroundStyle(.secondary)
            if let ask = finding.ask, let file = finding.file {
                TextField(ask, text: Binding(get: { words[file] ?? "" }, set: { words[file] = $0 }), axis: .vertical).lineLimit(2...6)
                Button("Save the words") { Task { await save(EasyForEveryone.wordsArgs(file, words: words[file])) } }
                    .disabled((words[file] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if finding.mayBeDecoration {
                    Button("It is decoration") { Task { await save(EasyForEveryone.wordsArgs(file, words: nil, decorative: true)) } }
                }
            } else if finding.fixesItself, let put, let fixed = advice.fixed {
                Button("Fix it") { put(fixed) }
            }
        }
        .buttonStyle(.borderless)
        .padding(.vertical, 4)
    }

    private func check() async {
        if (text ?? "").isEmpty, files.isEmpty, links.isEmpty {
            advice = nil
            return
        }
        try? await Task.sleep(for: .seconds(1))
        guard !Task.isCancelled, let reply = try? await leCall(.check_class_words, EasyForEveryone.checkArgs(classID, text: text, files: files, links: links)),
              LearningScreens.refusal(reply) == nil else { return }
        let read = EasyForEveryone.Advice(json: reply)
        advice = read
        var looked = false
        for file in files where read.unread.contains(file.id) && !tried.contains(file.id) {
            tried.insert(file.id)
            if await PdfLook.look(file) { looked = true }
        }
        if looked { again += 1 }
    }

    private func save(_ args: JSONValue) async {
        do {
            let reply = try await leCall(.save_file_words, args)
            problem = LearningScreens.refusal(reply)
            again += 1
        } catch {
            problem = Assistant.message(error)
        }
    }
}
