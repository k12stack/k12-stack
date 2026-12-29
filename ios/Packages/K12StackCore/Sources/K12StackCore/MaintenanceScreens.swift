import Foundation

// The Maintenance (Work Order Stack) screens on the phone (0282): the website's Overview, Assets and PM, Inspections,
// Campus health and Parts. Each screen reads one server function (wo_app_overview, wo_app_assets, wo_app_inspections,
// wo_app_campus_health, wo_app_parts) that returns only what the same person sees on the website. A new asset and a
// recorded inspection go through the website's own functions, save_asset and record_inspection, which check again
// who may. Nothing here sends money out. This file only reads the server's answers and builds the arguments.

public enum MaintenanceScreens {
    /// The order the website's Inspections screen counts the checklists in.
    public static let inspectionStates = ["Overdue", "Never inspected", "Due this week", "Current"]
    /// The website's Assets and PM states.
    public static let pmStates = ["PM overdue", "PM due soon", "Current", "No schedule"]

    // MARK: Shared pieces

    /// A work order as the lists show it, with who has it.
    public struct OrderLine: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var priority: String
        public var status: String
        public var sla: String?
        public var campus: String?
        public var assignee: String?

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            title = json["title"]?.string ?? "Work order"
            priority = json["priority"]?.string ?? "Medium"
            status = json["status"]?.string ?? "Open"
            sla = MaintenanceScreens.filled(json["sla"]?.string)
            campus = MaintenanceScreens.filled(json["campus"]?.string)
            assignee = MaintenanceScreens.filled(json["assignee"]?.string)
        }

        /// "Demo HVAC Technician has it" or "Not dispatched yet: the Maintenance dispatcher assigns it".
        public var whoWords: String {
            guard let assignee else { return "Not dispatched yet: the Maintenance dispatcher assigns it." }
            return "\(assignee) has it."
        }

        /// "Emergency · In progress · Past deadline".
        public var stateWords: String {
            var parts = [priority, status]
            if let words = MaintenanceScreens.slaWords(sla) { parts.append(words) }
            return parts.joined(separator: " · ")
        }

        static func list(_ json: JSONValue?) -> [OrderLine] {
            (json?.array ?? []).compactMap { OrderLine(json: $0) }
        }
    }

    /// The response deadline in words, or nil when it isn't tracked.
    public static func slaWords(_ sla: String?) -> String? {
        switch sla {
        case "Breached": return "Past deadline"
        case "At risk": return "Deadline at risk"
        case "On track": return "On track"
        case "Met": return "Met its deadline"
        case "Missed": return "Missed its deadline"
        default: return nil
        }
    }

    /// "ok", "warn" or "bad", as the website colours a work order's priority.
    public static func priorityTone(_ priority: String) -> String {
        switch priority {
        case "Emergency": return "bad"
        case "High": return "warn"
        default: return ""
        }
    }

    /// Health 80 and up is good, 65 to 79 is watch, under 65 is poor (the website's bands).
    public static func healthTone(_ health: Int) -> String {
        health >= 80 ? "ok" : (health >= 65 ? "warn" : "bad")
    }

    /// "18.6%", or "Not known" when the campus has no replacement value recorded.
    public static func fciWords(_ fci: Double?) -> String {
        guard let fci else { return "Not known" }
        return String(format: "%.1f%%", fci * 100)
    }

    /// Under 5% good, 5 to 10% fair, over 10% poor (common practice, as the website says).
    public static func fciBand(_ fci: Double?) -> String? {
        guard let fci else { return nil }
        if fci > 0.1 { return "Poor" }
        if fci > 0.05 { return "Fair" }
        return "Good"
    }

    /// "$38,000", whole dollars.
    public static func dollars(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        let whole = formatter.string(from: NSNumber(value: amount.rounded())) ?? String(Int(amount.rounded()))
        return "$" + whole
    }

    /// "$22.00", with cents.
    public static func cents(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        return "$" + (formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount))
    }

    /// "2", "2.5": a count without trailing zeros.
    public static func quantity(_ value: Double) -> String {
        if value.rounded() == value, abs(value) < 1e12 { return String(Int64(value)) }
        return String(format: "%g", value)
    }

    /// A day from the server ("2026-12-10" or a timestamp) as "Dec 10, 2026", or "Never" when there is none.
    public static func dayWords(_ text: String?) -> String {
        guard let text = filled(text) else { return "Never" }
        if text.count > 10, let date = GameTickets.date(text) {
            return PlainDay.words(isoDay(date))
        }
        return PlainDay.words(text)
    }

    /// A date as the server takes it: "2026-12-21", in the phone's own calendar.
    public static func isoDay(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 2000
        let month = parts.month ?? 1
        let day = parts.day ?? 1
        let mm = month < 10 ? "0\(month)" : "\(month)"
        let dd = day < 10 ? "0\(day)" : "\(day)"
        return "\(year)-\(mm)-\(dd)"
    }

    static func filled(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func number(_ json: JSONValue?) -> Double? {
        if let n = json?.number { return n }
        if let s = json?.string { return Double(s) }
        return nil
    }

    static func int(_ json: JSONValue?) -> Int {
        Int(number(json) ?? 0)
    }

    // MARK: Overview

    public struct CampusScore: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var key: String
        public var name: String
        public var health: Int
        public var tone: String
        public var fci: Double?
        public var emergency: Int
        public var late: Int

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            key = json["key"]?.text ?? ""
            name = json["name"]?.string ?? ""
            health = MaintenanceScreens.int(json["health"])
            tone = json["tone"]?.string ?? MaintenanceScreens.healthTone(health)
            fci = MaintenanceScreens.number(json["fci"])
            emergency = MaintenanceScreens.int(json["emergency"])
            late = MaintenanceScreens.int(json["late"])
        }
    }

    public struct CategoryCount: Sendable, Equatable, Identifiable, Hashable {
        public var category: String
        public var open: Int
        public var id: String { category }
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        /// "district" for Maintenance staff and the superintendent; "mine" for someone who sees only their own.
        public var scope: String
        public var open: Int
        public var notCorrective: Int
        public var urgentCount: Int
        public var breached: Int
        public var atRisk: Int
        public var completed: Int
        public var unassigned: Int
        public var inspectionsOverdue: Int?
        public var pmOverdue: Int?
        public var byCategory: [CategoryCount]
        public var urgent: [OrderLine]
        public var campuses: [CampusScore]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = MaintenanceScreens.filled(json["reason"]?.string)
            scope = json["scope"]?.string ?? "district"
            open = MaintenanceScreens.int(json["open"])
            notCorrective = MaintenanceScreens.int(json["not_corrective"])
            urgentCount = MaintenanceScreens.int(json["urgent_count"])
            breached = MaintenanceScreens.int(json["breached"])
            atRisk = MaintenanceScreens.int(json["at_risk"])
            completed = MaintenanceScreens.int(json["completed"])
            unassigned = MaintenanceScreens.int(json["unassigned"])
            inspectionsOverdue = MaintenanceScreens.number(json["inspections_overdue"]).map { Int($0) }
            pmOverdue = MaintenanceScreens.number(json["pm_overdue"]).map { Int($0) }
            byCategory = (json["by_category"]?.array ?? []).compactMap { row in
                guard let c = row["category"]?.string else { return nil }
                return CategoryCount(category: c, open: MaintenanceScreens.int(row["open"]))
            }
            urgent = OrderLine.list(json["urgent"])
            campuses = (json["campuses"]?.array ?? []).compactMap { CampusScore(json: $0) }
        }

        public var isMine: Bool { scope == "mine" }

        /// What this screen is for, in one sentence.
        public var purpose: String {
            isMine
                ? "Work orders you asked for or are assigned. Maintenance staff see every campus."
                : "Open work, response deadlines and campus condition. Deadlines come from priority; overdue work escalates every hour."
        }

        /// Who's on first: what needs doing next and who has it, in short sentences.
        public var nextWords: String {
            if open == 0 { return "No work order is open." }
            var words: [String] = []
            if breached > 0 {
                words.append(breached == 1 ? "1 work order is past its deadline." : "\(breached) work orders are past their deadline.")
            } else {
                words.append("Nothing is past its deadline.")
            }
            if atRisk > 0 {
                words.append(atRisk == 1 ? "1 more is close to it." : "\(atRisk) more are close to it.")
            }
            if unassigned > 0 {
                let verb = unassigned == 1 ? "1 isn't dispatched yet" : "\(unassigned) aren't dispatched yet"
                words.append("\(verb): the Maintenance dispatcher assigns them next.")
            }
            return words.joined(separator: " ")
        }

        /// The open count's share for a bar, 0 to 1.
        public func share(_ count: CategoryCount) -> Double {
            open > 0 ? Double(count.open) / Double(open) : 0
        }
    }

    // MARK: Assets and PM

    public struct Choice: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var name: String
        public var id: String { key }
    }

    public struct Asset: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var name: String
        public var make: String?
        public var model: String?
        public var campus: String?
        public var campusKey: String?
        public var category: String?
        public var cost: Double?
        public var acquired: String?
        public var lifeYears: Int?
        public var lifeUsedPct: Int?
        public var pmIntervalDays: Int?
        public var nextPM: String?
        public var pmState: String
        public var openWork: Int
        public var replacementCost: Double?
        public var openOrders: [OrderLine]
        public var id: String { key }

        init?(json: JSONValue) {
            guard let key = json["key"]?.text, !key.isEmpty else { return nil }
            self.key = key
            name = json["name"]?.string ?? key
            make = MaintenanceScreens.filled(json["make"]?.string)
            model = MaintenanceScreens.filled(json["model"]?.string)
            campus = MaintenanceScreens.filled(json["campus"]?.string)
            campusKey = MaintenanceScreens.filled(json["campus_key"]?.text)
            category = MaintenanceScreens.filled(json["category"]?.string)
            cost = MaintenanceScreens.number(json["cost"])
            acquired = MaintenanceScreens.filled(json["acquired"]?.string)
            lifeYears = MaintenanceScreens.number(json["life_years"]).map { Int($0) }
            lifeUsedPct = MaintenanceScreens.number(json["life_used_pct"]).map { Int($0) }
            pmIntervalDays = MaintenanceScreens.number(json["pm_interval_days"]).map { Int($0) }
            nextPM = MaintenanceScreens.filled(json["next_pm"]?.string)
            pmState = json["pm_state"]?.string ?? "No schedule"
            openWork = MaintenanceScreens.int(json["open_work"])
            replacementCost = MaintenanceScreens.number(json["replacement_cost"])
            openOrders = OrderLine.list(json["open_orders"])
        }

        /// "Lennox Energence", or nil.
        public var makeModel: String? {
            let words = [make, model].compactMap { $0 }.joined(separator: " ")
            return words.isEmpty ? nil : words
        }

        /// "126% of 15 years used", or nil when the district hasn't recorded when it was bought or how long it lasts.
        public var lifeWords: String? {
            guard let lifeUsedPct, let lifeYears else { return nil }
            return "\(lifeUsedPct)% of \(lifeYears) years used"
        }

        public var pastLife: Bool { (lifeUsedPct ?? 0) >= 100 }

        /// "PM overdue since Dec 10, 2026", "PM due Jan 2, 2027", "No PM schedule".
        public var pmWords: String {
            guard let nextPM else { return "No PM schedule" }
            switch pmState {
            case "PM overdue": return "PM overdue since \(PlainDay.words(nextPM))"
            case "PM due soon": return "PM due soon, \(PlainDay.words(nextPM))"
            default: return "Next PM \(PlainDay.words(nextPM))"
            }
        }

        public var pmTone: String {
            switch pmState {
            case "PM overdue": return "bad"
            case "PM due soon": return "warn"
            case "Current": return "ok"
            default: return ""
            }
        }

        /// What happens next with this asset, in plain words.
        public var nextWords: String {
            if openWork > 0 {
                return openWork == 1 ? "1 work order is open on it." : "\(openWork) work orders are open on it."
            }
            switch pmState {
            case "PM overdue", "PM due soon":
                return "Its PM work order opens automatically ahead of the due date, and Maintenance dispatches it."
            case "No schedule":
                return "It has no PM schedule yet. The Maintenance director can set one."
            default:
                return "Nothing is open on it."
            }
        }
    }

    public struct Assets: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canAdd: Bool
        public var count: Int
        public var pmOverdue: Int
        public var pmDueSoon: Int
        public var pastLife: Int
        public var replacementValue: Double
        public var categories: [String]
        public var campuses: [Choice]
        public var assets: [Asset]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = MaintenanceScreens.filled(json["reason"]?.string)
            canAdd = json["can_add"]?.bool ?? false
            count = MaintenanceScreens.int(json["count"])
            pmOverdue = MaintenanceScreens.int(json["pm_overdue"])
            pmDueSoon = MaintenanceScreens.int(json["pm_due_soon"])
            pastLife = MaintenanceScreens.int(json["past_life"])
            replacementValue = MaintenanceScreens.number(json["replacement_value"]) ?? 0
            categories = (json["categories"]?.array ?? []).compactMap { $0.string }
            campuses = (json["campuses"]?.array ?? []).compactMap { row in
                guard let key = row["key"]?.text else { return nil }
                return Choice(key: key, name: row["name"]?.string ?? key)
            }
            assets = (json["assets"]?.array ?? []).compactMap { Asset(json: $0) }
        }

        /// The assets in one PM state, or all of them for "All".
        public func shown(_ filter: String) -> [Asset] {
            filter == "All" ? assets : assets.filter { $0.pmState == filter }
        }
    }

    /// A new asset on the phone, the website's "Add an asset" form.
    public struct AssetDraft: Sendable, Equatable {
        public var key = ""
        public var name = ""
        public var campusKey = ""
        public var category = ""
        public var make = ""
        public var model = ""
        public var cost = ""
        public var acquired: Date?
        public var lifeYears = ""
        public var pmEvery = "90"
        public var nextPM: Date?
        public var replacementCost = ""

        public init() {}

        /// What still stops it from being saved, in plain words. Empty when it can be saved.
        public var problems: [String] {
            var out: [String] = []
            if MaintenanceScreens.filled(key) == nil { out.append("Give it an asset tag.") }
            if MaintenanceScreens.filled(name) == nil { out.append("Give it a name.") }
            if !cost.isEmpty, Money.parse(cost) == nil { out.append("The cost should be an amount in dollars.") }
            if !replacementCost.isEmpty, Money.parse(replacementCost) == nil { out.append("The replacement cost should be an amount in dollars.") }
            if !lifeYears.isEmpty, Self.whole(lifeYears) == nil { out.append("Expected life should be a number of years.") }
            if !pmEvery.isEmpty, Self.whole(pmEvery) == nil { out.append("PM every should be a number of days.") }
            return out
        }

        static func whole(_ text: String) -> Int? {
            guard let n = Int(text.trimmingCharacters(in: .whitespaces)), n > 0 else { return nil }
            return n
        }

        static func amount(_ text: String) -> JSONValue {
            guard let d = Money.parse(text) else { return .null }
            return .number(NSDecimalNumber(decimal: d).doubleValue)
        }

        static func text(_ text: String) -> JSONValue {
            guard let t = MaintenanceScreens.filled(text) else { return .null }
            return .string(t)
        }

        /// The arguments for save_asset, as the website sends them, or nil while something is missing.
        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard problems.isEmpty, let key = MaintenanceScreens.filled(key), let name = MaintenanceScreens.filled(name) else { return nil }
            return .object([
                "p_key": .string(key),
                "p_name": .string(name),
                "p_location_key": Self.text(campusKey),
                "p_cost": Self.amount(cost),
                "p_acquired": acquired.map { JSONValue.string(MaintenanceScreens.isoDay($0, calendar: calendar)) } ?? JSONValue.null,
                "p_life_years": Self.whole(lifeYears).map { JSONValue.number(Double($0)) } ?? JSONValue.null,
                "p_source": .string("Entered"),
                "p_category": Self.text(category),
                "p_make": Self.text(make),
                "p_model": Self.text(model),
                "p_serial": .null,
                "p_pm_interval_days": Self.whole(pmEvery).map { JSONValue.number(Double($0)) } ?? JSONValue.null,
                "p_next_pm": nextPM.map { JSONValue.string(MaintenanceScreens.isoDay($0, calendar: calendar)) } ?? JSONValue.null,
                "p_replacement_cost": Self.amount(replacementCost),
            ])
        }

        /// What the phone reads back before saving.
        public func readBack(campusName: String?) -> String {
            let tag = MaintenanceScreens.filled(key) ?? "the asset"
            let what = MaintenanceScreens.filled(name) ?? ""
            var words = "Save \(tag), \(what)"
            if let campusName = MaintenanceScreens.filled(campusName) { words += ", at \(campusName)" }
            words += "?"
            if let days = Self.whole(pmEvery) {
                words += " A PM work order opens every \(days) days."
            }
            return words
        }
    }

    /// What the phone says once save_asset answers.
    public static func assetSaved(_ json: JSONValue) -> (ok: Bool, words: String) {
        if json["allowed"]?.bool == true { return (true, "Asset saved. It's on the list with its PM schedule.") }
        return (false, filled(json["reason"]?.string) ?? "K12 Stack did not save the asset.")
    }

    // MARK: Inspections

    public struct ChecklistItem: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var type: String
        public var label: String
        public var isPassFail: Bool { type == "pass_fail" }
    }

    public struct Checklist: Sendable, Equatable, Identifiable, Hashable {
        public var point: String
        public var template: String
        public var name: String
        public var category: String?
        public var basis: String?
        public var frequencyDays: Int
        public var campus: String?
        public var area: String
        public var lastDone: String?
        public var lastStatus: String?
        public var dueOn: String?
        public var state: String
        public var items: [ChecklistItem]
        public var id: String { point }

        init?(json: JSONValue) {
            guard let point = json["point"]?.text, !point.isEmpty else { return nil }
            self.point = point
            template = json["template"]?.text ?? ""
            name = json["name"]?.string ?? "Checklist"
            category = MaintenanceScreens.filled(json["category"]?.string)
            basis = MaintenanceScreens.filled(json["basis"]?.string)
            frequencyDays = MaintenanceScreens.int(json["frequency_days"])
            campus = MaintenanceScreens.filled(json["campus"]?.string)
            area = json["area"]?.string ?? ""
            lastDone = MaintenanceScreens.filled(json["last_done"]?.string)
            lastStatus = MaintenanceScreens.filled(json["last_status"]?.string)
            dueOn = MaintenanceScreens.filled(json["due_on"]?.string)
            state = json["state"]?.string ?? "Current"
            items = (json["items"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text, !id.isEmpty else { return nil }
                return ChecklistItem(id: id, type: row["type"]?.string ?? "pass_fail", label: row["label"]?.string ?? id)
            }
        }

        /// "Riverbend Elementary, Whole campus".
        public var placeWords: String {
            [campus, MaintenanceScreens.filled(area)].compactMap { $0 }.joined(separator: ", ")
        }

        /// "Last done Nov 6, 2026 (Pass). Due Nov 13, 2026."
        public var lastWords: String {
            let last: String
            if let lastDone {
                let result = lastStatus.map { " (\($0))" } ?? ""
                last = "Last done \(MaintenanceScreens.dayWords(lastDone))\(result)."
            } else {
                last = "Never inspected."
            }
            return last + " Due \(MaintenanceScreens.dayWords(dueOn))."
        }

        public var tone: String {
            switch state {
            case "Current": return "ok"
            case "Due this week": return "warn"
            default: return "bad"
            }
        }
    }

    public struct InspectionResult: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var performedAt: String?
        public var name: String
        public var area: String
        public var campus: String?
        public var inspector: String?
        public var status: String
        public var followUp: String?
        public var notes: String?
        public var failed: [String]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            performedAt = MaintenanceScreens.filled(json["performed_at"]?.string)
            name = json["name"]?.string ?? "Inspection"
            area = json["area"]?.string ?? ""
            campus = MaintenanceScreens.filled(json["campus"]?.string)
            inspector = MaintenanceScreens.filled(json["inspector"]?.string)
            status = json["status"]?.string ?? ""
            followUp = MaintenanceScreens.filled(json["follow_up"]?.text)
            notes = MaintenanceScreens.filled(json["notes"]?.string)
            failed = (json["failed"]?.array ?? []).compactMap { $0.string }
        }

        public var passed: Bool { status == "Pass" }
    }

    public struct ChecklistGroup: Sendable, Equatable, Identifiable {
        public var state: String
        public var checklists: [Checklist]
        public var id: String { state }
    }

    public struct Inspections: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canRecord: Bool
        /// Each item starts with no answer (0821). An older server doesn't say, and then it is so too.
        public var startBlank: Bool
        public var counts: [String: Int]
        public var due: [Checklist]
        public var recent: [InspectionResult]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = MaintenanceScreens.filled(json["reason"]?.string)
            canRecord = json["can_record"]?.bool ?? false
            startBlank = json["start_blank"]?.bool ?? true
            var counts: [String: Int] = [:]
            for state in MaintenanceScreens.inspectionStates {
                counts[state] = MaintenanceScreens.int(json["counts"]?[state])
            }
            self.counts = counts
            due = (json["due"]?.array ?? []).compactMap { Checklist(json: $0) }
            recent = (json["recent"]?.array ?? []).compactMap { InspectionResult(json: $0) }
        }

        public func count(_ state: String) -> Int { counts[state] ?? 0 }

        /// The checklists by state, the most pressing first; states with none are left out.
        public var groups: [ChecklistGroup] {
            MaintenanceScreens.inspectionStates.compactMap { state in
                let rows = due.filter { $0.state == state }
                return rows.isEmpty ? nil : ChecklistGroup(state: state, checklists: rows)
            }
        }

        public func checklist(_ point: String) -> Checklist? { due.first { $0.point == point } }
    }

    /// One walk through a checklist on the phone. Every pass/fail item starts with no answer, as on the website, unless the
    /// district set them to start at Pass (0821); a text item must be filled in.
    public struct InspectionDraft: Sendable, Equatable {
        public var answers: [String: Bool] = [:]   // item id: true for pass
        public var texts: [String: String] = [:]
        public var notes = ""

        public init(_ checklist: Checklist, startBlank: Bool = true) {
            if !startBlank {
                for item in checklist.items where item.isPassFail { answers[item.id] = true }
            }
            for item in checklist.items where !item.isPassFail { texts[item.id] = "" }
        }

        /// The items marked as failing, by label, in the checklist's order.
        public func failed(_ checklist: Checklist) -> [String] {
            checklist.items.filter { $0.isPassFail && answers[$0.id] == false }.map(\.label)
        }

        /// What still stops it from being recorded.
        public func problems(_ checklist: Checklist) -> [String] {
            var out: [String] = []
            let open = checklist.items.filter { $0.isPassFail && answers[$0.id] == nil }.count
            if open > 0 { out.append(open == 1 ? "1 item still needs Pass or Fail." : "\(open) items still need Pass or Fail.") }
            let blank = checklist.items.filter { !$0.isPassFail && MaintenanceScreens.filled(texts[$0.id]) == nil }
            out += blank.map { "Fill in \"\($0.label)\". Write None if there's nothing to note." }
            return out
        }

        /// The arguments for record_inspection, or nil while something is missing.
        public func args(_ checklist: Checklist) -> JSONValue? {
            guard problems(checklist).isEmpty else { return nil }
            var results: [String: JSONValue] = [:]
            for item in checklist.items {
                if item.isPassFail {
                    results[item.id] = .string(answers[item.id] == false ? "fail" : "pass")
                } else {
                    results[item.id] = .string(MaintenanceScreens.filled(texts[item.id]) ?? "")
                }
            }
            var args: [String: JSONValue] = ["p_point": .string(checklist.point), "p_results": .object(results)]
            args["p_notes"] = MaintenanceScreens.filled(notes).map { JSONValue.string($0) } ?? JSONValue.null
            return .object(args)
        }

        /// What the phone reads back before recording.
        public func readBack(_ checklist: Checklist) -> String {
            let failed = failed(checklist)
            let head = "Record \(checklist.name) at \(checklist.placeWords)"
            if failed.isEmpty { return head + ": every item passes?" }
            let count = failed.count == 1 ? "1 item fails" : "\(failed.count) items fail"
            return head + ": \(count)? A failed item opens a follow-up work order for Maintenance."
        }
    }

    /// What the phone says once record_inspection answers (the website's words).
    public static func inspectionRecorded(_ json: JSONValue) -> (ok: Bool, words: String) {
        guard json["allowed"]?.bool == true else {
            return (false, filled(json["reason"]?.string) ?? "K12 Stack did not record the inspection.")
        }
        if let wo = filled(json["follow_up"]?.text) {
            return (true, "Recorded. Failed items opened \(wo), which Maintenance dispatches next.")
        }
        return (true, "Inspection recorded. Every item passed.")
    }

    // MARK: Campus health

    public struct CampusHealth: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var key: String
        public var name: String
        public var zone: String?
        public var baseline: Int
        public var health: Int
        public var tone: String
        public var emergency: Int
        public var high: Int
        public var medium: Int
        public var late: Int
        public var failingInspections: Int
        public var pmOverdue: Int
        public var fci: Double?
        public var fciBand: String?
        public var openOrders: [OrderLine]
        public var failing: [String]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            key = json["key"]?.text ?? ""
            name = json["name"]?.string ?? ""
            zone = MaintenanceScreens.filled(json["zone"]?.text)
            baseline = MaintenanceScreens.int(json["baseline"])
            health = MaintenanceScreens.int(json["health"])
            tone = json["tone"]?.string ?? MaintenanceScreens.healthTone(health)
            emergency = MaintenanceScreens.int(json["emergency"])
            high = MaintenanceScreens.int(json["high"])
            medium = MaintenanceScreens.int(json["medium"])
            late = MaintenanceScreens.int(json["late"])
            failingInspections = MaintenanceScreens.int(json["failing_inspections"])
            pmOverdue = MaintenanceScreens.int(json["pm_overdue"])
            fci = MaintenanceScreens.number(json["fci"])
            fciBand = MaintenanceScreens.filled(json["fci_band"]?.string) ?? MaintenanceScreens.fciBand(fci)
            openOrders = OrderLine.list(json["open_orders"])
            failing = (json["failing"]?.array ?? []).compactMap { $0.string }
        }

        /// Where the points went, as the website explains health: it starts from the campus's condition score and
        /// loses points for each open emergency (10), high (4) and medium (1.5) work order, each failing inspection
        /// (6), each overdue PM (3) and each work order past its deadline (5).
        public var losses: [String] {
            var out: [String] = []
            func add(_ n: Int, _ one: String, _ many: String, _ each: String) {
                guard n > 0 else { return }
                let counted = n == 1 ? one : "\(n) \(many)"
                out.append("\(counted): \(each) each")
            }
            add(emergency, "1 open emergency", "open emergencies", "10 points")
            add(high, "1 open high-priority work order", "open high-priority work orders", "4 points")
            add(medium, "1 open medium-priority work order", "open medium-priority work orders", "1.5 points")
            add(failingInspections, "1 failing inspection", "failing inspections", "6 points")
            add(pmOverdue, "1 overdue PM", "overdue PMs", "3 points")
            add(late, "1 work order past its deadline", "work orders past their deadline", "5 points")
            return out
        }

        /// "Starts at 71 for its condition, now 44."
        public var healthWords: String { "Starts at \(baseline) for its condition, now \(health)." }

        /// What would lift the score first.
        public var nextWords: String {
            if emergency > 0 { return "Closing the open emergency lifts the score most." }
            if failingInspections > 0 { return "Fixing what failed inspection lifts the score next." }
            if late > 0 { return "Finishing the work past its deadline lifts the score next." }
            if pmOverdue > 0 { return "Catching up on overdue PM lifts the score next." }
            return "Nothing open is pulling the score down much."
        }
    }

    public struct Health: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var campuses: [CampusHealth]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = MaintenanceScreens.filled(json["reason"]?.string)
            campuses = (json["campuses"]?.array ?? []).compactMap { CampusHealth(json: $0) }
        }

        /// Lowest health first, as the website lists them.
        public var lowestFirst: [CampusHealth] {
            campuses.sorted { a, b in a.health == b.health ? a.name < b.name : a.health < b.health }
        }
    }

    // MARK: Parts

    public struct Stock: Sendable, Equatable, Identifiable, Hashable {
        public var item: String
        public var name: String
        public var place: String?
        public var onHand: Double
        public var reorderPoint: Double
        public var reorderQty: Double?
        public var unitCost: Double?
        public var reorder: Bool
        public var id: String { item + "|" + (place ?? "") }

        init?(json: JSONValue) {
            guard let item = json["item"]?.text, !item.isEmpty else { return nil }
            self.item = item
            name = json["name"]?.string ?? item
            place = MaintenanceScreens.filled(json["place"]?.string)
            onHand = MaintenanceScreens.number(json["on_hand"]) ?? 0
            reorderPoint = MaintenanceScreens.number(json["reorder_point"]) ?? 0
            reorderQty = MaintenanceScreens.number(json["reorder_qty"])
            unitCost = MaintenanceScreens.number(json["unit_cost"])
            reorder = json["reorder"]?.bool ?? (onHand <= reorderPoint)
        }

        /// "2 on hand, reorder at 2".
        public var stockWords: String {
            "\(MaintenanceScreens.quantity(onHand)) on hand, reorder at \(MaintenanceScreens.quantity(reorderPoint))"
        }

        /// Who has it next.
        public var nextWords: String {
            reorder
                ? "Stock is at or under its reorder point, so Purchasing hears it's low."
                : "Stock is above its reorder point."
        }
    }

    public struct Issue: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var workOrder: String
        public var title: String?
        public var item: String
        public var name: String
        public var qty: Double
        public var unitCost: Double
        public var cost: Double
        public var issuedAt: String?
        public var issuedBy: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text, let workOrder = json["work_order"]?.text else { return nil }
            self.id = id
            self.workOrder = workOrder
            title = MaintenanceScreens.filled(json["title"]?.string)
            item = json["item"]?.text ?? ""
            name = json["name"]?.string ?? ""
            qty = MaintenanceScreens.number(json["qty"]) ?? 0
            unitCost = MaintenanceScreens.number(json["unit_cost"]) ?? 0
            cost = MaintenanceScreens.number(json["cost"]) ?? (qty * unitCost)
            issuedAt = MaintenanceScreens.filled(json["issued_at"]?.string)
            issuedBy = MaintenanceScreens.filled(json["issued_by"]?.string)
        }

        /// "1 to WO-1040, $22.00".
        public var lineWords: String {
            "\(MaintenanceScreens.quantity(qty)) to \(workOrder), \(MaintenanceScreens.cents(cost))"
        }
    }

    public struct Parts: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var stock: [Stock]
        public var used: [Issue]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = MaintenanceScreens.filled(json["reason"]?.string)
            stock = (json["stock"]?.array ?? []).compactMap { Stock(json: $0) }
            used = (json["used"]?.array ?? []).compactMap { Issue(json: $0) }
        }

        public var reorderCount: Int { stock.filter(\.reorder).count }

        /// The recent issues of one part, newest first.
        public func issues(of item: String) -> [Issue] { used.filter { $0.item == item } }
    }
}
