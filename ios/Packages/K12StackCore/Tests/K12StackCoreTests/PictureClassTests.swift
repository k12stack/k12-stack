import XCTest
@testable import K12StackCore

/// The picture view for young children (0692): what the server answers, the small decisions, and what each door is asked.
final class PictureClassTests: XCTestCase {
    private let word = String(repeating: "0123456789abcdef", count: 6)
    private let code = "K12P" + String(repeating: "0A", count: 16) + String(repeating: "Z9", count: 16)

    // MARK: Badges and words

    func testOnlyABadgeIsABadge() {
        XCTAssertEqual(PictureClass.badge(in: code), code)
        XCTAssertEqual(PictureClass.badge(in: " " + code.lowercased() + "\n"), code, "A scanner may type small letters and a new line")
        for wrong in ["", "https://example.org/" + code, String(code.dropLast()), code + "A", "K12P" + String(repeating: "G", count: 32) + String(repeating: "Z", count: 32)] {
            XCTAssertNil(PictureClass.badge(in: wrong), wrong)
        }
    }

    func testAWordIsKeptOnlyWhenItLooksLikeOne() {
        XCTAssertEqual(PictureClass.word(word), word)
        for wrong in [nil, "", word.uppercased(), String(word.dropLast()), word + "0", word + "\n"] as [String?] { XCTAssertNil(PictureClass.word(wrong)) }
    }

    func testTwoPicturesInAnyOrder() {
        XCTAssertEqual(PictureClass.pick([], "sun"), ["sun"])
        XCTAssertEqual(PictureClass.pick(["sun", "moon"], "sun"), ["moon"], "A second tap puts it back")
        XCTAssertEqual(PictureClass.pick(["sun", "moon"], "car"), ["moon", "car"], "A third takes the place of the first")
    }

    // MARK: What the server answers

