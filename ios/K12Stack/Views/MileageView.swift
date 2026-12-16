import K12StackCore
import SwiftUI
import UIKit

/// The person's mileage: days waiting on them, this month's report, and the way to send it.
struct MileageView: View {
    @Environment(AppModel.self) private var model
    @State private var district: MileageDistrict?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    @State private var confirmSend = false

    private var tracker: MileageTracker { model.mileage }

    var body: some View {
        List { GlassRows {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: tracker.enabled ? (tracker.isDriving ? "car.fill" : "location.fill") : "location.slash")
                        .font(.title2)
                        .foregroundStyle(tracker.enabled ? Color.accentColor : Color.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tracker.enabled ? (tracker.isDriving ? "Measuring a drive now" : "Tracking is on") : "Tracking is off")
                            .font(.headline)
                        Text(tracker.enabled
                             ? "Each evening you approve the day's work miles. The route stays on this phone."
                             : "Turn it on to have the phone measure your work driving.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                NavigationLink("Mileage settings") {
                    MileageSettingsView()
                        .environment(model)
                }
            }

            Section("Days to approve") {
                if tracker.waiting.isEmpty {
                    Text(tracker.enabled ? "No driving is waiting on you." : "Nothing tracked yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(tracker.waiting) { day in
                    NavigationLink(value: Route.mileageDay(day.day)) {
                        DayRow(day: day)
                    }
                }
            }

            if let district {
                Section {
                    if !district.allowed || !district.ready {
                        Label(district.reason ?? "Tracked mileage can't be claimed here yet.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    if let report = district.openReport {
                        LabeledContent("Report", value: report.id)
                        LabeledContent("Month", value: MileageDistrict.monthTitle(report.month))
                        LabeledContent("Days", value: "\(report.days)")
                        LabeledContent("Miles", value: MileageMath.milesText(report.miles))
                        LabeledContent("Amount", value: MileageMath.dollars(report.amount))
                        LabeledContent("Status", value: report.status)
                        if report.isDraft, let sendsOn = report.sendsOn {
                            // Thomas, Dec 15: approving each day on the phone is the sign-off, and the month's report
                            // goes to the supervisor by itself (Core 0232).
                            LabeledContent("Goes for approval", value: MileageMath.dayTitle(sendsOn))
                            Text("Each day you approve is your sign-off. The report goes to your supervisor by itself once the month is over.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if report.canSend {
                                Button {
                                    confirmSend = true
                                } label: {
                                    Label("Send it now instead", systemImage: "paperplane")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .disabled(working)
                            }
                        } else if report.canSend {
                            if report.isReturned {
                                Text("Your supervisor sent this report back. Fix what they asked, then send it again.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Button {
                                confirmSend = true
                            } label: {
                                Label(report.isReturned ? "Send it again" : "Send for approval", systemImage: "paperplane.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(working)
                        }
                    } else if district.allowed {
                        Text("No mileage report is open. Approving a day starts one for its month.")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Your mileage report")
                } footer: {
                    if let rate = district.rate {
                        Text("Your district pays \(MileageMath.dollars(rate)) a mile. Your supervisor approves the report, then Accounts Payable pays it.")
                    }
                }
            } else {
                Section {
                    ProgressView("Asking K12 Stack")
                }
            }

            if !tracker.recentlyApproved.isEmpty {
                Section("Approved") {
                    ForEach(tracker.recentlyApproved.prefix(10)) { day in
                        LabeledContent(MileageMath.dayTitle(day.day), value: "\(MileageMath.milesText(day.sentMiles ?? 0)) miles")
                    }
                }
            }

            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
            if let problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } }
        .glassList()
        .navigationTitle("Mileage")
        .task { district = await model.mileageDistrict() }
        .refreshable { district = await model.mileageDistrict() }
        .confirmationDialog("Send your mileage report?", isPresented: $confirmSend, titleVisibility: .visible) {
            if let report = district?.openReport {
                Button("Send \(report.id) for approval") {
                    Task { await send(report.id) }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let report = district?.openReport {
                Text("\(MileageMath.milesText(report.miles)) miles, \(MileageMath.dollars(report.amount)), goes to your supervisor. Once sent, a day can't be changed unless the report comes back to you.")
            }
        }
    }

    private func send(_ id: String) async {
        working = true
        defer { working = false }
        done = nil
        problem = await model.sendMileageReport(id)
        if problem == nil {
            done = "\(id) is sent to your supervisor."
        }
        district = await model.mileageDistrict()
    }
}

private struct DayRow: View {
    let day: MileageDay

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(MileageMath.dayTitle(day.day))
            Text("\(day.trips.count == 1 ? "1 trip" : "\(day.trips.count) trips"), \(MileageMath.milesText(day.trackedMiles)) miles tracked")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

/// One day on the decision card: what the phone measured, what will be claimed and why, then Approve, Hold or Decline.
/// The trips are listed under it, and a personal trip can be left out before approving.
struct MileageDayView: View {
    @Environment(AppModel.self) private var model
    let day: String

    @State private var district: MileageDistrict?
    @State private var working = false
    @State private var problem: String?
    @State private var done: String?
    /// Kept once loaded, so the card stays after the day is approved or cleared.
    @State private var held: MileageDay?

    private var current: MileageDay? { model.mileage.day(day) ?? held }
    private var today: String { MileageMath.day(Date()) }

    var body: some View {
        List { GlassRows {
            if let done {
                Section {
                    Label(done, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } else if let current, let district {
                Section {
                    DecisionCardView(card: MileageReview.card(for: current, district: district, today: today),
                                     decision: MileageReview.decision(for: current, district: district, today: today),
                                     busy: working) { option, _ in
                        Task { await decide(option, day: current, district: district) }
                    }
                    .id(current.claimedMiles(countsCommute: district.countsCommute))
                    .listRowInsets(EdgeInsets())
                }
            } else if current == nil {
                Section {
                    Text("This day is no longer on your phone.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ProgressView("Running the checks")
                }
            }

            if let current, done == nil {
                Section {
                    ForEach(current.trips) { trip in
                        TripRow(trip: trip, day: current.day, countsCommute: district?.countsCommute ?? false)
                    }
                } header: {
                    Text("Trips")
                } footer: {
                    Text("Turn on Personal for any trip that wasn't for work. It stays on this phone and is not claimed.")
                }
            }

            if let problem {
                Section {
                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        } }
        .glassList()
        .navigationTitle(MileageMath.dayTitle(day))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            held = model.mileage.day(day)
            district = await model.mileageDistrict()
        }
    }

    private func decide(_ option: Decision.Option, day: MileageDay, district: MileageDistrict) async {
        problem = nil
        switch option.choice {
        case .approve:
            working = true
            defer { working = false }
            held = day
            problem = await model.approveMileage(day, district: district)
            if problem == nil {
                withAnimation { done = MileageReview.done(.approve, report: model.mileage.day(day.day)?.report) }
            }
        case .hold:
            withAnimation { done = MileageReview.done(.hold, report: nil) }
        case .decline:
            held = nil
            model.mileage.clear(day.day)
            withAnimation { done = MileageReview.done(.decline, report: nil) }
        }
    }
}

private struct TripRow: View {
    @Environment(AppModel.self) private var model
    let trip: Trip
    let day: String
    let countsCommute: Bool

    /// Home to base, Base to another place: never an address.
    private var route: String {
        "\(trip.from?.label ?? "Another place") to \((trip.to?.label ?? "another place").lowercased())"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(MileageMath.time(trip.start)) to \(MileageMath.time(trip.end))")
                    Text(route)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(MileageMath.milesText(trip.miles)) mi")
                    .monospacedDigit()
                    .strikethrough(trip.leftOut || (trip.isCommute && !countsCommute))
            }
            if trip.isCommute && !countsCommute {
                Text("Commute between home and base. Not claimed under your district's travel policy.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Toggle("Personal", isOn: Binding(get: { trip.leftOut }, set: { model.mileage.setLeftOut($0, trip: trip.id, day: day) }))
                    .font(.subheadline)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Mileage tracking's own settings: on or off, home and base, the reminder time, and deleting what the phone kept.
struct MileageSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDelete = false

    private var tracker: MileageTracker { model.mileage }

    private var reminder: Binding<Date> {
        Binding(get: {
            Calendar.current.date(bySettingHour: tracker.state.reminderMinutes / 60, minute: tracker.state.reminderMinutes % 60, second: 0, of: Date()) ?? Date()
        }, set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            tracker.setReminder(minutes: (parts.hour ?? 17) * 60 + (parts.minute ?? 0))
        })
    }

    var body: some View {
        Form { GlassRows {
            Section {
                Toggle("Track my mileage", isOn: Binding(get: { tracker.enabled }, set: { on in
                    if on {
                        Task { await tracker.turnOn() }
                    } else {
                        tracker.turnOff()
                    }
                }))
                if let note = tracker.permissionNote, tracker.enabled {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                    if let link = URL(string: UIApplication.openSettingsURLString) {
                        Link("Open the Settings app", destination: link)
                    }
                }
                if tracker.enabled, tracker.notificationsAllowed == false {
                    Text("Notifications are off for K12 Stack, so the evening reminder won't show. The day still waits on your Mileage screen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Your choice. Off until you turn it on. While it's on, the phone measures your driving and keeps the trips on this phone. Your district gets only what you approve: the day, the miles and a short description. Never your route, your home or where you went.")
            }

            Section {
                ForEach(MileagePlace.Kind.allCases, id: \.self) { kind in
                    PlaceRow(kind: kind)
                }
                if let problem = tracker.problem {
                    Text(problem)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            } header: {
                Text("Home and base")
            } footer: {
                Text("Stand at the place and tap Use where I am now. Base is the campus or building you report to. Driving straight between home and base is the commute, which your district's travel policy decides about. Kept on this phone only.")
            }

            Section {
                DatePicker("Ask me to approve at", selection: reminder, displayedComponents: .hourAndMinute)
            } footer: {
                Text("If you drive later than this, the reminder comes half an hour after your last trip.")
            }

            Section {
                Button("Delete my trips", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Deletes every trip, home and base from this phone and turns tracking off. Days already approved stay on your mileage report. Signing out or changing district deletes them too.")
            }
        } }
        .glassList()
        .navigationTitle("Mileage")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete your trips?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete my trips", role: .destructive) { tracker.deleteEverything() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Trips not yet approved are gone for good.")
        }
    }
}

private struct PlaceRow: View {
    @Environment(AppModel.self) private var model
    let kind: MileagePlace.Kind

    private var tracker: MileageTracker { model.mileage }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(kind.label)
                    .font(.headline)
                Spacer()
                Text(tracker.state.place(kind) == nil ? "Not set" : "Set")
                    .foregroundStyle(.secondary)
            }
            if tracker.state.place(kind) != nil {
                // No map here on purpose: drawing one would ask Apple's map service for the tiles around this spot.
                Text("Trips start and end within about 650 feet of where you stood when you set it. It stays on this phone.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button {
                    tracker.useCurrentLocation(for: kind)
                } label: {
                    if tracker.locating == kind {
                        ProgressView()
                    } else {
                        Label("Use where I am now", systemImage: "location.fill")
                    }
                }
                .buttonStyle(.bordered)
                .disabled(tracker.locating != nil)
                if tracker.state.place(kind) != nil {
                    Spacer()
                    Button("Clear", role: .destructive) { tracker.clearPlace(kind) }
                        .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
