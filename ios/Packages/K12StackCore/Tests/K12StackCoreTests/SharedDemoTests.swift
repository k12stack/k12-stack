import XCTest
@testable import K12StackCore

/// One demo for everybody, and who may start it over (0730).
final class SharedDemoTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testWhichDemoAVisitorIsIn() {
        XCTAssertEqual(SharedDemo.id(whoami: json(#"{"signed_in": false, "org": {"id": "dede0000-1", "shared": true}}"#)), "dede0000-1")
        XCTAssertNil(SharedDemo.id(whoami: json(#"{"signed_in": true, "org": {"id": "dede0000-1", "shared": true}}"#)))
        XCTAssertNil(SharedDemo.id(whoami: json(#"{"signed_in": false, "org": {"id": "p", "practice": true}}"#)))
        // a server from before 0730
        XCTAssertNil(SharedDemo.id(whoami: json(#"{"signed_in": false, "org": {"id": "s", "kind": "sandbox"}}"#)))
    }

    func testWhatTheServerSays() {
        let visitor = SharedDemo(json(#"{"allowed": true, "demo": true, "org": "dede0000-1", "opened_at": "2026-12-25T09:00:04+00:00", "starting_over": false, "may_start_over": false}"#))
        XCTAssertEqual(visitor?.org, "dede0000-1")
        XCTAssertNotNil(visitor?.openedAt)
        XCTAssertEqual(visitor?.mayStartOver, false)
        XCTAssertNil(visitor?.failed)
        let owner = SharedDemo(json(#"{"demo": true, "org": "dede0000-1", "starting_over": true, "may_start_over": true, "last": {"outcome": "Failed", "says": "no room"}}"#))
        XCTAssertEqual(owner?.mayStartOver, true)
        XCTAssertEqual(owner?.startingOver, true)
        XCTAssertEqual(owner?.failed, "no room")
        XCTAssertNil(SharedDemo(json(#"{"allowed": true, "demo": false}"#)))
        XCTAssertNil(SharedDemo(nil))
    }
}
