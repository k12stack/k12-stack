import Foundation

/// The Dashboard on the phone (Core 0380; the website's app/me/dash.js): the person's goals, and under each its measures.
/// my_measures, my_measure and goals_board answer; the phone computes no number. Which measures show is the person's own
/// choice, kept in Core. A goal or a target is the district's, set by its Director, its chief or the superintendent.
public enum Dashboard {
    /// The word beside a number, so its color never stands alone. It is said about the work, never about the person.
    public enum Standing: String, Sendable, Equatable, CaseIterable {
        case atTarget = "At target"
        case attention = "Needs attention"
        case closer = "Getting closer"
        case notYet = "Not at target yet"
        case better = "Better"
        case caughtUp = "Caught up"

        public var symbol: String {
            switch self {
            case .atTarget, .caughtUp: return "checkmark"
            case .attention: return "exclamationmark"
            case .closer, .better: return "arrow.up"
            case .notYet: return "scope"
            }
        }

        public var good: Bool { self == .atTarget || self == .better || self == .caughtUp }
    }

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var goal: String
        /// Nil for the person's own work; otherwise the department or campus the total is for.
        public var who: String?
        public var mine: Bool
        public var has: Bool
        public var value: String
        public var tone: String
        public var met: Bool?
        public var move: String?
        public var change: String?
        public var target: String?
        public var targetNumber: Double?
        public var progress: Double?
        public var waiting: String?
        public var aim: String?
        public var counts: String
        public var next: String?
        public var link: String?
        public var better: String
        public var kind: String
        public var shown: Bool

        public init?(json: JSONValue) {
            guard let id = json["id"]?.string, let label = json["label"]?.string else { return nil }
            self.id = id
            self.label = label
            goal = json["goal"]?.string ?? ""
            who = json["who"]?.string.map(Dashboard.plain)
            mine = json["scope"]?.string == "me"
            has = json["has"]?.bool ?? true
            value = json["value"]?.text ?? ""
            tone = json["tone"]?.string ?? ""
            met = json["met"]?.bool
            move = json["move"]?.string
            change = json["change"]?.string
            target = json["target"]?.string
            targetNumber = json["target_num"]?.number
            progress = json["progress"]?.number
            waiting = json["waiting"]?.string
            aim = json["aim"]?.string
            counts = json["counts"]?.string ?? ""
            next = json["next"]?.string.map(Dashboard.plain)
            link = json["link"]?.string
            better = json["better"]?.string ?? "none"
            kind = json["kind"]?.string ?? "count"
            shown = json["shown"]?.bool ?? false
        }

        public var standing: Standing? {
            guard has else { return nil }
            if met == true { return .atTarget }
            if tone == "bad" { return .attention }
            if met == false { return move == "better" ? .closer : .notYet }
            if move == "better" { return .better }
            return tone == "ok" ? .caughtUp : nil
        }

        /// "Maintenance", or "Yours".
        public var whose: String { mine ? "Yours" : (who ?? "The district") }
        public var note: String { has ? (change ?? "") : (waiting ?? "") }

