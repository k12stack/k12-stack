import XCTest
@testable import K12StackCore

/// A district's public pages: which ones the phone opens, and a public information request filed and followed there (0787).
final class PublicRecordsTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testThePhoneListsTheBoardMeetingsAndRecordsPagesToo() {
        let pages = BoardPage.list(from: json(#"{"portals": [{"key": "jobs", "name": "Jobs", "open": true}, {"key": "board", "name": "Board meetings", "open": true, "blurb": "Agendas"}, {"key": "policies", "name": "Board policies", "open": false}, {"key": "budget", "name": "The budget", "open": true}, {"key": "records", "name": "Public information requests", "open": true}]}"#))
        XCTAssertEqual(pages.map(\.key), ["board", "budget", "records"])
        XCTAssertEqual(pages[1].screen, "Budget")
        XCTAssertEqual(pages.first?.screen, "Board meetings")
    }

    func testARequestGoesInThePersonsOwnWordsWithOnlyWhatTheyFilledIn() {
        var ask = PublicRecords.Ask()
        ask.text = " Bus contracts, 2025 \n"
        ask.delivery = .electronic
        ask.email = " pat@example.com "
        XCTAssertEqual(ask.args(district: "demo"),
                       json(#"{"p_district": "demo", "p_fields": {"request_text": " Bus contracts, 2025 \n", "delivery": "Electronic copies", "email": "pat@example.com"}}"#))
    }

    func testTheNumberAndFollowCodeComeBackAndARefusalSaysWhy() {
        let filed = PublicRecords.Filed(json: json(#"{"allowed": true, "tracking_no": "PIR-2026-0042", "code": "AB12-CD34-EF56", "received_at": "2026-12-29T15:00:00Z", "emailed": true}"#))
        XCTAssertEqual(filed?.number, "PIR-2026-0042")
        XCTAssertEqual(filed?.code, "AB12-CD34-EF56")
        XCTAssertEqual(filed?.emailed, true)
        let no = json(#"{"allowed": false, "reason": "Say what records you are asking for."}"#)
        XCTAssertNil(PublicRecords.Filed(json: no))
        XCTAssertEqual(PublicRecords.reason(no), "Say what records you are asking for.")
    }

    func testWhereARequestStands() {
        XCTAssertEqual(PublicRecords.lookUp(district: "demo", number: " PIR-2026-0042 ", code: "ab12 "),
                       json(#"{"p_district": "demo", "p_tracking": "PIR-2026-0042", "p_code": "ab12"}"#))
        let stands = PublicRecords.Standing(json: json(#"{"allowed": true, "tracking_no": "PIR-2026-0042", "received_at": "2026-12-29T15:00:00Z", "says": "The district is working on your request.", "sent_at": null}"#))
        XCTAssertEqual(stands?.says, "The district is working on your request.")
        XCTAssertNil(stands?.sent)
        XCTAssertFalse(PublicRecords.Page(json: json(#"{"open": false}"#)).open)
    }
}
