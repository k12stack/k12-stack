import XCTest
@testable import K12StackCore

/// Game tickets as Wallet passes (Facility Rental Stack 0280): the events list, one event's card, the forms'
/// arguments, the gate's code and result, and the Wallet pass reply.
final class GameTicketsTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago")!
        return c
    }

    /// Sunday, December 20, 2026, 10:00 AM in Sugar Land.
    private var now: Date { GameTickets.date("2026-12-20T16:00:00+00:00")! }

    private let list = #"""
    {"allowed": true, "can_manage": true,
     "campuses": [{"value": "c1", "label": "Oak High School"}, {"value": "c2", "label": "Pine High School"}],
     "events": [
       {"id": "e2", "title": "Winter concert", "kind": "Fine arts", "campus": "c2", "campus_name": "Pine High School",
        "address": "", "venue": "Auditorium", "starts_at": "2027-01-09T01:00:00+00:00", "price": 0, "capacity": 400,
        "status": "Open", "note": null, "sample": false, "issued": 0, "scanned": 0},
       {"id": "e1", "title": "Varsity basketball", "kind": "Athletics", "campus": "c1", "campus_name": "Oak High School",
        "address": "100 Oak St", "venue": "Main gym", "starts_at": "2026-12-21T01:00:00.123456+00:00", "price": 5.5,
        "capacity": 300, "status": "Open", "note": "Doors open at 6.", "sample": true, "issued": 12, "scanned": 4},
       {"id": "e3", "title": "JV football", "kind": "Athletics", "campus": "c1", "campus_name": "Oak High School",
        "venue": "Stadium", "starts_at": "2026-12-05T00:00:00+00:00", "price": 3, "capacity": 1000,
        "status": "Closed", "sample": false, "issued": 50, "scanned": 48}]}
    """#

    func testTheListReadsEventsAndCampuses() {
        let home = GameTickets.Home(json: json(list))
        XCTAssertTrue(home.allowed)
        XCTAssertTrue(home.canManage)
        XCTAssertEqual(home.campuses.map(\.label), ["Oak High School", "Pine High School"])
        XCTAssertEqual(home.events.count, 3)
        let game = home.events[1]
        XCTAssertEqual(game.title, "Varsity basketball")
        XCTAssertEqual(game.placeWords, "Oak High School, Main gym")
        XCTAssertEqual(game.priceWords, "$5.50")
        XCTAssertEqual(game.handedOutWords, "12 of 300 handed out")
        XCTAssertEqual(game.scannedWords, "4 scanned")
        XCTAssertEqual(game.seatsLeft, 288)
        XCTAssertTrue(game.sample)
        XCTAssertEqual(game.address, "100 Oak St")
        XCTAssertNil(home.events[0].address, "a blank address is no address")
        XCTAssertEqual(home.events[0].priceWords, "Free")
    }

    func testEventsAreGroupedTodayComingUpAndEarlier() {
        let groups = GameTickets.Home(json: json(list)).groups(now: now, calendar: calendar)
        XCTAssertEqual(groups.map(\.title), ["Today", "Coming up", "Earlier"])
        XCTAssertEqual(groups[0].events.map(\.id), ["e1"], "7 PM the same evening in Sugar Land is today")
        XCTAssertEqual(groups[1].events.map(\.id), ["e2"])
        XCTAssertEqual(groups[2].events.map(\.id), ["e3"])
    }

    func testTimesAreSaidOnThePhonesClock() {
        let home = GameTickets.Home(json: json(list))
        XCTAssertEqual(home.events[1].whenWords(now: now, calendar: calendar), "Today at 7:00 PM")
        XCTAssertEqual(home.events[0].whenWords(now: now, calendar: calendar), "Fri, Jan 8, 2027 at 7:00 PM")
        let tomorrowNoon = GameTickets.date("2026-12-21T18:05:00+00:00")
        XCTAssertEqual(GameTickets.whenWords(tomorrowNoon, now: now, calendar: calendar), "Tomorrow at 12:05 PM")
        XCTAssertEqual(GameTickets.whenWords(nil, now: now, calendar: calendar), "Time not set")
    }

    func testPricesAndCounts() {
        XCTAssertEqual(GameTickets.priceWords(0), "Free")
        XCTAssertEqual(GameTickets.priceWords(5), "$5")
        XCTAssertEqual(GameTickets.priceWords(7.5), "$7.50")
        XCTAssertEqual(GameTickets.priceText(7.5), "7.50")
        XCTAssertEqual(GameTickets.priceText(0), "0")
        XCTAssertEqual(GameTickets.count(1, "ticket", "tickets"), "1 ticket")
        XCTAssertEqual(GameTickets.count(3, "ticket", "tickets"), "3 tickets")
    }

    func testOneEventsCardAndItsTickets() {
        let card = GameTickets.EventCard(json: json(#"""
        {"allowed": true, "can_manage": true, "can_scan": true,
         "event": {"id": "e1", "title": "Varsity basketball", "campus": "c1", "campus_name": "Oak High School", "venue": "Main gym",
                   "starts_at": "2026-12-21T01:00:00+00:00", "price": 0, "capacity": 300, "status": "Open", "issued": 3, "scanned": 1},
         "tickets": [
           {"id": "t1", "holder": "Garcia family", "kind": "Comp", "serial": "ABCDEFGHJKLM", "issued_at": "2026-12-19T15:00:00+00:00",
            "scanned_at": "2026-12-20T15:02:00+00:00", "voided": false, "void_reason": null},
           {"id": "t2", "holder": "Lee family", "kind": "Comp", "serial": "NPQRSTUVWXYZ", "issued_at": "2026-12-19T15:00:00+00:00",
            "scanned_at": null, "voided": true, "void_reason": "Family can't come"},
           {"id": "t3", "holder": "Visiting team", "kind": "Sold", "serial": "23456789ABCD", "issued_at": "2026-12-19T15:00:00+00:00",
            "scanned_at": null, "voided": false, "void_reason": null}]}
        """#))
        XCTAssertTrue(card.allowed)
        XCTAssertTrue(card.canScan)
        XCTAssertEqual(card.event?.title, "Varsity basketball")
        XCTAssertEqual(card.tickets.count, 3)
        XCTAssertEqual(card.ticketsWords, "3 tickets, 1 scanned, 1 void")
        XCTAssertEqual(card.tickets[0].stateWords(now: now, calendar: calendar), "Scanned at 9:02 AM")
        XCTAssertEqual(card.tickets[1].stateWords(now: now, calendar: calendar), "Void. Family can't come.")
        XCTAssertEqual(card.tickets[2].stateWords(now: now, calendar: calendar), "Not scanned yet")
        XCTAssertTrue(card.tickets[0].canVoidOnPhone)
        XCTAssertFalse(card.tickets[1].canVoidOnPhone, "already void")
        XCTAssertFalse(card.tickets[2].canVoidOnPhone, "a sold ticket's void and refund are on the website")
        XCTAssertEqual(card.tickets[0].spacedSerial, "ABCD EFGH JKLM")
    }

    func testARefusalCarriesItsReason() {
        let card = GameTickets.EventCard(json: json(#"{"allowed": false, "reason": "This event opens for Facility Rentals. Ask them."}"#))
        XCTAssertFalse(card.allowed)
        XCTAssertNil(card.event)
        XCTAssertEqual(card.reason, "This event opens for Facility Rentals. Ask them.")
        let home = GameTickets.Home(json: json(#"{"allowed": false, "reason": "Game tickets are run by Facility Rentals."}"#))
        XCTAssertFalse(home.allowed)
        XCTAssertTrue(home.events.isEmpty)
    }

    func testANewEventNeedsEachFactBeforeItSaves() {
        var draft = GameTickets.Draft.new(now: now, calendar: calendar)
        XCTAssertTrue(draft.isNew)
        XCTAssertEqual(GameTickets.whenWords(draft.startsAt, now: now, calendar: calendar), "Tomorrow at 7:00 PM")
        XCTAssertNil(draft.args())
        XCTAssertEqual(draft.problem, "Give the event a title of at least 3 letters.")
        draft.title = "  Varsity basketball "
        XCTAssertEqual(draft.problem, "Choose the campus the event is at.")
        draft.campus = "c1"
        XCTAssertEqual(draft.problem, "Say where on campus it is, such as Main gym.")
        draft.venue = "Main gym"
        XCTAssertEqual(draft.problem, "Write how many seats, as a whole number from 1 to 50,000.")
        draft.seats = "1,200"
        draft.price = "abc"
        XCTAssertEqual(draft.problem, "Write the price as a number, such as 5 or 7.50. Use 0 for free.")
        draft.price = "$7.50"
        XCTAssertNil(draft.problem)
        let args = draft.args(timeZone: calendar.timeZone)
        let fields = args?["p_fields"]
        XCTAssertEqual(fields?["title"]?.string, "Varsity basketball")
        XCTAssertEqual(fields?["capacity"]?.number, 1200)
        XCTAssertEqual(fields?["price"]?.number, 7.5)
        XCTAssertEqual(fields?["starts_at"]?.string, "2026-12-21T19:00:00-06:00")
        XCTAssertNil(fields?["id"], "a new event has no id")
        XCTAssertNil(fields?["status"], "a new event opens")
    }

    func testChangingAnEventSendsItsIdAndStatus() {
        let event = GameTickets.Home(json: json(list)).events[1]
        var draft = GameTickets.Draft(event: event, now: now)
        XCTAssertFalse(draft.isNew)
        XCTAssertEqual(draft.price, "5.50")
        XCTAssertEqual(draft.seats, "300")
        XCTAssertEqual(draft.note, "Doors open at 6.")
        draft.status = "Cancelled"
        let fields = draft.args(timeZone: calendar.timeZone)?["p_fields"]
        XCTAssertEqual(fields?["id"]?.string, "e1")
        XCTAssertEqual(fields?["status"]?.string, "Cancelled")
        XCTAssertEqual(fields?["campus"]?.string, "c1")
    }

    func testHandingOutAndVoidingTickets() {
        XCTAssertNil(GameTickets.issueArgs(event: "e1", holder: " G ", count: 2), "a holder's name is needed")
        XCTAssertNil(GameTickets.issueArgs(event: "e1", holder: "Garcia family", count: 0))
        XCTAssertNil(GameTickets.issueArgs(event: "e1", holder: "Garcia family", count: 21))
        let issue = GameTickets.issueArgs(event: "e1", holder: " Garcia family ", count: 2)
        XCTAssertEqual(issue, .object(["p_event": .string("e1"), "p_holder": .string("Garcia family"), "p_count": .number(2)]))
        let mailed = GameTickets.issueArgs(event: "e1", holder: "Garcia family", count: 2, email: " garcia@example.org ")
        XCTAssertEqual(mailed?["p_email"]?.string, "garcia@example.org")
        XCTAssertEqual(GameTickets.toldWords(json(#"{"allowed": true, "told": 2}"#)), " 2 people with tickets will get an email.")
        XCTAssertEqual(GameTickets.toldWords(json(#"{"allowed": true, "told": 0}"#)), "")
        XCTAssertNil(GameTickets.voidArgs(ticket: "t1", reason: "no"))
        XCTAssertEqual(GameTickets.voidArgs(ticket: "t1", reason: " Family can't come "),
                       .object(["p_ticket": .string("t1"), "p_reason": .string("Family can't come")]))
        let reply = json(#"{"allowed": true, "tickets": [{"id": "t1", "serial": "ABCDEFGHJKLM", "holder": "Garcia family"}, {"id": "t2", "serial": "NPQRSTUVWXYZ", "holder": "Garcia family"}]}"#)
        XCTAssertEqual(GameTickets.issuedWords(reply, holder: "Garcia family"),
                       "Handed out 2 tickets to Garcia family. Open a ticket to add it to Apple Wallet or show its code.")
        let refused = json(#"{"allowed": false, "reason": "That would be more tickets than seats. Hand out fewer."}"#)
        XCTAssertEqual(GameTickets.issuedWords(refused, holder: "Garcia family"), "That would be more tickets than seats. Hand out fewer.")
        XCTAssertTrue(GameTickets.noCharge.contains("no charge"))
        XCTAssertTrue(GameTickets.soldVoid.contains("website"))
    }

    func testTheCodeIsReadFromWhatWasTypedOrScanned() {
        XCTAssertEqual(GameTickets.serial(from: "abcd-efgh-jklm"), "ABCDEFGHJKLM")
        XCTAssertEqual(GameTickets.serial(from: " ABCD EFGH JKLM "), "ABCDEFGHJKLM")
        XCTAssertEqual(GameTickets.serial(from: "https://example.org/t/ABCDEFGHJKLM"), "ABCDEFGHJKLM")
        XCTAssertNil(GameTickets.serial(from: "ABCDEFGHJKL"), "eleven is too few")
        XCTAssertNil(GameTickets.serial(from: "ABCDEFGHJKL0"), "a zero is never in a code")
        XCTAssertNil(GameTickets.serial(from: ""))
        XCTAssertEqual(GameTickets.scanArgs("abcdefghjklm"), .object(["p_serial": .string("ABCDEFGHJKLM")]))
        XCTAssertNil(GameTickets.scanArgs("hello"))
        XCTAssertEqual(GameTickets.passArgs(ticket: "t1"), .object(["ticket": .string("t1")]))
    }

    func testTheGateSaysPlainlyWhetherToLetThemIn() {
        let admit = GameTickets.ScanResult(json: json(#"{"allowed": true, "admit": true, "event": "Varsity basketball", "holder": "Garcia family", "said": "Let them in. Garcia family, Varsity basketball."}"#))
        XCTAssertTrue(admit.admits)
        XCTAssertEqual(admit.title, "Let them in")
        XCTAssertEqual(admit.detail, "Garcia family, Varsity basketball.")

        let twice = GameTickets.ScanResult(json: json(#"{"allowed": true, "admit": false, "event": "Varsity basketball", "holder": "Garcia family", "said": "Already scanned at 7:02 PM. Each ticket lets one person in once."}"#))
        XCTAssertFalse(twice.admits)
        XCTAssertEqual(twice.tone, .deny)
        XCTAssertEqual(twice.title, "Don't let them in")
        XCTAssertEqual(twice.detail, "Already scanned at 7:02 PM. Each ticket lets one person in once.")

        let refused = GameTickets.ScanResult(json: json(#"{"allowed": false, "reason": "This ticket is for another campus's event. Scanning is for that campus."}"#))
        XCTAssertEqual(refused.tone, .refused)
        XCTAssertFalse(refused.admits)
        XCTAssertEqual(refused.detail, "This ticket is for another campus's event. Scanning is for that campus.")
    }

    func testTheSameCodeIsCheckedOnceEveryThreeSeconds() {
        var gate = GameTickets.ScanGate()
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(gate.take("ABCDEFGHJKLM", at: start))
        XCTAssertFalse(gate.take("ABCDEFGHJKLM", at: start.addingTimeInterval(1)))
        XCTAssertFalse(gate.take("ABCDEFGHJKLM", at: start.addingTimeInterval(2.9)))
        XCTAssertTrue(gate.take("NPQRSTUVWXYZ", at: start.addingTimeInterval(3)), "another ticket goes straight through")
        XCTAssertTrue(gate.take("ABCDEFGHJKLM", at: start.addingTimeInterval(3.5)))
        XCTAssertFalse(gate.take("ABCDEFGHJKLM", at: start.addingTimeInterval(4)))
        XCTAssertTrue(gate.take("ABCDEFGHJKLM", at: start.addingTimeInterval(6.6)))
    }

    func testTheWalletPassOrWhyThereIsNone() {
        let bytes = Data([0x50, 0x4B, 0x03, 0x04])
        let ready = json("{\"allowed\": true, \"pass\": \"\(bytes.base64EncodedString())\"}")
        XCTAssertEqual(GameTickets.passReply(ready), .pass(bytes))
        let notSetUp = json(#"{"allowed": false, "reason": "The district has not set up its pass certificate. Show the code on screen."}"#)
        XCTAssertEqual(GameTickets.passReply(notSetUp), .refused("The district has not set up its pass certificate. Show the code on screen."))
        XCTAssertEqual(GameTickets.passReply(json(#"{"allowed": true, "pass": ""}"#)), .refused(GameTickets.noPassYet))
    }

    func testServerTimestampsAreRead() {
        XCTAssertNotNil(GameTickets.date("2026-12-20T19:00:00+00:00"))
        XCTAssertNotNil(GameTickets.date("2026-12-20T19:00:00.123456+00:00"))
        XCTAssertNotNil(GameTickets.date("2026-12-20 19:00:00+00"))
        XCTAssertNotNil(GameTickets.date("2026-12-20T19:00:00Z"))
        XCTAssertNil(GameTickets.date(""))
        XCTAssertNil(GameTickets.date(nil))
        XCTAssertEqual(GameTickets.date("2026-12-20T19:00:00.5+00:00"), GameTickets.date("2026-12-20T19:00:00+00:00"))
        XCTAssertEqual(GameTickets.iso(GameTickets.date("2026-12-21T01:00:00+00:00")!, timeZone: calendar.timeZone),
                       "2026-12-20T19:00:00-06:00")
    }
}
