import K12StackCore
import MapKit
import SwiftUI
import UIKit

// Homes and distance, Roads and addresses, and Turn by turn (0761 to 0763), opened from Riders, the Map and Stops and
// routes. A list says which riders a person needs to look at, never where a home is. Homes are placed and measured in
// the district's own database: nothing here sends a home or an address to a map company, and the phone's own address
// lookup is not used. Loading a road map or an address book is set up on the website.

// MARK: - Find a place, in a stop's form

struct TRFindPlaceSection: View {
    let found: (TRPlaces.Place) -> Void
    @State private var words = ""
    @State private var says: String?
    @State private var working = false

    var body: some View {
        Section {
            TextField("Elm St and 3rd St", text: $words)
                .submitLabel(.search)
                .onSubmit { Task { await find() } }
            Button {
                Task { await find() }
            } label: {
                if working { ProgressView() } else { Label("Find it", systemImage: "magnifyingglass") }
            }
            .disabled(working)
            if let says { Text(says).font(.footnote) }
        } header: {
            Text("Find the point by an address or a corner")
        } footer: {
            Text("Looked up in the district's own address book and road map.")
        }
    }

    private func find() async {
        working = true
        defer { working = false }
        do {
            let places = TRPlaces(json: try await Backend.shared.call(.tr_find_place, TRPlaces.args(words)))
            says = places.says
            if let first = places.places.first { found(first) }
        } catch {
            says = Assistant.message(error)
        }
    }
}

// MARK: - Homes and distance

