import K12StackCore
import MapKit
import SwiftUI

// Transportation's website screens on the phone (0286): Overview, Riders, Stops and routes, Map, Drivers, Fleet, Trips,
// Special transportation, Incidents and What the rules ask, each rebuilt for the phone. Every screen reads the same
// server function the website reads, and every action is the stack's own function, which checks the person again.
// Riders and Special transportation open student records, so the district's record notice comes first. A rider's
// home, stop and plan needs open one rider at a time, with a reason the server keeps. Seating a trip and a bus
// incident open the screens the phone already has; a trip's approval opens the decision card, with Face ID.
// State reports stay on the website. Nothing here sends money out.

// MARK: - Shared pieces

func trTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

/// One of two phrasings, as plain text (no localized-key lookup).
func trPick(_ yes: Bool, _ a: String, _ b: String) -> String { yes ? a : b }

private let trSampleNote = "These buses, stops, runs and riders are made up for the demo. They are sample data."
private let trReading = "This is what was read at the source, shown beside the record. It is a reading aid, not a finding, and no attorney has reviewed it."

/// Runs one of the stack's own functions. Nil when it went through; otherwise what to tell the person.
func trSend(_ call: ServerCall, _ args: JSONValue) async -> String? {
    do {
        return TRForm.refusal(try await Backend.shared.call(call, args))
    } catch {
        return Assistant.message(error)
    }
}

private func trDayString(_ date: Date) -> String {
    let writer = DateFormatter()
    writer.calendar = Calendar(identifier: .gregorian)
    writer.locale = Locale(identifier: "en_US_POSIX")
    writer.dateFormat = "yyyy-MM-dd"
    return writer.string(from: date)
}

private func trDate(_ text: String, format: String) -> Date? {
    let reader = DateFormatter()
    reader.calendar = Calendar(identifier: .gregorian)
    reader.locale = Locale(identifier: "en_US_POSIX")
    reader.dateFormat = format
    return reader.date(from: text)
}

private func trClockString(_ date: Date) -> String {
    let writer = DateFormatter()
    writer.calendar = Calendar(identifier: .gregorian)
    writer.locale = Locale(identifier: "en_US_POSIX")
    writer.dateFormat = "HH:mm"
    return writer.string(from: date)
}

extension TRPoint {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
}

/// A line that says what went wrong, or that something went through.
struct TRMessages: View {
    let problem: String?
    let note: String?

    var body: some View {
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        }
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
    }
}

/// What a screen shows before its answer comes, or when the server says it isn't this person's.
struct TRWaiting: View {
    let loading: String
    let refused: String?
    let problem: String?

    var body: some View {
        if let refused {
            Section {
                Label(refused, systemImage: "lock").foregroundStyle(.secondary)
            } footer: {
                Text("The Transportation office sees this screen. Ask your supervisor if your work needs it.")
            }
        } else if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        } else {
            Section { ProgressView(loading) }
        }
    }
}

struct TRSampleSection: View {
    let sample: Bool

    var body: some View {
        if sample {
            Section { Label(trSampleNote, systemImage: "theatermasks").font(.footnote).foregroundStyle(.secondary) }
        }
    }
}

/// The screen a dashboard number opens.
@MainActor @ViewBuilder
private func trScreen(_ name: String) -> some View {
    switch name {
    case "Riders": TransportationRidersView()
    case "Stops and routes": TransportationStopsRoutesView()
    case "Drivers": TransportationDriversView()
    case "Fleet": TransportationFleetView()
    case "Trips": TransportationTripsView()
    case "Incidents": TransportationIncidentsView()
    default: TransportationMapView()
    }
}

// MARK: - One form for every action

