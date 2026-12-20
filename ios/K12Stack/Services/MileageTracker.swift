import CoreLocation
import Foundation
import K12StackCore
import Observation
import UserNotifications

/// Measures work driving while the person has mileage tracking on, and asks them to approve each day's miles.
/// Also hands a reading to the app while the person shares their location with their supervisors (Core 0232); the
/// app decides whether to send it (LocationSharePolicy), so this file still never talks to the server.
///
/// Off until the person turns it on in Settings. It never talks to the server: the only thing that leaves the phone
/// is a day's date, miles and description, and only when the person approves that day on the card (AppModel).
/// The phone wakes for a large move (significant location changes), measures the drive with GPS while it moves, and
/// lets the system pause GPS once it is parked. Readings are used to grow the open trip and are then thrown away.
@MainActor
@Observable
final class MileageTracker: NSObject {
    static let shared = MileageTracker()

    private(set) var state: MileageState
    private(set) var authorization: CLAuthorizationStatus
    private(set) var notificationsAllowed: Bool?
    /// A day the person opened from its reminder, waiting for the app to show it.
    var openedDay: String?
    /// Called with the newest reading while the person shares their location. Set by the app (AppModel).
    var onReading: (@MainActor (GeoPoint) -> Void)?
    /// "Use where I am now" is waiting for a reading.
    private(set) var locating: MileagePlace.Kind?
    private(set) var problem: String?

    private let manager = CLLocationManager()
    private let notifications = UNUserNotificationCenter.current()
    private var gpsOn = false
    /// While CarPlay is connected: whether the vehicle is moving, for the CarPlay screens (Texas Transportation Code
    /// 545.425). Only the speed is handed on; nothing is kept, and nothing goes to the server.
    var onMotion: (@MainActor (MotionSample) -> Void)?
    private var motionTask: Task<Void, Never>?
    private var motionSession: CLServiceSession?

    override init() {
        state = MileageStore.load()
        authorization = .notDetermined
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 50
        manager.pausesLocationUpdatesAutomatically = true
        authorization = manager.authorizationStatus
        notifications.delegate = self
    }

    // MARK: What the screens read

    var enabled: Bool { state.enabled }
    /// The person shares where the phone is with their supervisors, in work hours.
    var sharing: Bool { state.sharing }
    var home: MileagePlace? { state.place(.home) }
    /// Location is watched for mileage, for sharing, or both.
    private var watching: Bool { state.enabled || state.sharing }
    var places: [MileagePlace] { state.places }
    var isDriving: Bool { state.builder.isDriving }

    var mayRunInBackground: Bool { authorization == .authorizedAlways }
    var mayLocate: Bool { authorization == .authorizedAlways || authorization == .authorizedWhenInUse }

    /// What the person should know about the phone's permission, or nil when all is well.
    var permissionNote: String? {
        switch authorization {
        case .notDetermined: return "The phone will ask to use your location when you turn tracking on."
        case .denied, .restricted: return "Location is off for K12 Stack. Turn it on in the Settings app under K12 Stack, Location, Always."
        case .authorizedWhenInUse: return "Location is set to While Using the App, so driving is measured only while K12 Stack is open. Choose Always in the Settings app to measure it all day."
        default: return nil
        }
    }

    func day(_ day: String) -> MileageDay? { state.days.first { $0.day == day } }

    /// Days with trips that are waiting on the person, oldest first. Today counts once its reminder time has passed.
    func due(now: Date = Date()) -> [MileageDay] {
        let today = MileageMath.day(now)
        let minutes = Calendar.current.component(.hour, from: now) * 60 + Calendar.current.component(.minute, from: now)
        return MileageReview.waiting(state.days).filter { $0.day < today || minutes >= state.reminderMinutes }
    }

    var waiting: [MileageDay] { MileageReview.waiting(state.days) }

    var recentlyApproved: [MileageDay] {
        state.days.filter { $0.status == .approved }.sorted { $0.day > $1.day }
    }

    // MARK: Turning it on and off

    /// Starts again after the app was opened, or relaunched in the background by a large move.
    func resume() {
        guard watching else { return }
        authorization = manager.authorizationStatus
        startWatching()
        settle(now: Date())
        // A fresh position when the app opens, so the map is not hours behind.
        if state.sharing, mayLocate { manager.requestLocation() }
    }

