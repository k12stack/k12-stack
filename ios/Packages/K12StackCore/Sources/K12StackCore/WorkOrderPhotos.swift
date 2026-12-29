import Foundation

/// Photos kept on a work order (Facilities 0235) or a tech ticket (Technology 0824). The server says who may add one and how many it keeps; the
/// phone only shows that. Each photo is a path in the district's private bucket, read as the signed-in person.
public struct WorkOrderPhotos: Equatable, Sendable {
    public struct Photo: Equatable, Sendable, Identifiable {
        public let path: String
        public let at: String
        public let mine: Bool
        public var id: String { path }
    }

    public let allowed: Bool
    public let reason: String?
    public let mayAdd: Bool
    public let most: Int
    public let photos: [Photo]

    public var isFull: Bool { photos.count >= most }

    public init(json: JSONValue) {
        allowed = json["allowed"]?.bool ?? false
        reason = json["reason"]?.string
        mayAdd = allowed && (json["may_add"]?.bool ?? false)
        most = max(0, Int(json["most"]?.number ?? 12))
        photos = (json["photos"]?.array ?? []).compactMap { item in
            guard let path = item["path"]?.string, ServerRequests.isPhotoPath(path) else { return nil }
            return Photo(path: path, at: item["at"]?.string ?? "", mine: item["mine"]?.bool ?? false)
        }
    }

    /// What a number is: a tech ticket's photos have their own three calls.
    public static func isTicket(_ id: String) -> Bool { id.hasPrefix("IT-") }
    public static func listCall(_ id: String) -> ServerCall { isTicket(id) ? .it_ticket_photos : .work_order_photos }
    public static func pathCall(_ id: String) -> ServerCall { isTicket(id) ? .it_ticket_photo_path : .work_order_photo_path }
    public static func addCall(_ id: String) -> ServerCall { isTicket(id) ? .add_it_ticket_photo : .add_work_order_photo }

    public static func listArgs(_ id: String) -> JSONValue { .object(["p_id": .string(id)]) }

    public static func pathArgs(_ id: String, sha256: String) -> JSONValue {
        .object(["p_id": .string(id), "p_sha256": .string(sha256), "p_ext": .string("jpg")])
    }

    public static func addArgs(_ id: String, path: String, sha256: String, bytes: Int) -> JSONValue {
        .object(["p_id": .string(id), "p_path": .string(path), "p_sha256": .string(sha256), "p_bytes": .number(Double(bytes))])
    }

    /// The largest photo the bucket takes (0235); the phone shrinks photos well below it.
    public static let mostBytes = 10 * 1024 * 1024

    /// A SHA-256 written as the server expects it: 64 lower-case hex digits.
    public static func hex(_ digest: some Sequence<UInt8>) -> String {
        digest.map { String(format: "%02x", $0) }.joined()
    }
}