        /// Everything the tile shows, for VoiceOver.
        public var spoken: String {
            [label, whose, value, target.map { "Target \($0)" }, standing?.rawValue, note.isEmpty ? nil : note]
                .compactMap { $0 }.joined(separator: ". ")
        }
    }

    public struct Goal: Sendable, Equatable, Identifiable {
        public var key: String
        public var title: String
        public var serves: String?
        public var suggested: Bool
        public var id: String { key }
    }

    public struct Focus: Sendable, Equatable {
        public var id: String
        public var text: String
    }

    public struct Page: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var says: String
        public var privacy: String
        public var focus: Focus?
        public var most: Int
        public var chosen: Bool
        public var items: [Item]
        public var goals: [Goal]
        public var unavailable: [String]
        public var setsGoals: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            says = json["says"]?.string ?? ""
            privacy = json["private"]?.string ?? ""
            if let id = json["focus"]?["id"]?.string, let text = json["focus"]?["text"]?.string {
                focus = Focus(id: id, text: Dashboard.plain(text))
            } else {
                focus = nil
            }
            most = Int(json["max"]?.number ?? 12)
            chosen = json["chosen"]?.bool ?? false
            items = (json["items"]?.array ?? []).compactMap(Item.init(json:))
            goals = (json["goals"]?.array ?? []).compactMap { row in
                guard let key = row["key"]?.string, let title = row["title"]?.string else { return nil }
                return Goal(key: key, title: title, serves: row["serves"]?.string, suggested: row["suggested"]?.bool ?? false)
            }
            unavailable = (json["unavailable"]?.array ?? []).compactMap { $0["label"]?.string }
            setsGoals = json["can_set_goals"]?.bool ?? false
        }

        public var shown: [Item] { items.filter(\.shown) }

        /// The measures that show, under their goals, in the order the person's measures come.
        public var groups: [Group] {
            var order: [String] = []
            for item in shown where !order.contains(item.goal) { order.append(item.goal) }
            return order.map { key in
                Group(goal: goals.first { $0.key == key } ?? Goal(key: key, title: "", serves: nil, suggested: false),
                      items: shown.filter { $0.goal == key })
            }
        }

        /// The person's choice with one measure put on or taken off, for save_my_measures.
        public func choice(toggling id: String) -> [String] {
            let now = shown.map(\.id)
            return now.contains(id) ? now.filter { $0 != id } : now + [id]
        }
    }

    public struct Group: Sendable, Equatable, Identifiable {
        public var goal: Goal
        public var items: [Item]
        public var id: String { goal.key }
    }

    /// Four weeks of a measure. No value: there was nothing to count.
    public struct Point: Sendable, Equatable, Identifiable {
        public var from: String
        public var to: String
        public var value: Double?
        public var says: String
        public var id: String { from }
        /// "Nov 25"
        public var short: String { PlainDay.words(from).components(separatedBy: ",").first ?? from }
    }

    public struct Detail: Sendable, Equatable {
        public var item: Item
        public var points: [Point]
        public var goalTitle: String?
        public var serves: String?
        public var owner: String?
        public var feeds: String?
        public var partly: String?
        public var targetNote: String?
        public var targetBy: String?
        public var published: String?
        public var publishedBasis: String?
        public var publishedURL: URL?
        public var privacy: String

        public init?(json: JSONValue) {
            guard json["allowed"]?.bool == true, let row = json["item"], let item = Item(json: row) else { return nil }
            self.item = item
            points = (json["points"]?.array ?? []).compactMap { row in
                guard let from = row["from"]?.string, let to = row["to"]?.string else { return nil }
                return Point(from: from, to: to, value: row["value"]?.number, says: row["says"]?.text ?? "")
            }
            goalTitle = json["goal"]?["title"]?.string
            serves = json["goal"]?["serves"]?.string
            owner = json["goal"]?["owner"]?.string.map(Dashboard.plain)
            feeds = json["feeds"]?.string
            partly = json["partly"]?.string
            targetNote = json["target_note"]?.string
            targetBy = json["target_by"]?.string.map(Dashboard.plain)
            published = json["published"]?["says"]?.string
            publishedBasis = json["published"]?["basis"]?.string
            publishedURL = json["published"]?["url"]?.string.flatMap(URL.init(string:))
            privacy = json["private"]?.string ?? ""
        }

        /// Bars are drawn only when there are two periods to compare.
        public var drawn: Bool { points.filter { $0.value != nil }.count > 1 }
        /// A count for information has no target line.
        public var targetLine: Double? {
            guard item.better != "none", let target = item.targetNumber, target > 0 else { return nil }
            return target
        }
    }

    public struct BoardMeasure: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var mine: Bool
        public var better: String
        public var kind: String
        public var counts: String
        public var used: Bool
        public var target: Double?
        public var targetSays: String?
        public var note: String?
        public var rule: String?
        public var planSets: Bool
        public var always: Bool

        /// What the row says about its target.
        public var line: String {
            if let targetSays { return "Target \(targetSays)" + (note.map { ". \($0)" } ?? "") }
            if planSets { return "The improvement plan sets the target." }
            if let rule { return rule }
            return better == "none" ? "A count for information, with no target." : "No target yet. People aim to beat their last four weeks."
        }

        public var takesTarget: Bool { better != "none" && !planSets }
        public var unit: String {
            switch kind {
            case "share": return "percent"
            case "days": return "days"
            case "money": return "dollars"
            default: return "number"
            }
        }
    }

    public struct BoardGoal: Sendable, Equatable, Identifiable {
        public var key: String
        public var title: String
        public var stack: String
        public var suggested: Bool
        public var serves: String?
        public var servesName: String?
        public var owner: String?
        public var ownerName: String?
        public var canSet: Bool
        public var measures: [BoardMeasure]
        public var id: String { key }

        public var line: String {
            [stack.isEmpty ? nil : stack, servesName.map { "helps carry out \($0)" }, ownerName.map { "led by \($0)" }]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct Choice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
    }

    public struct Board: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var priorities: [Choice]
        public var people: [Choice]
        public var goals: [BoardGoal]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            func choices(_ key: String) -> [Choice] {
                (json[key]?.array ?? []).compactMap { row in
                    guard let id = row["id"]?.string, let name = row["name"]?.string else { return nil }
                    return Choice(id: id, name: Dashboard.plain(name))
                }
            }
            priorities = choices("priorities")
            people = choices("people")
            let rows = (json["goals"]?.array ?? []).compactMap { row -> BoardGoal? in
                guard let key = row["key"]?.string, let title = row["title"]?.string else { return nil }
                let measures = (row["measures"]?.array ?? []).compactMap { m -> BoardMeasure? in
                    guard let id = m["id"]?.string, let label = m["label"]?.string else { return nil }
                    return BoardMeasure(id: id, label: label, mine: m["scope"]?.string == "me", better: m["better"]?.string ?? "none",
                                        kind: m["kind"]?.string ?? "count", counts: m["counts"]?.string ?? "", used: m["used"]?.bool ?? true,
                                        target: m["target"]?.number, targetSays: m["target_says"]?.string, note: m["note"]?.string,
                                        rule: m["rule"]?.string, planSets: m["plan_sets"]?.bool ?? false, always: m["always"]?.bool ?? false)
                }
                return BoardGoal(key: key, title: title, stack: row["stack"]?.string ?? "", suggested: row["suggested"]?.bool ?? false,
                                 serves: row["serves"]?.string, servesName: row["serves_name"]?.string, owner: row["owner"]?.string,
                                 ownerName: row["owner_name"]?.string.map(Dashboard.plain), canSet: row["can_set"]?.bool ?? false, measures: measures)
            }
            // The goals a leader may set come first
            goals = rows.filter(\.canSet) + rows.filter { !$0.canSet }
        }
    }

    // MARK: What is sent

    public static func measureArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }
    public static func choiceArgs(_ ids: [String]) -> JSONValue { .object(["p_ids": .array(ids.map { JSONValue.string($0) })]) }
    public static func goalArgs(_ key: String, title: String, serves: String, owner: String) -> JSONValue {
        .object(["p_goal": .string(key), "p_fields": .object(["title": .string(title), "serves": .string(serves), "owner": .string(owner)])])
    }

    /// Nil when what was typed is not a number, so nothing is sent. An empty box takes the target away.
    public static func targetArgs(_ id: String, typed: String, note: String, used: Bool) -> JSONValue? {
        let text = typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "").replacingOccurrences(of: ",", with: "")
        var target = JSONValue.null
        if !text.isEmpty {
            guard let number = Double(text), number >= 0 else { return nil }
            target = .number(number)
        }
        return .object(["p_measure": .string(id), "p_target": target, "p_note": .string(note), "p_used": .bool(used)])
    }

    /// The phone's own screen behind a measure, when the person has it: "#/work_orders/cleanliness" is the Work Order
    /// Stack's Cleanliness. The website names it the same way (app/app.js).
    public static func screen(for link: String?, in areas: [AppArea]) -> AppArea.Screen? {
        let parts = (link ?? "").split(separator: "/").map(String.init)
        guard parts.count >= 3, parts[0] == "#" else { return nil }
        return areas.flatMap(\.screens).first { $0.stack == parts[1] && slug($0.screen) == parts[2] }
    }

    static func slug(_ name: String) -> String {
        var out = ""
        for c in name.lowercased() {
            if c.isASCII, c.isLetter || c.isNumber { out.append(c) } else if out.last != "-" { out.append("-") }
        }
        return out
    }

    /// A signed thank-you from someone the person reports to (Core 0384).
    public struct ThankYou: Sendable, Equatable, Identifiable {
        public var id: String
        public var about: String
        public var from: String
        public var on: String
        /// "Dana Whitfield, Director of Maintenance"
        public var signed: String
    }

    /// The person's own thank-yous, newest first, and the people they may thank.
    public struct Thanks: Sendable, Equatable {
        public var received: [ThankYou]
        public var people: [Choice]

        public init(json: JSONValue) {
            guard json["allowed"]?.bool == true else {
                received = []
                people = []
                return
            }
            received = (json["received"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.string, let about = row["about"]?.string, let from = row["from"]?.string.map(Dashboard.plain) else { return nil }
                let title = row["title"]?.string.map(Dashboard.plain) ?? ""
                return ThankYou(id: id, about: about, from: from, on: row["on"]?.string ?? "", signed: title.isEmpty ? from : "\(from), \(title)")
            }
            people = (json["people"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.string, let name = row["name"]?.string.map(Dashboard.plain) else { return nil }
                let title = row["title"]?.string.map(Dashboard.plain) ?? ""
                return Choice(id: id, name: title.isEmpty ? name : "\(name), \(title)")
            }
        }
    }

    /// Nil until a person is chosen and there is a sentence to send.
    public static func thanksArgs(to person: String, about: String) -> JSONValue? {
        let words = about.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !person.isEmpty, words.count >= 10, words.count <= 280 else { return nil }
        return .object(["p_person": .string(person), "p_about": .string(words)])
    }

    static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: " (synthetic)", with: "").replacingOccurrences(of: " (demo)", with: "")
    }
}
