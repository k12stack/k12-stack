import Foundation

/// A request or question that is part way through: what was said, what is known so far, and what is still open.
public struct Pending: Sendable, Equatable {
    public var offer: Offer
    /// The person's own first sentence. It is sent with the request, as on the web.
    public var said: String
    public var facts: [String: JSONValue]
    public var choices: [String: [Choice]]
    /// The fact being asked for now, if any.
    public var asking: String?
    /// Said once, before the first question or the check card.
    public var lead: String
    /// Whether the stack's own checks let it be sent. False until a check card says so.
    public var ready: Bool
    /// The person's own rooms, as the stack answered (0770). Empty until a sentence points at "my room".
    public var ownRooms: [Choice] = []
    /// The room is the person's own, so it is said as "your room 204". It changes the words and nothing else.
    public var inOwnRoom = false
    /// The campus was filled in from what is on file, not named. One they name later replaces it.
    public var campusOnFile = false
    /// Opened from a button that says "my room", before the problem is known.
    public var expectsOwnRoom = false

    public init(offer: Offer, said: String, facts: [String: JSONValue] = [:], choices: [String: [Choice]] = [:],
                asking: String? = nil, lead: String = "", ready: Bool = false) {
        self.offer = offer
        self.said = said
        self.facts = facts
        self.choices = choices
        self.asking = asking
        self.lead = lead
        self.ready = ready
    }

    public var askingFact: Fact? {
        asking.flatMap { offer.fact($0) }
    }
}

/// One question back to the person, with the choices to pick from when the fact has them.
public struct Question: Sendable, Equatable {
    public var text: String
    public var fact: Fact
    public var choices: [Choice]

    public init(text: String, fact: Fact, choices: [Choice] = []) {
        self.text = text
        self.fact = fact
        self.choices = choices
    }
}

/// What the assistant comes back with after a sentence.
public enum Turn: Sendable, Equatable {
    /// A stack answered. Nothing was changed.
    case answer(AnswerReply, Offer)
    /// One more thing is needed.
    case ask(Question, Pending)
    /// Everything is known. Nothing is sent until the person says send.
    case check(CheckCard, lead: String, Pending)
    /// The person said send and the stack took it, or refused it.
    case sent(SentResult)
    /// Numbers the person's stacks already publish for them.
    case measures([Measure])
    /// The sentence was not placed. The text says what can be asked.
    case unknown(String)
    /// The server said no, or could not be reached.
    case refused(String)
    /// The person dropped it.
    case dropped(String)
}

/// The assistant: it places a sentence on something a stack published for this person, asks only for what is
/// missing, and hands everything else to the server. It decides nothing and stores nothing. What a person may
/// ask, see or send is decided by the server, as that person, on every call.
public struct Assistant: Sendable {
    public var server: any ServerTransport
    public var myRoom: MyRoom?
    public var calendar: Calendar
    var now: @Sendable () -> Date

    public init(server: any ServerTransport, myRoom: MyRoom? = nil, calendar: Calendar = .current,
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.server = server
        self.myRoom = myRoom
        self.calendar = calendar
        self.now = now
    }

    // MARK: What can be asked

    /// Everything this person's stacks published for them: answers first, then requests.
    public func offers() async throws -> [Offer] {
        try await catalog().offers
    }

    /// The offers, and the server's own reason when it offered none (a visitor who has not signed in, say).
    func catalog() async throws -> (offers: [Offer], reason: String?) {
        var answers: JSONValue = .null
        do {
            answers = try await server.call(.my_answers, .object([:]))
        } catch let error as ServerError where error.isMissingFunction {
            // A server from before answers were published still takes requests.
            answers = .null
        } catch let error as ServerError {
            // The answers didn't load (slow, or the server failed). Requests, such as a cold room, still go through:
            // only a sign-in problem stops the whole ask.
            if case .signedOut = error { throw error }
            if case .notSetUp = error { throw error }
            answers = .null
        }
        let processes = try await server.call(.my_processes, .object([:]))
        let offers = Offer.list(from: answers, kind: .answer) + Offer.list(from: processes, kind: .process)
        let reason = processes["allowed"]?.bool == false ? processes["reason"]?.string : nil
        return (offers, offers.isEmpty ? reason : nil)
    }

