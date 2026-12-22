import XCTest
@testable import K12StackCore

final class ServerTests: XCTestCase {
    private func address() throws -> ServerAddress {
        try ServerAddress(url: "https://db.example-district.org/", key: "sb_publishable_test", web: "https://stack.example-district.org")
    }

    // MARK: Where the server is

    func testAnAddressIsCleanedAndMustBeHTTPS() throws {
        let address = try address()
        XCTAssertEqual(address.url.absoluteString, "https://db.example-district.org")
        XCTAssertEqual(address.web?.absoluteString, "https://stack.example-district.org")
        XCTAssertThrowsError(try ServerAddress(url: "http://db.example-district.org", key: "sb_publishable_test")) { error in
            XCTAssertEqual(error as? ServerAddress.Problem, .notHTTPS)
        }
        XCTAssertThrowsError(try ServerAddress(url: "not an address", key: "sb_publishable_test"))
        XCTAssertThrowsError(try ServerAddress(url: "https://db.example-district.org", key: "  ")) { error in
            XCTAssertEqual(error as? ServerAddress.Problem, .missingKey)
        }
    }

    func testAServiceEndingCopiedFromTheDashboardIsDropped() throws {
        for typed in ["https://db.example-district.org/rest/v1", "https://db.example-district.org/rest/v1/",
                      "https://db.example-district.org/auth/v1", "https://db.example-district.org/REST/V1/"] {
            let address = try ServerAddress(url: typed, key: "sb_publishable_test")
            XCTAssertEqual(address.url.absoluteString, "https://db.example-district.org", typed)
        }
        // A district that runs K12 Stack under a path keeps that path.
        let nested = try ServerAddress(url: "https://example-district.org/k12/rest/v1", key: "sb_publishable_test")
        XCTAssertEqual(nested.url.absoluteString, "https://example-district.org/k12")
        XCTAssertEqual(ServerRequests(address: nested).authSettings().url?.absoluteString,
                       "https://example-district.org/k12/auth/v1/settings")
    }

