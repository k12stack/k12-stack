import K12StackCore
import SwiftUI

// Sharing a list as a spreadsheet file (0368), and one search over the three asset lists (0369).

/// Under a list: makes the file once the server says yes, then offers the share sheet. The file is the rows on the screen.
struct ShareListButton: View {
    let stack: String
    let screen: String
    let records: [ListDownload.Record]
    @State private var file: URL?
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        if !records.isEmpty, ListDownload.offered(stack: stack, screen: screen) {
            VStack(alignment: .leading, spacing: 4) {
                if let file {
                    ShareLink("Share the spreadsheet", item: file, preview: SharePreview(file.lastPathComponent))
                } else {
                    Button("Get this list as a spreadsheet") { Task { await make() } }
                        .disabled(working)
                }
                if let problem { Text(problem).font(.footnote).foregroundStyle(.orange) }
            }
            .buttonStyle(.borderless)
            .onChange(of: records) { forget() }
            .onDisappear { forget() }
        }
    }

    private func make() async {
        working = true
        defer { working = false }
        let table = ListDownload.table(records)
        do {
            let reply = try await Backend.shared.call(.log_list_download, ListDownload.args(stack: stack, screen: screen, table: table))
            guard reply["allowed"]?.bool == true else {
                problem = reply["reason"]?.string ?? "K12 Stack did not allow that."
                return
            }
            let day = DateFormatter()
            day.locale = Locale(identifier: "en_US_POSIX")
            day.dateFormat = "yyyy-MM-dd"
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(ListDownload.fileName(screen: screen, day: day.string(from: Date())))
            try Data(table.csv.utf8).write(to: url, options: [.atomic, .completeFileProtection])
            file = url
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    /// The file is kept only while the list is on the screen.
    private func forget() {
        if let file { try? FileManager.default.removeItem(at: file) }
        file = nil
    }
}

/// Finance's register, Technology's devices and Maintenance's equipment in one search, to read.
struct AssetFindView: View {
    @State private var search = ""
    @State private var asked = ""
    @State private var page = 0
    @State private var answer: AssetSearch?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let answer, answer.allowed {
                    Section {
                        if answer.things.isEmpty {
                            Text("Nothing matches on any of the three lists.").foregroundStyle(.secondary)
                        }
                        ForEach(answer.things) { thing in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(thing.name).fontWeight(.semibold)
                                ForEach(thing.entries) { entry in
                                    Text("\(entry.list): \(entry.tag)").font(.subheadline)
                                    if !entry.detail.isEmpty {
                                        Text(entry.detail).font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("\(answer.total) found")
                    } footer: {
                        Text("Where the lists don't agree, the Business Office settles it on the K12 Stack website.")
                    }
                    Section {
                        HStack {
                            Button("Previous") { page -= 1 }.disabled(page == 0).buttonStyle(.borderless)
                            Spacer()
                            Button("Next") { page += 1 }.disabled((page + 1) * AssetSearch.pageSize >= answer.total).buttonStyle(.borderless)
                        }
                    }
                } else if let answer {
                    Section { Text(answer.reason ?? "This list isn't open to you.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the lists") }
                }
            }
        }
        .glassList()
        .navigationTitle("Every asset list")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Tag, name, serial number or place")
        .onSubmit(of: .search) { asked = search; page = 0 }
        .onChange(of: search) { _, now in if now.isEmpty, !asked.isEmpty { asked = ""; page = 0 } }
        .task(id: "\(asked)|\(page)") { await load() }
    }

    private func load() async {
        do {
            answer = AssetSearch(json: try await Backend.shared.call(.asset_find, AssetSearch.args(asked, page: page)))
            problem = nil
        } catch {
            answer = nil
            problem = Assistant.message(error)
        }
    }
}

/// Under Backups: full copies of the district's records and whether the reporting copy is on, to read (0368).
struct CopiesSection: View {
    @State private var overview: CopiesOverview?
    @State private var reporting: String?

    var body: some View {
        Section {
            LabeledContent("Reporting copy", value: reporting ?? "Checking")
                .task { await load() }
            if let overview, overview.copies.isEmpty {
                Text("No one has asked for a full copy.").foregroundStyle(.secondary)
            }
            ForEach(overview?.copies ?? []) { copy in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("For \(copy.receiver)")
                        Spacer(minLength: 8)
                        Text(copy.state).foregroundStyle(.secondary)
                    }
                    Text(copy.reason).font(.footnote)
                    Text("Asked for by \(copy.askedBy). \(copy.tables) tables, \(copy.rows) rows.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if copy.waitsOnMe {
                        Text("Waiting for your decision on the website").font(.footnote).foregroundStyle(.orange)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Full copies and reporting")
        } footer: {
            Text(CopiesOverview.websiteOnly)
        }
    }

    private func load() async {
        if let reply = try? await Backend.shared.call(.district_copies_overview, .object([:])) { overview = CopiesOverview(json: reply) }
        if let reply = try? await Backend.shared.call(.reporting_copy_overview, .object([:])) { reporting = CopiesOverview.reporting(reply) ?? "Not shown to you" }
    }
}
