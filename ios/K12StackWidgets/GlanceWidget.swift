import K12StackCore
import SwiftUI
import WidgetKit

/// Counts only, as the app last wrote them. A tap opens what is waiting; the work order count opens the list.
struct GlanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "org.k12stack.glance", provider: GlanceProvider()) { entry in
            GlanceView(entry: entry)
                .containerBackground(for: .widget) { GlanceBackground() }
        }
        .configurationDisplayName("K12 Stack")
        .description("What's waiting on you and your open work orders.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

struct GlanceEntry: TimelineEntry {
    let date: Date
    /// Nil until the app has been opened and signed in on this phone.
    let glance: Glance?
}

struct GlanceProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlanceEntry {
        GlanceEntry(date: .now, glance: Glance(waiting: 3, openWorkOrders: 2, dueSoon: 1, hasWorkOrders: true, updated: .now))
    }

    func getSnapshot(in context: Context, completion: @escaping (GlanceEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : GlanceEntry(date: .now, glance: Self.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlanceEntry>) -> Void) {
        // The app asks for a new timeline whenever it reads the server. The hourly entry only lets old counts
        // be marked old.
        let now = Date.now
        let glance = Self.read()
        let entries = [GlanceEntry(date: now, glance: glance), GlanceEntry(date: now.addingTimeInterval(3600), glance: glance)]
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(3600))))
    }

    static func read() -> Glance? {
        guard let file = SharedGroup.glanceFile, let data = try? Data(contentsOf: file) else { return nil }
        return Glance.decode(data)
    }
}

struct GlanceView: View {
    let entry: GlanceEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let glance = entry.glance {
                switch family {
                case .accessoryInline:
                    Text(glance.inline)
                case .accessoryCircular:
                    VStack(spacing: 0) {
                        Text("\(glance.waiting)").font(.title2.bold())
                        Text("waiting").font(.caption2)
                    }
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 2) {
                        Text("K12 Stack").font(.headline)
                        Text("\(glance.waiting) waiting on you")
                        if glance.hasWorkOrders { Text(workOrderLine(glance)) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                case .systemMedium:
                    VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Link(destination: AppLink.waiting.url) { Tile(count: glance.waiting, label: "Waiting on you", tint: WidgetInk.blue) }
                        if glance.hasWorkOrders {
                            Link(destination: AppLink.workOrders.url) {
                                Tile(count: glance.openWorkOrders, label: "Open work orders", tint: WidgetInk.sky,
                                     note: glance.dueSoon > 0 ? Text("\(glance.dueSoon) due soon") : nil)
                            }
                        }
                    }
                    footer(glance)
                    }
                default:
                    VStack(alignment: .leading, spacing: 6) {
                        Tile(count: glance.waiting, label: "Waiting on you", tint: WidgetInk.blue)
                        if glance.hasWorkOrders {
                            Text(workOrderLine(glance)).font(.caption).foregroundStyle(.secondary)
                        }
                        footer(glance)
                    }
                }
            } else {
                Text("Open K12 Stack to see what's waiting on you.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .widgetURL(AppLink.waiting.url)
    }

    private func workOrderLine(_ glance: Glance) -> String {
        let open = glance.openWorkOrders == 1 ? String(localized: "1 open work order") : String(localized: "\(glance.openWorkOrders) open work orders")
        return open
    }

    @ViewBuilder private func footer(_ glance: Glance) -> some View {
        if glance.isStale(at: entry.date) {
            Text("As of \(glance.updated, style: .time)").font(.caption2).foregroundStyle(.secondary)
        }
    }
}

private struct Tile: View {
    let count: Int
    let label: LocalizedStringKey
    let tint: Color
    var note: Text?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(count)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(label).font(.caption.weight(.semibold))
            if let note { note.font(.caption2).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The app's glass look, quietly: a soft gradient in the brand's blues.
private struct GlanceBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(colors: scheme == .dark ? [WidgetInk.navy, Color.black] : [Color.white, WidgetInk.sky.opacity(0.18)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}
