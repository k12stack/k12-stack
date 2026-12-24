@testable import K12StackCore
import XCTest

/// What helps someone who listens or can't hear (0682): the advice beside Save, words kept with a file, and reading aloud.
final class EasyForEveryoneTests: XCTestCase {
    private func json(_ s: String) -> JSONValue { (try? JSONValue.parse(Data(s.utf8))) ?? .null }

    func testAdviceIsWhatTheServerFoundAndAnUnreadPdfIsForThePhoneToOpen() {
        let a = EasyForEveryone.Advice(json: json(#"""
        {"allowed": true, "fixed": "# One\n## Two", "findings": [
          {"rule": "picture", "file": "f1", "name": "Map.jpg", "say": "\"Map.jpg\" has no words saying what it shows.", "how": "A sentence is enough."},
          {"rule": "heading", "at": "Two", "say": "The heading \"Two\" skips a level.", "how": "In order."},
          {"rule": "pdf_look", "file": "f2", "name": "Sheet.pdf", "say": "Nobody has checked.", "how": ""}]}
        """#))
        XCTAssertEqual(a.findings.map(\.rule), ["picture", "heading"])
        XCTAssertEqual(a.unread, ["f2"])
        XCTAssertEqual(a.words, "2 things here would help some students")
        XCTAssertEqual(a.findings[0].ask, "What does it show?")
        XCTAssertTrue(a.findings[0].mayBeDecoration)
        XCTAssertNil(a.findings[1].ask)
        XCTAssertTrue(a.findings[1].fixesItself)
        XCTAssertEqual(a.fixed, "# One\n## Two")
        XCTAssertEqual(EasyForEveryone.Advice(json: json("{}")).findings, [])
    }

    func testWhatIsSentNamesTheFileAndNothingElse() {
        XCTAssertEqual(EasyForEveryone.wordsArgs("f1", words: "A map of Texas"), json(#"{"p_id": "f1", "p_words": "A map of Texas", "p_decorative": false}"#))
        XCTAssertEqual(EasyForEveryone.wordsArgs("f1", words: nil, decorative: true), json(#"{"p_id": "f1", "p_words": null, "p_decorative": true}"#))
        XCTAssertEqual(EasyForEveryone.lookedArgs("f2", hasText: false), json(#"{"p_id": "f2", "p_has_text": false}"#))
        XCTAssertFalse(EasyForEveryone.hasWords("  7 \n 8 "))
        XCTAssertTrue(EasyForEveryone.hasWords("Compare the fractions below."))
    }

    func testAFileKeepsTheWordsItsTeacherWrote() {
        let f = Classroom.files(json(#"[{"id": "f1", "name": "Map.jpg", "ext": "jpg", "words": "A map of Texas"}, {"id": "f2", "name": "a.pdf", "ext": "pdf"}]"#))
        XCTAssertEqual(f.map(\.words), ["A map of Texas", nil])
    }

    func testEachLineIsReadInTheLanguageItIsWrittenIn() {
        XCTAssertEqual(SchoolReading.language("Lee la página y escribe una oración."), .spanish)
        XCTAssertEqual(SchoolReading.language("Read the page and write a sentence."), .english)
        XCTAssertNil(SchoolReading.language("3/4"))
        XCTAssertEqual(SchoolReading.lines("# Fractions\n\nA fraction names **equal parts**.\n- One\n- Two"), ["Fractions", "A fraction names equal parts.", "One", "Two"])
        let lines = ["Read the page and then write what you think about it.", "Lee la página y luego escribe lo que piensas de ella.", "3/4"]
        XCTAssertEqual(SchoolReading.voices(lines, picked: nil, otherwise: .english), [.english, .spanish, SchoolReading.language(lines.joined(separator: " ")) ?? .english])
        XCTAssertEqual(SchoolReading.voices(lines, picked: .spanish, otherwise: .english), [.spanish, .spanish, .spanish])
    }

    func testAQuizThatTestsReadingSaysSo() {
        let on = FamilyApp.MyQuiz(json: json(#"{"allowed": true, "id": "z", "tries": 1}"#))
        XCTAssertTrue(on.readAloud)
        let off = FamilyApp.MyQuiz(json: json(#"{"allowed": true, "id": "z", "tries": 1, "read_aloud": false}"#))
        XCTAssertFalse(off.readAloud)
        XCTAssertEqual(off.rules.count, on.rules.count + 1)
        var e = Quizzes.Editor(json: json(#"{"id": "z", "class": "c", "settings": {"read_aloud_off": true}, "items": []}"#))
        XCTAssertTrue(e.readAloudOff)
        e.readAloudOff = false
        XCTAssertEqual(e.saveArgs(post: false)["p_settings"]?["read_aloud_off"], .bool(false), "Turning it back on is sent too")
    }
}
