import XCTest
@testable import K12StackCore

/// A walkthrough written on the phone (0833). Made-up people only.
final class WalkthroughTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { (try? JSONValue.parse(Data(text.utf8))) ?? .null }

    private var kit: Walkthrough.Kit {
        Walkthrough.Kit(json: json(#"""
        {"allowed": true, "offline": true,
         "people": [{"id": "p1", "name": "Ana Example", "title": "Teacher", "appraise": true, "framework": "f1"},
                    {"id": "p2", "name": "Ben Sample", "title": null, "appraise": false, "framework": null}],
         "forms": [{"id": "w1", "name": "Ten minutes", "purpose": "A quick look", "questions": [
            {"id": "q1", "ask": "Students explain their thinking", "kind": "scale", "answers": ["Not yet", "Some", "Most"], "codes": ["2.1"], "required": true},
            {"id": "q2", "ask": "One thing to notice", "kind": "words", "answers": [], "codes": [], "required": false}]}],
         "frameworks": {"f1": {"short": "Sample", "dimensions": [{"code": "2.1", "name": "Dialogue"}, {"code": "2.2", "name": "Practice"}]}}}
        """#))
    }

    private var draft: Walkthrough.Draft {
        var d = Walkthrough.Draft(owner: "me", startedAt: Date(timeIntervalSince1970: 1_800_000_000))
        d.employee = "p1"
        d.form = "w1"
        return d
    }

    func testTheKitSaysWhoAndWhichDimensions() {
        XCTAssertTrue(kit.allowed)
        XCTAssertEqual(kit.people.map(\.label), ["Ana Example, Teacher", "Ben Sample"])
        XCTAssertEqual(kit.dimensions(for: "p1").map(\.code), ["2.1", "2.2"])
        XCTAssertEqual(kit.dimensions(for: "p2"), [])
        XCTAssertEqual(kit.purposes(for: "p1"), ["Formative coaching", "Formal appraisal"])
        XCTAssertEqual(kit.purposes(for: "p2"), ["Formative coaching"], "Only the appraiser makes a formal visit")
        XCTAssertFalse(Walkthrough.kinds(for: "Formative coaching").contains("Formal observation"))
    }

    func testWhatIsSent() {
        var d = draft
        d.answers["q1"] = "Most"
        d.words["q2"] = "  A student led the talk.  "
        let at = Date(timeIntervalSince1970: 1_800_000_060)
        d.notes = [Walkthrough.Note(id: "n1", body: " A student asked why. ", codes: ["2.1"], at: at)]
        let args = d.args(kit.forms[0])
        XCTAssertEqual(args["p_client"]?.string, d.client)
        let fields = args["p_fields"]
        XCTAssertEqual(fields?["employee"]?.string, "p1")
        XCTAssertEqual(fields?["purpose"]?.string, "Formative coaching")
        XCTAssertEqual(fields?["started_at"]?.string, "2027-01-15T08:00:00Z")
        XCTAssertEqual(fields?["form"]?.string, "w1")
        let answers = fields?["answers"]?.array ?? []
        XCTAssertEqual(answers.first?["answer"]?.string, "Most")
        XCTAssertEqual(answers.last?["words"]?.string, "A student led the talk.")
        XCTAssertEqual(answers.last?["answer"], .null)
        let note = fields?["notes"]?.array?.first
        XCTAssertEqual(note?["mark"]?.string, "n1")
        XCTAssertEqual(note?["body"]?.string, "A student asked why.")
        XCTAssertEqual(note?["codes"], .array([.string("2.1")]))
        XCTAssertNil(fields?["minutes"])
    }

    func testAddingToAVisitNeverSaysWhoOrWhatForAgain() {
        var d = Walkthrough.Draft(observation: "v1", owner: "me")
        XCTAssertNotNil(d.problem, "There is nothing to add yet")
        d.notes = [Walkthrough.Note(body: "A student asked why.")]
        XCTAssertNil(d.problem)
        let fields = d.args(nil)["p_fields"]
        XCTAssertEqual(fields?["observation"]?.string, "v1")
        XCTAssertNil(fields?["employee"])
        XCTAssertNil(fields?["purpose"])
        XCTAssertNil(fields?["form"])
    }

    func testWhatStopsIt() {
        var d = draft
        d.employee = ""
        XCTAssertNotNil(d.problem)
        d.employee = "p1"
        XCTAssertNil(d.problem)
        d.notes = [Walkthrough.Note(body: "short")]
        XCTAssertNotNil(d.problem)
        XCTAssertEqual(d.unanswered(kit.forms[0]), ["Students explain their thinking"])
        d.answers["q1"] = "Some"
        XCTAssertEqual(d.unanswered(kit.forms[0]), [])
    }

    func testTheOneBeingWrittenIsKeptForItsOwnPersonAndVisit() {
        var d = draft
        d.notes = [Walkthrough.Note(body: "A student asked why.")]
        XCTAssertEqual(Walkthrough.Draft.decoded(d.encoded, for: "me", observation: nil), d)
        XCTAssertNil(Walkthrough.Draft.decoded(d.encoded, for: "someone else", observation: nil))
        XCTAssertNil(Walkthrough.Draft.decoded(d.encoded, for: "me", observation: "v1"))
        XCTAssertNil(Walkthrough.Draft.decoded(d.encoded, for: nil, observation: nil))
    }

    func testAWalkthroughMayWaitWithItsOwnMark() {
        let args = draft.args(nil)
        XCTAssertTrue(Outbox.mayWait(.elevate_walk_save, args))
        XCTAssertFalse(Outbox.mayWait(.elevate_walk_save, .object(["p_client": .null])))
        XCTAssertFalse(Outbox.mayWait(.elevate_observation_share, .object(["p_id": .string("v1")])), "Sharing needs a signal")
        XCTAssertFalse(Outbox.mayWait(.elevate_visit_file_add, .object([:])))
    }

    func testNoWordIsLostWhenTheServerSaysNo() {
        var d = draft
        d.notes = [Walkthrough.Note(body: "A student asked why.")]
        d.words["q2"] = "The room was calm."
        let change = PendingChange(call: .elevate_walk_save, args: d.args(kit.forms[0]))
        XCTAssertEqual(Outbox.sent(change, reply: json(#"{"allowed": false, "reason": "No such employee."}"#)),
                       .refused("Your walkthrough was not saved: No such employee."))
        XCTAssertEqual(Outbox.withWords(change, "It was not saved."),
                       "It was not saved.\nWhat you wrote: A student asked why.\nThe room was calm.")
        XCTAssertEqual(Outbox.sent(change, reply: json(#"{"allowed": true, "id": "v1", "problems": []}"#)), .done)
        XCTAssertEqual(Outbox.sent(change, reply: json(#"{"allowed": true, "id": "v1", "problems": ["That form isn't in use any more."]}"#)),
                       .partly("Your walkthrough was saved, except: That form isn't in use any more."))
    }

    func testAFileGoesToItsVisit() {
        let sha = String(repeating: "a", count: 64)
        let photo = Walkthrough.LocalFile(client: "c1", name: "Board.jpg", ext: "JPG", sha256: sha, bytes: 12)
        XCTAssertEqual(photo.kind, "Attachment")
        XCTAssertEqual(photo.placeArgs(visit: "v1")["p_ext"]?.string, "jpg")
        let voice = Walkthrough.LocalFile(client: "c1", name: "Voice note", ext: "m4a", sha256: sha, bytes: 12, seconds: 9)
        let fields = voice.addArgs(visit: "v1", path: "x")["p_fields"]
        XCTAssertEqual(fields?["kind"]?.string, "Voice note")
        XCTAssertEqual(fields?["mime"]?.string, "audio/mp4")
        XCTAssertEqual(fields?["seconds"]?.number, 9)
        XCTAssertEqual(Walkthrough.decoded(files: Walkthrough.encoded([photo, voice])), [photo, voice])
        XCTAssertTrue(Walkthrough.takes("PDF"))
        XCTAssertFalse(Walkthrough.takes("docx"))
        let org = "11111111-1111-1111-1111-111111111111", visit = "22222222-2222-2222-2222-222222222222"
        XCTAssertTrue(StoredFile(bucket: StoredFile.visitBucket, path: "\(org)/\(visit)/\(sha).m4a").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.visitBucket, path: "\(org)/../\(sha).m4a").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.visitBucket, path: "\(org)/\(visit)/\(sha).exe").isStored)
    }

    func testAVisitShowsItsEvidenceFormAndFiles() {
        let sha = String(repeating: "b", count: 64)
        let org = "11111111-1111-1111-1111-111111111111", visit = "22222222-2222-2222-2222-222222222222"
        let card = VisitFeedback(json: json("""
        {"allowed": true, "id": "\(visit)", "role": "observer", "status": "Draft", "employee": "Ana Example",
         "evidence": [{"id": "e1", "body": "A student asked why.", "source": "Student work", "codes": ["2.1"]}],
         "files": [{"id": "x1", "kind": "Voice note", "name": "Voice note", "path": "\(org)/\(visit)/\(sha).m4a", "seconds": 9, "sample": false},
                   {"id": "x2", "kind": "Attachment", "name": "Board", "path": "made/up", "sample": true}],
         "form": {"id": "w1", "name": "Ten minutes", "questions": [{"id": "q1", "ask": "Calm?", "kind": "yesno", "answers": ["Yes", "No"], "answer": "Yes"},
                                                                   {"id": "q2", "ask": "What else?", "kind": "words", "answers": []}]},
         "dimensions": [{"code": "2.1", "name": "Dialogue", "domain": "Instruction"}]}
        """))
        XCTAssertEqual(card.evidence, 1)
        XCTAssertEqual(card.seen.first?.detail, "2.1 · Student work")
        XCTAssertNotNil(card.files.first?.stored)
        XCTAssertNil(card.files.last?.stored)
        XCTAssertEqual(card.answered.map(\.id), ["q1"])
        XCTAssertTrue(card.mayAdd)
        var d = Walkthrough.Draft(observation: visit, owner: "me")
        d.fill(from: card.form ?? kit.forms[0])
        XCTAssertEqual(d.answers["q1"], "Yes")
    }
}