struct TRHomesView: View {
    @State private var home: TRHomes?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?
    @State private var working: String?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading homes and distance", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Homes and distance")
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

    @ViewBuilder private func content(_ home: TRHomes) -> some View {
        if let missing = home.missing {
            Section { Label(missing, systemImage: "exclamationmark.circle").foregroundStyle(Color.orange) }
        }
        TRMessages(problem: problem, note: note)
        ForEach(home.campuses) { campus in
            Section {
                Text(campus.line)
                ForEach(campus.needs, id: \.self) { need in
                    Label(need, systemImage: "arrow.right.circle").font(.footnote)
                }
                if campus.needs.isEmpty {
                    Label("Nothing waits", systemImage: "checkmark.circle").font(.footnote).foregroundStyle(Color.green)
                }
                buttons(campus, home)
            } header: {
                Text(campus.name)
            } footer: {
                if let landmark = campus.landmark { Text("Measured from: \(landmark)") }
            }
        }
        if home.campuses.isEmpty {
            Section { Text("No campus has riders yet.").foregroundStyle(.secondary) }
        }
        Section {
            Text(home.note).font(.footnote).foregroundStyle(.secondary)
            if let rule = home.rule { Text(rule).font(.footnote).foregroundStyle(.secondary) }
        } header: {
            Text("How distance is measured")
        }
        TRSampleSection(sample: home.sample)
    }

    @ViewBuilder private func buttons(_ campus: TRHomes.Campus, _ home: TRHomes) -> some View {
        if working == campus.id {
            ProgressView()
        } else {
            if home.mayPlace(campus) {
                Button {
                    Task { await keepOn(campus.id, .tr_place_homes, TRHomes.placeKeys, TRHomes.placedWords) }
                } label: {
                    Label("Place homes", systemImage: "mappin.and.ellipse")
                }
            }
            if home.mayMeasure(campus) {
                Button {
                    Task { await keepOn(campus.id, .tr_measure_homes, ["measured"], TRHomes.measuredWords) }
                } label: {
                    Label("Measure homes", systemImage: "road.lanes")
                }
            }
            if home.mayRecord(campus) {
                Button { form = campus.recordForm } label: { Label("Record \(campus.toRecord)", systemImage: "square.and.pencil") }
            }
            if home.mayConfirm(campus) {
                Button { form = campus.confirmForm } label: { Label("Confirm \(campus.toConfirm - campus.yours)", systemImage: "checkmark.seal") }
            }
            if campus.canLook {
                NavigationLink {
                    TRHomesToLookView(campus: campus.id, canPlace: home.canPlace, canMeasure: home.canMeasure)
                } label: {
                    Label("Who to look at", systemImage: "person.crop.circle.badge.questionmark")
                }
            }
        }
    }

    /// One campus, and again while the server says some are left: each call stops itself well before the server's limit.
    private func keepOn(_ campus: String, _ call: ServerCall, _ keys: [String], _ words: ([String: Int]) -> String) async {
        guard working == nil else { return }
        working = campus
        problem = nil
        note = nil
        var total: [String: Int] = [:]
        do {
            for _ in 0..<40 {
                let reply = try await Backend.shared.call(call, TRHomes.campusArgs(campus))
                if let refused = TRForm.refusal(reply) {
                    problem = refused
                    break
                }
                total = TRHomes.add(reply, to: total, keys: keys)
                if !TRHomes.someLeft(reply) { break }
            }
            if problem == nil { note = words(total) }
        } catch {
            problem = Assistant.message(error)
        }
        working = nil
        if let reply = try? await Backend.shared.call(.tr_homes, .object([:])) { home = TRHomes(json: reply) }
    }

    private func load() async {
        do {
            home = TRHomes(json: try await Backend.shared.call(.tr_homes, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRHomesToLookView: View {
    let campus: String
    let canPlace: Bool
    let canMeasure: Bool
    @State private var list: TRHomesToLook?
    @State private var problem: String?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let list, list.allowed {
                    TRMessages(problem: problem, note: note)
                    ForEach(list.riders) { row in
                        Section {
                            Text(row.why)
                            if row.pointToCheck && canPlace {
                                Button {
                                    Task { await right(row.rider) }
                                } label: {
                                    Label("The point is right", systemImage: "checkmark.circle")
                                }
                            }
                            if canMeasure {
                                NavigationLink {
                                    TREligibilityView(rider: row.rider, name: row.shownName)
                                } label: {
                                    Label("Check card", systemImage: "checklist")
                                }
                            }
                        } header: {
                            Text(row.grade.map { "\(row.shownName), grade \($0)" } ?? row.shownName)
                        } footer: {
                            Text(row.what)
                        }
                    }
                    if list.riders.isEmpty {
                        Section { Text("No one waits.").foregroundStyle(.secondary) }
                    }
                    Section {
                        Text("Where a home is opens on Riders, one rider at a time, with a reason.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    TRWaiting(loading: "Loading who to look at", refused: list == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(list?.campusName ?? "Who to look at")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func right(_ rider: String) async {
        if let refused = await trSend(.tr_home_ok, TRHomesToLook.okArgs(rider)) {
            problem = refused
        } else {
            note = "Kept."
            await load()
        }
    }

    private func load() async {
        do {
            list = TRHomesToLook(json: try await Backend.shared.call(.tr_homes_to_look, TRHomes.campusArgs(campus)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Roads and addresses

struct TRRoadFilesView: View {
    @State private var home: TRHomes?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    Section {
                        Text("The district's own copy of its roads and address points. Homes are placed and measured here, inside the district's database: no home and no address is sent to a map company.")
                            .font(.footnote)
                    }
                    TRMessages(problem: problem, note: note)
                    files(home.roadMaps, title: "Road map", none: "No road map yet.", home)
                    files(home.addressBooks, title: "Address book", none: "No address book yet.", home)
                    Section {
                        Text("Someone in technology loads these from a computer in the district with the map loader. Its setup code is on the website's Map. Loading changes nothing until a person puts it in use here.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } header: {
                        Text("Loading a new one")
                    }
                    TRSampleSection(sample: home.sample)
                } else {
                    TRWaiting(loading: "Loading roads and addresses", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Roads and addresses")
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

    @ViewBuilder private func files(_ list: [TRRoadFile], title: String, none: String, _ home: TRHomes) -> some View {
        Section {
            ForEach(list) { file in
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.title).fontWeight(.semibold)
                    Text(file.holds).font(.footnote)
                    if let credit = file.credit { Text(credit).font(.footnote).foregroundStyle(.secondary) }
                    Text(file.stateWords).font(.footnote).foregroundStyle(file.inUse ? Color.green : Color.secondary)
                }
                .accessibilityElement(children: .combine)
                if home.canPlace {
                    if file.canBeUsed {
                        Button { form = file.useForm } label: { Label("Put in use", systemImage: "checkmark.circle") }
                    }
                    Button(role: .destructive) { form = file.removeForm } label: { Label("Remove", systemImage: "trash") }
                }
            }
            if list.isEmpty { Text(none).foregroundStyle(.secondary) }
        } header: {
            Text(title)
        }
    }

    private func load() async {
        do {
            home = TRHomes(json: try await Backend.shared.call(.tr_homes, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Turn by turn

struct TRTurnsListView: View {
    @State private var home: TRTurnsHome?
    @State private var problem: String?
    @State private var note: String?
    @State private var working: String?

    var body: some View {
        List {
            GlassRows {
                if let home, home.allowed {
                    content(home)
                } else {
                    TRWaiting(loading: "Loading turn by turn", refused: home == nil ? nil : TROverview.notYours, problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle("Turn by turn")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ home: TRTurnsHome) -> some View {
        Section {
            Text("The way each bus drives its day, from where it is parked and back, turn by turn with the miles. The State's handbook asks a district to keep one for each route. A changed way is written as a new description, and the earlier one is kept.")
                .font(.footnote)
            if !home.hasMap {
                Label("No road map is in use yet. Look under Roads and addresses on the Map.", systemImage: "exclamationmark.circle").foregroundStyle(Color.orange)
            }
        }
        TRMessages(problem: problem, note: note)
        ForEach(home.routes) { route in
            Section {
                HStack(alignment: .firstTextBaseline) {
                    Text(route.line.isEmpty ? "Nothing written yet." : route.line).font(.footnote)
                    Spacer()
                    Text(route.state).font(.footnote).foregroundStyle(trTone(route.tone))
                }
                .accessibilityElement(children: .combine)
                if route.written {
                    NavigationLink {
                        TRTurnsView(route: route.id, version: nil)
                    } label: {
                        Label("Open", systemImage: "arrow.triangle.turn.up.right.diamond")
                    }
                }
                if home.canWrite && home.hasMap && route.canBeWritten {
                    Button {
                        Task { await write(route.id) }
                    } label: {
                        if working == route.id { ProgressView() } else { Label(trPick(route.written, "Write it again", "Write it"), systemImage: "square.and.pencil") }
                    }
                    .disabled(working != nil)
                }
            } header: {
                Text(route.name)
            }
        }
        if home.routes.isEmpty {
            Section { Text("No route is in use yet.").foregroundStyle(.secondary) }
        }
    }

    private func write(_ route: String) async {
        working = route
        defer { working = nil }
        note = nil
        do {
            let reply = try await Backend.shared.call(.tr_write_directions, TRTurnsHome.args(route))
            if let refused = TRForm.refusal(reply) {
                problem = refused
                return
            }
            await load()
            note = TRTurnsHome.wroteWords(reply)
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func load() async {
        do {
            home = TRTurnsHome(json: try await Backend.shared.call(.tr_directions_list, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TRTurnsView: View {
    let route: String
    let version: String?
    @State private var turns: TRTurns?
    @State private var problem: String?
    @State private var note: String?
    @State private var form: TRForm?

    var body: some View {
        List {
            GlassRows {
                if let turns, turns.allowed, turns.id != nil {
                    content(turns)
                } else {
                    TRWaiting(loading: "Loading the description", refused: turns == nil ? nil : "That description could not be opened.", problem: problem)
                }
            }
        }
        .glassList()
        .navigationTitle(turns?.name ?? "Turn by turn")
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

    @ViewBuilder private func content(_ turns: TRTurns) -> some View {
        Section {
            Text(turns.headline).fontWeight(.semibold)
            Text(turns.writtenWords).font(.footnote)
            Label(turns.checkedWords, systemImage: trPick(turns.checkedHow == nil, "exclamationmark.circle", "checkmark.seal"))
                .foregroundStyle(turns.checkedHow == nil ? Color.orange : Color.green)
            ForEach(turns.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle").foregroundStyle(Color.orange)
            }
        } footer: {
            Text("Roads: \(turns.source)")
        }
        TRMessages(problem: problem, note: note)
        let lines = turns.legs.filter { $0.line.count > 1 }
        if !lines.isEmpty {
            Section {
                Map {
                    ForEach(lines) { leg in
                        MapPolyline(coordinates: leg.line.map(\.coordinate)).stroke(Color.blue, lineWidth: 3)
                    }
                    ForEach(lines) { leg in
                        if let start = leg.line.first {
                            Marker(leg.from, monogram: Text("\(leg.id)"), coordinate: start.coordinate).tint(Color.blue)
                        }
                    }
                }
                .frame(height: 300)
                .accessibilityLabel("Map of the way this route drives")
            }
        }
        Section {
            Button { trPrint(turns.paper) } label: { Label("Print", systemImage: "printer") }
            ShareLink(item: turns.paper) { Label("Share", systemImage: "square.and.arrow.up") }
            if turns.mayAccept {
                Button { form = turns.acceptForm } label: { Label("Say it was checked", systemImage: "checkmark.seal") }
            }
        }
        ForEach(turns.legs) { leg in
            Section {
                if let note = leg.note { Label(note, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(Color.orange) }
                ForEach(Array(leg.steps.enumerated()), id: \.offset) { item in
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.element.say)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(item.element.tenths) mi")
                            Text("\(item.element.soFar) so far").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text(leg.title)
            } footer: {
                Text(leg.runWords)
            }
        }
        if !turns.others.isEmpty {
            Section {
                ForEach(turns.others) { other in
                    NavigationLink {
                        TRTurnsView(route: route, version: other.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(other.name)
                            Text(other.line).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Other descriptions of this route")
            }
        }
        Section {
            Text(turns.note).font(.footnote).foregroundStyle(.secondary)
            if let rule = turns.rule { Text(rule).font(.footnote).foregroundStyle(.secondary) }
        }
        TRSampleSection(sample: turns.sample)
    }

    private func load() async {
        do {
            turns = TRTurns(json: try await Backend.shared.call(.tr_directions, TRTurns.args(route: route, version: version)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Prints a description on a printer the phone can see. It names stops and streets, never a student.
@MainActor private func trPrint(_ words: String) {
    let info = UIPrintInfo(dictionary: nil)
    info.outputType = .general
    info.jobName = "K12 Stack"
    let formatter = UISimpleTextPrintFormatter(text: words)
    formatter.font = UIFont.systemFont(ofSize: 12)
    formatter.perPageContentInsets = UIEdgeInsets(top: 72, left: 72, bottom: 72, right: 72)
    let printer = UIPrintInteractionController.shared
    printer.printInfo = info
    printer.printFormatter = formatter
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if UIDevice.current.userInterfaceIdiom == .pad, let window = scenes.compactMap({ $0.keyWindow }).first {
        printer.present(from: CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 1, height: 1), in: window, animated: true, completionHandler: nil)
    } else {
        printer.present(animated: true, completionHandler: nil)
    }
}
