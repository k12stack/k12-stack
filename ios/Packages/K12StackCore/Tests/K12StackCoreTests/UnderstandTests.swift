import XCTest
@testable import K12StackCore

final class UnderstandTests: XCTestCase {
    let offers = Fixtures.offers()

    // MARK: The three asks the release is for

    func testLowOnStockIsTheStockAnswer() {
        XCTAssertEqual(Understand.route("Am I low on any stock", offers: offers)?.key, "procurement.stock")
        XCTAssertEqual(Understand.route("Are we running low on anything?", offers: offers)?.key, "procurement.stock")
    }

    func testMoneyInAnAccountIsTheAccountAnswer() {
        XCTAssertEqual(Understand.route("Is there money in this account", offers: offers)?.key, "finance.account")
        XCTAssertEqual(Understand.route("How much is left in the science budget?", offers: offers)?.key, "finance.account")
    }

    func testColdRoomIsAFacilitiesRequest() {
        let offer = Understand.route("It's cold in my room", offers: offers)
        XCTAssertEqual(offer?.key, "facilities.request")
        XCTAssertEqual(offer?.kind, .process)
    }

    func testOtherRequestsStillRoute() {
        XCTAssertEqual(Understand.route("I need to order 20 Chromebooks", offers: offers)?.key, "procurement.requisition")
        XCTAssertEqual(Understand.route("I need Friday off, I'm sick", offers: offers)?.key, "people.absence")
        XCTAssertNil(Understand.route("Tell me a joke", offers: offers))
    }

    func testATieGoesToAnAnswerForAQuestionAndARequestOtherwise() {
        let answer = Offer(kind: .answer, key: "a", title: "A", say: ["paper"])
        let process = Offer(kind: .process, key: "p", title: "P", say: ["paper"])
        XCTAssertEqual(Understand.route("Do we have paper?", offers: [process, answer])?.key, "a")
        XCTAssertEqual(Understand.route("Paper for room 12 please", offers: [answer, process])?.key, "p")
    }

    // MARK: Words

    func testAPhraseMustBeWholeWords() {
        XCTAssertTrue(Words.has("it is cold in here", "cold"))
        XCTAssertFalse(Words.has("she scolded me", "cold"))
        XCTAssertTrue(Words.has("Running LOW on toner", "running low"))
        XCTAssertFalse(Words.has("anything", ""))
    }

    func testQuestionShape() {
        XCTAssertTrue(Understand.isQuestion("Am I low on any stock"))
        XCTAssertTrue(Understand.isQuestion("the lights work?"))
        XCTAssertFalse(Understand.isQuestion("It's cold in my room"))
    }

    // MARK: Choices

    func testPickTakesAnExactLabelOrTheBestWordMatch() {
        let accounts = Choice.list(from: json(Fixtures.accounts)["answer"])
        XCTAssertEqual(Understand.pick(accounts, "Athletics")?.valueText, "athletics")
        XCTAssertEqual(Understand.pick(accounts, "the science one")?.valueText, "science-dept")
        XCTAssertNil(Understand.pick(accounts, "the cafeteria"))
        XCTAssertNil(Understand.pick(accounts, ""))
    }

    func testPickRefusesToGuessOnATie() {
        let choices = [Choice("a", "Maintenance supplies"), Choice("b", "Custodial supplies")]
        XCTAssertNil(Understand.pick(choices, "supplies"))
        XCTAssertEqual(Understand.pick(choices, "custodial supplies")?.valueText, "b")
    }

    // MARK: Dates

    func testPlainDates() {
        let today = Fixtures.today, calendar = Fixtures.utc
        XCTAssertEqual(PlainDates.found(in: "tomorrow", today: today, calendar: calendar), ["2026-12-14"])
        XCTAssertEqual(PlainDates.found(in: "I need Friday off", today: today, calendar: calendar), ["2026-12-18"])
        XCTAssertEqual(PlainDates.found(in: "out Sunday", today: today, calendar: calendar), ["2026-12-20"], "a weekday named today means next week")
        XCTAssertEqual(PlainDates.found(in: "December 18", today: today, calendar: calendar), ["2026-12-18"])
        XCTAssertEqual(PlainDates.found(in: "January 5", today: today, calendar: calendar), ["2027-01-05"], "a date that has passed means next year")
        XCTAssertEqual(PlainDates.found(in: "Friday through Monday", today: today, calendar: calendar), ["2026-12-14", "2026-12-18"])
        XCTAssertEqual(PlainDates.found(in: "sometime soon", today: today, calendar: calendar), [])
    }

    // MARK: Facts in a sentence

    func testColdRoomWithMyRoomNeedsNoQuestion() {
        let offer = Fixtures.offer("facilities.request")
        let choices = [
            "location_key": Choice.list(from: json(Fixtures.campuses)["answer"]),
            "category": Choice.list(from: json(Fixtures.categories)["answer"]),
        ]
        let facts = Understand.extract(offer, "It's cold in my room", choices: choices, myRoom: Fixtures.myRoom,
                                       today: Fixtures.today, calendar: Fixtures.utc)
        XCTAssertEqual(facts["title"]?.string, "Room is too cold")
        XCTAssertEqual(facts["room"]?.string, "Room 204")
        XCTAssertEqual(facts["location_key"]?.string, "riverbend-es")
        XCTAssertEqual(facts["category"]?.string, "HVAC")
        XCTAssertNil(facts["priority"])
    }

