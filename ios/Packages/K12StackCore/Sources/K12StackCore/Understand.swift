import Foundation

/// Understanding by words, ported from the web App's assistant (app/me/assistant.js) so the phone and the web
/// place a sentence the same way. Nothing here calls a model or the network, and nothing here decides anything:
/// it only works out which published offer a sentence is about and which facts the sentence already holds.
public enum Understand {
    // MARK: Which offer

    /// How many of the offer's own phrases the sentence uses.
    public static func score(_ offer: Offer, _ text: String) -> Int {
        offer.say.filter { Words.has(text, $0) }.count
    }

    /// Whether a sentence is shaped like a question rather than a request to do something.
    public static func isQuestion(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasSuffix("?") { return true }
        return Pattern.test("^(am|is|are|do|does|did|have|has|how|what|whats|what's|which|where|who|when|can|could|will|any|check)\\b", trimmed)
    }

    /// The offer a sentence is about: the one whose phrases it uses most. On a tie, a question goes to an
    /// answer and anything else goes to a process, and after that the server's own order decides.
    public static func route(_ text: String, offers: [Offer]) -> Offer? {
        let question = isQuestion(text)
        var best: (offer: Offer, score: Int)?
        for offer in offers {
            let points = score(offer, text)
            guard points > 0 else { continue }
            guard let current = best else {
                best = (offer, points)
                continue
            }
            if points > current.score {
                best = (offer, points)
            } else if points == current.score, offer.kind != current.offer.kind {
                let preferred: Offer.Kind = question ? .answer : .process
                if offer.kind == preferred { best = (offer, points) }
            }
        }
        return best?.offer
    }

    // MARK: Which choice