    func turnOn() async {
        problem = nil
        state.enabled = true
        save()
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        default: break
        }
        startWatching()
        notificationsAllowed = (try? await notifications.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Stops measuring. Trips already recorded stay until they are approved or cleared.
    func turnOff() {
        if let trip = state.builder.finish(places: state.places) { record(trip) }
        state.enabled = false
        stopWatching()
        startWatching()
        save()
    }

    /// Starts or stops handing readings to the app for sharing. The server holds the person's choice; the app calls
    /// this once the server has taken it.
    func setSharing(_ on: Bool) {
        state.sharing = on
        save()
        stopWatching()
        guard on else {
            startWatching()
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        default: break
        }
        startWatching()
        if mayLocate { manager.requestLocation() }
    }

    /// Everything mileage kept on this phone is deleted, and tracking is off.
    func deleteEverything() {
        stopWatching()
        for day in state.days { cancelReminder(day.day) }
        state = MileageState()
        MileageStore.erase()
    }

    private func startWatching() {
        guard watching, mayLocate else { return }
        // Large moves only, about every 500 meters, is enough for sharing. GPS runs only to measure a drive.
        if CLLocationManager.significantLocationChangeMonitoringAvailable() {
            manager.startMonitoringSignificantLocationChanges()
        }
        startGPS()
    }

    private func startGPS() {
        guard state.enabled, mayLocate, !gpsOn else { return }
        // Allowed in the background by the location background mode. The blue pill shows while it measures.
        manager.allowsBackgroundLocationUpdates = mayRunInBackground
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        gpsOn = true
    }

    private func stopWatching() {
        manager.stopUpdatingLocation()
        manager.stopMonitoringSignificantLocationChanges()
        gpsOn = false
    }

    // MARK: CarPlay

    /// Starts or stops reading how fast the phone moves, while CarPlay is connected. Uses the location permission the
    /// person already gave; without it every reading says "not known", which CarPlay treats as moving.
    func watchMotionForCarPlay(_ on: Bool) {
        motionTask?.cancel()
        motionTask = nil
        motionSession?.invalidate()
        motionSession = nil
        guard on else { return }
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        motionSession = CLServiceSession(authorization: .whenInUse)
        motionTask = Task { @MainActor [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.automotiveNavigation) {
                    if Task.isCancelled { return }
                    let speed: Double? = update.location.map { $0.speed }
                    let sample = MotionSample(speed: speed, stationary: update.stationary, at: Date())
                    self?.onMotion?(sample)
                }
            } catch {
                self?.onMotion?(MotionSample(speed: nil, at: Date()))
            }
        }
    }

    // MARK: Home, base and the reminder

    func useCurrentLocation(for kind: MileagePlace.Kind) {
        problem = nil
        guard mayLocate else {
            if manager.authorizationStatus == .notDetermined {
                locating = kind
                manager.requestWhenInUseAuthorization()
            } else {
                problem = permissionNote
            }
            return
        }
        locating = kind
        manager.requestLocation()
    }

    func clearPlace(_ kind: MileagePlace.Kind) {
        state.places.removeAll { $0.kind == kind }
        save()
    }

    func setReminder(minutes: Int) {
        state.reminderMinutes = max(0, min(23 * 60 + 59, minutes))
        save()
        for day in waiting { schedule(day) }
    }

    // MARK: The day's decision

    func setLeftOut(_ leftOut: Bool, trip: Trip.ID, day: String) {
        guard let d = state.days.firstIndex(where: { $0.day == day }),
              let t = state.days[d].trips.firstIndex(where: { $0.id == trip }) else { return }
        state.days[d].trips[t].leftOut = leftOut
        save()
    }

    /// The server took the day's miles.
    func approved(_ day: String, miles: Double, report: String?) {
        guard let d = state.days.firstIndex(where: { $0.day == day }) else { return }
        state.days[d].status = .approved
        state.days[d].sentMiles = miles
        state.days[d].report = report
        save()
        cancelReminder(day)
    }

    /// The person declined the day: its trips are deleted from the phone and nothing is sent.
    func clear(_ day: String) {
        state.days.removeAll { $0.day == day }
        save()
        cancelReminder(day)
    }

    // MARK: Readings

    private func take(_ points: [GeoPoint]) {
        if let kind = locating, let best = points.filter({ $0.accuracy >= 0 }).min(by: { $0.accuracy < $1.accuracy }) {
            locating = nil
            if best.accuracy > 100 {
                problem = "The phone could not tell where you are closely enough. Try again outside or near a window."
            } else {
                state.places.removeAll { $0.kind == kind }
                state.places.append(MileagePlace(kind: kind, lat: best.lat, lon: best.lon))
                save()
            }
        }
        if state.sharing, let newest = points.max(by: { $0.at < $1.at }) {
            onReading?(newest)
        }
        guard state.enabled else { return }
        startGPS()
        for point in points {
            if let trip = state.builder.add(point, places: state.places) { record(trip) }
        }
        save()
    }

