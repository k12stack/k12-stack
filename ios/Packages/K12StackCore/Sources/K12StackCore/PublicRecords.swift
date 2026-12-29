import Foundation

// A district's public information requests page on the phone (0372): file a request, and see where one stands with its
// number and follow code. No sign-in, and nobody is asked why they want a record. The records a district sends come by an
// emailed link that opens the website, where a code sent to the same address lets the person in.

public enum PublicRecords {
    /// The page itself (public_request_page).
    public struct Page: Sendable, Equatable {
        public var open: Bool
        public var district: String
        /// Other ways to ask, in the district's own words.
        public var ways: String?
        public var sample: Bool

        public init(json: JSONValue) {
            open = json["open"]?.bool ?? false
            district = json["district"]?.string ?? ""
            let words = json["ways"]?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            ways = words.isEmpty ? nil : words
            sample = json["sample"]?.bool ?? false
        }
    }

    /// How a person wants the records, as the server names each way.
    public enum Delivery: String, Sendable, CaseIterable, Identifiable {
        case none = "No preference stated"
        case electronic = "Electronic copies"
        case paper = "Paper copies"
        case inPerson = "Inspection in person"
        public var id: String { rawValue }
    }

    /// A request as it is being written.
    public struct Ask: Sendable, Equatable {
        public var text = ""
        public var delivery: Delivery = .none
        public var email = ""
        public var name = ""
        public var phone = ""
        public var address = ""

        public init() {}

        /// The request's own words go as they were typed: the district keeps them exactly.
        public func args(district: String) -> JSONValue {
            var fields: [String: JSONValue] = ["request_text": .string(text), "delivery": .string(delivery.rawValue)]
            let more: [(String, String)] = [("email", email), ("name", name), ("phone", phone), ("address", address)]
            for (key, typed) in more {
                let value = typed.trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty { fields[key] = .string(value) }
            }
            return .object(["p_district": .string(district), "p_fields": .object(fields)])
        }
    }

    /// A request the district has (public_request_submit). The follow code is shown once.
    public struct Filed: Sendable, Equatable {
        public var number: String
        public var code: String
        public var receivedAt: String?
        public var emailed: Bool

        public init?(json: JSONValue) {
            guard json["allowed"]?.bool == true, let number = json["tracking_no"]?.string, let code = json["code"]?.string else { return nil }
            self.number = number
            self.code = code
            receivedAt = json["received_at"]?.string
            emailed = json["emailed"]?.bool ?? false
        }
    }

    /// Where a request stands (public_request_status).
    public struct Standing: Sendable, Equatable {
        public var number: String
        public var received: String?
        public var says: String
        /// The day records were sent to the person's email, if they were.
        public var sent: String?

        public init?(json: JSONValue) {
            guard json["allowed"]?.bool == true, let number = json["tracking_no"]?.string else { return nil }
            self.number = number
            received = json["received_at"]?.string
            says = json["says"]?.string ?? ""
            sent = json["sent_at"]?.string
        }
    }

    public static func lookUp(district: String, number: String, code: String) -> JSONValue {
        .object(["p_district": .string(district),
                 "p_tracking": .string(number.trimmingCharacters(in: .whitespacesAndNewlines)),
                 "p_code": .string(code.trimmingCharacters(in: .whitespacesAndNewlines))])
    }

    /// Why the server said no, in its own words.
    public static func reason(_ json: JSONValue) -> String? {
        json["allowed"]?.bool == false ? json["reason"]?.string : nil
    }
}
