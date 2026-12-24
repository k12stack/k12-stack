import XCTest
@testable import K12StackCore

/// Group work on the phone (0599), read from the server's answers, with every call compared whole. The website's
/// app/tests/class-groups.test.mjs holds the same rules.
final class GroupWorkTests: XCTestCase {
    private func step(_ call: ServerCall, _ args: String) -> Classroom.Step { Classroom.Step(call, json(args)) }
    private func calls(_ form: Classroom.Form, _ values: [String: String] = [:]) -> [Classroom.Step]? {
        form.calls(SafetyScreens.values(form.fields).merging(values) { _, new in new })
    }

    // MARK: Making the groups

    private var sheet: Classroom.GroupSheet {
        Classroom.GroupSheet(json: json(#"""
        {"allowed": true, "id": "a1", "title": "Fraction poster", "group_work": true, "quiz": false,
         "groups": [{"id": "g1", "name": "Bridge crew", "students": ["s1", "s2"], "state": "Turned in"}, {"id": "g2", "name": "Group 2", "students": ["s3"], "state": null}],
         "students": [{"id": "s1", "name": "Sample, Ava", "group": "g1"}, {"id": "s2", "name": "Sample, Bo", "group": "g1"}, {"id": "s3", "name": "Sample, Cy", "group": "g2"}, {"id": "s4", "name": "Sample, Dee", "group": null}],
         "earlier": [{"id": "a0", "title": "Fraction walk", "groups": 3}]}
        """#))
    }

    func testTheGroupsAsTheyStand() {
        let s = sheet, now = Classroom.Arrangement(s.groups)
        XCTAssertTrue(s.groupWork)
        XCTAssertEqual(s.earlier.map(\.title), ["Fraction walk"])
        XCTAssertEqual(now.place(of: "s2"), "g1")
        XCTAssertEqual(now.place(of: "s4"), "", "In no group")
        XCTAssertEqual(now.aloneWords(s.students), "1 student is in no group. They work alone until you choose one.")
        XCTAssertEqual(s.begunWords, "1 group has already started. A student who changes groups gets the new group's work. Anyone with a grade stays where they are.")
    }

    func testMovingAStudentAndAddingAGroup() {
        let s = sheet
        var now = Classroom.Arrangement(s.groups)
        now.put("s3", in: "g1")
        now.add()
        now.put("s4", in: now.groups[2].id)
        now.rename(now.groups[2].id, "  Late team ")
        XCTAssertEqual(now.step("a1", s.students), step(.set_assignment_groups, #"""
        {"p_assignment": "a1", "p_groups": [{"id": "g1", "name": "Bridge crew", "students": ["s1", "s2", "s3"]}, {"name": "Late team", "students": ["s4"]}]}
        """#), "A group with nobody in it is left out")
        XCTAssertEqual(now.aloneWords(s.students), "Everyone is in a group.")
        now.put("s4", in: "")
        XCTAssertEqual(now.place(of: "s4"), "")
        XCTAssertNil(Classroom.Arrangement().step("a1", s.students), "Nobody in a group is nothing to save")
        XCTAssertEqual(Classroom.noGroupsStep("a1"), step(.set_assignment_groups, #"{"p_assignment": "a1", "p_groups": null}"#))
    }

    func testAShuffleThatLandsOnTheSameStudentsKeepsTheirGroup() {
        let s = sheet
        let made = Classroom.suggested(json(#"{"allowed": true, "groups": [{"name": "Group 1", "students": ["s2", "s1"]}, {"name": "Group 2", "students": ["s4", "s3"]}]}"#), now: s.groups)
        XCTAssertEqual(made.groups.map(\.name), ["Bridge crew", "Group 2"])
        XCTAssertEqual(made.groups.map(\.saved), ["g1", nil])
        XCTAssertEqual(Set(made.groups.map(\.id)).count, 2)
        XCTAssertEqual(made.place(of: "s4"), made.groups[1].id)
        XCTAssertEqual(Classroom.shuffleArgs("a1", size: 3), json(#"{"p_assignment": "a1", "p_size": 3, "p_from": null}"#))
        XCTAssertEqual(Classroom.shuffleArgs("a1", size: 40)["p_size"]?.number, 10)
        XCTAssertEqual(Classroom.reuseArgs("a1", from: "a0"), json(#"{"p_assignment": "a1", "p_size": null, "p_from": "a0"}"#))
        XCTAssertEqual(Classroom.groupsSaved(json(#"{"allowed": true, "groups": 2}"#)), "2 groups saved.")
        XCTAssertEqual(Classroom.groupsSaved(json(#"{"allowed": true, "groups": 0}"#)), "Everyone works alone.")
    }

    // MARK: Grading

    private var desk: Classroom.Desk {
        Classroom.Desk(json: json(#"""
        {"allowed": true, "viewer": "teacher", "levels": 4, "assignment": {"id": "a1", "title": "Fraction poster", "kind": "work", "points": 20, "group_work": true},
         "students": [{"id": "s1", "name": "Sample, Ava", "state": "submitted", "group": "Bridge crew"}, {"id": "s4", "name": "Sample, Dee", "state": "not_started", "group": null}]}
        """#))
    }

    private func work(own: Bool = false) -> Classroom.StudentWork {
        Classroom.StudentWork(json: json(#"""
        {"allowed": true, "viewer": "teacher", "student": {"id": "s1", "name": "Sample, Ava"}, "state": "submitted", "work": {"attempt": 1, "submitted_at": "2026-12-20T15:00:00Z"},
         "assignment": {"id": "a1", "title": "Fraction poster", "kind": "work", "points": 20, "group_work": true},
         "group": {"id": "g1", "name": "Bridge crew", "others": 1, "own": \#(own), "turned_in_by": "Bo Sample", "changed_by": "Bo Sample", "added": {"f1": "Bo Sample"},
                   "members": [{"id": "s1", "name": "Sample, Ava", "state": "submitted", "score": null, "own": \#(own), "late": false}, {"id": "s2", "name": "Sample, Bo", "state": "graded", "score": 17, "own": true, "late": true}]},
         "put_aside": {"at": "2026-12-19T15:00:00Z", "body": "My own start", "files": [], "links": []}}
        """#))
    }

    func testTheDeskSaysWhoIsWithWhom() {
        let d = desk, w = work()
        XCTAssertEqual(d.students.map(d.groupWords), ["Bridge crew", "No group yet"])
        XCTAssertEqual(w.groupName, "Bridge crew")
        XCTAssertEqual(w.group?.members.map(\.detailWords), ["Turned in", "17, their own score · late"])
        XCTAssertEqual(w.group?.doneWords, "Turned in by Bo Sample.")
        XCTAssertEqual(w.group?.added["f1"], "Bo Sample")
        XCTAssertEqual(w.putAside?.body, "My own start")
    }

    func testOneGradeForTheGroup() {
        let form = Classroom.gradeForm(desk, work())
        XCTAssertEqual(calls(form, ["sc": "18", "fb": "Clear drawings."]), [step(.grade_group, #"""
        {"p_assignment": "a1", "p_student": "s1", "p_score": 18, "p_feedback": "Clear drawings.", "p_levels": {}, "p_excused": false, "p_missing": false, "p_rubric": null, "p_everyone": false}
        """#)])
        XCTAssertEqual(calls(form, ["sc": "18", "also": "Yes"])?.first?.args["p_everyone"]?.bool, true)
        XCTAssertEqual(calls(form, ["sc": "15", "for": "one"]), [step(.grade_work, #"""
        {"p_assignment": "a1", "p_student": "s1", "p_score": 15, "p_feedback": null, "p_levels": {}, "p_excused": false, "p_missing": false, "p_rubric": null}
        """#)], "A different score for one student")
        XCTAssertEqual(form.done(json(#"{"allowed": true, "score": 18, "counts": 18, "students": 1, "kept": ["Bo Sample"]}"#)),
                       "Saved Bridge crew, 1 student. Bo Sample kept a score of their own: 18 of 20.")
    }

    func testAStudentWithTheirOwnScoreStartsOnTheirOwn() {
        XCTAssertEqual(calls(Classroom.gradeForm(desk, work(own: true)), ["sc": "15"])?.map(\.call), [.grade_work])
    }

    func testWorkDoneAloneAsksNothingNew() {
        let w = Classroom.StudentWork(json: json(#"{"allowed": true, "student": {"id": "s4", "name": "Sample, Dee"}, "assignment": {"id": "a1", "points": 20, "group_work": true}, "group": {"alone": true}}"#))
        XCTAssertNotNil(w.group)
        XCTAssertNil(w.groupName)
        XCTAssertNil(Classroom.gradeForm(desk, w).fields.first { $0.name == "for" })
        XCTAssertNil(Classroom.StudentWork(json: json(#"{"allowed": true, "group": null}"#)).group)
    }

    func testCommentsAndSendingBackNameTheGroup() {
        XCTAssertEqual(Classroom.sendBackForm(work()).title, "Send it back to Bridge crew")
        XCTAssertEqual(Classroom.commentForm(desk, work()).title, "Comment for Bridge crew")
        XCTAssertEqual(Classroom.commentForm(desk, work()).intro, Classroom.groupComments)
    }

    // MARK: A student's side

    func testAStudentSeesFirstNamesAndInitialsAndNothingElse() {
        let w = FamilyApp.MyWork(json: json(#"""
        {"allowed": true, "viewer": "student", "can_turn_in": true, "state": "draft", "assignment": {"id": "a1", "submission_type": "online"},
         "group": {"id": "g1", "name": "Bridge crew", "others": 2, "edits": 4, "members": ["Bo S.", "Dee M."], "changed_by": "Bo S.", "added": {"f1": "You"}}}
        """#)).work
        XCTAssertEqual(w.group?.mates, ["Bo S.", "Dee M."])
        XCTAssertEqual(w.group?.members, [])
        XCTAssertEqual(w.group?.edits, 4)
    }

    func testSavingTheGroupsWorkSendsTheNumberItCameWith() {
        let link = Classroom.ClassLink(url: "https://example.org/a", label: "Ours")
        XCTAssertEqual(FamilyApp.groupArgs("a1", edits: 4, body: "Part 1", files: [Classroom.ClassFile(id: "f1", name: "A", ext: "pdf")], links: [link], note: "", turnIn: true), json(#"""
        {"p_assignment": "a1", "p_edits": 4, "p_body": "Part 1", "p_files": [{"id": "f1"}], "p_links": [{"url": "https://example.org/a", "label": "Ours"}], "p_note": "", "p_turn_in": true}
        """#))
        XCTAssertEqual(FamilyApp.edits(json(#"{"allowed": true, "saved": true, "changed": false, "edits": 5}"#)), 5)
        XCTAssertNil(FamilyApp.Met(json(#"{"allowed": true, "saved": true, "changed": false, "edits": 5}"#)))
    }

    func testAGroupmateSavedFirst() throws {
        let file = { (id: String) in Classroom.ClassFile(id: id, name: id, ext: "pdf") }
        let met = try XCTUnwrap(FamilyApp.Met(json(#"""
        {"allowed": true, "saved": false, "changed": true, "turned_in": false, "by": "Bo S.",
         "work": {"body": "Ours now", "note": null, "files": [{"id": "f1", "name": "f1", "ext": "pdf"}, {"id": "f3", "name": "f3", "ext": "pdf"}], "links": [], "edits": 6, "state": "draft"}}
        """#)))
        XCTAssertEqual(met.by, "Bo S.")
        XCTAssertEqual(met.edits, 6)
        XCTAssertEqual(met.unsaved("What I typed"), "What I typed")
        XCTAssertNil(met.unsaved(" Ours now\n"))
        XCTAssertNil(met.unsaved("  "))
        XCTAssertEqual(met.together([file("f1"), file("f2"), file("f4")], since: [file("f1"), file("f2")]).map(\.id), ["f1", "f3", "f4"], "f2 was taken off by the group, f4 is new here")
        let mine = Classroom.ClassLink(url: "https://example.org/b", label: "Mine")
        XCTAssertEqual(met.together([mine], since: []), [mine])
        XCTAssertEqual(met.together([mine], since: [mine]), [])
    }
}