    /// Ends a trip that has been parked long enough, and drops days that are long settled.
    private func settle(now: Date) {
        if let trip = state.builder.idle(now: now, places: state.places) { record(trip) }
        if let cutoff = Calendar.current.date(byAdding: .day, value: -MileageState.keepDays, to: now) {
            let oldest = MileageMath.day(cutoff)
            state.days.removeAll { $0.status == .approved && $0.day < oldest }
        }
        save()
    }

    private func record(_ trip: Trip) {
        let day = MileageMath.day(trip.start)
        if let d = state.days.firstIndex(where: { $0.day == day }) {
            state.days[d].trips.append(trip)
            // A day approved earlier is asked about again: approving replaces what was sent.
            state.days[d].status = .open
        } else {
            state.days.append(MileageDay(day: day, trips: [trip]))
        }
        if let open = state.days.first(where: { $0.day == day }) { schedule(open) }
    }

    private func save() {
        MileageStore.save(state)
    }

    // MARK: Reminders

    /// One reminder a day, at the person's time, or a little after the last trip when that is later.
    /// It says how many trips and miles, never where.
    private func schedule(_ day: MileageDay) {
        guard let midnight = MileageMath.date(day.day),
              let due = Calendar.current.date(byAdding: .minute, value: state.reminderMinutes, to: midnight) else { return }
        let at = max(due, Date().addingTimeInterval(30 * 60))
        let content = UNMutableNotificationContent()
        content.title = "Approve your mileage"
        content.body = "\(day.trips.count == 1 ? "1 trip" : "\(day.trips.count) trips"), \(MileageMath.milesText(day.trackedMiles)) miles tracked \(day.day == MileageMath.day(Date()) ? "today" : "on \(MileageMath.dayTitle(day.day))"). Open K12 Stack to approve or clear them."
        content.sound = .default
        content.userInfo = ["day": day.day]
        content.threadIdentifier = "mileage"
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: at)
        let request = UNNotificationRequest(identifier: "mileage-\(day.day)", content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
        notifications.add(request) { _ in }
    }

    private func cancelReminder(_ day: String) {
        notifications.removePendingNotificationRequests(withIdentifiers: ["mileage-\(day)"])
        notifications.removeDeliveredNotifications(withIdentifiers: ["mileage-\(day)"])
    }

    private func changed(_ status: CLAuthorizationStatus) {
        authorization = status
        if status == .authorizedWhenInUse, watching {
            manager.requestAlwaysAuthorization()
        }
        if let kind = locating, mayLocate {
            locating = kind
            manager.requestLocation()
        }
        if watching { startWatching() }
    }

    private func failed(_ message: String) {
        if locating != nil {
            locating = nil
            problem = message
        }
    }
}

extension MileageTracker: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let points = locations.map { location in
            GeoPoint(lat: location.coordinate.latitude, lon: location.coordinate.longitude, at: location.timestamp,
                     accuracy: location.horizontalAccuracy, speed: location.speed)
        }
        Task { @MainActor in self.take(points) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) {
        let message = "The phone could not find your location just now. Try again in a moment."
        Task { @MainActor in self.failed(message) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.changed(status) }
    }

    /// The system stopped GPS because the phone is parked. The open trip ends, and the next large move starts GPS again.
    nonisolated func locationManagerDidPauseLocationUpdates(_ manager: CLLocationManager) {
        Task { @MainActor in
            self.gpsOn = false
            self.settle(now: Date().addingTimeInterval(TripBuilder.stoppedAfter))
        }
    }
}

extension MileageTracker: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        if content.threadIdentifier == "approvals" {
            let item = content.userInfo[ApprovalAlerts.itemKey] as? String
            if response.actionIdentifier == ApprovalAlerts.approveAction, let item {
                // Only reached once the phone is unlocked (the action asks for Face ID, Touch ID or the passcode).
                await ApprovalNotifier.approve(itemID: item)
            } else if response.actionIdentifier != UNNotificationDismissActionIdentifier {
                await MainActor.run {
                    OpeningGate.cameForSomething = true
                    ApprovalNotifier.review(item)
                }
            }
            return
        }
        if content.threadIdentifier == ReleaseReminder.thread {
            guard response.actionIdentifier != UNNotificationDismissActionIdentifier,
                  let link = ReleaseReminder.link(content.userInfo) else { return }
            await MainActor.run {
                OpeningGate.cameForSomething = true
                ReleaseReminder.open(link)
            }
            return
        }
        let day = content.userInfo["day"] as? String
        await MainActor.run {
            // Opened from a notification: the brand opening gives way at once.
            OpeningGate.cameForSomething = true
            self.openedDay = day
        }
    }
}
