import Foundation

/// One file of a draft set, with what a person marked on it, as the website's marker reads it (pir_release, 0371). A
/// box is in fractions of the page from its top left corner. The words under a box are never sent or stored.
public struct ReleaseMarking: Sendable, Equatable {
    public struct Reason: Sendable, Equatable, Identifiable {
        public var key: String
        public var label: String
        public var citation: String
        public var says: String?
        public var id: String { key }
    }

    public struct Box: Sendable, Equatable {
        public var page: Int
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double

        public init(page: Int, x: Double, y: Double, width: Double, height: Double) {
            self.page = page
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }

        /// Kept on the page, or nil when it is too small to be meant.
        public var onThePage: Box? {
            let left = min(max(x, 0), 1)
            let top = min(max(y, 0), 1)
            let right = min(max(x + width, 0), 1)
            let bottom = min(max(y + height, 0), 1)
            guard right - left > 0.005, bottom - top > 0.003 else { return nil }
            return Box(page: page, x: left, y: top, width: right - left, height: bottom - top)
        }

        /// Whether two boxes cover the same words.
        public func isNear(_ other: Box) -> Bool {
            let across = min(x + width, other.x + other.width) - max(x, other.x)
            let down = min(y + height, other.y + other.height) - max(y, other.y)
            return page == other.page && across > 0.6 * min(width, other.width) && down > 0.5 * min(height, other.height)
        }
    }

    public struct Mark: Sendable, Equatable, Identifiable {
        public var id: String
        public var box: Box
        public var reason: String?
        /// A suggestion a person turned down: remembered so it is not offered again.
        public var isSetAside: Bool
        public var by: String?
    }

    public var request: String
    public var file: String
    public var title: String
    public var pages: Int
    public var treatment: String
    /// "none", "old" (the marks changed since it was made) or "ready".
    public var copy: String
    /// The fingerprint of the marks: the copy names the one it was made from.
    public var marksHash: String
    public var marks: [Mark]
    public var reasons: [Reason]
    /// The set is a draft and this person prepares sets.
    public var canMark: Bool

    /// The file in the server's answer for its request, or nil when it is in no set.
    public init?(_ json: JSONValue, file: String) {
        for set in json["sets"]?.array ?? [] {
            guard let found = (set["files"]?.array ?? []).first(where: { $0["id"]?.string == file }) else { continue }
            request = json["request"]?["id"]?.string ?? ""
            self.file = file
            title = found["title"]?.string ?? ""
            pages = found["pages"]?.array?.count ?? 0
            treatment = found["treatment"]?.string ?? ""
            copy = found["copy"]?.string ?? "none"
            marksHash = found["marks_hash"]?.string ?? ""
            marks = (found["marks"]?.array ?? []).compactMap { m in
                guard let id = m["id"]?.string, let page = m["page"]?.number, let x = m["x"]?.number, let y = m["y"]?.number,
                      let w = m["w"]?.number, let h = m["h"]?.number else { return nil }
                return Mark(id: id, box: Box(page: Int(page), x: x, y: y, width: w, height: h), reason: m["reason"]?.string,
                            isSetAside: m["state"]?.string != "Marked", by: m["by"]?.string)
            }
            reasons = (json["reasons"]?.array ?? []).compactMap { r in
                guard let key = r["key"]?.string, let label = r["label"]?.string else { return nil }
                return Reason(key: key, label: label, citation: r["citation"]?.string ?? "", says: r["says"]?.string)
            }
            canMark = (json["can_manage"]?.bool ?? false) && set["status"]?.string == "Draft"
            return
        }
        return nil
    }

    /// What is marked to take out.
    public var standing: [Mark] { marks.filter { !$0.isSetAside } }

    /// The arguments to mark a box. A kind says which pattern suggested it; without a reason the suggestion is set aside.
    public func addArgs(_ boxes: [(box: Box, kind: String?)], reason: String?) -> JSONValue {
        .object(["p_file": .string(file), "p_marks": .array(boxes.map { entry in
            var mark: [String: JSONValue] = ["page": .number(Double(entry.box.page)), "x": .number(entry.box.x), "y": .number(entry.box.y),
                                             "w": .number(entry.box.width), "h": .number(entry.box.height)]
            if let kind = entry.kind { mark["kind"] = .string(kind) }
            if let reason { mark["reason"] = .string(reason) } else { mark["state"] = .string("Set aside") }
            return .object(mark)
        })])
    }

    public func removeArgs(_ mark: Mark) -> JSONValue { .object(["p_mark": .string(mark.id)]) }

    /// The arguments to record the copy that was made and stored.
    public func copyArgs(sha256: String, bytes: Int) -> JSONValue {
        .object(["p_file": .string(file), "p_fields": .object(["sha256": .string(sha256), "bytes": .number(Double(bytes)), "marks": .string(marksHash)])])
    }
}
