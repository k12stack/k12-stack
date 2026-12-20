import Foundation
import XCTest
@testable import K12StackCore

/// Apple Intelligence on the phone: the district check for each use, the checks on what the model writes, the plain
/// ways when it can't be used, and campus addresses that open Apple Maps.
final class PhoneAITests: XCTestCase {
    // MARK: The district's check

    func testEachUseAsksTheDistrictUnderAnApprovedUseCase() {
        let cases: [(OnDeviceAI.Use, String, String)] = [
            (.navigate, "classification_suggestions", "suggest"),
            (.troubleshoot, "drafting", "draft"),
            (.help, "drafting", "draft"),
            (.tidyNote, "drafting", "draft"),
            (.translate, "drafting", "draft"),
            (.summarize, "drafting", "draft"),
            (.ask, "drafting", "draft"),
        ]
        for (use, useCase, action) in cases {
            let args = OnDeviceAI.checkArgs(use)
            XCTAssertEqual(args["p_use_case"]?.string, useCase, use.rawValue)
            XCTAssertEqual(args["p_action"]?.string, action, use.rawValue)
            XCTAssertEqual(args["p_vendor"]?.string, "Apple Intelligence on this device")
        }
    }

    // MARK: What the model writes

    func testTheReplyIsMadePlain() {
        XCTAssertEqual(PhoneAI.plain("Here is the tidied note:\n**Replaced** the belt on AHU-2."), "Replaced the belt on AHU-2.")
        XCTAssertEqual(PhoneAI.plain("Note: Reset the breaker."), "Reset the breaker.")
        XCTAssertEqual(PhoneAI.plain("\"Checked the filter.\""), "Checked the filter.")
    }

    func testANoteKeepsEveryNumber() {
        let original = "replaced 2 filters in room 204 set to 70 degrees"
        XCTAssertTrue(PhoneAI.keepsFacts("Replaced 2 filters in room 204. Set to 70 degrees.", of: original))
        XCTAssertFalse(PhoneAI.keepsFacts("Replaced 3 filters in room 204. Set to 70 degrees.", of: original), "a changed count")
        XCTAssertFalse(PhoneAI.keepsFacts("Replaced 2 filters in room 204.", of: original), "a dropped number")
        XCTAssertFalse(PhoneAI.keepsFacts("Replaced 2 filters in room 204, set to 70 degrees, part 9.", of: original), "an added number")
        XCTAssertFalse(PhoneAI.keepsFacts("   ", of: original))
        XCTAssertFalse(PhoneAI.keepsFacts(String(repeating: "Replaced 2 filters in room 204, set to 70. ", count: 20), of: original), "far longer")
        XCTAssertEqual(PhoneAI.numbers(in: "1,5 metros y 3"), ["1.5", "3"])
        XCTAssertNil(NoteTidy.accept("Replaced 4 filters in room 204 at 70.", for: original))
        XCTAssertEqual(PhoneTranslate.accept("Changed 2 filters in room 204.", for: "Cambié 2 filtros en el salón 204."),
                       "Changed 2 filters in room 204.")
    }

    func testTheTidyWithoutAppleIntelligence() {
        XCTAssertEqual(NoteTidy.basic("um so i i reset the breaker uh and the the unit came back on"),
                       "So i reset the breaker and the unit came back on.")
        XCTAssertEqual(NoteTidy.basic("replaced belt , you know , checked amps. all good"), "Replaced belt, checked amps. All good.")
        XCTAssertEqual(NoteTidy.basic("set to 70 70 degrees"), "Set to 70 70 degrees.", "numbers are never merged")
        XCTAssertEqual(NoteTidy.basic("  "), "")
    }

    // MARK: Read-outs

