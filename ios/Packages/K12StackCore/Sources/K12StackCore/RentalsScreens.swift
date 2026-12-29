import Foundation

// The Facility Rental Stack's screens on the phone (0283): the website's Overview, Requests, Calendar, Payments,
// Organizations, Venues and Blackouts for district staff, and Book a venue and My bookings for a person signed in for a
// rental group. Each screen reads one server function (rentals_app_overview, rentals_app_requests, rentals_app_calendar,
// rentals_app_payments, rentals_app_organizations, rentals_app_venues, rentals_app_blackouts, rentals_app_book,
// rentals_app_my_bookings) that returns only what the same person sees on the website. Changes go through the website's
// own functions (approve_reservation, deny_reservation, waive_rental_fee, record_rental_payment, verify_rental_org,
// save_venue, save_blackout, rental_quote, request_reservation, cancel_reservation), which check again who may.
// A payment recorded here is money coming in. Nothing here sends money out. This file only reads the server's answers,
// puts them in words and builds the arguments.

public enum RentalsScreens {
    /// The website's booking lists, in its order.
    public static let statuses = ["Requested", "Approved", "Denied", "Cancelled", "All"]
    public static let rateClasses = ["Nonprofit", "Commercial", "District partner"]
    public static let orgStatuses = ["Verified", "Pending", "Suspended"]
    public static let methods = ["Check", "ACH", "Card (processor)", "Cash", "Purchase order"]
    public static let kinds = ["Gym", "Cafeteria", "Auditorium", "Field", "Classroom", "Library"]
    public struct RepeatChoice: Sendable, Equatable, Hashable {
        public var value: String
        public var label: String
    }

    public static let repeats = [
        RepeatChoice(value: "once", label: "Once"), RepeatChoice(value: "weekly", label: "Weekly"),
        RepeatChoice(value: "biweekly", label: "Every two weeks"), RepeatChoice(value: "monthly", label: "Monthly"),
    ]
    /// The waiver rule the website cites (Tex. Const. art. III, sec. 52 bars gifts of public property).
    public static let waiverRule = "Directors waive fees, and only with a stated public purpose (Tex. Const. art. III, sec. 52). The deposit can't be waived."
    public static let paymentNote = "Card payments go through the district's processor. Card numbers are never kept here; record the processor's receipt number."
    public static let policyNote = "Community use under GKD (LOCAL): district use first, insurance verified, published rates by rate class."

    // MARK: Shared pieces

    /// A booking's time, put in words by the server in the district's own time zone.
    public struct Slot: Sendable, Equatable, Hashable {
        public var starts: Date?
        public var ends: Date?
        /// The district's own day, 2026-12-22.
        public var day: String
        /// "Tuesday, December 22".
        public var dayWords: String
        /// "6:00 PM".
        public var time: String
        /// "Tue, Dec 22, 6:00 PM to 8:00 PM".
        public var when: String
        public var hours: Double

        public init(json: JSONValue?) {
            starts = GameTickets.date(json?["starts"]?.string)
            ends = GameTickets.date(json?["ends"]?.string)
            day = json?["day"]?.string ?? ""
            dayWords = json?["day_words"]?.string ?? ""
            time = json?["time"]?.string ?? ""
            when = json?["when"]?.string ?? ""
            hours = json?["hours"]?.number ?? 0
        }
    }

    /// The checks approve_reservation runs on a waiting request, read before anyone decides.
    public struct Checks: Sendable, Equatable, Hashable {
        public var verified: Bool
        public var insured: Bool
        /// The date's own problem (a blackout, a booking already there, over capacity), or nil when the date is clear.
        public var problem: String?

        public init?(json: JSONValue?) {
            guard let json, json.object != nil else { return nil }
            verified = json["verified"]?.bool ?? false
            insured = json["insured"]?.bool ?? false
            problem = RentalsScreens.filled(json["problem"]?.string)
        }

        public var pass: Bool { verified && insured && problem == nil }
    }

