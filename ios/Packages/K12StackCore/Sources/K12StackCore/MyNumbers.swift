import Foundation

// Where my pay goes (0606, 0610): an employee's own bank account, Social Security number, and legal name and address, for
// direct deposit, the W-2 and TRS. The server's my_numbers says what is on file, never more than a number's last four
// digits, and save_my_number seals a new one. What is typed goes to the district's server once, in that call: it is not
// kept on the phone, logged, or offered to Siri, Spotlight, a widget or a notification, and no one can look it up again.
// The card shows only where the district has full numbers turned on (off everywhere but the demo until counsel and an
// outside security review are done).

/// The years I have a W-2 copy for (0865). The copy itself is a paper the server writes, with the last four digits only.
public struct MyW2s: Sendable, Equatable {
    public struct Year: Sendable, Equatable, Identifiable {
        public var year: Int
        public var corrected: Bool
        public var id: Int { year }

        public var label: String { corrected ? "\(String(year)) W-2, corrected" : "\(String(year)) W-2" }

        /// The step that makes it, to print or save.
        public var action: PlanningPublicScreens.Action {
            let args: [String: JSONValue] = ["p_person": .null, "p_year": .number(Double(year))]
            return PlanningPublicScreens.Action(id: "w2-\(year)", label: label, call: nil, paper: PlanningPublicScreens.PaperCall(call: .w2_paper, args: args))
        }
    }

    public var years: [Year]
    /// Said when there is none: why this district doesn't give them here, or when they come.
    public var none: String

    public init(json: JSONValue) {
        none = json["stop"]?.string ?? "None yet. Payroll gives them after the year ends."
        let rows: [JSONValue] = json["allowed"]?.bool == true ? (json["years"]?.array ?? []) : []
        years = rows.compactMap { row in
            guard let year = row["year"]?.number else { return nil }
            return Year(year: Int(year), corrected: row["corrected"]?.bool ?? false)
        }
    }
}

public struct MyNumbers: Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable, Identifiable {
        case bank, tax, facts
        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .bank: "Bank account"
            case .tax: "Social Security number"
            case .facts: "Legal name and address"
            }
        }
    }

    /// One field of the form that adds or changes one of them.
    public struct Field: Sendable, Equatable, Identifiable {
        public enum Entry: Sendable, Equatable { case text, digits, day, choice([Choice]) }
        public struct Choice: Sendable, Equatable, Identifiable {
            public var value: String
            public var label: String
            public var id: String { value }
        }

        public var name: String
        public var label: String
        public var entry: Entry
        public var required: Bool
        public var id: String { name }
    }

    public struct OnFile: Sendable, Equatable {
        public var kind: Kind
        public var last4: String
        public var status: String
        public var bank: String?
        public var accountType: String?
    }

    public var allowed: Bool
    /// off, made-up (the demo) or real.
    public var mode: String
    public var onFile: [OnFile]

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        mode = json["mode"]?.string ?? "off"
        onFile = (json["numbers"]?.array ?? []).compactMap { row in
            guard let kind = Kind(rawValue: row["kind"]?.string ?? "") else { return nil }
            return OnFile(kind: kind, last4: row["last4"]?.string ?? "", status: row["status"]?.string ?? "",
                          bank: row["bank"]?.string, accountType: row["account_type"]?.string)
        }
    }

    /// The card is drawn only where full numbers are on.
    public var shows: Bool { allowed && mode != "off" }

    public static let madeUp = "This is a practice district. It takes made-up numbers only: a Social Security number that starts with 666, and a routing number like 990000013."

    /// The newest one of a kind: the one waiting to be verified before the one it will replace.
    public func current(_ kind: Kind) -> OnFile? {
        onFile.first { $0.kind == kind && $0.status == "Entered" } ?? onFile.first { $0.kind == kind }
    }

    /// What is on file, in a sentence.
    public func words(_ kind: Kind) -> String {
        guard let n = current(kind) else {
            return kind == .bank ? "Paid by check. Add an account to be paid by deposit." : "Not entered"
        }
        let waiting = n.status == "Entered"
        switch kind {
        case .bank:
            let account = [n.bank, n.accountType, "ending \(n.last4)"].compactMap { $0 }.joined(separator: ", ")
            return waiting ? "\(account). Payroll still has to confirm it with you." : account
        case .tax: return waiting ? "Ending \(n.last4). Payroll still has to check it against your card." : "Ending \(n.last4)"
        case .facts: return "On file"
        }
    }

    public static func fields(_ kind: Kind) -> [Field] {
        switch kind {
        case .bank: [
            Field(name: "bank_name", label: "Bank", entry: .text, required: true),
            Field(name: "account_type", label: "Account type", entry: .choice([.init(value: "checking", label: "Checking"), .init(value: "savings", label: "Savings")]), required: true),
            Field(name: "routing", label: "Routing number", entry: .digits, required: true),
            Field(name: "account", label: "Account number", entry: .digits, required: true),
            Field(name: "effective", label: "Use it from", entry: .day, required: true),
        ]
        case .tax: [Field(name: "number", label: "All nine digits", entry: .digits, required: true)]
        case .facts: [
            Field(name: "first", label: "First name", entry: .text, required: true),
            Field(name: "middle", label: "Middle name", entry: .text, required: false),
            Field(name: "last", label: "Last name", entry: .text, required: true),
            Field(name: "suffix", label: "Suffix, like Jr", entry: .text, required: false),
            Field(name: "street", label: "Street address", entry: .text, required: true),
            Field(name: "street2", label: "Apartment or suite", entry: .text, required: false),
            Field(name: "city", label: "City", entry: .text, required: true),
            Field(name: "state", label: "State, in two letters", entry: .text, required: true),
            Field(name: "zip", label: "ZIP code", entry: .digits, required: true),
            Field(name: "born", label: "Birth date", entry: .day, required: false),
            Field(name: "sex", label: "M or F, as TRS has it", entry: .choice([.init(value: "", label: "Not in TRS"), .init(value: "F", label: "F"), .init(value: "M", label: "M")]), required: false),
        ]
        }
    }

    /// True when every field that has to be filled in is. The server checks what is in them.
    public static func ready(_ kind: Kind, _ values: [String: String]) -> Bool {
        fields(kind).allSatisfy { !$0.required || !(values[$0.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    /// The arguments for save_my_number.
    public static func args(_ kind: Kind, _ values: [String: String]) -> JSONValue {
        var data: [String: JSONValue] = [:]
        for field in fields(kind) {
            let value = (values[field.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !value.isEmpty { data[field.name] = .string(value) }
        }
        return .object(["p_kind": .string(kind.rawValue), "p_data": .object(data)])
    }
}
