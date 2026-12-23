import Foundation

/// One purchase order with its lines, to receive on the dock: what was ordered, what has come in and who counted it, and
/// what goes back (order_lines, record_delivery, record_return, 0379). Finance changes to an order stay on the website.
public struct OrderLines: Sendable, Equatable {
    public struct Line: Sendable, Equatable, Identifiable {
        public let id: Int
        public let number: Int
        public let name: String
        public let unit: String
        public let ordered: Decimal
        public let received: Decimal
        public let toCome: Decimal
        public let place: String?
    }

    /// A delivery that was counted, or goods sent back.
    public struct Delivery: Sendable, Equatable, Identifiable {
        public let id: String
        public let isReturn: Bool
        public let day: String
        public let by: String?
        public let what: String
        public let note: String?
        /// More came than was ordered.
        public let flag: String?
    }

    public let allowed: Bool
    public let reason: String?
    public let id: String
    public let title: String?
    public let vendor: String
    public let status: String
    public let amount: Decimal
    public let lines: [Line]
    public let deliveries: [Delivery]
    /// Why this person can't receive it.
    public let stop: String?
    public let canReceive: Bool
    public let canReturn: Bool
    /// The district saves a count over what was ordered and marks it, instead of refusing it.
    public let extraAllowed: Bool

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        title = json["title"]?.string
        vendor = json["vendor"]?.string ?? ""
        status = json["status"]?.string ?? ""
        amount = Cents.decimal(json["amount"])
        lines = (json["lines"]?.array ?? []).compactMap { item in
            guard let id = item["line"]?.number else { return nil }
            return Line(id: Int(id), number: Int(item["line_no"]?.number ?? 0), name: item["name"]?.string ?? "", unit: item["unit"]?.string ?? "each",
                        ordered: Cents.decimal(item["qty"]), received: Cents.decimal(item["received"]), toCome: Cents.decimal(item["to_come"]), place: item["deliver_to"]?.string)
        }
        deliveries = (json["deliveries"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string else { return nil }
            let what = (item["lines"]?.array ?? []).map { "\(Quantity.text(Cents.decimal($0["qty"]))) \($0["name"]?.string ?? "")" }.joined(separator: ", ")
            return Delivery(id: id, isReturn: item["kind"]?.string == "return", day: String((item["on"]?.string ?? "").prefix(10)), by: item["by"]?.string,
                            what: what, note: item["note"]?.string, flag: item["flag"]?.string)
        }
        stop = json["stop"]?.string
        canReceive = json["can"]?["receive"]?.bool ?? false
        canReturn = json["can"]?["return"]?.bool ?? false
        extraAllowed = json["extra_ok"]?.bool ?? false
    }

    public static func args(_ order: String) -> JSONValue { .object(["p_id": .string(order)]) }

    /// The lines still to come.
    public var open: [Line] { lines.filter { $0.toCome > 0 } }
    /// The lines something can be sent back from.
    public var returnable: [Line] { lines.filter { $0.received > 0 } }

    /// Lines counted past what can still come in, or past what came in when it is going back. The server stops them too.
    public func over(_ counts: [Int: String], returning: Bool) -> [Line] {
        lines.filter { line in
            let count = Quantity.parse(counts[line.id] ?? "") ?? 0
            return returning ? count > line.received : (count > line.toCome && !extraAllowed)
        }
    }

    public static func counted(_ counts: [Int: String]) -> Bool { counts.values.contains { (Quantity.parse($0) ?? 0) > 0 } }

    func lineArgs(_ counts: [Int: String]) -> JSONValue {
        .array(lines.compactMap { line in
            guard let count = Quantity.parse(counts[line.id] ?? ""), count > 0 else { return nil }
            return .object(["line": .number(Double(line.id)), "qty": .string(Quantity.text(count))])
        })
    }

    /// `allHere` is for an order with no lines to count: the person says that all of it came.
    public func receiveArgs(_ counts: [Int: String], note: String, allHere: Bool) -> JSONValue {
        DeliveryForm.recordArgs(po: id, lines: lineArgs(counts), note: note, allHere: allHere && lines.isEmpty, document: nil)
    }

    public func returnArgs(_ counts: [Int: String], reason: String) -> JSONValue {
        .object(["p_po": .string(id), "p_lines": lineArgs(counts), "p_reason": .string(reason.trimmingCharacters(in: .whitespacesAndNewlines))])
    }
}
