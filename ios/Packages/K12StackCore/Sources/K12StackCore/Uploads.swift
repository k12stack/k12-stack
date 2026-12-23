import Foundation

// Uploads from the phone (Capital 0250): a pay application, an invoice or a quote, sent as a PDF, a photo, a scan or an
// Office file (0310).
// The phone reads what it can off the page to fill the form; the person checks it; the stack's own function enters
// it, so every rule runs again on the server. The phone never decides who may enter what.

/// One file the phone stored in the district's document bucket, named by its SHA-256 as the server expects.
public struct UploadedDocument: Sendable, Equatable {
    public static let extensions: Set<String> = ["pdf", "png", "jpg", "jpeg", "heic", "webp", "docx", "xlsx", "pptx"]
    /// The ones that are pictures.
    public static let pictures: Set<String> = ["png", "jpg", "jpeg", "heic", "webp"]
    /// The bucket's own limit is larger; a pay application or invoice is well under this.
    public static let mostBytes = 20 * 1024 * 1024

    public let sha256: String
    public let ext: String

    public init?(sha256: String, ext: String) {
        let sha = sha256.lowercased()
        let ext = ext.lowercased()
        guard sha.count == 64, sha.allSatisfy(\.isHexDigit), Self.extensions.contains(ext) else { return nil }
        self.sha256 = sha
        self.ext = ext
    }

    /// What the server's p_doc and the requisition's quote fact take.
    public var json: JSONValue { .object(["sha256": .string(sha256), "ext": .string(ext)]) }

    public var pathArgs: JSONValue { .object(["p_sha256": .string(sha256), "p_ext": .string(ext)]) }

    public static func mimeType(_ ext: String) -> String {
        switch ext.lowercased() {
        case "pdf": return "application/pdf"
        case "png": return "image/png"
        case "heic": return "image/heic"
        case "webp": return "image/webp"
        case "docx": return "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        case "xlsx": return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
        case "pptx": return "application/vnd.openxmlformats-officedocument.presentationml.presentation"
        case "m4a": return "audio/mp4"
        case "wav": return "audio/wav"
        case "mp3": return "audio/mpeg"
        default: return "image/jpeg"
        }
    }
}

/// Amounts the server sends as numbers, kept to the cent.
enum Cents {
    static func decimal(_ value: JSONValue?) -> Decimal {
        guard let number = value?.number else { return 0 }
        return round(Decimal(number))
    }

    static func round(_ value: Decimal) -> Decimal {
        var value = value
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        return rounded
    }

    static func json(_ value: Decimal) -> JSONValue { .number(NSDecimalNumber(decimal: round(value)).doubleValue) }

    /// $41,000.00
    public static func text(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.numberStyle = .currency
        return formatter.string(from: NSDecimalNumber(decimal: round(value))) ?? "$\(value)"
    }
}

public enum Money {
    public static func text(_ value: Decimal) -> String { Cents.text(value) }

