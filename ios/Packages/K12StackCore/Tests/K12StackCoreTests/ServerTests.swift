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
            // Upkeep steps, schedules and procedures (0820), checklists (0821) and one asset (0822)
            "put_work_order_steps", "set_work_order_step", "save_asset_schedule", "end_asset_schedule", "save_work_procedure", "set_work_procedure_use",
            "save_inspection_checklist", "set_inspection_checklist_use", "save_inspection_point", "set_inspection_point_use",
            "change_asset", "retire_asset", "return_asset",
            // District tests (0680): written once by the curriculum office, given to every class
            "create_district_test", "save_district_test_days", "change_district_test_places", "give_district_test",
            "take_back_district_test", "release_district_results", "put_away_district_test", "set_district_test_category",
            // Master courses (0681)
            "create_master_course", "add_master_followers", "follow_master_course", "stop_following", "send_master_changes", "take_district_version", "put_away_master_course",
            // Outside tools, live class, videos and checks (0694, 0695)
            "place_lti_pick", "lti_begin_pick", "ask_for_tool", "answer_tool_request", "approve_lti_tool", "stop_lti_tool", "set_lti_tool_status", "set_lti_tool_more",
            "save_lti_tool", "set_lms_connection", "request_lti_deletion", "save_class_meeting", "stop_class_meeting", "join_class_meeting", "mark_video_captions", "set_outside_check",
            // A parent's or a student's own screens and steps, and the staff side of them (0550 to 0553). No step pays with a card.
            "family_app", "family_screen", "family_news", "link_family_account", "student_app", "student_screen", "link_student_account",
            "write_to_teacher", "write_to_family", "write_to_a_family", "pause_family_thread", "start_family_payment", "finish_practice_payment",
            "report_absence", "acknowledge_progress_notice", "send_family_form", "ask_transfer", "withdraw_transfer", "send_registration",
            "invite_family", "cancel_family_invitation", "change_family_access", "request_material_review",
            "my_work_detail", "save_draft", "submit_work", "unsubmit_work", "submit_work_later", "my_work_to_take", "grading_to_take", "grade_work_later", "add_work_comment_later", "save_class_notices", "teacher_draft_ready", "my_quiz", "start_quiz", "save_quiz_answers", "hand_in_quiz",
            "add_student_charge", "close_student_charge", "lunch_below_zero_file", "save_school_event", "cancel_school_event",
            "whoami", "check_sign_in", "switch_hat", "demo_people", "start_demo", "end_demo", "demo_state", "start_demo_over",
            "my_work", "my_work_review", "my_measures", "my_measure", "save_my_measures", "goals_board", "save_goal", "save_measure_target", "my_thanks", "send_thanks", "my_processes", "process_step", "my_answers", "answer_step",
            "my_work_orders", "work_order_card", "update_work_order", "issue_part", "my_campuses", "set_campus_address", "asset_by_code", "create_work_order",
            "approve_absence", "deny_absence", "approve_requisition", "decide_requisition", "approve_invoice", "ai_check",
            "my_mileage", "log_tracked_mileage", "submit_expense_report", "decide_expense_report",
            "my_location_sharing", "share_location_with_supervisors", "share_my_location", "clear_my_location", "staff_map",
            "ai_district_key_status", "ai_district_key_save", "ai_district_key_remove",
            "ai_my_key_status", "ai_my_key_save", "ai_my_key_remove",
            "work_order_photo_path", "add_work_order_photo", "work_order_photos",
            "it_ticket_photo_path", "add_it_ticket_photo", "it_ticket_photos",
            "hand_out_loaner", "take_back_loaner", "open_repair_ticket", "save_ticket_rule", "remove_ticket_rule",
            "set_work_order_crew", "join_work_orders", "update_many_work_orders",
            "arrival_notices", "set_arrival_notices", "work_order_arrived",
            "certify_pay_app", "approve_pay_app", "return_pay_app", "nudge_step",
            "document_upload_path", "pay_app_form", "submit_pay_app_upload",
            "invoice_upload_form", "upload_invoice", "enter_inbox_invoice", "return_inbox_invoice", "quote_upload_form",
            "release_key_status", "register_release_key", "remove_release_key", "release_challenge",
            "tr_my_bus", "tr_my_run_needs", "tr_submit_inspection", "tr_decide_trip",
            "tr_trip", "tr_assign_trip", "tr_incident", "tr_file_referral", "tr_close_incident",
            "elevate_my", "elevate_evaluation", "elevate_observation", "elevate_goal_save", "elevate_conference_save", "elevate_observation_save", "elevate_walk_kit", "elevate_walk_save", "elevate_visit_file_path", "elevate_visit_file_add", "elevate_visit_file_remove", "elevate_walk_form_save", "elevate_walk_question_save", "elevate_walk_question_move", "elevate_walk_question_remove", "elevate_walk_form_status", "elevate_observation_share", "elevate_rate", "elevate_summative_share", "elevate_respond", "elevate_second_request", "elevate_acknowledge",
            "my_it_tickets", "it_ticket_card", "update_it_ticket", "start_it_timer", "stop_it_timer", "log_it_time", "use_it_supply",
            "requisition_coding_card", "code_requisition", "invoice_exception_card", "resolve_invoice", "decide_budget_transfer", "post_journal_entry", "create_payment_run",
            "pf_decide_plan", "pf_complete_action", "planning_review_form", "pf_save_review", "pf_add_review_upload", "pf_remove_review_file", "fp_review", "federal_requirement_card", "fp_attach_upload", "fp_attach_evidence", "fp_submit", "save_directive", "save_priority",
            "my_app_areas", "payroll_app", "payroll_run_app", "payroll_setup_app", "payroll_person_app", "approval_challenge",
            "cleanliness_scorecard", "cleanliness_walks", "record_cleanliness_inspection",
            "ss_today", "ss_door_walk", "ss_record_inspection", "ss_deficiencies", "ss_mark_fixed", "ss_recheck_deficiency", "ss_report_options", "ss_report_deficiency",
            "my_stack_settings", "set_setting", "my_import_kinds", "import_rows", "start_load", "add_load_rows", "stop_load", "my_loads", "load_problems",
            "setup_board", "save_setup_task", "open_stack", "add_stacks", "turn_off_stack", "start_practice", "name_cfo", "set_setup_choice",
            "use_practice", "load_sample", "made_up_papers", "made_up_rows", "setup_hint", "match_file", "known_headers", "save_match", "setup_import", "recent_loads",
            "undo_load", "my_exports", "export_list", "export_history", "hand_over_list", "mark_handed",
            "answer_hand_over", "take_in_hand_overs", "api_screen", "set_api", "set_api_stack", "set_api_person",
            "make_api_key", "answer_api_key", "cancel_api_key", "allow_api_private", "stop_api_private",
            "api_key_calls", "enter_class_grades", "enter_period_grade", "save_course", "grade_posting", "save_supply", "onboarding_checklist",
            "save_onboarding_step",
            "signature_envelopes", "signature_envelope", "signature_remind", "signature_void", "signature_sign_link",
            "signature_templates", "signature_from_template", "signature_groups", "signature_batch_start", "signature_batch", "signature_batch_stop", "signature_fix_recipient",
            "public_signature_open", "public_signature_send_code", "public_signature_prove", "public_signature_consent",
            "public_signature_decline", "signature_challenge",
            "ss_campuses", "ss_save_campus_profile", "ss_counsel", "ss_grants", "ss_grant", "ss_revoke_grant", "ss_grant_people",
            "ticket_events_list", "ticket_event", "ticket_event_save", "ticket_issue", "ticket_void", "ticket_scan",
            "tr_my_run_stops", "tr_run_riders",
            "work_order_job", "plan_work_order", "reply_work_order", "reopen_work_order", "log_work_order_labor", "remove_work_order_labor",
            "set_person_trade", "send_work_to_vendor", "close_vendor_job", "match_vendor_invoice", "my_requests", "my_request_tracker", "work_orders_list",
            "save_work_order_view", "delete_work_order_view", "stock_app", "save_stock_place", "move_parts", "record_stock_count",
            "decide_stock_count", "building_registers", "save_asbestos_place", "save_asbestos_plan", "record_asbestos_check", "save_building_person",
            "plan_pest_treatment", "pest_sign_given", "close_pest_treatment", "record_building_notice",
            "wo_app_overview", "wo_app_assets", "wo_app_inspections", "wo_app_campus_health", "wo_app_parts", "save_asset",
            "record_inspection", "rentals_app_overview", "rentals_app_requests", "rentals_app_calendar", "rentals_app_payments", "rentals_app_organizations",
            "rentals_app_venues", "rentals_app_blackouts", "rentals_app_book", "rentals_app_my_bookings", "approve_reservation", "deny_reservation",
            "waive_rental_fee", "record_rental_payment", "verify_rental_org", "save_venue", "save_blackout", "change_blackout", "remove_blackout", "rental_quote",
            "request_reservation", "cancel_reservation", "capital_app_overview", "capital_app_projects", "capital_app_project", "capital_app_change_orders",
            "capital_app_pay_apps", "capital_app_rfis", "capital_app_board_report", "capital_app_funding", "save_capital_project", "save_rfi",
            "answer_rfi", "save_submittal", "review_submittal", "energy_command_center", "run_energy_detectors", "work_energy_exception",
            "meter_profile", "energy_equipment_overview", "point_history", "save_equipment", "map_energy_point", "save_energy_connection",
            "revoke_energy_gateway", "energy_accounts_overview", "save_utility_provider", "save_energy_site", "save_utility_account", "save_meter",
            "energy_bills_overview", "reject_bill_intake", "energy_app_bill_upload", "energy_budget_overview", "save_energy_budget", "set_site_weather_station",
            "tr_overview", "tr_riders", "tr_sync_riders", "tr_eligibility_check", "tr_record_eligibility", "tr_confirm_eligibility",
            "tr_assign_rider", "tr_end_assignment", "tr_clear_review", "tr_rider_reveal", "tr_set_home_point", "tr_routes",
            "tr_run", "tr_save_route", "tr_save_run", "tr_save_stop", "tr_save_tier", "tr_set_run_stops",
            "tr_map", "tr_move_stop", "tr_undo", "tr_hazards", "tr_save_hazard_policy", "tr_confirm_hazard_policy",
            "tr_end_hazard_policy", "tr_save_hazard_area", "tr_retire_hazard_area", "tr_set_campus_point", "tr_live", "tr_drivers",
            "tr_save_driver", "tr_coverage", "tr_cover_route", "tr_fleet", "tr_save_vehicle", "tr_save_depot",
            "tr_save_inspection_item", "tr_record_reading", "tr_trips", "tr_trip_rates", "tr_save_trip_rate", "tr_request_trip",
            "tr_cancel_trip", "tr_complete_trip", "tr_special", "tr_drills", "tr_need_reveal", "tr_record_need",
            "tr_end_need", "tr_set_run_aide", "tr_record_drill", "tr_incidents", "tr_report_incident", "tr_record_collision",
            "tr_collision_report", "tr_rules_overview", "record_notice", "acknowledge_record_notice", "ss_calendar", "ss_drills",
            "ss_exercises", "ss_plans", "ss_site_plans", "ss_committee", "ss_audits", "ss_findings",
            "ss_people", "ss_equipment", "ss_teams", "ss_threat_log", "ss_events", "ss_incidents",
            "ss_notice_templates", "ss_reunification", "ss_report_list", "ss_report", "ss_public_sheet", "ss_evidence",
            "ss_rules", "ss_app_people", "ss_build_calendar", "ss_complete_item", "ss_set_item", "ss_plan_drill",
            "ss_log_drill", "ss_cancel_drill", "ss_void_drill", "ss_close_followup", "ss_save_exercise", "ss_review_plan",
            "ss_save_plan", "ss_save_plan_request", "ss_save_site_plan", "ss_share_site_plan", "ss_save_space_review", "ss_save_meeting",
            "ss_close_meeting", "ss_approve_minutes", "ss_set_committee", "ss_finding_step", "ss_save_action", "ss_finish_action",
            "ss_close_finding", "ss_save_audit", "ss_add_finding", "ss_save_coverage", "ss_save_training_count", "ss_log_people",
            "ss_test_equipment", "ss_save_equipment", "ss_save_team_member", "ss_end_team_member", "ss_save_team", "ss_open_threat_entry",
            "ss_threat_step", "ss_close_threat_entry", "ss_save_event", "ss_log_incident", "ss_add_notice", "ss_edit_notice",
            "ss_mark_notice_done", "ss_update_incident", "ss_start_reunification", "ss_end_reunification", "ss_release_student", "ss_save_notice_template",
            "ss_file_evidence", "ss_remove_evidence",
            "hr_jobs_app", "team_time_app", "sub_days_app", "kiosk_sync", "confirm_job_hours", "request_extra_duty", "decide_extra_duty", "cancel_extra_duty",
            "confirm_extra_duty", "save_work_shift", "end_work_shift", "save_time_place", "retire_time_place", "make_time_badge", "stop_time_badge",
            "save_comp_agreement", "end_comp_agreement", "correct_comp_time", "build_grant_time_records", "settle_grant_time", "sign_grant_time",
            "grant_time_challenge", "confirm_grant_time", "confirm_sub_day", "undo_sub_day",
            "acknowledge_discipline", "add_case_note", "adjust_leave", "appeal_grievance", "approve_job_description", "approve_timesheet",
            "people_leaving", "record_departure_notice", "change_last_day", "cancel_notice", "end_access_now", "pause_access", "resume_access", "tick_departure_item",
            "my_architect", "start_architect", "stop_architect", "architects_overview", "name_architect", "end_architect",
            "assign_investigation", "close_investigation", "complete_onboarding_item", "correct_punch", "decide_accommodation", "decide_grievance",
            "file_grievance", "flag_misconduct_evidence", "grant_annual_leave", "hire_employee", "hr_app_calendars", "hr_app_clearances",
            "hr_app_credentials", "hr_app_hiring", "hr_app_kiosk", "hr_app_leave", "hr_app_my_hiring", "hr_app_onboarding",
            "hr_app_overview", "hr_app_pay_rates", "hr_app_people", "hr_app_positions", "hr_app_relations", "hr_app_time",
            "hr_subs", "internal_jobs", "issue_discipline", "kiosk_punch", "leave_explainer", "mark_sbec_certificate",
            "my_hr", "my_leave", "my_relations", "my_time", "open_investigation", "pay_explainer",
            "punch", "record_background_check", "record_cert_exception", "record_finding", "record_fmla_notice", "record_misconduct_report",
            "record_registry_check", "register_time_clock", "reopen_timesheet", "request_absence", "request_accommodation", "resolve_discipline",
            "retire_time_clock", "return_timesheet", "save_contract", "save_credential", "save_credential_type", "save_position",
            "save_substitute", "set_position_subject", "set_time_pin", "submit_timesheet", "timesheet_explainer",
            "verify_credential", "void_punch", "withdraw_absence", "campus_absences", "campus_app_access", "campus_app_leave_types",
            "campus_app_request_options", "campus_assign_sub", "campus_fill_board", "campus_job_action", "campus_job_subs", "campus_post_job",
            "campus_request_absence", "campus_staff_list", "capability_matrix", "create_it_ticket", "my_day", "my_sub_home",
            "set_person_capability", "staff_department", "end_staff_role", "sub_accept", "sub_drop", "sub_favorite", "sub_keep_away", "sub_save_profile",
            "sub_set_days", "elevate_appraiser_save", "elevate_assign", "elevate_calendar", "elevate_calibration", "elevate_calibration_attempt",
            "elevate_calibration_expert", "elevate_calibration_open", "elevate_calibration_save", "elevate_coach_assign", "elevate_coach_end", "elevate_coaches",
            "elevate_command_center", "elevate_cycle_calendar", "elevate_cycle_save", "elevate_esc_summary", "elevate_framework", "elevate_framework_adopt",
            "elevate_frameworks", "elevate_growth", "elevate_home", "elevate_instruction", "elevate_learning_record", "elevate_measure_approve",
            "elevate_measure_retire", "elevate_measure_save", "elevate_observations", "elevate_office", "elevate_orientation_record", "elevate_plan",
            "elevate_plan_close", "elevate_plan_item_save", "elevate_priority_link", "elevate_priority_save", "elevate_resource_link", "elevate_resource_save",
            "elevate_resources", "elevate_retention", "elevate_rules", "elevate_second_assign", "elevate_tia", "elevate_trends",
            "my_classes", "my_grading_alerts", "class_gradebook", "campus_grading_timeliness", "my_progress_notices", "notice_tracker",
            "eligibility_watch", "curriculum_library", "curriculum_item", "materials_coverage", "material_reviews", "class_tools",
            "my_connections", "learning_app_teks", "learning_app_courses", "grade_work", "save_assignment", "publish_assignment",
            "class_page", "save_class_page", "save_unit", "post_unit", "remove_unit", "save_class_item",
            "remove_class_item", "arrange_class_page", "post_class_update", "remove_class_update", "course_sources",
            "copy_class", "undo_course_import", "my_grading_queue", "grading_desk", "student_work", "return_work",
            "add_work_comment", "remove_work_comment", "forget_saved_comment", "enter_scores", "set_assignment_files",
            "set_assignment_students", "set_next_step", "who_waits", "let_student_on", "waive_late", "set_drop_lowest", "voice_comment_path",
            "assignment_editor", "change_assignment", "delete_assignment", "stop_assignment", "give_student_date", "copy_assignment", "class_categories", "save_categories", "gradebook_file", "add_voice_comment",
            "save_work_marks", "family_work_detail", "mark_item_done",
            "set_assignment_groups", "assignment_groups_of", "suggest_groups", "save_group_work", "grade_group",
            "class_copies_state", "class_copies_set", "disconnect_provider",
            "set_assignment_rubric", "my_rubrics", "save_rubric", "retire_rubric", "learning_file_path",
            "add_learning_file", "my_quizzes", "quiz_results", "quiz_attempt", "score_quiz_answer", "allow_quiz_try",
            "set_extra_time",
            // Picture sign-in for young children (0692)
            "save_picture_class", "set_child_picture", "new_picture_badge", "stop_picture_badge", "let_picture_try",
            "give_picture_badge", "set_child_voice", "open_picture_device", "close_picture_devices", "picture_badge_sheet",
            "public_picture_faces", "public_picture_tap", "public_picture_badge", "public_picture_today", "public_picture_add",
            "public_picture_turn_in", "public_picture_quiz", "public_picture_quiz_in", "public_picture_bye",
            "set_read_aloud", "set_family_language", "check_class_words", "save_file_words", "note_file_text", "fix_class_words", "preview_quiz", "check_quiz_preview", "quiz_editor", "save_quiz", "my_question_banks",
            "question_bank", "save_question_bank", "retire_question_bank", "save_questions", "retire_question",
            "release_grades", "draft_progress_notices", "update_progress_notice", "record_handwritten_notice", "exempt_progress_notice", "draft_twelve_week_notices",
            "decide_eligibility", "fork_curriculum_item", "use_curriculum_item", "submit_curriculum_item", "retire_curriculum_item", "end_supplemental_agreement", "decide_curriculum_item", "finish_development_request",
            "respond_supplemental_agreement", "save_curriculum_item", "request_material_development", "offer_supplemental_agreement", "record_materials_certification", "decide_material_review",
            "complete_material_review", "record_review_petition", "decide_lti_scores", "add_lti_link", "remove_lti_link", "lti_begin_launch",
            "oneroster_import", "set_course_weight", "add_plan_item", "add_program_event", "add_transfer_credit", "attendance_overview", "attendance_roll",
            "backfill_enrollments", "build_school_calendar", "change_posted_grade", "change_schedule", "check_registration_document", "close_incident",
            "complete_records_request", "confirm_sis_access", "correct_attendance", "decide_absence_note", "decide_registration", "discipline_overview",
            "enrollment_overview", "family_registration_status", "finalize_plan", "finalize_year_grades", "grades_overview", "incident_detail",
            "log_restraint", "my_accommodations", "open_records_request", "open_reregistration", "open_sis_access_review", "post_class_grades",
            "program_case_detail", "programs_overview", "publish_schedule", "record_discipline_notice", "record_goal_progress", "record_restraint_notice",
            "refer_student", "report_incident", "restraint_detail", "reveal_student_field", "run_scheduler", "save_attendance_code",
            "save_course_request", "save_discipline_code", "save_enrollment_code", "save_grading_period", "save_graduation_requirement", "save_plan",
            "save_program_deadline_rule", "save_registration_requirement", "save_schedule_section", "save_school_year", "schedule_overview", "set_case_team",
            "set_grading_period_status", "set_school_day", "set_school_year_status", "set_student_grad_plan", "sis_protection_overview", "start_registration",
            "student_roster", "student_transcript", "submit_registration", "take_attendance", "transfer_student", "withdraw_student",
            "add_packet_paper", "assign_discipline_action", "attendance_follow_up", "attendance_follow_up_student", "attendance_letter", "attendance_packet",
            "close_attendance_follow_up", "complete_discipline_reminder", "decide_attendance_letter", "decide_discipline_request", "decide_student_limit", "discipline_limits",
            "draft_attendance_letter", "email_attendance_letter", "prepare_attendance_packet", "record_attendance_step", "record_letter_delivery", "record_packet_result",
            "review_attendance_packet", "save_attendance_letter", "save_attendance_template", "save_student_limit",
            "forms_home", "form_choices", "save_form", "submit_form", "form_version", "decide_form",
            "close_form", "remind_form", "form_to_answer", "send_form_answer", "form_answers_list", "form_answer",
            "decide_form_answer", "form_adults", "record_paper_answer",
            "close_out_rental", "rental_closeouts", "propose_cancel_refund", "energy_data_sources", "enter_utility_bill", "load_meter_readings",
            "transfers_overview", "transfer_detail", "decide_transfer", "answer_transfer", "enter_transfer",
            "save_transfer_seats", "athletics_overview", "athletic_team", "save_athletic_team", "save_athletic_form",
            "set_team_coach", "set_team_player", "record_athletic_item",
            "check_out", "check_in", "checkout_overview", "checkout_students", "checkout_student", "checkout_item",
            "record_item_loss", "take_back_item_loss", "start_item_count", "count_items", "item_count", "close_item_count",
            "checkout_lists", "save_material_title", "save_material_copies", "save_checkout_price", "set_checkout_campus",
            "next_year_overview", "plan_next_year", "set_campus_feeder", "set_next_year", "approve_next_year", "rehearse_next_year", "start_next_year", "undo_next_year",
            "registration_matches", "same_students", "mark_students_differ", "save_school_term", "remove_school_term", "comparison_history", "compare_students", "finish_comparison",
            "student_schedule", "suggest_schedule", "place_student",
            "staff_courses_overview", "staff_course_edit", "save_staff_course", "set_staff_course_status", "staff_course_people", "my_staff_courses", "staff_course", "start_staff_course", "do_course_step",
            "my_notifications", "mark_notification_read", "save_notification_prefs",
            "technology_app_overview", "technology_app_supplies", "technology_app_replacement", "technology_app_plan_lines", "technology_app_purchasing", "technology_app_team",
            "technology_app_automations", "equipment_search", "save_device", "it_device", "change_device", "it_find_devices", "it_tickets_page", "request_restock", "adjust_it_stock", "create_replacement_plan",
            "adopt_replacement_plan", "archive_replacement_plan", "receive_po", "approve_department_requisition", "return_department_requisition", "team_locations",
            "net_overview", "net_search", "net_ups_list", "net_node", "net_ack", "net_open_ticket",
            "net_set_maintenance", "net_discovery_state", "net_save_discovery_config", "net_revoke_collector", "net_demo_discover", "net_discovered_list",
            "net_apply_discovered", "net_save_sites", "net_place_discovered", "net_save_ups", "cyber_overview", "cyber_run_audit", "cyber_set_applies", "cyber_record_evidence", "cyber_log_incident",
            "cyber_incident_step", "cyber_record_training", "cyber_update_staff_training", "cyber_people_options", "cyber_save_settings", "cyber_save_app",
            "cyber_save_metric", "cyber_clear_prohibited", "cyber_audit_run",
            "business_app_screen", "my_numbers", "save_my_number", "my_w2s", "w2_paper",
            "recognize_document", "receipt_form", "submit_receipt", "attach_card_receipt", "delivery_form", "record_delivery", "order_lines", "record_return",
            "vendor_matches", "file_vendor_paper", "keep_document", "contract_review_form", "submit_contract_review", "contract_review",
            "governance_app_screen", "core_app_screen", "communications_app_screen", "file_document", "add_impact_obligation", "answer_trustee_question", "approve_alert_template",
            "approve_message", "attach_item_document", "build_board_packet", "cancel_message", "change_closed_record", "confirm_posting",
            "correct_segment", "decide_policy_finding", "draft_message", "draft_minutes", "edit_minutes", "file_closed_record",
            "file_policy", "link_finding_revision", "load_transcript", "mark_item_ready", "move_impact", "move_policy_revision",
            "note_item_outcome", "open_closed_record", "place_agenda_item", "preview_audience", "publish_agenda", "publish_board_packet",
            "raise_policy_finding", "record_item_review", "record_minutes_approval", "record_motion", "record_policy_action", "record_policy_review",
            "record_trustee_training", "reopen_agenda", "run_policy_audit", "save_agenda_item", "save_agenda_section", "save_board_meeting",
            "save_board_member", "save_impact", "save_law_change", "save_mark", "save_message_version", "approve_message_version", "save_alert_template", "save_comm_audience", "remove_comm_audience", "save_non_business_day", "save_obligation", "save_policy",
            "save_policy_revision", "save_recording", "save_training_requirement", "record_training", "send_alert", "training_pick_add", "training_pick_remove", "training_status_file", "training_session_save", "training_session_cancel", "training_sign_up", "training_give_up",
            "file_w4", "i9_name_person", "i9_section1", "i9_section2", "i9_supplement_b", "i9_reopen", "start_hire_papers", "hire_notice_add", "hire_notice_end", "hire_notice_send", "mark_new_hire_reported", "personnel_file_add", "personnel_file_open", "personnel_file_take_out", "personnel_kind_save", "personnel_kinds_start", "personnel_file_path", "hr_app_application", "hr_app_application_file", "schedule_interview", "update_interview", "score_interview", "add_application_note", "add_reference", "request_reference", "record_reference",
            "training_sign_in", "training_mark_here", "training_session_finish", "training_transcript_paper", "training_roster_paper",
            "send_revision_to_board", "set_aside_law_change", "set_impact_policy", "set_minutes_status", "set_trustee_access", "strike_mark",
            "strike_motion", "strike_trustee_training", "submit_message", "verify_law_change", "withdraw_agenda_item", "withdraw_board_packet", "hold_meeting",
            "pir_release", "pir_file_path", "pir_file_add", "pir_file_treat", "pir_file_remove", "pir_mark_add",
            "pir_mark_change", "pir_released_copy", "pir_set_submit", "pir_set_take_back", "pir_save_withhold_reason", "pir_retire_withhold_reason",
            "pir_set_decide", "pir_deliver", "pir_delivery_end", "pir_set_pull_back",
            "planning_app_screen", "pir_app_screen", "planning_app_record_meeting", "pir_attach_upload", "delegate_task", "pf_create_plan",
            "pf_submit_plan", "pf_revise_plan", "pf_copy_plan_forward", "pf_record_board_action", "pf_save_need", "pf_save_goal",
            "pf_save_objective", "pf_save_strategy", "pf_save_funding", "pf_withdraw_funding", "pf_save_action", "pf_set_strategy_status",
            "pf_record_measurement", "pf_set_addresses", "pf_save_review_window", "pf_save_committee", "pf_save_committee_member", "pf_end_committee_member",
            "pf_save_meeting", "pf_save_priority", "fp_save_grant", "fp_add_amendment", "fp_set_allocation", "fp_save_requirement",
            "fp_activate_template", "fp_mark_not_applicable", "fp_link_plan", "pf_plan_paper", "pf_publish_plan", "pf_unpublish_plan", "fp_package", "pir_intake", "pir_assign", "pir_update_assignment",
            "pir_cancel_assignment", "pir_send_back", "pir_record_event", "pir_correct_event", "pir_withdraw_by_rule", "pir_update",
            "pir_note", "pir_set_status", "pir_certify", "pir_save_nonbusiness_day", "pir_remove_nonbusiness_day", "pir_set_reading",
            "pir_search_records", "pir_queue_search", "pir_cancel_search", "pir_explain_sources", "pir_decide_suggestion", "pir_suggest",
            "pir_review_items", "pir_save_connector", "pir_verify_connector", "pir_save_source", "pir_retire_source",
            "shared_screen", "start_enrollment_outlook", "change_enrollment_figure", "save_enrollment_births", "share_enrollment_outlook",
            "save_field_report", "sign_field_report", "add_field_report_note", "save_field_item", "fix_field_item", "close_field_item",
            "withdraw_field_item", "add_project_file", "save_site_meeting", "save_site_action", "finish_site_action", "save_site_material",
            "add_drawing_sheet", "share_drawing_sheet", "add_drawing_mark", "remove_drawing_mark", "save_model_link", "remove_model_link",
            "invite_contractor", "change_contractor_access", "resend_contractor_invite", "save_sub_payment",
            "save_facility_need", "close_facility_need", "find_facility_needs", "save_unit_cost", "save_capital_plan", "set_plan_money",
            "pick_plan_need", "share_capital_plan", "save_campus_capacity", "save_facility_plan_part", "remove_facility_plan_part", "record_plan_presentation",
            "save_project_cash", "load_schedule", "mark_key_date", "start_closeout", "save_closeout_item", "decide_closeout_item",
            "save_handover_equipment", "hand_over_equipment",
            "start_attendance_map", "save_attendance_area", "remove_attendance_area", "load_attendance_areas", "put_away_attendance_map", "adopt_attendance_map",
            "count_homes_into_blocks",
            "answer_my_contract", "answer_offer_request", "answer_resignation", "approve_loaded_postings",
            "approve_pay_plan", "change_applicants", "change_contract_season", "close_contract_season",
            "close_service_year", "comment_job_description", "contract_board_paper", "contract_paper",
            "copy_pay_plan", "decide_position", "issue_service_record", "job_description_paper",
            "link_job_description", "move_application", "open_contract_season", "place_people", "place_person",
            "put_away_pay_plan", "recommend_all_contracts", "recommend_contract", "record_contract_board",
            "record_contract_notice", "record_paper_contract", "remove_service_year", "request_position",
            "review_contracts", "save_contract_words", "save_job_description", "save_pay_plan", "save_pay_plan_line",
            "save_pay_stipend", "save_service_request", "save_service_year", "screen_application", "send_contracts",
            "send_resignation", "service_record_paper", "set_retiree", "sign_my_job_description", "submit_pay_plan",
            "take_back_position_request", "take_back_resignation", "verify_service_years",
            "save_raise_option", "set_raise_for_plan", "take_out_raise_option", "choose_raise_option", "share_raise_option",
            "save_benefit_year", "save_benefit_plan", "take_out_benefit_plan", "open_benefit_year", "close_benefit_sign_up",
            "check_benefits", "accept_plain_benefits", "save_my_family", "take_off_my_family", "start_my_life_event",
            "drop_my_choices", "choose_my_benefit", "send_my_benefits", "save_health_form_year", "fix_health_months",
            "undo_health_fixes", "finish_health_forms", "health_form_paper",
            "add_to_cart", "buy_again", "change_cart_line", "send_cart",
            "mfa_status", "mfa_verified", "mfa_turn_off", "mfa_rules", "mfa_resets_list", "mfa_reset_request", "mfa_reset_decide",
            "backup_overview",
            "reply_it_ticket", "close_my_ticket", "find_guides", "guides_for_request", "read_guide", "mark_guide", "guide_desk", "save_guide",
            "decide_guides", "retire_guide", "staff_directory", "save_staff_contact", "leave_out_of_directory", "my_links", "links_kept", "save_link",
            "public_board_screen", "public_districts", "public_portals", "public_sign_in_ways", "public_request_page", "public_request_submit", "public_request_status", "acknowledge_hold", "add_grievance_file", "add_hold_custodians",
            "add_my_grievance_file", "approve_destruction", "approve_legal_change", "ask_trustee_question", "assign_grievance", "assign_legal_role",
            "board_paper", "cancel_destruction", "classify_records", "confirm_copy_destroyed", "decide_district_grievance", "end_legal_role",
            "enter_grievance", "enter_grievance_appeal", "execute_destruction", "extend_hold_scope", "file_closed_paper", "file_public_grievance",
            "grievance_file", "my_grievance_file", "my_grievance_step", "note_grievance", "open_closed_paper", "place_hold",
            "propose_legal_change", "record_grievance_hearing", "release_closed_paper", "release_hold", "remove_closed_paper", "request_destruction",
            "review_hold", "send_grievance_back", "set_grievance_hearing", "set_grievance_named", "set_policy_public", "step_aside_from_grievance",
            "trustee_closed_paper", "trustee_paper", "withdraw_trustee_question", "board_file_path", "my_grievance_file_path", "link_trustee_account",
            "district_copies_overview", "reporting_copy_overview", "log_list_download", "asset_find",
            "ask_class_lists", "decide_class_lists", "match_in_student_system", "try_sample_class_lists", "send_grades", "decide_grade_send",
            "grade_file", "save_student_system", "save_student_sign_in",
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

    func testAPublicPageNeedsNoSignInAndNothingElseIsReadWithoutOne() throws {
        let requests = ServerRequests(address: try address())
        let made = try XCTUnwrap(requests.publicRPC(.public_board_screen, args: json(#"{"p_district": "demo", "p_screen": "Policies"}"#)))
        XCTAssertEqual(made.url?.path, "/rest/v1/rpc/public_board_screen")
        XCTAssertNil(made.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(requests.publicRPC(.governance_app_screen, args: .null))
        XCTAssertEqual(ServerCall.allCases.filter(\.isPublic), [.public_board_screen, .public_districts, .public_portals, .public_sign_in_ways,
                                                                .public_request_page, .public_request_submit, .public_request_status])
        // A young child's view holds nobody's sign-in either (0692), and only its own two file services take it
        let child = try XCTUnwrap(requests.publicRPC(.public_picture_today, args: json(#"{"p_session": "s"}"#)))
        XCTAssertNil(child.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(try XCTUnwrap(requests.publicFunction(.pictureFilesAdd, body: .object([:]))).value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(EdgeFunction.allCases.filter(\.isPublic), [.pictureFilesAdd, .pictureFilesSee])
    }

    func testSomeoneWithNoStaffAccountSignsInWithACodeEmailedToThem() throws {
        let requests = ServerRequests(address: try address())
        let ask = try XCTUnwrap(requests.emailCode(" Lee@Families.example "))
        XCTAssertEqual(ask.url?.path, "/auth/v1/otp")
        XCTAssertEqual(try JSONValue.parse(try XCTUnwrap(ask.httpBody))["email"], .string("lee@families.example"))
        XCTAssertNil(requests.emailCode("lee@families"))
        let check = try XCTUnwrap(requests.checkEmailCode("lee@families.example", code: "123 456"))
        XCTAssertEqual(check.url?.path, "/auth/v1/verify")
        XCTAssertEqual(try JSONValue.parse(try XCTUnwrap(check.httpBody))["token"], .string("123456"))
        XCTAssertNil(requests.checkEmailCode("lee@families.example", code: "12"))
    }

    func testAStoredFileIsReadStoredAndRemovedOnlyAtItsOwnPlace() throws {
        let requests = ServerRequests(address: try address())
        let org = "11111111-2222-3333-4444-555555555555", sha = String(repeating: "ab", count: 32)
        let file = StoredFile(bucket: StoredFile.boardBucket, path: "\(org)/grievance/\(org)/\(sha).pdf")
        XCTAssertEqual(requests.readStored(file, accessToken: "t")?.url?.path, "/storage/v1/object/authenticated/board-files/\(file.path)")
        XCTAssertEqual(requests.putStored(file, data: Data([1]), accessToken: "t")?.value(forHTTPHeaderField: "Content-Type"), "application/pdf")
        XCTAssertEqual(requests.removeStored(file, accessToken: "t")?.httpMethod, "DELETE")
        let other = StoredFile(bucket: "elsewhere", path: file.path)
        XCTAssertNil(requests.readStored(other, accessToken: "t"))
        XCTAssertNil(requests.removeStored(other, accessToken: "t"))
        XCTAssertNil(requests.sample(file), "Only the demo's own papers come from the website")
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
