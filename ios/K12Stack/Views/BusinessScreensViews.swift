import K12StackCore
import SwiftUI

// The Business and Finance screens on the phone (0297), to read. Thomas, Dec 21: "View only on phone". One native
// screen draws each of them from the server's answer (business_app_screen), which reads as the signed-in
// person through the website's own row security. Nothing here changes anything: every finance step is taken on the
// K12 Stack website, and each screen and record says where its next step happens and who has it. A record that waits
// on the person's own Face ID approval (a requisition, or a mileage or expense report as supervisor) opens that to-do
// in Waiting on you. No bank account or routing number, card number or tax id reaches the phone. Names of people and
// vendors do, so the screens are hidden from screenshots of the app switcher and nothing goes to Siri, Spotlight, a
// widget or a notification.

// MARK: - Shared pieces

private func boTone(_ tone: BusinessScreens.Tone) -> Color {
    switch tone {
    case .ok: return Color.green
    case .warn: return Color.orange
    case .bad: return Color.red
    case .none: return Color.secondary
    }
}

/// Where the next step happens and who has it, said where a button would be on the website.
private struct BONextStep: View {
    let text: String
    var mine = false

    var body: some View {
        Label(text, systemImage: mine ? "faceid" : "globe")
            .font(.footnote)
            .foregroundStyle(mine ? Color.accentColor : Color.secondary)
    }
}

/// A record's row: its title, value, state and next step.
private struct BORowView: View {
    let row: BusinessScreens.Row

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.title).fontWeight(.semibold)
                Spacer(minLength: 8)
                if let value = row.value { Text(value).monospacedDigit() }
            }
            if let detail = row.detail {
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            if let status = row.status {
                Text(status).font(.footnote).foregroundStyle(boTone(row.tone))
            }
            if let next = row.next {
                Text(next).font(.footnote).foregroundStyle(row.waitsOnMe ? Color.accentColor : Color.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - A screen

/// One of the website's Business and Finance screens, natively, to read.
struct BusinessScreenView: View {
    let screen: AppArea.Screen
    /// A saved report opened from Reports, and its name.
    var report: String?
    var title: String?
    @State private var answer: BusinessScreens.Screen?
    @State private var problem: String?
    @State private var search = ""

    var body: some View {
        List {
            GlassRows {
                if let answer, answer.allowed {
                    content(answer)
                } else if let answer {
                    Section {
                        Text(answer.reason ?? "This screen is for the Business and Finance offices.").foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading \(screen.title)") }
                }
            }
        }
        .glassList()
        .privacySensitive()
        .searchable(text: $search, prompt: "Find in this list")
        .navigationTitle(title ?? screen.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: search) {
            // Wait for a pause in the typing; the first load goes at once.
            if answer != nil {
                do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            }
            await load()
        }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ answer: BusinessScreens.Screen) -> some View {
        if answer.intro != nil || answer.next != nil {
            Section {
                if let intro = answer.intro {
                    Text(intro).font(.footnote).foregroundStyle(.secondary)
                }
                if let next = answer.next {
                    BONextStep(text: next)
                }
            }
        }
        if !answer.waitingOnMe.isEmpty {
            Section {
                ForEach(answer.waitingOnMe) { row in
                    if let todo = row.todo {
                        NavigationLink(value: Route.toDo(todo)) {
                            Label(row.title, systemImage: "faceid")
                        }
                    }
                }
            } header: {
                Text("Waiting on you")
            } footer: {
                Text("Approve these with Face ID in Waiting on you.")
            }
        }
        if !answer.tiles.isEmpty {
            Section {
                ForEach(answer.tiles) { tile in
                    VStack(alignment: .leading, spacing: 2) {
                        LabeledContent(tile.label) {
                            Text(tile.value).monospacedDigit().foregroundStyle(tile.tone == .none ? Color.primary : boTone(tile.tone))
                        }
                        if let detail = tile.detail {
                            Text(detail).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if screen.screen == "Capital assets" {
            Section {
                NavigationLink {
                    AssetFindView()
                } label: {
                    Label("Find an asset on every list", systemImage: "magnifyingglass")
                }
            }
        }
        ForEach(answer.sections) { section in
            Section {
                if section.rows.isEmpty {
                    Text(section.empty).foregroundStyle(.secondary)
                }
                ForEach(section.rows) { row in
                    if let report = row.report {
                        NavigationLink {
                            BusinessScreenView(screen: screen, report: report, title: row.title)
                        } label: {
                            BORowView(row: row)
                        }
                    } else if row.hasMore {
                        NavigationLink {
                            BusinessRecordView(row: row, screenTitle: screen.title)
                        } label: {
                            BORowView(row: row)
                        }
                    } else {
                        BORowView(row: row)
                    }
                }
                if section.shares {
                    ShareListButton(stack: screen.stack, screen: screen.screen, records: section.rows.map { row in
                        ListDownload.Record(title: row.title, detail: row.detail, value: row.value, status: row.status, facts: row.facts.map { [$0.label, $0.value] })
                    })
                }
            } header: {
                Text(section.title)
            } footer: {
                if let footer = section.footer { Text(footer) }
            }
        }
        Section {
            Label(BusinessScreens.viewOnly, systemImage: "lock.shield")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func load() async {
        do {
            answer = BusinessScreens.Screen(json: try await Backend.shared.call(.business_app_screen, BusinessScreens.args(screen.screen, report: report, search: search)))
            problem = nil
        } catch is CancellationError {
            return
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - A record

/// One record of a Business and Finance screen: its facts, its own lines, and where its next step happens.
struct BusinessRecordView: View {
    let row: BusinessScreens.Row
    let screenTitle: String

    var body: some View {
        List {
            GlassRows {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(row.title).font(.headline)
                        if let detail = row.detail {
                            Text(detail).font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let status = row.status {
                            Text(status).font(.footnote).foregroundStyle(boTone(row.tone))
                        }
                    }
                    .accessibilityElement(children: .combine)
                    if let value = row.value {
                        LabeledContent("Amount", value: value)
                    }
                }
                if row.next != nil || row.todo != nil || row.open != nil || row.receive != nil { Section {
                    if let next = row.next {
                        BONextStep(text: next, mine: row.waitsOnMe)
                    }
                    if let todo = row.todo {
                        NavigationLink(value: Route.toDo(todo)) {
                            Label(BusinessScreens.approveInWaiting, systemImage: "faceid")
                        }
                    }
                    if let open = row.open {
                        NavigationLink {
                            PPOpenView(stack: "planning_funding", open: open, title: row.title)
                        } label: {
                            Label(open.label ?? String(localized: "Open"), systemImage: "arrow.right.circle")
                        }
                    }
                    if let order = row.receive {
                        NavigationLink {
                            OrderLinesView(order: order)
                        } label: {
                            Label("Receive or send back", systemImage: "shippingbox")
                        }
                    }
                } header: {
                    Text("Next step")
                } }
                if !row.facts.isEmpty {
                    Section {
                        ForEach(row.facts) { fact in
                            LabeledContent(fact.label, value: fact.value)
                        }
                    } header: {
                        Text("Details")
                    }
                }
                if !row.lines.isEmpty {
                    Section {
                        ForEach(row.lines) { line in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(line.title)
                                    Spacer(minLength: 8)
                                    if let value = line.value { Text(value).monospacedDigit() }
                                }
                                if let detail = line.detail {
                                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Lines")
                    }
                }
                Section {
                    Label(BusinessScreens.viewOnly, systemImage: "lock.shield")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .glassList()
        .privacySensitive()
        .navigationTitle(screenTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
