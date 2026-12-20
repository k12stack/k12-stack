import Foundation
import XCTest
@testable import K12StackCore

/// Apple Intelligence looking up a person's own answers: only keys the server offered, only the screen's words,
/// a private answer's amounts left out, and a lead sentence that adds no number of its own.
final class PhoneAskTests: XCTestCase {
    private let offers = [
        Offer(kind: .answer, key: "transportation.today", title: "Drivers out and buses down today", say: ["drivers out", "buses down"]),
        Offer(kind: .answer, key: "people.leave_balance", title: "My leave balance", isPrivate: true),
        Offer(kind: .process, key: "facilities.work_order", title: "Report a problem"),
    ]

    func testOnlyOfferedAnswerKeysAreLookedUp() {
        XCTAssertEqual(PhoneAsk.key(" transportation.today ", among: offers), "transportation.today")
        XCTAssertEqual(PhoneAsk.key("\"people.leave_balance\"", among: offers), "people.leave_balance")
        XCTAssertNil(PhoneAsk.key("facilities.work_order", among: offers), "a request is never started this way")
        XCTAssertNil(PhoneAsk.key("finance.old_invoices", among: offers), "a key the person was not offered")
    }

    func testTheInstructionsListOnlyAnswers() {
        let text = PhoneAsk.instructions(offers, language: .english)
        XCTAssertTrue(text.contains("- transportation.today: Drivers out and buses down today (drivers out; buses down)"))
        XCTAssertTrue(text.contains("- people.leave_balance: My leave balance"))
        XCTAssertFalse(text.contains("facilities.work_order"))
        XCTAssertTrue(text.contains("Answer in English."))
    }

    func testTheModelReadsTheScreensWordsAndAPrivateAnswerWithoutAmounts() {
        let open = AnswerReply(say: "2 drivers are out and bus 14 is down.",
                               rows: [AnswerRow(label: "Route 7", value: "No driver", detail: "Asked: Pat")])
        let text = PhoneAsk.toolText(.answer(open, offers[0]))
        XCTAssertEqual(text, "Drivers out and buses down today: 2 drivers are out and bus 14 is down.\n- Route 7: No driver (Asked: Pat)")
        let mine = AnswerReply(say: "You have 41.5 hours of leave.", quiet: "Your leave balance is on the screen.", isPrivate: true,
                               rows: [AnswerRow(label: "Sick", value: "41.5 hours")])
        let quiet = PhoneAsk.toolText(.answer(mine, offers[1]))
        XCTAssertEqual(quiet, "My leave balance: Your leave balance is on the screen.")
        XCTAssertFalse(quiet.contains("41.5"))
    }

    func testTheLeadAddsNoNumberOfItsOwn() {
        let reply = AnswerReply(say: "2 drivers are out and bus 14 is down.")
        let turns: [Turn] = [.answer(reply, offers[0])]
        XCTAssertEqual(PhoneAsk.lead("Two drivers are out today, and bus 14 is down.", from: turns),
                       "Two drivers are out today, and bus 14 is down.")
        XCTAssertNil(PhoneAsk.lead("3 drivers are out and bus 14 is down.", from: turns), "a number the answer did not give")
        XCTAssertNil(PhoneAsk.lead("   ", from: turns))
    }

    func testAnAnswerThatNeedsMoreSaysSo() {
        let fact = Fact(key: "bus", label: "Bus", ask: "Which bus?", kind: .text)
        let pending = Pending(offer: offers[0], said: "where is it")
        let text = PhoneAsk.toolText(.ask(Question(text: "Which bus?", fact: fact), pending))
        XCTAssertEqual(text, "This answer needs one more thing from the person first: Which bus?")
        XCTAssertEqual(PhoneAsk.toolText(.refused("Not for you.")), "Not available: Not for you.")
    }

    func testTheDistrictIsAskedBeforeLookingUp() {
        let args = OnDeviceAI.checkArgs(.ask)
        XCTAssertEqual(args["p_use_case"]?.string, "drafting")
        XCTAssertEqual(args["p_action"]?.string, "draft")
    }
}