    /// The choice a person means: its exact label or value, or the one with the most words in common.
    public static func pick(_ choices: [Choice], _ text: String) -> Choice? {
        let said = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return nil }
        if let exact = choices.first(where: { $0.label.lowercased() == said || $0.valueText.lowercased() == said }) {
            return exact
        }
        let words = Words.split(said).filter { $0.count > 2 }
        let scored = choices
            .map { choice in (choice: choice, hits: words.filter { Words.has(choice.label, $0) }.count) }
            .filter { $0.hits > 0 }
            .sorted { $0.hits > $1.hits }
        guard let first = scored.first else { return nil }
        if scored.count == 1 || first.hits > scored[1].hits { return first.choice }
        return nil
    }

    /// The one choice a whole sentence names. The web rule is "exactly one choice has a word in the sentence".
    /// Where several do ("Maintenance supplies" and "Custodial supplies"), the one with the most of its own
    /// words in the sentence wins, and a tie names nothing.
    static func choiceNamed(in text: String, among choices: [Choice]) -> Choice? {
        func ownWords(_ choice: Choice) -> [String] {
            choice.label.lowercased().split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init).filter { $0.count > 3 }
        }
        let hits = choices.filter { choice in
            Words.has(text, choice.label.lowercased()) || ownWords(choice).contains { Words.has(text, $0) }
        }
        if hits.count == 1 { return hits[0] }
        guard hits.count > 1 else { return nil }
        let scored = hits
            .map { choice in (choice: choice, hits: ownWords(choice).filter { Words.has(text, $0) }.count) }
            .sorted { $0.hits > $1.hits }
        return scored[0].hits > scored[1].hits ? scored[0].choice : nil
    }

    /// The campuses a sentence names: one when it is clear, several when it could be more than one, none when it names none.
    /// "The middle of the hall" and "too high" name no campus; "the middle school" does.
    static func campusesNamed(in text: String, among campuses: [Choice]) -> [Choice] {
        let scored = campuses.map { campus -> (campus: Choice, hits: Int) in
            let label = Pattern.replace("\\s*\\((demo|synthetic)\\)$", in: campus.label.lowercased(), with: "")
            let hits = Words.split(label).filter { word in
                guard word.count > 3, word != "school", word != "campus" else { return false }
                if ["middle", "high", "central", "technology", "main", "junior", "senior"].contains(word) {
                    return Pattern.test("\\b\(word)\\s+(school|campus)\\b", text)
                }
                return Words.has(text, word)
            }.count
            return (campus, Words.has(text, label) ? hits + 10 : hits)
        }.filter { $0.hits > 0 }
        let most = scored.map(\.hits).max() ?? 0
        return scored.filter { $0.hits == most }.map(\.campus)
    }

    /// The two choices of a yes or no question, when that is what the list is ("Yes, find a sub" and "No sub needed").
    static func yesOrNo(_ choices: [Choice]) -> (yes: Choice, no: Choice)? {
        guard choices.count == 2, let yes = choices.first(where: { $0.valueText.lowercased() == "yes" }),
              let no = choices.first(where: { $0.valueText.lowercased() == "no" }) else { return nil }
        return (yes: yes, no: no)
    }

    /// A plain yes or no to such a question. The labels' own words don't count one by one: "a sub is needed" shares more
    /// words with "No sub needed" and means the opposite. Nil asks again.
    static func pickYesOrNo(_ pair: (yes: Choice, no: Choice), _ text: String) -> Choice? {
        let said = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for choice in [pair.yes, pair.no] where choice.label.lowercased() == said { return choice }
        if Pattern.test("^(yes|yep|yeah|sure|s[ií])\\b", said) { return pair.yes }
        if Pattern.test("^(no|nope|nah)\\b", said) { return pair.no }
        return nil
    }

    // MARK: Which facts

    static let kinds: [(pattern: String, kind: String)] = [
        ("\\b(cold|freezing|chilly|hot|warm|stuffy|a/?c|air|heat|heater|thermostat)\\b", "HVAC"),
        ("leak|toilet|sink|drain|faucet|flood|water", "Plumbing"),
        ("light|outlet|power|breaker|electric", "Electrical"),
    ]

    /// A kind word to open with when the person is uncomfortable or unwell.
    public static func sorry(_ text: String) -> String {
        if Pattern.test("\\b(cold|freezing|chilly)\\b", text) { return "I'm sorry it's cold in there. " }
        if Pattern.test("\\b(hot|warm|stuffy)\\b", text) { return "I'm sorry it's hot in there. " }
        if Pattern.test("leak|flood", text) { return "I'm sorry about the leak. " }
        if Pattern.test("sick|not feeling", text) { return "I'm sorry you're not feeling well. " }
        return ""
    }

    /// The facts already in what the person said, for the facts this offer asks for.
    public static func extract(
        _ offer: Offer,
        _ text: String,
        choices: [String: [Choice]],
        myRoom: MyRoom? = nil,
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> [String: JSONValue] {
        var facts: [String: JSONValue] = [:]
        let keys = Set(offer.facts.map(\.key))

        for fact in offer.facts {
            if fact.kind == .choice, let list = choices[fact.key], !list.isEmpty {
                // A yes or no is read out of a sentence only when the whole choice is in it.
                let named: Choice? = fact.key == "location_key" && keys.contains("room")
                    ? { $0.count == 1 ? $0[0] : nil }(campusesNamed(in: text, among: list))
                    : yesOrNo(list) == nil
                    ? choiceNamed(in: text, among: list)
                    : list.first { Words.has(text, $0.label.lowercased()) }
                if let named { facts[fact.key] = named.value }
            }
            if fact.kind == .number,
               let match = Pattern.first("\\$\\s*([\\d,]+(?:\\.\\d+)?)|([\\d,]+(?:\\.\\d+)?)\\s*(?:dollars|bucks)", text) {
                let found = (match.count > 1 ? match[1] : nil) ?? (match.count > 2 ? match[2] : nil)
                if let found { facts[fact.key] = .string(found.replacingOccurrences(of: ",", with: "")) }
            }
        }

        if keys.contains("starts") {
            let dates = PlainDates.found(in: text, today: today, calendar: calendar)
            if let first = dates.first {
                facts["starts"] = .string(first)
                if dates.count > 1, let last = dates.last { facts["ends"] = .string(last) }
            }
        }

        if keys.contains("room"), let room = roomNamed(in: text) {
            facts["room"] = .string(room)
        }

        // "My room" is the person's own setting on this phone. It fills in only what the sentence left out, and a room at
        // one campus is never put with another campus they named.
        if keys.contains("room"), let myRoom, MyRoom.mentioned(in: text) {
            let named = facts["location_key"]?.string, campuses = choices["location_key"] ?? []
            let offered = campuses.contains { $0.valueText == myRoom.locationKey }
            if facts["room"] == nil, !myRoom.room.isEmpty, named == nil || named == myRoom.locationKey, offered || campuses.isEmpty {
                facts["room"] = .string(myRoom.room)
            }
            if keys.contains("location_key"), named == nil, offered { facts["location_key"] = .string(myRoom.locationKey) }
        }

        if keys.contains("category"),
           let kind = kinds.first(where: { Pattern.test($0.pattern, text) })?.kind,
           (choices["category"] ?? []).contains(where: { $0.valueText == kind }) {
            facts["category"] = .string(kind)
        }

        if keys.contains("leave_type"), facts["leave_type"] == nil,
           let word = Pattern.first("sick|vacation|personal|jury|bereavement", text)?.first ?? nil,
           let choice = pick(choices["leave_type"] ?? [], word) {
            facts["leave_type"] = choice.value
        }

        if keys.contains("title") {
            if Pattern.test("\\b(cold|freezing|chilly)\\b", text) {
                facts["title"] = .string("Room is too cold")
            } else if Pattern.test("\\b(hot|warm|stuffy)\\b", text), keys.contains("room") {
                facts["title"] = .string("Room is too hot")
            } else {
                var said = Pattern.replace(
                    "^\\s*(please\\s+)?(i\\s+)?(need|want|would like)\\s+(to\\s+)?(order|buy|purchase|get|request|submit|put in|report)?\\s*(a\\s+work\\s?order\\s*(for|to|that|about)?)?\\s*",
                    in: text, with: "")
                said = Pattern.replace("[.!?]+$", in: said, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !said.isEmpty { facts["title"] = .string(Words.capitalizedFirst(said)) }
            }
        }

        // An answer's free-text fact (the stock item) is whatever the sentence names beyond the question itself.
        if offer.kind == .answer {
            for fact in offer.facts where fact.kind == .text && facts[fact.key] == nil {
                let named = choices.values.flatMap { $0 }.filter { choice in facts.values.contains(choice.value) }
                if let subject = subject(of: text, offer: offer, named: named) { facts[fact.key] = .string(subject) }
            }
        }

        return facts.filter { !$0.value.isBlank }
    }

    /// Places people name in a sentence. The website's assistant has the same list (PLACES, app/me/assistant.js).
    static let places = "gym|cafeteria|library|front office|main office|restroom|bathroom|hallway|kitchen|auditorium|playground|parking lot|lobby|stairwell|computer lab|science lab|band hall|locker room|weight room|workroom|boiler room|(?:nurse'?s?'?|teachers?'?|staff) (?:office|lounge|room)"

    /// A room or area the sentence names. "Room 204" and "rm B" are rooms; the "room" in "my room today" is not, and "in my
    /// room by the kitchen" is their room.
    static func roomNamed(in text: String) -> String? {
        let text = text.replacingOccurrences(of: "\u{2019}", with: "'")
        let inMine = Pattern.test("(^|\\b(in|inside|of)\\s+)my\\s+(classroom|room|office)\\b", text)
        for match in Pattern.all("\\b(?:\(places)|(?:room|rm\\.?)\\s*([\\w-]+))\\b", text) {
            guard let whole = match.first ?? nil else { continue }
            guard match.count > 1, let name = match[1] else {
                if inMine { continue }
                return whole
            }
            if name.rangeOfCharacter(from: .decimalDigits) != nil { return whole }
            // "Room B" is a room; the "room is" of "my room is cold" is not, nor the "room I" of "the room I'm in"
            if name.count == 1, name.lowercased() != "i" { return whole }
        }
        return nil
    }

    // Words that are part of asking, not part of what is asked about.
    static let small: Set<String> = [
        "how", "many", "much", "what", "whats", "are", "the", "our", "does", "have", "has", "there", "for", "and",
        "right", "now", "number", "count", "any", "total", "currently", "today", "that", "need", "still", "left",
        "did", "were", "was", "this", "with", "check", "please", "tell", "show", "you", "can", "could", "would",
        "should", "will", "which", "where", "when", "who", "been", "about", "from", "all", "some", "more", "enough",
        "got", "get", "low", "running", "short", "out", "item", "items", "anything", "something", "stack", "k12",
        "ask", "let", "know", "want", "see", "find", "look", "kind", "kinds", "they", "them", "its", "it's",
        "i'm", "we're", "not", "yet", "too", "also", "just", "really", "going", "getting", "these", "those", "into",
    ]

    /// What a question is about once the offer's own phrases, the choices already found and the asking words
    /// are taken away. "Do we have any air filters on hand" leaves "air filters".
    static func subject(of text: String, offer: Offer, named: [Choice]) -> String? {
        var rest = " " + text.lowercased() + " "
        let phrases = (offer.say + named.map { $0.label.lowercased() }).sorted { $0.count > $1.count }
        for phrase in phrases where !phrase.isEmpty {
            let escaped = NSRegularExpression.escapedPattern(for: phrase)
            rest = Pattern.replace("(^|[^a-z0-9])\(escaped)(?=[^a-z0-9]|$)", in: rest, with: "$1 ")
        }
        let namedWords = Set(named.flatMap { Words.split($0.label) })
        let words = rest
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'-")).inverted)
            .filter { $0.count > 2 && !small.contains($0) && !namedWords.contains($0) }
        let subject = words.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return subject.isEmpty ? nil : subject
    }

    // MARK: An answer to one question

    /// What a reply means for the fact that was asked. Nil when the reply does not answer it.
    public static func accept(
        _ reply: String,
        for fact: Fact,
        choices: [Choice],
        today: Date = Date(),
        calendar: Calendar = .current
    ) -> JSONValue? {
        let said = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return nil }
        switch fact.kind {
        case .choice:
            if let pair = yesOrNo(choices) { return pickYesOrNo(pair, said)?.value }
            return pick(choices, said)?.value
        case .number:
            let plain = said.replacingOccurrences(of: ",", with: "")
            guard let found = Pattern.first("\\d+(\\.\\d+)?", plain)?.first ?? nil else { return nil }
            return .string(found)
        case .date:
            guard let first = PlainDates.found(in: said, today: today, calendar: calendar).first else { return nil }
            return .string(first)
        case .text:
            return .string(String(said.prefix(200)))
        }
    }

    /// Words that mean "drop it".
    public static func isCancel(_ text: String) -> Bool {
        Pattern.test("^\\s*(cancel|never ?mind|stop|forget it)\\b", text)
    }

    /// Words that mean "send it", said to a request that has been read back. A yes with a second thought in it
    /// ("okay but change the room") is not a yes.
    public static func isYes(_ text: String) -> Bool {
        Pattern.test("^\\s*(yes|yep|yeah|send|submit|ok|okay|go ahead)\\b", text)
            && !Pattern.test("\\b(no|not|don'?t|change|edit|wait|cancel|but|except|instead)\\b", text)
    }

    // MARK: "How many" questions

    /// Whether a sentence asks for a number rather than for something to be done.
    public static func asksCount(_ text: String) -> Bool {
        Pattern.test("\\b(how many|how much|number of|count of|what(?:'s| is| are) (?:my|the|our))\\b", text)
    }

    static let countSmall: Set<String> = [
        "how", "many", "much", "what", "whats", "are", "the", "our", "does", "have", "has", "there", "for", "and",
        "right", "now", "number", "count", "any", "total", "currently", "today", "that", "need", "still", "left",
        "did", "were", "was", "this", "with",
    ]

    static func countWords(_ text: String) -> [String] {
        Words.split(text).filter { $0.count > 2 && !countSmall.contains($0) }.map(Words.stem)
    }

    /// The published measures a "how many" question is about: one when it is clear, up to three on a tie.
    /// A word that is the measure's own (in its label and not in its group's name) counts three times.
    public static func measures(for text: String, among items: [Measure]) -> [Measure] {
        guard asksCount(text) else { return [] }
        let words = Array(Set(countWords(text)))
        let scored = items
            .map { item -> (item: Measure, points: Int) in
                let label = countWords(item.label), group = countWords(item.group)
                let own = words.filter { label.contains($0) && !group.contains($0) }.count
                let either = words.filter { label.contains($0) || group.contains($0) }.count
                return (item, 3 * own + either)
            }
            .filter { $0.points > 0 }
            .sorted { $0.points > $1.points }
        guard let top = scored.first else { return [] }
        return scored.filter { $0.points == top.points }.prefix(3).map { $0.item }
    }
}

/// A number a stack already publishes for this person (my_measures, Core 0209). The app counts nothing itself.
public struct Measure: Sendable, Equatable, Identifiable {
    public var id: String
    public var label: String
    public var group: String
    public var value: String
    public var link: String?

    public init(id: String, label: String, group: String, value: String, link: String? = nil) {
        self.id = id
        self.label = label
        self.group = group
        self.value = value
        self.link = link
    }

    public static func list(from reply: JSONValue) -> [Measure] {
        guard reply["allowed"]?.bool != false else { return [] }
        return (reply["items"]?.array ?? []).compactMap { item in
            guard let id = item["id"]?.string, let label = item["label"]?.string else { return nil }
            return Measure(id: id, label: label, group: item["group"]?.string ?? "", value: item["value"]?.text ?? "",
                           link: item["link"]?.string)
        }
    }
}
