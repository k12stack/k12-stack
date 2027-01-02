// The iPhone app (ios/) is only an interface, like the web App. These checks read its source and fail when it
// reaches for more than the web App may, when a Siri shortcut could run on a locked phone, or when something
// that must never be in the repository is.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import manifest from '../../stacks/manifest.js';
import { swiftShown } from './spanish-strings.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const ios = join(root, 'ios');
const read = (p) => readFileSync(join(root, p), 'utf8');

function files(dir, ext) {
  const out = [];
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) out.push(...files(full, ext));
    else if (name.endsWith(ext)) out.push(full);
  }
  return out;
}

const code = (text) => text.replace(/^\s*\/\/.*$/gm, '');
const swift = files(ios, '.swift');
const appSwift = swift.filter((f) => f.includes('/K12Stack/'));
const sourceSwift = swift.filter((f) => !f.includes('/Tests/'));

// What the web App may call (0226 added the answers), the demo people list (0227), and the stacks' own functions
// the web App's stack screens call to do the work: the phone does the work itself instead of opening the web.
// Each of them checks the person's role and access on the server; the phone holds no rule.
const MAY_CALL = [
  // District tests (0680): the curriculum office writes one test and gives it to every class; each step checks the office again
  'create_district_test', 'save_district_test_days', 'change_district_test_places', 'give_district_test', 'take_back_district_test', 'release_district_results', 'put_away_district_test', 'set_district_test_category',
  // Master courses (0681): built once by the curriculum office, followed by classes; a teacher may follow, stop, and take a version back
  'create_master_course', 'add_master_followers', 'follow_master_course', 'stop_following', 'send_master_changes', 'take_district_version', 'put_away_master_course',
  // Outside tools, live class, videos and checks (0694, 0695): the server says again at each press who may, and an address comes only then
  'place_lti_pick', 'lti_begin_pick', 'ask_for_tool', 'answer_tool_request', 'approve_lti_tool', 'stop_lti_tool', 'set_lti_tool_status', 'set_lti_tool_more', 'save_lti_tool', 'set_lms_connection', 'request_lti_deletion', 'save_class_meeting', 'stop_class_meeting', 'join_class_meeting', 'mark_video_captions', 'set_outside_check',
  // Students and families (0550 to 0553): who is asking, their screens as the server describes them, and each step on those screens.
  // Payments are practice only and no card is asked for (0552). A student's own work and quizzes are the website's functions (0400, 0402).
  'family_app', 'family_screen', 'student_app', 'student_screen', 'family_news', 'link_family_account', 'link_student_account', 'write_to_teacher',
  'write_to_family', 'write_to_a_family', 'pause_family_thread', 'start_family_payment', 'finish_practice_payment', 'add_student_charge', 'close_student_charge', 'lunch_below_zero_file', 'save_school_event',
  'cancel_school_event', 'send_registration', 'report_absence', 'acknowledge_progress_notice', 'send_family_form', 'request_material_review', 'invite_family', 'change_family_access',
  'cancel_family_invitation', 'ask_transfer', 'withdraw_transfer', 'my_work_detail', 'save_draft', 'submit_work', 'unsubmit_work', 'submit_work_later', 'my_work_to_take', 'grading_to_take', 'grade_work_later', 'add_work_comment_later', 'save_class_notices', 'teacher_draft_ready', 'my_quiz',
  'start_quiz', 'save_quiz_answers', 'hand_in_quiz',
  'whoami', 'check_sign_in', 'switch_hat', 'demo_people', 'start_demo', 'end_demo', 'demo_state', 'start_demo_over',
  'my_work', 'my_work_review', 'my_measures', 'my_processes', 'process_step', 'my_answers', 'answer_step',
  'ai_check',
  // The Dashboard (Core 0380): one measure in full, the person's own choice, and a leader's goals and targets
  'my_measure', 'save_my_measures', 'goals_board', 'save_goal', 'save_measure_target', 'my_thanks', 'send_thanks',
  // Any document, recognized, and its next step (0310); a contract sent in for review, and read (0311)
  'recognize_document', 'receipt_form', 'submit_receipt', 'attach_card_receipt', 'delivery_form', 'record_delivery', 'order_lines', 'record_return', 'vendor_matches',
  'file_vendor_paper', 'keep_document', 'contract_review_form', 'submit_contract_review', 'contract_review',
  // Work Orders (0004, 0227)
  'my_work_orders', 'work_order_card', 'update_work_order', 'issue_part',
  // The steps on a job, procedures and upkeep schedules (0820)
  'set_work_order_step', 'put_work_order_steps', 'save_work_procedure', 'set_work_procedure_use', 'save_asset_schedule', 'end_asset_schedule',
  'save_inspection_checklist', 'set_inspection_checklist_use', 'save_inspection_point', 'set_inspection_point_use', 'change_asset', 'retire_asset', 'return_asset',
  // Human Resource leave decisions (0019)
  'approve_absence', 'deny_absence',
  // Finance approvals (0003, 0086, 0091): the decision card's Approve, Hold (send back) and Decline
  'approve_requisition', 'decide_requisition', 'approve_invoice',
  // Mileage the phone tracks (0133, 0230): only the day's date, miles and description, after the person approves it
  'my_mileage', 'log_tracked_mileage', 'submit_expense_report',
  // A supervisor deciding a staff member's monthly mileage report (0232)
  'decide_expense_report',
  // Location shared with the person's own supervisors, by their choice, in work hours, and the staff map (0232)
  'my_location_sharing', 'share_location_with_supervisors', 'share_my_location', 'clear_my_location', 'staff_map',
  // Help on a work order (0229): which ChatGPT or Claude key answers, the district's or the person's own (0201).
  // The key goes to the server once and never comes back: these return only its last four characters.
  'ai_district_key_status', 'ai_district_key_save', 'ai_district_key_remove',
  'ai_my_key_status', 'ai_my_key_save', 'ai_my_key_remove',
  // Campuses and their street addresses (0233): the list, and a Facilities manager's change to an address
  'my_campuses', 'set_campus_address',
  // The scanner (0234): equipment by its tag or plate serial; a new work order from a scan, sent as the person (0004)
  'asset_by_code', 'create_work_order',
  // Photos on a work order (0235): where to store one, recording it, and the list. The photo goes to the private
  // work-order-photos bucket as the person, where the bucket's own policy checks who may add or read it.
  'work_order_photo_path', 'add_work_order_photo', 'work_order_photos',
  // and on a tech ticket (0824), by the same path into the same bucket
  'it_ticket_photo_path', 'add_it_ticket_photo', 'it_ticket_photos',
  // A loaner on a repair ticket, and a ticket from a damage record (0825)
  'hand_out_loaner', 'take_back_loaner', 'open_repair_ticket',
  // Rules for who a new tech ticket goes to (0827)
  'save_ticket_rule', 'remove_ticket_rule',
  // Several people on a job, joining two requests, and many jobs at once (0828)
  'set_work_order_crew', 'join_work_orders', 'update_many_work_orders',
  // "Your technician is on site" (0236): the technician's own switch; arriving sends only the work order's number
  'arrival_notices', 'set_arrival_notices', 'work_order_arrived',
  // Construction pay applications (0010, 0249): certifying, approving or returning one on the decision card, and
  // asking whoever owns a step. Each checks again who may; the ask stays inside K12 Stack.
  'certify_pay_app', 'approve_pay_app', 'return_pay_app', 'nudge_step',
  // Documents sent from the phone (0125, 0250): where one goes in the private district-documents bucket; a pay
  // application with its file; an invoice matched to its order (Accounts Payable enters it, from its own inbox
  // when someone else sent it); and a quote's vendor before the requisition opens with the quote on it.
  'document_upload_path', 'pay_app_form', 'submit_pay_app_upload', 'invoice_upload_form', 'upload_invoice',
  'enter_inbox_invoice', 'return_inbox_invoice', 'quote_upload_form',
  // Releasing a payment run with Face ID (0251): the person's phones, adding or removing one, and a two-minute
  // challenge. The release itself goes through the payment-release service, which checks the signature first.
  'release_key_status', 'register_release_key', 'remove_release_key', 'release_challenge',
  // Transportation (0244, 0245): a driver's bus and checklist today, recording an inspection, and approving or
  // denying a trip on the decision card. Each checks again who may.
  'tr_my_bus', 'tr_my_run_needs', 'tr_submit_inspection', 'tr_decide_trip',
  'tr_trip', 'tr_assign_trip', 'tr_incident', 'tr_file_referral', 'tr_close_incident',
  // Elevate appraisal steps (0191): an appraisal, a visit and my own, then Elevate's functions for goals, conferences,
  // feedback, ratings, the summative, an answer, a second appraisal and acknowledging. Each checks again who may.
  'elevate_my', 'elevate_evaluation', 'elevate_observation', 'elevate_goal_save', 'elevate_conference_save', 'elevate_observation_save', 'elevate_walk_kit', 'elevate_walk_save', 'elevate_visit_file_path', 'elevate_visit_file_add', 'elevate_visit_file_remove', 'elevate_walk_form_save', 'elevate_walk_question_save', 'elevate_walk_question_move', 'elevate_walk_question_remove', 'elevate_walk_form_status', 'elevate_observation_share', 'elevate_rate', 'elevate_summative_share', 'elevate_respond', 'elevate_second_request', 'elevate_acknowledge',
  // IT tickets (0253, 0025): my tickets and one ticket's card, then the Technology Stack's own functions for status,
  // note, priority and assignment, the timer, logged minutes and supplies. Each checks again who may.
  'my_it_tickets', 'it_ticket_card', 'update_it_ticket', 'start_it_timer', 'stop_it_timer', 'log_it_time', 'use_it_supply',
  // Business and Finance on the phone (0254)
  'requisition_coding_card', 'code_requisition', 'invoice_exception_card', 'resolve_invoice', 'decide_budget_transfer', 'post_journal_entry', 'create_payment_run',
  // Planning, federal programs and governance on the phone (0255): deciding a plan, finishing an action step, writing
  // an objective's review, reviewing and filing federal documentation, and closing a Board directive or priority.
  // Each is the stack's own function, which checks again who may.
  'pf_decide_plan', 'pf_complete_action', 'planning_review_form', 'pf_save_review', 'pf_add_review_upload', 'pf_remove_review_file', 'fp_review', 'federal_requirement_card', 'fp_attach_upload', 'fp_attach_evidence', 'fp_submit', 'save_directive', 'save_priority',
  // The phone's own list of the website screens it has natively (0272), and Payroll's screens, to read only: Payroll's
  // steps are taken on the website.
  'my_app_areas', 'payroll_app', 'payroll_run_app', 'payroll_setup_app', 'payroll_person_app',
  // A department's money approval with Face ID (0273): the challenge the phone signs; the service checks it.
  'approval_challenge',
  // Cleanliness inspections (0270), the Work Order Stack's own functions.
  'cleanliness_scorecard', 'cleanliness_walks', 'record_cleanliness_inspection',
  // Safety and Security (0261, 0262, 0275), the stack's own functions.
  'ss_today', 'ss_door_walk', 'ss_record_inspection', 'ss_deficiencies', 'ss_mark_fixed', 'ss_recheck_deficiency', 'ss_report_options', 'ss_report_deficiency',
  // The screens every stack shares (0278): Settings and Bulk import, with the website's own set_setting and import_rows.
  'my_stack_settings', 'set_setting', 'my_import_kinds', 'import_rows',
  // and a large file, sent in parts and loaded by the server (0356)
  'start_load', 'add_load_rows', 'stop_load', 'my_loads', 'load_problems',
  // Start your district (0500, 0540 to 0545): the board, any file matched to our sheets by its column names and shapes
  // (never a value), a practice district, taking a load back, lists to send, work for another program, the API's settings.
  'setup_board', 'save_setup_task', 'open_stack', 'add_stacks', 'turn_off_stack', 'start_practice', 'name_cfo', 'set_setup_choice', 'use_practice',
  'load_sample', 'made_up_papers', 'made_up_rows', 'setup_hint', 'match_file', 'known_headers', 'save_match', 'setup_import', 'recent_loads', 'undo_load', 'my_exports',
  'export_list', 'export_history', 'hand_over_list', 'mark_handed', 'answer_hand_over', 'take_in_hand_overs',
  'api_screen', 'set_api', 'set_api_stack', 'set_api_person', 'make_api_key', 'answer_api_key', 'cancel_api_key',
  'allow_api_private', 'stop_api_private', 'api_key_calls',
  // A stack used on its own (0520 to 0534)
  'enter_class_grades', 'enter_period_grade', 'save_course', 'grade_posting', 'save_supply', 'onboarding_checklist', 'save_onboarding_step',
  // Signatures (0204): the person's envelopes, and the signing steps with the link's own token, as a signer's page
  // takes them, up to the signature itself, which takes Face ID checked by the district (0299).
  'signature_envelopes', 'signature_envelope', 'signature_remind', 'signature_void', 'signature_sign_link',
  // Templates, one document to a group of staff, and a signer put right after sending (0843)
  'signature_templates', 'signature_from_template', 'signature_groups', 'signature_batch_start', 'signature_batch', 'signature_batch_stop', 'signature_fix_recipient',
  'public_signature_open', 'public_signature_send_code', 'public_signature_prove', 'public_signature_consent',
  'public_signature_decline', 'signature_challenge',
  // The Safety and Security setup (0261, 0278).
  'ss_campuses', 'ss_save_campus_profile', 'ss_counsel', 'ss_grants', 'ss_grant', 'ss_revoke_grant', 'ss_grant_people',
  // Game tickets as Wallet passes (0280): events, tickets at no charge, and scanning at the gate.
  'ticket_events_list', 'ticket_event', 'ticket_event_save', 'ticket_issue', 'ticket_void', 'ticket_scan',
  // CarPlay (0279, 0246): a run's stops with counts for its driver and aide today; names only while the bus is stopped.
  'tr_my_run_stops', 'tr_run_riders',
  // Work orders for a whole district (0360) and the asbestos and pest registers (0361): the stack's own functions.
  'work_order_job', 'plan_work_order', 'reply_work_order', 'reopen_work_order', 'log_work_order_labor', 'remove_work_order_labor',
  'set_person_trade', 'send_work_to_vendor', 'close_vendor_job', 'match_vendor_invoice', 'my_requests', 'my_request_tracker', 'work_orders_list',
  'save_work_order_view', 'delete_work_order_view', 'stock_app', 'save_stock_place', 'move_parts', 'record_stock_count',
  'decide_stock_count', 'building_registers', 'save_asbestos_place', 'save_asbestos_plan', 'record_asbestos_check', 'save_building_person',
  'plan_pest_treatment', 'pest_sign_given', 'close_pest_treatment', 'record_building_notice',
  // Batch 3 screens: Maintenance, Facility Rentals, Projects, Energy, Transportation, Safety (0282-0287), and the record notice (0224)
  'wo_app_overview', 'wo_app_assets', 'wo_app_inspections', 'wo_app_campus_health', 'wo_app_parts', 'save_asset',
  'record_inspection', 'rentals_app_overview', 'rentals_app_requests', 'rentals_app_calendar', 'rentals_app_payments', 'rentals_app_organizations',
  'rentals_app_venues', 'rentals_app_blackouts', 'rentals_app_book', 'rentals_app_my_bookings', 'approve_reservation', 'deny_reservation',
  'waive_rental_fee', 'record_rental_payment', 'verify_rental_org', 'save_venue', 'save_blackout', 'change_blackout', 'remove_blackout', 'rental_quote',
  'request_reservation', 'cancel_reservation', 'capital_app_overview', 'capital_app_projects', 'capital_app_project', 'capital_app_change_orders',
  'capital_app_pay_apps', 'capital_app_rfis', 'capital_app_board_report', 'capital_app_funding', 'save_capital_project', 'save_rfi',
  'answer_rfi', 'save_submittal', 'review_submittal', 'energy_command_center', 'run_energy_detectors', 'work_energy_exception',
  'meter_profile', 'energy_equipment_overview', 'point_history', 'save_equipment', 'map_energy_point', 'save_energy_connection',
  'revoke_energy_gateway', 'energy_accounts_overview', 'save_utility_provider', 'save_energy_site', 'save_utility_account', 'save_meter',
  'energy_bills_overview', 'reject_bill_intake', 'energy_app_bill_upload', 'energy_budget_overview', 'save_energy_budget', 'set_site_weather_station',
  'tr_overview', 'tr_riders', 'tr_sync_riders', 'tr_eligibility_check', 'tr_record_eligibility', 'tr_confirm_eligibility',
  'tr_assign_rider', 'tr_end_assignment', 'tr_clear_review', 'tr_rider_reveal', 'tr_set_home_point', 'tr_routes',
  'tr_run', 'tr_save_route', 'tr_save_run', 'tr_save_stop', 'tr_save_tier', 'tr_set_run_stops',
  'tr_map', 'tr_move_stop', 'tr_undo', 'tr_hazards', 'tr_save_hazard_policy', 'tr_confirm_hazard_policy',
  'tr_end_hazard_policy', 'tr_save_hazard_area', 'tr_retire_hazard_area', 'tr_set_campus_point', 'tr_live', 'tr_drivers',
  'tr_save_driver', 'tr_coverage', 'tr_cover_route', 'tr_fleet', 'tr_save_vehicle', 'tr_save_depot',
  'tr_save_inspection_item', 'tr_record_reading', 'tr_trips', 'tr_trip_rates', 'tr_save_trip_rate', 'tr_request_trip',
  'tr_cancel_trip', 'tr_complete_trip', 'tr_special', 'tr_drills', 'tr_need_reveal', 'tr_record_need',
  'tr_end_need', 'tr_set_run_aide', 'tr_record_drill', 'tr_incidents', 'tr_report_incident', 'tr_record_collision',
  'tr_collision_report', 'tr_rules_overview', 'record_notice', 'acknowledge_record_notice', 'ss_calendar', 'ss_drills',
  'ss_exercises', 'ss_plans', 'ss_site_plans', 'ss_committee', 'ss_audits', 'ss_findings',
  'ss_people', 'ss_equipment', 'ss_teams', 'ss_threat_log', 'ss_events', 'ss_incidents',
  'ss_notice_templates', 'ss_reunification', 'ss_report_list', 'ss_report', 'ss_public_sheet', 'ss_evidence',
  'ss_rules', 'ss_app_people', 'ss_build_calendar', 'ss_complete_item', 'ss_set_item', 'ss_plan_drill',
  'ss_log_drill', 'ss_cancel_drill', 'ss_void_drill', 'ss_close_followup', 'ss_save_exercise', 'ss_review_plan',
  'ss_save_plan', 'ss_save_plan_request', 'ss_save_site_plan', 'ss_share_site_plan', 'ss_save_space_review', 'ss_save_meeting',
  'ss_close_meeting', 'ss_approve_minutes', 'ss_set_committee', 'ss_finding_step', 'ss_save_action', 'ss_finish_action',
  'ss_close_finding', 'ss_save_audit', 'ss_add_finding', 'ss_save_coverage', 'ss_save_training_count', 'ss_log_people',
  'ss_test_equipment', 'ss_save_equipment', 'ss_save_team_member', 'ss_end_team_member', 'ss_save_team', 'ss_open_threat_entry',
  'ss_threat_step', 'ss_close_threat_entry', 'ss_save_event', 'ss_log_incident', 'ss_add_notice', 'ss_edit_notice',
  'ss_mark_notice_done', 'ss_update_incident', 'ss_start_reunification', 'ss_end_reunification', 'ss_release_student', 'ss_save_notice_template',
  'ss_file_evidence', 'ss_remove_evidence',
  // People leaving (0350)
  'people_leaving', 'record_departure_notice', 'change_last_day', 'cancel_notice', 'end_access_now', 'pause_access', 'resume_access', 'tick_departure_item',
  // Help for every employee: my tickets and guides (0358), the directory and links to other systems (0359)
  'reply_it_ticket', 'close_my_ticket', 'find_guides', 'guides_for_request', 'read_guide', 'mark_guide', 'guide_desk', 'save_guide', 'decide_guides', 'retire_guide',
  'staff_directory', 'save_staff_contact', 'leave_out_of_directory', 'my_links', 'links_kept', 'save_link',
  // Working as System Architect, from Settings (0354)
  'my_architect', 'start_architect', 'stop_architect', 'architects_overview', 'name_architect', 'end_architect',
  // Time and pay (0320-0323): jobs, shifts, My team, substitutes' days, grant time records and the kiosk's kept punches
  'hr_jobs_app', 'team_time_app', 'sub_days_app', 'kiosk_sync', 'confirm_job_hours', 'request_extra_duty', 'decide_extra_duty', 'cancel_extra_duty',
  'confirm_extra_duty', 'save_work_shift', 'end_work_shift', 'save_time_place', 'retire_time_place', 'make_time_badge', 'stop_time_badge',
  'save_comp_agreement', 'end_comp_agreement', 'correct_comp_time', 'build_grant_time_records', 'settle_grant_time', 'sign_grant_time',
  'grant_time_challenge', 'confirm_grant_time', 'confirm_sub_day', 'undo_sub_day',
  // Batch 4 screens: Human Resources, Employee and Elevate (0290-0292)
  'acknowledge_discipline', 'add_case_note', 'adjust_leave', 'appeal_grievance', 'approve_job_description', 'approve_timesheet',
  'assign_investigation', 'close_investigation', 'complete_onboarding_item', 'correct_punch', 'decide_accommodation', 'decide_grievance',
  'file_grievance', 'flag_misconduct_evidence', 'grant_annual_leave', 'hire_employee', 'hr_app_calendars', 'hr_app_clearances',
  'hr_app_credentials', 'hr_app_hiring', 'hr_app_kiosk', 'hr_app_leave', 'hr_app_my_hiring', 'hr_app_onboarding',
  'hr_app_overview', 'hr_app_pay_rates', 'hr_app_people', 'hr_app_positions', 'hr_app_relations', 'hr_app_time',
  'hr_subs', 'internal_jobs', 'issue_discipline', 'kiosk_punch', 'leave_explainer', 'mark_sbec_certificate',
  'my_hr', 'my_leave', 'my_relations', 'my_time', 'open_investigation', 'pay_explainer',
  'punch', 'record_background_check', 'record_cert_exception', 'record_finding', 'record_fmla_notice', 'record_misconduct_report',
  'record_registry_check', 'register_time_clock', 'reopen_timesheet', 'request_absence', 'request_accommodation', 'resolve_discipline',
  'retire_time_clock', 'return_timesheet', 'save_contract', 'save_credential', 'save_credential_type', 'save_position',
  'save_substitute', 'set_position_subject', 'set_time_pin', 'submit_timesheet', 'timesheet_explainer',
  'verify_credential', 'void_punch', 'withdraw_absence', 'campus_absences', 'campus_app_access', 'campus_app_leave_types',
  'campus_app_request_options', 'campus_assign_sub', 'campus_fill_board', 'campus_job_action', 'campus_job_subs', 'campus_post_job',
  'campus_request_absence', 'campus_staff_list', 'capability_matrix', 'create_it_ticket', 'my_day', 'my_sub_home',
  'set_person_capability', 'staff_department', 'end_staff_role', 'sub_accept', 'sub_drop', 'sub_favorite', 'sub_keep_away', 'sub_save_profile',
  'sub_set_days', 'elevate_appraiser_save', 'elevate_assign', 'elevate_calendar', 'elevate_calibration', 'elevate_calibration_attempt',
  'elevate_calibration_expert', 'elevate_calibration_open', 'elevate_calibration_save', 'elevate_coach_assign', 'elevate_coach_end', 'elevate_coaches',
  'elevate_command_center', 'elevate_cycle_calendar', 'elevate_cycle_save', 'elevate_esc_summary', 'elevate_framework', 'elevate_framework_adopt',
  'elevate_frameworks', 'elevate_growth', 'elevate_home', 'elevate_instruction', 'elevate_learning_record', 'elevate_measure_approve',
  'elevate_measure_retire', 'elevate_measure_save', 'elevate_observations', 'elevate_office', 'elevate_orientation_record', 'elevate_plan',
  'elevate_plan_close', 'elevate_plan_item_save', 'elevate_priority_link', 'elevate_priority_save', 'elevate_resource_link', 'elevate_resource_save',
  'elevate_resources', 'elevate_retention', 'elevate_rules', 'elevate_second_assign', 'elevate_tia', 'elevate_trends',
  // Batch 5 screens: Teaching and Learning, Student Records (0293-0294)
  'my_classes', 'my_grading_alerts', 'class_gradebook', 'campus_grading_timeliness', 'my_progress_notices', 'notice_tracker',
  'eligibility_watch', 'curriculum_library', 'curriculum_item', 'materials_coverage', 'material_reviews', 'class_tools',
  'my_connections', 'learning_app_teks', 'learning_app_courses', 'grade_work', 'save_assignment', 'publish_assignment',
  // Course pages, Grade work, Rubrics and Quizzes (0400 to 0403)
  'class_page', 'save_class_page', 'save_unit', 'post_unit', 'remove_unit', 'save_class_item', 'remove_class_item',
  'arrange_class_page', 'post_class_update', 'remove_class_update', 'course_sources', 'copy_class',
  'undo_course_import', 'my_grading_queue', 'grading_desk', 'student_work', 'return_work', 'add_work_comment',
  'remove_work_comment', 'forget_saved_comment', 'enter_scores', 'set_assignment_files', 'set_assignment_rubric',
  'my_rubrics', 'save_rubric', 'retire_rubric', 'learning_file_path', 'add_learning_file', 'my_quizzes',
  'quiz_results', 'quiz_attempt', 'score_quiz_answer', 'allow_quiz_try', 'set_extra_time', 'save_picture_class', 'set_child_picture', 'new_picture_badge', 'stop_picture_badge', 'let_picture_try', 'give_picture_badge', 'set_child_voice', 'open_picture_device', 'close_picture_devices', 'picture_badge_sheet', 'public_picture_faces', 'public_picture_tap', 'public_picture_badge', 'public_picture_today', 'public_picture_add', 'public_picture_turn_in', 'public_picture_quiz', 'public_picture_quiz_in', 'public_picture_bye', 'set_read_aloud', 'set_family_language', 'check_class_words', 'save_file_words', 'note_file_text', 'fix_class_words', 'preview_quiz',
  'check_quiz_preview', 'quiz_editor', 'save_quiz', 'my_question_banks', 'question_bank', 'save_question_bank',
  'retire_question_bank', 'save_questions', 'retire_question',
  // Everyday grading (0590 to 0592): chosen students, next steps, lateness, lowest scores, voice comments and drawings
  'set_assignment_students', 'set_next_step', 'who_waits', 'let_student_on', 'waive_late', 'set_drop_lowest', 'voice_comment_path',
  // Changing work after it was saved (0830)
  'assignment_editor', 'change_assignment', 'delete_assignment', 'stop_assignment', 'give_student_date', 'copy_assignment', 'class_categories', 'save_categories', 'gradebook_file',
  'add_voice_comment', 'save_work_marks', 'family_work_detail', 'mark_item_done',
  // Group work (0685)
  'set_assignment_groups', 'assignment_groups_of', 'suggest_groups', 'save_group_work', 'grade_group',
  'class_copies_state', 'class_copies_set', 'disconnect_provider',
  'release_grades', 'draft_progress_notices', 'update_progress_notice', 'record_handwritten_notice', 'exempt_progress_notice', 'draft_twelve_week_notices',
  'decide_eligibility', 'fork_curriculum_item', 'use_curriculum_item', 'submit_curriculum_item', 'retire_curriculum_item', 'end_supplemental_agreement', 'decide_curriculum_item', 'finish_development_request',
  'respond_supplemental_agreement', 'save_curriculum_item', 'request_material_development', 'offer_supplemental_agreement', 'record_materials_certification', 'decide_material_review',
  'complete_material_review', 'record_review_petition', 'decide_lti_scores', 'add_lti_link', 'remove_lti_link', 'lti_begin_launch',
  'oneroster_import', 'set_course_weight', 'add_plan_item', 'add_program_event', 'add_transfer_credit', 'attendance_overview', 'attendance_roll',
  'backfill_enrollments', 'build_school_calendar', 'change_posted_grade', 'change_schedule', 'check_registration_document', 'close_incident',
  'complete_records_request', 'confirm_sis_access', 'correct_attendance', 'decide_absence_note', 'decide_registration', 'discipline_overview',
  'enrollment_overview', 'family_registration_status', 'finalize_plan', 'finalize_year_grades', 'grades_overview', 'incident_detail',
  'log_restraint', 'my_accommodations', 'open_records_request', 'open_reregistration', 'open_sis_access_review', 'post_class_grades',
  'program_case_detail', 'programs_overview', 'publish_schedule', 'record_discipline_notice', 'record_goal_progress', 'record_restraint_notice',
  'refer_student', 'report_incident', 'restraint_detail', 'reveal_student_field', 'run_scheduler', 'save_attendance_code',
  'save_course_request', 'save_discipline_code', 'save_enrollment_code', 'save_grading_period', 'save_graduation_requirement', 'save_plan',
  'save_program_deadline_rule', 'save_registration_requirement', 'save_schedule_section', 'save_school_year', 'schedule_overview', 'set_case_team',
  'set_grading_period_status', 'set_school_day', 'set_school_year_status', 'set_student_grad_plan', 'sis_protection_overview', 'start_registration',
  'student_roster', 'student_transcript', 'submit_registration', 'take_attendance', 'transfer_student', 'withdraw_student',
  // Attendance follow-up and discipline limits (0366, 0367). Nothing is filed with a court from either place.
  'add_packet_paper', 'assign_discipline_action', 'attendance_follow_up', 'attendance_follow_up_student', 'attendance_letter', 'attendance_packet',
  'close_attendance_follow_up', 'complete_discipline_reminder', 'decide_attendance_letter', 'decide_discipline_request', 'decide_student_limit', 'discipline_limits',
  'draft_attendance_letter', 'email_attendance_letter', 'prepare_attendance_packet', 'record_attendance_step', 'record_letter_delivery', 'record_packet_result',
  'review_attendance_packet', 'save_attendance_letter', 'save_attendance_template', 'save_student_limit',
  // Forms any department makes (0376). A family answers in the family portal.
  'forms_home', 'form_choices', 'save_form', 'submit_form', 'form_version', 'decide_form',
  'close_form', 'remind_form', 'form_to_answer', 'send_form_answer', 'form_answers_list', 'form_answer',
  'decide_form_answer', 'form_adults', 'record_paper_answer',
  // Closing out a rental, the district's own energy numbers, transfers and teams (0373, 0374). The deposit's approval and payment stay on
  // the website (Business and Finance), and a family asks and answers in the family portal.
  'close_out_rental', 'rental_closeouts', 'propose_cancel_refund', 'energy_data_sources', 'enter_utility_bill', 'load_meter_readings',
  'transfers_overview', 'transfer_detail', 'decide_transfer', 'answer_transfer', 'enter_transfer',
  'save_transfer_seats', 'athletics_overview', 'athletic_team', 'save_athletic_team', 'save_athletic_form',
  'set_team_coach', 'set_team_player', 'record_athletic_item',
  // Devices, books and materials checked out to students (0378); a family sees its own in the family portal
  'check_out', 'check_in', 'checkout_overview', 'checkout_students', 'checkout_student', 'checkout_item',
  'record_item_loss', 'take_back_item_loss', 'start_item_count', 'count_items', 'item_count', 'close_item_count',
  'checkout_lists', 'save_material_title', 'save_material_copies', 'save_checkout_price', 'set_checkout_campus',
  // Next year, look-alike students, terms and Compare (0404 to 0407)
  'next_year_overview', 'plan_next_year', 'set_campus_feeder', 'set_next_year', 'approve_next_year', 'rehearse_next_year', 'start_next_year', 'undo_next_year',
  'registration_matches', 'same_students', 'mark_students_differ', 'save_school_term', 'remove_school_term', 'comparison_history', 'compare_students', 'finish_comparison',
  'student_schedule', 'suggest_schedule', 'place_student',
  // Courses for staff (0409)
  'staff_courses_overview', 'staff_course_edit', 'save_staff_course', 'set_staff_course_status', 'staff_course_people', 'my_staff_courses', 'staff_course', 'start_staff_course', 'do_course_step',
  // The person's own notices, marking one read, and how they want each kind (0146)
  'my_notifications', 'mark_notification_read', 'save_notification_prefs',
  // Batch 6 screens: Technology (0298). Marking an order placed and a collector's setup code stay on the website.
  'technology_app_overview', 'technology_app_supplies', 'technology_app_replacement', 'technology_app_plan_lines', 'technology_app_purchasing', 'technology_app_team',
  'technology_app_automations', 'equipment_search', 'save_device', 'it_device', 'change_device', 'it_find_devices', 'it_tickets_page', 'request_restock', 'adjust_it_stock', 'create_replacement_plan',
  'adopt_replacement_plan', 'archive_replacement_plan', 'receive_po', 'approve_department_requisition', 'return_department_requisition', 'team_locations',
  'net_overview', 'net_search', 'net_ups_list', 'net_node', 'net_ack', 'net_open_ticket',
  'net_set_maintenance', 'net_discovery_state', 'net_save_discovery_config', 'net_revoke_collector', 'net_demo_discover', 'net_discovered_list',
  'net_apply_discovered', 'net_save_sites', 'net_place_discovered', 'net_save_ups', 'cyber_overview', 'cyber_run_audit', 'cyber_set_applies', 'cyber_record_evidence', 'cyber_log_incident',
  'cyber_incident_step', 'cyber_record_training', 'cyber_update_staff_training', 'cyber_people_options', 'cyber_save_settings', 'cyber_save_app',
  'cyber_save_metric', 'cyber_clear_prohibited', 'cyber_audit_run',
  // Batch 6 screens: Business and Finance, to read (0297)
  'business_app_screen',
  // Where my pay goes (0606, 0610): the person's own bank account and numbers. The answer holds last four digits only.
  'my_numbers', 'save_my_number', 'my_w2s', 'w2_paper',
  // Board papers, policy, grievances, records and legal holds (0362 to 0364). The first three are a district's public
  // pages; the last three name the place a file goes to, and join a trustee's sign-in to the address on file.
  'public_board_screen', 'public_districts', 'public_portals', 'public_sign_in_ways', 'public_request_page', 'public_request_submit', 'public_request_status', 'ask_class_lists', 'decide_class_lists', 'match_in_student_system', 'try_sample_class_lists', 'send_grades', 'decide_grade_send', 'grade_file', 'save_student_system', 'save_student_sign_in', 'acknowledge_hold', 'add_grievance_file', 'add_hold_custodians',
  'add_my_grievance_file', 'approve_destruction', 'approve_legal_change', 'ask_trustee_question', 'assign_grievance', 'assign_legal_role',
  'board_paper', 'cancel_destruction', 'classify_records', 'confirm_copy_destroyed', 'decide_district_grievance', 'end_legal_role',
  'enter_grievance', 'enter_grievance_appeal', 'execute_destruction', 'extend_hold_scope', 'file_closed_paper', 'file_public_grievance',
  'grievance_file', 'my_grievance_file', 'my_grievance_step', 'note_grievance', 'open_closed_paper', 'place_hold',
  'propose_legal_change', 'record_grievance_hearing', 'release_closed_paper', 'release_hold', 'remove_closed_paper', 'request_destruction',
  'review_hold', 'send_grievance_back', 'set_grievance_hearing', 'set_grievance_named', 'set_policy_public', 'step_aside_from_grievance',
  'trustee_closed_paper', 'trustee_paper', 'withdraw_trustee_question', 'board_file_path', 'my_grievance_file_path', 'link_trustee_account',
  // Batch 7 screens: Board and Governance and Communications (0301), and the website's own step behind each button
  'governance_app_screen', 'core_app_screen', 'communications_app_screen', 'file_document', 'add_impact_obligation', 'answer_trustee_question', 'approve_alert_template',
  'approve_message', 'attach_item_document', 'build_board_packet', 'cancel_message', 'change_closed_record', 'confirm_posting',
  'correct_segment', 'decide_policy_finding', 'draft_message', 'draft_minutes', 'edit_minutes', 'file_closed_record',
  'file_policy', 'link_finding_revision', 'load_transcript', 'mark_item_ready', 'move_impact', 'move_policy_revision',
  'note_item_outcome', 'open_closed_record', 'place_agenda_item', 'preview_audience', 'publish_agenda', 'publish_board_packet',
  'raise_policy_finding', 'record_item_review', 'record_minutes_approval', 'record_motion', 'record_policy_action', 'record_policy_review',
  'record_trustee_training', 'reopen_agenda', 'run_policy_audit', 'save_agenda_item', 'save_agenda_section', 'save_board_meeting',
  'save_board_member', 'save_impact', 'save_law_change', 'save_mark', 'save_message_version', 'approve_message_version', 'save_alert_template', 'save_comm_audience', 'remove_comm_audience', 'save_non_business_day', 'save_obligation', 'save_policy',
  'save_policy_revision', 'save_recording', 'save_training_requirement', 'record_training', 'send_alert', 'training_pick_add', 'training_pick_remove', 'training_status_file', 'training_session_save', 'training_session_cancel', 'training_sign_up', 'training_give_up',
  'file_w4', 'i9_name_person', 'i9_section1', 'i9_section2', 'i9_supplement_b', 'i9_reopen', 'start_hire_papers', 'hire_notice_add', 'hire_notice_end', 'hire_notice_send', 'mark_new_hire_reported', 'personnel_file_add', 'personnel_file_open', 'personnel_file_take_out', 'personnel_kind_save', 'personnel_kinds_start', 'personnel_file_path', 'hr_app_application', 'hr_app_application_file', 'schedule_interview', 'update_interview', 'score_interview', 'add_application_note', 'add_reference', 'request_reference', 'record_reference',
  'training_sign_in', 'training_mark_here', 'training_session_finish', 'training_transcript_paper', 'training_roster_paper',
  'send_revision_to_board', 'set_aside_law_change', 'set_impact_policy', 'set_minutes_status', 'set_trustee_access', 'strike_mark',
  'strike_motion', 'strike_trustee_training', 'submit_message', 'verify_law_change', 'withdraw_agenda_item', 'withdraw_board_packet', 'hold_meeting',
  // Planning and Funding and Public Information screens (0300): the two readers and the website's own functions for each step
  'planning_app_screen', 'pir_app_screen', 'planning_app_record_meeting', 'pir_attach_upload', 'delegate_task', 'pf_create_plan',
  'pf_submit_plan', 'pf_revise_plan', 'pf_copy_plan_forward', 'pf_record_board_action', 'pf_save_need', 'pf_save_goal',
  'pf_save_objective', 'pf_save_strategy', 'pf_save_funding', 'pf_withdraw_funding', 'pf_save_action', 'pf_set_strategy_status',
  'pf_record_measurement', 'pf_set_addresses', 'pf_save_review_window', 'pf_save_committee', 'pf_save_committee_member', 'pf_end_committee_member',
  'pf_save_meeting', 'pf_save_priority', 'fp_save_grant', 'fp_add_amendment', 'fp_set_allocation', 'fp_save_requirement',
  'fp_activate_template', 'fp_mark_not_applicable', 'fp_link_plan', 'pf_plan_paper', 'pf_publish_plan', 'pf_unpublish_plan', 'fp_package', 'pir_intake', 'pir_assign', 'pir_update_assignment',
  'pir_cancel_assignment', 'pir_send_back', 'pir_record_event', 'pir_correct_event', 'pir_withdraw_by_rule', 'pir_update',
  'pir_note', 'pir_set_status', 'pir_certify', 'pir_save_nonbusiness_day', 'pir_remove_nonbusiness_day', 'pir_set_reading',
  'pir_search_records', 'pir_queue_search', 'pir_cancel_search', 'pir_explain_sources', 'pir_decide_suggestion', 'pir_suggest',
  'pir_review_items', 'pir_save_connector', 'pir_verify_connector', 'pir_save_source', 'pir_retire_source',
  // Release (0371): preparing and marking a set, a second person's decision, sending it, and counsel's reasons
  'pir_release', 'pir_file_path', 'pir_file_add', 'pir_file_treat', 'pir_file_remove', 'pir_mark_add',
  'pir_mark_change', 'pir_released_copy', 'pir_set_submit', 'pir_set_take_back', 'pir_save_withhold_reason', 'pir_retire_withhold_reason',
  'pir_set_decide', 'pir_deliver', 'pir_delivery_end', 'pir_set_pull_back',
  'shared_screen', 'start_enrollment_outlook', 'change_enrollment_figure', 'save_enrollment_births', 'share_enrollment_outlook',
  'save_field_report', 'sign_field_report', 'add_field_report_note', 'save_field_item', 'fix_field_item', 'close_field_item',
  'withdraw_field_item', 'add_project_file', 'save_site_meeting', 'save_site_action', 'finish_site_action', 'save_site_material',
  'add_drawing_sheet', 'share_drawing_sheet', 'add_drawing_mark', 'remove_drawing_mark', 'save_model_link', 'remove_model_link',
  'invite_contractor', 'change_contractor_access', 'resend_contractor_invite', 'save_sub_payment',
  'save_facility_need', 'close_facility_need', 'find_facility_needs', 'save_unit_cost', 'save_capital_plan', 'set_plan_money',
  'pick_plan_need', 'share_capital_plan', 'save_campus_capacity', 'save_facility_plan_part', 'remove_facility_plan_part', 'record_plan_presentation',
  'save_project_cash', 'load_schedule', 'mark_key_date', 'start_closeout', 'save_closeout_item', 'decide_closeout_item',
  'save_handover_equipment', 'hand_over_equipment',
  'start_attendance_map', 'save_attendance_area', 'remove_attendance_area', 'load_attendance_areas', 'put_away_attendance_map', 'adopt_attendance_map',
  'count_homes_into_blocks',
  // Human Resource (0570 to 0575): hiring at volume, job descriptions, contracts, pay plans and service records. Making pay rates stays on the website
  'answer_my_contract', 'answer_offer_request', 'answer_resignation', 'approve_loaded_postings', 'approve_pay_plan', 'change_applicants',
  'change_contract_season', 'close_contract_season', 'close_service_year', 'comment_job_description', 'contract_board_paper', 'contract_paper',
  'copy_pay_plan', 'decide_position', 'issue_service_record', 'job_description_paper', 'link_job_description', 'move_application',
  'open_contract_season', 'place_people', 'place_person', 'put_away_pay_plan', 'recommend_all_contracts', 'recommend_contract',
  'record_contract_board', 'record_contract_notice', 'record_paper_contract', 'remove_service_year', 'request_position', 'review_contracts',
  'save_contract_words', 'save_job_description', 'save_pay_plan', 'save_pay_plan_line', 'save_pay_stipend', 'save_service_request',
  'save_service_year', 'screen_application', 'send_contracts', 'send_resignation', 'service_record_paper', 'set_retiree', 'sign_my_job_description',
  'submit_pay_plan', 'take_back_position_request', 'take_back_resignation', 'verify_service_years',
  // Raise options, benefits sign-up and the 1095-C (0616 to 0618). The file with full numbers is made on the website only.
  'save_raise_option', 'set_raise_for_plan', 'take_out_raise_option', 'choose_raise_option', 'share_raise_option', 'save_benefit_year',
  'save_benefit_plan', 'take_out_benefit_plan', 'open_benefit_year', 'close_benefit_sign_up', 'check_benefits', 'accept_plain_benefits',
  'save_my_family', 'take_off_my_family', 'start_my_life_event', 'drop_my_choices', 'choose_my_benefit', 'send_my_benefits',
  'save_health_form_year', 'fix_health_months', 'undo_health_fixes', 'finish_health_forms', 'health_form_paper',
  // Shop (0620): a cart becomes a request that still needs approval; no money moves.
  'add_to_cart', 'buy_again', 'change_cart_line', 'send_cart',
  // A second sign-in step (0288): the person's own status, recording a code that checked out, turning it off before the
  // last app goes, the district's rule to read, and resets two administrators approve. The authenticator apps
  // themselves are added and removed through the sign-in service's own MFA API, as the person.
  'mfa_status', 'mfa_verified', 'mfa_turn_off', 'mfa_rules', 'mfa_resets_list', 'mfa_reset_request', 'mfa_reset_decide',
  // District backups (0289): status and history to read; Run now goes through the district-backup service. Keys, where
  // copies go, approvals and downloads stay on the website.
  'backup_overview',
  // Full copies and the reporting copy to read, a list shared as a spreadsheet (0368), one asset search (0369)
  'district_copies_overview', 'reporting_copy_overview', 'log_list_download', 'asset_find',
];

