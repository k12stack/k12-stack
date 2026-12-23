import Foundation
import XCTest
@testable import K12StackCore

/// Moving around the app by voice, Apple Intelligence's district check, troubleshooting help, the demo list
/// and the native to-do cards.
final class NavigateTests: XCTestCase {
    // MARK: Places in the app

    func testWordsTakeAPersonToAPlace() {
        let cases: [(String, Destination?)] = [
            ("Take me to my next work order", .directions),
            ("Give me directions to the job", .directions),
            ("How do I get to Riverbend?", .directions),
            ("Take me to my work orders", .workOrders),
            ("Show me my work orders", .workOrders),
            ("My work orders", .workOrders),
            ("How many work orders do I have", .workOrders),
            ("Next work order", .nextWorkOrder),
            ("What's next?", .nextWorkOrder),
            ("Walk me through closing this work order", .nextWorkOrder),
            ("What's waiting on me?", .waiting),
            ("What do I need to approve", .waiting),
            ("Open the settings", .settings),
        ]
        for (said, place) in cases {
            XCTAssertEqual(Destination.match(said), place, said)
        }
    }

    func testAnAskToDoSomethingIsNeverAPlace() {
        XCTAssertNil(Destination.match("It's cold in my room"))
        XCTAssertNil(Destination.match("Am I low on any stock"))
        XCTAssertNil(Destination.match("Is there money in athletics"))
    }

    func testTheModelCanOnlyPickAPlaceFromTheList() {
        XCTAssertEqual(Destination.fromModel("workOrders"), .workOrders)
        XCTAssertEqual(Destination.fromModel(" Directions.\n"), .directions)
        XCTAssertNil(Destination.fromModel("none"))
        XCTAssertNil(Destination.fromModel("delete everything"))
        for place in Destination.allCases {
            XCTAssertTrue(Destination.modelInstructions.contains("\(place.rawValue): \(place.summary)"))
        }
    }

    // MARK: Apple Intelligence asks the district first

