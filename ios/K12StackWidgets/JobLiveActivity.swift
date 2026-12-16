import ActivityKit
import K12StackCore
import SwiftUI
import WidgetKit

/// A technician's work order in progress: its number, campus and how long since it started. Tapping it opens the
/// work order. Nothing else is shown, because the Lock Screen is seen by anyone holding the phone.
struct JobLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: JobActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: "wrench.and.screwdriver.fill")
                    .font(.title2)
                    .foregroundStyle(WidgetInk.sky)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.workOrder).font(.headline)
                    if let campus = context.state.campus { Text(campus).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(context.attributes.started, style: .timer)
                        .font(.title3.monospacedDigit().weight(.semibold))
                        .multilineTextAlignment(.trailing)
                    Text("on the job").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding()
            .activityBackgroundTint(WidgetInk.navy.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(AppLink.workOrder(context.attributes.workOrder).url)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.workOrder, systemImage: "wrench.and.screwdriver.fill")
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.attributes.started, style: .timer)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let campus = context.state.campus { Text(campus).font(.subheadline).foregroundStyle(.secondary) }
                }
            } compactLeading: {
                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(WidgetInk.sky)
            } compactTrailing: {
                Text(context.attributes.started, style: .timer).monospacedDigit().frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "wrench.and.screwdriver.fill").foregroundStyle(WidgetInk.sky)
            }
            .widgetURL(AppLink.workOrder(context.attributes.workOrder).url)
        }
    }
}
