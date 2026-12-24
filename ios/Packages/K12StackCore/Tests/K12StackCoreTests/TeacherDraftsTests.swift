import XCTest
@testable import K12StackCore

/// A teacher's first draft with AI (0681): what is asked for, what comes back, and that it has to be read before it is saved.
final class TeacherDraftsTests: XCTestCase {
    func testTheServerSaysWhyTheHelpIsNotThere() {
        XCTAssertEqual(TeacherDrafts.Ready(json: json(#"{"allowed": true, "on": false, "why": "Not connected in this demo."}"#)).why, "Not connected in this demo.")
        XCTAssertFalse(TeacherDrafts.Ready(json: .null).on)
        XCTAssertEqual(TeacherDrafts.Ready(json: .null).why, TeacherDrafts.notNow)
    }

    func testAskingForQuestions() {
        var ask = TeacherDrafts.QuizAsk(classID: "m3")
        XCTAssertNotNil(ask.problem, "It needs something to ask about")
        ask.topic = "Comparing fractions"
        ask.teks = "s1"
        ask.kinds = [.number, .choice]
        XCTAssertNil(ask.problem)
        XCTAssertEqual(ask.body, json(#"{"kind": "quiz", "ask": {"class": "m3", "topic": "Comparing fractions", "teks": ["s1"], "item": null, "text": "", "count": 5, "kinds": ["choice", "number"]}}"#))
        ask.kinds = []
        XCTAssertNotNil(ask.problem)
    }

    func testFeedbackSendsMarksAndTheTeachersWordsAndNothingElse() {
        let body = TeacherDrafts.feedbackBody(assignment: "a1", student: "s1", rows: ["r1", "r2"], values: ["r_r1": "3", "r_r2": "", "fb": "Good start", "sc": "17"])
        XCTAssertEqual(body, json(#"{"kind": "feedback", "ask": {"assignment": "a1", "student": "s1", "marks": {"r1": 3}, "words": "Good start"}}"#))
    }

    func testDraftedQuestionsHaveToBeReadBeforeAnythingIsSaved() {
        let reply = TeacherDrafts.Reply(json: json(#"""
        {"allowed": true, "draft": {"questions": [{"id": "q1", "kind": "true_false", "prompt": "1/8 is less than 1/4.", "points": 1, "answer": true, "ai": true}]}}
        """#))
        XCTAssertNil(reply.problem)
        var quiz = Quizzes.Editor(classID: "m3")
        quiz.items = [Quizzes.Draft(kind: .essay, id: "q1")]
        quiz.readDrafts = true
        XCTAssertFalse(quiz.mustRead)
        XCTAssertNil(quiz.saveArgs(post: false)["p_settings"]?["ai_drafted"])
        quiz.add(drafts: reply.questions)
        XCTAssertEqual(quiz.items.map(\.id), ["q1", "q2"], "A drafted question never takes the place of one the teacher wrote")
        XCTAssertTrue(quiz.mustRead)
        XCTAssertTrue(quiz.items[1].detailWords.hasPrefix("Draft by AI"))
        XCTAssertNil(quiz.items[1].asked["ai"], "The mark is the screen's, not the question's")
        quiz.readDrafts = true
        XCTAssertFalse(quiz.mustRead)
        XCTAssertEqual(quiz.saveArgs(post: false)["p_settings"]?["ai_drafted"]?.bool, true)
    }

    func testARubricAndFeedbackAndNoDraft() {
        let rubric = TeacherDrafts.Reply(json: json(#"{"allowed": true, "draft": {"title": "Essay", "criteria": [{"title": "Reasons", "about": "", "standard": null, "levels": [{"points": 4, "label": "Masters", "about": "Clear"}]}]}}"#)).rubric
        XCTAssertEqual(rubric?.title, "Essay")
        XCTAssertEqual(rubric?.id, "", "It is a new rubric until the teacher saves it")
        XCTAssertEqual(rubric?.criteria.first?.levels.first?.points, 4)
        XCTAssertEqual(TeacherDrafts.Reply(json: json(#"{"allowed": true, "draft": {"feedback": "Your reasons are clear."}}"#)).feedback, "Your reasons are clear.")
        XCTAssertEqual(TeacherDrafts.Reply(json: json(#"{"allowed": false, "reason": "This is for teachers."}"#)).problem, "This is for teachers.")
        XCTAssertNil(TeacherDrafts.Reply(json: json(#"{"allowed": false, "draft": {"feedback": "x"}}"#)).feedback)
        XCTAssertEqual(TeacherDrafts.Reply(json: .null).problem, TeacherDrafts.none)
    }
}
