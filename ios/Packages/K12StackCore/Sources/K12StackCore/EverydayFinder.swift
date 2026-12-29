import Foundation

// Home for everyday staff, and search as the person types. The website has the same two: app/tiers.js says who gets the
// everyday order, and the end of app/me/places.js finds things by the words people use. app/tests/ios.test.mjs fails when
// the lists here and there differ. Nothing here opens or refuses a screen: the server decides who may see and do what.

/// Who starts on the everyday order of Home, and the help everyone has.
public enum Everyday {
    /// The switch, the same as the website's: false puts everyday staff back on the full order.
    public static let menu: Bool = true

    // start of everyday staff
    static let campus: Set<String> = ["Teacher", "Instructional Aide", "Substitute", "Counselor", "Administrative Assistant", "Attendance Clerk"]
    static let leads: Set<String> = ["Manager", "Assistant Director", "Director", "Principal", "Assistant Principal", "Chief", "Superintendent"]
    static let field: String = "\\b(teacher|coach|counselor|aide|paraprofessional|librarian|nurse|custodian|driver|monitor|mechanic|technician|electrician|plumber|carpenter|painter|groundskeeper|cook|substitute)\\b"
    static let leadTitle: String = "\\b(supervisor|manager|director|chief)\\b"
    // end of everyday staff

    /// Whether this person works in a classroom, an office at a school, a bus or a building, and leads no department.
    /// who: the server's whoami(). A person nobody can place keeps the full order.
    public static func isEveryday(_ who: JSONValue, menu: Bool = Everyday.menu) -> Bool {
        guard menu, let person = who["person"], !person.isNull else { return false }
        let level: Double = person["level"]?.number ?? 9
        guard level <= 2 else { return false }
        if let until = who["architect_until"], !until.isNull { return false }
        if let chief = who["chief_of"]?.array, !chief.isEmpty { return false }
        let base: [String] = (who["roles"]?.array ?? []).compactMap { (role: JSONValue) -> String? in
            role["base"]?.string ?? role["role"]?.string
        }
        if base.contains(where: { leads.contains($0) }) { return false }
        if base.contains(where: { campus.contains($0) }) { return true }
        let title: String = person["title"]?.string ?? ""
        let known: String = title.isEmpty ? who["role_label"]?.string ?? "" : title
        let job: String = known.components(separatedBy: ",").first ?? ""
        return Pattern.test(field, job) && !Pattern.test(leadTitle, title)
    }

    static let helpScreens: [String] = ["My tickets", "How-to guides", "Directory", "Forms", "District policies"]

    /// Help and people, as the website lists them, from the person's own screens.
    public static func help(in areas: [AppArea]) -> [AppArea.Screen] {
        let own: [AppArea.Screen] = areas.flatMap { $0.screens }.filter { $0.stack == "campus" }
        return helpScreens.compactMap { (name: String) -> AppArea.Screen? in own.first { $0.screen == name } }
    }
}

/// Search as the person types: what they may ask for and the screens they have, by the words people really use. It searches
/// only the lists it is given, the server's own (my_processes and my_app_areas), so a word never leads to a closed screen.
public enum EverydayFinder {
    /// A place on the phone that isn't one of the server's screens.
    public enum Place: String, Sendable, Equatable, CaseIterable {
        case today = "go:today"
        case numbers = "go:numbers"
        case requests = "go:requests"
        case tools = "go:tools"

        public var name: String {
            switch self {
            case .today: return "My to-dos"
            case .numbers: return "My Dashboard"
            case .requests: return "My requests"
            case .tools: return "All tools"
            }
        }

        public var hint: String {
            switch self {
            case .today: return "Everything that needs you"
            case .numbers: return "Your goals and how your work is going"
            case .requests: return "Where each request you sent stands"
            case .tools: return "Every screen you have"
            }
        }
    }

    public enum Target: Sendable, Equatable {
        case ask(Offer)
        case place(Place)
        case screen(AppArea.Screen)
    }

    /// One thing the person can find.
    public struct Entry: Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var hint: String
        public var words: [String]
        public var target: Target
        /// The app's own words, which have Spanish. A screen's name comes from the server and is shown as it came.
        public var isOwnWords: Bool

