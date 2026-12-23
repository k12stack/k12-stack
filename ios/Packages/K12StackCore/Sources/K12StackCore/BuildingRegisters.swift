import Foundation

// The asbestos and pest registers on the phone (0361), as the website shows them (app/wo-registers.js): one server
// function to read, building_registers, and the website's own function behind each button. The server counts a due date
// only from a rule read on its official page; the phone shows what it is sent and counts nothing itself.

public struct BuildingRegisters: Sendable, Equatable {
    public struct Building: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var places: Int
        public var damaged: Int
        public var planOn: String?
        public var keptAt: String
        public var contact: String
        public var nextCheck: String?
        public var checkState: String
        public var nextReinspection: String?
        public var reinspectionState: String

        init?(json: JSONValue) {
            guard let key = json["campus"]?.text else { return nil }
            id = key
            name = json["name"]?.string ?? key
            places = DistrictWork.whole(json["places"])
            damaged = DistrictWork.whole(json["damaged"])
            planOn = DistrictWork.filled(json["plan_on"]?.string)
            keptAt = json["kept_at"]?.string ?? ""
            contact = json["contact"]?.string ?? ""
            nextCheck = DistrictWork.filled(json["next_check"]?.string)
            checkState = json["check_state"]?.string ?? ""
            nextReinspection = DistrictWork.filled(json["next_reinspection"]?.string)
            reinspectionState = json["reinspection_state"]?.string ?? ""
        }

