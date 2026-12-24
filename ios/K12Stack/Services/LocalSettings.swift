import Foundation
import K12StackCore

/// What this phone remembers that is not a secret: where the district's server is, the person's own room,
/// and whether amounts may be said aloud. No student, staff or money record is ever kept here.
enum LocalSettings {
    private static let addressKey = "k12.server.address"
    private static let roomKey = "k12.my.room"
    private static let amountsKey = "k12.say.amounts"
    private static let languageKey = "k12.language"
    private static let helpOnPhoneKey = "k12.help.on.phone.first"
    private static let alertedKey = "k12.approvals.alerted"
    private static let schoolKey = "k12.school.seen"
    private static let arrivalKey = "k12.arrival.campuses"
    /// The system's own list of the languages this app should use, read when the app starts.
    private static let appleLanguagesKey = "AppleLanguages"
    /// Where a district's device management puts an app's settings (Apple's managed app configuration).
    private static let managedKey = "com.apple.configuration.managed"

    private static var store: UserDefaults { .standard }

    /// The to-dos the phone has already told the person about (their ids only: a source and an internal number),
    /// so each one gets one notification. Cleared on sign-out.
    static var alertedItems: Set<String> {
        get { Set(store.stringArray(forKey: alertedKey) ?? []) }
        set { store.set(newValue.isEmpty ? nil : Array(newValue.sorted().suffix(300)), forKey: alertedKey) }
    }

    /// When a parent or a student last looked, so the phone can ask whether anything is new since. Only a time: no name,
    /// grade or amount. Nil for staff, and cleared on sign-out.
    static var schoolSeenAt: Date? {
        get { store.object(forKey: schoolKey) as? Date }
        set { store.set(newValue, forKey: schoolKey) }
    }

    /// Which student's sign-in the class work kept on this phone belongs to, as a fingerprint that names no one (0680).
    static var schoolTag: String? {
        get { store.string(forKey: "k12.school.tag") }
        set { store.set(newValue, forKey: "k12.school.tag") }
    }

    /// For "your technician is on site": the campuses of the technician's own open work orders, each with those
    /// work orders' numbers, so an arrival can be told after the phone wakes the app in the background. Only
    /// campus keys and work order numbers: never where the phone has been. Empty when arrival notices are off.
    static var arrivalCampuses: [String: [String]] {
        get { (store.dictionary(forKey: arrivalKey) as? [String: [String]]) ?? [:] }
        set { store.set(newValue.isEmpty ? nil : newValue, forKey: arrivalKey) }
    }

    /// An address the district set for every phone it manages. It wins over one typed in by hand.
    static var managedAddress: ServerAddress? {
        guard let managed = store.dictionary(forKey: managedKey),
              let url = managed["K12ServerURL"] as? String,
              let key = managed["K12ServerKey"] as? String
        else { return nil }
        return try? ServerAddress(url: url, key: key, web: managed["K12WebURL"] as? String)
    }

    /// An address put into the build by whoever built it (the K12_SERVER_* build settings). Empty in the
    /// open-source project, so no address or key is ever committed. One typed in by hand wins over it.
    static var builtInAddress: ServerAddress? {
        builtIn(url: "K12ServerURL", key: "K12ServerKey", web: "K12WebURL")
    }

    /// A second address the build can carry for a separate demo district (the K12_DEMO_SERVER_* build settings),
    /// so a real district's server and the demo can sit side by side. Empty when the demo shares the main server.
    static var builtInDemoAddress: ServerAddress? {
        builtIn(url: "K12DemoServerURL", key: "K12DemoServerKey", web: "K12DemoWebURL")
    }

    /// The places this build can sign in to without typing anything, in the order the setup screen lists them.
    static var choices: [ServerChoice] {
        var list: [ServerChoice] = []
        if let main = builtInAddress { list.append(ServerChoice(id: "main", name: "K12 Stack", address: main)) }
        if let demo = builtInDemoAddress, demo != builtInAddress {
            list.append(ServerChoice(id: "demo", name: "Demo district", address: demo))
        }
        return list
    }