    func testTheDistrictCheckNamesTheUseAndSendsNoneOfWhatWasSaid() {
        XCTAssertEqual(OnDeviceAI.checkArgs(.navigate), json(##"""
        {"p_vendor": "Apple Intelligence on this device", "p_model": "apple-foundation-model",
         "p_use_case": "classification_suggestions", "p_action": "suggest", "p_data_categories": []}
        """##))
        XCTAssertEqual(OnDeviceAI.checkArgs(.troubleshoot)["p_use_case"]?.string, "drafting")
        XCTAssertEqual(OnDeviceAI.checkArgs(.troubleshoot)["p_action"]?.string, "draft")
    }

    func testTheDistrictsNoIsGivenInItsOwnWords() {
        XCTAssertNil(OnDeviceAI.refusal(json(#"{"allowed": true, "reasons": []}"#)))
        XCTAssertEqual(OnDeviceAI.refusal(json(#"{"allowed": false, "reasons": ["Vendor is not approved."]}"#)), "Vendor is not approved.")
        XCTAssertEqual(OnDeviceAI.refusal(json(#"{"allowed": false}"#)), "Your district has not turned on Apple Intelligence for K12 Stack.")
    }

    // MARK: Troubleshooting

    func testTheModelSeesTheWorkOrderAndNoPeople() {
        let order = WorkOrder(id: "WO-1040", title: "Room too warm", detail: "Room 118 at 83 F", category: "HVAC",
                              note: "Replaced contactor", assetName: "RTU-3 rooftop unit", assignee: "Demo HVAC Technician")
        let prompt = Troubleshoot.prompt(for: order)
        XCTAssertTrue(prompt.contains("Work order: Room too warm"))
        XCTAssertTrue(prompt.contains("Equipment: RTU-3 rooftop unit"))
        XCTAssertTrue(prompt.contains("Notes so far: Replaced contactor"))
        XCTAssertFalse(prompt.contains("Demo HVAC Technician"), "no names of people go to the model")
        XCTAssertTrue(Troubleshoot.instructions.contains("lockout"))
    }

    func testIdeasAreSplitIntoLinesWithoutTheirBullets() {
        let ideas = Troubleshoot.ideas(from: "1. Make it safe: lock out the unit.\n- Check the breaker\n\n* Look at the contactor\n2) Check the thermostat\n• Check the filter\n6. Too many")
        XCTAssertEqual(ideas, ["Make it safe: lock out the unit.", "Check the breaker", "Look at the contactor", "Check the thermostat", "Check the filter"])
    }

    func testTheDraftNoteSaysWhatWasCheckedAndUsed() {
        let part = UsedPart(item: "CONT-30A", name: "contactor, 30 A", quantity: 1, at: nil)
        XCTAssertEqual(Troubleshoot.draftNote(ideasTried: ["the breaker", "the contactor"], partsUsed: [part]),
                       "Checked: the breaker; the contactor. Used 1 contactor, 30 A.")
        XCTAssertEqual(Troubleshoot.draftNote(ideasTried: [], partsUsed: []), "")
    }

    // MARK: Demo people

    func testEachDemoPersonIsListedOnceByTheWorkTheyDo() {
        let people = DemoPerson.list(from: json(##"""
        [{"key": "wo_tech", "name": "HVAC Technician", "title": "Works orders", "area": "Work Order Stack"},
         {"key": "new_login", "name": "Librarian", "title": "Runs the library", "area": "Library Stack"},
         {"key": "wo_director", "name": "Director of Maintenance", "title": "Dispatch", "area": "Work Order Stack"},
         {"key": "supt_business_office", "name": "Superintendent", "title": "Reads every record", "area": "Business and Finance Stack"},
         {"key": "safety_principal", "name": "Principal, Riverbend Elementary", "title": "Open Today", "area": "Safety and Security Stack"},
         {"key": "wo_tech", "name": "HVAC Technician", "title": "Works orders", "area": "Work Order Stack"},
         {"key": "", "name": "no key"}]
        """##))
        XCTAssertEqual(people.map(\.key), ["wo_tech", "new_login", "wo_director", "supt_business_office", "safety_principal"])
        let sections = DemoPerson.sections(people)
        // By their work, as on the web's front page: no stack names, and the principal is at a school
        XCTAssertEqual(sections.map(\.area), ["District leadership", "At a school", "Buildings, rentals and construction", "More roles"])
        XCTAssertEqual(sections[1].people.map(\.key), ["safety_principal"])
        XCTAssertEqual(sections[2].people.map(\.name), ["Director of Maintenance", "HVAC Technician"])
        XCTAssertEqual(sections[2].people[1].title, "The jobs assigned to you, the parts they need and the inspections due.")
        XCTAssertEqual(sections[3].people.map(\.title), ["Runs the library"], "someone new is still listed, in the server's words")
        XCTAssertEqual(DemoPerson.list(from: json(#"{"allowed": false}"#)), [])
    }

    func testFindARoleNarrowsTheDemoList() {
        let people = DemoPerson.list(from: json(##"""
        [{"key": "transportation_driver", "name": "Bus Driver", "title": "", "area": ""},
         {"key": "bo_ap_clerk", "name": "AP Clerk", "title": "", "area": ""}]
        """##))
        XCTAssertEqual(DemoPerson.matching("bus DRIVER", in: people).map(\.key), ["transportation_driver"])
        XCTAssertEqual(DemoPerson.matching("invoices", in: people).map(\.key), ["bo_ap_clerk"])
        XCTAssertEqual(DemoPerson.matching("  ", in: people).count, 2)
        XCTAssertEqual(DemoPerson.matching("zzz", in: people), [])
    }

    func testTheDemoListComesFromAServerFunction() throws {
        let address = try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test")
        let request = ServerRequests(address: address).rpc(.demo_people, args: .null, accessToken: "t")
        XCTAssertEqual(request.url?.path, "/rest/v1/rpc/demo_people")
    }

    // MARK: To-do cards

    func testAToDoOpensOnThePhoneWhenAStacksFunctionCanFinishIt() {
        func item(_ source: String) -> WorkItem {
            WorkItem(source: source, stack: "", key: "K-1", title: "", detail: "", due: nil, link: nil)
        }
        XCTAssertEqual(ToDoReview.action(for: item("facilities.assign")), .workOrder("K-1"))
        XCTAssertEqual(ToDoReview.action(for: item("facilities.mine")), .workOrder("K-1"))
        XCTAssertEqual(ToDoReview.action(for: item("people.absences")), .leave("K-1"))
        XCTAssertEqual(ToDoReview.action(for: item("finance.invoices")), .web)
        XCTAssertEqual(ToDoReview.reviewArgs(item("people.absences")), json(#"{"p_source": "people.absences", "p_key": "K-1"}"#))
    }

    func testApproveSendsANoteOnlyWhenThereIsOne() {
        XCTAssertEqual(ToDoReview.approveArgs("A-1", note: "  "), json(#"{"p_id": "A-1"}"#))
        XCTAssertEqual(ToDoReview.approveArgs("A-1", note: "Enjoy"), json(#"{"p_id": "A-1", "p_note": "Enjoy"}"#))
        XCTAssertEqual(ToDoReview.denyArgs("A-1", note: "Testing week"), json(#"{"p_id": "A-1", "p_note": "Testing week"}"#))
    }

    func testTheReviewCardShowsTheStacksOwnChecks() throws {
        let review = ToDoReview(json: json(##"""
        {"allowed": true, "item": {}, "review": {"facts": [["Who", "Demo Teacher"], ["Days", 2]],
          "rec": {"verdict": "Approve", "tone": "ok", "summary": "Within balance.",
                  "reasons": [{"name": "balance", "ok": true, "text": "Has 6 days left."}, {"name": "coverage", "ok": null, "text": "Find a sub.", "fix": "Post the job."}]}}}
        """##), title: "Leave request")
        let card = try XCTUnwrap(review.card)
        XCTAssertEqual(card.title, "Leave request")
        XCTAssertEqual(card.lines, [CheckLine(label: "Who", value: "Demo Teacher"), CheckLine(label: "Days", value: "2")])
        XCTAssertEqual(card.verdict, "Approve")
        XCTAssertEqual(card.reasons.map(\.ok), [true, nil])
        XCTAssertEqual(card.reasons.last?.fix, "Post the job.")

        let refused = ToDoReview(json: json(#"{"allowed": false, "reason": "Not yours."}"#), title: "x")
        XCTAssertNil(refused.card)
        XCTAssertEqual(refused.reason, "Not yours.")
    }
}
