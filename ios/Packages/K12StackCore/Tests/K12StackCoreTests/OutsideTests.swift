@testable import K12StackCore
import XCTest

/// Outside tools, live class, videos and checks (0694, 0695): what the phone reads, and the only addresses it opens.
final class OutsideTests: XCTestCase {
    private func json(_ s: String) -> JSONValue { (try? JSONValue.parse(Data(s.utf8))) ?? .null }

    private let doors = #"""
    [{"id": "m1", "title": "Live class", "meeting": true, "line": "Mon, Jan 4, 9:00 AM, 45 minutes. Every week.", "label": "Join", "call": "join_class_meeting", "args": {"p_id": "m1"}},
     {"id": "l1", "title": "Fluency check", "line": "Opens in Fluency Lab.", "label": "Open it", "call": "lti_begin_launch", "args": {"p_link": "l1"}, "why": "The district's contract for this tool has ended."},
     {"id": "m2", "title": "Seen by a family", "meeting": true, "line": "Mon, Jan 4, 9:00 AM, 45 minutes."},
     {"id": "x1", "title": "Something else", "line": "", "label": "Open it", "call": "end_demo", "args": {}},
     {"title": "No id"}]
    """#

    func testADoorOpensOnlyWithACallThatOpensThingsAndNoReasonAgainst() {
        let d = Outside.doors(json(doors))
        XCTAssertEqual(d.map(\.id), ["m1", "l1", "m2", "x1"])
        XCTAssertEqual(d.map(\.isOpen), [true, false, false, false])
        XCTAssertEqual(d[0].call, .join_class_meeting)
        XCTAssertEqual(d[0].args["p_id"]?.string, "m1")
        XCTAssertTrue(d[0].isMeeting)
        XCTAssertEqual(d[1].why, "The district's contract for this tool has ended.")
        XCTAssertNil(d[2].call, "A family reads when it is, with no way in")
        XCTAssertNil(d[3].call, "Only opening is a door, whatever an answer says")
        XCTAssertEqual(Outside.doors(nil), [])
    }

    func testALiveClassLeavesTheAppAndAToolStaysOverIt() {
        let meeting = Outside.place(json(#"{"allowed": true, "url": "https://meet.example.org/abc?pwd=1", "away": true}"#))
        XCTAssertEqual(meeting?.url.absoluteString, "https://meet.example.org/abc?pwd=1")
        XCTAssertEqual(meeting?.away, true)
        let tool = Outside.place(json(#"{"allowed": true, "login_url": "https://tool.example/login?a=x%2By", "params": {"iss": "https://k12.example.org/functions/v1/lti", "login_hint": "o.l", "target_link_uri": "https://tool.example/open?a=1&b=2+3", "lti_deployment_id": ""}}"#))
        XCTAssertEqual(tool?.away, false)
        XCTAssertEqual(tool?.url.absoluteString, "https://tool.example/login?a=x%2By&iss=https%3A%2F%2Fk12.example.org%2Ffunctions%2Fv1%2Flti&login_hint=o.l&target_link_uri=https%3A%2F%2Ftool.example%2Fopen%3Fa%3D1%26b%3D2%2B3")
    }

    func testAValueTheToolsAddressAlreadyHasIsReplacedNotSentTwice() {
        let url = Outside.place(json(#"{"login_url": "https://tool.example/login?iss=other&keep=1", "params": {"iss": "ours"}}"#))?.url
        XCTAssertEqual(url?.absoluteString, "https://tool.example/login?keep=1&iss=ours")
    }

    func testOnlyASecureAddressOpens() {
        for bad in [#"{"url": "http://meet.example.org/abc"}"#, #"{"url": "javascript:alert(1)"}"#, #"{"url": "https:"}"#, #"{"url": "zoommtg://zoom.us/join"}"#,
                    #"{"login_url": "http://tool.example/login"}"#, #"{"allowed": false, "url": "https://meet.example.org/abc"}"#, "{}"] {
            XCTAssertNil(Outside.place(json(bad)), bad)
        }
    }

    func testAStepThatOpensSomethingRunsAtOnce() throws {
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "title": "Live class", "sections": [{"title": "Meetings", "rows": [{"id": "m1", "title": "Live class", "actions": [
           {"id": "join", "label": "Open it", "call": "join_class_meeting", "args": {"p_id": "m1"}, "kind": "launch", "style": "primary", "done": ""}]}]}]}
        """#))
        let action = try XCTUnwrap(screen.sections.first?.rows.first?.actions.first)
        XCTAssertEqual(action.kind, .launch)
        XCTAssertTrue(action.runsAtOnce)
        XCTAssertEqual(try GovernanceScreens.arguments(action, [:])["p_id"]?.string, "m1")
        XCTAssertTrue(["Outside tools", "Live class"].allSatisfy { GovernanceScreens.shared["learning"]?.contains($0) ?? false })
    }

    func testAQuizAndAPieceOfWorkSayWhatTheyOpen() {
        XCTAssertEqual(FamilyApp.MyQuiz(json: json(#"{"allowed": true, "id": "q1", "doors": \#(doors)}"#)).doors.count, 4)
        XCTAssertEqual(FamilyApp.MyWork(json: json(#"{"allowed": true, "doors": \#(doors)}"#)).doors.first?.title, "Live class")
        let page = Classroom.Page(json: json(#"{"allowed": true, "viewer": "teacher", "class": {"id": "c1"}, "doors": \#(doors), "top": [{"id": "i1", "kind": "page", "title": "Read", "doors": \#(doors)}]}"#))
        XCTAssertEqual(page.doors.count, 4)
        XCTAssertEqual(page.top.first?.doors.count, 4)
    }

    func testAVideoSaysItsCaptionsAndWhereItPlaysFrom() {
        let l = Classroom.links(json(#"[{"url": "https://video.example/1", "label": "Cells", "captions": true, "play": "https://player.example/1", "from": "YouTube"}, {"url": "https://video.example/2", "label": "Two", "from": "YouTube"}]"#))
        XCTAssertEqual(l.map(\.hasCaptions), [true, false])
        XCTAssertEqual(l.map(\.playsFrom), ["YouTube", nil])
    }

    // MARK: Class tools

    private let tools = #"""
    {"allowed": true, "teacher": true, "off": "Not connected in this demo.",
     "links": [{"id": "l1", "tool": "Fluency Lab", "title": "Fluency check", "points": 20, "assignment": "a7", "students": true, "why": "Not connected in this demo.",
                "pending": [{"id": "s1", "given": 12, "maximum": 10, "student": "Rivera, Mia", "look": "Above the points."}, {"id": "s2", "given": 9, "maximum": 10, "student": "Cole, Ana"}]}],
     "available": [{"id": "t1", "name": "Fluency Lab", "scores": true, "picks": true}, {"id": "t2", "name": "Word Games", "scores": false, "picks": false}],
     "picks": [{"id": "p1", "title": "Passage 4", "tool": "Fluency Lab", "about": "Two pages", "points": 10}],
     "units": [{"id": "u1", "title": "Unit 1"}]}
    """#

    func testAnOddScoreIsTakenOnItsOwn() {
        let t = LearningScreens.ClassTools(json: json(tools))
        XCTAssertEqual(t.off, "Not connected in this demo.")
        XCTAssertEqual(t.links.first?.why, "Not connected in this demo.")
        XCTAssertEqual(t.pending.map(\.look), ["Above the points.", nil])
        let form = LearningScreens.scoreForm(t.pending[0])
        XCTAssertEqual(form.intro, "Above the points.")
        XCTAssertEqual(form.calls([:])?.first?.args, json(#"{"p_ids": ["s1"], "p_accept": true}"#))
        XCTAssertEqual(LearningScreens.scoresForm(t, accept: true).done(json(#"{"count": 1, "left": 1}"#)), "1 score in the gradebook. 1 left for you to look at.")
        XCTAssertEqual(t.pickers.map(\.id), ["t1"])
    }

    func testWhatWasPickedWaitsUntilTheTeacherPutsItSomewhere() {
        let t = LearningScreens.ClassTools(json: json(tools)), p = t.picks[0]
        XCTAssertEqual(p.detailWords, "Fluency Lab · Two pages · 10 points")
        let form = LearningScreens.placePickForm(p, units: t.units)
        XCTAssertEqual(form.calls(["as": "work", "n": "Passage 4", "u": "u1", "p": "10", "d": "2027-01-08", "post": "yes"])?.first?.args,
                       json(#"{"p_id": "p1", "p_as": "work", "p_title": "Passage 4", "p_unit": "u1", "p_points": 10, "p_due_date": "2027-01-08", "p_publish": true}"#))
        XCTAssertEqual(form.calls(["as": "page", "n": "Passage 4", "u": "", "p": "10", "d": "2027-01-08", "post": "no"])?.first?.args,
                       json(#"{"p_id": "p1", "p_as": "page", "p_title": "Passage 4", "p_unit": null, "p_points": null, "p_due_date": null, "p_publish": false}"#))
        XCTAssertNil(form.calls(["as": "work", "n": "Passage 4", "p": "none", "post": "no"]), "Points are a number")
        XCTAssertEqual(LearningScreens.dropPickForm(p).calls([:])?.first?.args["p_as"]?.string, "drop")
    }
}
