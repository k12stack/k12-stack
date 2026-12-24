import Foundation

// Every request the person sent, whichever office has it, and where each one stands (my_request_tracker). The website's
// Home reads the same answer. The server decides what is in the list, the order it comes in, and each step's name; this
// file only reads the answer and sorts it into who has to act next. It holds no rule.

/// What the person asked for, and how far each request has gone.
public struct RequestTracker: Sendable, Equatable {
    /// Who the request is with now, or how it ended.
    public enum State: String, Sendable, Equatable, CaseIterable {
        /// Someone else has it.
        case open
        /// The person who sent it has something to do.
        case you
        /// It was turned down.
        case stopped
        case done
        /// It was closed without going through every step.
        case closed

        /// A word this app doesn't know yet reads as open: the request still shows, and nothing says it ended.
        public init(server text: String?) {
            self = State(rawValue: text ?? "") ?? .open
        }

        /// The word beside the color.
        public var word: String {
            switch self {
            case .open: return "Waiting"
            case .you: return "Your turn"
            case .stopped: return "Not approved"
            case .done: return "Done"
            case .closed: return "Closed"
            }
        }

        /// A shape as well as a color.
        public var symbol: String {
            switch self {
            case .open: return "clock"
            case .you: return "arrow.right.circle.fill"
            case .stopped: return "xmark.circle.fill"
            case .done: return "checkmark.circle.fill"
            case .closed: return "minus.circle.fill"
            }
        }

        /// Nobody has a step left on it.
        public var isFinished: Bool {
            switch self {
            case .open, .you: return false
            case .stopped, .done, .closed: return true
            }
        }
    }

    /// How one step is drawn.
    public enum Mark: Sendable, Equatable {
        case done, now, stopped, closed, ahead

        public var symbol: String {
            switch self {
            case .done: return "checkmark.circle.fill"
            case .now: return "circle.inset.filled"
            case .stopped: return "xmark.circle.fill"
            case .closed: return "minus.circle.fill"
            case .ahead: return "circle"
            }
        }
    }

    /// Where the request is among its steps. The number counts from 1, as a person says it.
    public enum Progress: Sendable, Equatable {
        case step(number: Int, name: String)
        case stopped(number: Int, name: String)
        case closed(number: Int, name: String)
        case finished
    }

    public struct Item: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var kind: String
        public var title: String
        public var detail: String?
        public var steps: [String]
        /// The step it is on, counting from 0. The same as the number of steps when every one is done.
        public var at: Int
        public var who: String?
        public var stage: String
        public var state: State
        public var submitted: String?
        public var updated: String?
        public var link: String?
        public var source: String
        public var stack: String

        public var id: String { "\(source)|\(key)" }

        public init?(json: JSONValue) {
            guard let key = json["key"]?.text, !key.isEmpty else { return nil }
            self.key = key
            kind = json["kind"]?.string ?? ""
            title = RequestTracker.filled(json["title"]?.string) ?? RequestTracker.filled(json["kind"]?.string) ?? key
            detail = RequestTracker.filled(json["detail"]?.string)
            let names: [String] = (json["steps"]?.array ?? []).compactMap { $0.string }
            steps = names
            let found = State(server: json["state"]?.string)
            state = found
            // Held inside the list before it becomes a whole number, so no answer can stop the app.
            let raw: Double = json["at"]?.number ?? 0
            at = found == .done ? names.count : Int(min(max(raw, 0), Double(names.count)))
            who = RequestTracker.filled(json["who"]?.string)
            stage = json["stage"]?.string ?? ""
            submitted = RequestTracker.filled(json["submitted"]?.string)
            updated = RequestTracker.filled(json["updated"]?.string)
            link = RequestTracker.filled(json["link"]?.string)
            source = json["source"]?.string ?? ""
            stack = json["stack"]?.string ?? ""
        }

        /// Nil when the server named no steps: there is nothing to draw.
        public var progress: Progress? {
            guard !steps.isEmpty else { return nil }
            let index = min(at, steps.count - 1)
            let name = steps[index]
            switch state {
            case .done: return .finished
            case .stopped: return .stopped(number: index + 1, name: name)
            case .closed: return .closed(number: index + 1, name: name)
            case .open, .you: return at >= steps.count ? .finished : .step(number: index + 1, name: name)
            }
        }

        /// The mark for one step, by its place in the list.
        public func mark(_ index: Int) -> Mark {
            guard let progress else { return .ahead }
            switch progress {
            case .finished: return .done
            case let .step(number, _): return Self.mark(index, current: number - 1, here: .now)
            case let .stopped(number, _): return Self.mark(index, current: number - 1, here: .stopped)
            case let .closed(number, _): return Self.mark(index, current: number - 1, here: .closed)
            }
        }

        private static func mark(_ index: Int, current: Int, here: Mark) -> Mark {
            if index == current { return here }
            return index < current ? .done : .ahead
        }

        /// "Dec 3", the day it was sent, on the phone's own clock.
        public func sentDay(locale: Locale = Locale(identifier: "en_US"), zone: TimeZone = .current) -> String? {
            RequestTracker.day(submitted, locale: locale, zone: zone)
        }

        /// "Dec 4", the day something last changed.
        public func updatedDay(locale: Locale = Locale(identifier: "en_US"), zone: TimeZone = .current) -> String? {
            RequestTracker.day(updated, locale: locale, zone: zone)
        }

        /// The website path without what follows a "?", which is how Dashboard.screen finds the phone's own screen for it.
        public var path: String? {
            guard let link else { return nil }
            return link.split(separator: "?", maxSplits: 1).first.map { String($0) }
        }