    /// One sentence saying what can be asked, built from the stacks' own titles.
    public static func help(_ offers: [Offer]) -> String {
        let answers = offers.filter { $0.kind == .answer }.map { $0.title.lowercased() }
        let processes = offers.filter { $0.kind == .process }.map { $0.title.lowercased() }
        var parts: [String] = []
        if !answers.isEmpty { parts.append("I can answer: \(answers.joined(separator: "; ")).") }
        if !processes.isEmpty { parts.append("I can walk you through: \(processes.joined(separator: "; ")).") }
        if parts.isEmpty { return "Nothing is set up for you to ask from here yet." }
        return parts.joined(separator: " ") + " Say what you need in your own words."
    }

    // MARK: A new sentence

    /// Places a sentence and takes it as far as it goes without another word from the person. The offers the app
    /// already loaded for this person are used as they are, so the ask doesn't wait to load them again.
    public func start(_ text: String, known: [Offer] = []) async -> Turn {
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return .unknown("What do you need?") }
        do {
            let found: (offers: [Offer], reason: String?) = known.isEmpty ? try await catalog() : (known, nil)
            let all = found.offers
            if all.isEmpty, let reason = found.reason { return .refused(reason) }
            let best = Understand.route(said, offers: all)
            if let best, best.kind == .answer { return try await begin(best, said) }
            if Understand.asksCount(said) {
                let reply = try await server.call(.my_measures, .object([:]))
                let matches = Understand.measures(for: said, among: Measure.list(from: reply))
                if !matches.isEmpty { return .measures(matches) }
            }
            if let best { return try await begin(best, said) }
            return .unknown(Self.help(all))
        } catch {
            return .refused(Self.message(error))
        }
    }

    /// Opens one named offer, for a shortcut that already knows what it is for ("My room is too cold"). inMyRoom: a button
    /// that says so ("Fix something in my room"), so the room is theirs unless the problem names another place.
    public func open(_ kind: Offer.Kind, key: String, said: String, facts: [String: JSONValue] = [:], inMyRoom: Bool = false) async -> Turn {
        do {
            guard let offer = try await offers().first(where: { $0.kind == kind && $0.key == key }) else {
                return .refused("That is not something you can ask from here.")
            }
            return try await begin(offer, said, known: facts, inMyRoom: inMyRoom)
        } catch {
            return .refused(Self.message(error))
        }
    }

    private func begin(_ offer: Offer, _ said: String, known: [String: JSONValue] = [:],
                       inMyRoom: Bool = false) async throws -> Turn {
        var choices: [String: [Choice]] = [:]
        for fact in offer.facts where fact.kind == .choice {
            // A list that does not load is asked for in words instead of stopping the whole request.
            let reply = try? await step(offer, "choices", .object(["fact": .string(fact.key)]))
            choices[fact.key] = Choice.list(from: reply?["answer"])
        }
        var facts = Understand.extract(offer, said, choices: choices, myRoom: myRoom, today: now(), calendar: calendar)
        for (key, value) in known where !value.isBlank { facts[key] = value }
        var pending = Pending(offer: offer, said: said, facts: facts, choices: choices)
        pending.expectsOwnRoom = inMyRoom
        await placeOwnRoom(&pending, said)
        facts = pending.facts
        // One choice only (a person with one department) needs no question.
        for fact in offer.facts where !fact.optional && fact.kind == .choice {
            if facts[fact.key] == nil, let list = choices[fact.key], list.count == 1 { facts[fact.key] = list[0].value }
        }
        pending.facts = facts
        if offer.kind == .process {
            pending.lead = "\(Understand.sorry(said))I can help with that: \(offer.title.lowercased())."
        }
        return try await next(pending)
    }

    // MARK: The person's own room (0770)

    /// Fills in the person's own room and campus where the sentence points at them. The room they typed on this phone
    /// comes first (Understand.extract); otherwise the stack is asked for the one the district has, only then. Where they
    /// name no campus ("a leak in the library ceiling"), theirs is used, and the question before sending names it.
    private func placeOwnRoom(_ pending: inout Pending, _ said: String) async {
        guard pending.offer.kind == .process, pending.offer.fact("room") != nil else { return }
        // Opened from "Fix something in my room": theirs, once the problem is said and names no other place.
        let mine = MyRoom.mentioned(in: said) || (pending.expectsOwnRoom && !said.isEmpty)
        if pending.expectsOwnRoom, !said.isEmpty { pending.expectsOwnRoom = false }
        let campuses = pending.choices["location_key"] ?? []
        if mine, let myRoom, pending.facts["room"] == nil, campuses.contains(where: { $0.valueText == myRoom.locationKey }),
           pending.facts["location_key"] == nil || pending.facts["location_key"]?.string == myRoom.locationKey {
            pending.facts["room"] = .string(myRoom.room)
            pending.facts["location_key"] = .string(myRoom.locationKey)
        }
        let room = pending.facts["room"]?.string
        if mine, let myRoom, room == myRoom.room, pending.facts["location_key"]?.string == myRoom.locationKey {
            pending.inOwnRoom = true
        }
        if mine, room == nil, pending.ownRooms.isEmpty { pending.ownRooms = await ownRooms(pending.offer) }
        Self.settleRoom(&pending)
        if pending.facts["location_key"] == nil, !said.isEmpty, Understand.campusesNamed(in: said, among: campuses).isEmpty,
           let campus = ownCampus(campuses) {
            pending.facts["location_key"] = campus.value
            pending.campusOnFile = true
        }
    }

    /// The one campus that is theirs: the campus they typed with "My room", or the one they are assigned to. Someone
    /// assigned to several is asked.
    private func ownCampus(_ campuses: [Choice]) -> Choice? {
        let assigned = campuses.filter(\.mine)
        guard assigned.count <= 1 else { return nil }
        return campuses.first { $0.valueText == myRoom?.locationKey } ?? assigned.first
    }

    /// The rooms the district has for this person. None when the stack doesn't say, and then they are asked.
    private func ownRooms(_ offer: Offer) async -> [Choice] {
        guard offer.fact("room")?.mine == true else { return [] }
        let reply = try? await step(offer, "choices", .object(["fact": .string("room")]))
        return Choice.list(from: reply?["answer"])
    }

    /// One room fills itself in. Several leave the question open with those to pick from, and a campus the person named
    /// that holds none of them leaves it open too.
    static func settleRoom(_ pending: inout Pending) {
        guard pending.facts["room"]?.isBlank ?? true, !pending.ownRooms.isEmpty else { return }
        let campus = pending.facts["location_key"]?.string
        let fitting = pending.ownRooms.filter { campus == nil || $0.locationKey == nil || $0.locationKey == campus }
        pending.choices["room"] = fitting.count > 1 ? fitting : nil
        if fitting.count == 1 {
            pending.facts["room"] = fitting[0].value
            pending.inOwnRoom = true
        }
        if campus == nil, let place = fitting.first?.locationKey, fitting.allSatisfy({ $0.locationKey == place }) {
            pending.facts["location_key"] = .string(place)
            pending.campusOnFile = true
        }
    }

    // MARK: The next step

    private func step(_ offer: Offer, _ op: String, _ args: JSONValue) async throws -> JSONValue {
        try await server.call(offer.kind == .answer ? .answer_step : .process_step,
                              .object(["p_key": .string(offer.key), "p_op": .string(op), "p_args": args]))
    }

    private func question(_ fact: Fact, _ pending: Pending, opening: String? = nil) -> Turn {
        var pending = pending
        pending.asking = fact.key
        let lead = opening ?? (pending.lead.isEmpty ? "" : pending.lead + " ")
        pending.lead = ""
        return .ask(Question(text: lead + fact.ask, fact: fact, choices: pending.choices[fact.key] ?? []), pending)
    }

    private func next(_ pending: Pending) async throws -> Turn {
        if pending.offer.kind == .answer { return try await answer(pending) }
        return try await preview(pending)
    }

    private func answer(_ pending: Pending) async throws -> Turn {
        let reply = try await step(pending.offer, "answer", .object(["facts": .object(pending.facts)]))
        if reply["allowed"]?.bool == false {
            return .refused(reply["reason"]?.string ?? "That is not something you can ask from here.")
        }
        let found = AnswerReply(json: reply["answer"] ?? .null)
        if let key = found.missing.first, let fact = pending.offer.fact(key) {
            var pending = pending
            for (key, value) in found.facts where !value.isBlank { pending.facts[key] = value }
            return question(fact, pending)
        }
        return .answer(found, pending.offer)
    }

    private func preview(_ pending: Pending) async throws -> Turn {
        var pending = pending
        // The campus they just named may settle which of their rooms it is.
        Self.settleRoom(&pending)
        let known = pending.facts
        if let need = pending.offer.facts.first(where: { !$0.optional && (known[$0.key]?.isBlank ?? true) }) {
            return question(need, pending)
        }
        var args: [String: JSONValue] = ["facts": .object(pending.facts)]
        if pending.inOwnRoom { args["mine"] = .bool(true) }
        let reply = try await step(pending.offer, "preview", .object(args))
        if reply["allowed"]?.bool == false {
            return .refused(reply["reason"]?.string ?? "That is not something you can start from here.")
        }
        let found = reply["answer"] ?? .null
        if let facts = found["facts"]?.object { pending.facts = facts }
        let missing = (found["missing"]?.array ?? []).compactMap(\.string)
        let offer = pending.offer
        if let fact = missing.compactMap({ offer.fact($0) }).first(where: { !$0.optional }) {
            return question(fact, pending)
        }
        var card = Self.card(found["review"], pending)
        if let ask = found["ask"]?.string, !ask.isEmpty { card.question = ask }
        pending.asking = nil
        pending.ready = card.ready
        // With the stack's own question, only a kind word goes before it.
        let lead = card.ready && card.question != nil && !pending.lead.isEmpty
            ? Understand.sorry(pending.said).trimmingCharacters(in: .whitespaces) : pending.lead
        pending.lead = ""
        return .check(card, lead: lead, pending)
    }

    /// The check card from the stack's own review, with each choice shown by its label.
    static func card(_ review: JSONValue?, _ pending: Pending) -> CheckCard {
        var lines: [CheckLine] = []
        for fact in pending.offer.facts {
            guard let value = pending.facts[fact.key], !value.isBlank else { continue }
            let label = pending.choices[fact.key]?.first { $0.value == value || $0.valueText == value.text }?.label
            lines.append(CheckLine(label: fact.label, value: label ?? value.text ?? ""))
        }
        let rec = review?["rec"]
        let reasons = (rec?["reasons"]?.array ?? []).map { reason in
            CheckReason(name: reason["name"]?.string ?? "", ok: reason["ok"]?.bool,
                        text: reason["text"]?.string ?? "", fix: reason["fix"]?.string)
        }
        return CheckCard(title: pending.offer.title, lines: lines, verdict: rec?["verdict"]?.string ?? "",
                         tone: rec?["tone"]?.string ?? "ok", summary: rec?["summary"]?.string ?? "", reasons: reasons)
    }

    // MARK: A reply to a question

    /// Takes the person's reply to the question that is open.
    public func reply(_ text: String, to pending: Pending) async -> Turn {
        let said = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if Understand.isCancel(said) { return .dropped(Self.droppedText(pending)) }
        guard let fact = pending.askingFact else {
            // Nothing is open: the check card is waiting for a yes or a press, not for more words.
            return .refused(pending.ready ? "It is ready. Say yes to send it, or cancel." : "It cannot be sent as it is. Change what stopped it, or cancel.")
        }
        let today = now()
        let list = pending.choices[fact.key] ?? []
        // A fact with choices that did not load is taken in words. The server checks it either way.
        let value = fact.kind == .choice && list.isEmpty
            ? JSONValue.string(String(said.prefix(200)))
            : Understand.accept(said, for: fact, choices: list, today: today, calendar: calendar)
        guard let value else {
            let opening: String
            switch fact.kind {
            case .choice: opening = "I did not find that one. "
            case .number: opening = "I need a number. "
            case .date: opening = "I did not catch a date. Try Friday, tomorrow or December 18. "
            case .text: opening = ""
            }
            return question(fact, pending, opening: opening)
        }
        var pending = pending
        var answer = value
        // A campus they name always wins over the one on file. One that could be several is asked.
        let named = fact.key == "location_key" ? [] : Understand.campusesNamed(in: said, among: pending.choices["location_key"] ?? [])
        if pending.offer.fact("room") != nil, named.count == 1 || (named.count > 1 && pending.campusOnFile) {
            pending.facts["location_key"] = named.count == 1 ? named[0].value : nil
        }
        if fact.key == "location_key" || !named.isEmpty { pending.campusOnFile = false }
        if fact.key == "room" {
            var own = Understand.pick(list, said)
            if !named.isEmpty {
                if own?.locationKey != pending.facts["location_key"]?.string { own = nil }
                if let room = Understand.roomNamed(in: said) { answer = .string(room) }
            }
            pending.inOwnRoom = own != nil
            if let own {
                answer = own.value
            } else if MyRoom.mentioned(in: said), Understand.roomNamed(in: said) == nil {
                // "My room", said to "Which room or area?"
                pending.ownRooms = await ownRooms(pending.offer)
                Self.settleRoom(&pending)
                if let found = pending.facts["room"], !found.isBlank {
                    answer = found
                } else {
                    let none = pending.choices["room"]?.isEmpty ?? true
                    return question(fact, pending, opening: none ? "I don't have a room on file for you there. " : "")
                }
            }
        }
        // A fuller answer may carry other facts too ("Riverbend, room 204").
        var more = Understand.extract(pending.offer, said, choices: pending.choices, myRoom: myRoom, today: today, calendar: calendar)
        more["title"] = nil
        if pending.offer.kind == .answer { more = more.filter { pending.offer.fact($0.key)?.kind == .choice } }
        for (key, found) in more where pending.facts[key]?.isBlank ?? true { pending.facts[key] = found }
        pending.facts[fact.key] = answer
        if fact.key == "starts" {
            let dates = PlainDates.found(in: said, today: today, calendar: calendar)
            if dates.count > 1, let last = dates.last { pending.facts["ends"] = .string(last) }
        }
        pending.asking = nil
        await placeOwnRoom(&pending, said)
        do {
            return try await next(pending)
        } catch {
            return .refused(Self.message(error))
        }
    }

    /// Opens one fact again from the check card ("Change something").
    public func change(_ key: String, in pending: Pending) -> Turn {
        guard let fact = pending.offer.fact(key) else { return .refused("That is not part of this request.") }
        var pending = pending
        pending.facts[key] = nil
        pending.ready = false
        if key == "room" || key == "location_key" { pending.inOwnRoom = false }
        if key == "location_key" { pending.campusOnFile = false }
        return question(fact, pending, opening: "")
    }

    // MARK: Send

    /// Sends a checked request. Called only when the person pressed send or said yes to the read-back.
    /// The server runs the stack's own function as the person, so every rule and check runs again there.
    public func send(_ pending: Pending) async -> Turn {
        guard pending.offer.kind == .process, pending.asking == nil else { return .refused("There is nothing ready to send.") }
        guard pending.ready else { return .refused("It cannot be sent as it is. Change what stopped it, or cancel.") }
        do {
            let reply = try await step(pending.offer, "submit", .object(["facts": .object(pending.facts), "said": .string(pending.said)]))
            let id = reply["id"]?.text
            if reply["allowed"]?.bool == false, id == nil {
                let why = reply["reason"]?.string ?? reply["note"]?.string ?? ""
                return .sent(SentResult(sent: false, sentence: "It was not sent. \(why)".trimmingCharacters(in: .whitespaces), app: pending.offer.app))
            }
            var sentence = "Done. \(pending.offer.title) sent"
            if let status = reply["status"]?.string, !status.isEmpty { sentence += ", \(status.lowercased())" }
            sentence += "."
            if let note = reply["note"]?.string, !note.isEmpty { sentence += " " + CheckCard.closed(note) }
            // Who is next, where the stack says (a requisition built from a quote, Capital 0250).
            if let next = reply["next"]?.string, !next.isEmpty { sentence += " " + CheckCard.closed(next) }
            return .sent(SentResult(sent: true, sentence: sentence, app: pending.offer.app))
        } catch {
            // The app cannot tell whether it arrived, so it says so and does not try again by itself.
            return .refused("I could not tell whether it was sent. \(Self.message(error)) Check in K12 Stack before sending it again.")
        }
    }

    static func droppedText(_ pending: Pending) -> String {
        pending.offer.kind == .process ? "Okay, I dropped that. Nothing was sent." : "Okay, I dropped that."
    }

    /// A failure in words a person can act on.
    public static func message(_ error: Error) -> String {
        if let error = error as? ServerError { return error.message }
        if error is CancellationError { return "Stopped." }
        return "I could not reach K12 Stack. Try again in a moment."
    }
}