    func testWhatIsReadAloudNamesNoWorkItem() {
        let items = [
            WorkItem(source: "approvals", stack: "procurement", key: "1", title: "Requisition for Maria Lopez", detail: "", due: nil, link: nil),
            WorkItem(source: "approvals", stack: "procurement", key: "2", title: "Requisition 88", detail: "", due: nil, link: nil),
            WorkItem(source: "approvals", stack: "people", key: "3", title: "Leave for James Kim", detail: "", due: nil, link: nil),
        ]
        let spoken = PhoneSummary.waitingSpoken(items, mileageDays: 2)
        XCTAssertEqual(spoken, "3 things are waiting on you: 2 from Purchasing and 1 from Human Resources. Your mileage for 2 days is ready to approve.")
        XCTAssertFalse(spoken.contains("Maria") || spoken.contains("James"))
        XCTAssertEqual(PhoneSummary.waitingSpoken([]), "Nothing is waiting on you.")
        XCTAssertEqual(PhoneSummary.waitingSpoken([], mileageDays: 1), "Your mileage for one day is ready to approve.")
        XCTAssertEqual(PhoneSummary.area("core"), "your tasks")
        XCTAssertEqual(PhoneSummary.area("bond_program"), "Bond Program")
    }

    func testAWorkOrderReadOutWithoutAppleIntelligence() {
        let order = WorkOrder(id: "WO-7", title: "No heat in room 204", priority: "High", status: "In progress",
                              campus: Campus(key: "RBE", name: "Riverbend Elementary"))
        XCTAssertTrue(PhoneSummary.plain(order).hasPrefix("WO-7: No heat in room 204"))
        XCTAssertTrue(PhoneSummary.plain(order).contains("High priority, in progress."))
        let prompt = PhoneSummary.workOrderPrompt(order, partsUsed: 1)
        XCTAssertTrue(prompt.contains("Parts used so far: 1"))
    }

    func testOnlyTheTechniciansQuestionsGoToTheServiceWhenAsked() {
        let turns = [
            HelpTurn(role: .technician, text: "It won't start"),
            HelpTurn(role: .helper, text: "Check the breaker", onPhone: true),
        ]
        let sent = PhoneHelp.forService(turns)
        XCTAssertEqual(sent.map(\.text), ["It won't start"])
        XCTAssertTrue(PhoneHelp.forService([]).isEmpty)
    }

    // MARK: Campus addresses

    func testACampusWithOnlyAnAddressStillGivesDirections() throws {
        let campus = try XCTUnwrap(Campus(json: json(#"{"key": "RBE", "name": "Riverbend", "address": "  1200  Riverbend Way, Sugar Land, TX "}"#)))
        XCTAssertEqual(campus.address, "1200 Riverbend Way, Sugar Land, TX")
        XCTAssertFalse(campus.hasMapPoint)
        XCTAssertTrue(campus.canGiveDirections)
        let url = try XCTUnwrap(campus.mapsURL)
        XCTAssertEqual(url.host, "maps.apple.com")
        XCTAssertTrue(url.absoluteString.contains("daddr=1200%20Riverbend%20Way"))
    }

    func testAMapPointWinsOverTheAddress() throws {
        let campus = Campus(key: "LMS", name: "Lakeview Middle", latitude: 29.5885, longitude: -95.646, address: "4500 Lakeview Crossing")
        let url = try XCTUnwrap(campus.mapsURL).absoluteString
        XCTAssertTrue(url.contains("daddr=29.5885,-95.646"))
        XCTAssertNil(Campus(key: "X", name: "Nowhere").mapsURL)
        XCTAssertFalse(Campus(key: "X", name: "Nowhere", address: "   ").canGiveDirections)
    }

    func testTheCampusListAndAnAddressChange() {
        let list = CampusList(json: json(#"""
        {"allowed": true, "items": [
          {"key": "FHS", "name": "Founders High", "address": "2700 Founders Parkway", "lat": null, "lng": null, "may_edit": true},
          {"key": "WH", "name": "Warehouse", "address": null, "lat": 29.61, "lng": -95.61, "may_edit": false}]}
        """#))
        XCTAssertTrue(list.allowed)
        XCTAssertEqual(list.items.map(\.id), ["FHS", "WH"])
        XCTAssertTrue(list.mayEditAny)
        XCTAssertTrue(list.items[1].campus.canGiveDirections)
        let args = CampusList.saveArgs(key: "FHS", address: "  2700   Founders Pkwy ")
        XCTAssertEqual(args["p_key"]?.string, "FHS")
        XCTAssertEqual(args["p_address"]?.string, "2700 Founders Pkwy")
        XCTAssertEqual(CampusList.saveArgs(key: "FHS", address: " ")["p_address"]?.string, "", "an empty address clears it")
        XCTAssertFalse(CampusList(json: json(#"{"allowed": false, "reason": "No"}"#)).allowed)
    }
}
