import K12StackCore
import MapKit
import SwiftUI

// The Information Technology Stack's screens on the phone (0298), rebuilt for the phone from the website's Technology
// menu: Overview, Equipment, Supplies, Replacement plan, Purchasing, Network, Cybersecurity, Team and Automations.
// Tickets and My work open the app's own ticket screens. Each screen reads the server function the website reads, or
// a reader that returns the same rows the website's row security gives the same person; every change goes through the
// function the website calls, which checks again who may. The IT Director approves a department purchase on the
// decision card with Face ID. Marking an order placed with the vendor and a collector's one-time setup code stay on
// the website. Nothing here is given to Siri, Spotlight, a widget or a notification.

// MARK: - Shared pieces

private func teTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

@MainActor private func teCall(_ call: ServerCall, _ args: JSONValue = .object([:])) async throws -> JSONValue {
    try await Backend.shared.call(call, args)
}

/// Today, as the server writes a day.
private func teToday() -> String { SafetyScreens.day(Date()) }

/// A row's title over one or two quieter lines.
private struct TERow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty {
                Text(detail).font(.footnote).foregroundStyle(tone.isEmpty ? Color.secondary : teTone(tone))
            }
            if !more.isEmpty {
                Text(more).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct TEIntro: View {
    let text: String

    var body: some View {
        Section { Text(text).font(.footnote).foregroundStyle(.secondary) }
    }
}

private struct TEClosed: View {
    let text: String

    var body: some View {
        Section { Text(text).foregroundStyle(.secondary) }
    }
}

/// A step the district keeps on the website, said where the button would be.
private struct TEOnWebsite: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "globe").font(.footnote).foregroundStyle(.secondary)
    }
}

/// A number with what it counts, as the website's tiles show them.
private struct TEFigure: View {
    let label: String
    let value: String
    var sub: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            LabeledContent(label) {
                Text(value).fontWeight(.semibold).foregroundStyle(tone.isEmpty ? Color.primary : teTone(tone))
            }
            if !sub.isEmpty { Text(sub).font(.footnote).foregroundStyle(.secondary) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A recommendation with its reasons behind a disclosure, as the website's ⓘ shows them.
private struct TERecView: View {
    let rec: TechnologyScreens.Rec
    var title: String = "Recommendation"

    var body: some View {
        DisclosureGroup {
            ForEach(Array(rec.reasons.enumerated()), id: \.offset) { _, reason in
                Label {
                    Text(reason.text).font(.footnote)
                } icon: {
                    Image(systemName: reason.ok == true ? "checkmark.circle" : (reason.ok == false ? "xmark.octagon" : "info.circle"))
                        .foregroundStyle(reason.ok == true ? Color.green : (reason.ok == false ? Color.red : Color.secondary))
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(title): \(rec.verdict)").fontWeight(.semibold).foregroundStyle(rec.tone.isEmpty ? Color.primary : teTone(rec.tone))
                if !rec.summary.isEmpty { Text(rec.summary).font(.footnote) }
            }
        }
    }
}

/// A list screen of its own that asks the website's forms: the form opens over it and the screen reads again after.
private struct TEActionHost: ViewModifier {
    @Binding var action: SafetyAction?
    @Binding var note: String?
    let reload: @MainActor () async -> Void

    func body(content: Content) -> some View {
        content.sheet(item: $action) { picked in
            NavigationStack {
                SafetyFormView(action: picked) { words in
                    note = words
                    action = nil
                    Task { await reload() }
                }
            }
        }
    }
}

private struct TENote: View {
    let note: String?
    let problem: String?

    var body: some View {
        if let note {
            Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) }
        }
        if let problem {
            Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
        }
    }
}

// MARK: - Overview

struct TechnologyOverviewView: View {
    var body: some View {
        SafetyPage("Technology overview", closed: "The Technology overview isn't open to you.", load: { () async throws -> TechnologyScreens.Overview? in
            TechnologyScreens.Overview(json: try await teCall(.technology_app_overview))
        }) { o, ask in
            if !o.allowed {
                TEClosed(text: o.reason ?? "The Technology overview isn't open to you.")
            } else {
                TEIntro(text: "Open tickets, what is past due, supplies and purchases waiting on a decision. Every decision comes with a recommendation and its reasons.")
                Section {
                    Button {
                        ask(SafetyAction(TechnologyScreens.newTicketForm(o.ticketForm)))
                    } label: {
                        Label("New ticket", systemImage: "plus.circle")
                    }
                    NavigationLink(value: Route.tickets) {
                        Label("My tickets", systemImage: "wrench.and.screwdriver")
                    }
                    NavigationLink { TechnologyTicketsView() } label: {
                        Label("Every ticket", systemImage: "magnifyingglass")
                    }
                }
                Section("Right now") {
                    TEFigure(label: "Open tickets", value: "\(o.open)", sub: o.openWords)
                    TEFigure(label: "Critical and high", value: "\(o.urgent)", tone: o.urgent > 0 ? "warn" : "")
                    TEFigure(label: "Past due", value: "\(o.pastResponse)", sub: o.responseWords, tone: o.pastResponse > 0 ? "bad" : "")
                    TEFigure(label: "Purchases waiting on IT", value: "\(o.waitingDirector)", sub: "Director approval", tone: o.waitingDirector > 0 ? "warn" : "ok")
                    TEFigure(label: "Supplies at reorder point", value: "\(o.lowSupplies)", tone: o.lowSupplies > 0 ? "warn" : "ok")
                    TEFigure(label: "Resolved", value: "\(o.resolved)", tone: "ok")
                }
                Section("Most urgent") {
                    if o.mostUrgent.isEmpty { Text("Nothing urgent.").foregroundStyle(.secondary) }
                    ForEach(o.mostUrgent) { t in
                        NavigationLink(value: Route.ticket(t.id)) {
                            TERow(title: "\(t.id) · \(t.title)", detail: t.detailWords, tone: t.tone)
                        }
                    }
                }
                if !o.byCampus.isEmpty {
                    Section("Open by campus") {
                        ForEach(o.byCampus) { c in
                            LabeledContent(c.campus, value: "\(c.open)")
                        }
                    }
                }
                Section {
                    if o.purchases.isEmpty { Text("No purchases in progress.").foregroundStyle(.secondary) }
                    ForEach(o.purchases) { p in
                        TERow(title: "\(p.id) · \(p.title)", detail: "\(TechnologyScreens.money(p.amount, cents: true)) · \(p.stageWords)")
                    }
                    NavigationLink { TechnologyPurchasingView() } label: { Text("Open Purchasing") }
                } header: {
                    Text("Purchases in progress")
                }
            }
        }
    }
}

// MARK: - Equipment

struct TechnologyEquipmentView: View {
    @State private var filter = TechnologyScreens.EquipmentFilter()
    @State private var search = ""
    @State private var form: TechnologyScreens.TicketForm?

