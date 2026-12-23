import Foundation

// A work order with everything on it, the requests a person sent, the district's list a page at a time, and parts in
// more than one place (0360), as the website shows them (app/wo-job.js, app/wo-list.js, app/wo-stock.js). The server
// decides what each person sees and may do; this file reads its answers and builds the arguments. Hours here cost a
// job and pay nobody. Vendor invoices are read: nothing here sends money out.

public enum DistrictWork {
    // MARK: Shared pieces

    /// What a change came to: the words to show, and whether it was saved.
    public static func outcome(_ json: JSONValue, said: String) -> (ok: Bool, words: String) {
        if json["allowed"]?.bool == true { return (true, said) }
        return (false, filled(json["reason"]?.string) ?? "K12 Stack did not save that.")
    }

    static func filled(_ text: String?) -> String? {
        let trimmed = (text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func number(_ json: JSONValue?) -> Double {
        json?.number ?? Double(json?.string ?? "") ?? 0
    }

    static func whole(_ json: JSONValue?) -> Int { Int(number(json)) }

    /// "Tue, Dec 22, 9:05 AM" on the phone's own clock, or nothing.
    public static func moment(_ text: String?, zone: TimeZone = .current) -> String {
        guard let date = GameTickets.date(text) else { return "" }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "EEE, MMM d, h:mm a"
        return format.string(from: date)
    }

    /// The moment as the server takes it.
    public static func stamp(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    /// 75 minutes as "1 h 15 min".
    public static func hours(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    // MARK: One work order

    public struct Update: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var body: String
        public var by: String?
        public var mine: Bool
        public var at: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            kind = json["kind"]?.string ?? "Step"
            body = json["body"]?.string ?? ""
            by = DistrictWork.filled(json["by"]?.string)
            mine = json["mine"]?.bool ?? false
            at = json["at"]?.string
        }

        /// The step itself, or who wrote: "You", "Demo Teacher reopened it".
        public var headline: String {
            if kind == "Step" { return body }
            let who = mine ? "You" : (by ?? "Maintenance")
            return kind == "Reopened" ? "\(who) reopened it" : who
        }

        /// The message, when the headline is not already the whole of it.
        public var words: String? { kind == "Step" ? nil : body }
    }

    public struct Labor: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var workedOn: String?
        public var minutes: Int
        public var rate: Double?
        public var rateFrom: String
        public var cost: Double?
        public var note: String?
        public var mayRemove: Bool

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            person = json["person"]?.string ?? "Someone"
            workedOn = json["worked_on"]?.string
            minutes = DistrictWork.whole(json["minutes"])
            rate = json["rate"]?.number
            rateFrom = json["rate_from"]?.string ?? ""
            cost = json["cost"]?.number
            note = DistrictWork.filled(json["note"]?.string)
            mayRemove = json["may_remove"]?.bool ?? false
        }

        /// "1 h 15 min at $46.00, HVAC: $57.50", or that the district has set no rate.
        public var costWords: String {
            guard let rate, let cost else { return "\(DistrictWork.hours(minutes)), no rate set yet" }
            return "\(DistrictWork.hours(minutes)) at \(MaintenanceScreens.cents(rate)), \(rateFrom): \(MaintenanceScreens.cents(cost))"
        }
    }

    public struct Invoice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var number: String
        public var amount: Double

