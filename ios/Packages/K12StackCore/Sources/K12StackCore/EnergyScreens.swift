import Foundation

// The Energy Management Stack's website screens on the phone (Energy 0163-0166, 0285): Command center, Equipment,
// Accounts and meters, Bills, and Budget and forecast. Each reads the same server function as the website
// (energy_command_center, energy_equipment_overview, energy_accounts_overview, energy_bills_overview,
// energy_budget_overview, meter_profile, point_history). Those functions answer nothing at all to someone without
// Energy Management, so a missing answer reads as "not part of your role". Every change is the stack's own function,
// which checks the person again. The stack monitors and recommends: nothing here changes a building's equipment.
// Entering, keying, reviewing and sending a bill for payment stay on the website (Accounts Payable steps), and so does
// a gateway's setup code, which is a device credential shown once.

public enum EnergyScreens {
    /// Said when a screen's function answers nothing: the person's role has no Energy Management.
    public static let notYours = "Energy Management is not part of your role. Ask the Energy Manager if you need to see it."
    /// Said beside every step that stays on the website.
    public static let onWebsite = "Open it on the website to do this."
    /// Said when no check found anything (0783).
    public static let nothingOpen = "Nothing is open from the last check."
    /// Said wherever the demo's simulated data shows.
    public static let sampleNote = "These meters and bills come from a simulator, not from a utility or a building. They are sample data."
    /// Said on Equipment.
    public static let readOnly = "Nothing here, or anywhere in K12 Stack, can change a setpoint, a schedule or a switch in a building."

    // MARK: Words for codes

    public static let commodities: [Pick] = [
        Pick("electricity", "Electricity"), Pick("natural_gas", "Natural gas"), Pick("water", "Water"),
        Pick("propane", "Propane"), Pick("steam", "Steam"), Pick("chilled_water", "Chilled water"), Pick("other", "Other"),
    ]

    public static func commodityWords(_ code: String) -> String {
        commodities.first { $0.value == code }?.label ?? code.replacingOccurrences(of: "_", with: " ").capitalizedFirst
    }

    static let kinds: [String: String] = [
        "overnight": "Overnight use", "weekend": "Weekend use", "missing_data": "Silent meter", "bill_jump": "Bill above usual",
        "missing_bill": "Bill not received", "bill_duplicate": "Possible duplicate", "bill_overlap": "Days billed twice",
        "bill_gap": "Days not billed", "bill_estimated": "Estimated reading", "bill_math": "Lines do not add up",
        "bill_late_fee": "Late fee", "bill_rate": "Cost per unit", "bill_demand": "Demand", "bill_meter": "Bill against meter",
        "equip_no_data": "Equipment silent", "equip_after_hours": "Running overnight", "simultaneous_heat_cool": "Heating and cooling",
        "zone_off_setpoint": "Off setpoint", "sensor_stuck": "Stuck sensor", "over_budget": "Over budget", "drift": "Creeping up",
    ]

    public static func kindWords(_ code: String) -> String {
        kinds[code] ?? code.replacingOccurrences(of: "_", with: " ").capitalizedFirst
    }

    /// "bad", "warn" or "ok", the way the app's colours read a tone.
    public static func severityTone(_ severity: String) -> String {
        switch severity {
        case "Critical", "High": return "bad"
        case "Medium": return "warn"
        default: return "ok"
        }
    }

    public static let protocols: [Pick] = [
        Pick("bacnet_ip", "BACnet/IP"), Pick("modbus_tcp", "Modbus TCP"), Pick("mqtt", "MQTT"),
    ]

    /// The simulator is the demo district's own (0783); the server refuses it anywhere else.
    public static func protocols(demo: Bool) -> [Pick] {
        guard demo else { return protocols }
        return protocols + [Pick("simulator", "Simulator (sample data)")]
    }

    public static func protocolWords(_ code: String) -> String {
        switch code {
        case "bacnet_ip": return "BACnet/IP"
        case "modbus_tcp": return "Modbus TCP"
        case "mqtt": return "MQTT"
        case "simulator": return "Simulator"
        default: return code
        }
    }

    /// A choice in a picker: what the server takes and what a person reads.
    public struct Pick: Sendable, Equatable, Hashable, Identifiable {
        public var value: String
        public var label: String
        public var id: String { value }

        public init(_ value: String, _ label: String) {
            self.value = value
            self.label = label
        }

        static func list(_ json: JSONValue?) -> [Pick] {
            (json?.array ?? []).compactMap { item in
                guard let value = item["value"]?.text, !value.isEmpty else { return nil }
                return Pick(value, item["label"]?.text ?? value)
            }
        }
    }

    // MARK: Command center

