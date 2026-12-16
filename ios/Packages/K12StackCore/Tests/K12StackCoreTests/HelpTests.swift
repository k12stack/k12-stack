import Foundation
import XCTest
@testable import K12StackCore

/// Help on a work order, Spanish notes and what the to-do card offers each role (0229).
final class HelpTests: XCTestCase {
    private func order(mayUpdate: Bool, mayAssign: Bool, status: String = "Open") -> WorkOrder {
        WorkOrder(id: "WO-2274", title: "PM: AHU-2, gym", status: status, mayUpdate: mayUpdate, mayAssign: mayAssign)
    }

    func testAManagerAssignsSetsPriorityAndWorksIt() {
        let actions = WorkOrderAction.available(for: order(mayUpdate: true, mayAssign: true))
        XCTAssertEqual(actions, [.assign, .priority, .start, .hold, .note, .close, .help])
    }

    func testATechnicianUpdatesAndClosesButDoesNotAssign() {
        let actions = WorkOrderAction.available(for: order(mayUpdate: true, mayAssign: false, status: "In progress"))
        XCTAssertEqual(actions, [.hold, .note, .close, .help])
        XCTAssertFalse(actions.contains(.assign))
        XCTAssertFalse(actions.contains(.priority))
    }

    func testSomeoneWhoMayOnlyReadGetsNothingAndAClosedOneOffersNothing() {
        XCTAssertEqual(WorkOrderAction.available(for: order(mayUpdate: false, mayAssign: false)), [])
        XCTAssertEqual(WorkOrderAction.available(for: order(mayUpdate: true, mayAssign: true, status: "Completed")), [])
    }

    func testPriorityGoesToTheStacksOwnFunction() {
        XCTAssertEqual(WorkOrderArgs.priority("WO-2274", "High"),
                       .object(["p_id": .string("WO-2274"), "p_priority": .string("High")]))
        XCTAssertEqual(WorkOrderAction.priorities, ["Low", "Medium", "High", "Emergency"])
    }

    func testASpanishNoteKeepsTheEnglishFirstAndTheSpanishAfter() {
        let note = NoteText.forWorkOrder(english: "Replaced the belt on AHU-2.", spanish: "Cambié la banda del AHU-2.")
        XCTAssertEqual(note, "Replaced the belt on AHU-2.\n\n(Original, Spanish) Cambié la banda del AHU-2.")
        XCTAssertEqual(NoteText.english(of: note), "Replaced the belt on AHU-2.")
        XCTAssertEqual(NoteText.parts(of: note).spanish, "Cambié la banda del AHU-2.")
        XCTAssertNil(NoteText.parts(of: "Plain note.").spanish)
        XCTAssertEqual(NoteText.forWorkOrder(english: "Done and tested.", spanish: nil), "Done and tested.")
        XCTAssertEqual(NoteText.forWorkOrder(english: "", spanish: "Listo."), "Listo.")
        XCTAssertNil(CloseOutStep.completeProblem(note: NoteText.english(of: note)))
    }

    func testTheLanguageComesFromItsCode() {
        XCTAssertEqual(AppLanguage(code: "es-US"), .spanish)
        XCTAssertEqual(AppLanguage(code: "es"), .spanish)
        XCTAssertEqual(AppLanguage(code: "en-GB"), .english)
        XCTAssertEqual(AppLanguage(code: nil), .english)
        XCTAssertEqual(AppLanguage.spanish.speechLocale, "es-US")
    }

    func testTheHelpRequestCarriesTheChatThePhotoAndTheLanguageOnly() throws {
        let turns = [
            HelpTurn(role: .helper, text: "Hi"),
            HelpTurn(role: .technician, text: "The fan won't start."),
            HelpTurn(role: .helper, text: "Is the breaker on?"),
            HelpTurn(role: .technician, text: "  Yes, it's on. "),
        ]
        let body = try HelpChat.body(workOrder: "WO-2274", turns: turns, photoJPEG: Data([0xFF, 0xD8, 0xFF]), language: .spanish)
        XCTAssertEqual(body["work_order"]?.string, "WO-2274")
        XCTAssertEqual(body["language"]?.string, "es")
        let messages = body["messages"]?.array ?? []
        XCTAssertEqual(messages.count, 3, "the chat starts with the technician")
        XCTAssertEqual(messages.first?["role"]?.string, "user")
        XCTAssertEqual(messages.last?["text"]?.string, "Yes, it's on.")
        XCTAssertEqual(body["image"]?.string, "data:image/jpeg;base64,/9j/")
        XCTAssertEqual(Set(body.object?.keys.map { $0 } ?? []), ["work_order", "messages", "language", "image"])
    }