// The district's own services the phone may reach, as the signed-in person. Each asks the database first.
// Public Information's screens (0300) reach two routes of pir-discovery and one of pir-assist, and Release (0371) the staff route of pir-release, as the website does.
const MAY_REACH = ['wo-help', 'payment-release', 'signatures', 'wallet-pass', 'pir-discovery/run', 'pir-discovery/check', 'pir-assist/suggest', 'pir-release/staff', 'district-backup', 'teacher-draft', 'class-copies', 'picture-files/add', 'picture-files/see'];
// Addresses the phone shows for a person to copy and never calls itself: Learning's Connections screen shows the
// Claude connector's address, as the website does, for a teacher to paste into Claude.
const SHOWN_NOT_CALLED = ['mcp'];

test('the phone calls only the server functions the App may call', () => {
  const server = read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift');
  const body = server.match(/enum ServerCall[^{]*\{([\s\S]*?)\n\}/);
  assert.ok(body, 'ServerCall is missing');
  const names = [...body[1].matchAll(/^\s*case\s+(.+)$/gm)]
    .flatMap((m) => m[1].split(',').map((s) => s.trim()).filter(Boolean));
  assert.ok(names.length >= 8, 'the server functions were not found');
  for (const name of names) assert.ok(MAY_CALL.includes(name), `${name} is not a function the App may call`);
  // Every one of them is a function the database really publishes, once the answers migration is in.
  const surface = JSON.parse(read('core/tests/api_surface.json'));
  const published = new Set(JSON.stringify(surface).match(/[a-z_][a-z0-9_]*/g));
  const arriving = new Set(['my_answers', 'answer_step']);
  for (const name of names) {
    assert.ok(published.has(name) || arriving.has(name), `${name} is not a published server function`);
  }
});

test('the phone reaches only the district services it may, and each one exists', () => {
  const help = read('ios/Packages/K12StackCore/Sources/K12StackCore/Help.swift');
  const body = help.match(/enum EdgeFunction[^{]*\{([\s\S]*?)\n\}/);
  assert.ok(body, 'EdgeFunction is missing');
  const names = [...body[1].matchAll(/case\s+\w+\s*=\s*"([^"]+)"/g)].map((m) => m[1]);
  assert.deepEqual(names, MAY_REACH);
  for (const name of names) {
    assert.ok(existsSync(join(root, 'supabase', 'functions', name.split('/')[0], 'index.ts')), `${name} is not a service in this repository`);
  }
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    const reached = [...text.matchAll(/functions\/v1\/([a-z-]+)/g)].map((m) => m[1])
      .filter((name) => !(file.endsWith('/LearningScreens.swift') && SHOWN_NOT_CALLED.includes(name)));
    assert.deepEqual(reached, [], `${file} names a service directly instead of through EdgeFunction`);
  }
});

test('Spanish is offered, and the microphone, speech and camera say why they are asked for', () => {
  const plist = read('ios/Config/Info.plist');
  assert.ok(/<key>CFBundleLocalizations<\/key>\s*<array>\s*<string>en<\/string>\s*<string>es<\/string>/.test(plist), 'Info.plist must list English and Spanish');
  for (const key of ['NSMicrophoneUsageDescription', 'NSSpeechRecognitionUsageDescription', 'NSCameraUsageDescription']) {
    assert.ok(new RegExp(`<key>${key}</key>\\s*<string>[^<]{20,}</string>`).test(plist), `${key} must say why`);
  }
  const strings = JSON.parse(read('ios/K12Stack/Resources/Localizable.xcstrings'));
  const translated = Object.values(strings.strings).filter((s) => s.localizations?.es?.stringUnit?.value).length;
  assert.ok(translated >= 150, 'the app\'s own words are in Spanish');
  // A Spanish note is kept with its English, so every reader of the work order can follow it.
  assert.ok(/NoteText\.forWorkOrder\(english:/.test(read('ios/K12Stack/Views/NoteComposer.swift')));
});

test('the network is reached in one place only', () => {
  for (const file of sourceSwift) {
    if (file.endsWith('/Services/Backend.swift')) continue;
    const text = readFileSync(file, 'utf8');
    assert.ok(!/URLSession\b|\.data\(for:|\.dataTask\(/.test(text), `${file} talks to the network outside Backend`);
  }
  const backend = read('ios/K12Stack/Services/Backend.swift');
  assert.ok(/URLSessionConfiguration\.ephemeral/.test(backend), 'Backend must not cache replies on the phone');
});

test('the phone reads no table: everything comes from a server function', () => {
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    const tables = [...text.matchAll(/rest\/v1\/([a-z_]+)/g)].map((m) => m[1]).filter((t) => t !== 'rpc');
    assert.deepEqual(tables, [], `${file} reads a table`);
  }
});

test('Apple Intelligence asks the district first and never sends what was said', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  assert.ok(/districtRefusal\(\.navigate\)/.test(ai) && /districtRefusal\(\.troubleshoot\)/.test(ai), 'each use asks ai_check first');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/Navigate.swift');
  const args = core.match(/func checkArgs[\s\S]*?\n    \}/);
  assert.ok(args, 'checkArgs is missing');
  assert.ok(!/said|sentence|prompt|title|detail/.test(args[0]), 'the check must not carry what the person said');
  const vendors = read('supabase/seed/demo_learning.sql');
  assert.ok(vendors.includes(`'Apple Intelligence on this device'`), 'the demo district approves the phone model by name');
  assert.ok(core.includes('"Apple Intelligence on this device"'), 'the phone asks under the approved name');
});

test('every on-device use asks the district first, and a read-out names no work item', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  const ask = ai.match(/private static func ask\([\s\S]*?\n    \}/);
  assert.ok(ask && /districtRefusal\(use\)/.test(ask[0]), 'the shared ask checks the district for its use');
  for (const use of ['help', 'tidyNote', 'translate', 'summarize'])
    assert.ok(new RegExp(`ask\\(\\.${use}\\b`).test(ai), `${use} goes through the shared ask`);
  const answers = ai.match(/static func answers\([\s\S]*?\n    \}/);
  assert.ok(answers && /districtRefusal\(\.ask\)/.test(answers[0]), 'looking up answers checks the district first');
  assert.ok(!/LanguageModelSession\(/.test(ai.replace(ask[0], '').replace(/static func (destination|troubleshootingIdeas|answers)[\s\S]*?\n    \}/g, '')),
    'no other place starts the phone model without the check');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/PhoneAI.swift');
  const spoken = core.match(/static func waitingSpoken[\s\S]*?\n    \}/);
  assert.ok(spoken && !/\.title|\.detail/.test(spoken[0]), 'what is read aloud for the waiting list carries counts and areas, not titles');
  assert.ok(/let spoken = PhoneSummary\.waitingSpoken/.test(ai), 'the waiting list read-out always speaks the counts');
});