    private static func builtIn(url urlName: String, key keyName: String, web webName: String) -> ServerAddress? {
        func value(_ name: String) -> String? {
            let found = (Bundle.main.object(forInfoDictionaryKey: name) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            // An unset build setting can arrive as its own name, "$(K12_SERVER_URL)".
            guard let found, !found.isEmpty, !found.hasPrefix("$(") else { return nil }
            return found
        }
        guard let url = value(urlName), let key = value(keyName) else { return nil }
        return try? ServerAddress(url: url, key: key, web: value(webName))
    }

    static var serverAddress: ServerAddress? {
        get {
            if let managed = managedAddress { return managed }
            if let data = store.data(forKey: addressKey), let saved = try? JSONDecoder().decode(ServerAddress.self, from: data) {
                return saved
            }
            return builtInAddress
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                store.set(data, forKey: addressKey)
            } else {
                store.removeObject(forKey: addressKey)
            }
        }
    }

    static var myRoom: MyRoom? {
        get {
            guard let data = store.data(forKey: roomKey) else { return nil }
            return try? JSONDecoder().decode(MyRoom.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                store.set(data, forKey: roomKey)
            } else {
                store.removeObject(forKey: roomKey)
            }
        }
    }

    /// The day this visitor's practice district is deleted (0500), so the demo's first screen can offer the way back to it.
    static var practiceUntil: Date? {
        get { (store.object(forKey: "k12.practice.until") as? Date).flatMap { $0 > Date() ? $0 : nil } }
        set { store.set(newValue, forKey: "k12.practice.until") }
    }

    /// Off unless the person turns it on. A budget answer's amounts are on the card either way.
    static var sayAmounts: Bool {
        get { store.bool(forKey: amountsKey) }
        set { store.set(newValue, forKey: amountsKey) }
    }

    /// Which voice "Read it to me" uses: the most natural one installed (the default), the person's Spoken Content
    /// voice from iOS Settings, or one installed voice by its identifier. Kept on this phone only.
    static var readAloudVoice: ReadAloudVoice.Choice {
        get { ReadAloudVoice.Choice(stored: store.string(forKey: "k12.read.aloud.voice")) }
        set { store.set(newValue == .automatic ? nil : newValue.stored, forKey: "k12.read.aloud.voice") }
    }

    /// The language a page is read aloud in, when the person picked one. Nil: as it is written.
    static var readAloudLanguage: AppLanguage? {
        get { store.string(forKey: "k12.read.aloud.language").map { AppLanguage(code: $0) } }
        set { store.set(newValue?.rawValue, forKey: "k12.read.aloud.language") }
    }

    /// Off unless the person turns it on: the Apple Watch may approve what the stack's own checks all pass.
    static var watchApprovals: Bool {
        get { store.bool(forKey: "k12.watch.approvals") }
        set { store.set(newValue, forKey: "k12.watch.approvals") }
    }

    /// On until the person turns it off: Help answers first with Apple Intelligence on this phone.
    static var helpOnPhoneFirst: Bool {
        get { store.object(forKey: helpOnPhoneKey) == nil ? true : store.bool(forKey: helpOnPhoneKey) }
        set { store.set(newValue, forKey: helpOnPhoneKey) }
    }

    /// Whether the person has chosen a language in this app.
    static var languageChosen: Bool { store.string(forKey: languageKey) != nil }

    /// The language the person chose in Settings. Until they choose, the phone's own language decides.
    static var language: AppLanguage {
        get {
            if let saved = store.string(forKey: languageKey) { return AppLanguage(code: saved) }
            return AppLanguage(code: Locale.preferredLanguages.first)
        }
        set {
            store.set(newValue.rawValue, forKey: languageKey)
            // So the parts of the system the app can't reach (alerts, the share sheet) follow it from the next start.
            store.set([newValue.rawValue], forKey: appleLanguagesKey)
        }
    }
}

/// A place this build can sign in to, chosen with one tap.
struct ServerChoice: Identifiable, Equatable {
    let id: String
    let name: String
    let address: ServerAddress
}
