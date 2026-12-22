import Foundation

// Time and pay on the phone (0320 to 0323): Jobs and shifts for Human Resources, My team for anyone who supervises
// people or a job, the clock-in card on My day and My HR, a substitute's days to confirm, and the kiosk's badge, job
// choice and kept punches. Each reads the same server function the website reads, and each change goes through the
// website's own function, which checks again who may. Approving hours, extra duty and grant time records takes Face ID,
// from the work list. Splitting someone's pay and paying out comp time change what a check pays or where it is
// charged, so they are done on the website. Nothing here goes to Siri, Spotlight or a widget: it is about people.

public enum TimeScreens {
    public typealias Form = HRScreens.Form
    public typealias Field = HRScreens.Field
    public typealias Step = HRScreens.Step
    public typealias Option = HRScreens.Option

    /// Said where a pay split or a comp time payout would be made.
    public static let moneyOnWebsite = "This changes what a check pays or where it is charged, so it's done on the website, where the district keeps its tighter security for pay."
    /// Said when someone may decide a request that isn't on their own list.
    public static let decideOnWebsite = "Their supervisor has this on their list. You can also decide it on the website."

    /// "8.5", "40", "-2": hours without trailing zeros.
    static func hours(_ n: Double) -> String { HRScreens.hours(n) }

    static func rows(_ json: JSONValue?) -> [JSONValue] { json?.array ?? [] }

    /// "Dec 14, 2026" or "Dec 14, 2026 to Dec 18, 2026".
    static func span(_ from: String?, _ to: String?) -> String {
        guard let to, to != from else { return HRScreens.day(from) }
        return "\(HRScreens.day(from)) to \(HRScreens.day(to))"
    }

    static func numberOrNull(_ n: Double?) -> JSONValue {
        guard let n else { return .null }
        return .number(n)
    }

    static func todoID(_ source: String, _ key: String) -> String { "\(source)|\(key)" }

    // MARK: - Extra duty and second jobs

