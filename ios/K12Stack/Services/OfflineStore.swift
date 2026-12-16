import Foundation
import K12StackCore
import Network

/// Where the offline copy and the waiting changes are kept: two files in the app's own folder, readable only while
/// the phone is unlocked, never in a backup, and removed when the person signs out. See Offline.swift in Core.
enum OfflineStore {
    private static var folder: URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                      appropriateFor: nil, create: true) else { return nil }
        var url = base.appending(path: "offline", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }

    private static func file(_ name: String) -> URL? { folder?.appending(path: name) }

    private static func write(_ data: Data?, to name: String) {
        guard let url = file(name) else { return }
        guard let data else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    private static func read(_ name: String) -> Data? {
        guard let url = file(name) else { return nil }
        return try? Data(contentsOf: url)
    }

    static var pending: [PendingChange] {
        get { Outbox.decoded(read("outbox.json")) }
        set { write(newValue.isEmpty ? nil : Outbox.encoded(newValue), to: "outbox.json") }
    }

    static var copy: OfflineCopy? {
        get { OfflineCopy.decoded(read("copy.json")) }
        set { write(newValue?.encoded, to: "copy.json") }
    }

    /// Signing out or changing servers leaves nothing behind.
    static func forgetAll() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
    }
}

/// Tells the app when the phone gets a signal back, so waiting changes go out without the person doing anything.
@MainActor
final class Connectivity {
    static let shared = Connectivity()
    private let monitor = NWPathMonitor()
    private(set) var online = true
    var onBackOnline: (@MainActor () -> Void)?

    private init() {
        monitor.pathUpdateHandler = { path in
            let up = path.status == .satisfied
            Task { @MainActor in Connectivity.shared.changed(up) }
        }
        monitor.start(queue: DispatchQueue(label: "org.k12stack.app.connectivity"))
    }

    private func changed(_ up: Bool) {
        let cameBack = up && !online
        online = up
        if cameBack { onBackOnline?() }
    }
}