    /// One booking as Requests, Overview and Payments show it.
    public struct Request: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var event: String
        public var description: String?
        public var org: String
        public var orgName: String
        public var orgStatus: String
        public var rateClass: String
        public var insuranceExpires: String?
        public var venue: String
        public var venueName: String
        public var campus: String
        public var capacity: Int
        public var attendance: Int
        public var layout: String
        public var series: Bool
        public var slot: Slot
        public var total: Double
        public var deposit: Double
        public var rent: Double
        public var custodial: Double
        public var waived: Double
        public var waiverReason: String?
        public var maxWaive: Double
        public var balance: Double
        public var paid: Double
        public var status: String
        public var statusReason: String?
        /// The last email to the renter about it, or why none went (0804).
        public var toldWords: String?
        public var past: Bool
        public var checks: Checks?

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            event = json["event"]?.string ?? "Booking"
            description = RentalsScreens.filled(json["description"]?.string)
            org = json["org"]?.text ?? ""
            orgName = RentalsScreens.plain(json["org_name"]?.string ?? "")
            orgStatus = json["org_status"]?.string ?? ""
            rateClass = json["rate_class"]?.string ?? ""
            insuranceExpires = RentalsScreens.filled(json["insurance_expires"]?.string)
            venue = json["venue"]?.text ?? ""
            venueName = json["venue_name"]?.string ?? ""
            campus = RentalsScreens.plain(json["campus"]?.string ?? "")
            capacity = Int(json["capacity"]?.number ?? 0)
            attendance = Int(json["attendance"]?.number ?? 0)
            layout = json["layout"]?.string ?? "As is"
            series = json["series"]?.bool ?? false
            slot = Slot(json: json["slot"])
            total = json["total"]?.number ?? 0
            deposit = json["deposit"]?.number ?? 0
            rent = json["rent"]?.number ?? 0
            custodial = json["custodial"]?.number ?? 0
            waived = json["waived"]?.number ?? 0
            waiverReason = RentalsScreens.filled(json["waiver_reason"]?.string)
            maxWaive = json["max_waive"]?.number ?? 0
            balance = json["balance"]?.number ?? 0
            paid = json["paid"]?.number ?? 0
            status = json["status"]?.string ?? "Requested"
            statusReason = RentalsScreens.filled(json["status_reason"]?.string)
            toldWords = RentalsScreens.filled(json["told"]?["words"]?.string)
            past = json["past"]?.bool ?? false
            checks = Checks(json: json["checks"])
        }

        static func list(_ json: JSONValue?) -> [Request] {
            (json?.array ?? []).compactMap { Request(json: $0) }
        }

        /// "Main gym, Riverbend Elementary".
        public var placeWords: String { RentalsScreens.place(venueName, campus) }

        /// "30 people · As is".
        public var sizeWords: String { "\(RentalsScreens.count(attendance, "person", "people")) · \(layout)" }

        /// What it costs after any waiver: "$320.00", or "$350.00, $250.00 waived".
        public var totalWords: String {
            waived > 0 ? "\(RentalsScreens.money(total)), \(RentalsScreens.money(waived)) waived" : RentalsScreens.money(total)
        }

        /// What is next and who has it, in plain words.
        public var nextWords: String {
            switch status {
            case "Requested":
                if let checks, !checks.pass {
                    return "Waiting on Facility Rentals. A check below stops approval until it is fixed."
                }
                return "Waiting on Facility Rentals to approve or deny it. The renter is told either way."
            case "Approved":
                if past { return "The event has passed. Facility Rentals closes it out on the close-out list." }
                if balance > 0 {
                    return "Approved. The renter owes \(RentalsScreens.money(balance)); Facility Rentals records payments as they come in."
                }
                return "Approved and paid. Maintenance has the setup work order."
            case "Denied": return "Denied. The renter sees the reason."
            case "Cancelled": return "Cancelled. Its setup work was stopped."
            case "Completed": return "Closed out after the event."
            default: return status
            }
        }

        /// Whether a waiver can still be recorded: an approved booking with fees beyond the deposit.
        public var mayWaive: Bool { status == "Approved" && maxWaive > 0 && !past }

        /// The decision card: what approval checks, from the server's own reading.
        public func card() -> CheckCard {
            var lines = [
                CheckLine(label: "Renter", value: orgName),
                CheckLine(label: "Where", value: placeWords),
                CheckLine(label: "When", value: slot.when),
                CheckLine(label: "Size", value: "\(sizeWords), room for \(capacity)"),
                CheckLine(label: "Total", value: totalWords),
            ]
            if series { lines.append(CheckLine(label: "Series", value: "One date of a repeating request")) }
            var reasons: [CheckReason] = []
            if let checks {
                reasons.append(CheckReason(
                    name: "Organization verified", ok: checks.verified,
                    text: checks.verified ? "\(orgName) is verified as \(rateClass)." : "\(orgName) is \(orgStatus.lowercased()), not verified yet.",
                    fix: checks.verified ? nil : "Verify the organization's insurance and rate class on Organizations first."))
                let through = insuranceExpires.map { PlainDay.words($0) } ?? "no date on file"
                reasons.append(CheckReason(
                    name: "Insurance covers the event", ok: checks.insured,
                    text: checks.insured ? "Insured through \(through)." : "Insurance on file runs through \(through), before the event ends.",
                    fix: checks.insured ? nil : "Ask the renter for a current certificate, then update it on Organizations (GKD (LOCAL))."))
                reasons.append(CheckReason(
                    name: "The date is clear", ok: checks.problem == nil,
                    text: checks.problem ?? "No blackout or other approved booking at that time, and within the room's capacity.",
                    fix: checks.problem == nil ? nil : "Deny it with a reason, or ask the renter for another date."))
            }
            let ready = checks?.pass ?? true
            let tone = ready ? "ok" : "bad"
            let verdict = ready ? "The checks pass" : "A check stops approval"
            let summary = ready
                ? "Approving sends the setup work order to Maintenance."
                : "It can't be approved as it is. Deny it with a reason the renter will read, or hold it."
            return CheckCard(title: event, lines: lines, verdict: verdict, tone: tone, summary: summary, reasons: reasons)
        }

        /// Approve, hold or deny, for a person on the approver list. Nil when they can't decide it.
        public func decision(canDecide: Bool) -> Decision? {
            guard canDecide, status == "Requested" else { return nil }
            let ready = checks?.pass ?? true
            let options = [
                Decision.Option(choice: .approve, label: "Approve",
                                effect: "Approves it. Maintenance gets the setup work order, and the renter is told.",
                                call: .approve_reservation),
                Decision.Option(choice: .hold, label: "Hold",
                                effect: "Leaves it waiting. Nothing changes and the renter is not told.", call: nil),
                Decision.Option(choice: .decline, label: "Deny",
                                effect: "Denies it with your reason. The renter reads the reason.", needsReason: true,
                                call: .deny_reservation),
            ]
            return Decision(options: options, recommended: ready ? .approve : .hold,
                            note: ready ? nil : "The server runs every check again and refuses approval while one fails.")
        }
    }

    // MARK: Overview

    public struct Revenue: Sendable, Equatable, Identifiable {
        public var venue: String
        public var campus: String
        public var month: String
        public var monthWords: String
        public var bookings: Int
        public var hours: Double
        public var billed: Double
        public var id: String { "\(venue)|\(campus)|\(month)" }
    }

    public struct Overview: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var waiting: Int
        public var upcoming: Int
        /// Events that are over and not closed out yet (0373).
        public var toClose: Int
        public var billed: Double
        public var balanceDue: Double
        public var owing: Int
        public var waived: Double
        public var orgsPending: Int
        public var canDecide: Bool
        public var next: [Request]
        public var revenue: [Revenue]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            waiting = Int(json["waiting"]?.number ?? 0)
            upcoming = Int(json["upcoming"]?.number ?? 0)
            toClose = Int(json["to_close"]?.number ?? 0)
            billed = json["billed"]?.number ?? 0
            balanceDue = json["balance_due"]?.number ?? 0
            owing = Int(json["owing"]?.number ?? 0)
            waived = json["waived"]?.number ?? 0
            orgsPending = Int(json["orgs_pending"]?.number ?? 0)
            canDecide = json["can_decide"]?.bool ?? false
            next = Request.list(json["next"])
            revenue = (json["revenue"]?.array ?? []).compactMap { row in
                guard let venue = row["venue"]?.string else { return nil }
                return Revenue(venue: venue, campus: RentalsScreens.plain(row["campus"]?.string ?? ""),
                               month: row["month"]?.string ?? "", monthWords: row["month_words"]?.string ?? "",
                               bookings: Int(row["bookings"]?.number ?? 0), hours: row["hours"]?.number ?? 0,
                               billed: row["billed"]?.number ?? 0)
            }
        }

        /// The one line at the top: what needs a person first.
        public var headline: String {
            if waiting > 0 {
                let who = canDecide ? "you" : "Facility Rentals"
                return "\(RentalsScreens.count(waiting, "request waits", "requests wait")) for a decision by \(who)."
            }
            if orgsPending > 0 {
                return "\(RentalsScreens.count(orgsPending, "organization waits", "organizations wait")) to be verified."
            }
            if owing > 0 { return "Nothing waits for a decision. \(RentalsScreens.count(owing, "booking still owes", "bookings still owe")) money." }
            return "Nothing waits for a decision."
        }
    }

    // MARK: Requests

    public struct OrgChoice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var status: String
        public var rateClass: String
        public var label: String { "\(name) (\(status))" }
    }

    public struct VenueChoice: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var campus: String
        public var kind: String
        public var capacity: Int
        /// "Main gym, Riverbend Elementary · up to 300".
        public var label: String { "\(RentalsScreens.place(name, campus)) · up to \(capacity)" }
    }

    public struct Requests: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var status: String
        public var staff: Bool
        public var canDecide: Bool
        public var canWaive: Bool
        public var canBook: Bool
        public var counts: [String: Int]
        public var requests: [Request]
        public var orgs: [OrgChoice]
        public var venues: [VenueChoice]
        public var layouts: [String]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            status = json["status"]?.string ?? "Requested"
            staff = json["staff"]?.bool ?? false
            canDecide = json["can_decide"]?.bool ?? false
            canWaive = json["can_waive"]?.bool ?? false
            canBook = json["can_book"]?.bool ?? false
            var counts: [String: Int] = [:]
            for (key, value) in json["counts"]?.object ?? [:] { counts[key] = Int(value.number ?? 0) }
            self.counts = counts
            requests = Request.list(json["requests"])
            orgs = (json["orgs"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return OrgChoice(id: id, name: RentalsScreens.plain(row["name"]?.string ?? ""),
                                 status: row["status"]?.string ?? "", rateClass: row["rate_class"]?.string ?? "")
            }
            venues = RentalsScreens.venueChoices(json["venues"])
            let found = (json["layouts"]?.array ?? []).compactMap(\.string)
            layouts = found.isEmpty ? RentalsScreens.layouts : found
        }

        /// "Requested (5)", for the list picker.
        public func label(_ status: String) -> String {
            if status == "All" { return "All (\(counts.values.reduce(0, +)))" }
            return "\(status) (\(counts[status] ?? 0))"
        }

        /// What the empty list says.
        public var emptyWords: String {
            switch status {
            case "Requested": return "Nothing waits for a decision."
            case "All": return "No bookings yet."
            default: return "No \(status.lowercased()) bookings."
            }
        }
    }

    public static let layouts = ["As is", "Banquet", "Theater", "Classroom", "Reception", "Boardroom"]

    static func venueChoices(_ json: JSONValue?) -> [VenueChoice] {
        (json?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            return VenueChoice(id: id, name: row["name"]?.string ?? "", campus: RentalsScreens.plain(row["campus"]?.string ?? ""),
                               kind: row["kind"]?.string ?? "", capacity: Int(row["capacity"]?.number ?? 0))
        }
    }

    public static func requestsArgs(_ status: String) -> JSONValue {
        .object(["p_status": .string(statuses.contains(status) ? status : "Requested")])
    }

    public static func idArgs(_ id: String) -> JSONValue {
        .object(["p_id": .string(id)])
    }

    /// deny_reservation's arguments, or nil until there is a reason the renter can read.
    public static func denyArgs(_ id: String, reason: String) -> JSONValue? {
        guard let why = filled(reason) else { return nil }
        return .object(["p_id": .string(id), "p_reason": .string(why)])
    }

    /// waive_rental_fee's arguments, or nil until the amount is within the fees and a public purpose is given.
    public static func waiveArgs(_ request: Request, amount: String, purpose: String) -> JSONValue? {
        guard let value = number(amount), value > 0, value <= request.maxWaive + 0.005, let why = filled(purpose) else { return nil }
        return .object(["p_id": .string(request.id), "p_amount": .number(value), "p_public_purpose": .string(why)])
    }

    /// What is missing from a waiver, in a sentence, or nil when it is ready.
    public static func waiveProblem(_ request: Request, amount: String, purpose: String) -> String? {
        guard let value = number(amount), value > 0 else { return "Enter an amount more than $0." }
        if value > request.maxWaive + 0.005 {
            return "A waiver can cover up to \(money(request.maxWaive)). The deposit can't be waived."
        }
        if filled(purpose) == nil { return "Write the public purpose the waiver serves." }
        return nil
    }

    // MARK: Booking (staff on Requests, the renter on Book a venue)

    public struct BookingDraft: Sendable, Equatable {
        public var org: String = ""
        public var venue: String = ""
        public var event: String = ""
        public var attendance: String = "30"
        public var starts: Date
        public var hours: Int = 2
        public var layout: String = "As is"
        public var repeating: String = "once"
        public var times: Int = 1

        /// The first date the form offers: two days ahead for staff, past the notice period for a renter, at 6 PM.
        public init(staff: Bool, noticeDays: Int = 7, now: Date = Date(), calendar: Calendar = .current) {
            let ahead = staff ? 2 : max(noticeDays, 0) + 1
            let day = calendar.date(byAdding: .day, value: ahead, to: calendar.startOfDay(for: now)) ?? now
            starts = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day) ?? day
        }

        public var ends: Date { starts.addingTimeInterval(Double(hours) * 3600) }

        /// request_reservation's arguments, or nil until the form is complete. Staff name the organization.
        public func args(staff: Bool) -> JSONValue? {
            guard !venue.isEmpty, let name = RentalsScreens.filled(event), let people = Int(attendance.trimmingCharacters(in: .whitespaces)),
                  people > 0, hours >= 1, hours <= 16, times >= 1, times <= 52 else { return nil }
            if staff && org.isEmpty { return nil }
            var out: [String: JSONValue] = [
                "p_venue": .string(venue), "p_event_name": .string(name),
                "p_starts": .string(GameTickets.iso(starts)), "p_ends": .string(GameTickets.iso(ends)),
                "p_attendance": .number(Double(people)), "p_layout": .string(layout),
                "p_repeat": .string(repeating), "p_count": .number(Double(repeating == "once" ? 1 : times)),
            ]
            if staff { out["p_org"] = .string(org) }
            return .object(out)
        }

        /// What the form still needs, in a sentence, or nil when it is ready.
        public func problem(staff: Bool) -> String? {
            if staff && org.isEmpty { return "Choose the organization the booking is for." }
            if venue.isEmpty { return "Choose a venue." }
            if RentalsScreens.filled(event) == nil { return "Name the event." }
            guard let people = Int(attendance.trimmingCharacters(in: .whitespaces)), people > 0 else {
                return "Say how many people are expected."
            }
            return nil
        }
    }

    /// rental_quote's arguments: the venue, the group and the time, as the website sends them.
    public static func quoteArgs(venue: String, org: String, starts: Date, hours: Int) -> JSONValue? {
        guard !venue.isEmpty, !org.isEmpty, hours >= 1 else { return nil }
        let ends = starts.addingTimeInterval(Double(hours) * 3600)
        return .object(["p_venue": .string(venue), "p_org": .string(org),
                        "p_during": .string("[\(GameTickets.iso(starts)),\(GameTickets.iso(ends)))")])
    }

    public struct QuoteRow: Sendable, Equatable, Hashable {
        public var label: String
        public var amount: Double
    }

    public struct Quote: Sendable, Equatable {
        public var rows: [QuoteRow]
        public var hours: Double
        public var hourly: Double
        public var rateClass: String
        public var total: Double

        public init(json: JSONValue) {
            rows = [("Rent", "rent"), ("Equipment", "equipment"), ("Layout", "layout"), ("Custodial", "custodial"), ("Deposit", "deposit")]
                .map { QuoteRow(label: $0.0, amount: json[$0.1]?.number ?? 0) }
            hours = json["hours"]?.number ?? 0
            hourly = json["hourly"]?.number ?? 0
            rateClass = json["rate_class"]?.string ?? ""
            total = json["total"]?.number ?? 0
        }

        /// "2 hours at $50.00 an hour (Nonprofit)".
        public var basisWords: String {
            let h = hours.rounded() == hours ? "\(Int(hours))" : String(format: "%.1f", hours)
            return "\(h) \(hours == 1 ? "hour" : "hours") at \(RentalsScreens.money(hourly)) an hour (\(rateClass))"
        }
    }

    /// One date of what request_reservation did.
    public struct BookedDate: Sendable, Equatable, Identifiable {
        public var starts: Date?
        public var created: Bool
        public var id: String
        public var total: Double?
        public var reason: String?
    }

    /// request_reservation's answer: each date, booked or not and why.
    public static func booked(_ json: JSONValue) -> (allowed: Bool, reason: String?, dates: [BookedDate]) {
        let dates: [BookedDate] = (json["dates"]?.array ?? []).enumerated().map { index, row in
            BookedDate(starts: GameTickets.date(row["starts"]?.string), created: row["created"]?.bool ?? false,
                       id: row["id"]?.text ?? "date-\(index)", total: row["total"]?.number ?? Double(row["total"]?.string ?? ""),
                       reason: filled(row["reason"]?.string))
        }
        return (json["allowed"]?.bool ?? false, json["reason"]?.string, dates)
    }

    /// "2 dates requested. 1 could not be booked." The answer the form ends on.
    public static func bookedWords(_ dates: [BookedDate]) -> String {
        let made = dates.filter(\.created).count
        let missed = dates.count - made
        var words = made == 0 ? "Nothing was requested." : "\(count(made, "date", "dates")) requested."
        if missed > 0 { words += " \(count(missed, "date", "dates")) could not be booked; the reasons are below." }
        if made > 0 { words += " Facility Rentals confirms insurance and rate class before approving." }
        return words
    }

    // MARK: Calendar

    public struct CalendarItem: Sendable, Equatable, Identifiable {
        public var kind: String
        public var id: String
        public var title: String
        public var orgName: String
        public var place: String
        public var status: String
        public var slot: Slot
        public var throughWords: String?
        public var isBlackout: Bool { kind == "blackout" }

        /// "6:00 PM", or "All day" for a blackout.
        public var timeWords: String { isBlackout ? "All day" : slot.time }

        /// The line under the title.
        public var detailWords: String {
            if isBlackout {
                if let throughWords, throughWords != slot.dayWords { return "\(place), through \(throughWords)" }
                return place
            }
            return "\(place) · \(orgName)"
        }
    }

    public struct CalendarDay: Sendable, Equatable, Identifiable {
        public var day: String
        public var words: String
        public var items: [CalendarItem]
        public var id: String { day }
    }

    public struct Agenda: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var days: [CalendarDay]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            let items: [CalendarItem] = (json["items"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text, let kind = row["kind"]?.string else { return nil }
                let blackout = kind == "blackout"
                let place = blackout
                    ? RentalsScreens.plain(row["where"]?.string ?? "District-wide")
                    : RentalsScreens.place(row["venue_name"]?.string ?? "", RentalsScreens.plain(row["campus"]?.string ?? ""))
                return CalendarItem(kind: kind, id: id, title: row["title"]?.string ?? "", orgName: RentalsScreens.plain(row["org_name"]?.string ?? ""),
                                    place: place, status: row["status"]?.string ?? "", slot: Slot(json: row["slot"]),
                                    throughWords: RentalsScreens.filled(row["through_words"]?.string))
            }
            days = RentalsScreens.byDay(items)
        }
    }

    /// The items grouped by the district's own day, in the order the server sent them (blackouts first in a day).
    public static func byDay(_ items: [CalendarItem]) -> [CalendarDay] {
        var order: [String] = []
        var groups: [String: [CalendarItem]] = [:]
        var words: [String: String] = [:]
        for item in items {
            let day = item.slot.day
            if groups[day] == nil {
                order.append(day)
                words[day] = item.slot.dayWords
            }
            groups[day, default: []].append(item)
        }
        return order.map { CalendarDay(day: $0, words: words[$0] ?? $0, items: groups[$0] ?? []) }
    }

    // MARK: Payments

    public struct Payment: Sendable, Equatable, Identifiable {
        public var id: String
        public var reservation: String
        public var event: String
        public var orgName: String
        public var amount: Double
        public var method: String
        public var reference: String?
        public var receivedWords: String
    }

    public struct Payments: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canRecord: Bool
        public var methods: [String]
        public var due: [Request]
        public var received: [Payment]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            canRecord = json["can_record"]?.bool ?? false
            let found = (json["methods"]?.array ?? []).compactMap(\.string)
            methods = found.isEmpty ? RentalsScreens.methods : found
            due = Request.list(json["due"])
            received = (json["received"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Payment(id: id, reservation: row["reservation"]?.text ?? "", event: row["event"]?.string ?? "",
                               orgName: RentalsScreens.plain(row["org_name"]?.string ?? ""), amount: row["amount"]?.number ?? 0,
                               method: row["method"]?.string ?? "", reference: RentalsScreens.filled(row["reference"]?.string),
                               receivedWords: row["received_words"]?.string ?? "")
            }
        }

        public var dueTotal: Double { due.reduce(0) { $0 + $1.balance } }
    }

    /// A reference that looks like a card number: the server refuses it, so the phone says so first.
    public static func looksLikeCard(_ reference: String) -> Bool {
        reference.range(of: #"\d{13,19}"#, options: .regularExpression) != nil
    }

    /// record_rental_payment's arguments, or nil until the amount and method are right.
    public static func paymentArgs(_ id: String, amount: String, method: String, reference: String) -> JSONValue? {
        guard let value = number(amount), value > 0, methods.contains(method), !looksLikeCard(reference) else { return nil }
        var out: [String: JSONValue] = ["p_id": .string(id), "p_amount": .number(value), "p_method": .string(method)]
        if let ref = filled(reference) { out["p_reference"] = .string(ref) }
        return .object(out)
    }

    public static func paymentProblem(amount: String, reference: String) -> String? {
        guard let value = number(amount), value > 0 else { return "Enter the amount received." }
        if looksLikeCard(reference) { return "That looks like a card number. Record the processor's receipt number instead." }
        return nil
    }

    // MARK: Organizations

    public struct Org: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var status: String
        public var rateClass: String
        public var insuranceExpires: String?
        public var note: String?
        public var bookings: Int
        public var waiting: Int
        public var nextEvent: String?
    }

    public struct Orgs: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canVerify: Bool
        public var today: String
        public var orgs: [Org]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            canVerify = json["can_verify"]?.bool ?? false
            today = json["today"]?.string ?? ""
            orgs = (json["orgs"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Org(id: id, name: RentalsScreens.plain(row["name"]?.string ?? ""), status: row["status"]?.string ?? "Pending",
                           rateClass: row["rate_class"]?.string ?? "Nonprofit",
                           insuranceExpires: RentalsScreens.filled(row["insurance_expires"]?.string),
                           note: RentalsScreens.filled(row["note"]?.string), bookings: Int(row["bookings"]?.number ?? 0),
                           waiting: Int(row["waiting"]?.number ?? 0), nextEvent: RentalsScreens.filled(row["next_event"]?.string))
            }
        }

        /// Pending first (they hold up bookings), then the rest by name.
        public var needsFirst: [Org] {
            orgs.enumerated().sorted { a, b in
                let pa = a.element.status == "Pending", pb = b.element.status == "Pending"
                if pa != pb { return pa }
                return a.offset < b.offset
            }.map(\.element)
        }
    }

    /// "ok", "warn" (expires within 60 days, as the website warns) or "bad" (none, or expired), and the words.
    public static func insurance(_ expires: String?, today: String) -> (tone: String, words: String) {
        guard let expires, expires.count >= 10 else { return ("bad", "No insurance on file") }
        let day = String(expires.prefix(10))
        if !today.isEmpty, day < today { return ("bad", "Insurance expired \(PlainDay.words(day))") }
        if let soon = shifted(today, days: 60), day < soon { return ("warn", "Insurance to \(PlainDay.words(day))") }
        return ("ok", "Insured through \(PlainDay.words(day))")
    }

    /// verify_rental_org's arguments. A verified organization needs a certificate that is current.
    public static func verifyArgs(org: String, rateClass: String, expires: Date, status: String, calendar: Calendar = .current) -> JSONValue? {
        guard !org.isEmpty, rateClasses.contains(rateClass), orgStatuses.contains(status) else { return nil }
        return .object(["p_org": .string(org), "p_rate_class": .string(rateClass),
                        "p_insurance_expires": .string(dayText(expires, calendar)), "p_status": .string(status)])
    }

    public static func verifyProblem(expires: Date, status: String, now: Date = Date(), calendar: Calendar = .current) -> String? {
        if status == "Verified", calendar.startOfDay(for: expires) < calendar.startOfDay(for: now) {
            return "A verified organization needs a current certificate of insurance."
        }
        return nil
    }

    // MARK: Venues

    public struct Campus: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var name: String
        public var id: String { key }
    }

    public struct Venue: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var kind: String
        public var capacity: Int
        public var rates: [String: Double]
        public var deposit: Double
        public var custodialRate: Double
        public var hvacZone: String?
        public var active: Bool
        public var campus: String
        public var campusKey: String
        public var upcoming: Int

        public func rate(_ rateClass: String) -> Double { rates[rateClass] ?? 0 }

        /// "Nonprofit $50.00, Commercial $120.00, District partner $0.00 an hour".
        public var ratesWords: String {
            RentalsScreens.rateClasses.map { "\($0) \(RentalsScreens.money(rate($0)))" }.joined(separator: ", ") + " an hour"
        }
    }

    public struct Venues: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canSave: Bool
        public var kinds: [String]
        public var campuses: [Campus]
        public var venues: [Venue]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            canSave = json["can_save"]?.bool ?? false
            let found = (json["kinds"]?.array ?? []).compactMap(\.string)
            kinds = found.isEmpty ? RentalsScreens.kinds : found
            campuses = RentalsScreens.campuses(json["campuses"])
            venues = (json["venues"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                var rates: [String: Double] = [:]
                for (key, value) in row["rates"]?.object ?? [:] { rates[key] = value.number ?? Double(value.string ?? "") ?? 0 }
                return Venue(id: id, name: row["name"]?.string ?? "", kind: row["kind"]?.string ?? "",
                             capacity: Int(row["capacity"]?.number ?? 0), rates: rates, deposit: row["deposit"]?.number ?? 0,
                             custodialRate: row["custodial_rate"]?.number ?? 0, hvacZone: RentalsScreens.filled(row["hvac_zone"]?.string),
                             active: row["active"]?.bool ?? true, campus: RentalsScreens.plain(row["campus"]?.string ?? ""),
                             campusKey: row["campus_key"]?.string ?? "", upcoming: Int(row["upcoming"]?.number ?? 0))
            }
        }

        /// The venues grouped by campus, in the server's order.
        public var byCampus: [VenueGroup] {
            var order: [String] = []
            var groups: [String: [Venue]] = [:]
            for venue in venues {
                if groups[venue.campus] == nil { order.append(venue.campus) }
                groups[venue.campus, default: []].append(venue)
            }
            return order.map { VenueGroup(campus: $0, venues: groups[$0] ?? []) }
        }
    }

    public struct VenueGroup: Sendable, Equatable, Identifiable {
        public var campus: String
        public var venues: [Venue]
        public var id: String { campus }
    }

    static func campuses(_ json: JSONValue?) -> [Campus] {
        (json?.array ?? []).compactMap { row in
            guard let key = row["key"]?.string, !key.isEmpty else { return nil }
            return Campus(key: key, name: RentalsScreens.plain(row["name"]?.string ?? key))
        }
    }

    /// The Add venue form. Changing a venue keeps its campus and name, since save_venue finds it by them.
    public struct VenueDraft: Sendable, Equatable, Identifiable {
        public var isNew: Bool
        public var campusKey: String = ""
        public var name: String = ""
        public var kind: String = "Gym"
        public var capacity: String = ""
        public var nonprofit: String = "50"
        public var commercial: String = "120"
        public var partner: String = "0"
        public var deposit: String = "100"
        public var custodial: String = "40"
        public var hvacZone: String = ""
        public var active: Bool = true
        public var id: String { isNew ? "new" : "\(campusKey)|\(name)" }

        public init() { isNew = true }

        public init(venue: Venue) {
            isNew = false
            campusKey = venue.campusKey
            name = venue.name
            kind = venue.kind
            capacity = "\(venue.capacity)"
            nonprofit = RentalsScreens.amountText(venue.rate("Nonprofit"))
            commercial = RentalsScreens.amountText(venue.rate("Commercial"))
            partner = RentalsScreens.amountText(venue.rate("District partner"))
            deposit = RentalsScreens.amountText(venue.deposit)
            custodial = RentalsScreens.amountText(venue.custodialRate)
            hvacZone = venue.hvacZone ?? ""
            active = venue.active
        }

        /// save_venue's arguments, or nil until the campus, name, capacity and every rate are given.
        public func args() -> JSONValue? {
            guard !campusKey.isEmpty, let title = RentalsScreens.filled(name),
                  let cap = Int(capacity.trimmingCharacters(in: .whitespaces)), cap > 0,
                  let np = RentalsScreens.number(nonprofit), let cm = RentalsScreens.number(commercial),
                  let dp = RentalsScreens.number(partner), let dep = RentalsScreens.number(deposit),
                  let cu = RentalsScreens.number(custodial), np >= 0, cm >= 0, dp >= 0, dep >= 0, cu >= 0 else { return nil }
            var out: [String: JSONValue] = [
                "p_location_key": .string(campusKey), "p_name": .string(title), "p_kind": .string(kind),
                "p_capacity": .number(Double(cap)),
                "p_rates": .object(["Nonprofit": .number(np), "Commercial": .number(cm), "District partner": .number(dp)]),
                "p_deposit": .number(dep), "p_custodial_rate": .number(cu), "p_active": .bool(active),
            ]
            if let zone = RentalsScreens.filled(hvacZone) { out["p_hvac_zone"] = .string(zone) }
            return .object(out)
        }

        public var problem: String? {
            if campusKey.isEmpty { return "Choose the campus." }
            if RentalsScreens.filled(name) == nil { return "Name the venue, such as Main gym." }
            guard let cap = Int(capacity.trimmingCharacters(in: .whitespaces)), cap > 0 else { return "Say how many people it holds." }
            if args() == nil { return "Every rate, the deposit and the custodial rate need a number, 0 or more." }
            return nil
        }
    }

    // MARK: Blackouts

    public struct Blackout: Sendable, Equatable, Identifiable {
        public var id: String
        public var reason: String
        public var place: String
        public var fromWords: String
        public var throughWords: String
        public var past: Bool
        public var blocked: Int
        /// For changing it (0783): its days on the district's own calendar, its campus, and whether it is for one venue only.
        public var firstDay: String = ""
        public var lastDay: String = ""
        public var campusKey: String = ""
        public var oneVenue: Bool = false

        /// "Thu, Dec 24, 2026", or "Thu, Dec 24, 2026 through Sat, Dec 26, 2026".
        public var datesWords: String { fromWords == throughWords ? fromWords : "\(fromWords) through \(throughWords)" }
    }

    public struct Blackouts: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canSave: Bool
        public var campuses: [Campus]
        public var blackouts: [Blackout]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            canSave = json["can_save"]?.bool ?? false
            campuses = RentalsScreens.campuses(json["campuses"])
            blackouts = (json["blackouts"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Blackout(id: id, reason: row["reason"]?.string ?? "", place: RentalsScreens.plain(row["where"]?.string ?? "District-wide"),
                                fromWords: row["from_words"]?.string ?? "", throughWords: row["through_words"]?.string ?? "",
                                past: row["past"]?.bool ?? false, blocked: Int(row["blocked"]?.number ?? 0),
                                firstDay: row["first_day"]?.string ?? "", lastDay: row["last_day"]?.string ?? "",
                                campusKey: row["campus"]?.string ?? "", oneVenue: row["one_venue"]?.bool ?? false)
            }
        }

        public var upcoming: [Blackout] { blackouts.filter { !$0.past } }
        public var earlier: [Blackout] { blackouts.filter(\.past).reversed() }
    }

    /// Change a blackout: whole days on the district's own calendar. One for a single venue stays with that venue.
    public static func blackoutForm(_ b: Blackout, campuses: [Campus]) -> HRScreens.Form {
        var fields: [SafetyScreens.Field] = [
            SafetyScreens.Field("first", "From", .date, required: true, value: b.firstDay),
            SafetyScreens.Field("last", "Through", .date, required: true, value: b.lastDay),
            SafetyScreens.Field("reason", "Reason", .text, required: true, value: b.reason),
        ]
        if !b.oneVenue {
            let places: [SafetyScreens.Option] = [SafetyScreens.Option("", "District-wide")] + campuses.map { SafetyScreens.Option($0.key, $0.name) }
            fields.append(SafetyScreens.Field("campus", "Where", .choice(places), value: b.campusKey))
        }
        return HRScreens.Form("Change the blackout",
                              intro: "Whole days. A booking already approved on a new date stays: cancel it with the renter.",
                              fields: fields, submit: "Save",
                              steps: { v in
                                  [SafetyScreens.Step(.change_blackout, .object([
                                      "p_id": .string(b.id), "p_first": .string(v["first"] ?? ""), "p_last": .string(v["last"] ?? ""),
                                      "p_reason": .string(v["reason"] ?? ""), "p_location_key": SafetyScreens.opt(SafetyScreens.answer(v, "campus")),
                                  ]))]
                              },
                              done: { _ in "Blackout changed." })
    }

    public static func removeBlackoutForm(_ b: Blackout) -> HRScreens.Form {
        HRScreens.Form("Remove \(b.reason)", intro: "\(b.datesWords), \(b.place). Groups can ask for these dates again.", submit: "Remove it",
                       confirm: "Groups can ask for these dates again.",
                       steps: { _ in [SafetyScreens.Step(.remove_blackout, .object(["p_id": .string(b.id)]))] },
                       done: { _ in "Blackout removed." })
    }

    /// The Add blackout form: whole days, from the first day's midnight to the midnight after the last day.
    public struct BlackoutDraft: Sendable, Equatable {
        public var from: Date
        public var through: Date
        public var reason: String = ""
        /// Empty for district-wide.
        public var campusKey: String = ""

        public init(now: Date = Date(), calendar: Calendar = .current) {
            let day = calendar.startOfDay(for: now)
            from = day
            through = day
        }

        public func args(calendar: Calendar = .current) -> JSONValue? {
            guard let why = RentalsScreens.filled(reason) else { return nil }
            let start = calendar.startOfDay(for: from)
            let last = calendar.startOfDay(for: through)
            guard last >= start, let end = calendar.date(byAdding: .day, value: 1, to: last) else { return nil }
            var out: [String: JSONValue] = [
                "p_starts": .string(GameTickets.iso(start, timeZone: calendar.timeZone)),
                "p_ends": .string(GameTickets.iso(end, timeZone: calendar.timeZone)),
                "p_reason": .string(why),
            ]
            if !campusKey.isEmpty { out["p_location_key"] = .string(campusKey) }
            return .object(out)
        }

        public func problem(calendar: Calendar = .current) -> String? {
            if calendar.startOfDay(for: through) < calendar.startOfDay(for: from) { return "The last day can't be before the first." }
            if RentalsScreens.filled(reason) == nil { return "Say why, such as STAAR testing. Renters see that the date is taken." }
            return nil
        }
    }

    // MARK: The renter's menu

    public struct BookVenue: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var name: String
        public var campus: String
        public var kind: String
        public var capacity: Int
        public var hourly: Double
        public var custodialRate: Double
        public var deposit: Double

        /// "$50.00 an hour for your rate class, plus custodial $40.00 an hour and a $100.00 deposit."
        public var priceWords: String {
            "\(RentalsScreens.money(hourly)) an hour for your rate class, plus custodial \(RentalsScreens.money(custodialRate)) an hour and a \(RentalsScreens.money(deposit)) deposit."
        }
    }

    public struct Book: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var orgId: String
        public var orgName: String
        public var orgStatus: String
        public var rateClass: String
        public var noticeDays: Int
        public var layouts: [String]
        public var venues: [BookVenue]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            let org = json["org"]
            orgId = org?["id"]?.text ?? ""
            orgName = RentalsScreens.plain(org?["name"]?.string ?? "")
            orgStatus = org?["status"]?.string ?? ""
            rateClass = org?["rate_class"]?.string ?? ""
            noticeDays = Int(json["notice_days"]?.number ?? 7)
            let found = (json["layouts"]?.array ?? []).compactMap(\.string)
            layouts = found.isEmpty ? RentalsScreens.layouts : found
            venues = (json["venues"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return BookVenue(id: id, name: row["name"]?.string ?? "", campus: RentalsScreens.plain(row["campus"]?.string ?? ""),
                                 kind: row["kind"]?.string ?? "", capacity: Int(row["capacity"]?.number ?? 0),
                                 hourly: row["hourly"]?.number ?? 0, custodialRate: row["custodial_rate"]?.number ?? 0,
                                 deposit: row["deposit"]?.number ?? 0)
            }
        }

        /// What the renter is told first: who they are booking for and what happens next.
        public var introWords: String {
            var words = "Booking for \(orgName). Requests need \(RentalsScreens.count(noticeDays, "day", "days"))' notice."
            if orgStatus != "Verified" {
                words += " Your organization is \(orgStatus.lowercased()): the district verifies your insurance and rate class before it approves a booking."
            } else {
                words += " The district approves each request and tells you."
            }
            return words
        }

        public var choices: [VenueChoice] {
            venues.map { VenueChoice(id: $0.id, name: $0.name, campus: $0.campus, kind: $0.kind, capacity: $0.capacity) }
        }
    }

    public struct Booking: Sendable, Equatable, Identifiable {
        public var id: String
        public var event: String
        public var place: String
        public var slot: Slot
        public var total: Double
        public var waived: Double
        public var balance: Double
        public var paid: Double
        public var status: String
        public var statusReason: String?
        public var canCancel: Bool

        /// What is next, for the renter.
        public var nextWords: String {
            switch status {
            case "Requested": return "The district is reviewing it. You'll see approved or denied here."
            case "Approved":
                return balance > 0 ? "Approved. \(RentalsScreens.money(balance)) is still owed; pay the district as it asks." : "Approved and paid. See you there."
            case "Denied": return "Denied. The district's reason is shown."
            case "Cancelled": return "Cancelled."
            case "Completed": return "Finished."
            default: return status
            }
        }
    }

    public struct MyBookings: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var orgName: String
        public var bookings: [Booking]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = json["reason"]?.string
            orgName = RentalsScreens.plain(json["org_name"]?.string ?? "")
            bookings = (json["bookings"]?.array ?? []).compactMap { row in
                guard let id = row["id"]?.text else { return nil }
                return Booking(id: id, event: row["event"]?.string ?? "Booking",
                               place: RentalsScreens.place(row["venue_name"]?.string ?? "", RentalsScreens.plain(row["campus"]?.string ?? "")),
                               slot: Slot(json: row["slot"]), total: row["total"]?.number ?? 0, waived: row["waived"]?.number ?? 0,
                               balance: row["balance"]?.number ?? 0, paid: row["paid"]?.number ?? 0,
                               status: row["status"]?.string ?? "", statusReason: RentalsScreens.filled(row["status_reason"]?.string),
                               canCancel: row["can_cancel"]?.bool ?? false)
            }
        }

        public var owed: Double { bookings.filter { $0.status == "Approved" }.reduce(0) { $0 + max($1.balance, 0) } }
    }

    // MARK: Replies

    /// What the phone says after a change: the done words, or the server's reason.
    public static func outcome(_ reply: JSONValue, done: String) -> (ok: Bool, words: String) {
        if reply["allowed"]?.bool == true { return (true, done) }
        return (false, reply["reason"]?.string ?? "K12 Stack did not allow that.")
    }

    // MARK: Words

    /// A demo name without its marker: "Riverbend Elementary (demo)" reads "Riverbend Elementary".
    public static func plain(_ name: String) -> String {
        name.replacingOccurrences(of: " (demo)", with: "").replacingOccurrences(of: " (synthetic)", with: "")
    }

    /// "Main gym, Riverbend Elementary", or the one that is given.
    public static func place(_ venue: String, _ campus: String) -> String {
        [venue, campus].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// "$1,234.50", always with cents, as the website shows a booking's money.
    public static func money(_ value: Double) -> String {
        let cents = Int((abs(value) * 100).rounded())
        let dollars = String(cents / 100)
        var grouped = ""
        for (index, digit) in dollars.reversed().enumerated() {
            if index > 0 && index % 3 == 0 { grouped.append(",") }
            grouped.append(digit)
        }
        let rest = cents % 100
        let tail = rest < 10 ? "0\(rest)" : "\(rest)"
        let sign = value < 0 && cents > 0 ? "-" : ""
        return "\(sign)$\(String(grouped.reversed())).\(tail)"
    }

    /// An amount as a person would type it: "50", "7.50".
    public static func amountText(_ value: Double) -> String {
        value.rounded() == value ? "\(Int(value))" : String(format: "%.2f", value)
    }

    /// A typed amount: "1,250.50" or "$75" reads as a number; anything else is nil.
    public static func number(_ text: String) -> Double? {
        let cleaned = text.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: "")
            .trimmingCharacters(in: .whitespaces)
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }

    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(many)"
    }

    /// A date as the server takes a day: 2027-03-01.
    public static func dayText(_ date: Date, _ calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The day as a date on the phone, for a date picker: 2027-03-01 at the start of that day.
    public static func date(fromDay day: String?, calendar: Calendar = .current) -> Date? {
        guard let day, day.count >= 10 else { return nil }
        let parts = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// A day so many days after another, as 2027-03-01. Nil when the day can't be read.
    static func shifted(_ day: String, days: Int) -> String? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let date = date(fromDay: day, calendar: calendar),
              let moved = calendar.date(byAdding: .day, value: days, to: date) else { return nil }
        return dayText(moved, calendar)
    }

    static func filled(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
