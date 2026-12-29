import K12StackCore
import SwiftUI

// The Maintenance (Work Order Stack) screens on the phone (0282): the website's Overview, Assets and PM, Inspections,
// Campus health and Parts, rebuilt for the phone. Each reads one server function that returns only what the person
// sees on the website. A new asset and a recorded inspection are read back first and then go through the website's
// own functions (save_asset, record_inspection), which check again who may. Nothing here sends money out.

private func maintenanceTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

private func maintenanceProblem(_ text: String) -> some View {
    Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
}

private let campusHealthScreen = AppArea.Screen(stack: "work_orders", screen: "Campus health", title: "Campus health", symbol: "building.2")
private let inspectionsScreen = AppArea.Screen(stack: "work_orders", screen: "Inspections", title: "Inspections", symbol: "checklist")
private let checklistsScreen = AppArea.Screen(stack: "work_orders", screen: "Checklists", title: "Checklists", symbol: "checklist.checked")
private let assetsScreen = AppArea.Screen(stack: "work_orders", screen: "Assets and PM", title: "Assets and PM", symbol: "shippingbox")

/// One work order in a list, opening the phone's own work order screen.
private struct MaintenanceOrderRow: View {
    let order: MaintenanceScreens.OrderLine
    var showWho = true

    var body: some View {
        NavigationLink(value: Route.workOrder(order.id)) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(order.id).font(.subheadline.weight(.semibold))
                    Text(order.title).lineLimit(2)
                }
                Text(order.stateWords)
                    .font(.footnote)
                    .foregroundStyle(maintenanceTone(MaintenanceScreens.priorityTone(order.priority)))
                if let campus = order.campus {
                    Text(campus).font(.footnote).foregroundStyle(.secondary)
                }
                if showWho {
                    Text(order.whoWords).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Overview

struct MaintenanceOverviewView: View {
    @State private var overview: MaintenanceScreens.Overview?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let overview, overview.allowed {
                    content(overview)
                } else if let overview {
                    Section {
                        Text(overview.reason ?? "The Maintenance overview is for Maintenance staff and the cabinet.")
                            .foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { maintenanceProblem(problem) }
                } else {
                    Section { ProgressView("Loading the Maintenance overview") }
                }
            }
        }
        .glassList()
        .navigationTitle("Maintenance overview")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ o: MaintenanceScreens.Overview) -> some View {
        Section {
            Text(o.purpose).font(.subheadline).foregroundStyle(.secondary)
        }
        Section {
            Text(o.nextWords)
            NavigationLink(value: Route.workOrders) {
                Label("Open the work orders", systemImage: "wrench.and.screwdriver")
            }
            NavigationLink {
                AllWorkOrdersView()
            } label: {
                Label("Find any work order", systemImage: "magnifyingglass")
            }
        } header: {
            Text("Who's on first")
        }
        Section {
            LabeledContent("Open work orders", value: "\(o.open)")
            if o.notCorrective > 0 {
                Text("\(o.notCorrective) of them are PM, setup or follow-up work.").font(.footnote).foregroundStyle(.secondary)
            }
            LabeledContent("Emergency and high", value: "\(o.urgentCount)")
                .foregroundStyle(o.urgentCount > 0 ? Color.orange : Color.primary)
            LabeledContent("Past deadline", value: "\(o.breached)")
                .foregroundStyle(o.breached > 0 ? Color.red : Color.primary)
            LabeledContent("Close to the deadline", value: "\(o.atRisk)")
            if let overdue = o.inspectionsOverdue {
                NavigationLink(value: Route.screen(inspectionsScreen)) {
                    LabeledContent("Inspections overdue", value: "\(overdue)")
                }
            }
            if let pm = o.pmOverdue {
                NavigationLink(value: Route.screen(assetsScreen)) {
                    LabeledContent("PM overdue", value: "\(pm)")
                }
            }
            LabeledContent("Completed", value: "\(o.completed)")
                .foregroundStyle(Color.green)
        } header: {
            Text("The numbers")
        }
        if !o.campuses.isEmpty {
            Section {
                ForEach(o.campuses) { campus in
                    NavigationLink(value: Route.screen(campusHealthScreen)) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(campus.name)
                                let fci = MaintenanceScreens.fciWords(campus.fci)
                                Text("FCI \(fci)").font(.footnote).foregroundStyle(.secondary)
                                if campus.emergency > 0 || campus.late > 0 {
                                    Text("\(campus.emergency) emergency, \(campus.late) late")
                                        .font(.footnote)
                                        .foregroundStyle(Color.orange)
                                }
                            }
                            Spacer()
                            Text("\(campus.health)")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(maintenanceTone(campus.tone))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } header: {
                Text("Campus health, lowest first")
            } footer: {
                Text("80 and up is good, 65 to 79 needs watching, under 65 is poor.")
            }
        }
        if !o.byCategory.isEmpty {
            Section {
                ForEach(o.byCategory) { count in
                    VStack(alignment: .leading, spacing: 4) {
                        LabeledContent(count.category, value: "\(count.open)")
                        ProgressView(value: o.share(count))
                    }
                    .accessibilityElement(children: .combine)
                }
                ShareListButton(stack: "work_orders", screen: "Overview", records: ListDownload.records(o.byCategory))
            } header: {
                Text("Open by category")
            }
        }
        Section {
            if o.urgent.isEmpty {
                Text("Nothing is past its deadline.").foregroundStyle(.secondary)
            }
            ForEach(o.urgent) { order in
                MaintenanceOrderRow(order: order)
            }
            ShareListButton(stack: "work_orders", screen: "Overview", records: ListDownload.records(o.urgent))
        } header: {
            Text("Most urgent")
        } footer: {
            Text("Emergencies and work past its deadline. Overdue work escalates automatically every hour.")
        }
    }

