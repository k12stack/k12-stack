import SwiftUI
import K12StackCore

// Cleanliness inspections on the phone (Work Order Stack 0270). Maintenance supervisors and above walk a campus and rate
// each area from 1, the cleanest, to 5; the scorecard shows each campus's latest walk and the district's areas.
// The same functions as the website's Cleanliness screen, which check again who may.

private func toneColor(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

struct CleanlinessView: View {
    @State private var card: Cleanliness.Scorecard?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let card, card.allowed {
                    content(card)
                } else if let card {
                    Section { Text(card.reason ?? "Cleanliness inspections are open to Maintenance supervisors and above.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading cleanliness") }
                }
            }
        }
        .glassList()
        .navigationTitle("Cleanliness")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ card: Cleanliness.Scorecard) -> some View {
        Section {
            if let average = card.districtAverage {
                LabeledContent("District average", value: String(format: "%.1f, %@", average, card.districtLevelName))
                LabeledContent("Areas at target", value: "\(card.districtMet) of \(card.districtRated)")
                    .foregroundStyle(toneColor(card.districtTone))
            } else {
                Text("No campus has been inspected yet.").foregroundStyle(.secondary)
            }
            LabeledContent("Campuses due a walk", value: "\(card.due)")
        } footer: {
            Text("Level 1 is the cleanest and 5 the least clean. The district walks each campus every \(card.intervalDays) days.")
        }
        if card.canInspect {
            Section {
                NavigationLink(value: Route.cleanlinessInspect(nil)) {
                    Label("Start an inspection", systemImage: "sparkles")
                }
            } footer: {
                Text("Areas rated \(card.followUpLevel) or worse go to the custodial team as a work order.")
            }
        }
        Section {
            ForEach(card.needsFirst) { campus in
                NavigationLink(value: Route.cleanlinessCampus(campus.id)) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(campus.name).fontWeight(.semibold)
                            Spacer()
                            if campus.due {
                                Text("Due").font(.footnote.weight(.semibold)).foregroundStyle(Color.orange)
                            }
                        }
                        Text(campus.line)
                            .font(.footnote)
                            .foregroundStyle(toneColor(campus.tone))
                        if let worst = campus.worst {
                            Text("Worst: \(worst)").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "work_orders", screen: "Cleanliness", records: ListDownload.records(card.needsFirst))
        } header: {
            Text("Campuses, most in need first")
        }
        if !card.byArea.isEmpty {
            Section {
                ForEach(card.byArea) { area in
                    LabeledContent {
                        Text("\(area.met) of \(area.rated) at target")
                            .foregroundStyle(toneColor(area.tone))
                    } label: {
                        VStack(alignment: .leading) {
                            Text(area.area)
                            Text(String(format: "Average %.1f, target %ld", area.average, area.target))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                ShareListButton(stack: "work_orders", screen: "Cleanliness", records: ListDownload.records(card.byArea))
            } header: {
                Text("By area, on each campus's latest walk")
            }
        }
        Section {
            ForEach(card.levels) { level in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(level.level). \(level.name)").fontWeight(.semibold)
                    if !level.meaning.isEmpty {
                        Text(level.meaning).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("The district's five levels")
        }
        if card.sample {
            Section {
                Text("Some of these walks are sample data.").font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func load() async {
        do {
            card = Cleanliness.Scorecard(json: try await Backend.shared.call(.cleanliness_scorecard, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct CleanlinessCampusView: View {
    let location: String
    @State private var walks: [Cleanliness.Walk]?
    @State private var reason: String?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let walks {
                    if let reason {
                        Section { Text(reason).foregroundStyle(.secondary) }
                    } else if walks.isEmpty {
                        Section { Text("No cleanliness inspection is recorded here.").foregroundStyle(.secondary) }
                    }
                    ForEach(walks) { walk in
                        WalkSection(walk: walk)
                    }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the walks") }
                }
                Section {
                    NavigationLink(value: Route.cleanlinessInspect(location)) {
                        Label("Inspect this campus", systemImage: "sparkles")
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(walks?.first?.campus ?? "Cleanliness")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            let result = Cleanliness.walks(try await Backend.shared.call(.cleanliness_walks, Cleanliness.walksArgs(location: location)))
            reason = result.allowed ? nil : (result.reason ?? "Cleanliness inspections are open to Maintenance supervisors and above.")
            walks = result.walks
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct WalkSection: View {
    let walk: Cleanliness.Walk

    var body: some View {
        Section {
            ForEach(walk.ratings) { rating in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let place = rating.place {
                            Text("\(rating.area), \(place)")
                        } else {
                            Text(rating.area)
                        }
                        if let note = rating.note {
                            Text(note).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text("\(rating.level) of target \(rating.target)")
                        .font(.footnote)
                        .foregroundStyle(rating.meetsTarget ? Color.secondary : Color.orange)
                }
                .accessibilityElement(children: .combine)
            }
            if let note = walk.note {
                Text(note).font(.footnote)
            }
            if let wo = walk.followUp {
                NavigationLink(value: Route.workOrder(wo)) {
                    Label("Follow-up \(wo)\(walk.followUpStatus.map { ", " + $0 } ?? "")", systemImage: "wrench.and.screwdriver")
                }
            }
        } header: {
            Text("\(PlainDay.words(walk.day)), \(walk.inspector)")
        } footer: {
            if let average = walk.average {
                Text(String(format: "Average %.1f, %@. %ld of %ld areas at target.", average, walk.levelName, walk.met, walk.rated))
            }
        }
    }
}

struct CleanlinessInspectView: View {
    let location: String?
    @Environment(\.dismiss) private var dismiss
    @State private var card: Cleanliness.Scorecard?
    @State private var place = ""
    @State private var drafts: [Cleanliness.Draft] = []
    @State private var note = ""
    @State private var problem: String?
    @State private var done: String?
    @State private var working = false
    @State private var clientRef = UUID().uuidString

    var body: some View {
        Form {
            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    Button("Done") { dismiss() }
                }
            } else if let card, card.allowed, card.canInspect {
                form(card)
            } else if let card {
                Section { Text(card.reason ?? "Cleanliness inspections are recorded by Maintenance supervisors and above.").foregroundStyle(.secondary) }
            } else if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            } else {
                Section { ProgressView("Loading the district's areas") }
            }
        }
        .navigationTitle("Cleanliness inspection")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: Cleanliness.Scorecard) -> some View {
        Section {
            Picker("Campus or building", selection: $place) {
                Text("Choose one").tag("")
                ForEach(card.places) { p in
                    Text(p.name).tag(p.id)
                }
            }
        }
        ForEach($drafts) { $draft in
            Section {
                Picker("Level", selection: $draft.level) {
                    Text("Skip").tag(Int?.none)
                    ForEach(card.levels) { level in
                        Text("\(level.level). \(level.name)").tag(Int?.some(level.level))
                    }
                }
                if draft.level != nil {
                    TextField("Where, if not the whole area (optional)", text: $draft.place)
                    TextField("Note (optional)", text: $draft.note, axis: .vertical)
                }
            } header: {
                Text(draft.area)
            } footer: {
                if let level = draft.level, level >= card.followUpLevel {
                    Text("Level \(level) opens a custodial work order for this area.").foregroundStyle(Color.orange)
                } else {
                    Text("Target: level \(draft.target) or better.")
                }
            }
        }
        Section {
            TextField("Note on the walk (optional)", text: $note, axis: .vertical)
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
        Section {
            Button {
                Task { await save(card) }
            } label: {
                if working { ProgressView() } else { Text("Record the inspection") }
            }
            .disabled(working || Cleanliness.recordArgs(location: place, drafts: drafts, note: note, clientRef: clientRef) == nil)
        } footer: {
            Text("Rate the areas you walked. Skipped areas aren't counted.")
        }
    }

    private func load() async {
        do {
            let loaded = Cleanliness.Scorecard(json: try await Backend.shared.call(.cleanliness_scorecard, .object([:])))
            if drafts.isEmpty { drafts = Cleanliness.drafts(loaded.areas) }
            if place.isEmpty, let location, loaded.places.contains(where: { $0.id == location }) { place = location }
            card = loaded
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func save(_ card: Cleanliness.Scorecard) async {
        guard let args = Cleanliness.recordArgs(location: place, drafts: drafts, note: note, clientRef: clientRef) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.record_cleanliness_inspection, args)
            if reply["allowed"]?.bool == true {
                done = Cleanliness.recorded(reply, followUpLevel: card.followUpLevel)
                problem = nil
            } else {
                problem = Cleanliness.recorded(reply, followUpLevel: card.followUpLevel)
            }
        } catch {
            // The same walk can be sent again: the district records it once.
            problem = Assistant.message(error)
        }
    }
}