    func testASecretKeyIsRefused() {
        XCTAssertThrowsError(try ServerAddress(url: "https://db.example-district.org", key: "sb_secret_abc")) { error in
            XCTAssertEqual(error as? ServerAddress.Problem, .secretKey)
        }
        // An old-style key whose middle part says role service_role. The parts are made up and sign nothing.
        let payload = PKCE.base64URL(Data(#"{"role":"service_role"}"#.utf8))
        XCTAssertThrowsError(try ServerAddress(url: "https://db.example-district.org", key: "aaa.\(payload).bbb")) { error in
            XCTAssertEqual(error as? ServerAddress.Problem, .secretKey)
        }
        let anon = PKCE.base64URL(Data(#"{"role":"anon"}"#.utf8))
        XCTAssertNoThrow(try ServerAddress(url: "https://db.example-district.org", key: "aaa.\(anon).bbb"))
    }

    func testASetupLinkCarriesTheAddress() throws {
        var parts = URLComponents()
        parts.scheme = "k12stack"
        parts.host = "setup"
        parts.queryItems = [
            URLQueryItem(name: "url", value: "https://db.example-district.org"),
            URLQueryItem(name: "key", value: "sb_publishable_test"),
            URLQueryItem(name: "web", value: "https://stack.example-district.org"),
        ]
        let link = try XCTUnwrap(parts.url)
        XCTAssertEqual(ServerAddress(setupLink: link), try address())
        XCTAssertNil(ServerAddress(setupLink: try XCTUnwrap(URL(string: "k12stack://auth-callback?code=abc"))))
        XCTAssertNil(ServerAddress(setupLink: try XCTUnwrap(URL(string: "https://setup?url=https://x.example&key=k"))))
        XCTAssertNil(ServerAddress(setupLink: try XCTUnwrap(URL(string: "k12stack://setup?url=https://x.example&key=sb_secret_abc"))))
    }

    func testAPathInsideK12StackOpensOnTheDistrictsWebAddress() throws {
        let address = try address()
        XCTAssertEqual(address.webLink("#/business_office/inventory")?.absoluteString, "https://stack.example-district.org/#/business_office/inventory")
        XCTAssertNil(address.webLink("https://elsewhere.example/"), "only a path inside K12 Stack is opened")
        XCTAssertNil(address.webLink(nil))
        XCTAssertNil(try ServerAddress(url: "https://db.example-district.org", key: "sb_publishable_test").webLink("#/hr"))
    }

    // MARK: What the app may call

    func testTheAppCallsOnlyTheseFunctions() {
        XCTAssertEqual(Set(ServerCall.allCases.map(\.rawValue)), [
            "whoami", "check_sign_in", "switch_hat", "demo_people", "start_demo", "end_demo",
            "my_work", "my_work_review", "my_measures", "my_processes", "process_step", "my_answers", "answer_step",
            "my_work_orders", "work_order_card", "update_work_order", "issue_part", "my_campuses", "set_campus_address", "asset_by_code", "create_work_order",
            "approve_absence", "deny_absence", "approve_requisition", "decide_requisition", "approve_invoice", "ai_check",
            "my_mileage", "log_tracked_mileage", "submit_expense_report", "decide_expense_report",
            "my_location_sharing", "share_location_with_supervisors", "share_my_location", "clear_my_location", "staff_map",
            "ai_district_key_status", "ai_district_key_save", "ai_district_key_remove",
            "ai_my_key_status", "ai_my_key_save", "ai_my_key_remove",
            "work_order_photo_path", "add_work_order_photo", "work_order_photos",
            "arrival_notices", "set_arrival_notices", "work_order_arrived",
            "certify_pay_app", "approve_pay_app", "return_pay_app", "nudge_step",
            "document_upload_path", "pay_app_form", "submit_pay_app_upload",
            "invoice_upload_form", "upload_invoice", "enter_inbox_invoice", "return_inbox_invoice", "quote_upload_form",
            "release_key_status", "register_release_key", "remove_release_key", "release_challenge",
            "tr_my_bus", "tr_submit_inspection", "tr_decide_trip",
            "tr_trip", "tr_assign_trip", "tr_incident", "tr_file_referral", "tr_close_incident",
            "elevate_my", "elevate_evaluation", "elevate_observation", "elevate_goal_save", "elevate_conference_save", "elevate_observation_save", "elevate_observation_share", "elevate_rate", "elevate_summative_share", "elevate_respond", "elevate_second_request", "elevate_acknowledge",
            "my_it_tickets", "it_ticket_card", "update_it_ticket", "start_it_timer", "stop_it_timer", "log_it_time", "use_it_supply",
            "requisition_coding_card", "code_requisition", "invoice_exception_card", "resolve_invoice", "decide_budget_transfer", "post_journal_entry", "create_payment_run",
            "pf_decide_plan", "pf_complete_action", "planning_review_form", "pf_save_review", "fp_review", "federal_requirement_card", "fp_attach_upload", "fp_attach_evidence", "fp_submit", "save_directive", "save_priority",
            "my_app_areas", "payroll_app", "payroll_run_app", "payroll_setup_app", "payroll_person_app", "approval_challenge",
            "cleanliness_scorecard", "cleanliness_walks", "record_cleanliness_inspection",
            "ss_today", "ss_door_walk", "ss_record_inspection", "ss_deficiencies", "ss_mark_fixed", "ss_recheck_deficiency", "ss_report_options", "ss_report_deficiency",
            "my_stack_settings", "set_setting", "my_import_kinds", "import_rows",
            "signature_envelopes", "signature_envelope", "signature_remind", "signature_void", "signature_sign_link",
            "public_signature_open", "public_signature_send_code", "public_signature_prove", "public_signature_consent",
            "public_signature_submit", "public_signature_decline",
            "ss_campuses", "ss_save_campus_profile", "ss_counsel", "ss_grants", "ss_grant", "ss_revoke_grant", "ss_grant_people",
            "ticket_events_list", "ticket_event", "ticket_event_save", "ticket_issue", "ticket_void", "ticket_scan",
            "tr_my_run_stops", "tr_run_riders",
        ])
    }

    func testAServerFunctionIsCalledAsTheSignedInPerson() throws {
        let requests = ServerRequests(address: try address())
        let request = requests.rpc(.answer_step, args: json(#"{"p_key": "procurement.stock", "p_op": "answer", "p_args": {"facts": {}}}"#), accessToken: "token-1")
        XCTAssertEqual(request.url?.absoluteString, "https://db.example-district.org/rest/v1/rpc/answer_step")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer token-1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try JSONValue.parse(try XCTUnwrap(request.httpBody))
        XCTAssertEqual(body["p_key"]?.string, "procurement.stock")
        XCTAssertEqual(body["p_args"], json(#"{"facts": {}}"#))
    }

    func testAFunctionWithNoArgumentsSendsAnEmptyObject() throws {
        let request = ServerRequests(address: try address()).rpc(.whoami, args: .null, accessToken: "t")
        XCTAssertEqual(String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self), "{}")
    }

    func testThePhoneReadsNoTable() throws {
        // The demo list was the one table read; it is now the demo_people function, so every request is a function call.
        let request = ServerRequests(address: try address()).rpc(.demo_people, args: .null, accessToken: "t")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/rest/v1/rpc/demo_people")
    }

    // MARK: Sign-in

    func testTheSignInPageAsksForACodeNotAToken() throws {
        let requests = ServerRequests(address: try address())
        let url = requests.authorizeURL(provider: "google", codeChallenge: "challenge-1")
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        XCTAssertEqual(url.path, "/auth/v1/authorize")
        XCTAssertEqual(value("provider"), "google")
        XCTAssertEqual(value("redirect_to"), "k12stack://auth-callback")
        XCTAssertEqual(value("code_challenge"), "challenge-1")
        XCTAssertEqual(value("code_challenge_method"), "s256")
        XCTAssertNil(value("scopes"))
        let microsoft = requests.authorizeURL(provider: "azure", codeChallenge: "c")
        XCTAssertTrue(microsoft.absoluteString.contains("scopes=email"))
    }

    func testTheCodeIsReadFromTheCallback() throws {
        let requests = ServerRequests(address: try address())
        XCTAssertEqual(try requests.authorizationCode(from: try XCTUnwrap(URL(string: "k12stack://auth-callback?code=abc123"))), "abc123")
        XCTAssertThrowsError(try requests.authorizationCode(from: try XCTUnwrap(URL(string: "k12stack://auth-callback?error=access_denied&error_description=You+cancelled")))) { error in
            XCTAssertEqual((error as? ServerError)?.message, "You cancelled")
        }
        XCTAssertThrowsError(try requests.authorizationCode(from: try XCTUnwrap(URL(string: "https://evil.example/auth-callback?code=abc123"))))
        XCTAssertThrowsError(try requests.authorizationCode(from: try XCTUnwrap(URL(string: "k12stack://auth-callback"))))
    }

    func testTheCodeIsTradedWithItsVerifier() throws {
        let request = ServerRequests(address: try address()).pkceToken(code: "abc123", verifier: "verifier-1")
        XCTAssertEqual(request.url?.absoluteString, "https://db.example-district.org/auth/v1/token?grant_type=pkce")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let body = try JSONValue.parse(try XCTUnwrap(request.httpBody))
        XCTAssertEqual(body, json(#"{"auth_code": "abc123", "code_verifier": "verifier-1"}"#))
    }

    func testASessionIsReadFromTheTokenAnswer() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let session = SessionTokens(tokenReply: json(#"{"access_token": "a", "refresh_token": "r", "expires_in": 3600, "user": {"is_anonymous": true, "email": ""}}"#), now: now)
        XCTAssertEqual(session?.accessToken, "a")
        XCTAssertEqual(session?.refreshToken, "r")
        XCTAssertEqual(session?.isAnonymous, true)
        XCTAssertNil(session?.email)
        XCTAssertEqual(session?.needsRefresh(now: now), false)
        XCTAssertEqual(session?.needsRefresh(now: now.addingTimeInterval(3550)), true)
        XCTAssertNil(SessionTokens(tokenReply: json(#"{"error": "invalid_grant"}"#)))
    }

    func testAnErrorBodyBecomesAPlainMessage() {
        let missing = ServerError.from(status: 404, body: Data(#"{"code": "PGRST202", "message": "Could not find the function public.my_answers"}"#.utf8))
        XCTAssertTrue(missing.isMissingFunction)
        let auth = ServerError.from(status: 400, body: Data(#"{"error": "invalid_grant", "error_description": "Invalid Refresh Token"}"#.utf8))
        XCTAssertEqual(auth.message, "Invalid Refresh Token")
        XCTAssertFalse(auth.isMissingFunction)
        // A bare server error is shown in plain words, not as a status number.
        XCTAssertEqual(ServerError.from(status: 500, body: Data()).message,
                       "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team.")
        XCTAssertEqual(ServerError.signedOut.message, "Open K12 Stack and sign in first.")
    }

    func testVerifierEncodingHasNoPaddingOrSlashes() {
        XCTAssertEqual(PKCE.verifier(fromRandomBytes: [0xfb, 0xff, 0xfe]), "-__-")
        XCTAssertEqual(PKCE.base64URL(Data([0x00])), "AA")
    }
}