    func testMyRoomIsNotUsedUnlessTheSentencePointsAtIt() {
        let offer = Fixtures.offer("facilities.request")
        let choices = ["location_key": Choice.list(from: json(Fixtures.campuses)["answer"])]
        let facts = Understand.extract(offer, "The toilet is leaking at Oakdale room 12", choices: choices, myRoom: Fixtures.myRoom,
                                       today: Fixtures.today, calendar: Fixtures.utc)
        XCTAssertEqual(facts["location_key"]?.string, "oakdale-hs")
        XCTAssertEqual(facts["room"]?.string?.lowercased(), "room 12")
    }

    func testARoomNeedsANumberOrAShortName() {
        XCTAssertEqual(Understand.roomNamed(in: "the heat is out in room 204")?.lowercased(), "room 204")
        XCTAssertEqual(Understand.roomNamed(in: "rm B is freezing")?.lowercased(), "rm b")
        XCTAssertEqual(Understand.roomNamed(in: "the gym lights are out")?.lowercased(), "gym")
        XCTAssertNil(Understand.roomNamed(in: "my room today is cold"))
    }

    func testAPurchaseSentenceCarriesItsAmount() {
        let facts = Understand.extract(Fixtures.offer("procurement.requisition"), "I need to order 20 Chromebooks for $4,000", choices: [:],
                                       today: Fixtures.today, calendar: Fixtures.utc)
        XCTAssertEqual(facts["amount"]?.string, "4000")
        XCTAssertEqual(facts["title"]?.string, "20 Chromebooks for $4,000")
    }

    func testTimeOffSentenceCarriesItsDatesAndKind() {
        let choices = ["leave_type": [Choice("sick", "Sick leave"), Choice("personal", "Personal leave")]]
        let facts = Understand.extract(Fixtures.offer("people.absence"), "I'm out sick tomorrow", choices: choices,
                                       today: Fixtures.today, calendar: Fixtures.utc)
        XCTAssertEqual(facts["starts"]?.string, "2026-12-14")
        XCTAssertNil(facts["ends"])
        XCTAssertEqual(facts["leave_type"]?.string, "sick")
    }

    func testAStockQuestionNamesItsItem() {
        let offer = Fixtures.offer("procurement.stock")
        XCTAssertEqual(Understand.extract(offer, "Do we have any air filters on hand?", choices: [:])["item"]?.string, "air filters")
        XCTAssertNil(Understand.extract(offer, "Am I low on any stock", choices: [:])["item"])
    }

    func testAnAccountQuestionNamesItsAccount() {
        let offer = Fixtures.offer("finance.account")
        let choices = ["account_key": Choice.list(from: json(Fixtures.accounts)["answer"])]
        XCTAssertEqual(Understand.extract(offer, "Is there money in the science account", choices: choices)["account_key"]?.string, "science-dept")
        XCTAssertNil(Understand.extract(offer, "Is there money in this account", choices: choices)["account_key"])
    }

    // MARK: A reply to one question

    func testAcceptReadsEachKindOfFact() {
        let today = Fixtures.today, calendar = Fixtures.utc
        let number = Fact(key: "amount", label: "Estimated cost", ask: "About how much?", kind: .number)
        XCTAssertEqual(Understand.accept("about 1,250.50 dollars", for: number, choices: [])?.string, "1250.50")
        XCTAssertNil(Understand.accept("not sure", for: number, choices: []))
        let date = Fact(key: "starts", label: "First day out", ask: "When?", kind: .date)
        XCTAssertEqual(Understand.accept("Friday", for: date, choices: [], today: today, calendar: calendar)?.string, "2026-12-18")
        XCTAssertNil(Understand.accept("soon", for: date, choices: [], today: today, calendar: calendar))
        let choice = Fact(key: "location_key", label: "Campus", ask: "Which campus?", kind: .choice)
        let campuses = Choice.list(from: json(Fixtures.campuses)["answer"])
        XCTAssertEqual(Understand.accept("Riverbend", for: choice, choices: campuses)?.string, "riverbend-es")
        XCTAssertNil(Understand.accept("the moon", for: choice, choices: campuses))
    }

    func testCancelWords() {
        XCTAssertTrue(Understand.isCancel("never mind"))
        XCTAssertTrue(Understand.isCancel("Cancel that"))
        XCTAssertFalse(Understand.isCancel("the cancel button is broken"))
    }

    func testYesWords() {
        XCTAssertTrue(Understand.isYes("yes"))
        XCTAssertTrue(Understand.isYes("Yes, send it"))
        XCTAssertTrue(Understand.isYes("go ahead"))
        XCTAssertFalse(Understand.isYes("no"))
        XCTAssertFalse(Understand.isYes("is that a yes"))
        XCTAssertFalse(Understand.isYes("yesterday it was cold"))
        XCTAssertFalse(Understand.isYes("okay but change the room"))
        XCTAssertFalse(Understand.isYes("yes, wait"))
    }

    // MARK: How many

    func testACountQuestionFindsItsMeasure() {
        let items = Measure.list(from: json(Fixtures.measures))
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(Understand.measures(for: "How many open work orders are there?", among: items).map(\.id), ["work_orders.open"])
        XCTAssertEqual(Understand.measures(for: "How many open work orders are there?", among: items).first?.value, "12")
        XCTAssertEqual(Understand.measures(for: "Fix the open work orders", among: items), [])
    }
}
