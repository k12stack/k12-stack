import K12StackCore
import SwiftUI

// A work order with everything on it, My requests, and the district's list (0360), as the website shows them. The server
// says who may do each step and checks again when it is taken. A vendor's approved invoice is read here; nothing sends
// money out, and hours cost the job without touching anyone's pay.

/// Sends one change and says how it went.
@MainActor func sendDistrictWork(_ call: ServerCall, _ args: JSONValue?, said: String) async -> (ok: Bool, words: String) {
    guard let args else { return (false, "Fill in what is missing first.") }
    do {
        return DistrictWork.outcome(try await Backend.shared.call(call, args), said: said)
    } catch {
        return (false, Assistant.message(error))
    }
}

/// How the last change went, at the top of a screen.
struct WorkResultRow: View {
    let result: (ok: Bool, words: String)

    var body: some View {
        Label(result.words, systemImage: result.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(result.ok ? Color.green : Color.orange)
    }
}

/// Updates, messages, the plan, labor, parts from any place, vendor work and cost. The person who asked for the work
/// opens the same screen and gets the updates and messages.
struct WorkOrderJobView: View {
    let id: String

    @State private var job: DistrictWork.Job?
    @State private var problem: String?
    @State private var result: (ok: Bool, words: String)?
    @State private var working = false
    @State private var message = ""
    @State private var why = ""
    @State private var setTime = false
    @State private var when = Date()
    @State private var waitingOn = ""
    @State private var hours = 0
    @State private var minutes = 30
    @State private var day = Date()
    @State private var person = ""
    @State private var laborNote = ""
    @State private var laborRef = UUID().uuidString
    @State private var partId = ""
    @State private var partCount = 1
    @State private var under = ""
    @State private var what = ""
    @State private var askVendor = false
    @State private var tradePerson = ""
    @State private var trade = ""

