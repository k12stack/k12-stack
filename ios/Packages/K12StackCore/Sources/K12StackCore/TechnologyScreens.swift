import Foundation

// The Information Technology Stack's screens on the phone (0298): the website's Overview, Equipment, Supplies,
// Replacement plan, Purchasing, Network, Cybersecurity, Team and Automations. Tickets and My work were already on the
// phone (the app's own ticket screens, 0253). Each screen reads the server function the website reads (equipment_search,
// recommend_supply_actions, replacement_forecast, net_overview and the rest of the network command center,
// cyber_overview, team_locations, capability_matrix), or, where the website reads a table, a reader that returns the
// same rows the website's row security gives the same person (technology_app_overview and the others). Every change
// goes through the function the website calls for that screen, which checks again who may.
//
// Kept on the website on purpose: marking an order as placed with the vendor, which releases the order (Thomas,
// Dec 19: money and orders stay on the site), and making a network collector's one-time setup code, a secret shown
// once. The IT Director's approval of a department purchase is decided on the phone's decision card with Face ID
// (technology.requisitions), like every department approval; Finance's approval is on the person's list already.
//
// These screens show devices assigned to people, the team's locations and the district's cybersecurity records.
// Nothing here goes to Siri, Spotlight, a widget or a notification. This file only reads the server's answers and
// builds the arguments.

public enum TechnologyScreens {
    public typealias Field = SafetyScreens.Field
    public typealias Step = SafetyScreens.Step
    public typealias Option = SafetyScreens.Option
    public typealias Form = HRScreens.Form

    /// Said where the website's Mark as ordered button is.
    public static let orderOnWebsite = "Placing the order with the vendor releases it, so whoever has IT purchasing rights marks it ordered on the website, with the vendor's confirmation number."
    /// Said where the website's Add a collector button is.
    public static let collectorOnWebsite = "Adding a collector makes a one-time setup code, a secret shown only once, so it's done on the website."
    /// Said under the Finance step of a purchase.
    public static let outsideOnWebsite = "Send it to your purchasing office. When they place it, write their order number on the website."
    public static let financeStep = "Purchasing in the Business Office checks the contract, the competitive threshold (TEC 44.031), the budget and the vendor's paperwork, then issues the purchase order."

    // MARK: Reading the server's answers

    static func text(_ json: JSONValue?) -> String? {
        let t = (json?.string ?? json?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    static func number(_ json: JSONValue?) -> Double? {
        if let n = json?.number { return n }
        if let s = json?.string { return Double(s) }
        return nil
    }

    static func int(_ json: JSONValue?) -> Int { Int((number(json) ?? 0).rounded()) }
    static func flag(_ json: JSONValue?) -> Bool { json?.bool ?? false }
    static func words(_ json: JSONValue?) -> [String] { (json?.array ?? []).compactMap { $0.text } }

    /// A name as the website shows it, without the demo marker.
    public static func plain(_ name: String?) -> String {
        (name ?? "").replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }

    /// "$12,345", or "$12.50" with cents.
    public static func money(_ value: Double, cents: Bool = false) -> String { EnergyScreens.money(value, cents: cents) }

    /// "$4.9M", "$490K", "$950": a large amount, short.
    public static func big(_ value: Double) -> String {
        let v = abs(value)
        let sign = value < 0 ? "-" : ""
        if v >= 1_000_000 { return sign + "$" + EnergyScreens.trim((v / 100_000).rounded() / 10) + "M" }
        if v >= 10_000 { return sign + "$" + String(Int((v / 1000).rounded())) + "K" }
        return money(value)
    }

    /// "Dec 31, 2026", or "" when there is no day.
    public static func day(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        return PlainDay.words(iso)
    }

    /// "1 ticket", "3 tickets".
    public static func count(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }

    /// A number without trailing zeros: "12", "2.5".
    public static func figure(_ n: Double) -> String { EnergyScreens.trim(n) }

    /// Nil when the server took the change; otherwise its reason.
    public static func refusal(_ reply: JSONValue) -> String? { SafetyScreens.refusal(reply) }

    static func answer(_ v: [String: String], _ name: String) -> String? { SafetyScreens.answer(v, name) }
    static func opt(_ v: [String: String], _ name: String) -> JSONValue { SafetyScreens.opt(answer(v, name)) }

    /// A number the person typed, "17", "17.5" or "1,200", or nil when it isn't one.
    public static func amount(_ value: String?) -> Double? {
        guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else { return nil }
        return Double(v.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: ""))
    }

    static func numberArg(_ v: [String: String], _ name: String) -> JSONValue {
        amount(v[name]).map { JSONValue.number($0) } ?? .null
    }

    static let noYes: [Option] = [Option("No"), Option("Yes")]

    // MARK: - A recommendation and its reasons (the website's ⓘ)

    public struct Rec: Sendable, Equatable, Hashable {
        public struct Reason: Sendable, Equatable, Hashable {
            public var ok: Bool?
            public var text: String
        }

        public var verdict: String
        public var tone: String
        public var summary: String
        public var reasons: [Reason]

        public init(verdict: String, tone: String = "ok", summary: String = "", reasons: [Reason] = []) {
            self.verdict = verdict
            self.tone = tone
            self.summary = summary
            self.reasons = reasons
        }

        public init?(json: JSONValue?) {
            guard let json, json.object != nil, let verdict = TechnologyScreens.text(json["verdict"]) else { return nil }
            self.verdict = verdict
            tone = TechnologyScreens.text(json["tone"]) ?? ""
            summary = TechnologyScreens.text(json["summary"]) ?? ""
            reasons = (json["reasons"]?.array ?? []).compactMap { row in
                guard let text = TechnologyScreens.text(row["text"]) else { return nil }
                return Reason(ok: row["ok"]?.bool, text: text)
            }
        }
    }

    // MARK: - Overview

    public struct TicketLine: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var priority: String
        public var status: String
        public var campus: String
        public var sla: String

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            title = TechnologyScreens.text(json["title"]) ?? id
            priority = TechnologyScreens.text(json["priority"]) ?? ""
            status = TechnologyScreens.text(json["status"]) ?? ""
            campus = TechnologyScreens.plain(TechnologyScreens.text(json["campus"]))
            sla = TechnologyScreens.text(json["sla"]) ?? ""
        }

        /// "Founders High · Critical · past due".
        public var detailWords: String {
            [campus, priority, sla == "Breached" ? "past due" : (sla == "At risk" ? "due soon" : "")]
                .filter { !$0.isEmpty }.joined(separator: " · ")
        }

