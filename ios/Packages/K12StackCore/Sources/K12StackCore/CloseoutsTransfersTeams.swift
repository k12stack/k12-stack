import Foundation

// Closing out a rental and a district's own energy numbers (0373), transfers between campuses and athletic teams (0374), on
// the phone. Each screen reads the function the website reads: rental_closeouts, energy_data_sources, transfers_overview,
// transfer_detail, athletics_overview and athletic_team. Every change goes through the website's own function, which checks
// again who may. Closing out a rental proposes a deposit's return and pays nothing: Business and Finance decides it on the
// website. A family asks for a transfer, and answers, in the family portal. Nothing here goes to Siri, Spotlight, a widget
// or a notification.

// MARK: - Rentals: closing out

extension RentalsScreens {
    public static let closeoutNote = "Closing out says how the space was left and what it came to. What goes back to the renter is only proposed: someone in Accounts Payable approves it on the website, and nothing is paid from the phone."

    /// One event that is over: what was booked, what it comes to, and where Finance is with the deposit.
    public struct Closeout: Sendable, Equatable, Identifiable {
        public var request: Request
        public var fees: Double
        public var finalAmount: Double
        public var back: Double
        public var owed: Double
        public var hourRate: Double
        public var condition: String?
        public var refundStatus: String?
        public var closedBy: String?
        public var closedWords: String?
        /// Paid, then cancelled (0783): what the district kept, why it was cancelled, and whether someone still has to decide.
        public var kept: Double?
        public var why: String?
        public var canPropose: Bool
        public var id: String { request.id }

        public init?(json: JSONValue) {
            guard let request = Request(json: json) else { return nil }
            self.request = request
            let sum = json["sum"]
            fees = sum?["fees"]?.number ?? 0
            finalAmount = sum?["final_amount"]?.number ?? 0
            back = sum?["back"]?.number ?? 0
            owed = sum?["owed"]?.number ?? 0
            hourRate = sum?["extra_hour_rate"]?.number ?? 0
            condition = RentalsScreens.filled(json["condition"]?.string)
            refundStatus = RentalsScreens.filled(json["refund_status"]?.string)
            closedBy = RentalsScreens.filled(json["closed_by"]?.string)
            closedWords = RentalsScreens.filled(json["closed_words"]?.string)
            kept = json["kept"]?.number
            why = RentalsScreens.filled(json["why"]?.string)
            canPropose = json["can_propose"]?.bool ?? false
        }

        /// Where the money on a cancelled booking stands.
        public var cancelledWords: String {
            if let words = refundWords { return words }
            guard let kept else { return "Nobody has decided what goes back" }
            return kept < request.paid ? "With your finance office" : "Nothing goes back"
        }

        /// "$74.50 back", "$90.00 owed" or "Even".
        public var outcomeWords: String {
            if back > 0 { return "\(RentalsScreens.money(back)) back" }
            if owed > 0 { return "\(RentalsScreens.money(owed)) owed" }
            return "Even"
        }

        public var refundWords: String? {
            switch refundStatus {
            case "Waiting": return "Waiting for Finance"
            case "Approved": return "Finance approved"
            case "Sent back": return "Finance sent it back"
            case "Paid": return "Paid back"
            default: return nil
            }
        }

        public var tone: String {
            switch refundStatus {
            case "Waiting": return "warn"
            case "Sent back": return "bad"
            default: return owed > 0 ? "warn" : "ok"
            }
        }
    }