    /// "1,234.50", "$1234.5", "1234" read as dollars. Nil for anything else.
    public static func parse(_ typed: String) -> Decimal? {
        let cleaned = typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
        guard !cleaned.isEmpty, cleaned.range(of: #"^\d+(\.\d{1,2})?$"#, options: .regularExpression) != nil else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }
}

/// What an upload came back with: the stack's own sentence, and who is next.
public struct UploadResult: Sendable, Equatable {
    public let allowed: Bool
    public let id: String?
    public let say: String
    public let next: String?
    /// What the person has to answer before it goes through, such as "duplicate_ok" for a receipt like one already sent,
    /// or "replace_ok" for the same receipt on a report still in draft.
    public let needs: String?

    public init(json: JSONValue) {
        needs = json["needs"]?.string
        allowed = json["allowed"]?.bool ?? (json["id"] != nil)
        id = json["id"]?.text
        let reason = json["reason"]?.string
        say = allowed ? (json["say"]?.string ?? "Done.") : (reason ?? "K12 Stack did not take it.")
        let next = json["next"]?.string ?? json["step"]?["step"]?.string
        self.next = allowed ? next : nil
    }

    /// The whole of it, for the conversation or VoiceOver.
    public var sentence: String {
        guard let next, !next.isEmpty, !say.contains(next) else { return say }
        return say + " " + next
    }
}

// MARK: Pay applications

/// The form for the next pay application on one contract (pay_app_form): its schedule of values with what each
/// line has left, and what the stack will work out from it.
public struct PayAppForm: Sendable, Equatable {
    public struct Line: Sendable, Equatable, Identifiable {
        public let id: Int
        public let line: Int
        public let description: String
        public let scheduled: Decimal
        public let billed: Decimal
        public let left: Decimal
        /// Materials stored on site, as of the last pay application.
        public let stored: Decimal
        /// A deduct change order: credited in full, never billed.
        public let deduct: Bool
    }

    public let allowed: Bool
    public let reason: String?
    public let cc: String
    public let title: String
    public let contractor: String
    public let number: Int
    public let periodTo: String
    public let retainagePercent: Decimal
    public let workBefore: Decimal
    public let previousDue: Decimal
    public let lines: [Line]
    /// Why a new one can't be entered yet (one is still open, or the work is accepted).
    public let stopped: String?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        cc = json["cc"]?.string ?? ""
        title = json["title"]?.string ?? ""
        contractor = json["contractor"]?.string ?? ""
        number = Int(json["number"]?.number ?? 1)
        periodTo = json["period_to"]?.string ?? ""
        retainagePercent = Cents.decimal(json["retainage_pct"])
        workBefore = Cents.decimal(json["work_before"])
        previousDue = Cents.decimal(json["previous_due"])
        lines = (json["lines"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.number else { return nil }
            return Line(id: Int(id), line: Int(item["line"]?.number ?? 0), description: item["description"]?.string ?? "",
                        scheduled: Cents.decimal(item["scheduled"]), billed: Cents.decimal(item["billed"]),
                        left: Cents.decimal(item["left"]), stored: Cents.decimal(item["stored"]),
                        deduct: item["deduct"]?.bool ?? false)
        }
        stopped = json["open"]?.string ?? json["closed"]?.string
    }

    public static func args(_ cc: String) -> JSONValue { .object(["p_cc": .string(cc)]) }

    /// The lines a person bills against.
    public var billable: [Line] { lines.filter { !$0.deduct } }
}

/// What the stack will work out for a pay application, the same way submit_pay_app does (Capital 0010), so the
/// person sees the amount due before sending and can check it against the contractor's own page.
public struct PayAppMath: Sendable, Equatable {
    public let workToDate: Decimal
    public let storedToDate: Decimal
    public let retainage: Decimal
    public let due: Decimal
    /// A line billed past what it has left, by line number. The server refuses it too.
    public let overBilled: [Int]

    public init(form: PayAppForm, thisPeriod: [Int: Decimal], stored: [Int: Decimal]) {
        var over: [Int] = []
        var work = form.workBefore
        for line in form.billable {
            let amount = thisPeriod[line.id] ?? 0
            if amount > line.left { over.append(line.line) }
            work += amount
        }
        let storedNow = form.billable.reduce(Decimal(0)) { $0 + (stored[$1.id] ?? 0) }
        workToDate = work
        storedToDate = storedNow
        retainage = Cents.round((work + storedNow) * form.retainagePercent / 100)
        due = Cents.round(work + storedNow - retainage - form.previousDue)
        overBilled = over
    }

    /// Said under the amount when the contractor's own page shows a different one.
    public func compare(withPage pageDue: Decimal?) -> String? {
        guard let pageDue, pageDue != due else { return nil }
        return "The contractor's page says \(Cents.text(pageDue)) is due. These lines come to \(Cents.text(due)). Check the lines before sending."
    }

    /// The lines as submit_pay_app takes them: only those with something this period or stored.
    public static func lines(_ form: PayAppForm, thisPeriod: [Int: Decimal], stored: [Int: Decimal]) -> JSONValue {
        .array(form.billable.compactMap { line in
            let amount = thisPeriod[line.id] ?? 0
            let kept = stored[line.id] ?? 0
            guard amount > 0 || kept > 0 else { return nil }
            return .object(["sov_line": .number(Double(line.id)), "this_period": Cents.json(amount), "stored": Cents.json(kept)])
        })
    }

    public static func submitArgs(cc: String, periodTo: String, lines: JSONValue, document: UploadedDocument?) -> JSONValue {
        var args: [String: JSONValue] = ["p_cc": .string(cc), "p_period_to": .string(periodTo), "p_lines": lines]
        if let document { args["p_doc"] = document.json }
        return .object(args)
    }
}

/// What can be read off a contractor's pay application (an AIA G702 or the like). Only fills the form; the person
/// checks every line before sending.
public struct PayAppText: Sendable, Equatable {
    public var number: Int?
    public var periodTo: String?
    public var due: Decimal?

    public init(number: Int? = nil, periodTo: String? = nil, due: Decimal? = nil) {
        self.number = number
        self.periodTo = periodTo
        self.due = due
    }

    public static func parse(_ text: String) -> PayAppText {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let numberText = rest(after: #"(application|app\.?)\s*(no\.?|number|#)\s*[:#.]?\s*"#, in: lines)
        let number = numberText.flatMap { text in Int(text.prefix { $0.isNumber }) }
        let period = rest(after: #"period\s+(to|ending|through)\s*[:.]?\s*"#, in: lines).flatMap(isoDate)
        var due: Decimal?
        let label = #"current\s+payment\s+due|amount\s+due\s+this\s+(application|period)|payment\s+due"#
        for (index, line) in lines.enumerated() where line.range(of: label, options: [.regularExpression, .caseInsensitive]) != nil {
            if let amount = InvoiceText.amounts(in: line).last { due = amount; break }
            if index + 1 < lines.count, let amount = InvoiceText.amounts(in: lines[index + 1]).first { due = amount; break }
        }
        return PayAppText(number: number, periodTo: period, due: due)
    }

    /// What follows a label on its line, or the next line when the label ends its line.
    static func rest(after label: String, in lines: [String]) -> String? {
        for (index, line) in lines.enumerated() {
            guard let range = line.range(of: label, options: [.regularExpression, .caseInsensitive]) else { continue }
            let after = line[range.upperBound...].trimmingCharacters(in: .whitespaces)
            if !after.isEmpty { return after }
            if index + 1 < lines.count { return lines[index + 1] }
        }
        return nil
    }

    /// "11/30/2026", "2026-11-30" or "November 30, 2026" as 2026-11-30.
    static func isoDate(_ text: String) -> String? {
        let text = text.trimmingCharacters(in: .whitespaces)
        if let match = text.range(of: #"\d{4}-\d{2}-\d{2}"#, options: .regularExpression) { return String(text[match]) }
        if let match = text.range(of: #"\d{1,2}/\d{1,2}/\d{2,4}"#, options: .regularExpression) {
            let parts = text[match].split(separator: "/").compactMap { Int($0) }
            guard parts.count == 3, (1...12).contains(parts[0]), (1...31).contains(parts[1]) else { return nil }
            let year = parts[2] < 100 ? 2000 + parts[2] : parts[2]
            return String(format: "%04d-%02d-%02d", year, parts[0], parts[1])
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        for format in ["MMMM d, yyyy", "MMM d, yyyy", "MMMM d yyyy"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) {
                formatter.dateFormat = "yyyy-MM-dd"
                return formatter.string(from: date)
            }
        }
        return nil
    }
}

// MARK: Invoices

/// The first lines of a page, where a vendor writes its own name. The server matches them against its vendors.
public enum VendorText {
    public static func header(_ text: String, lines most: Int = 6) -> String {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count > 2 && $0.rangeOfCharacter(from: .letters) != nil }
            .prefix(most)
            .joined(separator: "\n")
    }
}

/// The invoice form (invoice_upload_form): which vendor this is, the purchase orders it can go against, and who
/// enters it.
public struct InvoiceForm: Sendable, Equatable {
    public struct Vendor: Sendable, Equatable, Identifiable, Hashable {
        public let key: String
        public let name: String
        public var id: String { key }
    }

    public struct Order: Sendable, Equatable, Identifiable {
        public let id: String
        public let department: String
        public let amount: Decimal
        public let left: Decimal
        public let received: Bool
        /// The invoice named this order.
        public let named: Bool
        /// "matches", "under" or "over": how the invoice's amount before tax sits against what is left.
        public let fit: String?
        public let note: String
    }

    public let allowed: Bool
    public let reason: String?
    public let mayEnter: Bool
    public let vendors: [Vendor]
    public let vendorKey: String?
    public let vendor: String?
    public let orders: [Order]
    public let best: String?
    public let problems: [String]
    public let next: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        mayEnter = json["may_enter"]?.bool ?? false
        vendors = (json["vendors"]?.array ?? []).compactMap { item in
            guard let key = item["key"]?.string else { return nil }
            return Vendor(key: key, name: item["name"]?.string ?? key)
        }
        vendorKey = json["vendor_key"]?.string
        vendor = json["vendor"]?.string
        orders = (json["orders"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string else { return nil }
            return Order(id: id, department: item["department"]?.string ?? "", amount: Cents.decimal(item["amount"]),
                         left: Cents.decimal(item["left"]), received: item["received"]?.bool ?? false,
                         named: item["named"]?.bool ?? false, fit: item["fit"]?.string, note: item["note"]?.string ?? "")
        }
        best = json["best"]?.string
        problems = [json["po_not_found"]?.string, json["duplicate"]?.string].compactMap { $0 }
        next = json["next"]?.string ?? ""
    }

    public static func args(vendor: String?, po: String?, invoiceNo: String?, amount: Decimal?, tax: Decimal?) -> JSONValue {
        var args: [String: JSONValue] = [:]
        if let vendor = vendor?.trimmingCharacters(in: .whitespacesAndNewlines), !vendor.isEmpty { args["p_vendor"] = .string(vendor) }
        if let po = po?.trimmingCharacters(in: .whitespaces), !po.isEmpty { args["p_po"] = .string(po) }
        if let invoiceNo = invoiceNo?.trimmingCharacters(in: .whitespaces), !invoiceNo.isEmpty { args["p_invoice_no"] = .string(invoiceNo) }
        if let amount { args["p_amount"] = Cents.json(amount) }
        if let tax { args["p_tax"] = Cents.json(tax) }
        return .object(args)
    }

    public static func uploadArgs(vendorKey: String, invoiceNo: String, invoiceDate: String, amount: Decimal, tax: Decimal,
                                  po: String?, document: UploadedDocument?) -> JSONValue {
        var args: [String: JSONValue] = [
            "p_vendor_key": .string(vendorKey), "p_invoice_no": .string(invoiceNo.trimmingCharacters(in: .whitespaces)),
            "p_invoice_date": .string(invoiceDate), "p_amount": Cents.json(amount), "p_tax": Cents.json(tax),
        ]
        if let po, !po.isEmpty { args["p_po"] = .string(po) }
        if let document { args["p_doc"] = document.json }
        return .object(args)
    }

    /// How the order sits against this invoice, in a few words.
    public static func fitWords(_ order: Order) -> String? {
        switch order.fit {
        case "matches": return "Matches what is left"
        case "under": return "Less than what is left"
        case "over": return "More than what is left"
        default: return nil
        }
    }
}

// MARK: Quotes

/// The vendor on a quote (quote_upload_form), before the requisition opens with the quote on it.
public struct QuoteForm: Sendable, Equatable {
    public let allowed: Bool
    public let reason: String?
    public let vendors: [InvoiceForm.Vendor]
    public let vendorKey: String?
    public let next: String

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        vendors = (json["vendors"]?.array ?? []).compactMap { item in
            guard let key = item["key"]?.string else { return nil }
            return InvoiceForm.Vendor(key: key, name: item["name"]?.string ?? key)
        }
        vendorKey = json["vendor_key"]?.string
        next = json["next"]?.string ?? ""
    }

    public static func args(vendor: String?, amount: Decimal?) -> JSONValue {
        var args: [String: JSONValue] = [:]
        if let vendor = vendor?.trimmingCharacters(in: .whitespacesAndNewlines), !vendor.isEmpty { args["p_vendor"] = .string(vendor) }
        if let amount { args["p_amount"] = Cents.json(amount) }
        return .object(args)
    }

    /// The facts the requisition process starts with: what the quote says, and the quote itself.
    public static func requisitionFacts(title: String?, amount: Decimal?, vendorKey: String?, quote: UploadedDocument?) -> [String: JSONValue] {
        var facts: [String: JSONValue] = [:]
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { facts["title"] = .string(title) }
        if let amount { facts["amount"] = Cents.json(amount) }
        if let vendorKey { facts["vendor_key"] = .string(vendorKey) }
        if let quote { facts["quote"] = quote.json }
        return facts
    }

    /// The requisition process the quote opens.
    public static let process = "procurement.requisition"
}

/// What can be read off a quote: its total.
public enum QuoteText {
    public static func total(_ text: String) -> Decimal? {
        let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let label = #"(quote\s+total|grand\s+total|total|amount)"#
        for (index, line) in lines.enumerated() where line.range(of: label, options: [.regularExpression, .caseInsensitive]) != nil
            && line.range(of: "subtotal", options: .caseInsensitive) == nil {
            if let amount = InvoiceText.amounts(in: line).last { return amount }
            if index + 1 < lines.count, let amount = InvoiceText.amounts(in: lines[index + 1]).first { return amount }
        }
        return lines.flatMap(InvoiceText.amounts(in:)).max()
    }
}

/// Where the phone's upload screens start.
public enum UploadKind: String, Sendable, CaseIterable, Identifiable {
    case payApp, invoice, quote
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .payApp: return "Pay application"
        case .invoice: return "Invoice"
        case .quote: return "Quote"
        }
    }

    public var detail: String {
        switch self {
        case .payApp: return "A contractor's monthly bill on a construction contract. You check the lines; it goes to the construction manager to certify."
        case .invoice: return "A vendor's bill. K12 Stack finds the purchase order it goes against and Accounts Payable enters it."
        case .quote: return "A vendor's price. It starts a requisition with the quote attached, and walks you through sending it for approval."
        }
    }
}

/// Dates on the upload forms, as the server takes them (2026-11-30).
public enum UploadDates {
    public static func iso(_ date: Date, calendar: Calendar = .current) -> String { PlainDates.iso(date, calendar) }

    public static func date(_ iso: String, calendar: Calendar = .current) -> Date? {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
