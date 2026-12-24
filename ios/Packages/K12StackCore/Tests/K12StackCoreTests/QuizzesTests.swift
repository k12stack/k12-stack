import XCTest
@testable import K12StackCore

/// Quizzes and question banks on the phone (0402): a question read and saved unchanged is the same question, a paper
/// being answered shows no key, and each form's arguments are the website's own.
final class QuizzesTests: XCTestCase {
    private func call(_ form: Quizzes.Form, _ values: [String: String] = [:]) -> Quizzes.Step? {
        form.calls(SafetyScreens.values(form.fields).merging(values) { _, new in new })?.first
    }

    private func step(_ call: ServerCall, _ args: String) -> Quizzes.Step { Quizzes.Step(call, json(args)) }

    /// One question of every kind, as the demo quiz has them, and one drawn from a bank.
    private let items = #"""
    [{"id": "q1", "kind": "choice", "files": [], "answer": "c", "points": 2, "prompt": "How much of the pie is left?", "feedback": "3 pieces.", "standards": ["s2", "s1"],
      "choices": [{"id": "a", "text": "1/4"}, {"id": "b", "text": "2/4"}, {"id": "c", "text": "3/4"}]},
     {"id": "q2", "kind": "true_false", "files": [], "answer": false, "points": 1, "prompt": "1/8 is greater than 1/4.", "feedback": "", "standards": []},
     {"id": "q3", "kind": "multi", "files": [], "answer": ["a", "b"], "points": 3, "prompt": "Pick every one.", "feedback": "", "standards": ["s2"], "partial": true,
      "choices": [{"id": "a", "text": "2/4"}, {"id": "b", "text": "3/6"}, {"id": "c", "text": "2/3"}]},
     {"id": "q4", "kind": "number", "files": [], "answer": {"value": "632", "within": "0.5"}, "points": 2, "prompt": "What is 247 + 385?", "feedback": "", "standards": []},
     {"id": "q5", "kind": "order", "files": [], "answer": ["a", "b"], "points": 3, "prompt": "Smallest first.", "feedback": "", "standards": [], "partial": false,
      "choices": [{"id": "a", "text": "1/8"}, {"id": "b", "text": "1/4"}]},
     {"id": "q6", "kind": "match", "files": [], "answer": {"a": "r1", "b": "r2"}, "points": 2, "prompt": "Match them.", "feedback": "", "standards": [], "partial": true,
      "choices": [{"id": "a", "text": "1/2"}, {"id": "b", "text": "3/4"}], "options": [{"id": "r1", "text": "one half"}, {"id": "r2", "text": "three fourths"}, {"id": "r4", "text": "one fourth"}]},
     {"id": "q7", "kind": "blank", "files": [{"id": "f1", "ext": "png", "name": "Pie.png", "path": "x/p.png", "bytes": 100}], "answer": [["denominator", "bottom number"], ["3"]], "points": 1,
      "prompt": "The [[1]] of 1/3 is [[2]].", "feedback": "", "standards": [], "partial": true, "exact_case": true},
     {"id": "q8", "kind": "essay", "files": [], "answer": null, "points": 2, "prompt": "Tell how you know.", "feedback": "Look for equal parts.", "standards": []},
     {"id": "q10", "kind": "passage", "files": [], "answer": null, "points": 0, "prompt": "Rain fell all night.", "feedback": "", "standards": []},
     {"id": "q9", "draw": {"bank": "b1", "title": "Fractions", "count": 2, "points": 1}}]
    """#

    private func draft(_ id: String) throws -> Quizzes.Draft {
        try XCTUnwrap((json(items).array ?? []).compactMap { Quizzes.Draft(json: $0) }.first { $0.id == id })
    }

    private func question(_ text: String) throws -> Quizzes.Question { try XCTUnwrap(Quizzes.Question(json: json(text))) }

    // MARK: Questions

    func testEveryKindOfQuestionSavedUnchangedIsTheSameQuestion() {
        let all = json(items).array ?? []
        let kinds = Set(all.compactMap { $0["kind"]?.string })
        XCTAssertEqual(kinds, Set(Quizzes.Kind.allCases.map(\.rawValue)), "A new kind of question needs one here")
        for one in all {
            XCTAssertEqual(Quizzes.Draft(json: one)?.asked, one, "Question \(one["id"]?.string ?? "")")
        }
    }

    func testAQuestionOfAKindThePhoneDoesNotKnowIsLeftOut() {
        XCTAssertNil(Quizzes.Draft(json: json(#"{"id": "q1", "kind": "hotspot", "prompt": "Press it"}"#)))
        XCTAssertNil(Quizzes.Question(json: json(#"{"id": "q1", "kind": "hotspot", "prompt": "Press it"}"#)))
    }

    func testChangingTheRightAnswer() throws {
        var one = try draft("q1")
        one.right = ["a"]
        XCTAssertEqual(one.asked["answer"]?.string, "a")
        one.right = []
        XCTAssertEqual(one.asked["answer"]?.isNull, true, "With nothing marked right, the server says so")
        one.addChoice()
        XCTAssertEqual(one.choices.last?.id, "c1")
        var number = try draft("q4")
        number.within = " "
        XCTAssertEqual(number.asked["answer"], json(#"{"value": "632", "within": "0"}"#))
        var blank = try draft("q7")
        blank.blanks[0] = "denominator; ; bottom "
        XCTAssertEqual(blank.asked["answer"], json(#"[["denominator", "bottom"], ["3"]]"#))
    }

    func testANewMatchGetsItsOwnIdAndTheSameWordsShareOne() throws {
        var m = try draft("q6")
        XCTAssertEqual(m.matches, ["a": "one half", "b": "three fourths"])
        XCTAssertEqual(m.extra, "one fourth", "A match that goes with nothing is there to be wrong")
        m.matches["a"] = "a half"
        XCTAssertEqual(m.asked["answer"], json(#"{"a": "m1", "b": "r2"}"#))
        XCTAssertEqual(m.asked["options"], json(#"[{"id": "m1", "text": "a half"}, {"id": "r2", "text": "three fourths"}, {"id": "r4", "text": "one fourth"}]"#))
        m.matches["a"] = "three fourths"
        XCTAssertEqual(m.asked["answer"], json(#"{"a": "r2", "b": "r2"}"#))
    }

    func testAPaperBeingAnsweredHasNoKey() throws {
        let p = Quizzes.Preview(json: json(#"""
        {"allowed": true, "title": "Fractions check", "instructions": "Take your time.", "questions": [
          {"id": "q1", "kind": "choice", "files": [], "points": 2, "prompt": "Which?", "choices": [{"id": "a", "text": "1/4"}, {"id": "c", "text": "3/4"}]},
          {"id": "q8", "kind": "essay", "files": [], "points": 2, "prompt": "Tell how."}]}
        """#))
        XCTAssertEqual(p.questions.map(\.id), ["q1", "q8"])
        XCTAssertTrue(p.questions.allSatisfy { $0.answer == nil && $0.keyWords == nil && $0.feedback == nil })
        let marks = json(#"{"score": 0, "possible": 4, "waiting": 1, "marks": {"q1": {"points": 0, "answer": "c", "feedback": "3 pieces."}, "q8": {"points": null, "answer": null}}}"#)
        let marked = p.marked(marks)
        XCTAssertEqual(marked[0].keyWords, "3/4")
        XCTAssertEqual(marked[0].markWords, "Not right · 0 of 2 points")
        XCTAssertEqual(marked[1].markWords, "Waiting for a mark")
        XCTAssertNil(marked[1].keyWords)
        XCTAssertEqual(Quizzes.Preview.scoreWords(marks), "0 of 4, with 1 written answer for you to mark.")
    }

    func testAnswersAreSaidInWords() throws {
        let choices = #""choices": [{"id": "a", "text": "1/2"}, {"id": "b", "text": "3/4"}]"#
        let multi = try question(#"{"id": "q", "kind": "multi", "points": 1, \#(choices)}"#)
        XCTAssertEqual(multi.words(json(#"["a", "b"]"#)), "1/2; 3/4")
        XCTAssertEqual(multi.words(json("[]")), "No answer")
        XCTAssertEqual(multi.words(nil), "No answer")
        let order = try question(#"{"id": "q", "kind": "order", "points": 1, \#(choices)}"#)
        XCTAssertEqual(order.words(json(#"["b", "a"]"#)), "3/4, then 1/2")
        let match = try question(#"{"id": "q", "kind": "match", "points": 1, \#(choices), "options": [{"id": "r1", "text": "one half"}]}"#)
        XCTAssertEqual(match.words(json(#"{"a": "r1"}"#)), "1/2: one half; 3/4: no answer")
        let truth = try question(#"{"id": "q", "kind": "true_false", "points": 1}"#)
        XCTAssertEqual(truth.words(.bool(false)), "False")
        let number = try question(#"{"id": "q", "kind": "number", "points": 1}"#)
        XCTAssertEqual(number.words(json(#"{"value": "632", "within": 0.5}"#)), "632 (within 0.5)")
        XCTAssertEqual(number.words(json(#""630""#)), "630")
        let blank = try question(#"{"id": "q", "kind": "blank", "points": 1, "prompt": "The [[1]] of 1/3 is [[2]]."}"#)
        XCTAssertEqual(blank.shownPrompt, "The ____ (1) of 1/3 is ____ (2).")
        XCTAssertEqual(blank.blanks, 2)
        XCTAssertEqual(blank.words(json(#"[["denominator", "bottom"], ["3"]]"#)), "denominator or bottom; 3")
        XCTAssertEqual(Quizzes.wrongWords(#"["top", "1"]"#), "top; 1")
        XCTAssertEqual(Quizzes.wrongWords("631"), "631")
    }

    func testSomethingToReadHasNoNumber() throws {
        let read = try question(#"{"id": "p", "kind": "passage", "points": 0, "prompt": "Rain fell all night."}"#)
        let one = try question(#"{"id": "a", "kind": "true_false", "points": 1, "prompt": "It rained."}"#)
        let two = try question(#"{"id": "b", "kind": "essay", "points": 2, "prompt": "Say why."}"#)
        XCTAssertEqual([1, 2, 4].map { Quizzes.number([read, one, two, read, one], at: $0) }, [1, 2, 3])
        XCTAssertEqual(FamilyApp.unanswered([read, one, two], ["a": .bool(true)]), [2], "Nothing to answer in what is read")
        XCTAssertFalse(Quizzes.Kind.forBanks.contains(.passage))
        let draft = Quizzes.Draft(kind: .passage, id: "q1")
        XCTAssertEqual(draft.worth.questions, 0)
        XCTAssertEqual(LearningScreens.number(draft.asked["points"]), 0)
    }

    // MARK: The district's tests

    func testAClassCopyOfADistrictTestSaysWhyItIsLocked() throws {
        let copy = try XCTUnwrap(Quizzes.DistrictTie(json: json(#"{"role": "copy", "reason": "Written by Curriculum and Instruction.", "released": false}"#)))
        XCTAssertEqual(copy.copyWords, "Written by Curriculum and Instruction. You see results now. Students see them when Curriculum and Instruction releases them.")
        XCTAssertNil(copy.testWords, "The office's words are not the teacher's")
        let test = try XCTUnwrap(Quizzes.DistrictTie(json: json(#"{"role": "test", "classes": 3}"#)))
        XCTAssertNil(test.copyWords)
        XCTAssertEqual(test.classes, 3)
        XCTAssertNil(Quizzes.DistrictTie(json: json("null")), "An ordinary quiz has no tie")
        XCTAssertNil(Quizzes.DistrictTie(json: json(#"{"role": "something new"}"#)))
        XCTAssertNil(Quizzes.Editor(json: editorAnswer).district)
        XCTAssertEqual(Quizzes.Editor(classID: "m3", master: true).district?.role, .master)
    }

    // MARK: Writing a quiz

    private var editorAnswer: JSONValue {
        json(#"""
        {"allowed": true, "id": "z1", "class": "m3", "title": "Fractions check", "status": "published", "begun": 6, "category": "Assessments", "due_at": null, "points": 18, "question_points": 18,
         "instructions": "Take your time.", "items": \#(items),
         "settings": {"code": null, "keep": "highest", "show": "answers_after_due", "minutes": 25, "attempts": 2, "shuffle_choices": false, "shuffle_questions": true}}
        """#)
    }

    func testAQuizSavedUnchangedSendsWhatItHas() {
        let e = Quizzes.Editor(json: editorAnswer)
        XCTAssertEqual(e.sumWords, "10 questions, 18 points")
        XCTAssertNotNil(e.begunWords)
        XCTAssertEqual(e.newQuestionID, "q11")
        XCTAssertEqual(e.saveArgs(post: true), json(#"""
        {"p_class": "m3", "p_title": "Fractions check", "p_items": \#(items), "p_instructions": "Take your time.", "p_category": "Assessments", "p_points": null, "p_due_date": null,
         "p_publish": true, "p_id": "z1",
         "p_settings": {"code": null, "keep": "highest", "show": "answers_after_due", "minutes": "25", "attempts": "2", "shuffle_choices": false, "shuffle_questions": true}}
        """#), "Points that only add up the questions are left for the server to add")
        XCTAssertEqual(Quizzes.Editor.savedWords(json(#"{"marked_again": 1}"#), post: true), "Saved. 1 try marked again.")
        XCTAssertEqual(Quizzes.Editor.savedWords(json("{}"), post: true), "Posted to students.")
    }

    func testANewQuizStartsAsOneTryWithTheScoreShown() {
        let args = Quizzes.Editor(classID: "m3").saveArgs(post: false)
        XCTAssertEqual(args["p_id"]?.isNull, true)
        XCTAssertEqual(args["p_publish"]?.bool, false)
        XCTAssertEqual(args["p_settings"], json(#"{"minutes": null, "attempts": "1", "keep": "highest", "show": "score", "code": null, "shuffle_questions": false, "shuffle_choices": false}"#),
                       "The right answers stay hidden until the teacher chooses to show them")
    }

    // MARK: Results

    private var results: Quizzes.Results {
        Quizzes.Results(json: json(#"""
        {"allowed": true, "viewer": "teacher", "id": "z1", "class": "m3", "class_name": "Math", "title": "Fractions check", "status": "published", "points": 17, "due_at": null,
         "students": [
           {"id": "p1", "name": "Bennett, Rhys", "score": 17, "source": "key", "extra_time": null, "attempts": [{"id": "t1", "number": 1, "submitted_at": "2026-12-21T03:56:49Z", "waiting": 0, "ran_out": false}]},
           {"id": "p2", "name": "Foster, Talia", "score": null, "source": null, "extra_time": 50, "attempts": []},
           {"id": "p3", "name": "Meyer, Abel", "score": null, "source": null, "extra_time": null, "attempts": [{"id": "t3", "number": 2, "submitted_at": "2026-12-21T03:56:49Z", "waiting": 1, "ran_out": true}]},
           {"id": "p4", "name": "Nguyen, Kira", "score": 8.5, "source": "teacher", "extra_time": null, "attempts": [{"id": "t4", "number": 1, "submitted_at": "2026-12-21T03:56:49Z", "waiting": 0, "ran_out": false}]}],
         "to_mark": [{"attempt": "t3", "question": "q8", "name": "Meyer, Abel", "prompt": "Tell how you know.", "answer": "2 is half of 4.", "guide": "Look for equal parts.", "points": 2}],
         "teks": [{"code": "DM3.1", "statement": "Adds", "questions": 1, "percent": 67}],
         "questions": [{"id": "q7", "number": 7, "kind": "blank", "prompt": "The [[1]] tells.", "percent": 50, "answered": 6, "choices": null, "common_wrong": [{"text": "[\"top\"]", "count": 2}]}]}
        """#))
    }

    func testResultsSayWhereEachStudentIs() {
        let r = results
        XCTAssertEqual(r.done, 3)
        XCTAssertEqual(r.average, 75)
        XCTAssertEqual(r.students.map { r.words($0) }, ["100% · 17 of 17", "Not started", "Waiting for a mark", "50% · 8.5 of 17 · your score"])
        XCTAssertEqual(r.students[2].attempts[0].words, "Try 2 (to mark), time ran out")
        XCTAssertEqual(r.teks[0].words, "67% right · 1 question")
        XCTAssertEqual(r.questions[0].commonWrong, "top (2)")
        XCTAssertEqual(r.questions[0].words, "50% of the points earned · 6 students")
    }

    func testMarkingAWrittenAnswerStaysWithinItsPoints() {
        let form = Quizzes.markForm(results.toMark[0])
        XCTAssertNil(call(form), "Points are needed")
        XCTAssertNil(call(form, ["p": "3"]), "No more than the question is worth")
        XCTAssertNil(call(form, ["p": "-1"]))
        XCTAssertEqual(call(form, ["p": "1.5", "n": "Say why."]), step(.score_quiz_answer, #"{"p_attempt": "t3", "p_question": "q8", "p_points": 1.5, "p_note": "Say why."}"#))
        XCTAssertEqual(form.done(json(#"{"waiting": 0}"#)), "Saved. That try is all marked, so its grade is in.")
    }

    func testExtraTimeIsForTheClassAndAnotherTryIsForTheQuiz() {
        let form = Quizzes.moreForm(results)
        XCTAssertNil(call(form), "A student is chosen first")
        XCTAssertEqual(call(form, ["s": "p2"]), step(.set_extra_time, #"{"p_class": "m3", "p_student": "p2", "p_percent": 50}"#))
        XCTAssertEqual(call(form, ["s": "p2", "w": "try"]), step(.allow_quiz_try, #"{"p_assignment": "z1", "p_student": "p2"}"#))
    }

    func testATurnedInTryShowsItsAnswersAndCanBeChanged() {
        let p = Quizzes.Paper(json: json(#"""
        {"allowed": true, "viewer": "teacher", "student": "Bennett, Rhys", "attempt": {"id": "t1", "number": 1, "score": 1, "possible": 2, "waiting": 0, "ran_out": false, "submitted_at": "2026-12-21T03:56:49Z",
          "answers": {"q1": "a"}, "questions": [{"id": "q1", "kind": "choice", "points": 2, "prompt": "Which?", "answer": "c", "choices": [{"id": "a", "text": "1/4"}, {"id": "c", "text": "3/4"}],
                                                "mark": {"by": "teacher", "points": 1, "note": "Half"}}]}}
        """#))
        XCTAssertTrue(p.headerWords.hasSuffix("· 1 of 2"))
        XCTAssertEqual(p.questions[0].markWords, "Partly right · 1 of 2 points")
        XCTAssertEqual(p.questions[0].words(p.answers["q1"]), "1/4")
        XCTAssertEqual(call(Quizzes.changeForm(p, p.questions[0])), step(.score_quiz_answer, #"{"p_attempt": "t1", "p_question": "q1", "p_points": 1, "p_note": "Half"}"#))
    }

    // MARK: Question banks

    func testABankIsSavedAndItsQuestionsAreCopiedIntoAQuiz() throws {
        let bank = try XCTUnwrap(Quizzes.Banks(json: json(#"""
        {"allowed": true, "banks": [{"id": "b1", "title": "Fractions, Grade 3", "course": "Math, Grade 3", "course_code": null, "questions": 2, "mine": true, "shared": false}]}
        """#)).banks.first)
        XCTAssertEqual(bank.detailWords, "Math, Grade 3 · 2 questions · Only you")
        XCTAssertEqual(call(Quizzes.bankForm(bank, courses: []), ["s": "Yes"]), step(.save_question_bank, #"{"p_title": "Fractions, Grade 3", "p_course_code": null, "p_shared": true, "p_id": "b1"}"#))
        XCTAssertEqual(call(Quizzes.retireBankForm(bank)), step(.retire_question_bank, #"{"p_id": "b1"}"#))

        let copies = Quizzes.copies([try draft("q1"), try draft("q2")], into: [try draft("q1")])
        XCTAssertEqual(copies.map(\.id), ["q2", "q3"], "New ids after the ones the quiz has")
        XCTAssertEqual(copies.map(\.from), ["q1", "q2"])
    }

    func testQuestionsSentFromAQuizToABankLeaveTheQuizBehind() throws {
        let args = Quizzes.saveQuestionsArgs(bank: "b1", [try draft("q7"), try draft("q9"), try draft("q10")], fromQuiz: true)
        XCTAssertEqual(args["p_bank"]?.string, "b1")
        let sent = args["p_questions"]?.array ?? []
        XCTAssertEqual(sent.count, 1, "A draw from a bank is not a question, and something to read stays with its quiz")
        XCTAssertNil(sent.first?["id"])
        XCTAssertNil(sent.first?["files"])
        XCTAssertEqual(sent.first?["prompt"]?.string, "The [[1]] of 1/3 is [[2]].")
        let kept = Quizzes.saveQuestionsArgs(bank: "b1", [try draft("q7")], fromQuiz: false)
        XCTAssertEqual(kept["p_questions"]?.array?.first?["id"]?.string, "q7")
    }
}
