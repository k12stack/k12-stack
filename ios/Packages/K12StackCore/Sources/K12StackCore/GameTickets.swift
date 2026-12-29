import Foundation

// Game tickets as Apple Wallet passes (Facility Rental Stack, 0280). Facility Rentals staff set up an event at a campus
// and hand out tickets at no charge; each ticket has a twelve-character serial that its Wallet pass shows as a QR code.
// At the gate, Facility Rentals staff and the campus's principal scan it, and the server says whether to let them in.
// The same functions the website uses: ticket_events_list, ticket_event, ticket_event_save, ticket_issue, ticket_void
// and ticket_scan. The pass is built and signed by the district's wallet-pass service; its certificate never leaves
// the server. Refunds send money out, so a sold ticket's void and refund stay on the website.

public enum GameTickets {
    public static let kinds = ["Athletics", "Fine arts", "Graduation", "Other"]
    public static let statuses = ["Open", "Closed", "Cancelled"]
    public static let maxAtOnce = 20

    /// Said wherever tickets are handed out.
    public static let noCharge = "These tickets are at no charge. Ticket sales wait on the district choosing its payment account."
    /// Said in place of Void on a sold ticket.
    public static let soldVoid = "A sold ticket is voided with its refund on the website, because refunds send money out."

    // MARK: Events and tickets