        public var checkWords: String { BuildingRegisters.due("Six-month check", checkState, nextCheck) }
        public var reinspectionWords: String { BuildingRegisters.due("Three-year reinspection", reinspectionState, nextReinspection) }
        public var isOverdue: Bool { checkState == "Overdue" || reinspectionState == "Overdue" }
    }

    static func due(_ what: String, _ state: String, _ day: String?) -> String {
        guard let day else { return "\(what): \(state.lowercased())" }
        return "\(what): \(state.lowercased()), due \(PlainDay.words(day))"
    }

    public struct Place: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var campusKey: String
        public var campus: String
        public var area: String
        public var material: String
        public var amount: String
        public var crumbles: Bool?
        public var assumed: Bool
        public var condition: String
        public var status: String
        public var changedOn: String?
        public var labeled: Bool
        public var note: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            campusKey = json["campus"]?.text ?? ""
            campus = json["campus_name"]?.string ?? ""
            area = json["area"]?.string ?? ""
            material = json["material"]?.string ?? ""
            amount = json["amount"]?.string ?? ""
            crumbles = json["crumbles"]?.bool
            assumed = json["assumed"]?.bool ?? false
            condition = json["condition"]?.string ?? "Not known"
            status = json["status"]?.string ?? "In place"
            changedOn = DistrictWork.filled(json["changed_on"]?.string)
            labeled = json["labeled"]?.bool ?? false
            note = json["note"]?.string ?? ""
        }

        public var words: String {
            var out = [material, amount].filter { !$0.isEmpty }
            if assumed { out.append("assumed") }
            out.append("condition \(condition.lowercased())")
            if status != "In place" { out.append(status.lowercased()) }
            return out.joined(separator: ", ")
        }
    }

    public struct Check: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String
        public var found: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            let campus = json["campus_name"]?.string ?? ""
            let kind = json["kind"]?.string ?? "Check"
            words = "\(campus): \(kind.lowercased()), \(PlainDay.words(json["done_on"]?.string ?? "")), \(json["done_by"]?.string ?? "")"
            let changes = json["changes"]?.string ?? ""
            let order = json["work_order"]?.text ?? ""
            found = json["changed"]?.bool == true ? "\(changes) \(order)" : "No change"
        }
    }

    public struct Person: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String?
        public var name: String
        public var company: String
        public var role: String
        public var since: String?
        public var doneOn: String?
        public var hours: Double?
        public var number: String
        public var goodUntil: String?
        public var active: Bool
        public var state: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            person = json["person"]?.text
            name = json["name"]?.string ?? ""
            company = json["company"]?.string ?? ""
            role = json["role"]?.string ?? ""
            since = DistrictWork.filled(json["since"]?.string)
            doneOn = DistrictWork.filled(json["done_on"]?.string)
            hours = json["hours"]?.number
            number = json["number"]?.string ?? ""
            goodUntil = DistrictWork.filled(json["good_until"]?.string)
            active = json["active"]?.bool ?? true
            state = json["state"]?.string ?? ""
        }

        public var words: String {
            var out = [role]
            if !company.isEmpty { out.append(company) }
            if !number.isEmpty { out.append("number \(number)") }
            if let goodUntil { out.append("good until \(PlainDay.words(goodUntil))") }
            return out.joined(separator: ", ")
        }
    }

    public struct Treatment: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var campus: String
        public var area: String
        public var indoors: Bool
        public var pest: String
        public var usesPesticide: Bool
        public var product: String
        public var grade: String
        public var applicator: String
        public var plannedFor: String?
        public var doneAt: String?
        public var status: String
        public var keepOutUntil: String?
        public var keepOutNow: Bool
        public var signState: String
        public var signBy: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            campus = json["campus_name"]?.string ?? ""
            area = json["area"]?.string ?? ""
            indoors = json["indoors"]?.bool ?? true
            pest = json["pest"]?.string ?? ""
            usesPesticide = json["method"]?.string == "Pesticide"
            product = json["product"]?.string ?? ""
            grade = json["class"]?.string ?? ""
            applicator = json["applicator"]?.string ?? ""
            plannedFor = DistrictWork.filled(json["planned_for"]?.string)
            doneAt = DistrictWork.filled(json["done_at"]?.string)
            status = json["status"]?.string ?? ""
            keepOutUntil = DistrictWork.filled(json["keep_out_until"]?.string)
            keepOutNow = json["keep_out"]?.bool ?? false
            signState = json["sign_state"]?.string ?? ""
            signBy = DistrictWork.filled(json["sign_by"]?.string)
        }

        public var isPlanned: Bool { status == "Planned" }
        public var needsSign: Bool { isPlanned && (signState == "To give" || signState == "Late") }
        public var whatWords: String {
            usesPesticide ? "\(pest): \(product), \(grade), by \(applicator)" : "\(pest): no pesticide"
        }
        public var whenWords: String { "\(status) \(DistrictWork.moment(doneAt ?? plannedFor))" }
        public var signWords: String? {
            if signState == "Not needed" || signState.isEmpty { return nil }
            if needsSign, let signBy { return "Pest control sign: give it by \(DistrictWork.moment(signBy))" }
            return "Pest control sign: \(signState.lowercased())"
        }
    }

    public struct Notice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String
        public var told: String

        init?(json: JSONValue) {
            guard let id = json["id"]?.text else { return nil }
            self.id = id
            let kind = json["kind"]?.string ?? ""
            let place = json["campus_name"]?.string ?? ""
            words = "\(kind), \(place), \(PlainDay.words(json["given_on"]?.string ?? ""))"
            told = [json["told"]?.string ?? "", json["how"]?.string ?? ""].filter { !$0.isEmpty }.joined(separator: ": ")
        }
    }

    public struct Rule: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var program: String
        public var words: String
        public var cite: String
        public var url: String?
        public var confirmed: Bool

        init?(json: JSONValue) {
            guard let id = json["key"]?.text else { return nil }
            self.id = id
            program = json["program"]?.string ?? ""
            words = json["words"]?.string ?? ""
            cite = json["cite"]?.string ?? ""
            url = DistrictWork.filled(json["url"]?.string)
            confirmed = json["confirmed"]?.bool ?? false
        }
    }

    public static let conditions = ["Not known", "Good", "Damaged", "Badly damaged"]
    public static let statuses = ["In place", "Sealed or enclosed", "Removed"]
    public static let checkKinds = ["Six-month check", "Three-year reinspection"]
    public static let roles = ["Awareness training", "Training to disturb asbestos", "Accredited inspector", "IPM coordinator", "Licensed applicator"]
    public static let noticeKinds = ["Yearly notice", "Told a short-term worker", "Notice of a treatment"]

    public var allowed: Bool
    public var reason: String?
    public var mayRecord: Bool
    public var mayManage: Bool
    public var campuses: [DistrictWork.Choice]
    public var buildings: [Building]
    public var places: [Place]
    public var checks: [Check]
    public var people: [Person]
    public var untrained: [String]
    public var treatments: [Treatment]
    public var notices: [Notice]
    public var yearlyNotice: String
    public var team: [DistrictWork.Person]
    public var rules: [Rule]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = DistrictWork.filled(json["reason"]?.string)
        mayRecord = json["may_record"]?.bool ?? false
        mayManage = json["may_manage"]?.bool ?? false
        campuses = DistrictWork.choices(json["campuses"])
        buildings = (json["buildings"]?.array ?? []).compactMap(Building.init(json:))
        places = (json["places"]?.array ?? []).compactMap(Place.init(json:))
        checks = (json["checks"]?.array ?? []).compactMap(Check.init(json:))
        people = (json["people"]?.array ?? []).compactMap(Person.init(json:))
        untrained = (json["untrained"]?.array ?? []).compactMap { $0.string }
        treatments = (json["treatments"]?.array ?? []).compactMap(Treatment.init(json:))
        notices = (json["notices"]?.array ?? []).compactMap(Notice.init(json:))
        yearlyNotice = json["yearly_notice"]?.string ?? ""
        team = (json["team"]?.array ?? []).compactMap(DistrictWork.Person.init(json:))
        rules = (json["rules"]?.array ?? []).compactMap(Rule.init(json:))
    }

    public var applicators: [Person] { people.filter { $0.role == "Licensed applicator" && $0.active } }

    // MARK: Arguments. The website sends every box as text, and so does the phone.

    static func text(_ value: String) -> JSONValue { .string(value.trimmingCharacters(in: .whitespacesAndNewlines)) }
    static func maybe(_ value: String) -> JSONValue { DistrictWork.filled(value).map { JSONValue.string($0) } ?? JSONValue.null }
    static func day(_ date: Date?) -> JSONValue { .string(date.map { MaintenanceScreens.isoDay($0) } ?? "") }

    public struct PlaceDraft: Sendable, Equatable {
        public var id: String?
        public var campus = ""
        public var area = ""
        public var material = ""
        public var amount = ""
        public var crumbles = ""
        public var assumed = false
        public var condition = "Not known"
        public var status = "In place"
        public var changedOn: Date?
        public var labeled = false
        public var note = ""

        public init() {}

        public init(_ p: Place) {
            id = p.id
            campus = p.campusKey
            area = p.area
            material = p.material
            amount = p.amount
            crumbles = p.crumbles.map { $0 ? "true" : "false" } ?? ""
            assumed = p.assumed
            condition = p.condition
            status = p.status
            changedOn = p.changedOn.flatMap { MileageMath.date($0) }
            labeled = p.labeled
            note = p.note
        }

        public func args() -> JSONValue? {
            guard !campus.isEmpty, DistrictWork.filled(area) != nil, DistrictWork.filled(material) != nil else { return nil }
            if status == "Removed" && changedOn == nil { return nil }
            return .object([
                "p_id": id.map { JSONValue.string($0) } ?? JSONValue.null,
                "p_campus_key": .string(campus),
                "p": .object([
                    "area": BuildingRegisters.text(area), "material": BuildingRegisters.text(material), "amount": BuildingRegisters.text(amount),
                    "crumbles": .string(crumbles), "assumed": .string(assumed ? "true" : "false"), "condition": .string(condition),
                    "status": .string(status), "changed_on": BuildingRegisters.day(changedOn), "labeled": .string(labeled ? "true" : "false"),
                    "note": BuildingRegisters.text(note)
                ])
            ])
        }
    }

    public static func planArgs(campus: String, inEffect: Date, keptAt: String, contact: String) -> JSONValue {
        .object(["p_campus_key": .string(campus), "p_in_effect_on": .string(MaintenanceScreens.isoDay(inEffect)), "p_kept_at": maybe(keptAt), "p_contact": maybe(contact)])
    }

    public static func checkArgs(campus: String, kind: String, day: Date, by: String, accreditation: String, changed: Bool, changes: String) -> JSONValue? {
        guard DistrictWork.filled(by) != nil else { return nil }
        if kind == "Three-year reinspection" && DistrictWork.filled(accreditation) == nil { return nil }
        if changed && DistrictWork.filled(changes) == nil { return nil }
        return .object(["p_campus_key": .string(campus), "p_kind": .string(kind), "p_done_on": .string(MaintenanceScreens.isoDay(day)), "p_done_by": text(by),
                        "p_accreditation": maybe(accreditation), "p_changed": .bool(changed), "p_changes": maybe(changes)])
    }

    public struct PersonDraft: Sendable, Equatable {
        public var id: String?
        public var role = "Awareness training"
        public var person = ""
        public var name = ""
        public var company = ""
        public var since: Date?
        public var doneOn: Date?
        public var hours = ""
        public var number = ""
        public var goodUntil: Date?
        public var active = true

        public init() {}

        public init(_ p: Person) {
            id = p.id
            role = p.role
            person = p.person ?? ""
            name = p.name
            company = p.company
            since = p.since.flatMap { MileageMath.date($0) }
            doneOn = p.doneOn.flatMap { MileageMath.date($0) }
            hours = p.hours.map { MaintenanceScreens.quantity($0) } ?? ""
            number = p.number
            goodUntil = p.goodUntil.flatMap { MileageMath.date($0) }
            active = p.active
        }

        public func args() -> JSONValue? {
            if person.isEmpty && DistrictWork.filled(name) == nil { return nil }
            if DistrictWork.filled(hours) != nil && Double(hours) == nil { return nil }
            return .object([
                "p_id": id.map { JSONValue.string($0) } ?? JSONValue.null,
                "p": .object([
                    "role": .string(role), "person": .string(person), "name": BuildingRegisters.text(name), "company": BuildingRegisters.text(company),
                    "since": BuildingRegisters.day(since), "done_on": BuildingRegisters.day(doneOn), "hours": BuildingRegisters.text(hours),
                    "number": BuildingRegisters.text(number), "good_until": BuildingRegisters.day(goodUntil), "active": .string(active ? "true" : "false")
                ])
            ])
        }
    }

    public struct TreatmentDraft: Sendable, Equatable {
        public var campus = ""
        public var area = ""
        public var indoors = true
        public var pest = ""
        public var why = ""
        public var usesPesticide = false
        public var plannedFor = Date()
        public var product = ""
        public var epaNumber = ""
        public var grade = "Green"
        public var applicator = ""
        public var keepOutUntil = Date()
        public var approvedBy = ""
        public var approvalReason = ""
        public var emergency = ""
        public var vacant = false

        public init() {}

        public var problems: [String] {
            var out: [String] = []
            if campus.isEmpty { out.append("Choose the building.") }
            if DistrictWork.filled(area) == nil { out.append("Say the area.") }
            if DistrictWork.filled(pest) == nil { out.append("Say the pest.") }
            if usesPesticide {
                if DistrictWork.filled(product) == nil { out.append("Enter the product.") }
                if applicator.isEmpty { out.append("Choose the licensed applicator.") }
                if keepOutUntil < plannedFor { out.append("People stay out until after the treatment.") }
                if grade != "Green" && (DistrictWork.filled(approvedBy) == nil || DistrictWork.filled(approvalReason) == nil) {
                    out.append("A Yellow or Red product needs who approved it, and why it is needed.")
                }
            }
            return out
        }

        public func args() -> JSONValue? {
            guard problems.isEmpty else { return nil }
            var p: [String: JSONValue] = [
                "area": BuildingRegisters.text(area), "indoors": .string(indoors ? "true" : "false"), "pest": BuildingRegisters.text(pest), "why": BuildingRegisters.text(why),
                "method": .string(usesPesticide ? "Pesticide" : "No pesticide"), "planned_for": .string(DistrictWork.stamp(plannedFor)),
                "emergency": BuildingRegisters.text(emergency), "vacant": .string(vacant ? "true" : "false")
            ]
            if usesPesticide {
                p["product"] = BuildingRegisters.text(product)
                p["epa_number"] = BuildingRegisters.text(epaNumber)
                p["class"] = .string(grade)
                p["applicator"] = .string(applicator)
                p["keep_out_until"] = .string(DistrictWork.stamp(keepOutUntil))
                p["approved_by"] = BuildingRegisters.text(approvedBy)
                p["approval_reason"] = BuildingRegisters.text(approvalReason)
            }
            return .object(["p_campus_key": .string(campus), "p": .object(p)])
        }
    }

    public static func signArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func closeArgs(_ id: String, done: Bool, amountUsed: String, note: String) -> JSONValue? {
        if !done && DistrictWork.filled(note) == nil { return nil }
        return .object(["p_id": .string(id), "p_done": .bool(done), "p_amount_used": maybe(amountUsed), "p_keep_out_until": .null, "p_note": maybe(note)])
    }

    public static func noticeArgs(program: String, kind: String, campus: String, told: String, how: String, day: Date) -> JSONValue? {
        guard DistrictWork.filled(told) != nil, DistrictWork.filled(how) != nil else { return nil }
        if campus.isEmpty && kind != "Yearly notice" { return nil }
        return .object(["p_program": .string(program), "p_kind": .string(kind), "p_campus_key": maybe(campus), "p_told": text(told), "p_how": text(how),
                        "p_given_on": .string(MaintenanceScreens.isoDay(day)), "p_treatment": .null])
    }
}
