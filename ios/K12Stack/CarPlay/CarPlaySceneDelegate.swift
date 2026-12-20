import CarPlay
import K12StackCore
import UIKit

/// CarPlay for a school bus driver and a Maintenance or IT technician (Transportation 0279, 0246; Facilities 0233,
/// 0277). Thomas, 2026-12-20: "Car play should support routing and student ridership in Transportaion and anything
/// else a bus driver would need. It should also support Maintenace and IT technicians."
///
/// What each screen may show is decided in K12StackCore (CarPlay.swift), where it is tested:
/// - A driver, while the bus moves: one information screen, the next stop, its time and its rider count, and one
///   button that reads it aloud like a radio call (Texas Transportation Code 545.425(c), (e-1)). Runs, stops, rider
///   names and reports only when the bus is stopped.
/// - A technician, while the truck moves: today's work orders, where a tap opens Apple Maps and reads the job's safety
///   reminders aloud (545.4251). History and a procedure's steps only when stopped.
/// - Moving is above about 2 meters a second, or not knowing (MotionGate). It starts as moving.
/// - Apple's driving task limits: 12 items a list, 3 levels deep, data at most every 10 seconds, places at most
///   every 60 seconds, no map template, no message text.
///
/// The server decides who sees what: tr_my_bus, tr_my_run_stops and tr_run_riders for a driver, my_work_orders and
/// the district's own procedures (answer_step, facilities.procedure) for a technician. No AI is used here.
/// This scene connects only once Apple approves the app for CarPlay; until then nothing here runs.
@MainActor
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private enum Mode: Equatable {
        case loading
        case problem
        case nothing
        case driverMoving
        case technicianMoving
        case stopped(driver: Bool, technician: Bool)

        var isStopped: Bool {
            if case .stopped = self { return true }
            return false
        }
    }

    private var interface: CPInterfaceController?
    private var scene: CPTemplateApplicationScene?
    private var mode: Mode?
    private var gate = MotionGate()
    private var lastSample: MotionSample?
    private var ticker: Task<Void, Never>?
    private var loading = false
    private var loaded = false
    private var lastLoad: Date?

    // What the server sent last. Kept only while CarPlay is connected.
    private var bus: MyBus?
    private var runs: [RunStops] = []
    private var workOrders: WorkOrderList?
    private var problem: ServerError?
    private var procedures: [String: ProcedureHelp] = [:]
    private var ridersAsked: [String: Date] = [:]

    // The root templates on screen now, updated in place.
    private var movingTemplate: CPInformationTemplate?
    private var technicianMovingList: CPListTemplate?
    private var busList: CPListTemplate?
    private var workList: CPListTemplate?
    private var messageTemplate: CPInformationTemplate?

    // MARK: Connecting

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didConnect interfaceController: CPInterfaceController) {
        scene = templateApplicationScene
        interface = interfaceController
        gate = MotionGate()
        lastSample = nil
        mode = nil
        loaded = false
        let tracker = MileageTracker.shared
        tracker.onMotion = { [weak self] sample in
            self?.motionChanged(sample)
        }
        tracker.watchMotionForCarPlay(true)
        render()
        ticker?.cancel()
        ticker = Task { @MainActor [weak self] in
            await self?.load()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(CarPlayLimits.dataEvery))
                if Task.isCancelled { return }
                await self?.tick()
            }
        }
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        ticker?.cancel()
        ticker = nil
        let tracker = MileageTracker.shared
        tracker.watchMotionForCarPlay(false)
        tracker.onMotion = nil
        ReadAloud.shared.stop()
        interface = nil
        scene = nil
        mode = nil
        movingTemplate = nil
        technicianMovingList = nil
        busList = nil
        workList = nil
        messageTemplate = nil
        bus = nil
        runs = []
        workOrders = nil
        problem = nil
        procedures = [:]
        ridersAsked = [:]
        loaded = false
    }

    // MARK: Moving or stopped

    private func motionChanged(_ sample: MotionSample) {
        lastSample = sample
        let was: Bool = gate.moving
        gate.update(sample, now: Date())
        if gate.moving != was { render() }
    }

    /// Every 10 seconds: a reading that went quiet counts as moving, the moving screen follows the clock, and the
    /// server is read again once a minute (the places limit).
    private func tick() async {
        let was: Bool = gate.moving
        gate.update(lastSample, now: Date())
        if gate.moving != was {
            render()
        } else if mode == .driverMoving {
            refreshMovingScreen()
        }
        if let lastLoad, Date().timeIntervalSince(lastLoad) < CarPlayLimits.placesEvery { return }
        await load()
    }

    // MARK: Reading the server

    private func fetch(_ function: ServerCall, _ args: JSONValue) async -> Result<JSONValue, ServerError> {
        do {
            return .success(try await Backend.shared.call(function, args))
        } catch let error as ServerError {
            return .failure(error)
        } catch {
            return .failure(.transport(error.localizedDescription))
        }
    }

    private func load() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        lastLoad = Date()
        var failure: ServerError?

        var gotBus: MyBus?
        switch await fetch(.tr_my_bus, .object([:])) {
        case let .success(reply): gotBus = MyBus(json: reply)
        case let .failure(error): if !error.isMissingFunction { failure = error }
        }
        var gotRuns: [RunStops] = []
        if let gotBus, gotBus.allowed {
            for run in gotBus.runs {
                switch await fetch(.tr_my_run_stops, RunStops.args(run.id)) {
                case let .success(reply): gotRuns.append(RunStops(json: reply, run: run.id))
                case let .failure(error): if !error.isMissingFunction, failure == nil { failure = error }
                }
            }
        }
        var gotOrders: WorkOrderList?
        switch await fetch(.my_work_orders, .object([:])) {
        case let .success(reply): gotOrders = WorkOrderList(json: reply)
        case let .failure(error): if !error.isMissingFunction, failure == nil { failure = error }
        }

        if gotBus != nil || gotOrders != nil {
            if let gotBus {
                bus = gotBus
                runs = gotRuns
            }
            if let gotOrders { workOrders = gotOrders }
            problem = nil
        } else if bus == nil && workOrders == nil {
            problem = failure
        }
        loaded = true
        render()
    }

    // MARK: Choosing the screen

    private func render() {
        guard let interface else { return }
        let roles = CarPlayRoles(bus: bus, workOrders: workOrders)
        let next: Mode
        if !loaded {
            next = Mode.loading
        } else if roles.none {
            next = problem == nil ? Mode.nothing : Mode.problem
        } else if gate.moving {
            next = roles.driver ? Mode.driverMoving : Mode.technicianMoving
        } else {
            next = Mode.stopped(driver: roles.driver, technician: roles.technician)
        }
        if next == mode {
            update(next)
            return
        }
        mode = next
        // A new mode takes away whatever was showing: an alert and every screen opened from the list.
        if interface.presentedTemplate != nil { interface.dismissTemplate(animated: false, completion: nil) }
        interface.setRootTemplate(root(for: next), animated: false, completion: nil)
    }

    private func root(for mode: Mode) -> CPTemplate {
        movingTemplate = nil
        technicianMovingList = nil
        busList = nil
        workList = nil
        messageTemplate = nil
        switch mode {
        case .loading:
            return message(title: CarPlayWords.problemTitle, text: "Getting today's runs and work orders.")
        case .problem:
            return message(title: CarPlayWords.problemTitle, text: CarPlayWords.problem(problem ?? .unreadable))
        case .nothing:
            return message(title: CarPlayWords.nothingTitle, text: CarPlayWords.nothingToday)
        case .driverMoving:
            return driverMovingTemplate()
        case .technicianMoving:
            return technicianMovingTemplate()
        case let .stopped(driver, technician):
            var tabs: [CPTemplate] = []
            if driver { tabs.append(busTemplate()) }
            if technician { tabs.append(workTemplate()) }
            if tabs.count == 1, let only = tabs.first { return only }
            return CPTabBarTemplate(templates: tabs)
        }
    }

    private func update(_ mode: Mode) {
        switch mode {
        case .loading, .nothing:
            break
        case .problem:
            messageTemplate?.items = messageItems(CarPlayWords.problem(problem ?? .unreadable))
        case .driverMoving:
            refreshMovingScreen()
        case .technicianMoving:
            technicianMovingList?.updateSections(technicianMovingSections())
        case .stopped:
            busList?.updateSections(busSections())
            workList?.updateSections(workSections())
        }
    }

    // MARK: Driver, moving

    /// The words of the one screen a driver sees while the bus moves. DriverDay.moving is built from stop counts and
    /// stop names only; it has no way to reach a rider's name (Texas Transportation Code 545.425(c)).
    private func movingScreen() -> CarPlayScreen {
        let minute: Int = nowMinute()
        return DriverDay.moving(DriverDay.current(runs, at: minute), at: minute)
    }

    private func driverMovingTemplate() -> CPTemplate {
        let screen: CarPlayScreen = movingScreen()
        let hear = button("Hear it") { [weak self] in self?.speakMovingScreen() }
        let template = CPInformationTemplate(title: screen.title, layout: .leading,
                                             items: informationItems(screen.lines), actions: [hear])
        movingTemplate = template
        return template
    }

    private func refreshMovingScreen() {
        guard let movingTemplate else { return }
        movingTemplate.items = informationItems(movingScreen().lines)
    }

    private func speakMovingScreen() {
        say(movingScreen().spoken)
    }

    // MARK: Driver, stopped

    private func busTemplate() -> CPTemplate {
        let template = CPListTemplate(title: "Bus", sections: busSections())
        template.tabTitle = "Bus"
        template.tabImage = UIImage(systemName: "bus")
        template.emptyViewTitleVariants = ["No runs today"]
        busList = template
        return template
    }

    private func busSections() -> [CPListSection] {
        let items: [CPListItem] = CarPlayLimits.cap(runs.filter { $0.allowed }).map { run in
            let runID: String = run.id
            return item(DriverDay.runLine(run)) { [weak self] in self?.openRun(runID) }
        }
        return [CPListSection(items: items, header: "Today's runs", sectionIndexTitle: nil)]
    }

    private func openRun(_ runID: String) {
        guard !gate.moving, let interface, let run = runs.first(where: { $0.id == runID }) else { return }
        interface.pushTemplate(runTemplate(run), animated: true, completion: nil)
    }

    private func runTemplate(_ run: RunStops) -> CPListTemplate {
        let runID: String = run.id
        let ridersLine = CarPlayLine(title: "Riders on this run", detail: CarPlayWords.riders(run.totalRiders))
        let fixed: [CPListItem] = [
            item(CarPlayLine(title: "Hear the next stop")) { [weak self] in self?.speakNextStop(in: runID) },
            item(ridersLine) { [weak self] in self?.openRiders(runID) },
            item(CarPlayLine(title: "Report a problem")) { [weak self] in self?.present(alert: CarPlayWords.reportByRadio) },
        ]
        let minute: Int = nowMinute()
        let stops: [CPListItem] = CarPlayLimits.cap(run.ahead(at: minute, limit: CarPlayLimits.listItems), leaving: fixed.count).map { stop in
            let stopID: String = stop.id
            return item(DriverDay.stopLine(stop, in: run)) { [weak self] in self?.openStop(stopID, in: runID) }
        }
        let title: String = run.name.isEmpty ? "Today's run" : run.name
        return CPListTemplate(title: title, sections: [
            CPListSection(items: fixed, header: nil, sectionIndexTitle: nil),
            CPListSection(items: stops, header: "Stops ahead", sectionIndexTitle: nil),
        ])
    }

    private func speakNextStop(in runID: String) {
        guard let run = runs.first(where: { $0.id == runID }) else { return }
        if let stop = run.next(at: nowMinute()) {
            say(DriverDay.spoken(stop, in: run))
        } else {
            say("No more stops on this run.")
        }
    }

    private func openStop(_ stopID: String, in runID: String) {
        guard !gate.moving, let interface, let run = runs.first(where: { $0.id == runID }),
              let stop = run.stops.first(where: { $0.id == stopID }) else { return }
        let screen: CarPlayScreen = DriverDay.stopScreen(stop, in: run)
        let spoken: String = screen.spoken
        var actions: [CPTextButton] = [button("Hear it") { [weak self] in self?.say(spoken) }]
        if let url = stop.mapsURL {
            actions.append(button("Directions") { [weak self] in self?.openMaps(url) })
        }
        let template = CPInformationTemplate(title: screen.title, layout: .leading,
                                             items: informationItems(screen.lines), actions: actions)
        interface.pushTemplate(template, animated: true, completion: nil)
    }

    // MARK: Driver, riders (stopped only)

    private func openRiders(_ runID: String) {
        guard !gate.moving else { return }
        if let asked = ridersAsked[runID], Date().timeIntervalSince(asked) < CarPlayLimits.dataEvery { return }
        ridersAsked[runID] = Date()
        Task { @MainActor [weak self] in
            await self?.showRiders(runID)
        }
    }

    /// Rider names, only to a stopped bus: checked before asking and again once the answer is back.
    private func showRiders(_ runID: String) async {
        guard !gate.moving else { return }
        let reply = await fetch(.tr_run_riders, RunStops.args(runID))
        guard !gate.moving, let interface, mode?.isStopped == true else { return }
        let riders: RunRiders
        switch reply {
        case let .success(json):
            riders = RunRiders(json: json)
        case let .failure(error):
            present(alert: CarPlayWords.problem(error))
            return
        }
        guard riders.allowed else {
            present(alert: riders.reason ?? "This run's riders are not open to you.")
            return
        }
        let names: [CPListItem] = CarPlayLimits.cap(riders.riders).map { rider in
            item(CarPlayLine(title: rider.name))
        }
        let template = CPListTemplate(title: "Riders", sections: [
            CPListSection(items: names, header: riders.shownNote(), sectionIndexTitle: nil),
        ])
        template.emptyViewTitleVariants = ["No riders on this run today"]
        interface.pushTemplate(template, animated: true, completion: nil)
    }

    // MARK: Technician, moving

    private func technicianMovingTemplate() -> CPTemplate {
        let template = CPListTemplate(title: "Today's work orders", sections: technicianMovingSections())
        template.emptyViewTitleVariants = ["No open work orders"]
        technicianMovingList = template
        return template
    }

    private func technicianMovingSections() -> [CPListSection] {
        let orders: [WorkOrder] = workOrders.map { TechnicianDay.today($0) } ?? []
        var fixed: [CPListItem] = []
        if !orders.isEmpty {
            fixed.append(item(CarPlayLine(title: "Hear safety reminders for the next job")) { [weak self] in
                self?.speakNextSafety()
            })
        }
        let rows: [CPListItem] = CarPlayLimits.cap(orders, leaving: fixed.count).map { order in
            let orderID: String = order.id
            return item(TechnicianDay.movingLine(order)) { [weak self] in self?.goTo(orderID) }
        }
        return [CPListSection(items: fixed + rows, header: nil, sectionIndexTitle: nil)]
    }

    /// Directions to the campus open in Apple Maps, and the job's safety reminders are read aloud.
    private func goTo(_ orderID: String) {
        guard let order = workOrder(orderID) else { return }
        if let url = order.campus?.mapsURL { openMaps(url) }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let help: ProcedureHelp? = await self.procedure(for: order)
            self.say(TechnicianDay.spokenOnTheWay(order, help: help))
        }
    }

    private func speakNextSafety() {
        guard let order = workOrders?.next else {
            say("You have no open work orders.")
            return
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let help: ProcedureHelp? = await self.procedure(for: order)
            let safety: String = help?.spokenSafety ?? "The procedure could not be loaded just now."
            self.say("\(order.id), \(order.title). \(safety)")
        }
    }

    // MARK: Technician, stopped

    private func workTemplate() -> CPTemplate {
        let template = CPListTemplate(title: "Work orders", sections: workSections())
        template.tabTitle = "Work orders"
        template.tabImage = UIImage(systemName: "wrench.and.screwdriver")
        template.emptyViewTitleVariants = ["No work orders"]
        workList = template
        return template
    }

    private func workSections() -> [CPListSection] {
        guard let list = workOrders else { return [] }
        let finished: Int = TechnicianDay.history(list).count
        let historyDetail: String = finished == 1 ? "1 finished this week" : "\(finished) finished this week"
        let fixed: [CPListItem] = [
            item(CarPlayLine(title: "Work order history", detail: historyDetail)) { [weak self] in self?.openHistory() },
        ]
        let today: [CPListItem] = CarPlayLimits.cap(TechnicianDay.today(list), leaving: fixed.count).map { order in
            let orderID: String = order.id
            return item(TechnicianDay.stoppedLine(order)) { [weak self] in self?.openOrder(orderID) }
        }
        return [
            CPListSection(items: today, header: "Today, by due time", sectionIndexTitle: nil),
            CPListSection(items: fixed, header: nil, sectionIndexTitle: nil),
        ]
    }

    private func openHistory() {
        guard !gate.moving, let interface, let list = workOrders else { return }
        let rows: [CPListItem] = CarPlayLimits.cap(TechnicianDay.history(list)).map { order in
            item(TechnicianDay.historyLine(order))
        }
        let template = CPListTemplate(title: "Work order history", sections: [
            CPListSection(items: rows, header: nil, sectionIndexTitle: nil),
        ])
        template.emptyViewTitleVariants = ["Nothing finished this week"]
        interface.pushTemplate(template, animated: true, completion: nil)
    }

    private func openOrder(_ orderID: String) {
        guard !gate.moving, let interface, let order = workOrder(orderID) else { return }
        var rows: [CPListItem] = []
        if let campus = order.campus, let url = campus.mapsURL {
            rows.append(item(CarPlayLine(title: "Directions", detail: campus.name)) { [weak self] in self?.openMaps(url) })
        }
        rows.append(item(CarPlayLine(title: "Safety and steps")) { [weak self] in self?.openProcedure(orderID) })
        rows.append(item(CarPlayLine(title: "Hear safety and steps")) { [weak self] in self?.speakProcedure(orderID) })
        let template = CPListTemplate(title: order.id, sections: [
            CPListSection(items: rows, header: order.title, sectionIndexTitle: nil),
        ])
        interface.pushTemplate(template, animated: true, completion: nil)
    }

    /// The district's procedure on screen, only while stopped: safety reminders first, then the steps.
    private func openProcedure(_ orderID: String) {
        guard !gate.moving, let order = workOrder(orderID) else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let help: ProcedureHelp = await self.procedure(for: order) ?? self.unreachableProcedure()
            guard !self.gate.moving, let interface = self.interface, self.mode?.isStopped == true else { return }
            let spoken: String = help.spokenAll
            let hear = self.button("Hear it") { [weak self] in self?.say(spoken) }
            let template = CPInformationTemplate(title: "Safety and steps", layout: .leading,
                                                 items: self.informationItems(help.lines), actions: [hear])
            interface.pushTemplate(template, animated: true, completion: nil)
        }
    }

    private func speakProcedure(_ orderID: String) {
        guard let order = workOrder(orderID) else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let help: ProcedureHelp = await self.procedure(for: order) ?? self.unreachableProcedure()
            self.say(help.spokenAll)
        }
    }

    /// The district's own procedure for the job (facilities.procedure, 0277), read once while CarPlay is connected.
    private func procedure(for order: WorkOrder) async -> ProcedureHelp? {
        if let known = procedures[order.id] { return known }
        switch await fetch(.answer_step, ProcedureHelp.args(for: order)) {
        case let .success(reply):
            let help = ProcedureHelp(reply: reply)
            procedures[order.id] = help
            return help
        case .failure:
            return nil
        }
    }

    private func unreachableProcedure() -> ProcedureHelp {
        ProcedureHelp(reply: .object(["reason": .string("K12 Stack could not load the procedure just now.")]))
    }

    private func workOrder(_ orderID: String) -> WorkOrder? {
        workOrders?.mine.first { $0.id == orderID }
    }

    // MARK: Shared pieces

    private func nowMinute() -> Int {
        CarPlayClock.minutes(of: Date())
    }

    private func say(_ text: String) {
        ReadAloud.shared.say(text, in: .english)
    }

    private func openMaps(_ url: URL) {
        scene?.open(url, options: nil, completionHandler: nil)
    }

    private func message(title: String, text: String) -> CPTemplate {
        let template = CPInformationTemplate(title: title, layout: .leading, items: messageItems(text), actions: [])
        messageTemplate = template
        return template
    }

    private func messageItems(_ text: String) -> [CPInformationItem] {
        [CPInformationItem(title: nil, detail: text)]
    }

    private func informationItems(_ lines: [CarPlayLine]) -> [CPInformationItem] {
        CarPlayLimits.cap(lines, limit: CarPlayLimits.informationItems).map { line in
            CPInformationItem(title: line.title, detail: line.detail)
        }
    }

    private func item(_ line: CarPlayLine, action: (@MainActor @Sendable () -> Void)? = nil) -> CPListItem {
        let detail: String? = line.detail.isEmpty ? nil : line.detail
        let made = CPListItem(text: line.title, detailText: detail)
        if let action {
            made.handler = { (_: any CPSelectableListItem, completion: @escaping () -> Void) in
                MainActor.assumeIsolated { action() }
                completion()
            }
        }
        return made
    }

    private func button(_ title: String, _ action: @escaping @MainActor @Sendable () -> Void) -> CPTextButton {
        CPTextButton(title: title, textStyle: .normal) { _ in
            MainActor.assumeIsolated { action() }
        }
    }

    private func present(alert text: String) {
        guard let interface else { return }
        let done = CPAlertAction(title: "OK", style: .cancel) { [weak self] _ in
            MainActor.assumeIsolated { self?.interface?.dismissTemplate(animated: true, completion: nil) }
        }
        let alert = CPAlertTemplate(titleVariants: [text], actions: [done])
        if interface.presentedTemplate != nil { interface.dismissTemplate(animated: false, completion: nil) }
        interface.presentTemplate(alert, animated: true, completion: nil)
    }
}
