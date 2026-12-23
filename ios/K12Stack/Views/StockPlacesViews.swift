import K12StackCore
import SwiftUI

// Parts in more than one place on the phone (0360): the warehouse, a campus stockroom, a truck. Staff move parts and
// count them; a count that differs waits for a second person, as on the website.

struct StockPlacesView: View {
    @State private var board: StockPlaces.Board?
    @State private var problem: String?
    @State private var result: (ok: Bool, words: String)?
    @State private var moving = false
    @State private var adding = false
    @State private var editing: StockPlaces.Place?
    @State private var counting: StockPlaces.Place?
    @State private var sendingBack: StockPlaces.Count?
    @State private var why = ""

    var body: some View {
        List {
            GlassRows {
                if let result {
                    Section { WorkResultRow(result: result) }
                }
                if let board, board.allowed {
                    content(board)
                } else if let board {
                    Section { Text(board.reason ?? "Parts are for Maintenance staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Loading parts") }
                }
            }
        }
        .glassList()
        .navigationTitle("Places, moves and counts")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $moving) {
            NavigationStack {
                if let board { MovePartsForm(board: board) { done in finish(done); moving = false } }
            }
        }
        .sheet(item: $counting) { place in
            NavigationStack {
                CountPlaceForm(place: place) { done in finish(done); counting = nil }
            }
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                if let board { StockPlaceForm(place: nil, team: board.team, campuses: board.campuses) { done in finish(done); adding = false } }
            }
        }
        .sheet(item: $editing) { place in
            NavigationStack {
                StockPlaceForm(place: place, team: board?.team ?? [], campuses: board?.campuses ?? []) { done in finish(done); editing = nil }
            }
        }
        .alert("Send the count back", isPresented: Binding(get: { sendingBack != nil }, set: { if !$0 { sendingBack = nil } })) {
            TextField("Why", text: $why)
            Button("Send back") {
                if let count = sendingBack { decide(count, approve: false) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func finish(_ done: (ok: Bool, words: String)) {
        result = done
        Task { await load() }
    }

    @ViewBuilder private func content(_ b: StockPlaces.Board) -> some View {
        Section {
            if b.mayMove {
                Button { moving = true } label: { Label("Move parts", systemImage: "arrow.left.arrow.right") }
            }
            if b.mayManage {
                Button { adding = true } label: { Label("Add a place", systemImage: "plus.circle") }
            }
        }
        if !b.waiting.isEmpty {
            Section {
                ForEach(b.waiting) { count in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(count.place), counted by \(count.by)")
                        ForEach(count.differences, id: \.self) { line in
                            Text(line).font(.footnote)
                        }
                        if count.mayDecide {
                            HStack {
                                Button("Approve") { decide(count, approve: true) }
                                Spacer()
                                Button("Send back") {
                                    why = ""
                                    sendingBack = count
                                }
                            }
                            .buttonStyle(.borderless)
                        } else {
                            Text("Waiting for someone who did not count it.").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Counts waiting")
            }
        }
        ForEach(b.places) { place in
            Section {
                Text(place.words).font(.footnote).foregroundStyle(.secondary)
                ForEach(b.at(place.id)) { line in
                    LabeledContent(line.name, value: MaintenanceScreens.quantity(line.onHand))
                        .foregroundStyle(line.low ? Color.red : Color.primary)
                }
                if b.mayCount, place.parts > 0 {
                    Button("Count this place") { counting = place }
                }
                if b.mayManage, place.kind != "Warehouse" {
                    Button("Change this place") { editing = place }
                }
            } header: {
                Text(place.name)
            } footer: {
                Text("Last counted: \(MaintenanceScreens.dayWords(place.countedAt))")
            }
        }
        Section {
            if b.moves.isEmpty { Text("Nothing has moved yet.").foregroundStyle(.secondary) }
            ForEach(b.moves) { move in
                VStack(alignment: .leading, spacing: 2) {
                    Text(move.words)
                    Text(move.who).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Moves")
        }
    }

    private func decide(_ count: StockPlaces.Count, approve: Bool) {
        let args = StockPlaces.decideArgs(count.id, approve: approve, why: why)
        Task {
            result = await sendDistrictWork(.decide_stock_count, args, said: approve ? "Approved. The stock is corrected." : "Sent back.")
            sendingBack = nil
            await load()
        }
    }

    private func load() async {
        do {
            board = StockPlaces.Board(json: try await Backend.shared.call(.stock_app, StockPlaces.boardArgs(nil)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Parts to move, a number beside each.
private struct MovePartsForm: View {
    let board: StockPlaces.Board
    let onDone: @MainActor ((ok: Bool, words: String)) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var from = ""
    @State private var to = ""
    @State private var boxes: [String: String] = [:]
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                Picker("From", selection: $from) {
                    Text("Choose a place").tag("")
                    ForEach(board.places.filter { $0.active && $0.parts > 0 }) { place in Text(place.name).tag(place.id) }
                }
                Picker("To", selection: $to) {
                    Text("Choose a place").tag("")
                    ForEach(board.places.filter { $0.active && $0.id != from }) { place in Text(place.name).tag(place.id) }
                }
            }
            Section {
                ForEach(board.at(from)) { line in
                    PartBox(name: line.name, detail: "\(MaintenanceScreens.quantity(line.onHand)) on hand", item: line.item, boxes: $boxes)
                }
                TextField("Note (optional)", text: $note)
            } header: {
                Text("How many of each")
            }
            if let problem { Section { Text(problem).foregroundStyle(Color.orange) } }
            Section {
                Button("Move them") { Task { await send() } }
                    .disabled(working || args == nil)
            }
        }
        .onChange(of: from) { boxes = [:] }
        .navigationTitle("Move parts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }

    private var args: JSONValue? { StockPlaces.moveArgs(from: from, to: to, boxes: boxes, note: note) }

    private func send() async {
        working = true
        defer { working = false }
        let done = await sendDistrictWork(.move_parts, args, said: "Moved.")
        if done.ok { onDone(done) } else { problem = done.words }
    }
}

private struct PartBox: View {
    let name: String
    let detail: String
    let item: String
    @Binding var boxes: [String: String]

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(name)
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            TextField("0", text: Binding(get: { boxes[item] ?? "" }, set: { boxes[item] = $0 }))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 80)
                .accessibilityLabel("Number of \(name)")
        }
    }
}

private struct CountPlaceForm: View {
    let place: StockPlaces.Place
    let onDone: @MainActor ((ok: Bool, words: String)) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var lines: [StockPlaces.Line] = []
    @State private var boxes: [String: String] = [:]
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                ForEach(lines) { line in
                    PartBox(name: line.name, detail: "\(MaintenanceScreens.quantity(line.onHand)) on record", item: line.item, boxes: $boxes)
                }
                TextField("Note (optional)", text: $note)
            } header: {
                Text("What you counted")
            } footer: {
                Text("Leave a part blank if you did not count it. If anything differs, a second person looks before the stock changes.")
            }
            if let problem { Section { Text(problem).foregroundStyle(Color.orange) } }
            Section {
                Button("Send the count") { Task { await send() } }
                    .disabled(working || args == nil)
            }
        }
        .navigationTitle("Count \(place.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .task { await load() }
    }

    private var args: JSONValue? { StockPlaces.countArgs(place: place.id, boxes: boxes, note: note) }

    private func load() async {
        do {
            lines = StockPlaces.Board(json: try await Backend.shared.call(.stock_app, StockPlaces.boardArgs(place.id))).stock
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        guard let args else { return }
        working = true
        defer { working = false }
        do {
            let done = StockPlaces.countSaid(try await Backend.shared.call(.record_stock_count, args))
            if done.ok { onDone(done) } else { problem = done.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct StockPlaceForm: View {
    let place: StockPlaces.Place?
    let team: [DistrictWork.Person]
    let campuses: [DistrictWork.Choice]
    let onDone: @MainActor ((ok: Bool, words: String)) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var key: String
    @State private var name: String
    @State private var kind: String
    @State private var campus: String
    @State private var holder: String
    @State private var active: Bool
    @State private var working = false
    @State private var problem: String?

    init(place: StockPlaces.Place?, team: [DistrictWork.Person], campuses: [DistrictWork.Choice], onDone: @escaping @MainActor ((ok: Bool, words: String)) -> Void) {
        self.place = place
        self.team = team
        self.campuses = campuses
        self.onDone = onDone
        _key = State(initialValue: place?.id ?? "")
        _name = State(initialValue: place?.name ?? "")
        _kind = State(initialValue: place?.kind ?? "Truck")
        _campus = State(initialValue: place?.campusKey ?? "")
        _holder = State(initialValue: place?.holder ?? "")
        _active = State(initialValue: place?.active ?? true)
    }

    var body: some View {
        Form {
            Section {
                if place == nil {
                    TextField("Short code, like TRUCK-12", text: $key)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                }
                TextField("Name", text: $name)
                Picker("Kind", selection: $kind) {
                    ForEach(["Truck", "Stockroom", "Warehouse"], id: \.self) { value in Text(value).tag(value) }
                }
                if kind == "Stockroom" {
                    Picker("Campus", selection: $campus) {
                        Text("None").tag("")
                        ForEach(campuses) { choice in Text(choice.name).tag(choice.id) }
                    }
                }
                Picker("Who answers for it", selection: $holder) {
                    Text("No one").tag("")
                    ForEach(team) { member in Text(member.name).tag(member.id) }
                }
                if place != nil { Toggle("In use", isOn: $active) }
            }
            if let problem { Section { Text(problem).foregroundStyle(Color.orange) } }
            Section {
                Button("Save") { Task { await send() } }
                    .disabled(working || args == nil)
            }
        }
        .navigationTitle(place?.name ?? "Add a place")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
    }

    private var args: JSONValue? { StockPlaces.placeArgs(key: key, name: name, kind: kind, campus: campus, holder: holder, active: active) }

    private func send() async {
        working = true
        defer { working = false }
        let done = await sendDistrictWork(.save_stock_place, args, said: "Saved.")
        if done.ok { onDone(done) } else { problem = done.words }
    }
}
