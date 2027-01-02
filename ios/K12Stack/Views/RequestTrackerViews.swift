import K12StackCore
import SwiftUI

// The top of Home for everyday work: a few things to ask for with one tap, and where each request the person sent stands.
// What shows comes from the server (my_processes, my_app_areas, my_request_tracker), the same as on the website.

extension Route {
    /// The phone's own screen for a request: its ticket, or the list on the website path it came with. Nil when the
    /// person has no such screen, and then the card stands on its own.
    static func request(_ item: RequestTracker.Item, areas: [AppArea]) -> Route? {
        if let ticket = item.ticket { return .myTicket(ticket) }
        if let screen = Dashboard.screen(for: item.path, in: areas) { return .screen(screen) }
        return nil
    }
}

extension RequestTracker.State {
    var color: Color {
        switch self {
        case .open: return .accentColor
        case .you: return .orange
        case .stopped: return .red
        case .done: return .green
        case .closed: return .secondary
        }
    }
}

extension RequestTracker.Mark {
    var color: Color {
        switch self {
        case .done: return .green
        case .now: return .accentColor
        case .stopped: return .red
        case .closed, .ahead: return .secondary
        }
    }
}

// MARK: - Quick actions

/// The things staff ask for most, one tap each. An action the person can't take isn't here at all.
struct QuickActionsSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    private var columns: [GridItem] {
        // One to a line at the largest text sizes, so no words are cut short.
        typeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 150), spacing: 8, alignment: .top)]
    }

    var body: some View {
        let ready = QuickAction.ready(offers: model.offers, areas: model.areas)
        if !ready.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading("Quick actions")
                LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                    ForEach(ready) { item in
                        button(item)
                    }
                }
            }
        }
    }

    @ViewBuilder private func button(_ item: QuickAction.Ready) -> some View {
        switch item.target {
        case let .ask(offer):
            Button {
                Task { await model.open(offer, inMyRoom: item.action == .fixRoom) }
            } label: {
                tile(item.action)
            }
            .buttonStyle(.plain)
            .disabled(model.busy || model.pending != nil)
            .opacity(model.busy || model.pending != nil ? 0.5 : 1)
        case let .show(screen):
            NavigationLink(value: Route.screen(screen)) {
                tile(item.action)
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(_ action: QuickAction) -> some View {
        HStack(spacing: 10) {
            Image(systemName: action.symbol)
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(LocalizedStringKey(action.words))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .contentShape(Rectangle())
        .pane(radius: 18)
    }
}

// MARK: - The requests I sent

/// What someone else has now, and what finished lately. A request waiting on the person is with their to-dos, above.
struct RequestsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let tracker = model.requestTracker {
            RequestGroup(title: "Waiting on someone else", items: tracker.waitingOnOthers)
            RequestGroup(title: "Recently completed", items: tracker.recentlyFinished)
            if let labels = tracker.unavailableWords {
                RequestsNote(text: "These didn't load: \(labels). Pull down to try again.")
            }
        }
        if model.requestsFailed {
            RequestsNote(text: "The requests you sent didn't load. Pull down to try again.")
        }
    }
}

/// A list that didn't load says so, and says what to do.
struct RequestsNote: View {
    let text: LocalizedStringKey

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: "arrow.clockwise")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }
}

/// One group of requests, the first few at once and the rest one tap away. An empty group takes no room.
private struct RequestGroup: View {
    let title: LocalizedStringKey
    let items: [RequestTracker.Item]
    @State private var showsAll = false

    private static let few = 4

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeading(title)
                ForEach(showsAll ? items : Array(items.prefix(Self.few))) { item in
                    RequestCard(item: item)
                }
                if items.count > Self.few {
                    Button {
                        showsAll.toggle()
                    } label: {
                        Text(showsAll ? "Show fewer" : "Show all \(items.count)")
                            .font(.footnote)
                            .frame(minHeight: 44)
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }
}

/// One request: what it is, who has it now, the step it is on, and when it was sent and last changed.
struct RequestCard: View {
    @Environment(AppModel.self) private var model
    let item: RequestTracker.Item

