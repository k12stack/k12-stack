import K12StackCore
import SwiftUI

// The Energy Management Stack on the phone (Energy 0163-0166, 0285): Command center, Equipment, Accounts and meters,
// Bills, and Budget and forecast, each rebuilt for the phone. Every screen reads the same server function as the
// website, and every change is the stack's own function, which checks the person again. The stack monitors and
// recommends: nothing here changes a building's equipment. Entering, keying, reviewing and sending a bill for payment
// stay on the website (Accounts Payable steps), and so does a gateway's setup code, a device credential shown once.

private func energyColor(_ tone: String) -> Color {
    switch tone {
    case "bad": return Color.red
    case "warn": return Color.orange
    default: return Color.green
    }
}

/// The reply of a screen's function, or why there is none.
private func energyRead(_ call: ServerCall, _ args: JSONValue = .object([:])) async -> (JSONValue?, String?) {
    do {
        let reply = try await Backend.shared.call(call, args)
        if reply.isNull { return (.object(["allowed": .bool(false)]), nil) }
        return (reply, nil)
    } catch {
        return (nil, Assistant.message(error))
    }
}

private struct EnergyRefusal: View {
    let reason: String?

    var body: some View {
        Section {
            Text(reason ?? EnergyScreens.notYours).foregroundStyle(.secondary)
        }
    }
}

private struct EnergyProblem: View {
    let problem: String

    var body: some View {
        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
    }
}

private struct EnergyNote: View {
    let note: String
    let ok: Bool

    var body: some View {
        Section {
            Label(note, systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(ok ? Color.green : Color.orange)
        }
    }
}

/// What a screen is for, what is next and who has it, said first.
private struct EnergyIntro: View {
    let text: String
    let sample: Bool

    var body: some View {
        Section {
            Text(text)
        } footer: {
            if sample {
                Text(EnergyScreens.sampleNote)
            }
        }
    }
}

/// A step that stays on the website, said where the button would be.
private struct EnergyOnWebsite: View {
    let what: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(what)
                Text(EnergyScreens.onWebsite).font(.footnote).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "desktopcomputer")
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Command center

struct EnergyCommandCenterView: View {
    @State private var home: EnergyScreens.CommandCenter?
    @State private var problem: String?
    @State private var note: String?
    @State private var noteOK = true
    @State private var running = false
    @State private var campus: String?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    EnergyRefusal(reason: home.reason)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading the command center") }
                }
            }
        }
        .glassList()
        .navigationTitle("Energy command center")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ home: EnergyScreens.CommandCenter) -> some View {
        EnergyIntro(text: home.headline, sample: home.sample)
        if let note { EnergyNote(note: note, ok: noteOK) }
        Section {
            LabeledContent("Need attention", value: "\(home.exceptions.count), \(home.high) high")
            LabeledContent("Estimated cost of open problems", value: "\(EnergyScreens.money(home.atRisk)) a month")
            VStack(alignment: .leading, spacing: 2) {
                LabeledContent("Utility cost, last 12 months", value: EnergyScreens.money(home.cost12m))
                Text(home.yearWords).font(.footnote).foregroundStyle(.secondary)
            }
            if let electricity = home.electricity {
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("Electricity, last 30 days", value: "\(EnergyScreens.trim(electricity.last30)) \(electricity.unit)")
                    Text(electricity.changeWords).font(.footnote).foregroundStyle(.secondary)
                }
            }
            if let peak = home.peakDemand {
                LabeledContent("Peak demand, last 30 days", value: "\(EnergyScreens.trim(peak)) kW")
            }
            LabeledContent("Interval meters reporting") {
                Text("\(home.metersReporting) of \(home.metersInterval)")
                    .foregroundStyle(home.metersReporting < home.metersInterval ? Color.orange : Color.primary)
            }
        } header: {
            Text("At a glance")
        } footer: {
            Text("A cost of an open problem is an estimate, not a saving.")
        }
        if home.canRun {
            Section {
                Button {
                    Task { await run() }
                } label: {
                    if running { ProgressView() } else { Label("Run the checks now", systemImage: "arrow.clockwise.circle") }
                }
                .disabled(running)
            } footer: {
                Text("Each check looks at every bill, meter and piece of equipment again.")
            }
        }
        let shown = home.exceptions(at: campus)
        Section {
            if shown.isEmpty {
                Text(EnergyScreens.nothingOpen).foregroundStyle(.secondary)
            }
            ForEach(shown) { x in
                NavigationLink {
                    EnergyExceptionView(exception: x, canWork: home.canWork) { words in
                        note = words
                        noteOK = true
                        Task { await load() }
                    }
                } label: {
                    EnergyExceptionRow(exception: x)
                }
            }
        } header: {
            Text(campus.map { "Needs attention at \($0)" } ?? "Needs attention")
        } footer: {
            if campus != nil {
                Button("Show every campus") { campus = nil }
            } else if home.canWork {
                Text("Open one to see its evidence and acknowledge or close it.")
            } else {
                Text("Energy Management staff acknowledge and close each item. You can read them.")
            }
        }
        Section {
            if home.sites.isEmpty {
                Text("No buildings are set up yet. Add them on Accounts and meters.").foregroundStyle(.secondary)
            }
            ForEach(home.sites) { site in
                Button {
                    campus = site.label
                } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: Tone.symbol(site.tone))
                            .foregroundStyle(energyColor(site.tone))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(site.label).fontWeight(.semibold).foregroundStyle(Color.primary)
                            Text(site.openWords).font(.footnote).foregroundStyle(Color.primary)
                            Text(site.useWords).font(.footnote).foregroundStyle(Color.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                .disabled(site.open == 0)
            }
        } header: {
            Text("Campuses")
        } footer: {
            Text("Tap a campus to see only its items. Energy use per square foot is the last 30 days of interval data, scaled to a year.")
        }
        Section {
            if home.costByCommodity.isEmpty {
                Text("No bills entered yet.").foregroundStyle(.secondary)
            }
            ForEach(home.costByCommodity) { c in
                LabeledContent(c.label, value: EnergyScreens.money(c.cost))
            }
            ShareListButton(stack: "energy", screen: "Command center", records: ListDownload.records(home.costByCommodity))
        } header: {
            Text("Cost by utility, last 12 months")
        }
    }

    private func load() async {
        let (reply, failed) = await energyRead(.energy_command_center)
        if let reply { home = EnergyScreens.CommandCenter(json: reply) }
        problem = failed
    }

    private func run() async {
        running = true
        defer { running = false }
        do {
            let reply = try await Backend.shared.call(.run_energy_detectors, .object([:]))
            note = EnergyScreens.ranWords(reply)
            noteOK = reply["allowed"]?.bool == true
            await load()
        } catch {
            note = Assistant.message(error)
            noteOK = false
        }
    }
}