    public struct Event: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var title: String
        public var kind: String
        public var campus: String
        public var campusName: String
        public var address: String?
        public var venue: String
        public var startsAt: String
        public var start: Date?
        public var price: Double
        public var capacity: Int
        public var status: String
        public var note: String?
        public var sample: Bool
        public var issued: Int
        public var scanned: Int

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            title = json["title"]?.string ?? "Event"
            kind = json["kind"]?.string ?? "Other"
            campus = json["campus"]?.text ?? ""
            campusName = json["campus_name"]?.string ?? ""
            address = GameTickets.filled(json["address"]?.string)
            venue = json["venue"]?.string ?? ""
            let starts = json["starts_at"]?.string ?? ""
            startsAt = starts
            start = GameTickets.date(starts)
            price = json["price"]?.number ?? Double(json["price"]?.string ?? "") ?? 0
            capacity = Int(json["capacity"]?.number ?? 0)
            status = json["status"]?.string ?? "Open"
            note = GameTickets.filled(json["note"]?.string)
            sample = json["sample"]?.bool ?? false
            issued = Int(json["issued"]?.number ?? 0)
            scanned = Int(json["scanned"]?.number ?? 0)
        }

        public var isOpen: Bool { status == "Open" }

        /// "Oak High School, Main gym".
        public var placeWords: String {
            [campusName, venue].filter { !$0.isEmpty }.joined(separator: ", ")
        }

        public var priceWords: String { GameTickets.priceWords(price) }

        /// "12 of 300 handed out".
        public var handedOutWords: String { "\(issued) of \(capacity) handed out" }

        /// "4 scanned".
        public var scannedWords: String { "\(scanned) scanned" }

        /// How many more tickets the seats allow.
        public var seatsLeft: Int { max(0, capacity - issued) }

        public func whenWords(now: Date = Date(), calendar: Calendar = .current) -> String {
            GameTickets.whenWords(start, now: now, calendar: calendar)
        }
    }

    public struct Ticket: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var holder: String
        /// Where to say the event moved or was cancelled, if the holder gave one.
        public var email: String?
        public var kind: String
        public var serial: String
        public var issuedAt: Date?
        public var scannedAt: Date?
        public var voided: Bool
        public var voidReason: String?

        public init?(json: JSONValue) {
            guard let id = json["id"]?.text, !id.isEmpty else { return nil }
            self.id = id
            holder = json["holder"]?.string ?? ""
            email = GameTickets.filled(json["email"]?.string)
            kind = json["kind"]?.string ?? "Comp"
            serial = json["serial"]?.string ?? ""
            issuedAt = GameTickets.date(json["issued_at"]?.string)
            scannedAt = GameTickets.date(json["scanned_at"]?.string)
            voided = json["voided"]?.bool ?? false
            voidReason = GameTickets.filled(json["void_reason"]?.string)
        }

        public var isSold: Bool { kind == "Sold" }

        /// A ticket handed out at no charge can be voided on the phone. A sold one is voided with its refund on the website.
        public var canVoidOnPhone: Bool { !voided && !isSold }

        public var spacedSerial: String { GameTickets.spaced(serial) }

        /// "Not scanned yet", "Scanned at 7:02 PM", "Void. Family can't come."
        public func stateWords(now: Date = Date(), calendar: Calendar = .current) -> String {
            if voided {
                guard let voidReason else { return "Void." }
                return "Void. \(GameTickets.sentence(voidReason))"
            }
            guard let scannedAt else { return "Not scanned yet" }
            let time = GameTickets.timeWords(scannedAt, calendar)
            if calendar.isDate(scannedAt, inSameDayAs: now) { return "Scanned at \(time)" }
            return "Scanned on \(GameTickets.dayWords(scannedAt, now: now, calendar: calendar)) at \(time)"
        }
    }

    /// The events list (ticket_events_list).
    public struct Home: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var campuses: [Choice]
        public var events: [Event]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = GameTickets.filled(json["reason"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            campuses = Choice.list(from: json["campuses"])
            events = (json["events"]?.array ?? []).compactMap { Event(json: $0) }
        }

        /// Today, Coming up, then Earlier (events in the last 30 days), each soonest first.
        public func groups(now: Date = Date(), calendar: Calendar = .current) -> [Group] {
            GameTickets.groups(events, now: now, calendar: calendar)
        }
    }

    public struct Group: Sendable, Equatable, Identifiable {
        public var title: String
        public var events: [Event]
        public var id: String { title }
    }

    public static func groups(_ events: [Event], now: Date = Date(), calendar: Calendar = .current) -> [Group] {
        let startOfToday = calendar.startOfDay(for: now)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        var today: [Event] = []
        var coming: [Event] = []
        var earlier: [Event] = []
        for event in events {
            guard let start = event.start else {
                coming.append(event)
                continue
            }
            if start < startOfToday {
                earlier.append(event)
            } else if start < startOfTomorrow {
                today.append(event)
            } else {
                coming.append(event)
            }
        }
        let soonest: (Event, Event) -> Bool = { a, b in
            (a.start ?? .distantFuture) < (b.start ?? .distantFuture)
        }
        var out: [Group] = []
        if !today.isEmpty { out.append(Group(title: "Today", events: today.sorted(by: soonest))) }
        if !coming.isEmpty { out.append(Group(title: "Coming up", events: coming.sorted(by: soonest))) }
        if !earlier.isEmpty { out.append(Group(title: "Earlier", events: earlier.sorted(by: { soonest($1, $0) }))) }
        return out
    }

    /// One event's card (ticket_event). Tickets come only for people who hand them out.
    public struct EventCard: Sendable, Equatable {
        public var allowed: Bool
        public var reason: String?
        public var canManage: Bool
        public var canScan: Bool
        public var event: Event?
        public var tickets: [Ticket]

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            reason = GameTickets.filled(json["reason"]?.string)
            canManage = json["can_manage"]?.bool ?? false
            canScan = json["can_scan"]?.bool ?? false
            event = json["event"].flatMap { Event(json: $0) }
            tickets = (json["tickets"]?.array ?? []).compactMap { Ticket(json: $0) }
        }

        /// "3 tickets, 1 scanned, 1 void".
        public var ticketsWords: String {
            let voided = tickets.filter(\.voided).count
            let scanned = tickets.filter { !$0.voided && $0.scannedAt != nil }.count
            var parts = [GameTickets.count(tickets.count, "ticket", "tickets")]
            if scanned > 0 { parts.append("\(scanned) scanned") }
            if voided > 0 { parts.append("\(voided) void") }
            return parts.joined(separator: ", ")
        }
    }

    // MARK: A new or changed event

    public struct Draft: Sendable, Equatable, Identifiable {
        /// The form's own id, so a sheet can open it.
        public let id: String
        /// The event being changed; nil for a new event.
        public var event: String?
        public var title: String
        public var kind: String
        public var campus: String
        public var venue: String
        public var startsAt: Date
        public var price: String
        public var seats: String
        public var status: String
        public var note: String

        public init(id: String = UUID().uuidString, event: String? = nil, title: String = "", kind: String = "Athletics",
                    campus: String = "", venue: String = "", startsAt: Date, price: String = "0", seats: String = "",
                    status: String = "Open", note: String = "") {
            self.id = id
            self.event = event
            self.title = title
            self.kind = kind
            self.campus = campus
            self.venue = venue
            self.startsAt = startsAt
            self.price = price
            self.seats = seats
            self.status = status
            self.note = note
        }

        /// A new event, tomorrow at 7 PM.
        public static func new(now: Date = Date(), calendar: Calendar = .current) -> Draft {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
            let evening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: tomorrow) ?? tomorrow
            return Draft(startsAt: evening)
        }

        /// The event as it is, to change.
        public init(event: Event, now: Date = Date()) {
            self.init(event: event.id, title: event.title, kind: event.kind, campus: event.campus, venue: event.venue,
                      startsAt: event.start ?? now, price: GameTickets.priceText(event.price), seats: "\(event.capacity)",
                      status: event.status, note: event.note ?? "")
        }

        public var isNew: Bool { event == nil }

        public var priceValue: Double? {
            let cleaned = price.replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespaces)
            if cleaned.isEmpty { return 0 }
            guard let value = Double(cleaned), value >= 0, value <= 1000 else { return nil }
            return value
        }

        public var seatsValue: Int? {
            let cleaned = seats.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
            guard let value = Int(cleaned), value >= 1, value <= 50000 else { return nil }
            return value
        }

        /// What is still missing, in one sentence, or nil when the event can be saved.
        public var problem: String? {
            if title.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 {
                return "Give the event a title of at least 3 letters."
            }
            if campus.isEmpty { return "Choose the campus the event is at." }
            if venue.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                return "Say where on campus it is, such as Main gym."
            }
            if seatsValue == nil { return "Write how many seats, as a whole number from 1 to 50,000." }
            if priceValue == nil { return "Write the price as a number, such as 5 or 7.50. Use 0 for free." }
            return nil
        }

        /// ticket_event_save's arguments, or nil while something is missing.
        public func args(timeZone: TimeZone = .current) -> JSONValue? {
            guard problem == nil, let seatsValue, let priceValue else { return nil }
            var fields: [String: JSONValue] = [
                "title": .string(title.trimmingCharacters(in: .whitespacesAndNewlines)),
                "kind": .string(GameTickets.kinds.contains(kind) ? kind : "Athletics"),
                "campus": .string(campus),
                "venue": .string(venue.trimmingCharacters(in: .whitespacesAndNewlines)),
                "starts_at": .string(GameTickets.iso(startsAt, timeZone: timeZone)),
                "price": .number(priceValue),
                "capacity": .number(Double(seatsValue)),
                "note": .string(note.trimmingCharacters(in: .whitespacesAndNewlines)),
            ]
            if let event {
                fields["id"] = .string(event)
                if GameTickets.statuses.contains(status) { fields["status"] = .string(status) }
            }
            return .object(["p_fields": .object(fields)])
        }
    }

    // MARK: Arguments

    public static func eventArgs(_ id: String) -> JSONValue {
        .object(["p_id": .string(id)])
    }

    /// Said under the email box.
    public static let emailHelp = "The email is optional. It is used only to say that the event moved or is cancelled."

    /// ticket_issue's arguments: a holder's name and 1 to 20 tickets, and an email if they gave one.
    public static func issueArgs(event: String, holder: String, count: Int, email: String = "") -> JSONValue? {
        let name = holder.trimmingCharacters(in: .whitespacesAndNewlines)
        let mail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !event.isEmpty, name.count >= 2, (1...maxAtOnce).contains(count) else { return nil }
        var args: [String: JSONValue] = ["p_event": .string(event), "p_holder": .string(name), "p_count": .number(Double(count))]
        if !mail.isEmpty { args["p_email"] = .string(mail) }
        return .object(args)
    }

    /// " 2 people with tickets will get an email.", or nothing when nobody does.
    public static func toldWords(_ reply: JSONValue) -> String {
        let told = Int(reply["told"]?.number ?? 0)
        if told < 1 { return "" }
        let who: String = told == 1 ? "1 person" : "\(told) people"
        return " \(who) with tickets will get an email."
    }

    /// ticket_void's arguments: why, in a few words.
    public static func voidArgs(ticket: String, reason: String) -> JSONValue? {
        let why = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ticket.isEmpty, why.count >= 3 else { return nil }
        return .object(["p_ticket": .string(ticket), "p_reason": .string(why)])
    }

    /// ticket_scan's arguments, or nil when what was read is not a ticket's code.
    public static func scanArgs(_ raw: String) -> JSONValue? {
        guard let code = serial(from: raw) else { return nil }
        return .object(["p_serial": .string(code)])
    }

    /// The wallet-pass service's body.
    public static func passArgs(ticket: String) -> JSONValue {
        .object(["ticket": .string(ticket)])
    }

    // MARK: Replies

    /// "Handed out 2 tickets to Garcia family."
    public static func issuedWords(_ reply: JSONValue, holder: String) -> String {
        if reply["allowed"]?.bool != true {
            return filled(reply["reason"]?.string) ?? "No tickets were handed out."
        }
        let made = reply["tickets"]?.array?.count ?? 0
        let name = holder.trimmingCharacters(in: .whitespacesAndNewlines)
        return "Handed out \(count(made, "ticket", "tickets")) to \(name). Open a ticket to add it to Apple Wallet or show its code."
    }

    /// What the gate shows after a scan.
    public struct ScanResult: Sendable, Equatable {
        public enum Tone: String, Sendable {
            case admit, deny, refused
        }

        public var tone: Tone
        public var title: String
        public var detail: String
        public var holder: String?
        public var event: String?

        public init(json: JSONValue) {
            let who = GameTickets.filled(json["holder"]?.string)
            let what = GameTickets.filled(json["event"]?.string)
            holder = who
            event = what
            let said = GameTickets.filled(json["said"]?.string)
            if json["allowed"]?.bool != true {
                tone = .refused
                title = "Not checked"
                detail = GameTickets.filled(json["reason"]?.string) ?? "This code could not be checked here."
            } else if json["admit"]?.bool == true {
                tone = .admit
                title = "Let them in"
                let named = [who, what].compactMap { $0 }.joined(separator: ", ")
                detail = named.isEmpty ? (said ?? "The ticket is good.") : "\(named)."
            } else {
                tone = .deny
                title = "Don't let them in"
                detail = said ?? "This ticket doesn't let anyone in."
            }
        }

        public var admits: Bool { tone == .admit }
    }

    /// The wallet-pass service's answer: the signed pass, or why there is none yet.
    public enum PassReply: Sendable, Equatable {
        case pass(Data)
        case refused(String)
    }

    public static let noPassYet = "The Wallet pass isn't ready. Show the code on this screen at the gate instead."

    public static func passReply(_ json: JSONValue) -> PassReply {
        if json["allowed"]?.bool == true, let text = json["pass"]?.string,
           let data = Data(base64Encoded: text, options: .ignoreUnknownCharacters), !data.isEmpty {
            return .pass(data)
        }
        return .refused(filled(json["reason"]?.string) ?? noPassYet)
    }

    // MARK: The gate

    /// The letters and digits a serial uses: no 0, O, 1 or I.
    static let alphabet: Set<Character> = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    /// A ticket's twelve-character code from what was typed or read: spaces and dashes are dropped, and letters are
    /// made capitals. From a longer reading, such as a link, the last run of exactly twelve is the code.
    public static func serial(from raw: String) -> String? {
        let upper = raw.uppercased()
        let squeezed = String(upper.filter { !$0.isWhitespace && $0 != "-" })
        if squeezed.count == 12, squeezed.allSatisfy({ alphabet.contains($0) }) { return squeezed }
        var runs: [String] = []
        var current = ""
        for ch in upper {
            if ch.isASCII, ch.isLetter || ch.isNumber {
                current.append(ch)
            } else {
                if !current.isEmpty { runs.append(current) }
                current = ""
            }
        }
        if !current.isEmpty { runs.append(current) }
        return runs.last(where: { run in run.count == 12 && run.allSatisfy { alphabet.contains($0) } })
    }

    /// "ABCD EFGH JKLM", easier to read aloud.
    public static func spaced(_ serial: String) -> String {
        var out = ""
        for (index, ch) in serial.enumerated() {
            if index > 0, index % 4 == 0 { out.append(" ") }
            out.append(ch)
        }
        return out
    }

    /// The camera sees the same code many times. One code is checked once, then ignored for three seconds.
    public struct ScanGate: Sendable, Equatable {
        public static let window: TimeInterval = 3
        public private(set) var last: String?
        public private(set) var at: Date?

        public init() {}

        public mutating func take(_ code: String, at now: Date = Date()) -> Bool {
            if code == last, let then = at, now.timeIntervalSince(then) < Self.window { return false }
            last = code
            at = now
            return true
        }
    }

    // MARK: Words

    public static func priceWords(_ price: Double) -> String {
        if price <= 0 { return "Free" }
        if price.rounded() == price { return "$\(Int(price))" }
        return String(format: "$%.2f", price)
    }

    /// The price as a person would type it: "0", "5", "7.50".
    public static func priceText(_ price: Double) -> String {
        if price.rounded() == price { return "\(Int(price))" }
        return String(format: "%.2f", price)
    }

    public static func count(_ n: Int, _ one: String, _ many: String) -> String {
        n == 1 ? "1 \(one)" : "\(n) \(many)"
    }

    static let weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// "7:00 PM", on the phone's clock.
    public static func timeWords(_ date: Date, _ calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        let half = hour < 12 ? "AM" : "PM"
        let mm = minute < 10 ? "0\(minute)" : "\(minute)"
        return "\(twelve):\(mm) \(half)"
    }

    /// "Sat, Dec 20", with the year when it is not this year.
    public static func dayWords(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.weekday, .month, .day, .year], from: date)
        let weekday = weekdays[max(0, min(6, (parts.weekday ?? 1) - 1))]
        let month = months[max(0, min(11, (parts.month ?? 1) - 1))]
        let thisYear = calendar.component(.year, from: now)
        let year = parts.year ?? thisYear
        let yearPart = year == thisYear ? "" : ", \(year)"
        return "\(weekday), \(month) \(parts.day ?? 1)\(yearPart)"
    }

    /// "Today at 7:00 PM", "Tomorrow at 6:30 PM", "Fri, Jan 9 at 7:00 PM".
    public static func whenWords(_ date: Date?, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let date else { return "Time not set" }
        let time = timeWords(date, calendar)
        if calendar.isDate(date, inSameDayAs: now) { return "Today at \(time)" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) {
            return "Tomorrow at \(time)"
        }
        return "\(dayWords(date, now: now, calendar: calendar)) at \(time)"
    }

    // MARK: Dates

    /// A timestamp as the server sends it ("2026-12-20T19:00:00+00:00", with or without fractions of a second).
    public static func date(_ text: String?) -> Date? {
        guard let text else { return nil }
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        if s.count > 10, let space = s.firstIndex(of: " ") { s.replaceSubrange(space...space, with: "T") }
        if let fraction = s.range(of: #"\.\d+"#, options: .regularExpression) { s.removeSubrange(fraction) }
        if s.range(of: #"[+-]\d{2}$"#, options: .regularExpression) != nil { s += ":00" }
        let whole = ISO8601DateFormatter()
        whole.formatOptions = [.withInternetDateTime]
        if let date = whole.date(from: s) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }

    /// A moment with the phone's offset, as the server reads it ("2026-12-20T19:00:00-06:00").
    public static func iso(_ date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = timeZone
        return formatter.string(from: date)
    }

    // MARK: Small helpers

    static func filled(_ text: String?) -> String? {
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Ends a few words with a period, so they read as a sentence.
    static func sentence(_ text: String) -> String {
        guard let last = text.last else { return text }
        return ".!?".contains(last) ? text : text + "."
    }
}
