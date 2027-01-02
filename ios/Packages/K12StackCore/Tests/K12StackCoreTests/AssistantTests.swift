import XCTest
@testable import K12StackCore

/// The three asks the voice release is for, start to finish, against a pretend server:
/// "Am I low on any stock", "Is there money in this account", "It's cold in my room".
final class AssistantTests: XCTestCase {
    // MARK: Am I low on any stock

    func testStockQuestionIsAnsweredAndChangesNothing() async {
        let server = Fixtures.server()
        let turn = await Fixtures.assistant(server).start("Am I low on any stock")
        guard case let .answer(reply, offer) = turn else { return XCTFail("Expected an answer, got \(turn)") }
        XCTAssertEqual(offer.key, "procurement.stock")
        XCTAssertTrue(reply.say.hasPrefix("2 items are at or below their reorder point."))
        XCTAssertEqual(reply.rows.count, 2)
        XCTAssertEqual(reply.count, 2)
        XCTAssertFalse(reply.isPrivate)
        XCTAssertEqual(reply.spoken(sayAmounts: false), reply.say, "stock is not private, so it is said in full")
        XCTAssertEqual(server.sent("answer"), [json(#"{"facts": {}}"#)])
        XCTAssertTrue(server.steps(.process_step).isEmpty, "a question never touches a request")
    }

    func testStockQuestionCarriesTheItemItNames() async {
        let server = Fixtures.server()
        let turn = await Fixtures.assistant(server).start("Do we have any air filters on hand?")
        guard case let .answer(reply, _) = turn else { return XCTFail("Expected an answer, got \(turn)") }
        XCTAssertEqual(server.sent("answer"), [json(#"{"facts": {"item": "air filters"}}"#)])
        XCTAssertEqual(reply.rows.first?.label, "Air filters 20x20")
    }

    // MARK: Is there money in this account

    func testAccountQuestionAsksWhichAccountThenAnswers() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server)
        let first = await assistant.start("Is there money in this account")
        guard case let .ask(question, pending) = first else { return XCTFail("Expected a question, got \(first)") }
        XCTAssertEqual(question.text, "Which budget account?")
        XCTAssertEqual(question.choices.map(\.label), ["Athletics", "Science department", "Technology supplies"])
        XCTAssertEqual(pending.asking, "account_key")

        let second = await assistant.reply("Science", to: pending)
        guard case let .answer(reply, offer) = second else { return XCTFail("Expected an answer, got \(second)") }
        XCTAssertEqual(offer.key, "finance.account")
        XCTAssertTrue(reply.isPrivate)
        XCTAssertEqual(reply.spoken(sayAmounts: false), "Science department has money available. The amounts are on your screen.")
        XCTAssertFalse(reply.spoken(sayAmounts: false).contains("$"), "amounts are not said aloud unless the person chose that")
        XCTAssertTrue(reply.spoken(sayAmounts: true).contains("$1,250.00"))
        XCTAssertEqual(reply.rows.first?.value, "$1,250.00", "the amounts are always on the card")
        XCTAssertEqual(server.sent("answer").last, json(#"{"facts": {"account_key": "science-dept"}}"#))
    }

    func testAccountNamedInTheSentenceNeedsNoQuestion() async {
        let server = Fixtures.server()
        let turn = await Fixtures.assistant(server).start("How much money is left in the science budget?")
        guard case let .answer(reply, _) = turn else { return XCTFail("Expected an answer, got \(turn)") }
        XCTAssertEqual(reply.facts["account_key"]?.string, "science-dept")
        XCTAssertEqual(server.sent("answer").count, 1)
    }

    func testAReplyThatNamesNoAccountAsksAgain() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server)
        guard case let .ask(_, pending) = await assistant.start("Is there money in this account") else { return XCTFail("Expected a question") }
        guard case let .ask(question, again) = await assistant.reply("the moon", to: pending) else { return XCTFail("Expected the question again") }
        XCTAssertEqual(question.text, "I did not find that one. Which budget account?")
        XCTAssertEqual(again.asking, "account_key")
    }

    // MARK: It's cold in my room

    func testColdRoomWithMyRoomGoesStraightToTheCheckCardAndSendsOnlyWhenTold() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        let turn = await assistant.start("It's cold in my room")
        guard case let .check(card, lead, pending) = turn else { return XCTFail("Expected a check card, got \(turn)") }
        XCTAssertEqual(lead, "I'm sorry it's cold in there. I can help with that: report a facilities problem.")
        XCTAssertEqual(card.lines, [
            CheckLine(label: "Problem", value: "Room is too cold"),
            CheckLine(label: "Campus", value: "Riverbend Elementary"),
            CheckLine(label: "Room", value: "Room 204"),
            CheckLine(label: "Kind of work", value: "Heating and cooling"),
        ])
        XCTAssertTrue(card.ready)
        XCTAssertEqual(card.readBack, "Here is what I have. Problem: Room is too cold. Campus: Riverbend Elementary. Room: Room 204. Kind of work: Heating and cooling. Should I send it?")
        XCTAssertTrue(server.sent("submit").isEmpty, "nothing is sent until the person says send")

        let done = await assistant.send(pending)
        guard case let .sent(result) = done else { return XCTFail("Expected it to be sent, got \(done)") }
        XCTAssertTrue(result.sent)
        XCTAssertEqual(result.sentence, "Done. Report a facilities problem sent, open. Maintenance has it.")
        XCTAssertEqual(server.sent("submit").count, 1)
        XCTAssertEqual(server.sent("submit").first?["said"]?.string, "It's cold in my room")
        XCTAssertEqual(server.sent("submit").first?["facts"]?["location_key"]?.string, "riverbend-es")
    }

    func testColdRoomWithoutMyRoomAsksCampusThenRoom() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server)
        guard case let .ask(campus, first) = await assistant.start("It's cold in my room") else { return XCTFail("Expected the campus question") }
        XCTAssertEqual(campus.text, "I'm sorry it's cold in there. I can help with that: report a facilities problem. Which campus?")
        XCTAssertEqual(campus.choices.count, 2)

        guard case let .ask(room, second) = await assistant.reply("Riverbend", to: first) else { return XCTFail("Expected the room question") }
        XCTAssertEqual(room.text, "Which room or area?")

        guard case let .check(card, _, pending) = await assistant.reply("Room 204", to: second) else { return XCTFail("Expected a check card") }
        XCTAssertEqual(card.lines.map(\.value), ["Room is too cold", "Riverbend Elementary", "Room 204", "Heating and cooling"])
        XCTAssertTrue(pending.ready)
        XCTAssertTrue(server.sent("submit").isEmpty)
    }

    // MARK: The room the district has for them (0770)

    static let room204 = #"[{"value": "Room 204", "label": "Room 204", "location_key": "riverbend-es"}]"#
    static let twoRooms = #"[{"value": "Room 204", "label": "Room 204", "location_key": "riverbend-es"}, {"value": "Room 210", "label": "Room 210", "location_key": "riverbend-es"}]"#

    /// Owner, 2026-12-29: "Siri should say would you like me to put in the work order your room 204?"
    func testColdRoomIsOneShortQuestionAndSendsOnlyOnAYes() async {
        let server = Fixtures.roomServer(Self.room204)
        let assistant = Fixtures.assistant(server)
        guard case let .check(card, lead, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected the one question") }
        XCTAssertEqual(lead + " " + card.readBack, "I'm sorry it's cold in there. Would you like me to put in a work order for your Room 204?")
        XCTAssertEqual(card.lines.map(\.value), ["Room is too cold", "Riverbend Elementary", "Room 204", "Heating and cooling"], "the card still shows all of it")
        XCTAssertTrue(server.sent("submit").isEmpty, "nothing is sent until the person says yes")
        guard case .sent = await assistant.send(pending) else { return XCTFail("Expected it to be sent") }
        XCTAssertEqual(server.sent("submit").first?["facts"]?["room"]?.string, "Room 204")
        XCTAssertEqual(server.sent("submit").count, 1)
    }

    func testTheRoomIsLookedUpOnlyWhenTheSentencePointsAtIt() async {
        for said in ["The toilet is leaking", "It's hot in the hallway outside my room", "It's cold in room 12"] {
            let server = Fixtures.roomServer(Self.room204)
            _ = await Fixtures.assistant(server).start(said)
            XCTAssertFalse(server.sent("choices").contains { $0["fact"]?.string == "room" }, said)
        }
        for said in ["My room is cold", "it is hot in here", "I'm so cold", "It\u{2019}s too hot today."] {
            let server = Fixtures.roomServer(Self.room204)
            guard case let .check(_, _, pending) = await Fixtures.assistant(server).start(said) else { XCTFail(said); continue }
            XCTAssertEqual(pending.facts["room"]?.string, "Room 204", said)
        }
    }

    func testARoomTheyNameWinsAndSaysWhere() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(Self.room204))
        guard case let .check(card, _, _) = await assistant.start("It's cold in room 12") else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for room 12 at riverbend-es?")
        guard case let .check(other, _, _) = await assistant.start("It's cold in room 12 at Oakdale") else { return XCTFail("Expected the one question") }
        XCTAssertEqual(other.readBack, "Would you like me to put in a work order for room 12 at oakdale-hs?")
    }

