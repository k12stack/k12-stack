import K12StackCore
import SwiftUI

// The asbestos and pest registers on the phone (0361), with the website's five parts. The server decides who may record
// and who may change them; the phone counts no date of its own and says no building complies with anything.

struct BuildingRegistersView: View {
    enum Part: String, CaseIterable { case asbestos = "Asbestos", pests = "Pests", people = "People", notices = "Notices", rules = "Rules" }
    enum Sheet: Identifiable, Hashable {
        case place(BuildingRegisters.Place?), plan(BuildingRegisters.Building), check(BuildingRegisters.Building)
        case person(BuildingRegisters.Person?), treatment, notice, close(BuildingRegisters.Treatment, Bool)
        var id: Self { self }
    }

    @State private var registers: BuildingRegisters?
    @State private var part = Part.asbestos
    @State private var form: Sheet?
    @State private var problem: String?
    @State private var result: (ok: Bool, words: String)?

    var body: some View {
        List {
            GlassRows {
                if let result {
                    Section { WorkResultRow(result: result) }
                }
                if let registers, registers.allowed {
                    Section {
                        Picker("Part", selection: $part) {
                            ForEach(Part.allCases, id: \.self) { value in Text(value.rawValue).tag(value) }
                        }
                    }
                    switch part {
                    case .asbestos: asbestos(registers)
                    case .pests: pests(registers)
                    case .people: people(registers)
                    case .notices: notices(registers)
                    case .rules: rules(registers)
                    }
                } else if let registers {
                    Section { Text(registers.reason ?? "The registers are kept by Maintenance.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                } else {
                    Section { ProgressView("Loading the registers") }
                }
            }
        }
        .glassList()
        .navigationTitle("Asbestos and pests")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $form) { which in
            NavigationStack {
                if let registers {
                    RegisterForm(which: which, registers: registers) { done in
                        result = done
                        form = nil
                        Task { await load() }
                    }
                }
            }
        }
    }

    @ViewBuilder private func asbestos(_ r: BuildingRegisters) -> some View {
        Section {
            Text(r.yearlyNotice)
            if !r.untrained.isEmpty {
                Text("No awareness training on record: \(r.untrained.joined(separator: ", "))").foregroundStyle(Color.orange)
            }
            if r.mayManage {
                Button { form = .place(nil) } label: { Label("Add a place", systemImage: "plus.circle") }
            }
        }
        ForEach(r.buildings) { building in
            Section {
                Text(building.planOn.map { "Management plan in effect \(PlainDay.words($0))" } ?? "No management plan date on record")
                Text(building.checkWords).foregroundStyle(building.checkState == "Overdue" ? Color.red : Color.primary)
                Text(building.reinspectionWords).foregroundStyle(building.reinspectionState == "Overdue" ? Color.red : Color.primary)
                if r.mayRecord { Button("Record a check") { form = .check(building) } }
                if r.mayManage { Button("Change the plan") { form = .plan(building) } }
                ForEach(r.places.filter { $0.campusKey == building.id }) { place in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(place.area).font(.subheadline.weight(.semibold))
                        Text(place.words).font(.footnote).foregroundStyle(.secondary)
                        if r.mayManage {
                            Button("Change") { form = .place(place) }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                                .accessibilityLabel("Change \(place.area)")
                        }
                    }
                }
            } header: {
                Text(building.name)
            }
        }
        Section {
            if r.checks.isEmpty { Text("No checks yet.").foregroundStyle(.secondary) }
            ForEach(r.checks) { check in
                VStack(alignment: .leading, spacing: 2) {
                    Text(check.words)
                    Text(check.found).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Checks")
        }
    }

    @ViewBuilder private func pests(_ r: BuildingRegisters) -> some View {
        if r.mayRecord {
            Section {
                Button { form = .treatment } label: { Label("Plan a treatment", systemImage: "plus.circle") }
            }
        }
        if r.treatments.isEmpty {
            Section { Text("No treatments on record.").foregroundStyle(.secondary) }
        }
        ForEach(r.treatments) { t in
            Section {
                Text(t.whatWords)
                Text(t.whenWords).font(.footnote).foregroundStyle(.secondary)
                if let sign = t.signWords { Text(sign).foregroundStyle(t.needsSign ? Color.orange : Color.primary) }
                if let until = t.keepOutUntil {
                    Text("Keep out until \(DistrictWork.moment(until))").foregroundStyle(t.keepOutNow ? Color.red : Color.primary)
                }
                if r.mayRecord, t.isPlanned {
                    if t.needsSign {
                        Button("The sign was given") {
                            Task {
                                result = await sendDistrictWork(.pest_sign_given, BuildingRegisters.signArgs(t.id), said: "Recorded.")
                                await load()
                            }
                        }
                    }
                    Button("It is done") { form = .close(t, true) }
                    Button("Cancel it", role: .destructive) { form = .close(t, false) }
                }
            } header: {
                Text("\(t.campus), \(t.area)")
            }
        }
    }

    @ViewBuilder private func people(_ r: BuildingRegisters) -> some View {
        Section {
            if r.mayManage {
                Button { form = .person(nil) } label: { Label("Add a person", systemImage: "plus.circle") }
            }
            if r.people.isEmpty { Text("No one is on record.").foregroundStyle(.secondary) }
            ForEach(r.people) { p in
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name)
                    Text(p.words).font(.footnote).foregroundStyle(.secondary)
                    Text(p.active ? p.state : "Not in use").font(.footnote).foregroundStyle(p.active && p.state != "On record" ? Color.orange : Color.secondary)
                    if r.mayManage {
                        Button("Change") { form = .person(p) }
                            .buttonStyle(.borderless)
                            .font(.footnote)
                            .accessibilityLabel("Change \(p.name)")
                    }
                }
            }
        } header: {
            Text("Trained or licensed")
        }
    }

