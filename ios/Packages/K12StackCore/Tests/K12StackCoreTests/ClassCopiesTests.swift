import XCTest
@testable import K12StackCore

/// A copy of a Google or Microsoft file for each student (0688), read from the server's answers. The website's
/// app/tests/class-copies.test.mjs holds the same rules.
final class ClassCopiesTests: XCTestCase {
    private var off: Classroom.CopySheet {
        Classroom.CopySheet(json: json(#"""
        {"allowed": true, "assignment": "a1", "title": "Story", "posted": true, "not_here": null, "copies": null,
         "services": [{"provider": "google_files", "name": "Google", "open": false, "why": "Not connected in this demo.", "sends": "K12 Stack gives Google each address.", "signed_in": false},
                      {"provider": "microsoft_files", "name": "Microsoft", "open": true, "why": null, "sends": "K12 Stack gives Microsoft each address.", "signed_in": true}]}
        """#))
    }

    private var on: Classroom.CopySheet {
        Classroom.CopySheet(json: json(#"""
        {"allowed": true, "posted": true, "done": 2, "services": [],
         "copies": {"id": "c1", "provider": "google_files", "source": "Story planner", "mine": true, "owner": "Terry Teacher", "folder_url": "https://drive.google.com/drive/folders/f", "paused": false, "why": null, "sign_in": false,
          "total": 3, "made": 2, "left": 2, "items": [
           {"number": 1, "group": null, "state": "made", "url": "https://docs.google.com/document/d/f1/edit", "why": null, "stuck": false, "students": [{"id": "s1", "name": "Sample, Ava", "access": "edit", "want": "view", "why": "Google didn't answer. It is tried again by itself."}]},
           {"number": 2, "group": "Crew", "state": "made", "url": "https://evil.example/f2", "why": null, "stuck": false, "students": [{"id": "s2", "name": "Sample, Bo", "access": "edit", "want": "edit", "why": null}, {"id": "s3", "name": "Zuna, Cy", "access": "view", "want": "view", "why": null}]},
           {"number": 3, "group": null, "state": "waiting", "url": null, "why": "Your drive is full. Make room, then try again.", "stuck": true, "students": [{"id": "s4", "name": "Marsh, Dee", "access": "none", "want": "edit", "why": null}]}]}}
        """#))
    }

    func testWhatIsOpenAndWhyNot() {
        let s = off
        XCTAssertNil(s.copies)
        XCTAssertEqual(s.services.map(\.open), [false, true])
        XCTAssertEqual(s.services[0].why, "Not connected in this demo.")
        XCTAssertTrue(s.services[1].isMicrosoft && s.services[1].signedIn)
        XCTAssertTrue(s.services[1].staysWords.contains("your own Microsoft drive"))
    }

    func testTheListSaysThePlainTruth() throws {
        let c = try XCTUnwrap(on.copies)
        XCTAssertEqual(on.done, 2)
        XCTAssertEqual(c.farWords, "2 of 3 made")
        XCTAssertTrue(c.isStuck)
        XCTAssertEqual(c.items[0].lines, ["Copy 1", "Can still change it", "Google didn't answer. It is tried again by itself."], "Never called closed while it is open")
        XCTAssertEqual(c.items[1].lines, ["Copy 2", "Sample, Bo · Can work in it", "Zuna, Cy · Can read it"])
        XCTAssertEqual(c.items[1].title, "Crew")
        XCTAssertNil(c.items[1].address, "Only Google's and Microsoft's own pages open")
        XCTAssertEqual(c.items[0].address?.host, "docs.google.com")
        XCTAssertEqual(c.items[2].lines, ["Copy 3", "Your drive is full. Make room, then try again."])
        XCTAssertEqual(c.whereWords, "The copies are in your own drive. They stay there if you stop using them here.")
        var done = c
        done.made = 3
        done.left = 1
        XCTAssertEqual(done.farWords, "All 3 made. 1 change to who can open them still to do.")
        done.left = 0
        XCTAssertEqual(done.farWords, "All 3 made and shared")
    }

    func testTheStudentsCopy() throws {
        let mine = try XCTUnwrap(Classroom.StudentWork(json: json(#"{"allowed": true, "viewer": "student", "copy": {"name": "Story planner", "said": "Work in this file.", "shared": true, "url": "https://school.sharepoint.com/x"}}"#)).copy)
        XCTAssertTrue(mine.shared)
        XCTAssertEqual(mine.address?.host, "school.sharepoint.com")
        XCTAssertNil(Classroom.StudentWork(json: json(#"{"allowed": true, "copy": null}"#)).copy)
        let family = try XCTUnwrap(Classroom.StudentCopy(json: json(#"{"name": "Story planner", "said": "Ask Ava to show it to you."}"#)))
        XCTAssertNil(family.address, "A family gets words and no link")
        XCTAssertNil(Classroom.driveAddress(json(#""http://docs.google.com/x""#)))
        XCTAssertNil(Classroom.driveAddress(json(#""https://docs.google.com.evil.example/x""#)))
    }

    func testOnlyGooglesAndMicrosoftsSignInOpens() {
        XCTAssertEqual(Classroom.copiesSignIn(json(#"{"url": "https://accounts.google.com/o/oauth2/v2/auth?x=1"}"#))?.host, "accounts.google.com")
        XCTAssertNotNil(Classroom.copiesSignIn(json(#"{"url": "https://login.microsoftonline.com/school.example/oauth2/v2.0/authorize"}"#)))
        XCTAssertNil(Classroom.copiesSignIn(json(#"{"url": "https://evil.example/o"}"#)))
        XCTAssertNil(Classroom.copiesSignIn(json(#"{"url": "http://accounts.google.com/o"}"#)))
        XCTAssertNil(Classroom.copiesSignIn(json(#"{}"#)))
    }

    func testWhatTheSignInSheetCameBackWith() throws {
        func back(_ s: String) throws -> Classroom.CopyReturn { Classroom.copiesReturn(try XCTUnwrap(URL(string: s))) }
        XCTAssertEqual(try back("k12stack://copies?handle=abc-1_2"), .handle("abc-1_2"))
        XCTAssertEqual(try back("k12stack://copies?result=nofile"), .said("No file was chosen, so nothing was changed."))
        XCTAssertEqual(try back("k12stack://copies?result=closed"), .said("You closed the sign-in, so nothing was changed."))
        XCTAssertEqual(try back("k12stack://setup?handle=abc"), .said("The sign-in didn't finish. Try again."), "Another of the app's links is not this one")
        XCTAssertEqual(try back("https://evil.example/copies?handle=abc"), .said("The sign-in didn't finish. Try again."))
    }

    func testWhatIsAsked() {
        XCTAssertEqual(Classroom.copiesStep("a1", "pause"), Classroom.Step(.class_copies_set, json(#"{"p_assignment": "a1", "p_do": "pause"}"#)))
        XCTAssertEqual(Classroom.disconnectStep("google_files"), Classroom.Step(.disconnect_provider, json(#"{"p_provider": "google_files"}"#)))
        XCTAssertEqual(Classroom.copiesBody("a1", ["provider": "google_files", "from": "phone"]), json(#"{"assignment": "a1", "provider": "google_files", "from": "phone"}"#))
        XCTAssertEqual(Classroom.driveFiles(json(#"{"files": [{"id": "01A", "name": "Lab.docx", "at": null}, {"name": "no id"}]}"#)).map(\.name), ["Lab.docx"])
    }
}
