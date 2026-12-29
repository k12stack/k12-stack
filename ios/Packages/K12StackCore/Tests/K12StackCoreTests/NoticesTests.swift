import XCTest
@testable import K12StackCore

final class NoticesTests: XCTestCase {
    private func json(_ text: String) -> JSONValue {
        (try? JSONValue.parse(Data(text.utf8))) ?? .null
    }

    private let answer = #"""
    {"unread": 1,
     "items": [{"id": "n1", "topic": "technology.ticket_assigned", "title": "Ticket IT-1006 is yours", "body": "High priority.", "link": "#/technology/my-work?t=IT-1006", "created_at": "2026-12-29T14:00:00+00:00", "read_at": null},
               {"id": "n2", "topic": "core.thanks", "title": "Thank you", "body": "", "link": null, "created_at": "2026-12-28T14:00:00+00:00", "read_at": "2026-12-28T15:00:00+00:00"}],
     "topics": [{"topic": "people.sub_offer", "label": "A sub job is open for you", "required": false, "default_channels": ["inapp"]},
                {"topic": "planning.step_due", "label": "An action step you have is due soon or past due", "required": false, "default_channels": ["inapp", "email"]},
                {"topic": "governance.hold_notice", "label": "Records you keep are under a legal hold", "required": true, "default_channels": ["inapp", "email"]}],
     "prefs": [{"topic": "planning.step_due", "channels": ["email", "sms"], "quiet_start": "21:00:00", "quiet_end": "06:00:00", "sms_phone": "2815550100", "sms_consent_at": "2026-12-01T00:00:00+00:00"},
               {"topic": "governance.hold_notice", "channels": ["email"], "quiet_start": null, "quiet_end": null, "sms_phone": null, "sms_consent_at": null}]}
    """#

    func testTheListSaysWhatIsNew() {
        let n = Notices(json: json(answer))
        XCTAssertEqual(n.newWords, "1 new")
        XCTAssertEqual(n.items.map(\.isNew), [true, false])
        XCTAssertEqual(Notices(json: .null).newWords, "Nothing new")
    }

    func testAPersonsChoicesWinAndWhatIsAlwaysOnStaysOn() {
        let n = Notices(json: json(answer))
        XCTAssertEqual(n.topics.map(\.inApp), [true, false, true])
        XCTAssertEqual(n.topics.map(\.email), [false, true, true])
        XCTAssertEqual(n.topics(matching: " STEP ").map(\.id), ["planning.step_due"])
    }

    func testSavingOneKindKeepsTextsAndQuietHours() {
        let n = Notices(json: json(answer))
        var step = n.topics[1]
        step.inApp = true
        let args = n.saveArgs(step)
        XCTAssertEqual(args["p_channels"], .array([.string("inapp"), .string("email"), .string("sms")]))
        XCTAssertEqual(args["p_quiet_start"], .string("21:00:00"))
        XCTAssertEqual(args["p_sms_phone"], .string("2815550100"))
        XCTAssertEqual(args["p_sms_consent"], .bool(true))
    }

    func testANoticeOpensThePhonesOwnScreen() {
        let plans = AppArea.Screen(stack: "planning_funding", screen: "Plans", title: "Plans", symbol: "list.bullet.clipboard")
        let subs = AppArea.Screen(stack: "campus", screen: "Sub jobs", title: "Sub jobs", symbol: "calendar")
        let areas = [AppArea(name: "Planning and Funding", screens: [plans]), AppArea(name: "Employee", screens: [subs])]
        XCTAssertEqual(Notices.place(for: "#/technology/my-work?t=IT-1006", in: areas), .ticket("IT-1006"))
        XCTAssertEqual(Notices.place(for: "#/technology/my-work", in: areas), .tickets)
        XCTAssertEqual(Notices.place(for: "#/campus/my-tickets?t=IT-9", in: areas), .myTicket("IT-9"))
        XCTAssertEqual(Notices.place(for: "#/planning_funding/plans?plan=abc", in: areas), .screen(plans))
        XCTAssertEqual(Notices.place(for: "#/campus/sub-jobs", in: areas), .screen(subs))
        XCTAssertEqual(Notices.place(for: "#/planning_funding/reviews", in: areas), .web("#/planning_funding/reviews"), "a screen the person doesn't have on the phone opens on the website")
        XCTAssertNil(Notices.place(for: nil, in: areas))
    }
}
