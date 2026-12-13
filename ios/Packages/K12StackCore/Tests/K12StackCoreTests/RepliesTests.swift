import XCTest
@testable import K12StackCore

final class RepliesTests: XCTestCase {
    func testAPrivateAnswerWithNoQuietSentenceStaysOnTheScreen() {
        let reply = AnswerReply(say: "Athletics has $40.00 available.", quiet: nil, isPrivate: true)
        XCTAssertEqual(reply.spoken(sayAmounts: false), "The answer is on your screen.")
        XCTAssertEqual(reply.spoken(sayAmounts: true), "Athletics has $40.00 available.")
    }

    func testAnAnswerIsReadAsTheServerSentIt() {
        let reply = AnswerReply(json: json(##"{"facts": {"item": "toner"}, "missing": [], "say": "Toner: 3 on hand.", "rows": [{"label": "Toner", "value": 3, "detail": "Reorder at 5", "tone": "warn"}], "count": 1, "link": "#/business_office/inventory", "private": false}"##))
        XCTAssertEqual(reply.say, "Toner: 3 on hand.")
        XCTAssertEqual(reply.rows, [AnswerRow(label: "Toner", value: "3", detail: "Reorder at 5", tone: "warn")])
        XCTAssertEqual(reply.count, 1)
        XCTAssertEqual(reply.link, "#/business_office/inventory")
        XCTAssertEqual(reply.facts["item"]?.string, "toner")
        XCTAssertTrue(reply.missing.isEmpty)
    }

    func testWorkIsCountedAloudAndNeverNamed() {
        let items = WorkItem.list(from: json(##"{"allowed": true, "count": 2, "items": [{"source": "review", "stack": "sped", "key": "1", "title": "Review the plan for a named student", "detail": "", "due": "2026-12-15", "link": "#/sped/plans"}, {"source": "todo", "stack": "hr", "key": "2", "title": "Approve a leave request", "detail": "", "due": null, "link": null}]}"##))
        XCTAssertEqual(items.count, 2)
        XCTAssertNil(items[1].due)
        XCTAssertEqual(WorkItem.spokenCount(items.count), "2 things are waiting on you. They are on your screen.")
        XCTAssertEqual(WorkItem.spokenCount(1), "One thing is waiting on you. It is on your screen.")
        XCTAssertEqual(WorkItem.spokenCount(0), "Nothing is waiting on you.")
        XCTAssertEqual(WorkItem.list(from: json(#"{"allowed": false, "reason": "Sign in first."}"#)), [])
    }

    func testJSONKeepsWhatTheServerSent() throws {
        let value = json(#"{"a": 1, "b": "two", "c": [true, null], "d": 2.5}"#)
        XCTAssertEqual(value["a"]?.text, "1")
        XCTAssertEqual(value["d"]?.text, "2.5")
        XCTAssertEqual(value["c"]?.array?.first?.bool, true)
        XCTAssertEqual(value["c"]?.array?.last?.isNull, true)
        XCTAssertEqual(try JSONValue.parse(value.data), value)
        XCTAssertTrue(JSONValue.string("  ").isBlank)
        XCTAssertFalse(JSONValue.number(0).isBlank)
    }
}