        /// The number of an IT ticket the person sent, which has its own screen on the phone.
        public var ticket: String? {
            let parts = key.split(separator: "-", maxSplits: 1)
            guard parts.count == 2, parts[0] == "IT", !parts[1].isEmpty, parts[1].allSatisfy({ $0.isNumber }) else { return nil }
            return key
        }
    }

    /// A list that did not come this time. The rest of the answer still holds.
    public struct Missing: Sendable, Equatable, Identifiable {
        public var source: String
        public var label: String
        public var id: String { source }
    }

    public var allowed: Bool
    public var reason: String?
    /// How many are still open, as the server counts them.
    public var open: Int
    /// How many days a finished request stays in the list.
    public var doneDays: Int
    public var items: [Item]
    public var unavailable: [Missing]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = RequestTracker.filled(json["reason"]?.string)
        let found: [Item] = (json["items"]?.array ?? []).compactMap { Item(json: $0) }
        items = found
        open = json["open"]?.number.map { Int(min(max($0, 0), 1_000_000)) } ?? found.filter { !$0.state.isFinished }.count
        doneDays = json["done_days"]?.number.map { Int(min(max($0, 0), 3650)) } ?? 14
        unavailable = (json["unavailable"]?.array ?? []).compactMap { (row: JSONValue) -> Missing? in
            guard let source = row["source"]?.string else { return nil }
            return Missing(source: source, label: RequestTracker.filled(row["label"]?.string) ?? source)
        }
    }

    // MARK: Who has to act next. Each group keeps the server's order.

    /// Requests waiting on the person who sent them. One already in their to-dos is left out, so nothing shows twice.
    public func needsMe(besides work: [WorkItem] = []) -> [Item] {
        items.filter { item in
            item.state == .you && !work.contains { $0.key == item.key || $0.key.hasSuffix(":" + item.key) }
        }
    }

    /// Requests someone else has.
    public var waitingOnOthers: [Item] { items.filter { $0.state == .open } }

    /// Requests that ended lately, however they ended.
    public var recentlyFinished: [Item] { items.filter { $0.state.isFinished } }

    /// "IT tickets, Trips": the lists that did not come, or nil when all of them did.
    public var unavailableWords: String? {
        unavailable.isEmpty ? nil : unavailable.map { $0.label }.joined(separator: ", ")
    }

    // MARK: Pieces

    static func filled(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// "Dec 3" for a moment or a day the server sent. A day alone stays that day in every time zone.
    static func day(_ text: String?, locale: Locale, zone: TimeZone) -> String? {
        guard let text = filled(text) else { return nil }
        let place = text.count == 10 ? TimeZone(identifier: "UTC") ?? zone : zone
        guard let date = text.count == 10 ? DueStatus.startOfDay(text, in: place) : DueStatus.moment(text) else { return nil }
        let format = DateFormatter()
        format.locale = locale
        format.timeZone = place
        format.setLocalizedDateFormatFromTemplate("MMMd")
        return format.string(from: date)
    }
}

/// The few things staff ask for most, one tap each at the top of Home. Each shows only when the server already offers it
/// to the person (my_processes), or when they already have the screen (my_app_areas).
public enum QuickAction: String, Sendable, CaseIterable, Identifiable {
    case timeOff, fixRoom, techHelp, bus, leaveAndPay

    public var id: String { rawValue }

    public var words: String {
        switch self {
        case .timeOff: return "Request time off or a sub"
        case .fixRoom: return "Fix something in my room"
        case .techHelp: return "Tech help"
        case .bus: return "Ask for a bus or trip"
        case .leaveAndPay: return "See my leave and pay"
        }
    }

    /// The same request in few words, for the chips over the ask bar. Nil when it opens a screen instead.
    public var chip: String? {
        switch self {
        case .timeOff: return "Time off or a sub"
        case .fixRoom: return "Fix something"
        case .techHelp: return "Tech help"
        case .bus: return "Bus or trip"
        case .leaveAndPay: return nil
        }
    }

    public var symbol: String {
        switch self {
        case .timeOff: return "calendar.badge.plus"
        case .fixRoom: return "wrench.and.screwdriver"
        case .techHelp: return "desktopcomputer"
        case .bus: return "bus"
        case .leaveAndPay: return "banknote"
        }
    }

    /// The process it starts. Nil when it opens a screen instead.
    public var process: String? {
        switch self {
        case .timeOff: return "people.absence"
        case .fixRoom: return "facilities.request"
        case .techHelp: return "technology.request"
        case .bus: return "transportation.trip"
        case .leaveAndPay: return nil
        }
    }

    /// Where the person's leave and pay are, best first.
    static let leaveAndPayLinks = ["#/campus/my-hr", "#/hr/my-hr", "#/campus/my-day"]

    public enum Target: Sendable, Equatable {
        case ask(Offer)
        case show(AppArea.Screen)
    }

    /// An action this person may take, and what it opens.
    public struct Ready: Sendable, Equatable, Identifiable {
        public var action: QuickAction
        public var target: Target
        public var id: String { action.rawValue }
    }

    public static func ready(offers: [Offer], areas: [AppArea]) -> [Ready] {
        allCases.compactMap { (action: QuickAction) -> Ready? in
            if let process = action.process {
                guard let offer = offers.first(where: { $0.kind == .process && $0.key == process }) else { return nil }
                return Ready(action: action, target: .ask(offer))
            }
            for link in leaveAndPayLinks {
                if let screen = Dashboard.screen(for: link, in: areas) { return Ready(action: action, target: .show(screen)) }
            }
            return nil
        }
    }
}
