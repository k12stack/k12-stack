import Foundation
import XCTest
@testable import K12StackCore

/// A pretend K12 Stack server. It answers with the same shapes as the real functions (Core 0208 to 0226)
/// and keeps what was asked, so a test can see exactly what the app would have sent.
final class FakeServer: ServerTransport, @unchecked Sendable {
    struct Call: Equatable {
        let function: ServerCall
        let args: JSONValue
    }

    private let lock = NSLock()
    private var recorded: [Call] = []
    private let handler: @Sendable (ServerCall, JSONValue) throws -> JSONValue

    init(_ handler: @escaping @Sendable (ServerCall, JSONValue) throws -> JSONValue) {
        self.handler = handler
    }

    func call(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue {
        lock.withLock { recorded.append(Call(function: function, args: args)) }
        return try handler(function, args)
    }

    var calls: [Call] {
        lock.withLock { recorded }
    }

    /// Every step sent to one function, as (key, op).
    func steps(_ function: ServerCall) -> [String] {
        calls.filter { $0.function == function }.map { "\($0.args["p_key"]?.string ?? "") \($0.args["p_op"]?.string ?? "")" }
    }

    func sent(_ op: String) -> [JSONValue] {
        calls.filter { $0.args["p_op"]?.string == op }.map { $0.args["p_args"] ?? .null }
    }
}

func json(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> JSONValue {
    do {
        return try JSONValue.parse(Data(text.utf8))
    } catch {
        XCTFail("The test's own JSON does not parse: \(error)", file: file, line: line)
        return .null
    }
}

enum Fixtures {
    static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    /// Sunday, December 13, 2026, at noon.
    static let today: Date = {
        var parts = DateComponents()
        parts.year = 2026
        parts.month = 12
        parts.day = 13
        parts.hour = 12
        return utc.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }()

    static let answers = """
    {"allowed": true, "items": [
      {"key": "finance.account", "title": "Check a budget account", "app": "business_office", "private": true,
       "say": ["money", "budget", "account", "balance", "funds", "afford", "available in", "left in", "how much is in"],
       "facts": [{"key": "account_key", "label": "Budget account", "ask": "Which budget account?", "kind": "choice"}]},
      {"key": "procurement.stock", "title": "Check stock", "app": "business_office", "private": false,
       "say": ["stock", "low on", "running low", "run out", "out of", "inventory", "reorder", "supplies", "on hand", "in the warehouse"],
       "facts": [{"key": "item", "label": "Item", "ask": "Which item?", "kind": "text", "optional": true},
                 {"key": "location_key", "label": "Stock location", "ask": "Which stock location?", "kind": "choice", "optional": true}]}
    ]}
    """

    static let processes = """
    {"allowed": true, "items": [
      {"key": "facilities.request", "title": "Report a facilities problem", "app": "work_orders",
       "say": ["work order", "maintenance", "repair", "fix", "broken", "not working", "leak", "cold", "hot", "air conditioning", "heat", "lights", "toilet", "door"],
       "facts": [{"key": "title", "label": "Problem", "ask": "What is the problem?", "kind": "text"},
                 {"key": "location_key", "label": "Campus", "ask": "Which campus?", "kind": "choice"},
                 {"key": "room", "label": "Room", "ask": "Which room or area?", "kind": "text"},
                 {"key": "category", "label": "Kind of work", "ask": "What kind of work is it?", "kind": "choice", "optional": true},
                 {"key": "priority", "label": "Priority", "ask": "How urgent is it?", "kind": "choice", "optional": true}]},
      {"key": "people.absence", "title": "Request time off", "app": "hr",
       "say": ["time off", "day off", "absence", "leave", "be out", "out sick", "sick", "vacation", "personal day", "off on", "off tomorrow"],
       "facts": [{"key": "starts", "label": "First day out", "ask": "What is the first day you will be out?", "kind": "date"},
                 {"key": "ends", "label": "Last day out", "ask": "What is the last day?", "kind": "date", "optional": true},
                 {"key": "leave_type", "label": "Kind of leave", "ask": "What kind of leave?", "kind": "choice"}]},
      {"key": "procurement.requisition", "title": "Request a purchase", "app": "business_office",
       "say": ["order", "buy", "purchase", "requisition", "req", "need a", "need to get", "quote"],
       "facts": [{"key": "title", "label": "What you need", "ask": "What do you need to buy?", "kind": "text"},
                 {"key": "amount", "label": "Estimated cost", "ask": "About how much will it cost?", "kind": "number"},
                 {"key": "vendor_key", "label": "Vendor", "ask": "Which vendor?", "kind": "choice"},
                 {"key": "account_key", "label": "Budget account", "ask": "Which budget account?", "kind": "choice"},
                 {"key": "department", "label": "Department", "ask": "Which department?", "kind": "choice"}]}
    ]}
    """

    static let campuses = """
    {"allowed": true, "answer": [{"value": "riverbend-es", "label": "Riverbend Elementary"}, {"value": "oakdale-hs", "label": "Oakdale High"}]}
    """

    static let categories = """
    {"allowed": true, "answer": [{"value": "HVAC", "label": "Heating and cooling"}, {"value": "Plumbing", "label": "Plumbing"}, {"value": "Electrical", "label": "Electrical"}]}
    """

    static let accounts = """
    {"allowed": true, "answer": [{"value": "athletics", "label": "Athletics"}, {"value": "science-dept", "label": "Science department"}, {"value": "tech-supplies", "label": "Technology supplies"}]}
    """

    static let measures = """
    {"allowed": true, "chosen": 2, "max": 12, "unavailable": [], "items": [
      {"id": "work_orders.open", "label": "Open work orders", "group": "Work orders", "value": 12, "link": "#/work_orders/list", "shown": true},
      {"id": "hr.absences_today", "label": "Staff out today", "group": "HR", "value": "4", "link": "#/hr/absences", "shown": true}
    ]}
    """

    static func offers() -> [Offer] {
        Offer.list(from: json(answers), kind: .answer) + Offer.list(from: json(processes), kind: .process)
    }

    static func offer(_ key: String) -> Offer {
        offers().first { $0.key == key } ?? Offer(kind: .process, key: "missing", title: "Missing")
    }

    static let myRoom = MyRoom(locationKey: "riverbend-es", locationLabel: "Riverbend Elementary", room: "Room 204")

    /// A server with the district above: what it offers, its lists, and plain answers for the three example asks.
    static func server(extra: @escaping @Sendable (ServerCall, JSONValue) throws -> JSONValue? = { _, _ in nil }) -> FakeServer {
        FakeServer { function, args in
            if let special = try extra(function, args) { return special }
            let key = args["p_key"]?.string ?? ""
            let op = args["p_op"]?.string ?? ""
            let fact = args["p_args"]?["fact"]?.string ?? ""
            let facts = args["p_args"]?["facts"] ?? .object([:])
            switch (function, key, op) {
            case (.my_answers, _, _): return json(answers)
            case (.my_processes, _, _): return json(processes)
            case (.my_measures, _, _): return json(measures)
            case (.answer_step, "finance.account", "choices"): return json(accounts)
            case (.answer_step, "procurement.stock", "choices"): return json(#"{"allowed": true, "answer": [{"value": "warehouse", "label": "Central warehouse"}]}"#)
            case (.answer_step, "procurement.stock", "answer"):
                if let item = facts["item"]?.string {
                    return json(##"{"allowed": true, "answer": {"facts": {"item": "\##(item)"}, "missing": [], "private": false, "count": 1, "link": "#/business_office/inventory", "say": "Air filters 20x20: 6 on hand, reorder at 10.", "rows": [{"label": "Air filters 20x20", "value": "6", "detail": "Reorder at 10", "tone": "warn"}]}}"##)
                }
                return json(##"{"allowed": true, "answer": {"facts": {}, "missing": [], "private": false, "count": 2, "link": "#/business_office/inventory", "say": "2 items are at or below their reorder point. They are: copy paper, 4 on hand; air filters 20x20, 6 on hand.", "rows": [{"label": "Copy paper", "value": "4", "detail": "Reorder at 20", "tone": "bad"}, {"label": "Air filters 20x20", "value": "6", "detail": "Reorder at 10", "tone": "warn"}]}}"##)
            case (.answer_step, "finance.account", "answer"):
                guard facts["account_key"]?.string == "science-dept" else {
                    return json(#"{"allowed": true, "answer": {"facts": {}, "missing": ["account_key"], "private": true}}"#)
                }
                return json(##"{"allowed": true, "answer": {"facts": {"account_key": "science-dept"}, "missing": [], "private": true, "count": 1, "link": "#/business_office/budget", "say": "Science department has $1,250.00 available of a $5,000.00 budget for fiscal year 2027. $3,000.00 is spent and $750.00 is held by open purchase orders.", "quiet": "Science department has money available. The amounts are on your screen.", "rows": [{"label": "Available", "value": "$1,250.00", "detail": "Science department, fiscal year 2027", "tone": "ok"}, {"label": "Budget", "value": "$5,000.00", "detail": "", "tone": ""}]}}"##)
            case (.process_step, "facilities.request", "choices"):
                switch fact {
                case "location_key": return json(campuses)
                case "category": return json(categories)
                default: return json(#"{"allowed": true, "answer": [{"value": "low", "label": "Low"}, {"value": "normal", "label": "Normal"}, {"value": "urgent", "label": "Urgent"}]}"#)
                }
            case (.process_step, "facilities.request", "preview"):
                var missing: [JSONValue] = []
                for needed in ["title", "location_key", "room"] where facts[needed]?.isBlank ?? true { missing.append(.string(needed)) }
                return .object(["allowed": .bool(true), "answer": .object([
                    "facts": facts, "missing": .array(missing),
                    "review": json(#"{"facts": [], "rec": {"verdict": "Ready to send", "tone": "ok", "summary": "Nothing stops this.", "reasons": [{"name": "Duplicate", "ok": true, "text": "No open request for this room."}]}}"#),
                ])])
            case (.process_step, "facilities.request", "submit"):
                return json(#"{"allowed": true, "id": "9f1c2d3e-0000-4000-8000-000000000001", "status": "Open", "note": "Maintenance has it"}"#)
            default:
                return json(#"{"allowed": false, "reason": "That is not something you can ask from here."}"#)
            }
        }
    }

    /// The same server from 0770 on: it knows the person's own rooms and campus, and asks its own one question.
    static func roomServer(_ rooms: String, campus: String? = "riverbend-es", alsoAt second: String? = nil) -> FakeServer {
        server { function, args in
            if function == .my_processes {
                return json(processes.replacingOccurrences(of: #""ask": "Which room or area?", "kind": "text""#, with: #""ask": "Which room or area?", "kind": "text", "mine": true"#))
            }
            guard function == .process_step, args["p_key"]?.string == "facilities.request" else { return nil }
            let facts = args["p_args"]?["facts"]
            switch (args["p_op"]?.string, args["p_args"]?["fact"]?.string) {
            case ("choices", "room"): return json(#"{"allowed": true, "answer": \#(rooms)}"#)
            case ("choices", "location_key"):
                return json([campus, second].compactMap { $0 }.reduce(campuses) { text, key in
                    text.replacingOccurrences(of: "\"value\": \"\(key)\"", with: "\"mine\": true, \"value\": \"\(key)\"")
                })
            case ("preview", _):
                guard let room = facts?["room"]?.string, let place = facts?["location_key"]?.string, facts?["title"] != nil else { return nil }
                let own = args["p_args"]?["mine"]?.bool == true
                return .object(["allowed": .bool(true), "answer": .object([
                    "facts": facts ?? .object([:]), "missing": .array([]),
                    "ask": .string("Would you like me to put in a work order for \(own ? "your \(room)" : "\(room) at \(place)")?"),
                    "review": json(#"{"facts": [], "rec": {"verdict": "Ready to send", "tone": "ok", "summary": "", "reasons": []}}"#),
                ])])
            default: return nil
            }
        }
    }

    static func assistant(_ server: FakeServer, myRoom: MyRoom? = nil) -> Assistant {
        Assistant(server: server, myRoom: myRoom, calendar: utc, now: { today })
    }
}