    var body: some View {
        if let route = Route.request(item, areas: model.areas) {
            NavigationLink(value: route) {
                HStack {
                    words
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
                .pane(radius: 18)
            }
            .buttonStyle(.plain)
        } else {
            words
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .pane(radius: 18)
                .accessibilityElement(children: .combine)
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: item.title)
                .font(.body.weight(.semibold))
                .multilineTextAlignment(.leading)
            if !about.isEmpty {
                Text(verbatim: about)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            if item.state != .open {
                RequestStateBadge(state: item.state)
            }
            if !item.stage.isEmpty {
                Text(verbatim: item.stage)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
            }
            // A request that is done says so on its badge. One that stopped shows the step it stopped at.
            if item.state != .done {
                RequestStepper(item: item)
                    .padding(.vertical, 4)
            }
            if item.state == .open, let who = item.who {
                // The steps' own words say this to VoiceOver, so it isn't read twice.
                Label {
                    Text("\(who) has this now.")
                } icon: {
                    Image(systemName: "person.crop.circle")
                }
                .font(.footnote)
                .accessibilityHidden(saysWho)
            }
            RequestDates(item: item)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Whether the steps already name who has it.
    private var saysWho: Bool {
        if case .step? = item.progress { return true }
        return false
    }

    /// "Maintenance · WO-12 · Room 12, Demo Elementary"
    private var about: String {
        [item.kind, item.key, item.detail ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// The day it was sent and the day something last changed.
private struct RequestDates: View {
    @Environment(\.locale) private var locale
    let item: RequestTracker.Item

    var body: some View {
        let sent = item.sentDay(locale: locale)
        let updated = item.updatedDay(locale: locale)
        if sent != nil || updated != nil {
            VStack(alignment: .leading, spacing: 2) {
                if let sent { Text("Sent \(sent)") }
                if let updated { Text("Last update \(updated)") }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }
}

/// The word that goes with the color: "Your turn", "Not approved", "Done" or "Closed".
private struct RequestStateBadge: View {
    let state: RequestTracker.State

    var body: some View {
        Label {
            Text(LocalizedStringKey(state.word))
        } icon: {
            Image(systemName: state.symbol)
                .foregroundStyle(state.color)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(state.color.opacity(0.18), in: Capsule())
        .overlay(Capsule().strokeBorder(state.color.opacity(0.6), lineWidth: 1))
    }
}

// MARK: - The steps

/// The steps of a request in a row: a check on each one done, the one it is on filled in and bold, an x where it stopped.
/// The shape says it as well as the color. At the largest text sizes, and with many steps, they run down the card
/// instead. VoiceOver hears one sentence, not a row of pictures.
struct RequestStepper: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: RequestTracker.Item

    var body: some View {
        if let progress = item.progress {
            Group {
                if typeSize.isAccessibilitySize || item.steps.count > 5 {
                    down
                } else {
                    across
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken(progress))
        }
    }

    private var across: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(Array(item.steps.enumerated()), id: \.offset) { index, name in
                VStack(spacing: 4) {
                    HStack(spacing: 2) {
                        line(shown: index > 0, done: isReached(index))
                        icon(index)
                        line(shown: index < item.steps.count - 1, done: isReached(index + 1))
                    }
                    label(name, index)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var down: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(item.steps.enumerated()), id: \.offset) { index, name in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    icon(index)
                    label(name, index)
                        .multilineTextAlignment(.leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func isReached(_ index: Int) -> Bool {
        index < item.steps.count && item.mark(index) != .ahead
    }

    private func icon(_ index: Int) -> some View {
        let mark = item.mark(index)
        return Image(systemName: mark.symbol)
            .font(.body.weight(mark == .ahead ? .regular : .semibold))
            .foregroundStyle(mark.color)
    }

    private func label(_ name: String, _ index: Int) -> some View {
        let mark = item.mark(index)
        let isHere = mark != .ahead && mark != .done
        return Text(verbatim: name)
            .font(.caption.weight(isHere ? .bold : .regular))
            .foregroundStyle(isHere ? Color.primary : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The line between two steps. The ends keep their room, so every picture sits over its own words.
    private func line(shown: Bool, done: Bool) -> some View {
        Rectangle()
            .fill(done ? Color.green : Color.secondary.opacity(0.4))
            .frame(maxWidth: .infinity)
            .frame(height: 2)
            .opacity(shown ? 1 : 0)
    }

    /// "Step 2 of 4, Assigned. Maintenance office has this now."
    private func spoken(_ progress: RequestTracker.Progress) -> Text {
        let count = item.steps.count
        switch progress {
        case .finished:
            return Text("Every step is done.")
        case let .stopped(number, name):
            return Text("Not approved at step \(number) of \(count), \(name).")
        case let .closed(number, name):
            return Text("Closed at step \(number) of \(count), \(name).")
        case let .step(number, name):
            if item.state == .you {
                return Text("Step \(number) of \(count), \(name). This is waiting on you.")
            }
            if let who = item.who {
                return Text("Step \(number) of \(count), \(name). \(who) has this now.")
            }
            return Text("Step \(number) of \(count), \(name).")
        }
    }
}
