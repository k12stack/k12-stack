import XCTest
@testable import K12StackCore

/// Cleanliness inspections on the phone (Work Order Stack 0270, 0274): the scorecard, a campus's walks, a new walk's
/// arguments and the to-do that opens it.
final class CleanlinessTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private let scorecard = #"""
    {"allowed": true, "can_inspect": true, "interval_days": 30, "followup_level": 4, "sample": true,
     "levels": [{"level": 1, "name": "Orderly spotlessness", "meaning": ""}, {"level": 2, "name": "Ordinary tidiness", "meaning": ""},
                {"level": 3, "name": "Casual inattention", "meaning": ""}, {"level": 4, "name": "Moderate dinginess", "meaning": ""},
                {"level": 5, "name": "Unkempt neglect", "meaning": ""}],
     "areas": [{"area": "Classrooms", "target": 2}, {"area": "Restrooms", "target": 3}],
     "locations": [{"id": "11111111-1111-1111-1111-111111111111", "key": "LOC-1", "name": "Oak Elementary", "campus": true}],
     "district": {"average": 2.4, "level": 2, "level_name": "Ordinary tidiness", "campuses": 2, "walked": 2, "due": 1, "rated": 10, "met": 8, "tone": "warn"},
     "campuses": [{"id": "11111111-1111-1111-1111-111111111111", "name": "Oak Elementary", "walks": 3, "last_day": "2026-12-03",
                   "average": 2.0, "level_name": "Ordinary tidiness", "rated": 5, "met": 5, "tone": "ok", "prior_average": 2.6, "due": false,
                   "worst": {"area": "Restrooms", "place": "Gym", "level": 3, "target": 3}},
                  {"id": "22222222-2222-2222-2222-222222222222", "name": "Pine Middle", "walks": 2, "last_day": "2026-10-20",
                   "average": 2.8, "level_name": "Casual inattention", "rated": 5, "met": 3, "tone": "bad", "prior_average": 2.8, "due": true,
                   "follow_up": "WO-1201", "worst": null}],
     "by_area": [{"area": "Restrooms", "target": 3, "average": 3.1, "rated": 2, "met": 1, "campuses": 2, "tone": "bad"}]}
    """#

    func testTheScorecardPutsTheCampusesMostInNeedFirst() {
        let card = Cleanliness.Scorecard(json: json(scorecard))
        XCTAssertTrue(card.allowed)
        XCTAssertTrue(card.canInspect)
        XCTAssertEqual(card.levels.count, 5)
        XCTAssertEqual(card.areas.map(\.area), ["Classrooms", "Restrooms"])
        XCTAssertEqual(card.due, 1)
        XCTAssertEqual(card.needsFirst.map(\.name), ["Pine Middle", "Oak Elementary"])
        let oak = card.campuses[0]
        XCTAssertEqual(oak.line, "Last inspected Dec 3, 2026: average 2.0, Ordinary tidiness. 5 of 5 areas at target.")
        XCTAssertEqual(oak.change, "Cleaner than the walk before (2.6).")
        XCTAssertEqual(oak.worst, "Restrooms (Gym): level 3, target 3")
        XCTAssertEqual(card.campuses[1].change, "Same as the walk before.")
        XCTAssertEqual(card.campuses[1].followUp, "WO-1201")
        XCTAssertNil(card.campuses[1].worst)
    }

    func testARefusedScorecardSaysWhy() {
        let card = Cleanliness.Scorecard(json: json(#"{"allowed": false, "reason": "Cleanliness inspections are open to Maintenance supervisors and above."}"#))
        XCTAssertFalse(card.allowed)
        XCTAssertEqual(card.reason, "Cleanliness inspections are open to Maintenance supervisors and above.")
        XCTAssertTrue(card.campuses.isEmpty)
    }

    func testAWalkReadsEachRating() {
        let result = Cleanliness.walks(json(#"""
        {"allowed": true, "walks": [{"id": "w1", "campus": "Oak Elementary", "day": "2026-12-03", "inspector": "Demo Custodial Supervisor",
          "note": null, "follow_up": null, "average": 2.5, "level_name": "Ordinary tidiness", "rated": 2, "met": 1, "tone": "warn",
          "ratings": [{"area": "Classrooms", "place": null, "level": 3, "target": 2, "note": "Dusty sills"},
                      {"area": "Restrooms", "place": "Gym", "level": 2, "target": 3, "note": null}]}]}
        """#))
        XCTAssertTrue(result.allowed)
        XCTAssertEqual(result.walks.count, 1)
        XCTAssertEqual(result.walks[0].ratings.map(\.meetsTarget), [false, true])
        XCTAssertEqual(result.walks[0].ratings[1].place, "Gym")
        XCTAssertNil(result.walks[0].followUp)
    }

    func testANewWalkSendsOnlyTheRatedAreas() {
        var drafts = Cleanliness.drafts([Cleanliness.Area(area: "Classrooms", target: 2), Cleanliness.Area(area: "Restrooms", target: 3)])
        XCTAssertNil(Cleanliness.recordArgs(location: "loc", drafts: drafts, note: "", clientRef: "ref"), "Nothing rated yet")
        drafts[1].level = 4
        drafts[1].place = " Gym "
        XCTAssertNil(Cleanliness.recordArgs(location: "", drafts: drafts, note: "", clientRef: "ref"), "No campus chosen")
        let args = Cleanliness.recordArgs(location: "loc", drafts: drafts, note: "  ", clientRef: "ref")
        XCTAssertEqual(args?["p_location"]?.string, "loc")
        XCTAssertEqual(args?["p_client_ref"]?.string, "ref")
        XCTAssertNil(args?["p_note"])
        let ratings = args?["p_ratings"]?.array ?? []
        XCTAssertEqual(ratings.count, 1)
        XCTAssertEqual(ratings[0]["area"]?.string, "Restrooms")
        XCTAssertEqual(ratings[0]["level"]?.number, 4)
        XCTAssertEqual(ratings[0]["place"]?.string, "Gym")
        XCTAssertNil(ratings[0]["note"])
    }

    func testTheRecordedWalkSaysWhatHappened() {
        XCTAssertEqual(Cleanliness.recorded(json(#"{"allowed": true, "average": 3.5, "level_name": "Casual inattention", "rated": 2, "at_target": 1, "follow_up": "WO-1300"}"#), followUpLevel: 4),
                       "Recorded. 1 of 2 areas at target, average 3.5, Casual inattention. Work order WO-1300 went to the custodial team for the areas at level 4 or worse.")
        XCTAssertEqual(Cleanliness.recorded(json(#"{"allowed": false, "reason": "Choose a campus or building from the list."}"#), followUpLevel: 4),
                       "Choose a campus or building from the list.")
    }

    func testTheCleanlinessToDoOpensTheInspectionOnThePhone() {
        let campus = "11111111-1111-1111-1111-111111111111"
        let item = WorkItem(source: "facilities.cleanliness", stack: "", key: "cleanliness:" + campus, title: "", detail: "", due: nil, link: nil)
        XCTAssertEqual(ToDoReview.action(for: item), .cleanliness(location: campus))
        let odd = WorkItem(source: "facilities.cleanliness", stack: "", key: "cleanliness:oak", title: "", detail: "", due: nil, link: nil)
        XCTAssertEqual(ToDoReview.action(for: odd), .web)
    }
}