struct TRFormSheet: View {
    let form: TRForm
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String]
    @State private var problem: String?
    @State private var working = false

    init(form: TRForm, done: @escaping (String) -> Void) {
        self.form = form
        self.done = done
        _values = State(initialValue: form.start)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let intro = form.intro {
                    Section { Text(intro).font(.footnote).foregroundStyle(.secondary) }
                }
                if form.findsPlace {
                    TRFindPlaceSection { place in
                        values["lat"] = String(place.lat)
                        values["lng"] = String(place.lng)
                    }
                }
                ForEach(form.fields) { field in
                    Section {
                        TRFieldRow(field: field, value: binding(field.id))
                    } header: {
                        Text(field.label)
                    } footer: {
                        if let help = field.help { Text(help) }
                    }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                Section {
                    Button {
                        Task { await send() }
                    } label: {
                        if working { ProgressView() } else { Text(form.submit).fontWeight(.semibold) }
                    }
                    .disabled(working)
                } footer: {
                    Text("K12 Stack checks it again before anything changes.")
                }
            }
            .navigationTitle(form.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func binding(_ key: String) -> Binding<String> {
        Binding(get: { values[key] ?? "" }, set: { values[key] = $0 })
    }

    private func send() async {
        if let missing = form.problem(values) {
            problem = missing
            return
        }
        guard let args = form.args(values) else { return }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(form.call, args)
            if let refused = TRForm.refusal(reply) {
                problem = refused
                return
            }
            done(form.said(reply))
            dismiss()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRFieldRow: View {
    let field: TRField
    @Binding var value: String

    private var hint: String { field.required ? field.label : "\(field.label) (optional)" }

    var body: some View {
        switch field.kind {
        case .text:
            TextField(hint, text: $value)
        case .long:
            TextField(hint, text: $value, axis: .vertical).lineLimit(3...8)
        case .whole:
            TextField(hint, text: $value).keyboardType(.numberPad)
        case .decimal:
            TextField(hint, text: $value).keyboardType(.numbersAndPunctuation)
        case .day:
            TRWhenRow(label: field.label, required: field.required, components: [.date], format: "yyyy-MM-dd", value: $value)
        case .clock:
            TRWhenRow(label: field.label, required: field.required, components: [.hourAndMinute], format: "HH:mm", value: $value)
        case .moment:
            TRMomentRow(label: field.label, value: $value)
        case let .pick(choices):
            Picker(field.label, selection: $value) {
                if !choices.contains(where: { $0.id.isEmpty }) {
                    Text("Choose one").tag("")
                }
                ForEach(choices) { choice in
                    Text(choice.label).tag(choice.id)
                }
            }
        case let .many(choices):
            ForEach(choices) { choice in
                Toggle(choice.label, isOn: picked(choice.id))
            }
        case .yesNo:
            Toggle(field.label, isOn: Binding(get: { value == "Yes" }, set: { value = $0 ? "Yes" : "No" }))
        }
    }

    private func picked(_ id: String) -> Binding<Bool> {
        Binding(get: {
            value.split(separator: ",").map(String.init).contains(id)
        }, set: { on in
            var ids = value.split(separator: ",").map(String.init).filter { $0 != id }
            if on { ids.append(id) }
            value = ids.joined(separator: ",")
        })
    }
}

/// A day or a clock time kept as text. One that may be left empty has a switch to set it.
private struct TRWhenRow: View {
    let label: String
    let required: Bool
    let components: DatePickerComponents
    let format: String
    @Binding var value: String

    var body: some View {
        if !required {
            Toggle("Set \(label.lowercased())", isOn: Binding(get: { !value.isEmpty }, set: { value = $0 ? write(Date()) : "" }))
        }
        if required || !value.isEmpty {
            DatePicker(label, selection: Binding(get: { trDate(value, format: format) ?? Date() }, set: { value = write($0) }),
                       displayedComponents: components)
                .onAppear { if required && value.isEmpty { value = write(Date()) } }
        }
    }

    private func write(_ date: Date) -> String {
        format == "HH:mm" ? trClockString(date) : trDayString(date)
    }
}

private struct TRMomentRow: View {
    let label: String
    @Binding var value: String

    var body: some View {
        DatePicker(label, selection: Binding(get: { ISO8601DateFormatter().date(from: value) ?? Date() },
                                             set: { value = ISO8601DateFormatter().string(from: $0) }),
                   displayedComponents: [.date, .hourAndMinute])
    }
}

// MARK: - The record notice before a student record

/// The district's notice, before a screen that opens student records. The yes is logged; the screen then opens.
private struct TRNoticeGate<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content
    @State private var notice: TRRecordNotice?
    @State private var checked = false
    @State private var open = false
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        if open || (checked && notice?.needsAck != true) {
            content()
        } else {
            List {
                GlassRows {
                    if let notice, checked {
                        Section {
                            Text(notice.text)
                            Button {
                                Task { await acknowledge() }
                            } label: {
                                if working { ProgressView() } else { Text("I understand. Open the screen").fontWeight(.semibold) }
                            }
                            .disabled(working)
                        } header: {
                            Text(notice.title)
                        } footer: {
                            Text(notice.footer)
                        }
                        TRMessages(problem: problem, note: nil)
                    } else {
                        Section { ProgressView("Reading the district's notice") }
                    }
                }
            }
            .glassList()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .task { await load() }
        }
    }

    private func load() async {
        guard !checked else { return }
        // As on the website: when the notice can't be read, the screen opens, and the server still holds each read.
        if let reply = try? await Backend.shared.call(.record_notice, TRRecordNotice.args) {
            notice = TRRecordNotice(json: reply)
        }
        checked = true
    }

    private func acknowledge() async {
        working = true
        defer { working = false }
        if let refused = await trSend(.acknowledge_record_notice, TRRecordNotice.args) {
            problem = refused
        } else {
            open = true
        }
    }
}

// MARK: - Overview

struct TransportationOverviewView: View {
    @State private var home: TROverview?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading transportation", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Transportation")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ home: TROverview) -> some View {
        Section {
            ForEach(home.firstThings, id: \.self) { line in
                Label(line, systemImage: "arrow.right.circle")
            }
        } header: {
            Text("Who's on first")
        } footer: {
            Text("Who rides, from which stop, on which run, on which bus, with which driver.")
        }
        Section {
            ForEach(home.tiles) { tile in
                NavigationLink {
                    trScreen(tile.screen)
                } label: {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tile.title)
                            Text(tile.sub).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(tile.value)").font(.title3.weight(.semibold)).foregroundStyle(trTone(tile.tone))
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("The numbers")
        } footer: {
            Text("Each number opens the screen behind it.")
        }
        if home.runsOver > 0, let rule = home.capacityRule {
            Section {
                Text(rule).font(.footnote)
            } header: {
                Text("More riders than seats")
            }
        }
        Section {
            Text("Routes are built by hand or proposed as a scenario. The map draws straight lines between stops; the road a bus takes is under Turn by turn. A road map can be wrong, so a person records a distance and a second person confirms it. Categories say Pause and confirm until a Manager or above confirms them, and nothing here decides state funding. State reports are kept on the website.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("What this does not do yet")
        }
        TRSampleSection(sample: home.sample)
    }

    private func load() async {
        do {
            home = TROverview(json: try await Backend.shared.call(.tr_overview, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Riders

struct TransportationRidersView: View {
    var body: some View {
        TRNoticeGate(title: "Riders") { TRRidersList() }
    }
}

private struct TRRidersList: View {
    @State private var home: TRRidersHome?
    @State private var homes: TRHomes?
    @State private var campus: String?
    @State private var problem: String?
    @State private var note: String?
    @State private var search = ""
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading riders", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .searchable(text: $search, prompt: "Name, campus or grade")
        .navigationTitle("Riders")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ home: TRRidersHome) -> some View {
        Section {
            Text("Each rider is a student in Student Records. Names are read from there when this screen opens; nothing is copied. A rider's home and stop open one rider at a time, with a reason.")
                .font(.footnote)
            if home.canRoute {
                Button {
                    Task { await sync() }
                } label: {
                    if working { ProgressView() } else { Label("Bring in enrolled students", systemImage: "arrow.down.circle") }
                }
                .disabled(working)
            }
            if homes?.allowed == true {
                NavigationLink {
                    TRHomesView()
                } label: {
                    Label("Homes and distance", systemImage: "house.and.flag")
                }
            }
            if let homes, homes.campuses.count > 1 {
                Picker("Campus", selection: Binding(get: { homes.campus(picked: campus) ?? "" }, set: { picked in
                    campus = picked.isEmpty ? nil : picked
                    Task { await load() }
                })) {
                    if !homes.isLarge { Text("All campuses").tag("") }
                    ForEach(homes.campusChoices) { choice in Text(choice.label).tag(choice.id) }
                }
            }
        } footer: {
            if homes?.isLarge == true { Text("A district this size opens one campus at a time.") }
        }
        if !home.shareOn {
            Section {
                Text("\(home.shareNote ?? "Student Records has not turned the share on.") Until then this list shows riders without names.")
            } header: {
                Text("Names are not shared")
            }
        }
        TRMessages(problem: nil, note: note)
        let groups = home.groups(matching: search)
        if groups.isEmpty {
            Section {
                Text(trPick(search.isEmpty, "No riders yet. A student becomes a rider when Student Records enrolls them.", "No rider matches."))
                    .foregroundStyle(.secondary)
            }
        }
        ForEach(groups) { group in
            Section {
                ForEach(group.riders) { rider in
                    NavigationLink {
                        TRRiderView(id: rider.id, campus: rider.campus)
                    } label: {
                        TRRiderRow(rider: rider)
                    }
                }
            } header: {
                Text("\(group.title) (\(group.riders.count))")
            }
        }
        Section {
            Text("The category is a person's answer: what it rests on, the measurement and how it was made. It says Pause and confirm until a Manager or above confirms it. A built-in estimate is never enough to confirm. \(trReading)")
                .font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("About the category")
        }
        TRSampleSection(sample: home.sample)
    }

    private func load() async {
        do {
            // Where homes stand comes first: it says how large the district is, and which campus a large one opens on.
            if let reply = try? await Backend.shared.call(.tr_homes, .object([:])) { homes = TRHomes(json: reply) }
            home = TRRidersHome(json: try await Backend.shared.call(.tr_riders, TRRidersHome.args(campus: homes?.campus(picked: campus))))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func sync() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.tr_sync_riders, .object([:]))
            if let refused = TRForm.refusal(reply) {
                problem = refused
            } else {
                note = TRRidersHome.synced(reply)
                await load()
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRRiderRow: View {
    let rider: TRRider

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rider.shownName).fontWeight(.semibold)
            Text(rider.placeWords).font(.footnote).foregroundStyle(.secondary)
            if let review = rider.review {
                Text(review).font(.footnote).foregroundStyle(Color.red)
            } else {
                Text(rider.hasRun ? rider.rideWords : "No run yet.").font(.footnote)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TRRiderView: View {
    let id: String
    let campus: String
    @State private var home: TRRidersHome?
    @State private var routes: TRRoutesHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, let rider = home.rider(id) {
                    content(rider, home)
                } else if home != nil {
                    Section { Text("This rider is no longer on the list.").foregroundStyle(.secondary) }
                } else {
                    TRWaiting(loading: "Loading the rider", refused: nil, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(home?.rider(id)?.shownName ?? "Rider")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ rider: TRRider, _ home: TRRidersHome) -> some View {
        Section {
            LabeledContent("Campus", value: rider.placeWords)
            Text(rider.rideWords)
            Text(rider.categoryWords).font(.footnote)
            LabeledContent("Home point", value: trPick(rider.hasHome, "On file", "None"))
            if !rider.enrolled {
                Text("Student Records no longer lists this rider as enrolled.").foregroundStyle(Color.orange)
            }
        } header: {
            Text(rider.shownName)
        }
        WhoIsNextSection(next: rider.next(canRoute: home.canRoute, canConfirm: home.canConfirm))
        TRMessages(problem: problem, note: note)
        Section {
            if home.canRecord {
                NavigationLink {
                    TREligibilityView(rider: rider.id, name: rider.shownName)
                } label: {
                    Label(trPick(home.canConfirm && rider.category?.state == "Pause and confirm", "Check and confirm", "Check why this rider rides"),
                          systemImage: "checklist")
                }
            }
            if home.canRoute && rider.enrolled {
                Button {
                    assign(rider)
                } label: {
                    Label("Assign a run and a stop", systemImage: "bus")
                }
            }
            if home.canRoute {
                ForEach([rider.toSchool, rider.fromSchool].compactMap { $0 }, id: \.assignment) { ride in
                    Button {
                        form = TRRidersHome.endForm(ride)
                    } label: {
                        Label("End \(ride.run)", systemImage: "xmark.circle")
                    }
                }
            }
            if home.canReveal {
                NavigationLink {
                    TRRevealView(rider: rider.id, name: rider.shownName, canRoute: home.canRoute)
                } label: {
                    Label("Open home and stop, with a reason", systemImage: "house")
                }
            }
            if home.canRoute && rider.review != nil {
                Button {
                    form = TRRidersHome.clearForm(rider)
                } label: {
                    Label("Say what you checked", systemImage: "checkmark.seal")
                }
            }
        } header: {
            Text("What you can do")
        } footer: {
            Text("Each step runs Transportation's own check again. Assigning again in the same direction moves the rider and keeps the earlier assignment.")
        }
    }

    private func assign(_ rider: TRRider) {
        guard let routes else { return }
        if routes.stopChoices(campus: rider.campus).isEmpty {
            problem = "No run with stops serves \(rider.campusName) yet. Add one on Stops and routes."
            return
        }
        form = TRRidersHome.assignForm(rider, routes: routes)
    }

    private func load() async {
        do {
            async let riders = Backend.shared.call(.tr_riders, TRRidersHome.args(campus: campus.isEmpty ? nil : campus))
            async let runs = Backend.shared.call(.tr_routes, .object([:]))
            home = TRRidersHome(json: try await riders)
            routes = TRRoutesHome(json: (try? await runs) ?? .null)
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// What the record shows for one rider, beside what was read. A person records and a Manager or above confirms.
struct TREligibilityView: View {
    let rider: String
    let name: String
    @State private var check: TREligibility?
    @State private var measuring = false
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let check, check.allowed {
                    content(check)
                } else {
                    TRWaiting(loading: "Reading the record", refused: check == nil ? nil : "Your role does not include recording why a rider rides.",
                              problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ check: TREligibility) -> some View {
        Section {
            if let category = check.category {
                LabeledContent("Category", value: category)
                LabeledContent("State", value: check.state ?? "")
            } else {
                Text("No category is recorded yet.").foregroundStyle(.secondary)
            }
        } footer: {
            Text("This card is a reading aid: it does not decide anything, and a person confirms.")
        }
        TRMessages(problem: problem, note: note)
        if !check.checks.isEmpty {
            Section {
                ForEach(check.checks) { reason in CheckRow(reason: reason, settled: true) }
            } header: {
                Text("What the record shows")
            }
        }
        if let estimate = check.estimate {
            Section { Text(estimate).font(.footnote) }
        }
        if check.canRecord, let campus = check.measureCampus {
            Section {
                Button {
                    Task { await measure(campus) }
                } label: {
                    if measuring { ProgressView() } else { Label("Measure this home on the road map", systemImage: "road.lanes") }
                }
                .disabled(measuring)
            }
        }
        Section {
            if check.canRecord {
                Button {
                    form = check.recordForm(rider: rider)
                } label: {
                    Label("Record the category", systemImage: "square.and.pencil")
                }
            }
            if check.mayConfirmNow {
                Button {
                    form = check.confirmForm(rider: rider)
                } label: {
                    Label("Confirm the category", systemImage: "checkmark.seal")
                }
            }
        } footer: {
            Text(trPick(check.mayConfirmNow, "The confirmation is yours. Your name goes on it.", "A Manager or above who did not record it confirms it."))
        }
        if !check.rules.isEmpty {
            Section {
                ForEach(check.rules, id: \.self) { rule in Text(rule).font(.footnote) }
            } header: {
                Text("What was read")
            } footer: {
                Text(trReading)
            }
        }
    }

    private func measure(_ campus: String) async {
        measuring = true
        defer { measuring = false }
        if let refused = await trSend(.tr_measure_homes, TRHomes.measureArgs(campus: campus, rider: rider)) {
            note = nil
            problem = refused
        } else {
            note = "Measured by road."
            await load()
        }
    }

    private func load() async {
        do {
            check = TREligibility(json: try await Backend.shared.call(.tr_eligibility_check, TREligibility.args(rider: rider)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One rider's home and stop: restricted, so it opens with a reason, and the opening is kept.
private struct TRRevealView: View {
    let rider: String
    let name: String
    let canRoute: Bool
    @State private var reason = ""
    @State private var opened: TRRiderReveal?
    @State private var problem: String?
    @State private var note: String?
    @State private var working = false
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let opened {
                    shown(opened)
                } else {
                    ask
                }
            }
        }
        .glassList()
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                opened = nil
            }
        }
    }

    @ViewBuilder private var ask: some View {
        Section {
            TextField("Why are you opening it?", text: $reason, axis: .vertical).lineLimit(2...5)
            Button {
                Task { await open() }
            } label: {
                if working { ProgressView() } else { Text("Open").fontWeight(.semibold) }
            }
            .disabled(working)
        } header: {
            Text("Open this rider's home and stop")
        } footer: {
            Text("A rider's home, stop and pickup adults are restricted. They are not shown in any list. Your name, the time and this reason are kept.")
        }
        TRMessages(problem: problem, note: note)
    }

    @ViewBuilder private func shown(_ opened: TRRiderReveal) -> some View {
        Section {
            ForEach(opened.facts) { fact in
                VStack(alignment: .leading, spacing: 2) {
                    Text(fact.label).font(.footnote).foregroundStyle(.secondary)
                    Text(fact.value)
                }
                .accessibilityElement(children: .combine)
            }
        } footer: {
            Text("Opened for: \(reason). This opening is on record.")
        }
        if let lat = opened.homeLat, let lng = opened.homeLng {
            Section {
                Map(initialPosition: .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: lat, longitude: lng),
                                                                latitudinalMeters: 1200, longitudinalMeters: 1200))) {
                    Marker("Home point", systemImage: "house.fill", coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng))
                }
                .frame(height: 220)
                .accessibilityLabel("Map of this rider's home point")
            } footer: {
                Text("The point goes on a map only here, after the opening is on record, and the view is not remembered.")
            }
        }
        if canRoute {
            Section {
                Button {
                    form = TRRidersHome.homePointForm(rider, lat: opened.homeLat, lng: opened.homeLng)
                } label: {
                    Label("Set the home point", systemImage: "mappin.and.ellipse")
                }
            }
        }
        TRMessages(problem: nil, note: note)
    }

    private func open() async {
        if let missing = TRRidersHome.reasonProblem(reason) {
            problem = missing
            return
        }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.tr_rider_reveal, TRRidersHome.revealArgs(rider: rider, reason: reason))
            let shown = TRRiderReveal(json: reply)
            if shown.allowed {
                opened = shown
                problem = nil
            } else {
                problem = shown.reason ?? "K12 Stack did not open it."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Stops and routes

struct TransportationStopsRoutesView: View {
    @State private var home: TRRoutesHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading stops and routes", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Stops and routes")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRRoutesHome) -> some View {
        let pins = home.stops.filter { $0.active && $0.lat != nil && $0.lng != nil }
        if !pins.isEmpty {
            Section {
                Map {
                    ForEach(pins) { stop in
                        Marker(stop.name, systemImage: "mappin", coordinate: CLLocationCoordinate2D(latitude: stop.lat ?? 0, longitude: stop.lng ?? 0))
                            .tint(Color.blue)
                    }
                }
                .frame(height: 220)
                .accessibilityLabel("Map of the stops in use")
            } footer: {
                Text("A route is one vehicle's day. A run is one bus, one direction, one bell. Everything on the map is also in the lists below.")
            }
        }
        if home.canRoute {
            Section {
                Button { form = home.routeForm(nil) } label: { Label("Add a route", systemImage: "plus.circle") }
                Button { form = TRRoutesHome.stopForm(nil) } label: { Label("Add a stop", systemImage: "mappin.and.ellipse") }
                Button { form = home.tierForm(nil) } label: { Label("Add a tier", systemImage: "bell") }
            }
        }
        Section {
            NavigationLink {
                TRTurnsListView()
            } label: {
                Label("Turn by turn", systemImage: "arrow.triangle.turn.up.right.diamond")
            }
        } footer: {
            Text("The way each bus drives its day on the district's road map, with the miles.")
        }
        TRMessages(problem: problem, note: note)
        if home.routes.isEmpty {
            Section { Text("No routes yet.").foregroundStyle(.secondary) }
        }
        ForEach(home.routes) { route in
            Section {
                Text(route.line).font(.footnote)
                if let who = route.who {
                    Label(who.text, systemImage: "exclamationmark.circle").foregroundStyle(Color.orange)
                }
                ForEach(route.runs) { run in
                    NavigationLink {
                        TRRunView(id: run.id, home: home)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(run.active ? run.name : "\(run.name) (not in use)").fontWeight(.semibold)
                            Text("\(run.direction), \(run.campusName)\(run.tierName.map { ", " + $0 } ?? "")")
                                .font(.footnote).foregroundStyle(.secondary)
                            Text(run.seatWords).font(.footnote).foregroundStyle(run.over ? Color.red : Color.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                if route.runs.isEmpty {
                    Text("No runs yet.").foregroundStyle(.secondary)
                }
                if home.canRoute {
                    Button { form = home.routeForm(route) } label: { Label("Edit route", systemImage: "pencil") }
                    Button { form = home.runForm(route: route.id, run: nil) } label: { Label("Add a run", systemImage: "plus") }
                }
            } header: {
                Text(route.active ? route.name : "\(route.name) (not in use)")
            }
        }
        Section {
            ForEach(home.stops) { stop in
                Button {
                    if home.canRoute { form = TRRoutesHome.stopForm(stop) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.active ? stop.name : "\(stop.name) (not in use)").foregroundStyle(Color.primary)
                        if let description = stop.description {
                            Text(description).font(.footnote).foregroundStyle(.secondary)
                        }
                        Text("\(stop.runs) runs. " + trPick(stop.lat == nil, "No point yet.", "On the map.")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .disabled(!home.canRoute)
            }
        } header: {
            Text("Stops")
        } footer: {
            Text(trPick(home.canRoute, "Tap a stop to change it. A stop's name never carries a student's name or a home address.", "A stop's name never carries a student's name or a home address."))
        }
        Section {
            ForEach(home.tiers) { tier in
                Button {
                    if home.canRoute { form = home.tierForm(tier) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tier.name).foregroundStyle(Color.primary)
                        Text("Bells \(tier.morning ?? "not set") and \(tier.afternoon ?? "not set"). \(tier.campusNames.joined(separator: ", "))")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .disabled(!home.canRoute)
            }
        } header: {
            Text("Tiers")
        } footer: {
            Text("Bell times here are entered by Transportation. Check them with each campus.")
        }
        Section {
            Text("A scenario is a proposed set of runs. It is compared, driven as a dry run, and published a campus or a tier at a time, on the website's Stops and routes. Until it is published nothing reaches a bus or a rider.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("Scenarios")
        }
        TRSampleSection(sample: home.sample)
    }

    private func load() async {
        do {
            home = TRRoutesHome(json: try await Backend.shared.call(.tr_routes, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// One run: how many board at each stop, drawn on a map, with its stops to change.
private struct TRRunView: View {
    let id: String
    let home: TRRoutesHome
    @State private var run: TRRunDetail?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let run, run.allowed {
                    content(run)
                } else {
                    TRWaiting(loading: "Loading the run", refused: run == nil ? nil : "That run could not be opened.", problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(run?.name ?? "Run")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ run: TRRunDetail) -> some View {
        Section {
            Text(run.line)
            if run.over {
                Label("More riders than seats", systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.red)
                if let rule = run.capacityRule { Text(rule).font(.footnote) }
            }
        }
        let points = run.stops.compactMap { stop -> TRPoint? in
            guard let s = home.stops.first(where: { $0.id == stop.stop }), let lat = s.lat, let lng = s.lng else { return nil }
            return TRPoint(lat: lat, lng: lng)
        }
        if points.count > 1 {
            Section {
                Map {
                    MapPolyline(coordinates: points.map(\.coordinate)).stroke(Color.blue, lineWidth: 3)
                    ForEach(Array(points.enumerated()), id: \.offset) { item in
                        Marker("\(item.offset + 1)", coordinate: item.element.coordinate).tint(Color.blue)
                    }
                }
                .frame(height: 220)
                .accessibilityLabel("Map of this run's stops in order")
            } footer: {
                Text("The line runs straight from stop to stop. The road the bus takes is under Turn by turn.")
            }
        }
        TRMessages(problem: problem, note: note)
        Section {
            ForEach(run.stops) { stop in
                HStack(alignment: .firstTextBaseline) {
                    Text("\(stop.seq).").foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.name)
                        Text("\(stop.at ?? "No time")\(stop.description.map { ". " + $0 } ?? "")").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(stop.riders) board").font(.footnote)
                }
                .accessibilityElement(children: .combine)
            }
            if run.stops.isEmpty { Text("No stops yet.").foregroundStyle(.secondary) }
        } header: {
            Text("Stops, in order")
        } footer: {
            Text("This shows how many board at each stop. Which rider boards where opens on Riders, one rider at a time, with a reason.")
        }
        if home.canRoute, let current = home.run(id), let route = home.route(ofRun: id) {
            Section {
                Button { form = home.runForm(route: route.id, run: current) } label: { Label("Edit the run", systemImage: "pencil") }
                NavigationLink {
                    TRRunStopsEditor(run: current, home: home)
                } label: {
                    Label("Change its stops", systemImage: "list.number")
                }
            }
        }
    }

    private func load() async {
        do {
            run = TRRunDetail(json: try await Backend.shared.call(.tr_run, TRRunDetail.args(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The stops a run makes, in the order the bus makes them, each with a time.
private struct TRRunStopsEditor: View {
    let run: TRRoutesHome.Run
    let home: TRRoutesHome
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: [TRRoutesHome.RunStop] = []
    @State private var started = false
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        List {
            Section {
                ForEach($chosen) { $stop in
                    HStack {
                        Text(stop.name)
                        Spacer()
                        TextField("07:20", text: Binding(get: { $stop.wrappedValue.at ?? "" }, set: { $stop.wrappedValue.at = $0.isEmpty ? nil : $0 }))
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 80)
                    }
                }
                .onMove { chosen.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { chosen.remove(atOffsets: $0) }
                if chosen.isEmpty { Text("No stops yet. Add them below.").foregroundStyle(.secondary) }
            } header: {
                Text("Stops, in order")
            } footer: {
                Text("Drag to put them in the order the bus makes them. Swipe to take one off. Times read like 07:20.")
            }
            Section {
                ForEach(home.stops.filter { s in s.active && !chosen.contains { $0.stop == s.id } }) { stop in
                    Button {
                        chosen.append(TRRoutesHome.RunStop(stop: stop.id, name: stop.name, at: nil))
                    } label: {
                        Label(stop.name, systemImage: "plus.circle")
                    }
                }
            } header: {
                Text("Add a stop")
            }
            if let problem {
                Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
            }
            Section {
                Button {
                    Task { await save() }
                } label: {
                    if working { ProgressView() } else { Text("Save the stops").fontWeight(.semibold) }
                }
                .disabled(working)
            } footer: {
                Text("The change is kept in the Map's recent changes and can be undone.")
            }
        }
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Stops of \(run.name)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !started {
                chosen = run.stops
                started = true
            }
        }
    }

    private func save() async {
        working = true
        defer { working = false }
        if let refused = await trSend(.tr_set_run_stops, TRRoutesHome.runStopsArgs(run: run.id, stops: chosen)) {
            problem = refused
        } else {
            dismiss()
        }
    }
}

// MARK: - Map

private struct TRPin: Identifiable {
    var id: String
    var name: String
    var symbol: String
    var point: TRPoint
    var tint: Color
}

struct TransportationMapView: View {
    @State private var map: TRMapHome?
    @State private var hazards: TRHazards?
    @State private var live: TRLive?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        List {
            GlassRows {
                if let map, map.allowed {
                    content(map)
                } else {
                    TRWaiting(loading: "Loading the map", refused: map == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Map")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    private func pins(_ map: TRMapHome) -> [TRPin] {
        var out: [TRPin] = map.stops.compactMap { stop in
            stop.point.map { TRPin(id: "stop-\(stop.id)", name: stop.name, symbol: "mappin", point: $0, tint: Color.blue) }
        }
        out += map.depots.map { TRPin(id: "depot-\($0.id)", name: $0.name, symbol: "building.2", point: $0.point, tint: Color.gray) }
        out += (hazards?.campuses ?? []).compactMap { campus in
            campus.point.map { TRPin(id: "campus-\(campus.id)", name: campus.name, symbol: "graduationcap", point: $0, tint: Color.purple) }
        }
        out += (live?.buses ?? []).map { TRPin(id: "bus-\($0.id)", name: "Bus \($0.number)", symbol: "bus.fill", point: $0.point, tint: Color.green) }
        return out
    }

    @ViewBuilder private func content(_ map: TRMapHome) -> some View {
        let areas = (hazards?.areas ?? []).filter(\.active)
        Section {
            Map(position: $camera) {
                ForEach(map.runs) { run in
                    MapPolyline(coordinates: run.line.map(\.coordinate)).stroke(Color.blue.opacity(0.6), lineWidth: 3)
                }
                ForEach(areas) { area in
                    MapPolygon(coordinates: area.shape.map(\.coordinate))
                        .foregroundStyle(Color.red.opacity(0.2))
                        .stroke(Color.red, lineWidth: 1)
                }
                ForEach(pins(map)) { pin in
                    Marker(pin.name, systemImage: pin.symbol, coordinate: pin.point.coordinate).tint(pin.tint)
                }
            }
            .frame(height: 360)
            .accessibilityLabel("Map of depots, stops, runs, hazardous areas and campus points")
        } footer: {
            Text("\(map.lineNote) \(map.withoutPointWords ?? "") No rider is on this map: a rider's home and stop open one rider at a time, from Riders. Everything the map shows is also in the lists below.")
        }
        Section {
            Text(live?.words ?? "Where each bus is now could not be read.")
            ForEach(live?.buses ?? []) { bus in
                Button {
                    focus(bus.point)
                } label: {
                    Label("Bus \(bus.number)\(TransportTimes.shown(bus.at).map { ", " + $0 } ?? "")", systemImage: "bus.fill")
                }
            }
        } header: {
            Text("Live buses")
        }
        TRMessages(problem: problem, note: note)
        Section {
            ForEach(map.stops) { stop in
                Menu {
                    if let point = stop.point {
                        Button("Show on the map") { focus(point) }
                    }
                    if map.canRoute {
                        Button("Move by typing a point") { form = TRMapHome.moveForm(stop) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.name).foregroundStyle(Color.primary)
                        Text(stop.line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Stops")
        } footer: {
            Text(trPick(map.canRoute, "Tap a stop to show it or move it. A move is kept in Recent changes and can be undone.", "Tap a stop to show it on the map."))
        }
        Section {
            NavigationLink {
                TRRoadFilesView()
            } label: {
                Label("Roads and addresses", systemImage: "road.lanes")
            }
        } footer: {
            Text("The district's own copy of its roads and address points.")
        }
        if let hazards, hazards.allowed {
            TRHazardSections(hazards: hazards, form: $form, note: $note, problem: $problem, reload: { await load() })
        }
        Section {
            ForEach(map.history) { change in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(change.undone ? "\(change.label) (undone)" : change.label)
                        Text("\(change.by)\(TransportTimes.shown(change.at).map { ", " + $0 } ?? "")").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if change.canUndo {
                        Button("Undo") { Task { await undo(change) } }
                            .buttonStyle(.bordered)
                    }
                }
            }
            if map.history.isEmpty { Text("No changes yet.").foregroundStyle(.secondary) }
        } header: {
            Text("Recent changes")
        } footer: {
            Text("Every move of a stop and every change to a run's stops is kept here, with who made it. Undo puts it back, and the undo is kept too.")
        }
        TRSampleSection(sample: map.sample)
    }

    private func focus(_ point: TRPoint) {
        camera = .region(MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 900, longitudinalMeters: 900))
    }

    private func undo(_ change: TRMapHome.Change) async {
        if let refused = await trSend(.tr_undo, TRMapHome.undoArgs(change.id)) {
            problem = refused
        } else {
            note = "Undone."
            await load()
        }
    }

    private func load() async {
        do {
            async let a = Backend.shared.call(.tr_map, .object([:]))
            async let b = Backend.shared.call(.tr_hazards, .object([:]))
            async let c = Backend.shared.call(.tr_live, TRLive.args)
            map = TRMapHome(json: try await a)
            hazards = TRHazards(json: (try? await b) ?? .null)
            live = TRLive(json: (try? await c) ?? .null)
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Hazardous areas from the board's adopted policy, and where distance is measured to.
private struct TRHazardSections: View {
    let hazards: TRHazards
    @Binding var form: TRForm?
    @Binding var note: String?
    @Binding var problem: String?
    let reload: () async -> Void

    var body: some View {
        Section {
            if hazards.toReview > 0 {
                Text("\(hazards.toReview) confirmed riders rest on an area that cannot be confirmed today. Open each on Riders and record the category again.")
                    .foregroundStyle(Color.orange)
            }
            ForEach(hazards.policies) { policy in
                Menu {
                    if hazards.canWrite {
                        Button("Change") { form = TRHazards.policyForm(policy) }
                    }
                    if hazards.mayConfirm(policy) {
                        Button("Confirm against the board's record") { Task { await run(.tr_confirm_hazard_policy, TRHazards.confirmArgs(policy), "Confirmed.") } }
                    }
                    if hazards.canWrite {
                        if policy.endedOn == nil {
                            Button("End it") { form = TRHazards.endForm(policy) }
                        } else {
                            Button("Take the end date off") { Task { await run(.tr_end_hazard_policy, TRHazards.unendArgs(policy), "The end date is off. The policy waits for a second person again.") } }
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(policy.title).foregroundStyle(Color.primary)
                        Text(policy.state).font(.footnote).foregroundStyle(policy.state == "Confirmed" ? Color.green : Color.orange)
                        Text(policy.line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            if hazards.policies.isEmpty {
                Text("No policy is on record. Until one is entered and confirmed, no rider is confirmed in the Hazardous area category.")
                    .foregroundStyle(.secondary)
            }
            ForEach(hazards.areas) { area in
                Menu {
                    if hazards.canWrite {
                        Button("Change") { form = hazards.areaForm(area) }
                        Button(trPick(area.active, "Take out of use", "Put back in use")) {
                            Task { await run(.tr_retire_hazard_area, TRHazards.retireArgs(area), trPick(area.active, "Out of use.", "Back in use.")) }
                        }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(area.active ? area.name : "\(area.name) (out of use)").foregroundStyle(Color.primary)
                        Text("\(area.kind). \(area.conditions)").font(.footnote).foregroundStyle(.secondary)
                        Text(trPick(area.counts, "Confirmed, in use. \(area.riders) riders.", "Not confirmed today. " + (area.whyNot ?? "")))
                            .font(.footnote).foregroundStyle(area.counts ? Color.green : Color.orange)
                    }
                }
            }
            if hazards.canWrite {
                Button { form = TRHazards.policyForm(nil) } label: { Label("Add a policy", systemImage: "plus.circle") }
                if !hazards.policies.isEmpty {
                    Button { form = hazards.areaForm(nil) } label: { Label("Add an area", systemImage: "plus.square.dashed") }
                }
            }
        } header: {
            Text("Hazardous areas")
        } footer: {
            Text("A person enters the policy the board adopted, and a second person confirms it and its areas against the board's record. \(trReading)")
        }
        Section {
            ForEach(hazards.campuses) { campus in
                Menu {
                    if hazards.canRoute {
                        Button("Set where it is measured to") { form = TRHazards.campusForm(campus) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(campus.name).foregroundStyle(Color.primary)
                        Text(campus.line).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("Where distance is measured to")
        } footer: {
            Text("The built-in estimate runs from a rider's home point to one point at the campus. Each change is kept in the audit log.")
        }
    }

    private func run(_ call: ServerCall, _ args: JSONValue, _ said: String) async {
        if let refused = await trSend(call, args) {
            problem = refused
        } else {
            note = said
            await reload()
        }
    }
}

// MARK: - Drivers

struct TransportationDriversView: View {
    @State private var home: TRDriversHome?
    @State private var coverage: TRCoverage?
    @State private var day = Date()
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading drivers", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Drivers")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: day) { Task { await loadCoverage() } }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRDriversHome) -> some View {
        Section {
            Text("A driver is a person in the Transportation department. The name and the credentials come from Human Resource; no number is shown.")
                .font(.footnote)
            if home.canDrivers {
                Button {
                    if home.people.isEmpty {
                        problem = "Everyone in the Transportation department is already a driver. Human Resource adds a person to the department first."
                    } else {
                        form = home.nameForm()
                    }
                } label: {
                    Label("Name a driver", systemImage: "person.badge.plus")
                }
            }
        }
        TRMessages(problem: problem, note: note)
        if let coverage, coverage.allowed {
            Section {
                DatePicker("Day", selection: $day, displayedComponents: [.date])
                if !coverage.schoolDay {
                    Text("Not a school day.").foregroundStyle(.secondary)
                }
                ForEach(coverage.routes) { route in
                    TRCoverRow(route: route, coverage: coverage, form: $form, problem: $problem, note: $note, reload: { await loadCoverage() })
                }
            } header: {
                Text("Who drives each route")
            } footer: {
                Text("From Human Resource's absences: a driver who is off leaves the route to cover. Why a driver is off is not shown here.")
            }
        }
        Section {
            ForEach(home.drivers) { driver in
                Menu {
                    if home.canDrivers {
                        Button("Edit") { form = home.editForm(driver) }
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(driver.name).fontWeight(.semibold).foregroundStyle(Color.primary)
                            Spacer()
                            Text(driver.state).font(.footnote.weight(.semibold)).foregroundStyle(trTone(driver.tone))
                        }
                        Text("\(driver.route ?? "No route")\(driver.depotName.map { ". " + $0 } ?? "")").font(.footnote).foregroundStyle(.secondary)
                        ForEach(driver.lookAhead, id: \.self) { line in
                            Text(line).font(.footnote).foregroundStyle(Color.orange)
                        }
                        Text(driver.clearedWords).font(.footnote).foregroundStyle(.secondary)
                        if let note = driver.note { Text(note).font(.footnote) }
                    }
                }
            }
            if home.drivers.isEmpty { Text("No drivers named yet.").foregroundStyle(.secondary) }
        } header: {
            Text("Drivers")
        } footer: {
            Text(home.requiredWords)
        }
        Section {
            Text("Licences, certificates, physicals and record checks stay in Human Resource. This screen reads whether each credential the district names is on file and in date, and whether a background check is on file as cleared. It does not say a driver meets the law.")
                .font(.footnote).foregroundStyle(.secondary)
        } header: {
            Text("What was read about drivers")
        }
        TRSampleSection(sample: home.sample)
    }

    private func load() async {
        do {
            home = TRDriversHome(json: try await Backend.shared.call(.tr_drivers, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
        await loadCoverage()
    }

    private func loadCoverage() async {
        if let reply = try? await Backend.shared.call(.tr_coverage, TRCoverage.args(day: trDayString(day))) {
            coverage = TRCoverage(json: reply)
        }
    }
}

private struct TRCoverRow: View {
    let route: TRCoverage.Route
    let coverage: TRCoverage
    @Binding var form: TRForm?
    @Binding var problem: String?
    @Binding var note: String?
    let reload: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(route.name).fontWeight(.semibold)
                Spacer()
                Text(route.state).font(.footnote.weight(.semibold)).foregroundStyle(trTone(route.tone))
            }
            Text(route.words).font(.footnote)
            if coverage.canCover && (route.needsCover || route.hasCover) {
                HStack {
                    if route.needsCover {
                        Button("Cover") {
                            if coverage.candidates(route).isEmpty {
                                problem = "No driver is ready and free that day. A driver with a route of their own needs that route covered first."
                            } else {
                                form = coverage.coverForm(route)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    if route.hasCover {
                        Button("Remove cover") { Task { await uncover() } }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func uncover() async {
        if let refused = await trSend(.tr_cover_route, coverage.uncoverArgs(route)) {
            problem = refused
        } else {
            note = "Cover removed."
            await reload()
        }
    }
}

// MARK: - Fleet

struct TransportationFleetView: View {
    @State private var home: TRFleetHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading the fleet", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Fleet")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRFleetHome) -> some View {
        if home.canFleet {
            Section {
                Button { form = home.vehicleForm(nil) } label: { Label("Add a vehicle", systemImage: "plus.circle") }
                Button { form = TRFleetHome.depotForm(nil) } label: { Label("Add a depot", systemImage: "building.2") }
                Button { form = TRFleetHome.itemForm(nil) } label: { Label("Add a checklist item", systemImage: "checklist") }
            }
        }
        TRMessages(problem: problem, note: note)
        Section {
            ForEach(home.vehiclesFirst) { vehicle in
                NavigationLink {
                    TRVehicleView(id: vehicle.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Bus \(vehicle.number)").fontWeight(.semibold)
                            Spacer()
                            Text(vehicle.status).font(.footnote.weight(.semibold)).foregroundStyle(trTone(vehicle.tone))
                        }
                        Text("\(vehicle.kind), \(vehicle.capacity) seats\(vehicle.route.map { ". " + $0 } ?? "")").font(.footnote).foregroundStyle(.secondary)
                        Text(vehicle.todayWords).font(.footnote)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if home.vehicles.isEmpty { Text("No vehicles yet. Add one, or load a sheet on Import.").foregroundStyle(.secondary) }
            ShareListButton(stack: "transportation", screen: "Fleet", records: ListDownload.records(home.vehicles))
        } header: {
            Text("Vehicles, out of service first")
        }
        Section {
            ForEach(home.failed) { failed in
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bus \(failed.number), \(failed.kind.lowercased()), \(PlainDay.words(failed.day))").fontWeight(.semibold)
                    Text(failed.items).font(.footnote)
                    if failed.critical {
                        Text("Took the bus out of service").font(.footnote).foregroundStyle(Color.red)
                    }
                    Text("By \(failed.by). Repair \(failed.workOrder ?? "not opened")\(failed.workOrderStatus.map { ", " + $0 } ?? "")")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            if home.failed.isEmpty { Text("No failed inspections in the last 30 days.").foregroundStyle(.secondary) }
        } header: {
            Text("Failed inspections, last 30 days")
        }
        Section {
            ForEach(home.checklist) { item in
                Button {
                    if home.canFleet { form = TRFleetHome.itemForm(item) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.active ? item.label : "\(item.label) (not in use)").foregroundStyle(Color.primary)
                        Text(item.kind + trPick(item.critical, ". Takes the bus out of service if it fails", "")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .disabled(!home.canFleet)
            }
            if home.checklist.isEmpty { Text("No checklist yet. Until there is one, no inspection waits for a driver.").foregroundStyle(.secondary) }
        } header: {
            Text("Inspection checklist")
        } footer: {
            Text("The district's own checklist. A driver answers every item before and after each day's driving. A failed item opens a repair in Work Order.")
        }
        Section {
            ForEach(home.depots) { depot in
                Button {
                    if home.canFleet { form = TRFleetHome.depotForm(depot) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(depot.active ? depot.name : "\(depot.name) (not in use)").foregroundStyle(Color.primary)
                        Text("\(depot.address ?? "No address"). \(depot.vehicles) vehicles.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .disabled(!home.canFleet)
            }
        } header: {
            Text("Depots")
        }
        if !home.rules.isEmpty {
            Section {
                ForEach(home.rules, id: \.self) { rule in Text(rule).font(.footnote) }
            } header: {
                Text("What was read")
            } footer: {
                Text(trReading)
            }
        }
        TRSampleSection(sample: home.sample)
    }

    private func load() async {
        do {
            home = TRFleetHome(json: try await Backend.shared.call(.tr_fleet, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRVehicleView: View {
    let id: String
    @State private var home: TRFleetHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, let vehicle = home.vehicles.first(where: { $0.id == id }) {
                    content(vehicle, home)
                } else if home != nil {
                    Section { Text("This vehicle is no longer on the list.").foregroundStyle(.secondary) }
                } else {
                    TRWaiting(loading: "Loading the vehicle", refused: nil, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(home?.vehicles.first(where: { $0.id == id }).map { "Bus " + $0.number } ?? "Vehicle")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ vehicle: TRFleetHome.Vehicle, _ home: TRFleetHome) -> some View {
        Section {
            LabeledContent("Kind", value: vehicle.kind)
            LabeledContent("Seats", value: "\(vehicle.capacity)")
            LabeledContent("Wheelchair positions", value: "\(vehicle.wheelchair)")
            Text(vehicle.beltsWords)
            LabeledContent("Status", value: vehicle.status)
            LabeledContent("Route", value: vehicle.route ?? "None")
            LabeledContent("Depot", value: vehicle.depotName ?? "None")
            if let year = vehicle.modelYear { LabeledContent("Model year", value: year) }
            Text(vehicle.odometerWords).font(.footnote)
            if vehicle.gallons > 0 {
                Text(String(format: "%.1f gallons of fuel this school year.", vehicle.gallons)).font(.footnote)
            }
            if let note = vehicle.note { Text(note).font(.footnote) }
        }
        Section {
            Text(vehicle.todayWords)
        } header: {
            Text("Inspections today")
        }
        TRMessages(problem: problem, note: note)
        if home.canFleet {
            Section {
                if let inspection = home.inspection(vehicle) {
                    NavigationLink {
                        TRFleetInspectView(number: vehicle.number, start: inspection)
                    } label: {
                        Label("Inspect: \(inspection.kind.title.lowercased())", systemImage: "checklist")
                    }
                }
                Button { form = TRFleetHome.readingForm(vehicle) } label: { Label("Record a reading", systemImage: "gauge") }
                Button { form = home.vehicleForm(vehicle) } label: { Label("Edit the vehicle", systemImage: "pencil") }
            } header: {
                Text("What you can do")
            }
        }
    }

    private func load() async {
        do {
            home = TRFleetHome(json: try await Backend.shared.call(.tr_fleet, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// An inspection of any bus by Transportation office staff, with the district's own checklist.
private struct TRFleetInspectView: View {
    let number: String
    @State private var inspection: TRInspectionBox
    @State private var problem: String?
    @State private var done: String?
    @State private var working = false

    init(number: String, start: Inspection) {
        self.number = number
        _inspection = State(initialValue: TRInspectionBox(form: start))
    }

    var body: some View {
        List {
            GlassRows {
                if let done {
                    Section { Label(done, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                } else {
                    content
                }
            }
        }
        .glassList()
        .navigationTitle("Bus \(number)")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var content: some View {
        Section {
            Text("\(inspection.form.kind.title) of bus \(number). Pass or fail every item, and say what is wrong with each item that failed.")
                .font(.footnote)
        }
        ForEach(inspection.form.items) { item in
            Section {
                Picker(item.label, selection: Binding(get: { inspection.form.answers[item.id]?.ok }, set: { inspection.form.answers[item.id]?.ok = $0 })) {
                    Text("Not checked").tag(Bool?.none)
                    Text("Passed").tag(Bool?.some(true))
                    Text("Failed").tag(Bool?.some(false))
                }
                .pickerStyle(.segmented)
                if inspection.form.answers[item.id]?.ok == false {
                    TextField("What's wrong", text: Binding(get: { inspection.form.answers[item.id]?.note ?? "" },
                                                           set: { inspection.form.answers[item.id]?.note = $0 }))
                }
            } header: {
                Text(item.label)
            } footer: {
                if item.critical { Text("Critical: if it fails, the bus goes out of service.").foregroundStyle(Color.orange) }
            }
        }
        Section {
            TextField("Odometer (optional)", text: $inspection.form.odometer).keyboardType(.numberPad)
            TextField("Note (optional)", text: $inspection.form.note, axis: .vertical)
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        }
        Section {
            Button {
                Task { await send() }
            } label: {
                if working { ProgressView() } else { Text("Send the inspection").fontWeight(.semibold) }
            }
            .disabled(working)
        } footer: {
            Text(inspection.form.problem ?? "A failed item opens a repair in Work Order; a failed critical item takes the bus out of service.")
        }
    }

    private func send() async {
        guard let args = inspection.form.args else {
            problem = inspection.form.problem
            return
        }
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.tr_submit_inspection, args)
            if let refused = TRForm.refusal(reply) {
                problem = refused
            } else {
                done = Inspection.said(reply, bus: number, kind: inspection.form.kind)
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Holds the inspection being filled in, so its answers can be bound field by field.
private struct TRInspectionBox {
    var form: Inspection
}

// MARK: - Trips

struct TransportationTripsView: View {
    @State private var home: TRTripsHome?
    @State private var rates: TRTripRates?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading trips", refused: home == nil ? nil : (home?.reason ?? "Trips are for district staff."), problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Trips")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRTripsHome) -> some View {
        Section {
            Text(home.says).font(.footnote)
            Button { form = home.requestForm() } label: { Label("Ask for a bus", systemImage: "plus.circle") }
        }
        TRMessages(problem: problem, note: note)
        TRTripSection(title: "Waiting", empty: "No trip is waiting.", trips: home.waiting)
        TRTripSection(title: "Approved", empty: "No approved trip is ahead.", trips: home.ahead)
        TRTripSection(title: "Earlier, denied or cancelled", empty: "None yet.", trips: home.earlier)
        if let rates, rates.allowed {
            Section {
                ForEach(rates.rates) { rate in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rate.kind).fontWeight(.semibold)
                        Text(rate.line).font(.footnote)
                        if let note = rate.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if rates.rates.isEmpty { Text("No rates yet. Until a manager sets them, trips have no estimate.").foregroundStyle(.secondary) }
                if rates.canSet {
                    Button { form = TRTripRates.rateForm() } label: { Label("Set a rate", systemImage: "dollarsign.circle") }
                }
            } header: {
                Text("What a trip costs")
            } footer: {
                Text("A trip's estimate counts each vehicle at the round-trip miles and the rate per mile, and a driver for the hours out. Nothing is paid or set aside from here: Finance hears each approval on its own screens.")
            }
        }
    }

    private func load() async {
        do {
            let loaded = TRTripsHome(json: try await Backend.shared.call(.tr_trips, TRTripsHome.args))
            home = loaded
            if loaded.canOffice, let reply = try? await Backend.shared.call(.tr_trip_rates, .object([:])) {
                rates = TRTripRates(json: reply)
            }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRTripSection: View {
    let title: String
    let empty: String
    let trips: [TRTripsHome.Trip]

    var body: some View {
        Section {
            ForEach(trips) { trip in
                NavigationLink {
                    TRTripView(id: trip.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(trip.purpose).fontWeight(.semibold)
                            Spacer()
                            Text(trip.statusWords).font(.footnote.weight(.semibold)).foregroundStyle(trTone(trip.tone))
                        }
                        Text("\(trip.id), \(trip.kind.lowercased()), to \(trip.destination)").font(.footnote).foregroundStyle(.secondary)
                        Text(TRTripsHome.when(trip)).font(.footnote)
                        Text("\(trip.campusName). \(trip.riderWords).").font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if trips.isEmpty { Text(empty).foregroundStyle(.secondary) }
        } header: {
            Text(title)
        }
    }
}

private struct TRTripView: View {
    let id: String
    @Environment(AppModel.self) private var model
    @State private var card: TRTripCard?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let card, card.allowed, let trip = card.trip {
                    content(card, trip)
                } else {
                    TRWaiting(loading: "Reading the trip", refused: card == nil ? nil : (card?.reason ?? "That trip is not one you can see."), problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ card: TRTripCard, _ trip: TRTripsHome.Trip) -> some View {
        Section {
            Text(trip.purpose)
            LabeledContent("Where", value: trip.destination)
            LabeledContent("From", value: trip.campusName)
            LabeledContent("When", value: TRTripsHome.when(trip))
            LabeledContent("Riding", value: trip.riderWords)
            LabeledContent("Asked by", value: trip.requestedBy)
            LabeledContent("Status", value: trip.statusWords)
            if let estimate = card.estimate { Text(estimate).font(.footnote) }
            if let decision = trip.decisionNote { Text("Decision: \(decision)").font(.footnote) }
        } header: {
            Text("\(trip.kind) to \(trip.destination)")
        }
        WhoIsNextSection(next: card.next)
        TRMessages(problem: problem, note: note)
        if card.maySchedule || card.mayDecide || card.mayComplete || card.mayCancel {
            Section {
                if card.maySchedule {
                    NavigationLink(value: Route.tripSchedule(trip.id)) {
                        Label("Put buses and drivers on it", systemImage: "bus")
                    }
                }
                if card.mayDecide {
                    NavigationLink(value: Route.decide(approval(trip))) {
                        Label("Approve or deny, with Face ID", systemImage: "faceid")
                    }
                }
                if card.mayComplete {
                    Button { form = TRTripCard.completeForm(trip) } label: { Label("Record how it went", systemImage: "flag.checkered") }
                }
                if card.mayCancel {
                    Button(role: .destructive) { form = TRTripCard.cancelForm(trip) } label: { Label("Cancel the trip", systemImage: "xmark.circle") }
                }
            } header: {
                Text("What you can do")
            }
        }
        if !card.checks.isEmpty {
            Section {
                ForEach(card.checks) { reason in CheckRow(reason: reason, settled: true) }
            } header: {
                Text("The district's checks")
            }
        }
        if !card.buses.isEmpty {
            Section {
                ForEach(card.buses, id: \.self) { line in Text(line) }
            } header: {
                Text("Buses on it")
            }
        }
        if let rule = card.rule {
            Section {
                Text(rule).font(.footnote)
            } footer: {
                Text(trReading)
            }
        }
    }

    /// The approval's own to-do when it is on the person's list, so the card shows the stack's recommendation.
    private func approval(_ trip: TRTripsHome.Trip) -> WorkItem {
        let made = TRTripCard.approvalItem(trip)
        return model.work.first { $0.source == made.source && $0.key == made.key } ?? made
    }

    private func load() async {
        do {
            card = TRTripCard(json: try await Backend.shared.call(.tr_trip, TRTripCard.args(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Special transportation

struct TransportationSpecialView: View {
    var body: some View {
        TRNoticeGate(title: "Special transportation") { TRSpecialList() }
    }
}

private struct TRSpecialList: View {
    @State private var home: TRSpecialHome?
    @State private var riders: [TRChoice] = []
    @State private var homes: TRHomes?
    @State private var drills: TRDrills?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading special transportation", refused: home == nil ? nil : (home?.reason ?? "Special transportation is for Transportation office staff."),
                              problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Special transportation")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRSpecialHome) -> some View {
        Section {
            Text(TRSpecialHome.says).font(.footnote)
            if let homes, homes.isLarge {
                Menu {
                    ForEach(homes.campuses) { campus in
                        Button(campus.name) { Task { await pick(campus.id, home) } }
                    }
                } label: {
                    Label("Record what a plan requires", systemImage: "plus.circle")
                }
            } else {
                Button {
                    record(home, riders)
                } label: {
                    Label("Record what a plan requires", systemImage: "plus.circle")
                }
            }
        }
        TRMessages(problem: problem, note: note)
        Section {
            ForEach(home.riders) { rider in
                NavigationLink {
                    TRNeedView(rider: rider, home: home)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rider.shownName).fontWeight(.semibold)
                        Text(rider.line).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if home.riders.isEmpty { Text("No rider has needs recorded from a plan.").foregroundStyle(.secondary) }
        } header: {
            Text("Riders with needs from a plan")
        } footer: {
            Text("What a rider needs opens one rider at a time, with a reason.")
        }
        ForEach(home.runs) { run in
            Section {
                ForEach(run.checks) { reason in CheckRow(reason: reason, settled: true) }
            } header: {
                Text(run.name)
            } footer: {
                Text("\(run.route ?? "")\(run.bus.map { ", bus " + $0 } ?? ", no bus")\(run.aide.map { ". Aide: " + $0 } ?? "")")
            }
        }
        Section {
            ForEach(home.allRuns) { run in
                Button {
                    form = home.aideForm(run)
                } label: {
                    LabeledContent(run.name, value: run.aide ?? "No aide")
                        .foregroundStyle(Color.primary)
                }
            }
        } header: {
            Text("Aides")
        } footer: {
            Text("Tap a run to name its aide. An aide sees the run on My bus, and what its riders need.")
        }
        if let drills, drills.allowed {
            Section {
                if let rule = drills.rule { Text(rule).font(.footnote).foregroundStyle(.secondary) }
                ForEach(drills.drills) { drill in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(PlainDay.words(drill.day)), \(drill.run)").fontWeight(.semibold)
                        Text("Bus \(drill.bus ?? "none"), \(drill.riders) riders, by \(drill.by)").font(.footnote)
                        if let note = drill.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
                if drills.drills.isEmpty { Text("No drill recorded in the last year.").foregroundStyle(.secondary) }
                if let without = drills.withoutWords { Text(without).font(.footnote).foregroundStyle(Color.orange) }
                Button { form = home.drillForm() } label: { Label("Record a drill", systemImage: "figure.run") }
            } header: {
                Text("Bus evacuation drills")
            }
        }
    }

    private func load() async {
        do {
            async let special = Backend.shared.call(.tr_special, .object([:]))
            async let done = Backend.shared.call(.tr_drills, .object([:]))
            home = TRSpecialHome(json: try await special)
            drills = TRDrills(json: (try? await done) ?? .null)
            homes = TRHomes(json: (try? await Backend.shared.call(.tr_homes, .object([:]))) ?? .null)
            // A district with thousands of riders picks the campus first, so the whole list is never read at once.
            if homes?.isLarge == true {
                riders = []
            } else {
                riders = await enrolled(campus: nil)
            }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func enrolled(campus: String?) async -> [TRChoice] {
        let all = TRRidersHome(json: (try? await Backend.shared.call(.tr_riders, TRRidersHome.args(campus: campus))) ?? .null)
        return all.riders.filter(\.enrolled).map { TRChoice(id: $0.id, label: "\($0.shownName), \($0.campusName)") }
    }

    private func pick(_ campus: String, _ home: TRSpecialHome) async {
        record(home, await enrolled(campus: campus))
    }

    private func record(_ home: TRSpecialHome, _ choices: [TRChoice]) {
        if choices.isEmpty {
            problem = "No enrolled rider is listed yet. Riders come from Student Records."
        } else {
            problem = nil
            form = home.needForm(rider: nil, name: nil, riders: choices, current: nil)
        }
    }
}

/// What one rider's ride needs: restricted, so it opens with a reason, and the opening is kept.
private struct TRNeedView: View {
    let rider: TRSpecialHome.NeedRider
    let home: TRSpecialHome
    @State private var reason = ""
    @State private var need: TRNeed?
    @State private var problem: String?
    @State private var note: String?
    @State private var working = false
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let need {
                    Section {
                        Text(need.words)
                        LabeledContent("From", value: (need.plan ?? "") + trPick(need.planDate == nil, "", ", dated " + PlainDay.words(need.planDate)))
                        LabeledContent("Since", value: PlainDay.words(need.startsOn))
                        LabeledContent("Note", value: need.note ?? "None")
                    } header: {
                        Text("The ride needs")
                    } footer: {
                        Text("Opened for: \(reason). This opening is on record.")
                    }
                    Section {
                        Button {
                            form = home.needForm(rider: rider.rider, name: rider.shownName, riders: [], current: need)
                        } label: {
                            Label("Change", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            form = TRSpecialHome.endNeedForm(rider: rider.rider)
                        } label: {
                            Label("End this record", systemImage: "xmark.circle")
                        }
                    }
                } else {
                    Section {
                        TextField("Why are you opening it?", text: $reason, axis: .vertical).lineLimit(2...5)
                        Button {
                            Task { await open() }
                        } label: {
                            if working { ProgressView() } else { Text("Open").fontWeight(.semibold) }
                        }
                        .disabled(working)
                    } header: {
                        Text("Open what \(rider.shownName)'s ride needs")
                    } footer: {
                        Text("A few words someone could read later. Your name, the time and this reason are kept.")
                    }
                }
                TRMessages(problem: problem, note: note)
            }
        }
        .glassList()
        .navigationTitle(rider.shownName)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = "\(words) To read it again, open it with a reason."
                need = nil
                reason = ""
            }
        }
    }

    private func open() async {
        if let missing = TRRidersHome.reasonProblem(reason) {
            problem = missing
            return
        }
        working = true
        defer { working = false }
        do {
            let opened = TRNeed(json: try await Backend.shared.call(.tr_need_reveal, TRSpecialHome.revealArgs(rider: rider.rider, reason: reason)))
            if opened.allowed {
                need = opened
                problem = nil
            } else {
                problem = opened.reason ?? "K12 Stack did not open it."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Incidents

struct TransportationIncidentsView: View {
    @State private var home: TRIncidentsHome?
    @State private var place = ""
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading incidents", refused: home == nil ? nil : "Incidents are for district staff. Sign in with your staff account.", problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Incidents")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { form in
            TRFormSheet(form: form) { words in
                note = words
                Task { await load() }
            }
        }
    }

    @ViewBuilder private func content(_ home: TRIncidentsHome) -> some View {
        Section {
            Text(home.says).font(.footnote)
        }
        Section {
            if home.places.isEmpty {
                Text("You are not on a run or a bus today.").foregroundStyle(.secondary)
            } else {
                Picker("Run or bus", selection: $place) {
                    Text("Choose one").tag("")
                    ForEach(home.places) { choice in Text(choice.label).tag(choice.id) }
                }
                Button {
                    Task { await report(home) }
                } label: {
                    if working { ProgressView() } else { Label("Next: what happened", systemImage: "square.and.pencil") }
                }
                .disabled(place.isEmpty || working)
            }
        } header: {
            Text("Report an incident")
        } footer: {
            Text("On a run, its riders can be named. A behavior incident goes to each student's campus, where an administrator decides.")
        }
        TRMessages(problem: problem, note: note)
        if home.office {
            Section {
                NavigationLink {
                    TRCollisionReportView()
                } label: {
                    Label("Collision worksheet", systemImage: "doc.text.magnifyingglass")
                }
                ForEach(home.open.filter { $0.kind == "Collision" }) { row in
                    Button {
                        Task { await collision(row) }
                    } label: {
                        Label(trPick(row.collision == "Complete", "Change", "Record") + " the collision facts for " + row.number, systemImage: "car.side.rear.and.collision.and.car.side.front")
                    }
                }
            } header: {
                Text("Collisions")
            } footer: {
                Text("What Education Code 34.015 asks after a school bus collision, as read. The worksheet is for a person to check; nothing is filed from here.")
            }
        }
        TRIncidentSection(title: "Open", empty: "No open incident.", rows: home.open)
        TRIncidentSection(title: "Closed", empty: "None in the last year.", rows: home.closed)
    }

    private func report(_ home: TRIncidentsHome) async {
        working = true
        defer { working = false }
        var riders: [TRChoice] = []
        if let run = TRIncidentsHome.run(of: place) {
            riders = TRIncidentsHome.riders((try? await Backend.shared.call(.tr_run_riders, TRIncidentsHome.ridersArgs(run: run))) ?? .null)
        }
        form = home.reportForm(place: place, riders: riders)
    }

    private func collision(_ row: TRIncidentsHome.Row) async {
        do {
            let incident = try await Backend.shared.call(.tr_incident, TRIncidentsHome.incidentArgs(row.id))
            if let refused = TRForm.refusal(incident) {
                problem = refused
            } else if incident["can"]?["collision"]?.bool == true {
                form = TRIncidentsHome.collisionForm(incident: row.id, current: incident["collision"])
            } else {
                problem = "The collision facts are recorded by the Transportation office while the incident is open."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func load() async {
        do {
            home = TRIncidentsHome(json: try await Backend.shared.call(.tr_incidents, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRIncidentSection: View {
    let title: String
    let empty: String
    let rows: [TRIncidentsHome.Row]

    var body: some View {
        Section {
            ForEach(rows) { row in
                NavigationLink(value: Route.busIncident(row.id)) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(row.number), \(row.kind)").fontWeight(.semibold)
                            Spacer()
                            Text(row.statusWords).font(.footnote.weight(.semibold)).foregroundStyle(trTone(row.tone))
                        }
                        Text((TransportTimes.shown(row.at) ?? "") + trPick(row.place.isEmpty, "", ". " + row.place)).font(.footnote).foregroundStyle(.secondary)
                        Text(trCountWords(row.students)).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if rows.isEmpty { Text(empty).foregroundStyle(.secondary) }
        } header: {
            Text(title)
        } footer: {
            Text("Opening one is on record for each student named.")
        }
    }

    private func trCountWords(_ n: Int) -> String {
        n == 1 ? "1 student named" : "\(n) students named"
    }
}

private struct TRCollisionReportView: View {
    @State private var from = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var to = Date()
    @State private var report: TRCollisionReport?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                Section {
                    DatePicker("First day", selection: $from, displayedComponents: [.date])
                    DatePicker("Last day", selection: $to, displayedComponents: [.date])
                    Button("Show") { Task { await load() } }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                if let report, report.allowed {
                    Section {
                        Text(report.state).fontWeight(.semibold).foregroundStyle(Color.orange)
                        Text(report.note).font(.footnote)
                        if let asks = report.asks { Text(asks).font(.footnote).foregroundStyle(.secondary) }
                    }
                    Section {
                        ForEach(report.collisions) { c in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(c.number), \(PlainDay.words(c.day)), bus \(c.bus ?? "")").fontWeight(.semibold)
                                Text("\(c.busType ?? "Kind not recorded"). Belts: \(c.belts ?? "not recorded").").font(.footnote)
                                Text("\(c.students) students, \(c.adults) adults. \(c.injuries).").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        if report.collisions.isEmpty { Text("No collision between these days.").foregroundStyle(.secondary) }
                    } header: {
                        Text("Collisions")
                    }
                } else if let report {
                    Section { Text(report.reason ?? "The collision worksheet is for Transportation office staff.").foregroundStyle(.secondary) }
                }
            }
        }
        .glassList()
        .navigationTitle("Collision worksheet")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            report = TRCollisionReport(json: try await Backend.shared.call(.tr_collision_report,
                                                                            TRCollisionReport.args(from: trDayString(from), to: trDayString(to))))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - What the rules ask

struct TransportationRulesView: View {
    @State private var rules: TRRules?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let rules, rules.allowed {
                    content(rules)
                } else {
                    TRWaiting(loading: "Loading what the rules ask", refused: rules == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("What the rules ask")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ rules: TRRules) -> some View {
        Section {
            Text(TRRules.says).font(.footnote)
            if let notRead = rules.notReadWords {
                Text(notRead).font(.footnote).foregroundStyle(Color.orange)
            }
        }
        ForEach(rules.topics) { topic in
            Section {
                ForEach(topic.requirements) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(r.label).fontWeight(.semibold)
                        Text(r.asks).font(.footnote)
                        Text(r.whereRead).font(.footnote).foregroundStyle(.secondary)
                        if let confirm = r.confirm {
                            Text("Confirm before relying on it: \(confirm)").font(.footnote).foregroundStyle(Color.orange)
                        }
                    }
                }
                if topic.requirements.isEmpty { Text("Nothing read on this yet.").foregroundStyle(.secondary) }
            } header: {
                Text(topic.title)
            }
        }
        Section {
            ForEach(rules.sources) { source in
                VStack(alignment: .leading, spacing: 4) {
                    Text(source.citation).fontWeight(.semibold)
                    Text("\(source.title). \(source.kind).").font(.footnote).foregroundStyle(.secondary)
                    Text(trPick(source.readOn == nil, "Not read.", "Read " + PlainDay.words(source.readOn) + "."))
                        .font(.footnote).foregroundStyle(source.readOn == nil ? Color.orange : Color.secondary)
                    if let read = source.read { Text(read).font(.footnote) }
                    if let says = source.says { Text("What the system takes from it: \(says)").font(.footnote) }
                    if let text = source.url, let url = URL(string: text), url.scheme == "https" {
                        Link("Open the source", destination: url).font(.footnote)
                    }
                }
            }
            ShareListButton(stack: "transportation", screen: "What the rules ask", records: ListDownload.records(rules.sources))
        } header: {
            Text("Sources, and what was read")
        }
    }

    private func load() async {
        do {
            rules = TRRules(json: try await Backend.shared.call(.tr_rules_overview, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