    var body: some View {
        List {
            GlassRows {
                if let result {
                    Section { WorkResultRow(result: result) }
                }
                if let job, job.allowed {
                    content(job)
                } else if let job {
                    Section { Text(job.reason ?? "This work order is not one you asked for.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Loading the work order") }
                }
            }
        }
        .glassList()
        .disabled(working)
        .overlay { if working { ProgressView() } }
        .navigationTitle(id)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ j: DistrictWork.Job) -> some View {
        Section {
            Text(j.title).font(.headline)
            Text(j.stateWords)
            LabeledContent("Priority", value: j.priority)
            LabeledContent("Where", value: [j.place, j.room ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
            LabeledContent("With", value: j.assignee ?? "Not assigned yet")
            if let detail = j.detail { Text(detail) }
            if let note = j.note { Text("Maintenance noted: \(note)").foregroundStyle(.secondary) }
        }
        if !j.buildingNotes.isEmpty {
            Section {
                ForEach(j.buildingNotes, id: \.self) { words in
                    Label(words, systemImage: "exclamationmark.shield.fill").foregroundStyle(Color.orange)
                }
            } header: {
                Text("Before you start")
            }
        }
        updates(j)
        if j.mayPlan { plan(j) }
        if let costs = j.costs {
            Section {
                LabeledContent("Labor", value: MaintenanceScreens.cents(costs.labor))
                LabeledContent("Parts", value: MaintenanceScreens.cents(costs.parts))
                LabeledContent("Vendors", value: MaintenanceScreens.cents(costs.vendor))
                LabeledContent("Total", value: MaintenanceScreens.cents(costs.total)).font(.headline)
                if costs.unpricedMinutes > 0 {
                    Text("\(DistrictWork.hours(costs.unpricedMinutes)) has no rate yet. A manager sets the labor rates in Settings.").font(.footnote).foregroundStyle(.secondary)
                }
            } header: {
                Text("What this job cost")
            }
            labor(j)
            parts(j)
            vendors(j)
        }
    }

    @ViewBuilder private func updates(_ j: DistrictWork.Job) -> some View {
        Section {
            if j.updates.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
            ForEach(j.updates) { update in
                VStack(alignment: .leading, spacing: 2) {
                    Text(update.headline).font(.subheadline.weight(.semibold))
                    if let words = update.words { Text(words) }
                    Text(DistrictWork.moment(update.at)).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            if j.mayReply {
                TextField("Write a message", text: $message, axis: .vertical)
                Button("Send the message") {
                    Task { await send(.reply_work_order, DistrictWork.replyArgs(j.id, message), said: "Sent.") }
                }
                .disabled(DistrictWork.replyArgs(j.id, message) == nil)
            }
        } header: {
            Text("Updates and messages")
        } footer: {
            Text("The person who asked is told each time the work moves.")
        }
        if j.mayReopen {
            Section {
                TextField("What is still wrong", text: $why, axis: .vertical)
                Button("Reopen it") {
                    Task { await send(.reopen_work_order, DistrictWork.reopenArgs(j.id, why), said: "\(j.id) is open again, and Maintenance has been told.") }
                }
                .disabled(DistrictWork.reopenArgs(j.id, why) == nil)
            } header: {
                Text("Not fixed?")
            } footer: {
                Text("It can be reopened until \(DistrictWork.moment(j.reopenUntil)).")
            }
        }
    }

    @ViewBuilder private func plan(_ j: DistrictWork.Job) -> some View {
        Section {
            Toggle("Set a time", isOn: $setTime)
            if setTime {
                DatePicker("Scheduled for", selection: $when, in: Date()...)
            }
            Picker("Waiting on", selection: $waitingOn) {
                Text("No change").tag("")
                ForEach(j.waits, id: \.self) { wait in
                    Text(wait).tag(wait)
                }
                if j.waitingOn != nil { Text("Nothing, it can go ahead").tag("Nothing") }
            }
            Button("Save the plan") {
                Task { await send(.plan_work_order, planned(j), said: "Planned, and the person who asked has been told.") }
            }
            .disabled(planned(j) == nil)
        } header: {
            Text("When, and what it waits on")
        }
    }

    private func planned(_ j: DistrictWork.Job) -> JSONValue? {
        DistrictWork.planArgs(j.id, at: setTime ? when : nil, waitingOn: waitingOn)
    }

    @ViewBuilder private func labor(_ j: DistrictWork.Job) -> some View {
        Section {
            if j.labor.isEmpty { Text("No hours yet.").foregroundStyle(.secondary) }
            ForEach(j.labor) { line in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(line.person), \(PlainDay.words(line.workedOn))")
                    Text(line.costWords).font(.footnote).foregroundStyle(.secondary)
                    if let note = line.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
                    if line.mayRemove {
                        Button("Take these hours off", role: .destructive) {
                            Task { await send(.remove_work_order_labor, DistrictWork.removeLaborArgs(line.id), said: "Taken off.") }
                        }
                        .buttonStyle(.borderless)
                        .font(.footnote)
                    }
                }
            }
            if j.mayLog {
                Stepper("Hours: \(hours)", value: $hours, in: 0...24)
                Stepper("Minutes: \(minutes)", value: $minutes, in: 0...55, step: 5)
                DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date)
                if j.mayLogOthers {
                    Picker("Who", selection: $person) {
                        Text("Me").tag("")
                        ForEach(j.team) { member in
                            Text(member.trade.map { "\(member.name), \($0)" } ?? member.name).tag(member.id)
                        }
                    }
                }
                TextField("Note (optional)", text: $laborNote)
                Button("Add \(DistrictWork.hours(hours * 60 + minutes))") {
                    Task { await addLabor(j) }
                }
                .disabled(hours * 60 + minutes == 0)
            }
        } header: {
            Text("Labor")
        } footer: {
            Text(j.laborAbout ?? "")
        }
        if j.mayLogOthers, !j.trades.isEmpty {
            Section {
                Picker("Who", selection: $tradePerson) {
                    Text("Choose someone").tag("")
                    ForEach(j.team) { member in
                        Text(member.trade.map { "\(member.name), now \($0)" } ?? member.name).tag(member.id)
                    }
                }
                Picker("Trade", selection: $trade) {
                    Text("None: use the district's rate").tag("")
                    ForEach(j.trades, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                Button("Save the trade") {
                    Task { await send(.set_person_trade, DistrictWork.tradeArgs(tradePerson, trade), said: "Saved. Their next hours use that rate.") }
                }
                .disabled(tradePerson.isEmpty)
            } header: {
                Text("A person's trade")
            }
        }
    }

    private func addLabor(_ j: DistrictWork.Job) async {
        let args = DistrictWork.laborArgs(j.id, minutes: hours * 60 + minutes, day: day, person: person, note: laborNote, ref: laborRef)
        await send(.log_work_order_labor, args, said: "Hours added.")
        if result?.ok == true {
            laborRef = UUID().uuidString
            laborNote = ""
        }
    }

    @ViewBuilder private func parts(_ j: DistrictWork.Job) -> some View {
        if !j.stock.isEmpty {
            Section {
                Picker("Part and place", selection: $partId) {
                    Text("Choose a part").tag("")
                    ForEach(j.stock) { part in
                        Text(part.words).tag(part.id)
                    }
                }
                .pickerStyle(.navigationLink)
                if let part = j.stock.first(where: { $0.id == partId }) {
                    Stepper("How many: \(partCount)", value: $partCount, in: 1...max(1, min(500, Int(part.onHand))))
                    Button("Use \(partCount) from \(part.place)") {
                        Task { await send(.issue_part, DistrictWork.partArgs(j.id, part, quantity: Double(partCount)), said: "\(partCount) \(part.name) used from \(part.place).") }
                    }
                }
            } header: {
                Text("Use a part")
            } footer: {
                Text("Parts on your own truck are listed first.")
            }
        }
    }

    @ViewBuilder private func vendors(_ j: DistrictWork.Job) -> some View {
        ForEach(j.vendorJobs) { v in
            Section {
                Text(v.what)
                LabeledContent("Under", value: v.under)
                LabeledContent("Status", value: v.status)
                ForEach(v.invoices) { invoice in
                    LabeledContent("Invoice \(invoice.number), approved", value: MaintenanceScreens.cents(invoice.amount))
                }
                ForEach(v.unmatched) { invoice in
                    Button("Invoice \(invoice.number), \(MaintenanceScreens.cents(invoice.amount)), was for this work order") {
                        Task { await send(.match_vendor_invoice, DistrictWork.matchArgs(invoice: invoice.id, job: v.id), said: "The invoice is on this work order.") }
                    }
                }
                ShareLink("Share the job sheet", item: v.sheet)
                if v.mayClose {
                    Button("The vendor is done") {
                        Task { await send(.close_vendor_job, DistrictWork.closeVendorArgs(v.id, done: true), said: "The vendor is done.") }
                    }
                    Button("Cancel this vendor job", role: .destructive) {
                        Task { await send(.close_vendor_job, DistrictWork.closeVendorArgs(v.id, done: false), said: "Cancelled.") }
                    }
                }
            } header: {
                Text("Vendor: \(v.vendor)")
            } footer: {
                Text("An invoice shows here once Accounts Payable approves it. Nothing is paid from here.")
            }
        }
        if j.maySendVendor {
            Section {
                if j.vendorChoices.isEmpty {
                    Text("Maintenance has no open purchase order or contract. Ask Purchasing for one first.").foregroundStyle(.secondary)
                } else {
                    Picker("Order or contract", selection: $under) {
                        Text("Choose one").tag("")
                        ForEach(j.vendorChoices) { choice in
                            Text(choice.words).tag(choice.id)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    TextField("What the vendor should do", text: $what, axis: .vertical)
                    Button("Send to the vendor") { askVendor = true }
                        .disabled(vendorArgs(j) == nil)
                        .confirmationDialog("Put this work order on hold for the vendor?", isPresented: $askVendor, titleVisibility: .visible) {
                            Button("Send to the vendor") {
                                Task { await send(.send_work_to_vendor, vendorArgs(j), said: "On record. Share the job sheet with the vendor.") }
                            }
                            Button("Not yet", role: .cancel) {}
                        }
                }
            } header: {
                Text("Send it to a vendor")
            } footer: {
                Text("K12 Stack records it and writes the job sheet. You give the sheet to the vendor.")
            }
        }
    }

    private func vendorArgs(_ j: DistrictWork.Job) -> JSONValue? {
        guard let choice = j.vendorChoices.first(where: { $0.id == under }) else { return nil }
        return DistrictWork.vendorArgs(j.id, under: choice, what: what)
    }

    private func send(_ call: ServerCall, _ args: JSONValue?, said: String) async {
        working = true
        defer { working = false }
        result = await sendDistrictWork(call, args, said: said)
        if result?.ok == true {
            message = ""
            why = ""
            what = ""
            setTime = false
            waitingOn = ""
            partId = ""
            partCount = 1
            await load()
        }
    }

    private func load() async {
        do {
            job = DistrictWork.Job(json: try await Backend.shared.call(.work_order_job, DistrictWork.jobArgs(id)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - My requests

/// What the person asked Maintenance for, wherever they work (the website's Employee Stack › My requests).
struct MyRequestsView: View {
    @State private var requests: DistrictWork.Requests?
    @State private var problem: String?
    @State private var asking = false
    @State private var sent: String?

    var body: some View {
        List {
            GlassRows {
                if let sent {
                    Section { Label(sent, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
                }
                if let requests, requests.allowed {
                    Section {
                        Button {
                            asking = true
                        } label: {
                            Label("Ask for work", systemImage: "plus.circle")
                        }
                    }
                    group("Open", requests.open, empty: "Nothing is open.")
                    group("Finished in the last 90 days", requests.done, empty: "Nothing finished lately.")
                    Section {
                        Text("You are told in the app and by email each time a request moves.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else if let requests {
                    Section { Text(requests.reason ?? "Sign in with your own staff account.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Loading your requests") }
                }
            }
        }
        .glassList()
        .navigationTitle("My requests")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $asking) {
            NavigationStack {
                CampusQuickRequestForm(kind: .workOrder, campusId: nil, requestedBy: nil) { words in
                    sent = words
                    asking = false
                    Task { await load() }
                }
            }
        }
    }

    @ViewBuilder private func group(_ title: String, _ rows: [DistrictWork.Request], empty: String) -> some View {
        Section {
            if rows.isEmpty { Text(empty).foregroundStyle(.secondary) }
            ForEach(rows) { request in
                NavigationLink {
                    WorkOrderJobView(id: request.id)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(request.id) \(request.title)")
                        Text(request.stage).font(.subheadline.weight(.semibold))
                        Text(request.whereWords).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text(title)
        }
    }

    private func load() async {
        do {
            requests = DistrictWork.Requests(json: try await Backend.shared.call(.my_requests, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - The district's list

/// Every work order the person may see, a page at a time, filtered by the server.
struct AllWorkOrdersView: View {
    @State private var filter = DistrictWork.Filter()
    @State private var search = ""
    @State private var page = 1
    @State private var list: DistrictWork.Page?
    @State private var problem: String?
    @State private var naming = false
    @State private var name = ""
    @State private var result: (ok: Bool, words: String)?

    var body: some View {
        List {
            GlassRows {
                if let result {
                    Section { WorkResultRow(result: result) }
                }
                if let list, list.allowed {
                    filters(list)
                    rows(list)
                } else if let list {
                    Section { Text(list.reason ?? "Work orders are not open to you.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Loading work orders") }
                }
            }
        }
        .glassList()
        .navigationTitle("All work orders")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Problem, number or room")
        .onSubmit(of: .search) {
            filter.words = search
        }
        .onChange(of: search) {
            if search.isEmpty { filter.words = "" }
        }
        .onChange(of: filter) {
            page = 1
            Task { await load() }
        }
        .task { await load() }
        .refreshable { await load() }
        .alert("Save this filter", isPresented: $naming) {
            TextField("Name", text: $name)
            Button("Save") {
                Task {
                    result = await sendDistrictWork(.save_work_order_view, DistrictWork.saveViewArgs(name, filter), said: "Saved.")
                    await load()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private func filters(_ l: DistrictWork.Page) -> some View {
        Section {
            Picker("Show", selection: $filter.tab) {
                ForEach(l.tabs, id: \.self) { tab in
                    Text(tab).tag(tab)
                }
            }
            Picker("Campus", selection: $filter.campus) {
                Text("All campuses").tag("")
                ForEach(l.campuses) { campus in
                    Text(campus.name).tag(campus.id)
                }
            }
            Picker("Category", selection: $filter.category) {
                Text("All").tag("")
                ForEach(l.categories, id: \.self) { category in
                    Text(category).tag(category)
                }
            }
            Picker("Priority", selection: $filter.priority) {
                Text("All").tag("")
                ForEach(l.priorities, id: \.self) { priority in
                    Text(priority).tag(priority)
                }
            }
            if l.whole {
                Toggle("Only mine", isOn: Binding(get: { filter.assigned == "me" }, set: { filter.assigned = $0 ? "me" : "" }))
            }
        } header: {
            Text("Filter")
        }
        Section {
            ForEach(l.views) { view in
                Button(view.name) {
                    search = view.filter.words
                    filter = view.filter
                }
                .swipeActions {
                    Button("Remove", role: .destructive) {
                        Task {
                            result = await sendDistrictWork(.delete_work_order_view, DistrictWork.removeViewArgs(view.id), said: "Filter removed.")
                            await load()
                        }
                    }
                }
            }
            Button {
                name = ""
                naming = true
            } label: {
                Label("Save this filter", systemImage: "line.3.horizontal.decrease.circle")
            }
        } header: {
            Text("Saved filters")
        }
    }

    @ViewBuilder private func rows(_ l: DistrictWork.Page) -> some View {
        Section {
            if l.rows.isEmpty { Text("No work orders match.").foregroundStyle(.secondary) }
            ForEach(l.rows) { row in
                NavigationLink(value: Route.workOrder(row.id)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(row.id) \(row.title)")
                        Text(row.stateWords).font(.footnote)
                        Text(row.whoWords).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ShareListButton(stack: "work_orders", screen: "Work orders", records: ListDownload.records(l.rows))
            if l.page < l.pages {
                Button("Next page") {
                    page = l.page + 1
                    Task { await load() }
                }
            }
            if l.page > 1 {
                Button("Previous page") {
                    page = l.page - 1
                    Task { await load() }
                }
            }
        } header: {
            Text(l.countWords)
        }
    }

    private func load() async {
        do {
            list = DistrictWork.Page(json: try await Backend.shared.call(.work_orders_list, DistrictWork.listArgs(filter, page: page)))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}
