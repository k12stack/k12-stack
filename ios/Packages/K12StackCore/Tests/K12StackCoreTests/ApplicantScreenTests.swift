import XCTest
@testable import K12StackCore

/// One applicant on the phone (0875), described by the server and drawn by the same view as the other described screens.
final class ApplicantScreenTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { (try? JSONValue.parse(Data(text.utf8))) ?? .null }

    func testAnApplicantHasItsOwnReader() {
        XCTAssertTrue(GovernanceScreens.draws("hiring", "Applicant"))
        XCTAssertEqual(GovernanceScreens.reader("hiring"), .hr_app_application)
        let args = GovernanceScreens.args(screen: "Applicant", ref: "a1", stack: "hiring")
        XCTAssertEqual(args["p_ref"]?.string, "a1")
        XCTAssertNil(args["p_stack"], "It is not one of the website's shared screens")
    }

    func testTheHiringManagerSchedulesAPanelAndScores() throws {
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "private": true, "title": "Rae Applicant", "actions": [
          {"id": "interview", "label": "Schedule an interview", "call": "schedule_interview", "args": {"p_application": "a1", "p_location": null, "p_link": null, "p_panel": []}, "fields": [
            {"name": "p_starts", "arg": "p_starts", "label": "Date and time", "kind": "datetime", "required": true, "as": "iso"},
            {"name": "p_minutes", "arg": "p_minutes", "label": "Minutes", "kind": "number", "required": true, "value": "30", "as": "int"},
            {"name": "p_mode", "arg": "p_mode", "label": "Format", "kind": "choice", "required": true, "value": "Phone", "options": ["In person", "Video", "Phone"]},
            {"name": "p_location", "arg": "p_location", "label": "Where", "kind": "text", "required": true, "when": {"field": "p_mode", "is": "In person"}},
            {"name": "one", "arg": "p_panel", "as": "add", "label": "Interviewer", "kind": "choice", "required": true, "options": [{"value": "p1", "label": "Pat Principal"}]},
            {"name": "two", "arg": "p_panel", "as": "add", "label": "Second interviewer", "kind": "choice", "required": false, "options": [{"value": "p2", "label": "Tina Teacher"}]}]}],
         "sections": [{"title": "Interviews", "rows": [{"id": "i1", "title": "Monday", "actions": [
          {"id": "score", "label": "Score this interview", "call": "score_interview", "args": {"p_interview": "i1", "p_scores": {}}, "done": "Scores saved. Your average: {average}.", "fields": [
            {"name": "q0", "arg": "p_scores.0", "label": "Tell us about a lesson.", "kind": "choice", "required": true, "options": ["5", "4", "3", "2", "1"]},
            {"name": "p_recommendation", "arg": "p_recommendation", "label": "Recommendation", "kind": "choice", "required": true, "options": ["Recommend"]}]}]}]}]}
        """#))
        let schedule = try XCTUnwrap(screen.actions.first)
        let sent = try GovernanceScreens.arguments(schedule, ["p_starts": "2027-01-12T15:30:00-06:00", "p_minutes": "30", "p_mode": "Phone", "one": "p1", "two": "p2"])
        XCTAssertEqual(sent["p_panel"]?.array?.compactMap(\.string), ["p1", "p2"])
        XCTAssertNil(sent["p_location"]?.string)
        XCTAssertTrue(GovernanceScreens.missing(schedule.fields, ["p_starts": "x", "p_minutes": "30", "p_mode": "Phone", "one": "p1"]).isEmpty, "A phone interview needs no room")

        let score = try XCTUnwrap(screen.sections.first?.rows.first?.actions.first)
        let scores = try GovernanceScreens.arguments(score, ["q0": "4", "p_recommendation": "Recommend"])
        XCTAssertEqual(scores["p_scores"]?["0"]?.string, "4")
    }

    func testACandidatesFileIsAskedForOnlyAtItsOwnPlace() {
        let who = "a0000000-0000-0000-0000-000000000001"
        XCTAssertTrue(StoredFile(bucket: StoredFile.candidateBucket, path: "\(who)/\(who)-rae_resume.pdf").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.candidateBucket, path: "\(who)/\(who)-..rae.pdf").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.candidateBucket, path: "demo/rae.pdf").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.boardBucket, path: "\(who)/\(who)-rae.pdf").isStored)
    }

    func testMyHiringKnowsWhichApplicationAnInterviewIsFor() {
        let mine = HRScreens.MyHiringScreen(json: json(#"{"allowed": true, "interviews": [{"id": "i1", "application": "a1", "candidate": "Rae Applicant"}, {"id": "i2", "candidate": "Lee"}]}"#))
        XCTAssertEqual(mine.interviews.map(\.application), ["a1", nil])
    }
}
