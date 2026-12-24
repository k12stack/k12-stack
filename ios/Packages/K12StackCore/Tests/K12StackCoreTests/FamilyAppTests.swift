import XCTest
@testable import K12StackCore

/// Students and families on the phone (0550 to 0553): who the server says is asking, the menu it gives them, one child at a
/// time, and a notice that says nothing about anyone.
final class FamilyAppTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    func testWhoIsAsking() {
        let parent = json(#"{"signed_in": false, "persona": "family_parent", "org": {"id": "dede0000-1", "kind": "sandbox", "shared": true, "name": "Demo ISD"}, "person": null, "lenses": [{"kind": "family", "name": "Maria Rivera"}]}"#)
        let lens = FamilyApp.Lens(whoami: parent)
        XCTAssertEqual(lens?.kind, .family)
        XCTAssertEqual(lens?.persona, "family_parent")
        XCTAssertEqual(lens?.sharedDemo, "dede0000-1")
        // A real parent has no demo login, whatever else comes back
        let real = json(#"{"signed_in": true, "persona": "x", "org": {"kind": "district", "name": "Smalltown ISD"}, "lenses": [{"kind": "student", "name": "Ben"}]}"#)
        XCTAssertNil(FamilyApp.Lens(whoami: real)?.persona)
        XCTAssertEqual(FamilyApp.Lens(whoami: real)?.kind, .student)
        XCTAssertNil(FamilyApp.Lens(whoami: real)?.sharedDemo)
        // Staff, a stranger and an older server open nothing here
        XCTAssertNil(FamilyApp.Lens(whoami: json(#"{"lenses": [{"kind": "staff", "name": "Rosa"}]}"#)))
        XCTAssertNil(FamilyApp.Lens(whoami: json(#"{"signed_in": true}"#)))
    }

    private let home = #"""
    {"allowed": true, "name": "Maria Rivera", "district": "Demo ISD", "general": [{"screen": "School news", "symbol": "megaphone"}], "students": [
      {"id": "s-1", "name": "Eli Rivera", "first": "Eli", "grade": "K", "campus": "Riverbend Elementary (demo)", "unread": 0,
       "screens": [{"screen": "Home", "symbol": "house"}, {"screen": "Grades", "symbol": "graduationcap"}, {"screen": "Bus", "symbol": "bus"}]},
      {"id": "s-2", "name": "Mia Rivera", "first": "Mia", "grade": "3", "campus": "Riverbend Elementary (demo)", "unread": 1,
       "screens": [{"screen": "Home", "symbol": "house"}, {"screen": "Messages", "symbol": "bubble"}]}]}
    """#

    func testOneChildAtATime() {
        let h = FamilyApp.Home(json: json(home))
        XCTAssertEqual(h.children.map(\.first), ["Eli", "Mia"])
        XCTAssertEqual(h.child("s-2")?.unread, 1)
        XCTAssertEqual(h.child("someone-else")?.id, "s-1", "a child who is not theirs falls back to the first who is")
        XCTAssertEqual(h.child(nil)?.placeWords, "Grade K at Riverbend Elementary")
        // The menu is the server's: a screen it left out is not offered
        let eli = FamilyApp.bar(h.children[0].screens, first: FamilyApp.familyBar)
        XCTAssertEqual(eli.bar.map(\.screen), ["Home", "Grades"])
        XCTAssertEqual(eli.more.map(\.screen), ["Bus"])
        XCTAssertEqual(h.screens.map(\.screen), ["School news"])
    }

    func testWhatAScreenIsAskedWith() {
        let parent = FamilyApp.args(stack: "family", student: "s-1", screen: "Grades", ref: nil, q: " ")
        XCTAssertEqual(parent["p_student"]?.string, "s-1")
        XCTAssertEqual(parent["p_q"]?.isNull, true)
        XCTAssertNil(FamilyApp.args(stack: "student", student: "s-1", screen: "To do")["p_student"], "a student never says who they are: the server knows")
        XCTAssertEqual(GovernanceScreens.reader("family"), .family_screen)
        XCTAssertEqual(GovernanceScreens.reader("student"), .student_screen)
        XCTAssertTrue(GovernanceScreens.draws("family", "Fees and lunch"))
        XCTAssertFalse(GovernanceScreens.draws("student", "Messages"), "students have no messages with staff")
    }

    func testAMessageIsReadWholeAndItsFilesOpen() {
        let org = "a0000000-0000-0000-0000-000000000001", other = "c0000000-0000-0000-0000-000000000001", hash = String(repeating: "a", count: 64)
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "private": true, "sections": [{"title": "Messages", "read": true, "rows": [{"id": "m1", "title": "Rosa Rivera", "body": "See you Tuesday.",
          "files": [{"title": "Reading log", "path": "class-files/\#(org)/\#(other)/shared/\#(hash).pdf"}, {"title": "Sample", "path": "sample/class-work-explain.jpg"},
                    {"title": "Elsewhere", "path": "class-files/../secret.pdf"}]}],
          "actions": [{"id": "reply", "label": "Write back", "call": "write_to_teacher", "args": {"p_mark": "{new}"}, "fields": [{"name": "b", "label": "Message", "kind": "long", "arg": "p_body"}]}]},
          {"title": "A list", "rows": []}]}
        """#))
        XCTAssertTrue(screen.isPrivate)
        XCTAssertEqual(screen.sections.map(\.read), [true, false])
        let files = screen.sections[0].rows[0].files
        XCTAssertEqual(files.map(\.canOpen), [true, true, false], "a path that is not one of ours opens nothing")
        XCTAssertEqual(files[0].classFile?.path, "\(org)/\(other)/shared/\(hash).pdf")
        XCTAssertEqual(files[1].classFile?.sample, "/app/samples/class-work-explain.jpg")
        let reply = screen.sections[0].actions[0].once()
        XCTAssertNotNil(UUID(uuidString: reply.args["p_mark"]?.string ?? ""), "pressed twice, it is sent once")
    }

    func testANoticeSaysNothingAboutAnyone() {
        XCTAssertNil(FamilyApp.notice(json(#"{"allowed": true, "news": false}"#)))
        XCTAssertNil(FamilyApp.notice(json(#"{"allowed": false, "news": true}"#)))
        let words = FamilyApp.notice(json(#"{"allowed": true, "news": true, "student": "Mia", "grade": "62", "amount": 45}"#))
        XCTAssertEqual(words?.body, "There's something new from school. Open K12 Stack.")
    }

    func testTheDemosParentAndStudentAreOnTheList() {
        let people = DemoPerson.list(from: json(#"[{"key": "family_parent", "name": "Parent of two"}, {"key": "student_high", "name": "Student, grade 10"}]"#))
        XCTAssertEqual(DemoPerson.sections(people).map(\.area), ["Students and families"])
    }

    func testTurningInWork() {
        let work = FamilyApp.MyWork(json: json(#"""
        {"allowed": true, "state": "returned", "can_turn_in": true, "can_take_back": false, "file_mb": 25, "assignment": {"id": "a-1", "title": "Cells", "points": 20, "submission_type": "online"},
         "work": {"body": "Draft", "returned_note": "Say why."}, "grade": {"score": 15}}
        """#))
        XCTAssertTrue(work.canTurnIn)
        XCTAssertNil(work.elsewhereWords)
        XCTAssertEqual(work.gradeWords, "75%, 15 of 20")
        let args = FamilyApp.workArgs("a-1", body: "Done", files: [Classroom.ClassFile(id: "f-1", name: "Page", ext: "jpg")], links: [], note: "")
        XCTAssertEqual(args["p_files"]?.array?.first?["id"]?.string, "f-1")
        XCTAssertEqual(args["p_body"]?.string, "Done")
        XCTAssertEqual(FamilyApp.turnedInWords(json(#"{"late": true, "receipt": "1f0c"}"#)), "Turned in, late. Receipt 1f0c.")
    }

    func testTakingAQuiz() {
        let quiz = FamilyApp.MyQuiz(json: json(#"""
        {"allowed": true, "id": "q-1", "title": "Cells", "questions": 2, "points": 4, "minutes": 10, "tries": 2, "used": 1, "keep": "best", "may_start": true,
         "open": {"id": "t-1", "number": 2, "seconds_left": 245, "answers": {"k1": "c1"}, "questions": [
           {"id": "k1", "kind": "choice", "prompt": "Which?", "points": 2, "choices": [{"id": "c1", "text": "A"}]}, {"id": "k2", "kind": "essay", "prompt": "Why?", "points": 2}]}}
        """#))
        XCTAssertEqual(quiz.rules.first, "2 tries, 1 used. Your best one counts.")
        guard let paper = quiz.open else { return XCTFail("the open try comes back") }
        XCTAssertEqual(FamilyApp.clock(paper.secondsLeft ?? 0), "4:05")
        XCTAssertNil(paper.questions[0].answer, "no key while it is open")
        XCTAssertEqual(FamilyApp.unanswered(paper.questions, paper.answers), [2])
        XCTAssertEqual(FamilyApp.unanswered(paper.questions, ["k1": .string("c1"), "k2": .string("  ")]), [2])
        let all = FamilyApp.answersArgs(paper.id, paper.questions, paper.answers)
        XCTAssertEqual(all["p_answers"]?["k2"]?.isNull, true)
        XCTAssertNil(FamilyApp.answersArgs(paper.id, paper.questions, paper.answers, only: ["k1"])["p_answers"]?["k2"])
    }

    func testTheWaysADistrictListsForItsStudents() {
        XCTAssertNil(FamilyApp.signInWays(json(#"{"allowed": true, "on": false, "ways": []}"#)), "nothing listed, so everything is as it was")
        XCTAssertEqual(FamilyApp.signInButtons(nil, serverHas: ["google"]).map(\.id), ["google"])
        XCTAssertTrue(FamilyApp.signInByEmail(nil))
        let ways = FamilyApp.signInWays(json(#"""
        {"allowed": true, "on": true, "ways": [{"id": "own", "label": "Our schools", "provider": "custom:our-schools"}, {"id": "clever", "label": "Clever", "provider": "custom:clever"},
          {"id": "azure", "label": "Microsoft", "provider": "azure"}, {"id": "broken"}]}
        """#))
        XCTAssertEqual(ways?.map(\.provider), ["custom:our-schools", "custom:clever", "azure"])
        XCTAssertEqual(FamilyApp.signInButtons(ways, serverHas: ["google"]).map(\.label), ["Our schools", "Clever"], "Microsoft is listed, but this server has not turned it on")
        XCTAssertFalse(FamilyApp.signInByEmail(ways))
        let code = FamilyApp.SignInWay(id: "email", label: "Email", provider: "email")
        XCTAssertTrue(FamilyApp.signInByEmail([code]))
        XCTAssertTrue(FamilyApp.signInButtons([code], serverHas: ["email"]).isEmpty)
    }
}