    public struct Closeouts: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canClose: Bool
        public var conditions: [String]
        public var waiting: [Closeout]
        public var closed: [Closeout]
        public var cancelled: [Closeout]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = allowed ? nil : RentalsScreens.filled(json["reason"]?.string)
            canClose = json["can_close"]?.bool ?? false
            conditions = (json["conditions"]?.array ?? []).compactMap { $0.string }
            waiting = (json["waiting"]?.array ?? []).compactMap { Closeout(json: $0) }
            closed = (json["closed"]?.array ?? []).compactMap { Closeout(json: $0) }
            cancelled = (json["cancelled"]?.array ?? []).compactMap { Closeout(json: $0) }
        }

        public var headline: String {
            waiting.isEmpty ? "Every past event is closed out."
                : "\(RentalsScreens.count(waiting.count, "event is", "events are")) over and not closed out."
        }
    }

    public static func closeoutForm(_ c: Closeout, conditions: [String]) -> HRScreens.Form {
        HRScreens.Form("Close out: \(c.request.event)",
                       intro: "Fees \(money(c.fees)), deposit \(money(c.request.deposit)), paid \(money(c.request.paid)). An extra hour is \(money(c.hourRate)): this booking's own rate and the custodian.",
                       fields: [SafetyScreens.Field("condition", "How the space was left", .choice(conditions.map { SafetyScreens.Option($0) }), required: true, value: conditions.first),
                                SafetyScreens.Field("hours", "Hours past the booking", .text, value: "0"),
                                SafetyScreens.Field("damage", "Damage in dollars", .text, value: "0"),
                                SafetyScreens.Field("note", "What you found", .longText, help: "Needed when there is damage. The renter reads it.")],
                       submit: "Close it out",
                       confirm: "The renter sees how it came out. Anything that goes back waits for someone in Accounts Payable to approve it.",
                       steps: { v in
                           let hours = number(v["hours"] ?? "") ?? 0
                           let damage = number(v["damage"] ?? "") ?? 0
                           return [SafetyScreens.Step(.close_out_rental, .object([
                               "p_id": .string(c.id), "p_condition": SafetyScreens.opt(SafetyScreens.answer(v, "condition")),
                               "p_damage": .number(damage), "p_extra_hours": .number(hours), "p_note": SafetyScreens.opt(SafetyScreens.answer(v, "note")),
                           ]))]
                       },
                       done: { reply in closedWords(reply) })
    }

    /// A cancelled booking somebody paid on: Rentals says how much goes back and why, and Accounts Payable decides.
    public static func goesBackForm(_ c: Closeout) -> HRScreens.Form {
        HRScreens.Form("What goes back: \(c.request.event)",
                       intro: "The renter paid \(money(c.request.paid)) and the booking was cancelled. Someone in Accounts Payable approves what goes back, and nothing is paid from here.",
                       fields: [SafetyScreens.Field("amount", "Amount that goes back, in dollars", .number, required: true, help: "Put 0 when nothing does.", value: String(format: "%.2f", c.request.paid)),
                                SafetyScreens.Field("why", "Why this amount", .longText, required: true, help: "Accounts Payable reads it. The renter sees the amount.")],
                       submit: "Propose it",
                       steps: { v in
                           guard let amount = number(v["amount"] ?? "") else { return nil }
                           return [SafetyScreens.Step(.propose_cancel_refund, .object([
                               "p_id": .string(c.id), "p_amount": .number(amount), "p_reason": .string(v["why"] ?? ""),
                           ]))]
                       },
                       done: { reply in goesBackWords(reply) })
    }

    public static func goesBackWords(_ reply: JSONValue) -> String {
        let back = reply["back"]?.number ?? 0
        return back > 0 ? "\(money(back)) back to the renter waits for Finance." : "Recorded. Nothing goes back."
    }

    public static func closedWords(_ reply: JSONValue) -> String {
        let back = reply["back"]?.number ?? 0
        let owed = reply["owed"]?.number ?? 0
        if back > 0 { return "Closed out. \(money(back)) back to the renter waits for Finance." }
        if owed > 0 { return "Closed out. \(money(owed)) is still owed." }
        return "Closed out. Nothing is owed either way."
    }
}

// MARK: - Energy: the district's own numbers

extension EnergyScreens {
    public struct Sources: Sendable, Equatable {
        public struct MeterPick: Sendable, Equatable {
            public var number: String
            public var label: String
        }

        public var demo: Bool
        public var meters: Int
        public var metersRead: Int
        public var bills: Int
        public var sampleMeters: Int
        public var sampleBills: Int
        public var lastReading: String?
        public var lastBill: String?
        public var next: String
        public var canEnter: Bool
        public var meterPicks: [MeterPick]
        public var accountPicks: [MeterPick]

