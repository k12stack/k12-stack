import Foundation

/// What the camera read: a code from an equipment tag, a maker's plate, or a printed invoice. All of it is worked
/// out here on the phone; only a tag or serial number is sent to the district's server (asset_by_code, 0234),
/// and nothing read from an invoice leaves the phone.
public enum ScanCode {
    /// The tag number in what a QR code or barcode held. A code may hold just the tag ("RTU-3"), a labeled tag
    /// ("ASSET: RTU-3"), or a web address that ends in it ("https://…/asset/RTU-3"). Nil when nothing usable is in it.
    public static func tag(from payload: String) -> String? {
        var text = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        if let url = URL(string: text), let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" {
            if let item = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .first(where: { ["tag", "asset", "id"].contains($0.name.lowercased()) })?.value {
                text = item
            } else {
                text = url.lastPathComponent
            }
        }
        if let range = text.range(of: #"^(asset|tag|equipment)(\s*(no\.?|number))?\s*[:#]\s*|^(asset|tag|equipment)\s+((no\.?|number)\s+)?"#, options: [.regularExpression, .caseInsensitive]) {
            text.removeSubrange(range)
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters.subtracting(CharacterSet(charactersIn: "-_/."))))
        guard !text.isEmpty, text.count <= 120, !text.contains(where: \.isNewline) else { return nil }
        return text
    }
}

/// The model and serial number read off a maker's plate with Live Text.
public struct PlateText: Sendable, Equatable {
    public var model: String?
    public var serial: String?

    public init(model: String? = nil, serial: String? = nil) {
        self.model = model
        self.serial = serial
    }

    public var isEmpty: Bool { model == nil && serial == nil }

    /// Reads the plate's lines. A label and its value may share a line ("SERIAL NO. 4471AB") or the value may be on
    /// the next line, as plates often print them in two columns.
    public static func parse(_ text: String) -> PlateText {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return PlateText(model: value(after: modelLabel, in: lines), serial: value(after: serialLabel, in: lines))
    }

    static let modelLabel = #"^(model|mod|m/n)(\s*(no\.?|number|#))?(?![a-z])\s*[:#.]?\s*"#
    static let serialLabel = #"^(serial|ser|s/n|sn)(\s*(no\.?|number|#))?(?![a-z])\s*[:#.]?\s*"#

    static func value(after label: String, in lines: [String]) -> String? {
        for (index, line) in lines.enumerated() {
            guard let range = line.range(of: label, options: [.regularExpression, .caseInsensitive]) else { continue }
            let rest = String(line[range.upperBound...])
            if let token = firstToken(rest) { return token }
            if index + 1 < lines.count, let token = firstToken(lines[index + 1]) { return token }
        }
        return nil
    }