    var body: some View {
        SafetyPage("Equipment", key: filter.key, closed: "No equipment yet.", load: { () async throws -> TechnologyScreens.EquipmentPage? in
            if form == nil {
                form = TechnologyScreens.Overview(json: try await teCall(.technology_app_overview)).ticketForm
            }
            return TechnologyScreens.EquipmentPage(json: try await teCall(.equipment_search, filter.args))
        }) { page, ask in
            if !page.allowed {
                TEClosed(text: page.reason ?? "Equipment isn't open to you.")
            } else {
                TEIntro(text: "Every device and every piece of network gear in one list: age against expected life, warranty, repairs and what it costs to replace. The priority score feeds the replacement plan.")
                Section {
                    NavigationLink {
                        AssetFindView()
                    } label: {
                        Label("Find it on every list", systemImage: "magnifyingglass")
                    }
                    NavigationLink { TechnologyOtherDevicesView() } label: {
                        Label("Retired and undated", systemImage: "archivebox")
                    }
                }
                if form?.canManageDevices == true, let form {
                    Section {
                        Button {
                            ask(SafetyAction(TechnologyScreens.addDeviceForm(locations: form.locations)))
                        } label: {
                            Label("Add a device", systemImage: "plus.circle")
                        }
                    }
                }
                Section("The numbers") {
                    TEFigure(label: "Items", value: "\(page.count)", sub: "\(TechnologyScreens.big(page.value)) to replace")
                    TEFigure(label: "Past expected life", value: "\(page.pastLife)", sub: TechnologyScreens.big(page.pastLifeCost), tone: page.pastLife > 0 ? "bad" : "ok")
                    TEFigure(label: "Due this year", value: "\(page.dueNext)", sub: TechnologyScreens.big(page.dueNextCost), tone: page.dueNext > 0 ? "warn" : "")
                    TEFigure(label: "Warranty expired", value: "\(page.warrantyExpired)", tone: "warn")
                    TEFigure(label: "Warranty ends in 90 days", value: "\(page.warranty90)", tone: page.warranty90 > 0 ? "warn" : "")
                }
                Section("Show") {
                    Picker("Condition", selection: $filter.flag) {
                        Text("All").tag("")
                        ForEach(TechnologyScreens.EquipmentFilter.flags, id: \.self) { f in
                            let n = page.flags.first { $0.value == f }?.count
                            Text(n.map { "\(f) (\($0))" } ?? f).tag(f)
                        }
                    }
                    Picker("Category", selection: $filter.category) {
                        Text("All").tag("")
                        ForEach(page.categories) { f in Text("\(f.value) (\(f.count))").tag(f.value) }
                    }
                    Picker("Campus", selection: $filter.site) {
                        Text("All").tag("")
                        ForEach(page.sites) { f in Text("\(TechnologyScreens.plain(f.value)) (\(f.count))").tag(f.value) }
                    }
                    Picker("Sort", selection: $filter.sort) {
                        ForEach(TechnologyScreens.EquipmentFilter.sorts) { o in Text(o.label).tag(o.value) }
                    }
                }
                Section {
                    if page.rows.isEmpty { Text("No equipment matches.").foregroundStyle(.secondary) }
                    ForEach(page.rows) { r in
                        NavigationLink { TechnologyEquipmentDetailView(row: r) } label: {
                            TERow(title: "\(r.tag) · \(r.name)", detail: "\(r.flag) · priority \(Int(r.score.rounded()))",
                                  more: [r.category, r.site, r.ageWords].filter { !$0.isEmpty }.joined(separator: " · "), tone: r.flagTone)
                        }
                    }
                    ShareListButton(stack: "technology", screen: "Equipment", records: page.rows.map { r in
                        ListDownload.Record(title: r.tag, detail: r.name, status: r.flag, facts: [["Category", r.category], ["Campus", r.site], ["Age", r.ageWords]])
                    })
                } header: {
                    Text("\(page.total) items · page \(filter.page + 1) of \(filter.pages(page.total))")
                } footer: {
                    Text("Priority (0 to 100) weighs age against expected life (40), expired warranty (15), repairs against replacement cost (25), how much depends on it (20) and whether it is failing now (10).")
                }
                Section {
                    HStack {
                        Button("Previous") { filter.page -= 1 }.disabled(filter.page == 0).buttonStyle(.borderless)
                        Spacer()
                        Button("Next") { filter.page += 1 }.disabled(filter.page + 1 >= filter.pages(page.total)).buttonStyle(.borderless)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Asset tag, hostname, model, serial, campus or room")
        .onSubmit(of: .search) { filter.search = search; filter.page = 0 }
        .onChange(of: search) { _, now in if now.isEmpty, !filter.search.isEmpty { filter.search = ""; filter.page = 0 } }
        .onChange(of: filter.flag) { filter.page = 0 }
        .onChange(of: filter.category) { filter.page = 0 }
        .onChange(of: filter.site) { filter.page = 0 }
        .onChange(of: filter.sort) { filter.page = 0 }
        .privacySensitive()
    }
}

private struct TechnologyEquipmentDetailView: View {
    let row: TechnologyScreens.EquipmentRow

    var body: some View {
        List {
            GlassRows {
                Section {
                    LabeledContent("Category", value: row.category)
                    LabeledContent("Where", value: [row.site, row.assigned].filter { !$0.isEmpty }.joined(separator: " · "))
                    LabeledContent("Model", value: row.model.isEmpty ? "—" : row.model)
                    LabeledContent("Serial", value: row.serial.isEmpty ? "—" : row.serial)
                    LabeledContent("Purchased", value: TechnologyScreens.day(row.purchased))
                    LabeledContent("Expected life", value: "\(TechnologyScreens.figure(row.lifeYears)) years, due FY\(row.dueFY)")
                    LabeledContent("Age", value: row.ageWords)
                    LabeledContent("Warranty", value: row.warrantyWords(today: teToday()))
                    LabeledContent("Status", value: row.status)
                    LabeledContent("Repairs so far", value: TechnologyScreens.money(row.repairs))
                    LabeledContent("Replacement", value: TechnologyScreens.money(row.replacementCost))
                    LabeledContent("Priority", value: "\(Int(row.score.rounded())) of 100")
                    LabeledContent("Condition") { Text(row.flag).foregroundStyle(teTone(row.flagTone)) }
                } footer: {
                    Text("Repairs come from tickets on this device: labor time and supplies used.")
                }
                if !row.isNetwork {
                    Section {
                        NavigationLink { TechnologyDeviceView(tag: row.tag) } label: {
                            Label("Change, move or retire it", systemImage: "pencil")
                        }
                    } footer: {
                        Text("Or open a ticket about it.")
                    }
                }
                if row.isNetwork {
                    Section {
                        NavigationLink { TechnologyNodeView(id: row.ref) } label: {
                            Label("Open it in Network", systemImage: "network")
                        }
                    } footer: {
                        Text("The network command center is for whoever may see network health.")
                    }
                }
            }
        }
        .glassList()
        .navigationTitle(row.tag)
        .navigationBarTitleDisplayMode(.inline)
        .privacySensitive()
    }
}

/// One device: what it is, and for whoever may, changing it, moving it, retiring it or putting it back (0786).
struct TechnologyDeviceView: View {
    let tag: String
    @State private var form: TechnologyScreens.TicketForm?

    var body: some View {
        SafetyPage(tag, closed: "This device isn't open to you.", load: { () async throws -> TechnologyScreens.Device? in
            if form == nil {
                form = try? TechnologyScreens.Overview(json: await teCall(.technology_app_overview)).ticketForm
            }
            return TechnologyScreens.Device(json: try await teCall(.it_device, .object(["p_tag": .string(tag)])))
        }) { d, ask in
            if !d.allowed {
                TEClosed(text: d.reason ?? "This device isn't open to you.")
            } else {
                Section(d.name) {
                    LabeledContent("Category", value: d.category.isEmpty ? "Device" : d.category)
                    LabeledContent("Where", value: d.place)
                    LabeledContent("Status", value: d.statusWords)
                    LabeledContent("Model", value: d.model.isEmpty ? "—" : d.model)
                    LabeledContent("Serial", value: d.serial.isEmpty ? "—" : d.serial)
                    LabeledContent("Purchased", value: d.purchased.isEmpty ? "No date yet" : TechnologyScreens.day(d.purchased))
                    LabeledContent("Warranty ends", value: d.warrantyEnds.isEmpty ? "None" : TechnologyScreens.day(d.warrantyEnds))
                    LabeledContent("Expected life", value: "\(d.lifeYears) years")
                    LabeledContent("Open tickets", value: "\(d.openTickets)")
                }
                if d.isRetired {
                    Section("Retired") {
                        TERow(title: d.retiredWhy.isEmpty ? "No reason on file" : d.retiredWhy, detail: d.retiredOn.isEmpty ? "" : TechnologyScreens.day(d.retiredOn))
                    }
                }
                if !d.isRetired, let form {
                    Section {
                        Button {
                            ask(SafetyAction(TechnologyScreens.newTicketForm(form, device: d.tag)))
                        } label: {
                            Label("New ticket for this device", systemImage: "plus.circle")
                        }
                    }
                }
                if d.mayChange {
                    Section {
                        if d.isRetired {
                            Button("Put it back in service") { ask(SafetyAction(TechnologyScreens.restoreDeviceForm(d))) }
                        } else {
                            Button("Change or move it") { ask(SafetyAction(TechnologyScreens.changeDeviceForm(d))) }
                            Button("Retire it", role: .destructive) { ask(SafetyAction(TechnologyScreens.retireDeviceForm(d))) }
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

/// Retired devices, and ones with no purchase date, which Equipment can't age (it_find_devices, 0786).
struct TechnologyOtherDevicesView: View {
    @State private var show = "Retired"
    @State private var search = ""
    @State private var words = ""
    @State private var page = 0

    var body: some View {
        SafetyPage("Not in Equipment", key: "\(show)|\(words)|\(page)", closed: "The device list isn't open to you.", load: { () async throws -> TechnologyScreens.FoundDevices? in
            TechnologyScreens.FoundDevices(json: try await teCall(.it_find_devices, TechnologyScreens.findArgs(words, show: show, page: page)))
        }) { found, _ in
            if !found.allowed {
                TEClosed(text: found.reason ?? "The device list isn't open to you.")
            } else {
                TEIntro(text: "Retired devices, and ones with no purchase date, which can't be aged or planned. Open one to change it.")
                Section {
                    Picker("Show", selection: $show) {
                        ForEach(TechnologyScreens.otherLists, id: \.self) { l in Text(l).tag(l) }
                    }
                }
                Section {
                    if found.rows.isEmpty { Text("None.").foregroundStyle(.secondary) }
                    ForEach(found.rows) { d in
                        NavigationLink { TechnologyDeviceView(tag: d.tag) } label: {
                            TERow(title: "\(d.tag) · \(d.name)", detail: d.detail)
                        }
                    }
                } header: {
                    Text("\(found.total) devices")
                }
                Section {
                    HStack {
                        Button("Previous") { page -= 1 }.disabled(page == 0).buttonStyle(.borderless)
                        Spacer()
                        Button("Next") { page += 1 }.disabled((page + 1) * TechnologyScreens.otherPageSize >= found.total).buttonStyle(.borderless)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Asset tag, name, serial or place")
        .onSubmit(of: .search) { words = search; page = 0 }
        .onChange(of: search) { _, now in if now.isEmpty, !words.isEmpty { words = ""; page = 0 } }
        .onChange(of: show) { page = 0 }
        .privacySensitive()
    }
}

/// Every ticket this person may see, searched and paged on the server (it_tickets_page, 0786).
struct TechnologyTicketsView: View {
    @State private var filter = ITTicketFilter()
    @State private var search = ""

    var body: some View {
        SafetyPage("Every ticket", key: filter.key, closed: "Tickets aren't open to you.", load: { () async throws -> ITTicketPage? in
            ITTicketPage(json: try await teCall(.it_tickets_page, filter.args))
        }) { page, _ in
            if !page.allowed {
                TEClosed(text: page.reason ?? "Tickets aren't open to you.")
            } else {
                Section {
                    Picker("Show", selection: $filter.show) {
                        ForEach(ITTicketFilter.lists, id: \.self) { l in Text(l).tag(l) }
                    }
                    Picker("Campus", selection: $filter.campus) {
                        Text("All campuses").tag("")
                        ForEach(page.campuses) { c in Text(c.name).tag(c.id) }
                    }
                }
                Section {
                    if page.rows.isEmpty { Text("No tickets match.").foregroundStyle(.secondary) }
                    ForEach(page.rows) { ticket in
                        NavigationLink(value: Route.ticket(ticket.id)) { ITTicketRow(ticket: ticket) }
                    }
                } header: {
                    Text("\(page.total) tickets · page \(filter.page + 1) of \(filter.pages(page.total))")
                }
                Section {
                    HStack {
                        Button("Previous") { filter.page -= 1 }.disabled(filter.page == 0).buttonStyle(.borderless)
                        Spacer()
                        Button("Next") { filter.page += 1 }.disabled(filter.page + 1 >= filter.pages(page.total)).buttonStyle(.borderless)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Words, a reply, the fix, a tag or a name")
        .onSubmit(of: .search) { filter.search = search; filter.page = 0 }
        .onChange(of: search) { _, now in if now.isEmpty, !filter.search.isEmpty { filter.search = ""; filter.page = 0 } }
        .onChange(of: filter.show) { filter.page = 0 }
        .onChange(of: filter.campus) { filter.page = 0 }
        .privacySensitive()
    }
}

// MARK: - Supplies

struct TechnologySuppliesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        SafetyPage("Supplies", closed: "No supplies yet.", load: { () async throws -> TechnologyScreens.Supplies? in
            TechnologyScreens.Supplies(json: try await teCall(.technology_app_supplies))
        }) { s, ask in
            if !s.allowed {
                TEClosed(text: s.reason ?? "Supplies aren't open to you.")
            } else {
                TEIntro(text: "Stock in the technology depot. Each supply gets a recommendation from how fast it is used, how long delivery takes and what is already on order.")
                Section("The numbers") {
                    TEFigure(label: "Supplies", value: "\(s.items.count)")
                    TEFigure(label: "Need action", value: "\(s.needAction.count)", tone: s.needAction.isEmpty ? "ok" : "warn")
                    TEFigure(label: "Reorder now", value: "\(s.reorderNow)", tone: s.reorderNow > 0 ? "bad" : "")
                    TEFigure(label: "On order", value: "\(s.onOrder)")
                    TEFigure(label: "Stock value", value: TechnologyScreens.money(s.stockValue))
                }
                Section("Recommended actions") {
                    if s.needAction.isEmpty { Text("Nothing needs attention. Every supply fits how fast it is used.").foregroundStyle(.secondary) }
                    ForEach(s.needAction) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            TERow(title: item.name, detail: item.stockWords, more: item.coverWords, tone: item.short ? "bad" : "")
                            TERecView(rec: item.rec)
                            HStack {
                                if s.mayRequest(item) {
                                    Button("Request \(TechnologyScreens.figure(item.reorderQty))") { ask(SafetyAction(TechnologyScreens.restockForm(item))) }
                                        .buttonStyle(.borderless)
                                }
                                if s.mayAdjust(item) {
                                    Button("Adjust reorder point") { ask(SafetyAction(TechnologyScreens.adjustForm(item))) }
                                        .buttonStyle(.borderless)
                                }
                            }
                            if !s.canRequest && !s.canAdjust {
                                Text("Someone with \"Request purchases\" can act on this.").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("All supplies") {
                    if s.items.isEmpty { Text("No supplies yet. Load the Technology supplies sheet on Import, or add one.").foregroundStyle(.secondary) }
                    if s.canAdjust {
                        Button("Add a supply") { ask(SafetyAction(TechnologyScreens.addSupplyForm(finance: app.me?.isOff("business_office") != true))) }
                    }
                    ForEach(s.items) { item in
                        DisclosureGroup {
                            LabeledContent("Order quantity", value: TechnologyScreens.figure(item.reorderQty))
                            LabeledContent("Used, 90 days", value: TechnologyScreens.figure(item.used90))
                            LabeledContent("Days of stock", value: item.coverDays.map { String($0) } ?? "—")
                            LabeledContent("Delivery", value: TechnologyScreens.count(item.leadDays, "day", "days"))
                            LabeledContent("Unit cost", value: TechnologyScreens.money(item.unitCost, cents: true))
                            if item.openRequest != nil { Text("On order.").font(.footnote).foregroundStyle(.secondary) }
                            if s.canAdjust {
                                Button("Adjust after a count") { ask(SafetyAction(TechnologyScreens.adjustForm(item))) }
                            }
                        } label: {
                            TERow(title: item.name, detail: "\(item.stockWords) · \(item.rec.verdict)",
                                  tone: item.rec.tone == "ok" ? "" : item.rec.tone)
                        }
                    }
                    ShareListButton(stack: "technology", screen: "Supplies", records: ListDownload.records(s.items))
                }
                Section("Recently used") {
                    if s.used.isEmpty { Text("Nothing used yet.").foregroundStyle(.secondary) }
                    ForEach(s.used) { u in
                        TERow(title: u.supply, detail: u.words)
                    }
                }
                .privacySensitive()
            }
        }
    }
}

// MARK: - Replacement plan

private let teGroupColors: [Color] = [.blue, .teal, .orange, .purple, .pink]

/// One year's replacement spend as a bar in the five groups' colors, with its total.
private struct TESpendBar: View {
    let year: TechnologyScreens.SpendYear
    let most: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(year.label).fontWeight(.semibold)
                Text(year.sub).font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Text(TechnologyScreens.big(year.total))
            }
            GeometryReader { geo in
                HStack(spacing: 0) {
                    ForEach(Array(year.groups.enumerated()), id: \.offset) { i, v in
                        Rectangle().fill(teGroupColors[i % teGroupColors.count])
                            .frame(width: max(0, geo.size.width * v / most))
                    }
                }
            }
            .frame(height: 10)
            .clipShape(RoundedRectangle(cornerRadius: 3))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(year.label): \(TechnologyScreens.money(year.total))")
    }
}

struct TechnologyReplacementView: View {
    var body: some View {
        SafetyPage("Replacement plan", closed: "The replacement plan isn't open to you.", load: { () async throws -> TechnologyScreens.Replacement? in
            TechnologyScreens.Replacement(json: try await teCall(.technology_app_replacement))
        }) { r, ask in
            if !r.allowed {
                TEClosed(text: r.reason ?? "The replacement plan isn't open to you.")
            } else {
                let f = r.forecast
                TEIntro(text: "What is past its life now, what comes due each year, and plans that fit it to a budget. Plans are scheduled by risk, so the equipment most likely to take a campus down is funded first.")
                Section("The numbers") {
                    TEFigure(label: "Backlog now", value: TechnologyScreens.big(f.backlogCost), sub: "\(f.backlogCount) items past their life", tone: f.backlogCount > 0 ? "bad" : "ok")
                    TEFigure(label: "Critical in the backlog", value: "\(f.critical)", sub: "core network and power", tone: f.critical > 0 ? "bad" : "ok")
                    TEFigure(label: "Comes due in 5 years", value: TechnologyScreens.big(f.due5), sub: "FY\(f.currentFY) to FY\(f.currentFY + 4)")
                    TEFigure(label: "Yearly spend to catch up", value: TechnologyScreens.big(f.needPerYear), sub: "backlog plus 5 years, spread evenly")
                }
                Section {
                    ForEach(f.years) { y in TESpendBar(year: y, most: f.maxYear) }
                    HStack(spacing: 10) {
                        ForEach(Array(TechnologyScreens.groups.enumerated()), id: \.offset) { i, g in
                            Label { Text(g).font(.caption2) } icon: { Circle().fill(teGroupColors[i]).frame(width: 8, height: 8) }
                        }
                    }
                } header: {
                    Text("Spend by year")
                } footer: {
                    Text("Replacement cost at today's prices.")
                }
                Section("Where the backlog is") {
                    if f.bySite.isEmpty { Text("Nothing past its life.").foregroundStyle(.secondary) }
                    ForEach(f.bySite) { s in
                        TERow(title: s.site, detail: "\(s.backlog) past life · \(TechnologyScreens.money(s.backlogCost)) backlog · \(TechnologyScreens.money(s.dueCost)) due in 5 years")
                    }
                    ShareListButton(stack: "technology", screen: "Replacement plan", records: ListDownload.records(f.bySite))
                }
                Section("Highest risk") {
                    ForEach(f.topRisk) { e in
                        NavigationLink { TechnologyEquipmentDetailView(row: e) } label: {
                            TERow(title: e.tag, detail: "\(e.name) · \(e.site)", more: "\(e.ageWords) · \(TechnologyScreens.money(e.replacementCost)) · priority \(Int(e.score.rounded()))")
                        }
                    }
                    ShareListButton(stack: "technology", screen: "Replacement plan", records: ListDownload.records(f.topRisk))
                }
                Section {
                    if r.canBuild {
                        Button {
                            ask(SafetyAction(TechnologyScreens.buildPlanForm(f)))
                        } label: {
                            Label("Build a plan", systemImage: "plus.circle")
                        }
                    }
                    if r.plans.isEmpty { Text("No plans yet. Build one from a yearly budget.").foregroundStyle(.secondary) }
                } header: {
                    Text("Plans")
                } footer: {
                    if r.canBuild {
                        Text("The plan schedules every item that is past its life or comes due within the plan, in priority order, into the first year with budget left.")
                    }
                }
                ForEach(r.plans) { p in
                    TEPlanSection(plan: p, canAdopt: r.canAdopt, canArchive: r.canArchive, ask: ask)
                }
            }
        }
    }
}

private struct TEPlanSection: View {
    let plan: TechnologyScreens.Plan
    let canAdopt: Bool
    let canArchive: Bool
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            TERow(title: plan.name, detail: "\(plan.status) · \(plan.budgetWords)", more: "\(plan.id) · \(plan.strategy) · \(TechnologyScreens.day(plan.created))",
                  tone: plan.status == "Adopted" ? "ok" : (plan.status == "Draft" ? "warn" : ""))
            ForEach(plan.years) { y in
                LabeledContent("FY\(y.fy)", value: "\(TechnologyScreens.big(y.planned)) of \(TechnologyScreens.big(y.budget)) · \(y.count) items")
            }
            LabeledContent("Funded", value: TechnologyScreens.big(plan.funded))
            LabeledContent("Unfunded") {
                Text("\(TechnologyScreens.big(plan.unfunded)) · \(plan.unfundedCount) items").foregroundStyle(plan.unfunded > 0 ? Color.red : Color.primary)
            }
            LabeledContent("Backlog cleared", value: plan.backlogWords)
            LabeledContent("Needed to keep pace", value: "\(TechnologyScreens.money(plan.neededPerYear)) a year")
            if let rec = plan.rec { TERecView(rec: rec) }
            NavigationLink { TechnologyPlanLinesView(plan: plan) } label: { Text("See the \(plan.items) items") }
            if plan.status != "Adopted" && canAdopt {
                Button("Adopt plan") { ask(SafetyAction(TechnologyScreens.adoptForm(plan))) }
            }
            if plan.status != "Archived" && canArchive {
                Button("Archive", role: .destructive) { ask(SafetyAction(TechnologyScreens.archiveForm(plan))) }
            }
        } header: {
            Text(plan.id)
        }
    }
}

private struct TechnologyPlanLinesView: View {
    let plan: TechnologyScreens.Plan
    @State private var lines: TechnologyScreens.PlanLines?
    @State private var problem: String?
    @State private var year: Int?
    @State private var picked = false

    var body: some View {
        List {
            GlassRows {
                if let lines, lines.allowed {
                    Section {
                        Picker("Year", selection: $year) {
                            ForEach(lines.years, id: \.self) { fy in
                                Text("\(fy.map { "FY\($0)" } ?? "Unfunded") (\(lines.lines(in: fy).count))").tag(fy)
                            }
                        }
                    }
                    let shown = lines.lines(in: year)
                    let drawn: [TechnologyScreens.PlanLine] = Array(shown.prefix(400))
                    Section {
                        ForEach(drawn) { l in
                            TERow(title: "\(l.tag) \(l.name)", detail: "\(l.plannedWords) · due FY\(l.dueFY) · \(TechnologyScreens.money(l.cost)) · priority \(Int(l.score.rounded()))",
                                  more: [TechnologyScreens.group(l.category), l.site, l.reason].filter { !$0.isEmpty }.joined(separator: " · "),
                                  tone: l.fy == nil ? "bad" : "")
                        }
                        ShareListButton(stack: "technology", screen: "Replacement plan", records: ListDownload.records(drawn))
                    } footer: {
                        if shown.count > 400 { Text("Showing the first 400 of \(shown.count).") }
                    }
                } else if let lines {
                    TEClosed(text: lines.reason ?? "This plan isn't open to you.")
                } else if let problem {
                    TENote(note: nil, problem: problem)
                } else {
                    Section { ProgressView("Loading the plan") }
                }
            }
        }
        .glassList()
        .navigationTitle("\(plan.id) · \(plan.items) items")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            do {
                let got = TechnologyScreens.PlanLines(json: try await teCall(.technology_app_plan_lines, .object(["p_plan": .string(plan.id)])))
                lines = got
                if !picked { year = got.years.first ?? nil; picked = true }
            } catch {
                problem = Assistant.message(error)
            }
        }
    }
}

// MARK: - Purchasing

struct TechnologyPurchasingView: View {
    var body: some View {
        SafetyPage("Purchasing", closed: "No purchases yet.", load: { () async throws -> TechnologyScreens.Purchasing? in
            TechnologyScreens.Purchasing(json: try await teCall(.technology_app_purchasing))
        }) { p, ask in
            if !p.allowed {
                TEClosed(text: p.reason ?? "Purchasing isn't open to you.")
            } else {
                TEIntro(text: p.outside
                    ? "Each request goes to the IT Director, then to your own purchasing office. K12 Stack does not check your budget or procurement law here, because Business and Finance is not on. Write the order number down when they place it, and receive it when it arrives: the stock goes up by itself."
                    : "Supplies reorder themselves. Each request goes to the IT Director, then Finance, then whoever has IT purchasing rights. At every step the system checks the rules first and recommends a decision.")
                TEPurchaseSection(title: "Waiting for the IT Director", lead: "The Director approves the department's purchases, with Face ID on the phone. Budget, spending pace, quantity against recent use and duplicates are checked first.",
                                  empty: "Nothing waiting for the IT Director.", list: p.at("department"), p: p, ask: ask)
                if !p.outside || !p.at("finance").isEmpty {
                    TEPurchaseSection(title: "With Finance", lead: TechnologyScreens.financeStep, empty: "Nothing with Finance.", list: p.at("finance"), p: p, ask: ask)
                }
                TEPurchaseSection(title: p.outside ? "Send out for ordering" : "Ready to order",
                                  lead: p.outside ? "Approved by the department. Send it to your purchasing office." : "The purchase order is approved and the money is set aside. Whoever has IT purchasing rights places the order.",
                                  empty: "Nothing to order.", list: p.at("order"), p: p, ask: ask)
                TEPurchaseSection(title: "On order", lead: "Receive an order when it arrives. Stock restocks automatically and Accounts Payable can match the invoice.",
                                  empty: "Nothing on order.", list: p.at("ordered"), p: p, ask: ask)
                Section("Finished and stopped") {
                    if p.finished.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
                    ForEach(p.finished) { r in
                        TERow(title: "\(r.id) · \(r.title)", detail: "\(TechnologyScreens.money(r.amount, cents: true)) · \(r.stage == "received" ? "Received" : r.status)", more: r.note)
                    }
                    ShareListButton(stack: "technology", screen: "Purchasing", records: ListDownload.records(p.finished))
                }
            }
        }
    }
}

private struct TEPurchaseSection: View {
    let title: String
    let lead: String
    let empty: String
    let list: [TechnologyScreens.Request]
    let p: TechnologyScreens.Purchasing
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            if list.isEmpty { Text(empty).foregroundStyle(.secondary) }
            ForEach(list) { r in
                VStack(alignment: .leading, spacing: 6) {
                    TERow(title: r.title, detail: "\(TechnologyScreens.money(r.amount, cents: true)) · \(r.refWords)", more: r.detailWords)
                    Text("Step \(min(r.stepsDone + 1, 5)) of 5: \(r.outside && r.stage == "order" ? "Sent out" : TechnologyScreens.stageWords(r.stage))").font(.footnote).foregroundStyle(.secondary)
                    if !r.note.isEmpty || !r.requestedBy.isEmpty {
                        Text([r.note, r.requestedBy.isEmpty ? "" : "Requested by \(r.requestedBy)."].filter { !$0.isEmpty }.joined(separator: " "))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if let c = r.confirmation { Text("Vendor confirmation \(c).").font(.footnote).foregroundStyle(.secondary) }
                    if let rec = r.rec { TERecView(rec: rec) }
                    actions(r)
                }
            }
        } header: {
            Text(title)
        } footer: {
            if !list.isEmpty { Text(lead) }
        }
    }

    @ViewBuilder private func actions(_ r: TechnologyScreens.Request) -> some View {
        if let item = r.workItem {
            NavigationLink(value: Route.decide(item)) {
                Label(r.stage == "department" ? "Approve or return it" : "Decide it", systemImage: "faceid")
            }
        } else if r.stage == "order" {
            TEOnWebsite(text: r.outside ? TechnologyScreens.outsideOnWebsite : TechnologyScreens.orderOnWebsite)
        } else if r.stage == "ordered", p.canReceive, let form = TechnologyScreens.receiveForm(r) {
            Button("Receive") { ask(SafetyAction(form)) }.buttonStyle(.borderless)
        } else if let waiting = p.waitingWords(r) {
            Text(waiting).font(.footnote).foregroundStyle(.secondary)
        } else if r.stage == "department" || r.stage == "finance" {
            Text("It isn't on your list: you asked for it, or it is over your approval limit.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

// MARK: - Network

struct TechnologyNetworkView: View {
    var body: some View {
        SafetyPage("Network", closed: "Network health is for the Network Administrator and the IT Director.", load: { () async throws -> TechnologyScreens.NetOverview? in
            TechnologyScreens.NetOverview(json: try await teCall(.net_overview))
        }) { o, ask in
            if !o.allowed {
                TEClosed(text: o.reason ?? "Network health is visible to the Network Administrator and the IT Director. Ask the IT Director to allow \"See network health\" for you in Team.")
            } else {
                if o.demo {
                    TEIntro(text: TechnologyScreens.NetOverview.demoWords)
                }
                if !o.watched {
                    Section("Not watched yet") {
                        TEFigure(label: "Devices on the map", value: "\(o.total)", sub: "at \(o.sitesCount) places")
                        TEFigure(label: "Battery units", value: "\(o.upsTotal)")
                        Text(TechnologyScreens.NetOverview.notWatched).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if o.watched {
                Section("Health") {
                    TEFigure(label: "Health", value: "\(TechnologyScreens.figure(o.health))%", tone: o.health >= 98 ? "ok" : (o.health >= 94 ? "warn" : "bad"))
                    TEFigure(label: "Devices", value: o.upWords, sub: o.problemWords, tone: o.down > 0 ? "bad" : "ok")
                    TEFigure(label: "Availability", value: "\(TechnologyScreens.figure(o.availability))%")
                    TEFigure(label: "Internet", value: TechnologyScreens.speed(o.wanMbps), sub: o.wanWords)
                    TEFigure(label: "Power", value: "\(o.upsOnBattery) on battery", sub: o.upsWords, tone: o.upsOnBattery > 0 ? "bad" : "")
                    TEFigure(label: "Campuses", value: "\(o.sitesCount)", sub: TechnologyScreens.count(o.clients, "client", "clients") + " connected")
                }
                }
                Section {
                    NavigationLink { TechnologyNetDevicesView(site: "", siteName: "") } label: { Label("Find a device", systemImage: "magnifyingglass") }
                    NavigationLink { TechnologyUPSView() } label: { Label("Power and UPS", systemImage: "bolt.batteryblock") }
                    NavigationLink { TechnologyNetMapView(sites: o.sites, watched: o.watched) } label: { Label("Campus map", systemImage: "map") }
                    NavigationLink { TechnologyDiscoveryView() } label: { Label("Discover", systemImage: "dot.radiowaves.left.and.right") }
                }
                Section {
                    if o.incidents.isEmpty { Text(o.watched ? "No open alerts." : "Not watched yet, so no alerts are raised.").foregroundStyle(.secondary) }
                    ForEach(o.incidents) { a in
                        VStack(alignment: .leading, spacing: 6) {
                            NavigationLink { TechnologyNodeView(id: a.node) } label: {
                                TERow(title: "\(a.kind): \(a.hostname)", detail: a.placeWords,
                                      more: [a.message, a.foldedWords ?? "", a.acknowledged ? "Acknowledged" : "", a.ticket ?? ""].filter { !$0.isEmpty }.joined(separator: " · "),
                                      tone: a.tone)
                            }
                            if o.canManage && (!a.acknowledged || a.ticket == nil) {
                                HStack {
                                    if !a.acknowledged {
                                        Button("Acknowledge") { ask(SafetyAction(TechnologyScreens.ackForm(a.id, hostname: a.hostname))) }.buttonStyle(.borderless)
                                    }
                                    if a.ticket == nil {
                                        Button("Open a ticket") { ask(SafetyAction(TechnologyScreens.netTicketForm(a.id, hostname: a.hostname))) }.buttonStyle(.borderless)
                                    }
                                }
                                .font(.footnote)
                            }
                        }
                    }
                } header: {
                    Text("Alerts, one per root cause")
                } footer: {
                    Text("When a switch goes down, everything behind it becomes unreachable. Those devices are counted on the switch's alert, so the first thing you see is the thing to fix.")
                }
                if !o.upsWatch.isEmpty {
                    Section("UPS to watch") {
                        ForEach(o.upsWatch) { u in
                            NavigationLink { TechnologyNodeView(id: u.id) } label: {
                                TERow(title: u.hostname, detail: u.rec.map { "\($0.verdict): \($0.summary)" } ?? "", more: u.placeWords, tone: u.rec?.tone ?? "")
                            }
                        }
                    }
                }
                if !o.topLinks.isEmpty {
                    Section("Busiest uplinks") {
                        ForEach(o.topLinks) { l in
                            TERow(title: "\(l.util)% used", detail: l.words, more: l.site, tone: l.tone)
                        }
                    }
                }
                Section(o.watched ? "Campuses, problems first" : "Campuses") {
                    ForEach(o.sitesProblemsFirst) { s in
                        NavigationLink { TechnologyNetDevicesView(site: s.id, siteName: s.name) } label: {
                            TERow(title: s.name, detail: s.words, tone: s.problems > 0 ? s.tone : "")
                        }
                    }
                }
            }
        }
    }
}

private struct TechnologyNetMapView: View {
    let sites: [TechnologyScreens.NetSite]
    var watched: Bool = true
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        List {
            GlassRows {
                Section {
                    Map(position: $camera) {
                        ForEach(sites.filter { $0.lat != nil && $0.lng != nil }) { s in
                            Marker(s.name, systemImage: s.problems > 0 ? "exclamationmark.triangle.fill" : "building.2",
                                   coordinate: CLLocationCoordinate2D(latitude: s.lat ?? 0, longitude: s.lng ?? 0))
                                .tint(teTone(watched ? s.tone : ""))
                        }
                    }
                    .frame(height: 380)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Map of \(sites.count) campuses")
                } footer: {
                    Text(watched ? "Each campus in red or amber has something down, degraded or on battery. Open a campus below for its devices."
                                 : "K12 Stack doesn't check whether these devices are up. Open a campus below for its devices.")
                }
                Section {
                    ForEach(sites.sorted { $0.name < $1.name }) { s in
                        NavigationLink { TechnologyNetDevicesView(site: s.id, siteName: s.name) } label: {
                            TERow(title: s.name, detail: s.words, tone: s.problems > 0 ? s.tone : "")
                        }
                    }
                }
            }
        }
        .glassList()
        .navigationTitle("Campus map")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct TechnologyNetDevicesView: View {
    let site: String
    let siteName: String
    @State private var search = ""
    @State private var query = ""
    @State private var kind = ""
    @State private var status = ""
    @State private var page = 0

    var body: some View {
        SafetyPage(siteName.isEmpty ? "Find a device" : siteName, key: [query, kind, status, String(page)].joined(separator: "|"), closed: "No devices.", load: { () async throws -> TechnologyScreens.NetSearch? in
            TechnologyScreens.NetSearch(json: try await teCall(.net_search, TechnologyScreens.netSearchArgs(search: query, site: site, kind: kind, status: status, page: page)))
        }) { r, _ in
            if !r.allowed {
                TEClosed(text: r.reason ?? "Network health isn't open to you.")
            } else {
                Section("Show") {
                    Picker("Kind", selection: $kind) {
                        Text("All kinds").tag("")
                        ForEach(r.kinds) { f in Text("\(f.value) (\(f.count))").tag(f.value) }
                    }
                    Picker("Status", selection: $status) {
                        Text("Any status").tag("")
                        Text("Problems").tag("Problems")
                        ForEach(r.statuses) { f in Text("\(f.value) (\(f.count))").tag(f.value) }
                    }
                }
                Section {
                    if r.rows.isEmpty { Text("No devices match.").foregroundStyle(.secondary) }
                    ForEach(r.rows) { d in
                        NavigationLink { TechnologyNodeView(id: d.id) } label: {
                            TERow(title: d.hostname, detail: [d.status, d.loadWords].filter { !$0.isEmpty }.joined(separator: " · "),
                                  more: [d.detailWords, d.placeWords, d.mac.isEmpty ? "" : "MAC \(d.mac)", d.parent.isEmpty ? "" : "uplink \(d.parent)"]
                                      .filter { !$0.isEmpty }.joined(separator: " · "),
                                  tone: d.status == "Up" ? "" : d.tone)
                        }
                    }
                } header: {
                    Text("\(r.total) devices · page \(page + 1) of \(max(1, (r.total + 49) / 50))")
                }
                Section {
                    HStack {
                        Button("Previous") { page -= 1 }.disabled(page == 0).buttonStyle(.borderless)
                        Spacer()
                        Button("Next") { page += 1 }.disabled(page + 1 >= max(1, (r.total + 49) / 50)).buttonStyle(.borderless)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Hostname, IP, MAC, model, serial, closet or campus")
        .onSubmit(of: .search) { query = search; page = 0 }
        .onChange(of: search) { _, now in if now.isEmpty, !query.isEmpty { query = ""; page = 0 } }
        .onChange(of: kind) { page = 0 }
        .onChange(of: status) { page = 0 }
    }
}

private struct TechnologyUPSView: View {
    @State private var search = ""
    @State private var query = ""
    @State private var verdict = ""

    var body: some View {
        SafetyPage("Power and UPS", key: query + "|" + verdict, closed: "No UPS units.", load: { () async throws -> TechnologyScreens.UPSList? in
            TechnologyScreens.UPSList(json: try await teCall(.net_ups_list, TechnologyScreens.upsArgs(search: query, site: "", verdict: verdict)))
        }) { u, _ in
            if !u.allowed {
                TEClosed(text: u.reason ?? "Network health isn't open to you.")
            } else {
                Section {
                    TEFigure(label: "UPS units", value: "\(u.total)", sub: "powering \(u.protected) devices")
                    TEFigure(label: "On battery now", value: "\(u.onBattery)", tone: u.onBattery > 0 ? "bad" : "ok")
                    TEFigure(label: "Shortest runtime", value: u.minRuntime.map { "\($0) min" } ?? "None reported", sub: u.minRuntime == nil ? "" : "median \(u.medianRuntime) min",
                             tone: (u.minRuntime ?? 99) < 10 ? "bad" : (u.minRuntime == nil ? "" : "warn"))
                    TEFigure(label: "Replace battery now", value: "\(u.replace)", sub: "about \(TechnologyScreens.money(u.replaceCost))", tone: u.replace > 0 ? "bad" : "ok")
                    TEFigure(label: "Batteries due in 6 months", value: "\(u.plan)", sub: "about \(TechnologyScreens.money(u.planCost))", tone: u.plan > 0 ? "warn" : "ok")
                } footer: {
                    Text("Runtime is projected from each UPS's present load and its battery's age; a UPS's own estimate often runs high on an old battery.")
                }
                Section {
                    Picker("Recommendation", selection: $verdict) {
                        Text("All").tag("")
                        ForEach(u.verdicts) { f in Text("\(f.value) (\(f.count))").tag(f.value) }
                    }
                }
                Section {
                    ForEach(u.rows.prefix(300)) { x in
                        NavigationLink { TechnologyNodeView(id: x.id) } label: {
                            TERow(title: x.hostname, detail: x.rec.map { "\($0.verdict): \($0.summary)" } ?? "", more: "\(x.placeWords) · \(x.detailWords)",
                                  tone: x.rec?.tone ?? "")
                        }
                    }
                } footer: {
                    if u.rows.count > 300 { Text("Showing the first 300 of \(u.rows.count). Search to narrow it.") }
                }
            }
        }
        .searchable(text: $search, prompt: "UPS, campus, closet or model")
        .onSubmit(of: .search) { query = search }
        .onChange(of: search) { _, now in if now.isEmpty, !query.isEmpty { query = "" } }
    }
}

/// One device in the command center, as the website's inspector shows it, with its alerts and maintenance.
struct TechnologyNodeView: View {
    let id: String

    var body: some View {
        SafetyPage("Device", key: id, closed: "This device isn't open to you.", load: { () async throws -> TechnologyScreens.Node? in
            TechnologyScreens.Node(json: try await teCall(.net_node, TechnologyScreens.nodeArgs(id)))
        }) { n, ask in
            if !n.allowed {
                TEClosed(text: n.reason ?? "Network health is visible to the Network Administrator and the IT Director.")
            } else {
                Section {
                    TERow(title: n.hostname, detail: n.notChecked ? "Not checked" : "\(n.status) since \(TechnologyScreens.day(n.statusSince))", more: n.placeWords, tone: n.tone)
                    if n.path.count > 1 {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Path to the core").font(.footnote).foregroundStyle(.secondary)
                            ForEach(n.path) { hop in
                                if hop.id == n.id {
                                    Text(hop.hostname).fontWeight(.semibold)
                                } else {
                                    NavigationLink { TechnologyNodeView(id: hop.id) } label: {
                                        Text("\(hop.hostname) · \(hop.status)").foregroundStyle(hop.status == "Up" || hop.status == "Not checked" ? Color.primary : Color.red)
                                    }
                                }
                            }
                        }
                    }
                }
                if n.notChecked {
                    Section {
                        Text("Found by discovery. K12 Stack doesn't check whether it is up, so there is no uptime to show.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                Section {
                    LabeledContent("24 hours", value: n.uptimeWords(n.uptime24))
                    LabeledContent("7 days", value: n.uptimeWords(n.uptime7))
                    LabeledContent("30 days", value: n.uptimeWords(n.uptime30))
                    LabeledContent(n.kind == "Access point" ? "Clients" : "CPU", value: n.loadWords)
                } header: {
                    Text("Uptime")
                } footer: {
                    Text("Uptime counts outages of this device and of anything between it and the core.")
                }
                }
                if n.canManage && !n.openEvents.isEmpty {
                    Section("Open alerts") {
                        ForEach(n.openEvents) { e in
                            VStack(alignment: .leading, spacing: 6) {
                                TERow(title: e.kind, detail: e.message, tone: "bad")
                                HStack {
                                    Button("Open a ticket") { ask(SafetyAction(TechnologyScreens.netTicketForm(e.id, hostname: n.hostname))) }.buttonStyle(.borderless)
                                    Button("Acknowledge") { ask(SafetyAction(TechnologyScreens.ackForm(e.id, hostname: n.hostname))) }.buttonStyle(.borderless)
                                }
                                .font(.footnote)
                            }
                        }
                    }
                }
                Section("Details") {
                    ForEach(n.details) { f in LabeledContent(f.label, value: f.value) }
                }
                if n.upsRec != nil || n.upsHost != nil {
                    Section(n.upsSelf ? "This UPS" : "Power") {
                        if !n.upsSelf, let host = n.upsHost, let upsID = n.upsID {
                            NavigationLink { TechnologyNodeView(id: upsID) } label: {
                                TERow(title: "Powered by \(host)", detail: n.upsMinutes.map { "About \($0) minutes of runtime at its present load." } ?? "")
                            }
                        }
                        if let rec = n.upsRec { TERecView(rec: rec, title: "UPS") }
                        if n.upsSelf && n.canManage {
                            Button("Battery and size") { ask(SafetyAction(TechnologyScreens.upsForm(n))) }
                        }
                        if !n.protects.isEmpty {
                            Text("Powers \(n.protects.count) devices: \(n.protects.prefix(8).joined(separator: ", "))\(n.protects.count > 8 ? "…" : "")")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                if let life = n.lifecycle {
                    Section("Lifecycle") {
                        TERecView(rec: life, title: "Equipment")
                        Text(n.lifecycleWords).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if !n.links.isEmpty {
                    Section("Links") {
                        ForEach(n.links) { l in
                            NavigationLink { TechnologyNodeView(id: l.otherID) } label: {
                                TERow(title: l.other, detail: l.words, tone: l.util >= 85 ? "bad" : (l.util >= 60 ? "warn" : ""))
                            }
                        }
                    }
                }
                Section("Last 30 days") {
                    if n.events.isEmpty { Text(n.notChecked ? "Nothing recorded." : "No outages in 30 days.").foregroundStyle(.secondary) }
                    ForEach(n.events) { e in
                        TERow(title: e.kind + (e.upstream ? " (upstream: \(e.hostname))" : ""), detail: e.message,
                              more: "\(TechnologyScreens.day(e.started))\(e.ended == nil ? " · ongoing" : "")")
                    }
                }
                if n.canManage {
                    Section {
                        Button(n.inMaintenance ? "Take out of maintenance" : "Put in maintenance") {
                            ask(SafetyAction(TechnologyScreens.maintenanceForm(n)))
                        }
                    }
                }
            }
        }
    }
}

private struct TechnologyDiscoveryView: View {
    var body: some View {
        SafetyPage("Discover", closed: "Discovery isn't open to you.", load: { () async throws -> TechnologyScreens.Discovery? in
            TechnologyScreens.Discovery(json: try await teCall(.net_discovery_state))
        }) { d, ask in
            if !d.allowed {
                TEClosed(text: d.reason ?? "Discovery isn't open to you.")
            } else {
                TEIntro(text: TechnologyScreens.Discovery.how)
                Section("Places on the map") {
                    if d.places.isEmpty {
                        Text("No campuses are on file yet. Load your schools and buildings on Import.").foregroundStyle(.secondary)
                    } else {
                        LabeledContent("On the map", value: "\(d.sites.count)")
                        if d.sites.isEmpty { Text("Start here. A found device goes on the map at one of your campuses, so choose them first.").font(.footnote) }
                        if d.canManage {
                            Button("Choose places") { ask(SafetyAction(TechnologyScreens.placesForm(d))) }
                        }
                    }
                }
                Section {
                    LabeledContent("Ranges", value: d.ranges.isEmpty ? "None yet" : d.ranges.joined(separator: ", "))
                    LabeledContent("Skip", value: d.exclude.isEmpty ? "None" : d.exclude.joined(separator: ", "))
                    LabeledContent("SNMP", value: d.snmp == "v2c" ? "SNMPv2c" : "SNMPv3")
                    LabeledContent("How often", value: d.schedule)
                    if d.canManage {
                        Button("Change what to scan") { ask(SafetyAction(TechnologyScreens.discoveryForm(d))) }
                    } else {
                        Text("Changing discovery needs \"Manage network devices\".").font(.footnote).foregroundStyle(.secondary)
                    }
                } header: {
                    Text("What to scan")
                }
                Section {
                    if d.collectors.isEmpty && d.pendingCodes.isEmpty { Text("No collectors yet.").foregroundStyle(.secondary) }
                    ForEach(d.collectors) { c in
                        VStack(alignment: .leading, spacing: 4) {
                            TERow(title: c.name, detail: c.state, more: [c.host, c.version.isEmpty ? "" : "v\(c.version)",
                                                                       "last heard \(c.lastSeen.isEmpty ? "never" : TechnologyScreens.day(c.lastSeen))"]
                                .filter { !$0.isEmpty }.joined(separator: " · "), tone: c.state == "Online" ? "ok" : (c.revoked ? "" : "warn"))
                            if d.canManage && !c.revoked {
                                Button("Remove", role: .destructive) { ask(SafetyAction(TechnologyScreens.revokeForm(c))) }.buttonStyle(.borderless)
                            }
                        }
                    }
                    ForEach(d.pendingCodes, id: \.self) { p in
                        TERow(title: p.name, detail: "Waiting for setup", tone: "warn")
                    }
                    if d.canManage { TEOnWebsite(text: TechnologyScreens.collectorOnWebsite) }
                    if d.demo {
                        Text("This is a demo district, so no collector can reach it. Run a sample discovery to see the review.").font(.footnote)
                        if d.canManage {
                            Button("Run a sample discovery") { ask(SafetyAction(TechnologyScreens.sampleDiscoveryForm())) }
                        }
                    }
                } header: {
                    Text("Collectors")
                }
                Section("Latest discovery") {
                    if let run = d.lastRun {
                        LabeledContent("Devices found", value: "\(d.found)")
                        LabeledContent("New", value: "\(d.newCount)")
                        LabeledContent("Changed", value: "\(d.changedCount)")
                        LabeledContent("Didn't answer", value: "\(d.missingCount)")
                        LabeledContent(d.runSource == "Sample" ? "Sample run" : "Finished", value: TechnologyScreens.day(d.finished))
                        NavigationLink { TechnologyDiscoveryReviewView(run: run, canManage: d.canManage, sites: d.sites) } label: {
                            Text("Review what was found (\(d.pending) waiting)")
                        }
                    } else {
                        Text("Nothing yet. Once a collector reports, its findings show here.").foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct TechnologyDiscoveryReviewView: View {
    let run: String
    let canManage: Bool
    var sites: [TechnologyScreens.Option] = []
    @State private var action: SafetyAction?
    @State private var change: String?
    @State private var list: TechnologyScreens.FoundList?
    @State private var problem: String?
    @State private var note: String?
    @State private var picked: Set<String> = []
    @State private var confirming: Bool?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                TENote(note: note, problem: problem)
                if let list, list.allowed {
                    Section {
                        Picker("Show", selection: $change) {
                            Text("All (\(list.newCount + list.changedCount + list.missingCount))").tag(String?.none)
                            Text("New (\(list.newCount))").tag(String?.some("New"))
                            Text("Changed (\(list.changedCount))").tag(String?.some("Changed"))
                            Text("Didn't answer (\(list.missingCount))").tag(String?.some("Missing"))
                        }
                    }
                    Section {
                        if list.rows.isEmpty { Text("Everything found matches the map. Nothing to review.").foregroundStyle(.secondary) }
                        ForEach(list.rows) { x in
                            Button {
                                guard canManage else { return }
                                if picked.contains(x.id) { picked.remove(x.id) } else { picked.insert(x.id) }
                            } label: {
                                HStack(alignment: .firstTextBaseline) {
                                    if canManage {
                                        Image(systemName: picked.contains(x.id) ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(Color.accentColor)
                                    }
                                    TERow(title: x.hostname, detail: [x.changeWords, x.meaning, x.needs].filter { !$0.isEmpty }.joined(separator: " · "),
                                          more: [x.kind.isEmpty ? "Unknown kind" : x.kind, [x.vendor, x.model].filter { !$0.isEmpty }.joined(separator: " "),
                                                 x.site, x.closet, x.ip].filter { !$0.isEmpty }.joined(separator: " · "), tone: x.tone)
                                }
                            }
                            .accessibilityAddTraits(picked.contains(x.id) ? .isSelected : [])
                            .buttonStyle(.plain)
                        }
                    } footer: {
                        if canManage {
                            Text("Apply adds new devices to the map with their uplink, updates changed ones, and notes the ones that didn't answer. A new device needs a campus and a kind first.")
                        }
                    }
                    if canManage && !list.rows.isEmpty {
                        Section {
                            Button("Select all") { picked = Set(list.rows.map(\.id)) }
                            Button("Set campus or kind") { action = SafetyAction(TechnologyScreens.placeFoundForm(Array(picked), sites: sites)) }.disabled(picked.isEmpty || working)
                            Button("Apply \(picked.count) selected") { confirming = false }.disabled(picked.isEmpty || working)
                            Button("Ignore \(picked.count) selected") { confirming = true }.disabled(picked.isEmpty || working)
                        }
                    }
                } else if let list {
                    TEClosed(text: list.reason ?? "Discovery isn't open to you.")
                } else if problem == nil {
                    Section { ProgressView("Loading what was found") }
                }
            }
        }
        .glassList()
        .navigationTitle("Review what was found")
        .navigationBarTitleDisplayMode(.inline)
        .modifier(TEActionHost(action: $action, note: $note, reload: { await load() }))
        .task(id: change) { await load() }
        .confirmationDialog(confirming == true ? "Ignore \(picked.count) devices?" : "Apply \(picked.count) changes to the map?",
                            isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }), titleVisibility: .visible) {
            Button(confirming == true ? "Ignore them" : "Apply them") {
                let ignore = confirming == true
                Task { await apply(ignore: ignore) }
            }
            Button("Not now", role: .cancel) {}
        }
    }

    private func load() async {
        do {
            list = TechnologyScreens.FoundList(json: try await teCall(.net_discovered_list, TechnologyScreens.foundArgs(run: run, change: change)))
            picked = picked.filter { id in list?.rows.contains { $0.id == id } == true }
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func apply(ignore: Bool) async {
        working = true
        defer { working = false }
        do {
            let reply = try await teCall(.net_apply_discovered, TechnologyScreens.applyArgs(Array(picked), ignore: ignore))
            if let refused = TechnologyScreens.refusal(reply) {
                problem = refused
            } else {
                note = TechnologyScreens.appliedWords(reply, ignore: ignore)
                problem = nil
                picked = []
                await load()
            }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Cybersecurity

private let teCyberTabs = ["Overview", "Requirements", "Incidents", "Training", "Apps and privacy", "Safeguards", "Audit history"]

struct TechnologyCyberView: View {
    @State private var tab = "Overview"

    var body: some View {
        SafetyPage("Cybersecurity", closed: "Cybersecurity compliance isn't open to you.", load: { () async throws -> TechnologyScreens.Cyber? in
            TechnologyScreens.Cyber(json: try await teCall(.cyber_overview))
        }, top: {
            Section {
                Picker("Show", selection: $tab) {
                    ForEach(teCyberTabs, id: \.self) { Text($0).tag($0) }
                }
            }
        }) { c, ask in
            if !c.allowed {
                TEClosed(text: c.reason ?? "The Director of Technology has this by default; anyone else can be granted \"See cybersecurity compliance\" in Team.")
            } else {
                switch tab {
                case "Requirements": TECyberRequirements(c: c, ask: ask)
                case "Incidents": TECyberIncidents(c: c, ask: ask)
                case "Training": TECyberTraining(c: c, ask: ask)
                case "Apps and privacy": TECyberApps(c: c, ask: ask)
                case "Safeguards": TECyberSafeguards(c: c, ask: ask)
                case "Audit history": TECyberHistory(c: c)
                default: TECyberOverview(c: c, ask: ask, tab: $tab)
                }
            }
        }
    }
}

private struct TERequirementRow: View {
    let r: TechnologyScreens.Requirement
    let canManage: Bool

    var body: some View {
        NavigationLink { TechnologyRequirementView(requirement: r, canManage: canManage) } label: {
            TERow(title: r.title, detail: r.statusWords, more: r.sourceWords, tone: r.tone)
        }
    }
}

private struct TECyberOverview: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void
    @Binding var tab: String

    var body: some View {
        Section {
            TEFigure(label: "Legal requirements met", value: "\(c.requiredMet) of \(c.requiredTotal)", tone: c.notMet > 0 ? "warn" : "ok")
            TEFigure(label: "Best practice met", value: "\(c.bestMet) of \(c.bestTotal)")
            TEFigure(label: "Compliance score", value: c.scoreWords, sub: "Legal requirements count three times as much as best practices; \"at risk\" counts as half.")
            if let last = c.lastRun {
                Text("Last saved audit \(TechnologyScreens.day(last.runAt))\(last.by.isEmpty ? "" : " by \(last.by)"): \(last.requiredMet) of \(last.requiredTotal) met.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("No audit saved yet.").font(.footnote).foregroundStyle(.secondary)
            }
            if c.canManage {
                Button("Run audit") { ask(SafetyAction(TechnologyScreens.runAuditForm())) }
            }
            NavigationLink { TechnologyCyberBoardView(c: c) } label: { Text("Board summary") }
        } header: {
            Text("Texas and federal requirements")
        } footer: {
            Text("The Texas and federal requirements K12 Stack tracks, checked against the district's own records each time you open this screen. Running an audit saves a dated copy for the board.")
        }
        if !c.openIncidents.isEmpty {
            Section("Open incidents") {
                ForEach(c.openIncidents) { i in
                    Button { tab = "Incidents" } label: { TERow(title: "\(i.ref) · \(i.title)", detail: i.detailWords, tone: "warn") }
                }
            }
        }
        Section("Fix these first (\(c.fixFirst.count))") {
            if c.fixFirst.isEmpty { Text("Nothing is out of compliance. Keep the annual items on schedule.").foregroundStyle(.secondary) }
            ForEach(c.fixFirst.prefix(8)) { r in TERequirementRow(r: r, canManage: c.canManage) }
            if c.fixFirst.count > 8 { Button("See all \(c.fixFirst.count)") { tab = "Requirements" } }
        }
        Section("Coming due") {
            let soon = c.comingDue(today: teToday())
            if soon.isEmpty { Text("Nothing with a deadline in the next 10 months.").foregroundStyle(.secondary) }
            ForEach(soon.prefix(10)) { r in
                NavigationLink { TechnologyRequirementView(requirement: r, canManage: c.canManage) } label: {
                    TERow(title: r.title, detail: "Due \(TechnologyScreens.day(r.due))", tone: r.tone)
                }
            }
        }
        Section("By area") {
            ForEach(TechnologyScreens.cyberAreas, id: \.self) { area in
                let xs = c.area(area)
                DisclosureGroup {
                    ForEach(xs) { r in TERequirementRow(r: r, canManage: c.canManage) }
                } label: {
                    LabeledContent(area, value: "\(xs.filter { $0.status == "Met" || $0.status == "Due" }.count) of \(xs.filter { $0.status != "N/A" }.count) met")
                }
            }
        }
    }
}

private struct TECyberRequirements: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void
    @State private var area = ""
    @State private var status = ""
    @State private var kind = ""

    var body: some View {
        Section("Show") {
            Picker("Area", selection: $area) {
                Text("All").tag("")
                ForEach(TechnologyScreens.cyberAreas, id: \.self) { Text($0).tag($0) }
            }
            Picker("Status", selection: $status) {
                Text("All").tag("")
                ForEach(["Not met", "Not entered", "At risk", "Due", "Met", "N/A"], id: \.self) { Text(TechnologyScreens.statusWords($0)).tag($0) }
            }
            Picker("Type", selection: $kind) {
                Text("All").tag("")
                Text("Required by law").tag("law")
                Text("Best practice").tag("best")
            }
        }
        let rows = c.results.filter { r in
            (area.isEmpty || r.category == area) && (status.isEmpty || r.status == status) && (kind.isEmpty || (kind == "law") == r.required)
        }
        Section {
            if rows.isEmpty { Text("Nothing matches.").foregroundStyle(.secondary) }
            ForEach(rows) { r in TERequirementRow(r: r, canManage: c.canManage) }
        } footer: {
            Text("\(c.results.count) requirements. Laws and rules change; each item names its source so the coordinator can confirm it against the current statute.")
        }
    }
}

private struct TechnologyRequirementView: View {
    let requirement: TechnologyScreens.Requirement
    let canManage: Bool
    @State private var action: SafetyAction?
    @State private var note: String?

    var body: some View {
        let r = requirement
        List {
            GlassRows {
                TENote(note: note, problem: nil)
                Section {
                    Text(r.statusWords).fontWeight(.semibold).foregroundStyle(teTone(r.tone))
                    Text("\(r.typeWords) · \(r.frequency)").font(.footnote).foregroundStyle(.secondary)
                    Text(r.plain)
                    LabeledContent("Source", value: r.citation)
                    LabeledContent("Owner", value: r.owner.isEmpty ? "—" : r.owner)
                }
                Section("What the records show") { Text(r.detail.isEmpty ? "Nothing recorded." : r.detail) }
                if r.open {
                    Section("What to do") { Text(r.fix) }
                }
                if !r.evidence.isEmpty {
                    Section("Evidence on file") {
                        ForEach(r.evidence, id: \.self) { e in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.title)
                                Text([TechnologyScreens.day(e.on), e.expires.map { "expires \(TechnologyScreens.day($0))" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.footnote).foregroundStyle(.secondary)
                                if let link = e.link, let url = URL(string: link), url.scheme == "https" {
                                    Link("Open the document", destination: url).font(.footnote)
                                }
                            }
                        }
                    }
                }
                if canManage {
                    Section {
                        if r.takesEvidence {
                            Button("Record evidence") { action = SafetyAction(TechnologyScreens.evidenceForm(r, today: teToday())) }
                        }
                        Button(r.applies ? "Doesn't apply to us" : "It applies again") { action = SafetyAction(TechnologyScreens.appliesForm(r)) }
                    }
                }
                if let place = r.workedIn {
                    TEIntro(text: "This is worked under \(place) on the Cybersecurity screen.")
                }
            }
        }
        .glassList()
        .navigationTitle(r.title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(TEActionHost(action: $action, note: $note, reload: {}))
    }
}

private struct TECyberIncidents: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void

    var body: some View {
        Section {
            Text("Report a security incident to the Texas Cyber Command within 48 hours of discovering it. School districts use the same form to meet the TEA requirement. Calling the hotline, \(TechnologyScreens.hotline), also counts.")
            if let url = URL(string: TechnologyScreens.reportURL) {
                Link("Open the state reporting page", destination: url)
            }
            if c.canManage {
                Button("Log an incident here") { ask(SafetyAction(TechnologyScreens.logIncidentForm())) }
            }
        } header: {
            Text("Report an incident")
        } footer: {
            Text("Logging it here starts the clocks: 48-hour state report, TEA and parent notice if student information is involved, the final report 10 business days after recovery, and Attorney General notice at 250 or more Texans.")
        }
        if c.incidents.isEmpty {
            Section { Text("No incidents logged.").foregroundStyle(.secondary) }
        }
        ForEach(c.incidents) { i in
            Section {
                TERow(title: i.title, detail: i.closed ? "Closed" : "Open", more: i.detailWords, tone: i.closed ? "ok" : "warn")
                if !i.summary.isEmpty { Text(i.summary).font(.footnote) }
                ForEach(i.clocks) { clock in
                    let state = clock.state()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(clock.label).fontWeight(.semibold)
                        Text(clockWords(clock, state: state)).font(.footnote).foregroundStyle(state == "late" ? Color.red : (state == "done" ? Color.green : Color.orange))
                        if !clock.note.isEmpty { Text(clock.note).font(.caption).foregroundStyle(.secondary) }
                        if clock.done == nil && c.canManage {
                            Button("Record") { ask(SafetyAction(TechnologyScreens.incidentStepForm(i, clock))) }.buttonStyle(.borderless).font(.footnote)
                        }
                    }
                }
            } header: {
                Text(i.ref)
            }
        }
    }

    private func clockWords(_ clock: TechnologyScreens.CyberIncident.Clock, state: String) -> String {
        if let done = clock.done { return TechnologyScreens.day(done) + (state == "late" ? " (late)" : "") }
        if let due = clock.due {
            let when = SafetyScreens.day(due)
            return state == "late" ? "Was due \(TechnologyScreens.day(when))" : "Due \(TechnologyScreens.day(when))"
        }
        return "Not yet"
    }
}

private struct TECyberTraining: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void

    var body: some View {
        let lastEnd = c.yearStart
        TEIntro(text: "Training year \(c.yearLabel) runs \(TechnologyScreens.day(c.yearStart)) to \(TechnologyScreens.day(c.yearEnd)); the state certification is due by August 31.")
        Section {
            LabeledContent("Coordinator", value: c.coordinatorName.isEmpty ? "Not designated" : c.coordinatorName)
            if let d = c.designatedOn { LabeledContent("Designated", value: TechnologyScreens.day(d)) }
            ForEach(["Cybersecurity", "AI"], id: \.self) { course in
                let rows = c.training.filter { $0.group == "Coordinator" && $0.course == course }
                let now = c.latest(rows, from: c.yearStart, to: c.yearEnd)
                let before = c.latest(rows, from: c.lastYearStart, to: lastEnd)
                LabeledContent(course == "AI" ? "AI awareness" : "Cybersecurity awareness") {
                    Text(now.map { "Met \(TechnologyScreens.day($0.completed))" } ?? "Due")
                        .foregroundStyle(now == nil ? Color.orange : Color.green)
                }
                Text("Last year: \(before.map { TechnologyScreens.day($0.completed) } ?? "—")").font(.footnote).foregroundStyle(.secondary)
            }
            if c.canManage {
                Button("Record training") { ask(SafetyAction(TechnologyScreens.trainingForm(c, today: teToday()))) }
                TECoordinatorButton(c: c, ask: ask)
            }
        } header: {
            Text("Cybersecurity coordinator")
        }
        Section {
            if c.staffRequired != nil {
                TEFigure(label: "Staff trained", value: "\(TechnologyScreens.figure(c.staffPercent))%",
                         sub: "\(c.staffCompleted) of \(c.staffRequired ?? 0) staff trained in the last \(c.staffFrequency) months. District target \(c.staffTarget)%. As of \(TechnologyScreens.day(c.staffAsOf))\(c.staffSource.isEmpty ? "" : ", from \(c.staffSource)").",
                         tone: c.staffPercent >= Double(c.staffTarget) ? "ok" : (c.staffPercent >= Double(c.staffTarget - 10) ? "warn" : "bad"))
            } else {
                Text("No staff numbers yet.").foregroundStyle(.secondary)
            }
            if c.canManage {
                Button("Update numbers") { ask(SafetyAction(TechnologyScreens.staffTrainingForm(c))) }
            }
        } header: {
            Text("Staff")
        }
        Section("Board of trustees") {
            if c.trustees.isEmpty { Text("No trustees on record.").foregroundStyle(.secondary) }
            ForEach(c.trustees, id: \.self) { name in
                let rows = c.training.filter { $0.name == name }
                let now = c.latest(rows, from: c.yearStart, to: c.yearEnd)
                let before = c.latest(rows, from: c.lastYearStart, to: lastEnd)
                TERow(title: name, detail: now.map { "Met \(TechnologyScreens.day($0.completed))" } ?? "Due this year",
                      more: "Last year: \(before.map { TechnologyScreens.day($0.completed) } ?? "Missing")", tone: now == nil ? "warn" : "ok")
            }
        }
        .privacySensitive()
    }
}

/// The coordinator and the training targets (cyber_save_settings), with the people who may be named.
private struct TECoordinatorButton: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void
    @State private var people: [SafetyScreens.Option]?

    var body: some View {
        Button("Change coordinator and targets") {
            ask(SafetyAction(TechnologyScreens.settingsForm(c, people: people ?? [])))
        }
        .disabled(people == nil)
        .task {
            if people == nil {
                // As on the website: when the list can't be read, the form still opens with the rest.
                people = (try? await teCall(.cyber_people_options)).map { TechnologyScreens.people($0) } ?? []
            }
        }
    }
}

private struct TECyberApps: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void

    var body: some View {
        let today = teToday()
        let used = c.appsInUse
        Section("The numbers") {
            TEFigure(label: "Apps in use", value: "\(used.count)")
            TEFigure(label: "Receive student data", value: "\(used.filter(\.studentData).count)")
            let gaps = used.filter { $0.agreement(today: today).tone == "bad" }.count
            TEFigure(label: "Missing or expired agreement", value: "\(gaps)", tone: gaps > 0 ? "bad" : "ok")
            let consent = used.filter { $0.usedBy != "Staff" && $0.consentRequired && !$0.consentOnFile }.count
            TEFigure(label: "Missing parent consent", value: "\(consent)", tone: consent > 0 ? "bad" : "ok")
            TEFigure(label: "Waiting for review", value: "\(c.apps.filter { $0.status == "Pending review" }.count)")
        }
        Section {
            if c.canManage {
                Button("Add an app") { ask(SafetyAction(TechnologyScreens.appForm(nil))) }
            }
            if c.apps.isEmpty { Text("No apps on the list.").foregroundStyle(.secondary) }
            ForEach(c.apps) { a in
                let agreement = a.agreement(today: today)
                let consent = a.consentWords
                VStack(alignment: .leading, spacing: 4) {
                    TERow(title: a.name, detail: "\(a.status) · used by \(a.usedBy.lowercased())", more: a.vendor)
                    Text("Student data: \(a.studentData ? "yes" : "no") · Agreement: \(agreement.words) · Parent consent: \(consent.words)")
                        .font(.footnote).foregroundStyle(agreement.tone == "bad" || consent.tone == "bad" ? Color.red : Color.secondary)
                    if c.canManage {
                        Button("Edit") { ask(SafetyAction(TechnologyScreens.appForm(a))) }.buttonStyle(.borderless).font(.footnote)
                    }
                }
            }
        } header: {
            Text("Apps and privacy agreements")
        } footer: {
            Text("Texas law limits what companies may do with student information they get for school purposes (Tex. Educ. Code §§32.151–32.157). TEA's standards require parent consent before students use software, apart from state assessments and similar uses.")
        }
    }
}

private struct TECyberSafeguards: View {
    let c: TechnologyScreens.Cyber
    let ask: (SafetyAction) -> Void

    /// "Restored the SIS · As of Jul 2, 2026 · backup console", or "Not recorded".
    private func asOfWords(_ k: TechnologyScreens.MetricKind, _ m: TechnologyScreens.Metric?) -> String {
        guard let m else { return "Not recorded" }
        var parts: [String] = []
        if k.type == "date", let text = m.text { parts.append(text) }
        parts.append("As of \(TechnologyScreens.day(m.asOf))")
        if !m.source.isEmpty { parts.append(m.source) }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        let today = teToday()
        Section("Safeguards") {
            ForEach(TechnologyScreens.metricKinds) { k in
                let m = c.metrics[k.key]
                let check = c.results.first { $0.check == k.check }
                VStack(alignment: .leading, spacing: 4) {
                    LabeledContent(k.label) {
                        Text(TechnologyScreens.metricWords(k, m, today: today)).fontWeight(.semibold)
                    }
                    if let check { Text(check.statusWords).font(.footnote).foregroundStyle(teTone(check.tone)) }
                    Text(asOfWords(k, m)).font(.footnote).foregroundStyle(.secondary)
                    if c.canManage {
                        Button("Update") { ask(SafetyAction(TechnologyScreens.metricForm(k, c, today: today))) }.buttonStyle(.borderless).font(.footnote)
                    }
                }
            }
            if let gear = c.results.first(where: { $0.check == "unsupported_gear" }) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Network and server gear past its expected life")
                    Text(gear.statusWords).font(.footnote).foregroundStyle(teTone(gear.tone))
                    Text(gear.detail).font(.footnote).foregroundStyle(.secondary)
                    NavigationLink { TechnologyReplacementView() } label: { Text("Open the replacement plan").font(.footnote) }
                }
            }
        }
        Section {
            if c.prohibited.isEmpty { Text("Device management hasn't found any covered applications.").foregroundStyle(.secondary) }
            ForEach(c.prohibited) { p in
                VStack(alignment: .leading, spacing: 4) {
                    TERow(title: p.app, detail: p.cleared.map { "Removed \(TechnologyScreens.day($0))" } ?? "Still installed",
                          more: "\(TechnologyScreens.count(p.devices, "device", "devices")) · found \(TechnologyScreens.day(p.found))\(p.note.isEmpty ? "" : " · \(p.note)")",
                          tone: p.cleared == nil ? "bad" : "ok")
                    if p.cleared == nil && c.canManage {
                        Button("Mark removed") { ask(SafetyAction(TechnologyScreens.clearFindingForm(p))) }.buttonStyle(.borderless).font(.footnote)
                    }
                }
            }
        } header: {
            Text("Covered applications on district devices\(c.openFindings.isEmpty ? "" : " · \(c.openFindings.count) open")")
        } footer: {
            Text("Government Code chapter 620 bans TikTok and other covered applications on district-owned or leased devices. The state publishes the current list of prohibited technologies.")
        }
    }
}

private struct TECyberHistory: View {
    let c: TechnologyScreens.Cyber

    var body: some View {
        Section {
            if c.history.isEmpty { Text("No saved audits yet. Run one to start the record.").foregroundStyle(.secondary) }
            ForEach(c.history.reversed()) { h in
                NavigationLink { TechnologyCyberAuditView(run: h) } label: {
                    TERow(title: TechnologyScreens.day(h.runAt), detail: "Score \(h.scoreWords) · \(h.requiredMet) of \(h.requiredTotal) legal requirements met")
                }
            }
        } header: {
            Text("Saved audits")
        } footer: {
            Text("A saved audit is a dated copy of every result, for the board, auditors and the next coordinator.")
        }
    }
}

private struct TechnologyCyberAuditView: View {
    let run: TechnologyScreens.AuditRun

    var body: some View {
        SafetyPage("Audit of \(TechnologyScreens.day(run.runAt))", key: run.id, closed: "This audit isn't open to you.", load: { () async throws -> TechnologyScreens.AuditRun? in
            let reply = try await teCall(.cyber_audit_run, TechnologyScreens.auditRunArgs(run.id))
            return TechnologyScreens.AuditRun(json: reply) ?? run
        }) { a, _ in
            Section {
                Text("\(a.requiredMet) of \(a.requiredTotal) legal requirements met · best practice \(a.bestMet) of \(a.bestTotal) · score \(a.scoreWords)\(a.by.isEmpty ? "" : " · run by \(a.by)")")
            }
            Section {
                if a.results.isEmpty {
                    Text("Only the totals were kept for this audit (it was brought over from the district's earlier tracking).").foregroundStyle(.secondary)
                }
                ForEach(a.results) { r in TERow(title: r.title, detail: r.statusWords, more: r.citation, tone: r.tone) }
            }
        }
    }
}

/// The website's board summary, read on the phone. It leaves out technical detail about incidents and systems.
private struct TechnologyCyberBoardView: View {
    let c: TechnologyScreens.Cyber

    var body: some View {
        let yearAgo = SafetyScreens.timestamp(Date().addingTimeInterval(-365 * 86400))
        let recent = c.incidents.filter { $0.detected >= yearAgo }
        List {
            GlassRows {
                Section {
                    Text("\(c.requiredMet) of \(c.requiredTotal) requirements in Texas and federal law are met. Best practice: \(c.bestMet) of \(c.bestTotal). Score \(c.scoreWords).")
                    Text("Cybersecurity coordinator: \(c.coordinatorName.isEmpty ? "not designated" : c.coordinatorName).").font(.footnote)
                }
                Section("Required by law") {
                    ForEach(c.results.filter(\.required).sorted { ($0.statusWords, $0.title) < ($1.statusWords, $1.title) }) { r in
                        TERow(title: r.title, detail: r.statusWords, more: "\(r.citation) · \(r.detail)", tone: r.tone)
                    }
                }
                Section("Best practice") {
                    ForEach(c.results.filter { !$0.required }) { r in
                        TERow(title: r.title, detail: r.statusWords, more: "\(r.citation) · \(r.detail)", tone: r.tone)
                    }
                }
                Section("Incidents in the last 12 months") {
                    if recent.isEmpty { Text("None.") }
                    ForEach(recent) { i in
                        TERow(title: "\(i.ref) \(i.title)", detail: "Discovered \(TechnologyScreens.day(i.detected)) · \(i.closed ? "Closed" : "Open")")
                    }
                }
                TEIntro(text: "This summary leaves out technical detail about incidents and systems. Check with counsel before publishing it.")
            }
        }
        .glassList()
        .navigationTitle("Board summary")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Team

struct TechnologyTeamBoth: Sendable {
    var home: TechnologyScreens.TeamHome
    var map: TechnologyScreens.TeamMap?
}

struct TechnologyTeamView: View {
    @State private var adding = false
    @State private var note: String?
    @State private var home: TechnologyScreens.TeamHome?
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        SafetyPage("Team", key: note ?? "", closed: "The team screen isn't open to you.", load: { () async throws -> TechnologyTeamBoth? in
            let h = TechnologyScreens.TeamHome(json: try await teCall(.technology_app_team))
            home = h
            var m: TechnologyScreens.TeamMap?
            if h.canSeeMap {
                m = TechnologyScreens.TeamMap(json: try await teCall(.team_locations, TechnologyScreens.teamMapArgs))
            }
            return TechnologyTeamBoth(home: h, map: m)
        }) { both, _ in
            let t = both.home.team
            if !t.allowed {
                TEClosed(text: t.reason ?? "The team screen isn't open to you.")
            } else {
                TEIntro(text: TechnologyScreens.TeamHome.intro)
                if let note { Section { Label(note, systemImage: "checkmark.circle.fill").foregroundStyle(Color.green) } }
                if let map = both.map {
                    if !map.allowed {
                        TEClosed(text: map.reason ?? "Seeing the team's locations needs \"See where the team is\".")
                    } else {
                        Section {
                            if !map.sharing.isEmpty {
                                Map(position: $camera) {
                                    ForEach(map.campuses) { c in
                                        Marker(c.open > 0 ? "\(c.name), \(c.open) open" : c.name, systemImage: "building.2",
                                               coordinate: CLLocationCoordinate2D(latitude: c.lat, longitude: c.lng))
                                            .tint(Color.gray)
                                    }
                                    ForEach(map.sharing) { p in
                                        Marker(p.name, systemImage: "person.fill", coordinate: CLLocationCoordinate2D(latitude: p.lat ?? 0, longitude: p.lng ?? 0))
                                    }
                                }
                                .frame(height: 300)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .listRowInsets(EdgeInsets())
                                .accessibilityLabel("Map of \(map.sharing.count) team members sharing their location")
                            }
                            ForEach(map.team) { p in
                                TERow(title: p.name, detail: p.title, more: p.words, tone: p.sharing ? "ok" : "")
                            }
                        } header: {
                            Text("Where the team is")
                        } footer: {
                            Text(TechnologyScreens.TeamMap.note)
                        }
                        .privacySensitive()
                    }
                }
                if both.home.selfOnly {
                    Section {
                        if let me = both.home.me {
                            NavigationLink { CampusPersonAccessView(person: me, canManage: false, app: "technology") } label: {
                                Text("What you can do in this stack")
                            }
                        }
                    } header: {
                        Text("Your access")
                    } footer: {
                        Text("Your supervisor or your district admin can change it.")
                    }
                } else {
                    Section {
                        if t.canAdd {
                            Button { adding = true } label: { Label("Add someone to the team", systemImage: "person.badge.plus") }
                        }
                        if t.team.isEmpty { Text("No one to manage yet.").foregroundStyle(.secondary) }
                        ForEach(t.team) { member in
                            NavigationLink { CampusPersonAccessView(person: member, canManage: t.canManage, app: "technology", department: "technology", departmentName: "Information Technology") } label: {
                                TERow(title: member.name, detail: member.roles.isEmpty ? (member.title ?? "") : member.roles.joined(separator: ", "))
                            }
                        }
                    } header: {
                        Text("Access")
                    } footer: {
                        Text("Start from the job title's defaults, then allow or block single permissions. Sensitive ones need a reason. Every change is audited.")
                    }
                    .privacySensitive()
                }
            }
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                CampusAddToTeamForm(team: home?.team) { words in
                    note = words
                    adding = false
                }
            }
        }
    }
}

// MARK: - Automations

struct TechnologyAutomationsView: View {
    var body: some View {
        SafetyPage("Automations", closed: "Automations aren't open to you.", load: { () async throws -> TechnologyScreens.Automations? in
            TechnologyScreens.Automations(json: try await teCall(.technology_app_automations))
        }) { a, _ in
            if !a.allowed {
                TEClosed(text: a.reason ?? "Automations aren't open to you.")
            } else {
                TEIntro(text: TechnologyScreens.Automations.intro)
                Section {
                    ForEach(a.rules) { r in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("When \(r.when.prefix(1).lowercased() + r.when.dropFirst())").fontWeight(.semibold)
                            Text(r.does).font(.subheadline)
                            Label(r.person ? "A person decides" : "Runs on its own", systemImage: r.person ? "person.fill.checkmark" : "gearshape")
                                .font(.footnote).foregroundStyle(r.person ? Color.orange : Color.green)
                            if !r.countWords.isEmpty { Text(r.countWords).font(.footnote).foregroundStyle(.secondary) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}