        public init(id: String, name: String, hint: String, words: [String] = [], target: Target, isOwnWords: Bool = true) {
            self.id = id
            self.name = name
            self.hint = hint
            self.words = words
            self.target = target
            self.isOwnWords = isOwnWords
        }
    }

    /// What the box shows for the letters so far.
    public struct Found: Sendable, Equatable {
        public var entries: [Entry]
        /// Nothing has that name, so these are the closest.
        public var isClosest: Bool
    }

    /// Everyday words and what they mean: ask:<a request>, go:<a place>, or stack/Screen.
    // start of everyday words
    static let say: [(words: String, to: [String])] = [
        ("pay stub|pay stubs|paystub|paycheck|payslip|payday|paid|salary|wages|w2|w-2|direct deposit|pay", ["go:pay", "campus/My day"]),
        ("sick|sick day|sick days|leave|leave balance|pto|vacation|day off|time off|personal day|absence|out tomorrow|bereavement|jury duty", ["ask:people.absence", "go:pay", "campus/Absences"]),
        ("sub|subs|substitute|substitutes|coverage", ["ask:people.absence", "campus/Subs", "campus/Sub jobs", "hr/Substitutes"]),
        ("work order|work orders|repair|repairs|fix|broken|leak|maintenance|lights|air conditioning|ac|heat|hot|cold|door|toilet|custodian", ["ask:facilities.request", "work_orders/Work orders", "campus/My requests"]),
        ("ticket|tickets|help desk|helpdesk|it|computer|laptop|chromebook|printer|projector|wifi|wi-fi|internet|password|tech|technology", ["ask:technology.request", "campus/My tickets", "technology/Tickets"]),
        ("bus|buses|trip|trips|field trip|charter|transportation|driver", ["ask:transportation.trip", "transportation/Trips", "transportation/My bus"]),
        ("appraisal|appraisals|evaluation|t-tess|ttess|observation|walkthrough|coaching|growth|goals", ["elevate/My appraisal", "elevate/Growth plan", "elevate/Visits", "elevate/Overview"]),
        ("buy|order|purchase|requisition|supplies|po", ["ask:procurement.requisition", "business_office/Requisitions", "technology/Purchasing"]),
        ("clock in|clock out|time clock|timesheet|timesheets|hours|overtime|comp time|extra duty", ["campus/My HR", "hr/My HR", "go:pay"]),
        ("attendance|roll|absent|tardy", ["student_records/Attendance"]),
        ("grades|gradebook|grading", ["learning/Gradebook", "learning/Grade work"]),
        ("class|classes|roster|lesson", ["learning/My classes", "learning/Course pages"]),
        ("phone number|email address|staff list|coworker|who is|directory|extension", ["campus/Directory"]),
        ("training|professional development|pd|course|certificate|session|workshop|transcript|credit hours", ["campus/Training", "campus/My courses"]),
        ("insurance|benefits|health plan|enrollment", ["campus/My benefits"]),
        ("policy|policies|handbook|rules", ["campus/District policies"]),
        ("form|forms|paperwork", ["campus/Forms"]),
        ("how do i|guide|guides|help", ["campus/How-to guides"]),
        ("my request|my requests|status|where is my|waiting", ["go:requests", "campus/My requests"]),
        ("to do|to-do|todo|today|tasks|due", ["go:today"]),
        ("numbers|dashboard|measures|goals", ["go:numbers"]),
        ("job|jobs|apply|transfer|opening", ["hr/Jobs", "campus/My job"]),
        ("safety|unsafe|hazard", ["safety/Report a problem"]),
        ("tools|apps|other systems|links|all tools", ["go:tools"]),
    ]
    // end of everyday words

    static let go: String = "^\\s*(?:please\\s+|can you\\s+|could you\\s+|i (?:want|need) to\\s+)*(open|go to|take me to|show(?: me)?|bring up|pull up|see|view|look at|find|where (?:is|are)|check)\\b\\s*"
    static let small: Set<String> = ["the", "a", "an", "my", "our", "all", "to", "of", "and", "in", "for", "on", "screen", "page", "stack", "list", "please", "any", "are", "is"]

    /// What the person may ask for, in the order the buttons come. Buying is found by typing, not a button.
    static let asks: [(key: String, name: String)] = [
        ("people.absence", QuickAction.timeOff.words),
        ("facilities.request", QuickAction.fixRoom.words),
        ("technology.request", QuickAction.techHelp.words),
        ("transportation.trip", QuickAction.bus.words),
        ("procurement.requisition", "Buy something"),
    ]

    /// Everything this person can find. offers and areas are the server's own lists for them; places are the ones that lead
    /// somewhere just now.
    public static func index(offers: [Offer], areas: [AppArea], places: [Place] = []) -> [Entry] {
        var out: [Entry] = []
        var seen: Set<String> = []
        func put(_ entry: Entry) {
            if seen.insert(entry.id).inserted { out.append(entry) }
        }
        for ask in asks {
            guard let offer = offers.first(where: { $0.kind == .process && $0.key == ask.key }) else { continue }
            put(Entry(id: "ask:\(ask.key)", name: ask.name, hint: "Ask for it", words: offer.say, target: .ask(offer)))
        }
        // Pay and leave open the person's own screen for them, when they have it.
        for ready in QuickAction.ready(offers: [], areas: areas) {
            guard case let .show(screen) = ready.target else { continue }
            put(Entry(id: "go:pay", name: "My time and pay", hint: "Your leave, hours and pay stubs", target: .screen(screen)))
        }
        for place in places {
            put(Entry(id: place.rawValue, name: place.name, hint: place.hint, target: .place(place)))
        }
        for area in areas {
            for screen in area.screens {
                put(Entry(id: screen.id, name: screen.title.isEmpty ? screen.screen : screen.title, hint: area.name,
                          words: [area.name], target: .screen(screen), isOwnWords: false))
            }
        }
        return out
    }

    /// How well the everyday words fit what was typed, for each line of the table that fits at all.
    private static func meant(_ said: String) -> [(to: [String], points: Int)] {
        say.compactMap { (row: (words: String, to: [String])) -> (to: [String], points: Int)? in
            var best: Int = 0
            for word in row.words.components(separatedBy: "|") {
                if word == said {
                    best = max(best, 100)
                } else if " \(said) ".contains(" \(word) ") {
                    best = max(best, 60 + word.count)
                } else if said.count > 2, word.hasPrefix(said) {
                    best = max(best, 40)
                }
            }
            return best > 0 ? (to: row.to, points: best) : nil
        }
    }

    /// The best matches for what is in the box so far, at most `most`. None when nothing fits.
    public static func search(_ all: [Entry], _ text: String, most: Int = 6) -> [Entry] {
        let said: String = plain(Pattern.replace(go, in: text.lowercased(), with: ""), keepsDash: true)
        guard said.count >= 2 else { return [] }
        var score: [Int: Int] = [:]
        func add(_ index: Int, _ points: Int) {
            if points > score[index] ?? 0 { score[index] = points }
        }
        for row in meant(said) {
            for (place, id) in row.to.enumerated() {
                if let index = all.firstIndex(where: { $0.id == id }) { add(index, row.points - place) }
            }
        }
        let parts: [String] = said.components(separatedBy: " ").filter { !$0.isEmpty && !small.contains($0) }
        for (index, entry) in all.enumerated() {
            let name: String = entry.name.lowercased()
            if name == said {
                add(index, 110)
            } else if name.hasPrefix(said) {
                add(index, 90)
            } else if said.count > 2, name.contains(said) {
                add(index, 70)
            } else if !parts.isEmpty {
                let own: [String] = split(name)
                let more: [String] = split(entry.words.joined(separator: " "))
                let hit: Int = parts.filter { part in own.contains { $0.hasPrefix(part) || stem($0) == stem(part) } }.count
                let near: Int = parts.filter { part in part.count > 2 && more.contains { $0.hasPrefix(part) } }.count
                if hit == parts.count {
                    add(index, 60)
                } else if hit > 0, hit + near == parts.count {
                    add(index, 55)
                } else if near == parts.count {
                    add(index, 30)
                }
            }
        }
        let best: [(key: Int, value: Int)] = score.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
        return best.prefix(most).map { all[$0.key] }
    }

    /// When nothing fits: the two or three things closest to it, by the letters they share, then what people ask for most.
    public static func closest(_ all: [Entry], _ text: String, most: Int = 3) -> [Entry] {
        let said: Set<String> = pairs(text)
        var near: [(index: Int, like: Double)] = []
        for (index, entry) in all.enumerated() {
            let own: Set<String> = pairs(entry.name)
            let size: Int = max(1, own.count * said.count)
            let like: Double = Double(said.intersection(own).count) / Double(size).squareRoot()
            if like >= 0.45 { near.append((index: index, like: like)) }
        }
        near.sort { $0.like == $1.like ? $0.index < $1.index : $0.like > $1.like }
        var out: [Entry] = []
        var seen: Set<String> = []
        for entry in near.map({ all[$0.index] }) + all.filter({ $0.id.hasPrefix("ask:") }) + all where out.count < most {
            if seen.insert(entry.id).inserted { out.append(entry) }
        }
        return out
    }

    /// What to show for the letters so far. Nil before two letters, and for a short word that fits nothing yet.
    public static func found(_ all: [Entry], _ text: String) -> Found? {
        let typed: String = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed.count >= 2 else { return nil }
        let hits: [Entry] = search(all, typed)
        if !hits.isEmpty { return Found(entries: hits, isClosest: false) }
        guard typed.count > 3 else { return nil }
        let near: [Entry] = closest(all, typed)
        return near.isEmpty ? nil : Found(entries: near, isClosest: true)
    }

    // MARK: Pieces

    /// Lower-case letters and numbers with one space between words. Everything else is a space.
    private static func plain(_ text: String, keepsDash: Bool = false) -> String {
        let kept: [Character] = text.lowercased().map { (c: Character) -> Character in
            (c.isASCII && (c.isLetter || c.isNumber)) || (keepsDash && c == "-") ? c : " "
        }
        return String(kept).components(separatedBy: " ").filter { !$0.isEmpty }.joined(separator: " ")
    }

    private static func split(_ text: String) -> [String] {
        plain(text).components(separatedBy: " ").filter { !$0.isEmpty }
    }

    /// "classes" keeps its first s, and "class" keeps both. The website's places.js does the same.
    private static func stem(_ word: String) -> String {
        if word.hasSuffix("ies") { return String(word.dropLast(3)) + "y" }
        if word.count > 1, word.hasSuffix("s"), !word.hasSuffix("ss") { return String(word.dropLast()) }
        return word
    }

    /// Each two letters side by side, with a space at both ends.
    private static func pairs(_ text: String) -> Set<String> {
        let letters: [Character] = Array(" \(plain(text)) ")
        guard letters.count > 1 else { return [] }
        return Set((0..<(letters.count - 1)).map { String(letters[$0...($0 + 1)]) })
    }
}