        public var tone: String { priority == "Critical" || sla == "Breached" ? "bad" : (priority == "High" || sla == "At risk" ? "warn" : "") }
    }

    public struct CampusCount: Sendable, Equatable, Identifiable, Hashable {
        public var campus: String
        public var open: Int
        public var id: String { campus }
    }

    /// The website's New ticket form, with the choices it offers this person.
    public struct TicketForm: Sendable, Equatable {
        public var categories: [String]
        public var priorities: [String]
        public var campuses: [Option]
        public var locations: [Option]
        public var devices: [Option]
        public var canRequestFor: Bool
        public var canManageDevices: Bool
        public var staff: [Option]

        public init(json: JSONValue?) {
            categories = TechnologyScreens.words(json?["categories"])
            priorities = TechnologyScreens.words(json?["priorities"])
            if priorities.isEmpty { priorities = ["Low", "Medium", "High", "Critical"] }
            func places(_ rows: JSONValue?) -> [Option] {
                (rows?.array ?? []).compactMap { row in
                    guard let key = TechnologyScreens.text(row["key"]) else { return nil }
                    return Option(key, TechnologyScreens.plain(TechnologyScreens.text(row["name"]) ?? key))
                }
            }
            campuses = places(json?["campuses"])
            locations = places(json?["locations"])
            devices = (json?["devices"]?.array ?? []).compactMap { row in
                guard let key = TechnologyScreens.text(row["key"]) else { return nil }
                return Option(key, "\(key) · \(TechnologyScreens.text(row["name"]) ?? "")")
            }
            canRequestFor = TechnologyScreens.flag(json?["can_request_for"])
            canManageDevices = TechnologyScreens.flag(json?["can_manage_devices"])
            staff = (json?["staff"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                let role = TechnologyScreens.text(row["role"]).map { " (\($0))" } ?? ""
                return Option(id, TechnologyScreens.plain(TechnologyScreens.text(row["name"])) + role)
            }
        }
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var open: Int
        public var notDispatched: Int
        public var urgent: Int
        public var pastResponse: Int
        public var atRisk: Int
        public var resolved: Int
        public var waitingDirector: Int
        public var lowSupplies: Int
        public var mostUrgent: [TicketLine]
        public var byCampus: [CampusCount]
        public var purchases: [PurchaseLine]
        public var ticketForm: TicketForm

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            open = TechnologyScreens.int(json["open"])
            notDispatched = TechnologyScreens.int(json["not_dispatched"])
            urgent = TechnologyScreens.int(json["urgent"])
            pastResponse = TechnologyScreens.int(json["past_response"])
            atRisk = TechnologyScreens.int(json["at_risk"])
            resolved = TechnologyScreens.int(json["resolved"])
            waitingDirector = TechnologyScreens.int(json["waiting_director"])
            lowSupplies = TechnologyScreens.int(json["low_supplies"])
            mostUrgent = (json["most_urgent"]?.array ?? []).compactMap { TicketLine(json: $0) }
            byCampus = (json["by_campus"]?.array ?? []).compactMap { row in
                guard let campus = TechnologyScreens.text(row["campus"]) else { return nil }
                return CampusCount(campus: TechnologyScreens.plain(campus), open: TechnologyScreens.int(row["open"]))
            }
            purchases = (json["purchases"]?.array ?? []).compactMap { PurchaseLine(json: $0) }
            ticketForm = TicketForm(json: json["ticket_form"])
        }

        public var openWords: String { "\(notDispatched) not dispatched" }
        public var responseWords: String { "\(atRisk) due soon" }
    }

    /// A purchase on the Overview: what, how much, and where it stands.
    public struct PurchaseLine: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var amount: Double
        public var stage: String

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            title = TechnologyScreens.text(json["title"]) ?? id
            amount = TechnologyScreens.number(json["amount"]) ?? 0
            stage = TechnologyScreens.text(json["stage"]) ?? ""
        }

        public var stageWords: String { TechnologyScreens.stageWords(stage) }
    }

    /// The five steps of a department purchase, as the website draws them.
    public static let purchaseSteps = ["Requested", "IT Director", "Finance", "Ordered", "Received"]

    /// How many of the five steps are done at this stage.
    public static func stepsDone(_ stage: String) -> Int {
        switch stage {
        case "department", "returned": return 1
        case "finance", "stopped": return 2
        case "order": return 3
        case "ordered": return 4
        case "received": return 5
        default: return 0
        }
    }

    /// Where a purchase stands and who has the next step, in plain words.
    public static func stageWords(_ stage: String) -> String {
        switch stage {
        case "department": return "Waiting for the IT Director"
        case "finance": return "With Finance"
        case "stopped": return "Stopped at Finance's check"
        case "order": return "Ready to order, waiting for the IT purchaser"
        case "ordered": return "On order, to receive when it arrives"
        case "received": return "Received"
        case "returned": return "Returned to whoever asked"
        default: return stage
        }
    }

    /// The website's New ticket form. Anyone may open one for themselves. `device` is the tag of the device it was opened from.
    public static func newTicketForm(_ f: TicketForm, device: String = "") -> Form {
        var fields: [Field] = [
            Field("title", "Problem", required: true, help: "For example: Projector in Room 104 won't turn on"),
            Field("detail", "Details", .longText),
            Field("campus", "Campus", .choice(f.campuses)),
            Field("room", "Room or area"),
            Field("category", "Category", .choice(f.categories.map { Option($0) }), value: f.categories.first),
            Field("priority", "Priority", .choice(f.priorities.map { Option($0) }), required: true, value: "Medium"),
        ]
        fields.append(Field("device", "Device (asset tag)", help: "The tag on the sticker, exactly. Equipment finds it by name or room. Leave it blank if it isn't about one device.", value: device))
        if f.canRequestFor { fields.append(Field("by", "Requested by", help: "Leave it blank if it's for you.")) }
        if !f.staff.isEmpty { fields.append(Field("to", "Assign to", .choice(f.staff), help: "Leave it blank to dispatch it later.")) }
        return Form("New ticket", intro: "Anyone can open a ticket for themselves. When it is due comes from its priority, a district setting.",
                    fields: fields, submit: "Open ticket", steps: { v in
            guard let title = answer(v, "title") else { return nil }
            return [Step(.create_it_ticket, .object([
                "p_title": .string(title), "p_detail": opt(v, "detail"), "p_category": JSONValue.string(answer(v, "category") ?? "Device"),
                "p_priority": .string(answer(v, "priority") ?? "Medium"), "p_location_key": opt(v, "campus"), "p_room": opt(v, "room"),
                "p_device_key": opt(v, "device"), "p_requester": opt(v, "by"), "p_channel": .string("iPhone app"), "p_assign_to": opt(v, "to"),
            ]))]
        }, done: { r in "\(TechnologyScreens.text(r["id"]) ?? "The ticket") opened. When it is due comes from its priority." })
    }

    // MARK: - Equipment

    public struct Facet: Sendable, Equatable, Identifiable, Hashable {
        public var value: String
        public var count: Int
        public var id: String { value }
    }

    static func facets(_ json: JSONValue?) -> [Facet] {
        (json?.array ?? []).compactMap { row in
            guard let v = TechnologyScreens.text(row["v"]) else { return nil }
            return Facet(value: v, count: TechnologyScreens.int(row["n"]))
        }
    }

    public struct EquipmentRow: Sendable, Equatable, Identifiable, Hashable {
        public var source: String
        public var ref: String
        public var tag: String
        public var name: String
        public var model: String
        public var serial: String
        public var category: String
        public var site: String
        public var assigned: String
        public var status: String
        public var age: Double
        public var lifeYears: Double
        public var dueFY: Int
        public var purchased: String
        public var warrantyEnds: String?
        public var repairs: Double
        public var replacementCost: Double
        public var score: Double
        public var flag: String
        public var id: String { source + "|" + ref + "|" + tag }

        init?(json: JSONValue) {
            guard let tag = TechnologyScreens.text(json["tag"]) else { return nil }
            self.tag = tag
            source = TechnologyScreens.text(json["source"]) ?? ""
            ref = TechnologyScreens.text(json["ref"]) ?? tag
            name = TechnologyScreens.text(json["name"]) ?? tag
            model = TechnologyScreens.text(json["model"]) ?? ""
            serial = TechnologyScreens.text(json["serial"]) ?? ""
            category = TechnologyScreens.text(json["category"]) ?? ""
            site = TechnologyScreens.plain(TechnologyScreens.text(json["site"]))
            assigned = TechnologyScreens.text(json["assigned"]) ?? ""
            status = TechnologyScreens.text(json["status"]) ?? ""
            age = TechnologyScreens.number(json["age"]) ?? 0
            lifeYears = max(1, TechnologyScreens.number(json["life_years"]) ?? 4)
            dueFY = TechnologyScreens.int(json["due_fy"])
            purchased = TechnologyScreens.text(json["purchased"]) ?? ""
            warrantyEnds = TechnologyScreens.text(json["warranty_ends"])
            repairs = TechnologyScreens.number(json["repairs"]) ?? 0
            replacementCost = TechnologyScreens.number(json["replacement_cost"]) ?? 0
            score = TechnologyScreens.number(json["score"]) ?? 0
            flag = TechnologyScreens.text(json["flag"]) ?? ""
        }

        /// A network device the network command center can open.
        public var isNetwork: Bool { source == "network" }

        /// "12.4 of 8 years".
        public var ageWords: String { "\(TechnologyScreens.figure(age)) of \(TechnologyScreens.figure(lifeYears)) years" }

        public var flagTone: String {
            switch flag {
            case "Past expected life": return "bad"
            case "Due this year", "Warranty expired", "Warranty ends in 90 days": return "warn"
            case "OK": return "ok"
            default: return ""
            }
        }

        /// "Until Aug 15, 2027", "Expired" or "None", against today's date.
        public func warrantyWords(today: String) -> String {
            guard let w = warrantyEnds else { return "None" }
            return w >= today ? "Until \(TechnologyScreens.day(w))" : "Expired"
        }
    }

    public struct EquipmentPage: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [EquipmentRow]
        public var total: Int
        public var categories: [Facet]
        public var sites: [Facet]
        public var flags: [Facet]
        public var count: Int
        public var value: Double
        public var pastLife: Int
        public var pastLifeCost: Double
        public var dueNext: Int
        public var dueNextCost: Double
        public var warrantyExpired: Int
        public var warranty90: Int

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            rows = (json["rows"]?.array ?? []).compactMap { EquipmentRow(json: $0) }
            total = TechnologyScreens.int(json["total"])
            categories = TechnologyScreens.facets(json["facets"]?["category"])
            sites = TechnologyScreens.facets(json["facets"]?["site"])
            flags = TechnologyScreens.facets(json["facets"]?["flag"])
            let s = json["summary"]
            count = TechnologyScreens.int(s?["count"])
            value = TechnologyScreens.number(s?["value"]) ?? 0
            pastLife = TechnologyScreens.int(s?["past_life"])
            pastLifeCost = TechnologyScreens.number(s?["past_life_cost"]) ?? 0
            dueNext = TechnologyScreens.int(s?["due_next"])
            dueNextCost = TechnologyScreens.number(s?["due_next_cost"]) ?? 0
            warrantyExpired = TechnologyScreens.int(s?["warranty_expired"])
            warranty90 = TechnologyScreens.int(s?["warranty_90"])
        }
    }

    /// The website's equipment filters.
    public struct EquipmentFilter: Sendable, Equatable {
        public var search = ""
        public var category = ""
        public var site = ""
        public var flag = ""
        public var sort = "score"
        public var page = 0

        public init() {}

        public static let pageSize = 50
        public static let flags = ["Past expected life", "Due this year", "Warranty expired", "Warranty ends in 90 days", "Down or degraded"]
        public static let sorts: [Option] = [Option("score", "Replacement priority"), Option("age", "Oldest"), Option("warranty", "Warranty ending"),
                                             Option("cost", "Most expensive"), Option("tag", "Asset tag")]

        /// equipment_search's arguments: a blank filter is null.
        public var args: JSONValue {
            func or(_ s: String) -> JSONValue { s.isEmpty ? .null : .string(s) }
            return .object(["p_q": or(search.trimmingCharacters(in: .whitespacesAndNewlines)), "p_category": or(category), "p_site": or(site),
                            "p_flag": or(flag), "p_sort": .string(sort), "p_limit": .number(Double(Self.pageSize)),
                            "p_offset": .number(Double(page * Self.pageSize))])
        }

        /// A key that changes whenever the list must be read again.
        public var key: String { [search, category, site, flag, sort, String(page)].joined(separator: "|") }

        public func pages(_ total: Int) -> Int { max(1, Int((Double(total) / Double(Self.pageSize)).rounded(.up))) }
    }

    public static let deviceCategories = ["Chromebook", "Laptop", "Desktop", "Tablet", "Classroom AV", "Printing", "Phone", "Network"]

    /// The website's Add a device form (save_device). Network gear is added by discovery instead.
    public static func addDeviceForm(locations: [Option]) -> Form {
        Form("Add a device", intro: "Add classroom and staff devices here. Switches, access points and battery backups come from discovery, on Network.", fields: [
            Field("tag", "Asset tag", required: true), Field("name", "Name", required: true),
            Field("category", "Category", .choice(deviceCategories.map { Option($0) }), required: true, value: "Chromebook"),
            Field("location", "Campus", .choice(locations)), Field("model", "Model"), Field("serial", "Serial"),
            Field("assigned", "Assigned to", help: "Room, cart or person"),
            Field("purchased", "Purchased", .date, required: true), Field("warranty", "Warranty ends", .date),
            Field("cost", "Cost", .number), Field("replacement", "Replacement cost", .number),
            Field("life", "Expected life (years)", .number, value: "4"),
        ], submit: "Save device", steps: { v in
            guard let tag = answer(v, "tag"), let name = answer(v, "name") else { return nil }
            let life = amount(v["life"]).map { Int($0) } ?? 4
            return [Step(.save_device, .object([
                "p_key": .string(tag), "p_name": .string(name), "p_category": .string(answer(v, "category") ?? "Chromebook"),
                "p_location_key": opt(v, "location"), "p_model": opt(v, "model"), "p_serial": opt(v, "serial"), "p_assigned": opt(v, "assigned"),
                "p_purchased": opt(v, "purchased"), "p_warranty_ends": opt(v, "warranty"), "p_cost": numberArg(v, "cost"),
                "p_replacement_cost": numberArg(v, "replacement"), "p_life_years": .number(Double(life)), "p_status": .string("In service"),
            ]))]
        }, done: { _ in "Device saved." })
    }

    // MARK: - One device (it_device, change_device and it_find_devices, 0786)

    public struct Device: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayChange: Bool
        public var tag: String
        public var name: String
        public var category: String
        public var location: String
        public var site: String
        public var model: String
        public var serial: String
        public var assigned: String
        public var purchased: String
        public var warrantyEnds: String
        public var cost: Double?
        public var replacementCost: Double?
        public var lifeYears: Int
        public var status: String
        public var retiredOn: String
        public var retiredWhy: String
        public var checkedOut: Bool
        /// Where it is while it is lent on a repair ticket (0825).
        public var loaner: String
        public var openTickets: Int
        public var locations: [Option]

        public init(json: JSONValue) {
            func t(_ key: String) -> String { TechnologyScreens.text(json[key]) ?? "" }
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            mayChange = TechnologyScreens.flag(json["may_change"])
            tag = t("tag")
            name = t("name")
            category = t("category")
            location = t("location")
            site = TechnologyScreens.plain(t("site"))
            model = t("model")
            serial = t("serial")
            assigned = t("assigned")
            purchased = t("purchased")
            warrantyEnds = t("warranty_ends")
            cost = TechnologyScreens.number(json["cost"])
            replacementCost = TechnologyScreens.number(json["replacement_cost"])
            lifeYears = max(1, TechnologyScreens.int(json["life_years"]))
            status = t("status")
            retiredOn = t("retired_on")
            retiredWhy = t("retired_why")
            checkedOut = TechnologyScreens.flag(json["checked_out"])
            loaner = t("loaner")
            openTickets = TechnologyScreens.int(json["open_tickets"])
            locations = (json["locations"]?.array ?? []).compactMap { row in
                guard let key = TechnologyScreens.text(row["key"]) else { return nil }
                return Option(key, TechnologyScreens.plain(TechnologyScreens.text(row["name"]) ?? key))
            }
        }

        public var isRetired: Bool { status == "Retired" || status == "Disposed" }
        public var place: String { [site, assigned].filter { !$0.isEmpty }.joined(separator: " · ") }
        public var statusWords: String {
            if !loaner.isEmpty { return status + ". " + loaner }
            return checkedOut ? status + ", checked out to a student" : status
        }
    }

    /// A device in a list the server searched.
    public struct FoundDevice: Sendable, Equatable, Identifiable, Hashable {
        public var tag: String
        public var name: String
        public var detail: String
        public var id: String { tag }

        init?(json: JSONValue) {
            guard let tag = TechnologyScreens.text(json["tag"]) else { return nil }
            self.tag = tag
            name = TechnologyScreens.text(json["name"]) ?? tag
            let place = TechnologyScreens.plain(TechnologyScreens.text(json["site"]))
            let parts: [String] = [place, TechnologyScreens.text(json["assigned"]) ?? "", TechnologyScreens.text(json["serial"]) ?? "", TechnologyScreens.text(json["status"]) ?? ""]
            detail = parts.filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct FoundDevices: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var total: Int
        public var rows: [FoundDevice]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            total = TechnologyScreens.int(json["total"])
            rows = (json["rows"]?.array ?? []).compactMap { FoundDevice(json: $0) }
        }
    }

    /// The devices Equipment leaves out: retired ones, and ones with no purchase date to age.
    public static let otherLists = ["Retired", "No purchase date"]
    public static let otherPageSize = 50

    public static func findArgs(_ search: String, show: String, page: Int = 0) -> JSONValue {
        let words = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return .object(["p_q": words.isEmpty ? .null : .string(words), "p_show": .string(show),
                        "p_limit": .number(Double(otherPageSize)), "p_offset": .number(Double(page * otherPageSize))])
    }

    public static let deviceStatuses = ["In service", "In repair", "Spare", "Lost"]

    static func changeArgs(_ tag: String, _ changes: [String: JSONValue], why: JSONValue = .null) -> JSONValue {
        .object(["p_tag": .string(tag), "p_changes": .object(changes), "p_why": why])
    }

    /// The website's Change form. What is cleared is sent empty, so it is cleared on file too.
    public static func changeDeviceForm(_ d: Device) -> Form {
        func plainNumber(_ n: Double?) -> String { n.map { $0 == $0.rounded() ? String(Int($0)) : String($0) } ?? "" }
        let categories: [String] = deviceCategories.contains(d.category) || d.category.isEmpty ? deviceCategories : [d.category] + deviceCategories
        let statuses: [String] = deviceStatuses.contains(d.status) ? deviceStatuses : [d.status] + deviceStatuses
        return Form("Change \(d.tag)", intro: "What changed, from what and by whom, is kept on record.", fields: [
            Field("name", "Name", required: true, value: d.name),
            Field("category", "Category", .choice(categories.map { Option($0) }), value: d.category),
            Field("location", "Campus", .choice(d.locations), required: true, value: d.location),
            Field("assigned", "Assigned to", help: "Room, cart or person", value: d.assigned),
            Field("status", "Status", .choice(statuses.map { Option($0) }), required: true, value: d.status),
            Field("model", "Model", value: d.model), Field("serial", "Serial", value: d.serial),
            Field("purchased", "Purchased", .date, value: d.purchased), Field("warranty_ends", "Warranty ends", .date, value: d.warrantyEnds),
            Field("cost", "Cost", .number, value: plainNumber(d.cost)), Field("replacement_cost", "Replacement cost", .number, value: plainNumber(d.replacementCost)),
            Field("life_years", "Expected life (years)", .number, value: String(d.lifeYears)), Field("why", "Note for the record"),
        ], submit: "Save changes", steps: { v in
            guard answer(v, "name") != nil else { return nil }
            var changes: [String: JSONValue] = [:]
            for key in ["name", "category", "location", "assigned", "status", "model", "serial", "purchased", "warranty_ends"] { changes[key] = opt(v, key) }
            for key in ["cost", "replacement_cost", "life_years"] { changes[key] = numberArg(v, key) }
            return [Step(.change_device, changeArgs(d.tag, changes, why: opt(v, "why")))]
        }, done: { _ in "\(d.tag) is up to date." })
    }

    public static func retireDeviceForm(_ d: Device) -> Form {
        Form("Retire \(d.tag)", intro: "It leaves Equipment, the replacement plan and check-out. Its tickets stay, and it can be put back.",
             fields: [Field("why", "Why", required: true, help: "Broken and not worth fixing, sold, recycled or replaced")], submit: "Retire it", steps: { v in
            guard let why = answer(v, "why") else { return nil }
            return [Step(.change_device, changeArgs(d.tag, ["status": .string("Retired")], why: .string(why)))]
        }, done: { _ in "\(d.tag) is retired." })
    }

    public static func restoreDeviceForm(_ d: Device) -> Form {
        Form("Put \(d.tag) back in service", submit: "Put it back", steps: { _ in
            [Step(.change_device, changeArgs(d.tag, ["status": .string("In service")]))]
        }, done: { _ in "\(d.tag) is back in service." })
    }

    // MARK: - Supplies

    public struct Supply: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var name: String
        public var onHand: Double
        public var reorderPoint: Double
        public var reorderQty: Double
        public var used90: Double
        public var coverDays: Int?
        public var leadDays: Int
        public var unitCost: Double
        public var openRequest: String?
        public var action: String?
        public var suggestedReorderPoint: Double
        public var rec: Rec
        public var id: String { key }

        init?(json: JSONValue) {
            guard let key = TechnologyScreens.text(json["key"]) else { return nil }
            self.key = key
            name = TechnologyScreens.text(json["name"]) ?? key
            onHand = TechnologyScreens.number(json["on_hand"]) ?? 0
            reorderPoint = TechnologyScreens.number(json["reorder_point"]) ?? 0
            reorderQty = TechnologyScreens.number(json["reorder_qty"]) ?? 0
            used90 = TechnologyScreens.number(json["used90"]) ?? 0
            coverDays = TechnologyScreens.number(json["cover_days"]).map { Int($0) }
            leadDays = TechnologyScreens.int(json["lead_days"])
            unitCost = TechnologyScreens.number(json["unit_cost"]) ?? 0
            openRequest = TechnologyScreens.text(json["open_req"])
            action = TechnologyScreens.text(json["action"])
            suggestedReorderPoint = TechnologyScreens.number(json["suggested_reorder_point"]) ?? 0
            rec = Rec(json: json["rec"]) ?? Rec(verdict: "Healthy")
        }

        /// "176 on hand · reorder at 60".
        public var stockWords: String {
            "\(TechnologyScreens.figure(onHand)) on hand · reorder at \(TechnologyScreens.figure(reorderPoint))"
        }

        /// "660 days of stock; delivery takes 7 days".
        public var coverWords: String {
            "\(coverDays.map { String($0) } ?? "—") days of stock; delivery takes \(TechnologyScreens.count(leadDays, "day", "days"))"
        }

        /// Stock runs out before a new order could arrive.
        public var short: Bool { (coverDays ?? Int.max) <= leadDays }
    }

    public struct UsedSupply: Sendable, Equatable, Identifiable, Hashable {
        public var ticket: String
        public var supply: String
        public var qty: Double
        public var unitCost: Double
        public var by: String
        public var at: String
        public var id: String { ticket + supply + at }

        /// "1 used on IT-1020 · $18.50 · Field Technician, Dec 7, 2026".
        public var words: String {
            "\(TechnologyScreens.figure(qty)) used on \(ticket) · \(TechnologyScreens.money(qty * unitCost, cents: true)) · \([by, TechnologyScreens.day(at)].filter { !$0.isEmpty }.joined(separator: ", "))"
        }
    }

    public struct Supplies: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var items: [Supply]
        public var used: [UsedSupply]
        public var canRequest: Bool
        public var canAdjust: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            items = (json["items"]?.array ?? []).compactMap { Supply(json: $0) }
            used = (json["used"]?.array ?? []).compactMap { row in
                guard let ticket = TechnologyScreens.text(row["ticket"]) else { return nil }
                return UsedSupply(ticket: ticket, supply: TechnologyScreens.text(row["supply"]) ?? "", qty: TechnologyScreens.number(row["qty"]) ?? 0,
                                  unitCost: TechnologyScreens.number(row["unit_cost"]) ?? 0,
                                  by: TechnologyScreens.plain(TechnologyScreens.text(row["by"])).replacingOccurrences(of: "Demo ", with: ""),
                                  at: TechnologyScreens.text(row["at"]) ?? "")
            }
            canRequest = TechnologyScreens.flag(json["can_request"])
            canAdjust = TechnologyScreens.flag(json["can_adjust"])
        }

        public var needAction: [Supply] { items.filter { $0.action != nil } }
        public var reorderNow: Int { items.filter { $0.rec.verdict == "Reorder now" }.count }
        public var onOrder: Int { items.filter { $0.openRequest != nil }.count }
        public var stockValue: Double { items.reduce(0) { $0 + $1.onHand * $1.unitCost } }

        /// The website shows Request on a supply whose recommendation is to restock.
        public func mayRequest(_ s: Supply) -> Bool { s.action == "restock" && canRequest }
        /// And Adjust when the reorder point no longer fits how fast it is used.
        public func mayAdjust(_ s: Supply) -> Bool { canAdjust && (s.action == "adjust" || s.rec.verdict == "Reorder soon") }
    }

    /// Request a restock (request_restock): it goes to the IT Director, then Finance, then the IT purchaser.
    public static func restockForm(_ s: Supply) -> Form {
        Form("Request \(s.name)", intro: "The request follows the usual path: the IT Director, then Finance, then whoever has IT purchasing rights.",
             fields: [Field("qty", "Quantity", .number, required: true, value: figure(s.reorderQty))],
             submit: "Send to the IT Director", steps: { v in
            guard let qty = amount(v["qty"]), qty > 0 else { return nil }
            return [Step(.request_restock, .object(["p_item_key": .string(s.key), "p_qty": .number(qty)]))]
        }, done: { r in "\(TechnologyScreens.text(r["requisition"]) ?? "The request") went to the IT Director with a budget recommendation." })
    }

    /// Adjust stock after a count (adjust_it_stock), starting from what the website suggests.
    public static func adjustForm(_ s: Supply) -> Form {
        let overstocked = s.rec.verdict == "Overstocked"
        let point = max(s.suggestedReorderPoint, s.action == "adjust" && overstocked ? s.reorderPoint : 0)
        let qty = overstocked ? max(1, (s.reorderQty / 2).rounded()) : s.reorderQty
        return Form("Adjust \(s.name)", intro: "Suggested from 90 days of use and \(count(s.leadDays, "day", "days")) for delivery. Changes are written to the audit log.",
                    fields: [Field("on_hand", "On hand (count)", .number, required: true, value: figure(s.onHand)),
                             Field("point", "Reorder at", .number, required: true, value: figure(point > 0 ? point : s.reorderPoint)),
                             Field("qty", "Order quantity", .number, required: true, value: figure(qty))],
                    submit: "Save", steps: { v in
            guard let onHand = amount(v["on_hand"]), let point = amount(v["point"]), let qty = amount(v["qty"]) else { return nil }
            return [Step(.adjust_it_stock, .object(["p_item_key": .string(s.key), "p_on_hand": .number(onHand),
                                                    "p_reorder_point": .number(point), "p_reorder_qty": .number(qty)]))]
        }, done: { _ in "Stock updated." })
    }

    // MARK: - Replacement plan

    /// The website's five spend groups, always in this order.
    public static let groups = ["Network", "Wireless", "Power", "Servers", "Devices and classroom"]

    public static func group(_ category: String) -> String {
        switch category {
        case "Network": return "Network"
        case "Wireless": return "Wireless"
        case "Power": return "Power"
        case "Server": return "Servers"
        default: return "Devices and classroom"
        }
    }

    /// A category breakdown folded into the five groups, in their order.
    public static func byGroup(_ json: JSONValue?) -> [Double] {
        var out = Array(repeating: 0.0, count: groups.count)
        for (k, v) in json?.object ?? [:] {
            if let i = groups.firstIndex(of: group(k)) { out[i] += number(v) ?? 0 }
        }
        return out
    }

    public struct SpendYear: Sendable, Equatable, Identifiable, Hashable {
        public var label: String
        public var sub: String
        public var groups: [Double]
        public var total: Double { groups.reduce(0, +) }
        public var id: String { label }
    }

    public struct SiteBacklog: Sendable, Equatable, Identifiable, Hashable {
        public var site: String
        public var backlog: Int
        public var backlogCost: Double
        public var dueCost: Double
        public var id: String { site }
    }

    public struct Forecast: Sendable, Equatable {
        public var currentFY: Int
        public var backlogCost: Double
        public var backlogCount: Int
        public var critical: Int
        public var years: [SpendYear]
        public var due5: Double
        public var bySite: [SiteBacklog]
        public var topRisk: [EquipmentRow]

        public init(json: JSONValue?) {
            currentFY = TechnologyScreens.int(json?["current_fy"])
            backlogCost = TechnologyScreens.number(json?["backlog"]?["cost"]) ?? 0
            backlogCount = TechnologyScreens.int(json?["backlog"]?["count"])
            critical = TechnologyScreens.int(json?["backlog"]?["critical"])
            let ys = json?["years"]?.array ?? []
            due5 = ys.reduce(0) { $0 + (TechnologyScreens.number($1["cost"]) ?? 0) }
            years = [SpendYear(label: "Backlog", sub: "past life now", groups: TechnologyScreens.byGroup(json?["backlog_by_category"]))]
                + ys.map { y in
                    SpendYear(label: "FY\(TechnologyScreens.int(y["fy"]))", sub: TechnologyScreens.count(TechnologyScreens.int(y["count"]), "item", "items"),
                              groups: TechnologyScreens.byGroup(y["by_category"]))
                }
            bySite = (json?["by_site"]?.array ?? []).prefix(12).compactMap { row in
                guard let site = TechnologyScreens.text(row["site"]) else { return nil }
                return SiteBacklog(site: TechnologyScreens.plain(site), backlog: TechnologyScreens.int(row["backlog"]),
                                   backlogCost: TechnologyScreens.number(row["backlog_cost"]) ?? 0, dueCost: TechnologyScreens.number(row["due_cost"]) ?? 0)
            }
            topRisk = (json?["top_risk"]?.array ?? []).compactMap { EquipmentRow(json: $0) }
        }

        /// The yearly spend that clears the backlog and keeps pace over five years, rounded up to the thousand.
        public var needPerYear: Double { ((backlogCost + due5) / 5 / 1000).rounded(.up) * 1000 }
        public var maxYear: Double { max(1, years.map(\.total).max() ?? 1) }
    }

    public struct PlanYear: Sendable, Equatable, Identifiable, Hashable {
        public var fy: Int
        public var budget: Double
        public var planned: Double
        public var count: Int
        public var id: Int { fy }
    }

    public struct Plan: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var startFY: Int
        public var horizon: Int
        public var budget: Double
        public var strategy: String
        public var status: String
        public var created: String
        public var years: [PlanYear]
        public var funded: Double
        public var unfunded: Double
        public var unfundedCount: Int
        public var backlogClearedFY: Int?
        public var neededPerYear: Double
        public var items: Int
        public var rec: Rec?

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            name = TechnologyScreens.text(json["name"]) ?? id
            startFY = TechnologyScreens.int(json["start_fy"])
            horizon = TechnologyScreens.int(json["horizon_years"])
            budget = TechnologyScreens.number(json["annual_budget"]) ?? 0
            strategy = TechnologyScreens.text(json["strategy"]) ?? ""
            status = TechnologyScreens.text(json["status"]) ?? ""
            created = TechnologyScreens.text(json["created_at"]) ?? ""
            let s = json["summary"]
            years = (s?["years"]?.array ?? []).map { y in
                PlanYear(fy: TechnologyScreens.int(y["fy"]), budget: TechnologyScreens.number(y["budget"]) ?? 0,
                         planned: TechnologyScreens.number(y["planned"]) ?? 0, count: TechnologyScreens.int(y["count"]))
            }
            funded = TechnologyScreens.number(s?["funded"]) ?? 0
            unfunded = TechnologyScreens.number(s?["unfunded"]) ?? 0
            unfundedCount = TechnologyScreens.int(s?["unfunded_count"])
            backlogClearedFY = TechnologyScreens.number(s?["backlog_cleared_fy"]).map { Int($0) }
            neededPerYear = TechnologyScreens.number(s?["needed_per_year"]) ?? 0
            items = TechnologyScreens.int(s?["items"])
            rec = Rec(json: json["recommendation"])
        }

        /// "$500,000 a year for 3 years, starting FY2027".
        public var budgetWords: String {
            "\(TechnologyScreens.money(budget)) a year for \(TechnologyScreens.count(horizon, "year", "years")), starting FY\(startFY)"
        }

        public var backlogWords: String {
            if let fy = backlogClearedFY { return "FY\(fy)" }
            return unfunded > 0 ? "Not in this plan" : "Nothing past life"
        }

        /// Adopting a plan the recommendation calls underfunded needs a written reason.
        public var adoptNeedsReason: Bool { rec?.verdict == "Underfunded" }
    }

    public struct Replacement: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var forecast: Forecast
        public var plans: [Plan]
        public var canBuild: Bool
        public var canArchive: Bool
        public var canAdopt: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            forecast = Forecast(json: json["forecast"])
            plans = (json["plans"]?.array ?? []).compactMap { Plan(json: $0) }
            canBuild = TechnologyScreens.flag(json["can_build"])
            canArchive = TechnologyScreens.flag(json["can_archive"])
            canAdopt = TechnologyScreens.flag(json["can_adopt"])
        }
    }

    public struct PlanLine: Sendable, Equatable, Identifiable, Hashable {
        public var tag: String
        public var name: String
        public var category: String
        public var site: String
        public var dueFY: Int
        public var fy: Int?
        public var cost: Double
        public var score: Double
        public var reason: String
        public var id: String { tag + "|" + String(fy ?? 0) }

        /// "FY2028" or "Unfunded".
        public var plannedWords: String { fy.map { "FY\($0)" } ?? "Unfunded" }
    }

    public struct PlanLines: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var lines: [PlanLine]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            lines = (json["lines"]?.array ?? []).compactMap { row in
                guard let tag = TechnologyScreens.text(row["tag"]) else { return nil }
                return PlanLine(tag: tag, name: TechnologyScreens.text(row["name"]) ?? "", category: TechnologyScreens.text(row["category"]) ?? "",
                                site: TechnologyScreens.plain(TechnologyScreens.text(row["site"])), dueFY: TechnologyScreens.int(row["due_fy"]),
                                fy: TechnologyScreens.number(row["fy"]).map { Int($0) }, cost: TechnologyScreens.number(row["cost"]) ?? 0,
                                score: TechnologyScreens.number(row["score"]) ?? 0, reason: TechnologyScreens.text(row["reason"]) ?? "")
            }
        }

        /// The years the plan funds, in the order the website's chips show them (unfunded first, when there is any).
        public var years: [Int?] {
            var seen: [Int?] = []
            for l in lines where !seen.contains(where: { $0 == l.fy }) { seen.append(l.fy) }
            return seen
        }

        public func lines(in fy: Int?) -> [PlanLine] { lines.filter { $0.fy == fy } }
    }

    /// The website's Build plan form (create_replacement_plan).
    public static func buildPlanForm(_ f: Forecast) -> Form {
        Form("Build a plan", intro: "The plan schedules everything past its life or coming due within the plan, in priority order, into the first year with budget left. Whatever doesn't fit shows as unfunded.",
             fields: [Field("name", "Plan name", required: true, value: "FY\(f.currentFY) technology refresh"),
                      Field("budget", "Yearly budget", .number, required: true, value: String(Int(f.needPerYear))),
                      Field("years", "Years", .choice(["3", "4", "5", "6", "7"].map { Option($0) }), required: true, value: "5"),
                      Field("order", "Order", .choice([Option("Risk first"), Option("Oldest first")]), required: true, value: "Risk first")],
             submit: "Build plan", steps: { v in
            guard let name = answer(v, "name"), let budget = amount(v["budget"]), budget >= 0, let years = amount(v["years"]) else { return nil }
            return [Step(.create_replacement_plan, .object(["p_name": .string(name), "p_annual_budget": .number(budget),
                                                            "p_years": .number(years), "p_strategy": .string(answer(v, "order") ?? "Risk first")]))]
        }, done: { r in "\(TechnologyScreens.text(r["plan"]) ?? "The plan") built. Check the recommendation before adopting it." })
    }

    /// Adopt a plan (adopt_replacement_plan). Against an "underfunded" recommendation, a reason is kept in the audit log.
    public static func adoptForm(_ p: Plan) -> Form {
        let reasonNeeded = p.adoptNeedsReason
        return Form("Adopt \(p.id)", intro: reasonNeeded
                    ? "The recommendation is not to adopt this plan at this budget. Your reason is kept in the audit log."
                    : "Adopting it replaces the plan adopted now, which is archived.",
                    fields: reasonNeeded ? [Field("note", "Why adopt it as funded?", .longText, required: true)] : [],
                    submit: "Adopt plan", confirm: "Adopt \(p.name)? The plan adopted now is archived.", steps: { v in
            if reasonNeeded, answer(v, "note") == nil { return nil }
            return [Step(.adopt_replacement_plan, .object(["p_plan": .string(p.id), "p_note": opt(v, "note")]))]
        }, done: { _ in "Plan adopted. The previous plan was archived." })
    }

    public static func archiveForm(_ p: Plan) -> Form {
        Form("Archive \(p.id)", intro: "An archived plan leaves this screen. Its lines are kept.", submit: "Archive",
             confirm: "Archive \(p.name)?", steps: { _ in [Step(.archive_replacement_plan, .object(["p_plan": .string(p.id)]))] },
             done: { _ in "Plan archived." })
    }

    // MARK: - Purchasing

    public struct Request: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var amount: Double
        public var status: String
        public var note: String
        public var stage: String
        public var vendor: String
        public var account: String
        public var qty: Double?
        public var unitCost: Double?
        public var requestedBy: String
        public var po: String?
        public var confirmation: String?
        public var created: String
        public var rec: Rec?
        /// The person's own to-do for this request, "source|key", when it is on their list.
        public var todo: String?
        /// Asked for while Business and Finance was off, so the district's own purchasing office orders it.
        public var outside: Bool

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            outside = TechnologyScreens.flag(json["outside"])
            title = TechnologyScreens.text(json["title"]) ?? id
            amount = TechnologyScreens.number(json["amount"]) ?? 0
            status = TechnologyScreens.text(json["status"]) ?? ""
            note = TechnologyScreens.text(json["note"]) ?? ""
            stage = TechnologyScreens.text(json["stage"]) ?? ""
            vendor = TechnologyScreens.plain(TechnologyScreens.text(json["vendor"]))
            account = TechnologyScreens.plain(TechnologyScreens.text(json["account"]))
            qty = TechnologyScreens.number(json["qty"])
            unitCost = TechnologyScreens.number(json["unit_cost"])
            requestedBy = TechnologyScreens.plain(TechnologyScreens.text(json["requested_by"]))
            po = TechnologyScreens.text(json["po"])
            confirmation = TechnologyScreens.text(json["confirmation"])
            created = TechnologyScreens.text(json["created_at"]) ?? ""
            rec = Rec(json: json["rec"])
            todo = TechnologyScreens.text(json["todo"])
        }

        /// "REQ-1012 · PO-2305".
        public var refWords: String { [id, po ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }

        /// "Lone Star Technology Supply · 60 at $7.90".
        public var detailWords: String {
            var parts = [vendor, account].filter { !$0.isEmpty }
            if let qty, let unitCost { parts.append("\(TechnologyScreens.figure(qty)) at \(TechnologyScreens.money(unitCost, cents: true))") }
            return parts.joined(separator: " · ")
        }

        public var stepsDone: Int { TechnologyScreens.stepsDone(stage) }

        /// The person's to-do, to open on the decision card, when it is theirs.
        public var workItem: WorkItem? {
            guard let todo, let bar = todo.firstIndex(of: "|") else { return nil }
            let source = String(todo[..<bar]), key = String(todo[todo.index(after: bar)...])
            return WorkItem(source: source, stack: source == "finance.needs_me" ? "finance" : "technology", key: key,
                            title: (source == "finance.needs_me" ? "Approve a requisition: " : "Approve a department purchase: ") + title,
                            detail: "\(TechnologyScreens.money(amount, cents: true)) for \(vendor.isEmpty ? "no vendor" : vendor).", due: nil, link: nil)
        }
    }

    public struct Purchasing: Sendable, Equatable {
        public var allowed: Bool
        /// Business and Finance is off (0522): the district's own purchasing office places the orders.
        public var outside: Bool
        public var reason: String?
        public var requests: [Request]
        public var canApprove: Bool
        public var finance: Bool
        public var canPlace: Bool
        public var canReceive: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            requests = (json["requests"]?.array ?? []).compactMap { Request(json: $0) }
            outside = TechnologyScreens.flag(json["outside"])
            canApprove = TechnologyScreens.flag(json["can_approve"])
            finance = TechnologyScreens.flag(json["finance"])
            canPlace = TechnologyScreens.flag(json["can_place"])
            canReceive = TechnologyScreens.flag(json["can_receive"])
        }

        public func at(_ stage: String) -> [Request] { requests.filter { $0.stage == stage } }
        public var finished: [Request] { requests.filter { ["received", "returned", "stopped"].contains($0.stage) } }

        /// Who has the next step, when it isn't this person, in plain words.
        public func waitingWords(_ r: Request) -> String? {
            switch r.stage {
            case "department": return canApprove ? nil : "Waiting for the IT Director."
            case "finance": return finance ? nil : "Waiting for Purchasing in the Business Office."
            case "order": return canPlace || r.outside ? nil : "Waiting for someone with IT purchasing rights."
            case "ordered": return canReceive ? nil : "Waiting to be received when it arrives."
            default: return nil
            }
        }
    }

    /// Receive an order when it arrives (receive_po): stock restocks and Accounts Payable can match the invoice.
    public static func receiveForm(_ r: Request) -> Form? {
        guard let po = r.po else { return nil }
        return Form("Receive \(po)", intro: "Receive it when it arrives. Stock restocks automatically and Accounts Payable can match the invoice.",
                    fields: [Field("note", "Note", help: "For example: arrived complete")], submit: "Receive",
                    confirm: "Receive \(po) (\(r.title))? Stock restocks and Accounts Payable can match the invoice.", steps: { v in
            [Step(.receive_po, .object(["p_po": .string(po), "p_note": opt(v, "note")]))]
        }, done: { _ in "Received. Stock restocked." })
    }

    // MARK: - Network

    public struct NetIncident: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var node: String
        public var kind: String
        public var severity: String
        public var hostname: String
        public var nodeKind: String
        public var site: String
        public var closet: String
        public var message: String
        public var started: String
        public var suppressed: Int
        public var acknowledged: Bool
        public var ticket: String?

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            node = TechnologyScreens.text(json["node"]) ?? ""
            kind = TechnologyScreens.text(json["kind"]) ?? ""
            severity = TechnologyScreens.text(json["severity"]) ?? ""
            hostname = TechnologyScreens.text(json["hostname"]) ?? ""
            nodeKind = TechnologyScreens.text(json["node_kind"]) ?? ""
            site = TechnologyScreens.plain(TechnologyScreens.text(json["site"]))
            closet = TechnologyScreens.text(json["closet"]) ?? ""
            message = TechnologyScreens.text(json["message"]) ?? ""
            started = TechnologyScreens.text(json["started_at"]) ?? ""
            suppressed = TechnologyScreens.int(json["suppressed"])
            acknowledged = TechnologyScreens.flag(json["acknowledged"])
            ticket = TechnologyScreens.text(json["ticket"])
        }

        public var tone: String { severity == "Critical" ? "bad" : "warn" }
        /// "Founders High · IDF-3 · Access switch".
        public var placeWords: String { [site, closet, nodeKind].filter { !$0.isEmpty }.joined(separator: " · ") }
        public var foldedWords: String? { suppressed > 0 ? "\(TechnologyScreens.count(suppressed, "dependent alert", "dependent alerts")) folded in" : nil }
    }

    public struct NetSite: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var key: String
        public var name: String
        public var nodes: Int
        public var down: Int
        public var degraded: Int
        public var onBattery: Int
        public var clients: Int
        public var lat: Double?
        public var lng: Double?

        public var problems: Int { down + degraded + onBattery }
        public var tone: String { down > 0 || onBattery > 0 ? "bad" : (degraded > 0 ? "warn" : "ok") }
        /// "42 devices · 466 clients · 1 down".
        public var words: String {
            var parts = [TechnologyScreens.count(nodes, "device", "devices")]
            if clients > 0 { parts.append(TechnologyScreens.count(clients, "client", "clients")) }
            if down > 0 { parts.append("\(down) down") }
            if degraded > 0 { parts.append("\(degraded) degraded") }
            if onBattery > 0 { parts.append("\(onBattery) on battery") }
            return parts.joined(separator: " · ")
        }
    }

    public struct UPSLine: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var hostname: String
        public var site: String
        public var closet: String
        public var model: String
        public var capacityVA: Int
        public var loadPct: Double
        public var protects: Int
        /// Nil until its battery's install date is entered.
        public var ageMonths: Int?
        public var lifeMonths: Int
        public var healthPct: Int
        public var projectedMin: Int?
        public var selfTest: String
        public var rec: Rec?

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            hostname = TechnologyScreens.text(json["hostname"]) ?? ""
            site = TechnologyScreens.plain(TechnologyScreens.text(json["site"]))
            closet = TechnologyScreens.text(json["closet"]) ?? ""
            model = TechnologyScreens.text(json["model"]) ?? ""
            capacityVA = TechnologyScreens.int(json["capacity_va"])
            loadPct = TechnologyScreens.number(json["load_pct"]) ?? 0
            let e = json["eval"]
            protects = TechnologyScreens.int(e?["protects"])
            ageMonths = TechnologyScreens.number(e?["age_months"]).map { Int($0) }
            lifeMonths = TechnologyScreens.int(json["battery_life_months"])
            healthPct = TechnologyScreens.int(e?["health_pct"])
            projectedMin = (TechnologyScreens.number(e?["projected_min"]) ?? TechnologyScreens.number(json["proj"])).map { Int($0) }
            selfTest = TechnologyScreens.text(json["self_test_result"]) ?? ""
            rec = Rec(json: e?["rec"])
        }

        public var placeWords: String {
            [site, closet, capacityVA > 0 ? "\(capacityVA) VA" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }

        /// "71% load · 7 devices · battery 51 of 48 months, 39% · about 3 minutes".
        public var detailWords: String {
            var parts: [String] = []
            if loadPct > 0 { parts.append("\(Int(loadPct.rounded()))% load") }
            if protects > 0 { parts.append(TechnologyScreens.count(protects, "device", "devices")) }
            if lifeMonths > 0 && ageMonths != nil { parts.append("battery \(ageMonths ?? 0) of \(lifeMonths) months, \(healthPct)%") }
            parts.append(projectedMin.map { "about \(TechnologyScreens.count($0, "minute", "minutes"))" } ?? "runtime not reported")
            return parts.joined(separator: " · ")
        }
    }

    public struct NetLink: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var a: String
        public var b: String
        public var site: String
        public var util: Int
        public var media: String
        public var speedMbps: Double

        public var words: String { "\(a) to \(b) · \(TechnologyScreens.speed(speedMbps)) \(media)" }
        public var tone: String { util >= 85 ? "bad" : (util >= 60 ? "warn" : "") }
    }

    /// "10 Gbps", "1 Gbps", "500 Mbps".
    public static func speed(_ mbps: Double) -> String {
        mbps >= 1000 ? "\(figure((mbps / 100).rounded() / 10)) Gbps" : "\(Int(mbps.rounded())) Mbps"
    }

    public struct NetOverview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var demo: Bool
        /// Something is checking whether the devices are up. A district's own list from discovery isn't watched (0786).
        public var watched: Bool
        public var canManage: Bool
        public var health: Double
        public var availability: Double
        public var total: Int
        public var up: Int
        public var down: Int
        public var unreachable: Int
        public var degraded: Int
        public var maintenance: Int
        public var sitesCount: Int
        public var clients: Int
        public var wanMbps: Double
        public var wanCapacity: Double
        public var upsTotal: Int
        public var upsOnBattery: Int
        public var upsLow: Int
        public var upsDue: Int
        public var incidents: [NetIncident]
        public var sites: [NetSite]
        public var topLinks: [NetLink]
        public var upsWatch: [UPSLine]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            demo = TechnologyScreens.flag(json["demo"])
            watched = json["watched"]?.bool ?? demo
            canManage = TechnologyScreens.flag(json["can_manage"])
            health = TechnologyScreens.number(json["health"]) ?? 0
            availability = TechnologyScreens.number(json["availability"]) ?? 0
            let c = json["counts"]
            total = TechnologyScreens.int(c?["total"])
            up = TechnologyScreens.int(c?["up"])
            down = TechnologyScreens.int(c?["down"])
            unreachable = TechnologyScreens.int(c?["unreachable"])
            degraded = TechnologyScreens.int(c?["degraded"])
            maintenance = TechnologyScreens.int(c?["maintenance"])
            sitesCount = TechnologyScreens.int(c?["sites"])
            clients = TechnologyScreens.int(c?["clients"])
            wanMbps = TechnologyScreens.number(json["wan"]?["mbps"]) ?? 0
            wanCapacity = TechnologyScreens.number(json["wan"]?["capacity"]) ?? 0
            upsTotal = TechnologyScreens.int(json["ups"]?["total"])
            upsOnBattery = TechnologyScreens.int(json["ups"]?["on_battery"])
            upsLow = TechnologyScreens.int(json["ups"]?["low"])
            upsDue = TechnologyScreens.int(json["ups"]?["battery_due"])
            incidents = (json["incidents"]?.array ?? []).compactMap { NetIncident(json: $0) }
            sites = (json["sites"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                return NetSite(id: id, key: TechnologyScreens.text(row["key"]) ?? "", name: TechnologyScreens.plain(TechnologyScreens.text(row["name"])),
                               nodes: TechnologyScreens.int(row["nodes"]), down: TechnologyScreens.int(row["down"]),
                               degraded: TechnologyScreens.int(row["degraded"]), onBattery: TechnologyScreens.int(row["on_battery"]),
                               clients: TechnologyScreens.int(row["clients"]), lat: TechnologyScreens.number(row["lat"]),
                               lng: TechnologyScreens.number(row["lng"]))
            }
            topLinks = (json["top_links"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                return NetLink(id: id, a: TechnologyScreens.text(row["a"]) ?? "", b: TechnologyScreens.text(row["b"]) ?? "",
                               site: TechnologyScreens.plain(TechnologyScreens.text(row["site"])), util: TechnologyScreens.int(row["util"]),
                               media: TechnologyScreens.text(row["media"]) ?? "", speedMbps: TechnologyScreens.number(row["speed_mbps"]) ?? 0)
            }
            upsWatch = (json["ups_watch"]?.array ?? []).compactMap { UPSLine(json: $0) }
        }

        /// Problem campuses first, as the website's command center sorts them.
        public var sitesProblemsFirst: [NetSite] {
            sites.sorted { ($0.problems > 0 ? 0 : 1, $0.name) < ($1.problems > 0 ? 0 : 1, $1.name) }
        }

        /// "2,621 of 2,638 devices up".
        public var upWords: String { "\(up) of \(total) devices up" }
        public var problemWords: String { "\(down) down · \(unreachable) unreachable behind them · \(degraded) degraded" }
        public var wanWords: String { "\(TechnologyScreens.speed(wanMbps)) of \(TechnologyScreens.speed(wanCapacity)) internet capacity in use" }
        public var upsWords: String {
            "\(upsTotal) UPS · \(upsOnBattery) on battery · \(upsLow) under 10 minutes · \(upsDue) batteries due"
        }

        public static let demoWords = "Sample data: this demo network is made up and changes every few seconds. In a district, the collector finds and lists your gear; K12 Stack doesn't check yet whether each device is up."
        public static let notWatched = "K12 Stack keeps the list your collector finds. It doesn't check whether the devices are up, so there is no health, uptime or alert to show."
    }

    public struct NetDevice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var hostname: String
        public var kind: String
        public var vendor: String
        public var model: String
        public var site: String
        public var closet: String
        public var ip: String
        public var mac: String
        public var status: String
        public var statusSince: String
        public var clients: Int?
        public var cpu: Double?
        public var parent: String
        public var ups: String

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            hostname = TechnologyScreens.text(json["hostname"]) ?? ""
            kind = TechnologyScreens.text(json["kind"]) ?? ""
            vendor = TechnologyScreens.text(json["vendor"]) ?? ""
            model = TechnologyScreens.text(json["model"]) ?? ""
            site = TechnologyScreens.plain(TechnologyScreens.text(json["site"]))
            closet = TechnologyScreens.text(json["closet"]) ?? ""
            ip = TechnologyScreens.text(json["ip"]) ?? ""
            mac = TechnologyScreens.text(json["mac"]) ?? ""
            status = TechnologyScreens.text(json["status"]) ?? ""
            statusSince = TechnologyScreens.text(json["status_since"]) ?? ""
            clients = TechnologyScreens.number(json["clients"]).map { Int($0) }
            cpu = TechnologyScreens.number(json["cpu"])
            parent = TechnologyScreens.text(json["parent"]) ?? ""
            ups = TechnologyScreens.text(json["ups"]) ?? ""
        }

        public var tone: String { TechnologyScreens.statusTone(status) }
        public var placeWords: String { [site, closet].filter { !$0.isEmpty }.joined(separator: " · ") }
        /// "Access point · Aruba AP-535 · 10.11.100.16".
        public var detailWords: String {
            [kind, [vendor, model].filter { !$0.isEmpty }.joined(separator: " "), ip].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        public var loadWords: String {
            if kind == "Access point" { return clients.map { TechnologyScreens.count($0, "client", "clients") } ?? "" }
            return cpu.map { "CPU \(Int($0.rounded()))%" } ?? ""
        }
    }

    /// The status colors the website uses.
    public static func statusTone(_ status: String) -> String {
        switch status {
        case "Up": return "ok"
        case "Degraded", "Maintenance": return "warn"
        case "Not checked": return ""
        default: return "bad"
        }
    }

    public struct NetSearch: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [NetDevice]
        public var total: Int
        public var kinds: [Facet]
        public var statuses: [Facet]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            rows = (json["rows"]?.array ?? []).compactMap { NetDevice(json: $0) }
            total = TechnologyScreens.int(json["total"])
            kinds = TechnologyScreens.facets(json["facets"]?["kind"])
            statuses = TechnologyScreens.facets(json["facets"]?["status"])
        }
    }

    /// The network's device search (net_search): a blank filter is null. Fifty to a page, as on the website.
    public static func netSearchArgs(search: String, site: String, kind: String, status: String, page: Int) -> JSONValue {
        func or(_ s: String) -> JSONValue { s.isEmpty ? .null : .string(s) }
        return .object(["p_q": or(search.trimmingCharacters(in: .whitespacesAndNewlines)), "p_site": or(site), "p_kind": or(kind),
                        "p_status": or(status), "p_limit": .number(50), "p_offset": .number(Double(page * 50))])
    }

    public struct UPSList: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [UPSLine]
        public var verdicts: [Facet]
        public var total: Int
        public var protected: Int
        public var onBattery: Int
        /// Nil when no unit reports its runtime.
        public var minRuntime: Int?
        public var medianRuntime: Int
        public var replace: Int
        public var replaceCost: Double
        public var plan: Int
        public var planCost: Double

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            rows = (json["rows"]?.array ?? []).compactMap { UPSLine(json: $0) }
            verdicts = TechnologyScreens.facets(json["facets"])
            let s = json["summary"]
            total = TechnologyScreens.int(s?["total"])
            protected = TechnologyScreens.int(s?["protected"])
            onBattery = TechnologyScreens.int(s?["on_battery"])
            minRuntime = TechnologyScreens.number(s?["min_runtime"]).map { Int($0) }
            medianRuntime = TechnologyScreens.int(s?["median_runtime"])
            replace = TechnologyScreens.int(s?["replace"])
            replaceCost = TechnologyScreens.number(s?["replace_cost"]) ?? 0
            plan = TechnologyScreens.int(s?["plan"])
            planCost = TechnologyScreens.number(s?["plan_cost"]) ?? 0
        }
    }

    public static func upsArgs(search: String, site: String, verdict: String) -> JSONValue {
        func or(_ s: String) -> JSONValue { s.isEmpty ? .null : .string(s) }
        return .object(["p_q": or(search.trimmingCharacters(in: .whitespacesAndNewlines)), "p_site": or(site), "p_verdict": or(verdict)])
    }

    public struct NodeEvent: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var message: String
        public var started: String
        public var ended: String?
        public var upstream: Bool
        public var hostname: String

        /// Still open, on this device itself, and not a configuration change: the website offers a ticket for it.
        public var actionable: Bool { ended == nil && !upstream && kind != "Config change" }
    }

    public struct NodeLink: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var other: String
        public var otherID: String
        public var port: String
        public var otherPort: String
        public var media: String
        public var carrier: String
        public var speed: Double
        public var util: Int

        public var words: String {
            [[port, otherPort].filter { !$0.isEmpty }.joined(separator: " to "), [media, carrier].filter { !$0.isEmpty }.joined(separator: " · "),
             TechnologyScreens.speed(speed), "\(util)% used"].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    public struct Hop: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var hostname: String
        public var status: String
    }

    public struct Fact: Sendable, Equatable, Hashable, Identifiable {
        public var label: String
        public var value: String
        public var id: String { label }
    }

    /// One device in the command center (net_node), with what the website's inspector shows.
    public struct Node: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var hostname: String
        public var kind: String
        public var status: String
        public var statusSince: String
        public var site: String
        public var closet: String
        public var rack: String
        public var path: [Hop]
        public var uptime24: Double?
        public var uptime7: Double?
        public var uptime30: Double?
        public var clients: Int?
        public var cpu: Double?
        public var details: [Fact]
        public var upsHost: String?
        public var upsID: String?
        public var upsMinutes: Int?
        public var upsSelf: Bool
        public var upsCapacity: Int?
        public var upsBattery: String
        public var upsLife: Int
        public var upsRec: Rec?
        public var protects: [String]
        public var lifecycle: Rec?
        public var lifecycleWords: String
        public var links: [NodeLink]
        public var events: [NodeEvent]
        public var canManage: Bool


        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            let n = json["node"]
            id = TechnologyScreens.text(n?["id"]) ?? ""
            hostname = TechnologyScreens.text(n?["hostname"]) ?? ""
            kind = TechnologyScreens.text(n?["kind"]) ?? ""
            status = TechnologyScreens.text(n?["status"]) ?? ""
            statusSince = TechnologyScreens.text(n?["status_since"]) ?? ""
            site = TechnologyScreens.plain(TechnologyScreens.text(json["site"]?["name"]))
            closet = TechnologyScreens.text(n?["closet"]) ?? ""
            rack = TechnologyScreens.text(n?["rack"]) ?? ""
            path = (json["path"]?.array ?? []).compactMap { p in
                guard let id = TechnologyScreens.text(p["id"]) else { return nil }
                return Hop(id: id, hostname: TechnologyScreens.text(p["hostname"]) ?? "", status: TechnologyScreens.text(p["status"]) ?? "")
            }
            uptime24 = TechnologyScreens.number(json["uptime"]?["24 hours"])
            uptime7 = TechnologyScreens.number(json["uptime"]?["7 days"])
            uptime30 = TechnologyScreens.number(json["uptime"]?["30 days"])
            clients = TechnologyScreens.number(n?["clients"]).map { Int($0) }
            cpu = TechnologyScreens.number(n?["cpu_pct"])
            var d: [Fact] = []
            let model = [TechnologyScreens.text(n?["vendor"]), TechnologyScreens.text(n?["model"])].compactMap { $0 }.joined(separator: " ")
            d.append(Fact(label: "Model", value: model.isEmpty ? "—" : model))
            d.append(Fact(label: "Firmware", value: TechnologyScreens.text(n?["firmware"]) ?? "—"))
            d.append(Fact(label: "IP address", value: TechnologyScreens.text(n?["ip"]) ?? "—"))
            d.append(Fact(label: "MAC", value: TechnologyScreens.text(n?["mac"]) ?? "—"))
            d.append(Fact(label: "Serial", value: TechnologyScreens.text(n?["serial"]) ?? "—"))
            d.append(Fact(label: "Latency", value: TechnologyScreens.number(n?["latency_ms"]).map { "\(TechnologyScreens.figure(($0 * 10).rounded() / 10)) ms" } ?? "—"))
            if let total = TechnologyScreens.number(n?["ports_total"]), total > 0 {
                d.append(Fact(label: "Ports up", value: "\(TechnologyScreens.int(n?["ports_up"])) of \(Int(total))"))
            }
            if let budget = TechnologyScreens.number(n?["poe_budget_w"]), budget > 0 {
                d.append(Fact(label: "PoE used", value: "\(Int((TechnologyScreens.number(n?["poe_used_w"]) ?? 0).rounded())) of \(Int(budget.rounded())) W"))
            }
            if let temp = TechnologyScreens.number(n?["temp_c"]) { d.append(Fact(label: "Temperature", value: "\(Int(temp.rounded())) °C")) }
            if let role = TechnologyScreens.text(n?["role"]) { d.append(Fact(label: "Role", value: role)) }
            let behind = (json["children"]?.object ?? [:]).sorted { $0.key < $1.key }
                .map { k, v in "\(TechnologyScreens.int(v)) \(k.lowercased())\(TechnologyScreens.int(v) > 1 ? "s" : "")" }
            if !behind.isEmpty { d.append(Fact(label: "Behind it", value: behind.joined(separator: ", "))) }
            details = d
            let selfUPS = json["ups_self"].flatMap { $0.isNull ? nil : $0 }
            let ups = selfUPS ?? json["ups"].flatMap { $0.isNull ? nil : $0 }
            upsSelf = selfUPS != nil
            upsCapacity = TechnologyScreens.number(selfUPS?["capacity_va"]).map { Int($0) }
            upsBattery = TechnologyScreens.text(selfUPS?["battery_installed"]) ?? ""
            upsLife = TechnologyScreens.number(selfUPS?["battery_life_months"]).map { Int($0) } ?? 48
            upsHost = TechnologyScreens.text(json["ups"]?["hostname"])
            upsID = TechnologyScreens.text(json["ups"]?["id"])
            upsMinutes = ups.flatMap { TechnologyScreens.number($0["projected_min"]) }.map { Int($0) }
            upsRec = Rec(json: ups?["rec"])
            protects = (json["protects"]?.array ?? []).compactMap { TechnologyScreens.text($0["hostname"]) }
            lifecycle = Rec(json: json["lifecycle"])
            let warranty = TechnologyScreens.text(n?["warranty_ends"])
            lifecycleWords = "Purchased \(TechnologyScreens.day(TechnologyScreens.text(n?["purchased"]))) · warranty \(warranty.map { "to " + TechnologyScreens.day($0) } ?? "none") · replacement \(TechnologyScreens.money(TechnologyScreens.number(n?["replacement_cost"]) ?? 0))"
            links = (json["links"]?.array ?? []).compactMap { l in
                guard let id = TechnologyScreens.text(l["id"]) else { return nil }
                return NodeLink(id: id, other: TechnologyScreens.text(l["other"]) ?? "", otherID: TechnologyScreens.text(l["other_id"]) ?? "",
                                port: TechnologyScreens.text(l["port"]) ?? "", otherPort: TechnologyScreens.text(l["other_port"]) ?? "",
                                media: TechnologyScreens.text(l["media"]) ?? "", carrier: TechnologyScreens.text(l["carrier"]) ?? "",
                                speed: TechnologyScreens.number(l["speed"]) ?? 0, util: TechnologyScreens.int(l["util"]))
            }
            events = (json["events"]?.array ?? []).compactMap { e in
                guard let id = TechnologyScreens.text(e["id"]) else { return nil }
                return NodeEvent(id: id, kind: TechnologyScreens.text(e["kind"]) ?? "", message: TechnologyScreens.text(e["message"]) ?? "",
                                 started: TechnologyScreens.text(e["started_at"]) ?? "", ended: TechnologyScreens.text(e["ended_at"]),
                                 upstream: TechnologyScreens.flag(e["upstream"]), hostname: TechnologyScreens.text(e["hostname"]) ?? "")
            }
            canManage = TechnologyScreens.flag(json["can_manage"])
        }

        public var tone: String { TechnologyScreens.statusTone(status) }
        public var openEvents: [NodeEvent] { events.filter(\.actionable) }
        public var inMaintenance: Bool { status == "Maintenance" }
        /// Found by discovery, and nothing asks whether it is up.
        public var notChecked: Bool { status == "Not checked" }
        public var placeWords: String {
            [kind, site, closet, rack.isEmpty ? "" : "rack \(rack)"].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        public func uptimeWords(_ v: Double?) -> String { v.map { "\(TechnologyScreens.figure($0))%" } ?? "—" }
        public var loadWords: String {
            kind == "Access point" ? "\(clients ?? 0) clients" : (cpu.map { "CPU \(Int($0.rounded()))%" } ?? "—")
        }
    }

    public static func nodeArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func ackForm(_ event: String, hostname: String) -> Form {
        Form("Acknowledge", intro: "Acknowledging tells the team someone is on it. The alert stays until the device recovers.", submit: "Acknowledge",
             steps: { _ in [Step(.net_ack, .object(["p_event": .string(event)]))] }, done: { _ in "Acknowledged." })
    }

    public static func netTicketForm(_ event: String, hostname: String) -> Form {
        Form("Open a ticket", intro: "Opens a help desk ticket for \(hostname), with the alert's details.", submit: "Open a ticket",
             confirm: "Open a help desk ticket for \(hostname)?", steps: { _ in [Step(.net_open_ticket, .object(["p_event": .string(event)]))] },
             done: { r in "\(TechnologyScreens.text(r["id"]) ?? "A ticket") opened for the help desk." })
    }

    /// What a battery unit can't say about itself (net_save_ups).
    public static func upsForm(_ node: Node) -> Form {
        Form("Battery and size", intro: "For \(node.hostname). With these, Power says when to plan the next battery.", fields: [
            Field("va", "Size (VA)", .number, help: "On the label, such as 1500.", value: node.upsCapacity.map { String($0) }),
            Field("on", "Battery installed", .date, value: node.upsBattery),
            Field("life", "Battery life (months)", .number, required: true, value: String(node.upsLife)),
        ], submit: "Save", steps: { v in
            guard let life = amount(v["life"]) else { return nil }
            return [Step(.net_save_ups, .object(["p_node": .string(node.id), "p_capacity_va": numberArg(v, "va"),
                                                 "p_battery_installed": opt(v, "on"), "p_battery_life_months": .number(life.rounded())]))]
        })
    }

    public static func maintenanceForm(_ node: Node) -> Form {
        let on = !node.inMaintenance
        return Form(on ? "Put in maintenance" : "Take out of maintenance",
                    intro: on ? "While it's in maintenance, its alerts are paused." : "It goes back to how it was before.",
                    submit: on ? "Put in maintenance" : "Take out of maintenance",
                    confirm: on ? "Pause alerts for \(node.hostname)?" : nil,
                    steps: { _ in [Step(.net_set_maintenance, .object(["p_node": .string(node.id), "p_on": .bool(on)]))] },
                    done: { _ in on ? "In maintenance. Its alerts are paused." : "Out of maintenance." })
    }

    public struct Collector: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var state: String
        public var host: String
        public var version: String
        public var lastSeen: String
        public var revoked: Bool
    }

    public struct PendingCode: Sendable, Equatable, Hashable {
        public var name: String
        public var expires: String
    }

    /// One of the district's campuses or buildings, and whether it is on the network map.
    public struct NetPlace: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var onMap: Bool
        public var isCenter: Bool
    }

    public struct Discovery: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var demo: Bool
        public var canManage: Bool
        public var ranges: [String]
        public var exclude: [String]
        public var snmp: String
        public var schedule: String
        public var collectors: [Collector]
        public var pendingCodes: [PendingCode]
        public var lastRun: String?
        public var found: Int
        public var newCount: Int
        public var changedCount: Int
        public var missingCount: Int
        public var runSource: String
        public var finished: String
        public var pending: Int
        public var places: [NetPlace]
        public var sites: [Option]


        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            demo = TechnologyScreens.flag(json["demo"])
            canManage = TechnologyScreens.flag(json["can_manage"])
            let c = json["config"]
            ranges = TechnologyScreens.words(c?["ranges"])
            exclude = TechnologyScreens.words(c?["exclude"])
            snmp = TechnologyScreens.text(c?["snmp_version"]) ?? "v3"
            schedule = TechnologyScreens.text(c?["schedule"]) ?? "Daily"
            collectors = (json["collectors"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                return Collector(id: id, name: TechnologyScreens.text(row["name"]) ?? "Collector", state: TechnologyScreens.text(row["state"]) ?? "",
                                 host: TechnologyScreens.text(row["host"]) ?? "", version: TechnologyScreens.text(row["version"]) ?? "",
                                 lastSeen: TechnologyScreens.text(row["last_seen"]) ?? "", revoked: TechnologyScreens.flag(row["revoked"]))
            }
            pendingCodes = (json["pending_codes"]?.array ?? []).map { row in
                PendingCode(name: TechnologyScreens.text(row["name"]) ?? "Collector", expires: TechnologyScreens.text(row["expires_at"]) ?? "")
            }
            let lr = json["last_run"]
            lastRun = TechnologyScreens.text(lr?["id"])
            found = TechnologyScreens.int(lr?["found"])
            newCount = TechnologyScreens.int(lr?["new_count"])
            changedCount = TechnologyScreens.int(lr?["changed_count"])
            missingCount = TechnologyScreens.int(lr?["missing_count"])
            runSource = TechnologyScreens.text(lr?["source"]) ?? ""
            finished = TechnologyScreens.text(lr?["finished_at"]) ?? TechnologyScreens.text(lr?["started_at"]) ?? ""
            pending = TechnologyScreens.int(json["pending"])
            places = (json["places"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                return NetPlace(id: id, name: TechnologyScreens.plain(TechnologyScreens.text(row["name"])), onMap: TechnologyScreens.flag(row["on"]),
                                isCenter: TechnologyScreens.flag(row["center"]))
            }
            sites = (json["sites"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                return Option(id, TechnologyScreens.plain(TechnologyScreens.text(row["name"])))
            }
        }

        public static let how = "Set the address ranges to scan. A collector, a small program on a server inside the district, pings each range, asks the devices that answer for their name, model, serial and firmware (SNMP), and which switch port they're on (LLDP). You review what it found: new devices go on the map only when you add them. SNMP passwords stay on the collector and never come to K12 Stack; what it finds is sent over HTTPS. Discovery lists your gear. It doesn't watch it: a device it finds reads Not checked."
    }

    /// The campuses and buildings on the network map (net_save_sites). Each one not there yet is offered, answered Yes.
    public static func placesForm(_ d: Discovery) -> Form {
        let off = d.places.filter { !$0.onMap }
        var fields: [Field] = [Field("center", "Where is the main network room?", .choice(d.places.map { Option($0.id, $0.name) }),
                                     help: "Leave it blank if it isn't one of these.", value: d.places.first { $0.isCenter }?.id)]
        fields += off.map { Field("p_" + $0.id, "Add \($0.name)", .yesNo, value: "Yes") }
        return Form("Places on the map", intro: "Found devices are placed at one of your campuses or buildings.", fields: fields, submit: "Put them on the map", steps: { v in
            let ids: [String] = off.map(\.id).filter { answer(v, "p_" + $0) == "Yes" }
            return [Step(.net_save_sites, .object(["p_locations": .array(ids.map { .string($0) }), "p_center": opt(v, "center")]))]
        }, done: { r in "\(int(r["added"])) added to the map." })
    }

    public static let deviceKinds = ["Core", "Distribution", "Access switch", "Router", "Firewall", "Wireless controller", "Access point", "UPS", "Server"]

    /// Where the picked new devices are and what they are (net_place_discovered). A blank answer leaves what was found.
    public static func placeFoundForm(_ ids: [String], sites: [Option]) -> Form {
        Form("Set campus or kind", intro: "For \(count(ids.count, "device", "devices")). Only new devices change.", fields: [
            Field("site", "Campus", .choice(sites), help: "Blank leaves it as found."), Field("kind", "Kind", .choice(deviceKinds.map { Option($0) }), help: "Blank leaves it as found."),
        ], submit: "Set", steps: { v in
            guard answer(v, "site") != nil || answer(v, "kind") != nil else { return nil }
            return [Step(.net_place_discovered, .object(["p_ids": .array(ids.sorted().map { .string($0) }), "p_site": opt(v, "site"), "p_kind": opt(v, "kind")]))]
        }, done: { r in "Set for \(int(r["set"])). Now apply them." })
    }

    /// The website's What to scan form (net_save_discovery_config): ranges one per line, or separated by commas.
    public static func discoveryForm(_ d: Discovery) -> Form {
        Form("What to scan", intro: "Collectors pick up changes on their next check.", fields: [
            Field("ranges", "Address ranges, one per line", .longText, value: d.ranges.joined(separator: "\n")),
            Field("exclude", "Skip these", .longText, value: d.exclude.joined(separator: "\n")),
            Field("snmp", "SNMP version", .choice([Option("v3", "SNMPv3 (recommended)"), Option("v2c", "SNMPv2c")]), required: true,
                  value: d.snmp == "v2c" ? "v2c" : "v3"),
            Field("schedule", "How often", .choice(["Hourly", "Daily", "Weekly", "Manual"].map { Option($0) }), required: true, value: d.schedule),
        ], submit: "Save ranges", steps: { v in
            [Step(.net_save_discovery_config, .object(["p_ranges": .array(lines(v["ranges"]).map { .string($0) }),
                                                       "p_exclude": .array(lines(v["exclude"]).map { .string($0) }),
                                                       "p_snmp": .string(answer(v, "snmp") ?? "v3"),
                                                       "p_schedule": .string(answer(v, "schedule") ?? "Daily")]))]
        }, done: { _ in "Saved. Collectors pick it up on their next check." })
    }

    /// Ranges typed one per line, or with spaces or commas between them.
    public static func lines(_ text: String?) -> [String] {
        (text ?? "").components(separatedBy: CharacterSet(charactersIn: " ,\n\t\r")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    public static func revokeForm(_ c: Collector) -> Form {
        Form("Remove \(c.name)", intro: "It stops reporting at once. You can enroll it again with a new setup code on the website.", submit: "Remove",
             confirm: "Remove this collector? It stops reporting at once.",
             steps: { _ in [Step(.net_revoke_collector, .object(["p_id": .string(c.id)]))] }, done: { _ in "Removed." })
    }

    public static func sampleDiscoveryForm() -> Form {
        Form("Run a sample discovery", intro: "This is a demo district, so no collector can reach it. A sample run shows the review.", submit: "Run a sample discovery",
             steps: { _ in [Step(.net_demo_discover, .object([:]))] },
             done: { r in "Found \(TechnologyScreens.int(r["new"])) new, \(TechnologyScreens.int(r["changed"])) changed, \(TechnologyScreens.int(r["missing"])) not answering." })
    }

    public struct Found: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var hostname: String
        public var ip: String
        public var mac: String
        public var kind: String
        public var vendor: String
        public var model: String
        public var site: String
        public var siteID: String?
        public var closet: String
        public var change: String
        public var parent: String
        public var parentPort: String
        public var changes: [String]

        /// A new device needs a campus and a kind before it can be added.
        public var needs: String {
            guard change == "New" else { return "" }
            if kind.isEmpty && siteID == nil { return "Choose its campus and kind" }
            return kind.isEmpty ? "Choose its kind" : (siteID == nil ? "Choose its campus" : "")
        }

        public var changeWords: String { change == "Missing" ? "Didn't answer" : change }
        public var tone: String { change == "New" ? "ok" : (change == "Missing" ? "bad" : "warn") }

        /// What it means: the changes, a known device that didn't answer, or where a new one plugs in.
        public var meaning: String {
            switch change {
            case "Changed": return changes.joined(separator: "; ")
            case "Missing": return "Known device that didn't answer"
            default: return parent.isEmpty ? "Uplink not found" : "On \(parent)\(parentPort.isEmpty ? "" : " port \(parentPort)")"
            }
        }
    }

    public struct FoundList: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rows: [Found]
        public var newCount: Int
        public var changedCount: Int
        public var missingCount: Int

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            rows = (json["rows"]?.array ?? []).compactMap { row in
                guard let id = TechnologyScreens.text(row["id"]) else { return nil }
                let changes = (row["changes"]?.object ?? [:]).sorted { $0.key < $1.key }.map { k, v -> String in
                    let pair = v.array ?? []
                    return "\(k): \(pair.first?.text ?? "") to \(pair.count > 1 ? pair[1].text ?? "" : "")"
                }
                return Found(id: id, hostname: TechnologyScreens.text(row["hostname"]) ?? TechnologyScreens.text(row["ip"]) ?? "",
                             ip: TechnologyScreens.text(row["ip"]) ?? "", mac: TechnologyScreens.text(row["mac"]) ?? "",
                             kind: TechnologyScreens.text(row["kind"]) ?? "", vendor: TechnologyScreens.text(row["vendor"]) ?? "",
                             model: TechnologyScreens.text(row["model"]) ?? "", site: TechnologyScreens.plain(TechnologyScreens.text(row["site"])),
                             siteID: TechnologyScreens.text(row["site_id"]), closet: TechnologyScreens.text(row["closet"]) ?? "",
                             change: TechnologyScreens.text(row["change"]) ?? "", parent: TechnologyScreens.text(row["parent"]) ?? "",
                             parentPort: TechnologyScreens.text(row["parent_port"]) ?? "", changes: changes)
            }
            newCount = TechnologyScreens.int(json["counts"]?["New"])
            changedCount = TechnologyScreens.int(json["counts"]?["Changed"])
            missingCount = TechnologyScreens.int(json["counts"]?["Missing"])
        }
    }

    public static func foundArgs(run: String, change: String?) -> JSONValue {
        .object(["p_run": .string(run), "p_change": change.map { .string($0) } ?? .null, "p_decision": .string("Pending"),
                 "p_limit": .number(300), "p_offset": .number(0)])
    }

    /// Apply or ignore the picked findings (net_apply_discovered).
    public static func applyArgs(_ ids: [String], ignore: Bool) -> JSONValue {
        .object(["p_ids": .array(ids.sorted().map { .string($0) }), "p_action": .string(ignore ? "ignore" : "apply")])
    }

    public static func appliedWords(_ r: JSONValue, ignore: Bool) -> String {
        if ignore { return "Ignored \(int(r["ignored"]))." }
        let skipped = int(r["skipped"])
        return "Added \(int(r["added"])), updated \(int(r["updated"])).\(skipped > 0 ? " \(skipped) still need a campus or a kind." : "")"
    }

    // MARK: - Cybersecurity

    public static let cyberAreas = ["Governance", "Training", "Incident response", "Student data privacy", "Prohibited technology",
                                    "Internet safety (CIPA)", "Technical safeguards"]
    /// The checks that take a document as evidence.
    public static let evidenceChecks: Set<String> = ["policy", "tcf_align", "tcf_assessment", "training_cert", "ir_plan", "covered_policy",
                                                     "cipa_policy", "cipa_education", "device_rules", "ferpa_notice", "covered_devices"]
    /// Where each check is worked, on this screen.
    public static let goesTo: [String: String] = [
        "coordinator": "Training", "coord_cyber": "Training", "coord_ai": "Training", "trustee_cyber": "Training", "staff_training": "Training",
        "incident_48h": "Incidents", "incident_final": "Incidents", "tea_breach": "Incidents", "parent_notice": "Incidents", "ag_notice": "Incidents",
        "dpa": "Apps and privacy", "consent": "Apps and privacy", "covered_devices": "Safeguards", "cipa_filter": "Safeguards",
        "mfa": "Safeguards", "edr": "Safeguards", "dmarc": "Safeguards", "local_admin": "Safeguards", "backups": "Safeguards", "kev": "Safeguards",
    ]
    public static let reportURL = "https://www.txcc.texas.gov/report-an-incident"
    public static let hotline = "(877) 347-2476"

    /// "Met", "Due later", "At risk", "Not met", "Does not apply".
    public static func statusWords(_ s: String) -> String {
        switch s {
        case "Due": return "Due later"
        case "N/A": return "Does not apply"
        case "Not entered": return "Nothing entered yet"
        default: return s
        }
    }

    public static func statusTone(cyber s: String) -> String {
        switch s {
        case "Not met": return "bad"
        case "At risk", "Not entered": return "warn"
        case "Met", "Due": return "ok"
        default: return ""
        }
    }

    static func rank(_ s: String) -> Int {
        ["Not met": 0, "Not entered": 1, "At risk": 2, "Due": 3, "Met": 4, "N/A": 5][s] ?? 6
    }

    public struct Evidence: Sendable, Equatable, Hashable {
        public var title: String
        public var on: String
        public var expires: String?
        public var link: String?
    }

    public struct Requirement: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var status: String
        public var category: String
        public var citation: String
        public var source: String
        public var required: Bool
        public var plain: String
        public var detail: String
        public var fix: String
        public var owner: String
        public var frequency: String
        public var check: String
        public var hint: String?
        public var due: String?
        public var applies: Bool
        public var evidence: [Evidence]

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            title = TechnologyScreens.text(json["title"]) ?? ""
            status = TechnologyScreens.text(json["status"]) ?? ""
            category = TechnologyScreens.text(json["category"]) ?? ""
            citation = TechnologyScreens.text(json["citation"]) ?? ""
            source = TechnologyScreens.text(json["source"]) ?? ""
            required = TechnologyScreens.flag(json["required"])
            plain = TechnologyScreens.text(json["plain"]) ?? ""
            detail = TechnologyScreens.text(json["detail"]) ?? ""
            fix = TechnologyScreens.text(json["fix"]) ?? ""
            owner = TechnologyScreens.text(json["owner"]) ?? ""
            frequency = TechnologyScreens.text(json["frequency"]) ?? ""
            check = TechnologyScreens.text(json["check"]) ?? ""
            hint = TechnologyScreens.text(json["hint"])
            due = TechnologyScreens.text(json["due"])
            applies = json["applies"]?.bool ?? true
            evidence = (json["evidence"]?.array ?? []).compactMap { e in
                guard let title = TechnologyScreens.text(e["title"]) else { return nil }
                return Evidence(title: title, on: TechnologyScreens.text(e["on"]) ?? "", expires: TechnologyScreens.text(e["expires"]),
                                link: TechnologyScreens.text(e["link"]))
            }
        }

        public var statusWords: String { TechnologyScreens.statusWords(status) }
        public var tone: String { TechnologyScreens.statusTone(cyber: status) }
        public var open: Bool { status != "Met" && status != "N/A" }
        /// "Tex. Educ. Code §11.175(d) · Texas law", or "Best practice".
        public var sourceWords: String {
            "\(citation) · \(required ? source : "Best practice" + (source == "TEA guidance" ? ", recommended by TEA" : ""))"
        }
        public var typeWords: String {
            required ? (source == "Texas law" ? "Required by Texas law" : "Required by federal law") : "Best practice"
        }
        public var takesEvidence: Bool { TechnologyScreens.evidenceChecks.contains(check) }
        public var workedIn: String? { TechnologyScreens.goesTo[check] }
    }

    public struct AuditRun: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var runAt: String
        public var score: Double
        public var requiredMet: Int
        public var requiredTotal: Int
        public var bestMet: Int
        public var bestTotal: Int
        public var by: String
        public var results: [Requirement]

        public init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            runAt = TechnologyScreens.text(json["run_at"]) ?? ""
            score = TechnologyScreens.number(json["score"]) ?? 0
            requiredMet = TechnologyScreens.int(json["required_met"])
            requiredTotal = TechnologyScreens.int(json["required_total"])
            bestMet = TechnologyScreens.int(json["best_met"])
            bestTotal = TechnologyScreens.int(json["best_total"])
            by = TechnologyScreens.plain(TechnologyScreens.text(json["by"]))
            results = (json["results"]?.array ?? []).compactMap { Requirement(json: $0) }
                .sorted { (TechnologyScreens.rank($0.status), $0.required ? 0 : 1) < (TechnologyScreens.rank($1.status), $1.required ? 0 : 1) }
        }

        public var scoreWords: String { String(format: "%.1f", score) }
    }

    public struct CyberIncident: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var ref: String
        public var title: String
        public var kind: String
        public var summary: String
        public var detected: String
        public var studentData: Bool
        public var texans: Int
        public var stamps: [String: String]
        public var closed: Bool

        init?(json: JSONValue) {
            guard let id = TechnologyScreens.text(json["id"]) else { return nil }
            self.id = id
            ref = TechnologyScreens.text(json["ref"]) ?? ""
            title = TechnologyScreens.text(json["title"]) ?? ""
            kind = TechnologyScreens.text(json["kind"]) ?? ""
            summary = TechnologyScreens.text(json["summary"]) ?? ""
            detected = TechnologyScreens.text(json["detected_at"]) ?? ""
            studentData = TechnologyScreens.flag(json["student_data"])
            texans = TechnologyScreens.int(json["texans_affected"])
            var s: [String: String] = [:]
            for key in ["txcc_reported_at", "tea_reported_at", "parents_notified_at", "recovered_at", "txcc_final_at", "ag_notified_at",
                        "individuals_notified_at", "closed_at"] {
                if let v = TechnologyScreens.text(json[key]) { s[key] = v }
            }
            stamps = s
            closed = s["closed_at"] != nil
        }

        public struct Clock: Sendable, Equatable, Identifiable, Hashable {
            public var label: String
            public var step: String
            public var done: String?
            public var due: Date?
            public var note: String
            public var id: String { step }

            /// "done", "late" or "open", as the website colors each step.
            public func state(now: Date = Date()) -> String {
                if let done, let at = SafetyScreens.date(timestamp: done) { return due.map { at > $0 ? "late" : "done" } ?? "done" }
                if let due, now > due { return "late" }
                return "open"
            }
        }

        /// The legal clocks the website draws for an incident, in its order.
        public var clocks: [Clock] {
            guard let det = SafetyScreens.date(timestamp: detected) else { return [] }
            let d48 = det.addingTimeInterval(48 * 3600)
            var out = [Clock(label: "State report (Texas Cyber Command)", step: "txcc", done: stamps["txcc_reported_at"], due: d48, note: "48 hours from discovery")]
            if studentData {
                out.append(Clock(label: "TEA report (student information)", step: "tea", done: stamps["tea_reported_at"], due: d48, note: "Same state form"))
                out.append(Clock(label: "Parents notified", step: "parents", done: stamps["parents_notified_at"], due: nil, note: "As soon as practicable"))
            }
            out.append(Clock(label: "Recovered", step: "recovered", done: stamps["recovered_at"], due: nil, note: ""))
            if let recovered = stamps["recovered_at"].flatMap({ SafetyScreens.date(timestamp: $0) }) {
                out.append(Clock(label: "Final report", step: "final", done: stamps["txcc_final_at"], due: TechnologyScreens.businessDays(10, after: recovered),
                                 note: "10 business days after recovery"))
            }
            if texans >= 250 {
                out.append(Clock(label: "Attorney General", step: "ag", done: stamps["ag_notified_at"], due: det.addingTimeInterval(30 * 86400),
                                 note: "\(texans) Texans; within 30 days"))
                out.append(Clock(label: "Affected people", step: "individuals", done: stamps["individuals_notified_at"], due: det.addingTimeInterval(60 * 86400),
                                 note: "Within 60 days"))
            }
            out.append(Clock(label: "Closed", step: "closed", done: stamps["closed_at"], due: nil, note: ""))
            return out
        }

        /// "Phishing or account takeover · discovered Oct 27, 2026 · student information involved · 38 people".
        public var detailWords: String {
            var parts = [kind, "discovered \(TechnologyScreens.day(detected))"]
            if studentData { parts.append("student information involved") }
            if texans > 0 { parts.append(TechnologyScreens.count(texans, "person", "people")) }
            return parts.joined(separator: " · ")
        }
    }

    /// The day ten business days after recovery, at the end of the day, as the website counts it.
    public static func businessDays(_ n: Int, after date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        var d = date
        var left = n
        while left > 0 {
            d = cal.date(byAdding: .day, value: 1, to: d) ?? d
            let wd = cal.component(.weekday, from: d)
            if wd != 1 && wd != 7 { left -= 1 }
        }
        return cal.date(bySettingHour: 23, minute: 59, second: 0, of: d) ?? d
    }

    public struct TrainingRow: Sendable, Equatable, Hashable {
        public var group: String
        public var name: String
        public var course: String
        public var completed: String
    }

    public struct CyberApp: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var vendor: String
        public var usedBy: String
        public var studentData: Bool
        public var dpaSigned: String?
        public var dpaExpires: String?
        public var consentRequired: Bool
        public var consentOnFile: Bool
        public var status: String

        /// The privacy agreement's state, as the website words it, against today's date.
        public func agreement(today: String) -> (words: String, tone: String) {
            if !studentData { return ("Not needed", "") }
            guard dpaSigned != nil else { return ("No agreement", "bad") }
            if let exp = dpaExpires {
                if exp < today { return ("Expired \(TechnologyScreens.day(exp))", "bad") }
                if let e = SafetyScreens.date(day: exp), let t = SafetyScreens.date(day: today), e.timeIntervalSince(t) <= 60 * 86400 {
                    return ("Expires \(TechnologyScreens.day(exp))", "warn")
                }
                return ("Current to \(TechnologyScreens.day(exp))", "ok")
            }
            return ("Signed", "ok")
        }

        public var consentWords: (words: String, tone: String) {
            if usedBy == "Staff" || !consentRequired { return ("Not required", "") }
            return consentOnFile ? ("On file", "ok") : ("Missing", "bad")
        }
    }

    public struct Metric: Sendable, Equatable, Hashable {
        public var value: Double?
        public var text: String?
        public var asOf: String
        public var source: String
    }

    /// The website's safeguards, each with the check it answers.
    public struct MetricKind: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var check: String
        public var label: String
        public var type: String
        public var id: String { key }
    }

    public static let metricKinds: [MetricKind] = [
        MetricKind(key: "mfa_pct", check: "mfa", label: "Staff email with multi-factor sign-in", type: "pct"),
        MetricKind(key: "edr_pct", check: "edr", label: "Servers and staff devices with EDR", type: "pct"),
        MetricKind(key: "local_admin_pct", check: "local_admin", label: "Staff devices without local admin", type: "pct"),
        MetricKind(key: "filter_coverage_pct", check: "cipa_filter", label: "District devices filtered", type: "pct"),
        MetricKind(key: "dmarc_policy", check: "dmarc", label: "DMARC policy", type: "dmarc"),
        MetricKind(key: "restore_test_on", check: "backups", label: "Last backup restore test", type: "date"),
        MetricKind(key: "kev_overdue", check: "kev", label: "Known exploited vulnerabilities overdue", type: "count"),
    ]

    public struct Finding: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var app: String
        public var devices: Int
        public var found: String
        public var cleared: String?
        public var note: String
    }

    public struct Cyber: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var score: Double
        public var requiredMet: Int
        public var requiredTotal: Int
        public var bestMet: Int
        public var bestTotal: Int
        public var results: [Requirement]
        public var history: [AuditRun]
        public var lastRun: AuditRun?
        public var incidents: [CyberIncident]
        public var training: [TrainingRow]
        public var yearStart: String
        public var yearEnd: String
        public var staffRequired: Int?
        public var staffCompleted: Int
        public var staffAsOf: String
        public var staffSource: String
        public var coordinator: String?
        public var coordinatorName: String
        public var designatedOn: String?
        public var staffTarget: Int
        public var staffFrequency: Int
        public var erate: Bool
        public var apps: [CyberApp]
        public var metrics: [String: Metric]
        public var prohibited: [Finding]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            canManage = TechnologyScreens.flag(json["can_manage"])
            let live = json["live"]
            score = TechnologyScreens.number(live?["score"]) ?? 0
            requiredMet = TechnologyScreens.int(live?["required_met"])
            requiredTotal = TechnologyScreens.int(live?["required_total"])
            bestMet = TechnologyScreens.int(live?["best_met"])
            bestTotal = TechnologyScreens.int(live?["best_total"])
            results = (live?["results"]?.array ?? []).compactMap { Requirement(json: $0) }
            history = (json["history"]?.array ?? []).compactMap { AuditRun(json: $0) }
            lastRun = json["last_run"].flatMap { AuditRun(json: $0) }
            incidents = (json["incidents"]?.array ?? []).compactMap { CyberIncident(json: $0) }
            training = (json["training"]?.array ?? []).compactMap { row in
                guard let name = TechnologyScreens.text(row["name"]) else { return nil }
                return TrainingRow(group: TechnologyScreens.text(row["group_kind"]) ?? "", name: TechnologyScreens.plain(name),
                                   course: TechnologyScreens.text(row["course_kind"]) ?? "", completed: TechnologyScreens.text(row["completed_on"]) ?? "")
            }
            yearStart = TechnologyScreens.text(json["training_year"]?["start"]) ?? ""
            yearEnd = TechnologyScreens.text(json["training_year"]?["end"]) ?? ""
            let st = json["staff_training"]
            staffRequired = st.flatMap { $0.isNull ? nil : TechnologyScreens.number($0["required"]).map { Int($0) } }
            staffCompleted = TechnologyScreens.int(st?["completed"])
            staffAsOf = TechnologyScreens.text(st?["as_of"]) ?? ""
            staffSource = TechnologyScreens.text(st?["source"]) ?? ""
            let s = json["settings"]
            coordinator = TechnologyScreens.text(s?["coordinator"])
            coordinatorName = TechnologyScreens.plain(TechnologyScreens.text(s?["coordinator_name"]))
            designatedOn = TechnologyScreens.text(s?["designated_on"])
            staffTarget = TechnologyScreens.number(s?["staff_target_pct"]).map { Int($0) } ?? 95
            staffFrequency = TechnologyScreens.number(s?["staff_frequency_months"]).map { Int($0) } ?? 12
            erate = TechnologyScreens.flag(s?["erate"])
            apps = (json["apps"]?.array ?? []).compactMap { a in
                guard let id = TechnologyScreens.text(a["id"]) else { return nil }
                return CyberApp(id: id, name: TechnologyScreens.text(a["name"]) ?? "", vendor: TechnologyScreens.text(a["vendor"]) ?? "",
                                usedBy: TechnologyScreens.text(a["used_by"]) ?? "", studentData: TechnologyScreens.flag(a["student_data"]),
                                dpaSigned: TechnologyScreens.text(a["dpa_signed_on"]), dpaExpires: TechnologyScreens.text(a["dpa_expires_on"]),
                                consentRequired: TechnologyScreens.flag(a["consent_required"]), consentOnFile: TechnologyScreens.flag(a["consent_on_file"]),
                                status: TechnologyScreens.text(a["status"]) ?? "")
            }
            var m: [String: Metric] = [:]
            for (k, v) in json["metrics"]?.object ?? [:] where !v.isNull {
                m[k] = Metric(value: TechnologyScreens.number(v["value"]), text: TechnologyScreens.text(v["text"]),
                              asOf: TechnologyScreens.text(v["as_of"]) ?? "", source: TechnologyScreens.text(v["source"]) ?? "")
            }
            metrics = m
            prohibited = (json["prohibited"]?.array ?? []).compactMap { p in
                guard let id = TechnologyScreens.text(p["id"]) else { return nil }
                return Finding(id: id, app: TechnologyScreens.text(p["app"]) ?? "", devices: TechnologyScreens.int(p["device_count"]),
                               found: TechnologyScreens.text(p["found_on"]) ?? "", cleared: TechnologyScreens.text(p["cleared_on"]),
                               note: TechnologyScreens.text(p["note"]) ?? "")
            }
        }

        public var scoreWords: String { String(format: "%.1f", score) }
        public var notMet: Int { results.filter { $0.status == "Not met" || $0.status == "Not entered" }.count }
        /// Not met and at risk, worst first.
        public var fixFirst: [Requirement] {
            results.filter { ["Not met", "Not entered", "At risk"].contains($0.status) }
                .sorted { (TechnologyScreens.rank($0.status), $0.required ? 0 : 1, $0.due ?? "9") < (TechnologyScreens.rank($1.status), $1.required ? 0 : 1, $1.due ?? "9") }
        }
        /// With a deadline in the next 300 days that isn't met yet, soonest first.
        public func comingDue(today: String) -> [Requirement] {
            guard let t = SafetyScreens.date(day: today) else { return [] }
            return results.filter { r in
                guard let due = r.due, r.status != "Met", let d = SafetyScreens.date(day: String(due.prefix(10))) else { return false }
                return d.timeIntervalSince(t) <= 300 * 86400
            }.sorted { ($0.due ?? "") < ($1.due ?? "") }
        }
        public func area(_ name: String) -> [Requirement] { results.filter { $0.category == name } }
        public var openIncidents: [CyberIncident] { incidents.filter { !$0.closed } }
        public var trustees: [String] {
            var seen: [String] = []
            for t in training where t.group == "Trustee" && !seen.contains(t.name) { seen.append(t.name) }
            return seen
        }
        public func latest(_ rows: [TrainingRow], from: String, to: String) -> TrainingRow? {
            rows.filter { $0.completed >= from && $0.completed <= to }.max { $0.completed < $1.completed }
        }
        public var staffPercent: Double {
            guard let r = staffRequired else { return 0 }
            return (Double(staffCompleted) * 1000 / Double(max(r, 1))).rounded() / 10
        }
        public var appsInUse: [CyberApp] { apps.filter { $0.status == "Approved" } }
        public var openFindings: [Finding] { prohibited.filter { $0.cleared == nil } }

        /// The training year before this one, for the website's Last year column.
        public var lastYearStart: String {
            guard let y = Int(yearStart.prefix(4)) else { return "" }
            return "\(y - 1)" + yearStart.dropFirst(4)
        }
        public var yearLabel: String {
            guard yearStart.count >= 4, yearEnd.count >= 4 else { return "" }
            return "\(yearStart.prefix(4))–\(yearEnd.dropFirst(2).prefix(2))"
        }
    }

    public static func runAuditForm() -> Form {
        Form("Run audit", intro: "Saves a dated copy of every result, for the board, auditors and the next coordinator.", submit: "Run audit",
             steps: { _ in [Step(.cyber_run_audit, .object([:]))] },
             done: { r in "Audit saved: \(TechnologyScreens.int(r["required_met"])) of \(TechnologyScreens.int(r["required_total"])) legal requirements met." })
    }

    public static func evidenceForm(_ r: Requirement, today: String) -> Form {
        Form("Record evidence", intro: "\(r.title). \(r.citation). Evidence is kept with who recorded it and when.", fields: [
            Field("title", "What it is", required: true, help: r.hint ?? "Document, board action or confirmation"),
            Field("on", "Date", .date, required: true, value: today), Field("expires", "Expires", .date),
            Field("link", "Link to the document", help: "https://…"), Field("note", "Note", .longText),
        ], submit: "Save evidence", steps: { v in
            guard let title = answer(v, "title"), let on = answer(v, "on") else { return nil }
            return [Step(.cyber_record_evidence, .object(["p_requirement": .string(r.id), "p_title": .string(title), "p_effective": .string(on),
                                                          "p_expires": opt(v, "expires"), "p_link": opt(v, "link"), "p_note": opt(v, "note")]))]
        }, done: { _ in "Evidence saved. The checklist is updated." })
    }

    public static func appliesForm(_ r: Requirement) -> Form {
        if r.applies {
            return Form("Doesn't apply to us", intro: r.required ? "This is required by law, so a reason is required and kept in the audit log." : "The audit leaves it out and shows your reason.",
                        fields: [Field("reason", "Why it doesn't apply", .longText, required: r.required)], submit: "Save", steps: { v in
                if r.required, answer(v, "reason") == nil { return nil }
                return [Step(.cyber_set_applies, .object(["p_requirement": .string(r.id), "p_applies": .bool(false), "p_reason": opt(v, "reason")]))]
            }, done: { _ in "Saved. The audit leaves it out and shows your reason." })
        }
        return Form("It applies again", intro: "The audit checks it again.", submit: "Save",
                    steps: { _ in [Step(.cyber_set_applies, .object(["p_requirement": .string(r.id), "p_applies": .bool(true), "p_reason": .null]))] },
                    done: { _ in "Saved." })
    }

    public static let incidentKinds = ["Phishing or account takeover", "Ransomware", "Data exposure", "Malware", "Denial of service", "Vendor breach", "Other"]

    public static func logIncidentForm() -> Form {
        Form("Log an incident", intro: "Report it to the state as soon as you can; 48 hours is the legal limit. Logging it here starts the clocks.", fields: [
            Field("title", "What happened", required: true, help: "For example: Staff mailbox taken over by phishing"),
            Field("kind", "Kind", .choice(incidentKinds.map { Option($0) }), required: true, value: incidentKinds[0]),
            Field("detected", "Discovered", .dateTime, required: true),
            Field("student", "Student information involved?", .choice(noYes), required: true, value: "No"),
            Field("people", "People whose sensitive information was involved", .number, value: "0"),
            Field("summary", "Summary", .longText),
        ], submit: "Log incident", confirm: "Log this incident? It starts the legal clocks for reporting it.", steps: { v in
            guard let title = answer(v, "title"), let detected = answer(v, "detected") else { return nil }
            return [Step(.cyber_log_incident, .object(["p_title": .string(title), "p_kind": .string(answer(v, "kind") ?? "Other"),
                                                       "p_detected": .string(detected), "p_student_data": .bool(answer(v, "student") == "Yes"),
                                                       "p_texans": .number(amount(v["people"]) ?? 0), "p_summary": opt(v, "summary")]))]
        }, done: { r in "\(TechnologyScreens.text(r["ref"]) ?? "The incident") logged. Report it to the state within 48 hours of discovering it." })
    }

    public static func incidentStepForm(_ i: CyberIncident, _ c: CyberIncident.Clock) -> Form {
        Form("Record: \(c.label)", intro: "Use the time the report was filed or the notice was sent.",
             fields: [Field("at", "When", .dateTime, required: true)], submit: "Save", steps: { v in
            guard let at = answer(v, "at") else { return nil }
            return [Step(.cyber_incident_step, .object(["p_id": .string(i.id), "p_step": .string(c.step), "p_at": .string(at)]))]
        }, done: { _ in "Saved." })
    }

    public static func trainingForm(_ c: Cyber, today: String) -> Form {
        Form("Record training", intro: "Use a program on the state's certified list.", fields: [
            Field("group", "Who", .choice([Option("Coordinator"), Option("Trustee")]), required: true, value: "Coordinator"),
            Field("name", "Name", required: true, help: "For trustees, for example: Trustee, Place 4: Name", value: c.coordinatorName),
            Field("course", "Course", .choice([Option("Cybersecurity"), Option("AI")]), required: true, value: "Cybersecurity"),
            Field("completed", "Completed", .date, required: true, value: today),
            Field("program", "Certified program", value: "Texas Cybersecurity Awareness Training (state certified)"),
        ], submit: "Save", steps: { v in
            guard let group = answer(v, "group"), let name = answer(v, "name"), let done = answer(v, "completed") else { return nil }
            let person: JSONValue = group == "Coordinator" && name == c.coordinatorName ? SafetyScreens.opt(c.coordinator) : .null
            return [Step(.cyber_record_training, .object(["p_group": .string(group), "p_name": .string(name), "p_course": .string(answer(v, "course") ?? "Cybersecurity"),
                                                          "p_completed": .string(done), "p_program": opt(v, "program"), "p_person": person]))]
        }, done: { _ in "Training recorded." })
    }

    public static func staffTrainingForm(_ c: Cyber) -> Form {
        Form("Update staff training", intro: "Copy the numbers from the training platform's completion report.", fields: [
            Field("required", "Staff required to train", .number, required: true, value: c.staffRequired.map { String($0) }),
            Field("completed", "Completed", .number, required: true, value: c.staffRequired == nil ? nil : String(c.staffCompleted)),
            Field("source", "Source", value: c.staffSource.isEmpty ? "the district training system" : c.staffSource),
        ], submit: "Save", steps: { v in
            guard let req = amount(v["required"]), let done = amount(v["completed"]) else { return nil }
            return [Step(.cyber_update_staff_training, .object(["p_required": .number(req.rounded()), "p_completed": .number(done.rounded()),
                                                                "p_source": opt(v, "source")]))]
        }, done: { _ in "Updated." })
    }

    /// cyber_people_options: who may be named coordinator.
    public static func people(_ json: JSONValue) -> [Option] {
        (json.array ?? []).compactMap { row in
            guard let id = text(row["id"]) else { return nil }
            return Option(id, plain(text(row["full_name"])))
        }
    }

    public static func settingsForm(_ c: Cyber, people: [Option]) -> Form {
        var fields: [Field] = []
        if !people.isEmpty { fields.append(Field("coordinator", "Coordinator", .choice(people), required: true, value: c.coordinator)) }
        fields += [
            Field("designated", "Designated on", .date, value: c.designatedOn),
            Field("target", "Staff training target (%)", .number, required: true, value: String(c.staffTarget)),
            Field("every", "Staff train every (months)", .number, required: true, value: String(c.staffFrequency)),
            Field("erate", "Takes E-Rate for internet or internal connections?", .choice(noYes), required: true, value: c.erate ? "Yes" : "No"),
        ]
        return Form("Cybersecurity settings", intro: "The superintendent designates the coordinator (Tex. Educ. Code §11.175(d)).", fields: fields,
                    submit: "Save", steps: { v in
            guard let target = amount(v["target"]), let every = amount(v["every"]) else { return nil }
            let who = answer(v, "coordinator") ?? c.coordinator
            return [Step(.cyber_save_settings, .object(["p_coordinator": SafetyScreens.opt(who), "p_designated_on": opt(v, "designated"),
                                                        "p_staff_target_pct": .number(target.rounded()), "p_staff_frequency_months": .number(every.rounded()),
                                                        "p_erate": .bool(answer(v, "erate") == "Yes")]))]
        }, done: { _ in "Settings saved." })
    }

    public static func appForm(_ a: CyberApp?) -> Form {
        Form(a.map { "Edit \($0.name)" } ?? "Add an app", intro: "An app that receives student data can't be approved until its privacy agreement is signed.", fields: [
            Field("name", "App", required: true, value: a?.name), Field("vendor", "Company", value: a?.vendor),
            Field("used", "Used by", .choice(["Students", "Staff", "Students and staff"].map { Option($0) }), required: true, value: a?.usedBy ?? "Students"),
            Field("student", "Receives student information?", .choice(noYes), required: true, value: a?.studentData == false ? "No" : "Yes"),
            Field("signed", "Privacy agreement signed", .date, value: a?.dpaSigned), Field("expires", "Agreement expires", .date, value: a?.dpaExpires),
            Field("consent", "Needs parent consent?", .choice(noYes), required: true, value: a?.consentRequired == false ? "No" : "Yes"),
            Field("collected", "Consent collected?", .choice(noYes), required: true, value: a?.consentOnFile == true ? "Yes" : "No"),
            Field("status", "Status", .choice(["Approved", "Pending review", "Blocked"].map { Option($0) }), required: true, value: a?.status ?? "Pending review"),
        ], submit: "Save", steps: { v in
            guard let name = answer(v, "name") else { return nil }
            return [Step(.cyber_save_app, .object(["p_id": SafetyScreens.opt(a?.id), "p_name": .string(name), "p_vendor": opt(v, "vendor"),
                                                   "p_used_by": .string(answer(v, "used") ?? "Students"), "p_student_data": .bool(answer(v, "student") == "Yes"),
                                                   "p_dpa_signed": opt(v, "signed"), "p_dpa_expires": opt(v, "expires"),
                                                   "p_consent_required": .bool(answer(v, "consent") == "Yes"), "p_consent_on_file": .bool(answer(v, "collected") == "Yes"),
                                                   "p_status": .string(answer(v, "status") ?? "Pending review")]))]
        }, done: { _ in "App saved." })
    }

    /// The website's Update form for one safeguard (cyber_save_metric). A restore test also records the offline copy.
    public static func metricForm(_ k: MetricKind, _ c: Cyber, today: String) -> Form {
        let m = c.metrics[k.key]
        var fields: [Field]
        switch k.type {
        case "pct": fields = [Field("value", "\(k.label) (%)", .number, required: true, value: m?.value.map { figure($0) })]
        case "count": fields = [Field("value", "Overdue count from the latest scan", .number, required: true, value: m?.value.map { figure($0) })]
        case "dmarc": fields = [Field("text", "Policy", .choice(["reject", "quarantine", "none"].map { Option($0) }), required: true, value: m?.text ?? "none")]
        default: fields = [Field("text", "What was restored", required: true, value: m?.text),
                           Field("offline", "Offline or immutable copy", value: c.metrics["offline_backup"]?.text)]
        }
        fields += [Field("asof", k.type == "date" ? "Date of the restore test" : "As of", .date, required: true, value: today),
                   Field("source", "Source", value: m?.source)]
        return Form("Update: \(k.label)", intro: "Copy the number from the console that reports it.", fields: fields, submit: "Save", steps: { v in
            guard let asOf = answer(v, "asof") else { return nil }
            var steps = [Step(.cyber_save_metric, .object(["p_key": .string(k.key), "p_value": numberArg(v, "value"), "p_text": opt(v, "text"),
                                                           "p_as_of": .string(asOf), "p_source": opt(v, "source")]))]
            if k.type == "date", let offline = answer(v, "offline") {
                steps.append(Step(.cyber_save_metric, .object(["p_key": .string("offline_backup"), "p_value": .null, "p_text": .string(offline),
                                                               "p_as_of": .string(asOf), "p_source": opt(v, "source")])))
            }
            return steps
        }, done: { _ in "Updated." })
    }

    /// "96.4%", "p=quarantine", "173 days ago", "2", or "—".
    public static func metricWords(_ k: MetricKind, _ m: Metric?, today: String) -> String {
        guard let m else { return "—" }
        switch k.type {
        case "pct": return m.value.map { "\(figure($0))%" } ?? "—"
        case "dmarc": return "p=\(m.text ?? "none")"
        case "date":
            guard let d = SafetyScreens.date(day: m.asOf), let t = SafetyScreens.date(day: today) else { return "—" }
            return "\(count(Int((t.timeIntervalSince(d) / 86400).rounded()), "day", "days")) ago"
        default: return m.value.map { figure($0) } ?? "—"
        }
    }

    public static func clearFindingForm(_ f: Finding) -> Form {
        Form("Mark removed", intro: "\(f.app) on \(count(f.devices, "device", "devices")).", fields: [Field("note", "Note", help: "For example: Removed by device management")],
             submit: "Save", steps: { v in [Step(.cyber_clear_prohibited, .object(["p_id": .string(f.id), "p_note": opt(v, "note")]))] },
             done: { _ in "Finding cleared." })
    }

    public static func auditRunArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    // MARK: - Team

    public struct TeamPerson: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var title: String
        public var sharing: Bool
        public var updated: String
        public var simulated: Bool
        public var open: Int
        public var workingOn: String
        public var lat: Double?
        public var lng: Double?

        /// "Sharing · on IT-1004 · 3 open" or "Not sharing · 3 open".
        public var words: String {
            var parts = [sharing ? "Sharing\(updated.isEmpty ? "" : " since \(TechnologyScreens.day(updated))")\(simulated ? " (simulated)" : "")" : "Not sharing"]
            parts.append("\(open) open")
            if !workingOn.isEmpty { parts.append("on \(workingOn)") }
            return parts.joined(separator: " · ")
        }
    }

    public struct TeamCampus: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var name: String
        public var lat: Double
        public var lng: Double
        public var open: Int
        public var id: String { key }
    }

    /// Where the team is, for whoever may see it (team_locations). Each view is written to the audit log.
    public struct TeamMap: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var team: [TeamPerson]
        public var campuses: [TeamCampus]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            team = (json["team"]?.array ?? []).compactMap { p in
                guard let id = TechnologyScreens.text(p["person"]) else { return nil }
                return TeamPerson(id: id, name: TechnologyScreens.plain(TechnologyScreens.text(p["name"])).replacingOccurrences(of: "Demo ", with: ""),
                                  title: TechnologyScreens.text(p["title"]) ?? TechnologyScreens.text(p["role"]) ?? "",
                                  sharing: TechnologyScreens.flag(p["sharing"]), updated: TechnologyScreens.text(p["updated_at"]) ?? "",
                                  simulated: TechnologyScreens.text(p["source"]) == "simulated", open: TechnologyScreens.int(p["open"]),
                                  workingOn: TechnologyScreens.text(p["working_on"]) ?? "",
                                  lat: TechnologyScreens.number(p["lat"]), lng: TechnologyScreens.number(p["lng"]))
            }
            campuses = (json["campuses"]?.array ?? []).compactMap { c in
                guard let key = TechnologyScreens.text(c["key"]), let lat = TechnologyScreens.number(c["lat"]), let lng = TechnologyScreens.number(c["lng"])
                else { return nil }
                return TeamCampus(key: key, name: TechnologyScreens.plain(TechnologyScreens.text(c["name"])), lat: lat, lng: lng,
                                  open: TechnologyScreens.int(c["open"]))
            }
        }

        public var sharing: [TeamPerson] { team.filter { $0.sharing && $0.lat != nil && $0.lng != nil } }
        public static let note = "People appear only while they choose to share. Each view of this map is written to the audit log."
    }

    public static let teamMapArgs: JSONValue = .object(["p_app": .string("technology")])

    /// Who is in the department (technology_app_team), with the campus access screen's shape.
    public struct TeamHome: Sendable, Equatable {
        public var team: CampusScreens.Team
        public var selfOnly: Bool
        public var canSeeMap: Bool
        public var me: CampusScreens.TeamMember?

        public init(json: JSONValue) {
            team = CampusScreens.Team(json: json)
            selfOnly = TechnologyScreens.flag(json["self"])
            canSeeMap = TechnologyScreens.flag(json["can_see_map"])
            if let id = TechnologyScreens.text(json["me"]?["id"]) {
                me = CampusScreens.TeamMember(id: id, name: TechnologyScreens.plain(TechnologyScreens.text(json["me"]?["name"])),
                                              title: TechnologyScreens.text(json["me"]?["title"]), roles: [])
            }
        }

        public var heading: String { "Who is in the department" }
        public static let intro = "Who is in the department and what each person can do. A job title gives a set of permissions; whoever manages the team can allow or block single permissions for one person. Every change is audited."
    }

    // MARK: - Automations

    public struct Rule: Sendable, Equatable, Identifiable, Hashable {
        public var when: String
        public var does: String
        public var event: String?
        public var person: Bool
        public var runs: Int?
        public var last: String?
        public var id: String { when }

        /// "Runs 5 times · last Dec 21, 2026", or "" for a rule that isn't counted.
        public var countWords: String {
            guard event != nil else { return "" }
            let n = runs ?? 0
            return "Ran \(n == 1 ? "once" : "\(n) times")" + (last.map { " · last \(TechnologyScreens.day($0))" } ?? "")
        }
    }

    public struct Automations: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var rules: [Rule]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = TechnologyScreens.text(json["reason"])
            let counts = json["counts"]
            rules = (json["rules"]?.array ?? []).compactMap { r in
                guard let when = TechnologyScreens.text(r["when"]) else { return nil }
                let event = TechnologyScreens.text(r["event"])
                let c = event.flatMap { counts?[$0] }
                return Rule(when: when, does: TechnologyScreens.text(r["does"]) ?? "", event: event, person: TechnologyScreens.flag(r["person"]),
                            runs: event == nil ? nil : TechnologyScreens.int(c?["runs"]), last: c.flatMap { TechnologyScreens.text($0["last"]) })
            }
        }

        public static let intro = "What the system does on its own, and where it stops for a person. Counts are from this district."
    }
}
