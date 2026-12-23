import Foundation

/// One of our made-up papers for the demo (0548). A visitor to the demo uses these and never a file of their own: the
/// server keeps nothing of theirs, and the phone stops it first. They are served with the website and known by fingerprint.
public struct MadeUpFile: Sendable, Equatable, Identifiable {
    public let sha256: String
    public let file: String
    public var id: String { file }

    public init?(sha256: String, file: String) {
        guard StoredFile(bucket: "", path: "sample:" + file).sampleName != nil, sha256.count == 64 else { return nil }
        self.sha256 = sha256.lowercased()
        self.file = file
    }

    /// From made_up_papers.
    public static func list(_ json: JSONValue) -> [MadeUpFile] {
        (json.array ?? []).compactMap { row in
            guard let sha = row["sha256"]?.string, let file = row["file"]?.string else { return nil }
            return MadeUpFile(sha256: sha, file: file)
        }
    }

    public var stored: StoredFile { StoredFile(bucket: "", path: "sample:" + file, title: title, sha256: sha256) }
    public var ext: String { file.split(separator: ".").last.map(String.init) ?? "" }

    /// "Invoice", "Class work mixed up", "Drawing A-101, sheet 2".
    public var title: String {
        var words = String(file.dropLast(ext.count + 1))
        if words.hasPrefix("sample-") { words.removeFirst(7) }
        let parts = words.split(separator: "-").map(String.init)
        if parts.count >= 2, ["a", "c", "e"].contains(parts[0]), Int(parts[1]) != nil {
            return "Drawing \(parts[0].uppercased())-\(parts[1])" + (parts.count > 2 ? ", sheet \(parts[2])" : "")
        }
        if parts.first == "pir" { words = "records request " + parts.dropFirst().joined(separator: " ") }
        words = words.replacingOccurrences(of: "-", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// The ones a place for documents takes, the papers made for it first. office: Word and Excel files too.
    public static func fits(_ files: [MadeUpFile], office: Bool) -> [MadeUpFile] {
        files.filter { $0.ext != "wav" && (office || !["docx", "xlsx", "pptx"].contains($0.ext)) }
            .sorted { a, b in
                let first = (a.file.hasPrefix("sample-"), b.file.hasPrefix("sample-"))
                return first.0 == first.1 ? a.file < b.file : first.0
            }
    }

    /// The fingerprint a stored file's place ends in, "<org>/<sha256>.pdf".
    public static func fingerprint(in path: String) -> String? {
        guard let name = path.split(separator: "/").last else { return nil }
        let parts = name.split(separator: ".")
        guard parts.count == 2, parts[0].count == 64, parts[0].allSatisfy(\.isHexDigit) else { return nil }
        return parts[0].lowercased()
    }

    /// The made-up rows of one sheet, from made_up_rows. Nil when there are none.
    public static func rows(_ json: JSONValue) -> [[String: String]]? {
        guard let rows = json.array, !rows.isEmpty else { return nil }
        return rows.map { row in (row.object ?? [:]).compactMapValues { v in v.string ?? v.number.map { $0 == $0.rounded() ? String(Int($0)) : String($0) } } }
    }
}
