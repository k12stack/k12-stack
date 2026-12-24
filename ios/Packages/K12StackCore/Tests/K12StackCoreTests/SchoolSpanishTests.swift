@testable import K12StackCore
import XCTest

/// The app's own words in Spanish (0597), from the same list as the website and held to the same cases.
final class SchoolSpanishTests: XCTestCase {
    private func json(_ s: String) -> JSONValue { (try? JSONValue.parse(Data(s.utf8))) ?? .null }

    func testSaysWhatTheWebsiteSays() {
        for (english, spanish) in SpanishCases.say { XCTAssertEqual(SchoolSpanish.say(english), spanish, english) }
        for words in SpanishCases.kept { XCTAssertEqual(SchoolSpanish.say(words), words) }
    }

    func testAScreenKeepsWhatIsSentBackAndWhatAPersonWrote() {
        let s = GovernanceScreens.Screen(json: SchoolSpanish.screen(json(#"""
        {"allowed": true, "title": "Messages", "intro": "About Mia.", "actions": [{"id": "reply", "label": "Write back", "call": "write_to_teacher", "args": {"p_student": "Grades"},
          "fields": [{"name": "p_body", "label": "Message", "kind": "long", "required": true, "value": "Home"}, {"name": "w", "label": "Why", "kind": "choice", "options": ["Lost item", {"value": "Paid", "label": "Paid"}]}], "submit": "Send", "done": "Sent."}],
         "tiles": [{"label": "Owed", "value": "None"}],
         "sections": [{"title": "Newest first", "read": true, "rows": [{"id": "1", "title": "Ms. Ortiz", "detail": "Dec 3, 2026, 3:00 PM", "status": "New", "body": "Nothing yet.", "open": {"screen": "Grades"},
           "translate": {"from": "en", "to": "es", "web": false}, "facts": [["Points", "None"]]}]}]}
        """#)))
        XCTAssertEqual(s.title, "Mensajes")
        XCTAssertEqual(s.intro, "Sobre Mia.")
        XCTAssertEqual(s.actions[0].label, "Responder")
        XCTAssertEqual(s.actions[0].args["p_student"]?.string, "Grades")
        XCTAssertEqual(s.actions[0].fields[0].value, "Home")
        XCTAssertEqual(s.actions[0].fields[1].options.map(\.value), ["Lost item", "Paid"])
        XCTAssertEqual(s.actions[0].fields[1].options.map(\.label), ["Artículo perdido", "Pagado"])
        XCTAssertEqual(s.tiles[0].value, "Ninguno")
        let row = s.sections[0].rows[0]
        XCTAssertEqual(row.detail, "3 de dic de 2026, 3:00 p. m.")
        XCTAssertEqual(row.body, "Nothing yet.", "a person's own words are never changed")
        XCTAssertEqual(row.open?.screen, "Grades")
        XCTAssertEqual(row.facts[0].label, "Puntos")
        XCTAssertEqual(row.translate?.from, .english)
        XCTAssertEqual(row.translate?.to, .spanish)
    }

    func testWhatThisPackageBuildsHasSpanish() {
        let work = FamilyApp.MyWork(json: json(#"{"allowed": true, "assignment": {"title": "Map", "points": 20, "submission_type": "in_class", "due_at": "2026-12-28T22:00:00Z"}, "grade": {"score": 17, "counts": 15, "late_percent": 10}}"#))
        for words in [work.elsewhereWords, work.gradeWords].compactMap({ $0 }) + work.gradeNotes { XCTAssertNotEqual(SchoolSpanish.say(words), words, words) }
        for state in ["graded", "excused", "missing", "submitted", "submitted_late", "returned", "not_graded", "draft", "not_started", "not_open"] {
            XCTAssertNotEqual(SchoolSpanish.say(Classroom.stateWords(state)), Classroom.stateWords(state))
        }
        for kind in ["jpg", "pptx", "mp3", "txt", "csv"] {
            let file = Classroom.files(json(#"[{"id": "a", "name": "A", "ext": "\#(kind)", "bytes": 2048}]"#)).first
            XCTAssertNotEqual(file.map { SchoolSpanish.say($0.detailWords) }, file?.detailWords, kind)
        }
    }

    func testAParentsLanguageIsReadAndSent() {
        XCTAssertEqual(FamilyApp.Home(json: json(#"{"allowed": true, "language": "es"}"#)).language, .spanish)
        XCTAssertNil(FamilyApp.Home(json: json(#"{"allowed": true}"#)).language)
        XCTAssertEqual(FamilyApp.languageArgs(.spanish)["p_language"]?.string, "es")
    }
}
