import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// A technician's work order in progress, on the Lock Screen and in the Dynamic Island. Shared by the app, which
/// starts, updates and ends it, and the widget extension, which draws it. It carries the work order number, the
/// campus and when the work started: never the title, a requester's name or a note, because the Lock Screen is
/// seen by anyone holding the phone.
struct JobActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var campus: String?
        var dueAt: Date?
    }

    var workOrder: String
    var started: Date
}
#endif

/// Where the app and the widget share the Home Screen counts.
enum SharedGroup {
    static let identifier = "group.org.k12stack.app"

    /// The counts file, when this build has the shared group (nil in a build without the widget).
    static var glanceFile: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)?
            .appendingPathComponent("glance.json", isDirectory: false)
    }
}
