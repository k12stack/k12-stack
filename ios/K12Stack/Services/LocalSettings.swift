import Foundation
import K12StackCore

/// What this phone remembers that is not a secret: where the district's server is, the person's own room,
/// and whether amounts may be said aloud. No student, staff or money record is ever kept here.
enum LocalSettings {
    private static let addressKey = "k12.server.address"
    private static let roomKey = "k12.my.room"
    private static let amountsKey = "k12.say.amounts"
    /// Where a district's device management puts an app's settings (Apple's managed app configuration).
    private static let managedKey = "com.apple.configuration.managed"

    private static var store: UserDefaults { .standard }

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
        func value(_ name: String) -> String? {
            let found = (Bundle.main.object(forInfoDictionaryKey: name) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (found ?? "").isEmpty ? nil : found
        }
        guard let url = value("K12ServerURL"), let key = value("K12ServerKey") else { return nil }
        return try? ServerAddress(url: url, key: key, web: value("K12WebURL"))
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

    /// Off unless the person turns it on. A budget answer's amounts are on the card either way.
    static var sayAmounts: Bool {
        get { store.bool(forKey: amountsKey) }
        set { store.set(newValue, forKey: amountsKey) }
    }
}
