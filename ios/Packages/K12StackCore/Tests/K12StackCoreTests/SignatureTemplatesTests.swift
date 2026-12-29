import XCTest
@testable import K12StackCore

/// Signature templates, one document to a group, and a signer put right after sending (Core 0843).
final class SignatureTemplatesTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var listing: Signatures.TemplateListing {
        Signatures.TemplateListing(json: json(#"""
        {"allowed": true, "may_many": true, "templates": [
          {"id": "t1", "name": "Device agreement", "title": "Device agreement", "message": "Before the first day.", "from": "Dana Whitfield", "shared": true, "website_only": false,
           "file": {"name": "device.pdf", "pages": 2}, "roles": [
             {"key": "r1", "name": "Employee", "role": "Signer", "step": 1, "verify": "Sign-in", "person": null, "person_name": null},
             {"key": "r2", "name": "Principal", "role": "Signer", "step": 2, "verify": "Sign-in", "person": "p9", "person_name": "Jordan Reyes"},
             {"key": "r3", "name": "Records", "role": "Copy", "step": 1, "verify": "Link", "person": null, "person_name": null}]},
          {"id": "t2", "name": "Pay change", "website_only": true, "roles": [{"key": "r1", "name": "Employee", "role": "Signer", "step": 1, "verify": "Sign-in"}]},
          {"id": "t3", "name": "Coded", "roles": [{"key": "r1", "name": "Vendor", "role": "Signer", "step": 1, "verify": "Access code"}]}],
         "sends": [{"id": "b1", "title": "Device agreement", "for_whom": "Teacher", "state": "Sending", "people": 40, "signed": 3, "out": 22, "waiting": 15, "not_sent": 0, "closed": 0, "mine": true}]}
        """#))
    }

    func testATemplateReadsItsRoles() {
        let t = listing.templates[0]
        XCTAssertEqual(t.signsWords, "Employee, Principal")
        XCTAssertEqual(t.roles.map(\.heading), ["Employee, signs in step 1", "Principal, signs in step 2", "Records, gets a copy"])
        XCTAssertEqual(t.roles[1].person, "p9")
        XCTAssertTrue(t.canGoToMany)
        XCTAssertFalse(listing.templates[1].canGoToMany, "a paper that moves money is used on the website")
        XCTAssertFalse(listing.templates[2].canGoToMany, "one access code for everyone is not private")
        XCTAssertEqual(listing.sends[0].signedWords, "3 of 40 signed")
    }

    func testEveryRoleIsFilledBeforeItIsSent() throws {
        let t = listing.templates[0]
        var answers: [String: Signatures.RoleAnswer] = [:]
        for role in t.roles { answers[role.key] = Signatures.RoleAnswer(role: role) }
        XCTAssertEqual(Signatures.missing(t.roles, answers), "Name who fills the role Employee.")
        XCTAssertNil(Signatures.fromTemplateArgs(t, title: t.title, message: "", answers: answers, key: "k1"))
        answers["r1"] = Signatures.RoleAnswer(name: "Maya Patel", email: "maya at home")
        XCTAssertEqual(Signatures.missing(t.roles, answers), "Employee needs an email address.")
        answers["r1"] = Signatures.RoleAnswer(name: " Maya Patel ", email: "maya@home.example ")
        XCTAssertNil(Signatures.missing(t.roles, answers), "a copy may be left empty")
        let args = try XCTUnwrap(Signatures.fromTemplateArgs(t, title: t.title, message: "", answers: answers, key: "k1"))
        let people = try XCTUnwrap(args["p_fields"]?["people"]?.array)
        XCTAssertEqual(people.count, 2)
        XCTAssertEqual(people[0]["name"]?.string, "Maya Patel")
        XCTAssertEqual(people[0]["email"]?.string, "maya@home.example")
        XCTAssertEqual(people[1]["person"]?.string, "p9")
        XCTAssertNil(people[1]["email"])
        XCTAssertEqual(args["p_fields"]?["key"]?.string, "k1", "a second press is known by its key")
        XCTAssertEqual(args["p_fields"]?["send"]?.bool, true)
    }

    func testAnAccessCodeIsAskedFor() {
        let t = listing.templates[2]
        let short = ["r1": Signatures.RoleAnswer(name: "Vic", email: "vic@acme.example", code: "12")]
        XCTAssertEqual(Signatures.missing(t.roles, short), "Vendor needs an access code of at least 4 characters.")
    }

    func testOneDocumentToAGroup() throws {
        let groups = Signatures.Groups(json: json(#"""
        {"allowed": true, "limit": 200, "everyone": 410, "units": [{"id": "RIV", "name": "Riverbend Elementary", "kind": "campus"}, {"id": "hr", "name": "Human Resources", "kind": "department"}],
         "titles": [{"title": "Teacher", "people": 212}]}
        """#))
        XCTAssertEqual(groups.groups.map(\.label), ["Everyone who works here (410)", "Riverbend Elementary", "Human Resources", "Teacher (212)"])
        XCTAssertEqual(groups.of("Campuses").map(\.key), ["RIV"])
        let t = listing.templates[0]
        let answers = ["r2": Signatures.RoleAnswer(role: t.roles[1])]
        let args = try XCTUnwrap(Signatures.manyArgs(t, role: "r1", group: groups.groups[3], title: t.title, message: "", answers: answers, key: "k2", look: true))
        XCTAssertEqual(args["p_fields"]?["group"]?["scope"]?.string, "title")
        XCTAssertEqual(args["p_fields"]?["group"]?["id"]?.string, "Teacher")
        XCTAssertEqual(args["p_fields"]?["others"]?.array?.count, 1)
        XCTAssertEqual(args["p_fields"]?["look"]?.bool, true)
        let look = Signatures.Look(json: json(#"{"people": 90, "today": 75, "no_email_count": 1, "done": 2}"#))
        XCTAssertEqual(look.words, "90 people will get it. 1 person has no email address and will not. 2 people have it already and are left out. 75 go today. The rest go in the days after.")
    }

    func testTheProgressListSaysWhoIsLeft() throws {
        let send = try XCTUnwrap(Signatures.ManySend(json: json(#"""
        {"id": "b1", "title": "Device agreement", "for_whom": "Teacher", "state": "Sending", "people": 3, "signed": 1, "out": 1, "waiting": 1, "not_sent": 0, "closed": 0, "daily": 75,
         "list": [{"name": "Ana Ruiz", "status": "Signed", "envelope": "e1"}, {"name": "Luis Vega", "status": "Waiting to go", "envelope": null}]}
        """#)))
        XCTAssertEqual(send.list.map(\.status), ["Signed", "Waiting to go"])
        XCTAssertNil(send.list[1].envelope)
        XCTAssertEqual(send.waitingWords, "1 person waits. The district sends up to 75 of these in a day. The rest go on their own.")
        XCTAssertNil(Signatures.stopArgs("b1", reason: " "))
        XCTAssertEqual(Signatures.stopArgs("b1", reason: "Wrong form")?["p_reason"]?.string, "Wrong form")
    }

    func testASignerIsPutRightOnlyWhileTheyHaveNotSigned() throws {
        let e = Signatures.Envelope(json: json(#"""
        {"allowed": true, "id": "e1", "title": "Agreement", "status": "Sent", "mine": true, "recipients": [
          {"id": "r1", "role": "Signer", "step": 1, "name": "Ana Ruiz", "email": "ana@x.example", "verify": "Email code", "status": "Signed"},
          {"id": "r2", "role": "Signer", "step": 2, "name": "Luis Vega", "email": "luis@wrong.example", "verify": "Email code", "status": "Notified"}]}
        """#))
        XCTAssertEqual(e.recipients.map { Signatures.canFix($0, in: e) }, [false, true])
        let luis = e.recipients[1]
        XCTAssertEqual(luis.email, "luis@wrong.example")
        XCTAssertNil(Signatures.fixArgs(recipient: luis, answer: Signatures.RoleAnswer(name: "Luis Vega", email: "luis")))
        let args = try XCTUnwrap(Signatures.fixArgs(recipient: luis, answer: Signatures.RoleAnswer(name: "Luis Vega", email: "luis@right.example")))
        XCTAssertEqual(args["p_recipient"]?.string, "r2")
        XCTAssertEqual(args["p_fields"]?["email"]?.string, "luis@right.example")
        XCTAssertEqual(Signatures.fixedWords(json(#"{"allowed": true, "sent_to": "luis@right.example"}"#)), "A new link went to luis@right.example. The old one stopped working.")
        XCTAssertEqual(Signatures.fixedWords(json(#"{"allowed": true, "sent_to": null}"#)), "Saved. They get their link when it is their turn.")
        var closed = e
        closed.status = "Voided"
        XCTAssertFalse(Signatures.canFix(luis, in: closed))
    }
}
