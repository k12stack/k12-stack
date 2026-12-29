import Foundation

/// A requisition no coding rule covers, as Accounts Payable sees it on the phone (requisition_coding_card, Finance 0254).
/// Each account carries what Finance's contract, procurement and budget checks would say if it were chosen, so the
/// person sees the outcome before they code it. code_requisition runs the checks again and decides; the phone holds no rule.
public struct RequisitionCoding: Sendable, Equatable {
    public struct Account: Sendable, Equatable, Identifiable {
        public var key: String
        public var name: String
        /// The status the requisition would have: "Pending approval" when it goes on, otherwise why it is held.
        public var status: String
        public var note: String
        public var goesOn: Bool
        public var suggested: Bool
        /// The account's code passes the state's account code check.
        public var stateOK: Bool
        public var id: String { key }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var title: String
    public var amount: Double
    public var vendor: String?
    public var category: String?
    public var organization: String?
    public var funding: String?
    public var status: String
    public var note: String
    public var requestedBy: String?
    public var mayMakeRule: Bool
    public var suggested: String?
    public var accounts: [Account]
    public var next: WhoIsNext?
    public var review: CheckCard?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        title = json["title"]?.string ?? ""
        amount = json["amount"]?.number ?? 0
        vendor = json["vendor"]?.string
        category = json["category"]?.string
        organization = json["organization"]?.string
        funding = json["funding"]?.string
        status = json["status"]?.string ?? ""
        note = json["note"]?.string ?? ""
        requestedBy = json["requested_by"]?.string
        mayMakeRule = json["may_make_rule"]?.bool ?? false
        suggested = json["suggested"]?.string
        accounts = (json["accounts"]?.array ?? []).compactMap { row in
            guard let key = row["key"]?.string else { return nil }
            return Account(key: key, name: row["name"]?.string ?? key, status: row["status"]?.string ?? "",
                           note: row["note"]?.string ?? "", goesOn: row["goes_on"]?.bool ?? false,
                           suggested: row["suggested"]?.bool ?? false, stateOK: row["state_ok"]?.bool ?? true)
        }
        next = WhoIsNext(json: json["next"])
        review = allowed ? ToDoReview(json: json, title: "Code \(json["id"]?.string ?? "the requisition")").card : nil
    }

    /// The account to start on: the server's suggestion, else the first one the checks let through.
    public var startingAccount: Account? {
        accounts.first { $0.key == suggested } ?? accounts.first { $0.goesOn } ?? accounts.first
    }

    public func account(_ key: String?) -> Account? { accounts.first { $0.key == key } }

    /// What coding it to this account would do, in one sentence.
    public static func outcome(_ account: Account) -> String {
        account.goesOn ? "It goes to its approver. " + account.note : "It will be held: \(account.status.lowercased()). " + account.note
    }

    /// The card's choices once an account is picked. Code it runs code_requisition; Hold leaves it on the list.
    public func decision(account: Account?, makeRule: Bool) -> Decision {
        var options: [Decision.Option] = []
        if let account {
            let rule = makeRule ? " It also becomes the rule for \(category ?? "this kind of purchase")." : ""
            options.append(Decision.Option(choice: .approve, label: "Code it",
                                           effect: "Codes it to \(account.name). \(Self.outcome(account))\(rule)",
                                           call: .code_requisition))
        }
        options.append(Decision.Option(choice: .hold, label: "Hold",
                                       effect: "Leaves it waiting on your list. Nothing is sent to the requester.", call: nil))
        return Decision(options: options, recommended: account == nil ? .hold : .approve,
                        note: "Accounts Payable has no step to send a requisition back before it is coded, so Hold only keeps it on your list.")
    }

    public static func args(id: String, account: String, makeRule: Bool, note: String) -> JSONValue {
        var args: [String: JSONValue] = ["p_req": .string(id), "p_account_key": .string(account), "p_make_rule": .bool(makeRule)]
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { args["p_note"] = .string(note) }
        return .object(args)
    }
}

/// An invoice that failed the three-way match or looks like a duplicate (invoice_exception_card, Finance 0254). The
/// ways to resolve it are the server's; resolve_invoice checks again that this person may and that they didn't enter it.
public struct InvoiceException: Sendable, Equatable {
    public struct Way: Sendable, Equatable, Identifiable {
        /// pay_po_price, accept_variance or not_duplicate.
        public var how: String
        public var label: String
        public var amount: Double?
        public var effect: String
        public var id: String { how }
    }

    public var allowed: Bool
    public var reason: String?
    public var id: String
    public var status: String
    public var vendor: String
    public var invoiceNo: String
    public var amount: Double
    public var po: String?
    public var poAmount: Double?
    public var note: String
    public var ways: [Way]
    /// The server's pick: one of the ways, or "hold".
    public var recommend: String?
    public var next: WhoIsNext?
    public var review: CheckCard?

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        id = json["id"]?.string ?? ""
        status = json["status"]?.string ?? ""
        vendor = json["vendor"]?.string ?? ""
        invoiceNo = json["invoice_no"]?.string ?? ""
        amount = json["amount"]?.number ?? 0
        po = json["po"]?.string
        poAmount = json["po_amount"]?.number
        note = json["note"]?.string ?? ""
        ways = (json["ways"]?.array ?? []).compactMap { row in
            guard let how = row["how"]?.string else { return nil }
            return Way(how: how, label: row["label"]?.string ?? how, amount: row["amount"]?.number, effect: row["effect"]?.string ?? "")
        }
        recommend = json["recommend"]?.string
        next = WhoIsNext(json: json["next"])
        review = allowed ? ToDoReview(json: json, title: "\(json["vendor"]?.string ?? "Invoice") \(json["invoice_no"]?.string ?? "")").card : nil
    }

    public var isDuplicate: Bool { status == "Possible duplicate" }

    /// The way to start on: the server's pick when it is a way, else the first.
    public var startingWay: Way? { ways.first { $0.how == recommend } ?? ways.first }

    /// The card's choices: the picked way, or a hold with a reason Accounts Payable will read later.
    public func decision(way: Way?) -> Decision {
        var options: [Decision.Option] = []
        if let way {
            options.append(Decision.Option(choice: .approve, label: way.label, effect: way.effect, needsReason: true, call: .resolve_invoice))
        }
        options.append(Decision.Option(choice: .hold, label: isDuplicate ? "Hold as a duplicate" : "Put on hold",
                                       effect: isDuplicate ? "Puts it on hold with your reason, so it is not paid twice."
                                                           : "Puts it on hold with your reason, for example while the vendor sends a corrected invoice.",
                                       needsReason: true, call: .resolve_invoice))
        let pick: Decision.Choice = recommend == "hold" || way == nil ? .hold : .approve
        return Decision(options: options, recommended: pick,
                        note: "Accounts Payable has no step to reject an invoice. Hold it, and ask the vendor for a corrected one.")
    }

    public static func args(id: String, option: Decision.Option, way: Way?, reason: String) -> JSONValue {
        let reason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let how = option.choice == .hold ? "hold" : (way?.how ?? "hold")
        var args: [String: JSONValue] = ["p_invoice": .string(id), "p_how": .string(how)]
        if !reason.isEmpty { args["p_note"] = .string(reason) }
        return .object(args)
    }

    public static func done(_ option: Decision.Option) -> String {
        option.choice == .hold ? "On hold, with your reason." : "Resolved. It goes to approval next."
    }
}
