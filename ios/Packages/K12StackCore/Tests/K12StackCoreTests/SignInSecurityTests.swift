import XCTest
@testable import K12StackCore

/// A second sign-in step (Core 0288) and district backups (0289) as the phone reads them: check_sign_in's answer,
/// the sign-in service's factors and new app, the person's status, the district's rule, resets, the requests sent to
/// the sign-in service, and the backups screen.
final class SignInSecurityTests: XCTestCase {
    private func json(_ text: String) -> JSONValue { try! JSONValue.parse(Data(text.utf8)) }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Chicago")!
        return c
    }

    /// Monday, December 21, 2026, 10:00 AM in Sugar Land.
    private var now: Date { GameTickets.date("2026-12-21T16:00:00+00:00")! }

    private let factor = "34e770dd-9ff9-416c-87fa-43b31d7ef225"
    private let challenge = "4034ae6f-a8ce-4fb5-8ee5-69a5863a7c15"

    // MARK: check_sign_in

    func testTheSignInCheckSaysWhichScreen() {
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": true}"#)), .allowed)
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": true, "aal": "aal2"}"#)), .allowed)
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": false, "mfa": "verify", "reason": "Enter the code from your authenticator app."}"#)),
                       .verify("Enter the code from your authenticator app."))
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": false, "mfa": "enroll", "reason": "Set it up."}"#)), .enroll("Set it up."))
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": false, "reason": "Sign in with your district Google account."}"#)),
                       .refused("Sign in with your district Google account."))
        XCTAssertEqual(SignInCheck(json: json(#"{"allowed": false}"#)), .refused("This account cannot sign in here."))
        let soon = SignInCheck(json: json(#"{"allowed": true, "mfa": "soon", "enroll_by": "2027-01-04T06:00:00+00:00", "reason": "Set it up before January 4."}"#))
        XCTAssertEqual(soon, .soon(enrollBy: GameTickets.date("2027-01-04T06:00:00+00:00"), reason: "Set it up before January 4."))
        XCTAssertTrue(SignInCheck.verify("").owesSecondStep)
        XCTAssertTrue(SignInCheck.enroll("").owesSecondStep)
        XCTAssertFalse(soon.owesSecondStep, "a person in the window may wait")
        XCTAssertFalse(SignInCheck.refused("").owesSecondStep)
    }

    func testAStaffAccessThatEndedSaysSo() {
        let gone = json(#"{"allowed": false, "ended": true, "reason": "Your staff access ended December 18, 2026."}"#)
        XCTAssertEqual(SignInCheck(json: gone), .refused("Your staff access ended December 18, 2026."))
        let family = json(#"{"allowed": true, "staff_ended": "Your staff access ended December 18, 2026."}"#)
        XCTAssertEqual(SignInCheck(json: family), .allowed, "the same sign-in is a family's too, so it stays")
        XCTAssertEqual(SignInCheck.staffEnded(family), "Your staff access ended December 18, 2026.")
        XCTAssertNil(SignInCheck.staffEnded(json(#"{"allowed": true}"#)))
    }

    func testOnlyTheFreshCodeRefusalAsksForACodeAgain() {
        XCTAssertTrue(SignInSecurity.wantsFreshCode(json(#"{"allowed": false, "reason": "Enter a code from your authenticator app again first."}"#)))
        XCTAssertTrue(SignInSecurity.wantsFreshCode(json(#"{"allowed": false, "reason": "Enter a code from your authenticator app again, then turn it off."}"#)))
        XCTAssertFalse(SignInSecurity.wantsFreshCode(json(#"{"allowed": false, "reason": "Your role needs a second sign-in step, so it stays on."}"#)))
        XCTAssertFalse(SignInSecurity.wantsFreshCode(json(#"{"allowed": true, "reason": "Enter a code from your authenticator app again"}"#)))
        XCTAssertFalse(SignInSecurity.wantsFreshCode(json(#"{"allowed": false, "reason": "Enter a code from your authenticator app first."}"#)),
                       "mfa_verified's own refusal is not a fresh-code ask")
    }

    func testACodeIsSixDigits() {
        XCTAssertEqual(SignInSecurity.code("123456"), "123456")
        XCTAssertEqual(SignInSecurity.code(" 123 456 "), "123456")
        XCTAssertEqual(SignInSecurity.code("123-456"), "123456")
        XCTAssertNil(SignInSecurity.code("12345"))
        XCTAssertNil(SignInSecurity.code("1234567"))
        XCTAssertNil(SignInSecurity.code("12a456"))
        XCTAssertNil(SignInSecurity.code("١٢٣٤٥٦"), "only the digits 0 to 9")
    }

    // MARK: Factors and a new app

    func testOnlyVerifiedAppsCount() {
        let user = json(#"""
        {"id": "u1", "email": "pat@example.org", "factors": [
          {"id": "\#(factor)", "friendly_name": "iPhone 2026-12-21 10:00:00", "factor_type": "totp", "status": "verified", "created_at": "2026-12-21T16:00:00Z"},
          {"id": "11111111-2222-4333-8444-555555555555", "friendly_name": "", "factor_type": "totp", "status": "unverified", "created_at": "2026-12-21T16:05:00Z"},
          {"id": "66666666-2222-4333-8444-555555555555", "friendly_name": "Old phone", "factor_type": "phone", "status": "verified", "created_at": "2026-12-01T16:05:00Z"},
          {"id": "../../admin", "factor_type": "totp", "status": "verified"}]}
        """#)
        let all = MFAFactor.list(fromUser: user)
        XCTAssertEqual(all.count, 3, "an id that is not a factor id is dropped")
        XCTAssertEqual(all.first?.name, "Old phone", "oldest first")
        XCTAssertEqual(MFAFactor.verifiedApps(all).map(\.id), [factor])
        XCTAssertEqual(MFAFactor.unfinished(all).map(\.label), ["Authenticator app"])
        XCTAssertEqual(MFAFactor.list(fromUser: json(#"{"id": "u1"}"#)), [])
    }

    func testANewAppCarriesItsLinkAndSecret() throws {
        let made = try XCTUnwrap(MFAEnrollment(json: json(#"""
        {"id": "\#(factor)", "type": "totp", "totp": {"qr_code": "data:image/svg+xml;utf-8,<svg/>",
         "secret": "JBSWY3DPEHPK3PXPJBSW", "uri": "otpauth://totp/K12%20Stack:pat@example.org?secret=JBSWY3DPEHPK3PXPJBSW&issuer=K12%20Stack"}}
        """#)))
        XCTAssertEqual(made.id, factor)
        XCTAssertEqual(made.spacedSecret, "JBSW Y3DP EHPK 3PXP JBSW")
        XCTAssertEqual(made.link?.scheme, "otpauth")
        XCTAssertNil(MFAEnrollment(json: json(#"{"id": "\#(factor)", "totp": {"secret": "X", "uri": "https://evil.example/"}}"#)),
                     "only an otpauth link is handed to the phone")
        XCTAssertNil(MFAEnrollment(json: json(#"{"id": "not-an-id", "totp": {"secret": "X", "uri": "otpauth://totp/a?secret=X"}}"#)))
    }

    func testANewAppsNameIsUniqueToTheSecond() {
        XCTAssertEqual(SignInSecurity.factorName(now: now, calendar: calendar), "iPhone 2026-12-21 10:00:00")
    }

    // MARK: Requests to the sign-in service, as the person

    func testTheSignInServiceIsCalledAsThePerson() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        let user = requests.authUser(accessToken: "t1")
        XCTAssertEqual(user.url?.absoluteString, "https://db.example-district.org/auth/v1/user")
        XCTAssertEqual(user.httpMethod, "GET")
        XCTAssertEqual(user.value(forHTTPHeaderField: "Authorization"), "Bearer t1")
        XCTAssertEqual(user.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")

        let enroll = requests.mfaEnroll(name: "iPhone 2026-12-21 10:00:00", accessToken: "t1")
        XCTAssertEqual(enroll.url?.absoluteString, "https://db.example-district.org/auth/v1/factors")
        XCTAssertEqual(enroll.httpMethod, "POST")
        let body = try JSONValue.parse(try XCTUnwrap(enroll.httpBody))
        XCTAssertEqual(body["factor_type"]?.string, "totp")
        XCTAssertEqual(body["friendly_name"]?.string, "iPhone 2026-12-21 10:00:00")
        XCTAssertEqual(body["issuer"]?.string, "K12 Stack")

        let ask = try XCTUnwrap(requests.mfaChallenge(factor: factor, accessToken: "t1"))
        XCTAssertEqual(ask.url?.absoluteString, "https://db.example-district.org/auth/v1/factors/\(factor)/challenge")
        XCTAssertEqual(ask.httpMethod, "POST")

        let verify = try XCTUnwrap(requests.mfaVerify(factor: factor, challenge: challenge, code: "123 456", accessToken: "t1"))
        XCTAssertEqual(verify.url?.absoluteString, "https://db.example-district.org/auth/v1/factors/\(factor)/verify")
        let sent = try JSONValue.parse(try XCTUnwrap(verify.httpBody))
        XCTAssertEqual(sent, .object(["challenge_id": .string(challenge), "code": .string("123456")]))

        let remove = try XCTUnwrap(requests.mfaUnenroll(factor: factor, accessToken: "t1"))
        XCTAssertEqual(remove.url?.absoluteString, "https://db.example-district.org/auth/v1/factors/\(factor)")
        XCTAssertEqual(remove.httpMethod, "DELETE")
    }

    func testNothingButAFactorIdGoesInTheAddress() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        XCTAssertNil(requests.mfaChallenge(factor: "../user", accessToken: "t1"))
        XCTAssertNil(requests.mfaUnenroll(factor: "x/../../admin/users", accessToken: "t1"))
        XCTAssertNil(requests.mfaVerify(factor: factor, challenge: "abc", code: "123456", accessToken: "t1"))
        XCTAssertNil(requests.mfaVerify(factor: factor, challenge: challenge, code: "12345", accessToken: "t1"), "a short code is never sent")
    }

    func testTheVerifyAnswerIsANewSession() throws {
        let reply = json(#"{"access_token": "aal2-token", "token_type": "bearer", "expires_in": 3600, "expires_at": 1798300000, "refresh_token": "r2", "user": {"email": "pat@example.org"}}"#)
        let session = try XCTUnwrap(SessionTokens(tokenReply: reply))
        XCTAssertEqual(session.accessToken, "aal2-token")
        XCTAssertEqual(session.refreshToken, "r2")
        XCTAssertEqual(session.email, "pat@example.org")
        XCTAssertFalse(session.isAnonymous)
    }

    func testRunNowIsOneRouteOfTheBackupService() throws {
        let requests = ServerRequests(address: try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test"))
        let run = requests.function(.districtBackup, route: BackupOverview.runNowRoute, body: .object([:]), accessToken: "t1")
        XCTAssertEqual(run.url?.absoluteString, "https://db.example-district.org/functions/v1/district-backup?do=request")
        XCTAssertEqual(run.httpMethod, "POST")
        // A route that is not plain words is left off, and the service then refuses it.
        let odd = requests.function(.districtBackup, route: "request&do=download", body: .object([:]), accessToken: "t1")
        XCTAssertEqual(odd.url?.absoluteString, "https://db.example-district.org/functions/v1/district-backup")
        let plain = requests.function(.woHelp, body: .object([:]), accessToken: "t1")
        XCTAssertEqual(plain.url?.absoluteString, "https://db.example-district.org/functions/v1/wo-help")
    }

    // MARK: The person's status and the district's rule

    func testTheStatusSaysWhereThePersonStands() {
        let required = MFAStatus(json: json(#"""
        {"staff": true, "aal": "aal1", "turned_on": false, "required": true, "groups": ["admin", "all"],
         "district_requires": ["admin", "finance"], "enroll_by": "2027-01-04T06:00:00+00:00", "fresh": false, "fresh_minutes": 15,
         "can_turn_off": false, "last_verified_at": null}
        """#))
        XCTAssertTrue(required.staff)
        XCTAssertEqual(required.groups, ["admin", "all"])
        XCTAssertEqual(required.summary(now: now, calendar: calendar), "Off. Your role needs it by Jan 4, 2027.")
        let on = MFAStatus(json: json(#"{"staff": true, "aal": "aal2", "turned_on": true, "required": false, "can_turn_off": true, "fresh": true, "fresh_minutes": 20}"#))
        XCTAssertEqual(on.summary(now: now, calendar: calendar), "On.")
        XCTAssertTrue(on.canTurnOff)
        XCTAssertEqual(on.freshMinutes, 20)
        XCTAssertEqual(MFAStatus(json: json(#"{"staff": false, "aal": "aal1"}"#)).summary(now: now, calendar: calendar), "Off.")
    }

    func testTheRuleIsReadOnlyForAdministrators() {
        let rules = MFARules(json: json(#"""
        {"require_groups": ["admin", "finance"], "enroll_by": null, "fresh_minutes": 15, "turned_on": 4, "must_but_not_on": 2,
         "groups": [{"id": "admin", "label": "Administrators", "help": "Always required.", "locked": true},
                    {"id": "finance", "label": "Finance", "help": "Purchasing."},
                    {"id": "hr", "label": "Human Resources", "help": ""}]}
        """#))
        XCTAssertTrue(rules.allowed)
        XCTAssertEqual(rules.requiredLabels, ["Administrators", "Finance"])
        XCTAssertNil(rules.enrollBy)
        XCTAssertEqual(rules.turnedOn, 4)
        XCTAssertEqual(rules.mustButNotOn, 2)
        let refused = MFARules(json: json(#"{"allowed": false, "reason": "Only administrators see the sign-in rules."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertEqual(refused.reason, "Only administrators see the sign-in rules.")
    }

    // MARK: Resets

    private let resets = #"""
    [{"id": "r2", "person": "Lee Park", "person_id": "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", "reason": "Phone lost on a field trip.",
      "checked_how": "video_call", "requested_by": "Ana Ruiz", "requested_at": "2026-12-21T15:00:00+00:00", "status": "requested",
      "decided_by": null, "mine": false, "can_decide": true},
     {"id": "r1", "person": "Sam Cole", "person_id": "11111111-bbbb-4ccc-8ddd-eeeeeeeeeeee", "reason": "New phone, old one wiped.",
      "checked_how": "in_person", "requested_by": "You", "requested_at": "2026-12-10T15:00:00+00:00", "status": "declined",
      "decided_by": "Ana Ruiz", "decided_at": "2026-12-10T16:00:00+00:00", "mine": true, "can_decide": false}]
    """#

    func testResetsAreSplitIntoWaitingAndEarlier() {
        let list = MFAResetList(json: json(resets))
        XCTAssertEqual(list.waiting.map(\.id), ["r2"])
        XCTAssertEqual(list.earlier.map(\.id), ["r1"])
        XCTAssertEqual(list.waiting[0].statusWords, "Waiting for your decision")
        XCTAssertEqual(list.waiting[0].checkedWords, "On a video call")
        XCTAssertEqual(list.earlier[0].statusWords, "Declined by Ana Ruiz")
        XCTAssertEqual(list.people.map(\.name), ["Lee Park", "Sam Cole"], "the people of earlier resets can be asked for again")
        XCTAssertEqual(MFAResetList(json: json("[]")).items, [])
        // A server that answers an object with people reads too.
        let withPeople = MFAResetList(json: json(#"{"items": [], "people": [{"id": "22222222-bbbb-4ccc-8ddd-eeeeeeeeeeee", "name": "Kim Diaz"}, {"id": "bad", "name": "X"}]}"#))
        XCTAssertEqual(withPeople.people.map(\.name), ["Kim Diaz"])
    }

    func testAResetSendsOnlyWhatTheServerTakes() {
        XCTAssertEqual(MFAResetList.requestArgs(person: "p1", reason: "  Phone lost.  ", checkedHow: "call_back"),
                       .object(["p_person": .string("p1"), "p_reason": .string("Phone lost."), "p_checked_how": .string("call_back")]))
        XCTAssertEqual(MFAResetList.decideArgs(reset: "r2", approve: false), .object(["p_reset": .string("r2"), "p_approve": .bool(false)]))
        XCTAssertEqual(MFAResetList.checkedChoices.map(\.id), ["in_person", "video_call", "call_back"])
        XCTAssertFalse(MFAResetList.reasonIsLongEnough("lost"))
        XCTAssertTrue(MFAResetList.reasonIsLongEnough("Phone lost on a trip."))
    }

    // MARK: Backups

    private let overview = #"""
    {"allowed": true, "role": "it_director", "can": {"set_up": true, "approve": true, "download": true, "run": true}, "fresh": false,
     "settings": {"schedule": "weekly", "run_hour_utc": 8, "keep_count": 8},
     "destinations": [
       {"id": "d1", "kind": "backup_computer", "label": "Library server, USB drive", "state": "ok", "automatic": false, "keep_count": 10,
        "last_copy_at": "2026-12-21T16:00:00+00:00", "last_error": null},
       {"id": "d2", "kind": "onedrive", "label": "District OneDrive", "state": "failing", "automatic": true, "keep_count": 12,
        "last_copy_at": "2026-12-20T08:05:00+00:00", "last_error": "The OneDrive sign-in has expired or was turned off. Sign in again in Core › Backups."},
       {"id": "d3", "kind": "s3", "label": "District NAS", "state": "needs_approval", "automatic": true, "keep_count": 8}],
     "not_included": ["Passwords, authenticator apps and other sign-in secrets.", ""],
     "keys": [{"id": "k1", "label": "IT safe", "approved_by": "Lee Park"}, {"id": "k2", "label": "Offsite", "approved_by": null}],
     "ready_to_run": true,
     "backups": [
       {"id": "b2", "kind": "on_demand", "status": "ready", "requested_at": "2026-12-21T15:00:00+00:00", "requested_by": "Ana Ruiz",
        "finished_at": "2026-12-21T15:04:00+00:00", "tables": 412, "rows": 1204331, "bytes": 38200000, "copied_at": "2026-12-21T15:05:00+00:00",
        "copy_error": "District OneDrive: The OneDrive sign-in has expired", "error": null, "downloads": 1, "copies_ok": 1, "copies_failed": 1},
       {"id": "b1", "kind": "scheduled", "status": "failed", "requested_at": "2026-12-20T08:00:00+00:00", "error": "No approved backup key."}],
     "events": []}
    """#

    func testTheBackupsScreenReadsTheOverview() {
        let o = BackupOverview(json: json(overview))
        XCTAssertTrue(o.allowed)
        XCTAssertNil(o.runBlocked)
        XCTAssertFalse(o.running)
        XCTAssertEqual(o.lastReady?.id, "b2")
        XCTAssertEqual(o.scheduleWords(now: now, calendar: calendar), "Weekly, Sundays at 2:00 AM", "8:00 UTC is 2 AM in Sugar Land in winter")
        XCTAssertEqual(o.copyWords, "1 place working, 1 with a failed copy, 1 not ready yet.")
        XCTAssertEqual(o.places.map(\.kindWords), ["Backup computer (USB drive or network folder)", "OneDrive", "S3-compatible storage"])
        XCTAssertEqual(o.places[0].howWords, "Fetched by the backup computer when it is on")
        XCTAssertEqual(o.places[1].howWords, "Automatic after each backup")
        XCTAssertEqual(o.places.map(\.tone), ["ok", "bad", "warn"])
        XCTAssertEqual(o.places[2].stateWords, "Waiting for a second person")
        XCTAssertEqual(o.notIncluded, ["Passwords, authenticator apps and other sign-in secrets."], "empty lines are dropped")
        XCTAssertEqual(o.keepWords, "8 copies kept on the server")
        XCTAssertEqual(o.keyWords, "1 backup key approved, 1 waiting for a second person")
        XCTAssertEqual(o.runs[0].sizeWords, "412 tables, 1,204,331 rows, 38 MB")
        XCTAssertEqual(o.runs[0].kindWords, "Run by Ana Ruiz")
        XCTAssertEqual(o.runs[0].copyWords, "Sent to 1 place, 1 copy failed: District OneDrive: The OneDrive sign-in has expired")
        XCTAssertEqual(o.runs[1].statusWords, "Failed")
        XCTAssertEqual(o.runs[1].sizeWords, "")
        XCTAssertEqual(o.runs[1].error, "No approved backup key.")
    }

    func testRunNowSaysWhyItCant() {
        var o = BackupOverview(json: json(overview))
        o.readyToRun = false
        XCTAssertEqual(o.runBlocked, "Add a backup key on the website and have a second person approve it first.")
        let busy = BackupOverview(json: json(#"{"allowed": true, "can": {"run": true}, "ready_to_run": true, "backups": [{"id": "b3", "status": "running"}]}"#))
        XCTAssertEqual(busy.runBlocked, "A backup is already on its way.")
        let refused = BackupOverview(json: json(#"{"allowed": false, "reason": "Only the System Architect, the Superintendent, the CTO and the Director of IT see backups."}"#))
        XCTAssertFalse(refused.allowed)
        XCTAssertNotNil(refused.reason)
        XCTAssertEqual(BackupOverview(json: json(#"{"allowed": true, "settings": {"schedule": "daily", "run_hour_utc": 8}}"#)).scheduleWords(now: now, calendar: calendar),
                       "Daily at 2:00 AM")
        XCTAssertEqual(BackupOverview(json: json(#"{"allowed": true, "settings": {}}"#)).copyWords,
                       "No places set up yet. A backup keeper downloads each copy from the website.")
    }

    func testSizesReadLikeTheFilesApp() {
        XCTAssertEqual(BackupOverview.bytesWords(512), "512 bytes")
        XCTAssertEqual(BackupOverview.bytesWords(1_500), "1.5 KB")
        XCTAssertEqual(BackupOverview.bytesWords(38_200_000), "38 MB")
        XCTAssertEqual(BackupOverview.bytesWords(2_400_000_000), "2.4 GB")
    }
}