    func testTheHelpRequestNeedsAQuestionAndKeepsTheLastTwelve() throws {
        XCTAssertThrowsError(try HelpChat.body(workOrder: "WO-1", turns: [HelpTurn(role: .helper, text: "Hi")], photoJPEG: nil, language: .english))
        var turns: [HelpTurn] = []
        for i in 0..<20 {
            turns.append(HelpTurn(role: .technician, text: "Question \(i)"))
            turns.append(HelpTurn(role: .helper, text: "Answer \(i)"))
        }
        turns.append(HelpTurn(role: .technician, text: "Last question"))
        let body = try HelpChat.body(workOrder: "WO-1", turns: turns, photoJPEG: nil, language: .english)
        let messages = body["messages"]?.array ?? []
        XCTAssertLessThanOrEqual(messages.count, HelpChat.maxTurns)
        XCTAssertEqual(messages.first?["role"]?.string, "user")
        XCTAssertEqual(messages.last?["text"]?.string, "Last question")
        XCTAssertNil(body["image"])
    }

    func testTheHelpAnswerIsReadAsTheServiceSendsIt() {
        XCTAssertEqual(HelpChat.reply(.object(["allowed": .bool(true), "answer": .string("Check the belt."),
                                               "vendor": .string("Anthropic"), "model": .string("m"), "own_key": .bool(false)])),
                       .answer(text: "Check the belt.", vendor: "Anthropic", model: "m", ownKey: false))
        XCTAssertEqual(HelpChat.reply(.object(["allowed": .bool(false), "set_up": .bool(true), "reason": .string("Not set up.")])),
                       .notSetUp("Not set up."))
        XCTAssertEqual(HelpChat.reply(.object(["allowed": .bool(false), "reason": .string("Not yours.")])), .refused("Not yours."))
        XCTAssertEqual(HelpChat.credit(vendor: "OpenAI (own key)", ownKey: true), "ChatGPT, with your own key")
        XCTAssertEqual(HelpChat.credit(vendor: "Anthropic", ownKey: false), "Claude, with the district's key")
    }

    func testAKeyIsNeverReadBackOnlyItsEnding() {
        let status = AIKeyStatus(json: .object(["allowed": .bool(true), "has_key": .bool(true), "provider": .string("anthropic"),
                                                "model": .string("m"), "last4": .string("4f2a"), "may_set": .bool(true)]))
        XCTAssertEqual(status.summary, "Claude (Anthropic), m, ending 4f2a")
        XCTAssertTrue(status.maySet)
        XCTAssertEqual(AIKeyStatus(json: .object(["allowed": .bool(true), "has_key": .bool(false)])).summary, "None saved")
        XCTAssertEqual(AIProvider.saveArgs(.openai, model: " m ", key: " sk-123 "),
                       .object(["p_provider": .string("openai"), "p_model": .string("m"), "p_key": .string("sk-123")]))
    }

    func testTheHelpServiceIsCalledOnTheDistrictsOwnServer() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://k12.example.org", key: "sb_publishable_x"))
        let made = requests.function(.woHelp, body: .object(["work_order": .string("WO-1")]), accessToken: "t")
        XCTAssertEqual(made.url?.absoluteString, "https://k12.example.org/functions/v1/wo-help")
        XCTAssertEqual(made.httpMethod, "POST")
        XCTAssertEqual(made.value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertEqual(made.timeoutInterval, ServerRequests.functionTimeout)
    }

    func testARefusalFromAServiceIsReadInItsOwnWords() {
        let error = ServerError.from(status: 403, body: Data(#"{"allowed": false, "reason": "Not your work order."}"#.utf8))
        XCTAssertEqual(error.message, "Not your work order.")
    }
}
