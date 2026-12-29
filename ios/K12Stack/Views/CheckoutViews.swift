import K12StackCore
import SwiftUI
import VisionKit

// Check-out (0378): devices, books and materials handed to students and taken back. Student Records opens it for the
// campus office and Information Technology opens it for Technology; the server gives each only their own campuses.
// Tags are read with the scanner the app already has (ScanView). Every change goes through the website's own function.

@MainActor private func coCall(_ call: ServerCall, _ args: [String: JSONValue] = [:]) async throws -> JSONValue {
    try await Backend.shared.call(call, .object(args))
}

private func coTone(_ tone: String) -> Color {
    switch tone {
    case "ok": return Color.green
    case "warn": return Color.orange
    case "bad": return Color.red
    default: return Color.secondary
    }
}

private struct CheckoutRow: View {
    let title: String
    var detail: String = ""
    var more: String = ""
    var tone: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(.secondary) }
            if !more.isEmpty { Text(more).font(.footnote).foregroundStyle(coTone(tone)) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The camera and a box to type in, for one tag at a time. A code held in view counts once: it is read again only after
/// it has been out of view for a few seconds.
private struct CheckoutScanner: View {
    var label: String = "Tag, barcode or title code"
    var onCode: (String) -> Void
    @State private var typed = ""
    @State private var seen: [String: Date] = [:]
    @State private var camera = false

    private var canScan: Bool { DataScannerViewController.isSupported && DataScannerViewController.isAvailable }

    var body: some View {
        if canScan {
            Toggle("Use the camera", isOn: $camera)
            if camera {
                LiveScanner(mode: .equipment, onCode: { take($0) }, onText: { _ in })
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityLabel("Camera. Point it at a barcode.")
            }
        }
        HStack {
            TextField(label, text: $typed)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { enter() }
            Button("Add") { enter() }
                .buttonStyle(.bordered)
                .disabled(typed.isEmpty)
        }
    }

    private func enter() {
        if let tag = ScanCode.tag(from: typed) { onCode(tag) }
        typed = ""
    }

    private func take(_ payload: String) {
        guard let tag = ScanCode.tag(from: payload) else { return }
        let before = seen[tag]
        seen[tag] = Date()
        if let before, Date().timeIntervalSince(before) < 4 { return }
        onCode(tag)
    }
}

struct CheckoutView: View {
    @State private var campus = ""
    @State private var typed = ""
    @State private var query = ""

    var body: some View {
        StudentRecordsNoticeGate(title: "Check-out") {
            SafetyPage("Check-out", key: "\(campus)/\(query)", closed: StudentCheckout.notYours, load: { () async throws -> StudentCheckout.Overview? in
                var args: [String: JSONValue] = [:]
                if !campus.isEmpty { args["p_campus"] = .string(campus) }
                if !query.isEmpty { args["p_q"] = .string(query) }
                let o = StudentCheckout.Overview(json: try await coCall(.checkout_overview, args))
                return o.allowed ? o : nil
            }) { o, ask in
                Section {
                    Text(o.nextWords)
                    if o.campuses.count > 1 {
                        Picker("Campus", selection: $campus) {
                            ForEach(o.campuses) { c in Text(c.label).tag(c.value == o.campus && campus.isEmpty ? "" : c.value) }
                        }
                    } else if !o.campusName.isEmpty {
                        LabeledContent("Campus", value: o.campusName)
                    }
                    if o.campus != nil {
                        NavigationLink("Check out") { CheckoutOutView(overview: o) }
                        NavigationLink("Check in") { CheckoutInView(overview: o) }
                    }
                    NavigationLink("Titles, prices and campuses") { CheckoutListsView() }
                } header: {
                    Text("Who's on first")
                }
                if !o.leaving.isEmpty {
                    Section("To collect: students who left") {
                        ForEach(o.leaving) { s in
                            NavigationLink {
                                CheckoutStudentView(student: s.student, overview: o)
                            } label: {
                                CheckoutRow(title: s.name, more: s.line, tone: "bad")
                            }
                        }
                    }
                }
                Section {
                    LabeledContent("Items out", value: "\(o.out)")
                    LabeledContent("Students with items", value: "\(o.students)")
                    LabeledContent("Past their date", value: "\(o.overdue)").foregroundStyle(o.overdue > 0 ? Color.orange : Color.primary)
                    TextField("Name, student number, tag or title", text: $typed)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { query = typed.trimmingCharacters(in: .whitespacesAndNewlines) }
                    if o.items.isEmpty { Text(query.isEmpty ? "Nothing is checked out." : "Nothing out matches that.").foregroundStyle(.secondary) }
                    ForEach(o.items) { i in
                        NavigationLink {
                            CheckoutStudentView(student: i.student ?? "", overview: o)
                        } label: {
                            CheckoutRow(title: i.studentName ?? "A student", detail: "\(i.title) · \(i.line)", more: i.dueWords, tone: i.tone)
                        }
                    }
                } header: {
                    Text("Out now")
                } footer: {
                    Text(o.items.count >= 500 ? "The first 500. Search to see others." : "")
                }
                Section {
                    if o.losses.isEmpty { Text("Nothing recorded.").foregroundStyle(.secondary) }
                    ForEach(o.losses) { l in
                        VStack(alignment: .leading, spacing: 6) {
                            CheckoutRow(title: "\(l.name) · \(l.code)", detail: l.line, more: l.amountWords)
                            if let ticket = l.ticket {
                                Text("Repair ticket \(ticket)").font(.footnote).foregroundStyle(.secondary)
                            } else if l.mayRepair {
                                Button("Open a repair ticket") { ask(SafetyAction(StudentCheckout.repairForm(l))) }
                                    .buttonStyle(.borderless)
                                    .font(.footnote)
                                    .accessibilityLabel("Open a repair ticket for \(l.code)")
                            }
                            Button(l.kind == "Lost" ? "It was found" : "Take back") { ask(SafetyAction(StudentCheckout.foundForm(l))) }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                                .accessibilityLabel("Take back the record for \(l.code)")
                        }
                    }
                } header: {
                    Text("Lost and damaged")
                } footer: {
                    Text(StudentCheckout.noCharge)
                }
                if o.campus != nil {
                    Section {
                        if o.counts.isEmpty { Text("No count yet.").foregroundStyle(.secondary) }
                        ForEach(o.counts) { c in
                            NavigationLink {
                                CheckoutCountView(id: c.id)
                            } label: {
                                CheckoutRow(title: c.kind, detail: c.line)
                            }
                        }
                        if !o.countKinds.isEmpty {
                            Button("Start a count") { ask(SafetyAction(StudentCheckout.startCountForm(o))) }
                        }
                    } header: {
                        Text("Counts")
                    } footer: {
                        Text(StudentCheckout.countNote)
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct CheckoutStudentView: View {
    let student: String
    let overview: StudentCheckout.Overview

    var body: some View {
        SafetyPage("What they have", closed: "This student isn't at one of your campuses here.", load: { () async throws -> StudentCheckout.StudentScreen? in
            let s = StudentCheckout.StudentScreen(json: try await coCall(.checkout_student, ["p_student": .string(student)]))
            return s.allowed ? s : nil
        }) { s, ask in
            Section {
                Text(s.name).font(.headline)
                Text(s.line).foregroundStyle(.secondary)
            }
            Section("Out now") {
                if s.held.isEmpty { Text("Nothing is out.").foregroundStyle(.secondary) }
                ForEach(s.held) { i in
                    VStack(alignment: .leading, spacing: 6) {
                        CheckoutRow(title: i.title, detail: i.line, more: i.dueWords, tone: i.tone)
                        HStack(spacing: 16) {
                            Button("Check in") { ask(SafetyAction(StudentCheckout.checkInForm(i, campus: overview.campus ?? "", conditions: overview.conditions))) }
                                .accessibilityLabel("Check in \(i.code)")
                            Button("Lost or damaged") { ask(SafetyAction(StudentCheckout.lossForm(checkout: i.id, code: i.code, prices: overview.prices, damageOnly: false))) }
                                .accessibilityLabel("Record \(i.code) lost or damaged")
                        }
                        .buttonStyle(.borderless)
                        .font(.footnote)
                    }
                }
            }
            if !s.past.isEmpty {
                Section("Earlier") {
                    ForEach(s.past) { i in
                        VStack(alignment: .leading, spacing: 6) {
                            CheckoutRow(title: i.title, detail: i.line, more: i.backWords, tone: i.closedAs == "Lost" ? "bad" : "")
                            if i.closedAs == "Returned", !i.hasLoss {
                                Button("Record damage") { ask(SafetyAction(StudentCheckout.lossForm(checkout: i.id, code: i.code, prices: overview.prices, damageOnly: true))) }
                                    .buttonStyle(.borderless)
                                    .font(.footnote)
                                    .accessibilityLabel("Record damage to \(i.code)")
                            }
                        }
                    }
                }
            }
        }
        .privacySensitive()
    }
}

private struct CheckoutOutcomes: View {
    let results: [StudentCheckout.Outcome]

    var body: some View {
        if !results.isEmpty {
            Section("What happened") {
                ForEach(results) { r in
                    CheckoutRow(title: r.code, detail: [r.name, r.student ?? ""].filter { !$0.isEmpty }.joined(separator: " · "), more: r.words, tone: r.ok ? "ok" : "bad")
                }
            }
        }
    }
}

/// Hand out: one student who takes every scan, or a class whose students take one each, in turn.
private struct CheckoutOutView: View {
    let overview: StudentCheckout.Overview
    @State private var basket = StudentCheckout.Basket()
    @State private var classID = ""
    @State private var search = ""
    @State private var found: [StudentCheckout.Student] = []
    @State private var everyone = ""
    @State private var quantity = 1
    @State private var condition = "Good"
    @State private var without: Set<String> = []
    @State private var hasDue = false
    @State private var due = Date()
    @State private var results: [StudentCheckout.Outcome] = []
    @State private var problem: String?
    @State private var working = false

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                CheckoutOutcomes(results: results)
                Section("Who") {
                    Picker("A class or cart", selection: $classID) {
                        Text("Not a class").tag("")
                        ForEach(overview.classes) { c in Text(c.label).tag(c.value) }
                    }
                    TextField("Or one student: name or number", text: $search)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { Task { await find() } }
                    ForEach(found) { s in
                        Button {
                            basket.choose(s)
                            classID = ""
                            found = []
                            search = ""
                        } label: {
                            CheckoutRow(title: s.name, detail: s.line)
                        }
                    }
                }
                Section {
                    if let next = basket.next {
                        CheckoutRow(title: "Next scan goes to \(next.name)", detail: next.line)
                        if !basket.single {
                            Button("Skip this student") { basket.skip() }
                        }
                        CheckoutScanner { add($0) }
                        if !basket.single {
                            TextField("A title for the whole class: its code", text: $everyone)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                            Button("Give one to every student left") {
                                problem = basket.addToEveryoneLeft(everyone, quantity: quantity, condition: condition)
                                if problem == nil { everyone = "" }
                            }
                            .disabled(everyone.isEmpty)
                        }
                        Stepper("How many: \(quantity)", value: $quantity, in: 1...1000)
                        Picker("Condition", selection: $condition) {
                            ForEach(overview.conditions, id: \.self) { c in Text(c).tag(c) }
                        }
                        ForEach(overview.accessories, id: \.self) { a in
                            Toggle(a, isOn: Binding(get: { !without.contains(a) }, set: { on in goesOut(a, on) }))
                        }
                    } else {
                        Text(basket.people.isEmpty ? "Choose a student or a class first." : "Every student in the class has an item in the list.").foregroundStyle(.secondary)
                    }
                } header: {
                    Text("What")
                } footer: {
                    Text("Accessories are kept for devices only.")
                }
                Section("In the list") {
                    if basket.lines.isEmpty { Text("Nothing scanned yet.").foregroundStyle(.secondary) }
                    ForEach(basket.lines) { l in
                        CheckoutRow(title: l.quantity > 1 ? "\(l.code) × \(l.quantity)" : l.code, detail: "\(l.name) · \(l.condition)")
                    }
                    .onDelete { basket.lines.remove(atOffsets: $0) }
                    Toggle("Set a date to bring it back", isOn: $hasDue)
                    if hasDue { DatePicker("Due back", selection: $due, in: Date()..., displayedComponents: .date) }
                    Button {
                        Task { await send() }
                    } label: {
                        if working { ProgressView() } else { Text("Check out \(basket.lines.count)").fontWeight(.semibold) }
                    }
                    .disabled(working || basket.lines.isEmpty)
                }
            }
        }
        .glassList()
        .navigationTitle("Check out")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: classID) { _, picked in
            guard !picked.isEmpty else { return }
            Task { await openClass(picked) }
        }
        .privacySensitive()
    }

    private func add(_ code: String) {
        problem = basket.add(code, quantity: quantity, condition: condition, accessories: overview.accessories.filter { !without.contains($0) })
        if problem == nil {
            quantity = 1
            results = []
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func goesOut(_ accessory: String, _ on: Bool) {
        var left = without
        if on {
            left.remove(accessory)
        } else {
            left.insert(accessory)
        }
        without = left
    }

    private func openClass(_ id: String) async {
        do {
            let reply = try await coCall(.checkout_students, ["p_campus": .string(overview.campus ?? ""), "p_class": .string(id)])
            problem = SafetyScreens.refusal(reply)
            basket.choose(classOf: StudentCheckout.students(reply))
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func find() async {
        do {
            let reply = try await coCall(.checkout_students, ["p_campus": .string(overview.campus ?? ""), "p_q": .string(search)])
            problem = SafetyScreens.refusal(reply)
            found = StudentCheckout.students(reply)
            if problem == nil, found.isEmpty { problem = "No student at this campus matches. Type at least two letters." }
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.check_out, basket.args(campus: overview.campus ?? "", due: hasDue ? SafetyScreens.day(due) : nil))
            if let refused = SafetyScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            results = StudentCheckout.outcomes(reply)
            basket.keepRefused(results)
        } catch {
            problem = Assistant.message(error)
        }
    }
}

/// Take back: scan each item, or a whole cart one after another, then finish.
private struct CheckoutInView: View {
    let overview: StudentCheckout.Overview
    @State private var lines: [StudentCheckout.Line] = []
    @State private var went: [String: [String]] = [:]
    @State private var results: [StudentCheckout.Outcome] = []
    @State private var problem: String?
    @State private var working = false
    @State private var action: SafetyAction?

    var body: some View {
        List {
            GlassRows {
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.orange) }
                }
                CheckoutOutcomes(results: results)
                if results.contains(where: { $0.damaged }) {
                    Section("Came back damaged") {
                        ForEach(results.filter { $0.damaged }) { r in
                            Button("Record the damage to \(r.code)") {
                                action = SafetyAction(StudentCheckout.lossForm(checkout: r.checkout ?? "", code: r.code, prices: overview.prices, damageOnly: true))
                            }
                        }
                    }
                }
                Section {
                    CheckoutScanner(label: "Tag or barcode") { code in Task { await look(code) } }
                } footer: {
                    Text("Books kept by count have no tag: open the student and check them in there.")
                }
                Section("In the list") {
                    if lines.isEmpty { Text("Nothing scanned yet.").foregroundStyle(.secondary) }
                    ForEach($lines) { $line in
                        VStack(alignment: .leading, spacing: 6) {
                            CheckoutRow(title: line.code, detail: line.name)
                            Picker("Condition", selection: $line.condition) {
                                ForEach(overview.conditions, id: \.self) { c in Text(c).tag(c) }
                            }
                            .accessibilityLabel("Condition of \(line.code)")
                            ForEach(went[line.id] ?? [], id: \.self) { a in
                                Toggle("\(a) came back", isOn: Binding(get: { line.accessories.contains(a) }, set: { on in cameBack(line.id, a, on) }))
                            }
                        }
                    }
                    .onDelete { lines.remove(atOffsets: $0) }
                    Button {
                        Task { await send() }
                    } label: {
                        if working { ProgressView() } else { Text("Check in \(lines.count)").fontWeight(.semibold) }
                    }
                    .disabled(working || lines.isEmpty)
                }
            }
        }
        .glassList()
        .navigationTitle("Check in")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $action) { picked in
            NavigationStack {
                SafetyFormView(action: picked) { words in
                    problem = nil
                    results = []
                    action = nil
                    UIAccessibility.post(notification: .announcement, argument: words)
                }
            }
        }
        .privacySensitive()
    }

    private func cameBack(_ id: String, _ accessory: String, _ on: Bool) {
        guard let n = lines.firstIndex(where: { $0.id == id }) else { return }
        var back = lines[n].accessories.filter { $0 != accessory }
        if on { back.append(accessory) }
        lines[n].accessories = back
    }

    private func look(_ code: String) async {
        do {
            let reply = try await coCall(.checkout_item, ["p_code": .string(code)])
            if let refused = SafetyScreens.refusal(reply) {
                problem = refused
                return
            }
            let line = StudentCheckout.Found(json: reply, code: code).line
            guard !lines.contains(where: { $0.id == line.id }) else {
                problem = "\(line.code) is already in the list."
                return
            }
            problem = nil
            results = []
            went[line.id] = line.accessories
            lines.insert(line, at: 0)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            problem = Assistant.message(error)
        }
    }

    private func send() async {
        working = true
        defer { working = false }
        do {
            let reply = try await Backend.shared.call(.check_in, StudentCheckout.checkInArgs(campus: overview.campus ?? "", lines: lines))
            if let refused = SafetyScreens.refusal(reply) {
                problem = refused
                return
            }
            problem = nil
            results = StudentCheckout.outcomes(reply)
            lines = zip(lines, results).filter { !$0.1.ok }.map { $0.0 }
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct CheckoutCountView: View {
    let id: String
    @State private var said = ""
    @State private var quantity = 1
    @State private var turn = 0
    @State private var only = ""

    var body: some View {
        SafetyPage("Count", key: "\(id)/\(turn)", closed: "This count isn't at one of your campuses here.", load: { () async throws -> StudentCheckout.Count? in
            let c = StudentCheckout.Count(json: try await coCall(.item_count, ["p_count": .string(id)]))
            return c.allowed ? c : nil
        }) { c, ask in
            Section {
                Text("\(c.kind), \(c.campusName)").font(.headline)
                Text(c.closed ?? c.started).foregroundStyle(.secondary)
                if c.isOpen, c.countedByMe { Text("Someone who didn't count closes this. It is on their to-do list.") }
                if c.canClose { Button("Close the count") { ask(SafetyAction(StudentCheckout.closeCountForm(c))) } }
            } footer: {
                Text(StudentCheckout.countNote)
            }
            if c.isOpen {
                Section("Scan what is there") {
                    if !said.isEmpty { Text(said).font(.headline) }
                    if c.kind != "Devices" { Stepper("How many, for a title kept by count: \(quantity)", value: $quantity, in: 0...10000) }
                    CheckoutScanner { code in Task { await add(code) } }
                }
            }
            Section("What it says") {
                Picker("Show", selection: $only) {
                    Text("Everything, \(c.lines.count)").tag("")
                    ForEach(c.totals) { t in Text("\(t.value), \(t.label)").tag(t.value) }
                }
                ForEach(c.lines.filter { only.isEmpty || $0.result == only }) { l in
                    CheckoutRow(title: l.code, detail: l.name, more: l.words, tone: l.tone)
                }
            }
        }
    }

    private func add(_ code: String) async {
        do {
            let reply = try await Backend.shared.call(.count_items, StudentCheckout.countArgs(id, code: code, quantity: quantity))
            said = SafetyScreens.refusal(reply) ?? StudentCheckout.countSaid(reply)
            quantity = 1
            UIAccessibility.post(notification: .announcement, argument: said)
            turn += 1
        } catch {
            said = Assistant.message(error)
        }
    }
}

private struct CheckoutListsView: View {
    var body: some View {
        SafetyPage("Titles and prices", closed: StudentCheckout.notYours, load: { () async throws -> StudentCheckout.Lists? in
            let l = StudentCheckout.Lists(json: try await coCall(.checkout_lists))
            return l.allowed ? l : nil
        }) { l, ask in
            Section {
                if l.titles.isEmpty { Text("No titles yet.").foregroundStyle(.secondary) }
                ForEach(l.titles) { t in
                    VStack(alignment: .leading, spacing: 6) {
                        CheckoutRow(title: t.name, detail: t.line, more: t.stock.joined(separator: "\n"))
                        HStack(spacing: 16) {
                            Button("Copies") { ask(SafetyAction(StudentCheckout.copiesForm(t, campuses: l.campuses))) }
                                .accessibilityLabel("Enter copies of \(t.name)")
                            if l.canSetup {
                                Button("Change") { ask(SafetyAction(StudentCheckout.titleForm(t))) }
                                    .accessibilityLabel("Change \(t.name)")
                            }
                        }
                        .buttonStyle(.borderless)
                        .font(.footnote)
                    }
                }
                if l.canSetup {
                    Button("Add a title") { ask(SafetyAction(StudentCheckout.titleForm(nil))) }
                }
            } header: {
                Text("Books and materials")
            }
            Section {
                if l.prices.isEmpty { Text("No prices yet.").foregroundStyle(.secondary) }
                ForEach(l.prices) { p in
                    HStack {
                        CheckoutRow(title: p.label, detail: p.line)
                        Spacer()
                        if l.canSetup {
                            Button("Change") { ask(SafetyAction(StudentCheckout.priceForm(p, titles: l.titles))) }
                                .buttonStyle(.borderless)
                                .font(.footnote)
                                .accessibilityLabel("Change the price for \(p.label)")
                        }
                    }
                }
                if l.canSetup {
                    Button("Add a price") { ask(SafetyAction(StudentCheckout.priceForm(nil, titles: l.titles))) }
                }
            } header: {
                Text("Price list")
            } footer: {
                Text(StudentCheckout.legalNote)
            }
            if l.canSetup {
                Section {
                    ForEach(l.people) { p in
                        VStack(alignment: .leading, spacing: 6) {
                            CheckoutRow(title: p.name, detail: p.line)
                            if p.isMe {
                                Text("Someone else names yours.").font(.footnote).foregroundStyle(.secondary)
                            } else {
                                Menu("Change campuses") {
                                    Button("Name a campus") { ask(SafetyAction(StudentCheckout.nameCampusForm(p, campuses: l.campuses))) }
                                    ForEach(p.campuses) { c in
                                        Button("Take away \(c.label)") { ask(SafetyAction(StudentCheckout.dropCampusForm(p, c))) }
                                    }
                                }
                                .font(.footnote)
                                .accessibilityLabel("Change campuses for \(p.name)")
                            }
                        }
                    }
                } header: {
                    Text("Who in Technology covers which campus")
                } footer: {
                    Text("Naming a campus shows that person the names of its students on this screen, and nothing else about them.")
                }
            }
        }
    }
}
