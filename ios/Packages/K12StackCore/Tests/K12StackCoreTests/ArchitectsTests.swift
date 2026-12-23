import XCTest
@testable import K12StackCore

final class ArchitectsTests: XCTestCase {
    private func json(_ text: String) throws -> JSONValue { try JSONValue.parse(Data(text.utf8)) }

    func testTheSuperintendentIsOfferedItAsTheBackupAndSaysWhy() throws {
        let offer = ArchitectOffer(json: try json(#"{"allowed": true, "may": true, "kind": "Backup", "on": false, "have": 2}"#))
        XCTAssertTrue(offer.may && offer.backup && !offer.on)
        XCTAssertNil(offer.startArgs(reason: "   "), "The backup says why first")
        XCTAssertEqual(offer.startArgs(reason: " Both are out ")?["p_reason"]?.string, "Both are out")
    }

    func testATurnEndsWhenTheServerSays() throws {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        let said = ArchitectOffer.until(try json(#"{"until": "2026-12-23T04:40:00.123456+00:00"}"#), now: now)
        XCTAssertEqual(said.timeIntervalSince1970, 1_798_000_800, accuracy: 1)
        XCTAssertEqual(ArchitectOffer.until(try json("{}"), now: now), now.addingTimeInterval(3600))
    }

    func testOneOfTheTwoNeedsNoReasonAndNoOneElseIsOfferedIt() throws {
        let named = ArchitectOffer(json: try json(#"{"may": true, "kind": "Named", "have": 2}"#))
        XCTAssertEqual(named.startArgs(reason: "")?["p_reason"]?.isNull, true)
        XCTAssertFalse(ArchitectOffer(json: try json(#"{"allowed": true, "may": false, "kind": null}"#)).may)
    }

    func testTheListSaysWhoTheyAreAndNoOneEndsTheirOwn() throws {
        let list = Architects(json: try json(#"""
        {"allowed": true, "have": 1, "least": 2, "can_change": true,
         "architects": [{"id": "a1", "name": "Ana Ruiz", "email": "ana@example.org", "on_staff": true, "you": true, "note": null},
                        {"id": "a2", "name": "Lee Park", "email": "lee@example.org", "on_staff": false, "you": false, "note": "Hasn't signed in yet"}],
         "backup": [{"name": "Pat Cole"}], "used": [{"name": "Pat Cole", "at": "2026-12-22T21:05:00-06:00", "reason": "Trying it"}]}
        """#))
        XCTAssertTrue(list.tooFew)
        XCTAssertEqual(list.backup, ["Pat Cole"])
        XCTAssertFalse(list.mayEnd(list.list[0]))
        XCTAssertTrue(list.mayEnd(list.list[1]))
        XCTAssertEqual(list.list[1].note, "Hasn't signed in yet")
        XCTAssertNotNil(list.used.first?.at)
        XCTAssertEqual(Architects.endArgs(list.list[1])["p_architect"]?.string, "a2")
    }

    func testNamingTakesAnEmailAndANameOnlyForSomeoneNew() {
        XCTAssertNil(Architects.nameArgs(email: "ana", name: ""))
        XCTAssertEqual(Architects.nameArgs(email: " ana@example.org ", name: "")?["p_email"]?.string, "ana@example.org")
        XCTAssertEqual(Architects.nameArgs(email: "ana@example.org", name: "")?["p_full_name"]?.isNull, true)
    }
}
