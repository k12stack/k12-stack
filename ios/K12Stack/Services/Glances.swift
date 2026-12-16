import Foundation
import K12StackCore
#if K12_WIDGETS
import ActivityKit
import WidgetKit
#endif

/// Keeps the Home Screen widget and the Lock Screen job in step with what the app last read from the server.
/// The widget gets counts only; the Lock Screen gets the work order number, campus and start time of the
/// technician's own job in progress. Both are cleared when the person signs out.
///
/// In a build without the widget extension (K12_WIDGETS not set) this does nothing.
@MainActor
enum Glances {
    static func update(work: [WorkItem], orders: WorkOrderList?) async {
        #if K12_WIDGETS
        writeGlance(Glance(work: work, orders: orders))
        await follow(JobOnLockScreen.current(in: orders))
        #endif
    }

    static func clear() async {
        #if K12_WIDGETS
        if let file = SharedGroup.glanceFile { try? FileManager.default.removeItem(at: file) }
        WidgetCenter.shared.reloadAllTimelines()
        await follow(nil)
        #endif
    }

    #if K12_WIDGETS
    private static func writeGlance(_ glance: Glance) {
        guard let file = SharedGroup.glanceFile else { return }
        do {
            try glance.encoded().write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            // The widget keeps its last counts and marks them old; nothing else depends on this file.
        }
    }

    /// One Live Activity at most: the job in progress, or none.
    private static func follow(_ job: JobOnLockScreen.Job?) async {
        let running = Activity<JobActivityAttributes>.activities
        for activity in running where activity.attributes.workOrder != job?.id {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        guard let job else { return }
        let state = JobActivityAttributes.ContentState(campus: job.campus, dueAt: job.dueAt)
        if await updateRunning(id: job.id, state: state) { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(attributes: JobActivityAttributes(workOrder: job.id, started: .now),
                                  content: ActivityContent(state: state, staleDate: nil),
                                  pushType: nil)
    }

    /// Updates the running activity for this work order, if there is one. Off the main actor, so the activity
    /// (which is not Sendable) never crosses from one to the other.
    private nonisolated static func updateRunning(id: String, state: JobActivityAttributes.ContentState) async -> Bool {
        for activity in Activity<JobActivityAttributes>.activities where activity.attributes.workOrder == id {
            await activity.update(ActivityContent(state: state, staleDate: nil))
            return true
        }
        return false
    }
    #endif
}