    public struct Job: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var kind: String
        public var title: String
        public var hourly: Bool
        public var rate: Double?
        public var flat: Double?
        public var plannedHours: Double?
        public var estimate: Double?
        public var campus: String?
        public var accounts: String?
        public var starts: String?
        public var ends: String?
        public var status: String
        public var requestedBy: String?
        public var note: String?
        public var canDecide: Bool
        public var canConfirm: Bool
        public var canCancel: Bool

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            kind = HRScreens.text(json["kind"]) ?? "Extra duty"
            title = HRScreens.text(json["title"]) ?? ""
            hourly = HRScreens.text(json["pay_as"]) != "Flat"
            rate = HRScreens.number(json["rate"])
            flat = HRScreens.number(json["flat_amount"])
            plannedHours = HRScreens.number(json["planned_hours"])
            estimate = HRScreens.number(json["estimate"])
            campus = HRScreens.text(json["campus"])
            accounts = HRScreens.text(json["accounts"])
            starts = HRScreens.text(json["starts"])
            ends = HRScreens.text(json["ends"])
            status = HRScreens.text(json["status"]) ?? ""
            requestedBy = HRScreens.text(json["requested_by"])
            note = HRScreens.text(json["note"])
            canDecide = HRScreens.flag(json["can_decide"])
            canConfirm = HRScreens.flag(json["can_confirm"])
            canCancel = HRScreens.flag(json["can_cancel"])
        }

        public var datesWords: String { TimeScreens.span(starts, ends) }

        /// "about 6 hours at $25.00", "$300.00 in all" or "by the hour".
        public var payWords: String {
            if !hourly { return "\(HRScreens.cents(flat ?? 0)) in all" }
            let first = plannedHours.map { "about \(TimeScreens.hours($0)) hours" } ?? "by the hour"
            return rate.map { "\(first) at \(HRScreens.cents($0))" } ?? first
        }

        /// The lines under the title: when, what it pays, and, for whoever runs it, what it costs and where it's charged.
        public func moreWords(mine: Bool) -> String {
            var lines = [[kind, campus].compactMap { $0 }.joined(separator: " · "), "\(datesWords) · \(payWords)"]
            if !mine {
                let cost = [accounts, estimate.map { "about \(HRScreens.cents($0))" }].compactMap { $0 }.joined(separator: " · ")
                if !cost.isEmpty { lines.append(cost) }
                if let requestedBy, requestedBy != name { lines.append("Asked for by \(requestedBy)") }
            }
            if let note { lines.append(note) }
            return lines.filter { !$0.isEmpty }.joined(separator: "\n")
        }

        public var tone: String {
            switch status {
            case "Requested": return "warn"
            case "Approved", "Confirmed": return "ok"
            case "Denied": return "bad"
            default: return ""
            }
        }

        /// The work list's id for deciding it, so every approval takes the same Face ID card.
        public var decideID: String { TimeScreens.todoID("people.extra_duty", "decide:\(id)") }
        public var stopWords: String { status == "Requested" ? "Withdraw it" : "End it" }
    }

    static func jobs(_ json: JSONValue?) -> [Job] { rows(json).compactMap { Job(json: $0) } }

    /// "INST 60, T1 40", as the website reads it: each account and its percent. One account needs no percent, and a
    /// blank is the person's own account.
    static func splits(_ words: String?) -> JSONValue {
        let parts = (words ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return .null }
        return .array(parts.map { part -> JSONValue in
            let bits = part.replacingOccurrences(of: "%", with: "").split(separator: " ").map(String.init)
            if bits.count == 2, let percent = Double(bits[1]) {
                return .object(["account": .string(bits[0]), "percent": .number(percent)])
            }
            return .object(["account": .string(part), "percent": .number(100)])
        })
    }

    /// Ask for extra duty: for yourself (person), for someone on your team (people), or as Human Resources, which may
    /// also set a second job, a rate or a flat amount. Someone other than whoever asked approves it.
    public static func askForm(people: [Option], person: String?, accounts: [Option], hr: Bool, campuses: [Option] = [], today: String) -> Form {
        var fields: [Field] = []
        if !people.isEmpty { fields.append(Field("p", "Who", .choice(people), required: true)) }
        fields.append(Field("t", "What the work is", required: true, help: "Such as: Saturday tutoring."))
        if hr { fields.append(Field("k", "Kind", .choice([Option("Extra duty"), Option("Second job")]), required: true, value: "Extra duty")) }
        fields.append(Field("s", "First day", .date, required: true, value: today))
        fields.append(Field("e", "Last day", .date, required: true, value: today))
        fields.append(Field("h", "About how many hours"))
        if hr {
            fields.append(Field("r", "Hourly rate, if not their own"))
            fields.append(Field("f", "Or one flat amount", help: "Only for staff who don't earn overtime."))
            fields.append(Field("c", "Campus", .choice(campuses)))
            fields.append(Field("sup", "Who confirms the hours", .choice(people), help: "None is their own supervisor."))
        }
        if !accounts.isEmpty {
            let named = accounts.prefix(4).map { "\($0.value) is \($0.label)" }.joined(separator: "; ")
            fields.append(Field("a", "Accounts that pay it", help: "Blank is the person's own account. For more than one, give each its percent: \(accounts[0].value) 60, \(accounts.count > 1 ? accounts[1].value : "T1") 40. \(named)."))
        }
        fields.append(Field("n", "Why it is needed", .longText))
        return Form(hr ? "Add extra duty or a second job" : "Ask for extra duty",
                    intro: "It is approved before the work starts, by someone other than whoever asked. Hours for staff who clock in count toward overtime with their regular job (29 CFR 778.115).",
                    fields: fields, submit: hr ? "Send for approval" : "Ask",
                    steps: { v in
                        guard let who = HRScreens.answer(v, "p") ?? person, let title = HRScreens.answer(v, "t"),
                              let starts = HRScreens.answer(v, "s"), let ends = HRScreens.answer(v, "e") else { return nil }
                        let flat = HRScreens.amount(v, "f")
                        let pays = (flat.number ?? 0) > 0
                        return [Step(.request_extra_duty, .object([
                            "p_person": .string(who), "p_title": .string(title), "p_starts": .string(starts), "p_ends": .string(ends),
                            "p_splits": splits(HRScreens.answer(v, "a")), "p_hours": HRScreens.amount(v, "h"), "p_reason": HRScreens.opt(v, "n"),
                            "p_pay_as": .string(pays ? "Flat" : "Hourly"), "p_rate": HRScreens.amount(v, "r"), "p_flat": pays ? flat : .null,
                            "p_kind": .string(HRScreens.answer(v, "k") ?? "Extra duty"), "p_campus_key": HRScreens.opt(v, "c"),
                            "p_supervisor": HRScreens.opt(v, "sup"),
                        ]))]
                    },
                    done: { r in
                        guard let cost = HRScreens.number(r["estimate"]) else { return "Sent for approval." }
                        return "Sent for approval. It should cost about \(HRScreens.cents(cost))."
                    })
    }

    public static func stopForm(_ j: Job) -> Form {
        Form(j.stopWords, intro: "\(j.title), \(j.name).", fields: [Field("n", "Why", .longText)], submit: j.stopWords,
             confirm: j.status == "Requested" ? "Withdraw this request?" : "End this work today? Hours already clocked stay and are paid.",
             steps: { v in [Step(.cancel_extra_duty, .object(["p_id": .string(j.id), "p_reason": HRScreens.opt(v, "n")]))] },
             done: { r in HRScreens.text(r["status"]) == "Cancelled" ? "Cancelled." : "Ended today. Hours already clocked stay and are paid." })
    }

    public static func workDoneForm(_ j: Job, today: String) -> Form {
        var fields = [Field("d", "Day it was finished", .date, required: true, value: min(j.ends ?? today, today))]
        if j.hourly { fields.append(Field("h", "Hours worked", required: true, value: j.plannedHours.map { hours($0) })) }
        return Form("The work is done", intro: "\(j.name): \(j.title). Confirm it only if the work was done. It goes on the next check.",
                    fields: fields, submit: "Confirm the work", confirm: "Confirm that \(j.name) did this work? It goes on their next check.",
                    steps: { v in
                        guard let day = HRScreens.answer(v, "d") else { return nil }
                        let worked = HRScreens.amount(v, "h")
                        if j.hourly && worked.isNull { return nil }
                        return [Step(.confirm_extra_duty, .object(["p_id": .string(j.id), "p_worked_on": .string(day), "p_hours": worked]))]
                    },
                    done: { r in
                        guard let paid = HRScreens.number(r["amount"]) else { return "Confirmed." }
                        return "Confirmed. \(HRScreens.cents(paid)) goes on the next check."
                    })
    }

    // MARK: - Grant time records

    public struct GrantLine: Sendable, Equatable, Hashable, Identifiable {
        public var account: String
        public var name: String
        public var percent: Double
        public var planned: Double
        public var id: String { account }

        /// "Title I, Part A: 60%", with what it was charged when that differs.
        public var words: String {
            let w = "\(name): \(TimeScreens.hours(percent))%"
            return percent == planned ? w : "\(w), charged \(TimeScreens.hours(planned))%"
        }
    }

    public struct GrantRecord: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var name: String
        public var from: String?
        public var to: String?
        public var fromHours: Bool
        public var lines: [GrantLine]
        public var status: String
        public var note: String?
        public var differs: Bool
        public var settledNote: String?

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            name = HRScreens.text(json["name"]) ?? ""
            from = HRScreens.text(json["period_start"])
            to = HRScreens.text(json["period_end"])
            fromHours = HRScreens.text(json["basis"]) == "Approved hours"
            lines = TimeScreens.rows(json["lines"]).compactMap { row in
                guard let account = HRScreens.text(row["account"]) else { return nil }
                let percent = HRScreens.number(row["percent"]) ?? 0
                return GrantLine(account: account, name: HRScreens.text(row["grant"]) ?? HRScreens.text(row["name"]) ?? account,
                                 percent: percent, planned: HRScreens.number(row["planned_percent"]) ?? percent)
            }
            status = HRScreens.text(json["status"]) ?? ""
            note = HRScreens.text(json["note"])
            differs = HRScreens.flag(json["differs"])
            settledNote = HRScreens.text(json["settled_note"])
        }

        public var periodWords: String { TimeScreens.span(from, to) }
        public var toSign: Bool { status == "To sign" }
        public var needsCorrecting: Bool { differs && status == "Confirmed" && settledNote == nil }
        public var tone: String { status == "Confirmed" ? (needsCorrecting ? "warn" : "ok") : "warn" }

        public var statusWords: String {
            if needsCorrecting { return "Confirmed. The charge needs correcting." }
            if let settledNote { return "Confirmed. Charge corrected: \(settledNote)" }
            return note.map { "\(status). \($0)" } ?? status
        }

        public var linesWords: String { lines.map(\.words).joined(separator: "\n") }

        /// What the person signs, said before they sign it.
        public var signIntro: String {
            (fromHours ? "This comes from your approved hours." : "This starts from how your pay was planned.")
                + " Change the percents to the work you did. They add up to 100."
        }

        public static let statement = "This is a true record of how I spent my work time in this period."

        /// The same to-do the work list holds, so Face ID names it.
        public var signItem: WorkItem {
            WorkItem(source: "people.grant_time_sign", stack: "people", key: "sign:\(id)", title: "Sign: your time record, \(periodWords)", detail: "", due: nil, link: "#/campus/my-hr")
        }

        public var confirmID: String { TimeScreens.todoID("people.grant_time_confirm", "confirm:\(id)") }

        /// Why the percents can't be signed yet, or nil when they add up to 100.
        public func problem(_ entries: [String: String]) -> String? {
            var total = 0.0
            for line in lines {
                guard let n = Double((entries[line.account] ?? "").trimmingCharacters(in: .whitespaces)), n >= 0 else {
                    return "Enter a percent for \(line.name)."
                }
                total += n
            }
            return abs(total - 100) < 0.005 ? nil : "The percents add up to \(TimeScreens.hours(total)). They have to add up to 100."
        }

        /// grant_time_challenge's arguments, or nil while the percents don't add up.
        public func challengeArgs(_ entries: [String: String], phone: String) -> JSONValue? {
            guard problem(entries) == nil else { return nil }
            var percents: [String: JSONValue] = [:]
            for line in lines { percents[line.account] = .string((entries[line.account] ?? "").trimmingCharacters(in: .whitespaces)) }
            return .object(["p_id": .string(id), "p_percents": .object(percents), "p_phone": .string(phone)])
        }

        public var startingEntries: [String: String] {
            Dictionary(lines.map { ($0.account, TimeScreens.hours($0.percent)) }, uniquingKeysWith: { a, _ in a })
        }
    }

    static func grants(_ json: JSONValue?) -> [GrantRecord] { rows(json).compactMap { GrantRecord(json: $0) } }

    // MARK: - The clock-in card, and My HR's own time (my_time)

    public struct Choice: Sendable, Equatable, Hashable, Identifiable {
        public var id: String
        public var title: String
        public init(id: String, title: String) {
            self.id = id
            self.title = title
        }
    }

    public struct CompEntry: Sendable, Equatable, Hashable {
        public var day: String?
        public var kind: String
        public var hours: Double
        public var note: String?

        /// "Earned · +3 hours".
        public var words: String { "\(kind) · \(hours > 0 ? "+" : "")\(TimeScreens.hours(hours)) hours" }
    }

    public struct Comp: Sendable, Equatable {
        public var balance: Double
        public var agreedOn: String?
        public var limit: Double?
        public var entries: [CompEntry]

        /// "Agreement of Nov 2, 2026, up to 240 hours", or what happens without one.
        public var agreementWords: String {
            guard let agreedOn else { return "No agreement on file, so new overtime is paid." }
            return "Agreement of \(HRScreens.day(agreedOn))\(limit.map { ", up to \(TimeScreens.hours($0)) hours" } ?? "")"
        }
    }

    public struct MyTime: Sendable, Equatable {
        public var tracked: Bool
        public var webPunch: Bool
        public var onClock: Bool
        public var hours: Double
        public var overtime: Double
        public var exceptions: [String]
        /// Other work this person may clock in to today.
        public var jobs: [Choice]
        public var currentJob: String?
        public var currentTitle: String?
        /// Whether the district compares a phone clock-in with its listed places: Off, Flag or Refuse.
        public var places: String
        public var faceID: Bool
        public var comp: Comp?
        public var extraDuty: [Job]
        public var grantRecords: [GrantRecord]
        public var canAsk: Bool

        public init?(json: JSONValue?) {
            guard let json, json.object != nil, json["allowed"]?.bool != false else { return nil }
            tracked = json["tracked"]?.bool ?? true
            webPunch = json["web_punch"]?.bool ?? false
            onClock = HRScreens.flag(json["week"]?["on_clock"])
            hours = HRScreens.number(json["week"]?["hours"]) ?? 0
            overtime = HRScreens.number(json["week"]?["overtime_hours"]) ?? 0
            exceptions = HRScreens.words(json["week"]?["exceptions"])
            jobs = TimeScreens.rows(json["jobs"]).compactMap { row in
                HRScreens.id(row["id"]).map { Choice(id: $0, title: HRScreens.text(row["title"]) ?? "Other work") }
            }
            currentJob = HRScreens.id(json["current"]?["job"])
            currentTitle = HRScreens.text(json["current"]?["title"])
            places = HRScreens.text(json["places"]) ?? "Off"
            faceID = HRScreens.flag(json["face_id"])
            if let c = json["comp"], c.object != nil {
                comp = Comp(balance: HRScreens.number(c["balance"]) ?? 0, agreedOn: HRScreens.text(c["agreed_on"]), limit: HRScreens.number(c["limit"]),
                            entries: TimeScreens.rows(c["entries"]).map {
                                CompEntry(day: HRScreens.text($0["day"]), kind: HRScreens.text($0["kind"]) ?? "", hours: HRScreens.number($0["hours"]) ?? 0,
                                          note: HRScreens.text($0["note"]))
                            })
            } else {
                comp = nil
            }
            extraDuty = TimeScreens.jobs(json["extra_duty"])
            grantRecords = TimeScreens.grants(json["grant_records"])
            canAsk = HRScreens.flag(json["can_ask"])
        }

        static let regular = Choice(id: "", title: "My regular work")

        /// What someone can clock in to, or change to: everything but what they're on now.
        public var choices: [Choice] {
            let all = [Self.regular] + jobs
            return onClock ? all.filter { $0.id != (currentJob ?? "") } : all
        }

        public var asksPlace: Bool { places == "Flag" || places == "Refuse" }

        /// "12.5 hours this week, overtime after 40".
        public var weekWords: String {
            let h = "\(TimeScreens.hours(hours)) hours this week"
            return overtime > 0 ? "\(h), \(TimeScreens.hours(overtime)) of them overtime" : "\(h), overtime after 40"
        }

        /// What the phone reads back before a punch. Kinds are the server's: In, Out and Switch.
        public func readBack(_ kind: String, job: String) -> String {
            let title = choices.first { $0.id == job }?.title ?? Self.regular.title
            switch kind {
            case "Out": return "Clock out now? Your time stops at this minute."
            case "Switch": return "Change to \(title) now? Your time carries on under it from this minute."
            default: return jobs.isEmpty ? "Clock in now? Your time starts at this minute." : "Clock in to \(title) now? Your time starts at this minute."
            }
        }
    }

    /// Where the phone was for one punch. Only whether it was at a listed place is kept by the district.
    public struct Place: Sendable, Equatable {
        public var latitude: Double
        public var longitude: Double
        public var accuracy: Double
        public init(latitude: Double, longitude: Double, accuracy: Double) {
            self.latitude = latitude
            self.longitude = longitude
            self.accuracy = accuracy
        }
    }

    /// punch()'s arguments from the phone. `face` is true only after Face ID said yes on this phone.
    public static func punchArgs(kind: String, job: String, place: Place?, face: Bool) -> JSONValue {
        .object(["p_kind": .string(kind), "p_job": kind == "Out" || job.isEmpty ? .null : .string(job),
                 "p_lat": numberOrNull(place?.latitude), "p_lng": numberOrNull(place?.longitude), "p_accuracy": numberOrNull(place?.accuracy),
                 "p_face": face ? .bool(true) : .null, "p_from": .string("Phone")])
    }

    // MARK: - My team (team_time_app)

    public struct Week: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var person: String
        public var name: String
        public var from: String?
        public var to: String?
        public var hours: Double
        public var overtime: Double
        public var signed: Bool
        public var exceptions: [String]
        public var flags: [String]
        public var waitingOn: [String]

        init?(json: JSONValue) {
            guard let id = HRScreens.id(json["id"]) else { return nil }
            self.id = id
            person = HRScreens.id(json["person"]) ?? ""
            name = HRScreens.text(json["name"]) ?? ""
            from = HRScreens.text(json["week_start"])
            to = HRScreens.text(json["week_end"])
            hours = HRScreens.number(json["hours"]) ?? 0
            overtime = HRScreens.number(json["overtime_hours"]) ?? 0
            signed = HRScreens.flag(json["signed"])
            exceptions = HRScreens.words(json["exceptions"])
            flags = TimeScreens.flagWords(json["flags"])
            waitingOn = TimeScreens.rows(json["waiting_on"]).map {
                "\(HRScreens.text($0["supervisor"]) ?? "Another supervisor") confirms \(TimeScreens.hours(HRScreens.number($0["hours"]) ?? 0)) hours of \(HRScreens.text($0["title"]) ?? "their other job") first."
            }
        }

        public var weekWords: String { TimeScreens.span(from, to) }
        public var ready: Bool { exceptions.isEmpty && waitingOn.isEmpty }
        public var hoursWords: String {
            var w = "\(TimeScreens.hours(hours)) hours"
            if overtime > 0 { w += " · \(TimeScreens.hours(overtime)) overtime" }
            if signed { w += " · signed" }
            return w
        }
        public var lookWords: String { (exceptions + waitingOn + flags).joined(separator: "\n") }
        public var tone: String { exceptions.isEmpty ? (overtime > 0 || !waitingOn.isEmpty ? "warn" : "") : "bad" }
        public var approveID: String { TimeScreens.todoID("people.timesheets", "approve:\(id)") }
    }

    /// The words of a week's flags: late, early, away from a listed place.
    static func flagWords(_ json: JSONValue?) -> [String] { rows(json).compactMap { HRScreens.text($0["text"]) } }

    public struct JobHours: Sendable, Equatable, Identifiable, Hashable {
        public var timesheet: String
        public var job: String
        public var name: String
        public var title: String
        public var hours: Double
        public var week: String?
        public var id: String { "\(timesheet):\(job)" }
        public var confirmID: String { TimeScreens.todoID("people.timesheets", "job:\(timesheet):\(job)") }
    }

    public struct OnNow: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var since: String?
        public var job: String
        public var away: Bool
        public var weekHours: Double

        /// "Since Dec 22, 2026, 7:02 AM · Regular work · 12.5 hours this week".
        public var words: String { "Since \(HRScreens.moment(since)) · \(job) · \(TimeScreens.hours(weekHours)) hours this week" }
    }

    public struct Team: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var weeks: [Week]
        public var jobHours: [JobHours]
        public var extraDuty: [Job]
        public var grantRecords: [GrantRecord]
        public var now: [OnNow]
        public var people: [Option]
        public var clockers: [Option]
        public var accounts: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            weeks = TimeScreens.rows(json["weeks"]).compactMap { Week(json: $0) }
            jobHours = TimeScreens.rows(json["job_hours"]).compactMap { row in
                guard let sheet = HRScreens.id(row["timesheet"]), let job = HRScreens.id(row["job"]) else { return nil }
                return JobHours(timesheet: sheet, job: job, name: HRScreens.text(row["name"]) ?? "", title: HRScreens.text(row["title"]) ?? "",
                                hours: HRScreens.number(row["hours"]) ?? 0, week: HRScreens.text(row["week_start"]))
            }
            extraDuty = TimeScreens.jobs(json["extra_duty"])
            grantRecords = TimeScreens.grants(json["grant_records"])
            now = TimeScreens.rows(json["now"]).compactMap { row in
                guard let id = HRScreens.id(row["person"]) else { return nil }
                return OnNow(id: id, name: HRScreens.text(row["name"]) ?? "", since: HRScreens.text(row["since"]), job: HRScreens.text(row["job"]) ?? "Regular work",
                             away: HRScreens.text(row["place_result"]) == "Outside", weekHours: HRScreens.number(row["week_hours"]) ?? 0)
            }
            let all = TimeScreens.rows(json["people"])
            people = HRScreens.people(json["people"])
            clockers = HRScreens.people(.array(all.filter { HRScreens.flag($0["clocks_in"]) }))
            accounts = HRScreens.options(json["accounts"])
        }

        /// Who's on first: what waits on this person.
        public var nextWords: String {
            var out: [String] = []
            if !weeks.isEmpty { out.append("\(HRScreens.count(weeks.count, "week waits", "weeks wait")) for you to approve.") }
            if !jobHours.isEmpty { out.append("\(HRScreens.count(jobHours.count, "second job has", "second jobs have")) hours to confirm.") }
            let asks = extraDuty.filter(\.canDecide).count
            if asks > 0 { out.append("\(HRScreens.count(asks, "request", "requests")) for extra duty to decide.") }
            if !grantRecords.isEmpty { out.append("\(HRScreens.count(grantRecords.count, "time record", "time records")) to confirm.") }
            return out.isEmpty ? "Nothing on your team waits on you." : out.joined(separator: " ")
        }
    }

    public static func returnWeekForm(_ w: Week) -> Form {
        Form("Send this week back", intro: "\(w.name), \(w.weekWords).", fields: [Field("n", "What needs to change", .longText, required: true)], submit: "Send back",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.return_timesheet, .object(["p_id": .string(w.id), "p_note": .string($0)]))] } },
             done: { _ in "Sent back to them." })
    }

    // MARK: - Jobs and shifts (hr_jobs_app)

    public static let tabs = ["Extra duty", "Accounts", "Shifts", "Places and badges", "Comp time", "Grant time"]

    public struct Split: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var starts: String?
        public var accounts: String
        public var note: String?
    }

    public struct Shift: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var who: String
        public var days: String
        public var hours: String
        public var starts: String?
        public var ends: String?
        public var datesWords: String { "From \(HRScreens.day(starts))\(ends.map { " to \(HRScreens.day($0))" } ?? ", no end")" }
    }

    public struct ListedPlace: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var radius: Int
    }

    public struct Badge: Sendable, Equatable, Identifiable, Hashable {
        public var person: String
        public var name: String
        public var madeAt: String?
        public var id: String { person }
    }

    public struct CompHolder: Sendable, Equatable, Identifiable, Hashable {
        public var person: String
        public var name: String
        public var balance: Double
        public var agreedOn: String?
        public var limit: Double?
        public var id: String { person }
        public var agreementWords: String {
            agreedOn.map { "Agreement of \(HRScreens.day($0))\(limit.map { ", up to \(TimeScreens.hours($0)) hours" } ?? "")" } ?? "No agreement on file"
        }
    }

    public struct Payout: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var reason: String
        public var hours: Double
        public var amount: Double
        public var status: String
        public var words: String { "\(TimeScreens.hours(hours)) hours · \(HRScreens.cents(amount)) · \(reason)" }
    }

    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    public struct JobsScreen: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var mayJobs: Bool
        public var mayComp: Bool
        public var mayGrants: Bool
        public var jobs: [Job]
        public var splits: [Split]
        public var shifts: [Shift]
        public var places: [ListedPlace]
        public var badges: [Badge]
        public var comp: [CompHolder]
        public var payouts: [Payout]
        public var grantRecords: [GrantRecord]
        public var overtimeAsComp: Bool
        public var placeRule: String
        public var faceID: Bool
        public var badgePIN: Bool
        public var people: [Option]
        public var clockers: [Option]
        public var positions: [Option]
        public var campuses: [Option]
        public var accounts: [Option]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            reason = HRScreens.text(json["reason"])
            mayJobs = HRScreens.flag(json["may"]?["jobs"])
            mayComp = HRScreens.flag(json["may"]?["comp"])
            mayGrants = HRScreens.flag(json["may"]?["grants"])
            jobs = TimeScreens.jobs(json["jobs"])
            splits = TimeScreens.rows(json["splits"]).compactMap { row in
                HRScreens.id(row["id"]).map {
                    Split(id: $0, name: HRScreens.text(row["name"]) ?? "", starts: HRScreens.text(row["starts"]), accounts: HRScreens.text(row["accounts"]) ?? "",
                          note: HRScreens.text(row["note"]))
                }
            }
            shifts = TimeScreens.rows(json["shifts"]).compactMap { row in
                guard let id = HRScreens.id(row["id"]) else { return nil }
                let days = TimeScreens.rows(row["weekdays"]).compactMap { $0.number }.map { Int($0) }.filter { (1...7).contains($0) }
                return Shift(id: id, who: HRScreens.text(row["who"]) ?? "", days: days.map { TimeScreens.dayNames[$0 - 1] }.joined(separator: ", "),
                             hours: "\(HRScreens.text(row["start"]) ?? "") to \(HRScreens.text(row["end"]) ?? "")\(HRScreens.flag(row["overnight"]) ? " the next day" : "")",
                             starts: HRScreens.text(row["starts"]), ends: HRScreens.text(row["ends"]))
            }
            places = TimeScreens.rows(json["places"]).compactMap { row in
                HRScreens.id(row["id"]).map { ListedPlace(id: $0, name: HRScreens.text(row["name"]) ?? "", radius: HRScreens.int(row["radius"])) }
            }
            badges = TimeScreens.rows(json["badges"]).compactMap { row in
                HRScreens.id(row["person"]).map { Badge(person: $0, name: HRScreens.text(row["name"]) ?? "", madeAt: HRScreens.text(row["made_at"])) }
            }
            comp = TimeScreens.rows(json["comp"]).compactMap { row in
                HRScreens.id(row["person"]).map {
                    CompHolder(person: $0, name: HRScreens.text(row["name"]) ?? "", balance: HRScreens.number(row["balance"]) ?? 0,
                               agreedOn: HRScreens.text(row["agreed_on"]), limit: HRScreens.number(row["limit"]))
                }
            }
            payouts = TimeScreens.rows(json["payouts"]).compactMap { row in
                HRScreens.id(row["id"]).map {
                    Payout(id: $0, name: HRScreens.text(row["name"]) ?? "", reason: HRScreens.text(row["reason"]) ?? "", hours: HRScreens.number(row["hours"]) ?? 0,
                           amount: HRScreens.number(row["amount"]) ?? 0, status: HRScreens.text(row["status"]) ?? "")
                }
            }
            grantRecords = TimeScreens.grants(json["grant_records"])
            let settings = json["settings"]
            overtimeAsComp = HRScreens.text(settings?["overtime_as"]) == "Comp time"
            placeRule = HRScreens.text(settings?["places"]) ?? "Off"
            faceID = HRScreens.flag(settings?["face_id"])
            badgePIN = HRScreens.flag(settings?["badge_pin"])
            people = HRScreens.people(json["people"])
            clockers = HRScreens.people(.array(TimeScreens.rows(json["people"]).filter { HRScreens.flag($0["clocks_in"]) }))
            positions = HRScreens.options(json["positions"])
            campuses = HRScreens.options(json["campuses"])
            accounts = HRScreens.options(json["accounts"])
        }

        public var waiting: Int { jobs.filter { $0.status == "Requested" }.count }
        public var compHeld: Double { comp.reduce(0) { $0 + $1.balance } }
        public var recordsOut: Int { grantRecords.filter { $0.status != "Confirmed" }.count }
        public var toCorrect: Int { grantRecords.filter(\.needsCorrecting).count }
        public var payoutsWaiting: [Payout] { payouts.filter { $0.status == "Draft" } }

        public var placesWords: String {
            let away = placeRule == "Flag" ? "taken, and shown to the supervisor" : placeRule == "Refuse" ? "refused" : "not checked"
            return "Clocking in away from a listed place is \(away). Face ID on a phone is \(faceID ? "asked for" : "not asked for"). A badge at the kiosk \(badgePIN ? "also needs the PIN" : "works by itself"). Change these in Settings."
        }

        public var compWords: String {
            overtimeAsComp
                ? "Overtime is given as comp time, 1.5 hours for each hour, for anyone with an agreement on file from before the work. Everyone else is paid for it, and so are hours past a person's limit (29 U.S.C. 207(o))."
                : "This district pays overtime in money. To give comp time instead, change \"Overtime is\" in Settings and record each person's agreement here."
        }
    }

    public static func shiftForm(clockers: [Option], positions: [Option], today: String) -> Form {
        var days = [Option("1,2,3,4,5", "Monday to Friday"), Option("1,2,3,4", "Monday to Thursday"), Option("7,1,2,3,4", "Sunday to Thursday"), Option("6,7", "Saturday and Sunday")]
        days += dayNames.enumerated().map { Option("\($0.offset + 1)", "\($0.element) only") }
        return Form("Add a shift", intro: "Choose one person, or everyone in a position. Pay always follows the punches.",
                    fields: [
                        Field("p", "One person", .choice(clockers)),
                        Field("c", "Everyone in a position", .choice(positions)),
                        Field("w", "Days", .choice(days), required: true, value: "1,2,3,4,5"),
                        Field("a", "Starts at", .time, required: true),
                        Field("b", "Ends at", .time, required: true, help: "Earlier than the start means the next day."),
                        Field("s", "First day", .date, required: true, value: today),
                    ],
                    steps: { v in
                        guard let w = HRScreens.answer(v, "w"), let a = HRScreens.answer(v, "a"), let b = HRScreens.answer(v, "b"), let s = HRScreens.answer(v, "s"),
                              (HRScreens.answer(v, "p") == nil) != (HRScreens.answer(v, "c") == nil) else { return nil }
                        return [Step(.save_work_shift, .object([
                            "p_weekdays": .array(w.split(separator: ",").compactMap { Double($0) }.map { JSONValue.number($0) }), "p_start": .string(a), "p_end": .string(b),
                            "p_starts": .string(s), "p_person": HRScreens.opt(v, "p"), "p_position_code": HRScreens.opt(v, "c"),
                        ]))]
                    })
    }

    public static func endShiftForm(_ s: Shift) -> Form {
        Form("End this shift", intro: "\(s.who): \(s.days), \(s.hours).", submit: "End it today", confirm: "End this shift today?",
             steps: HRScreens.one(.end_work_shift, ["p_id": .string(s.id)]), done: { _ in "Ended today." })
    }

    /// `here` is where the phone is now, when the person standing at the place chose to use it.
    public static func placeForm(campuses: [Option], here: Place?) -> Form {
        Form("Add a place", intro: here == nil ? "A campus uses its own point on the map. For anywhere else, stand there and use this phone's place, or enter the point."
                : "This uses where the phone is now. Stand near the door people use.",
             fields: [
                Field("c", "Campus", .choice(campuses)),
                Field("n", "Name, if not a campus"),
                Field("r", "Within how many meters", .number, value: "200"),
                Field("la", "Latitude", help: "Blank uses the campus's point.", value: here.map { String(format: "%.6f", $0.latitude) }),
                Field("ln", "Longitude", value: here.map { String(format: "%.6f", $0.longitude) }),
             ],
             steps: { v in
                 guard HRScreens.answer(v, "c") != nil || HRScreens.answer(v, "n") != nil else { return nil }
                 return [Step(.save_time_place, .object(["p_name": HRScreens.opt(v, "n"), "p_campus_key": HRScreens.opt(v, "c"), "p_lat": HRScreens.amount(v, "la"),
                                                         "p_lng": HRScreens.amount(v, "ln"), "p_radius": .number(Double(HRScreens.answer(v, "r") ?? "200") ?? 200)]))]
             })
    }

    public static func removePlaceForm(_ p: ListedPlace) -> Form {
        Form("Remove \(p.name)", submit: "Remove", confirm: "Remove \(p.name)? Clock-ins aren't compared with it anymore.",
             steps: HRScreens.one(.retire_time_place, ["p_id": .string(p.id)]), done: { _ in "Removed." })
    }

    public static func stopBadgeForm(_ b: Badge) -> Form {
        Form("Stop \(b.name)'s badge", submit: "Stop it", confirm: "Stop this badge? It no longer clocks anyone in.",
             steps: HRScreens.one(.stop_time_badge, ["p_person": .string(b.person)]), done: { _ in "Stopped. It no longer clocks anyone in." })
    }

    /// make_time_badge's answer: the code, shown once.
    public struct NewBadge: Sendable, Equatable, Identifiable {
        public var name: String
        public var code: String
        public var id: String { code }

        public init?(json: JSONValue) {
            guard HRScreens.refusal(json) == nil, let code = HRScreens.text(json["code"]) else { return nil }
            self.code = code
            name = (HRScreens.text(json["name"]) ?? "").replacingOccurrences(of: " (synthetic)", with: "").replacingOccurrences(of: " (demo)", with: "")
        }
    }

    public static func agreementForm(clockers: [Option], today: String) -> Form {
        Form("Record a comp time agreement", intro: "The agreement comes before the work (29 U.S.C. 207(o)(2)). This records it; it doesn't replace the form your counsel approved.",
             fields: [
                Field("p", "Who", .choice(clockers), required: true),
                Field("d", "Day it was agreed", .date, required: true, value: today),
                Field("h", "Their limit in hours", .number, value: "240"),
                Field("w", "Why more than 240, if it is", .choice([Option("Public safety"), Option("Emergency response"), Option("Seasonal")])),
                Field("n", "Where the signed form is kept"),
             ],
             submit: "Record it",
             steps: { v in
                 guard let p = HRScreens.answer(v, "p"), let d = HRScreens.answer(v, "d") else { return nil }
                 return [Step(.save_comp_agreement, .object(["p_person": .string(p), "p_agreed_on": .string(d), "p_limit_hours": HRScreens.amount(v, "h"),
                                                             "p_limit_reason": HRScreens.opt(v, "w"), "p_note": HRScreens.opt(v, "n")]))]
             },
             done: { _ in "Recorded. It covers work after that day." })
    }

    public static func endAgreementForm(_ c: CompHolder) -> Form {
        Form("End the agreement", intro: "\(c.name). New overtime is paid, and the hours already held stay.", submit: "End it",
             confirm: "End \(c.name)'s comp time agreement?", steps: HRScreens.one(.end_comp_agreement, ["p_person": .string(c.person)]),
             done: { _ in "Ended. New overtime is paid, and the hours already held stay." })
    }

    public static func correctCompForm(_ c: CompHolder) -> Form {
        Form("Correct comp time", intro: "\(c.name) has \(hours(c.balance)) hours.",
             fields: [Field("h", "Hours to add, or minus to take away", required: true), Field("n", "Why", .longText, required: true)],
             steps: { v in
                 guard let n = HRScreens.answer(v, "n"), let h = HRScreens.amount(v, "h").number, h != 0 else { return nil }
                 return [Step(.correct_comp_time, .object(["p_person": .string(c.person), "p_hours": .number(h), "p_reason": .string(n)]))]
             },
             done: { r in "Saved. The balance is \(hours(HRScreens.number(r["balance"]) ?? 0)) hours." })
    }

    public static func draftRecordsForm() -> Form {
        Form("Draft time records", intro: "Everyone with pay charged to a federal grant in the period gets a record to sign.",
             fields: [Field("a", "First day", .date, required: true), Field("b", "Last day", .date, required: true)], submit: "Draft them",
             steps: { v in
                 guard let a = HRScreens.answer(v, "a"), let b = HRScreens.answer(v, "b") else { return nil }
                 return [Step(.build_grant_time_records, .object(["p_from": .string(a), "p_to": .string(b)]))]
             },
             done: { r in
                 var w = "\(HRScreens.int(r["built"])) drafted."
                 if HRScreens.int(r["already_signed"]) > 0 { w += " \(HRScreens.int(r["already_signed"])) already signed were left alone." }
                 if HRScreens.int(r["weeks_open"]) > 0 { w += " \(HRScreens.int(r["weeks_open"])) wait for their weeks to be approved." }
                 return w
             })
    }

    public static func chargeCorrectedForm(_ g: GrantRecord) -> Form {
        Form("The charge was corrected", intro: "\(g.name), \(g.periodWords). Business and Finance makes the correcting entry on the website.",
             fields: [Field("n", "How, like the journal entry number", .longText, required: true)],
             steps: { v in HRScreens.answer(v, "n").map { [Step(.settle_grant_time, .object(["p_id": .string(g.id), "p_note": .string($0)]))] } })
    }

    // MARK: - A substitute's days (sub_days_app)

    public struct SubDay: Sendable, Equatable, Identifiable, Hashable {
        public var job: String
        public var jobNo: String?
        public var day: String
        public var name: String
        public var title: String
        public var campus: String?
        public var portion: String
        public var rate: Double?
        public var id: String { "\(job):\(day)" }

        public var words: String {
            [title, campus, portion, rate.map { "\(HRScreens.cents($0)) a day" }].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct ConfirmedDay: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var day: String
        public var name: String
        public var worked: Bool
        public var portion: String?
        public var amount: Double?

        public var words: String {
            guard worked else { return "\(HRScreens.day(day)) · Not worked" }
            return [HRScreens.day(day), portion, amount.map { HRScreens.cents($0) }].compactMap { $0 }.joined(separator: " · ")
        }
    }

    public struct SubDays: Sendable, Equatable {
        public var allowed: Bool
        public var waiting: [SubDay]
        public var confirmed: [ConfirmedDay]

        public init(json: JSONValue) {
            allowed = HRScreens.flag(json["allowed"])
            waiting = TimeScreens.rows(json["waiting"]).compactMap { row in
                guard let job = HRScreens.id(row["job"]), let day = HRScreens.text(row["day"]) else { return nil }
                return SubDay(job: job, jobNo: HRScreens.text(row["job_no"]), day: day, name: HRScreens.text(row["name"]) ?? "", title: HRScreens.text(row["title"]) ?? "",
                              campus: HRScreens.text(row["campus"]), portion: HRScreens.text(row["portion"]) ?? "Full day", rate: HRScreens.number(row["rate"]))
            }
            confirmed = TimeScreens.rows(json["confirmed"]).compactMap { row in
                guard let id = HRScreens.id(row["id"]), let day = HRScreens.text(row["day"]) else { return nil }
                return ConfirmedDay(id: id, day: day, name: HRScreens.text(row["name"]) ?? "", worked: row["worked"]?.bool ?? true,
                                    portion: HRScreens.text(row["portion"]), amount: HRScreens.number(row["amount"]))
            }
        }
    }

    static func subDayDone(_ r: JSONValue) -> String {
        if r["worked"]?.bool == false { return "Recorded: not worked, so nothing is paid." }
        guard let amount = HRScreens.number(r["amount"]) else { return "Confirmed." }
        return "Confirmed. \(HRScreens.cents(amount)) goes to payroll."
    }

    public static func workedForm(_ d: SubDay) -> Form {
        Form("\(d.name) worked", intro: "\(HRScreens.day(d.day)). \(d.words).", submit: "Confirm the day",
             confirm: "Confirm that \(d.name) worked \(HRScreens.day(d.day))? It goes to payroll.",
             steps: HRScreens.one(.confirm_sub_day, ["p_job": .string(d.job), "p_day": .string(d.day), "p_worked": .bool(true)]), done: subDayDone)
    }

    public static func otherDayForm(_ d: SubDay) -> Form {
        Form("Something else happened", intro: "\(d.name), \(HRScreens.day(d.day)). Booked for \(d.portion.lowercased()).",
             fields: [Field("k", "What happened", .choice([Option("Half day"), Option("Full day"), Option("Didn't work")]), required: true, value: "Half day"),
                      Field("n", "Note", .longText, required: true)],
             steps: { v in
                 guard let k = HRScreens.answer(v, "k"), let n = HRScreens.answer(v, "n") else { return nil }
                 var args: [String: JSONValue] = ["p_job": .string(d.job), "p_day": .string(d.day), "p_worked": .bool(k != "Didn't work"), "p_note": .string(n)]
                 if k != "Didn't work" { args["p_portion"] = .string(k) }
                 return [Step(.confirm_sub_day, .object(args))]
             },
             done: subDayDone)
    }

    public static func undoDayForm(_ d: ConfirmedDay) -> Form {
        Form("Undo this day", intro: "\(d.name), \(d.words).", fields: [Field("n", "Why", .longText, required: true)], submit: "Undo",
             steps: { v in HRScreens.answer(v, "n").map { [Step(.undo_sub_day, .object(["p_id": .string(d.id), "p_reason": .string($0)]))] } },
             done: { _ in "Undone. Confirm it again when it is right." })
    }

    // MARK: - The kiosk

    /// Who is at the kiosk: a scanned badge, or an employee ID and a PIN.
    public struct Visitor: Sendable, Equatable, Codable {
        public var employeeID: String?
        public var badge: String?
        public var pin: String

        static let badgeLetters = Set("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")

        /// Nil while something is missing. A badge is 14 of its own letters and digits, so it's told from an employee ID.
        public init?(entry: String, pin: String) {
            let e = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            let p = pin.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !e.isEmpty, p.isEmpty || ((4...8).contains(p.count) && p.allSatisfy { ("0"..."9").contains($0) }) else { return nil }
            let up = e.uppercased()
            if up.count == 14, up.allSatisfy({ Self.badgeLetters.contains($0) }) {
                badge = up
                employeeID = nil
            } else {
                guard !p.isEmpty else { return nil }
                badge = nil
                employeeID = e
            }
            self.pin = p
        }

        var fields: [String: JSONValue] {
            ["employee_id": SafetyScreens.opt(employeeID), "badge": SafetyScreens.opt(badge), "pin": SafetyScreens.opt(pin.isEmpty ? nil : pin)]
        }
    }

    /// One button the kiosk offers someone with more than one job.
    public struct KioskChoice: Sendable, Equatable, Identifiable {
        public var label: String
        public var kind: String
        public var job: String?
        public var id: String { "\(kind) \(job ?? "")" }
    }

    public enum KioskAnswer: Sendable, Equatable {
        case done(String)
        case refused(String)
        case needsPIN(String)
        case choose(String, [KioskChoice])
    }

    public static func kioskArgs(clock: String, key: String, who: Visitor, choice: KioskChoice? = nil) -> JSONValue? {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clock.isEmpty, !k.isEmpty else { return nil }
        var args: [String: JSONValue] = ["p_clock": .string(clock), "p_key": .string(k), "p_employee_id": SafetyScreens.opt(who.employeeID),
                                         "p_pin": SafetyScreens.opt(who.pin.isEmpty ? nil : who.pin), "p_badge": SafetyScreens.opt(who.badge)]
        if let choice {
            args["p_kind"] = .string(choice.kind)
            args["p_job"] = SafetyScreens.opt(choice.job)
        }
        return .object(args)
    }

    public static func kioskAnswer(_ reply: JSONValue) -> KioskAnswer {
        if reply["needs_pin"]?.bool == true { return .needsPIN(HRScreens.text(reply["reason"]) ?? "Now enter your PIN.") }
        if let refused = HRScreens.refusal(reply) { return .refused(refused) }
        let name = HRScreens.text(reply["name"])
        let message = HRScreens.text(reply["message"]) ?? "Done."
        let words = name.map { "\($0): \(message)" } ?? message
        guard reply["choose"]?.bool == true else { return .done(words) }
        let jobs = rows(reply["jobs"]).compactMap { row in HRScreens.id(row["id"]).map { Choice(id: $0, title: HRScreens.text(row["title"]) ?? "Other work") } }
        if reply["on_clock"]?.bool == true {
            let current = HRScreens.id(reply["current"]) ?? "regular"
            let others = ([Choice(id: "regular", title: "my regular work")] + jobs).filter { $0.id != current }
            return .choose(words, [KioskChoice(label: "Clock out", kind: "Out", job: nil)]
                + others.map { KioskChoice(label: "Change to \($0.title)", kind: "Switch", job: $0.id) })
        }
        return .choose(words, [KioskChoice(label: "My regular work", kind: "In", job: "regular")]
            + jobs.map { KioskChoice(label: $0.title, kind: "In", job: $0.id) })
    }

    /// A punch kept on a shared phone or iPad while it has no connection. The app keeps these in the device's Keychain
    /// and erases each one once the server has answered for it.
    public struct KeptPunch: Sendable, Equatable, Codable, Identifiable {
        public var ref: String
        public var clock: String
        public var at: Date
        public var kind: String
        public var who: Visitor
        public var id: String { ref }

        public init(ref: String = UUID().uuidString.lowercased(), clock: String, at: Date, kind: String, who: Visitor) {
            self.ref = ref
            self.clock = clock
            self.at = at
            self.kind = kind
            self.who = who
        }
    }

    /// kiosk_sync's arguments: the kiosk's own time goes with them, so a clock that is wrong is corrected.
    public static func syncArgs(clock: String, key: String, now: Date, punches: [KeptPunch]) -> JSONValue? {
        let k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let mine = punches.filter { $0.clock == clock }.prefix(500)
        guard !k.isEmpty, !mine.isEmpty else { return nil }
        return .object(["p_clock": .string(clock), "p_key": .string(k), "p_sent_at": .string(SafetyScreens.timestamp(now)),
                        "p_punches": .array(mine.map { p -> JSONValue in
                            var row = p.who.fields
                            row["ref"] = .string(p.ref)
                            row["at"] = .string(SafetyScreens.timestamp(p.at))
                            row["kind"] = .string(p.kind)
                            row["job"] = .string("regular")
                            return .object(row)
                        })])
    }

    /// What the server answered: the kept punches it is finished with, and what to say.
    public static func synced(_ reply: JSONValue) -> (answered: Set<String>, ok: Bool, words: String?) {
        if let refused = HRScreens.refusal(reply) { return ([], false, refused) }
        let results = rows(reply["results"])
        let answered = Set(results.compactMap { HRScreens.text($0["ref"]) })
        let refused = results.filter { $0["taken"]?.bool != true }
        let taken = results.count - refused.count
        guard !results.isEmpty else { return (answered, true, nil) }
        var words = "\(HRScreens.count(taken, "kept punch", "kept punches")) sent."
        if let first = refused.first {
            words += " \(refused.count) could not be taken: \(HRScreens.text(first["reason"]) ?? "") Tell HR."
        }
        return (answered, refused.isEmpty, words)
    }

    /// What the kiosk offers while it has no connection and can't tell whether someone is in or out.
    public static let offlineChoices = [KioskChoice(label: "Clock in", kind: "In", job: nil), KioskChoice(label: "Clock out", kind: "Out", job: nil)]

    public static func keptWords(_ n: Int) -> String? {
        n == 0 ? nil : "\(HRScreens.count(n, "punch", "punches")) kept on this device, sent when the connection is back."
    }
}