        /// Nil when the server answers nothing: the screen isn't part of the person's role.
        public init?(json: JSONValue) {
            guard json["allowed"]?.bool == true else { return nil }
            func whole(_ key: String) -> Int { Int(json[key]?.number ?? 0) }
            demo = json["demo"]?.bool ?? false
            meters = whole("meters")
            metersRead = whole("meters_read")
            bills = whole("bills")
            sampleMeters = whole("sample_meters")
            sampleBills = whole("sample_bills")
            lastReading = json["last_reading"]?.string
            lastBill = json["last_bill"]?.string
            next = json["next"]?.string ?? ""
            canEnter = json["can_enter"]?.bool ?? false
            meterPicks = (json["meter_list"]?.array ?? []).compactMap { m in
                guard let number = m["number"]?.text else { return nil }
                let name = m["name"]?.string ?? ""
                let sample = m["sample"]?.bool ?? false
                return MeterPick(number: number, label: number + (name.isEmpty ? "" : ", \(name)") + (sample ? " (simulated)" : ""))
            }
            accountPicks = (json["account_list"]?.array ?? []).compactMap { a in
                guard let number = a["number"]?.text else { return nil }
                return MeterPick(number: number, label: "\(number), \(a["provider"]?.string ?? "")")
            }
        }

        public var headline: String {
            demo ? "A demo district shows simulated meters and bills, marked as sample data. A real district never does: they can't be entered there, and none is shown." : next
        }
    }

    /// One reading, as load_meter_readings takes it. The time is sent with its zone.
    public static func readingForm(_ s: Sources, now: Date = Date()) -> HRScreens.Form {
        HRScreens.Form("Enter a meter reading", intro: "The use in one interval, in the meter's unit. For a day or a year of readings, load the Meter readings sheet on Bulk import.",
                       fields: [SafetyScreens.Field("meter", "Meter", .choice(s.meterPicks.map { SafetyScreens.Option($0.number, $0.label) }), required: true),
                                SafetyScreens.Field("at", "When", .dateTime, required: true, value: SafetyScreens.timestamp(now)),
                                SafetyScreens.Field("value", "Use", .text, required: true),
                                SafetyScreens.Field("demand", "Highest demand, if the meter gives it", .text)],
                       steps: { v in
                           guard let use = SafetyScreens.answer(v, "value") else { return nil }
                           let row: JSONValue = .object(["at": SafetyScreens.opt(SafetyScreens.answer(v, "at")), "value": .string(use), "demand": SafetyScreens.opt(SafetyScreens.answer(v, "demand"))])
                           return [SafetyScreens.Step(.load_meter_readings, .object(["p_meter_number": SafetyScreens.opt(SafetyScreens.answer(v, "meter")), "p_rows": .array([row])]))]
                       },
                       done: { _ in "Reading saved." })
    }

    /// A bill, as enter_utility_bill takes it. Entering one pays nothing.
    public static func billForm(_ s: Sources, today: String) -> HRScreens.Form {
        HRScreens.Form("Enter a bill", intro: "Entering a bill does not pay it. It is checked at once against this account's earlier bills.",
                       fields: [SafetyScreens.Field("account", "Utility account", .choice(s.accountPicks.map { SafetyScreens.Option($0.number, $0.label) }), required: true),
                                SafetyScreens.Field("from", "Service from", .date, required: true, value: today), SafetyScreens.Field("to", "Service to", .date, required: true, value: today),
                                SafetyScreens.Field("amount", "Amount due in dollars", .text, required: true), SafetyScreens.Field("usage", "Use", .text), SafetyScreens.Field("demand", "Billed demand", .text),
                                SafetyScreens.Field("invoice", "Invoice number"), SafetyScreens.Field("due", "Due date", .date),
                                SafetyScreens.Field("estimated", "The utility estimated the reading", .yesNo)],
                       steps: { v in
                           guard let amount = RentalsScreens.number(v["amount"] ?? "") else { return nil }
                           func figure(_ key: String) -> JSONValue { RentalsScreens.number(v[key] ?? "").map { JSONValue.number($0) } ?? .null }
                           return [SafetyScreens.Step(.enter_utility_bill, .object([
                               "p_account_number": SafetyScreens.opt(SafetyScreens.answer(v, "account")), "p_period_start": SafetyScreens.opt(SafetyScreens.answer(v, "from")),
                               "p_period_end": SafetyScreens.opt(SafetyScreens.answer(v, "to")), "p_amount": .number(amount), "p_usage": figure("usage"), "p_demand": figure("demand"),
                               "p_invoice_number": SafetyScreens.opt(SafetyScreens.answer(v, "invoice")), "p_due_on": SafetyScreens.opt(SafetyScreens.answer(v, "due")),
                               "p_estimated_read": .bool(["yes", "true"].contains((v["estimated"] ?? "").lowercased())),
                           ]))]
                       },
                       done: { reply in
                           let found = Int(reply["findings"]?.number ?? 0)
                           return found > 0 ? "Bill entered. \(count(found, "thing", "things")) to look at." : "Bill entered. Nothing unusual found."
                       })
    }
}

