import K12StackCore
import SwiftUI
import UIKit

// The Facility Rental Stack's website screens on the phone (0283), each rebuilt for the phone: Overview, Requests,
// Calendar, Payments, Organizations, Venues and Blackouts for district staff, and Book a venue and My bookings for a
// person signed in for a rental group. Every read is one server function that returns only what the person sees on the
// website, and every change is the website's own function, which checks again who may. A payment recorded here is
// money coming in; nothing on these screens sends money out.

private func rentalStatusColor(_ status: String) -> Color {
    switch status {
    case "Approved", "Verified", "Completed": return Color.green
    case "Requested", "Pending": return Color.orange
    case "Denied", "Cancelled", "Suspended": return Color.red
    default: return Color.secondary
    }
}

private func rentalToneColor(_ tone: String) -> Color {
    switch tone {
    case "bad": return Color.red
    case "warn": return Color.orange
    default: return Color.green
    }
}

/// What a screen is for, said once at the top.
private struct RentalsPurpose: View {
    let text: String

    var body: some View {
        Section {
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct RentalsProblem: View {
    let text: String

    var body: some View {
        Section { Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
    }
}

private struct RentalsDone: View {
    let text: String

    var body: some View {
        Section { Label(text, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
    }
}

private struct RentalsRefused: View {
    let text: String

    var body: some View {
        Section { Text(text).foregroundStyle(.secondary) }
    }
}

// MARK: - Overview (Dashboard)

struct RentalsOverviewView: View {
    @State private var overview: RentalsScreens.Overview?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let overview, overview.allowed {
                    content(overview)
                } else if let overview {
                    RentalsRefused(text: overview.reason ?? "The rentals overview is for Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading rentals") }
                }
            }
        }
        .glassList()
        .navigationTitle("Rentals overview")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ o: RentalsScreens.Overview) -> some View {
        Section {
            Text(o.headline).font(.headline)
            Text(RentalsScreens.policyNote).font(.footnote).foregroundStyle(.secondary)
        }
        Section {
            NavigationLink {
                RentalsRequestsView()
            } label: {
                LabeledContent("Waiting for a decision", value: "\(o.waiting)")
                    .foregroundStyle(o.waiting > 0 ? Color.orange : Color.primary)
            }
            LabeledContent("Upcoming approved", value: "\(o.upcoming)")
            NavigationLink {
                RentalsCloseoutsView()
            } label: {
                LabeledContent("Over, to close out", value: "\(o.toClose)")
                    .foregroundStyle(o.toClose > 0 ? Color.orange : Color.primary)
            }
            LabeledContent("Billed (approved)", value: RentalsScreens.money(o.billed))
            NavigationLink {
                RentalsPaymentsView()
            } label: {
                LabeledContent("Balance due", value: RentalsScreens.money(o.balanceDue))
                    .foregroundStyle(o.owing > 0 ? Color.orange : Color.primary)
            }
            LabeledContent("Fees waived", value: RentalsScreens.money(o.waived))
            NavigationLink {
                RentalsOrganizationsView()
            } label: {
                LabeledContent("Organizations pending", value: "\(o.orgsPending)")
            }
        } footer: {
            Text("Fees are waived only with a public purpose on record. Tap a line to open the list behind it.")
        }
        Section {
            if o.next.isEmpty {
                Text("Nothing approved is coming up.").foregroundStyle(.secondary)
            }
            ForEach(o.next) { request in
                NavigationLink {
                    RentalRequestDetailView(request: request, canDecide: o.canDecide, canWaive: false) {}
                } label: {
                    RentalRequestRow(request: request)
                }
            }
        } header: {
            Text("Next up")
        }
        if !o.revenue.isEmpty {
            Section {
                ForEach(o.revenue) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(RentalsScreens.place(row.venue, row.campus)).fontWeight(.medium)
                            Spacer()
                            Text(RentalsScreens.money(row.billed))
                        }
                        Text(revenueLine(row)).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                ShareListButton(stack: "facility_rentals", screen: "Overview", records: ListDownload.records(o.revenue))
            } header: {
                Text("Revenue by venue")
            }
        }
    }

    private func revenueLine(_ row: RentalsScreens.Revenue) -> String {
        let hours = RentalsScreens.amountText(row.hours)
        return "\(row.monthWords) · \(RentalsScreens.count(row.bookings, "booking", "bookings")) · \(hours) hours"
    }

    private func load() async {
        do {
            overview = RentalsScreens.Overview(json: try await Backend.shared.call(.rentals_app_overview, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Requests (List and detail, with the decision card)

struct RentalsRequestsView: View {
    @State private var status = "Requested"
    @State private var list: RentalsScreens.Requests?
    @State private var problem: String?
    @State private var booking = false
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let list, list.allowed {
                    content(list)
                } else if let list {
                    RentalsRefused(text: list.reason ?? "Booking requests are for Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading requests") }
                }
            }
        }
        .glassList()
        .navigationTitle("Booking requests")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if list?.canBook == true {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        booking = true
                    } label: {
                        Label("New booking", systemImage: "plus")
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .onChange(of: status) { Task { await load() } }
        .sheet(isPresented: $booking) {
            NavigationStack {
                RentalBookingForm(staff: true, orgs: list?.orgs ?? [], venues: list?.venues ?? [], layouts: list?.layouts ?? RentalsScreens.layouts,
                                  renterOrg: "", noticeDays: 0) {
                    booking = false
                    note = "The booking was requested. It waits in Requested for a decision."
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ list: RentalsScreens.Requests) -> some View {
        RentalsPurpose(text: purposeWords(list))
        Section {
            Picker("Show", selection: $status) {
                ForEach(RentalsScreens.statuses, id: \.self) { s in
                    Text(list.label(s)).tag(s)
                }
            }
            .pickerStyle(.menu)
        }
        if let note {
            RentalsDone(text: note)
        }
        if list.staff {
            Section {
                NavigationLink {
                    RentalsCloseoutsView()
                } label: {
                    Label("Close out events that are over", systemImage: "checklist")
                }
            }
        }
        Section {
            if list.requests.isEmpty {
                Text(list.emptyWords).foregroundStyle(.secondary)
            }
            ForEach(list.requests) { request in
                NavigationLink {
                    RentalRequestDetailView(request: request, canDecide: list.canDecide, canWaive: list.canWaive) {
                        Task { await load() }
                    }
                } label: {
                    RentalRequestRow(request: request)
                }
            }
        } footer: {
            if !list.requests.isEmpty {
                Text("Open a request to see the checks and decide it. Newest first.")
            }
        }
    }

    private func purposeWords(_ list: RentalsScreens.Requests) -> String {
        if !list.staff { return "The bookings you made for a group. Facility Rentals decides them." }
        if list.canDecide {
            return "Approve, deny with a reason the renter sees, or waive fees for a public purpose. Approval checks insurance against the event date and blocks double-booking."
        }
        return "Every booking request. A Facility Rentals Specialist or above approves or denies them."
    }

    private func load() async {
        do {
            list = RentalsScreens.Requests(json: try await Backend.shared.call(.rentals_app_requests, RentalsScreens.requestsArgs(status)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalRequestRow: View {
    let request: RentalsScreens.Request

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(request.event).fontWeight(.semibold)
                Spacer()
                Text(request.status)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(rentalStatusColor(request.status))
            }
            Text(request.orgName).font(.footnote)
            Text(request.placeWords).font(.footnote).foregroundStyle(.secondary)
            Text(line).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var line: String { "\(request.slot.when) · \(request.totalWords)" }
}

private struct RentalRequestDetailView: View {
    let canDecide: Bool
    let canWaive: Bool
    let changed: () -> Void
    @State private var request: RentalsScreens.Request
    @State private var working = false
    @State private var note: String?
    @State private var problem: String?
    @State private var waiving = false

    init(request: RentalsScreens.Request, canDecide: Bool, canWaive: Bool, changed: @escaping () -> Void) {
        _request = State(initialValue: request)
        self.canDecide = canDecide
        self.canWaive = canWaive
        self.changed = changed
    }

    var body: some View {
        List {
            GlassRows {
                Section {
                    Label(request.nextWords, systemImage: "arrow.forward.circle")
                        .foregroundStyle(rentalStatusColor(request.status))
                    if let reason = request.statusReason {
                        LabeledContent("Reason", value: reason)
                    }
                    if let told = request.toldWords {
                        Label(told, systemImage: "envelope")
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Where it stands")
                }
                if let note {
                    RentalsDone(text: note)
                }
                if let problem {
                    RentalsProblem(text: problem)
                }
                if request.status == "Requested" {
                    Section {
                        DecisionCardView(card: request.card(), decision: request.decision(canDecide: canDecide), busy: working) { option, reason in
                            Task { await decide(option, reason) }
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } footer: {
                        if !canDecide {
                            Text("A Facility Rentals Specialist or above decides this request.")
                        }
                    }
                }
                Section {
                    LabeledContent("Renter", value: request.orgName)
                    LabeledContent("Rate class", value: request.rateClass)
                    LabeledContent("Where", value: request.placeWords)
                    LabeledContent("When", value: request.slot.when)
                    LabeledContent("Size", value: request.sizeWords)
                    if let description = request.description {
                        Text(description).font(.footnote)
                    }
                } header: {
                    Text("The booking")
                }
                Section {
                    LabeledContent("Rent", value: RentalsScreens.money(request.rent))
                    LabeledContent("Custodial", value: RentalsScreens.money(request.custodial))
                    LabeledContent("Deposit", value: RentalsScreens.money(request.deposit))
                    LabeledContent("Total", value: RentalsScreens.money(request.total))
                    if request.waived > 0 {
                        LabeledContent("Waived", value: RentalsScreens.money(request.waived))
                        if let why = request.waiverReason {
                            Text("Public purpose: \(why)").font(.footnote)
                        }
                    }
                    if request.status == "Approved" {
                        LabeledContent("Paid", value: RentalsScreens.money(request.paid))
                        LabeledContent("Balance", value: RentalsScreens.money(request.balance))
                    }
                    if request.mayWaive && canWaive && request.waived == 0 {
                        Button {
                            waiving = true
                        } label: {
                            Label("Waive fees", systemImage: "hand.raised")
                        }
                    }
                } header: {
                    Text("Money")
                } footer: {
                    if request.mayWaive {
                        Text(RentalsScreens.waiverRule)
                    }
                }
                if request.status == "Approved" {
                    Section {
                        Text("The renter signs the facility use agreement before the event. Sending it for signature is done from Requests on the website for now.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(request.id)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $waiving) {
            NavigationStack {
                RentalWaiveForm(request: request) { words in
                    waiving = false
                    note = words
                    changed()
                }
            }
        }
    }

    private func decide(_ option: Decision.Option, _ reason: String) async {
        problem = nil
        switch option.choice {
        case .hold:
            note = "Left waiting. Nothing changed, and the renter was not told."
            return
        case .approve:
            await send(.approve_reservation, RentalsScreens.idArgs(request.id), done: "Approved. Maintenance has the setup work order.", status: "Approved", reason: nil)
        case .decline:
            guard let args = RentalsScreens.denyArgs(request.id, reason: reason) else {
                problem = "Write the reason the renter will read."
                return
            }
            await send(.deny_reservation, args, done: "Denied. The renter sees your reason.", status: "Denied", reason: reason)
        }
    }

    private func send(_ call: ServerCall, _ args: JSONValue, done: String, status: String, reason: String?) async {
        working = true
        defer { working = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(call, args), done: done)
            if result.ok {
                request.status = status
                if let reason { request.statusReason = reason }
                request.checks = nil
                request.toldWords = nil
                note = result.words
                changed()
            } else {
                problem = result.words
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalWaiveForm: View {
    let request: RentalsScreens.Request
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var amount: String
    @State private var purpose = ""
    @State private var problem: String?
    @State private var saving = false

    init(request: RentalsScreens.Request, done: @escaping (String) -> Void) {
        self.request = request
        self.done = done
        _amount = State(initialValue: RentalsScreens.amountText(request.maxWaive))
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Amount") {
                    TextField("Up to \(RentalsScreens.money(request.maxWaive))", text: $amount)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                TextField("Public purpose, such as a free public concert for district families", text: $purpose, axis: .vertical)
                    .lineLimit(2...4)
            } header: {
                Text(request.event)
            } footer: {
                Text(RentalsScreens.waiverRule)
            }
            if let problem {
                RentalsProblem(text: problem)
            } else if let missing = RentalsScreens.waiveProblem(request, amount: amount, purpose: purpose) {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle("Waive fees")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Waive") { Task { await save() } }
                    .disabled(saving || RentalsScreens.waiveArgs(request, amount: amount, purpose: purpose) == nil)
            }
        }
    }

    private func save() async {
        guard let args = RentalsScreens.waiveArgs(request, amount: amount, purpose: purpose) else { return }
        saving = true
        defer { saving = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(.waive_rental_fee, args),
                                                done: "Waiver recorded with its public purpose.")
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Booking (staff on Requests, the renter on Book a venue)

private struct RentalBookingForm: View {
    let staff: Bool
    let orgs: [RentalsScreens.OrgChoice]
    let venues: [RentalsScreens.VenueChoice]
    let layouts: [String]
    let renterOrg: String
    let done: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RentalsScreens.BookingDraft
    @State private var problem: String?
    @State private var saving = false
    @State private var result: [RentalsScreens.BookedDate]?

    init(staff: Bool, orgs: [RentalsScreens.OrgChoice], venues: [RentalsScreens.VenueChoice], layouts: [String],
         renterOrg: String, noticeDays: Int, venue: String = "", done: @escaping () -> Void) {
        self.staff = staff
        self.orgs = orgs
        self.venues = venues
        self.layouts = layouts
        self.renterOrg = renterOrg
        self.done = done
        var first = RentalsScreens.BookingDraft(staff: staff, noticeDays: noticeDays)
        first.venue = venue
        _draft = State(initialValue: first)
    }

    var body: some View {
        Form {
            if let result {
                Section {
                    Text(RentalsScreens.bookedWords(result))
                } header: {
                    Text("Request sent")
                }
                Section {
                    ForEach(result) { date in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(GameTickets.whenWords(date.starts)).fontWeight(.medium)
                            Text(dateLine(date))
                                .font(.footnote)
                                .foregroundStyle(date.created ? Color.green : Color.red)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } else {
                form
            }
        }
        .glassList()
        .navigationTitle(staff ? "New booking" : "Request a booking")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if result == nil {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Request") { Task { await save() } }
                        .disabled(saving || draft.args(staff: staff) == nil)
                }
            } else {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { done() } }
            }
        }
    }

    @ViewBuilder private var form: some View {
        Section {
            if staff {
                Picker("Organization", selection: $draft.org) {
                    Text("Choose").tag("")
                    ForEach(orgs) { org in
                        Text(org.label).tag(org.id)
                    }
                }
            }
            Picker("Venue", selection: $draft.venue) {
                Text("Choose").tag("")
                ForEach(venues) { venue in
                    Text(venue.label).tag(venue.id)
                }
            }
            TextField("Event, such as U12 practice", text: $draft.event)
            LabeledContent("Expected attendance") {
                TextField("How many", text: $draft.attendance)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
            }
        }
        Section {
            DatePicker("Starts", selection: $draft.starts, in: Date()..., displayedComponents: [.date, .hourAndMinute])
            Stepper(value: $draft.hours, in: 1...16) {
                Text(RentalsScreens.count(draft.hours, "hour", "hours"))
            }
            Picker("Layout", selection: $draft.layout) {
                ForEach(layouts, id: \.self) { layout in
                    Text(layout).tag(layout)
                }
            }
        }
        Section {
            Picker("Repeat", selection: $draft.repeating) {
                ForEach(RentalsScreens.repeats, id: \.value) { choice in
                    Text(choice.label).tag(choice.value)
                }
            }
            if draft.repeating != "once" {
                Stepper(value: $draft.times, in: 1...52) {
                    Text(RentalsScreens.count(draft.times, "time", "times"))
                }
            }
        } footer: {
            Text(footerWords)
        }
        if let problem {
            RentalsProblem(text: problem)
        } else if let missing = draft.problem(staff: staff) {
            Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private var footerWords: String {
        staff
            ? "Staff can book for a registered organization; the district's notice rule doesn't apply to staff. Each date is checked on its own."
            : "Requests need advance notice. The quote is the district's published rate for your rate class. Each date is checked on its own."
    }

    private func dateLine(_ date: RentalsScreens.BookedDate) -> String {
        if date.created {
            let total = date.total.map { RentalsScreens.money($0) } ?? ""
            return total.isEmpty ? "Requested" : "Requested · \(total)"
        }
        return "Not booked: \(date.reason ?? "the date can't be booked")"
    }

    private func save() async {
        guard let args = draft.args(staff: staff) else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.request_reservation, args)
            let answer = RentalsScreens.booked(reply)
            if answer.allowed {
                result = answer.dates
            } else {
                problem = answer.reason ?? "The booking was not requested."
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Calendar

struct RentalsCalendarView: View {
    @State private var agenda: RentalsScreens.Agenda?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let agenda, agenda.allowed {
                    RentalsPurpose(text: "Approved and requested bookings, and the district's blackout dates, by day.")
                    if agenda.days.isEmpty {
                        Section { Text("Nothing on the calendar.").foregroundStyle(.secondary) }
                    }
                    ForEach(agenda.days) { day in
                        Section {
                            ForEach(day.items) { item in
                                RentalCalendarRow(item: item)
                            }
                        } header: {
                            Text(day.words)
                        }
                    }
                } else if let agenda {
                    RentalsRefused(text: agenda.reason ?? "The rentals calendar is for Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading the calendar") }
                }
            }
        }
        .glassList()
        .navigationTitle("Rentals calendar")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        do {
            agenda = RentalsScreens.Agenda(json: try await Backend.shared.call(.rentals_app_calendar, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalCalendarRow: View {
    let item: RentalsScreens.CalendarItem

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(item.timeWords)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                if item.isBlackout {
                    Label(item.title, systemImage: "nosign").fontWeight(.medium).foregroundStyle(Color.red)
                } else {
                    HStack(alignment: .firstTextBaseline) {
                        Text(item.title).fontWeight(.medium)
                        Spacer()
                        Text(item.status).font(.caption.weight(.semibold)).foregroundStyle(rentalStatusColor(item.status))
                    }
                }
                Text(item.detailWords).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Payments (read, and record money coming in)

struct RentalsPaymentsView: View {
    @State private var payments: RentalsScreens.Payments?
    @State private var problem: String?
    @State private var paying: RentalsScreens.Request?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let payments, payments.allowed {
                    content(payments)
                } else if let payments {
                    RentalsRefused(text: payments.reason ?? "Rental payments are for Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading payments") }
                }
            }
        }
        .glassList()
        .navigationTitle("Rental payments")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $paying) { request in
            NavigationStack {
                RentalPaymentForm(request: request, methods: payments?.methods ?? RentalsScreens.methods) { words in
                    paying = nil
                    note = words
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ p: RentalsScreens.Payments) -> some View {
        RentalsPurpose(text: "Balances on approved bookings, and payments received. \(RentalsScreens.paymentNote)")
        if let note {
            RentalsDone(text: note)
        }
        Section {
            if p.due.isEmpty {
                Text("Nothing is owed.").foregroundStyle(.secondary)
            }
            ForEach(p.due) { request in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(request.event).fontWeight(.semibold)
                        Spacer()
                        Text(RentalsScreens.money(request.balance)).fontWeight(.semibold)
                    }
                    Text("\(request.orgName) · \(request.slot.when)").font(.footnote).foregroundStyle(.secondary)
                    Text(dueLine(request)).font(.footnote).foregroundStyle(.secondary)
                    if p.canRecord {
                        Button {
                            paying = request
                        } label: {
                            Label("Record a payment", systemImage: "plus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            Text("Balance due")
        } footer: {
            if !p.due.isEmpty {
                Text("\(RentalsScreens.money(p.dueTotal)) owed in all. Recording a payment posts the revenue to Finance.")
            }
        }
        Section {
            if p.received.isEmpty {
                Text("No payments yet.").foregroundStyle(.secondary)
            }
            ForEach(p.received) { payment in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(payment.event).fontWeight(.medium)
                        Spacer()
                        Text(RentalsScreens.money(payment.amount))
                    }
                    Text(receivedLine(payment)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Received")
        }
    }

    private func dueLine(_ request: RentalsScreens.Request) -> String {
        "\(request.id) · due \(RentalsScreens.money(request.total - request.waived)), paid \(RentalsScreens.money(request.paid))"
    }

    private func receivedLine(_ payment: RentalsScreens.Payment) -> String {
        var parts = [payment.receivedWords, payment.reservation, payment.method]
        if let reference = payment.reference { parts.append(reference) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func load() async {
        do {
            payments = RentalsScreens.Payments(json: try await Backend.shared.call(.rentals_app_payments, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalPaymentForm: View {
    let request: RentalsScreens.Request
    let methods: [String]
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var amount: String
    @State private var method = "Check"
    @State private var reference = ""
    @State private var problem: String?
    @State private var saving = false

    init(request: RentalsScreens.Request, methods: [String], done: @escaping (String) -> Void) {
        self.request = request
        self.methods = methods
        self.done = done
        _amount = State(initialValue: RentalsScreens.amountText(request.balance))
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Amount") {
                    TextField("Amount received", text: $amount)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                Picker("Method", selection: $method) {
                    ForEach(methods, id: \.self) { m in
                        Text(m).tag(m)
                    }
                }
                TextField("Check or receipt number (optional)", text: $reference)
            } header: {
                Text("\(request.id): \(request.event)")
            } footer: {
                Text("Money received from the renter. \(RentalsScreens.paymentNote)")
            }
            if let problem {
                RentalsProblem(text: problem)
            } else if let missing = RentalsScreens.paymentProblem(amount: amount, reference: reference) {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle("Record a payment")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Record") { Task { await save() } }
                    .disabled(saving || RentalsScreens.paymentArgs(request.id, amount: amount, method: method, reference: reference) == nil)
            }
        }
    }

    private func save() async {
        guard let args = RentalsScreens.paymentArgs(request.id, amount: amount, method: method, reference: reference) else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.record_rental_payment, args)
            var words = "Payment recorded; the revenue posts to Finance."
            if let balance = reply["balance"]?.number {
                words += " \(RentalsScreens.money(balance)) is still owed."
            }
            let result = RentalsScreens.outcome(reply, done: words)
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Organizations

struct RentalsOrganizationsView: View {
    @State private var orgs: RentalsScreens.Orgs?
    @State private var problem: String?
    @State private var verifying: RentalsScreens.Org?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let orgs, orgs.allowed {
                    RentalsPurpose(text: "Groups register themselves. Staff verify insurance and set the rate class before any booking can be approved.")
                    if let note {
                        RentalsDone(text: note)
                    }
                    Section {
                        if orgs.orgs.isEmpty {
                            Text("No organizations have registered yet.").foregroundStyle(.secondary)
                        }
                        ForEach(orgs.needsFirst) { org in
                            orgRow(org, orgs)
                        }
                        ShareListButton(stack: "facility_rentals", screen: "Organizations", records: ListDownload.records(orgs.needsFirst))
                    } footer: {
                        Text(orgs.canVerify ? "Tap a group to verify it or update its insurance." : "A Facility Rentals Specialist or above verifies groups.")
                    }
                } else if let orgs {
                    RentalsRefused(text: orgs.reason ?? "Renter organizations are for Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading organizations") }
                }
            }
        }
        .glassList()
        .navigationTitle("Renter organizations")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $verifying) { org in
            NavigationStack {
                RentalVerifyForm(org: org) { words in
                    verifying = nil
                    note = words
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func orgRow(_ org: RentalsScreens.Org, _ orgs: RentalsScreens.Orgs) -> some View {
        let insurance = RentalsScreens.insurance(org.insuranceExpires, today: orgs.today)
        let row = VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(org.name).fontWeight(.semibold).foregroundStyle(Color.primary)
                Spacer()
                Text(org.status).font(.footnote.weight(.semibold)).foregroundStyle(rentalStatusColor(org.status))
            }
            Text(org.rateClass).font(.footnote).foregroundStyle(Color.secondary)
            Label(insurance.words, systemImage: Tone.symbol(insurance.tone))
                .font(.footnote)
                .foregroundStyle(rentalToneColor(insurance.tone))
            Text(bookingsLine(org)).font(.footnote).foregroundStyle(Color.secondary)
        }
        .accessibilityElement(children: .combine)
        if orgs.canVerify {
            Button {
                verifying = org
            } label: {
                row
            }
        } else {
            row
        }
    }

    private func bookingsLine(_ org: RentalsScreens.Org) -> String {
        var line = RentalsScreens.count(org.bookings, "booking", "bookings")
        if org.waiting > 0 { line += ", \(org.waiting) waiting for a decision" }
        return line
    }

    private func load() async {
        do {
            orgs = RentalsScreens.Orgs(json: try await Backend.shared.call(.rentals_app_organizations, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalVerifyForm: View {
    let org: RentalsScreens.Org
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var rateClass: String
    @State private var expires: Date
    @State private var status = "Verified"
    @State private var problem: String?
    @State private var saving = false

    init(org: RentalsScreens.Org, done: @escaping (String) -> Void) {
        self.org = org
        self.done = done
        _rateClass = State(initialValue: org.rateClass)
        let year = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
        _expires = State(initialValue: RentalsScreens.date(fromDay: org.insuranceExpires) ?? year)
    }

    var body: some View {
        Form {
            Section {
                Picker("Rate class", selection: $rateClass) {
                    ForEach(RentalsScreens.rateClasses, id: \.self) { c in
                        Text(c).tag(c)
                    }
                }
                DatePicker("Insurance certificate expires", selection: $expires, displayedComponents: [.date])
                Picker("Status", selection: $status) {
                    ForEach(RentalsScreens.orgStatuses, id: \.self) { s in
                        Text(s).tag(s)
                    }
                }
            } header: {
                Text(org.name)
            } footer: {
                Text("Approval checks the insurance against each event's date (GKD (LOCAL)). A suspended group can't book.")
            }
            if let problem {
                RentalsProblem(text: problem)
            } else if let missing = RentalsScreens.verifyProblem(expires: expires, status: status) {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle(org.status == "Verified" ? "Update" : "Verify")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || RentalsScreens.verifyProblem(expires: expires, status: status) != nil)
            }
        }
    }

    private func save() async {
        guard let args = RentalsScreens.verifyArgs(org: org.id, rateClass: rateClass, expires: expires, status: status) else { return }
        saving = true
        defer { saving = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(.verify_rental_org, args),
                                                done: "\(org.name) is \(status.lowercased()).")
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Venues

struct RentalsVenuesView: View {
    @State private var venues: RentalsScreens.Venues?
    @State private var problem: String?
    @State private var editing: RentalsScreens.VenueDraft?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let venues, venues.allowed {
                    content(venues)
                } else if let venues {
                    RentalsRefused(text: venues.reason ?? "Venues and rates are kept by Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading venues") }
                }
            }
        }
        .glassList()
        .navigationTitle("Venues and rates")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if venues?.canSave == true {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        editing = RentalsScreens.VenueDraft()
                    } label: {
                        Label("Add venue", systemImage: "plus")
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editing) { draft in
            NavigationStack {
                RentalVenueForm(draft: draft, campuses: venues?.campuses ?? [], kinds: venues?.kinds ?? RentalsScreens.kinds) { words in
                    editing = nil
                    note = words
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ v: RentalsScreens.Venues) -> some View {
        RentalsPurpose(text: "Spaces outside groups can rent, with hourly rates by rate class, the deposit, the custodial rate and the heating and cooling zone.")
        if let note {
            RentalsDone(text: note)
        }
        if v.venues.isEmpty {
            Section { Text("No venues yet.").foregroundStyle(.secondary) }
        }
        ForEach(v.byCampus) { group in
            Section {
                ForEach(group.venues) { venue in
                    venueRow(venue, canSave: v.canSave)
                }
                ShareListButton(stack: "facility_rentals", screen: "Venues", records: ListDownload.records(group.venues))
            } header: {
                Text(group.campus)
            }
        }
        if !v.canSave {
            Section { Text("A Facility Rentals Manager or above changes venues and rates.").font(.footnote).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder private func venueRow(_ venue: RentalsScreens.Venue, canSave: Bool) -> some View {
        let row = VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(venue.name).fontWeight(.semibold).foregroundStyle(Color.primary)
                Spacer()
                if !venue.active {
                    Text("Not open for booking").font(.caption.weight(.semibold)).foregroundStyle(Color.secondary)
                }
            }
            Text("\(venue.kind) · up to \(venue.capacity)").font(.footnote).foregroundStyle(Color.secondary)
            Text(venue.ratesWords).font(.footnote).foregroundStyle(Color.primary)
            Text(venueLine(venue)).font(.footnote).foregroundStyle(Color.secondary)
        }
        .accessibilityElement(children: .combine)
        if canSave {
            Button {
                editing = RentalsScreens.VenueDraft(venue: venue)
            } label: {
                row
            }
        } else {
            row
        }
    }

    private func venueLine(_ venue: RentalsScreens.Venue) -> String {
        var parts = ["Deposit \(RentalsScreens.money(venue.deposit))", "custodial \(RentalsScreens.money(venue.custodialRate)) an hour"]
        if let zone = venue.hvacZone { parts.append("Heating and cooling zone \(zone)") }
        if venue.upcoming > 0 { parts.append(RentalsScreens.count(venue.upcoming, "booking ahead", "bookings ahead")) }
        return parts.joined(separator: " · ")
    }

    private func load() async {
        do {
            venues = RentalsScreens.Venues(json: try await Backend.shared.call(.rentals_app_venues, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalVenueForm: View {
    let campuses: [RentalsScreens.Campus]
    let kinds: [String]
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RentalsScreens.VenueDraft
    @State private var problem: String?
    @State private var saving = false

    init(draft: RentalsScreens.VenueDraft, campuses: [RentalsScreens.Campus], kinds: [String], done: @escaping (String) -> Void) {
        _draft = State(initialValue: draft)
        self.campuses = campuses
        self.kinds = kinds
        self.done = done
    }

    var body: some View {
        Form {
            Section {
                if draft.isNew {
                    Picker("Campus", selection: $draft.campusKey) {
                        Text("Choose").tag("")
                        ForEach(campuses) { campus in
                            Text(campus.name).tag(campus.key)
                        }
                    }
                    TextField("Name, such as Main gym", text: $draft.name)
                } else {
                    LabeledContent("Venue", value: draft.name)
                }
                Picker("Kind", selection: $draft.kind) {
                    ForEach(kinds, id: \.self) { kind in
                        Text(kind).tag(kind)
                    }
                }
                amountField("Capacity", text: $draft.capacity, pad: .numberPad)
                Toggle("Open for booking", isOn: $draft.active)
            }
            Section {
                amountField("Nonprofit", text: $draft.nonprofit, pad: .decimalPad)
                amountField("Commercial", text: $draft.commercial, pad: .decimalPad)
                amountField("District partner", text: $draft.partner, pad: .decimalPad)
            } header: {
                Text("Rates per hour")
            }
            Section {
                amountField("Deposit", text: $draft.deposit, pad: .decimalPad)
                amountField("Custodial per hour", text: $draft.custodial, pad: .decimalPad)
                TextField("Heating and cooling zone (optional)", text: $draft.hvacZone)
            } footer: {
                Text("Approving a booking puts the on and off times for this zone on the setup work order. Someone sets them by hand in the building controls.")
            }
            if let problem {
                RentalsProblem(text: problem)
            } else if let missing = draft.problem {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle(draft.isNew ? "Add a venue" : "Change venue")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || draft.args() == nil)
            }
        }
    }

    private func amountField(_ label: String, text: Binding<String>, pad: UIKeyboardType) -> some View {
        LabeledContent(label) {
            TextField("0", text: text)
                .keyboardType(pad)
                .multilineTextAlignment(.trailing)
        }
    }

    private func save() async {
        guard let args = draft.args() else { return }
        saving = true
        defer { saving = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(.save_venue, args), done: "Venue saved.")
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Blackouts

struct RentalsBlackoutsView: View {
    @State private var list: RentalsScreens.Blackouts?
    @State private var problem: String?
    @State private var adding = false
    @State private var note: String?
    @State private var action: SafetyAction?

    var body: some View {
        List {
            GlassRows {
                if let list, list.allowed {
                    content(list)
                } else if let list {
                    RentalsRefused(text: list.reason ?? "Blackout dates are kept by Facility Rentals staff.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading blackout dates") }
                }
            }
        }
        .glassList()
        .navigationTitle("Blackout dates")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if list?.canSave == true {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        adding = true
                    } label: {
                        Label("Add blackout", systemImage: "plus")
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            NavigationStack {
                RentalBlackoutForm(campuses: list?.campuses ?? []) { words in
                    adding = false
                    note = words
                    Task { await load() }
                }
            }
        }
        .sheet(item: $action) { picked in
            NavigationStack {
                SafetyFormView(action: picked) { words in
                    note = words
                    action = nil
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func content(_ list: RentalsScreens.Blackouts) -> some View {
        RentalsPurpose(text: "District use comes first: testing days, school events and closures block bookings. Renters see only that the date is taken.")
        if let note {
            RentalsDone(text: note)
        }
        Section {
            if list.upcoming.isEmpty {
                Text("No blackout dates ahead.").foregroundStyle(.secondary)
            }
            ForEach(list.upcoming) { b in
                VStack(alignment: .leading, spacing: 6) {
                    RentalBlackoutRow(blackout: b)
                    if list.canSave {
                        HStack(spacing: 16) {
                            Button("Change") { action = SafetyAction(RentalsScreens.blackoutForm(b, campuses: list.campuses)) }
                                .accessibilityLabel("Change \(b.reason)")
                            Button("Remove") { action = SafetyAction(RentalsScreens.removeBlackoutForm(b)) }
                                .accessibilityLabel("Remove \(b.reason)")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            ShareListButton(stack: "facility_rentals", screen: "Blackouts", records: ListDownload.records(list.upcoming))
        } header: {
            Text("Ahead")
        }
        if !list.earlier.isEmpty {
            Section {
                ForEach(list.earlier) { b in
                    RentalBlackoutRow(blackout: b)
                }
            } header: {
                Text("Earlier")
            }
        }
    }

    private func load() async {
        do {
            list = RentalsScreens.Blackouts(json: try await Backend.shared.call(.rentals_app_blackouts, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct RentalBlackoutRow: View {
    let blackout: RentalsScreens.Blackout

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(blackout.reason).fontWeight(.semibold)
            Text(blackout.datesWords).font(.footnote)
            Text(blackout.place).font(.footnote).foregroundStyle(.secondary)
            if blackout.blocked > 0 {
                Text(blockedWords).font(.footnote).foregroundStyle(Color.orange)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var blockedWords: String {
        "\(RentalsScreens.count(blackout.blocked, "booking falls", "bookings fall")) on these dates. Look at them on Requests."
    }
}

private struct RentalBlackoutForm: View {
    let campuses: [RentalsScreens.Campus]
    let done: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft = RentalsScreens.BlackoutDraft()
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        Form {
            Section {
                DatePicker("From", selection: $draft.from, displayedComponents: [.date])
                DatePicker("Through", selection: $draft.through, in: draft.from..., displayedComponents: [.date])
                TextField("Reason, such as STAAR testing", text: $draft.reason)
                Picker("Where", selection: $draft.campusKey) {
                    Text("District-wide").tag("")
                    ForEach(campuses) { campus in
                        Text(campus.name).tag(campus.key)
                    }
                }
            } footer: {
                Text("Whole days. No new booking can be requested or approved on them.")
            }
            if let problem {
                RentalsProblem(text: problem)
            } else if let missing = draft.problem() {
                Section { Text(missing).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .glassList()
        .navigationTitle("Add a blackout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { await save() } }
                    .disabled(saving || draft.args() == nil)
            }
        }
    }

    private func save() async {
        guard let args = draft.args() else { return }
        saving = true
        defer { saving = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(.save_blackout, args), done: "Blackout saved.")
            if result.ok { done(result.words) } else { problem = result.words }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Book a venue (the renter's menu)

struct RentalsBookVenueView: View {
    @State private var book: RentalsScreens.Book?
    @State private var problem: String?
    @State private var bookingVenue: String?
    @State private var pricing: RentalsScreens.BookVenue?
    @State private var note: String?

    var body: some View {
        List {
            GlassRows {
                if let book, book.allowed {
                    content(book)
                } else if let book {
                    RentalsRefused(text: book.reason ?? "Book a venue is for a person signed in for a rental group.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading venues") }
                }
            }
        }
        .glassList()
        .navigationTitle("Book a venue")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if book?.allowed == true {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        bookingVenue = ""
                    } label: {
                        Label("Request a booking", systemImage: "plus")
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: Binding(get: { bookingVenue.map { RentalSheetID(id: $0) } }, set: { bookingVenue = $0?.id })) { chosen in
            NavigationStack {
                RentalBookingForm(staff: false, orgs: [], venues: book?.choices ?? [], layouts: book?.layouts ?? RentalsScreens.layouts,
                                  renterOrg: book?.orgId ?? "", noticeDays: book?.noticeDays ?? 7, venue: chosen.id) {
                    bookingVenue = nil
                    note = "Your request was sent. Follow it on My bookings."
                }
            }
        }
        .sheet(item: $pricing) { venue in
            NavigationStack {
                RentalQuoteForm(venue: venue, org: book?.orgId ?? "", noticeDays: book?.noticeDays ?? 7)
            }
        }
    }

    @ViewBuilder private func content(_ book: RentalsScreens.Book) -> some View {
        RentalsPurpose(text: book.introWords)
        if let note {
            RentalsDone(text: note)
        }
        if book.venues.isEmpty {
            Section { Text("No venues are open for booking right now.").foregroundStyle(.secondary) }
        }
        ForEach(book.venues) { venue in
            Section {
                Text(venue.priceWords).font(.footnote)
                Button {
                    pricing = venue
                } label: {
                    Label("Price a date", systemImage: "dollarsign.circle")
                }
                Button {
                    bookingVenue = venue.id
                } label: {
                    Label("Request this venue", systemImage: "calendar.badge.plus")
                }
            } header: {
                Text(RentalsScreens.place(venue.name, venue.campus))
            } footer: {
                Text("\(venue.kind) · up to \(venue.capacity) people")
            }
        }
    }

    private func load() async {
        do {
            book = RentalsScreens.Book(json: try await Backend.shared.call(.rentals_app_book, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// A sheet keyed by a venue id ("" for no venue chosen yet).
private struct RentalSheetID: Identifiable {
    let id: String
}

private struct RentalQuoteForm: View {
    let venue: RentalsScreens.BookVenue
    let org: String
    @Environment(\.dismiss) private var dismiss
    @State private var starts: Date
    @State private var hours = 2
    @State private var quote: RentalsScreens.Quote?
    @State private var problem: String?
    @State private var working = false

    init(venue: RentalsScreens.BookVenue, org: String, noticeDays: Int) {
        self.venue = venue
        self.org = org
        _starts = State(initialValue: RentalsScreens.BookingDraft(staff: false, noticeDays: noticeDays).starts)
    }

    var body: some View {
        Form {
            Section {
                DatePicker("Starts", selection: $starts, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                Stepper(value: $hours, in: 1...16) {
                    Text(RentalsScreens.count(hours, "hour", "hours"))
                }
                Button("Get a quote") { Task { await price() } }
                    .disabled(working || RentalsScreens.quoteArgs(venue: venue.id, org: org, starts: starts, hours: hours) == nil)
            } header: {
                Text(RentalsScreens.place(venue.name, venue.campus))
            }
            if let quote {
                Section {
                    ForEach(quote.rows, id: \.label) { row in
                        LabeledContent(row.label, value: RentalsScreens.money(row.amount))
                    }
                    LabeledContent("Total", value: RentalsScreens.money(quote.total)).fontWeight(.semibold)
                } footer: {
                    Text("\(quote.basisWords). The deposit comes back after the event, less any damage.")
                }
            }
            if let problem {
                RentalsProblem(text: problem)
            }
        }
        .glassList()
        .navigationTitle("Price a date")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
        .onChange(of: starts) { quote = nil }
        .onChange(of: hours) { quote = nil }
    }

    private func price() async {
        guard let args = RentalsScreens.quoteArgs(venue: venue.id, org: org, starts: starts, hours: hours) else { return }
        working = true
        defer { working = false }
        do {
            quote = RentalsScreens.Quote(json: try await Backend.shared.call(.rental_quote, args))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My bookings (the renter's menu)

struct RentalsMyBookingsView: View {
    @State private var mine: RentalsScreens.MyBookings?
    @State private var problem: String?
    @State private var cancelling: RentalsScreens.Booking?
    @State private var note: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let mine, mine.allowed {
                    content(mine)
                } else if let mine {
                    RentalsRefused(text: mine.reason ?? "My bookings is for a person signed in for a rental group.")
                } else if let problem {
                    RentalsProblem(text: problem)
                } else {
                    Section { ProgressView("Loading your bookings") }
                }
            }
        }
        .glassList()
        .navigationTitle("My bookings")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog(cancelTitle, isPresented: Binding(get: { cancelling != nil }, set: { if !$0 { cancelling = nil } }),
                            titleVisibility: .visible) {
            Button("Cancel the booking", role: .destructive) {
                if let booking = cancelling { Task { await cancel(booking) } }
            }
            Button("Keep it", role: .cancel) { cancelling = nil }
        } message: {
            Text("Someone else can book the time. If you paid, Facility Rentals decides what goes back.")
        }
    }

    private var cancelTitle: String { "Cancel \(cancelling?.event ?? "this booking")?" }

    @ViewBuilder private func content(_ mine: RentalsScreens.MyBookings) -> some View {
        RentalsPurpose(text: purposeWords(mine))
        if let note {
            RentalsDone(text: note)
        }
        Section {
            if mine.bookings.isEmpty {
                Text("No bookings yet. Request one on Book a venue.").foregroundStyle(.secondary)
            }
            ForEach(mine.bookings) { booking in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(booking.event).fontWeight(.semibold)
                        Spacer()
                        Text(booking.status).font(.footnote.weight(.semibold)).foregroundStyle(rentalStatusColor(booking.status))
                    }
                    Text(booking.place).font(.footnote).foregroundStyle(.secondary)
                    Text(booking.slot.when).font(.footnote)
                    Text(moneyLine(booking)).font(.footnote).foregroundStyle(.secondary)
                    if let reason = booking.statusReason {
                        Text(reason).font(.footnote)
                    }
                    Text(booking.nextWords).font(.footnote).foregroundStyle(.secondary)
                    if booking.canCancel {
                        Button(role: .destructive) {
                            cancelling = booking
                        } label: {
                            Label("Cancel", systemImage: "xmark.circle")
                        }
                        .buttonStyle(.borderless)
                        .disabled(working)
                    }
                }
            }
        }
    }

    private func purposeWords(_ mine: RentalsScreens.MyBookings) -> String {
        let owed = mine.owed > 0 ? " \(RentalsScreens.money(mine.owed)) is owed on approved bookings." : ""
        return "Bookings for \(mine.orgName) and what you owe. You can cancel anything not yet held.\(owed)"
    }

    private func moneyLine(_ booking: RentalsScreens.Booking) -> String {
        var line = "Total \(RentalsScreens.money(booking.total))"
        if booking.waived > 0 { line += ", \(RentalsScreens.money(booking.waived)) waived" }
        if booking.status == "Approved" { line += " · balance \(RentalsScreens.money(booking.balance))" }
        return line
    }

    private func cancel(_ booking: RentalsScreens.Booking) async {
        cancelling = nil
        working = true
        defer { working = false }
        do {
            let result = RentalsScreens.outcome(try await Backend.shared.call(.cancel_reservation, RentalsScreens.idArgs(booking.id)),
                                                done: "\(booking.event) is cancelled.")
            note = result.words
            if result.ok { await load() }
        } catch {
            note = Assistant.message(error)
        }
    }

    private func load() async {
        do {
            mine = RentalsScreens.MyBookings(json: try await Backend.shared.call(.rentals_app_my_bookings, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Closing out after the event (0373)

/// Events that are over, and the ones closed out. Closing one proposes what goes back; Accounts Payable decides it on the
/// website, and nothing is paid from here.
struct RentalsCloseoutsView: View {
    var body: some View {
        SafetyPage("Close out events", closed: "Closing out events is for Facility Rentals staff.", load: { () async throws -> RentalsScreens.Closeouts? in
            let c = RentalsScreens.Closeouts(json: try await Backend.shared.call(.rental_closeouts, .object([:])))
            return c.allowed ? c : nil
        }) { c, ask in
            Section {
                Text(c.headline)
                Text(RentalsScreens.closeoutNote).font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                if c.waiting.isEmpty { Text("Nothing is waiting.").foregroundStyle(.secondary) }
                ForEach(c.waiting) { event in
                    VStack(alignment: .leading, spacing: 6) {
                        RentalCloseoutRow(event: event)
                        if c.canClose {
                            Button("Close out") { ask(SafetyAction(RentalsScreens.closeoutForm(event, conditions: c.conditions))) }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Close out \(event.request.event)")
                        }
                    }
                }
            } header: {
                Text("Over, to close out")
            }
            if !c.cancelled.isEmpty {
                Section {
                    ForEach(c.cancelled) { event in
                        VStack(alignment: .leading, spacing: 6) {
                            RentalCancelledRow(event: event)
                            if c.canClose && event.canPropose {
                                Button("Propose what goes back") { ask(SafetyAction(RentalsScreens.goesBackForm(event))) }
                                    .buttonStyle(.borderless)
                                    .accessibilityLabel("Propose what goes back for \(event.request.event)")
                            }
                        }
                    }
                } header: {
                    Text("Paid, then cancelled")
                }
            }
            Section {
                if c.closed.isEmpty { Text("No event has been closed out yet.").foregroundStyle(.secondary) }
                ForEach(c.closed) { event in
                    RentalCloseoutRow(event: event)
                }
            } header: {
                Text("Closed out")
            }
        }
    }
}

private struct RentalCancelledRow: View {
    let event: RentalsScreens.Closeout

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(event.request.event).fontWeight(.semibold)
            Text(event.request.orgName).font(.footnote)
            Text("\(event.request.placeWords) · \(event.request.slot.when)").font(.footnote).foregroundStyle(.secondary)
            Text("Paid \(RentalsScreens.money(event.request.paid))").font(.footnote)
            if let kept = event.kept {
                Text("Kept \(RentalsScreens.money(kept))").font(.footnote)
            }
            if let why = event.why {
                Text(why).font(.footnote).foregroundStyle(.secondary)
            }
            Text(event.cancelledWords).font(.footnote.weight(.semibold)).foregroundStyle(rentalToneColor(event.canPropose ? "warn" : event.tone))
            if let told = event.request.toldWords {
                Text(told).font(.footnote).foregroundStyle(Color.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RentalCloseoutRow: View {
    let event: RentalsScreens.Closeout

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(event.request.event).fontWeight(.semibold)
            Text(event.request.orgName).font(.footnote)
            Text("\(event.request.placeWords) · \(event.request.slot.when)").font(.footnote).foregroundStyle(.secondary)
            if let condition = event.condition {
                Text("Left: \(condition.lowercased()). Came to \(RentalsScreens.money(event.finalAmount)), \(event.outcomeWords).").font(.footnote)
            } else {
                Text("Fees \(RentalsScreens.money(event.fees)), paid \(RentalsScreens.money(event.request.paid))").font(.footnote)
            }
            if let refund = event.refundWords {
                Text(refund).font(.footnote.weight(.semibold)).foregroundStyle(rentalToneColor(event.tone))
            }
            if let told = event.request.toldWords, event.condition != nil {
                Text(told).font(.footnote).foregroundStyle(Color.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