    private func load() async {
        do {
            overview = MaintenanceScreens.Overview(json: try await Backend.shared.call(.wo_app_overview, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Assets and PM

struct MaintenanceAssetsView: View {
    @State private var assets: MaintenanceScreens.Assets?
    @State private var problem: String?
    @State private var filter = "All"
    @State private var adding = false
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let assets, assets.allowed {
                    content(assets)
                } else if let assets {
                    Section {
                        Text(assets.reason ?? "Assets and preventive maintenance are for Maintenance staff.")
                            .foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { maintenanceProblem(problem) }
                } else {
                    Section { ProgressView("Loading assets") }
                }
            }
        }
        .glassList()
        .navigationTitle("Assets and PM")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            NavigationStack {
                MaintenanceAssetForm(campuses: assets?.campuses ?? [], categories: assets?.categories ?? []) { words in
                    note = words
                    adding = false
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ a: MaintenanceScreens.Assets) -> some View {
        Section {
            Text("Equipment by campus with PM schedules, age against expected life, and replacement value, which feeds FCI. PM work orders open automatically ahead of the due date.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if a.canAdd {
                Button {
                    adding = true
                } label: {
                    Label("Add an asset", systemImage: "plus.circle")
                }
            }
        }
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        Section {
            LabeledContent("Assets", value: "\(a.count)")
            LabeledContent("PM overdue", value: "\(a.pmOverdue)")
                .foregroundStyle(a.pmOverdue > 0 ? Color.red : Color.primary)
            LabeledContent("PM due in 14 days", value: "\(a.pmDueSoon)")
                .foregroundStyle(a.pmDueSoon > 0 ? Color.orange : Color.primary)
            LabeledContent("Past expected life", value: "\(a.pastLife)")
            LabeledContent("Replacement value", value: MaintenanceScreens.dollars(a.replacementValue))
        }
        Section {
            Picker("Show", selection: $filter) {
                Text("All").tag("All")
                Text("Overdue").tag("PM overdue")
                Text("Due soon").tag("PM due soon")
                Text("Current").tag("Current")
            }
            .pickerStyle(.segmented)
            let shown = a.shown(filter)
            if shown.isEmpty {
                Text("No asset is in this list.").foregroundStyle(.secondary)
            }
            ForEach(shown) { asset in
                NavigationLink {
                    MaintenanceAssetDetailView(asset: asset)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(asset.key).font(.subheadline.weight(.semibold))
                            Text(asset.name).lineLimit(2)
                        }
                        Text(asset.pmWords).font(.footnote).foregroundStyle(maintenanceTone(asset.pmTone))
                        if let campus = asset.campus {
                            Text(campus).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "work_orders", screen: "Assets and PM", records: ListDownload.records(shown))
        } header: {
            Text("Assets, next PM first")
        }
    }

    private func load() async {
        do {
            assets = MaintenanceScreens.Assets(json: try await Backend.shared.call(.wo_app_assets, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct MaintenanceAssetDetailView: View {
    let asset: MaintenanceScreens.Asset

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(asset.nextWords)
                } header: {
                    Text("What's next")
                }
                Section {
                    LabeledContent("Asset tag", value: asset.key)
                    if let makeModel = asset.makeModel { LabeledContent("Make and model", value: makeModel) }
                    if let campus = asset.campus { LabeledContent("Campus", value: campus) }
                    if let category = asset.category { LabeledContent("Category", value: category) }
                }
                Section {
                    Text(asset.pmWords).foregroundStyle(maintenanceTone(asset.pmTone))
                    if let days = asset.pmIntervalDays {
                        LabeledContent("PM every", value: "\(days) days")
                    }
                } header: {
                    Text("Preventive maintenance")
                }
                Section {
                    if let life = asset.lifeWords {
                        Text(life).foregroundStyle(asset.pastLife ? Color.orange : Color.primary)
                        if let pct = asset.lifeUsedPct {
                            ProgressView(value: min(Double(pct), 100), total: 100)
                        }
                    } else {
                        Text("The district hasn't recorded when it was bought or how long it should last.")
                            .foregroundStyle(.secondary)
                    }
                    if asset.acquired != nil {
                        LabeledContent("Acquired", value: MaintenanceScreens.dayWords(asset.acquired))
                    }
                    if let cost = asset.cost { LabeledContent("Cost", value: MaintenanceScreens.dollars(cost)) }
                    if let replacement = asset.replacementCost {
                        LabeledContent("Replacement cost", value: MaintenanceScreens.dollars(replacement))
                    }
                } header: {
                    Text("Life and value")
                } footer: {
                    Text("Replacement value feeds the campus's FCI. An asset past its expected life counts toward FCI.")
                }
                Section {
                    if asset.openOrders.isEmpty {
                        Text("No work order is open on it.").foregroundStyle(.secondary)
                    }
                    ForEach(asset.openOrders) { order in
                        MaintenanceOrderRow(order: order, showWho: false)
                    }
                } header: {
                    Text("Open work")
                }
            }
        }
        .glassList()
        .navigationTitle(asset.key)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The website's "Add an asset" form, read back before it is saved.
struct MaintenanceAssetForm: View {
    let campuses: [MaintenanceScreens.Choice]
    let categories: [String]
    let onSaved: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = MaintenanceScreens.AssetDraft()
    @State private var hasAcquired = false
    @State private var acquired = Date()
    @State private var hasNextPM = false
    @State private var nextPM = Date()
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                TextField("Asset tag", text: $draft.key)
                    .textInputAutocapitalization(.characters)
                TextField("Name", text: $draft.name)
                Picker("Campus", selection: $draft.campusKey) {
                    Text("Choose one").tag("")
                    ForEach(campuses) { campus in
                        Text(campus.name).tag(campus.key)
                    }
                }
                Picker("Category", selection: $draft.category) {
                    Text("Choose one").tag("")
                    ForEach(categories, id: \.self) { category in
                        Text(category).tag(category)
                    }
                }
            } header: {
                Text("What it is")
            } footer: {
                Text("Saving a tag that's already on the list updates that asset.")
            }
            Section {
                TextField("Make (optional)", text: $draft.make)
                TextField("Model (optional)", text: $draft.model)
                TextField("Cost (optional)", text: $draft.cost)
                    .keyboardType(.decimalPad)
                Toggle("I know when it was acquired", isOn: $hasAcquired)
                if hasAcquired {
                    DatePicker("Acquired", selection: $acquired, displayedComponents: .date)
                }
                TextField("Expected life in years (optional)", text: $draft.lifeYears)
                    .keyboardType(.numberPad)
                TextField("Replacement cost (optional)", text: $draft.replacementCost)
                    .keyboardType(.decimalPad)
            } header: {
                Text("Life and value")
            }
            Section {
                TextField("PM every (days)", text: $draft.pmEvery)
                    .keyboardType(.numberPad)
                Toggle("Set the next PM date", isOn: $hasNextPM)
                if hasNextPM {
                    DatePicker("Next PM", selection: $nextPM, displayedComponents: .date)
                }
            } header: {
                Text("Preventive maintenance")
            } footer: {
                Text("Without a date, the first PM falls one interval from today. Its work order opens automatically ahead of the due date.")
            }
            let problems = current.problems
            if !problems.isEmpty {
                Section {
                    ForEach(problems, id: \.self) { line in
                        Text(line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if let problem {
                Section { maintenanceProblem(problem) }
            }
            Section {
                Button {
                    confirming = true
                } label: {
                    if working { ProgressView() } else { Text("Save the asset") }
                }
                .disabled(working || current.args() == nil)
            }
        }
        .navigationTitle("Add an asset")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .confirmationDialog(current.readBack(campusName: campusName), isPresented: $confirming, titleVisibility: .visible) {
            Button("Save the asset") {
                Task { await save() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    /// The draft with the dates the person chose.
    private var current: MaintenanceScreens.AssetDraft {
        var d = draft
        d.acquired = hasAcquired ? acquired : nil
        d.nextPM = hasNextPM ? nextPM : nil
        return d
    }

    private var campusName: String? {
        campuses.first { $0.key == draft.campusKey }?.name.replacingOccurrences(of: " (demo)", with: "")
    }

    private func save() async {
        guard let args = current.args() else { return }
        working = true
        defer { working = false }
        do {
            let result = MaintenanceScreens.assetSaved(try await Backend.shared.call(.save_asset, args))
            if result.ok {
                onSaved(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Inspections

struct MaintenanceInspectionsView: View {
    @State private var inspections: MaintenanceScreens.Inspections?
    @State private var problem: String?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let inspections, inspections.allowed {
                    content(inspections)
                } else if let inspections {
                    Section {
                        Text(inspections.reason ?? "Inspections are for Maintenance staff.").foregroundStyle(.secondary)
                    }
                } else if let problem {
                    Section { maintenanceProblem(problem) }
                } else {
                    Section { ProgressView("Loading inspections") }
                }
            }
        }
        .glassList()
        .navigationTitle("Inspections")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ i: MaintenanceScreens.Inspections) -> some View {
        Section {
            Text("Life-safety and condition checklists by location. A failed item opens follow-up work automatically.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            NavigationLink(value: Route.screen(checklistsScreen)) {
                Label("Checklists and places", systemImage: "list.bullet.clipboard")
            }
            if !i.canRecord {
                Text("Maintenance staff record inspections. You can see what's due and the results.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        Section {
            ForEach(MaintenanceScreens.inspectionStates, id: \.self) { state in
                let tone = state == "Current" ? "ok" : (state == "Due this week" ? "warn" : "bad")
                LabeledContent(state, value: "\(i.count(state))")
                    .foregroundStyle(i.count(state) > 0 ? maintenanceTone(tone) : Color.primary)
            }
        }
        if i.due.isEmpty {
            Section { Text("No checklist is set up yet.").foregroundStyle(.secondary) }
        }
        ForEach(i.groups) { group in
            Section {
                ForEach(group.checklists) { checklist in
                    NavigationLink {
                        MaintenanceChecklistView(checklist: checklist, canRecord: i.canRecord, startBlank: i.startBlank) { words in
                            note = words
                            Task { await load() }
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(checklist.name).fontWeight(.semibold)
                            Text(checklist.placeWords).font(.footnote).foregroundStyle(.secondary)
                            Text(checklist.lastWords).font(.footnote).foregroundStyle(maintenanceTone(checklist.tone))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                ShareListButton(stack: "work_orders", screen: "Inspections", records: ListDownload.records(group.checklists))
            } header: {
                Text(group.state)
            }
        }
        Section {
            if i.recent.isEmpty {
                Text("No inspection is recorded yet.").foregroundStyle(.secondary)
            }
            ForEach(i.recent) { result in
                MaintenanceResultRow(result: result)
            }
            ShareListButton(stack: "work_orders", screen: "Inspections", records: ListDownload.records(i.recent))
        } header: {
            Text("Recent results")
        }
    }

    private func load() async {
        do {
            inspections = MaintenanceScreens.Inspections(json: try await Backend.shared.call(.wo_app_inspections, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct MaintenanceResultRow: View {
    let result: MaintenanceScreens.InspectionResult

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(result.name).fontWeight(.semibold)
                Spacer()
                Text(result.status)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(result.passed ? Color.green : Color.red)
            }
            let place = [result.campus, result.area].compactMap { $0 }.joined(separator: ", ")
            Text(place).font(.footnote).foregroundStyle(.secondary)
            let when = MaintenanceScreens.dayWords(result.performedAt)
            let who = result.inspector ?? "Someone"
            Text("\(when), \(who)").font(.footnote).foregroundStyle(.secondary)
            if !result.failed.isEmpty {
                Text("Failed: " + result.failed.joined(separator: "; ")).font(.footnote).foregroundStyle(Color.red)
            }
            if let wo = result.followUp {
                NavigationLink(value: Route.workOrder(wo)) {
                    Label("Follow-up \(wo)", systemImage: "wrench.and.screwdriver").font(.footnote)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// One checklist: what it checks, and, for Maintenance staff, walking through it item by item.
struct MaintenanceChecklistView: View {
    let checklist: MaintenanceScreens.Checklist
    let canRecord: Bool
    let startBlank: Bool
    let onRecorded: @MainActor (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: MaintenanceScreens.InspectionDraft
    @State private var confirming = false
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    init(checklist: MaintenanceScreens.Checklist, canRecord: Bool, startBlank: Bool = true, onRecorded: @escaping @MainActor (String) -> Void) {
        self.checklist = checklist
        self.canRecord = canRecord
        self.startBlank = startBlank
        self.onRecorded = onRecorded
        _draft = State(initialValue: MaintenanceScreens.InspectionDraft(checklist, startBlank: startBlank))
    }

    var body: some View {
        Form {
            Section {
                Text(checklist.placeWords)
                Text(checklist.lastWords).foregroundStyle(maintenanceTone(checklist.tone))
                if let basis = checklist.basis {
                    Text(basis).font(.footnote).foregroundStyle(.secondary)
                }
                if checklist.frequencyDays > 0 {
                    LabeledContent("Every", value: "\(checklist.frequencyDays) days")
                }
            } header: {
                Text(checklist.category ?? "Checklist")
            }
            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green)
                    Button("Done") { dismiss() }
                }
            } else if canRecord {
                walk
            } else {
                Section {
                    ForEach(checklist.items) { item in
                        Text(item.label)
                    }
                } header: {
                    Text("What it checks")
                } footer: {
                    Text("Maintenance staff record this inspection.")
                }
            }
        }
        .navigationTitle(checklist.name)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(draft.readBack(checklist), isPresented: $confirming, titleVisibility: .visible) {
            Button("Record the inspection") {
                Task { await record() }
            }
            Button("Not yet", role: .cancel) {}
        }
    }

    @ViewBuilder private var walk: some View {
        Section {
            ForEach(checklist.items) { item in
                if item.isPassFail {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.label)
                        Picker(item.label, selection: passBinding(item.id)) {
                            Text("Not checked").tag(Bool?.none)
                            Text("Pass").tag(Bool?.some(true))
                            Text("Fail").tag(Bool?.some(false))
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                } else {
                    TextField(item.label, text: textBinding(item.id), axis: .vertical)
                }
            }
        } header: {
            Text("Walk the checklist")
        } footer: {
            Text("Answer every item. A failed item opens a follow-up work order for Maintenance.")
        }
        Section {
            TextField("Notes (optional)", text: $draft.notes, axis: .vertical)
        }
        let problems = draft.problems(checklist)
        if !problems.isEmpty {
            Section {
                ForEach(problems, id: \.self) { line in
                    Text(line).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        if let problem {
            Section { maintenanceProblem(problem) }
        }
        Section {
            Button {
                confirming = true
            } label: {
                if working { ProgressView() } else { Text("Record the inspection") }
            }
            .disabled(working || draft.args(checklist) == nil)
        }
    }

    private func passBinding(_ id: String) -> Binding<Bool?> {
        Binding(get: { draft.answers[id] }, set: { draft.answers[id] = $0 })
    }

    private func textBinding(_ id: String) -> Binding<String> {
        Binding(get: { draft.texts[id] ?? "" }, set: { draft.texts[id] = $0 })
    }

    private func record() async {
        guard let args = draft.args(checklist) else { return }
        working = true
        defer { working = false }
        do {
            let result = MaintenanceScreens.inspectionRecorded(try await Backend.shared.call(.record_inspection, args))
            if result.ok {
                done = result.words
                problem = nil
                onRecorded(result.words)
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Campus health

struct MaintenanceCampusHealthView: View {
    @State private var health: MaintenanceScreens.Health?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let health, health.allowed {
                    content(health)
                } else if let health {
                    Section { Text(health.reason ?? "Campus health is for Maintenance staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { maintenanceProblem(problem) }
                } else {
                    Section { ProgressView("Loading campus health") }
                }
            }
        }
        .glassList()
        .navigationTitle("Campus health")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ h: MaintenanceScreens.Health) -> some View {
        Section {
            Text("Health starts from each campus's condition score and loses points for open emergencies, high-priority and late work, failing inspections and overdue PM. FCI is open repair estimates plus assets past their life, over replacement value.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        Section {
            if h.campuses.isEmpty {
                Text("No campus has a zone set yet, so none is scored.").foregroundStyle(.secondary)
            }
            ForEach(h.lowestFirst) { campus in
                NavigationLink {
                    MaintenanceCampusHealthDetailView(campus: campus)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(campus.name).fontWeight(.semibold)
                            let fci = MaintenanceScreens.fciWords(campus.fci)
                            let band = campus.fciBand ?? ""
                            Text("FCI \(fci) \(band)").font(.footnote).foregroundStyle(.secondary)
                            Text(campus.nextWords).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(campus.health)")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(maintenanceTone(campus.tone))
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "work_orders", screen: "Campus health", records: ListDownload.records(h.lowestFirst))
        } header: {
            Text("Lowest first")
        } footer: {
            Text("FCI bands follow common practice: under 5% good, 5 to 10% fair, over 10% poor.")
        }
    }

    private func load() async {
        do {
            health = MaintenanceScreens.Health(json: try await Backend.shared.call(.wo_app_campus_health, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

struct MaintenanceCampusHealthDetailView: View {
    let campus: MaintenanceScreens.CampusHealth

    var body: some View {
        List {
            GlassRows {
                Section {
                    HStack {
                        Text("Health")
                        Spacer()
                        Text("\(campus.health)")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(maintenanceTone(campus.tone))
                    }
                    Text(campus.healthWords).font(.footnote).foregroundStyle(.secondary)
                    Text(campus.nextWords)
                } header: {
                    Text(campus.zone.map { "Zone \($0)" } ?? "Campus")
                }
                Section {
                    if campus.losses.isEmpty {
                        Text("Nothing open is taking points off.").foregroundStyle(.secondary)
                    }
                    ForEach(campus.losses, id: \.self) { line in
                        Text(line).font(.subheadline)
                    }
                } header: {
                    Text("Where the points went")
                }
                Section {
                    LabeledContent("FCI", value: MaintenanceScreens.fciWords(campus.fci))
                    if let band = campus.fciBand {
                        let tone = band == "Poor" ? "bad" : (band == "Fair" ? "warn" : "ok")
                        LabeledContent("Band", value: band).foregroundStyle(maintenanceTone(tone))
                    }
                } footer: {
                    Text("Under 5% good, 5 to 10% fair, over 10% poor.")
                }
                Section {
                    if campus.openOrders.isEmpty {
                        Text("No repair work is open here.").foregroundStyle(.secondary)
                    }
                    ForEach(campus.openOrders) { order in
                        MaintenanceOrderRow(order: order, showWho: false)
                    }
                } header: {
                    Text("Open work, most urgent first")
                }
                if !campus.failing.isEmpty {
                    Section {
                        ForEach(campus.failing, id: \.self) { line in
                            Text(line)
                        }
                        NavigationLink(value: Route.screen(inspectionsScreen)) {
                            Label("Open Inspections", systemImage: "checklist")
                        }
                    } header: {
                        Text("Failing its last inspection")
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(campus.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Parts

struct MaintenancePartsView: View {
    @State private var parts: MaintenanceScreens.Parts?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let parts, parts.allowed {
                    content(parts)
                } else if let parts {
                    Section { Text(parts.reason ?? "Parts are for Maintenance staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { maintenanceProblem(problem) }
                } else {
                    Section { ProgressView("Loading parts") }
                }
            }
        }
        .glassList()
        .navigationTitle("Parts")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ p: MaintenanceScreens.Parts) -> some View {
        Section {
            Text("Stock in every place and parts issued to work orders. Issuing a part takes it out of stock and adds it to the job cost; Purchasing hears when stock is low.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("To use a part, open its work order and choose where it comes from.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            NavigationLink {
                StockPlacesView()
            } label: {
                Label("Places, moves and counts", systemImage: "shippingbox")
            }
            LabeledContent("Parts to reorder", value: "\(p.reorderCount)")
                .foregroundStyle(p.reorderCount > 0 ? Color.red : Color.primary)
        }
        Section {
            if p.stock.isEmpty {
                Text("No stock is recorded.").foregroundStyle(.secondary)
            }
            ForEach(p.stock) { stock in
                NavigationLink {
                    MaintenancePartDetailView(stock: stock, issues: p.issues(of: stock.item))
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stock.name)
                            Text(stock.stockWords).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        let label = stock.reorder ? "Reorder" : "OK"
                        Text(label)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(stock.reorder ? Color.red : Color.green)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "work_orders", screen: "Parts", records: ListDownload.records(p.stock))
        } header: {
            Text("Stock")
        }
        Section {
            if p.used.isEmpty {
                Text("No parts issued yet. Open a work order to issue one.").foregroundStyle(.secondary)
            }
            ForEach(p.used) { issue in
                MaintenanceIssueRow(issue: issue)
            }
        } header: {
            Text("Recently issued")
        }
    }

    private func load() async {
        do {
            parts = MaintenanceScreens.Parts(json: try await Backend.shared.call(.wo_app_parts, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct MaintenanceIssueRow: View {
    let issue: MaintenanceScreens.Issue

    var body: some View {
        NavigationLink(value: Route.workOrder(issue.workOrder)) {
            VStack(alignment: .leading, spacing: 2) {
                Text(issue.name)
                Text(issue.lineWords).font(.footnote).foregroundStyle(.secondary)
                if let title = issue.title {
                    Text(title).font(.footnote).foregroundStyle(.secondary)
                }
                let when = MaintenanceScreens.dayWords(issue.issuedAt)
                let who = issue.issuedBy ?? "Someone"
                Text("\(when), \(who)").font(.footnote).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct MaintenancePartDetailView: View {
    let stock: MaintenanceScreens.Stock
    let issues: [MaintenanceScreens.Issue]

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(stock.nextWords).foregroundStyle(stock.reorder ? Color.red : Color.primary)
                    LabeledContent("On hand", value: MaintenanceScreens.quantity(stock.onHand))
                    LabeledContent("Reorder at", value: MaintenanceScreens.quantity(stock.reorderPoint))
                    if let qty = stock.reorderQty {
                        LabeledContent("Reorder quantity", value: MaintenanceScreens.quantity(qty))
                    }
                    if let cost = stock.unitCost {
                        LabeledContent("Unit cost", value: MaintenanceScreens.cents(cost))
                    }
                    if let place = stock.place {
                        LabeledContent("Kept at", value: place)
                    }
                } header: {
                    Text(stock.item)
                }
                Section {
                    if issues.isEmpty {
                        Text("None issued recently.").foregroundStyle(.secondary)
                    }
                    ForEach(issues) { issue in
                        MaintenanceIssueRow(issue: issue)
                    }
                } header: {
                    Text("Recently issued")
                }
            }
        }
        .glassList()
        .navigationTitle(stock.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