// MARK: - Student Records: transfers

extension StudentRecordsScreens {
    /// Seats a campus entered, and how many are promised or taken.
    public struct Room: Sendable, Equatable {
        public var seats: Int?
        public var left: Int

        public init(json: JSONValue?) {
            seats = json?["seats"]?.number.map { Int($0) }
            left = Int(json?["left"]?.number ?? 0)
        }

        public var words: String { seats.map { "\(left) of \($0) seats left" } ?? "No seats entered" }
    }

    public struct Transfer: Sendable, Equatable, Identifiable {
        public var id: String
        public var student: String
        public var grade: String?
        public var from: String
        public var to: String
        public var year: String
        public var status: String
        public var byFamily: Bool
        public var startsOn: String?
        public var answerBy: String?
        public var room: Room
        public var canDecide: Bool
        public var canAnswer: Bool

        public init?(json: JSONValue) {
            guard let id = StudentRecordsScreens.id(json["id"]) else { return nil }
            self.id = id
            student = StudentRecordsScreens.text(json["student"]) ?? "A student"
            grade = StudentRecordsScreens.text(json["grade"])
            from = StudentRecordsScreens.text(json["from"]) ?? ""
            to = StudentRecordsScreens.text(json["to"]) ?? ""
            year = StudentRecordsScreens.text(json["year"]) ?? ""
            status = StudentRecordsScreens.text(json["status"]) ?? "Asked"
            byFamily = StudentRecordsScreens.flag(json["by_family"])
            startsOn = StudentRecordsScreens.text(json["starts_on"])
            answerBy = StudentRecordsScreens.text(json["answer_by"])
            room = Room(json: json["room"])
            canDecide = StudentRecordsScreens.flag(json["can_decide"])
            canAnswer = StudentRecordsScreens.flag(json["can_answer"])
        }

        public var move: String { "\(from) to \(to)" }

        public var statusWords: String {
            switch status {
            case "Asked": return "Waiting for a decision"
            case "Offered": return "Offered, waiting for the family" + (answerBy.map { ", answer by \(StudentRecordsScreens.day($0))" } ?? "")
            case "Accepted": return "The family said yes, moves \(StudentRecordsScreens.day(startsOn))"
            case "Declined": return "The family said no"
            default: return status
            }
        }

        public var tone: String {
            switch status {
            case "Asked", "Offered", "Accepted": return "warn"
            case "Moved": return "ok"
            case "Not approved", "Expired", "Stopped": return "bad"
            default: return ""
            }
        }
    }

    public struct Seats: Sendable, Equatable, Identifiable {
        public var campus: String
        public var year: String
        public var grade: String
        public var room: Room
        public var id: String { "\(campus).\(year).\(grade)" }
    }

