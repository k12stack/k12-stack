import SwiftUI
import K12StackCore

// Trips and bus incidents on the phone (Transportation 0245, 0246). Transportation puts buses and drivers on a
// requested trip and sees the district's checks before it goes to its approver; a campus files a bus incident in
// Student Records, and the office closes it. Each step runs the stack's own function, which checks again who may.

// MARK: Seating a trip

struct TripScheduleView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: TripSchedule?
    @State private var seats: [TripSchedule.Seat] = []
    @State private var working = false
    @State private var problem: String?
    @State private var saved: String?

    var body: some View {
        Group {
            if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open this trip", systemImage: "bus",
                                       description: Text(card.reason ?? "It may be over or cancelled."))
            } else {
                ProgressView("Reading the trip")
            }
        }
        .glassList()
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: TripSchedule) -> some View {
        List {
            GlassRows {
                Section {
                    if !card.purpose.isEmpty { Text(card.purpose) }
                    LabeledContent("From", value: card.campusName)
                    if let leaves = TransportTimes.shown(card.leavesAt) { LabeledContent("Leaves", value: leaves) }
                    if let back = TransportTimes.shown(card.returnsAt) { LabeledContent("Back", value: back) }
                    LabeledContent("Riding", value: "\(card.students) students, \(card.adults) adults")
                    if card.wheelchair > 0 { LabeledContent("Wheelchair seats", value: "\(card.wheelchair)") }
                    LabeledContent("Asked by", value: card.requestedBy)
                    if let amount = card.estimate {
                        LabeledContent("Estimated cost", value: amount.formatted(.currency(code: "USD")))
                    }
                } header: {
                    Text("\(card.kind) trip to \(card.destination)")
                }
                WhoIsNextSection(next: card.next)
                if !card.checks.isEmpty {
                    Section {
                        ForEach(card.checks) { check in CheckRow(reason: check, settled: true) }
                    } header: {
                        Text("The district's checks")
                    } footer: {
                        if !card.verdict.isEmpty { Text(card.verdict) }
                    }
                }
                if !card.assignedLines.isEmpty {
                    Section("On the trip now") {
                        ForEach(card.assignedLines, id: \.self) { Label($0, systemImage: "bus.fill") }
                    }
                }
                if card.maySchedule {
                    ForEach($seats) { $seat in
                        Section {
                            Picker("Bus", selection: $seat.vehicle) {
                                Text("Pick a bus").tag("")
                                ForEach(card.vehicles) { bus in
                                    Text(bus.note.map { "\(bus.label), \($0.lowercased())" } ?? bus.label).tag(bus.id)
                                }
                            }
                            Picker("Driver", selection: $seat.driver) {
                                Text("No driver yet").tag("")
                                ForEach(card.drivers) { driver in Text(driver.label).tag(driver.id) }
                            }
                            Stepper("Students: \(seat.students)", value: $seat.students, in: 0...200)
                            Stepper("Adults: \(seat.adults)", value: $seat.adults, in: 0...200)
                            if seats.count > 1 {
                                Button("Take this bus off", role: .destructive) {
                                    seats.removeAll { $0.id == seat.id }
                                }
                            }
                        } header: {
                            Text("Bus \((seats.firstIndex { $0.id == seat.id } ?? 0) + 1)")
                        }
                    }
                    Section {
                        Button {
                            withAnimation { seats.append(TripSchedule.Seat()) }
                        } label: {
                            Label("Add another bus", systemImage: "plus.circle")
                        }
                        Button {
                            Task { await save(card) }
                        } label: {
                            if working { ProgressView() } else { Label("Put them on the trip", systemImage: "checkmark.circle") }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(working)
                    } footer: {
                        if let rule = card.rule { Text(rule) }
                    }
                }
                if let saved {
                    Section {
                        Label(saved, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: saved)
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private func load() async {
        do {
            let next = TripSchedule(json: try await Backend.shared.call(.tr_trip, TripSchedule.cardArgs(id)))
            card = next
            if seats.isEmpty || saved != nil { seats = next.startingSeats }
        } catch {
            card = TripSchedule(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    private func save(_ card: TripSchedule) async {
        if let first = card.problem(seats) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.tr_assign_trip, TripSchedule.assignArgs(id, seats: seats))
        if problem == nil {
            withAnimation { saved = String(localized: "Saved. The checks below are the district's, read again just now.") }
            await load()
        }
    }
}

// MARK: A bus incident

struct BusIncidentView: View {
    @Environment(AppModel.self) private var model
    let id: String

    @State private var card: BusIncident?
    @State private var behavior = ""
    @State private var note = ""
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?

    var body: some View {
        Group {
            if let done {
                List {
                    Section {
                        Label(done, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: done)
                    }
                }
            } else if let card, card.allowed {
                form(card)
            } else if let card {
                ContentUnavailableView("Can't open this incident", systemImage: "bus",
                                       description: Text(card.reason ?? "It may already be filed."))
            } else {
                ProgressView("Reading the incident")
            }
        }
        .glassList()
        .navigationTitle(card?.number ?? String(localized: "Bus incident"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @ViewBuilder private func form(_ card: BusIncident) -> some View {
        List {
            GlassRows {
                Section {
                    Text(card.what)
                    if let when = TransportTimes.shown(card.at) { LabeledContent("When", value: when) }
                    if let bus = card.bus { LabeledContent("Bus", value: bus) }
                    if let run = card.run { LabeledContent("Route", value: run) }
                    if let place = card.place { LabeledContent("Where", value: place) }
                    LabeledContent("Reported by", value: card.reportedBy)
                    LabeledContent("Status", value: card.status)
                } header: {
                    Text(card.kind)
                }
                if !card.students.isEmpty {
                    Section("Students") {
                        ForEach(card.students, id: \.self) { Label($0, systemImage: "person") }
                    }
                    // Student names stay off the app switcher's snapshot.
                    .privacySensitive()
                }
                if let next = card.next { WhoIsNextSection(next: next) }
                if !card.referrals.isEmpty {
                    Section("Campuses") {
                        ForEach(card.referrals) { referral in
                            LabeledContent(referral.campusName, value: Self.filedLine(referral))
                        }
                    }
                }
                if card.mayFile {
                    Section {
                        Picker("Behavior", selection: $behavior) {
                            Text("Pick one").tag("")
                            ForEach(card.behaviors) { Text($0.label).tag($0.code) }
                        }
                        Button {
                            Task { await file() }
                        } label: {
                            if working { ProgressView() } else { Label("File it in Student Records", systemImage: "tray.and.arrow.down") }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(working || behavior.isEmpty)
                    } footer: {
                        Text("It is filed at your campus for the students enrolled there, with the bus and where it happened.")
                    }
                }
                if card.mayClose {
                    Section {
                        TextField("Why it is closed", text: $note, axis: .vertical)
                            .lineLimit(2...5)
                        Button {
                            Task { await close() }
                        } label: {
                            Label("Close the incident", systemImage: "checkmark.seal")
                        }
                        .disabled(working)
                    } footer: {
                        Text("Someone may read this note later, so say what was done.")
                    }
                }
                if let problem {
                    Section {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }

    private static func filedLine(_ referral: BusIncident.Referral) -> String {
        guard referral.filed else { return String(localized: "Not filed yet") }
        if let who = referral.filedBy { return String(localized: "Filed by \(who)") }
        return String(localized: "Filed")
    }

    private func load() async {
        do {
            card = BusIncident(json: try await Backend.shared.call(.tr_incident, BusIncident.cardArgs(id)))
        } catch {
            card = BusIncident(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    private func file() async {
        working = true
        defer { working = false }
        problem = await model.act(.tr_file_referral, BusIncident.fileArgs(id, behavior: behavior))
        if problem == nil {
            withAnimation { done = String(localized: "Filed in Student Records. The Transportation office sees it's done.") }
        }
    }

    private func close() async {
        if let first = BusIncident.closeProblem(note) {
            problem = first
            return
        }
        working = true
        defer { working = false }
        problem = await model.act(.tr_close_incident, BusIncident.closeArgs(id, note: note))
        if problem == nil {
            withAnimation { done = String(localized: "Closed, with your note.") }
        }
    }
}