    public struct Exception: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var kind: String
        public var title: String
        public var detail: String
        public var likelyCause: String?
        public var nextStep: String?
        public var severity: String
        public var cost: Double?
        /// The cost was billed, not estimated.
        public var billed: Bool
        public var confidence: Double
        public var priority: Int
        public var status: String
        public var sample: Bool
        public var firstSeen: Date?
        public var site: String?
        public var meter: String?
        public var meterID: String?
        public var equipment: String?
        public var assignedTo: String?
        /// The facts behind it, as label and value, in a steady order.
        public var evidence: [Fact]

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            kind = json["kind"]?.string ?? ""
            title = json["title"]?.string ?? "Needs attention"
            detail = json["description"]?.string ?? ""
            likelyCause = EnergyScreens.filled(json["likely_cause"]?.string)
            nextStep = EnergyScreens.filled(json["recommended_action"]?.string)
            severity = json["severity"]?.string ?? "Low"
            cost = EnergyScreens.number(json["est_monthly_cost"])
            billed = !(json["evidence"]?["actual"]?.isBlank ?? true)
            confidence = EnergyScreens.number(json["confidence"]) ?? 0
            priority = Int(EnergyScreens.number(json["priority"]) ?? 0)
            status = json["status"]?.string ?? "Open"
            sample = json["sample"]?.bool ?? false
            firstSeen = GameTickets.date(json["first_seen"]?.string)
            site = EnergyScreens.filled(json["site"]?.string)
            meter = EnergyScreens.filled(json["meter"]?.string)
            meterID = EnergyScreens.filled(json["meter_id"]?.text)
            equipment = EnergyScreens.filled(json["equipment"]?.string)
            assignedTo = EnergyScreens.filled(json["assigned_to"]?.string)
            evidence = EnergyScreens.facts(json["evidence"])
        }

        public var kindWords: String { EnergyScreens.kindWords(kind) }
        public var tone: String { EnergyScreens.severityTone(severity) }
        public var confidenceWords: String { "\(Int((confidence * 100).rounded()))%" }

        /// "About $4,494 a month (an estimate)", "$187 billed", "Cost not estimated".
        public var costWords: String {
            guard let cost else { return "Cost not estimated" }
            if billed { return "\(EnergyScreens.money(cost)) billed" }
            return "About \(EnergyScreens.money(cost)) a month (an estimate)"
        }

        /// "Founders High (demo) · meter E-FHS".
        public var placeWords: String {
            var parts = [site ?? "District"]
            if let meter { parts.append("meter \(meter)") }
            if let equipment { parts.append(equipment) }
            return parts.joined(separator: " · ")
        }

        /// Who has it now, in a sentence.
        public var whoWords: String {
            if let assignedTo { return "\(assignedTo) has it. Status: \(status)." }
            if status == "Open" { return "Nobody has picked it up yet. Energy Management staff acknowledge it, then close it with what was done." }
            return "Energy Management has it. Status: \(status)."
        }
    }

    public struct Fact: Sendable, Equatable, Hashable {
        public var label: String
        public var value: String
    }

    /// The evidence object as facts: keys made into words, timestamps into dates, sorted by label.
    static func facts(_ json: JSONValue?) -> [Fact] {
        guard let members = json?.object else { return [] }
        return members.keys.sorted().compactMap { key in
            guard let value = members[key], let text = value.text, !value.isBlank else { return nil }
            let label = key.replacingOccurrences(of: "_", with: " ").capitalizedFirst
            if text.count > 18, text.dropFirst(4).hasPrefix("-"), let date = GameTickets.date(text) {
                return Fact(label: label, value: GameTickets.dayWords(date))
            }
            return Fact(label: label, value: text)
        }
    }

    public struct Use: Sendable, Equatable {
        public var commodity: String
        public var unit: String
        public var last30: Double
        public var changePercent: Double?

        /// "Up 4.2% on the 30 days before", or why it isn't compared.
        public var changeWords: String {
            guard let changePercent else { return "Not enough history to compare" }
            let way = changePercent > 0 ? "Up" : "Down"
            return "\(way) \(EnergyScreens.trim(abs(changePercent)))% on the 30 days before"
        }
    }

    public struct SiteTile: Sendable, Equatable, Identifiable {
        public var id: String
        public var label: String
        public var open: Int
        public var worst: Int
        public var atRisk: Double
        public var eui: Double?
        public var costPerSqft: Double?
        /// Why there is no figure: no floor area, no readings, or a unit nobody knows (0783).
        public var euiWhy: String?

        public var openWords: String {
            if open == 0 { return "Nothing open" }
            let risk = atRisk > 0 ? "about \(EnergyScreens.money(atRisk)) a month (estimate)" : "cost not estimated"
            return "\(EnergyScreens.count(open, "open item", "open items")) · \(risk)"
        }

        public var useWords: String {
            var out = eui.map { "\(EnergyScreens.trim($0)) kBtu per sq ft a year" } ?? euiWhy ?? "No floor area"
            if let costPerSqft { out += " · \(EnergyScreens.money(costPerSqft, cents: true)) per sq ft" }
            return out
        }

        public var tone: String { worst >= 60 ? "bad" : (open > 0 ? "warn" : "ok") }
    }

    public struct Cost: Sendable, Equatable, Identifiable {
        public var commodity: String
        public var cost: Double
        public var id: String { commodity }

        public var label: String { EnergyScreens.commodityWords(commodity) }
    }

    public struct CommandCenter: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canWork: Bool
        public var canRun: Bool
        public var sample: Bool
        public var exceptions: [Exception]
        public var atRisk: Double
        public var cost12m: Double
        public var costPrior12m: Double?
        public var use: [Use]
        public var peakDemand: Double?
        public var peakAt: Date?
        public var metersReporting: Int
        public var metersInterval: Int
        public var sites: [SiteTile]
        public var costByCommodity: [Cost]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : (EnergyScreens.filled(json["reason"]?.string) ?? EnergyScreens.notYours)
            canWork = json["can_work"]?.bool ?? false
            canRun = json["can_run"]?.bool ?? false
            sample = json["sample"]?.bool ?? false
            exceptions = (json["exceptions"]?.array ?? []).compactMap { Exception(json: $0) }
            atRisk = EnergyScreens.number(json["est_monthly_at_risk"]) ?? 0
            cost12m = EnergyScreens.number(json["cost_12m"]) ?? 0
            costPrior12m = EnergyScreens.number(json["cost_prior_12m"])
            use = (json["use"]?.array ?? []).map { u in
                Use(commodity: u["commodity"]?.string ?? "", unit: u["unit"]?.string ?? "",
                    last30: EnergyScreens.number(u["last_30"]) ?? 0, changePercent: EnergyScreens.number(u["change_pct"]))
            }
            peakDemand = EnergyScreens.number(json["peak_demand"]?["value"])
            peakAt = GameTickets.date(json["peak_demand"]?["at"]?.string)
            metersReporting = Int(EnergyScreens.number(json["meters"]?["reporting"]) ?? 0)
            metersInterval = Int(EnergyScreens.number(json["meters"]?["interval"]) ?? 0)
            sites = (json["sites"]?.array ?? []).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return SiteTile(id: id, label: s["label"]?.string ?? s["name"]?.string ?? "Building",
                                open: Int(EnergyScreens.number(s["open"]) ?? 0), worst: Int(EnergyScreens.number(s["worst"]) ?? 0),
                                atRisk: EnergyScreens.number(s["at_risk"]) ?? 0, eui: EnergyScreens.number(s["eui"]),
                                costPerSqft: EnergyScreens.number(s["cost_per_sqft"]), euiWhy: EnergyScreens.filled(s["eui_why"]?.string))
            }
            costByCommodity = (json["cost_by_commodity"]?.array ?? []).map { c in
                Cost(commodity: c["commodity"]?.string ?? "", cost: EnergyScreens.number(c["cost"]) ?? 0)
            }
        }

        public var high: Int { exceptions.filter { $0.tone == "bad" }.count }

        /// "Up 89% on the year before", or why it isn't compared.
        public var yearWords: String {
            guard let prior = costPrior12m, prior > 0 else { return "No earlier year on file to compare" }
            let pct = Int(((cost12m / prior - 1) * 100).rounded())
            let way = pct > 0 ? "Up" : "Down"
            return "\(way) \(abs(pct))% on the year before"
        }

        public var electricity: Use? { use.first { $0.commodity == "electricity" } }

        /// The open items at one campus, or all of them.
        public func exceptions(at site: String?) -> [Exception] {
            guard let site else { return exceptions }
            return exceptions.filter { $0.site == site }
        }

        /// What the screen says first: what needs attention, and who acts next.
        public var headline: String {
            if exceptions.isEmpty { return EnergyScreens.nothingOpen }
            let what = EnergyScreens.count(exceptions.count, "item needs", "items need")
            let money = atRisk > 0 ? " About \(EnergyScreens.money(atRisk)) a month is at stake, as an estimate." : ""
            return "\(what) attention, most important first.\(money) Energy Management staff work each one."
        }
    }

    // MARK: Working an exception

    public static func workArgs(_ id: String, status: String, note: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_id": .string(id), "p_status": .string(status)]
        let said = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !said.isEmpty { args["p_note"] = .string(said) }
        return .object(args)
    }

    /// The decision card for one item: the evidence the rule found, then Resolve, Acknowledge (or Still working),
    /// and Dismiss. The stack's work_energy_exception checks again that this person may.
    public static func card(for x: Exception) -> CheckCard {
        let what = x.meter == nil ? "record" : "meter"
        let sure: Bool? = x.confidence >= 0.7 ? true : nil
        let sureFix: String? = x.confidence >= 0.7 ? nil : "Look at the evidence before acting on it."
        let costed: Bool? = x.cost == nil ? nil : true
        let costFix: String? = x.cost == nil ? "This account has no bills to take a rate from." : nil
        var reasons: [CheckReason] = [
            CheckReason(name: "Found by", ok: true, text: "A rule on this \(what)'s own history: \(x.kindWords.lowercased())."),
            CheckReason(name: "Confidence", ok: sure, text: "\(x.confidenceWords) sure it is real.", fix: sureFix),
            CheckReason(name: "Cost", ok: costed, text: x.costWords + ".", fix: costFix),
        ]
        if x.sample {
            reasons.append(CheckReason(name: "Sample data", ok: nil, text: EnergyScreens.sampleNote))
        }
        var lines = [CheckLine(label: "Where", value: x.placeWords), CheckLine(label: "Severity", value: x.severity),
                     CheckLine(label: "Status", value: x.status)]
        if let seen = x.firstSeen { lines.append(CheckLine(label: "First seen", value: GameTickets.dayWords(seen))) }
        let summary = [x.likelyCause.map { "Likely cause: \($0)" }, x.nextStep.map { "Next step: \($0)" }]
            .compactMap { $0 }.joined(separator: " ")
        return CheckCard(title: x.title, lines: lines, verdict: x.nextStep ?? "Look into it", tone: x.tone,
                         summary: summary, reasons: reasons)
    }

    public static func decision(for x: Exception) -> Decision {
        let hold = x.status == "Open"
            ? Decision.Option(choice: .hold, label: "Acknowledge",
                              effect: "Marks it acknowledged, so everyone sees someone has it. It stays on the list.", call: .work_energy_exception)
            : Decision.Option(choice: .hold, label: "Still working",
                              effect: "Marks it in progress. It stays on the list until it is closed.", call: .work_energy_exception)
        let options = [
            Decision.Option(choice: .approve, label: "Resolved",
                            effect: "Closes it as fixed, with what was done. If the problem comes back it is raised again.",
                            needsReason: true, call: .work_energy_exception),
            hold,
            Decision.Option(choice: .decline, label: "Dismiss",
                            effect: "Closes it as expected, not a problem, with your reason. If it comes back it is raised again.",
                            needsReason: true, call: .work_energy_exception),
        ]
        return Decision(options: options, recommended: .hold,
                        note: "Nothing is changed at the building from here. A person fixes it there.")
    }

    /// The status work_energy_exception takes for a choice on the card.
    public static func status(for choice: Decision.Choice, current: String) -> String {
        switch choice {
        case .approve: return "Resolved"
        case .decline: return "Dismissed"
        case .hold: return current == "Open" ? "Acknowledged" : "In progress"
        }
    }

    public static func workedWords(_ status: String) -> String {
        switch status {
        case "Resolved": return "Closed as resolved. If it comes back it will be raised again."
        case "Dismissed": return "Dismissed. If it comes back it will be raised again."
        case "Acknowledged": return "Acknowledged. It stays on the list until it is closed."
        default: return "Marked in progress."
        }
    }

    /// "Checked. 3 items open or refreshed."
    public static func ranWords(_ reply: JSONValue) -> String {
        if reply["allowed"]?.bool != true { return filled(reply["reason"]?.string) ?? "The checks did not run." }
        let n = Int(number(reply["raised_or_refreshed"]) ?? 0)
        return "Checked. \(count(n, "item", "items")) open or refreshed."
    }

    // MARK: A meter's or a point's hours

    public struct Hour: Sendable, Equatable, Identifiable {
        public var at: Date
        public var value: Double?
        public var id: Date { at }
    }

    /// meter_profile or point_history. Hours with no reading stay empty; they are never drawn as zero.
    public struct Profile: Sendable, Equatable {
        public var found: Bool
        public var name: String
        public var unit: String
        public var sample: Bool
        public var hours: [Hour]

        public init(json: JSONValue) {
            found = json["allowed"]?.bool ?? false
            name = json["meter"]?.text ?? ""
            unit = json["unit"]?.string ?? ""
            sample = json["sample"]?.bool ?? false
            hours = (json["hours"]?.array ?? []).compactMap { h in
                guard let at = GameTickets.date(h["t"]?.string) else { return nil }
                return Hour(at: at, value: EnergyScreens.number(h["v"]))
            }
        }

        public var missing: Int { hours.filter { $0.value == nil }.count }
        public var highest: Double { hours.compactMap(\.value).max() ?? 0 }

        /// "kWh an hour · 3 hours with no reading".
        public var captionWords: String {
            let per = unit.isEmpty ? "Value each hour" : "\(unit) an hour"
            guard missing > 0 else { return per }
            return "\(per) · \(EnergyScreens.count(missing, "hour", "hours")) with no reading, left as a gap"
        }
    }

    public static func profileArgs(meter: String, days: Int) -> JSONValue {
        .object(["p_meter": .string(meter), "p_days": .number(Double(max(1, min(31, days))))])
    }

    public static func historyArgs(point: String, hours: Int) -> JSONValue {
        .object(["p_point": .string(point), "p_hours": .number(Double(max(1, min(336, hours))))])
    }

    // MARK: Equipment

    public struct Point: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var role: String
        public var name: String?
        public var value: Double?
        public var unit: String?
        public var at: Date?

        /// "60.8 degF", "1 (on)", "No reading yet".
        public var valueWords: String { EnergyScreens.readingWords(value, unit: unit) }
    }

    public static func readingWords(_ value: Double?, unit: String?) -> String {
        guard let value else { return "No reading yet" }
        let shown = trim(value)
        switch unit {
        case "on/off"?: return value != 0 ? "On" : "Off"
        case let u? where !u.isEmpty: return "\(shown) \(u)"
        default: return shown
        }
    }

    public struct Equipment: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var type: String
        public var site: String
        public var serves: String?
        public var asset: String?
        public var open: Int
        public var sample: Bool
        public var points: [Point]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            name = json["name"]?.string ?? "Equipment"
            type = json["type"]?.string ?? ""
            site = json["site"]?.string ?? ""
            serves = EnergyScreens.filled(json["serves"]?.string)
            asset = EnergyScreens.filled(json["asset"]?.string)
            open = Int(EnergyScreens.number(json["open"]) ?? 0)
            sample = json["sample"]?.bool ?? false
            points = (json["points"]?.array ?? []).compactMap { p in
                guard let pid = p["id"]?.text else { return nil }
                return Point(id: pid, role: p["role"]?.string ?? "Point", name: EnergyScreens.filled(p["name"]?.string),
                             value: EnergyScreens.number(p["value"]), unit: EnergyScreens.filled(p["unit"]?.string),
                             at: GameTickets.date(p["at"]?.string))
            }
        }

        /// "Air handling unit · Classroom wing".
        public var kindWords: String { [type, serves ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }

        public var faultWords: String { open == 0 ? "No open faults" : EnergyScreens.count(open, "open fault", "open faults") }
    }

    public struct LoosePoint: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var connection: String
        public var address: String
        public var name: String?
        public var unit: String?
        public var value: Double?
        public var at: Date?
        public var sample: Bool

        public var title: String { name ?? address }
    }

    public struct Connection: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var protocolCode: String
        public var address: String?
        public var gateway: String?
        public var pollSeconds: Int
        public var status: String
        public var lastOK: Date?
        public var lastError: String?
        public var points: Int
        public var unmapped: Int
        public var sample: Bool

        public var readEveryWords: String {
            pollSeconds >= 60 ? "Read every \(Int((Double(pollSeconds) / 60).rounded())) min" : "Read every \(pollSeconds) s"
        }
    }

    public struct Gateway: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var host: String?
        public var version: String?
        public var lastSeen: Date?
        public var revoked: Bool
        public var online: Bool

        public var stateWords: String { revoked ? "Removed" : (online ? "Online" : "Not heard from") }
    }

    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        /// "Main building|FHS": the building's name and its campus key, as the website's pickers send them.
        public var id: String { "\(name)|\(locationKey)" }
        public var label: String
        public var name: String
        public var locationKey: String

        static func list(_ json: JSONValue?, label: (JSONValue) -> String) -> [Place] {
            (json?.array ?? []).compactMap { s in
                guard let key = s["location_key"]?.text, let name = s["name"]?.string else { return nil }
                return Place(label: label(s), name: name, locationKey: key)
            }
        }
    }

    public struct EquipmentHome: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var canSetup: Bool
        public var demo: Bool
        public var equipment: [Equipment]
        public var loose: [LoosePoint]
        public var connections: [Connection]
        public var gateways: [Gateway]
        public var places: [Place]
        public var types: [Pick]
        public var roles: [Pick]
        public var roleUnits: [String: String]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : (EnergyScreens.filled(json["reason"]?.string) ?? EnergyScreens.notYours)
            canManage = json["can_manage"]?.bool ?? false
            canSetup = json["can_setup"]?.bool ?? false
            demo = json["demo"]?.bool ?? false
            equipment = (json["equipment"]?.array ?? []).compactMap { Equipment(json: $0) }
            loose = (json["unmapped"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return LoosePoint(id: id, connection: p["connection"]?.string ?? "", address: p["address"]?.string ?? "",
                                  name: EnergyScreens.filled(p["name"]?.string), unit: EnergyScreens.filled(p["unit"]?.string),
                                  value: EnergyScreens.number(p["value"]), at: GameTickets.date(p["at"]?.string),
                                  sample: p["sample"]?.bool ?? false)
            }
            connections = (json["connections"]?.array ?? []).compactMap { c in
                guard let id = c["id"]?.text else { return nil }
                return Connection(id: id, name: c["name"]?.string ?? "Connection", protocolCode: c["protocol"]?.string ?? "",
                                  address: EnergyScreens.filled(c["address"]?.string), gateway: EnergyScreens.filled(c["gateway"]?.string),
                                  pollSeconds: Int(EnergyScreens.number(c["poll_seconds"]) ?? 300), status: c["status"]?.string ?? "",
                                  lastOK: GameTickets.date(c["last_ok"]?.string), lastError: EnergyScreens.filled(c["last_error"]?.string),
                                  points: Int(EnergyScreens.number(c["points"]) ?? 0), unmapped: Int(EnergyScreens.number(c["unmapped"]) ?? 0),
                                  sample: c["sample"]?.bool ?? false)
            }
            gateways = (json["gateways"]?.array ?? []).compactMap { g in
                guard let id = g["id"]?.text else { return nil }
                return Gateway(id: id, name: g["name"]?.string ?? "Gateway", host: EnergyScreens.filled(g["host"]?.text),
                               version: EnergyScreens.filled(g["version"]?.text), lastSeen: GameTickets.date(g["last_seen"]?.string),
                               revoked: g["revoked"]?.bool ?? false, online: g["online"]?.bool ?? false)
            }
            places = Place.list(json["sites"]) { $0["label"]?.string ?? $0["name"]?.string ?? "Building" }
            types = Pick.list(json["types"])
            roles = Pick.list(json["roles"])
            var units: [String: String] = [:]
            for r in json["roles"]?.array ?? [] {
                if let key = r["value"]?.text, let unit = EnergyScreens.filled(r["unit"]?.string) { units[key] = unit }
            }
            roleUnits = units
        }

        public var withFaults: Int { equipment.filter { $0.open > 0 }.count }
        public var activeGateways: [Gateway] { gateways.filter { !$0.revoked } }
        public var sample: Bool { connections.contains { $0.sample } }

        public var headline: String {
            if equipment.isEmpty { return "No equipment is set up yet. Add it here or on Bulk import, then name its points." }
            var parts = ["\(EnergyScreens.count(equipment.count, "piece", "pieces")) of equipment, read through a gateway inside the district."]
            if withFaults > 0 {
                let verb = withFaults == 1 ? "has" : "have"
                parts.append("\(withFaults) \(verb) an open fault on the command center.")
            }
            if !loose.isEmpty { parts.append("\(EnergyScreens.count(loose.count, "point waits", "points wait")) to be named.") }
            return parts.joined(separator: " ")
        }
    }

    public struct EquipmentDraft: Sendable, Equatable {
        public var place = ""
        public var name = ""
        public var type = ""
        public var serves = ""
        public var asset = ""

        public init() {}

        public var problem: String? {
            if place.isEmpty { return "Choose the building." }
            if name.trimmingCharacters(in: .whitespaces).count < 2 { return "Give it a name, such as RTU-3." }
            if type.isEmpty { return "Choose what kind of equipment it is." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil, case let (site, key)? = EnergyScreens.split(place) else { return nil }
            var a: [String: JSONValue] = ["p_location_key": .string(key), "p_site": .string(site),
                                          "p_name": .string(name.trimmingCharacters(in: .whitespaces)), "p_type": .string(type)]
            EnergyScreens.put(&a, "p_asset_key", asset)
            EnergyScreens.put(&a, "p_serves", serves)
            return .object(a)
        }
    }

    public struct PointDraft: Sendable, Equatable {
        public var point: String
        public var equipment = ""
        public var role = ""
        public var unit: String

        public init(point: LoosePoint) {
            self.point = point.id
            unit = point.unit ?? ""
        }

        public var problem: String? {
            if equipment.isEmpty { return "Choose the equipment it belongs to." }
            if role.isEmpty { return "Choose what it measures." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil else { return nil }
            var a: [String: JSONValue] = ["p_point": .string(point), "p_equipment": .string(equipment), "p_role": .string(role)]
            EnergyScreens.put(&a, "p_unit", unit)
            return .object(a)
        }
    }

    public struct ConnectionDraft: Sendable, Equatable {
        public var name = ""
        public var protocolCode = "bacnet_ip"
        public var gateway = ""
        public var address = ""
        public var poll = "300"

        public init() {}

        public var pollValue: Int? {
            guard let n = Int(poll.trimmingCharacters(in: .whitespaces)), n >= 30, n <= 3600 else { return nil }
            return n
        }

        public var problem: String? {
            if name.trimmingCharacters(in: .whitespaces).count < 2 { return "Give the connection a name." }
            if protocolCode != "simulator", gateway.isEmpty { return "Choose the gateway that reads it." }
            if pollValue == nil { return "Read it between every 30 seconds and every hour (3600)." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil, let pollValue else { return nil }
            var a: [String: JSONValue] = ["p_name": .string(name.trimmingCharacters(in: .whitespaces)),
                                          "p_protocol": .string(protocolCode), "p_poll_seconds": .number(Double(pollValue))]
            EnergyScreens.put(&a, "p_gateway", gateway)
            EnergyScreens.put(&a, "p_address", address)
            return .object(a)
        }
    }

    public static func revokeArgs(_ gateway: String) -> JSONValue { .object(["p_id": .string(gateway)]) }

    // MARK: Accounts and meters

    public struct Meter: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var number: String
        public var name: String?
        public var unit: String
        public var intervalMinutes: Int?
        public var source: String
        public var under: String?
        public var lastReading: Date?
        public var serves: [String]
        public var accountNumber: String

        public var sample: Bool { source == "simulated" }
        public var hasInterval: Bool { intervalMinutes != nil }

        /// "60-minute, simulated", "Bills only".
        public var dataWords: String {
            guard let intervalMinutes else { return "Bills only" }
            return "\(intervalMinutes)-minute, \(source.replacingOccurrences(of: "_", with: " "))"
        }
    }

    public struct Account: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var number: String
        public var provider: String
        public var commodity: String
        public var serviceAddress: String?
        public var rateName: String?
        public var rate: Double?
        public var cycleDays: Int
        public var ledgerAccount: String?
        public var status: String
        public var lastBill: String?
        public var meters: [Meter]

        public var rateWords: String { rate.map { "$\(EnergyScreens.trim($0)) a unit" } ?? "No bills yet" }
    }

    public struct Building: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var campus: String
        public var name: String
        public var locationKey: String
        public var floorArea: Double?
        public var yearBuilt: Int?
        public var students: Int?
    }

    public struct Provider: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var commodities: [String]
        public var vendorKey: String?
        public var phone: String?

        public var suppliesWords: String { commodities.map(EnergyScreens.commodityWords).joined(separator: ", ") }
    }

    public struct AccountsHome: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canSetup: Bool
        public var accounts: [Account]
        public var buildings: [Building]
        public var providers: [Provider]
        public var locations: [Pick]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : (EnergyScreens.filled(json["reason"]?.string) ?? EnergyScreens.notYours)
            canSetup = json["can_setup"]?.bool ?? false
            accounts = (json["accounts"]?.array ?? []).compactMap { a in
                guard let id = a["id"]?.text else { return nil }
                let number = a["account_number"]?.text ?? ""
                let meters: [Meter] = (a["meters"]?.array ?? []).compactMap { m in
                    guard let mid = m["id"]?.text else { return nil }
                    let serves: [String] = (m["serves"]?.array ?? []).compactMap { s in
                        guard let site = s["site"]?.string else { return nil }
                        let share = EnergyScreens.number(s["share"]) ?? 1
                        return share < 1 ? "\(site) \(Int((share * 100).rounded()))%" : site
                    }
                    let interval = EnergyScreens.number(m["interval_minutes"]).map { Int($0) }
                    return Meter(id: mid, number: m["meter_number"]?.text ?? "", name: EnergyScreens.filled(m["name"]?.string),
                                 unit: m["unit"]?.string ?? "", intervalMinutes: interval, source: m["source"]?.string ?? "manual",
                                 under: EnergyScreens.filled(m["under"]?.text), lastReading: GameTickets.date(m["last_reading"]?.string),
                                 serves: serves, accountNumber: number)
                }
                return Account(id: id, number: number, provider: a["provider"]?.string ?? "", commodity: a["commodity"]?.string ?? "",
                               serviceAddress: EnergyScreens.filled(a["service_address"]?.string), rateName: EnergyScreens.filled(a["rate_name"]?.string),
                               rate: EnergyScreens.number(a["rate"]), cycleDays: Int(EnergyScreens.number(a["cycle_days"]) ?? 30),
                               ledgerAccount: EnergyScreens.filled(a["ledger_account"]?.text), status: a["status"]?.string ?? "",
                               lastBill: EnergyScreens.filled(a["last_bill"]?.string), meters: meters)
            }
            buildings = (json["sites"]?.array ?? []).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return Building(id: id, campus: s["campus"]?.string ?? "", name: s["name"]?.string ?? "",
                                locationKey: s["location_key"]?.text ?? "", floorArea: EnergyScreens.number(s["floor_area"]),
                                yearBuilt: EnergyScreens.number(s["year_built"]).map { Int($0) },
                                students: EnergyScreens.number(s["students"]).map { Int($0) })
            }
            providers = (json["providers"]?.array ?? []).compactMap { p in
                guard let id = p["id"]?.text else { return nil }
                return Provider(id: id, name: p["name"]?.string ?? "", commodities: (p["commodities"]?.array ?? []).compactMap(\.string),
                                vendorKey: EnergyScreens.filled(p["vendor_key"]?.text), phone: EnergyScreens.filled(p["phone"]?.text))
            }
            locations = (json["locations"]?.array ?? []).compactMap { l in
                guard let key = l["key"]?.text else { return nil }
                return Pick(key, l["name"]?.string ?? key)
            }
        }

        public var meters: [Meter] { accounts.flatMap(\.meters) }
        public var sample: Bool { meters.contains { $0.sample } }

        /// Buildings as the pickers offer them: "Founders High (demo) · Main building".
        public var places: [Place] {
            buildings.map { Place(label: "\($0.campus) · \($0.name)", name: $0.name, locationKey: $0.locationKey) }
        }

        public var headline: String {
            if accounts.isEmpty { return "No utility accounts yet. Add one here, or load them on Bulk import." }
            return "\(EnergyScreens.count(accounts.count, "utility account", "utility accounts")) with \(EnergyScreens.count(meters.count, "meter", "meters")). Open an account for its meters, and a meter for its last two weeks."
        }
    }

    public struct ProviderDraft: Sendable, Equatable {
        public var name = ""
        public var vendorKey = ""
        public var phone = ""

        public init() {}

        public var problem: String? { name.trimmingCharacters(in: .whitespaces).count < 2 ? "Give the provider's name." : nil }

        public var args: JSONValue? {
            guard problem == nil else { return nil }
            var a: [String: JSONValue] = ["p_name": .string(name.trimmingCharacters(in: .whitespaces))]
            EnergyScreens.put(&a, "p_vendor_key", vendorKey)
            EnergyScreens.put(&a, "p_phone", phone)
            return .object(a)
        }
    }

    public struct BuildingDraft: Sendable, Equatable {
        public var location = ""
        public var name = "Main building"
        public var floorArea = ""
        public var yearBuilt = ""
        public var students = ""

        public init() {}

        public var problem: String? {
            if location.isEmpty { return "Choose the campus or site." }
            if name.trimmingCharacters(in: .whitespaces).isEmpty { return "Give the building a name." }
            if !floorArea.isBlankText, EnergyScreens.positive(floorArea) == nil { return "Write the floor area as a number of square feet." }
            if !yearBuilt.isBlankText, EnergyScreens.whole(yearBuilt).map({ (1800...2100).contains($0) }) != true { return "Write the year built, such as 1998." }
            if !students.isBlankText, EnergyScreens.whole(students).map({ $0 >= 0 }) != true { return "Write the number of students as a whole number." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil else { return nil }
            var a: [String: JSONValue] = ["p_location_key": .string(location), "p_name": .string(name.trimmingCharacters(in: .whitespaces))]
            if let v = EnergyScreens.positive(floorArea) { a["p_floor_area_sqft"] = .number(v) }
            if let v = EnergyScreens.whole(yearBuilt) { a["p_year_built"] = .number(Double(v)) }
            if let v = EnergyScreens.whole(students) { a["p_students"] = .number(Double(v)) }
            return .object(a)
        }
    }

    public struct AccountDraft: Sendable, Equatable {
        public var provider = ""
        public var number = ""
        public var commodity = "electricity"
        public var serviceAddress = ""
        public var rateName = ""
        public var cycleDays = "30"
        public var ledgerAccount = ""

        public init() {}

        public var problem: String? {
            if provider.isEmpty { return "Choose the provider. Add it first if it isn't listed." }
            if number.trimmingCharacters(in: .whitespaces).isEmpty { return "Write the account number as printed on the bill." }
            if EnergyScreens.whole(cycleDays).map({ $0 >= 7 && $0 <= 400 }) != true { return "Write the days between bills, 7 or more." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil, let cycle = EnergyScreens.whole(cycleDays) else { return nil }
            var a: [String: JSONValue] = ["p_provider": .string(provider), "p_account_number": .string(number.trimmingCharacters(in: .whitespaces)),
                                          "p_commodity": .string(commodity), "p_cycle_days": .number(Double(cycle))]
            EnergyScreens.put(&a, "p_service_address", serviceAddress)
            EnergyScreens.put(&a, "p_rate_name", rateName)
            EnergyScreens.put(&a, "p_ledger_account", ledgerAccount)
            return .object(a)
        }
    }

    public struct MeterDraft: Sendable, Equatable {
        public var account = ""
        public var number = ""
        public var name = ""
        public var unit = "kWh"
        public var multiplier = "1"
        /// 0 for bills only; 15, 30 or 60 for interval data.
        public var interval = 0
        public var place = ""
        public var parent = ""

        public init() {}

        public var problem: String? {
            if account.isEmpty { return "Choose the utility account." }
            if number.trimmingCharacters(in: .whitespaces).isEmpty { return "Write the meter number." }
            if unit.trimmingCharacters(in: .whitespaces).isEmpty { return "Write the unit, such as kWh, therm or gal." }
            if EnergyScreens.positive(multiplier) == nil { return "Write the multiplier as a number, usually 1." }
            return nil
        }

        public var args: JSONValue? {
            guard problem == nil, let mult = EnergyScreens.positive(multiplier) else { return nil }
            var sites: [JSONValue] = []
            if case let (site, key)? = EnergyScreens.split(place) {
                sites.append(.object(["site": .string(site), "location": .string(key), "share": .number(1)]))
            }
            var a: [String: JSONValue] = ["p_account_number": .string(account), "p_meter_number": .string(number.trimmingCharacters(in: .whitespaces)),
                                          "p_unit": .string(unit.trimmingCharacters(in: .whitespaces)), "p_sites": .array(sites),
                                          "p_multiplier": .number(mult), "p_source": .string(interval > 0 ? "file" : "manual")]
            if interval > 0 { a["p_interval_minutes"] = .number(Double(interval)) }
            EnergyScreens.put(&a, "p_name", name)
            EnergyScreens.put(&a, "p_parent_meter", parent)
            return .object(a)
        }
    }

    // MARK: Bills

    public struct Line: Sendable, Equatable, Hashable {
        public var kind: String
        public var description: String?
        public var amount: Double
    }

    public struct Finding: Sendable, Equatable, Hashable {
        public var title: String
        public var detail: String
        public var status: String
        public var cost: Double?

        public var isOpen: Bool { status != "Resolved" && status != "Dismissed" }
    }

    public struct Bill: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var accountNumber: String
        public var provider: String
        public var commodity: String
        public var invoiceNumber: String?
        public var periodStart: String
        public var periodEnd: String
        public var usage: Double?
        public var demand: Double?
        public var amount: Double
        public var dueOn: String?
        public var estimatedRead: Bool
        public var source: String
        public var status: String
        public var requisition: String?
        public var reviewNote: String?
        public var ready: Bool
        public var hasDocument: Bool
        public var lines: [Line]
        public var findings: [Finding]

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            accountNumber = json["account_number"]?.text ?? ""
            provider = json["provider"]?.string ?? ""
            commodity = json["commodity"]?.string ?? ""
            invoiceNumber = EnergyScreens.filled(json["invoice_number"]?.text)
            periodStart = json["period_start"]?.string ?? ""
            periodEnd = json["period_end"]?.string ?? ""
            usage = EnergyScreens.number(json["usage"])
            demand = EnergyScreens.number(json["demand"])
            amount = EnergyScreens.number(json["amount"]) ?? 0
            dueOn = EnergyScreens.filled(json["due_on"]?.string)
            estimatedRead = json["estimated_read"]?.bool ?? false
            source = json["source"]?.string ?? ""
            status = json["status"]?.string ?? ""
            requisition = EnergyScreens.filled(json["requisition"]?.text)
            reviewNote = EnergyScreens.filled(json["review_note"]?.string)
            ready = json["ready"]?.bool ?? false
            hasDocument = json["has_document"]?.bool ?? false
            lines = (json["lines"]?.array ?? []).map { l in
                Line(kind: l["kind"]?.string ?? "other", description: EnergyScreens.filled(l["description"]?.string),
                     amount: EnergyScreens.number(l["amount"]) ?? 0)
            }
            findings = (json["findings"]?.array ?? []).map { f in
                Finding(title: f["title"]?.string ?? "", detail: f["description"]?.string ?? "", status: f["status"]?.string ?? "",
                        cost: EnergyScreens.number(f["est"]))
            }
        }

        public var sample: Bool { source == "simulated" }
        public var openFindings: Int { findings.filter(\.isOpen).count }
        public var periodWords: String { "\(EnergyScreens.shortDay(periodStart)) to \(EnergyScreens.shortDay(periodEnd))" }
        public var amountWords: String { EnergyScreens.money(amount, cents: true) }

        /// "2 to look at", "Reviewed", "Nothing found".
        public var checksWords: String {
            if findings.isEmpty { return "Nothing found" }
            return openFindings > 0 ? "\(openFindings) to look at" : "Reviewed"
        }

        /// Where the bill stands and who has it next. Every next step is on the website: entering, reviewing and
        /// sending a bill for payment make it ready to be paid.
        public var nextWords: String {
            switch status {
            case "Payment requested":
                let req = requisition.map { " as \($0)" } ?? ""
                return "Business and Finance has it\(req). Someone there approves it; nothing is paid from Energy."
            case "Flagged":
                return "A second person in Energy Management reviews the checks, then it can be sent for payment. \(EnergyScreens.onWebsite)"
            default:
                if !ready { return "It needs the provider's vendor and an account code before it can be sent for payment. \(EnergyScreens.onWebsite)" }
                return "Ready to send to Business and Finance as a requisition. \(EnergyScreens.onWebsite)"
            }
        }
    }

    public struct Intake: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var receivedAt: Date?
        public var receivedBy: String?
        public var proposedBy: String?
        public var path: String?

        /// The document itself, to open on the phone.
        public var file: RecordFile? {
            guard let path else { return nil }
            return RecordFile(json: .object(["title": .string(name), "path": .string(path)]))
        }

        public var fieldsWords: String {
            switch proposedBy {
            case "agent"?: return "Fields proposed by the agent. A person checks each one against the document."
            case _?: return "Started by a person."
            default: return "Not started."
            }
        }
    }

    public struct Expected: Sendable, Equatable, Identifiable, Hashable {
        public var accountNumber: String
        public var provider: String
        public var commodity: String
        public var lastBillEnds: String
        public var cycleDays: Int
        public var expectedBy: String
        public var daysLate: Int
        public var sample: Bool
        public var id: String { accountNumber }

        public var stateWords: String { daysLate > 0 ? EnergyScreens.count(daysLate, "day late", "days late") : "On time" }
    }

    public struct BillsHome: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canEnter: Bool
        public var intake: [Intake]
        public var expected: [Expected]
        public var bills: [Bill]
        public var monthAmount: Double
        public var monthReceived: Int

        public static let statuses = ["Flagged", "Entered", "Reviewed", "Payment requested"]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : (EnergyScreens.filled(json["reason"]?.string) ?? EnergyScreens.notYours)
            canEnter = json["can_enter"]?.bool ?? false
            intake = (json["intake"]?.array ?? []).compactMap { i in
                guard let id = i["id"]?.text else { return nil }
                return Intake(id: id, name: EnergyScreens.filled(i["file_name"]?.string) ?? EnergyScreens.filled(i["document"]?.string) ?? "Bill document",
                              receivedAt: GameTickets.date(i["received_at"]?.string), receivedBy: EnergyScreens.filled(i["received_by"]?.string),
                              proposedBy: EnergyScreens.filled(i["proposed_by"]?.string), path: EnergyScreens.filled(i["storage_path"]?.string))
            }
            expected = (json["expected"]?.array ?? []).map { e in
                Expected(accountNumber: e["account_number"]?.text ?? "", provider: e["provider"]?.string ?? "",
                         commodity: e["commodity"]?.string ?? "", lastBillEnds: e["last_bill_ends"]?.string ?? "",
                         cycleDays: Int(EnergyScreens.number(e["cycle_days"]) ?? 30), expectedBy: e["expected_by"]?.string ?? "",
                         daysLate: Int(EnergyScreens.number(e["days_late"]) ?? 0), sample: e["sample"]?.bool ?? false)
            }
            bills = (json["bills"]?.array ?? []).compactMap { Bill(json: $0) }
            monthAmount = EnergyScreens.number(json["month"]?["amount"]) ?? 0
            monthReceived = Int(EnergyScreens.number(json["month"]?["received"]) ?? 0)
        }

        public var late: [Expected] { expected.filter { $0.daysLate > 0 } }
        public var sample: Bool { bills.contains { $0.sample } }

        public func bills(status: String?) -> [Bill] {
            guard let status else { return bills }
            return bills.filter { $0.status == status }
        }

        public func count(_ status: String) -> Int { bills.filter { $0.status == status }.count }

        public var headline: String {
            var parts: [String] = []
            if !intake.isEmpty { parts.append("\(EnergyScreens.count(intake.count, "document waits", "documents wait")) to be keyed.") }
            if !late.isEmpty { parts.append("\(EnergyScreens.count(late.count, "bill is", "bills are")) past their usual cycle.") }
            let flagged = count("Flagged")
            if flagged > 0 { parts.append("\(EnergyScreens.count(flagged, "bill is", "bills are")) flagged for a second person's review.") }
            if parts.isEmpty { parts.append("Nothing is waiting on Energy Management.") }
            parts.append("Bills go to Business and Finance as a requisition when a person sends them, on the website. Nothing is paid from here.")
            return parts.joined(separator: " ")
        }
    }

    public static func rejectArgs(intake: String, note: String) -> JSONValue? {
        let why = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !intake.isEmpty, why.count >= 5 else { return nil }
        return .object(["p_intake": .string(intake), "p_note": .string(why)])
    }

    /// energy_app_bill_upload's arguments: the stored file, and its name.
    public static func uploadArgs(_ doc: UploadedDocument, name: String) -> JSONValue {
        var a: [String: JSONValue] = ["p_doc": doc.json]
        put(&a, "p_file_name", name)
        return .object(a)
    }

    public static func uploadedWords(_ reply: JSONValue) -> String {
        if reply["allowed"]?.bool != true { return filled(reply["reason"]?.string) ?? "The bill was not received." }
        return "Received. It waits on this screen to be keyed on the website, where a person checks it and enters it."
    }

    // MARK: Budget and forecast

    public struct BudgetSite: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var label: String
        public var name: String
        public var locationKey: String
        public var weatherStation: String?
        public var actual: Double?
        public var budgetToDate: Double?
        public var budgetYear: Double?
        public var variancePercent: Double?
        public var sample: Bool

        public var place: Place { Place(label: label, name: name, locationKey: locationKey) }

        /// "Over by 9.3%", "Under by 2%", or nil with no budget to date.
        public var varianceWords: String? {
            guard let v = variancePercent else { return nil }
            let way = v > 0 ? "Over" : "Under"
            return "\(way) by \(EnergyScreens.trim(abs(v)))%"
        }

        public var tone: String {
            guard let v = variancePercent else { return "ok" }
            return v > 5 ? "bad" : (v > 0 ? "warn" : "ok")
        }
    }

    public struct Forecast: Sendable, Equatable, Identifiable, Hashable {
        public var accountNumber: String
        public var provider: String
        public var commodity: String
        public var expected: Double?
        public var low: Double?
        public var high: Double?
        public var basis: String?
        public var id: String { accountNumber }

        public var rangeWords: String {
            guard let low, let high else { return "No forecast" }
            return "\(EnergyScreens.money(low)) to \(EnergyScreens.money(high))"
        }

        public var basisWords: String {
            basis ?? "Fewer than 15 months of bills on this account. A forecast needs last year to compare with."
        }
    }

    public struct BudgetHome: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canSet: Bool
        public var fiscalYearStarts: String
        public var sites: [BudgetSite]
        public var actual: Double
        public var budgetToDate: Double?
        public var budgetYear: Double?
        public var forecast: [Forecast]
        public var forecastExpected: Double?
        public var forecastLow: Double?
        public var forecastHigh: Double?
        public var forecastWithout: Int
        public var weatherDays: Int
        public var weatherLatest: String?
        public var weatherSample: Bool

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : (EnergyScreens.filled(json["reason"]?.string) ?? EnergyScreens.notYours)
            canSet = json["can_set"]?.bool ?? false
            fiscalYearStarts = json["fiscal_year_starts"]?.string ?? ""
            sites = (json["sites"]?.array ?? []).compactMap { s in
                guard let id = s["id"]?.text else { return nil }
                return BudgetSite(id: id, label: s["label"]?.string ?? "", name: s["name"]?.string ?? "",
                                  locationKey: s["location_key"]?.text ?? "", weatherStation: EnergyScreens.filled(s["weather_station"]?.string),
                                  actual: EnergyScreens.number(s["actual"]), budgetToDate: EnergyScreens.number(s["budget_to_date"]),
                                  budgetYear: EnergyScreens.number(s["budget_year"]), variancePercent: EnergyScreens.number(s["variance_pct"]),
                                  sample: s["sample"]?.bool ?? false)
            }
            actual = EnergyScreens.number(json["totals"]?["actual"]) ?? 0
            budgetToDate = EnergyScreens.number(json["totals"]?["budget_to_date"])
            budgetYear = EnergyScreens.number(json["totals"]?["budget_year"])
            forecast = (json["forecast"]?.array ?? []).map { f in
                Forecast(accountNumber: f["account_number"]?.text ?? "", provider: f["provider"]?.string ?? "",
                         commodity: f["commodity"]?.string ?? "", expected: EnergyScreens.number(f["expected"]),
                         low: EnergyScreens.number(f["low"]), high: EnergyScreens.number(f["high"]),
                         basis: EnergyScreens.filled(f["basis"]?.string))
            }
            forecastExpected = EnergyScreens.number(json["forecast_total"]?["expected"])
            forecastLow = EnergyScreens.number(json["forecast_total"]?["low"])
            forecastHigh = EnergyScreens.number(json["forecast_total"]?["high"])
            forecastWithout = Int(EnergyScreens.number(json["forecast_total"]?["without"]) ?? 0)
            weatherDays = Int(EnergyScreens.number(json["weather"]?["days"]) ?? 0)
            weatherLatest = EnergyScreens.filled(json["weather"]?["latest"]?.string)
            weatherSample = json["weather"]?["sample"]?.bool ?? false
        }

        public var over: [BudgetSite] { sites.filter { ($0.variancePercent ?? 0) > 0 } }

        /// "Over by $10,636", "Under by $1,200", or nil with no budget.
        public var againstWords: String? {
            guard let budgetToDate, budgetToDate > 0 else { return nil }
            let way = actual > budgetToDate ? "Over" : "Under"
            return "\(way) by \(EnergyScreens.money(abs(actual - budgetToDate)))"
        }

        public var headline: String {
            let fy = fiscalYearStarts.isEmpty ? "this fiscal year" : "the fiscal year that began \(EnergyScreens.shortDay(fiscalYearStarts))"
            var out = "Utility cost against budget for \(fy), and what next month's bills are likely to be."
            if let againstWords { out += " The district is \(againstWords.lowercased()) so far." }
            return out
        }
    }

    public struct BudgetDraft: Sendable, Equatable {
        public var place = ""
        public var commodity = "electricity"
        public var month: Date
        public var amount = ""

        public init(month: Date) {
            self.month = month
        }

        public var amountValue: Double? {
            let cleaned = amount.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
            guard let v = Double(cleaned), v >= 0, v < 100_000_000 else { return nil }
            return v
        }

        public var problem: String? {
            if place.isEmpty { return "Choose the building." }
            if amountValue == nil { return "Write the month's budget in dollars, zero or more." }
            return nil
        }

        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard problem == nil, case let (site, key)? = EnergyScreens.split(place), let amountValue else { return nil }
            return .object(["p_location_key": .string(key), "p_site": .string(site), "p_commodity": .string(commodity),
                            "p_month": .string(EnergyScreens.monthStart(month, calendar: calendar)), "p_amount": .number(amountValue)])
        }
    }

    public struct WeatherDraft: Sendable, Equatable {
        public var place = ""
        public var station = ""

        public init() {}

        public var problem: String? { place.isEmpty ? "Choose the building." : nil }

        public var args: JSONValue? {
            guard problem == nil, case let (site, key)? = EnergyScreens.split(place) else { return nil }
            return .object(["p_location_key": .string(key), "p_site": .string(site),
                            "p_station": .string(station.trimmingCharacters(in: .whitespaces))])
        }
    }

    // MARK: Replies

    /// A save's answer in a sentence: the server's own reason on a refusal.
    public static func savedWords(_ reply: JSONValue, done: String) -> (ok: Bool, words: String) {
        if reply["allowed"]?.bool == true { return (true, done) }
        return (false, filled(reply["reason"]?.string) ?? "K12 Stack did not save that.")
    }

    // MARK: Small helpers

    /// A number the server sent as a number or as text.
    public static func number(_ json: JSONValue?) -> Double? {
        guard let json else { return nil }
        if let n = json.number { return n }
        if let s = json.string?.trimmingCharacters(in: .whitespaces), !s.isEmpty { return Double(s) }
        return nil
    }

    static func filled(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func put(_ args: inout [String: JSONValue], _ key: String, _ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { args[key] = .string(trimmed) }
    }

    /// "Main building|FHS" into the building's name and its campus key.
    static func split(_ place: String) -> (String, String)? {
        guard let bar = place.lastIndex(of: "|") else { return nil }
        let site = String(place[..<bar])
        let key = String(place[place.index(after: bar)...])
        guard !site.isEmpty, !key.isEmpty else { return nil }
        return (site, key)
    }

    static func positive(_ text: String) -> Double? {
        guard let v = Double(text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)), v > 0 else { return nil }
        return v
    }

    static func whole(_ text: String) -> Int? {
        Int(text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces))
    }

    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(many)"
    }

    /// "$12,345", or "$12,345.67" with cents.
    public static func money(_ value: Double, cents: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.minimumFractionDigits = cents ? 2 : 0
        formatter.maximumFractionDigits = cents ? 2 : 0
        let text = formatter.string(from: NSNumber(value: abs(value))) ?? String(Int(abs(value)))
        return (value < 0 ? "-$" : "$") + text
    }

    /// A number with thousands separators and at most two decimals: "794,039", "40.4".
    public static func trim(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US")
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// "2026-11-17" as "Nov 17, 2026". Anything else as it came.
    public static func shortDay(_ text: String) -> String {
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return text }
        return "\(months[parts[1] - 1]) \(parts[2]), \(parts[0])"
    }

    /// The first day of a date's month, as the server takes it: "2026-12-01".
    public static func monthStart(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        let month = parts.month ?? 1
        let mm = month < 10 ? "0\(month)" : "\(month)"
        return "\(parts.year ?? 2026)-\(mm)-01"
    }
}

extension String {
    /// Nothing but spaces. (capitalizedFirst, used above, is PhoneAI.swift's.)
    var isBlankText: Bool { trimmingCharacters(in: .whitespaces).isEmpty }
}