    /// The first word that looks like a model or serial number: letters, digits and dashes, with a digit in it.
    static func firstToken(_ text: String) -> String? {
        text.split(whereSeparator: { $0.isWhitespace })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ":#.,;")) }
            .first { token in
                token.count >= 3 && token.count <= 40 && token.contains(where: \.isNumber)
                    && token.range(of: #"^\d{1,2}[/-]\d{1,2}[/-]\d{2,4}$"#, options: .regularExpression) == nil
                    && token.allSatisfy { $0.isLetter || $0.isNumber || "-/_.".contains($0) }
            }
    }

    /// The lines to put in a new work order's detail.
    public var detail: String? {
        let parts = [model.map { "Model \($0)" }, serial.map { "Serial \($0)" }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

/// What can be read off a printed invoice with Live Text, to find the invoice waiting on the person.
/// It stays on the phone: it is only compared with the person's own list of things waiting on them.
public struct InvoiceText: Sendable, Equatable {
    public var number: String?
    public var purchaseOrder: String?
    /// The invoice's total, in dollars.
    public var total: Decimal?

    public init(number: String? = nil, purchaseOrder: String? = nil, total: Decimal? = nil) {
        self.number = number
        self.purchaseOrder = purchaseOrder
        self.total = total
    }

    public var isEmpty: Bool { number == nil && purchaseOrder == nil && total == nil }

    public static func parse(_ text: String) -> InvoiceText {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let number = PlateText.value(after: #"^(invoice|inv)\.?\s*(no\.?|number|#)\s*[:#.]?\s*|^invoice\s*:\s*"#, in: lines)
        let po = PlateText.value(after: #"^(p\.?\s?o\.?|purchase\s+order)(?!\s*box)(\s*(no\.?|number|#))?(?![a-z])\s*[:#.]?\s*"#, in: lines)
        return InvoiceText(number: number, purchaseOrder: po, total: total(in: lines))
    }

    /// The amount on the line labeled total (or amount due), else the largest amount on the page.
    static func total(in lines: [String]) -> Decimal? {
        let label = #"(total|amount\s+due|balance\s+due)"#
        for (index, line) in lines.enumerated() where line.range(of: label, options: [.regularExpression, .caseInsensitive]) != nil
            && line.range(of: "subtotal", options: .caseInsensitive) == nil {
            if let amount = amounts(in: line).last { return amount }
            if index + 1 < lines.count, let amount = amounts(in: lines[index + 1]).first { return amount }
        }
        return lines.flatMap(amounts(in:)).max()
    }

    /// Dollar amounts written with cents ("$1,234.50", "1234.50").
    static func amounts(in line: String) -> [Decimal] {
        let pattern = #"\$?\s?(\d{1,3}(,\d{3})+|\d+)\.\d{2}\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(line.startIndex..., in: line)
        return regex.matches(in: line, range: range).compactMap { match in
            guard let r = Range(match.range, in: line) else { return nil }
            let digits = line[r].filter { $0.isNumber || $0 == "." }
            return Decimal(string: String(digits), locale: Locale(identifier: "en_US_POSIX"))
        }
    }

    /// The one item waiting on the person that this invoice is, matched by its invoice number, then its purchase
    /// order number, then its total. Nil when nothing matches or more than one does, so the wrong invoice is
    /// never put in front of the person.
    public func match(in items: [WorkItem]) -> WorkItem? {
        // Finance lists an invoice as "Approve an invoice" with "<vendor> invoice <number>" (0124).
        let invoices = items.filter { "\($0.source) \($0.title) \($0.detail)".lowercased().contains("invoice") }
        func only(_ test: (WorkItem) -> Bool) -> WorkItem? {
            let found = invoices.filter(test)
            return found.count == 1 ? found[0] : nil
        }
        func mentions(_ item: WorkItem, _ word: String) -> Bool {
            let haystack = "\(item.key) \(item.title) \(item.detail)".lowercased()
            return haystack.range(of: #"(^|[^a-z0-9])"# + NSRegularExpression.escapedPattern(for: word.lowercased()) + #"($|[^a-z0-9])"#,
                                  options: .regularExpression) != nil
        }
        if let number, let item = only({ mentions($0, number) }) { return item }
        if let purchaseOrder, let item = only({ mentions($0, purchaseOrder) }) { return item }
        if let total {
            let written = InvoiceText.amountWords(total)
            if let item = only({ item in written.contains(where: { mentions(item, $0) }) }) { return item }
        }
        return nil
    }

    /// The ways the server may write this amount in a title or detail.
    static func amountWords(_ amount: Decimal) -> [String] {
        let plain = NSDecimalNumber(decimal: amount)
        let posix = Locale(identifier: "en_US_POSIX")
        let grouped = NumberFormatter()
        grouped.locale = Locale(identifier: "en_US")
        grouped.numberStyle = .decimal
        grouped.minimumFractionDigits = 2
        grouped.maximumFractionDigits = 2
        var words = [String(format: "%.2f", locale: posix, plain.doubleValue)]
        if let text = grouped.string(from: plain) { words.append(text) }
        return Array(Set(words))
    }
}

/// A new work order started from the phone (create_work_order, Facilities 0004).
public enum NewWorkOrder {
    /// The arguments for create_work_order. The client reference is made once on the phone and sent again with
    /// every retry, so a work order is never opened twice for one tap.
    public static func args(title: String, detail: String?, campusKey: String?, assetKey: String?, clientRef: String) -> JSONValue {
        var args: [String: JSONValue] = [
            "p_title": .string(Campus.tidy(title) ?? ""),
            "p_channel": .string("iPhone app"),
            "p_client_ref": .string(clientRef),
        ]
        if let detail = detail?.trimmingCharacters(in: .whitespacesAndNewlines), !detail.isEmpty { args["p_detail"] = .string(detail) }
        if let campusKey { args["p_location_key"] = .string(campusKey) }
        if let assetKey { args["p_asset_key"] = .string(assetKey) }
        return .object(args)
    }
}

/// One piece of equipment, as asset_by_code sends it.
public struct ScannedAsset: Sendable, Equatable {
    public struct Past: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var status: String
        public var opened: String?
    }

    public var key: String
    public var name: String
    public var model: String?
    public var serial: String?
    public var nextService: String?
    public var campus: Campus?
    public var openCount: Int
    /// "2027-01-31", when the district recorded one (0822).
    public var warrantyEnds: String?
    public var retiredOn: String?
    /// This person may open its whole page.
    public var mayOpen: Bool
    public var history: [Past]

    /// Nil when the code matched nothing. Throws nothing: a refusal comes back as `refusal`.
    public init?(json: JSONValue) {
        guard json["found"]?.bool == true, let asset = json["asset"], let key = asset["key"]?.text else { return nil }
        self.key = key
        name = asset["name"]?.string ?? key
        model = asset["model"]?.string
        serial = asset["serial"]?.string
        nextService = asset["next_pm"]?.string
        campus = Campus(json: json["campus"])
        openCount = Int(json["open"]?.number ?? 0)
        warrantyEnds = asset["warranty_ends"]?.string
        retiredOn = asset["retired_on"]?.string
        mayOpen = json["may_open"]?.bool ?? false
        history = (json["history"]?.array ?? []).compactMap { row in
            guard let id = row["id"]?.text else { return nil }
            return Past(id: id, title: row["title"]?.string ?? id, status: row["status"]?.string ?? "",
                        opened: row["opened"]?.string.map { String($0.prefix(10)) })
        }
    }

    /// The server's reason when it would not look the code up (for example, not signed in as staff).
    public static func refusal(_ json: JSONValue) -> String? {
        json["allowed"]?.bool == false ? (json["reason"]?.string ?? "You can't look up equipment.") : nil
    }
}