        init?(json: JSONValue) {
            guard let key = json["id"]?.text ?? json["invoice"]?.text else { return nil }
            id = key
            number = DistrictWork.filled(json["invoice_no"]?.string) ?? json["invoice"]?.text ?? key
            amount = DistrictWork.number(json["amount"])
        }
    }

    public struct VendorJob: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var vendor: String
        public var under: String
        public var what: String
        public var status: String
        public var sheet: String
        public var mayClose: Bool
        public var invoices: [Invoice]
        /// Approved invoices from this vendor that name no work order yet; a manager says which it was.
        public var unmatched: [Invoice]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            vendor = json["vendor"]?.string ?? "Vendor"
            let contract = json["contract"]?.string ?? ""
            under = DistrictWork.filled(json["po"]?.string) ?? "Contract \(contract)"
            what = json["what"]?.string ?? ""
            status = json["status"]?.string ?? ""
            sheet = json["sheet"]?.string ?? ""
            mayClose = json["may_close"]?.bool ?? false
            invoices = (json["invoices"]?.array ?? []).compactMap(Invoice.init(json:))
            unmatched = (json["unmatched"]?.array ?? []).compactMap(Invoice.init(json:))
        }
    }

    /// An order or a contract the work can go under.
    public struct Under: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String
        public var order: String?
        public var contract: String?
    }

    /// One part in one place.
    public struct PlacedPart: Sendable, Equatable, Identifiable, Hashable {
        public var item: String
        public var name: String
        public var placeKey: String
        public var place: String
        public var onHand: Double
        public var mine: Bool
        public var id: String { "\(item)|\(placeKey)" }

        init?(json: JSONValue) {
            guard let item = json["item"]?.text, let placeKey = json["place_key"]?.text else { return nil }
            self.item = item
            self.placeKey = placeKey
            name = json["name"]?.string ?? item
            place = json["place"]?.string ?? placeKey
            onHand = DistrictWork.number(json["on_hand"])
            mine = json["mine"]?.bool ?? false
        }

        public var words: String { "\(name): \(place), \(MaintenanceScreens.quantity(onHand)) on hand" }
    }

    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var trade: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            name = json["name"]?.string ?? "Someone"
            trade = DistrictWork.filled(json["trade"]?.string)
        }
    }

    public struct Costs: Sendable, Equatable {
        public var labor: Double
        public var parts: Double
        public var vendor: Double
        public var total: Double
        public var unpricedMinutes: Int
    }

    /// Everything on one work order (work_order_job). The person who asked gets no costs, labor or vendors.
    public struct Job: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var title: String
        public var detail: String?
        public var status: String
        public var priority: String
        public var place: String
        public var room: String?
        public var note: String?
        public var assignee: String?
        public var scheduledFor: String?
        public var waitingOn: String?
        public var waits: [String]
        public var updates: [Update]
        public var askedByMe: Bool
        public var mayReply: Bool
        public var mayPlan: Bool
        public var mayReopen: Bool
        public var reopenUntil: String?
        public var buildingNotes: [String]
        public var costs: Costs?
        public var laborAbout: String?
        public var labor: [Labor]
        public var mayLog: Bool
        public var mayLogOthers: Bool
        public var team: [Person]
        public var trades: [String]
        public var vendorJobs: [VendorJob]
        public var maySendVendor: Bool
        public var vendorChoices: [Under]
        public var stock: [PlacedPart]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictWork.filled(json["reason"]?.string)
            id = json["id"]?.text ?? ""
            title = json["title"]?.string ?? ""
            detail = DistrictWork.filled(json["detail"]?.string)
            status = json["status"]?.string ?? ""
            priority = json["priority"]?.string ?? ""
            place = json["place"]?.string ?? ""
            room = DistrictWork.filled(json["room"]?.string)
            note = DistrictWork.filled(json["note"]?.string)
            assignee = DistrictWork.filled(json["assignee"]?.string)
            scheduledFor = DistrictWork.filled(json["scheduled_for"]?.string)
            waitingOn = DistrictWork.filled(json["waiting_on"]?.string)
            waits = (json["waits"]?.array ?? []).compactMap { $0.string }
            updates = (json["updates"]?.array ?? []).compactMap(Update.init(json:))
            askedByMe = json["asked_by_me"]?.bool ?? false
            mayReply = json["may_reply"]?.bool ?? false
            mayPlan = json["may_plan"]?.bool ?? false
            mayReopen = json["may_reopen"]?.bool ?? false
            reopenUntil = DistrictWork.filled(json["reopen_until"]?.string)
            buildingNotes = (json["building_notes"]?.array ?? []).compactMap { $0["words"]?.string }
            if let c = json["costs"], c.object != nil {
                costs = Costs(labor: DistrictWork.number(c["labor"]), parts: DistrictWork.number(c["parts"]),
                              vendor: DistrictWork.number(c["vendor"]), total: DistrictWork.number(c["total"]),
                              unpricedMinutes: DistrictWork.whole(c["unpriced_minutes"]))
            } else {
                costs = nil
            }
            laborAbout = DistrictWork.filled(json["labor_about"]?.string)
            labor = (json["labor"]?.array ?? []).compactMap(Labor.init(json:))
            mayLog = json["may_log"]?.bool ?? false
            mayLogOthers = json["may_log_others"]?.bool ?? false
            team = (json["team"]?.array ?? []).compactMap(Person.init(json:))
            trades = (json["trades"]?.array ?? []).compactMap { $0.string }
            vendorJobs = (json["vendor_jobs"]?.array ?? []).compactMap(VendorJob.init(json:))
            maySendVendor = json["may_send_vendor"]?.bool ?? false
            var choices: [Under] = []
            for o in json["vendor_choices"]?["orders"]?.array ?? [] {
                guard let po = o["po"]?.text else { continue }
                let vendor = o["vendor"]?.string ?? ""
                choices.append(Under(id: "po|\(po)", words: "\(po): \(vendor), \(MaintenanceScreens.dollars(DistrictWork.number(o["amount"])))", order: po, contract: nil))
            }
            for k in json["vendor_choices"]?["contracts"]?.array ?? [] {
                guard let key = k["key"]?.text else { continue }
                let vendor = k["vendor"]?.string ?? ""
                let what = k["what"]?.string ?? ""
                choices.append(Under(id: "k|\(key)", words: "Contract \(key): \(vendor), \(what)", order: nil, contract: key))
            }
            vendorChoices = choices
            stock = (json["stock"]?.array ?? []).compactMap(PlacedPart.init(json:))
        }

        public var isDone: Bool { status == "Completed" }

        /// "On hold, waiting on a part", "Dispatched, scheduled for Tue, Dec 22, 9:00 AM".
        public var stateWords: String {
            if let waitingOn { return "\(status), waiting on \(waitingOn.lowercased())" }
            if !isDone, let scheduledFor { return "\(status), scheduled for \(DistrictWork.moment(scheduledFor))" }
            return status
        }
    }

    // MARK: The requests I sent

    public struct Request: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var place: String
        public var room: String?
        public var stage: String
        public var isDone: Bool
        public var last: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            title = json["title"]?.string ?? id
            place = json["place"]?.string ?? ""
            room = DistrictWork.filled(json["room"]?.string)
            stage = json["stage"]?.string ?? json["status"]?.string ?? ""
            isDone = json["status"]?.string == "Completed"
            last = DistrictWork.filled(json["last"]?["body"]?.string)
        }

        public var whereWords: String { [place, room ?? ""].filter { !$0.isEmpty }.joined(separator: ", ") }
    }

    public struct Requests: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var reopenDays: Int
        public var requests: [Request]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictWork.filled(json["reason"]?.string)
            reopenDays = DistrictWork.whole(json["reopen_days"])
            requests = (json["requests"]?.array ?? []).compactMap(Request.init(json:))
        }

        public var open: [Request] { requests.filter { !$0.isDone } }
        public var done: [Request] { requests.filter { $0.isDone } }
    }

    // MARK: The district's list

    public struct Row: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var priority: String
        public var status: String
        public var place: String
        public var assignee: String?
        public var sla: String?
        public var waitingOn: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            title = json["title"]?.string ?? id
            priority = json["priority"]?.string ?? ""
            status = json["status"]?.string ?? ""
            place = json["place"]?.string ?? ""
            assignee = DistrictWork.filled(json["assignee"]?.string)
            sla = DistrictWork.filled(json["sla"]?.string)
            waitingOn = DistrictWork.filled(json["waiting_on"]?.string)
        }

        public var stateWords: String {
            var parts = [priority, status]
            if let waitingOn { parts.append("waiting on \(waitingOn.lowercased())") }
            if let words = MaintenanceScreens.slaWords(sla) { parts.append(words) }
            return parts.joined(separator: " · ")
        }

        public var whoWords: String { "\(place) · \(assignee ?? "Nobody has it")" }
    }

    public struct SavedView: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var filter: Filter
    }

    /// What the list is narrowed to. Blank means every one.
    public struct Filter: Sendable, Equatable, Hashable {
        public var tab = "Open"
        public var campus = ""
        public var category = ""
        public var priority = ""
        public var assigned = ""
        public var words = ""

        public init() {}

        init(json: JSONValue?) {
            tab = DistrictWork.filled(json?["tab"]?.string) ?? "Open"
            campus = json?["campus"]?.string ?? ""
            category = json?["category"]?.string ?? ""
            priority = json?["priority"]?.string ?? ""
            assigned = json?["assigned"]?.string ?? ""
            words = json?["q"]?.string ?? ""
        }

        public var json: JSONValue {
            var out: [String: JSONValue] = ["tab": .string(tab)]
            for (key, value) in [("campus", campus), ("category", category), ("priority", priority), ("assigned", assigned), ("q", words)] {
                if let value = DistrictWork.filled(value) { out[key] = .string(value) }
            }
            return .object(out)
        }
    }

    public struct Choice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public init(id: String, name: String) {
            self.id = id
            self.name = name
        }
    }

    public struct Page: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [Row]
        public var total: Int
        public var page: Int
        public var pages: Int
        public var whole: Bool
        public var tabs: [String]
        public var campuses: [Choice]
        public var categories: [String]
        public var priorities: [String]
        public var views: [SavedView]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictWork.filled(json["reason"]?.string)
            rows = (json["rows"]?.array ?? []).compactMap(Row.init(json:))
            total = DistrictWork.whole(json["total"])
            page = max(1, DistrictWork.whole(json["page"]))
            pages = max(1, DistrictWork.whole(json["pages"]))
            whole = json["whole"]?.bool ?? false
            tabs = (json["tabs"]?.array ?? []).compactMap { $0.string }
            campuses = DistrictWork.choices(json["campuses"])
            categories = (json["categories"]?.array ?? []).compactMap { $0.string }
            priorities = (json["priorities"]?.array ?? []).compactMap { $0.string }
            views = (json["views"]?.array ?? []).compactMap { (v: JSONValue) -> SavedView? in
                guard let id = v["id"]?.text else { return nil }
                return SavedView(id: id, name: v["name"]?.string ?? "Saved", filter: Filter(json: v["filter"]))
            }
        }

        public var countWords: String {
            let n = total == 1 ? "1 work order" : "\(total) work orders"
            return pages > 1 ? "\(n), page \(page) of \(pages)" : n
        }
    }

    static func choices(_ json: JSONValue?) -> [Choice] {
        (json?.array ?? []).compactMap { (c: JSONValue) -> Choice? in
            guard let key = c["key"]?.text ?? c["id"]?.text else { return nil }
            return Choice(id: key, name: c["name"]?.string ?? key)
        }
    }

    // MARK: Arguments

    public static func jobArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func replyArgs(_ id: String, _ words: String) -> JSONValue? {
        guard let words = filled(words) else { return nil }
        return .object(["p_id": .string(id), "p_body": .string(words)])
    }

    public static func reopenArgs(_ id: String, _ why: String) -> JSONValue? {
        guard let why = filled(why), why.count >= 3 else { return nil }
        return .object(["p_id": .string(id), "p_reason": .string(why)])
    }

    public static func planArgs(_ id: String, at date: Date?, waitingOn: String?) -> JSONValue? {
        let waits = filled(waitingOn)
        if date == nil && waits == nil { return nil }
        return .object(["p_id": .string(id), "p_scheduled_for": date.map { JSONValue.string(stamp($0)) } ?? JSONValue.null,
                        "p_waiting_on": waits.map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public static func laborArgs(_ id: String, minutes: Int, day: Date, person: String?, note: String, ref: String) -> JSONValue? {
        guard minutes >= 1, minutes <= 1440 else { return nil }
        return .object(["p_id": .string(id), "p_minutes": .number(Double(minutes)), "p_worked_on": .string(MaintenanceScreens.isoDay(day)),
                        "p_person": filled(person).map { JSONValue.string($0) } ?? JSONValue.null,
                        "p_note": filled(note).map { JSONValue.string($0) } ?? JSONValue.null, "p_client_ref": .string(ref)])
    }

    public static func removeLaborArgs(_ id: String) -> JSONValue { .object(["p_labor": .string(id)]) }

    public static func tradeArgs(_ person: String, _ trade: String) -> JSONValue {
        .object(["p_person": .string(person), "p_trade": filled(trade).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public static func partArgs(_ id: String, _ part: PlacedPart, quantity: Double) -> JSONValue {
        .object(["p_work_order": .string(id), "p_item_key": .string(part.item), "p_location_key": .string(part.placeKey), "p_qty": .number(quantity)])
    }

    public static func vendorArgs(_ id: String, under: Under, what: String) -> JSONValue? {
        guard let what = filled(what), what.count >= 3 else { return nil }
        return .object(["p_id": .string(id), "p_po": under.order.map { JSONValue.string($0) } ?? JSONValue.null,
                        "p_contract_key": under.contract.map { JSONValue.string($0) } ?? JSONValue.null, "p_what": .string(what)])
    }

    public static func closeVendorArgs(_ id: String, done: Bool) -> JSONValue {
        .object(["p_job": .string(id), "p_status": .string(done ? "Done" : "Cancelled"), "p_note": .null])
    }

    public static func matchArgs(invoice: String, job: String) -> JSONValue {
        .object(["p_invoice": .string(invoice), "p_job": .string(job)])
    }

    public static func listArgs(_ filter: Filter, page: Int) -> JSONValue {
        .object(["p_filter": filter.json, "p_page": .number(Double(page)), "p_size": .number(50)])
    }

    public static func saveViewArgs(_ name: String, _ filter: Filter) -> JSONValue? {
        guard let name = filled(name) else { return nil }
        return .object(["p_name": .string(name), "p_filter": filter.json])
    }

    public static func removeViewArgs(_ id: String) -> JSONValue { .object(["p_view": .string(id)]) }
}

// MARK: - Parts in more than one place

public enum StockPlaces {
    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var kind: String
        public var active: Bool
        public var campusKey: String?
        public var holder: String?
        public var holderName: String?
        public var mine: Bool
        public var parts: Int
        public var low: Int
        public var value: Double
        public var countedAt: String?

        init?(json: JSONValue) {
            guard let key = json["key"]?.text else { return nil }
            id = key
            name = json["name"]?.string ?? key
            kind = json["kind"]?.string ?? "Warehouse"
            active = json["active"]?.bool ?? true
            campusKey = DistrictWork.filled(json["campus_key"]?.string)
            holder = DistrictWork.filled(json["holder"]?.string)
            holderName = DistrictWork.filled(json["holder_name"]?.string)
            mine = json["mine"]?.bool ?? false
            parts = DistrictWork.whole(json["parts"])
            low = DistrictWork.whole(json["low"])
            value = DistrictWork.number(json["value"])
            countedAt = json["counted_at"]?.string
        }

        public var words: String {
            var out = [kind, parts == 1 ? "1 part" : "\(parts) parts", MaintenanceScreens.dollars(value)]
            if let holderName { out.append(mine ? "yours" : holderName) }
            if !active { out.append("closed") }
            return out.joined(separator: " · ")
        }
    }

    public struct Line: Sendable, Equatable, Identifiable, Hashable {
        public var item: String
        public var name: String
        public var placeKey: String
        public var place: String
        public var onHand: Double
        public var low: Bool
        public var id: String { "\(item)|\(placeKey)" }

        init?(json: JSONValue) {
            guard let item = json["item"]?.text else { return nil }
            self.item = item
            name = json["name"]?.string ?? item
            placeKey = json["place_key"]?.text ?? ""
            place = json["place"]?.string ?? ""
            onHand = DistrictWork.number(json["on_hand"])
            low = json["low"]?.bool ?? false
        }
    }

    public struct Move: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String
        public var who: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            let qty = MaintenanceScreens.quantity(DistrictWork.number(json["qty"]))
            let name = json["name"]?.string ?? "part"
            let from = json["from"]?.string ?? ""
            let to = json["to"]?.string ?? ""
            words = "\(qty) \(name), \(from) to \(to)"
            who = [json["by"]?.string ?? "", DistrictWork.moment(json["at"]?.string)].filter { !$0.isEmpty }.joined(separator: ", ")
        }
    }

    public struct Count: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var place: String
        public var status: String
        public var by: String
        public var mayDecide: Bool
        public var differences: [String]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            place = json["place"]?.string ?? ""
            status = json["status"]?.string ?? ""
            by = json["by"]?.string ?? ""
            mayDecide = json["may_decide"]?.bool ?? false
            differences = (json["lines"]?.array ?? []).map { (l: JSONValue) -> String in
                let expected = MaintenanceScreens.quantity(DistrictWork.number(l["expected"]))
                let counted = MaintenanceScreens.quantity(DistrictWork.number(l["counted"]))
                let name = l["name"]?.string ?? "A part"
                return "\(name): \(expected) on record, \(counted) counted"
            }
        }
    }

    public struct Board: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayMove: Bool
        public var mayCount: Bool
        public var mayManage: Bool
        public var places: [Place]
        public var stock: [Line]
        public var moves: [Move]
        public var counts: [Count]
        public var team: [DistrictWork.Person]
        public var campuses: [DistrictWork.Choice]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = DistrictWork.filled(json["reason"]?.string)
            mayMove = json["may_move"]?.bool ?? false
            mayCount = json["may_count"]?.bool ?? false
            mayManage = json["may_manage"]?.bool ?? false
            places = (json["places"]?.array ?? []).compactMap(Place.init(json:))
            stock = (json["stock"]?.array ?? []).compactMap(Line.init(json:))
            moves = (json["moves"]?.array ?? []).compactMap(Move.init(json:))
            counts = (json["counts"]?.array ?? []).compactMap(Count.init(json:))
            team = (json["team"]?.array ?? []).compactMap(DistrictWork.Person.init(json:))
            campuses = DistrictWork.choices(json["campuses"])
        }

        public func at(_ place: String) -> [Line] { stock.filter { $0.placeKey == place } }
        public var waiting: [Count] { counts.filter { $0.status == "Waiting" } }
    }

    public static func boardArgs(_ place: String?) -> JSONValue {
        .object(["p_place_key": DistrictWork.filled(place).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    /// The boxes a person filled, as the server takes them. A blank box is left out; when counting, a zero is a count.
    public static func boxLines(_ boxes: [String: String], key: String, zeroCounts: Bool) -> [JSONValue]? {
        var out: [JSONValue] = []
        for item in boxes.keys.sorted() {
            guard let text = DistrictWork.filled(boxes[item]) else { continue }
            guard let n = Double(text), n >= 0 else { return nil }
            if n == 0 && !zeroCounts { continue }
            out.append(.object(["item": .string(item), key: .number(n)]))
        }
        return out.isEmpty ? nil : out
    }

    public static func moveArgs(from: String, to: String, boxes: [String: String], note: String) -> JSONValue? {
        guard from != to, !to.isEmpty, let lines = boxLines(boxes, key: "qty", zeroCounts: false) else { return nil }
        return .object(["p_from_key": .string(from), "p_to_key": .string(to), "p_lines": .array(lines),
                        "p_note": DistrictWork.filled(note).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public static func countArgs(place: String, boxes: [String: String], note: String) -> JSONValue? {
        guard let lines = boxLines(boxes, key: "counted", zeroCounts: true) else { return nil }
        return .object(["p_place_key": .string(place), "p_lines": .array(lines),
                        "p_note": DistrictWork.filled(note).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public static func countSaid(_ json: JSONValue) -> (ok: Bool, words: String) {
        let n = DistrictWork.whole(json["different"])
        return DistrictWork.outcome(json, said: json["waiting"]?.bool == true ? "\(n) differ. A manager will look before the stock changes." : "It all matched.")
    }

    public static func decideArgs(_ id: String, approve: Bool, why: String) -> JSONValue? {
        if !approve && DistrictWork.filled(why) == nil { return nil }
        return .object(["p_count": .string(id), "p_approve": .bool(approve), "p_note": DistrictWork.filled(why).map { JSONValue.string($0) } ?? JSONValue.null])
    }

    public static func placeArgs(key: String, name: String, kind: String, campus: String, holder: String, active: Bool) -> JSONValue? {
        guard let key = DistrictWork.filled(key), let name = DistrictWork.filled(name) else { return nil }
        return .object(["p_key": .string(key), "p_name": .string(name), "p_kind": .string(kind),
                        "p_campus_key": DistrictWork.filled(campus).map { JSONValue.string($0) } ?? JSONValue.null,
                        "p_holder": DistrictWork.filled(holder).map { JSONValue.string($0) } ?? JSONValue.null, "p_active": .bool(active)])
    }
}
