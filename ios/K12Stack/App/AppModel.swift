import Foundation
import K12StackCore
import Observation
import UIKit

/// Who the server says is holding the phone. Read from whoami every time. Never decided here.
struct Me: Equatable, Sendable {
    var name: String
    var roleLabel: String
    var district: String
    var signedIn: Bool
    var email: String?
    /// The person's id from whoami, so what the phone keeps for one person is never shown for another.
    var person: String? = nil
    /// The demo login in use, by its key. Nil for a staff account.
    var persona: String? = nil
    /// The demo district here is the visitor's own private copy, so they may throw it away.
    var privateCopy = false
}

/// One line of the conversation on the home screen.
struct Entry: Identifiable, Equatable {
    enum Body: Equatable {
        case said(String)
        case text(String)
        case problem(String)
        case answer(AnswerReply, title: String)
        case measures([Measure])
        case sent(SentResult)
    }

    let id = UUID()
    let body: Body

    static func == (a: Entry, b: Entry) -> Bool { a.id == b.id }
}

/// The screens the home screen can open. Each one asks the server again when it opens.
enum Route: Hashable {
    case workOrders
    case workOrder(String)
    case waiting
    /// Something waiting on the person, by its WorkItem id.
    case toDo(String)
    /// The person's tracked mileage and this month's report.
    case mileage
    /// One day's mileage, on the decision card (2026-12-15).
    case mileageDay(String)
    /// The scanner: equipment tags and plates, and printed invoices.
    case scan
    /// The district's campuses, with one campus first (from Spotlight).
    case campuses(String?)
    /// A supervisor's map of their own staff who chose to share their location (2026-12-16).
    case staffMap
    /// A step of a guided answer that is the person's own, on the decision card (Capital 0249). The item comes with
    /// the answer, so the card opens even before the list has loaded it.
    case decide(WorkItem)
    /// Send a pay application, an invoice or a quote from the phone (Capital 0250).
    case upload
    case payApp(String)
    case invoiceUpload
    case quoteUpload
    /// A contract in review, to read, and a corrected copy of one that was sent back (Procurement 0311).
    case contractReview(String)
    case contractFix(String)
    /// Release a payment run with Face ID (Finance 0251).
    case release(String)
    /// A driver's pre-trip or post-trip inspection (Transportation 0244). Nil: today's bus and whichever is next.
    case inspection(String?, Inspection.Kind?)
    /// IT tickets (Technology 0253): my list, and one ticket worked from start to resolved.
    case tickets
    case ticket(String)
    /// Business and Finance (0254): coding a requisition, and resolving an invoice exception.
    case coding(String)
    case invoiceException(String)
    /// Planning and federal programs (0255): an objective's review, and filing federal documentation.
    case planningReview(String, String)
    case federalEvidence(String)
    /// Transportation (0245, 0246): seating a trip, and a bus incident to file or close.
    case tripSchedule(String)
    case busIncident(String)
    /// Elevate (0191): the employee's own appraisal, an appraisal the person appraises, a visit's feedback, and a
    /// scheduled conference (opened from its to-do, which says who and when).
    case myAppraisal(String?)
    case appraisal(String)
    case visitFeedback(String)
    case elevateConference(WorkItem)
    /// One of the website's screens the phone has natively, from the person's Stacks list (0272).
    case screen(AppArea.Screen)
    /// Payroll (0272): one pay run, and one person's part of Payroll. To read: Payroll's steps are on the website.
    case payRun(String)
    case payrollPerson(String)
    /// Cleanliness (0270): one campus's walks, and a new inspection (of a campus, or nil to choose one).
    case cleanlinessCampus(String)
    case cleanlinessInspect(String?)
    /// Safety and Security (0275): the door walk (at a campus, or nil to choose one) and the door and lock reports
    /// (a campus's, or one report).
    case safetyDoors(String?)
    case safetyReports(String?)
    case safetyReport(String)
    /// A document waiting on the person's signature, from their work list: read it, agree, sign with Face ID (0299).
    case signing(WorkItem)

    /// Where an Ask or Siri answer opens on the phone.
    static func answer(_ place: AnswerPlace) -> Route {
        switch place {
        case .tickets: return .tickets
        case .workOrders: return .workOrders
        case .waiting: return .waiting
        case let .workOrder(id): return .workOrder(id)
        case let .ticket(id): return .ticket(id)
        }
    }

    static func elevate(_ step: ElevateStep, item: WorkItem) -> Route {
        switch step {
        case let .mine(id): return .myAppraisal(id)
        case let .appraisal(id): return .appraisal(id)
        case let .visit(id): return .visitFeedback(id)
        case .conference: return .elevateConference(item)
        }
    }
}

/// Where the Face ID release screen stands (Finance 0251).
enum ReleaseState: Equatable {
    /// Releasing payment runs is not the person's.
    case notAllowed(String)
    /// This phone has no release key yet; a new one waits this many hours.
    case setUp(waitHours: Int)
    /// This phone's key is new and can release from then.
    case waiting(until: Date?)
    /// The district checked the run and gave a challenge to sign.
    case ready(ReleaseChallenge)
    /// The district said no, and why; with the run's facts when it has them.
    case stopped(String, ReleaseFacts?)
}

