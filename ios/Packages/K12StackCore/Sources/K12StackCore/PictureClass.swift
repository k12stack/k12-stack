import Foundation

// The picture view for young children (0692): a badge or a picture instead of a sign-in, and today's class work, one thing at a
// time. The website has the same at /class (app/class/class.js, app/class/words.js), over the same ten server functions, which are
// the only ones a child's word opens. No screen here, so it is tested without a phone.

public enum PictureClass {
    // MARK: Words

    /// What the view says, by the website's own names for each line.
    public static func say(_ key: String, _ language: AppLanguage) -> String {
        guard let said = PictureClassWords.said[key], said.count == 2 else { return key }
        return language == .spanish ? said[1] : said[0]
    }

    /// What the server answered, in the child's language when there is one.
    public static func reason(_ words: String?, _ language: AppLanguage) -> String {
        let words = words ?? "That didn't work. Try again."
        return language == .spanish ? PictureClassWords.reasons[words] ?? words : words
    }

    // MARK: What the server answers

    /// A picture with its word: an animal, a thing, and never a photo of a child.
    public struct Icon: Sendable, Equatable, Identifiable, Hashable {
        public var key: String
        public var icon: String
        public var english: String
        public var spanish: String
        /// A first name, only where the district shows names.
        public var name: String?
        public var id: String { key }

        init?(json: JSONValue?) {
            guard let json, let icon = json["icon"]?.string, let en = json["en"]?.string else { return nil }
            key = json["key"]?.string ?? en
            self.icon = icon
            english = en
            spanish = json["es"]?.string ?? en
            name = LearningScreens.text(json["name"])
        }

        public func word(_ language: AppLanguage) -> String { language == .spanish ? spanish : english }
        public func label(_ language: AppLanguage) -> String { name ?? word(language) }

        static func list(_ json: JSONValue?) -> [Icon] { (json?.array ?? []).compactMap { Icon(json: $0) } }
    }

    /// What any of the doors may answer: in, over, wrong, wait.
    public struct Answer: Sendable, Equatable {
        public var allowed: Bool
        /// The device or the session is worth nothing any more: go back to the first screen.
        public var over: Bool
        public var reason: String?
        /// The child's word, held in memory alone.
        public var session: String?
        public var needsTwo: Bool
        /// The two pictures were wrong, or have to wait a little: the child stays on that screen.
        public var stays: Bool
        public var pictures: [Icon]
        public var faces: [Icon]
        public var id: String?

        public init(json: JSONValue) {
            allowed = json["allowed"]?.bool ?? false
            over = json["over"]?.bool ?? false
            reason = json["reason"]?.string
            session = PictureClass.word(json["session"]?.string)
            needsTwo = json["needs"]?.bool ?? false
            stays = (json["wrong"]?.bool ?? false) || (json["wait"]?.number != nil)
            pictures = Icon.list(json["pictures"])
            faces = json["tap"]?.bool == false ? [] : Icon.list(json["faces"])
            id = json["id"]?.string
        }
    }

    /// A teacher's picture on a piece of work or a question.
    public struct Picture: Sendable, Equatable, Identifiable, Hashable {
        public var id: String
        public var words: String?
        /// One of the demo's own pictures, served with the website.
        public var sample: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.string else { return nil }
            self.id = id
            words = LearningScreens.text(json["words"])
            if let url = json["url"]?.string, url.hasPrefix("/app/samples/") {
                let name = "sample:" + String(url.dropFirst(13))
                sample = StoredFile(bucket: "", path: name).sampleName == nil ? nil : name
            }
        }

