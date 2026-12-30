import Foundation

/// A file in one of the district's private places, as a server function named it: a paper in a Board packet, a
/// grievance's paper, a closed-session paper, or a file to remove once its destruction was approved (0362 to 0364).
/// Only the shapes the server hands out are taken, so nothing else in storage can be asked for.
public struct StoredFile: Sendable, Equatable {
    public var bucket: String
    public var path: String
    public var title: String
    public var sha256: String?

    public static let boardBucket = "board-files"
    /// Photos, papers and recordings of an Elevate visit (elv_visit_files).
    public static let visitBucket = "elevate-visit-files"

    /// A person's own file with the district (0873). Every opening is written down before the server names the place.
    public static let personnelBucket = "personnel-files"
    /// The most one of those may be; the place itself turns away anything larger.
    public static let mostPersonnelBytes = 10 * 1024 * 1024

    /// What a candidate sent with an application (0047), read by the people working that application.
    public static let candidateBucket = "candidate-files"

    public init(bucket: String, path: String, title: String = "", sha256: String? = nil) {
        self.bucket = bucket
        self.path = path
        self.title = title
        self.sha256 = sha256
    }

    /// From a reply or a step. Nil when it names no file, or one the phone would not ask for.
    public init?(_ json: JSONValue?) {
        guard let json, let path = json["path"]?.string else { return nil }
        self.init(bucket: json["bucket"]?.string ?? "", path: path, title: json["title"]?.string ?? "",
                  sha256: json["sha256"]?.string?.lowercased())
        guard isStored || sampleName != nil else { return nil }
    }

    /// Whether it is a file of one of the district's private places, at a path of that place's own shape.
    public var isStored: Bool {
        switch bucket {
        case ServerRequests.documentBucket: return ServerRequests.isDocumentPath(path)
        case ServerRequests.photoBucket: return ServerRequests.isPhotoPath(path)
        case Self.boardBucket: return Self.isBoardPath(path)
        case Self.visitBucket: return Self.isVisitPath(path)
        case Self.personnelBucket: return Self.isPersonnelPath(path)
        case Self.candidateBucket: return Self.isCandidatePath(path)
        default: return false
        }
    }

    /// "<org>/<closed or grievance>/<record>/<sha256>.<ext>", nothing else.
    static func isBoardPath(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4, UUID(uuidString: parts[0]) != nil, ["closed", "grievance"].contains(parts[1]), UUID(uuidString: parts[2]) != nil else { return false }
        let file = parts[3].split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        return file.count == 2 && file[0].count == 64 && file[0].allSatisfy { $0.isHexDigit && !$0.isUppercase }
            && ["pdf", "png", "jpg", "jpeg", "docx", "xlsx", "pptx"].contains(file[1])
    }

    /// "<org>/<visit>/<sha256>.<ext>", nothing else.
    static func isVisitPath(_ path: String) -> Bool {
        path.range(of: #"^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{64}\.(pdf|png|jpg|jpeg|heic|webp|m4a|wav|mp3|webm|ogg|mp4|mpeg|aac)$"#,
                   options: .regularExpression) != nil
    }

    /// "<org>/<person>/<sha256>.<ext>", nothing else.
    static func isPersonnelPath(_ path: String) -> Bool {
        path.range(of: #"^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{64}\.(pdf|png|jpg|jpeg|heic|webp|docx)$"#,
                   options: .regularExpression) != nil
    }

    /// "<candidate>/<mark>-<file name>", nothing else.
    static func isCandidatePath(_ path: String) -> Bool {
        path.range(of: #"^[0-9a-f-]{36}/[0-9a-f-]{36}-[A-Za-z0-9._-]{1,80}\.(pdf|png|jpg|jpeg|doc|docx)$"#,
                   options: [.regularExpression, .caseInsensitive]) != nil && !path.contains("..")
    }

    /// One of the demo's own papers ("sample:board-boundary-study.pdf"), served with the website.
    public var sampleName: String? {
        guard path.hasPrefix("sample:") else { return nil }
        let name = String(path.dropFirst(7))
        return name.range(of: #"^[a-z0-9-]+\.(pdf|docx|xlsx|png|jpg|wav)$"#, options: .regularExpression) == nil ? nil : name
    }

    public var ext: String? { path.split(separator: ".").last.map(String.init) }

    /// Whether what came back is the file that was filed. A file with no fingerprint on record can't be checked.
    public func matches(_ hex: String) -> Bool { sha256 == nil || sha256 == hex.lowercased() }
}

/// A district on the public list (public_districts), to open its Board pages.
public struct PublicDistrict: Sendable, Equatable, Identifiable {
    public var slug: String
    public var name: String
    public var city: String
    public var sample: Bool
    public var id: String { slug }

    public static func list(from json: JSONValue) -> [PublicDistrict] {
        (json.array ?? []).compactMap { d in
            guard let slug = d["slug"]?.string, let name = d["name"]?.string else { return nil }
            return PublicDistrict(slug: slug, name: name, city: [d["city"]?.string, d["state"]?.string].compactMap { $0 }.joined(separator: ", "),
                                  sample: d["sample"]?.bool ?? false)
        }
    }
}

/// One of a district's public pages that is open (public_portals): what it is called, and the screen that draws it.
public struct BoardPage: Sendable, Equatable, Identifiable {
    public var key: String
    public var screen: String
    public var name: String
    public var blurb: String
    public var id: String { key }

    /// "records" is drawn by its own view, from the public request functions; the others come described by public_board_screen.
    static let screens = ["board": "Board meetings", "budget": "Budget", "policies": "Policies", "grievance": "Grievance", "trustee": "Trustee", "records": "Records"]

    public static func list(from json: JSONValue) -> [BoardPage] {
        (json["portals"]?.array ?? []).compactMap { p in
            guard p["open"]?.bool == true, let key = p["key"]?.string, let screen = screens[key], let name = p["name"]?.string else { return nil }
            return BoardPage(key: key, screen: screen, name: name, blurb: p["blurb"]?.string ?? "")
        }
    }
}
