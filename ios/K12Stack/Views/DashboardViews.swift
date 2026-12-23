import Charts
import K12StackCore
import SwiftUI

// The Dashboard on the phone (Core 0380), the same as the website's: the person's goals, and under each its measures; a
// measure in full; choosing which ones show; and the district's goals and targets. The server answers and checks who may
// change what. The phone computes no number and keeps none.

private extension Dashboard.Standing {
    var color: Color {
        switch self {
        case .attention: return .red
        case .closer, .notYet: return .accentColor
        case .atTarget, .better, .caughtUp: return .green
        }
    }
}

/// A mark and the word that says it, so nothing depends on the color.
private struct StandingLabel: View {
    let standing: Dashboard.Standing

    var body: some View {
        Label {
            Text(LocalizedStringKey(standing.rawValue)).foregroundStyle(.primary)
        } icon: {
            Image(systemName: standing.symbol).foregroundStyle(standing.color)
        }
        .font(.footnote.weight(.semibold))
    }
}

struct DashboardView: View {
    @State var page: Dashboard.Page?
    @State private var problem: String?
    @State private var choosing = false
    @State var thanks: Dashboard.Thanks?
    @State private var thanking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let page, page.allowed {
                    content(page)
                } else if let page {
                    Text(page.reason ?? "Your measures are not open to you yet.").foregroundStyle(.secondary)
                } else if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                } else {
                    ProgressView("Loading your Dashboard").frame(maxWidth: .infinity)
                }
            }
            .padding()
        }
        .background(Backdrop())
        .navigationTitle("Dashboard")
        .navigationBarTitleDisplayMode(.inline)
        .task { if page == nil { await load() } }
        .refreshable { await load() }
        .sheet(isPresented: $choosing) {
            if let page {
                ChooseMeasuresView(page: page) { self.page = $0 }
            }
        }
        .sheet(isPresented: $thanking) { ThankForm(people: thanks?.people ?? []) }
    }

    @ViewBuilder private func content(_ page: Dashboard.Page) -> some View {
        Text(page.says)
            .font(.title2.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        if let focus = page.focus {
            NavigationLink(value: Route.measure(focus.id)) {
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if let about = page.items.first(where: { $0.id == focus.id })?.label {
                            Text("A good next step: \(about)")
                        } else {
                            Text("A good next step")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    Text(focus.text).font(.headline).multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .contentShape(Rectangle())
                .pane(tint: .accentColor)
            }
            .buttonStyle(.plain)
        }
        if !page.unavailable.isEmpty {
            Text("Not shown right now: \(page.unavailable.joined(separator: "; ")).")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if let latest = thanks?.received.first {
            VStack(alignment: .leading, spacing: 8) {
                Text("Thank you").font(.headline).accessibilityAddTraits(.isHeader).padding(.horizontal, 4)
                ThankCard(note: latest)
                if let earlier = thanks?.received.dropFirst(), !earlier.isEmpty {
                    DisclosureGroup("Earlier thank-yous") {
                        ForEach(Array(earlier)) { ThankCard(note: $0) }
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 4)
                }
            }
        }
        ForEach(page.groups) { group in
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.goal.title).font(.headline).accessibilityAddTraits(.isHeader)
                    if let serves = group.goal.serves {
                        Text("Helps carry out: \(serves)").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 4)
                // One measure takes the whole width; two or more sit side by side.
                LazyVGrid(columns: group.items.count == 1 ? [GridItem(.flexible())] : [GridItem(.adaptive(minimum: 158), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    ForEach(group.items) { item in
                        NavigationLink(value: Route.measure(item.id)) { MeasureTile(item: item) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        Text(page.privacy).font(.footnote).foregroundStyle(.secondary)
        Button {
            choosing = true
        } label: {
            Label("Choose my measures", systemImage: "checklist").frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        NavigationLink(value: Route.goals) {
            Label(page.setsGoals ? "Goals and targets" : "All the district's goals", systemImage: "scope").frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        if let people = thanks?.people, !people.isEmpty {
            Button {
                thanking = true
            } label: {
                Label("Thank someone", systemImage: "hand.thumbsup").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
        }
    }

    private func load() async {
        do {
            page = Dashboard.Page(json: try await Backend.shared.call(.my_measures, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
        // The thank-yous are extra: if they fail to load, the Dashboard still opens.
        if let reply = try? await Backend.shared.call(.my_thanks, .object([:])) {
            thanks = Dashboard.Thanks(json: reply)
        }
    }
}

/// A leader's own words, with their name under them.
private struct ThankCard: View {
    let note: Dashboard.ThankYou

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(note.about).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Text(note.signed).font(.footnote).foregroundStyle(.secondary)
            Text(PlainDay.words(note.on)).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .pane(tint: .green)
        .accessibilityElement(children: .combine)
    }
}

/// A signed thank-you to one person who reports to the leader. The leader writes it; nothing sends one by itself.
private struct ThankForm: View {
    @Environment(\.dismiss) private var dismiss
    let people: [Dashboard.Choice]
    @State private var person = ""
    @State private var about = ""
    @State private var problem: String?
    @State private var sending = false

    init(people: [Dashboard.Choice]) {
        self.people = people
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Who", selection: $person) {
                        Text("Choose a person").tag("")
                        ForEach(people) { Text($0.name).tag($0.id) }
                    }
                    TextField("What they did", text: $about, axis: .vertical).lineLimit(3...6)
                } footer: {
                    Text("One thing they did, in a sentence. Leave out students' names. It shows on their Dashboard with your name, and nobody else sees it.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("Thank someone")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") { Task { await send() } }.disabled(sending || Dashboard.thanksArgs(to: person, about: about) == nil)
                }
            }
        }
    }

    private func send() async {
        guard let args = Dashboard.thanksArgs(to: person, about: about) else { return }
        sending = true
        defer { sending = false }
        do {
            let reply = try await Backend.shared.call(.send_thanks, args)
            guard reply["allowed"]?.bool == true else {
                problem = reply["reason"]?.string ?? "That was not sent."
                return
            }
            dismiss()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct MeasureTile: View {
    let item: Dashboard.Item

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.label)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(item.whose).font(.caption).foregroundStyle(.secondary)
            Text(item.value)
                .font(item.has ? .title.weight(.semibold) : .headline)
                .foregroundStyle(item.has ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            TargetMeter(item: item)
            if let standing = item.standing { StandingLabel(standing: standing) }
            if !item.note.isEmpty {
                Text(item.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .contentShape(Rectangle())
        .pane(radius: 18)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.spoken)
        .accessibilityHint("Opens how it is counted and what to do next.")
    }
}

/// How far along the way to the target. Nothing when no target is set.
private struct TargetMeter: View {
    let item: Dashboard.Item

    var body: some View {
        if item.has, let progress = item.progress, let target = item.target {
            ProgressView(value: min(max(progress, 0), 1))
                .tint(item.met == true ? Color.green : Color.accentColor)
                .accessibilityHidden(true)
            Text("Target \(target)").font(.caption).foregroundStyle(.secondary)
        }
    }
}

// MARK: - One measure in full

struct MeasureDetailView: View {
    @Environment(AppModel.self) private var model
    let id: String
    @State var detail: Dashboard.Detail?
    @State private var problem: String?

    var body: some View {
        List {
            GlassRows {
                if let detail {
                    content(detail)
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the measure") }
                }
            }
        }
        .glassList()
        .navigationTitle(detail?.item.label ?? "Measure")
        .navigationBarTitleDisplayMode(.inline)
        .task { if detail == nil { await load() } }
        .refreshable { await load() }
    }

    @ViewBuilder private func content(_ d: Dashboard.Detail) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text(d.item.label).font(.headline)
                Text(d.item.whose).font(.footnote).foregroundStyle(.secondary)
                Text(d.item.value).font(.system(.largeTitle, weight: .semibold))
                TargetMeter(item: d.item)
                if let standing = d.item.standing { StandingLabel(standing: standing) }
                if !d.item.note.isEmpty { Text(d.item.note) }
            }
            .accessibilityElement(children: .combine)
            if let next = d.item.next {
                VStack(alignment: .leading, spacing: 2) {
                    Text("A good next step").font(.footnote).foregroundStyle(.secondary)
                    Text(next).fontWeight(.semibold)
                }
                .accessibilityElement(children: .combine)
            }
            if let screen = Dashboard.screen(for: d.item.link, in: model.areas) {
                NavigationLink(value: Route.screen(screen)) { Label("Open the records", systemImage: "arrow.forward.circle") }
            } else if d.item.link == "#/me" {
                NavigationLink(value: Route.waiting) { Label("Open my to-dos", systemImage: "arrow.forward.circle") }
            }
        }
        if d.drawn {
            Section {
                Chart {
                    ForEach(d.points) { point in
                        BarMark(x: .value("Four weeks from", point.short), y: .value("Measure", point.value ?? 0), width: .fixed(22))
                            .foregroundStyle(point.id == d.points.last?.id ? Color.accentColor : Color.accentColor.opacity(0.38))
                            .cornerRadius(4)
                            .annotation(position: .top) {
                                if point.id == d.points.last?.id, point.value != nil {
                                    Text(point.says).font(.caption.weight(.semibold))
                                }
                            }
                            .accessibilityLabel(point.short)
                            .accessibilityValue(point.value == nil ? "Nothing to count" : point.says)
                    }
                    if let target = d.targetLine {
                        RuleMark(y: .value("Target", target))
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Target")
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 170)
                .padding(.top, 8)
                DisclosureGroup("See the numbers") {
                    ForEach(d.points) { point in
                        LabeledContent("From \(point.short)", value: point.value == nil ? "Nothing to count" : point.says)
                    }
                }
            } header: {
                Text("Four weeks at a time")
            } footer: {
                if d.targetLine != nil { Text("The dashed line is the target.") }
            }
        }
        Section {
            if let goal = d.goalTitle {
                fact("The goal it serves", goal, [d.serves.map { "Helps carry out: \($0)" }, d.owner.map { "Led by \($0)" }])
            }
            if let feeds = d.feeds { fact("What your work adds to", feeds, []) }
            if let aim = d.item.aim { fact("What to aim for", aim, [d.targetNote, d.targetBy.map { "Set by \($0)" }]) }
            fact("How it is counted", [d.item.counts, d.partly].compactMap { $0 }.joined(separator: " "), [])
            if let published = d.published {
                fact("For comparison: \(published)", "\(d.publishedBasis ?? "") It is not a target.", [])
                if let url = d.publishedURL { Link("Read the report", destination: url) }
            }
        } footer: {
            Text(d.privacy)
        }
    }

    private func fact(_ title: String, _ text: String, _ more: [String?]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(LocalizedStringKey(title)).font(.footnote).foregroundStyle(.secondary)
            Text(text)
            ForEach(more.compactMap { $0 }, id: \.self) { line in
                Text(line).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        do {
            let reply = try await Backend.shared.call(.my_measure, Dashboard.measureArgs(id))
            detail = Dashboard.Detail(json: reply)
            problem = detail == nil ? (reply["reason"]?.string ?? "That measure is not one you can see.") : nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Choosing which ones show

struct ChooseMeasuresView: View {
    @Environment(\.dismiss) private var dismiss
    @State var page: Dashboard.Page
    let changed: (Dashboard.Page) -> Void
    @State private var problem: String?
    @State private var saving = false

    var body: some View {
        NavigationStack {
            List {
                GlassRows {
                    Section {
                        ForEach(page.items) { item in
                            Button {
                                Task { await toggle(item) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.label).foregroundStyle(Color.primary)
                                        Text(item.whose).font(.footnote).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: item.shown ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(item.shown ? Color.accentColor : Color.secondary)
                                        .accessibilityHidden(true)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(item.shown ? .isSelected : [])
                        }
                    } footer: {
                        Text("Choose up to \(page.most). Take them all off to go back to the starting set.")
                    }
                    if let problem {
                        Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                }
            }
            .glassList()
            .disabled(saving)
            .navigationTitle("Choose my measures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func toggle(_ item: Dashboard.Item) async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.save_my_measures, Dashboard.choiceArgs(page.choice(toggling: item.id)))
            guard reply["allowed"]?.bool == true else {
                problem = reply["reason"]?.string ?? "That was not saved."
                return
            }
            page = Dashboard.Page(json: try await Backend.shared.call(.my_measures, .object([:])))
            problem = nil
            changed(page)
        } catch {
            problem = Assistant.message(error)
        }
    }
}

// MARK: - Goals and targets

struct GoalsView: View {
    @State var board: Dashboard.Board?
    @State private var problem: String?
    @State private var goal: Dashboard.BoardGoal?
    @State private var measure: Dashboard.BoardMeasure?

    var body: some View {
        List {
            GlassRows {
                if let board, board.allowed {
                    Section {
                        Text(board.goals.contains(where: \.canSet)
                             ? "You set the goals and targets of the work you lead. A goal marked Suggested is a starting point until you save it in your own words."
                             : "What each department is working toward. No one's own numbers are here.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(board.goals) { row in section(row) }
                } else if let board {
                    Section { Text(board.reason ?? "Goals and targets are for the district's staff.").foregroundStyle(.secondary) }
                } else if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                } else {
                    Section { ProgressView("Loading the goals") }
                }
            }
        }
        .glassList()
        .navigationTitle("Goals and targets")
        .navigationBarTitleDisplayMode(.inline)
        .task { if board == nil { await load() } }
        .refreshable { await load() }
        .sheet(item: $goal) { row in
            GoalForm(goal: row, priorities: board?.priorities ?? [], people: board?.people ?? []) { await load() }
        }
        .sheet(item: $measure) { row in
            TargetForm(measure: row) { await load() }
        }
    }

    private func section(_ row: Dashboard.BoardGoal) -> some View {
        Section {
            if row.canSet {
                Button(row.suggested ? "Make it ours" : "Change this goal") { goal = row }
            }
            ForEach(row.measures) { m in
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.label).fontWeight(.semibold)
                    Text(m.used ? (m.mine ? "Each person's own" : "Total") : "Left out for everyone").font(.caption).foregroundStyle(.secondary)
                    Text(m.line).font(.footnote).foregroundStyle(.secondary)
                    if row.canSet, m.takesTarget {
                        Button(m.target == nil ? "Set a target" : "Change the target") { measure = m }
                            .font(.footnote)
                            .buttonStyle(.borderless)
                    }
                }
            }
        } header: {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(.headline).foregroundStyle(Color.primary).textCase(nil)
                Text(row.suggested ? "Suggested · \(row.line)" : row.line).font(.footnote).textCase(nil)
            }
        }
    }

    private func load() async {
        do {
            board = Dashboard.Board(json: try await Backend.shared.call(.goals_board, .object([:])))
            problem = nil
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct GoalForm: View {
    @Environment(\.dismiss) private var dismiss
    let goal: Dashboard.BoardGoal
    let priorities: [Dashboard.Choice]
    let people: [Dashboard.Choice]
    let saved: () async -> Void
    @State private var title: String
    @State private var serves: String
    @State private var owner: String
    @State private var problem: String?
    @State private var saving = false

    init(goal: Dashboard.BoardGoal, priorities: [Dashboard.Choice], people: [Dashboard.Choice], saved: @escaping () async -> Void) {
        self.goal = goal
        self.priorities = priorities
        self.people = people
        self.saved = saved
        _title = State(initialValue: goal.title)
        _serves = State(initialValue: goal.serves ?? "")
        _owner = State(initialValue: goal.owner ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("In your own words") {
                    TextField("The goal", text: $title, axis: .vertical).lineLimit(2...4)
                }
                Section {
                    Picker("District priority", selection: $serves) {
                        Text("None chosen").tag("")
                        ForEach(priorities) { Text($0.name).tag($0.id) }
                    }
                    Picker("Who leads it", selection: $owner) {
                        Text("No one named").tag("")
                        ForEach(people) { Text($0.name).tag($0.id) }
                    }
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("The goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(saving || title.trimmingCharacters(in: .whitespaces).count < 5)
                }
            }
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.save_goal, Dashboard.goalArgs(goal.key, title: title, serves: serves, owner: owner))
            guard reply["allowed"]?.bool == true else {
                problem = reply["reason"]?.string ?? "That was not saved."
                return
            }
            await saved()
            dismiss()
        } catch {
            problem = Assistant.message(error)
        }
    }
}

private struct TargetForm: View {
    @Environment(\.dismiss) private var dismiss
    let measure: Dashboard.BoardMeasure
    let saved: () async -> Void
    @State private var target: String
    @State private var note: String
    @State private var used: Bool
    @State private var problem: String?
    @State private var saving = false

    init(measure: Dashboard.BoardMeasure, saved: @escaping () async -> Void) {
        self.measure = measure
        self.saved = saved
        _target = State(initialValue: measure.target.map { $0.formatted(.number.grouping(.never)) } ?? "")
        _note = State(initialValue: measure.note ?? "")
        _used = State(initialValue: measure.used)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(measure.counts).font(.footnote).foregroundStyle(.secondary)
                    if let rule = measure.rule { Text(rule).font(.footnote) }
                }
                Section {
                    LabeledContent(measure.better == "up" ? "At least (\(measure.unit))" : "At most (\(measure.unit))") {
                        TextField("No target", text: $target)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    TextField("Why this number (people see this)", text: $note, axis: .vertical)
                    if !measure.always { Toggle("The district uses this measure", isOn: $used) }
                } footer: {
                    Text("Leave the number empty for no target. A person's own number is never red, whatever the target.")
                }
                if let problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle(measure.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { Task { await save() } }.disabled(saving) }
            }
        }
    }

    private func save() async {
        guard let args = Dashboard.targetArgs(measure.id, typed: target, note: note, used: used) else {
            problem = "Type the target as a number."
            return
        }
        saving = true
        defer { saving = false }
        do {
            let reply = try await Backend.shared.call(.save_measure_target, args)
            guard reply["allowed"]?.bool == true else {
                problem = reply["reason"]?.string ?? "That was not saved."
                return
            }
            await saved()
            dismiss()
        } catch {
            problem = Assistant.message(error)
        }
    }
}
