import Foundation
import K12StackCore

/// What mileage tracking keeps on this phone: whether it is on, home and base, the trip that is open, and each day's
/// trips until the person approves or clears them. No route: a trip is its times, its miles, and whether it began or
/// ended at home or base. Kept in one file in the app's own storage, protected by the phone's passcode, left out of
/// backups, and deleted when tracking is turned off with "Delete my trips", on sign-out, or when the district changes.
struct MileageState: Codable, Equatable {
    /// Off until the person turns it on.
    var enabled = false
    var places: [MileagePlace] = []
    var builder = TripBuilder()
    var days: [MileageDay] = []
    /// When the day's card is due, in minutes after midnight. 5:00 PM until the person changes it.
    var reminderMinutes = 17 * 60

    func place(_ kind: MileagePlace.Kind) -> MileagePlace? { places.first { $0.kind == kind } }

    /// Approved days are kept a while so the phone does not ask about them again, then dropped.
    static let keepDays = 45
}

enum MileageStore {
    private static var file: URL? {
        guard let folder = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        else { return nil }
        return folder.appending(path: "Mileage", directoryHint: .isDirectory).appending(path: "mileage.json")
    }

    static func load() -> MileageState {
        guard let file, let data = try? Data(contentsOf: file), let state = try? JSONDecoder().decode(MileageState.self, from: data)
        else { return MileageState() }
        return state
    }

    static func save(_ state: MileageState) {
        guard let file else { return }
        let folder = file.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(state) else { return }
        // Readable once the phone has been unlocked after starting, so a trip can be saved while it is locked in
        // a pocket. The phone's own data protection, not encryption of the app's own.
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var marked = folder
        try? marked.setResourceValues(values)
    }

    static func erase() {
        guard let file else { return }
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }
}