    func testTheDoorSaysWhatToDoNext() {
        let let_in = PictureClass.Answer(json: json(#"{"allowed": true, "session": "\#(word)"}"#))
        XCTAssertTrue(let_in.allowed)
        XCTAssertEqual(let_in.session, word)
        XCTAssertNil(PictureClass.Answer(json: json(#"{"allowed": true, "session": "short"}"#)).session)
        let two = PictureClass.Answer(json: json(#"{"allowed": false, "needs": true, "pictures": [{"key": "sun", "icon": "☀️", "en": "Sun", "es": "Sol"}]}"#))
        XCTAssertTrue(two.needsTwo)
        XCTAssertFalse(two.stays)
        XCTAssertEqual(two.pictures.first?.word(.spanish), "Sol")
        XCTAssertTrue(PictureClass.Answer(json: json(#"{"allowed": false, "wrong": true, "reason": "Not those two. Try again."}"#)).stays)
        XCTAssertTrue(PictureClass.Answer(json: json(#"{"allowed": false, "wait": 30}"#)).stays)
        XCTAssertTrue(PictureClass.Answer(json: json(#"{"allowed": false, "over": true}"#)).over)
        let nothing = PictureClass.Answer(json: .null)
        XCTAssertFalse(nothing.allowed)
        XCTAssertFalse(nothing.over)
    }

    func testThePicturesShowNoNameUnlessTheDistrictShowsThem() {
        let faces = PictureClass.Answer(json: json(#"{"allowed": true, "tap": true, "faces": [{"key": "dog", "icon": "🐶", "en": "Dog", "es": "Perro"}, {"key": "cat", "icon": "🐱", "en": "Cat", "es": "Gato", "name": "Ava"}, {"key": "x"}]}"#)).faces
        XCTAssertEqual(faces.map { $0.label(.english) }, ["Dog", "Ava"])
        XCTAssertEqual(faces.first?.label(.spanish), "Perro")
        XCTAssertTrue(PictureClass.Answer(json: json(#"{"allowed": true, "tap": false, "faces": [{"key": "dog", "icon": "🐶", "en": "Dog"}]}"#)).faces.isEmpty, "Badges only")
    }

    private func today(_ more: String = "") -> PictureClass.Today {
        PictureClass.Today(json: json(#"""
        {"allowed": true, "me": {"icon": "🐶", "en": "Dog", "es": "Perro"}, \#(more) "items": [
          {"id": "a", "title": "Draw an animal", "words": "Any animal.", "done": true},
          {"id": "b", "title": "Count the apples", "quiz": true, "pictures": [{"id": "p1", "words": "Five apples", "url": "/app/samples/class-five-apples.png"}, {"id": "p2", "url": "https://example.org/x.png"}]},
          {"id": "c", "title": "Write your name", "again": true, "note": "Add the last letter"},
          {"title": "No id"}]}
        """#))
    }

    func testOneThingAtATime() {
        var t = today()
        XCTAssertEqual(t.items.map(\.id), ["a", "b", "c"])
        XCTAssertEqual(t.first, 2, "What was sent back comes first")
        t.items[2].finish()
        XCTAssertNil(t.items[2].note)
        XCTAssertEqual(t.first, 1, "Then what is not done")
        XCTAssertEqual(t.next(after: 2), 1, "Going round")
        XCTAssertFalse(t.allDone)
        t.items[1].finish()
        XCTAssertNil(t.next(after: 1))
        XCTAssertTrue(t.allDone)
        XCTAssertNil(PictureClass.Today(json: .null).next(after: 0))
    }

    func testOnlyOurOwnPictureIsReadFromTheWebsite() {
        let pictures = today().items[1].pictures
        XCTAssertEqual(pictures.map(\.sample), ["sample:class-five-apples.png", nil])
        XCTAssertEqual(pictures.map(\.words), ["Five apples", nil])
    }

    func testTheCameraAndTheVoiceWaitForTheDistrict() {
        XCTAssertEqual(today().ways, [.draw])
        XCTAssertEqual(today(#""photo": true, "voice": false,"#).ways, [.draw, .photo])
        XCTAssertEqual(today(#""photo": true, "voice": true,"#).ways, [.draw, .photo, .voice])
        XCTAssertFalse(today().madeUp)
        XCTAssertTrue(today(#""made_up": true,"#).madeUp)
    }

    func testAQuizIsTapsAlone() {
        let questions = PictureClass.Question.list(json(#"""
        {"allowed": true, "questions": [
          {"id": "q1", "kind": "choice", "words": "How many?", "choices": [{"id": "x", "words": "4"}, {"id": "y", "words": "5"}]},
          {"id": "q2", "kind": "true_false", "words": "Apples are fruit."},
          {"id": "q3", "kind": "essay", "words": "Why?"},
          {"id": "q4", "kind": "choice", "choices": []}]}
        """#))
        XCTAssertEqual(questions.map(\.id), ["q1", "q2"])
        XCTAssertEqual(questions[0].choices(.english).map(\.words), ["4", "5"])
        XCTAssertEqual(questions[0].choices(.english).last?.value, .string("y"))
        XCTAssertEqual(questions[1].choices(.spanish).map(\.words), ["Verdadero", "Falso"])
        XCTAssertEqual(questions[1].choices(.english).map(\.value), [.bool(true), .bool(false)])
        XCTAssertEqual(questions[1].choices(.english).compactMap(\.symbol).count, 2, "A picture as well as a word")
    }

    // MARK: What is asked

    func testWhatEachDoorIsAsked() {
        XCTAssertEqual(PictureClass.faces("d"), json(#"{"p_device": "d"}"#))
        XCTAssertEqual(PictureClass.tap("d", icon: "dog", two: nil), json(#"{"p_device": "d", "p_icon": "dog", "p_password": null}"#))
        XCTAssertEqual(PictureClass.tap("d", icon: "dog", two: ["sun", "car"]), json(#"{"p_device": "d", "p_icon": "dog", "p_password": ["sun", "car"]}"#))
        XCTAssertEqual(PictureClass.badge("c", device: nil), json(#"{"p_code": "c", "p_device": null}"#))
        XCTAssertEqual(PictureClass.session("s", item: "w"), json(#"{"p_session": "s", "p_item": "w"}"#))
        XCTAssertEqual(PictureClass.turnIn("s", item: "w", file: "f"), json(#"{"p_session": "s", "p_item": "w", "p_files": ["f"]}"#))
        XCTAssertEqual(PictureClass.answers("s", item: "w", ["q": .bool(true)]), json(#"{"p_session": "s", "p_item": "w", "p_answers": {"q": true}}"#))
        XCTAssertEqual(PictureClass.sample("s", item: "w", way: .voice, sha256: "h", bytes: 9),
                       json(#"{"p_session": "s", "p_item": "w", "p_kind": "voice", "p_ext": "wav", "p_sha256": "h", "p_bytes": 9, "p_seconds": 3}"#))
        XCTAssertEqual(PictureClass.made("s", item: "w", way: .draw, data: Data("hi".utf8), seconds: nil),
                       json(#"{"session": "s", "item": "w", "kind": "drawing", "seconds": null, "data": "aGk="}"#), "It never says where the file goes")
        XCTAssertEqual(PictureClass.made("s", item: "w", way: .voice, data: Data("hi".utf8), seconds: 400)["seconds"]?.number, 60, "A minute at most")
        XCTAssertEqual(PictureClass.see("s", picture: "p"), json(#"{"session": "s", "file": "p"}"#))
    }

    func testOnlyTheChildrensDoorsTakeTheChildrensCalls() {
        let doors = ServerCall.allCases.filter(\.isForChildren).map(\.rawValue).sorted()
        XCTAssertEqual(doors, ["public_picture_add", "public_picture_badge", "public_picture_bye", "public_picture_faces", "public_picture_quiz",
                               "public_picture_quiz_in", "public_picture_tap", "public_picture_today", "public_picture_turn_in"])
        XCTAssertTrue(ServerCall.allCases.filter(\.isForChildren).allSatisfy { !$0.isPublic }, "and they are not among the district's public pages")
    }

    // MARK: Words and paper

    func testEveryLineIsInBothLanguages() {
        XCTAssertEqual(PictureClass.say("tap", .english), "Tap your picture")
        XCTAssertEqual(PictureClass.say("tap", .spanish), "Toca tu dibujo")
        XCTAssertTrue(PictureClassWords.said.values.allSatisfy { $0.count == 2 && !$0[0].isEmpty && !$0[1].isEmpty })
        XCTAssertEqual(PictureClass.reason("Time to sign in again.", .spanish), "Es hora de entrar otra vez.")
        XCTAssertEqual(PictureClass.reason("Something new", .spanish), "Something new", "A line without Spanish stays as it was said")
        XCTAssertEqual(PictureClass.reason(nil, .english), "That didn't work. Try again.")
    }

    func testASheetOfBadges() {
        let paper = Paper(json: json(#"""
        {"title": "Class badges", "blocks": [{"k": "note", "x": "Treat it like a key."}, {"k": "badges", "x": [
          {"icon": "🐶", "en": "Dog", "code": "\#(code)"}, {"icon": "🐱", "en": "Cat", "name": "Ava", "code": "\#(code)"}, {"icon": "🐰", "en": "Rabbit", "code": "nothing"}]}]}
        """#))
        XCTAssertEqual(paper.badges.map(\.word), ["Dog", "Cat"], "One without a code is no badge")
        XCTAssertEqual(paper.badges.map(\.name), [nil, "Ava"])
    }

    func testOpeningAClassIsItsOwnStep() {
        XCTAssertEqual(GovernanceScreens.Action.Kind(rawValue: "picture_open"), .classHere)
    }
}