        static func list(_ json: JSONValue?) -> [Picture] { (json?.array ?? []).compactMap { Picture(json: $0) } }
    }

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: String
        public var title: String
        public var words: String?
        public var isQuiz: Bool
        public var pictures: [Picture]
        public var done: Bool
        /// Sent back to do again, with what the teacher said.
        public var again: Bool
        public var note: String?

        init?(json: JSONValue) {
            guard let id = json["id"]?.string, let title = json["title"]?.string else { return nil }
            self.id = id
            self.title = title
            words = LearningScreens.text(json["words"])
            isQuiz = json["quiz"]?.bool ?? false
            pictures = Picture.list(json["pictures"])
            done = json["done"]?.bool ?? false
            again = json["again"]?.bool ?? false
            note = LearningScreens.text(json["note"])
        }

        public mutating func finish() {
            done = true
            again = false
            note = nil
        }
    }

    public enum Way: String, Sendable, CaseIterable, Identifiable {
        case draw, photo, voice
        public var id: String { rawValue }
        /// What the server calls it.
        public var kind: String { self == .draw ? "drawing" : rawValue }
        /// The demo's own file in place of what a visitor would make.
        public var sample: (path: String, ext: String) {
            switch self {
            case .draw: return ("sample:class-child-drawing.png", "png")
            case .photo: return ("sample:class-work-number-lines.jpg", "jpg")
            case .voice: return ("sample:class-child-tune.wav", "wav")
            }
        }
    }

    public struct Today: Sendable, Equatable {
        public var me: Icon?
        public var name: String?
        public var ways: [Way]
        /// The demo, a private copy of it or a practice district: nothing of a visitor's is taken.
        public var madeUp: Bool
        public var items: [Item]

        public init(json: JSONValue) {
            me = Icon(json: json["me"])
            name = LearningScreens.text(json["name"])
            var ways: [Way] = [.draw]
            if json["photo"]?.bool == true { ways.append(.photo) }
            if json["voice"]?.bool == true { ways.append(.voice) }
            self.ways = ways
            madeUp = json["made_up"]?.bool ?? false
            items = (json["items"]?.array ?? []).compactMap { Item(json: $0) }
        }

        /// The piece to show first: one sent back, then the first not done, then the first.
        public var first: Int { items.firstIndex { $0.again } ?? items.firstIndex { !$0.done } ?? 0 }

        /// The next piece still to do after this one, going round. Nil when every one is done.
        public func next(after index: Int) -> Int? {
            guard !items.isEmpty else { return nil }
            return (1...items.count).map { (index + $0) % items.count }.first { !items[$0].done }
        }

        public var allDone: Bool { items.allSatisfy(\.done) }
    }

    public struct Choice: Sendable, Equatable, Identifiable {
        public var id: String
        public var words: String
        public var value: JSONValue
        public var symbol: String?
    }

    public struct Question: Sendable, Equatable, Identifiable {
        public var id: String
        public var words: String
        public var pictures: [Picture]
        public var isTrueFalse: Bool
        private var given: [Choice]

        init?(json: JSONValue) {
            guard let id = json["id"]?.string, let kind = json["kind"]?.string, ["choice", "true_false"].contains(kind) else { return nil }
            self.id = id
            words = LearningScreens.text(json["words"]) ?? ""
            pictures = Picture.list(json["pictures"])
            isTrueFalse = kind == "true_false"
            given = (json["choices"]?.array ?? []).compactMap { c in
                guard let id = c["id"], let key = id.string else { return nil }
                return Choice(id: key, words: c["words"]?.string ?? "", value: id, symbol: nil)
            }
            if !isTrueFalse && given.isEmpty { return nil }
        }

        public func choices(_ language: AppLanguage) -> [Choice] {
            guard isTrueFalse else { return given }
            return [Choice(id: "true", words: PictureClass.say("true", language), value: .bool(true), symbol: "hand.thumbsup.fill"),
                    Choice(id: "false", words: PictureClass.say("false", language), value: .bool(false), symbol: "hand.thumbsdown.fill")]
        }

        public static func list(_ json: JSONValue) -> [Question] { (json["questions"]?.array ?? []).compactMap { Question(json: $0) } }
    }

    // MARK: Small decisions

    /// What a camera or a scanner read, when it is a class badge; nil for anything else.
    public static func badge(in read: String) -> String? {
        let code = String(read.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) })
        return code.range(of: "^K12P[0-9A-F]{32}[A-Z2-9]{32}\\z", options: .regularExpression) == nil ? nil : code
    }

    /// A device's or a session's word: 96 small letters and digits, or nothing.
    public static func word(_ text: String?) -> String? {
        guard let text, text.range(of: "^[0-9a-f]{96}\\z", options: .regularExpression) != nil else { return nil }
        return text
    }

    /// Two pictures picked, in any order; a third takes the place of the first.
    public static func pick(_ have: [String], _ key: String) -> [String] {
        have.contains(key) ? have.filter { $0 != key } : Array((have + [key]).suffix(2))
    }

    /// The most a child may record, in seconds.
    public static let voiceMost = 60

    // MARK: What is asked

    public static func faces(_ device: String) -> JSONValue { .object(["p_device": .string(device)]) }
    public static func tap(_ device: String, icon: String, two: [String]?) -> JSONValue {
        .object(["p_device": .string(device), "p_icon": .string(icon), "p_password": two.map { keys in JSONValue.array(keys.map { JSONValue.string($0) }) } ?? JSONValue.null])
    }
    public static func badge(_ code: String, device: String?) -> JSONValue {
        .object(["p_code": .string(code), "p_device": device.map { JSONValue.string($0) } ?? JSONValue.null])
    }
    public static func session(_ session: String, item: String? = nil) -> JSONValue {
        var args: [String: JSONValue] = ["p_session": .string(session)]
        if let item { args["p_item"] = .string(item) }
        return .object(args)
    }
    public static func turnIn(_ session: String, item: String, file: String) -> JSONValue {
        .object(["p_session": .string(session), "p_item": .string(item), "p_files": .array([.string(file)])])
    }
    public static func answers(_ session: String, item: String, _ answers: [String: JSONValue]) -> JSONValue {
        .object(["p_session": .string(session), "p_item": .string(item), "p_answers": .object(answers)])
    }
    /// The demo's own file, written down in place of what a visitor made.
    public static func sample(_ session: String, item: String, way: Way, sha256: String, bytes: Int) -> JSONValue {
        .object(["p_session": .string(session), "p_item": .string(item), "p_kind": .string(way.kind), "p_ext": .string(way.sample.ext),
                 "p_sha256": .string(sha256), "p_bytes": .number(Double(bytes)), "p_seconds": way == .voice ? JSONValue.number(3) : JSONValue.null])
    }
    /// What picture-files takes: the bytes, and never where they should go.
    public static func made(_ session: String, item: String, way: Way, data: Data, seconds: Int?) -> JSONValue {
        .object(["session": .string(session), "item": .string(item), "kind": .string(way.kind),
                 "seconds": seconds.map { JSONValue.number(Double(min(max($0, 1), voiceMost))) } ?? JSONValue.null, "data": .string(data.base64EncodedString())])
    }
    public static func see(_ session: String, picture: String) -> JSONValue { .object(["session": .string(session), "file": .string(picture)]) }
}

// MARK: - Badges to print

extension Paper {
    /// One badge of a class (0692): a picture, its word, the square code, and a first name only when the server sent one.
    public struct Badge: Sendable, Equatable, Identifiable {
        public var icon: String
        public var word: String
        public var name: String?
        public var code: String
        public var id: String { code }

        init?(json: JSONValue) {
            guard let icon = json["icon"]?.string, let word = json["en"]?.string, let code = json["code"]?.string.flatMap(PictureClass.badge(in:)) else { return nil }
            self.icon = icon
            self.word = word
            self.code = code
            name = LearningScreens.text(json["name"])
        }
    }

    /// The badges on this paper, when it is a sheet of them.
    public var badges: [Badge] {
        blocks.flatMap { block -> [Badge] in
            if case let .badges(list) = block { return list }
            return []
        }
    }
}