    func testTheirRoomIsNeverPutAtAnotherCampus() async {
        for mine in [nil, Fixtures.myRoom] {
            let assistant = Fixtures.assistant(Fixtures.roomServer(Self.room204), myRoom: mine)
            guard case let .ask(question, pending) = await assistant.start("It's cold in my room at Oakdale") else { return XCTFail("Expected the room question") }
            XCTAssertEqual(question.fact.key, "room")
            XCTAssertNil(pending.facts["room"])
        }
    }

    func testSeveralRoomsAreOfferedAndNonePicked() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(Self.twoRooms))
        guard case let .ask(question, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected the room question") }
        XCTAssertEqual(question.choices.map(\.label), ["Room 204", "Room 210"])
        XCTAssertTrue(question.text.hasSuffix("Which room or area?"), "the campus is known, so only the room is asked")
        guard case let .check(card, _, _) = await assistant.reply("210", to: pending) else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for your Room 210?")
    }

    func testNoRoomOnFileAsksOnlyForTheRoom() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer("[]"))
        guard case let .ask(question, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected the room question") }
        XCTAssertEqual(question.fact.key, "room")
        guard case let .ask(again, _) = await assistant.reply("my room", to: pending) else { return XCTFail("\"My room\" is not a room a technician can find") }
        XCTAssertEqual(again.text, "I don't have a room on file for you there. Which room or area?")
        guard case let .check(card, _, _) = await assistant.reply("Room 7", to: pending) else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for Room 7 at riverbend-es?")
    }

    func testARoomWithNoCampusOnFileAsksOnlyForTheBuilding() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(#"[{"value": "Office 9", "label": "Office 9"}]"#, campus: nil))
        guard case let .ask(question, pending) = await assistant.start("My office is cold") else { return XCTFail("Expected the campus question") }
        XCTAssertEqual(question.fact.key, "location_key")
        guard case .check = await assistant.reply("Riverbend", to: pending) else { return XCTFail("Expected the one question") }
    }

    func testTheRoomTypedOnThePhoneComesFirst() async {
        let server = Fixtures.roomServer(#"[{"value": "Room 9", "label": "Room 9", "location_key": "riverbend-es"}]"#)
        guard case let .check(card, _, _) = await Fixtures.assistant(server, myRoom: Fixtures.myRoom).start("It's cold in my room") else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for your Room 204?")
        XCTAssertFalse(server.sent("choices").contains { $0["fact"]?.string == "room" })
        // A campus that is no longer offered: the room typed there is out of date
        let old = MyRoom(locationKey: "closed-es", locationLabel: "Closed", room: "Room 1")
        guard case let .check(now, _, _) = await Fixtures.assistant(server, myRoom: old).start("It's cold in my room") else { return XCTFail("Expected the one question") }
        XCTAssertEqual(now.readBack, "Would you like me to put in a work order for your Room 9?")
    }

    func testTheProblemAskedFirstStillFindsTheRoom() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(Self.room204))
        guard case let .ask(question, pending) = await assistant.open(.process, key: "facilities.request", said: "") else { return XCTFail("Expected a question") }
        XCTAssertEqual(question.fact.key, "title")
        guard case let .check(card, _, _) = await assistant.reply("the sink in my room is leaking", to: pending) else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for your Room 204?")
    }

    /// "Fix something in my room", pressed on Home: the button already says whose room it is.
    func testFixSomethingInMyRoomKnowsTheRoom() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(Self.room204))
        for (problem, asked) in [("the sink is leaking", "your Room 204"), ("the lights are out in the gym", "gym at riverbend-es")] {
            guard case let .ask(_, pending) = await assistant.open(.process, key: "facilities.request", said: "", inMyRoom: true) else { return XCTFail("Expected a question") }
            guard case let .check(card, _, _) = await assistant.reply(problem, to: pending) else { return XCTFail("Expected the one question") }
            XCTAssertEqual(card.readBack, "Would you like me to put in a work order for \(asked)?")
        }
    }

    func testChangingTheRoomIsNoLongerTheirOwn() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer(Self.room204))
        guard case let .check(_, _, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected the one question") }
        guard case let .ask(_, open) = assistant.change("room", in: pending) else { return XCTFail("Expected a question") }
        guard case let .check(card, _, _) = await assistant.reply("Library", to: open) else { return XCTFail("Expected the one question") }
        XCTAssertEqual(card.readBack, "Would you like me to put in a work order for Library at riverbend-es?")
    }

    // MARK: The campus on file (0770): "There's a leak in the library ceiling"

    static let leak = "There's a leak in the library ceiling"

    func testAPlaceWithNoCampusUsesTheOneOnFileAndNamesIt() async {
        let server = Fixtures.roomServer("[]")
        guard case let .check(card, lead, _) = await Fixtures.assistant(server).start(Self.leak) else { return XCTFail("Expected the one question") }
        XCTAssertEqual(lead + " " + card.readBack, "I'm sorry about the leak. Would you like me to put in a work order for library at riverbend-es?")
        XCTAssertTrue(card.lines.contains(CheckLine(label: "Campus", value: "Riverbend Elementary")))
        XCTAssertTrue(server.sent("submit").isEmpty)
        // With nothing on file for them, the campus they typed with "My room" is theirs
        guard case let .check(typed, _, _) = await Fixtures.assistant(Fixtures.roomServer("[]", campus: nil), myRoom: Fixtures.myRoom).start(Self.leak) else { return XCTFail("My room's campus wasn't used") }
        XCTAssertTrue(typed.readBack.contains("library at riverbend-es"))
    }

    func testTheCampusIsAskedWhenNoneOrSeveralAreOnFile() async {
        for (server, mine) in [(Fixtures.roomServer("[]", campus: nil), nil), (Fixtures.roomServer("[]", alsoAt: "oakdale-hs"), nil),
                               (Fixtures.roomServer("[]", alsoAt: "oakdale-hs"), Fixtures.myRoom)] as [(FakeServer, MyRoom?)] {
            guard case let .ask(question, pending) = await Fixtures.assistant(server, myRoom: mine).start(Self.leak) else { XCTFail("Expected the campus question"); continue }
            XCTAssertEqual(question.fact.key, "location_key")
            guard case let .check(card, _, _) = await Fixtures.assistant(server, myRoom: mine).reply("Oakdale", to: pending) else { XCTFail("Expected the one question"); continue }
            XCTAssertTrue(card.readBack.contains("library at oakdale-hs"), "and the library isn't asked for again")
        }
    }

    func testACampusTheyNameAlwaysWins() async {
        let assistant = Fixtures.assistant(Fixtures.roomServer("[]"), myRoom: Fixtures.myRoom)
        guard case let .check(card, _, _) = await assistant.start("There's a leak in the library at Oakdale") else { return XCTFail("Expected the one question") }
        XCTAssertTrue(card.readBack.contains("library at oakdale-hs"))
        // Named only when they are asked where
        guard case let .ask(question, pending) = await assistant.start("The toilet is leaking") else { return XCTFail("Expected the room question") }
        XCTAssertEqual(question.fact.key, "room", "their campus is on file, so only the place is asked")
        guard case let .check(later, _, _) = await assistant.reply("the gym at Oakdale", to: pending) else { return XCTFail("Expected the one question") }
        XCTAssertTrue(later.readBack.contains("gym at oakdale-hs"), later.readBack)
        // Changed on the card
        guard case let .check(_, _, open) = await assistant.start(Self.leak), case let .ask(_, asking) = assistant.change("location_key", in: open),
              case let .check(changed, _, _) = await assistant.reply("Oakdale", to: asking) else { return XCTFail("Expected the one question") }
        XCTAssertTrue(changed.readBack.contains("library at oakdale-hs"))
    }

    func testWhichCampusASentenceNames() {
        let campuses = [Choice("LMS", "Lakeview Middle (demo)"), Choice("OPM", "Oak Park Middle (demo)"), Choice("FHS", "Founders High (demo)"), Choice("IT", "Technology depot (demo)")]
        func named(_ text: String) -> [String] { Understand.campusesNamed(in: text, among: campuses).map(\.valueText) }
        XCTAssertEqual(named("a leak in the middle of the library"), [])
        XCTAssertEqual(named("the shelf is too high and the technology is out"), [])
        XCTAssertEqual(named("a leak at Lakeview Middle"), ["LMS"])
        XCTAssertEqual(named("a leak at the high school"), ["FHS"])
        XCTAssertEqual(named("a leak at the middle school"), ["LMS", "OPM"], "it could be either, so it is asked")
    }

    func testTheirRoomByAnotherPlaceIsTheirRoom() {
        XCTAssertNil(Understand.roomNamed(in: "it's cold in my room by the kitchen"))
        XCTAssertEqual(Understand.roomNamed(in: "a leak in the hallway outside my room"), "hallway")
        XCTAssertEqual(Understand.roomNamed(in: "the sink in the teachers\u{2019} lounge drips"), "teachers' lounge")
        XCTAssertEqual(Understand.roomNamed(in: "the parking lot light is out"), "parking lot")
    }

    func testNeverMindDropsItAndSendsNothing() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server)
        guard case let .ask(_, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected a question") }
        let turn = await assistant.reply("never mind", to: pending)
        XCTAssertEqual(turn, .dropped("Okay, I dropped that. Nothing was sent."))
        XCTAssertTrue(server.sent("submit").isEmpty)
    }

    func testChangeOpensOneFactAgain() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case let .check(_, _, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected a check card") }
        guard case let .ask(question, reopened) = assistant.change("room", in: pending) else { return XCTFail("Expected a question") }
        XCTAssertEqual(question.text, "Which room or area?")
        XCTAssertFalse(reopened.ready)
        XCTAssertNil(reopened.facts["room"])
        let turn = await assistant.send(reopened)
        guard case .refused = turn else { return XCTFail("A request with an open question must not send, got \(turn)") }
        XCTAssertTrue(server.sent("submit").isEmpty)
    }

    // MARK: The server's checks and refusals

    func testAStoppedCheckIsNeverSent() async {
        let server = Fixtures.server { function, args in
            guard function == .process_step, args["p_op"]?.string == "preview" else { return nil }
            return .object(["allowed": .bool(true), "answer": .object([
                "facts": args["p_args"]?["facts"] ?? .object([:]), "missing": .array([]),
                "review": json(#"{"rec": {"verdict": "Cannot be sent", "tone": "bad", "summary": "", "reasons": [{"name": "Duplicate", "ok": false, "text": "There is already an open request for this room", "fix": "Add to that request instead"}]}}"#),
            ])])
        }
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case let .check(card, _, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected a check card") }
        XCTAssertFalse(card.ready)
        XCTAssertTrue(card.readBack.hasSuffix("There is already an open request for this room. Add to that request instead. It cannot be sent as it is."))
        let turn = await assistant.send(pending)
        XCTAssertEqual(turn, .refused("It cannot be sent as it is. Change what stopped it, or cancel."))
        XCTAssertTrue(server.sent("submit").isEmpty)
    }

    func testARefusedSendSaysSo() async {
        let server = Fixtures.server { function, args in
            guard function == .process_step, args["p_op"]?.string == "submit" else { return nil }
            return json(#"{"allowed": false, "reason": "You cannot open requests for that campus."}"#)
        }
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case let .check(_, _, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected a check card") }
        let turn = await assistant.send(pending)
        XCTAssertEqual(turn, .sent(SentResult(sent: false, sentence: "It was not sent. You cannot open requests for that campus.", app: "work_orders")))
    }

    func testAVisitorWhoHasNotSignedInHearsTheServersReason() async {
        let server = Fixtures.server { function, _ in
            guard function == .my_answers || function == .my_processes else { return nil }
            return json(#"{"allowed": false, "reason": "Sign in with your own staff account first."}"#)
        }
        let turn = await Fixtures.assistant(server).start("Am I low on any stock")
        XCTAssertEqual(turn, .refused("Sign in with your own staff account first."))
        XCTAssertTrue(server.steps(.answer_step).isEmpty)
    }

    func testAServerFromBeforeAnswersStillTakesRequests() async {
        let server = Fixtures.server { function, _ in
            guard function == .my_answers else { return nil }
            throw ServerError.rejected(status: 404, code: "PGRST202", message: "Could not find the function public.my_answers")
        }
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case .check = await assistant.start("It's cold in my room") else { return XCTFail("Expected a check card") }
        guard case let .unknown(help) = await assistant.start("Am I low on any stock") else { return XCTFail("Expected help") }
        XCTAssertEqual(help, "I can walk you through: report a facilities problem; request time off; request a purchase. Say what you need in your own words.")
    }

    // Dec 21: "It's cold in here" showed "canceling statement due to statement timeout" because the answers list ran
    // past the server's time limit. A request still goes through, and a database error is never shown raw.
    func testARequestStillStartsWhenTheAnswersRunOutOfTime() async {
        let server = Fixtures.server { function, _ in
            guard function == .my_answers else { return nil }
            throw ServerError.rejected(status: 500, code: "57014", message: "canceling statement due to statement timeout")
        }
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        let turn = await assistant.start("It's cold in here")
        if case let .refused(message) = turn { return XCTFail("The request stopped: \(message)") }
        if case .unknown = turn { return XCTFail("The request wasn't placed") }
    }

    func testTheAskUsesTheOffersAlreadyLoaded() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        let loaded = try? await assistant.offers()
        let before = server.calls.filter { $0.function == .my_answers }.count
        guard case .check = await assistant.start("It's cold in my room", known: loaded ?? []) else { return XCTFail("Expected a check card") }
        XCTAssertEqual(server.calls.filter { $0.function == .my_answers }.count, before, "the ask doesn't load the answers again")
    }

    func testADatabaseErrorIsNeverShownRaw() {
        XCTAssertEqual(ServerError.rejected(status: 500, code: "57014", message: "canceling statement due to statement timeout").message,
                       "K12 Stack took too long to answer. Try again in a moment.")
        XCTAssertEqual(ServerError.rejected(status: 400, code: "42883", message: "function foo(integer) does not exist").message,
                       "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.")
        XCTAssertEqual(ServerError.rejected(status: 403, code: "42501", message: "permission denied for function payroll_app").message,
                       "You don't have access to that in K12 Stack.")
        XCTAssertEqual(ServerError.rejected(status: 504, code: nil, message: "K12 Stack answered with an error (504).").message,
                       "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.")
        // What a stack wrote for people is kept as it is.
        XCTAssertEqual(ServerError.rejected(status: 400, code: "P0001", message: "Enter a first day and a last day on or after it.").message,
                       "Enter a first day and a last day on or after it.")
        XCTAssertEqual(ServerError.rejected(status: 400, code: nil, message: "Invalid login credentials").message, "Invalid login credentials")
    }

    func testANetworkFailureIsSaidPlainly() async {
        let server = Fixtures.server { _, _ in throw ServerError.transport("The network is offline.") }
        let turn = await Fixtures.assistant(server).start("Am I low on any stock")
        XCTAssertEqual(turn, .refused("I could not reach K12 Stack. The network is offline."))
    }

    func testAFailedSendIsNotRepeatedByItself() async {
        let server = Fixtures.server { function, args in
            guard function == .process_step, args["p_op"]?.string == "submit" else { return nil }
            throw ServerError.transport("The request timed out.")
        }
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case let .check(_, _, pending) = await assistant.start("It's cold in my room") else { return XCTFail("Expected a check card") }
        guard case let .refused(message) = await assistant.send(pending) else { return XCTFail("Expected a plain failure") }
        XCTAssertTrue(message.hasPrefix("I could not tell whether it was sent."))
        XCTAssertEqual(server.sent("submit").count, 1, "one try, never a silent second one")
    }

    // MARK: Everything else

    func testACountQuestionReadsAPublishedMeasure() async {
        let server = Fixtures.server()
        let turn = await Fixtures.assistant(server).start("How many open work orders are there?")
        guard case let .measures(items) = turn else { return XCTFail("Expected a measure, got \(turn)") }
        XCTAssertEqual(items.map(\.label), ["Open work orders"])
        XCTAssertEqual(items.first?.value, "12")
    }

    func testAnUnplacedSentenceSaysWhatCanBeAsked() async {
        let turn = await Fixtures.assistant(Fixtures.server()).start("Tell me a joke")
        XCTAssertEqual(turn, .unknown("I can answer: check a budget account; check stock. I can walk you through: report a facilities problem; request time off; request a purchase. Say what you need in your own words."))
    }

    func testANamedShortcutOpensItsOwnOffer() async {
        let server = Fixtures.server()
        let assistant = Fixtures.assistant(server, myRoom: Fixtures.myRoom)
        guard case let .check(card, _, _) = await assistant.open(.process, key: "facilities.request", said: "My room is too hot") else {
            return XCTFail("Expected a check card")
        }
        XCTAssertEqual(card.lines.first, CheckLine(label: "Problem", value: "Room is too hot"))
        guard case .refused = await assistant.open(.answer, key: "finance.secret", said: "anything") else { return XCTFail("Expected a refusal") }
    }
}
