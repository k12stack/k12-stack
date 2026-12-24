import Foundation
import XCTest
@testable import K12StackCore

/// Class work without a signal (0686): what is kept, whose it is, that it is sent once, and that nobody's grade is written over.
final class ClassOfflineTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_000_000.75)

    private var deskReply: JSONValue {
        json(#"""
        {"allowed": true, "taken_at": "2026-12-24T15:00:00.5+00:00",
         "desk": {"allowed": true, "viewer": "teacher", "assignment": {"id": "a1", "title": "Essay", "points": 10},
                  "students": [{"id": "s1", "name": "Sample, Ava", "state": "submitted"}, {"id": "s2", "name": "Sample, Bo", "state": "submitted"}]},
         "work": [{"allowed": true, "viewer": "teacher", "student": {"id": "s1", "name": "Sample, Ava"}, "state": "submitted", "assignment": {"id": "a1", "title": "Essay", "points": 10},
                   "work": {"body": "My page", "attempt": 1, "files": [{"id": "f1", "name": "a.pdf", "ext": "pdf", "path": "x/a.pdf", "bytes": 1000}, {"id": "f2", "name": "b.pdf", "ext": "pdf", "path": "x/b.pdf", "bytes": 9000000}]}}]}
        """#)
    }

    func testWorkIsSentWithItsMarkAndTheTimeItWasPressed() throws {
        let u = ClassOffline.Unsent(assignment: "a1", title: "Essay", body: "My page", note: "", files: [Classroom.ClassFile(id: "f1", name: "a.pdf", ext: "pdf")], savedAt: now,
                                    seen: "2026-12-24T14:00:00.123456+00:00", pressedAt: now, mark: "mark-0001")
        let args = u.args()
        XCTAssertEqual(args["p_mark"]?.string, "mark-0001")
        XCTAssertEqual(args["p_said_by"]?.string, "phone")
        XCTAssertEqual(args["p_seen"]?.string, "2026-12-24T14:00:00.123456+00:00")
        XCTAssertEqual(args["p_files"], .array([.object(["id": .string("f1")])]))
        XCTAssertEqual(args["p_anyway"]?.bool, false)
        XCTAssertEqual(u.args(anyway: true)["p_anyway"]?.bool, true)
        XCTAssertNotNil(args["p_said_at"]?.string)
        XCTAssertTrue(u.isGoing)
        var refused = u
        refused.refused = "Closed"
        XCTAssertFalse(refused.isGoing)
    }

    func testWhatIsKeptReadsBackTheSame() throws {
        var out = ClassOffline.Outgoing(person: "student:s1")
        out.put(ClassOffline.Unsent(assignment: "a1", title: "Essay", body: "One", note: "", savedAt: now, pressedAt: now))
        out.put(ClassOffline.Unsent(assignment: "a1", title: "Essay", body: "Two", note: "", localFiles: [ClassOffline.LocalFile(name: "p.jpg", ext: "jpg", bytes: 5)], savedAt: now))
        XCTAssertEqual(out.work.count, 1)
        XCTAssertEqual(out.work.first?.body, "Two")
        let data = try XCTUnwrap(ClassOffline.encoded(out))
        XCTAssertEqual(ClassOffline.decoded(ClassOffline.Outgoing.self, data), out)
    }

    func testAPhotoTheSchoolHasIsNotSentAgain() {
        let photo = ClassOffline.LocalFile(id: "local-0001", name: "p.jpg", ext: "jpg", bytes: 5)
        var u = ClassOffline.Unsent(assignment: "a1", title: "Essay", body: "", note: "", localFiles: [photo])
        u.add(sent: Classroom.ClassFile(id: "f9", name: "p.jpg", ext: "jpg"), for: photo)
        XCTAssertTrue(u.localFiles.isEmpty)
        XCTAssertEqual(u.files.map(\.id), ["f9"])
    }

    func testTheStudentChoosesOnlyWhenTheOtherCopyIsNewerAndDifferent() {
        let u = ClassOffline.Unsent(assignment: "a1", title: "Essay", body: "Mine", note: "", seen: "2026-12-24T14:00:00.12+00:00")
        XCTAssertFalse(u.needsChoice(serverSavedAt: "2026-12-24T14:00:00.12+00:00", serverBody: "Older"))
        XCTAssertTrue(u.needsChoice(serverSavedAt: "2026-12-24T14:00:00.1201+00:00", serverBody: "Newer"))
        XCTAssertFalse(u.needsChoice(serverSavedAt: "2026-12-24T15:00:00+00:00", serverBody: "Mine"))
        XCTAssertFalse(u.needsChoice(serverSavedAt: nil, serverBody: nil))
    }

    func testAGradeWaitsOnlyForWorkThisPhoneHas() throws {
        let desk = try XCTUnwrap(ClassOffline.Desk(reply: deskReply, keptAt: now))
        var out = ClassOffline.Outgoing(person: "staff:p1")
        let grade: JSONValue = json(#"{"p_assignment": "a1", "p_student": "s1", "p_score": 8, "p_feedback": "Good", "p_levels": {}, "p_excused": false, "p_missing": false, "p_rubric": null}"#)
        XCTAssertFalse(out.keep(.grade_work, grade, desks: []))
        XCTAssertFalse(out.keep(.release_grades, grade, desks: [desk]))
        XCTAssertFalse(out.keep(.grade_work, json(#"{"p_assignment": "a1", "p_student": "s2"}"#), desks: [desk]), "Bo's work is not on this phone")
        XCTAssertTrue(out.keep(.grade_work, grade, desks: [desk], now: now))
        XCTAssertTrue(out.keep(.grade_work, grade, desks: [desk], now: now))
        XCTAssertEqual(out.grades.count, 1, "a second grade takes the place of the first")
        XCTAssertTrue(out.keep(.waive_late, json(#"{"p_assignment": "a1", "p_student": "s1", "p_waive": true}"#), desks: [desk]))
        let sent = try XCTUnwrap(out.grades.first).sendArgs()
        XCTAssertEqual(sent["p_taken_at"]?.string, "2026-12-24T15:00:00.5+00:00")
        XCTAssertEqual(sent["p_waive"]?.bool, true)
        XCTAssertEqual(sent["p_anyway"]?.bool, false)
        XCTAssertNotNil(sent["p_mark"]?.string)

        XCTAssertTrue(out.keep(.add_work_comment, json(#"{"p_assignment": "a1", "p_student": "s1", "p_body": "Nice", "p_keep": false}"#), desks: [desk]))
        let comment = try XCTUnwrap(out.grades.last)
        XCTAssertEqual(comment.call, .add_work_comment_later)
        XCTAssertNil(comment.sendArgs()["p_keep"], "the later call takes no such answer")

        let shown = Classroom.StudentWork(json: try XCTUnwrap(desk.workJSON("s1", waiting: out.grades)))
        XCTAssertEqual(shown.score, 8)
        XCTAssertEqual(shown.state, "graded")
        XCTAssertEqual(shown.comments.map(\.body), ["Nice"])
        XCTAssertEqual(Classroom.Desk(json: desk.deskJSON(waiting: out.grades)).waiting.map(\.id), ["s2"])
        XCTAssertEqual(out.leavingWords, "2 grades or comments are only on this phone. Signing out deletes them.")
    }

    func testBigFilesAreNotKept() throws {
        let desk = try XCTUnwrap(ClassOffline.Desk(reply: deskReply))
        XCTAssertEqual(desk.files.map(\.id), ["f1"])
        XCTAssertNil(ClassOffline.Desk(reply: .object(["allowed": .bool(false), "reason": .string("No")])))
    }

    func testANoFromTheServerKeepsTheCopyAndSaysWhy() {
        XCTAssertEqual(ClassOffline.sent(.object(["allowed": .bool(true), "already": .bool(true)])), .done)
        XCTAssertEqual(ClassOffline.sent(.object(["allowed": .bool(false), "why": .string("changed"), "reason": .string("Someone graded this.")])), .no(reason: "Someone graded this.", why: "changed"))
        var w = ClassOffline.Waiting(kind: .grade, assignment: "a1", student: "s1", name: "Ava", title: "Essay", args: .object(["p_score": .number(7.5)]), takenAt: "t")
        w.theirs = .object(["score": .number(8), "by": .string("Terry Teacher")])
        XCTAssertEqual(w.mineWords, "7.5")
        XCTAssertEqual(w.theirsWords, "8, given by Terry Teacher")
    }

    func testOnlyWhatIsDueAndClassPagesAreKept() {
        var school = ClassOffline.School(whoami: .null, home: .null, reply: .object(["work": .array([]), "quizzes": .number(2)]))
        school.keep(screen: .object(["allowed": .bool(true)]), for: "student/Fees and lunch/")
        school.keep(screen: .object(["allowed": .bool(false)]), for: "student/Class/c1")
        XCTAssertTrue(school.screens.isEmpty)
        for i in 0..<20 { school.keep(screen: .object(["allowed": .bool(true)]), for: "student/Class/c\(i)", at: now.addingTimeInterval(Double(i))) }
        XCTAssertEqual(school.screens.count, ClassOffline.School.mostScreens)
        XCTAssertNotNil(school.screens["student/Class/c19"])
    }

    func testTwoStudentsOfOneNameAreTwo() {
        func who(_ email: String) -> JSONValue { json("{\"email\": \"\(email)\", \"lenses\": [{\"kind\": \"student\", \"name\": \"Ben\", \"grade\": \"10\"}]}") }
        XCTAssertNotEqual(ClassOffline.tag(whoami: who("ben1@d.example")), ClassOffline.tag(whoami: who("ben2@d.example")))
        XCTAssertEqual(ClassOffline.tag(whoami: who("ben1@d.example")), ClassOffline.tag(whoami: who("ben1@d.example")))
    }

    func testBothTimesAreSaid() {
        let t = Classroom.Try(json: json(#"{"submitted_at": "2026-12-24T22:00:00+00:00", "said_at": "2026-12-24T20:00:00+00:00", "said_by": "phone"}"#))
        XCTAssertTrue(t.saidWords?.hasSuffix("as said by the phone. It waited for a signal.") ?? false)
        XCTAssertNil(Classroom.Try(json: .object([:])).saidWords)
    }
}