    public struct TransfersScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var open: Bool
        public var rulesWritten: Bool
        public var requests: [Transfer]
        public var seats: [Seats]
        public var campuses: [Option]
        public var mine: [Option]
        public var years: [Option]
        public var students: [Option]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            open = StudentRecordsScreens.flag(json["open"])
            rulesWritten = StudentRecordsScreens.flag(json["rules_written"])
            requests = StudentRecordsScreens.rows(json["requests"]).compactMap { Transfer(json: $0) }
            seats = StudentRecordsScreens.rows(json["seats"]).map { s in
                Seats(campus: StudentRecordsScreens.text(s["campus_name"]) ?? "", year: StudentRecordsScreens.text(s["year_name"]) ?? "",
                      grade: StudentRecordsScreens.text(s["grade"]) ?? "", room: Room(json: s))
            }
            campuses = StudentRecordsScreens.picks(json["campuses"])
            mine = StudentRecordsScreens.picks(JSONValue.array(StudentRecordsScreens.rows(json["campuses"]).filter { StudentRecordsScreens.flag($0["mine"]) }))
            years = StudentRecordsScreens.picks(json["years"])
            students = StudentRecordsScreens.picks(json["students"])
        }

        public var waiting: [Transfer] { requests.filter { $0.status == "Asked" } }

        public var nextWords: String {
            if !open {
                return rulesWritten ? "Families can't ask online: requests are switched off in Settings, Enrollment."
                    : "Families can't ask online yet. The district writes its own transfer rules first, in Settings, Enrollment."
            }
            return waiting.isEmpty ? "No request is waiting for a decision."
                : "\(StudentRecordsScreens.count(waiting.count, "request waits", "requests wait")) for a decision."
        }
    }

    /// One request with what the family wrote. The server logs each opening.
    public struct TransferDetail: Sendable, Equatable {
        public var allowed: Bool
        public var refused: String?
        public var transfer: Transfer?
        public var why: String
        public var from: String
        public var checkOrders: Bool
        public var decision: String?
        public var decidedBy: String?
        public var officeNote: String?
        public var answeredHow: String?

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            refused = allowed ? nil : (StudentRecordsScreens.text(json["reason"]) ?? "That request isn't yours to open.")
            transfer = Transfer(json: json)
            why = allowed ? (StudentRecordsScreens.text(json["reason"]) ?? "Nothing on file.") : ""
            from = [StudentRecordsScreens.text(json["asked_by"]).map { "From \($0)" }, StudentRecordsScreens.text(json["entered_by"]).map { "entered by \($0)" }]
                .compactMap { $0 }.joined(separator: ", ")
            checkOrders = StudentRecordsScreens.flag(json["check_orders"])
            decision = StudentRecordsScreens.text(json["decision"])
            decidedBy = StudentRecordsScreens.text(json["decided_by"])
            officeNote = StudentRecordsScreens.text(json["office_note"])
            answeredHow = StudentRecordsScreens.text(json["answered_how"])
        }
    }

    public static func decideTransferForm(_ t: Transfer, today: String) -> Form {
        Form("Decide: \(t.student)", intro: "\(t.move), \(t.year). \(t.room.words). Nobody moves until the family says yes.",
             fields: [Field("approve", "Decision", .choice([Option("yes", "Offer a place"), Option("no", "Do not approve")]), required: true),
                      Field("starts", "First day at the new campus", .date, help: "Needed to offer a place."),
                      Field("why", "Reason the family reads", .longText, required: true),
                      Field("note", "Note for the office", .longText, help: "Encrypted. The family never sees it.")],
             submit: "Send the decision", confirm: "The family is told, and reads your reason in the family portal.",
             steps: { v in
                 let yes = answer(v, "approve") == "yes"
                 return [Step(.decide_transfer, .object(["p_id": str(t.id), "p_approve": .bool(yes), "p_reason": opt(v, "why"),
                                                         "p_starts": yes ? opt(v, "starts") : .null, "p_note": opt(v, "note")]))]
             }, done: { reply in text(reply["status"]) == "Offered" ? "Offered. Nobody moves until the family says yes." : "The family is told." })
    }

    public static func answerTransferForm(_ t: Transfer) -> Form {
        Form("Record the family's answer", intro: "For a family that answered on paper. \(t.student), \(t.move).",
             fields: [Field("accept", "They said", .choice([Option("yes", "Yes, move the student"), Option("no", "No")]), required: true),
                      Field("how", "How they answered", required: true, help: "Such as a signed form and its date.")],
             submit: "Record", confirm: "A yes changes the student's enrollment on the day that was offered.",
             steps: { v in
                 [Step(.answer_transfer, .object(["p_id": str(t.id), "p_accept": .bool(answer(v, "accept") == "yes"), "p_how": opt(v, "how")]))]
             }, done: { reply in
                 switch text(reply["status"]) {
                 case "Moved": return "Recorded. The student has moved."
                 case "Accepted": return "Recorded. The student moves on \(day(text(reply["starts_on"])))."
                 default: return "Recorded."
                 }
             })
    }

    public static func enterTransferForm(_ s: TransfersScreen) -> Form {
        Form("Enter a paper request", intro: "Someone else decides it.",
             fields: [Field("student", "Student", .choice(s.students), required: true), Field("campus", "To campus", .choice(s.campuses), required: true),
                      Field("year", "School year", .choice(s.years), required: true),
                      Field("why", "Why the family is asking", .longText, required: true, help: "Encrypted. Read only by the people who decide.")],
             submit: "Enter",
             steps: { v in
                 [Step(.enter_transfer, .object(["p_student": opt(v, "student"), "p_campus": opt(v, "campus"), "p_year": opt(v, "year"), "p_reason": opt(v, "why")]))]
             }, done: { _ in "Entered." })
    }

    public static func seatsForm(_ s: TransfersScreen) -> Form {
        Form("Seats open to transfers", intro: "How many students from other campuses this grade can take. Families are not shown the number.",
             fields: [Field("campus", "Campus", .choice(s.mine), required: true), Field("year", "School year", .choice(s.years), required: true),
                      Field("grade", "Grade", required: true, help: "K, 1, 2 and so on."), Field("seats", "Seats", .number, required: true)],
             steps: { v in
                 [Step(.save_transfer_seats, .object(["p_campus": opt(v, "campus"), "p_year": opt(v, "year"), "p_grade": opt(v, "grade"), "p_seats": whole(v, "seats")]))]
             })
    }

    // MARK: - Student Records: athletics

    public static let athleticsNote = "This is the district's own checklist, not a ruling. State athletic rules are not read here: UNVERIFIED — LEGAL REVIEW REQUIRED."
    public static let physicalNote = "For a physical, K12 Stack keeps that it is on file and its date. Never what it found."

    public struct Team: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var sport: String
        public var campus: String
        public var year: String
        public var status: String
        public var coaches: [String]
        public var players: Int
        public var ready: Int
        public var campusID: String? = nil
        public var yearID: String? = nil
        /// The first day of the season, if someone entered it.
        public var seasonOn: String? = nil

        public var line: String {
            let season: String = seasonOn.map { "season starts \(StudentRecordsScreens.day($0))" } ?? ""
            return [sport, campus, year, season].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        public var readyWords: String { "\(ready) of \(players) with a complete checklist" }
    }

    /// A form the district asks for. One it no longer asks for stays on the list and comes off every checklist.
    public struct AthleticForm: Sendable, Equatable, Identifiable {
        public var key: String
        public var label: String
        public var days: Int
        public var active: Bool
        public var id: String { key }
        public var line: String { (days > 0 ? "Counts for \(days) days" : "No end set") + (active ? "" : " · no longer asked for") }
    }

    public struct AthleticsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var physicalDays: Int
        public var forms: [AthleticForm]
        public var teams: [Team]
        public var campuses: [Option]
        public var years: [Option]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            physicalDays = StudentRecordsScreens.int(json["physical_days"])
            forms = StudentRecordsScreens.rows(json["forms"]).compactMap { f in
                guard let key = StudentRecordsScreens.text(f["key"]) else { return nil }
                return AthleticForm(key: key, label: StudentRecordsScreens.text(f["label"]) ?? key, days: StudentRecordsScreens.int(f["days"]),
                                    active: StudentRecordsScreens.flag(f["active"]))
            }
            teams = StudentRecordsScreens.rows(json["teams"]).compactMap { t in
                guard let id = StudentRecordsScreens.id(t["id"]) else { return nil }
                return Team(id: id, name: StudentRecordsScreens.text(t["name"]) ?? "Team", sport: StudentRecordsScreens.text(t["sport"]) ?? "",
                            campus: StudentRecordsScreens.text(t["campus"]) ?? "", year: StudentRecordsScreens.text(t["year"]) ?? "",
                            status: StudentRecordsScreens.text(t["status"]) ?? "", coaches: StudentRecordsScreens.rows(t["coaches"]).compactMap { StudentRecordsScreens.text($0) },
                            players: StudentRecordsScreens.int(t["players"]), ready: StudentRecordsScreens.int(t["ready"]),
                            campusID: StudentRecordsScreens.id(t["campus_id"]), yearID: StudentRecordsScreens.id(t["year_id"]), seasonOn: StudentRecordsScreens.text(t["season_on"]))
            }
            campuses = StudentRecordsScreens.picks(json["campuses"])
            years = StudentRecordsScreens.picks(json["years"])
        }

        public var physicalWords: String {
            physicalDays > 0 ? "A physical counts for \(physicalDays) days, as the district set it."
                : "The district hasn't said how many days a physical counts for, so none is shown as out of date."
        }
    }

    public struct ChecklistItem: Sendable, Equatable, Identifiable {
        public var item: String
        public var label: String
        public var state: String
        /// Only for the people who record it. A coach gets the state and no date.
        public var dated: String?
        public var ends: String?
        public var id: String { item }

        public var words: String {
            var out = "\(label): \(state.lowercased())"
            if let dated { out += ", \(StudentRecordsScreens.day(dated))" }
            if let ends { out += " to \(StudentRecordsScreens.day(ends))" }
            return out
        }
        public var tone: String { state == "On file" ? "ok" : "bad" }
    }

    public struct Player: Sendable, Equatable, Identifiable {
        public var student: String
        public var name: String
        public var grade: String?
        public var items: [ChecklistItem]
        /// Yes, No or Not known. Never a grade.
        public var passing: String
        public var ready: Bool
        public var id: String { student }
        public var passingWords: String { "Passing every class: \(passing.lowercased())" }
    }

    public struct TeamScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var id: String
        public var name: String
        public var line: String
        public var canManage: Bool
        public var coaches: [Option]
        public var players: [Player]
        public var staff: [Option]
        public var students: [Option]

        public init(json: JSONValue) {
            allowed = StudentRecordsScreens.flag(json["allowed"])
            reason = StudentRecordsScreens.text(json["reason"])
            id = StudentRecordsScreens.id(json["id"]) ?? ""
            name = StudentRecordsScreens.text(json["name"]) ?? "Team"
            line = [json["sport"], json["campus"], json["year"]].compactMap { StudentRecordsScreens.text($0) }.joined(separator: " · ")
            canManage = StudentRecordsScreens.flag(json["can_manage"])
            coaches = StudentRecordsScreens.picks(json["coaches"])
            staff = StudentRecordsScreens.picks(json["staff"])
            students = StudentRecordsScreens.picks(json["students"])
            players = StudentRecordsScreens.rows(json["roster"]).compactMap { p in
                guard let student = StudentRecordsScreens.id(p["student"]) else { return nil }
                let items: [ChecklistItem] = StudentRecordsScreens.rows(p["items"]).compactMap { i in
                    guard let item = StudentRecordsScreens.text(i["item"]) else { return nil }
                    return ChecklistItem(item: item, label: StudentRecordsScreens.text(i["label"]) ?? item, state: StudentRecordsScreens.text(i["state"]) ?? "Missing",
                                         dated: StudentRecordsScreens.text(i["dated"]), ends: StudentRecordsScreens.text(i["ends"]))
                }
                return Player(student: student, name: StudentRecordsScreens.text(p["name"]) ?? "A student", grade: StudentRecordsScreens.text(p["grade"]), items: items,
                              passing: StudentRecordsScreens.text(p["grades"]) ?? "Not known", ready: StudentRecordsScreens.flag(p["ready"]))
            }
        }

        public var nextWords: String {
            let short = players.filter { !$0.ready }.count
            if players.isEmpty { return "Nobody is on this team yet." }
            return short == 0 ? "Every checklist is complete." : "\(StudentRecordsScreens.count(short, "checklist is", "checklists are")) not complete."
        }
    }

    /// Families hear by email in the days before it if a form is missing (0813). A blank is sent as an empty word: that takes the day off.
    static func seasonField(_ day: String? = nil) -> Field {
        Field("season", "First day of the season", .date, help: "Families hear by email in the days before it if a form is missing. Leave it empty for no email.", value: day)
    }

    public static func teamForm(_ a: AthleticsScreen) -> Form {
        Form("Add a team",
             fields: [Field("campus", "Campus", .choice(a.campuses), required: true), Field("year", "School year", .choice(a.years), required: true),
                      Field("sport", "Sport or activity", required: true), Field("name", "Team name", required: true), seasonField()],
             submit: "Add",
             steps: { v in
                 [Step(.save_athletic_team, .object(["p_id": .null, "p_campus": opt(v, "campus"), "p_year": opt(v, "year"), "p_sport": opt(v, "sport"), "p_name": opt(v, "name"),
                                                     "p_season": str(answer(v, "season") ?? "")]))]
             }, done: { _ in "Team added." })
    }

    /// Rename a team, or close it. Its campus and school year stay.
    public static func changeTeamForm(_ t: Team) -> Form {
        Form("Change a team", intro: "\(t.campus), \(t.year). A closed team keeps its roster, and it can be opened again.",
             fields: [Field("sport", "Sport or activity", required: true, value: t.sport), Field("name", "Team name", required: true, value: t.name),
                      Field("status", "Status", .choice([Option("Active"), Option("Closed")]), required: true, value: t.status), seasonField(t.seasonOn)],
             steps: { v in
                 [Step(.save_athletic_team, .object(["p_id": str(t.id), "p_campus": SafetyScreens.opt(t.campusID), "p_year": SafetyScreens.opt(t.yearID),
                                                     "p_sport": opt(v, "sport"), "p_name": opt(v, "name"), "p_status": opt(v, "status"),
                                                     "p_season": str(answer(v, "season") ?? "")]))]
             })
    }

    public static func changeAthleticForm(_ f: AthleticForm) -> Form {
        Form("Change a form", intro: "A form no longer asked for comes off every checklist. The dates already recorded stay.",
             fields: [Field("label", "What the form is", required: true, value: f.label),
                      Field("days", "Days it counts for", .number, help: "0 means it does not run out.", value: "\(f.days)"),
                      Field("active", "Asked for", .choice([Option("Yes"), Option("No longer")]), required: true, value: f.active ? "Yes" : "No longer")],
             steps: { v in
                 [Step(.save_athletic_form, .object(["p_key": str(f.key), "p_label": opt(v, "label"), "p_days": whole(v, "days"),
                                                     "p_active": .bool(answer(v, "active") != "No longer")]))]
             })
    }

    public static func athleticFormForm() -> Form {
        Form("Add a form", intro: "One list for the whole district. The district decides what is on it.",
             fields: [Field("label", "What the form is", required: true), Field("days", "Days it counts for", .number, help: "0 means it does not run out.", value: "0")],
             submit: "Add",
             steps: { v in [Step(.save_athletic_form, .object(["p_key": .null, "p_label": opt(v, "label"), "p_days": whole(v, "days")]))] }, done: { _ in "Added." })
    }

    public static func addPlayerForm(_ t: TeamScreen) -> Form {
        Form("Add a student", fields: [Field("student", "Student", .choice(t.students), required: true)], submit: "Add",
             steps: { v in [Step(.set_team_player, .object(["p_team": str(t.id), "p_student": opt(v, "student"), "p_on": .bool(true)]))] }, done: { _ in "Added." })
    }

    public static func removePlayerForm(_ t: TeamScreen, _ p: Player) -> Form {
        Form("Take \(p.name) off the team", submit: "Take off", confirm: "They come off this roster. What is on file for them stays.",
             steps: one(.set_team_player, ["p_team": str(t.id), "p_student": str(p.student), "p_on": .bool(false)]), done: { _ in "Taken off." })
    }

    public static func coachForm(_ t: TeamScreen) -> Form {
        Form("Coaches", intro: "A coach sees this team's checklist and nothing else in Student Records.",
             fields: [Field("person", "Person", .choice(t.staff), required: true), Field("change", "Change", .choice([Option("on", "Make a coach"), Option("off", "Remove as a coach")]), required: true)],
             steps: { v in [Step(.set_team_coach, .object(["p_team": str(t.id), "p_person": opt(v, "person"), "p_on": .bool(answer(v, "change") == "on")]))] })
    }

    public static func recordItemForm(_ p: Player, _ i: ChecklistItem, today: String) -> Form {
        Form("\(i.label) on file", intro: "\(p.name). Record the date only: nothing about what the form says is kept.",
             fields: [Field("dated", "Date on the form", .date, required: true, value: i.dated ?? today)],
             steps: { v in [Step(.record_athletic_item, .object(["p_student": str(p.student), "p_item": str(i.item), "p_dated": opt(v, "dated")]))] })
    }

    public static func clearItemForm(_ p: Player, _ i: ChecklistItem) -> Form {
        Form("Not on file", submit: "Not on file", confirm: "\(i.label) shows as missing for \(p.name).",
             steps: one(.record_athletic_item, ["p_student": str(p.student), "p_item": str(i.item), "p_dated": .null]), done: { _ in "Marked as not on file." })
    }
}
