import XCTest
@testable import K12StackCore

/// New hire papers, the I-9 and personnel files (0870 to 0874): the server describes each screen once, and the phone draws them.
final class NewHireScreensTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { (try? JSONValue.parse(Data(text.utf8))) ?? .null }

    func testThePhoneDrawsAllFourScreens() {
        XCTAssertTrue(GovernanceScreens.draws("campus", "My papers"))
        for screen in ["New hires", "I-9 forms", "Personnel files"] {
            XCTAssertTrue(GovernanceScreens.draws("hr", screen), screen)
        }
    }

    func testTheFormW4IsFilledInAndSignedByThePerson() throws {
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "campus", "screen": "My papers", "private": true,
         "sections": [{"title": "Your new hire papers", "rows": [
           {"id": "a", "title": "Fill in and sign your federal Form W-4", "status": "Late", "tone": "bad", "actions": [
             {"id": "w4", "label": "Fill in and sign", "call": "file_w4", "args": {"p_person": null, "p_how": "self", "p_form": {}},
              "link": "https://www.irs.gov/forms-pubs/about-form-w-4", "link_label": "Read the federal form and its worksheets", "submit": "Sign it",
              "fields": [{"name": "year", "arg": "p_form.form_year", "label": "Form year", "kind": "choice", "required": true, "value": "2027", "options": ["2026", "2027"]},
                         {"name": "exempt", "arg": "p_form.exempt", "label": "Exempt", "kind": "yesno", "required": true, "value": "No"},
                         {"name": "status", "arg": "p_form.filing_status", "label": "Filing status", "kind": "choice", "required": true, "blank": "omit",
                          "when": {"field": "exempt", "is": "No"}, "options": [{"value": "single", "label": "Single"}]},
                         {"name": "p_signed_name", "arg": "p_signed_name", "label": "Sign with your full name", "kind": "text", "required": true}]}]},
           {"id": "b", "title": "Read and sign: Using district devices", "open": {"screen": "Sign", "ref": "e1"}}]}]}
        """#))
        let rows = try XCTUnwrap(screen.sections.first?.rows)
        let action = try XCTUnwrap(rows.first?.actions.first)
        XCTAssertEqual(action.call, .file_w4)
        XCTAssertEqual(action.linkLabel, "Read the federal form and its worksheets")
        XCTAssertEqual(rows.last?.open?.screen, "Sign")

        let signed = try GovernanceScreens.arguments(action, ["year": "2027", "exempt": "No", "status": "single", "p_signed_name": "Nia Start"])
        XCTAssertEqual(signed["p_form"]?["filing_status"]?.string, "single")
        XCTAssertEqual(signed["p_signed_name"]?.string, "Nia Start")

        // Someone who says Yes is not asked for a filing status, and none is sent
        let exempt = try GovernanceScreens.arguments(action, ["year": "2027", "exempt": "Yes", "status": "single", "p_signed_name": "Nia Start"])
        XCTAssertNil(exempt["p_form"]?["filing_status"])
    }

    func testAPersonnelFileHasOnePlaceAskedForByPerson() throws {
        let org = "a0000000-0000-0000-0000-000000000001"
        let sha = String(repeating: "a", count: 64)
        let place = try XCTUnwrap(GovernanceScreens.Action.Place(json(#"{"kind": "personnel", "ref": "p1"}"#)))
        let asked = place.asks(sha256: sha, ext: "pdf")
        XCTAssertEqual(asked.0, .personnel_file_path)
        XCTAssertEqual(asked.1["p_person"]?.string, "p1")
        XCTAssertEqual(asked.1["p_sha256"]?.string, sha)

        XCTAssertTrue(StoredFile(bucket: StoredFile.personnelBucket, path: "\(org)/\(org)/\(sha).docx").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.personnelBucket, path: "\(org)/\(org)/\(sha).exe").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.personnelBucket, path: "\(org)/../\(sha).pdf").isStored)
        XCTAssertFalse(StoredFile(bucket: StoredFile.boardBucket, path: "\(org)/\(org)/\(sha).pdf").isStored)
    }

    func testOpeningADocumentAsksTheServerFirst() throws {
        let screen = GovernanceScreens.Screen(json: json(#"""
        {"allowed": true, "stack": "hr", "screen": "Personnel files", "private": true, "sections": [{"title": "Documents", "rows": [
          {"id": "d", "title": "College transcript", "actions": [{"id": "open", "label": "Open it", "kind": "paper", "call": "personnel_file_open", "args": {"p_id": "d1"}, "fields": []}]}]}]}
        """#))
        let action = try XCTUnwrap(screen.sections.first?.rows.first?.actions.first)
        XCTAssertTrue(action.givesPaper)
        XCTAssertTrue(action.runsAtOnce)
    }

    func testNoneOfThesePapersWaitOnThePhone() {
        for call in [ServerCall.file_w4, .i9_section1, .i9_section2, .personnel_file_add, .mark_new_hire_reported] {
            XCTAssertFalse(Outbox.mayWait(call, .object([:])), call.rawValue)
        }
    }
}
