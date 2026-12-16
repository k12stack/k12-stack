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
    /// The person chose to share where the phone is with their supervisors in work hours (Core 0232). Off until
    /// they turn it on. Kept here so the phone keeps sharing after a restart; the server holds the choice itself
    /// and is asked again each time the app opens.
    var sharing = false

    func place(_ kind: MileagePlace.Kind) -> MileagePlace? { places.first { $0.kind == kind } }

    /// Approved days are kept a while so the phone does not ask about them again, then dropped.
    static let keepDays = 45
}

extension MileageState {
    /// Reads a file saved before sharing existed: anything missing keeps its starting value.
    init(from decoder: any Decoder) throws {
        self.init()
        let values = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? enabled
        places = try values.decodeIfPresent([MileagePlace].self, forKey: .places) ?? places
        builder = try values.decodeIfPresent(TripBuilder.self, forKey: .builder) ?? builder
        days = try values.decodeIfPresent([MileageDay].self, forKey: .days) ?? days
        reminderMinutes = try values.decodeIfPresent(Int.self, forKey: .reminderMinutes) ?? reminderMinutes
        sharing = try values.decodeIfPresent(Bool.self, forKey: .sharing) ?? sharing
    }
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
