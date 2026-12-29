import XCTest
@testable import K12StackCore

/// Required training and training sessions (0834, 0835): the server describes both screens once, and the phone draws them.
final class TrainingScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { (try? JSONValue.parse(Data(text.utf8))) ?? .null }

    func testThePhoneDrawsBothScreens() {
        XCTAssertTrue(GovernanceScreens.draws("campus", "Training"))
        XCTAssertTrue(GovernanceScreens.draws("hr", "Required training"))
    }

    func testASessionCanBeOfferedAndSignedInTo() throws {
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "campus", "screen": "Training", "tiles": [{"label": "Credit hours this year", "value": "1.5"}],
         "actions": [{"id": "code", "label": "Sign in with the code", "call": "training_sign_in", "args": {}, "done": "{say}", "style": "primary",
                      "fields": [{"name": "p_code", "arg": "p_code", "label": "The code read out in the room", "kind": "text", "required": true}]},
                     {"id": "print-training_transcript_paper", "label": "Print my transcript", "kind": "print", "call": "training_transcript_paper", "args": {}, "fields": []}],
         "sections": [{"title": "Sessions to sign up for", "rows": [{"id": "s1", "title": "Reading groups", "status": "1 seat left",
                      "open": {"screen": "Training", "ref": "s1"},
                      "actions": [{"id": "up", "label": "Sign up", "call": "training_sign_up", "args": {"p_session": "s1"}, "fields": [], "done": "{say}"}]}]}]}
        """#))
        XCTAssertTrue(screen.allowed)
        XCTAssertEqual(screen.actions.map(\.call), [.training_sign_in, .training_transcript_paper])
        XCTAssertTrue(screen.actions[1].givesPaper)
        XCTAssertEqual(screen.sections.first?.rows.first?.actions.first?.call, .training_sign_up)
    }

    func testNothingAboutTrainingWaitsForASignal() {
        XCTAssertFalse(Outbox.mayWait(.training_sign_in, .object(["p_code": .string("123456")])), "A seat and a sign-in need the server's answer")
        XCTAssertFalse(Outbox.mayWait(.record_training, .object([:])))
    }

    func testTheListComesAsAFile() {
        let file = GovernanceScreens.Action.written(json(#"{"allowed": true, "name": "bus-safety-2026-12-29.csv", "text": "Name,Job title"}"#))
        XCTAssertEqual(file?.name, "bus-safety-2026-12-29.csv")
        XCTAssertEqual(file?.words, "Name,Job title")
    }
}