private struct EnergyExceptionRow: View {
    let exception: EnergyScreens.Exception

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(exception.priority)")
                .font(.headline.monospacedDigit())
                .frame(minWidth: 34)
                .padding(.vertical, 4)
                .background(energyColor(exception.tone).opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel("Priority \(exception.priority) of 100")
            VStack(alignment: .leading, spacing: 2) {
                Text(exception.title).fontWeight(.semibold)
                Text("\(exception.severity) · \(exception.kindWords) · \(exception.status)")
                    .font(.footnote)
                    .foregroundStyle(energyColor(exception.tone))
                Text(exception.placeWords).font(.footnote).foregroundStyle(.secondary)
                Text(exception.costWords).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EnergyExceptionView: View {
    let exception: EnergyScreens.Exception
    let canWork: Bool
    let onDone: (String) -> Void

    @State private var profile: EnergyScreens.Profile?
    @State private var working = false
    @State private var result: String?
    @State private var refusal: String?

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text(exception.detail)
                    if let cause = exception.likelyCause {
                        LabeledContent("Likely cause") { Text(cause).multilineTextAlignment(.trailing) }
                    }
                    if let next = exception.nextStep {
                        LabeledContent("Next step") { Text(next).multilineTextAlignment(.trailing) }
                    }
                    LabeledContent("Cost", value: exception.costWords)
                    LabeledContent("Confidence", value: exception.confidenceWords)
                    LabeledContent("Where", value: exception.placeWords)
                } header: {
                    Text(exception.kindWords)
                } footer: {
                    Text(exception.whoWords)
                }
                if exception.meterID != nil {
                    Section {
                        if let profile, profile.found, !profile.hours.isEmpty {
                            EnergyHoursChart(profile: profile)
                        } else if profile != nil {
                            Text("No readings for this meter.").foregroundStyle(.secondary)
                        } else {
                            ProgressView("Loading the meter")
                        }
                    } header: {
                        Text("The last 10 days, hour by hour")
                    } footer: {
                        if let profile { Text(profile.captionWords) }
                    }
                }
                if !exception.evidence.isEmpty {
                    Section("The evidence") {
                        ForEach(exception.evidence, id: \.label) { fact in
                            LabeledContent(fact.label) { Text(fact.value).multilineTextAlignment(.trailing) }
                        }
                    }
                }
                if let result {
                    EnergyNote(note: result, ok: true)
                } else if canWork {
                    Section {
                        DecisionCardView(card: EnergyScreens.card(for: exception), decision: EnergyScreens.decision(for: exception),
                                         busy: working) { option, reason in
                            Task { await decide(option, reason) }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                    if let refusal { EnergyProblem(problem: refusal) }
                } else {
                    Section {
                        Text("Energy Management staff acknowledge and close this item. You can read it.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(exception.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadProfile() }
    }

    private func loadProfile() async {
        guard let meter = exception.meterID else { return }
        let (reply, _) = await energyRead(.meter_profile, EnergyScreens.profileArgs(meter: meter, days: 10))
        profile = EnergyScreens.Profile(json: reply ?? .null)
    }

    private func decide(_ option: Decision.Option, _ reason: String) async {
        let status = EnergyScreens.status(for: option.choice, current: exception.status)
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.work_energy_exception, EnergyScreens.workArgs(exception.id, status: status, note: reason))
            if reply["allowed"]?.bool == true {
                let words = EnergyScreens.workedWords(status)
                result = words
                refusal = nil
                onDone(words)
            } else {
                refusal = reply["reason"]?.string ?? "It was not saved."
            }
        } catch {
            refusal = Assistant.message(error)
        }
    }
}

// MARK: - A meter's or a point's hours

/// Hour by hour, with hours that have no reading shaded and left as a gap, never drawn as zero.
private struct EnergyHoursChart: View {
    let profile: EnergyScreens.Profile

    var body: some View {
        GeometryReader { geo in
            let hours = profile.hours
            let top = max(profile.highest, 1)
            let step = hours.count > 1 ? geo.size.width / CGFloat(hours.count - 1) : geo.size.width
            let height = geo.size.height
            ZStack(alignment: .topLeading) {
                ForEach(Array(hours.enumerated()), id: \.offset) { index, hour in
                    if hour.value == nil {
                        Rectangle()
                            .fill(Color.orange.opacity(0.18))
                            .frame(width: max(step, 1), height: height)
                            .offset(x: CGFloat(index) * step - step / 2)
                    }
                }
                Path { path in
                    var open = false
                    for (index, hour) in hours.enumerated() {
                        guard let value = hour.value else {
                            open = false
                            continue
                        }
                        let point = CGPoint(x: CGFloat(index) * step, y: height * (1 - CGFloat(value / top)))
                        if open { path.addLine(to: point) } else { path.move(to: point) }
                        open = true
                    }
                }
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.75, lineJoin: .round))
            }
        }
        .frame(height: 160)
        .clipped()
        .accessibilityElement()
        .accessibilityLabel(accessibilityWords)
    }

    private var accessibilityWords: String {
        "Hourly values. Highest \(EnergyScreens.trim(profile.highest)) \(profile.unit). \(profile.missing) hours with no reading."
    }
}

private struct EnergyHistoryView: View {
    enum Source {
        case meter(String)
        case point(String)
    }

    let source: Source
    let title: String
    @State private var profile: EnergyScreens.Profile?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let profile, profile.found {
                    Section {
                        if profile.hours.isEmpty {
                            Text("No readings yet.").foregroundStyle(.secondary)
                        } else {
                            EnergyHoursChart(profile: profile)
                        }
                    } header: {
                        Text(spanWords)
                    } footer: {
                        Text(footerWords(profile))
                    }
                } else if profile != nil {
                    EnergyRefusal(reason: nil)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading the readings") }
                }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private var spanWords: String {
        switch source {
        case .meter: return "The last 14 days, hour by hour"
        case .point: return "The last three days, hour by hour"
        }
    }

    private func footerWords(_ profile: EnergyScreens.Profile) -> String {
        let sample = profile.sample ? " \(EnergyScreens.sampleNote)" : ""
        return profile.captionWords + "." + sample
    }

    private func load() async {
        let result: (JSONValue?, String?)
        switch source {
        case let .meter(id): result = await energyRead(.meter_profile, EnergyScreens.profileArgs(meter: id, days: 14))
        case let .point(id): result = await energyRead(.point_history, EnergyScreens.historyArgs(point: id, hours: 72))
        }
        if let reply = result.0 { profile = EnergyScreens.Profile(json: reply) }
        problem = result.1
    }
}

// MARK: - One form for every Energy setup step

/// A sheet's form: the fields, what is still missing, and Save, which runs the stack's own function.
private struct EnergyForm<Fields: View>: View {
    let title: String
    let call: ServerCall
    let args: JSONValue?
    let missing: String?
    let footer: String?
    let saved: String
    let done: (String) -> Void
    @ViewBuilder var fields: Fields

    @Environment(\.dismiss) private var dismiss
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            fields
            if let footer {
                Section { Text(footer).font(.footnote).foregroundStyle(.secondary) }
            }
            if let problem {
                EnergyProblem(problem: problem)
            } else if let missing {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || args == nil)
            }
        }
    }

    private func save() async {
        guard let args else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(call, args)
            let said = EnergyScreens.savedWords(reply, done: saved)
            if said.ok { done(said.words) } else { problem = said.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct EnergyPicker: View {
    let title: String
    @Binding var selection: String
    let picks: [EnergyScreens.Pick]
    var blank: String = "Choose"

    var body: some View {
        Picker(title, selection: $selection) {
            Text(blank).tag("")
            ForEach(picks) { pick in
                Text(pick.label).tag(pick.value)
            }
        }
    }
}

private func placePicks(_ places: [EnergyScreens.Place]) -> [EnergyScreens.Pick] {
    places.map { EnergyScreens.Pick($0.id, $0.label) }
}

// MARK: - Equipment

struct EnergyEquipmentView: View {
    private enum Sheet: Identifiable {
        case equipment, connection
        case name(EnergyScreens.LoosePoint)

        var id: String {
            switch self {
            case .equipment: return "equipment"
            case .connection: return "connection"
            case let .name(point): return "name-\(point.id)"
            }
        }
    }

    @State private var home: EnergyScreens.EquipmentHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var noteOK = true
    @State private var sheet: Sheet?
    @State private var removing: EnergyScreens.Gateway?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    EnergyRefusal(reason: home.reason)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading equipment") }
                }
            }
        }
        .glassList()
        .navigationTitle("Equipment")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let home, home.allowed, home.canSetup || home.canManage {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        if home.canSetup {
                            Button { sheet = .equipment } label: { Label("Add equipment", systemImage: "plus") }
                        }
                        if home.canManage {
                            Button { sheet = .connection } label: { Label("Add a connection", systemImage: "point.3.connected.trianglepath.dotted") }
                        }
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                    .accessibilityLabel("Add")
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { which in
            NavigationStack { form(which) }
        }
        .confirmationDialog("Remove this gateway?", isPresented: removingShown, titleVisibility: .visible, presenting: removing) { gateway in
            Button("Remove \(gateway.name)", role: .destructive) { Task { await remove(gateway) } }
        } message: { _ in
            Text("It will be refused from now on, and its connections are switched off. Readings already received are kept.")
        }
    }

    private var removingShown: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }

    @ViewBuilder private func form(_ which: Sheet) -> some View {
        switch which {
        case .equipment: EnergyEquipmentForm(home: home, done: finished)
        case .connection: EnergyConnectionForm(gateways: home?.activeGateways ?? [], demo: home?.demo ?? false, done: finished)
        case let .name(point): EnergyPointForm(point: point, home: home, done: finished)
        }
    }

    private func finished(_ words: String) {
        note = words
        noteOK = true
        sheet = nil
        Task { await load() }
    }

    @ViewBuilder private func content(_ home: EnergyScreens.EquipmentHome) -> some View {
        EnergyIntro(text: home.headline, sample: home.sample)
        Section {
            Label(EnergyScreens.readOnly, systemImage: "lock.shield")
        } header: {
            Text("Read only")
        }
        if let note { EnergyNote(note: note, ok: noteOK) }
        Section {
            if home.equipment.isEmpty {
                Text("No equipment yet.").foregroundStyle(.secondary)
            }
            ForEach(home.equipment) { item in
                NavigationLink {
                    EnergyEquipmentDetail(equipment: item)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).fontWeight(.semibold)
                        Text(item.site).font(.footnote).foregroundStyle(.secondary)
                        Text(item.kindWords).font(.footnote).foregroundStyle(.secondary)
                        Text(item.faultWords).font(.footnote)
                            .foregroundStyle(item.open > 0 ? Color.orange : Color.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("Equipment")
        } footer: {
            Text("Open one for what each point reads now, and its last three days.")
        }
        if !home.loose.isEmpty {
            Section {
                ForEach(home.loose) { point in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(point.title).fontWeight(.semibold)
                        Text("\(point.connection) · \(point.address)").font(.footnote).foregroundStyle(.secondary)
                        Text(EnergyScreens.readingWords(point.value, unit: point.unit)).font(.footnote)
                        if home.canSetup {
                            Button("Name it") { sheet = .name(point) }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            } header: {
                Text("Points waiting to be named")
            } footer: {
                Text("A connection found these. Until someone says which equipment each belongs to and what it measures, no check uses it.")
            }
        }
        Section {
            if home.connections.isEmpty {
                Text("No connections yet.").foregroundStyle(.secondary)
            }
            ForEach(home.connections) { c in
                VStack(alignment: .leading, spacing: 2) {
                    Text(c.name).fontWeight(.semibold)
                    Text(connectionLine(c)).font(.footnote).foregroundStyle(.secondary)
                    Text(c.sample ? "Simulated" : c.status).font(.footnote)
                        .foregroundStyle(c.status == "Error" ? Color.red : Color.secondary)
                    if let error = c.lastError {
                        Text(error).font(.footnote).foregroundStyle(Color.red)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Connections")
        }
        Section {
            if home.gateways.isEmpty {
                Text("No gateway yet. A gateway is a small program the district runs on its own network.").foregroundStyle(.secondary)
            }
            ForEach(home.gateways) { g in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(g.name).fontWeight(.semibold)
                        Text(g.stateWords).font(.footnote)
                            .foregroundStyle(g.online ? Color.green : Color.secondary)
                    }
                    Spacer()
                    if home.canManage, !g.revoked {
                        Button("Remove", role: .destructive) { removing = g }
                            .buttonStyle(.borderless)
                    }
                }
            }
            if home.canManage {
                EnergyOnWebsite(what: "Adding a gateway gives a setup code that is shown once, so it is done on the website.")
            }
        } header: {
            Text("Gateways")
        }
    }

    private func connectionLine(_ c: EnergyScreens.Connection) -> String {
        var parts = [EnergyScreens.protocolWords(c.protocolCode)]
        if let gateway = c.gateway { parts.append(gateway) }
        parts.append(c.readEveryWords)
        parts.append("\(c.points) points")
        if c.unmapped > 0 { parts.append("\(c.unmapped) to name") }
        return parts.joined(separator: " · ")
    }

    private func load() async {
        let (reply, failed) = await energyRead(.energy_equipment_overview)
        if let reply { home = EnergyScreens.EquipmentHome(json: reply) }
        problem = failed
    }

    private func remove(_ gateway: EnergyScreens.Gateway) async {
        removing = nil
        do {
            let reply = try await Backend.shared.call(.revoke_energy_gateway, EnergyScreens.revokeArgs(gateway.id))
            let said = EnergyScreens.savedWords(reply, done: "Removed. Its connections are switched off.")
            note = said.words
            noteOK = said.ok
            await load()
        } catch {
            note = Assistant.message(error)
            noteOK = false
        }
    }
}

private struct EnergyEquipmentDetail: View {
    let equipment: EnergyScreens.Equipment

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Building", value: equipment.site)
                    if !equipment.type.isEmpty { LabeledContent("Kind", value: equipment.type) }
                    if let serves = equipment.serves { LabeledContent("Serves", value: serves) }
                    if let asset = equipment.asset { LabeledContent("Asset", value: asset) }
                    LabeledContent("Faults") {
                        Text(equipment.faultWords).foregroundStyle(equipment.open > 0 ? Color.orange : Color.secondary)
                    }
                } footer: {
                    if equipment.open > 0 {
                        Text("Open faults are worked on the command center.")
                    } else if equipment.sample {
                        Text(EnergyScreens.sampleNote)
                    }
                }
                Section {
                    if equipment.points.isEmpty {
                        Text("No points mapped. Name them on Equipment when a connection finds them.").foregroundStyle(.secondary)
                    }
                    ForEach(equipment.points) { point in
                        NavigationLink {
                            EnergyHistoryView(source: .point(point.id), title: point.name ?? point.role)
                        } label: {
                            LabeledContent(point.role, value: point.valueWords)
                        }
                    }
                } header: {
                    Text("Now")
                } footer: {
                    Text(EnergyScreens.readOnly)
                }
            }
        }
        .glassList()
        .navigationTitle(equipment.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct EnergyEquipmentForm: View {
    let home: EnergyScreens.EquipmentHome?
    let done: (String) -> Void
    @State private var draft = EnergyScreens.EquipmentDraft()

    var body: some View {
        EnergyForm(title: "Add equipment", call: .save_equipment, args: draft.args, missing: draft.problem,
                   footer: "Then name its points when a connection finds them.", saved: "Equipment saved.", done: done) {
            Section {
                EnergyPicker(title: "Building", selection: $draft.place, picks: placePicks(home?.places ?? []))
                TextField("Name, such as RTU-3", text: $draft.name)
                EnergyPicker(title: "Kind", selection: $draft.type, picks: home?.types ?? [])
                TextField("What it serves, such as Rooms 101 to 118", text: $draft.serves)
                TextField("Asset key (optional)", text: $draft.asset)
                    .textInputAutocapitalization(.characters)
            }
        }
    }
}

private struct EnergyPointForm: View {
    let home: EnergyScreens.EquipmentHome?
    let point: EnergyScreens.LoosePoint
    let done: (String) -> Void
    @State private var draft: EnergyScreens.PointDraft

    init(point: EnergyScreens.LoosePoint, home: EnergyScreens.EquipmentHome?, done: @escaping (String) -> Void) {
        self.point = point
        self.home = home
        self.done = done
        _draft = State(initialValue: EnergyScreens.PointDraft(point: point))
    }

    var body: some View {
        EnergyForm(title: "Name this point", call: .map_energy_point, args: draft.args, missing: draft.problem,
                   footer: equipmentPicks.isEmpty ? "Add the equipment first." : nil, saved: "Point named.", done: done) {
            Section {
                LabeledContent("Point", value: point.title)
                LabeledContent("Address", value: point.address)
                EnergyPicker(title: "Equipment", selection: $draft.equipment, picks: equipmentPicks)
                EnergyPicker(title: "What it measures", selection: $draft.role, picks: home?.roles ?? [])
                TextField("Unit", text: $draft.unit)
            }
        }
        .onChange(of: draft.role) { _, role in
            if draft.unit.isEmpty, let unit = home?.roleUnits[role] { draft.unit = unit }
        }
    }

    private var equipmentPicks: [EnergyScreens.Pick] {
        (home?.equipment ?? []).map { EnergyScreens.Pick($0.id, "\($0.name) · \($0.site)") }
    }
}

private struct EnergyConnectionForm: View {
    let gateways: [EnergyScreens.Gateway]
    let demo: Bool
    let done: (String) -> Void
    @State private var draft = EnergyScreens.ConnectionDraft()

    var body: some View {
        EnergyForm(title: "Add a connection", call: .save_energy_connection, args: draft.args, missing: draft.problem,
                   footer: demo ? "No passwords: they stay on the gateway. A simulator connection makes sample data and is labelled that way everywhere." : "No passwords: they stay on the gateway.",
                   saved: "Connection saved.", done: done) {
            Section {
                TextField("Name, such as Founders High BACnet", text: $draft.name)
                EnergyPicker(title: "Protocol", selection: $draft.protocolCode, picks: EnergyScreens.protocols(demo: demo))
                EnergyPicker(title: "Gateway", selection: $draft.gateway, picks: gateways.map { EnergyScreens.Pick($0.id, $0.name) },
                             blank: demo ? "None (simulator only)" : "Choose a gateway")
                TextField("Address, such as 10.20.0.5:47808/1201", text: $draft.address)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                LabeledContent("Read every (seconds)") {
                    TextField("300", text: $draft.poll)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
    }
}

// MARK: - Accounts and meters

struct EnergyAccountsView: View {
    private enum Sheet: String, Identifiable {
        case provider, building, account, meter
        var id: String { rawValue }
    }

    @State private var home: EnergyScreens.AccountsHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var sheet: Sheet?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    EnergyRefusal(reason: home.reason)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading accounts and meters") }
                }
            }
        }
        .glassList()
        .navigationTitle("Accounts and meters")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let home, home.allowed, home.canSetup {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { sheet = .provider } label: { Label("Add a provider", systemImage: "building.2") }
                        Button { sheet = .building } label: { Label("Add a building", systemImage: "building") }
                        Button { sheet = .account } label: { Label("Add an account", systemImage: "creditcard") }
                        Button { sheet = .meter } label: { Label("Add a meter", systemImage: "gauge.with.dots.needle.50percent") }
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                    .accessibilityLabel("Add")
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { which in
            NavigationStack { form(which) }
        }
    }

    @ViewBuilder private func form(_ which: Sheet) -> some View {
        switch which {
        case .provider: EnergyProviderForm(done: finished)
        case .building: EnergyBuildingForm(locations: home?.locations ?? [], done: finished)
        case .account: EnergyAccountForm(providers: home?.providers ?? [], done: finished)
        case .meter: EnergyMeterForm(home: home, done: finished)
        }
    }

    private func finished(_ words: String) {
        note = words
        sheet = nil
        Task { await load() }
    }

    @ViewBuilder private func content(_ home: EnergyScreens.AccountsHome) -> some View {
        Section {
            NavigationLink {
                EnergyNumbersView()
            } label: {
                Label("Where these numbers come from", systemImage: "number")
            }
        }
        EnergyIntro(text: home.headline, sample: home.sample)
        if let note { EnergyNote(note: note, ok: true) }
        Section {
            ForEach(home.accounts) { account in
                NavigationLink {
                    EnergyAccountDetail(account: account)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(account.number).fontWeight(.semibold)
                        Text("\(account.provider) · \(EnergyScreens.commodityWords(account.commodity))")
                            .font(.footnote).foregroundStyle(.secondary)
                        Text(accountLine(account)).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "energy", screen: "Accounts and meters", records: ListDownload.records(home.accounts))
        } header: {
            Text("Utility accounts")
        }
        Section {
            if home.buildings.isEmpty {
                Text("No buildings yet.").foregroundStyle(.secondary)
            }
            ForEach(home.buildings) { b in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(b.campus) · \(b.name)").fontWeight(.semibold)
                    Text(buildingLine(b)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Buildings")
        }
        Section {
            if home.providers.isEmpty {
                Text("No providers yet.").foregroundStyle(.secondary)
            }
            ForEach(home.providers) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).fontWeight(.semibold)
                    Text(providerLine(p)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Providers")
        } footer: {
            Text("A provider's vendor in Business and Finance is who its bills are paid to. Bills are paid there, never from Energy.")
        }
    }

    private func accountLine(_ a: EnergyScreens.Account) -> String {
        let last = a.lastBill.map { "last bill ends \(EnergyScreens.shortDay($0))" } ?? "no bills yet"
        return "\(EnergyScreens.count(a.meters.count, "meter", "meters")) · \(last) · \(a.status)"
    }

    private func buildingLine(_ b: EnergyScreens.Building) -> String {
        var parts: [String] = []
        if let area = b.floorArea { parts.append("\(EnergyScreens.trim(area)) sq ft") }
        if let year = b.yearBuilt { parts.append("built \(year)") }
        if let students = b.students { parts.append("\(students) students") }
        return parts.isEmpty ? "No details yet" : parts.joined(separator: " · ")
    }

    private func providerLine(_ p: EnergyScreens.Provider) -> String {
        var parts = [p.suppliesWords]
        if let vendor = p.vendorKey { parts.append("paid as \(vendor)") }
        if let phone = p.phone { parts.append(phone) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func load() async {
        let (reply, failed) = await energyRead(.energy_accounts_overview)
        if let reply { home = EnergyScreens.AccountsHome(json: reply) }
        problem = failed
    }
}

private struct EnergyAccountDetail: View {
    let account: EnergyScreens.Account

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Provider", value: account.provider)
                    LabeledContent("Utility", value: EnergyScreens.commodityWords(account.commodity))
                    if let address = account.serviceAddress { LabeledContent("Service address", value: address) }
                    if let rate = account.rateName { LabeledContent("Rate", value: rate) }
                    LabeledContent("Billed rate", value: account.rateWords)
                    LabeledContent("Billed about every", value: "\(account.cycleDays) days")
                    LabeledContent("Account code", value: account.ledgerAccount ?? "Not set")
                    LabeledContent("Status", value: account.status)
                } footer: {
                    if account.ledgerAccount == nil {
                        Text("Without an account code its bills can't be sent for payment. Set it on the website or on Bulk import.")
                    }
                }
                Section {
                    if account.meters.isEmpty {
                        Text("No meters on this account yet.").foregroundStyle(.secondary)
                    }
                    ForEach(account.meters) { meter in
                        if meter.hasInterval {
                            NavigationLink {
                                EnergyHistoryView(source: .meter(meter.id), title: "Meter \(meter.number)")
                            } label: {
                                EnergyMeterRow(meter: meter)
                            }
                        } else {
                            EnergyMeterRow(meter: meter)
                        }
                    }
                    ShareListButton(stack: "energy", screen: "Accounts and meters", records: ListDownload.records(account.meters))
                } header: {
                    Text("Meters")
                } footer: {
                    Text("A meter with interval data opens to its last 14 days, hour by hour.")
                }
            }
        }
        .glassList()
        .navigationTitle(account.number)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct EnergyMeterRow: View {
    let meter: EnergyScreens.Meter

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(meter.number) · \(meter.unit)").fontWeight(.semibold)
            if let name = meter.name { Text(name).font(.footnote) }
            Text(meter.dataWords).font(.footnote).foregroundStyle(.secondary)
            if !meter.serves.isEmpty {
                Text("Serves \(meter.serves.joined(separator: ", "))").font(.footnote).foregroundStyle(.secondary)
            }
            if let under = meter.under {
                Text("Sits under meter \(under)").font(.footnote).foregroundStyle(.secondary)
            }
            if let last = meter.lastReading {
                Text("Last reading \(GameTickets.whenWords(last))").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EnergyProviderForm: View {
    let done: (String) -> Void
    @State private var draft = EnergyScreens.ProviderDraft()

    var body: some View {
        EnergyForm(title: "Add a provider", call: .save_utility_provider, args: draft.args, missing: draft.problem,
                   footer: "The vendor key links its bills to the vendor Business and Finance pays.", saved: "Provider saved.", done: done) {
            Section {
                TextField("Name", text: $draft.name)
                TextField("Vendor key in Business and Finance (optional)", text: $draft.vendorKey)
                    .textInputAutocapitalization(.characters)
                TextField("Phone (optional)", text: $draft.phone)
                    .keyboardType(.phonePad)
            }
        }
    }
}

private struct EnergyBuildingForm: View {
    let locations: [EnergyScreens.Pick]
    let done: (String) -> Void
    @State private var draft = EnergyScreens.BuildingDraft()

    var body: some View {
        EnergyForm(title: "Add a building", call: .save_energy_site, args: draft.args, missing: draft.problem,
                   footer: nil, saved: "Building saved.", done: done) {
            Section {
                EnergyPicker(title: "Campus or site", selection: $draft.location, picks: locations)
                TextField("Building name", text: $draft.name)
                LabeledContent("Floor area (sq ft)") {
                    TextField("Optional", text: $draft.floorArea).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
                LabeledContent("Year built") {
                    TextField("Optional", text: $draft.yearBuilt).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
                LabeledContent("Students") {
                    TextField("Optional", text: $draft.students).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
            }
        }
    }
}

private struct EnergyAccountForm: View {
    let providers: [EnergyScreens.Provider]
    let done: (String) -> Void
    @State private var draft = EnergyScreens.AccountDraft()

    var body: some View {
        EnergyForm(title: "Add a utility account", call: .save_utility_account, args: draft.args, missing: draft.problem,
                   footer: "The account code is the budget line its bills are paid from.", saved: "Account saved.", done: done) {
            Section {
                EnergyPicker(title: "Provider", selection: $draft.provider, picks: providers.map { EnergyScreens.Pick($0.name, $0.name) })
                TextField("Account number", text: $draft.number)
                EnergyPicker(title: "Utility", selection: $draft.commodity, picks: EnergyScreens.commodities)
                TextField("Service address (optional)", text: $draft.serviceAddress)
                TextField("Rate or tariff name, as printed (optional)", text: $draft.rateName)
                LabeledContent("Days between bills") {
                    TextField("30", text: $draft.cycleDays).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                }
                TextField("Account code (optional)", text: $draft.ledgerAccount)
            }
        }
    }
}

private struct EnergyMeterForm: View {
    let home: EnergyScreens.AccountsHome?
    let done: (String) -> Void
    @State private var draft = EnergyScreens.MeterDraft()

    var body: some View {
        EnergyForm(title: "Add a meter", call: .save_meter, args: draft.args, missing: draft.problem,
                   footer: "To split a meter between buildings, load it on Bulk import with each building and its share.",
                   saved: "Meter saved.", done: done) {
            Section {
                EnergyPicker(title: "Utility account", selection: $draft.account,
                             picks: (home?.accounts ?? []).map { EnergyScreens.Pick($0.number, "\($0.number) · \($0.provider)") })
                TextField("Meter number", text: $draft.number)
                TextField("What it measures (optional)", text: $draft.name)
                TextField("Unit, such as kWh, therm or gal", text: $draft.unit)
                LabeledContent("Multiplier") {
                    TextField("1", text: $draft.multiplier).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                Picker("Interval data", selection: $draft.interval) {
                    Text("None: bills only").tag(0)
                    Text("Every 15 minutes").tag(15)
                    Text("Every 30 minutes").tag(30)
                    Text("Hourly").tag(60)
                }
                EnergyPicker(title: "Building it serves", selection: $draft.place, picks: placePicks(home?.places ?? []), blank: "Set later")
                EnergyPicker(title: "Sits under meter", selection: $draft.parent,
                             picks: (home?.meters ?? []).map { EnergyScreens.Pick($0.number, $0.number) }, blank: "None: it is a main meter")
            }
        }
    }
}

// MARK: - Bills

struct EnergyBillsView: View {
    @State private var home: EnergyScreens.BillsHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var noteOK = true
    @State private var status: String?
    @State private var uploading = false
    @State private var rejecting: EnergyScreens.Intake?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    EnergyRefusal(reason: home.reason)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading utility bills") }
                }
            }
        }
        .glassList()
        .navigationTitle("Utility bills")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $uploading) {
            NavigationStack {
                EnergyBillUploadForm { words, ok in
                    note = words
                    noteOK = ok
                    uploading = false
                    Task { await load() }
                }
            }
        }
        .sheet(item: $rejecting) { intake in
            NavigationStack {
                EnergyRejectForm(intake: intake) { words in
                    note = words
                    noteOK = true
                    rejecting = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ home: EnergyScreens.BillsHome) -> some View {
        EnergyIntro(text: home.headline, sample: home.sample)
        if let note { EnergyNote(note: note, ok: noteOK) }
        Section {
            LabeledContent("Documents waiting to be keyed", value: "\(home.intake.count)")
            LabeledContent("Bills not yet received") {
                Text("\(home.late.count)").foregroundStyle(home.late.isEmpty ? Color.primary : Color.red)
            }
            LabeledContent("Flagged for review", value: "\(home.count("Flagged"))")
            LabeledContent("Sent for payment", value: "\(home.count("Payment requested"))")
            LabeledContent("Entered in 30 days", value: "\(EnergyScreens.money(home.monthAmount)), \(EnergyScreens.count(home.monthReceived, "bill", "bills"))")
        } header: {
            Text("At a glance")
        }
        if home.canEnter {
            Section {
                Button {
                    uploading = true
                } label: {
                    Label("Send a photo or PDF of a bill", systemImage: "doc.viewfinder")
                }
                NavigationLink {
                    EnergyNumbersView()
                } label: {
                    Label("Enter a bill or a reading", systemImage: "square.and.pencil")
                }
                EnergyOnWebsite(what: "Keying a received bill, its lines, its review and sending it for payment are done on the website.")
            } footer: {
                Text("A bill you send waits here to be keyed. Sending it does not enter, approve or pay it.")
            }
        }
        if !home.intake.isEmpty {
            Section {
                ForEach(home.intake) { intake in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(intake.name).fontWeight(.semibold)
                        Text(receivedLine(intake)).font(.footnote).foregroundStyle(.secondary)
                        Text(intake.fieldsWords).font(.footnote)
                        if home.canEnter {
                            Button("Not a bill") { rejecting = intake }
                                .buttonStyle(.borderless)
                        }
                    }
                }
            } header: {
                Text("Documents waiting to be keyed")
            } footer: {
                Text("A person checks each one against the document and enters it, on the website.")
            }
            let papers: [RecordFile] = home.intake.compactMap { $0.file }
            if !papers.isEmpty {
                RecordFilesSection(files: papers, header: "Open a document")
            }
        }
        Section {
            if home.expected.isEmpty {
                Text("Enter one bill for an account and its next one is watched for.").foregroundStyle(.secondary)
            }
            ForEach(home.expected) { e in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(e.accountNumber).fontWeight(.semibold)
                        Spacer()
                        Text(e.stateWords).font(.footnote.weight(.semibold))
                            .foregroundStyle(e.daysLate > 0 ? Color.red : Color.green)
                    }
                    Text("\(e.provider) · \(EnergyScreens.commodityWords(e.commodity))").font(.footnote).foregroundStyle(.secondary)
                    Text("Next expected by \(EnergyScreens.shortDay(e.expectedBy)), about every \(e.cycleDays) days")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("When each bill is expected")
        } footer: {
            if !home.late.isEmpty {
                Text("Call the provider about a late bill. A late bill can bring a late fee.")
            }
        }
        Section {
            Picker("Show", selection: $status) {
                Text("All bills").tag(String?.none)
                ForEach(EnergyScreens.BillsHome.statuses, id: \.self) { s in
                    Text(s).tag(Optional(s))
                }
            }
            let rows = home.bills(status: status)
            if rows.isEmpty {
                Text("No bills here yet.").foregroundStyle(.secondary)
            }
            ForEach(rows) { bill in
                NavigationLink {
                    EnergyBillDetail(bill: bill)
                } label: {
                    EnergyBillRow(bill: bill)
                }
            }
            ShareListButton(stack: "energy", screen: "Bills", records: ListDownload.records(rows))
        } header: {
            Text("Bills")
        } footer: {
            Text("Each bill is checked against the account's own earlier bills, its lines, and the district's meter data.")
        }
    }

    private func receivedLine(_ intake: EnergyScreens.Intake) -> String {
        var out = "Received"
        if let at = intake.receivedAt { out += " \(GameTickets.dayWords(at))" }
        if let by = intake.receivedBy { out += " by \(by)" }
        return out
    }

    private func load() async {
        let (reply, failed) = await energyRead(.energy_bills_overview)
        if let reply { home = EnergyScreens.BillsHome(json: reply) }
        problem = failed
    }
}

private struct EnergyBillRow: View {
    let bill: EnergyScreens.Bill

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(bill.accountNumber).fontWeight(.semibold)
                Spacer()
                Text(bill.amountWords).font(.subheadline.monospacedDigit())
            }
            Text(bill.periodWords).font(.footnote).foregroundStyle(.secondary)
            Text("\(bill.status) · \(bill.checksWords)").font(.footnote)
                .foregroundStyle(bill.openFindings > 0 ? Color.orange : Color.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct EnergyBillDetail: View {
    let bill: EnergyScreens.Bill

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Provider", value: bill.provider)
                    LabeledContent("Utility", value: EnergyScreens.commodityWords(bill.commodity))
                    if let invoice = bill.invoiceNumber { LabeledContent("Invoice", value: invoice) }
                    LabeledContent("Service period", value: bill.periodWords)
                    LabeledContent("Amount", value: bill.amountWords)
                    if let usage = bill.usage { LabeledContent("Use", value: EnergyScreens.trim(usage)) }
                    if let demand = bill.demand { LabeledContent("Billed demand", value: EnergyScreens.trim(demand)) }
                    if let due = bill.dueOn { LabeledContent("Due", value: EnergyScreens.shortDay(due)) }
                    LabeledContent("Reading", value: bill.estimatedRead ? "Estimated by the utility" : "Actual")
                    LabeledContent("Status", value: bill.status)
                    if let req = bill.requisition { LabeledContent("Requisition", value: req) }
                } header: {
                    Text(bill.accountNumber)
                } footer: {
                    if bill.sample { Text(EnergyScreens.sampleNote) }
                }
                Section {
                    Label(bill.nextWords, systemImage: "person.fill.questionmark")
                } header: {
                    Text("What happens next")
                }
                Section {
                    if bill.findings.isEmpty {
                        Text("Nothing found.").foregroundStyle(.secondary)
                    }
                    ForEach(Array(bill.findings.enumerated()), id: \.offset) { _, f in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.title).fontWeight(.semibold)
                            Text(f.detail).font(.footnote)
                            Text(findingLine(f)).font(.footnote)
                                .foregroundStyle(f.isOpen ? Color.orange : Color.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Checks")
                } footer: {
                    Text("A cost is an estimate unless it says it was billed.")
                }
                if !bill.lines.isEmpty {
                    Section("Lines") {
                        ForEach(Array(bill.lines.enumerated()), id: \.offset) { _, line in
                            LabeledContent(lineLabel(line), value: EnergyScreens.money(line.amount, cents: true))
                        }
                    }
                }
                if let review = bill.reviewNote {
                    Section("Review") { Text(review) }
                }
            }
        }
        .glassList()
        .navigationTitle(bill.periodWords)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func findingLine(_ f: EnergyScreens.Finding) -> String {
        guard let cost = f.cost else { return f.status }
        return "\(f.status) · \(EnergyScreens.money(cost))"
    }

    private func lineLabel(_ line: EnergyScreens.Line) -> String {
        let kind = line.kind.replacingOccurrences(of: "_", with: " ")
        guard let description = line.description else { return kind }
        return "\(description) (\(kind))"
    }
}

private struct EnergyBillUploadForm: View {
    let done: (String, Bool) -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var document: PickedDocument?
    @State private var problem: String?
    @State private var sending = false

    var body: some View {
        List {
            GlassRows {
                Section {
                    Text("Send a utility bill that came on paper or by mail. It is filed once and waits on Bills to be keyed. The same file a second time is refused, so a bill is not entered twice.")
                }
                DocumentPickerSection(title: "The bill", document: $document) { _ in }
                if let problem { EnergyProblem(problem: problem) }
            }
        }
        .glassList()
        .navigationTitle("Send a bill")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Send") { Task { await send() } }
                    .disabled(sending || document == nil)
            }
        }
    }

    private func send() async {
        guard let document else { return }
        sending = true
        defer { sending = false }
        do {
            let stored = try await model.storeDocument(document)
            let reply = try await Backend.shared.call(.energy_app_bill_upload, EnergyScreens.uploadArgs(stored, name: document.name))
            let words = EnergyScreens.uploadedWords(reply)
            if reply["allowed"]?.bool == true {
                done(words, true)
            } else {
                problem = words
            }
        } catch UploadProblem.said(let words) {
            problem = words
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct EnergyRejectForm: View {
    let intake: EnergyScreens.Intake
    let done: (String) -> Void
    @State private var why = ""

    var body: some View {
        EnergyForm(title: "Not a bill", call: .reject_bill_intake, args: EnergyScreens.rejectArgs(intake: intake.id, note: why),
                   missing: why.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 ? "Say why this document is not a bill to enter." : nil,
                   footer: "It is set aside with your reason. Nothing is entered.", saved: "Set aside. It is not a bill to enter.", done: done) {
            Section {
                LabeledContent("Document", value: intake.name)
                TextField("Why", text: $why, axis: .vertical)
                    .lineLimit(2...5)
            }
        }
    }
}

// MARK: - Budget and forecast

struct EnergyBudgetView: View {
    private enum Sheet: String, Identifiable {
        case budget, weather
        var id: String { rawValue }
    }

    @State private var home: EnergyScreens.BudgetHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var sheet: Sheet?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else if let home {
                    EnergyRefusal(reason: home.reason)
                } else if let problem {
                    EnergyProblem(problem: problem)
                } else {
                    Section { ProgressView("Loading the budget") }
                }
            }
        }
        .glassList()
        .navigationTitle("Budget and forecast")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let home, home.allowed, home.canSet {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button { sheet = .budget } label: { Label("Set a budget", systemImage: "dollarsign.circle") }
                        Button { sheet = .weather } label: { Label("Set a weather station", systemImage: "thermometer.sun") }
                    } label: {
                        Image(systemName: "plus.circle")
                    }
                    .accessibilityLabel("Set")
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $sheet) { which in
            NavigationStack {
                switch which {
                case .budget: EnergyBudgetForm(places: home?.sites.map(\.place) ?? [], done: finished)
                case .weather: EnergyWeatherForm(places: home?.sites.map(\.place) ?? [], done: finished)
                }
            }
        }
    }

    private func finished(_ words: String) {
        note = words
        sheet = nil
        Task { await load() }
    }

    @ViewBuilder private func content(_ home: EnergyScreens.BudgetHome) -> some View {
        EnergyIntro(text: home.headline, sample: home.sites.contains { $0.sample })
        if let note { EnergyNote(note: note, ok: true) }
        Section {
            LabeledContent("Spent against a budget", value: EnergyScreens.money(home.actual))
            if let toDate = home.budgetToDate {
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("Budget to date", value: EnergyScreens.money(toDate))
                    if let against = home.againstWords {
                        Text(against).font(.footnote)
                            .foregroundStyle(home.actual > toDate ? Color.red : Color.green)
                    }
                }
            } else {
                LabeledContent("Budget to date", value: "No budget set")
            }
            LabeledContent("Buildings over budget", value: "\(home.over.count)")
            if let expected = home.forecastExpected {
                VStack(alignment: .leading, spacing: 2) {
                    LabeledContent("Next month, forecast", value: EnergyScreens.money(expected))
                    Text(rangeWords(home)).font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                LabeledContent("Next month, forecast", value: "Not enough history")
            }
            LabeledContent("Daily temperatures loaded", value: "\(home.weatherDays)")
        } header: {
            Text("At a glance")
        } footer: {
            Text("Spent counts only months that are fully billed, on utilities with a budget for that month.")
        }
        Section {
            if home.sites.isEmpty {
                Text("No buildings yet.").foregroundStyle(.secondary)
            }
            ForEach(home.sites) { s in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(s.label).fontWeight(.semibold)
                        Spacer()
                        if let variance = s.varianceWords {
                            Text(variance).font(.footnote.weight(.semibold)).foregroundStyle(energyColor(s.tone))
                        }
                    }
                    Text(siteLine(s)).font(.footnote).foregroundStyle(.secondary)
                    Text("Weather station: \(s.weatherStation ?? "None")").font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "energy", screen: "Budget and forecast", records: ListDownload.records(home.sites))
        } header: {
            Text("Each building against its budget, year to date")
        } footer: {
            Text("Each bill is spread evenly over the days it covers. A month still waiting for its bill is left out, not counted as zero.")
        }
        Section {
            ForEach(home.forecast) { f in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(f.accountNumber).fontWeight(.semibold)
                        Spacer()
                        Text(f.expected.map { EnergyScreens.money($0) } ?? "No forecast").font(.subheadline.monospacedDigit())
                    }
                    Text("\(f.provider) · \(EnergyScreens.commodityWords(f.commodity))").font(.footnote).foregroundStyle(.secondary)
                    if f.expected != nil {
                        Text("Likely \(f.rangeWords)").font(.footnote)
                    }
                    Text(f.basisWords).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            ShareListButton(stack: "energy", screen: "Budget and forecast", records: ListDownload.records(home.forecast))
        } header: {
            Text("Next month's bills")
        } footer: {
            Text(forecastFooter(home))
        }
        if home.canSet {
            Section {
                Text("A building's budget is Energy Management's own planning number. Setting it moves no money.")
                    .font(.footnote)
            }
        }
    }

    private func rangeWords(_ home: EnergyScreens.BudgetHome) -> String {
        guard let low = home.forecastLow, let high = home.forecastHigh else { return "A forecast, not a bill." }
        return "Likely between \(EnergyScreens.money(low)) and \(EnergyScreens.money(high)). A forecast, not a bill."
    }

    private func siteLine(_ s: EnergyScreens.BudgetSite) -> String {
        let budget = s.budgetToDate.map { "budget to date \(EnergyScreens.money($0))" } ?? "no budget set"
        let spent = s.actual.map { "spent \(EnergyScreens.money($0))" } ?? "nothing spent against it yet"
        let year = s.budgetYear.map { " · full year \(EnergyScreens.money($0))" } ?? ""
        return "\(spent) · \(budget)\(year)"
    }

    private func forecastFooter(_ home: EnergyScreens.BudgetHome) -> String {
        var out = ""
        if home.forecastWithout > 0 {
            out += "\(EnergyScreens.count(home.forecastWithout, "account has", "accounts have")) too little history and are left out of the total. "
        }
        return out + "A forecast is arithmetic on past bills. It does not know about rate changes, new buildings or unusual weather ahead."
    }

    private func load() async {
        let (reply, failed) = await energyRead(.energy_budget_overview)
        if let reply { home = EnergyScreens.BudgetHome(json: reply) }
        problem = failed
    }
}

private struct EnergyBudgetForm: View {
    let places: [EnergyScreens.Place]
    let done: (String) -> Void
    @State private var draft = EnergyScreens.BudgetDraft(month: Date())

    var body: some View {
        EnergyForm(title: "Set a budget", call: .save_energy_budget, args: draft.args(), missing: draft.problem,
                   footer: "A whole year at once is quicker on Bulk import. Setting a budget moves no money.",
                   saved: "Budget saved.", done: done) {
            Section {
                EnergyPicker(title: "Building", selection: $draft.place, picks: placePicks(places))
                EnergyPicker(title: "Utility", selection: $draft.commodity, picks: EnergyScreens.commodities)
                DatePicker("Month", selection: $draft.month, displayedComponents: [.date])
                LabeledContent("Budget for that month ($)") {
                    TextField("0", text: $draft.amount).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
            } footer: {
                Text("Any day in the month sets that month.")
            }
        }
    }
}

private struct EnergyWeatherForm: View {
    let places: [EnergyScreens.Place]
    let done: (String) -> Void
    @State private var draft = EnergyScreens.WeatherDraft()

    var body: some View {
        EnergyForm(title: "Set a weather station", call: .set_site_weather_station, args: draft.args, missing: draft.problem,
                   footer: "Use the same name as when daily temperatures were loaded. Leave it blank to remove it.",
                   saved: "Saved.", done: done) {
            Section {
                EnergyPicker(title: "Building", selection: $draft.place, picks: placePicks(places))
                TextField("Station", text: $draft.station)
                    .textInputAutocapitalization(.characters)
            }
        }
    }
}

// MARK: - Where the numbers come from (0373)

/// The district's own meters, readings and bills, apart from a demo's simulated ones, with the forms that add to them.
struct EnergyNumbersView: View {
    var body: some View {
        SafetyPage("Where the numbers come from", closed: "Your role does not include Energy Management.", load: { () async throws -> EnergyScreens.Sources? in
            EnergyScreens.Sources(json: try await Backend.shared.call(.energy_data_sources, .object([:])))
        }) { s, ask in
            Section { Text(s.headline) }
            Section {
                LabeledContent("Real meters", value: "\(s.meters)")
                LabeledContent("With readings", value: "\(s.metersRead)")
                LabeledContent("Last reading", value: s.lastReading == nil ? "None yet" : HRScreens.moment(s.lastReading))
                LabeledContent("Real bills", value: "\(s.bills)")
                LabeledContent("Bills through", value: s.lastBill == nil ? "None yet" : HRScreens.day(s.lastBill))
            } header: {
                Text("The district's own")
            }
            if s.demo {
                Section {
                    LabeledContent("Simulated meters", value: "\(s.sampleMeters)")
                    LabeledContent("Simulated bills", value: "\(s.sampleBills)")
                } header: {
                    Text("Demo only")
                }
            }
            if s.canEnter {
                Section {
                    Button("Enter a bill") { ask(SafetyAction(EnergyScreens.billForm(s, today: SafetyScreens.day(Date())))) }
                    Button("Enter a meter reading") { ask(SafetyAction(EnergyScreens.readingForm(s))) }
                } footer: {
                    Text("For many at once, use Bulk import: the Utility bill history and Meter readings sheets.")
                }
            }
        }
    }
}