/// The app's state. It holds no rule about who may see or send what: every list, answer and request comes
/// from the server, as the signed-in person, and is asked for again each time.
/// What stopped an upload, in words for the person.
enum UploadProblem: Error {
    case said(String)
}

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        /// secondStep: signed in, but the server still wants the code from an authenticator app, or one set up
        /// (Core 0288). Not signed out: the screen asks for it.
        case loading, setup, signIn, secondStep, ready
    }

    private(set) var phase: Phase = .loading
    private(set) var me: Me?
    /// Why the sign-in screen is showing, when there is something to say.
    private(set) var note: String?
    private(set) var providers: Set<String> = []
    /// The server did not answer when the sign-in screen asked which sign-ins are on.
    private(set) var serverUnreachable = false
    private(set) var demoPeople: [DemoPerson] = []
    private(set) var entries: [Entry] = []
    private(set) var work: [WorkItem] = []
    /// A widget or Lock Screen link that came before the person was signed in.
    private var waitingLink: AppLink?
    /// A to-do opened from a notification's Review before the person was signed in.
    private var waitingToDo: String?
    private(set) var offers: [Offer] = []
    /// The request or question that is open, with what the server needs next.
    private(set) var pending: Pending?
    private(set) var question: Question?
    private(set) var card: CheckCard?
    private(set) var cardLead: String = ""
    private(set) var busy = false
    /// A server address from a setup link, waiting for the person to accept it.
    private(set) var offered: ServerAddress?
    /// The campuses the facilities stack offers, for the My room setting.
    private(set) var campuses: [Choice] = []
    /// The person's work orders, when the Work Orders stack is on for them.
    private(set) var workOrders: WorkOrderList?
    /// The person's IT tickets (Technology 0253), when the Technology department is theirs.
    private(set) var itTickets: ITTicketList?
    /// Set while the phone has no signal and the app shows what the server sent last (Offline.swift).
    private(set) var offlineWords: String?
    /// Work order changes made offline, waiting for a signal.
    private(set) var waitingChanges = 0
    /// What the server said about a change that waited, when it refused it.
    var offlineProblem: String?
    /// True when the last act was kept on the phone to send later, so the screen says so instead of done.
    private(set) var lastActWaited = false
    /// Campuses go into Spotlight once each time the app opens.
    private var campusesIndexed = false
    /// Work order photos already read this launch, kept in memory only.
    private var photoCache: [String: Data] = [:]
    /// Where the person is in the app. A sentence can move it, as a tap can.
    var path: [Route] = []
    var settingsOpen = false
    /// "Your technician is on site" is on for this person (the server's switch; nil until read).
    private(set) var arrivalNoticesOn = false
    private var arrivalRead = false
    /// Which sign-in the lists on screen belong to. It moves on whenever the person signs out, a demo login is
    /// picked or the person changes, so a reply that comes back for an earlier sign-in is dropped instead of being
    /// shown, kept or announced under the next one.
    private var signInGeneration = 0
    /// True while the lists still belong to the sign-in that asked for them.
    private func stillSignedIn(_ generation: Int) -> Bool { generation == signInGeneration && phase == .ready }

    /// Reads the technician's own switch, and starts or stops watching to match it.
    func loadArrivalNotices() async {
        let generation = signInGeneration
        guard let reply = try? await backend.call(.arrival_notices, .object([:])), reply["allowed"]?.bool == true,
              stillSignedIn(generation) else { return }
        arrivalNoticesOn = reply["on"]?.bool ?? false
        if !arrivalNoticesOn { await ArrivalWatcher.shared.stop() }
    }

    /// Turns arrival notices on or off. Returns what stopped it, or nil when it was done.
    func setArrivalNotices(_ on: Bool) async -> String? {
        do {
            let reply = try await backend.call(.set_arrival_notices, ArrivalPlan.switchArgs(on))
            if reply["allowed"]?.bool == false { return reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.") }
            arrivalNoticesOn = on
            if on {
                await loadWorkOrders()
            } else {
                await ArrivalWatcher.shared.stop()
            }
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// A new work order started from a photo shared to K12 Stack (the Share sheet), waiting to be described.
    var sharedPhotoDraft: NewWorkOrderDraft?
    /// The language the app speaks, chosen in Settings. Work order notes are always kept in English as well.
    private(set) var language: AppLanguage = LocalSettings.language
    /// Help on a work order answers first with Apple Intelligence on this phone, and asks ChatGPT or Claude only
    /// when the person taps for them, sends a photo, or the phone can't answer. On unless the person turns it off.
    private(set) var helpOnPhoneFirst: Bool = LocalSettings.helpOnPhoneFirst

    private let backend = Backend.shared
    /// Mileage the phone tracks, when the person has turned it on. Kept on the phone; see MileageTracker.
    let mileage = MileageTracker.shared
    /// Days whose card has already opened by itself this time the app was open.
    private var mileageShown: Set<String> = []
    /// What the server says about the person sharing their location with their supervisors (Core 0232).
    private(set) var sharing: LocationSharing?
    /// The website's screens the phone has natively and this person may open, by stack (0272).
    private(set) var areas: [AppArea] = []
    /// The last position sent or taken back, and when the server said it was outside work hours. Only while the app runs.
    private var lastShared: LocationSharePolicy.Last?
    private var quietUntil: Date?
    private var sendingShare = false

    init() {
        // The tracker hands over readings only while the person shares. Whether one is sent is decided here, by
        // LocationSharePolicy, and the server checks the person's choice and the work hours again.
        mileage.onReading = { [weak self] point in
            guard let self else { return }
            Task { await self.shareReading(point) }
        }
    }

    var serverAddress: ServerAddress? { LocalSettings.serverAddress }
    var addressIsManaged: Bool { LocalSettings.managedAddress != nil }
    /// The places this build can sign in to with one tap.
    var choices: [ServerChoice] { LocalSettings.choices }
    /// What to call the place the app is using: the choice's name, or the server's host for one typed in.
    var placeName: String {
        guard let address = serverAddress else { return "" }
        return choices.first(where: { $0.address == address })?.name ?? address.url.host() ?? address.url.absoluteString
    }

    private var assistant: Assistant {
        Assistant(server: backend, myRoom: myRoom)
    }

    // MARK: Start

    func boot() async {
        // A copy kept by a build before this one has no person on it, so the phone can't tell whose it is: it goes.
        // Changes waiting to be sent are kept; the server checks each one as the person signed in when it is sent.
        if let copy = OfflineStore.copy, copy.person == nil { OfflineStore.copy = nil }
        guard LocalSettings.serverAddress != nil else {
            phase = .setup
            return
        }
        await refresh()
    }

    /// Asks the server who this is, the way the web App does when it opens.
    func refresh() async {
        if await backend.session() == nil {
            // A visitor session lets the demo district list its people. A district's own server may refuse it.
            try? await backend.signInAsVisitor()
        }
        guard await backend.session() != nil else {
            await showSignIn(nil)
            return
        }
        do {
            var who = try await backend.call(.whoami, .object([:]))
            let signedIn = who["signed_in"]?.bool == true
            secondStep = nil
            if signedIn {
                // The district's own sign-in rules (allowed domains, a closed account) are checked by the server, and
                // so is the second sign-in step (0288): a session that still owes it is nobody on the server.
                if let reply = try? await backend.call(.check_sign_in, .object([:])) {
                    let check = SignInCheck(json: reply)
                    switch check {
                    case let .refused(why):
                        await backend.signOut()
                        await showSignIn(why)
                        return
                    case .verify, .enroll:
                        secondStep = check
                        note = nil
                        phase = .secondStep
                        return
                    case let .soon(enrollBy, why):
                        // The person may wait, so this is a notice they can put away, with Set up now.
                        if soonNotice == nil, !soonDismissed { soonNotice = why }
                        setUpBy = enrollBy
                    case .allowed:
                        soonNotice = nil
                        setUpBy = nil
                    }
                }
            }
            let isDistrict = signedIn && who["org"]?["kind"]?.string == "district"
            if isDistrict, !Self.hasPerson(who),
               let hat = (who["hats"]?.array ?? []).first(where: { ($0["level"]?.number ?? 0) < 6 }),
               let person = hat["person"], !person.isNull {
                _ = try await backend.call(.switch_hat, .object(["p_person": person]))
                who = try await backend.call(.whoami, .object([:]))
            }
            guard Self.hasPerson(who) else {
                await showSignIn(signedIn
                    ? "You are signed in, but no staff record is linked to this account yet. Ask your district's System Architect, or try the demo below."
                    : nil)
                return
            }
            let session = await backend.session()
            let found = Me(
                name: who["person"]?["name"]?.string ?? "",
                roleLabel: who["role_label"]?.string ?? who["person"]?["title"]?.string ?? "",
                district: who["org"]?["name"]?.string ?? who["district"]?.string ?? "",
                signedIn: signedIn,
                email: who["email"]?.string ?? session?.email,
                person: who["person"]?["id"]?.string,
                persona: signedIn ? nil : who["persona"]?.string,
                privateCopy: !signedIn && who["org"]?["kind"]?.string == "sandbox"
            )
            // Someone else on this phone (another demo login, a switched hat): nothing of the last person's stays.
            if me?.person != found.person || me == nil {
                forgetPersonOnScreen()
            }
            me = found
            note = nil
            phase = .ready
            await reload()
            if let link = waitingLink {
                waitingLink = nil
                follow(link)
            }
            if let item = waitingToDo {
                waitingToDo = nil
                path = [.waiting, .toDo(item)]
            }
        } catch {
            if Outbox.isOffline(error), await showOffline() { return }
            await showSignIn(Assistant.message(error), keepOffline: Outbox.isOffline(error))
        }
    }

    /// Opens the app from the copy kept on the phone when there is no signal. False when there is no copy to show.
    private func showOffline() async -> Bool {
        guard await backend.session() != nil, let copy = OfflineStore.copy, copy.isUsable(), copy.person != nil,
              me == nil || me?.person == copy.person else { return false }
        if me == nil {
            me = Me(name: copy.name, roleLabel: copy.roleLabel, district: copy.district, signedIn: true, email: copy.email,
                    person: copy.person)
        }
        useCopy(copy)
        phase = .ready
        return true
    }

    private func useCopy(_ copy: OfflineCopy) {
        let pending = OfflineStore.pending
        if let saved = copy.work { work = WorkItem.list(from: saved) }
        if let saved = copy.areas { areas = AppArea.list(saved) }
        workOrders = copy.workOrderList(pending: pending)
        offlineWords = copy.offlineWords()
        waitingChanges = pending.count
    }

    /// Keeps what the server just sent, so the app still opens without a signal.
    private func keepCopy(_ change: (inout OfflineCopy) -> Void) {
        guard let me, let person = me.person, phase == .ready else { return }
        // A copy kept for someone else is started over, never added to.
        var copy = OfflineStore.copy.flatMap { $0.belongs(to: person) ? $0 : nil }
            ?? OfflineCopy(name: me.name, roleLabel: me.roleLabel, district: me.district, email: me.email, person: person)
        copy.name = me.name
        copy.roleLabel = me.roleLabel
        copy.district = me.district
        copy.email = me.email
        copy.savedAt = Date()
        change(&copy)
        OfflineStore.copy = copy
    }

    /// Sends the work order changes made offline, in the order they were made. Stops at the first that still
    /// cannot reach the server, so none jumps ahead of an earlier one.
    func sendWaiting() async {
        var waiting = OfflineStore.pending
        guard !waiting.isEmpty else {
            waitingChanges = 0
            return
        }
        var refused: [String] = []
        while let change = waiting.first, let call = change.serverCall {
            do {
                let reply = try await backend.call(call, change.args)
                if case let .refused(why) = Outbox.sent(change, reply: reply) { refused.append(why) }
                waiting.removeFirst()
                OfflineStore.pending = waiting
            } catch where Outbox.isOffline(error) {
                break
            } catch {
                refused.append("A change made offline was not saved: " + Assistant.message(error))
                waiting.removeFirst()
                OfflineStore.pending = waiting
            }
        }
        waitingChanges = waiting.count
        if !refused.isEmpty { offlineProblem = refused.joined(separator: "\n") }
    }

    private static func hasPerson(_ who: JSONValue) -> Bool {
        guard let person = who["person"], !person.isNull else { return false }
        return (person["level"]?.number ?? 0) < 6
    }

    /// Everything on screen that belongs to one person, cleared at once, and every reply still on its way for them
    /// dropped when it comes. Used whenever the person signs out or someone else signs in.
    private func forgetPersonOnScreen() {
        signInGeneration += 1
        work = []
        offers = []
        entries = []
        workOrders = nil
        itTickets = nil
        areas = []
        sharing = nil
        path = []
        card = nil
        cardLead = ""
        offlineWords = nil
        waitingChanges = 0
        lastActWaited = false
        offlineProblem = nil
        campusesIndexed = false
        arrivalRead = false
        arrivalNoticesOn = false
        mileageShown = []
        lastShared = nil
        quietUntil = nil
        photoCache.removeAll()
        clearPending()
    }

    private func showSignIn(_ why: String?, keepOffline: Bool = false) async {
        forgetPersonOnScreen()
        me = nil
        secondStep = nil
        soonNotice = nil
        soonDismissed = false
        setUpBy = nil
        await Glances.clear()
        await SpotlightIndex.clear()
        ApprovalNotifier.forgetAll()
        // Without a signal the person may still be the one signed in, with changes waiting to send.
        if !keepOffline { OfflineStore.forgetAll() }
        note = why
        let found = await backend.providers()
        serverUnreachable = found == nil
        providers = found ?? []
        demoPeople = await backend.demoPeople()
        phase = .signIn
    }

    /// What is waiting on the person and what they can ask, fresh from the server.
    func reload() async {
        let generation = signInGeneration
        do {
            let reply = try await backend.call(.my_work, .object([:]))
            // Signed out, or someone else signed in, while this was on its way: it isn't theirs to see.
            guard stillSignedIn(generation) else { return }
            work = WorkItem.list(from: reply)
            keepCopy { $0.work = reply }
            // The person sees the list now, so nothing on it needs a notification later.
            await ApprovalNotifier.noticed(work, inBackground: false)
        } catch where Outbox.isOffline(error) {
            guard stillSignedIn(generation) else { return }
            if let copy = OfflineStore.copy, copy.isUsable(), copy.belongs(to: me?.person) {
                useCopy(copy)
            } else {
                offlineWords = "You're offline."
            }
            return
        } catch {}
        guard stillSignedIn(generation) else { return }
        offlineWords = nil
        // The Stacks list doesn't wait on the rest: it is asked for now, beside the other lists, not after them.
        let areasLoaded = Task { await loadAreas() }
        await sendWaiting()
        if let found = try? await assistant.offers(), stillSignedIn(generation) {
            offers = found
        }
        guard stillSignedIn(generation) else { return }
        if !arrivalRead {
            arrivalRead = true
            await loadArrivalNotices()
        }
        let workOrdersLoaded = Task { await loadWorkOrders() }
        let ticketsLoaded = Task { await loadITTickets() }
        await loadSharing()
        await workOrdersLoaded.value
        await ticketsLoaded.value
        await areasLoaded.value
        guard stillSignedIn(generation) else { return }
        showDueMileage()
    }

    /// The person's Stacks list. A district whose database is older than the app has none yet. The list kept from the
    /// last time shows at once, for the same person only, and the fresh one replaces it when it comes.
    func loadAreas() async {
        let generation = signInGeneration
        if areas.isEmpty, let me, let copy = OfflineStore.copy, copy.belongs(to: me.person),
           let saved = copy.areas {
            areas = AppArea.list(saved)
        }
        guard let reply = try? await backend.call(.my_app_areas, .object([:])), stillSignedIn(generation) else { return }
        areas = AppArea.list(reply)
        keepCopy { $0.areas = reply }
    }

    // MARK: Sharing location with supervisors

    /// Asks the server about the person's sharing. If the server says it is off (turned off on another phone, by the
    /// district, or never on), this phone stops too. It is never turned on here without the person's tap.
    func loadSharing() async {
        let generation = signInGeneration
        guard let reply = try? await backend.call(.my_location_sharing, .object([:])), stillSignedIn(generation) else { return }
        let found = LocationSharing(json: reply)
        sharing = found
        if mileage.sharing, !(found.allowed && found.on) {
            mileage.setSharing(false)
            lastShared = nil
        }
    }

    /// The person's own choice, from the switch in Settings. Returns what stopped it, or nil when it was done.
    func setSharing(_ on: Bool) async -> String? {
        do {
            let reply = try await backend.call(.share_location_with_supervisors, .object(["p_on": .bool(on)]))
            if reply["allowed"]?.bool == false {
                return reply["reason"]?.string ?? "K12 Stack did not allow that."
            }
            sharing = LocationSharing(json: reply)
            lastShared = nil
            quietUntil = nil
            mileage.setSharing(on)
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// A reading from the tracker. Sent only while the person shares, never from home, and not too often.
    private func shareReading(_ point: GeoPoint) async {
        // Also when the phone woke the app in the background for a large move: the saved sign-in is used, and the
        // server checks the person's choice and the hours again.
        guard mileage.sharing, !sendingShare else { return }
        let step = LocationSharePolicy.step(for: point, home: mileage.home, last: lastShared, quietUntil: quietUntil)
        sendingShare = true
        defer { sendingShare = false }
        switch step {
        case .skip:
            return
        case .clear:
            if (try? await backend.call(.clear_my_location, .object([:]))) != nil {
                lastShared = LocationSharePolicy.Last(at: point.at, cleared: true)
            }
        case let .send(lat, lon, _):
            guard let args = LocationSharePolicy.args(step),
                  let reply = try? await backend.call(.share_my_location, args) else { return }
            if reply["allowed"]?.bool == true {
                lastShared = LocationSharePolicy.Last(lat: lat, lon: lon, at: point.at)
                quietUntil = nil
            } else if reply["outside_hours"]?.bool == true {
                quietUntil = point.at.addingTimeInterval(LocationSharePolicy.quiet)
                lastShared = nil
            } else if reply["sharing_off"]?.bool == true {
                mileage.setSharing(false)
                lastShared = nil
            }
        }
    }

    /// Before the phone is handed to someone else or pointed at another district: the person stops sharing, and
    /// their last position is taken back on the server.
    private func stopSharingBeforeLeaving() async {
        guard mileage.sharing else { return }
        _ = try? await backend.call(.share_location_with_supervisors, .object(["p_on": .bool(false)]))
        lastShared = nil
        sharing = nil
    }

    /// The supervisor's map of their own staff who chose to share.
    func staffMap() async -> StaffMap {
        do {
            return StaffMap(json: try await backend.call(.staff_map, .object([:])))
        } catch {
            return StaffMap(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    // MARK: Mileage

    /// The day's mileage card opens by itself once the day's reminder time has passed, or when the person tapped
    /// the reminder. Only from the home screen, and once each time the app is open.
    func showDueMileage() {
        guard phase == .ready, pending == nil else { return }
        if let day = mileage.openedDay {
            mileage.openedDay = nil
            if mileage.day(day) != nil {
                mileageShown.insert(day)
                path = [.mileage, .mileageDay(day)]
                return
            }
        }
        guard path.isEmpty, let next = mileage.due().first(where: { !mileageShown.contains($0.day) }) else { return }
        mileageShown.insert(next.day)
        path = [.mileage, .mileageDay(next.day)]
    }

    /// What the district says about mileage, for this person.
    func mileageDistrict() async -> MileageDistrict {
        do {
            return MileageDistrict(json: try await backend.call(.my_mileage, .object([:])))
        } catch let error as ServerError where error.isMissingFunction {
            return .unknown("Your district's K12 Stack does not take tracked mileage yet. It needs the update that adds it.")
        } catch {
            return .unknown(Assistant.message(error))
        }
    }

    /// Sends one approved day: its date, its miles and a short description. Never where the driving was.
    /// Returns what stopped it, in the server's words, or nil when the miles are on the person's report.
    func approveMileage(_ day: MileageDay, district: MileageDistrict) async -> String? {
        let args = MileageReview.args(for: day, district: district)
        do {
            let reply = try await backend.call(.log_tracked_mileage, args)
            guard reply["allowed"]?.bool == true else {
                return reply["reason"]?.string ?? "K12 Stack did not take the miles."
            }
            mileage.approved(day.day, miles: reply["miles"]?.number ?? day.claimedMiles(countsCommute: district.countsCommute),
                             report: reply["report"]?.string)
            await reload()
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// Sends the month's mileage report to the person's supervisor, as the web App's Send for approval does.
    func sendMileageReport(_ id: String) async -> String? {
        await act(.submit_expense_report, .object(["p_report": .string(id)]))
    }

    // MARK: Work orders

    /// The person's work orders. Nil when the stack is off for them or they have no part in it.
    func loadWorkOrders() async {
        let generation = signInGeneration
        let reply: JSONValue
        do {
            reply = try await backend.call(.my_work_orders, .object([:]))
        } catch {
            if Outbox.isOffline(error), stillSignedIn(generation), let copy = OfflineStore.copy, copy.isUsable(),
               copy.belongs(to: me?.person) {
                workOrders = copy.workOrderList(pending: OfflineStore.pending)
            }
            return
        }
        guard stillSignedIn(generation) else { return }
        keepCopy { $0.workOrders = reply }
        let list = WorkOrderList(json: reply)
        workOrders = list.allowed ? list : nil
        // The Home Screen counts, the Lock Screen job and Spotlight follow what was just read.
        await Glances.update(work: work, orders: workOrders)
        await SpotlightIndex.update(orders: workOrders)
        guard stillSignedIn(generation) else {
            // The person changed while the widgets were being written: take what was written back down.
            await Glances.clear()
            await SpotlightIndex.clear()
            return
        }
        // Arrival notices on: watch the campuses of this technician's open work orders, and only those.
        if arrivalNoticesOn, let list = workOrders {
            await ArrivalWatcher.shared.watch(ArrivalPlan.campuses(from: list))
        }
        if !campusesIndexed {
            campusesIndexed = true
            await SpotlightIndex.update(campuses: await campuses())
        }
    }

    // MARK: IT tickets (Technology 0253)

    func loadITTickets() async {
        let generation = signInGeneration
        do {
            let list = ITTicketList(json: try await backend.call(.my_it_tickets, .object([:])))
            guard stillSignedIn(generation) else { return }
            itTickets = list.allowed ? list : nil
            await SpotlightIndex.update(tickets: list)
        } catch {
            // Offline or not set up: keep what was shown.
        }
    }

    func itTicketCard(_ id: String) async -> ITTicketCard {
        do {
            return ITTicketCard(json: try await backend.call(.it_ticket_card, ITTicketArgs.card(id)))
        } catch {
            return ITTicketCard(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    func workOrderCard(_ id: String) async -> WorkOrderCard {
        do {
            let generation = signInGeneration
            let reply = try await backend.call(.work_order_card, WorkOrderArgs.card(id))
            if stillSignedIn(generation) { keepCopy { $0.keep(card: reply, for: id) } }
            return WorkOrderCard(json: reply)
        } catch {
            if Outbox.isOffline(error), let copy = OfflineStore.copy,
               let kept = copy.card(for: id, pending: OfflineStore.pending) {
                return kept
            }
            return WorkOrderCard(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    func setLanguage(_ new: AppLanguage) {
        LocalSettings.language = new
        language = new
    }

    /// Asks the work order's help chat, through the district's wo-help service.
    func askForHelp(workOrder: String, turns: [HelpTurn], photoJPEG: Data?) async -> HelpReply {
        do {
            let body = try HelpChat.body(workOrder: workOrder, turns: turns, photoJPEG: photoJPEG, language: language)
            return HelpChat.reply(try await backend.call(.woHelp, body))
        } catch let problem as HelpChat.Problem {
            return .refused(problem.message)
        } catch {
            return .refused(Assistant.message(error))
        }
    }

    /// The district's campuses with their street addresses, and whether I may change each one.
    func campuses() async -> CampusList {
        do {
            return CampusList(json: try await backend.call(.my_campuses, .object([:])))
        } catch {
            return CampusList(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    // MARK: Scanning

    /// The equipment a scanned tag or plate serial names, or what stopped the lookup. Nil and nil: not found.
    func asset(code: String) async -> (asset: ScannedAsset?, problem: String?) {
        do {
            let reply = try await backend.call(.asset_by_code, .object(["p_code": .string(code)]))
            if let refusal = ScannedAsset.refusal(reply) { return (nil, refusal) }
            return (ScannedAsset(json: reply), nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }

    /// Opens a work order as the signed-in person. Returns its number, or what stopped it.
    func createWorkOrder(title: String, detail: String?, campusKey: String?, assetKey: String?, clientRef: String) async -> (id: String?, problem: String?) {
        let args = NewWorkOrder.args(title: title, detail: detail, campusKey: campusKey, assetKey: assetKey, clientRef: clientRef)
        do {
            let reply = try await backend.call(.create_work_order, args)
            if reply["allowed"]?.bool == false { return (nil, reply["reason"]?.string ?? "K12 Stack did not allow that.") }
            await loadWorkOrders()
            return (reply["id"]?.text, nil)
        } catch where Outbox.isOffline(error) {
            if let stopped = wait(.create_work_order, args) { return (nil, stopped) }
            return (nil, nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }

    /// A photo shared to K12 Stack while the app was closed opens a new work order, once the person is signed in.
    func pickUpSharedPhoto() {
        guard phase == .ready, sharedPhotoDraft == nil, let jpeg = SharedPhoto.take() else { return }
        sharedPhotoDraft = NewWorkOrderDraft(title: "", detail: "", campusKey: nil, asset: nil, photoJPEG: jpeg)
    }

    /// The photos kept on a work order, and whether this person may add one.
    func workOrderPhotos(_ id: String) async -> WorkOrderPhotos {
        do {
            return WorkOrderPhotos(json: try await backend.call(.work_order_photos, WorkOrderPhotos.listArgs(id)))
        } catch {
            return WorkOrderPhotos(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// One stored photo, read as the signed-in person. Kept in memory for this launch only.
    func photo(_ path: String) async -> Data? {
        if let kept = photoCache[path] { return kept }
        guard let data = try? await backend.downloadPhoto(path: path) else { return nil }
        if photoCache.count > 40 { photoCache.removeAll() }
        photoCache[path] = data
        return data
    }

    /// Keeps a photo (already made ready by PhotoPrep) on a work order: asks where it goes, stores it there as the
    /// person, then records it. Returns what stopped it, or nil when it was kept. Photos need a signal: they do not
    /// wait on the phone.
    func addPhoto(_ jpeg: Data, to id: String) async -> String? {
        guard jpeg.count <= WorkOrderPhotos.mostBytes else { return String(localized: "That photo is too large to keep.") }
        let sha = PhotoPrep.sha256(jpeg)
        do {
            let place = try await backend.call(.work_order_photo_path, WorkOrderPhotos.pathArgs(id, sha256: sha))
            guard place["allowed"]?.bool == true, let path = place["path"]?.string else {
                return place["reason"]?.string ?? String(localized: "K12 Stack did not allow that.")
            }
            try await backend.uploadPhoto(jpeg, path: path)
            let kept = try await backend.call(.add_work_order_photo,
                                              WorkOrderPhotos.addArgs(id, path: path, sha256: sha, bytes: jpeg.count))
            if kept["allowed"]?.bool == false { return kept["reason"]?.string ?? String(localized: "K12 Stack did not allow that.") }
            photoCache[path] = jpeg
            return nil
        } catch where Outbox.isOffline(error) {
            return String(localized: "Photos need a signal. Add it again when you're back online.")
        } catch {
            return Assistant.message(error)
        }
    }

    // MARK: Uploads

    /// Stores a picked document in the district's private document bucket, as the person, and says which file it
    /// is (its SHA-256 and kind). Documents need a signal: they do not wait on the phone.
    func storeDocument(_ document: PickedDocument) async throws -> UploadedDocument {
        guard !document.isTooLarge else { throw UploadProblem.said(String(localized: "That file is too large to send. Send a smaller copy.")) }
        guard let uploaded = document.uploaded else { throw UploadProblem.said(String(localized: "That kind of file can't be sent.")) }
        let reply = try await backend.call(.document_upload_path, uploaded.pathArgs)
        guard let path = reply.string, ServerRequests.isDocumentPath(path) else {
            throw UploadProblem.said(String(localized: "K12 Stack did not give a place for the file. You may not be able to send documents."))
        }
        try await backend.uploadDocument(document.data, path: path)
        return uploaded
    }

    /// Runs one upload step: store the file first, when there is one, then the stack's own function with it.
    private func upload(_ document: PickedDocument?, _ call: ServerCall, _ args: (UploadedDocument?) -> JSONValue) async -> UploadResult {
        do {
            var stored: UploadedDocument?
            if let document { stored = try await storeDocument(document) }
            let result = UploadResult(json: try await backend.call(call, args(stored)))
            if result.allowed { await reload() }
            return result
        } catch UploadProblem.said(let words) {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(words)]))
        } catch where Outbox.isOffline(error) {
            return UploadResult(json: .object(["allowed": .bool(false),
                                               "reason": .string(String(localized: "Sending a document needs a signal. Try again when you're back online."))]))
        } catch {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// The contracts the person follows in Time to pay contractors, with the step each is on. Those whose step is
    /// the person's own entering of the pay application come first.
    func contractsToBill() async -> (steps: [GuidedStep], problem: String?) {
        do {
            let reply = try await backend.call(.answer_step, .object(["p_key": .string("capital.contractor_pay"), "p_op": .string("answer"),
                                                                      "p_args": .object(["facts": .object([:])])]))
            if reply["allowed"]?.bool == false {
                return ([], reply["reason"]?.string ?? String(localized: "Time to pay contractors is not open to you."))
            }
            let steps = AnswerReply(json: reply["answer"] ?? .null).steps.filter { $0.ref.hasPrefix("CC-") }
            return (steps.sorted { ($0.decide?.source == "capital.pay_app_entry" ? 0 : 1) < ($1.decide?.source == "capital.pay_app_entry" ? 0 : 1) }, nil)
        } catch {
            return ([], Assistant.message(error))
        }
    }

    func payAppForm(_ cc: String) async -> PayAppForm {
        do {
            return PayAppForm(json: try await backend.call(.pay_app_form, PayAppForm.args(cc)))
        } catch {
            return PayAppForm(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    func submitPayApp(cc: String, periodTo: String, lines: JSONValue, document: PickedDocument?) async -> UploadResult {
        await upload(document, .submit_pay_app_upload) { PayAppMath.submitArgs(cc: cc, periodTo: periodTo, lines: lines, document: $0) }
    }

    func invoiceForm(_ args: JSONValue) async -> InvoiceForm {
        do {
            return InvoiceForm(json: try await backend.call(.invoice_upload_form, args))
        } catch {
            return InvoiceForm(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    func uploadInvoice(vendorKey: String, invoiceNo: String, invoiceDate: String, amount: Decimal, tax: Decimal, po: String?,
                       document: PickedDocument?) async -> UploadResult {
        await upload(document, .upload_invoice) {
            InvoiceForm.uploadArgs(vendorKey: vendorKey, invoiceNo: invoiceNo, invoiceDate: invoiceDate, amount: amount, tax: tax,
                                   po: po, document: $0)
        }
    }

    /// A file sent from the phone as documentation for a federal requirement (0255). fp_attach_upload checks the file
    /// arrived and that this person may file it.
    func attachFederalEvidence(requirement: String, title: String, document: PickedDocument) async -> UploadResult {
        await upload(document, .fp_attach_upload) { FederalRequirement.uploadArgs(requirement, document: $0, title: title) }
    }

    func quoteForm(vendor: String?, amount: Decimal?) async -> QuoteForm {
        do {
            return QuoteForm(json: try await backend.call(.quote_upload_form, QuoteForm.args(vendor: vendor, amount: amount)))
        } catch {
            return QuoteForm(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// Stores the quote, then opens the requisition in the conversation with what the quote says already filled
    /// in. The assistant asks for whatever is still missing and shows the stack's checks before anything is sent.
    func startRequisition(title: String?, amount: Decimal?, vendorKey: String?, quote: PickedDocument?) async -> String? {
        var stored: UploadedDocument?
        if let quote {
            do {
                stored = try await storeDocument(quote)
            } catch UploadProblem.said(let words) {
                return words
            } catch where Outbox.isOffline(error) {
                return String(localized: "Sending a document needs a signal. Try again when you're back online.")
            } catch {
                return Assistant.message(error)
            }
        }
        if pending != nil { clearPending() }
        path = []
        busy = true
        defer { busy = false }
        entries.append(Entry(body: .said(String(localized: "Start a requisition from this quote"))))
        let facts = QuoteForm.requisitionFacts(title: title, amount: amount, vendorKey: vendorKey, quote: stored)
        take(await assistant.open(.process, key: QuoteForm.process, said: "", facts: facts), afterSend: false)
        return nil
    }

    // MARK: Any document: what it is, and the step the person picks (0310, 0311)

    /// Asks the district's server for a form or a reading. Nothing is stored or changed. A failure comes back in the
    /// server's own shape, with what to tell the person.
    private func ask(_ call: ServerCall, _ args: JSONValue) async -> JSONValue {
        do {
            return try await backend.call(call, args)
        } catch where Outbox.isOffline(error) {
            return .object(["allowed": .bool(false), "reason": .string(String(localized: "This needs a signal. Try again when you're back online."))])
        } catch {
            return .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))])
        }
    }

    /// What a document looks like and what can be done with it. Only its words go, with tax ids and card and account
    /// numbers covered. The file stays on the phone until the person confirms a step.
    func recognize(_ document: PickedDocument, kind: String?) async -> RecognizedDocument {
        RecognizedDocument(json: await ask(.recognize_document, RecognizedDocument.args(text: document.text, name: document.name,
                                                                                       sha256: document.sha256, kind: kind)))
    }

    func receiptForm(amount: Decimal?, tax: Decimal?, date: String?) async -> ReceiptForm {
        ReceiptForm(json: await ask(.receipt_form, ReceiptForm.args(amount: amount, tax: tax, date: date)))
    }

    /// `args` builds the call once the file is stored.
    func submitReceipt(_ document: PickedDocument, _ args: (UploadedDocument?) -> JSONValue) async -> UploadResult {
        await upload(document, .submit_receipt, args)
    }

    func attachCardReceipt(_ document: PickedDocument, statement: String, line: Int) async -> UploadResult {
        await upload(document, .attach_card_receipt) { ReceiptForm.cardArgs(statement: statement, line: line, document: $0) }
    }

    func deliveryForm(text: String?, po: String?) async -> DeliveryForm {
        DeliveryForm(json: await ask(.delivery_form, DeliveryForm.args(text: text, po: po)))
    }

    func recordDelivery(_ document: PickedDocument, po: String?, lines: JSONValue, note: String, allHere: Bool) async -> UploadResult {
        await upload(document, .record_delivery) { DeliveryForm.recordArgs(po: po, lines: lines, note: note, allHere: allHere, document: $0) }
    }

    func vendorMatches(_ text: String) async -> VendorMatches {
        VendorMatches(json: await ask(.vendor_matches, VendorMatches.args(text)))
    }

    func fileVendorPaper(_ document: PickedDocument, vendor: String, item: String, expires: String?) async -> UploadResult {
        await upload(document, .file_vendor_paper) { VendorMatches.fileArgs(vendor: vendor, item: item, expires: expires, document: $0) }
    }

    func keepDocument(_ document: PickedDocument, kind: String, title: String, po: String?) async -> UploadResult {
        await upload(document, .keep_document) { KeptDocument.args(document: $0, kind: kind, title: title, po: po) }
    }

    /// A utility bill for Energy Management's intake, the same step as Energy bills (0277). It waits there to be keyed.
    func sendUtilityBill(_ document: PickedDocument) async -> UploadResult {
        let sent = await upload(document, .energy_app_bill_upload) { stored in
            stored.map { EnergyScreens.uploadArgs($0, name: document.name) } ?? .object([:])
        }
        guard sent.allowed else { return sent }
        return UploadResult(json: .object(["allowed": .bool(true), "say": .string(String(localized: "The bill is in Energy bills.")),
                                           "next": .string(String(localized: "It waits there until someone in Energy Management checks it and enters it."))]))
    }

    /// The questions about a contract, with what the page says already filled in. `replacing` is one in review or sent
    /// back that a corrected copy takes the place of.
    func contractForm(_ document: PickedDocument, replacing: String?) async -> ContractForm {
        ContractForm(json: await ask(.contract_review_form, ContractForm.args(text: document.text, name: document.name, replacing: replacing)))
    }

    func submitContract(_ document: PickedDocument, facts: JSONValue, replacing: String?) async -> UploadResult {
        await upload(document, .submit_contract_review) {
            ContractForm.submitArgs(facts: facts, text: document.text, pages: document.pagesRead, replacing: replacing, document: $0)
        }
    }

    /// One contract in review, to read. Answering the checks and clearing it stay on the website.
    func contractReview(_ id: String) async -> ContractReview {
        ContractReview(json: await ask(.contract_review, ContractReview.args(id)))
    }

    // MARK: Bus inspections (Transportation 0244)

    /// Today's bus for the driver, with the district's checklist.
    func myBus() async -> MyBus {
        do {
            return MyBus(json: try await backend.call(.tr_my_bus, .object([:])))
        } catch {
            return MyBus(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// Records the inspection. The district checks every answer again; a failed critical item takes the bus out of
    /// service there, and Work Order opens the repair. Needs a signal: the bus may not be safe to drive.
    func submitInspection(_ inspection: Inspection, bus: String) async -> UploadResult {
        guard let args = inspection.args else {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(inspection.problem ?? "")]))
        }
        do {
            let reply = try await backend.call(.tr_submit_inspection, args)
            guard reply["allowed"]?.bool != false else { return UploadResult(json: reply) }
            await reload()
            return UploadResult(json: .object(["allowed": .bool(true), "id": reply["id"] ?? .null,
                                               "say": .string(Inspection.said(reply, bus: bus, kind: inspection.kind))]))
        } catch where Outbox.isOffline(error) {
            return UploadResult(json: .object(["allowed": .bool(false),
                                               "reason": .string(String(localized: "An inspection needs a signal, so the Transportation office sees it before the bus leaves. Try again when you're back online, or call the office."))]))
        } catch {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    // MARK: Releasing a payment run with Face ID (Finance 0251)

    /// Whether this phone can release the run now, and the district's check of it when it can.
    func releaseState(_ run: String) async -> ReleaseState {
        do {
            let status = ReleaseKeyStatus(json: try await backend.call(.release_key_status, .object([:])))
            guard status.mayRelease else {
                return .notAllowed(String(localized: "Releasing payment runs is not yours in K12 Stack."))
            }
            let signer = ReleaseSigner()
            guard let phone = status.phone(signer.keyID) else {
                // The district no longer has this phone's key (removed on another phone, or never added).
                if signer.keyID != nil { signer.forget() }
                return .setUp(waitHours: status.waitHours)
            }
            guard phone.ready else { return .waiting(until: phone.usableFrom) }
            return try await releaseChallenge(run, key: phone.id)
        } catch {
            return .notAllowed(Assistant.message(error))
        }
    }

    private func releaseChallenge(_ run: String, key: String) async throws -> ReleaseState {
        let reply = try await backend.call(.release_challenge, PaymentRelease.challengeArgs(run: run, key: key))
        if let made = ReleaseChallenge(json: reply, run: run) { return .ready(made) }
        if reply["set_up"]?.bool == true {
            ReleaseSigner().forget()
            return .setUp(waitHours: 24)
        }
        return .stopped(reply["reason"]?.string ?? String(localized: "K12 Stack did not offer this release."), ReleaseFacts(json: reply["facts"]))
    }

    /// Makes this phone's release key and gives the district its public half. The person is told a phone was added.
    func addReleasePhone() async -> UploadResult {
        let signer = ReleaseSigner()
        do {
            let key = try signer.makeKey()
            guard let args = PaymentRelease.registerArgs(publicKey: ReleaseSigner.publicKey(of: key), device: UIDevice.current.name,
                                                         replaces: signer.keyID) else { throw ReleaseSigner.Problem.failed }
            let result = UploadResult(json: try await backend.call(.register_release_key, args))
            if result.allowed, let id = result.id { signer.keep(key, id: id) }
            return result
        } catch {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(releaseWords(error))]))
        }
    }

    /// Asks for Face ID, signs the district's challenge and sends it to the payment-release service, which checks it
    /// and releases as the person. If the two minutes ran out while the person read, a fresh challenge is used only
    /// when it shows exactly what they read.
    func release(_ shown: ReleaseChallenge) async -> UploadResult {
        let signer = ReleaseSigner()
        do {
            var challenge = shown
            if shown.isExpired(at: Date().addingTimeInterval(15)) {
                guard let key = signer.keyID else { throw ReleaseSigner.Problem.notSetUp }
                let again = try await releaseChallenge(shown.facts.run, key: key)
                guard case let .ready(fresh) = again, fresh.facts == shown.facts else {
                    throw UploadProblem.said(String(localized: "The run changed while you were looking at it. Nothing was released. Look at it again."))
                }
                challenge = fresh
            }
            let signature = try await signer.sign(challenge.message, reason: challenge.faceIDReason)
            guard let body = PaymentRelease.body(challenge: challenge.id, signature: signature) else { throw ReleaseSigner.Problem.failed }
            let result = UploadResult(json: try await backend.call(.paymentRelease, body))
            if result.allowed { await reload() }
            return result
        } catch {
            return UploadResult(json: .object(["allowed": .bool(false), "reason": .string(releaseWords(error))]))
        }
    }

    // MARK: A department's money approval with Face ID (0273)

    /// Asks the district for a challenge naming this to-do, asks for Face ID, signs it and sends it to the
    /// payment-release service, which checks the signature and then runs the stack's own approval as the person.
    func approveWithFaceID(_ item: WorkItem, note: String) async -> FaceIDApproval {
        let signer = ReleaseSigner()
        do {
            let status = ReleaseKeyStatus(json: try await backend.call(.release_key_status, .object([:])))
            guard let phone = status.phone(signer.keyID) else {
                if signer.keyID != nil { signer.forget() }
                return status.mayApprove ? .setUp(waitHours: status.waitHours)
                                         : .stopped(String(localized: "Approving with Face ID is not set up for you in K12 Stack."))
            }
            guard phone.ready else { return .waiting(until: phone.usableFrom) }
            let reply = try await backend.call(.approval_challenge, ApprovalChallenge.args(item: item, note: note, phone: phone.id))
            // A signature (a timesheet, an agreement, 0299) says "Sign: ..." to Face ID, not "Approve: Sign: ...".
            guard let challenge = ApprovalChallenge(json: reply, item: item, verb: ApprovalChallenge.verb(for: item)) else {
                if reply["set_up"]?.bool == true {
                    signer.forget()
                    return .setUp(waitHours: status.waitHours)
                }
                return .stopped(reply["reason"]?.string ?? String(localized: "K12 Stack did not offer this approval."))
            }
            let signature = try await signer.sign(challenge.message, reason: challenge.faceIDReason)
            guard let body = PaymentRelease.body(challenge: challenge.id, signature: signature) else { throw ReleaseSigner.Problem.failed }
            let result = UploadResult(json: try await backend.call(.paymentRelease, body))
            guard result.allowed else { return .stopped(ApprovalChallenge.words(result.say)) }
            await reload()
            return .done
        } catch {
            return .stopped(ApprovalChallenge.words(releaseWords(error)))
        }
    }

    /// Signs a document that waits on the person (0299): the district checks their entries and gives a one-time
    /// challenge, Face ID unlocks this phone's key to sign it, and the payment-release service checks that signature
    /// before the signature is recorded, through the signing page's own steps.
    func signWithFaceID(_ item: WorkItem, envelope: String, entries: Signatures.Entries, fields: [Signatures.Field]) async -> FaceIDApproval {
        await signWithFaceID(item, call: .signature_challenge, unfinished: String(localized: "Fill in each box first. Then sign again.")) {
            entries.challengeArgs(envelope: envelope, fields: fields, phone: $0)
        }
    }

    /// Signs the person's own grant time record with the percents they entered (0322, 0323). They wait with the
    /// one-time challenge, so the district records exactly what was on the screen when Face ID said yes.
    func signGrantTime(_ record: TimeScreens.GrantRecord, percents: [String: String]) async -> FaceIDApproval {
        await signWithFaceID(record.signItem, call: .grant_time_challenge, unfinished: record.problem(percents) ?? "") {
            record.challengeArgs(percents, phone: $0)
        }
    }

    private func signWithFaceID(_ item: WorkItem, call: ServerCall, unfinished: String, make: (String) -> JSONValue?) async -> FaceIDApproval {
        let signer = ReleaseSigner()
        do {
            let status = ReleaseKeyStatus(json: try await backend.call(.release_key_status, .object([:])))
            guard let phone = status.phone(signer.keyID) else {
                if signer.keyID != nil { signer.forget() }
                return status.mayApprove ? .setUp(waitHours: status.waitHours)
                                         : .stopped(String(localized: "Signing with Face ID is not set up for you in K12 Stack."))
            }
            guard phone.ready else { return .waiting(until: phone.usableFrom) }
            guard let args = make(phone.id) else { return .stopped(unfinished) }
            let reply = try await backend.call(call, args)
            guard let challenge = ApprovalChallenge(json: reply, item: item, verb: nil) else {
                if reply["set_up"]?.bool == true {
                    signer.forget()
                    return .setUp(waitHours: status.waitHours)
                }
                return .stopped(Signatures.ToDo.words(reply["reason"]?.string ?? String(localized: "K12 Stack did not offer this signature.")))
            }
            let signature = try await signer.sign(challenge.message, reason: challenge.faceIDReason)
            guard let body = PaymentRelease.body(challenge: challenge.id, signature: signature) else { throw ReleaseSigner.Problem.failed }
            let result = UploadResult(json: try await backend.call(.paymentRelease, body))
            guard result.allowed else { return .stopped(Signatures.ToDo.words(result.say)) }
            await reload()
            return .done
        } catch {
            return .stopped(Signatures.ToDo.words(releaseWords(error)))
        }
    }

    private func releaseWords(_ error: Error) -> String {
        if let problem = error as? ReleaseSigner.Problem {
            switch problem {
            case .noSecureEnclave:
                return String(localized: "This phone can't hold a release key, or Face ID isn't set up on it. Release the run on the website.")
            case .noFaceID:
                return String(localized: "Face ID did not confirm it was you. Nothing was released.")
            case .cancelled:
                return String(localized: "Nothing was released.")
            case .notSetUp:
                ReleaseSigner().forget()
                return String(localized: "Face ID changed on this phone since it was added, so add the phone again. Nothing was released.")
            case .failed:
                return String(localized: "The phone could not make or use its release key. Nothing was released.")
            }
        }
        if case let .said(words)? = error as? UploadProblem { return words }
        return Outbox.isOffline(error) ? String(localized: "Releasing a payment needs a signal. Nothing was released.") : Assistant.message(error)
    }

    /// Sets or clears a campus's address. Returns what stopped it, or nil when it was done.
    func setCampusAddress(key: String, address: String) async -> String? {
        let stopped = await keyChange(.set_campus_address, CampusList.saveArgs(key: key, address: address))
        if stopped == nil { await loadWorkOrders() }
        return stopped
    }

    /// The district's AI key, or the person's own, without the key itself.
    func aiKeyStatus(district: Bool) async -> AIKeyStatus {
        do {
            return AIKeyStatus(json: try await backend.call(district ? .ai_district_key_status : .ai_my_key_status, .object([:])))
        } catch {
            return AIKeyStatus(json: .object(["allowed": .bool(false), "reason": .string(Assistant.message(error))]))
        }
    }

    /// Saves or removes an AI key. Returns what stopped it, or nil when it was done.
    func saveAIKey(district: Bool, provider: AIProvider, model: String, key: String) async -> String? {
        await keyChange(district ? .ai_district_key_save : .ai_my_key_save, AIProvider.saveArgs(provider, model: model, key: key))
    }

    func removeAIKey(district: Bool) async -> String? {
        await keyChange(district ? .ai_district_key_remove : .ai_my_key_remove, .object([:]))
    }

    private func keyChange(_ call: ServerCall, _ args: JSONValue) async -> String? {
        do {
            let reply = try await backend.call(call, args)
            return reply["allowed"]?.bool == false ? (reply["reason"]?.string ?? "K12 Stack did not allow that.") : nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// Asks whoever owns a step of a guided answer to take it (nudge_step, Capital 0249). The ask goes on their
    /// K12 Stack list and their phone, never by email. Returns the stack's own sentence about who was asked.
    func nudge(_ step: GuidedStep) async -> String {
        guard let args = step.nudgeArgs else { return "There is no one to ask about this step." }
        do {
            return GuidedStep.nudged(try await backend.call(.nudge_step, args))
        } catch {
            return Assistant.message(error)
        }
    }

    /// Runs one of the stack's own functions. Returns what stopped it, in the stack's words, or nil when it was done.
    func act(_ call: ServerCall, _ args: JSONValue) async -> String? {
        lastActWaited = false
        do {
            let reply = try await backend.call(call, args)
            if reply["allowed"]?.bool == false {
                return reply["reason"]?.string ?? "K12 Stack did not allow that."
            }
            await reload()
            return nil
        } catch where Outbox.isOffline(error) {
            return wait(call, args)
        } catch {
            return Assistant.message(error)
        }
    }

    /// Keeps a work order change on the phone until there is a signal. Returns what stopped it, or nil when kept.
    private func wait(_ call: ServerCall, _ args: JSONValue) -> String? {
        guard Outbox.mayWait(call, args) else { return Outbox.notWhileOfflineWords }
        guard let list = Outbox.adding(PendingChange(call: call, args: args), to: OfflineStore.pending) else {
            return "There are already \(Outbox.most) changes waiting for a signal. Find a signal to send them first."
        }
        OfflineStore.pending = list
        waitingChanges = list.count
        lastActWaited = true
        if let copy = OfflineStore.copy { workOrders = copy.workOrderList(pending: list) }
        return nil
    }

    // MARK: Going places

    /// Moves to a place a sentence asked for, and says so in the conversation.
    func go(_ place: Destination) async {
        switch place {
        case .workOrders:
            await loadWorkOrders()
            guard workOrders != nil else {
                entries.append(Entry(body: .text("Work orders are not part of your job here.")))
                return
            }
            entries.append(Entry(body: .text(place.opening)))
            path = [.workOrders]
        case .nextWorkOrder:
            await loadWorkOrders()
            guard let list = workOrders else {
                entries.append(Entry(body: .text("Work orders are not part of your job here.")))
                return
            }
            guard let next = list.next else {
                entries.append(Entry(body: .text("You have no open work orders.")))
                return
            }
            entries.append(Entry(body: .text(place.opening)))
            path = [.workOrders, .workOrder(next.id)]
        case .directions:
            await loadWorkOrders()
            guard let next = workOrders?.next else {
                entries.append(Entry(body: .text(workOrders == nil ? "Work orders are not part of your job here." : "You have no open work orders.")))
                return
            }
            guard let campus = next.campus, Directions.open(to: campus) else {
                entries.append(Entry(body: .text("\(next.id) has no campus location on record, so I can't give directions. Here it is.")))
                path = [.workOrders, .workOrder(next.id)]
                return
            }
            entries.append(Entry(body: .text("Directions to \(campus.name) for \(next.id) are open in Maps.")))
        case .waiting:
            entries.append(Entry(body: .text(place.opening)))
            path = [.waiting]
        case .mileage:
            entries.append(Entry(body: .text(place.opening)))
            path = [.mileage]
        case .settings:
            settingsOpen = true
        }
    }

    // MARK: Setup

    /// Saves where the district's server is. Returns what is wrong with it, or nil when it is saved.
    func saveAddress(url: String, key: String, web: String) async -> String? {
        guard !addressIsManaged else { return "Your district set the server for this phone." }
        do {
            let address = try ServerAddress(url: url, key: key, web: web.isEmpty ? nil : web)
            await use(address)
            return nil
        } catch let problem as ServerAddress.Problem {
            return problem.message
        } catch {
            return "That is not a server address."
        }
    }

    /// One of the places this build carries, picked with one tap.
    func choose(_ choice: ServerChoice) async {
        guard !addressIsManaged else { return }
        // The build's main address is the default, so choosing it clears any address typed in earlier.
        if choice.id == "main" {
            if LocalSettings.serverAddress != choice.address {
                await stopSharingBeforeLeaving()
                await backend.forget()
                LocalSettings.myRoom = nil
                myRoom = nil
                mileage.deleteEverything()
            }
            LocalSettings.serverAddress = nil
            phase = .loading
            await refresh()
        } else {
            await use(choice.address)
        }
    }

    /// A setup link a district handed out. It is shown to the person first and used only when they agree,
    /// because a link can come from anyone.
    /// One of the app's own links, from the widget or the Lock Screen. It only moves between screens.
    /// Before sign-in it waits; it is dropped if the person signs in as someone else's district or not at all.
    func open(_ url: URL) {
        guard let link = AppLink(url) else {
            offer(url)
            return
        }
        guard phase == .ready else {
            waitingLink = link
            return
        }
        follow(link)
    }

    /// Review on a decision notification: the decision card for that to-do, or the list when there is none.
    func review(_ itemID: String?) {
        guard let itemID else {
            open(AppLink.waiting.url)
            return
        }
        guard phase == .ready else {
            waitingToDo = itemID
            return
        }
        path = [.waiting, .toDo(itemID)]
    }

    private func follow(_ link: AppLink) {
        switch link {
        case .waiting: path = [.waiting]
        case .workOrders: path = [.workOrders]
        case let .workOrder(id): path = [.workOrders, .workOrder(id)]
        case .scan: path = [.scan]
        case let .campus(key): path = [.campuses(key)]
        case let .release(run): path = [.release(run)]
        case let .itTicket(id): path = [.tickets, .ticket(id)]
        }
    }

    func offer(_ link: URL) {
        guard !addressIsManaged, let address = ServerAddress(setupLink: link), address != LocalSettings.serverAddress else { return }
        offered = address
    }

    func acceptOffer() async {
        guard let address = offered else { return }
        offered = nil
        await use(address)
    }

    func declineOffer() {
        offered = nil
    }

    private func use(_ address: ServerAddress) async {
        if address != LocalSettings.serverAddress {
            // A session belongs to one server. It is never carried to another, and neither are trips.
            await stopSharingBeforeLeaving()
            await backend.forget()
            LocalSettings.myRoom = nil
            myRoom = nil
            mileage.deleteEverything()
        }
        LocalSettings.serverAddress = address
        phase = .loading
        await refresh()
    }

    func forgetServer() async {
        guard !addressIsManaged else { return }
        await stopSharingBeforeLeaving()
        await backend.signOut()
        await Glances.clear()
        await SpotlightIndex.clear()
        await ArrivalWatcher.shared.stop()
        arrivalNoticesOn = false
        arrivalRead = false
        ApprovalNotifier.forgetAll()
        waitingLink = nil
        LocalSettings.serverAddress = nil
        LocalSettings.myRoom = nil
        myRoom = nil
        mileage.deleteEverything()
        OfflineStore.forgetAll()
        photoCache.removeAll()
        SharedPhoto.forget()
        forgetPersonOnScreen()
        me = nil
        phase = .setup
    }

    // MARK: Sign-in

    func beginSignIn(provider: String) async -> Backend.WebSignIn? {
        do {
            return try await backend.beginWebSignIn(provider: provider)
        } catch {
            note = Assistant.message(error)
            return nil
        }
    }

    func finishSignIn(callback: URL, verifier: String) async {
        phase = .loading
        do {
            try await backend.finishWebSignIn(callback: callback, verifier: verifier)
            await refresh()
        } catch {
            await showSignIn("Sign-in did not finish. \(Assistant.message(error))")
        }
    }

    func signInFailed(_ why: String) {
        note = why
    }

    func startDemo(_ person: DemoPerson) async {
        forgetPersonOnScreen()
        me = nil
        phase = .loading
        do {
            try await backend.signInAsVisitor()
            let reply = try await backend.call(.start_demo, .object(["p_persona": .string(person.key)]))
            if reply["allowed"]?.bool == false {
                await showSignIn(reply["reason"]?.string ?? "The demo is not available right now.")
                return
            }
            await refresh()
        } catch {
            await showSignIn(Assistant.message(error))
        }
    }

    /// The demo's people for Change user. The phone reopens on the last person, so the sign-in screen that lists them
    /// may never have shown. Never asked for a staff account.
    func loadDemoPeople() async {
        guard me?.signedIn == false, demoPeople.isEmpty else { return }
        demoPeople = await backend.demoPeople()
    }

    /// Change user, in Settings: another of the demo's people, in the visitor's same private copy. Everything the phone
    /// kept for the last person goes first, as when signing out. A staff account is never offered this, and the
    /// server's start_demo refuses one.
    func changeUser(_ person: DemoPerson) async {
        guard me?.signedIn == false else { return }
        settingsOpen = false
        guard person.key != me?.persona else { return }
        forgetPersonOnScreen()
        phase = .loading
        await leavePerson()
        await startDemo(person)
    }

    /// Start over, in Settings: deletes the visitor's private copy of the demo district, as on the web, and opens the
    /// list of people. The server deletes only a copy this visitor's session owns, never a district.
    func startOver() async {
        guard let me, !me.signedIn, me.privateCopy else { return }
        settingsOpen = false
        forgetPersonOnScreen()
        phase = .loading
        await leavePerson()
        do {
            let reply = try await backend.resetDemoCopy()
            await showSignIn(reply["allowed"]?.bool == false ? reply["reason"]?.string
                : String(localized: "Your private copy was cleared. Choose a person for a fresh one."))
        } catch {
            await showSignIn(Assistant.message(error))
        }
    }

    func signOut() async {
        let wasSignedIn = me?.signedIn == true
        // Nothing of this person's stays on screen while signing out, and nothing still on its way is shown later.
        forgetPersonOnScreen()
        // Signed in but still owing the second step: there is no staff record yet, but there is a session to end.
        let owedSecondStep = phase == .secondStep
        phase = .loading
        await leavePerson()
        me = nil
        if wasSignedIn || owedSecondStep {
            await backend.signOut()
        } else {
            _ = try? await backend.call(.end_demo, .object([:]))
        }
        await refresh()
    }

    /// What this phone keeps, shows or runs for one person, cleared and stopped, so the next one starts with none of it.
    private func leavePerson() async {
        waitingLink = nil
        await Glances.clear()
        await SpotlightIndex.clear()
        await ArrivalWatcher.shared.stop()
        arrivalNoticesOn = false
        arrivalRead = false
        ApprovalNotifier.forgetAll()
        // The next person on this phone turns watch approvals on for themselves.
        LocalSettings.watchApprovals = false
        // Trips belong to whoever was signed in. The next person on this phone starts with none, and does not
        // share the last person's location.
        await stopSharingBeforeLeaving()
        mileage.deleteEverything()
        OfflineStore.forgetAll()
        photoCache.removeAll()
        SharedPhoto.forget()
    }

    // MARK: A second sign-in step (Core 0288)

    /// What check_sign_in said, while the person still owes the second step (phase .secondStep).
    private(set) var secondStep: SignInCheck?
    /// "Set it up before ..." while the district's window is open. The person may put it away for this launch.
    private(set) var soonNotice: String?
    private var soonDismissed = false
    private(set) var setUpBy: Date?
    /// Set up now: Settings opens on Sign-in security.
    var openSecurity = false
    /// A sensitive action asked for a fresh code: the words to show while the person enters one.
    private(set) var codeAsk: String?
    private var codeWaiter: CheckedContinuation<Bool, Never>?

    func dismissSoonNotice() {
        soonNotice = nil
        soonDismissed = true
    }

    func setUpNow() {
        soonNotice = nil
        soonDismissed = true
        openSecurity = true
        settingsOpen = true
    }

    /// The person's own second step, as the server sees it. Works before the code is entered.
    func mfaStatus() async -> MFAStatus? {
        guard let reply = try? await backend.call(.mfa_status, .object([:])) else { return nil }
        return MFAStatus(json: reply)
    }

    /// The person's authenticator apps, from the sign-in service.
    func mfaFactors() async -> (factors: [MFAFactor], problem: String?) {
        do {
            return (try await backend.mfaFactors(), nil)
        } catch {
            return ([], Assistant.message(error))
        }
    }

    /// Starts adding an authenticator app: a set-up left unfinished earlier is removed first, so it never piles up.
    func startMFASetup() async -> (enrollment: MFAEnrollment?, problem: String?) {
        do {
            for unfinished in MFAFactor.unfinished(try await backend.mfaFactors()) {
                try? await backend.mfaUnenroll(factor: unfinished.id)
            }
            return (try await backend.mfaEnroll(name: SignInSecurity.factorName()), nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }

    /// Checks a code for one of the person's apps (a new one or one they have), keeps the stronger session the
    /// sign-in service hands back, and tells the server. Returns what stopped it, or nil when the code checked out.
    func checkCode(factor: String, code: String) async -> String? {
        guard SignInSecurity.code(code) != nil else { return String(localized: "Enter the 6-digit code from your authenticator app.") }
        do {
            let challenge = try await backend.mfaChallenge(factor: factor)
            try await backend.mfaVerify(factor: factor, challenge: challenge, code: code)
            let reply = try await backend.call(.mfa_verified, .object([:]))
            if reply["allowed"]?.bool == false {
                return reply["reason"]?.string ?? String(localized: "K12 Stack did not take that code.")
            }
            return nil
        } catch let error as ServerError {
            if case let .rejected(status, _, _) = error, status == 422 || status == 400 {
                return String(localized: "That code didn't work. Check the time on your phone, then enter the newest code.")
            }
            return Assistant.message(error)
        } catch {
            return Assistant.message(error)
        }
    }

    /// The second step is done at sign-in: open the app.
    func finishSecondStep() async {
        phase = .loading
        await refresh()
    }

    /// Removes one authenticator app. Removing the last one turns the second step off first, and the server says no
    /// when the person's role needs it. Returns what stopped it, or nil when it was removed.
    func removeFactor(_ factor: MFAFactor, isLast: Bool) async -> String? {
        do {
            if isLast {
                let reply = try await withFreshCode(String(localized: "Enter a code to turn off the second sign-in step.")) {
                    try await self.backend.call(.mfa_turn_off, .object([:]))
                }
                if reply["allowed"]?.bool == false {
                    return reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.")
                }
            }
            try await backend.mfaUnenroll(factor: factor.id)
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// Runs a step the server may refuse until a fresh code is entered ("Enter a code from your authenticator app
    /// again"). Then it asks the person for a code, and tries once more. Any other answer comes back as it is.
    func withFreshCode(_ why: String, _ step: @MainActor () async throws -> JSONValue) async throws -> JSONValue {
        let first = try await step()
        guard SignInSecurity.wantsFreshCode(first) else { return first }
        guard await askForCode(why) else { return first }
        return try await step()
    }

    /// Shows the code prompt and waits for it. True when a code checked out.
    private func askForCode(_ why: String) async -> Bool {
        finishCodeAsk(false)
        return await withCheckedContinuation { waiter in
            codeWaiter = waiter
            codeAsk = why
        }
    }

    /// Enter a code again from Settings, before a sensitive step asks for one. True when it checked out.
    func enterCodeAgain() async -> Bool {
        await askForCode(String(localized: "Enter the code from your authenticator app. Sensitive steps then won't ask again for a few minutes."))
    }

    /// The code prompt is done: true when a code checked out, false when the person put it away.
    func finishCodeAsk(_ checked: Bool) {
        codeAsk = nil
        let waiter = codeWaiter
        codeWaiter = nil
        waiter?.resume(returning: checked)
    }

    /// The district's rule, for the people who may read it. Read only on the phone.
    func mfaRules() async -> MFARules? {
        guard let reply = try? await backend.call(.mfa_rules, .object([:])) else { return nil }
        let rules = MFARules(json: reply)
        return rules.allowed ? rules : nil
    }

    /// Resets of the last 90 days, for the people who may act on them. Empty for anyone else.
    func mfaResets() async -> (list: MFAResetList?, problem: String?) {
        do {
            return (MFAResetList(json: try await backend.call(.mfa_resets_list, .object([:]))), nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }

    /// Asks for a reset of someone's second step. A second administrator approves it.
    func askForReset(person: String, reason: String, checkedHow: String) async -> String? {
        let args = MFAResetList.requestArgs(person: person, reason: reason, checkedHow: checkedHow)
        do {
            let reply = try await withFreshCode(String(localized: "Enter a code to ask for a reset.")) {
                try await self.backend.call(.mfa_reset_request, args)
            }
            if reply["allowed"]?.bool == false { return reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.") }
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    /// Approves or declines a reset someone else asked for.
    func decideReset(_ reset: String, approve: Bool) async -> String? {
        let args = MFAResetList.decideArgs(reset: reset, approve: approve)
        do {
            let reply = try await withFreshCode(String(localized: "Enter a code to decide this reset.")) {
                try await self.backend.call(.mfa_reset_decide, args)
            }
            if reply["allowed"]?.bool == false { return reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.") }
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    // MARK: District backups (Core 0289): status, history and Run now. The rest is on the website.

    func backupOverview() async -> (overview: BackupOverview?, problem: String?) {
        do {
            return (BackupOverview(json: try await backend.call(.backup_overview, .object([:]))), nil)
        } catch {
            return (nil, Assistant.message(error))
        }
    }

    /// Queues a backup now and starts it, as the person. Returns what stopped it, or nil when it is on its way.
    func runBackupNow() async -> String? {
        do {
            let reply = try await backend.call(.districtBackup, route: BackupOverview.runNowRoute, .object([:]))
            if reply["allowed"]?.bool == false { return reply["reason"]?.string ?? String(localized: "K12 Stack did not allow that.") }
            return nil
        } catch {
            return Assistant.message(error)
        }
    }

    // MARK: Asking

    /// Takes what the person typed or dictated: a reply when a question is open, a new ask otherwise.
    func submit(_ text: String) async {
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        entries.append(Entry(body: .said(said)))
        if let pending, pending.ready, pending.askingFact == nil, card != nil, Understand.isYes(said) {
            // The request is on the screen. A yes sends it, as it does with Siri.
            take(await assistant.send(pending), afterSend: true)
            await reload()
        } else if let pending {
            take(await assistant.reply(said, to: pending), afterSend: false)
        } else if let place = Destination.match(said) {
            await go(place)
        } else {
            let turn = await assistant.start(said, known: offers)
            guard case .unknown = turn else { return take(turn, afterSend: false) }
            if let found = await AppleIntelligence.answers(for: said, assistant: assistant, language: language) {
                // The words placed nothing. Apple Intelligence on this phone looked up the person's own answers;
                // they are shown as the server sent them, under its one lead sentence.
                showLookedUp(found.lead, found.turns)
            } else if let place = await AppleIntelligence.destination(for: said) {
                // Apple Intelligence on this phone picked one of the app's places.
                await go(place)
            } else {
                take(turn, afterSend: false)
            }
        }
    }

    /// What Apple Intelligence looked up. One lookup is taken like any other turn, so a question it needs is asked;
    /// several are shown one after another, and any that needs more is left for the person to ask by name.
    private func showLookedUp(_ lead: String?, _ turns: [Turn]) {
        if turns.count == 1, let only = turns.first {
            if let lead, case .answer = only { entries.append(Entry(body: .text(lead))) }
            return take(only, afterSend: false)
        }
        if let lead { entries.append(Entry(body: .text(lead))) }
        for turn in turns {
            switch turn {
            case let .answer(reply, offer):
                entries.append(Entry(body: .answer(reply, title: offer.title)))
            case let .ask(asked, open):
                entries.append(Entry(body: .text("\(open.offer.title): \(asked.text) Ask for it by name to answer.")))
            default:
                continue
            }
        }
    }

    /// One of the things the server offers this person, pressed on the home screen.
    func open(_ offer: Offer) async {
        guard !busy, pending == nil else { return }
        busy = true
        defer { busy = false }
        entries.append(Entry(body: .said(offer.title)))
        // The title is not the person's own sentence, so no fact is read out of it.
        take(await assistant.open(offer.kind, key: offer.key, said: ""), afterSend: false)
    }

    /// A choice pressed under a question.
    func choose(_ choice: Choice) async {
        await submit(choice.label)
    }

    /// Send, pressed on the check card. The only other way a request goes is a yes to that card, in `submit`.
    func send() async {
        guard let pending, pending.ready, !busy else { return }
        busy = true
        defer { busy = false }
        take(await assistant.send(pending), afterSend: true)
        await reload()
    }

    func change(_ fact: String) {
        guard let pending, !busy else { return }
        take(assistant.change(fact, in: pending), afterSend: false)
    }

    func cancel() {
        guard let pending else { return }
        entries.append(Entry(body: .text(pending.offer.kind == .process ? "Okay, I dropped that. Nothing was sent." : "Okay, I dropped that.")))
        clearPending()
    }

    func clearConversation() {
        entries = []
        clearPending()
    }

    private func clearPending() {
        pending = nil
        question = nil
        card = nil
        cardLead = ""
    }

    private func take(_ turn: Turn, afterSend: Bool) {
        switch turn {
        case let .answer(reply, offer):
            clearPending()
            entries.append(Entry(body: .answer(reply, title: offer.title)))
        case let .ask(asked, open):
            pending = open
            question = asked
            card = nil
            cardLead = ""
            entries.append(Entry(body: .text(asked.text)))
        case let .check(checked, lead, open):
            pending = open
            question = nil
            card = checked
            cardLead = lead
        case let .sent(result):
            clearPending()
            entries.append(Entry(body: .sent(result)))
        case let .measures(found):
            clearPending()
            entries.append(Entry(body: .measures(found)))
        case let .unknown(text):
            entries.append(Entry(body: .text(text)))
        case let .refused(text):
            // After a send that may or may not have arrived, the request is put away so it cannot go twice.
            if afterSend { clearPending() }
            entries.append(Entry(body: .problem(text)))
        case let .dropped(text):
            clearPending()
            entries.append(Entry(body: .text(text)))
        }
    }

    // MARK: Settings

    private(set) var myRoom: MyRoom? = LocalSettings.myRoom
    private(set) var sayAmounts: Bool = LocalSettings.sayAmounts

    /// The campuses come from the facilities stack's own list, for this person.
    func loadCampuses() async {
        let args: JSONValue = .object([
            "p_key": .string("facilities.request"),
            "p_op": .string("choices"),
            "p_args": .object(["fact": .string("location_key")]),
        ])
        guard let reply = try? await backend.call(.process_step, args), reply["allowed"]?.bool != false else {
            campuses = []
            return
        }
        campuses = Choice.list(from: reply["answer"])
    }

    func saveMyRoom(campus: Choice?, room: String) {
        let room = room.trimmingCharacters(in: .whitespacesAndNewlines)
        if let campus, !room.isEmpty {
            myRoom = MyRoom(locationKey: campus.valueText, locationLabel: campus.label, room: String(room.prefix(80)))
        } else {
            myRoom = nil
        }
        LocalSettings.myRoom = myRoom
    }

    func setSayAmounts(_ on: Bool) {
        sayAmounts = on
        LocalSettings.sayAmounts = on
    }

    func setHelpOnPhoneFirst(_ on: Bool) {
        helpOnPhoneFirst = on
        LocalSettings.helpOnPhoneFirst = on
    }

    func webLink(_ path: String?) -> URL? {
        LocalSettings.serverAddress?.webLink(path)
    }
}

extension AppModel {
    /// Pictures only (this branch is never merged): the operations chief's screens, from made-up data.
    static func picture() -> AppModel {
        let model = AppModel()
        model.me = Me(name: "Demo Operations Chief", roleLabel: "Chief Operations Officer", district: "Demo ISD", signedIn: false, email: nil, person: "x", persona: "wo_chief", privateCopy: true)
        model.areas = AppArea.list(try! JSONValue.parse(Data(#"""
[{"area": "Board and Governance", "screens": [{"stack": "governance", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "governance", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "governance", "screen": "Command center", "title": "Governance command center", "symbol": "building.columns"}, {"stack": "governance", "screen": "Workspace", "title": "Workspace", "symbol": "rectangle.stack.person.crop"}, {"stack": "governance", "screen": "Meeting briefing", "title": "Meeting briefing", "symbol": "doc.text.magnifyingglass"}, {"stack": "governance", "screen": "Agendas", "title": "Agendas", "symbol": "list.bullet.rectangle"}, {"stack": "governance", "screen": "Meetings", "title": "Meetings", "symbol": "person.3.sequence"}, {"stack": "governance", "screen": "Directives", "title": "Directives and decisions", "symbol": "arrow.turn.down.right"}, {"stack": "governance", "screen": "Policies", "title": "Policies", "symbol": "books.vertical"}, {"stack": "governance", "screen": "Recordings", "title": "Recordings and transcripts", "symbol": "video"}, {"stack": "governance", "screen": "Closed sessions", "title": "Closed sessions", "symbol": "lock.doc"}, {"stack": "governance", "screen": "Packets", "title": "Board packets", "symbol": "doc.on.doc"}, {"stack": "governance", "screen": "Trustee questions", "title": "Trustee questions", "symbol": "questionmark.bubble"}, {"stack": "governance", "screen": "Training", "title": "Trustee training", "symbol": "graduationcap"}, {"stack": "governance", "screen": "Public page", "title": "Public page", "symbol": "globe"}, {"stack": "governance", "screen": "Law changes", "title": "Changes in law", "symbol": "scroll"}, {"stack": "governance", "screen": "Policy audit", "title": "Policy audit", "symbol": "checklist"}, {"stack": "governance", "screen": "Calendar", "title": "Governance calendar", "symbol": "calendar"}]}, {"area": "Elevate", "screens": [{"stack": "elevate", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "elevate", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "elevate", "screen": "Overview", "title": "Elevate overview", "symbol": "rectangle.3.group"}, {"stack": "elevate", "screen": "Command center", "title": "Command center", "symbol": "person.3.sequence"}, {"stack": "elevate", "screen": "Visits", "title": "Visits", "symbol": "eye"}, {"stack": "elevate", "screen": "Calendar", "title": "Appraisal calendar", "symbol": "calendar"}, {"stack": "elevate", "screen": "Growth plan", "title": "Growth plan", "symbol": "leaf"}, {"stack": "elevate", "screen": "Resources", "title": "Learning resources", "symbol": "books.vertical"}, {"stack": "elevate", "screen": "Student growth", "title": "Student growth measures", "symbol": "chart.line.uptrend.xyaxis"}, {"stack": "elevate", "screen": "Calibration", "title": "Calibration", "symbol": "scope"}, {"stack": "elevate", "screen": "Instruction", "title": "Instruction", "symbol": "graduationcap"}, {"stack": "elevate", "screen": "Frameworks", "title": "Frameworks", "symbol": "square.stack.3d.up"}, {"stack": "elevate", "screen": "Assignments", "title": "Assignments", "symbol": "person.2.badge.gearshape"}, {"stack": "elevate", "screen": "Incentive allotment", "title": "Incentive allotment", "symbol": "rosette"}, {"stack": "elevate", "screen": "Reports", "title": "Reports", "symbol": "doc.text.magnifyingglass"}, {"stack": "elevate", "screen": "Rules", "title": "What the rules ask", "symbol": "books.vertical.fill"}]}, {"area": "Employee", "screens": [{"stack": "campus", "screen": "My day", "title": "My day", "symbol": "sun.horizon"}, {"stack": "campus", "screen": "My HR", "title": "My HR", "symbol": "person.text.rectangle"}, {"stack": "campus", "screen": "Absences", "title": "Absences", "symbol": "calendar.badge.minus"}, {"stack": "campus", "screen": "Subs", "title": "Sub jobs to fill", "symbol": "person.badge.clock"}, {"stack": "campus", "screen": "Staff", "title": "Campus staff", "symbol": "person.3"}, {"stack": "campus", "screen": "Access", "title": "Campus access", "symbol": "key"}, {"stack": "campus", "screen": "Sub jobs", "title": "Sub jobs", "symbol": "calendar"}, {"stack": "campus", "screen": "My schedule", "title": "My schedule", "symbol": "calendar.badge.clock"}, {"stack": "campus", "screen": "My profile", "title": "My profile", "symbol": "person.crop.circle"}, {"stack": "campus", "screen": "My team", "title": "My team", "symbol": "person.2.badge.gearshape"}]}, {"area": "Energy", "screens": [{"stack": "energy", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "energy", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "energy", "screen": "Command center", "title": "Energy command center", "symbol": "bolt.circle"}, {"stack": "energy", "screen": "Equipment", "title": "Equipment", "symbol": "fan"}, {"stack": "energy", "screen": "Accounts and meters", "title": "Accounts and meters", "symbol": "gauge.with.dots.needle.50percent"}, {"stack": "energy", "screen": "Bills", "title": "Utility bills", "symbol": "doc.text.magnifyingglass"}, {"stack": "energy", "screen": "Budget and forecast", "title": "Budget and forecast", "symbol": "chart.line.uptrend.xyaxis"}]}, {"area": "Facility Rentals", "screens": [{"stack": "facility_rentals", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "facility_rentals", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "facility_rentals", "screen": "Game tickets", "title": "Game tickets", "symbol": "ticket"}, {"stack": "facility_rentals", "screen": "Overview", "title": "Rentals overview", "symbol": "chart.bar.doc.horizontal"}, {"stack": "facility_rentals", "screen": "Requests", "title": "Booking requests", "symbol": "tray.full"}, {"stack": "facility_rentals", "screen": "Calendar", "title": "Rentals calendar", "symbol": "calendar"}, {"stack": "facility_rentals", "screen": "Payments", "title": "Rental payments", "symbol": "banknote"}, {"stack": "facility_rentals", "screen": "Organizations", "title": "Renter organizations", "symbol": "person.3"}, {"stack": "facility_rentals", "screen": "Venues", "title": "Venues and rates", "symbol": "building.2"}, {"stack": "facility_rentals", "screen": "Blackouts", "title": "Blackout dates", "symbol": "calendar.badge.minus"}, {"stack": "facility_rentals", "screen": "Book a venue", "title": "Book a venue", "symbol": "calendar.badge.plus"}, {"stack": "facility_rentals", "screen": "My bookings", "title": "My bookings", "symbol": "list.bullet.clipboard"}]}, {"area": "Maintenance", "screens": [{"stack": "work_orders", "screen": "Cleanliness", "title": "Cleanliness", "symbol": "sparkles"}, {"stack": "work_orders", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "work_orders", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "work_orders", "screen": "Overview", "title": "Overview", "symbol": "gauge.with.dots.needle.33percent"}, {"stack": "work_orders", "screen": "Assets and PM", "title": "Assets and PM", "symbol": "shippingbox"}, {"stack": "work_orders", "screen": "Inspections", "title": "Inspections", "symbol": "checklist"}, {"stack": "work_orders", "screen": "Campus health", "title": "Campus health", "symbol": "building.2"}, {"stack": "work_orders", "screen": "Parts", "title": "Parts", "symbol": "wrench.and.screwdriver"}]}, {"area": "Planning and Funding", "screens": [{"stack": "planning_funding", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "planning_funding", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "planning_funding", "screen": "Overview", "title": "Planning overview", "symbol": "chart.bar.doc.horizontal"}, {"stack": "planning_funding", "screen": "Plans", "title": "Plans", "symbol": "list.bullet.clipboard"}, {"stack": "planning_funding", "screen": "Funding", "title": "Funding", "symbol": "dollarsign.circle"}, {"stack": "planning_funding", "screen": "Progress", "title": "Progress", "symbol": "chart.line.uptrend.xyaxis"}, {"stack": "planning_funding", "screen": "Reviews", "title": "Reviews", "symbol": "checklist"}, {"stack": "planning_funding", "screen": "Committees", "title": "Committees", "symbol": "person.3"}, {"stack": "planning_funding", "screen": "What the law asks", "title": "What the law asks", "symbol": "building.columns"}, {"stack": "planning_funding", "screen": "Compliance", "title": "Grant compliance", "symbol": "checkmark.seal"}, {"stack": "planning_funding", "screen": "Grants", "title": "Grants", "symbol": "doc.text"}, {"stack": "planning_funding", "screen": "Evidence", "title": "Evidence", "symbol": "tray.full"}, {"stack": "planning_funding", "screen": "Requirement library", "title": "Requirement library", "symbol": "books.vertical"}, {"stack": "planning_funding", "screen": "Priorities", "title": "Priorities", "symbol": "flag"}]}, {"area": "Projects", "screens": [{"stack": "projects", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "projects", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "projects", "screen": "Overview", "title": "Bond program", "symbol": "chart.pie"}, {"stack": "projects", "screen": "Projects", "title": "Projects", "symbol": "building.2"}, {"stack": "projects", "screen": "Change orders", "title": "Change orders", "symbol": "plusminus.circle"}, {"stack": "projects", "screen": "Pay applications", "title": "Pay applications", "symbol": "dollarsign.square"}, {"stack": "projects", "screen": "RFIs and submittals", "title": "RFIs and submittals", "symbol": "questionmark.bubble"}, {"stack": "projects", "screen": "Board report", "title": "Board report", "symbol": "doc.text"}, {"stack": "projects", "screen": "Funding", "title": "Funding", "symbol": "banknote"}]}, {"area": "Safety and Security", "screens": [{"stack": "safety", "screen": "Today", "title": "Safety today", "symbol": "shield.lefthalf.filled"}, {"stack": "safety", "screen": "Doors", "title": "Door inspection", "symbol": "door.left.hand.closed"}, {"stack": "safety", "screen": "Report a problem", "title": "Report a door or lock", "symbol": "lock.trianglebadge.exclamationmark"}, {"stack": "safety", "screen": "Setup", "title": "Safety setup", "symbol": "checklist"}, {"stack": "safety", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "safety", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "safety", "screen": "Calendar", "title": "Safety calendar", "symbol": "calendar"}, {"stack": "safety", "screen": "Drills", "title": "Drills", "symbol": "figure.walk.motion"}, {"stack": "safety", "screen": "Plans", "title": "Emergency plans", "symbol": "doc.text"}, {"stack": "safety", "screen": "Committee", "title": "Safety committee", "symbol": "person.3"}, {"stack": "safety", "screen": "Audits and findings", "title": "Audits and findings", "symbol": "checklist.checked"}, {"stack": "safety", "screen": "People", "title": "Officers and training", "symbol": "person.badge.shield.checkmark"}, {"stack": "safety", "screen": "Equipment", "title": "Safety equipment", "symbol": "flashlight.on.fill"}, {"stack": "safety", "screen": "Threat teams", "title": "Threat teams", "symbol": "person.2.circle"}, {"stack": "safety", "screen": "Events", "title": "Events", "symbol": "sportscourt"}, {"stack": "safety", "screen": "Incidents", "title": "Incidents", "symbol": "exclamationmark.bubble"}, {"stack": "safety", "screen": "Evidence", "title": "Evidence and reports", "symbol": "folder"}, {"stack": "safety", "screen": "What the rules ask", "title": "What the rules ask", "symbol": "book.closed"}]}, {"area": "Transportation", "screens": [{"stack": "transportation", "screen": "Import", "title": "Bulk import", "symbol": "square.and.arrow.down.on.square"}, {"stack": "transportation", "screen": "Settings", "title": "Settings", "symbol": "gearshape"}, {"stack": "transportation", "screen": "Overview", "title": "Transportation overview", "symbol": "bus.fill"}, {"stack": "transportation", "screen": "Riders", "title": "Riders", "symbol": "person.2"}, {"stack": "transportation", "screen": "Stops and routes", "title": "Stops and routes", "symbol": "point.topleft.down.to.point.bottomright.curvepath"}, {"stack": "transportation", "screen": "Map", "title": "Transportation map", "symbol": "map"}, {"stack": "transportation", "screen": "Drivers", "title": "Drivers", "symbol": "person.crop.rectangle.stack"}, {"stack": "transportation", "screen": "Fleet", "title": "Fleet", "symbol": "bus.doubledecker"}, {"stack": "transportation", "screen": "Trips", "title": "Trips", "symbol": "figure.walk.motion"}, {"stack": "transportation", "screen": "Special transportation", "title": "Special transportation", "symbol": "figure.roll"}, {"stack": "transportation", "screen": "Incidents", "title": "Bus incidents", "symbol": "exclamationmark.bubble"}, {"stack": "transportation", "screen": "What the rules ask", "title": "What the rules ask", "symbol": "books.vertical"}]}]
"""#.utf8)))
        model.demoPeople = DemoPerson.list(from: try! JSONValue.parse(Data(#"""
[{"key": "supt_business_office", "name": "Superintendent", "title": ""}, {"key": "bo_finance_chief", "name": "Chief Financial Officer", "title": ""}, {"key": "wo_chief", "name": "Chief Operations Officer", "title": ""}, {"key": "hr_chief", "name": "Chief Human Resources Officer", "title": ""}, {"key": "it_chief", "name": "Chief Technology Officer", "title": ""}, {"key": "learning_cao", "name": "Chief Academic Officer", "title": ""}, {"key": "campus_principal", "name": "Principal, Riverbend Elementary", "title": ""}, {"key": "campus_ap", "name": "Assistant Principal, Riverbend Elementary", "title": ""}, {"key": "campus_teacher", "name": "Teacher, Grade 3", "title": ""}, {"key": "elevate_coach", "name": "Instructional Coach", "title": ""}, {"key": "campus_counselor", "name": "Counselor, Riverbend Elementary", "title": ""}, {"key": "campus_secretary", "name": "Administrative Assistant, Riverbend Elementary", "title": ""}, {"key": "campus_attendance", "name": "Attendance Clerk, Riverbend Elementary", "title": ""}, {"key": "campus_custodian", "name": "Lead Custodian", "title": ""}, {"key": "hr_hourly", "name": "Instructional Aide", "title": ""}, {"key": "campus_sub", "name": "Substitute", "title": ""}, {"key": "hr_hiring_manager", "name": "Principal, Founders High", "title": ""}, {"key": "wo_director", "name": "Director of Maintenance", "title": ""}, {"key": "wo_supervisor", "name": "Custodial Supervisor", "title": ""}, {"key": "wo_tech", "name": "HVAC Technician", "title": ""}, {"key": "fr_director", "name": "Director of Facility Rentals", "title": ""}, {"key": "fr_coordinator", "name": "Rentals Coordinator", "title": ""}, {"key": "pm_director", "name": "Director of Construction", "title": ""}, {"key": "pm_manager", "name": "Project Manager", "title": ""}, {"key": "energy_manager", "name": "Energy Manager", "title": ""}, {"key": "energy_specialist", "name": "Energy Specialist", "title": ""}, {"key": "transportation_director", "name": "Director of Transportation", "title": ""}, {"key": "transportation_specialist", "name": "Routing Specialist", "title": ""}, {"key": "transportation_driver", "name": "Bus Driver", "title": ""}, {"key": "safety_director", "name": "Director of Safety and Security", "title": ""}, {"key": "safety_specialist", "name": "Safety Specialist", "title": ""}, {"key": "pur_manager", "name": "Purchasing Manager", "title": ""}, {"key": "pur_buyer", "name": "Buyer", "title": ""}, {"key": "bo_ap_manager", "name": "Accounts Payable Manager", "title": ""}, {"key": "bo_ap_clerk", "name": "AP Clerk", "title": ""}, {"key": "pay_director", "name": "Director of Payroll", "title": ""}, {"key": "pay_manager", "name": "Payroll Manager", "title": ""}, {"key": "pay_specialist", "name": "Payroll Specialist", "title": ""}, {"key": "planning_director", "name": "Director of Planning and Accountability", "title": ""}, {"key": "planning_specialist", "name": "Planning Specialist", "title": ""}, {"key": "planning_federal", "name": "Director of Federal Programs", "title": ""}, {"key": "hr_director", "name": "Director of Human Resources", "title": ""}, {"key": "hr_specialist", "name": "HR Specialist", "title": ""}, {"key": "hr_clerk", "name": "HR Clerk", "title": ""}, {"key": "student_records_director", "name": "Director of Student Services", "title": ""}, {"key": "elevate_director", "name": "Director of Educator Effectiveness", "title": ""}, {"key": "elevate_specialist", "name": "Appraisal Specialist", "title": ""}, {"key": "it_director", "name": "Director of Technology", "title": ""}, {"key": "it_network", "name": "Network Technician", "title": ""}, {"key": "it_tech", "name": "Field Technician", "title": ""}, {"key": "it_helpdesk", "name": "Help Desk Clerk", "title": ""}, {"key": "it_purchaser", "name": "Technology Purchasing Specialist", "title": ""}, {"key": "board_secretary", "name": "Board Secretary", "title": ""}, {"key": "board_specialist", "name": "Board Services Specialist", "title": ""}, {"key": "student_records_counsel", "name": "General Counsel", "title": ""}, {"key": "pio", "name": "Public Information Officer", "title": ""}, {"key": "records_specialist", "name": "Records Specialist", "title": ""}, {"key": "comm_director", "name": "Director of Communications", "title": ""}, {"key": "comm_specialist", "name": "Communications Specialist", "title": ""}]
"""#.utf8)))
        model.phase = .ready
        model.settingsOpen = CommandLine.arguments.contains("-settings")
        return model
    }
}
