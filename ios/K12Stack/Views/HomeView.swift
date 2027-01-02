import K12StackCore
import SwiftUI

/// The one screen: what to ask for, what needs you, where your own requests stand, and a place to ask. Everything on it
/// comes from the server.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var draft = ""
    @State private var askInfo = false
    /// All of the to-dos, for everyday staff, whose Home starts with five.
    @State private var showsAllWork = false
    /// A part of Home the ask bar was asked for.
    @State private var jump: EverydayFinder.Place?
    @FocusState private var typing: Bool

    private let end = "end"

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        greeting
                        offline
                        if isEveryday {
                            everydayOrder
                        } else {
                            fullOrder
                        }
                        ForEach(model.entries) { entry in
                            row(entry)
                        }
                        open
                        if model.busy {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id(end)
                    }
                    .padding()
                }
                .background(Backdrop())
                .onChange(of: model.entries.count) { _, _ in
                    withAnimation { proxy.scrollTo(end, anchor: .bottom) }
                }
                .onChange(of: model.card) { _, _ in
                    withAnimation { proxy.scrollTo(end, anchor: .bottom) }
                }
                .onChange(of: jump) { _, place in
                    guard let place else { return }
                    withAnimation { proxy.scrollTo(place, anchor: .top) }
                    jump = nil
                }
                .refreshable { await model.reload() }
            }
            .navigationTitle("K12 Stack")
            .navigationBarTitleDisplayMode(.inline)
            .alert("A change made offline wasn't saved",
                   isPresented: Binding(get: { model.offlineProblem != nil },
                                        set: { if !$0 { model.offlineProblem = nil } })) {
                Button("Copy these words") { UIPasteboard.general.string = model.offlineProblem }
                Button("OK", role: .cancel) {}
            } message: {
                Text(model.offlineProblem ?? "")
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.path.append(.upload)
                    } label: {
                        Label("Scan a document", systemImage: "doc.viewfinder")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.path.append(.scan)
                    } label: {
                        Label("Scan a tag or barcode", systemImage: "barcode.viewfinder")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.settingsOpen = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                if model.me != nil {
                    ToolbarItem(placement: .topBarLeading) { MyNoticesBell() }
                }
                if !model.entries.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Clear") { model.clearConversation() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { askBar }
            .sheet(isPresented: $askInfo) {
                AskInfoSheet(offers: model.offers) { offer in
                    askInfo = false
                    Task { await model.open(offer) }
                }
            }
            .sheet(isPresented: $model.settingsOpen) {
                SettingsView()
                    .environment(model)
            }
            .sheet(item: $model.sharedPhotoDraft) { draft in
                NewWorkOrderSheet(draft: draft) { id in
                    model.sharedPhotoDraft = nil
                    model.path = [.workOrder(id)]
                }
                .environment(model)
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .workOrders: WorkOrdersView()
                case let .workOrder(id): WorkOrderView(id: id)
                case .waiting: WaitingView()
                case .notices: MyNoticesView()
                case let .toDo(id): ToDoView(itemID: id)
                case .mileage: MileageView()
                case let .mileageDay(day): MileageDayView(day: day)
                case .scan: ScanView()
                case let .campuses(key): CampusesView(focus: key)
                case .staffMap: StaffMapView()
                case let .decide(item): ToDoView(itemID: item.id, fallback: item)
                case .upload: UploadView()
                case let .payApp(cc): PayAppUploadView(cc: cc)
                case .invoiceUpload: InvoiceUploadView()
                case .quoteUpload: QuoteUploadView()
                case let .contractReview(id): ContractReviewView(id: id)
                case let .contractFix(id): ContractFixView(id: id)
                case let .release(run): ReleaseView(run: run)
                case let .inspection(vehicle, kind): BusInspectionView(vehicle: vehicle, kind: kind)
                case .tickets: ITTicketsView()
                case let .ticket(id): ITTicketView(id: id)
                case let .myTicket(id): MyTicketView(id: id)
                case let .coding(id): RequisitionCodingView(id: id)
                case let .invoiceException(id): InvoiceExceptionView(id: id)
                case let .planningReview(objective, window): PlanningReviewView(objective: objective, window: window)
                case let .federalEvidence(id): FederalEvidenceView(id: id)
                case let .tripSchedule(id): TripScheduleView(id: id)
                case let .busIncident(id): BusIncidentView(id: id)
                case let .myAppraisal(id): AppraisalView(id: id, mine: true)
                case let .appraisal(id): AppraisalView(id: id, mine: false)
                case let .visitFeedback(id): VisitFeedbackView(id: id)
                case let .walkthrough(visit): WalkthroughView(visit: visit)
                case let .elevateConference(item): ConferenceView(item: item)
                case .dashboard: DashboardView()
                case let .measure(id): MeasureDetailView(id: id)
                case .goals: GoalsView()
                case let .screen(screen):
                    AreaScreenView(screen: screen).modifier(ListsToSendMenu(screen: screen, person: model.me?.person))
                        .modifier(SetupHintBar(app: screen.stack, screen: screen.screen))
                case let .payRun(id): PayRunView(id: id)
                case let .payrollPerson(id): PayrollPersonView(id: id)
                case let .cleanlinessCampus(id): CleanlinessCampusView(location: id)
                case let .cleanlinessInspect(id): CleanlinessInspectView(location: id)
                case let .safetyDoors(id): SafetyDoorsView(campus: id)
                case let .safetyReports(id): SafetyReportsView(campus: id)
                case let .safetyReport(id): SafetyReportsView(campus: nil, report: id)
                case .setup: SetupBoardView()
                case let .signing(item): SignatureToDoView(item: item)
                }
            }
        }
    }

    // MARK: The order

    /// Teachers, campus offices, custodians, drivers and technicians (Everyday in K12StackCore, app/tiers.js on the website).
    private var isEveryday: Bool { model.me?.everyday == true }

    /// The same order as the website's Today: what to ask for, what needs you, what someone else has and what finished
    /// lately, then everything else. Nothing a person has is left out.
    @ViewBuilder private var everydayOrder: some View {
        QuickActionsSection()
        secondStepSoon
        sharingNote
        waiting
        RequestsSection()
            .id(EverydayFinder.Place.requests)
        workOrders
        tickets
        PracticePane()
        dashboard
        HelpAndPeopleSection(screens: Everyday.help(in: model.areas))
        OtherSystemsSection(links: model.otherSystems)
        StacksSection(stacks: model.areas, title: "All tools")
            .id(EverydayFinder.Place.tools)
    }

    @ViewBuilder private var fullOrder: some View {
        QuickActionsSection()
        PracticePane()
        dashboard
        secondStepSoon
        sharingNote
        workOrders
        tickets
        waiting
        RequestsSection()
            .id(EverydayFinder.Place.requests)
        OtherSystemsSection(links: model.otherSystems)
        StacksSection(stacks: model.areas)
    }

    // MARK: Parts

    @ViewBuilder private var greeting: some View {
        if let me = model.me {
            VStack(alignment: .leading, spacing: 2) {
                Text(me.name.isEmpty ? "Hello" : "Hello, \(me.name)")
                    .font(.title2.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text([me.roleLabel, me.district].filter { !$0.isEmpty }.joined(separator: ", "))
                    .foregroundStyle(.secondary)
                if !me.signedIn, !me.practice {
                    Text("Demo district. Nothing here is a real record.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Without a signal: what the screen shows is from earlier, and changes wait on the phone.
    @ViewBuilder private var offline: some View {
        if let words = model.offlineWords {
            VStack(alignment: .leading, spacing: 4) {
                Label(words, systemImage: "wifi.slash")
                    .font(.subheadline.weight(.semibold))
                if let waiting = Outbox.waitingWords(model.waitingChanges) {
                    Text(waiting)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .pane()
            .accessibilityElement(children: .combine)
        } else if let waiting = Outbox.waitingWords(model.waitingChanges) {
            Label(waiting, systemImage: "arrow.triangle.2.circlepath")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// The person's goals and measures (0380). The Dashboard says what went well first, then one good next step.
    @ViewBuilder private var dashboard: some View {
        if model.me != nil {
            NavigationLink(value: Route.dashboard) {
                HStack(spacing: 14) {
                    Image(systemName: "chart.bar.fill")
                        .font(.title)
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("My Dashboard")
                            .font(.title3.weight(.semibold))
                        Text("Your goals, how your work is going and one good next step.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pane()
            .accessibilityElement(children: .combine)
        }
    }

    /// The district's window to set up a second sign-in step (0288): a notice the person can put away, with Set up now.
    @ViewBuilder private var secondStepSoon: some View {
        if let words = model.soonNotice {
            VStack(alignment: .leading, spacing: 10) {
                Label(words, systemImage: "lock.shield")
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 8) {
                    Button("Set up now") { model.setUpNow() }
                        .buttonStyle(.glassProminent)
                    Button("Not now") { model.dismissSoonNotice() }
                        .buttonStyle(.glass)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pane()
        }
    }

    /// Always in view while the person shares their location, so it is never on without them knowing. A tap opens
    /// the switch. For a supervisor, the way to the map of their own staff.
    @ViewBuilder private var sharingNote: some View {
        if model.mileage.sharing {
            Button {
                model.settingsOpen = true
            } label: {
                Label {
                    Text(model.sharing?.supervisor.map { "Sharing your location with \($0) in work hours" } ?? "Sharing your location with your supervisor in work hours")
                        .multilineTextAlignment(.leading)
                } icon: {
                    Image(systemName: "location.fill")
                }
                .font(.subheadline)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pane(radius: 16)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Settings, where you can turn it off.")
        }
        if model.sharing?.seesStaff == true {
            NavigationLink(value: Route.staffMap) {
                Label("Map of my staff", systemImage: "map")
                    .font(.subheadline)
            }
            .padding(.horizontal, 4)
        }
    }

    /// The person's work orders, when that is part of their job: the next one on its own pane, and the way to it.
    @ViewBuilder private var workOrders: some View {
        if let list = model.workOrders, !list.open.isEmpty || (list.mayAssign && !list.waiting.isEmpty) {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(list.open.isEmpty ? "Work orders" : "Your work orders: \(list.open.count) open")
                if let next = list.next {
                    VStack(alignment: .leading, spacing: 12) {
                        NavigationLink(value: Route.workOrder(next.id)) {
                            HStack {
                                WorkOrderRow(order: next, showsAssignee: false)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if let campus = next.campus, campus.canGiveDirections {
                            Button {
                                Directions.open(to: campus)
                            } label: {
                                Label("Directions", systemImage: "car.fill")
                            }
                            .buttonStyle(.glass)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pane()
                }
                if list.mayAssign, !list.waiting.isEmpty {
                    Text(list.waiting.count == 1 ? "1 new work order needs someone." : "\(list.waiting.count) new work orders need someone.")
                        .font(.footnote)
                        .padding(.horizontal, 4)
                }
                NavigationLink(value: Route.workOrders) {
                    Text("All work orders")
                        .font(.footnote)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    /// The person's IT tickets, when the Technology department is theirs: the next one and the way to all of them.
    @ViewBuilder private var tickets: some View {
        if let list = model.itTickets, !list.open.isEmpty || (list.mayAssign && !list.waiting.isEmpty) {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(list.open.isEmpty ? "IT tickets" : "Your IT tickets: \(list.open.count) open")
                if let next = list.next {
                    NavigationLink(value: Route.ticket(next.id)) {
                        HStack {
                            ITTicketRow(ticket: next)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pane()
                }
                if list.mayAssign, !list.waiting.isEmpty {
                    Text(list.waiting.count == 1 ? "1 new ticket needs someone." : "\(list.waiting.count) new tickets need someone.")
                        .font(.footnote)
                        .padding(.horizontal, 4)
                }
                NavigationLink(value: Route.tickets) {
                    Text("All IT tickets")
                        .font(.footnote)
                }
                .padding(.horizontal, 4)
            }
        }
    }

    /// The first of the to-dos, and all of them once an everyday person asks for the rest.
    private var shownWork: [WorkItem] {
        if isEveryday { return showsAllWork ? model.work : Array(model.work.prefix(5)) }
        return Array(model.work.prefix(6))
    }

    /// What needs the person, each thing on its own pane: their to-dos, and any request of theirs that came back to
    /// them. What someone else has, and what finished lately, follow in RequestsSection.
    @ViewBuilder private var waiting: some View {
        let miles = model.mileage.due()
        let mine = model.requestTracker?.needsMe(besides: model.work) ?? []
        let count = model.work.count + mine.count + (miles.isEmpty ? 0 : 1)
        VStack(alignment: .leading, spacing: 8) {
            SectionHeading(count > 0 ? "Action needed by me: \(count)" : "Action needed by me")
            if model.workFailed {
                RequestsNote(text: "Your to-dos didn't load. Pull down to try again.")
            } else if count == 0 {
                Text(model.checkingWork ? "Getting your to-dos" : "Nothing needs you right now.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            if model.checkingWork, count > 0 {
                Text("Checking for changes")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            if count > 0 {
                // Said aloud: how many and from where, never what. The summary on the screen stays on this phone.
                ReadOutRow(label: "Read it to me") {
                    await AppleIntelligence.summary(of: model.work, mileageDays: miles.count, language: model.language)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .pane(radius: 18)
            }
            if let first = miles.first {
                // The day's mileage, kept on this phone until the person approves it.
                NavigationLink(value: miles.count == 1 ? Route.mileageDay(first.day) : Route.mileage) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(miles.count == 1 ? "Approve your mileage for \(MileageMath.dayTitle(first.day))" : "Approve your mileage: \(miles.count) days")
                                .multilineTextAlignment(.leading)
                            Text("\(MileageMath.milesText(miles.reduce(0) { $0 + $1.trackedMiles })) miles tracked on this phone")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .pane(radius: 18)
                }
                .buttonStyle(.plain)
            }
            ForEach(shownWork) { item in
                NavigationLink(value: Route.toDo(item.id)) {
                    HStack {
                        WorkItemRow(item: item)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .pane(radius: 18)
                    .dueEdge(item.dueStatus(), radius: 18)
                }
                .buttonStyle(.plain)
            }
            if isEveryday, model.work.count > 5 {
                Button {
                    showsAllWork.toggle()
                } label: {
                    Text(showsAllWork ? "Show fewer" : "Show all \(model.work.count)")
                        .font(.footnote)
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 4)
            } else if !isEveryday, model.work.count > 6 {
                NavigationLink(value: Route.waiting) {
                    Text("See all \(model.work.count)")
                        .font(.footnote)
                }
                .padding(.horizontal, 4)
            }
            ForEach(mine) { item in
                RequestCard(item: item)
            }
            // A signature waits in the list above (0299); what the person sent for signature, to remind or void, is here.
            SignaturesListLink()
                .font(.footnote)
                .padding(.horizontal, 4)
        }
    }

    @ViewBuilder private func row(_ entry: Entry) -> some View {
        switch entry.body {
        case let .said(text):
            Text(text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .pane(radius: 18, tint: .accentColor)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel("You said: \(text)")
        case let .text(text):
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        case let .problem(text):
            Label(text, systemImage: "exclamationmark.triangle.fill")
        case let .answer(reply, title):
            VStack(alignment: .leading, spacing: 6) {
                AnswerCard(reply: reply, title: title, opens: true)
                if !reply.steps.isEmpty {
                    GuidedStepsView(steps: reply.steps)
                } else if let place = AnswerPlace.button(for: reply) {
                    // The answer's records on the phone's own screen. An answer with no such screen is whole on its
                    // card, so nothing here sends the person to the website (2026-12-16).
                    NavigationLink(value: Route.answer(place)) {
                        Label(place.label, systemImage: "arrow.forward.circle")
                    }
                    .font(.footnote)
                }
            }
        case let .measures(found):
            MeasuresCard(measures: found)
        case let .sent(result):
            SentCard(result: result)
        }
    }

    /// The question or the check card that is open.
    @ViewBuilder private var open: some View {
        if let question = model.question, !question.choices.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(question.choices.prefix(12).enumerated()), id: \.offset) { _, choice in
                    Button(choice.label) {
                        Task { await model.choose(choice) }
                    }
                    .buttonStyle(.glass)
                    .disabled(model.busy)
                }
                if question.choices.count > 12 {
                    Text("Or type the name.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Button("Cancel", role: .cancel) { model.cancel() }
                    .font(.footnote)
            }
        } else if model.question != nil {
            Button("Cancel", role: .cancel) { model.cancel() }
                .font(.footnote)
        }
        if let card = model.card, let pending = model.pending {
            VStack(alignment: .leading, spacing: 10) {
                if !model.cardLead.isEmpty {
                    Text(model.cardLead)
                }
                CheckCardView(card: card)
                Text(card.ready ? "Press Send it, or answer yes, when it looks right." : "It cannot be sent as it is. Change what stopped it, or cancel.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Send it") {
                        Task { await model.send() }
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(!card.ready || model.busy)
                    Menu("Change something") {
                        ForEach(pending.offer.facts, id: \.key) { fact in
                            Button(fact.label) { model.change(fact.key) }
                        }
                    }
                    Spacer()
                    Button("Cancel", role: .cancel) { model.cancel() }
                }
            }
        }
    }

    private var askBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Over the field, so the bar itself never moves: the matches as the person types, or a few quick requests.
            if isAskingFresh {
                if draft.isEmpty {
                    QuickRequestChips { offer, inMyRoom in
                        typing = false
                        Task { await model.open(offer, inMyRoom: inMyRoom) }
                    }
                } else if let found = EverydayFinder.found(findable, draft) {
                    FinderPanel(found: found, choose: take)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                // What the person can ask, and the Siri phrase, behind one button rather than a list on the screen.
                if !model.offers.isEmpty {
                    Button {
                        askInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.title2)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Things you can ask")
                }
                TextField(model.question == nil ? "Ask, or say what you need" : "Your answer", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .pane(radius: 22)
                    .focused($typing)
                    .submitLabel(.send)
                    .onSubmit(sendDraft)
                Button(action: sendDraft) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title)
                }
                .accessibilityLabel("Send")
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.busy)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    /// The field is in use and no question or request is open, so what is typed is a new ask.
    private var isAskingFresh: Bool {
        typing && !model.busy && model.pending == nil && model.question == nil
    }

    /// What the person can find by typing: what the server lets them ask for, and the screens it says they have.
    private var findable: [EverydayFinder.Entry] {
        var places: [EverydayFinder.Place] = [.today, .numbers]
        if model.requestTracker?.items.isEmpty == false { places.append(.requests) }
        if isEveryday, !model.areas.isEmpty { places.append(.tools) }
        return EverydayFinder.index(offers: model.offers, areas: model.areas, places: places)
    }

    /// Opens what was tapped, the same way its button or its row on Home does.
    private func take(_ entry: EverydayFinder.Entry) {
        draft = ""
        typing = false
        switch entry.target {
        case let .ask(offer): Task { await model.open(offer) }
        case let .screen(screen): model.path.append(.screen(screen))
        case .place(.today): model.path.append(.waiting)
        case .place(.numbers): model.path.append(.dashboard)
        case let .place(place): jump = place
        }
    }

    private func sendDraft() {
        let text = draft
        draft = ""
        Task { await model.submit(text) }
    }
}

/// The heading over a group of panes.
struct SectionHeading: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.headline)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The things the person can ask, each a button that asks it, and how to ask Siri with the app closed.
private struct AskInfoSheet: View {
    let offers: [Offer]
    let ask: (Offer) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Tap one to ask it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(offers) { offer in
                        Button(offer.title) { ask(offer) }
                            .buttonStyle(.glass)
                    }
                    Text("With the app closed, say \"Hey Siri, ask K12 Stack\" and then what you need.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle("You can ask")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