    @ViewBuilder private func notices(_ r: BuildingRegisters) -> some View {
        Section {
            Text(r.yearlyNotice)
            if r.mayRecord {
                Button { form = .notice } label: { Label("Record a notice", systemImage: "plus.circle") }
            }
            ForEach(r.notices) { notice in
                VStack(alignment: .leading, spacing: 2) {
                    Text(notice.words)
                    Text(notice.told).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } footer: {
            Text("K12 Stack records the notice. It does not send it.")
        }
    }

    @ViewBuilder private func rules(_ r: BuildingRegisters) -> some View {
        Section {
            ForEach(r.rules) { rule in
                VStack(alignment: .leading, spacing: 4) {
                    Text(rule.words)
                    if rule.confirmed, let url = rule.url.flatMap({ URL(string: $0) }) {
                        Link(rule.cite, destination: url).font(.footnote)
                    } else {
                        Text(rule.cite).font(.footnote).foregroundStyle(Color.orange)
                    }
                }
            }
        } footer: {
            Text("This register says what is on record. It does not say a building complies with the law.")
        }
    }

    private func load() async {
        do {
            registers = BuildingRegisters(json: try await Backend.shared.call(.building_registers, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// The website's register forms, one at a time.
private struct RegisterForm: View {
    let which: BuildingRegistersView.Sheet
    let registers: BuildingRegisters
    let onDone: @MainActor ((ok: Bool, words: String)) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var place = BuildingRegisters.PlaceDraft()
    @State private var person = BuildingRegisters.PersonDraft()
    @State private var treatment = BuildingRegisters.TreatmentDraft()
    @State private var campus = ""
    @State private var kind = ""
    @State private var program = "Asbestos"
    @State private var day = Date()
    @State private var one = ""
    @State private var two = ""
    @State private var changed = false
    @State private var changes = ""
    @State private var working = false
    @State private var problem: String?

    var body: some View {
        Form {
            fields
            if let problem { Section { Text(problem).foregroundStyle(Color.orange) } }
            Section {
                Button("Save") { Task { await send() } }
                    .disabled(working || step.args == nil)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        .onAppear { start() }
    }

    private var title: String {
        switch which {
        case .place: return "A place with asbestos"
        case .plan: return "Management plan"
        case .check: return "Record a check"
        case .person: return "Trained or licensed"
        case .treatment: return "Plan a treatment"
        case .notice: return "Record a notice"
        case let .close(_, done): return done ? "Treatment done" : "Cancel the treatment"
        }
    }

    private func start() {
        switch which {
        case let .place(p): if let p { place = BuildingRegisters.PlaceDraft(p) }
        case let .plan(b):
            campus = b.id
            one = b.keptAt
            two = b.contact
            if let on = b.planOn, let date = MileageMath.date(on) { day = date }
        case let .check(b):
            campus = b.id
            kind = BuildingRegisters.checkKinds[0]
        case let .person(p): if let p { person = BuildingRegisters.PersonDraft(p) }
        case .notice: kind = BuildingRegisters.noticeKinds[0]
        case .treatment, .close: break
        }
    }

    @ViewBuilder private var fields: some View {
        switch which {
        case .place: placeFields
        case let .plan(b):
            Section {
                DatePicker("In effect since", selection: $day, in: ...Date(), displayedComponents: .date)
                TextField("Where the plan is kept", text: $one)
                TextField("Designated person", text: $two)
            } header: {
                Text(b.name)
            } footer: {
                Text("With no check on record, the first ones are counted from this day.")
            }
        case let .check(b):
            Section {
                Picker("Kind", selection: $kind) {
                    ForEach(BuildingRegisters.checkKinds, id: \.self) { value in Text(value).tag(value) }
                }
                DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date)
                TextField("Who did it", text: $one)
                TextField("Accreditation state and number", text: $two)
                Toggle("Something changed", isOn: $changed)
                if changed { TextField("What changed", text: $changes, axis: .vertical) }
            } header: {
                Text(b.name)
            } footer: {
                Text("A reinspection is done by an accredited inspector (40 CFR 763.85(b)), so it needs the number. A change opens a work order.")
            }
        case .person: personFields
        case .treatment: treatmentFields
        case .notice:
            Section {
                Picker("About", selection: $program) {
                    Text("Asbestos").tag("Asbestos")
                    Text("Pests").tag("Pests")
                }
                Picker("Kind", selection: $kind) {
                    ForEach(BuildingRegisters.noticeKinds, id: \.self) { value in Text(value).tag(value) }
                }
                buildingPicker($campus, blank: "Whole district")
                DatePicker("Day", selection: $day, in: ...Date(), displayedComponents: .date)
                TextField("Who was told", text: $one)
                TextField("How", text: $two)
            } footer: {
                Text("Name a group, a company or a role. Leave students' names out.")
            }
        case let .close(t, done):
            Section {
                if done, t.usesPesticide { TextField("How much was used", text: $one) }
                TextField(done ? "Note (optional)" : "Why", text: $two, axis: .vertical)
            } header: {
                Text("\(t.campus), \(t.area)")
            }
        }
    }

    private func buildingPicker(_ selection: Binding<String>, blank: String) -> some View {
        Picker("Building", selection: selection) {
            Text(blank).tag("")
            ForEach(registers.campuses) { choice in Text(choice.name).tag(choice.id) }
        }
    }

    @ViewBuilder private var placeFields: some View {
        Section {
            if place.id == nil { buildingPicker($place.campus, blank: "Choose one") }
            TextField("Area", text: $place.area)
            TextField("Material", text: $place.material)
            TextField("How much (optional)", text: $place.amount)
            Picker("Crumbles by hand when dry", selection: $place.crumbles) {
                Text("Not known").tag("")
                Text("Yes").tag("true")
                Text("No").tag("false")
            }
            Toggle("Assumed, not tested", isOn: $place.assumed)
        }
        Section {
            Picker("Condition", selection: $place.condition) {
                ForEach(BuildingRegisters.conditions, id: \.self) { value in Text(value).tag(value) }
            }
            Picker("Is it still there?", selection: $place.status) {
                ForEach(BuildingRegisters.statuses, id: \.self) { value in Text(value).tag(value) }
            }
            if place.status != "In place" {
                OptionalDay(title: "Day it was sealed or removed", date: $place.changedOn)
            }
            Toggle("Warning label in place", isOn: $place.labeled)
            TextField("Note (optional)", text: $place.note, axis: .vertical)
        }
    }

    @ViewBuilder private var personFields: some View {
        Section {
            Picker("For", selection: $person.role) {
                ForEach(BuildingRegisters.roles, id: \.self) { value in Text(value).tag(value) }
            }
            Picker("On staff", selection: $person.person) {
                Text("Not on the Maintenance team").tag("")
                ForEach(registers.team) { member in Text(member.name).tag(member.id) }
            }
            if person.person.isEmpty { TextField("Name", text: $person.name) }
            TextField("Company (optional)", text: $person.company)
            if person.role == "IPM coordinator" { OptionalDay(title: "Named on", date: $person.since) }
            OptionalDay(title: "Training or course done on", date: $person.doneOn)
            TextField("Hours", text: $person.hours).keyboardType(.decimalPad)
            TextField("License or accreditation number", text: $person.number)
            OptionalDay(title: "Good until, as printed", date: $person.goodUntil)
            Toggle("In use", isOn: $person.active)
        }
    }

    @ViewBuilder private var treatmentFields: some View {
        Section {
            buildingPicker($treatment.campus, blank: "Choose one")
            TextField("Area", text: $treatment.area)
            Toggle("Indoors", isOn: $treatment.indoors)
            TextField("Pest", text: $treatment.pest)
            TextField("What was tried first, and why this", text: $treatment.why, axis: .vertical)
            DatePicker("Planned for", selection: $treatment.plannedFor, in: Date()...)
            Toggle("Uses a pesticide", isOn: $treatment.usesPesticide)
        }
        if treatment.usesPesticide {
            Section {
                TextField("Product", text: $treatment.product)
                TextField("EPA registration number (optional)", text: $treatment.epaNumber)
                Picker("Class", selection: $treatment.grade) {
                    ForEach(["Green", "Yellow", "Red"], id: \.self) { value in Text(value).tag(value) }
                }
                Picker("Licensed applicator", selection: $treatment.applicator) {
                    Text(registers.applicators.isEmpty ? "Add one under People first" : "Choose one").tag("")
                    ForEach(registers.applicators) { value in Text(value.name).tag(value.id) }
                }
                DatePicker("Keep people out until", selection: $treatment.keepOutUntil, in: Date()...)
                if treatment.grade != "Green" {
                    TextField("Approved by", text: $treatment.approvedBy)
                    TextField("Why it is needed", text: $treatment.approvalReason, axis: .vertical)
                }
                TextField("Emergency reason, if it can't wait 48 hours", text: $treatment.emergency)
                Toggle("Space is vacant and unused", isOn: $treatment.vacant)
            } footer: {
                Text("For an indoor treatment the applicator gives the school a pest control sign at least 48 hours before (4 TAC 7.146). How long people stay out comes from the product's label; the state's own times are not confirmed yet.")
            }
        }
        Section {
            ForEach(treatment.problems, id: \.self) { line in
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    /// The website's own function for this form, with what was filled in, or no arguments until it is complete.
    private var step: (call: ServerCall, args: JSONValue?) {
        switch which {
        case .place: return (.save_asbestos_place, place.args())
        case .plan: return (.save_asbestos_plan, BuildingRegisters.planArgs(campus: campus, inEffect: day, keptAt: one, contact: two))
        case .check: return (.record_asbestos_check, BuildingRegisters.checkArgs(campus: campus, kind: kind, day: day, by: one, accreditation: two, changed: changed, changes: changes))
        case .person: return (.save_building_person, person.args())
        case .treatment: return (.plan_pest_treatment, treatment.args())
        case .notice: return (.record_building_notice, BuildingRegisters.noticeArgs(program: program, kind: kind, campus: campus, told: one, how: two, day: day))
        case let .close(t, done): return (.close_pest_treatment, BuildingRegisters.closeArgs(t.id, done: done, amountUsed: one, note: two))
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        let now = step
        let done = await sendDistrictWork(now.call, now.args, said: "Saved.")
        if done.ok { onDone(done) } else { problem = done.words }
    }
}

/// A day that may be left out.
private struct OptionalDay: View {
    let title: String
    @Binding var date: Date?

    var body: some View {
        Toggle(title, isOn: Binding(get: { date != nil }, set: { date = $0 ? (date ?? Date()) : nil }))
        if date != nil {
            DatePicker(title, selection: Binding(get: { date ?? Date() }, set: { date = $0 }), displayedComponents: .date)
                .labelsHidden()
                .accessibilityLabel(title)
        }
    }
}
