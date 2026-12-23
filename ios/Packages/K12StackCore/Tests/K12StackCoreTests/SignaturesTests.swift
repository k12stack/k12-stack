import XCTest
@testable import K12StackCore

/// Signatures on the phone (Core 0204): the list, one envelope, and a signer's steps from the signing link.
final class SignaturesTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    // MARK: The list

    func testTheListGroupsEachEnvelopeOnce() {
        let listing = Signatures.Listing(json: json(#"""
        {"allowed": true, "oversee": false, "envelopes": [
          {"id": "e1", "title": "Vendor agreement: Acme HVAC", "status": "Sent", "my_turn": true, "mine": false,
           "signed": 1, "signers": 2, "waiting_on": ["Jordan Reyes"], "from": "Dana Whitfield", "sent_at": "2026-12-18T14:05:12.123456+00:00", "sample": true},
          {"id": "e2", "title": "Field trip permission", "status": "Sent", "my_turn": false, "mine": true,
           "signed": 0, "signers": 1, "waiting_on": ["Maya Patel"], "from": "Jordan Reyes", "sent_at": "2026-12-17T10:00:00+00:00", "sample": false},
          {"id": "e3", "title": "Offer letter", "status": "Completed", "signed": 2, "signers": 2, "waiting_on": []},
          {"id": "e4", "title": "Roof bid", "status": "Draft", "mine": true, "signed": 0, "signers": 0, "waiting_on": []},
          {"id": "e5", "title": "Old plan", "status": "Voided", "signed": 0, "signers": 1, "waiting_on": []},
          {"id": "e6", "title": "Late form", "status": "Expired", "signed": 0, "signers": 1, "waiting_on": []}]}
        """#))
        XCTAssertTrue(listing.allowed)
        XCTAssertFalse(listing.oversee)
        XCTAssertEqual(listing.buckets.map(\.group), [.yourTurn, .out, .completed, .drafts, .closed])
        XCTAssertEqual(listing.buckets.map { $0.rows.map(\.id) }, [["e1"], ["e2"], ["e3"], ["e4"], ["e5", "e6"]])
        XCTAssertEqual(listing.count(.closed), 2)
        let first = listing.envelopes[0]
        XCTAssertEqual(first.signedLine, "Signed 1 of 2")
        XCTAssertEqual(first.waitingLine, "Waiting on Jordan Reyes")
        XCTAssertTrue(first.sample)
        XCTAssertEqual(first.from, "Dana Whitfield")
        XCTAssertNil(listing.envelopes[3].signedLine)
        XCTAssertNil(listing.envelopes[3].waitingLine)
    }

    func testAnEmptyGroupIsLeftOutAndARefusalIsKept() {
        let none = Signatures.Listing(json: json(#"{"allowed": true, "oversee": true, "envelopes": []}"#))
        XCTAssertTrue(none.buckets.isEmpty)
        XCTAssertTrue(none.oversee)
        let refused = Signatures.Listing(json: json(#"{"allowed": false, "reason": "Signatures are for district staff."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Signatures are for district staff.")
        XCTAssertFalse(Signatures.Listing(json: .null).allowed)
    }

    // MARK: One envelope

    private var sent: JSONValue {
        json(#"""
        {"allowed": true, "id": "e1", "title": "Vendor agreement", "message": "", "status": "Sent", "mine": true, "my_turn": true,
         "from": "Dana Whitfield", "close_reason": null, "sent_at": "2026-12-18T14:05:12+00:00", "expires_at": "2027-01-17T14:05:12+00:00",
         "completed_at": null, "file": {"name": "acme.pdf", "path": "x/acme.pdf"}, "signed": 1, "signers": 2, "sample": false,
         "recipients": [
           {"id": "r1", "role": "Signer", "step": 1, "name": "Kathleen Brown", "title": "Deputy Superintendent", "status": "Signed",
            "notified_at": "2026-12-18T14:05:12+00:00", "viewed_at": "2026-12-18T15:00:00+00:00", "signed_at": "2026-12-18T15:02:00+00:00"},
           {"id": "r2", "role": "Signer", "step": 2, "name": "Jordan Reyes", "title": "", "status": "Viewed",
            "notified_at": "2026-12-18T15:02:00+00:00", "viewed_at": "2026-12-19T09:00:00+00:00", "signed_at": null},
           {"id": "r3", "role": "Copy", "step": 1, "name": "Records", "status": "Waiting"}],
         "events": [{"seq": 1}, {"seq": 2}, {"seq": 3}], "chain_ok": true}
        """#)
    }

    func testAnEnvelopeReadsItsRecipientsFactsAndAuditTrail() {
        let e = Signatures.Envelope(json: sent)
        XCTAssertTrue(e.allowed)
        XCTAssertNil(e.message)
        XCTAssertEqual(e.fileName, "acme.pdf")
        XCTAssertEqual(e.recipients.map(\.roleWords), ["Signer, step 1", "Signer, step 2", "Copy"])
        XCTAssertEqual(e.recipients[0].when, "2026-12-18T15:02:00+00:00")
        XCTAssertEqual(e.recipients[1].when, "2026-12-19T09:00:00+00:00")
        XCTAssertNil(e.recipients[1].title)
        XCTAssertEqual(e.auditWords, "Intact, 3 entries.")
        XCTAssertTrue(e.canSign)
        XCTAssertTrue(e.canRemind)
        XCTAssertTrue(e.canVoid)
        XCTAssertFalse(e.isOwnDraft)
    }

    func testTheButtonsFollowTheWebsite() {
        var other = Signatures.Envelope(json: sent)
        other.mine = false
        other.myTurn = false
        XCTAssertFalse(other.canSign)
        XCTAssertFalse(other.canRemind)
        XCTAssertTrue(other.canVoid)
        other.status = "Completed"
        XCTAssertFalse(other.canVoid)
        var draft = Signatures.Envelope(json: sent)
        draft.status = "Draft"
        XCTAssertTrue(draft.isOwnDraft)
        XCTAssertFalse(draft.canRemind)
        XCTAssertFalse(Signatures.Envelope(json: json(#"{"allowed": false, "reason": "No."}"#)).allowed)
    }

    func testVoidNeedsAReasonAndRepliesAreReadPlainly() {
        XCTAssertNil(Signatures.voidArgs(envelope: "e1", reason: "   "))
        XCTAssertEqual(Signatures.voidArgs(envelope: "e1", reason: " Wrong price "),
                       .object(["p_envelope": .string("e1"), "p_reason": .string("Wrong price")]))
        XCTAssertEqual(Signatures.remindedWords(json(#"{"allowed": true, "reminded": 2}"#)), "Reminded 2 signers, each with a fresh link.")
        XCTAssertEqual(Signatures.remindedWords(json(#"{"allowed": false, "reason": "A reminder went out less than an hour ago."}"#)),
                       "A reminder went out less than an hour ago.")
        XCTAssertNil(Signatures.refusal(json(#"{"allowed": true}"#)))
        let link = Signatures.signLink(json(#"{"allowed": true, "token": "abc"}"#))
        XCTAssertEqual(link.token, "abc")
        XCTAssertNil(link.reason)
        let no = Signatures.signLink(json(#"{"allowed": false, "reason": "This envelope isn't waiting on your signature."}"#))
        XCTAssertNil(no.token)
        XCTAssertEqual(no.reason, "This envelope isn't waiting on your signature.")
    }

    /// A real signing link is the district's id, a dot and 64 letters and digits (_sig_new_token, 0204). The request carries
    /// the signer's own sign-in, which is what lets a staff signer's link open.
    func testTheDocumentRequestTakesARealSigningLinkAndTheSignersSignIn() throws {
        let address = try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test")
        let requests = ServerRequests(address: address)
        let link = "a0000000-0000-0000-0000-000000000001." + String(repeating: "0a1f", count: 16)
        let made = try XCTUnwrap(requests.signatureFile(token: link, accessToken: "owen"))
        XCTAssertEqual(made.url?.absoluteString, "https://db.example-district.org/functions/v1/signatures?do=file&t=\(link)")
        XCTAssertEqual(made.httpMethod, "GET")
        XCTAssertEqual(made.value(forHTTPHeaderField: "Authorization"), "Bearer owen")
        for odd in ["", ".", "a..b", "a.b.c", "a/../b", "a&do=seal", "a b"] {
            XCTAssertNil(requests.signatureFile(token: odd, accessToken: "owen"), odd)
        }
    }

    // MARK: Signing

    private var signing: JSONValue {
        json(#"""
        {"allowed": true, "state": "sign", "district": "Demo ISD", "title": "Vendor agreement", "message": "Please sign by Friday.",
         "from": "Dana Whitfield", "me": {"name": "Jordan Reyes", "title": "COO", "role": "Signer", "consented": true},
         "consent_text": "You agree to use electronic records.", "sealed": false,
         "file": {"name": "acme.pdf", "pages": [], "sample": "vendor-agreement.pdf"},
         "fields": [
           {"id": "f4", "kind": "Signature", "page": 2, "required": true, "mine": true},
           {"id": "f1", "kind": "Text", "page": 1, "required": true, "mine": true, "label": "Title"},
           {"id": "f2", "kind": "Checkbox", "page": 1, "required": false, "mine": true, "label": null},
           {"id": "f3", "kind": "Initials", "page": 1, "required": true, "mine": true},
           {"id": "f5", "kind": "Date signed", "page": 2, "required": true, "mine": true},
           {"id": "f6", "kind": "Name", "page": 2, "required": true, "mine": true},
           {"id": "f7", "kind": "Signature", "page": 2, "required": true, "mine": false, "image": "data:image/png;base64,AAAA"}]}
        """#)
    }

    func testTheSignerSeesTheirOwnFieldsInPageOrder() {
        let v = Signatures.Opened(json: signing)
        XCTAssertTrue(v.allowed)
        XCTAssertEqual(v.state, "sign")
        XCTAssertTrue(v.consented)
        XCTAssertEqual(v.myName, "Jordan Reyes")
        XCTAssertEqual(v.signsAs, "COO")
        XCTAssertEqual(v.mine.map(\.id), ["f1", "f2", "f3", "f4", "f5", "f6"])
        XCTAssertEqual(v.mine.map(\.title), ["Title", "Checkbox", "Initials", "Signature", "Date", "Name"])
        XCTAssertTrue(v.isDemoFile)
        XCTAssertNil(v.standing)
    }

    func testFinishWaitsForEveryMarkAndEveryRequiredField() {
        let v = Signatures.Opened(json: signing)
        var entries = Signatures.Entries()
        XCTAssertNil(entries.signaturePNG, "nothing is signed for the person")
        XCTAssertEqual(entries.remaining(v.fields).map(\.id), ["f1", "f3", "f4"])
        XCTAssertEqual(entries.progressWords(v.fields), "3 to go")
        XCTAssertNil(entries.submitArgs(token: "t", fields: v.fields))

        entries.setText("f1", "   ")
        XCTAssertEqual(entries.remaining(v.fields).count, 3, "spaces are not an answer")
        entries.setText("f1", "Chief Operating Officer")
        entries.adopt(kind: "Initials", png: "data:image/png;base64,SU5J", method: "drawn", typed: nil)
        XCTAssertEqual(entries.method, "drawn")
        entries.adopt(kind: "Signature", png: "data:image/png;base64,U0lH", method: "typed", typed: "Jordan Reyes")
        XCTAssertEqual(entries.method, "typed")
        XCTAssertEqual(entries.progressWords(v.fields), "All set. Choose Finish to sign.")

        entries.setChecked("f2", true)
        entries.setChecked("f2", false)
        XCTAssertFalse(entries.isChecked("f2"))
        let args = entries.submitArgs(token: "t", fields: v.fields)
        XCTAssertEqual(args, .object([
            "p_token": .string("t"),
            "p_values": .object([
                "signature_png": .string("data:image/png;base64,U0lH"),
                "initials_png": .string("data:image/png;base64,SU5J"),
                "method": .string("typed"),
                "typed_name": .string("Jordan Reyes"),
                "fields": .object(["f1": .string("Chief Operating Officer"), "f2": .string("")]),
            ]),
        ]))
    }

    func testADrawnSignatureSendsNoTypedNameAndTextIsClipped() {
        var entries = Signatures.Entries()
        entries.adopt(kind: "Signature", png: "data:image/png;base64,U0lH", method: "typed", typed: "Thomas")
        entries.adopt(kind: "Signature", png: "data:image/png;base64,RFJX", method: "drawn", typed: "ignored")
        XCTAssertNil(entries.typedName)
        XCTAssertEqual(entries.method, "drawn")
        entries.setText("f1", String(repeating: "a", count: 600))
        XCTAssertEqual(entries.values["f1"]?.count, Signatures.textLimit)
        let fields = [Signatures.Field(id: "s", kind: "Signature")]
        guard case let .object(top)? = entries.submitArgs(token: "t", fields: fields),
              case let .object(values)? = top["p_values"] else { return XCTFail("no arguments") }
        XCTAssertEqual(values["typed_name"], .null)
        XCTAssertEqual(values["initials_png"], .null)
        XCTAssertEqual(values["fields"], .object([:]), "only the signer's own fields are sent")
    }

    func testProvingConsentAndDecliningNeedTheirWords() {
        let prove = Signatures.Opened(json: json(#"""
        {"allowed": true, "state": "prove", "needs": "Email code", "title": "Vendor agreement", "name": "Jordan Reyes",
         "from": "Dana Whitfield", "email_hint": "j•••@district.example"}
        """#))
        XCTAssertEqual(prove.greeting, "Hello Jordan Reyes. Dana Whitfield asks you to sign this document.")
        XCTAssertEqual(prove.proveWords, "We'll email a 6-digit code to j•••@district.example to confirm it's you.")
        XCTAssertTrue(prove.takesCode)
        XCTAssertNil(Signatures.proveArgs(token: "t", code: " "))
        XCTAssertEqual(Signatures.proveArgs(token: "t", code: " 123456 "), .object(["p_token": .string("t"), "p_code": .string("123456")]))
        XCTAssertEqual(Signatures.codeSentWords(json(#"{"allowed": true, "sent_to": "j•••@district.example"}"#)), "Code sent to j•••@district.example.")
        XCTAssertNil(Signatures.declineArgs(token: "t", reason: " no "))
        XCTAssertEqual(Signatures.declineArgs(token: "t", reason: "Wrong price"),
                       .object(["p_token": .string("t"), "p_reason": .string("Wrong price")]))
        XCTAssertEqual(Signatures.signedWords(json(#"{"allowed": true, "completed": true}"#)), "Signed. Everyone has signed.")
        XCTAssertEqual(Signatures.signedWords(json(#"{"allowed": true, "completed": false}"#)), "Signed. Thank you.")
    }

    func testWhereThingsStandOnceNothingIsLeftToSign() {
        func standing(_ state: String, sealed: Bool = false) -> String? {
            Signatures.Opened(json: .object(["allowed": .bool(true), "state": .string(state), "sealed": .bool(sealed)])).standing
        }
        XCTAssertEqual(standing("signed"), "You signed. We'll email you when everyone has.")
        XCTAssertEqual(standing("waiting"), "Someone signs before you. We'll email you when it's your turn.")
        XCTAssertEqual(standing("copy"), "You will receive the signed copy when everyone has signed.")
        XCTAssertEqual(standing("completed", sealed: true), "Everyone has signed. The signed copy with its certificate of completion is ready.")
        let closed = Signatures.Opened(json: json(#"{"allowed": false, "state": "closed", "reason": "This envelope is voided."}"#))
        XCTAssertFalse(closed.allowed)
        XCTAssertEqual(closed.reason, "This envelope is voided.")
    }

    // MARK: Pictures and dates

    func testAMarkTravelsAsAPNGDataURL() {
        let bytes = Data([0x89, 0x50, 0x4E, 0x47])
        let url = Signatures.pngDataURL(bytes)
        XCTAssertEqual(url, "data:image/png;base64,iVBORw==")
        XCTAssertEqual(Signatures.pngData(fromDataURL: url), bytes)
        XCTAssertNil(Signatures.pngData(fromDataURL: "data:image/jpeg;base64,AAAA"))
        XCTAssertEqual(Signatures.pixels(for: "Signature").width, 600)
        XCTAssertEqual(Signatures.pixels(for: "Initials").width, 300)
        XCTAssertEqual(Signatures.pixels(for: "Initials").height, 200)
    }

    func testDatesReadAsTheSigningPageShowsThem() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = Signatures.date("2026-12-18T14:05:12.123456+00:00")
        XCTAssertNotNil(date)
        if let date {
            XCTAssertEqual(Signatures.today(date, calendar: calendar), "12/18/2026")
            XCTAssertEqual(calendar.component(.hour, from: date), 14)
        }
        XCTAssertNotNil(Signatures.date("2026-12-18T14:05:12Z"))
        XCTAssertNil(Signatures.date(nil))
        XCTAssertNil(Signatures.when(""))
    }

    // MARK: In the work list, with Face ID (0299)

    private func todo(_ key: String, title: String = "Sign: Change order 3") -> WorkItem {
        WorkItem(source: "core.signatures", stack: "core", key: key, title: title, detail: "From Demo Project Manager", due: "2026-12-27", link: "#/signatures?e=x")
    }

    func testASignatureToDoOpensSigningOnThePhone() {
        let id = "5a9e0000-0000-4000-8000-000000000003"
        let step = Signatures.ToDo.step(todo("sign:\(id)"))
        XCTAssertEqual(step, Signatures.ToDo.Step(envelope: id, onPhone: true))
        XCTAssertEqual(ToDoReview.action(for: todo("sign:\(id)")), .signature(envelope: id))
        XCTAssertNil(OnTheWebsite.reason(for: "core.signatures", key: "sign:\(id)"))
        XCTAssertNil(Decision.make(for: todo("sign:\(id)"), tone: nil, recommend: nil), "signing is its own step, not Approve, Hold or Decline")
    }

    func testAPaperThatMovesMoneyIsSignedOnTheWebsite() {
        let id = "5a9e0000-0000-4000-8000-0000000000f1"
        XCTAssertEqual(Signatures.ToDo.step(todo("website:\(id)")), Signatures.ToDo.Step(envelope: id, onPhone: false))
        XCTAssertEqual(ToDoReview.action(for: todo("website:\(id)")), .web)
        XCTAssertEqual(OnTheWebsite.reason(for: "core.signatures", key: "website:\(id)"), Signatures.ToDo.website)
    }

    func testAKeyThatIsNotAnEnvelopeIsNotSigned() {
        XCTAssertNil(Signatures.ToDo.step(todo("sign:not-an-id")))
        XCTAssertNil(Signatures.ToDo.step(todo("approve:5a9e0000-0000-4000-8000-000000000003")))
        XCTAssertEqual(ToDoReview.action(for: todo("sign:not-an-id")), .web)
        let other = WorkItem(source: "finance.needs_me", stack: "finance", key: "sign:5a9e0000-0000-4000-8000-000000000003", title: "", detail: "", due: nil, link: nil)
        XCTAssertNil(Signatures.ToDo.step(other), "only Signatures' own to-dos are signatures")
    }

    func testAnEnvelopeOpenedOnItsOwnScreenIsTheSameToDo() {
        let item = Signatures.ToDo.item(envelope: "5a9e0000-0000-4000-8000-000000000001", title: "Vendor agreement")
        XCTAssertEqual(item.source, "core.signatures")
        XCTAssertEqual(item.key, "sign:5a9e0000-0000-4000-8000-000000000001")
        XCTAssertEqual(item.title, "Sign: Vendor agreement")
    }

    func testTheSignatureGoesWithTheFaceIDChallengeNotTheLink() throws {
        let fields = [Signatures.Field(id: "f1", kind: "Signature"), Signatures.Field(id: "f2", kind: "Text", label: "Start date"),
                      Signatures.Field(id: "f3", kind: "Text", mine: false)]
        var entries = Signatures.Entries()
        XCTAssertNil(entries.challengeArgs(envelope: "e1", fields: fields, phone: "k-1"), "nothing goes until every box is filled")
        XCTAssertEqual(Signatures.faceIDProgressWords(entries, fields), "2 to go")
        entries.adopt(kind: "Signature", png: "data:image/png;base64,AAAA", method: "drawn", typed: nil)
        entries.setText("f2", "January 4")
        entries.setText("f3", "not mine")
        XCTAssertEqual(Signatures.faceIDProgressWords(entries, fields), "All set. Choose Sign with Face ID.")
        guard case let .object(top)? = entries.challengeArgs(envelope: "e1", fields: fields, phone: "k-1") else { return XCTFail("no arguments") }
        XCTAssertEqual(top.keys.sorted(), ["p_envelope", "p_phone", "p_values"])
        XCTAssertEqual(top["p_envelope"]?.string, "e1")
        XCTAssertEqual(top["p_phone"]?.string, "k-1")
        XCTAssertNil(top["p_token"], "the link's token does not sign")
        XCTAssertEqual(top["p_values"]?["signature_png"]?.string, "data:image/png;base64,AAAA")
        XCTAssertEqual(top["p_values"]?["fields"]?["f2"]?.string, "January 4")
        XCTAssertNil(top["p_values"]?["fields"]?["f3"], "only the signer's own fields are sent")
    }

    func testFaceIDSaysWhatIsSignedAndNothingWasSigned() throws {
        let item = todo("sign:5a9e0000-0000-4000-8000-000000000003")
        let reply = json(#"""
        {"allowed": true, "challenge": "c-1", "payload": "k12stack-approve-v1|org|core.signatures|sign:5a9e0000-0000-4000-8000-000000000003|n|1",
         "expires_at": "2026-12-22T12:02:00+00:00", "face_id": "Sign: Change order 3"}
        """#)
        let challenge = try XCTUnwrap(ApprovalChallenge(json: reply, item: item, verb: nil))
        XCTAssertEqual(challenge.faceIDReason, "Sign: Change order 3")
        XCTAssertEqual(ApprovalChallenge(json: reply, item: item)?.faceIDReason, "Approve: Sign: Change order 3", "approvals keep their word")
        XCTAssertNil(ApprovalChallenge(json: reply, item: todo("sign:5a9e0000-0000-4000-8000-000000000004"), verb: nil), "a challenge for another document is not used")
        XCTAssertEqual(Signatures.ToDo.words("Face ID was not confirmed for this release. Nothing was released."),
                       "Face ID was not confirmed for this release. Nothing was signed.")
        XCTAssertEqual(Signatures.ToDo.words("This phone can approve with Face ID from Dec 23 at 9:00 AM. Until then, approve on the website."),
                       "This phone can approve with Face ID from Dec 23 at 9:00 AM. Until then, sign on the website.")
    }

    // MARK: Every other signature in the work list (0299)

    func testATimesheetIsSignedInTheWorkListWithFaceID() throws {
        let item = WorkItem(source: "people.timesheet_sign", stack: "people", key: "timesheet:2026-12-13",
                            title: "Sign: your timesheet for the week of Dec 13", detail: "32 hours", due: "2026-12-22", link: "#/hr/my-hr")
        XCTAssertEqual(item.id, Signatures.ToDo.timesheetID(week: "2026-12-13"), "My time opens the same to-do")
        let decision = try XCTUnwrap(Decision.make(for: item, tone: "ok", recommend: nil))
        let sign = try XCTUnwrap(decision.option(.approve))
        XCTAssertEqual(sign.label, "Sign")
        XCTAssertTrue(sign.faceID, "signing takes Face ID")
        XCTAssertEqual(sign.call, .submit_timesheet)
        XCTAssertEqual(Decision.args(sign, item: item, reason: "")?["p_week"]?.string, "2026-12-13")
        XCTAssertEqual(decision.option(.hold)?.label, "Not yet")
        XCTAssertNil(decision.option(.decline), "a week is not declined")
        XCTAssertEqual(Decision.done(sign), "Signed and sent to your supervisor.")
        XCTAssertNil(ApprovalChallenge.verb(for: item), "Face ID says Sign:, not Approve: Sign:")
        XCTAssertNil(OnTheWebsite.reason(for: item.source, key: item.key))
    }

    func testASupplementalAgreementIsSignedOrDeclinedInTheWorkList() throws {
        let id = "5a9e0000-0000-4000-8000-0000000000a1"
        let item = WorkItem(source: "learning.agreements", stack: "learning", key: "agreement:\(id)",
                            title: "Sign: supplemental agreement, Write the Unit 5 lessons", detail: "", due: "2027-01-11", link: "#/learning/library")
        XCTAssertEqual(item.id, Signatures.ToDo.agreementID(id))
        let decision = try XCTUnwrap(Decision.make(for: item, tone: "warn", recommend: nil))
        let sign = try XCTUnwrap(decision.option(.approve))
        XCTAssertTrue(sign.faceID)
        XCTAssertEqual(Decision.args(sign, item: item, reason: "")?["p_accept"]?.bool, true)
        XCTAssertEqual(Decision.args(sign, item: item, reason: "")?["p_id"]?.string, id)
        let decline = try XCTUnwrap(decision.option(.decline))
        XCTAssertFalse(decline.faceID, "declining takes no Face ID")
        XCTAssertFalse(decline.needsReason)
        XCTAssertEqual(Decision.args(decline, item: item, reason: "")?["p_accept"]?.bool, false)
        XCTAssertEqual(Decision.done(decline), "Declined. Whoever offered it is told.")
        XCTAssertEqual(decision.recommended, .hold, "read it first")
    }

    func testTheWebsitesPapersAreSignedOnTheWebsite() {
        func paper(_ key: String) -> WorkItem {
            WorkItem(source: Signatures.ToDo.websiteSource, stack: "core", key: key, title: "Sign: a paper", detail: "", due: nil, link: "#/core/reporting")
        }
        for key in ["investment:IR-9", "reconciliation:BS-2", "switch_over:CO-1", "payroll_cutover:PR-101", "state_report:5a9e0000-0000-4000-8000-0000000000b1:people.staff"] {
            XCTAssertNil(Decision.make(for: paper(key), tone: "bad", recommend: nil), "\(key): no phone signing")
            XCTAssertEqual(ToDoReview.action(for: paper(key)), .web, key)
            XCTAssertNotNil(OnTheWebsite.reason(for: Signatures.ToDo.websiteSource, key: key), key)
        }
        XCTAssertEqual(OnTheWebsite.reason(for: Signatures.ToDo.websiteSource, key: "payroll_cutover:PR-101"), OnTheWebsite.payroll)
        XCTAssertEqual(OnTheWebsite.reason(for: Signatures.ToDo.websiteSource, key: "reconciliation:BS-2"), OnTheWebsite.businessAndFinance)
        XCTAssertEqual(OnTheWebsite.reason(for: Signatures.ToDo.websiteSource, key: "state_report:x:y"), Signatures.ToDo.stateReport)
    }
}