test('Apple Intelligence only looks answers up, as the person, by a key they were offered', () => {
  const ai = read('ios/K12Stack/Services/AppleIntelligence.swift');
  const tool = ai.match(/struct LookUpAnswer: Tool \{[\s\S]*?\n\}/);
  assert.ok(tool, 'the lookup tool is missing');
  assert.ok(/PhoneAsk\.key\(arguments\.key, among: offers\)/.test(tool[0]), 'an unknown key is not looked up');
  assert.ok(/assistant\.open\(\.answer,/.test(tool[0]) && !/\.process|send\(|submit/.test(tool[0]), 'the tool only reads answers');
  assert.ok(/PhoneAsk\.toolText\(turn\)/.test(tool[0]), 'the model reads back only the screen\'s words');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/PhoneAsk.swift');
  assert.ok(/reply\.isPrivate[\s\S]{0,80}reply\.quiet/.test(core), 'a private answer gives the model no amounts');
});

test('records open in the app from Siri and Spotlight, as the person, with no requester\'s words', () => {
  const ent = read('ios/K12Stack/Intents/RecordEntities.swift');
  for (const name of ['OpenWorkOrderIntent', 'OpenITTicketIntent', 'OpenCampusIntent']) {
    const body = ent.split(new RegExp(`struct ${name}: OpenIntent \\{`))[1].split(/\n\}\n/)[0];
    assert.ok(/authenticationPolicy[^\n]*\.requiresAuthentication/.test(body), `${name} can run on a locked phone`);
    assert.ok(/OpenURLIntent\(AppLink\./.test(body), `${name} opens only the app's own link`);
  }
  assert.ok(/SpotlightEntry\.entries\(orders:/.test(ent) && /SpotlightEntry\.entries\(tickets:/.test(ent) && /SpotlightEntry\.entries\(campuses:/.test(ent),
    'entities are made from the Spotlight entries, which carry no titles or names');
  assert.ok(!/\.title\b(?!:)/.test(ent.replace(/entry\.title/g, '')), 'no record title goes into an entity');
});

test('a campus opens Apple Maps from its own record, and only a manager changes it', () => {
  const dir = read('ios/K12Stack/Services/Directions.swift');
  assert.ok(/campus\.mapsURL/.test(dir) && /openInMaps/.test(dir), 'directions go to Apple Maps');
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/WorkOrders.swift');
  assert.ok(/https:\/\/maps\.apple\.com\//.test(core), 'the address link is Apple Maps');
  const sql = read('supabase/migrations/0233_campus_addresses.sql');
  assert.ok(/_campus_address_editor\(me, r\.owner_stack\)/.test(sql) && /write_audit\('facilities\.campus\.address'/.test(sql),
    'the server decides who may change an address, and records it');
});

test('every Siri shortcut needs an unlocked phone and none opens the app', () => {
  let found = 0;
  for (const file of appSwift) {
    const text = readFileSync(file, 'utf8');
    const parts = text.split(/\bstruct\s+(\w+)\s*:\s*AppIntent\b/);
    for (let i = 1; i < parts.length; i += 2) {
      found += 1;
      const name = parts[i];
      const body = parts[i + 1].split(/\n\}\n/)[0];
      assert.ok(/authenticationPolicy[^\n]*\.requiresAuthentication/.test(body), `${name} can run on a locked phone`);
      assert.ok(!/openAppWhenRun/.test(body), `${name} opens the app`);
    }
  }
  assert.ok(found >= 4, 'the Siri shortcuts are missing');
});

test('Siri knows at most ten shortcuts, each with the app name, and a work order asks which kind first', () => {
  // Apple allows an app ten App Shortcuts; an eleventh fails the build (Core 0228, docs/design/voice.md).
  const text = read('ios/K12Stack/Intents/Intents.swift');
  const provider = text.slice(text.indexOf('struct K12StackShortcuts'));
  const shortcuts = provider.split('AppShortcut(').slice(1);
  assert.ok(shortcuts.length >= 4 && shortcuts.length <= 10, `${shortcuts.length} App Shortcuts: Apple allows ten`);
  for (const one of shortcuts) {
    const phrases = [...one.matchAll(/^\s*"(.*)",$/gm)].map((m) => m[1]);
    assert.ok(phrases.length > 0, 'a shortcut has no phrases');
    for (const phrase of phrases) {
      assert.ok(phrase.includes('\\(.applicationName)'), `"${phrase}" does not name the app`);
      assert.ok((phrase.match(/\\\(\\\./g) || []).length <= 1, `"${phrase}" holds more than one parameter`);
    }
  }
  const ask = read('ios/K12Stack/Intents/AskAbout.swift');
  const submit = ask.slice(ask.indexOf('struct SubmitWorkOrderIntent'));
  assert.ok(submit.indexOf('var kind') < submit.indexOf('var problem'), 'the kind of work order is asked before the problem');
  assert.ok(/maintenance or a technology work order/.test(submit), 'Siri asks whether it is maintenance or technology');
});

test('a request is sent by voice only after the read-back is confirmed', () => {
  const text = read('ios/K12Stack/Intents/Conversation.swift');
  const confirm = text.indexOf('requestConfirmation(');
  const send = text.indexOf('assistant.send(');
  const waits = text.indexOf('try await confirm(');
  assert.ok(confirm > 0 && waits > 0 && send > waits, 'the send must come after the confirmation');
  assert.ok(!/try\?\s*await confirm\(/.test(text), 'a refused confirmation must stop the request');
  assert.equal(text.split('assistant.send(').length - 1, 1, 'there is one place a voice request is sent');
  for (const file of appSwift) {
    if (file.endsWith('/Intents/Conversation.swift') || file.endsWith('/App/AppModel.swift')) continue;
    assert.ok(!/\.send\(\s*pending|assistant\.send\(/.test(readFileSync(file, 'utf8')), `${file} sends a request`);
  }
});

test('no address, key or team is committed, and the generated project is not', () => {
  const config = read('ios/Config/Signing.xcconfig');
  for (const name of ['K12STACK_TEAM_ID', 'K12_SERVER_URL', 'K12_SERVER_KEY', 'K12_WEB_URL',
    'K12_DEMO_SERVER_URL', 'K12_DEMO_SERVER_KEY', 'K12_DEMO_WEB_URL']) {
    assert.ok(new RegExp(`^${name} =\\s*$`, 'm').test(config), `${name} must be empty in the repository`);
  }
  assert.ok(!existsSync(join(ios, 'K12Stack.xcodeproj')), 'the Xcode project is generated, not committed');
  for (const file of sourceSwift) {
    const text = readFileSync(file, 'utf8');
    assert.ok(!/supabase\.co\b/.test(text), `${file} names a server`);
  }
});

test('the session is kept in the Keychain and nowhere else', () => {
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/UserDefaults/.test(text)) {
      assert.ok(file.endsWith('/Services/LocalSettings.swift'), `${file} writes settings outside LocalSettings`);
      assert.ok(!/accessToken|refreshToken|SessionTokens/.test(text), 'a session must never be in UserDefaults');
    }
  }
  const keychain = read('ios/K12Stack/Services/KeychainStore.swift');
  assert.ok(/kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly/.test(keychain), 'the session must stay on this device');
});

test('the cloud builds start by hand and carry no secret', () => {
  const codemagic = read('codemagic.yaml');
  const workflows = codemagic.split(/\n  (?=[a-z][a-z-]*:\n)/).slice(1);
  assert.ok(workflows.length >= 2);
  for (const flow of workflows) assert.ok(/triggering:\s*\n\s*events: \[\]/.test(flow), 'a Codemagic workflow would start by itself');
  const actions = read('.github/workflows/ios.yml');
  assert.ok(!/secrets\./.test(actions), 'the iOS check must need no secret');
  assert.ok(/CODE_SIGNING_ALLOWED=NO/.test(actions), 'the iOS check must not sign');
});

test('the encryption answer in Info.plist still matches the code', () => {
  // The owner answered Apple's question "None of the algorithms mentioned above", so Info.plist says false.
  // That holds while the app uses only the system's HTTPS, the Keychain and a SHA-256 hash for sign-in.
  const plist = read('ios/Config/Info.plist');
  assert.ok(/<key>ITSAppUsesNonExemptEncryption<\/key>\s*<false\/>/.test(plist), 'Info.plist must carry the encryption answer');
  for (const file of sourceSwift) {
    const text = code(readFileSync(file, 'utf8'));
    assert.ok(!/import CommonCrypto|\bAES\b|ChaChaPoly|SecKeyCreateEncryptedData|SecKeyEncrypt|\bCCCrypt\b/.test(text),
      `${file} adds its own encryption: ask the owner to answer Apple's encryption question again before shipping`);
    if (/import CryptoKit/.test(text)) {
      const uses = text.match(/\b(SHA256|SHA384|SHA512|Insecure|AES|ChaChaPoly|HMAC|P256|P384|P521|Curve25519|HKDF)\b/g) || [];
      // A P-256 signing key that proves who is releasing a payment is authentication, which Apple's export
      // question leaves out of "encryption"; key agreement or anything that hides data would not be.
      const signingOnly = (u) => u === 'P256' && !/P256\.KeyAgreement|SharedSecret/.test(text)
        && /SecureEnclave\.P256\.Signing/.test(text);
      for (const u of uses) assert.ok(/^SHA(256|384|512)$/.test(u) || signingOnly(u), `${file} uses CryptoKit ${u}: the encryption answer needs a fresh look`);
    }
  }
});

test('mileage tracking is the person\'s choice and the route never leaves the phone', () => {
  // A route is read in one place, and that place never talks to the server.
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/CLLocationManager\b/.test(text)) {
      // ArrivalWatcher asks for permission and watches campus circles; it never reads where the phone is.
      if (file.endsWith('/Services/ArrivalWatcher.swift')) {
        assert.ok(!/\.location\b|startUpdatingLocation|requestLocation|CLLocationUpdate/.test(text), 'ArrivalWatcher must not read where the phone is');
        continue;
      }
      // PhonePlace asks once, for one clock-in, when the district compares clock-ins with its listed places (0320).
      // It never watches or keeps a place, and only the clock-in card and Add a place ask it.
      if (file.endsWith('/Services/PhonePlace.swift')) {
        assert.ok(!/startUpdatingLocation|CLLocationUpdate|startMonitoring|allowsBackgroundLocationUpdates|requestAlwaysAuthorization|UserDefaults|FileManager|write\(/.test(text),
          'PhonePlace asks where the phone is once and keeps nothing');
        assert.ok(!/backend|Backend|ServerCall|\.call\(/.test(text), 'PhonePlace must not talk to the server');
        const callers = appSwift.filter((f) => code(readFileSync(f, 'utf8')).includes('PhonePlace.shared.now()')).map((f) => f.split('/').pop());
        assert.deepEqual(callers, ['TimeScreensViews.swift']);
        continue;
      }
      assert.ok(file.endsWith('/Services/MileageTracker.swift'), `${file} reads the phone's location outside MileageTracker`);
      assert.ok(!/backend|Backend|ServerCall|\.call\(/.test(text), 'MileageTracker must not talk to the server');
    }
  }
  // What is sent for a day: its date, its miles and a description. Nothing that says where.
  const core = read('ios/Packages/K12StackCore/Sources/K12StackCore/Mileage.swift');
  const args = core.match(/static func args\(for day[\s\S]*?\n    \}/);
  assert.ok(args, 'MileageReview.args is missing');
  const keys = [...args[0].matchAll(/"(p_[a-z_]+)"/g)].map((m) => m[1]);
  assert.deepEqual(keys, ['p_on', 'p_miles', 'p_description']);
  assert.ok(!/lat|lon|place|from|to:/.test(args[0].replace(/claimed\(countsCommute/g, '')), 'a day must not carry where the driving was');
  // Places and trips are PII: nothing in the mileage code hands them to an outside service (no map tiles,
  // no geocoding, no network of its own). The only thing sent is the approved day above, to the district's server.
  for (const file of ['ios/K12Stack/Services/MileageTracker.swift', 'ios/K12Stack/Services/MileageStore.swift',
    'ios/K12Stack/Views/MileageView.swift', 'ios/Packages/K12StackCore/Sources/K12StackCore/Mileage.swift']) {
    const text = code(read(file));
    assert.ok(!/import MapKit|\bMap\(|CLGeocoder|MKLocalSearch|MKDirections|URLSession|URLRequest|openURL|maps\.apple/.test(text),
      `${file} must not send a place or a trip to an outside service`);
  }
  // Off until the person turns it on.
  const store = read('ios/K12Stack/Services/MileageStore.swift');
  assert.ok(/var enabled = false/.test(store), 'mileage tracking must start off');
  assert.ok(/completeFileProtectionUntilFirstUserAuthentication/.test(store) && /isExcludedFromBackup = true/.test(store),
    'trips are protected by the passcode and left out of backups');
  // The phone says why it asks, and may track in the background only for this.
  const plist = read('ios/Config/Info.plist');
  for (const key of ['NSLocationWhenInUseUsageDescription', 'NSLocationAlwaysAndWhenInUseUsageDescription']) {
    assert.ok(plist.includes(`<key>${key}</key>`), `Info.plist must say why it asks (${key})`);
  }
  assert.ok(/<key>UIBackgroundModes<\/key>\s*<array>(\s*<string>\w+<\/string>)*\s*<string>location<\/string>/.test(plist), 'background location is declared');
});

test('sharing location with supervisors is the person\'s choice, never from home, and only through one call', () => {
  // Thomas, Dec 15: supervisors see their staff on a map, for those who turned location on (Core 0232).
  const store = read('ios/K12Stack/Services/MileageStore.swift');
  assert.ok(/var sharing = false/.test(store), 'sharing must start off');
  // A position leaves the phone in one place, AppModel, and only through LocationSharePolicy, which never sends one
  // from inside the person's home.
  for (const file of appSwift) {
    const text = code(readFileSync(file, 'utf8'));
    if (/\.share_my_location\b/.test(text)) {
      assert.ok(file.endsWith('/App/AppModel.swift'), `${file} sends a position outside AppModel`);
      assert.ok(/LocationSharePolicy\.step\(/.test(text) && /LocationSharePolicy\.args\(/.test(text),
        'a position is sent only as LocationSharePolicy decides');
    }
  }
  const policy = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/LocationShare.swift'));
  assert.ok(/home\.contains\(point\)/.test(policy) && /return last\?\.cleared == true \? \.skip : \.clear/.test(policy),
    'at home the phone takes the position back and sends nothing');
  const args = policy.match(/static func args\(_ step[\s\S]*?\n    \}/);
  assert.ok(args, 'LocationSharePolicy.args is missing');
  assert.deepEqual([...args[0].matchAll(/"(p_[a-z_]+)"/g)].map((m) => m[1]), ['p_lat', 'p_lon', 'p_accuracy']);
  // Turned on only from the person's own switch, after a confirmation that says who will see it.
  const sharingView = code(read('ios/K12Stack/Views/LocationSharingView.swift'));
  assert.ok(/confirmationDialog/.test(sharingView) && /whoSees/.test(sharingView), 'turning sharing on is confirmed, with who sees it');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.equal((model.match(/mileage\.setSharing\(true\)/g) || []).length, 0, 'nothing turns sharing on but the person\'s switch');
  assert.ok(/stopSharingBeforeLeaving\(\)\s*\n\s*mileage\.deleteEverything\(\)/.test(model), 'signing out stops sharing first');
  // Always in view while it is on.
  assert.ok(/mileage\.sharing/.test(code(read('ios/K12Stack/Views/HomeView.swift'))), 'the home screen shows when location is shared');
  // The map: drawn by Apple Maps on the phone, with no geocoding, search or network of its own.
  for (const file of ['ios/K12Stack/Views/StaffMapView.swift', 'ios/K12Stack/Views/LocationSharingView.swift',
    'ios/Packages/K12StackCore/Sources/K12StackCore/LocationShare.swift']) {
    assert.ok(!/CLGeocoder|MKLocalSearch|MKDirections|URLSession|URLRequest|openURL|maps\.apple/.test(code(read(file))),
      `${file} must not hand a position to an outside service`);
  }
});

test('every screen shares the glass look, and it turns solid when transparency is turned down', () => {
  const glass = code(read('ios/K12Stack/Views/Glass.swift'));
  for (const setting of ['accessibilityReduceTransparency', 'colorSchemeContrast']) {
    assert.ok(glass.includes(setting), `Glass.swift must follow ${setting}`);
  }
  for (const file of sourceSwift.filter((f) => f.includes('/Views/'))) {
    const text = code(readFileSync(file, 'utf8'));
    if (/\b(List|Form) \{/.test(text)) assert.ok(text.includes('.glassList()'), `${file} has a list without the shared look`);
    assert.ok(!/secondarySystemBackground/.test(text) || file.endsWith('Glass.swift'), `${file} draws its own card: use .pane()`);
  }
});

test('the brand opening never holds anything up and follows Reduce Motion', () => {
  const view = code(read('ios/K12Stack/Views/OpeningView.swift'));
  assert.ok(view.includes('.allowsHitTesting(false)'), 'a tap goes straight through the drawn opening');
  assert.ok(view.includes('.accessibilityHidden(true)'), 'VoiceOver never sees the opening');
  assert.ok(/isReduceMotionEnabled/.test(view), 'Reduce Motion gets the still version');
  assert.ok(!/Image\(|URLSession|Bundle\.main\.url|\.mp4\b|\.mov\b|Lottie|SceneKit/.test(view), 'the drawn opening, which stands in for the film, has nothing to load or license');
  const film = code(read('ios/K12Stack/Views/OpeningFilmView.swift'));
  assert.ok(film.includes('.onTapGesture(perform: onSkip)'), 'a tap ends the film');
  assert.ok(film.includes('.allowsHitTesting(!voiceOver && !switchControl)') && film.includes('.accessibilityHidden(true)'), 'VoiceOver and Switch Control use the app under the film');
  assert.ok(film.includes('player.isMuted = true') && film.includes('player.allowsExternalPlayback = false'), 'the film makes no sound and never plays on a TV');
  assert.ok(film.includes('Bundle.main.url(forResource: "OpeningFilm"') && !/URLSession|https?:|Lottie/.test(film), 'the film is inside the app: nothing is downloaded');
  assert.ok(/onUnplayable\(\)/.test(film), 'a film that cannot start gives way to the drawn opening');
  const bytes = (p) => statSync(join(ios, 'K12Stack', 'Resources', p)).size;
  assert.ok(bytes('OpeningFilm.mp4') < 6_000_000, 'the film stays small');
  assert.ok(bytes('Assets.xcassets/OpeningStill.imageset/OpeningStill.jpg') < 700_000, 'the still picture stays small');
  const root = code(read('ios/K12Stack/App/K12StackApp.swift'));
  assert.ok(/\.frame\(maxWidth: \.infinity, maxHeight: \.infinity\)\s*\.overlay \{\s*switch opening \{/.test(root),
    'the opening lies over the whole screen, not over the few words shown while the app loads');
  assert.ok(/ZStack \{\s*switch model\.phase \{/.test(root), 'the opening is one view over every screen, so its film does not start over when the app has loaded');
  assert.ok(/onOpenURL[\s\S]*OpeningGate\.cameForSomething = true/.test(root), 'a link skips the opening');
  assert.ok(/onChange\(of: model\.path\)[\s\S]*endOpening\(\)/.test(root), 'a shortcut or Siri moving to a screen ends the opening');
  assert.ok(/phase == \.background[\s\S]*OpeningGate\.cameForSomething = false[\s\S]*styleOnReturn\(away:/.test(root), 'the opening plays again when the person comes back');
  assert.ok(/private func endOpening\(\) \{\s*OpeningGate\.cameForSomething = true/.test(root), 'coming back for something skips it');
  const tracker = code(read('ios/K12Stack/Services/MileageTracker.swift'));
  assert.ok(/didReceive[\s\S]*OpeningGate\.cameForSomething = true/.test(tracker), 'a notification skips the opening');
  const plan = read('ios/Packages/K12StackCore/Sources/K12StackCore/Opening.swift');
  const pace = Number(/static let pace: Double = ([\d.]+)/.exec(plan)?.[1]);
  const beats = [...plan.matchAll(/case \.animated: ([\d.]+) \* pace/g)].map((m) => Number(m[1]));
  const length = beats.reduce((a, b) => a + b, 0) * pace;
  assert.equal(beats.length, 2, 'the fade start and the fade length');
  assert.ok(length > 0 && length <= 3, `the drawn opening lasts three seconds at most (${length})`);
  const filmBeats = [...plan.matchAll(/case \.film: ([\d.]+)$/gm)].map((m) => Number(m[1]));
  assert.equal(filmBeats.reduce((a, b) => a + b, 0), 5, 'the film lasts five seconds, as the owner asked');
  const wait = Number(/static let longestWait: TimeInterval = ([\d.]+)/.exec(plan)?.[1]);
  assert.ok(wait > 0 && wait <= 2, 'it waits for the app two seconds at most');
  const quick = Number(/static let quickSwitch: TimeInterval = ([\d.]+)/.exec(plan)?.[1]);
  assert.ok(quick > 0, 'a quick switch away and back skips it');
});

test('the widget and the Lock Screen show counts and a work order number, never what it is about', () => {
  const glance = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Glance.swift'));
  const fields = [...glance.matchAll(/^\s+public var (\w+): /gm)].map((m) => m[1]);
  for (const field of fields.slice(0, 5)) assert.ok(['waiting', 'openWorkOrders', 'dueSoon', 'hasWorkOrders', 'updated'].includes(field), `the widget file holds ${field}`);
  const shared = code(read('ios/K12Stack/Shared/JobActivity.swift'));
  assert.ok(!/title|requester|note|detail/i.test(shared.replace(/\/\/.*$/gm, '')), 'the Lock Screen job carries no title, name or note');
  for (const file of swift.filter((f) => f.includes('/K12StackWidgets/'))) {
    const text = readFileSync(file, 'utf8');
    assert.ok(!/URLSession|Backend|Keychain|supabase/i.test(text), `${file} must not reach the server or the sign-in`);
  }
  // The signed TestFlight build stays on project.yml until the widget's identifiers are registered.
  assert.ok(/xcodegen generate\s*$/m.test(read('codemagic.yaml')) || /cd ios && xcodegen generate\n/.test(read('codemagic.yaml')), 'the signed build is unchanged');
  assert.ok(/--spec project-widgets\.yml/.test(read('.github/workflows/ios.yml')), 'the unsigned build compiles the widget');
  // The app's own links only move between screens: nothing in them approves, sends or signs in.
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const follow = /private func follow\(_ link: AppLink\) \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(follow && !/await|backend|act\(/.test(follow), 'a link only changes the screen');
});

test('the scanner sends only a tag or a serial, and matches invoices on the phone', () => {
  const view = code(read('ios/K12Stack/Views/ScanView.swift'));
  assert.ok(/model\.asset\(code:/.test(view) && /invoice\.match\(in: model\.work\)/.test(view));
  assert.ok(!/backend|URLSession/.test(view), 'the scanner talks to the server only through the app model');
  assert.ok(/clientRef = UUID\(\)\.uuidString/.test(view), 'one reference per new work order form, so sending twice opens one');
});

test('approving from a notification needs the phone unlocked and a clean pass, and says nothing private', () => {
  const notifier = code(read('ios/K12Stack/Services/ApprovalNotifier.swift'));
  assert.ok(/approveAction[\s\S]*options: \[\.authenticationRequired\]/.test(notifier), 'Approve asks for Face ID, Touch ID or the passcode');
  assert.ok(/ApprovalAlerts\.outcome\(item: item, review: review\)/.test(notifier), 'the item and its checks are read fresh before approving');
  assert.ok(!/decline_|deny_|decide_requisition/.test(notifier), 'a notification never declines, denies or sends back');
  const alerts = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/ApprovalAlerts.swift'));
  assert.ok(!/item\.(title|detail)/.test(alerts), 'the notification never shows a to-do\'s own words');
  const plist = read('ios/Config/Info.plist');
  assert.ok(/BGTaskSchedulerPermittedIdentifiers[\s\S]*org\.k12stack\.app\.refresh/.test(plist));
});

test('offline, only work order changes wait, kept locked on the phone and gone at sign-out', () => {
  const outbox = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Offline.swift'));
  const mayWait = /public static func mayWait[\s\S]*?\n    \}/.exec(outbox)?.[0] ?? '';
  assert.ok(/case \.update_work_order/.test(mayWait) && /case \.create_work_order/.test(mayWait) && /default:\s*return false/.test(mayWait),
    'only work order changes may wait for a signal');
  assert.ok(!/approve|deny|decide|invoice|requisition|absence|issue_part|mileage|expense/.test(mayWait), 'money and approvals never wait');
  assert.ok(/p_client_ref/.test(mayWait), 'a new work order waits only with its own reference, so it is never made twice');
  const store = code(read('ios/K12Stack/Services/OfflineStore.swift'));
  assert.ok(/\.completeFileProtection/.test(store) && /isExcludedFromBackup = true/.test(store), 'kept locked and out of backups');
  assert.ok(!/UserDefaults|URLSession/.test(store));
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  for (const name of ['func leavePerson', 'func forgetServer']) {
    const body = new RegExp(`${name}\\(\\) async \\{([\\s\\S]*?)\\n    \\}`).exec(model)?.[1] ?? '';
    assert.ok(/OfflineStore\.forgetAll\(\)/.test(body), `${name} leaves nothing offline behind`);
  }
});

test('Spotlight finds work orders by number and campuses by name, and nothing anyone wrote', () => {
  const entries = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Spotlight.swift'));
  assert.ok(!/order\.(title|detail|note|assignee|assignedTo|room|assetName)\b/.test(entries),
    'a work order\'s own words and people\'s names stay out of Spotlight');
  const index = code(read('ios/K12Stack/Services/SpotlightIndex.swift'));
  assert.ok(/protectionClass: \.complete/.test(index), 'the index is readable only while the phone is unlocked');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  for (const name of ['func leavePerson', 'func forgetServer']) {
    const body = new RegExp(`${name}\\(\\) async \\{([\\s\\S]*?)\\n    \\}`).exec(model)?.[1] ?? '';
    assert.ok(/SpotlightIndex\.clear\(\)/.test(body), `${name} empties Spotlight`);
  }
});

test('a shared photo is redrawn on the phone and the Share sheet sends nothing itself', () => {
  const shared = code(read('ios/K12Stack/Shared/SharedPhoto.swift'));
  assert.ok(/CGImageSourceCreateThumbnailAtIndex/.test(shared), 'the photo is redrawn smaller, so its place and camera stay behind');
  assert.ok(/\.completeFileProtection/.test(shared), 'the waiting photo is readable only while the phone is unlocked');
  const share = files(join(ios, 'K12StackShare'), '.swift').map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(share.length > 0, 'the Share extension is missing');
  assert.ok(!/Backend|ServerCall|URLSession|Keychain|SessionTokens/.test(share), 'the Share extension holds no sign-in and sends nothing');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func pickUpSharedPhoto\(\)[\s\S]*?guard phase == \.ready/.test(model), 'a shared photo waits until the person is signed in');
  const body = /func leavePerson\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/SharedPhoto\.forget\(\)/.test(body), 'signing out drops a waiting photo');
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  assert.ok(/photoBucket = "work-order-photos"/.test(server), 'photos go only to the private work order bucket');
  assert.ok(/guard Self\.isPhotoPath\(path\)/.test(server), 'only a path the server handed out is stored or read');
});

test('an arrival sends only the work order number, starts off, and stops on sign-out', () => {
  const arrival = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Arrival.swift'));
  assert.ok(/static func args\([^)]*\)[^{]*\{\s*\.object\(\["p_id":[^\]]*\]\)/.test(arrival), 'an arrival carries the work order number and nothing else');
  const watcher = code(read('ios/K12Stack/Services/ArrivalWatcher.swift'));
  const calls = [...watcher.matchAll(/\.call\(\.(\w+)/g)].map((m) => m[1]);
  assert.deepEqual([...new Set(calls)], ['work_order_arrived'], 'the watcher sends only the arrival');
  assert.ok(/\.call\(\.work_order_arrived, ArrivalPlan\.args\(id\)\)/.test(watcher), 'no place leaves the phone');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/var arrivalNoticesOn = false/.test(model), 'arrival notices start off');
  const body = /func leavePerson\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/ArrivalWatcher\.shared\.stop\(\)/.test(body), 'signing out stops watching for arrivals');
  const settings = code(read('ios/K12Stack/Views/SettingsView.swift'));
  assert.ok(/confirmationDialog\([\s\S]*?ArrivalPlan\.disclosure/.test(settings), 'the person reads what is sent before turning it on');
});

test('the Apple Watch holds no sign-in, reaches no server, and approves only on a clean pass the person turned on', () => {
  const watch = files(join(ios, 'K12StackWatch'), '.swift').map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(watch.length > 0, 'the Watch app is missing');
  assert.ok(!/Backend|ServerCall|URLSession|URLRequest|Keychain|SessionTokens|UserDefaults|FileManager/.test(watch),
    'the watch holds no sign-in, saves nothing and talks only to the iPhone');
  const link = code(read('ios/K12Stack/Services/WatchLink.swift'));
  assert.ok(/guard LocalSettings\.watchApprovals else \{ return \.approvalsOff \}/.test(link), 'watch approvals are off until the person turns them on');
  assert.ok(/ApprovalNotifier\.approveChecked\(itemID: item\)/.test(link), 'a watch approval goes through the same fresh clean-pass check as a notification');
  assert.ok(/WatchDesk\.change\(for: ask\)/.test(link), 'only a well-formed start or close is sent');
  const settings = read('ios/K12Stack/Services/LocalSettings.swift');
  assert.ok(/var watchApprovals: Bool \{\s*get \{ store\.bool\(/.test(settings), 'watch approvals start off');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const body = /func leavePerson\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/LocalSettings\.watchApprovals = false/.test(body), 'signing out turns watch approvals off');
});

test('a guided answer shows who is on first, and a nudge is confirmed and stays inside K12 Stack', () => {
  const steps = code(read('ios/K12Stack/Views/GuidedSteps.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(steps), 'the steps view reaches the server only through the model');
  assert.ok(/confirmationDialog/.test(steps) && /Button\("Nudge"\) \{ Task \{ await nudge\(step\) \} \}/.test(steps),
    'a nudge is sent only after the person confirms it');
  assert.ok(/NavigationLink\(value: Route\.decide\(item\)\)/.test(steps), 'the person\'s own step opens the decision card');
  const replies = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Replies.swift'));
  assert.ok(/No email is sent\./.test(replies), 'the confirmation says no email is sent');
  assert.ok(/\.object\(\["p_source": \.string\(nudge\.source\), "p_ref": \.string\(nudge\.ref\)\]\)/.test(replies),
    'a nudge carries only which step, never any words');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func nudge\(_ step: GuidedStep\)[\s\S]*?backend\.call\(\.nudge_step, args\)/.test(model), 'one call asks the owner');
  const migration = read('supabase/migrations/0249_guided_pay_apps.sql');
  assert.ok(/'capital\.pay_app_nudge'[\s\S]*?'\{inapp\}'/.test(migration), 'the nudge topic sends no email by default');
});

test('a document goes only to the district bucket, and nothing is entered or sent until the person confirms it', () => {
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  assert.ok(/documentBucket = "district-documents"/.test(server), 'documents go only to the private district bucket');
  assert.ok(/guard Self\.isDocumentPath\(path\)/.test(server), 'only a path the server handed out is stored');
  const views = code(read('ios/K12Stack/Views/UploadViews.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(views), 'the upload screens reach the server only through the model');
  assert.equal((views.match(/confirmationDialog/g) ?? []).length, 2, 'a pay application and an invoice each ask before sending');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func storeDocument[\s\S]*?backend\.call\(\.document_upload_path[\s\S]*?backend\.uploadDocument/.test(model),
    'the server names the place before the file is stored');
  // A requisition from a quote opens in the conversation, so the stack's checks show before the person sends it.
  assert.ok(/func startRequisition[\s\S]*?assistant\.open\(\.process, key: QuoteForm\.process/.test(model));
  const migration = read('supabase/migrations/0250_phone_uploads.sql');
  assert.ok(/'finance\.invoice_inbox'[\s\S]*?'\{inapp\}'/.test(migration), 'an invoice sent to Accounts Payable sends no email by default');
});

test('a visitor to the demo sends no file of their own from the phone', () => {
  const backend = code(read('ios/K12Stack/Services/Backend.swift'));
  // Every function that puts a file in the district's store asks first, so a new one can't be forgotten
  const puts = [...backend.matchAll(/func (upload\w+|putStored)\([^)]*\)[^{]*\{([\s\S]*?)\n {4}\}/g)];
  assert.deepEqual(puts.map(m => m[1]).sort(), ['putStored', 'uploadClassFile', 'uploadDocument', 'uploadPhoto', 'uploadRelease']);
  for (const [, name, body] of puts) assert.ok(/^\s*(if madeHere, session\(\)\?\.isAnonymous == true \{ return \}\s*)?if try await isMadeUp\(data\) \{ return \}/.test(body), name);
  assert.ok(/func isMadeUp[\s\S]*?guard session\(\)\?\.isAnonymous == true[\s\S]*?madeUpFiles\(\)\.contains[\s\S]*?throw/.test(backend));
  // and the screens that read a whole list take none from a visitor
  for (const f of ['UploadViews', 'WorkOrderPhotosSection', 'HelpChatView', 'SharedScreensViews', 'StudentRecordsScreensViews', 'LearningScreensViews', 'GovernanceScreensViews'])
    assert.ok(/me\?\.visitor/.test(code(read(`ios/K12Stack/Views/${f}.swift`))), f);
  // A place that opens a file or a photo is one of those, or reads it on the phone only
  const pickers = sourceSwift.filter(f => /fileImporter\(|PhotosPicker\(|CameraPicker|DocumentCamera \{/.test(code(readFileSync(f, 'utf8')))).map(f => f.split('/').pop().replace('.swift', '')).sort();
  assert.deepEqual(pickers, ['GovernanceScreensViews', 'HelpChatView', 'LearningScreensViews', 'PictureClassViews', 'ScanView', 'SetupFileViews', 'SharedScreensViews', 'StudentRecordsScreensViews', 'UploadViews', 'WorkOrderPhotosSection']);
  // The children's screens have nobody signed in, so the demo's class says so itself: only a drawing page opens there, and our own file goes in its place
  const child = code(read('ios/K12Stack/Views/PictureClassViews.swift'));
  assert.match(child, /func start\(_ way[\s\S]*?guard today\?\.madeUp == true, way != \.draw else \{\s*step = \.making\(way\)/);
  assert.match(child, /func turnIn\([\s\S]*?if today\?\.madeUp == true \{[\s\S]*?readStored\(StoredFile\(bucket: "", path: way\.sample\.path\)\)[\s\S]*?\} else \{[\s\S]*?childFile\(\.pictureFilesAdd/);
  assert.equal(child.match(/childFile\(\.pictureFilesAdd/g).length, 1, 'one way out for what a child made');
});

test('a payment run is released only with a Face ID signature from a key kept in the Secure Enclave', () => {
  const signer = code(read('ios/K12Stack/Services/ReleaseSigner.swift'));
  assert.ok(/SecureEnclave\.P256\.Signing\.PrivateKey/.test(signer), 'the key is made in the Secure Enclave');
  assert.ok(/\.biometryCurrentSet/.test(signer), 'a new Face ID enrollment makes the key unusable');
  assert.ok(/deviceOwnerAuthenticationWithBiometrics/.test(signer), 'Face ID only, with no passcode fallback');
  assert.ok(/kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly/.test(signer), 'the key stays on this phone');
  const swift = sourceSwift.map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  assert.ok(!/release_payment_run/.test(swift), 'the phone never calls the release without the signature');
  const view = code(read('ios/K12Stack/Views/ReleaseView.swift'));
  assert.ok(!/Backend|ServerCall|URLSession/.test(view), 'the release screen reaches the server only through the model');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(/func release\([\s\S]*?signer\.sign\([\s\S]*?backend\.call\(\.paymentRelease/.test(model), 'the signature comes before the call');
  const migration = read('supabase/migrations/0251_phone_release.sql');
  assert.ok(/'finance\.release_phone'/.test(migration), 'the person is told when a phone is added or removed');
  assert.ok(/revoke all on (table )?release_keys/i.test(migration) || /revoke[\s\S]*release_keys[\s\S]*authenticated/i.test(migration), 'keys are not readable as a table');
});

// Dec 21: one demo login's Waiting on you showed under another login. A reply that comes back after the person
// changed is dropped: each load notes the sign-in it was asked for and checks it before it shows or keeps anything,
// and one reset clears everything personal when the person signs out or someone else signs in.
test('a reply for an earlier sign-in is never shown, kept or announced under the next one', () => {
  const model = read('ios/K12Stack/App/AppModel.swift');
  const body = (name) => {
    const at = model.indexOf(`func ${name}(`);
    assert.ok(at >= 0, `${name} is missing`);
    const next = model.indexOf('\n    func ', at + 10);
    const nextPrivate = model.indexOf('\n    private func ', at + 10);
    const end = [next, nextPrivate].filter((n) => n > 0).reduce((a, b) => Math.min(a, b), model.length);
    return model.slice(at, end);
  };
  for (const name of ['reload', 'loadAreas', 'loadWorkOrders', 'loadITTickets', 'loadMyRequests', 'loadSharing', 'loadArrivalNotices']) {
    const b = body(name);
    assert.match(b, /let generation = signInGeneration/, `${name} notes which sign-in it was asked for`);
    assert.match(b, /stillSignedIn\(generation\)/, `${name} checks the sign-in before it shows what came back`);
  }
  const reset = body('forgetPersonOnScreen');
  for (const field of ['signInGeneration += 1', 'work = []', 'offers = []', 'entries = []', 'workOrders = nil', 'itTickets = nil', 'requestTracker = nil',
                       'areas = []', 'sharing = nil', 'path = []', 'photoCache.removeAll()']) {
    assert.ok(reset.includes(field), `forgetPersonOnScreen clears ${field}`);
  }
  for (const name of ['signOut', 'startDemo', 'showSignIn', 'forgetServer']) {
    assert.match(body(name), /forgetPersonOnScreen\(\)/, `${name} clears the last person's lists`);
  }
  // The offline copy is the person's own, and a copy with no person on it is dropped when the app starts.
  assert.match(model, /copy\.person == nil \{ OfflineStore\.copy = nil \}/);
  assert.match(body('keepCopy'), /belongs\(to: person\)/);
});

test('a second sign-in step is asked for on the phone, never skipped, and backups keep their keys on the website', () => {
  // check_sign_in (0288): a code or a set-up is a screen, not a sign-out; the district's own refusal still signs out.
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const refresh = /func refresh\(\) async \{([\s\S]*?)\n    \}/.exec(model)?.[1] ?? '';
  assert.ok(/SignInCheck\(json: reply\)/.test(refresh), 'the sign-in check is read by SignInCheck');
  assert.ok(/case let \.refused\(why\):\s*await backend\.signOut\(\)/.test(refresh), 'a refusal by the district\'s sign-in rules signs out');
  assert.ok(/case \.verify, \.enroll:[\s\S]*?phase = \.secondStep[\s\S]*?return/.test(refresh), 'a code or a set-up stops before any staff screen opens');
  const core = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/SignInSecurity.swift'));
  assert.ok(/case "verify": self = \.verify/.test(core) && /case "enroll": self = \.enroll/.test(core), 'verify and enroll are read from mfa');
  // A code that checks out hands back a stronger session, kept exactly as a sign-in's is: in the Keychain.
  const backend = code(read('ios/K12Stack/Services/Backend.swift'));
  const verify = /func mfaVerify\([\s\S]*?\n    \}/.exec(backend)?.[0] ?? '';
  assert.ok(/SessionTokens\(tokenReply:/.test(verify) && /keep\(fresh\)/.test(verify), 'the new session replaces the stored one');
  assert.ok(/backend\.mfaVerify\([\s\S]*?backend\.call\(\.mfa_verified/.test(model), 'the server hears of the code right after it checks out');
  // Only the person's own factor ids go into an address, and only six digits go to the sign-in service.
  const server = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/Server.swift'));
  for (const fn of ['mfaChallenge', 'mfaVerify', 'mfaUnenroll']) {
    const body = new RegExp(`func ${fn}\\([\\s\\S]*?\\n    \\}`).exec(server)?.[0] ?? '';
    assert.ok(/guard SignInSecurity\.isFactorID\(factor\)/.test(body), `${fn} checks the factor id first`);
  }
  assert.ok(/let digits = SignInSecurity\.code\(code\)/.test(server), 'the code is six digits or nothing is sent');
  // The last app goes only after the server turns the step off, and a refusal that wants a fresh code is tried once more.
  assert.ok(/if isLast \{[\s\S]*?\.mfa_turn_off[\s\S]*?return reply\["reason"\][\s\S]*?\}\s*try await backend\.mfaUnenroll/.test(model),
    'removing the last app asks the server first and stops when it says no');
  const fresh = /func withFreshCode\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  assert.equal((fresh.match(/try await step\(\)/g) || []).length, 2, 'a step is tried at most twice');
  // The setup key leaves the clipboard and never reaches other devices.
  const views = code(read('ios/K12Stack/Views/SignInSecurityViews.swift'));
  assert.ok(/\.localOnly: true/.test(views) && /\.expirationDate:/.test(views), 'the setup key stays on this phone, briefly');
  assert.ok(!/Backend|ServerCall|URLSession/.test(views), 'the security screens reach the server only through the model');
  // Backups on the phone: status, where copies go (read only), history and Run now. Keys, places, approvals and downloads stay on the website.
  const swiftAll = sourceSwift.map((f) => code(readFileSync(f, 'utf8'))).join('\n');
  for (const name of ['save_backup_settings', 'add_backup_key', 'approve_backup_key', 'retire_backup_key', 'approve_backup_storage',
    'backup_download', 'backup_storage_secret_save', 'save_mfa_rules', 'save_backup_destination', 'approve_backup_destination',
    'set_backup_destination_enabled', 'remove_backup_destination', 'backup_destination_secret_save', 'new_backup_fetch_key', 'backup_oauth_begin']) {
    assert.ok(!new RegExp(`\\b${name}\\b`).test(swiftAll), `the phone must not call ${name}: it stays on the website`);
  }
  const routes = [...swiftAll.matchAll(/\.districtBackup\b([^)]*)/g)].map((m) => m[1]);
  assert.ok(/runNowRoute = "request"/.test(core) && routes.length > 0, 'Run now goes through district-backup');
  for (const r of routes) assert.ok(/^, route: BackupOverview\.runNowRoute,/.test(r), 'the phone reaches only Run now on district-backup');
  assert.ok(/BackupOverview\.websiteOnly/.test(views), 'the backups screen says what stays on the website');
});

// Thomas, Dec 22: "If you have visited before and it retains your login, you need a way to change user in the settings so
// you can check them all out."
test('Settings has Change user in the demo only, and it clears the last person first', () => {
  const settings = code(read('ios/K12Stack/Views/SettingsView.swift'));
  assert.match(settings, /if !me\.signedIn \{\s*NavigationLink \{\s*ChangeUserView\(\)/, 'only where nobody is signed in with their own account');
  const model = code(read('ios/K12Stack/App/AppModel.swift'));
  const change = /func changeUser\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  // The demo's parent and student have it in their own More screen (0550), so the guard asks whether this is a demo visitor at all
  assert.match(model, /var inDemo: Bool \{ me\?\.signedIn == false \|\| lens\?\.persona != nil \}/, 'a visitor in the demo, and never someone signed in with their own account');
  assert.match(code(read('ios/Packages/K12StackCore/Sources/K12StackCore/FamilyApp.swift')), /persona = signedIn \? nil : whoami\["persona"\]\?\.string/, 'a real parent or student has no demo login');
  assert.match(change, /guard inDemo else \{ return \}/, 'a staff account can never use it');
  assert.match(change, /forgetPersonOnScreen\(\)[\s\S]*await leavePerson\(\)[\s\S]*await startDemo\(person\)/, 'the last person\'s things go before the next one comes');
  assert.doesNotMatch(change, /backend\.signOut|end_demo/, 'the visitor stays in the same shared demo');
  assert.match(/func loadDemoPeople\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /guard inDemo, demoPeople\.isEmpty else \{ return \}/);
  // One shared demo (0730): a visitor can't start it over, and a phone that was in the old one opens the new one
  assert.doesNotMatch(settings + model, /reset_sandbox|privateCopy/);
  assert.match(settings, /if model\.demoOwner != nil \{ DemoOwnerSection\(\) \}/, 'only its owner has the button');
  assert.match(code(read('ios/K12Stack/Views/SignInView.swift')), /if model\.demoOwner != nil \{ DemoOwnerSection\(\) \}/, 'also where the owner has no staff record');
  assert.match(settings, /struct DemoOwnerSection[\s\S]*?confirmationDialog\([\s\S]*?await model\.startDemoOver\(\)/, 'and is asked first');
  assert.match(/func loadDemoOwner\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /guard await !backend\.isVisitor\(\)[\s\S]*mayStartOver == true/, 'the server says who');
  assert.match(/func checkDemo\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /open != here[\s\S]*await leavePerson\(\)[\s\S]*await refresh\(\)[\s\S]*demoStartedOver = true/, 'nothing of the old demo is kept');
  assert.match(code(read('ios/K12Stack/App/K12StackApp.swift')), /phase == \.active \{ Task \{ await model\.checkDemo\(\) \} \}/, 'coming back to the app asks');
  const leave = /func leavePerson\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  for (const step of ['Glances.clear()', 'SpotlightIndex.clear()', 'ArrivalWatcher.shared.stop()', 'ApprovalNotifier.forgetAll()', 'stopSharingBeforeLeaving()',
                      'mileage.deleteEverything()', 'OfflineStore.forgetAll()', 'photoCache.removeAll()', 'SharedPhoto.forget()']) {
    assert.ok(leave.includes(step), `leavePerson: ${step}`);
  }
  assert.match(/func signOut\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /await leavePerson\(\)/, 'signing out clears the same things');
});

// Thomas, Dec 22: the home screen's long list "needs to be collapsed into a nested menu... Let's call it Stacks instead of areas".
test('the home screen lists Stacks, nested and closed, by the website\'s names', () => {
  const swift = read('ios/Packages/K12StackCore/Sources/K12StackCore/AppAreas.swift');
  const table = swift.slice(swift.indexOf('static let stackNames'), swift.indexOf('// end of stack names'));
  const phone = Object.fromEntries([...table.matchAll(/"([a-z_]+)": "([^"]+)"/g)].map((m) => [m[1], m[2]]));
  assert.deepEqual(phone, Object.fromEntries(manifest.stacks.filter((s) => s.status === 'live').map((s) => [s.id, s.name.replace(/ Stack$/, '')])));
  const view = code(read('ios/K12Stack/Views/PayrollViews.swift'));
  const section = view.slice(view.indexOf('struct StacksSection'), view.indexOf('struct OnTheWebsiteFooter'));
  assert.equal((section.match(/DisclosureGroup\(isExpanded:/g) || []).length, 2, 'Stacks opens to the stacks, and a stack to its screens');
  assert.match(section, /@State private var showing = false/, 'closed until the person opens it');
  assert.match(section, /NavigationLink\(value: Route\.screen\(screen\)\)/);
  for (const f of appSwift) assert.doesNotMatch(readFileSync(f, 'utf8'), /"Areas"/, f);
});

// Dec 24: Home starts with what staff ask for most, then who has to act next. The website's Home says the same.
test('Home has quick actions, to-dos in three groups, and a list that fails without taking the rest with it', () => {
  const home = code(read('ios/K12Stack/Views/HomeView.swift')), views = code(read('ios/K12Stack/Views/RequestTrackerViews.swift'));
  const core = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/RequestTracker.swift')), model = code(read('ios/K12Stack/App/AppModel.swift'));
  assert.ok(home.indexOf('QuickActionsSection()') < home.indexOf('dashboard\n') && home.indexOf('waiting\n') < home.indexOf('RequestsSection()'), 'quick actions first, then what needs me, then the rest');
  assert.match(home, /\.safeAreaInset\(edge: \.bottom\) \{ askBar \}/, 'the ask bar stays at the bottom');
  // An action is there only because the server offered it, and it opens the same check card as asking does
  for (const key of ['people.absence', 'facilities.request', 'technology.request', 'transportation.trip']) assert.ok(core.includes(`return "${key}"`), key);
  assert.match(core, /offers\.first\(where: \{ \$0\.kind == \.process && \$0\.key == process \}\)/);
  assert.match(views, /case let \.ask\(offer\):\s*Button \{\s*Task \{ await model\.open\(offer, inMyRoom: item\.action == \.fixRoom\) \}/);
  // "Fix something in my room" already knows the room (0770), from the server and only when it is pressed or said
  const mind = read('ios/Packages/K12StackCore/Sources/K12StackCore/Assistant.swift');
  assert.match(mind, /guard offer\.fact\("room"\)\?\.mine == true else \{ return \[\] \}/); assert.doesNotMatch(mind, /CLLocation|CoreLocation/);
  assert.ok(!/Backend|ServerCall|URLSession|openURL/.test(views), 'the section reads the model and calls nothing itself');
  // An older server hides the list, a signal lost keeps it, and any other failure says it did not load
  const load = /func loadMyRequests\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  assert.match(load, /isMissingFunction \{[\s\S]*requestTracker = nil\s*requestsFailed = false[\s\S]*Outbox\.isOffline\(error\)[\s\S]*requestsFailed = true/);
  // The steps are a shape and a sentence, never a color alone
  assert.match(views, /isAccessibilitySize/);
  assert.match(views, /\.accessibilityElement\(children: \.ignore\)\s*\.accessibilityLabel\(spoken\(progress\)\)/);
  // Every word of it is in Spanish
  const strings = JSON.parse(read('ios/K12Stack/Resources/Localizable.xcstrings')).strings;
  const have = new Set(Object.keys(strings).filter((k) => strings[k].localizations?.es?.stringUnit?.value).map((k) => k.replace(/%(?:@|lld)/g, '{}')));
  const said = [...swiftShown(views), ...[...views.matchAll(/(?:title|text): "((?:[^"\\]|\\\(\w+\))+)"/g)].map((m) => m[1].replace(/\\\(\w+\)/g, '{}')),
    ...[...core.matchAll(/case \.(?:timeOff|fixRoom|techHelp|bus|leaveAndPay|open|you|stopped|done|closed): return "([A-Z][^"]*)"/g)].map((m) => m[1])];
  assert.ok(said.length >= 20, said.join(' | '));
  assert.deepEqual(said.filter((w) => !have.has(w)), []);
});

// Dec 24: who starts on the everyday order, and the words people type, are one list on the website and the phone
test('everyday staff and the words search knows are the same on the website and the phone', () => {
  const swift = read('ios/Packages/K12StackCore/Sources/K12StackCore/EverydayFinder.swift'), tiers = read('app/tiers.js'), places = read('app/me/places.js');
  const quoted = (text, q) => [...text.matchAll(q === "'" ? /'([^']*)'/g : /"([^"]*)"/g)].map((m) => m[1]);
  assert.equal(/static let menu: Bool = (\w+)/.exec(swift)?.[1], /export const EVERYDAY_MENU = (\w+)/.exec(tiers)?.[1], 'one switch, the same on both');
  for (const [phone, web] of [['campus', 'CAMPUS'], ['leads', 'LEADS']])
    assert.deepEqual(quoted(new RegExp(`static let ${phone}: Set<String> = \\[(.*)\\]`).exec(swift)[1]), quoted(new RegExp(`const ${web} = new Set\\(\\[(.*)\\]\\)`).exec(tiers)[1], "'"), web);
  const slashes = (s) => s.replaceAll('\\\\', '\\');
  assert.equal(slashes(/static let field: String = "(.*)"/.exec(swift)[1]), /const FIELD = \/(.*)\/i;/.exec(tiers)[1]);
  assert.ok(tiers.includes(`!/${slashes(/static let leadTitle: String = "(.*)"/.exec(swift)[1])}/i.test(p.title`));
  const say = quoted(swift.slice(swift.indexOf('// start of everyday words'), swift.indexOf('// end of everyday words')));
  const web = places.slice(places.indexOf('const SAY = ['), places.indexOf('/** Everything this person can find'));
  assert.ok(say.length > 60); assert.deepEqual(say, quoted(web.slice(web.indexOf('\n')), "'"));
  assert.equal(slashes(/static let go: String = "(.*)"/.exec(swift)[1]), /const GO = \/(.*)\/i;/.exec(places)[1]);
  assert.deepEqual(quoted(/static let small: Set<String> = \[(.*)\]/.exec(swift)[1]), quoted(/const SMALL = new Set\(\[(.*)\]\)/.exec(places)[1], "'"));
  // The buttons, the chips and the names in the list are the website's
  const asks = read('app/me/everyday.js'), tracker = read('ios/Packages/K12StackCore/Sources/K12StackCore/RequestTracker.swift');
  for (const m of asks.matchAll(/\{ key: '([a-z.]+)', name: '([^']+)', chip: '([^']+)'(.*)\}/g)) {
    assert.ok(swift.includes(`("${m[1]}", `), m[1]);
    for (const words of [m[2], m[3]]) assert.ok((/later: true/.test(m[4]) ? swift : tracker).includes(`"${words}"`), words);
  }
});

test('Home finds things as the person types, and everyday staff start with what they ask for', () => {
  const home = code(read('ios/K12Stack/Views/HomeView.swift')), views = code(read('ios/K12Stack/Views/EverydayHomeViews.swift'));
  const core = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/EverydayFinder.swift')), model = code(read('ios/K12Stack/App/AppModel.swift'));
  // The same order as the website's Today, and nothing either order had is missing from the other
  const order = (name) => { const at = home.indexOf(`private var ${name}: some View {`); assert.ok(at > 0, name); return [...home.slice(at, home.indexOf('\n    }\n', at)).matchAll(/^        (\w+)(?=\(|$)/gm)].map((m) => m[1]); };
  const everyday = order('everydayOrder'), full = order('fullOrder');
  const first = ['QuickActionsSection', 'waiting', 'RequestsSection', 'HelpAndPeopleSection', 'OtherSystemsSection', 'StacksSection'];
  assert.deepEqual(everyday.filter((x) => first.includes(x)), first);
  assert.deepEqual(everyday.filter((x) => x !== 'HelpAndPeopleSection').sort(), [...full].sort(), 'nobody loses a part of Home');
  assert.deepEqual(full, ['QuickActionsSection', 'PracticePane', 'dashboard', 'secondStepSoon', 'sharingNote', 'workOrders', 'tickets', 'waiting', 'RequestsSection', 'OtherSystemsSection', 'StacksSection']);
  assert.match(home, /StacksSection\(stacks: model\.areas, title: "All tools"\)/);
  assert.match(home, /if isEveryday \{ return showsAllWork \? model\.work : Array\(model\.work\.prefix\(5\)\) \}/);
  // It orders the screen and nothing else: only Home reads it
  assert.match(model, /everyday: Everyday\.isEveryday\(who\)/);
  for (const f of appSwift) if (!/HomeView|AppModel/.test(f)) assert.doesNotMatch(code(readFileSync(f, 'utf8')), /isEveryday|\.everyday\b/, f);
  // Only the server's own lists are searched, and a tap goes through the ways the app already has
  assert.match(home, /EverydayFinder\.index\(offers: model\.offers, areas: model\.areas, places: places\)/);
  assert.match(home, /case let \.ask\(offer\): Task \{ await model\.open\(offer\) \}/);
  assert.match(home, /case let \.screen\(screen\): model\.path\.append\(\.screen\(screen\)\)/);
  assert.match(home, /typing && !model\.busy && model\.pending == nil && model\.question == nil/, 'an answer to an open question is never taken for a search');
  assert.ok(!/Backend|ServerCall|URLSession|openURL/.test(views + core), 'nothing is asked of the server for it');
  assert.match(views, /minHeight: 44/); assert.match(views, /\.accessibilityLabel\("Matches"\)/);
  const strings = JSON.parse(read('ios/K12Stack/Resources/Localizable.xcstrings')).strings;
  const said = [...swiftShown(views), ...[...core.matchAll(/case \.\w+: return "([^"]+)"|(?:name|hint): "([A-Z][^"]*)"/g)].map((m) => m[1] ?? m[2]), 'All tools', 'Buy something'];
  assert.ok(said.length >= 18, said.join(' | '));
  assert.deepEqual(said.filter((w) => !strings[w]?.localizations?.es?.stringUnit?.value), []);
});

// 0740: at a campus, time off asks one more thing. The phone asks whatever the server lists, so nothing names the questions
test('a request asks every question the server lists, and a yes or no is never guessed from one word', () => {
  const core = 'ios/Packages/K12StackCore/Sources/K12StackCore/';
  for (const f of [core + 'Assistant.swift', core + 'Offers.swift', 'ios/K12Stack/App/AppModel.swift', 'ios/K12Stack/Intents/Intents.swift', 'ios/K12Stack/Intents/Conversation.swift', 'ios/K12Stack/Views/HomeView.swift', 'ios/K12Stack/Views/Cards.swift'])
    assert.doesNotMatch(code(read(f)), /needs_sub|leave_type/, f);
  const words = code(read(core + 'Understand.swift'));
  assert.match(words, /if let pair = yesOrNo\(choices\) \{ return pickYesOrNo\(pair, said\)\?\.value \}/);
  const talk = code(read('ios/K12Stack/Intents/Conversation.swift'));
  assert.ok(Number(/static let questionLimit = (\d+)/.exec(talk)?.[1]) >= 5, 'Siri may ask all of them');
});

test('everyday staff are sent to their district admin, not to a title they have never heard', () => {
  for (const f of ['SignInView', 'SignInSecurityViews', 'OutsideViews', 'LearningScreensViews', 'TechnologyScreensViews', 'APISettingsViews']) {
    const text = code(read(`ios/K12Stack/Views/${f}.swift`));
    assert.match(text, /your district admin/, f);
    assert.doesNotMatch(text, /[Aa]sk (?:your|the|your district's) System Architect/, f);
  }
  assert.doesNotMatch(code(read('ios/K12Stack/App/AppModel.swift')), /Ask your district's System Architect/);
});

// Start your district: the first question is asked before there is a district to ask, so the phone holds its answers
test('Start your district asks what the setup board asks, and a file is matched by the column names we know alone', () => {
  const phone = read('ios/Packages/K12StackCore/Sources/K12StackCore/SetupDistrict.swift');
  const table = phone.slice(phone.indexOf('// start of setup wants'), phone.indexOf('// end of setup wants'));
  const wants = Object.fromEntries([...table.matchAll(/app: "([a-z_]+)", want: "([^"]+)"/g)].map((m) => [m[1], m[2]]));
  const sql = read('supabase/migrations/0541_setup_catalog.sql');
  const rows = sql.slice(sql.indexOf('insert into setup_stacks'), sql.indexOf('insert into setup_items'));
  const server = Object.fromEntries([...rows.matchAll(/^  \('([a-z_]+)', '((?:[^']|'')+)', '/gm)].map((m) => [m[1], m[2].replace(/''/g, "'")]));
  assert.equal(Object.keys(server).length, 17);
  assert.deepEqual(wants, server);
  // What is sent to be matched is the names we know and the shapes (SetupAsk, 0564), and the rows go only from our own columns
  const files = code(read('ios/Packages/K12StackCore/Sources/K12StackCore/SetupFiles.swift'));
  const args = /func matchArgs\([\s\S]*?\n    \}/.exec(files)?.[0] ?? '';
  assert.match(args, /_ asked: SetupAsk[\s\S]*asked\.names[\s\S]*asked\.shapes/);
  assert.doesNotMatch(args, /table/);
  assert.match(/func saveArgs\([\s\S]*?\n    \}/.exec(files)?.[0] ?? '', /asked\.names[\s\S]*asked\.sentNames/);
  // The same columns are held back on both, by the same words as the server's
  const held = (s) => s.replace(/\s+/g, ''), web = read('app/setup-files.js'), server_ = read('supabase/migrations/0542_match_a_file.sql');
  for (const words of ['ssn|ssn[0-9]*|soc sec.*|social security.*|social|itin|taxpayer id.*|tax id( number| no)?$|ein|fein|tin|passport.*|visa number|alien.*number', 'routing.*|aba.*|iban|swift.*|bank account.*|direct deposit account.*|dd account.*|account no dd|card number|credit card.*|cvv|cvc|pin|password|passcode'])
    for (const [where, text] of [['phone', files], ['website', web], ['server', server_]]) assert.ok(held(text).includes(held(words)), `${where}: ${words.slice(0, 20)}`);
});

// Students and families (0550 to 0553)
test('a parent or a student gets their own screens, none of the staff ones, and nothing of theirs is kept on the phone', () => {
  const model = code(read('ios/K12Stack/App/AppModel.swift')), views = code(read('ios/K12Stack/Views/FamilyViews.swift')), work = code(read('ios/K12Stack/Views/StudentWorkViews.swift'));
  const open = /func openLens\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '';
  assert.match(open, /me = nil[\s\S]*waitingLink = nil[\s\S]*phase = \.family/, 'no staff person beside them, and no staff link followed');
  assert.match(/func open\(_ url: URL\)[\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /if phase == \.family \{ return \}/);
  assert.match(/func forgetPersonOnScreen\([\s\S]*?\n    \}/.exec(model)?.[0] ?? '', /lens = nil/);
  for (const text of [views, work]) {
    assert.match(text, /\.privacySensitive\(\)/, 'hidden in the app switcher');
    assert.ok(!/OfflineStore|keepScreen|Spotlight|Glances|UserDefaults|openURL|SFSafari|WKWebView/.test(text), 'nothing kept, nothing handed to the system, and no web page inside the app');
  }
  const news = /func schoolNews\([\s\S]*?\n    \}/.exec(code(read('ios/K12Stack/Services/ApprovalNotifier.swift')))?.[0] ?? '';
  assert.match(news, /body: String\(localized: "There's something new from school\. Open K12 Stack\."\)/, 'the notice names no child, grade or amount');
  assert.ok(!/reply\[/.test(news), 'and nothing the server said goes into it');
  assert.ok(!/card number|cardNumber|PKPayment|StoreKit|Stripe/i.test(views + work + code(read('ios/K12Stack/Views/GovernanceScreensViews.swift'))), 'no card is asked for');
});
