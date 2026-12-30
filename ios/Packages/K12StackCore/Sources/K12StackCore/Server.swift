import Foundation

/// Every server function the iPhone app may call. app/tests/ios.test.mjs keeps this list honest: the app can
/// call nothing that is not here, and nothing is here that the database does not publish to signed-in people.
/// The app reads no table and holds no rule. A request is sent by process_step, and work is done by the stacks'
/// own functions (update_work_order, issue_part, approve_absence, deny_absence), which the web App's stack screens
/// call too, with the person's own access and the stack's own checks.
public enum ServerCall: String, CaseIterable, Sendable {
    case whoami
    case check_sign_in
    case switch_hat
    case demo_people
    case start_demo
    case end_demo
    // The shared demo (0730): which one is open, and its owner's button
    case demo_state
    case start_demo_over
    case my_work
    case my_work_review
    case my_measures
    // The Dashboard (0380): one measure in full, the person's choice, and the district's goals and targets
    case my_measure
    case save_my_measures
    case goals_board
    case save_goal
    case save_measure_target
    // A signed thank-you (0384): the person's own, and a leader's to someone who reports to them
    case my_thanks
    case send_thanks
    case my_processes
    case process_step
    case my_answers
    case answer_step
    case my_work_orders
    case work_order_card
    case update_work_order
    // The steps on a job, and the procedures and schedules they come from (0820)
    case set_work_order_step
    case put_work_order_steps
    case save_work_procedure
    case set_work_procedure_use
    case save_asset_schedule
    case end_asset_schedule
    // The district's own inspection checklists, and the places inspected (0821)
    case save_inspection_checklist
    case set_inspection_checklist_use
    case save_inspection_point
    case set_inspection_point_use
    // One asset's page (0822)
    case change_asset
    case retire_asset
    case return_asset
    case issue_part
    case approve_absence
    case deny_absence
    case approve_requisition
    case decide_requisition
    case approve_invoice
    case ai_check
    // The scanner (Facilities 0234): a tag or a plate's serial number finds the equipment, and a new work order
    // can be started for it (create_work_order, 0004; client_ref makes a resend from the phone harmless).
    case asset_by_code
    case create_work_order
    // Campuses and their street addresses (Facilities 0233); a Facilities manager sets an address.
    case my_campuses
    case set_campus_address
    // Mileage the phone tracks (Finance 0133, Core 0230): the district's rate and the person's own report, a day's
    // approved miles, and sending the month's report to the person's supervisor.
    case my_mileage
    case log_tracked_mileage
    case submit_expense_report
    // A supervisor deciding a staff member's monthly mileage report from the to-do list (Core 0232).
    case decide_expense_report
    // Sharing where the phone is with the person's supervisors, by their own choice, in work hours (Core 0232), and
    // the map of staff who chose to share it.
    case my_location_sharing
    case share_location_with_supervisors
    case share_my_location
    case clear_my_location
    case staff_map
    case ai_district_key_status
    case ai_district_key_save
    case ai_district_key_remove
    case ai_my_key_status
    case ai_my_key_save
    case ai_my_key_remove
    // Photos on a work order (Facilities 0235): where to store one, recording it once stored, and the list.
    // The photo itself goes to the district's private bucket as the person; the bucket's own rule checks it.
    case work_order_photo_path
    case add_work_order_photo
    case work_order_photos
    // The same three for a tech ticket (Technology 0824), kept in the same private bucket.
    case it_ticket_photo_path
    case add_it_ticket_photo
    case it_ticket_photos
    // A loaner on a repair ticket, and a ticket from a damage record (0825)
    case hand_out_loaner
    case take_back_loaner
    case open_repair_ticket
    // Rules for who a new tech ticket goes to (0827)
    case save_ticket_rule
    case remove_ticket_rule
    // Several people on a job, joining two requests, and many jobs at once (0828)
    case set_work_order_crew
    case join_work_orders
    case update_many_work_orders
    // "Your technician is on site" (Facilities 0236): the technician's own switch, and arriving at a campus.
    case arrival_notices
    case set_arrival_notices
    case work_order_arrived
    // Guided contractor pay (Capital 0010, 0249): certifying, approving or returning a pay application on the
    // decision card, and asking whoever owns a step that isn't the person's own. The ask stays inside K12 Stack.
    case certify_pay_app
    case approve_pay_app
    case return_pay_app
    case nudge_step
    // Uploads from the phone (Core 0125, Capital 0250): where a document goes in the district's private bucket; a pay
    // application with its file; an invoice matched to its purchase order (Accounts Payable enters it, from its own
    // inbox when someone else sent it); and a quote's vendor before the requisition opens with the quote on it.
    case document_upload_path
    case pay_app_form
    case submit_pay_app_upload
    case invoice_upload_form
    case upload_invoice
    case enter_inbox_invoice
    case return_inbox_invoice
    case quote_upload_form
    // Releasing a payment run with Face ID (Finance 0251): whether this person may release and which of their phones
    // can, adding or removing this phone's Secure Enclave key, and the challenge the phone signs. The release itself
    // goes through the district's payment-release service (EdgeFunction), never straight to release_payment_run.
    case release_key_status
    case register_release_key
    case remove_release_key
    case release_challenge
    // Transportation on the phone (Transportation 0244, 0245, 0252): a driver's bus today with the district's
    // checklist, recording its pre-trip or post-trip inspection, and approving or denying a trip on the decision card.
    // Who is next on a trip comes through answer_step, and Nudge through nudge_step.
    case tr_my_bus
    case tr_my_run_needs
    case tr_submit_inspection
    case tr_decide_trip
    // Trips and bus incidents on the phone: Transportation seats a trip, a campus files a bus incident in Student
    // Records, the office closes it (Transportation 0245, 0246).
    case tr_trip
    case tr_assign_trip
    case tr_incident
    case tr_file_referral
    case tr_close_incident
    // Elevate appraisal steps on the phone (0191): reading an appraisal, a visit and the employee's own list, and
    // Elevate's own functions for goals, conferences, a visit's feedback, ratings, the summative, the employee's
    // answer, a second appraisal and acknowledging. Each checks again who may and holds the Texas rules.
    case elevate_my
    case elevate_evaluation
    case elevate_observation
    case elevate_goal_save
    case elevate_conference_save
    case elevate_observation_save
    // A whole walkthrough at once, its files, and the district's own forms (0833)
    case elevate_walk_kit
    case elevate_walk_save
    case elevate_visit_file_path
    case elevate_visit_file_add
    case elevate_visit_file_remove
    case elevate_walk_form_save
    case elevate_walk_question_save
    case elevate_walk_question_move
    case elevate_walk_question_remove
    case elevate_walk_form_status
    case elevate_observation_share
    case elevate_rate
    case elevate_summative_share
    case elevate_respond
    case elevate_second_request
    case elevate_acknowledge
    // IT tickets on the phone (Technology 0253): my tickets and one ticket's card, read through definer functions, and
    // the Technology Stack's own functions for working it (0025): status, note, priority and assignment, the timer,
    // logged minutes, and supplies from stock.
    case my_it_tickets
    case it_ticket_card
    case update_it_ticket
    case start_it_timer
    case stop_it_timer
    case log_it_time
    case use_it_supply
    // Business and Finance on the phone (0254): the cards for coding a requisition and resolving an invoice exception,
    // read through definer functions, and Finance's own functions for each finance to-do (0003, 0086, 0091, 0123).
    case requisition_coding_card
    case code_requisition
    case invoice_exception_card
    case resolve_invoice
    case decide_budget_transfer
    case post_journal_entry
    case create_payment_run
    // Planning, federal programs and governance on the phone (0255): the cards read through definer functions, and
    // each stack's own function for each to-do (Planning 0214-0215, Federal Programs 0221, Governance 0167).
    case pf_decide_plan
    case pf_complete_action
    case planning_review_form
    case pf_save_review
    /// Files on a plan review (0842)
    case pf_add_review_upload
    case pf_remove_review_file
    case fp_review
    case federal_requirement_card
    case fp_attach_upload
    case fp_attach_evidence
    case fp_submit
    case save_directive
    case save_priority
    // The website's screens the phone has natively and the person may open (0272), and Payroll's screens to read:
    // Payroll, a pay run, Payroll setup and one person. Payroll's steps are taken on the website.
    case my_app_areas
    case payroll_app
    case payroll_run_app
    case payroll_setup_app
    case payroll_person_app
    // Cleanliness inspections (0270), the website's own functions: the scorecard, a campus's walks, and a new walk.
    case cleanliness_scorecard
    case cleanliness_walks
    case record_cleanliness_inspection
    // Safety and Security (0261, 0262, 0275), the stack's own functions: Today, the door walk, door and lock reports.
    case ss_today
    case ss_door_walk
    case ss_record_inspection
    case ss_deficiencies
    case ss_mark_fixed
    case ss_recheck_deficiency
    case ss_report_options
    case ss_report_deficiency
    // A department's money approval with Face ID (0273): the challenge the phone signs. The approval itself goes
    // through the district's payment-release service, which checks the signature first.
    case approval_challenge
    // The screens every stack shares (0278): Settings, Bulk import, Signatures and the Safety setup.
    case my_stack_settings
    case set_setting
    case my_import_kinds
    case import_rows
    // A large file, sent in parts and loaded by the district's server (0356)
    case start_load
    case add_load_rows
    case stop_load
    case my_loads
    case load_problems
    // Start your district (0500, 0540 to 0545): the board, any file matched on the phone, a practice district, lists to
    // send, work for another program and the API's settings
    case setup_board
    case save_setup_task
    case open_stack
    case add_stacks
    case turn_off_stack
    case start_practice
    case name_cfo
    case set_setup_choice
    case use_practice
    case load_sample
    case made_up_papers
    case made_up_rows
    case setup_hint
    case match_file
    case known_headers
    case save_match
    case setup_import
    case recent_loads
    case undo_load
    case my_exports
    case export_list
    case export_history
    case hand_over_list
    case mark_handed
    case answer_hand_over
    case take_in_hand_overs
    case api_screen
    case set_api
    case set_api_stack
    case set_api_person
    case make_api_key
    case answer_api_key
    case cancel_api_key
    case allow_api_private
    case stop_api_private
    case api_key_calls
    // A stack used on its own (0520 to 0534): what its own screens do where the stack it leaned on is off
    case enter_class_grades
    case enter_period_grade
    case save_course
    case grade_posting
    case save_supply
    case onboarding_checklist
    case save_onboarding_step
    case signature_envelopes
    case signature_envelope
    case signature_remind
    case signature_void
    case signature_sign_link
    // Templates, one document to many people, and a signer put right after sending (0843)
    case signature_templates
    case signature_from_template
    case signature_groups
    case signature_batch_start
    case signature_batch
    case signature_batch_stop
    case signature_fix_recipient
    // Signing in the app: the same steps a signer's link takes on the website (0204), with the link's own token, up
    // to the signature itself, which takes Face ID (0299): signature_challenge, then the payment-release service. The
    // phone never submits a signature by the link alone.
    case public_signature_open
    case public_signature_send_code
    case public_signature_prove
    case public_signature_consent
    case public_signature_decline
    case signature_challenge
    case ss_campuses
    case ss_save_campus_profile
    case ss_counsel
    case ss_grants
    case ss_grant
    case ss_revoke_grant
    case ss_grant_people
    // Game tickets as Wallet passes (0280), in the Facility Rental Stack.
    case ticket_events_list
    case ticket_event
    case ticket_event_save
    case ticket_issue
    case ticket_void
    case ticket_scan
    // CarPlay (0279, 0246): a run's stops in order with how many riders each has, for its driver and aide today, and
    // who rides it, which CarPlay shows only while the bus is stopped (Texas Transportation Code 545.425).
    case tr_my_run_stops
    case tr_run_riders
    // Maintenance screens (0282)
    case wo_app_overview
    case wo_app_assets
    case wo_app_inspections
    case wo_app_campus_health
    case wo_app_parts
    case save_asset
    case record_inspection

    // One work order with everything on it, the district's list, my requests, and parts in every place (0360)
    case work_order_job
    case plan_work_order
    case reply_work_order
    case reopen_work_order
    case log_work_order_labor
    case remove_work_order_labor
    case set_person_trade
    case send_work_to_vendor
    case close_vendor_job
    case match_vendor_invoice
    case my_requests
    // Every request the person sent, whichever office has it, and the step it is on
    case my_request_tracker
    case work_orders_list
    case save_work_order_view
    case delete_work_order_view
    case stock_app
    case save_stock_place
    case move_parts
    case record_stock_count
    case decide_stock_count

    // The asbestos and pest registers (0361)
    case building_registers
    case save_asbestos_place
    case save_asbestos_plan
    case record_asbestos_check
    case save_building_person
    case plan_pest_treatment
    case pest_sign_given
    case close_pest_treatment
    case record_building_notice

    // Facility Rentals screens (0283)
    case rentals_app_overview
    case rentals_app_requests
    case rentals_app_calendar
    case rentals_app_payments
    case rentals_app_organizations
    case rentals_app_venues
    case rentals_app_blackouts
    case rentals_app_book
    case rentals_app_my_bookings
    case approve_reservation
    case deny_reservation
    case waive_rental_fee
    case record_rental_payment
    case verify_rental_org
    case save_venue
    case save_blackout
    case change_blackout
    case remove_blackout
    case rental_quote
    case request_reservation
    case cancel_reservation

    // Projects screens (0284)
    case capital_app_overview
    case capital_app_projects
    case capital_app_project
    case capital_app_change_orders
    case capital_app_pay_apps
    case capital_app_rfis
    case capital_app_board_report
    case capital_app_funding
    case save_capital_project
    case save_rfi
    case answer_rfi
    case save_submittal
    case review_submittal

    // Energy screens (0285)
    case energy_command_center
    case run_energy_detectors
    case work_energy_exception
    case meter_profile
    case energy_equipment_overview
    case point_history
    case save_equipment
    case map_energy_point
    case save_energy_connection
    case revoke_energy_gateway
    case energy_accounts_overview
    case save_utility_provider
    case save_energy_site
    case save_utility_account
    case save_meter
    case energy_bills_overview
    case reject_bill_intake
    case energy_app_bill_upload
    case energy_budget_overview
    case save_energy_budget
    case set_site_weather_station

    // Transportation screens (0286)
    case tr_overview
    case tr_riders
    case tr_sync_riders
    case tr_eligibility_check
    case tr_record_eligibility
    case tr_confirm_eligibility
    case tr_assign_rider
    case tr_end_assignment
    case tr_clear_review
    case tr_rider_reveal
    case tr_set_home_point
    case tr_routes
    case tr_run
    case tr_save_route
    case tr_save_run
    case tr_save_stop
    case tr_save_tier
    case tr_set_run_stops
    case tr_map
    case tr_move_stop
    case tr_undo
    case tr_hazards
    case tr_save_hazard_policy
    case tr_confirm_hazard_policy
    case tr_end_hazard_policy
    case tr_save_hazard_area
    case tr_retire_hazard_area
    case tr_set_campus_point
    case tr_live
    case tr_drivers
    case tr_save_driver
    case tr_coverage
    case tr_cover_route
    case tr_fleet
    case tr_save_vehicle
    case tr_save_depot
    case tr_save_inspection_item
    case tr_record_reading
    case tr_trips
    case tr_trip_rates
    case tr_save_trip_rate
    case tr_request_trip
    case tr_cancel_trip
    case tr_complete_trip
    case tr_special
    case tr_drills
    case tr_need_reveal
    case tr_record_need
    case tr_end_need
    case tr_set_run_aide
    case tr_record_drill
    case tr_incidents
    case tr_report_incident
    case tr_record_collision
    case tr_collision_report
    case tr_rules_overview

    // The district's record notice before a student record (0224)
    case record_notice
    case acknowledge_record_notice

    // Safety and Security screens (0287)
    case ss_calendar
    case ss_drills
    case ss_exercises
    case ss_plans
    case ss_site_plans
    case ss_committee
    case ss_audits
    case ss_findings
    case ss_people
    case ss_equipment
    case ss_teams
    case ss_threat_log
    case ss_events
    case ss_incidents
    case ss_notice_templates
    case ss_reunification
    case ss_report_list
    case ss_report
    case ss_public_sheet
    case ss_evidence
    case ss_rules
    case ss_app_people
    case ss_build_calendar
    case ss_complete_item
    case ss_set_item
    case ss_plan_drill
    case ss_log_drill
    case ss_cancel_drill
    case ss_void_drill
    case ss_close_followup
    case ss_save_exercise
    case ss_review_plan
    case ss_save_plan
    case ss_save_plan_request
    case ss_save_site_plan
    case ss_share_site_plan
    case ss_save_space_review
    case ss_save_meeting
    case ss_close_meeting
    case ss_approve_minutes
    case ss_set_committee
    case ss_finding_step
    case ss_save_action
    case ss_finish_action
    case ss_close_finding
    case ss_save_audit
    case ss_add_finding
    case ss_save_coverage
    case ss_save_training_count
    case ss_log_people
    case ss_test_equipment
    case ss_save_equipment
    case ss_save_team_member
    case ss_end_team_member
    case ss_save_team
    case ss_open_threat_entry
    case ss_threat_step
    case ss_close_threat_entry
    case ss_save_event
    case ss_log_incident
    case ss_add_notice
    case ss_edit_notice
    case ss_mark_notice_done
    case ss_update_incident
    case ss_start_reunification
    case ss_end_reunification
    case ss_release_student
    case ss_save_notice_template
    case ss_file_evidence
    case ss_remove_evidence
    // Human Resources screens (0290)
    case acknowledge_discipline
    case add_case_note
    case adjust_leave
    case appeal_grievance
    case approve_job_description
    case approve_timesheet
    case assign_investigation
    case close_investigation
    case complete_onboarding_item
    case correct_punch
    case decide_accommodation
    case decide_grievance
    case file_grievance
    case flag_misconduct_evidence
    case grant_annual_leave
    case hire_employee
    case hr_app_calendars
    case hr_app_clearances
    case hr_app_credentials
    case hr_app_hiring
    case hr_app_kiosk
    case hr_app_leave
    case hr_app_my_hiring
    case hr_app_onboarding
    case hr_app_overview
    case hr_app_pay_rates
    case hr_app_people
    case hr_app_positions
    case hr_app_relations
    case hr_app_time
    case hr_subs
    case internal_jobs
    case issue_discipline
    case kiosk_punch
    case leave_explainer
    case mark_sbec_certificate
    case my_hr
    case my_leave
    case my_relations
    case my_time
    case open_investigation
    case pay_explainer
    case punch
    case record_background_check
    case record_cert_exception
    case record_finding
    case record_fmla_notice
    case record_misconduct_report
    case record_registry_check
    case register_time_clock
    case reopen_timesheet
    case request_absence
    case request_accommodation
    case resolve_discipline
    case retire_time_clock
    case return_timesheet
    case save_contract
    case save_credential
    case save_credential_type
    case save_position
    case save_substitute
    case set_position_subject
    case set_time_pin
    case submit_timesheet
    case timesheet_explainer
    case verify_credential
    case void_punch
    case withdraw_absence
    // People leaving (0350): notice, the last day, End access now and a pause
    case people_leaving
    case record_departure_notice
    case change_last_day
    case cancel_notice
    case end_access_now
    case pause_access
    case resume_access
    case tick_departure_item
    // Help for every employee: my tickets and guides (0358), the directory and links to other systems (0359)
    case reply_it_ticket
    case close_my_ticket
    case find_guides
    case guides_for_request
    case read_guide
    case mark_guide
    case guide_desk
    case save_guide
    case decide_guides
    case retire_guide
    case staff_directory
    case save_staff_contact
    case leave_out_of_directory
    case my_links
    case links_kept
    case save_link
    // Working as System Architect, from Settings (0354)
    case my_architect
    case start_architect
    case stop_architect
    case architects_overview
    case name_architect
    case end_architect
    // Time and pay (0320 to 0323)
    case hr_jobs_app
    case team_time_app
    case sub_days_app
    case kiosk_sync
    case confirm_job_hours
    case request_extra_duty
    case decide_extra_duty
    case cancel_extra_duty
    case confirm_extra_duty
    case save_work_shift
    case end_work_shift
    case save_time_place
    case retire_time_place
    case make_time_badge
    case stop_time_badge
    case save_comp_agreement
    case end_comp_agreement
    case correct_comp_time
    case build_grant_time_records
    case settle_grant_time
    case sign_grant_time
    case grant_time_challenge
    case confirm_grant_time
    case confirm_sub_day
    case undo_sub_day
    // Employee screens (0291)
    case campus_absences
    case campus_app_access
    case campus_app_leave_types
    case campus_app_request_options
    case campus_assign_sub
    case campus_fill_board
    case campus_job_action
    case campus_job_subs
    case campus_post_job
    case campus_request_absence
    case campus_staff_list
    case capability_matrix
    case create_it_ticket
    case my_day
    case my_sub_home
    case set_person_capability
    case staff_department
    case end_staff_role
    case sub_accept
    case sub_drop
    case sub_favorite
    case sub_keep_away
    case sub_save_profile
    case sub_set_days
    // Elevate screens (0292)
    case elevate_appraiser_save
    case elevate_assign
    case elevate_calendar
    case elevate_calibration
    case elevate_calibration_attempt
    case elevate_calibration_expert
    case elevate_calibration_open
    case elevate_calibration_save
    case elevate_coach_assign
    case elevate_coach_end
    case elevate_coaches
    case elevate_command_center
    case elevate_cycle_calendar
    case elevate_cycle_save
    case elevate_esc_summary
    case elevate_framework
    case elevate_framework_adopt
    case elevate_frameworks
    case elevate_growth
    case elevate_home
    case elevate_instruction
    case elevate_learning_record
    case elevate_measure_approve
    case elevate_measure_retire
    case elevate_measure_save
    case elevate_observations
    case elevate_office
    case elevate_orientation_record
    case elevate_plan
    case elevate_plan_close
    case elevate_plan_item_save
    case elevate_priority_link
    case elevate_priority_save
    case elevate_resource_link
    case elevate_resource_save
    case elevate_resources
    case elevate_retention
    case elevate_rules
    case elevate_second_assign
    case elevate_tia
    case elevate_trends
    // Teaching and Learning screens (0293)
    case my_classes
    case my_grading_alerts
    case class_gradebook
    case campus_grading_timeliness
    case my_progress_notices
    case notice_tracker
    case eligibility_watch
    case curriculum_library
    case curriculum_item
    case materials_coverage
    case material_reviews
    case class_tools
    // Course pages, Grade work, Rubrics and Quizzes (0400 to 0403)
    case class_page
    case save_class_page
    case save_unit
    case post_unit
    case remove_unit
    case save_class_item
    case remove_class_item
    case arrange_class_page
    case post_class_update
    case remove_class_update
    case course_sources
    case copy_class
    case undo_course_import
    case my_grading_queue
    case grading_desk
    case student_work
    case return_work
    case add_work_comment
    case remove_work_comment
    case forget_saved_comment
    case enter_scores
    case set_assignment_files
    case set_assignment_rubric
    // Everyday grading (0590 to 0592)
    case set_assignment_students
    case set_next_step
    case who_waits
    case let_student_on
    case waive_late
    case set_drop_lowest
    // Changing work after it was saved, another due date for one student, and a copy of one piece (0830)
    case assignment_editor
    case change_assignment
    case delete_assignment
    case stop_assignment
    case give_student_date
    case copy_assignment
    // A class's grading categories and weights (0831)
    case class_categories
    case save_categories
    case gradebook_file
    case voice_comment_path
    case add_voice_comment
    case save_work_marks
    // Group work (0685)
    case set_assignment_groups
    case assignment_groups_of
    case suggest_groups
    case save_group_work
    case grade_group
    case family_work_detail
    case mark_item_done
    case my_rubrics
    case save_rubric
    case retire_rubric
    case learning_file_path
    case add_learning_file
    case my_quizzes
    case quiz_results
    case quiz_attempt
    case score_quiz_answer
    case allow_quiz_try
    case set_extra_time
    // Easy for everyone (0682): the words for a file, the check beside Save, and reading a quiz aloud
    case set_read_aloud
    case set_family_language
    case check_class_words
    case save_file_words
    case note_file_text
    case fix_class_words
    // Picture sign-in for young children (0692): the teacher's steps, and the doors a child's word opens with no sign-in
    case save_picture_class
    case set_child_picture
    case new_picture_badge
    case stop_picture_badge
    case let_picture_try
    case give_picture_badge
    case set_child_voice
    case open_picture_device
    case close_picture_devices
    case picture_badge_sheet
    case public_picture_faces
    case public_picture_tap
    case public_picture_badge
    case public_picture_today
    case public_picture_add
    case public_picture_turn_in
    case public_picture_quiz
    case public_picture_quiz_in
    case public_picture_bye
    case preview_quiz
    case check_quiz_preview
    case quiz_editor
    case save_quiz
    case my_question_banks
    case question_bank
    case save_question_bank
    case retire_question_bank
    case save_questions
    case retire_question
    // Teaching and Learning screens (0293), continued
    case my_connections
    // A copy of a Google or Microsoft file for each student (0688)
    case class_copies_state
    case class_copies_set
    case disconnect_provider
    case learning_app_teks
    case learning_app_courses
    case grade_work
    case save_assignment
    case publish_assignment
    // District tests: one test the curriculum office gives every class (0680)
    case create_district_test
    case save_district_test_days
    case change_district_test_places
    case give_district_test
    case take_back_district_test
    case release_district_results
    case put_away_district_test
    case set_district_test_category
    // Master courses: built once, followed by classes (0681)
    case create_master_course
    case add_master_followers
    case follow_master_course
    case stop_following
    case send_master_changes
    case take_district_version
    case put_away_master_course
    // Outside tools, live class, videos and checks (0694, 0695). Each answers again whether this person may
    case place_lti_pick
    case lti_begin_pick
    case ask_for_tool
    case answer_tool_request
    case approve_lti_tool
    case stop_lti_tool
    case set_lti_tool_status
    case set_lti_tool_more
    case save_lti_tool
    case set_lms_connection
    case request_lti_deletion
    case save_class_meeting
    case stop_class_meeting
    case join_class_meeting
    case mark_video_captions
    case set_outside_check
    case release_grades
    case draft_progress_notices
    case update_progress_notice
    case record_handwritten_notice
    case exempt_progress_notice
    case draft_twelve_week_notices
    case decide_eligibility
    case fork_curriculum_item
    case use_curriculum_item
    case submit_curriculum_item
    case retire_curriculum_item
    case end_supplemental_agreement
    case decide_curriculum_item
    case finish_development_request
    case respond_supplemental_agreement
    case save_curriculum_item
    case request_material_development
    case offer_supplemental_agreement
    case record_materials_certification
    case decide_material_review
    case complete_material_review
    case record_review_petition
    case decide_lti_scores
    case add_lti_link
    case remove_lti_link
    case lti_begin_launch
    case oneroster_import
    // Student Records screens (0294)
    case add_plan_item
    case add_program_event
    case add_transfer_credit
    case attendance_overview
    case attendance_roll
    case backfill_enrollments
    case build_school_calendar
    case change_posted_grade
    case change_schedule
    case check_registration_document
    case close_incident
    case complete_records_request
    case confirm_sis_access
    case correct_attendance
    case decide_absence_note
    case decide_registration
    case discipline_overview
    case enrollment_overview
    case family_registration_status
    case finalize_plan
    case finalize_year_grades
    case grades_overview
    case incident_detail
    case log_restraint
    case my_accommodations
    case open_records_request
    case open_reregistration
    case open_sis_access_review
    case post_class_grades
    case program_case_detail
    case programs_overview
    case publish_schedule
    case record_discipline_notice
    case record_goal_progress
    case record_restraint_notice
    case refer_student
    case report_incident
    case restraint_detail
    case reveal_student_field
    case run_scheduler
    case save_attendance_code
    case save_course_request
    case save_discipline_code
    case save_enrollment_code
    case save_grading_period
    case save_graduation_requirement
    case save_plan
    case save_program_deadline_rule
    case save_registration_requirement
    case save_schedule_section
    case save_school_year
    case schedule_overview
    case set_case_team
    case set_course_weight
    case set_grading_period_status
    case set_school_day
    case set_school_year_status
    case set_student_grad_plan
    case sis_protection_overview
    case start_registration
    case student_roster
    case student_transcript
    case submit_registration
    case take_attendance
    case transfer_student
    // Forms any department makes (0376). A family answers in the family portal.
    case forms_home
    case form_choices
    case save_form
    case submit_form
    case form_version
    case decide_form
    case close_form
    case remind_form
    case form_to_answer
    case send_form_answer
    case form_answers_list
    case form_answer
    case decide_form_answer
    case form_adults
    case record_paper_answer
    // Rental close-out, the district's own energy numbers, transfers and teams (0373, 0374). A family asks and answers on
    // the family portal, and a deposit is approved and paid in Business and Finance on the website.
    case close_out_rental
    case rental_closeouts
    case propose_cancel_refund
    case energy_data_sources
    case enter_utility_bill
    case load_meter_readings
    case transfers_overview
    case transfer_detail
    case decide_transfer
    case answer_transfer
    case enter_transfer
    case save_transfer_seats
    case athletics_overview
    case athletic_team
    case save_athletic_team
    case save_athletic_form
    case set_team_coach
    case set_team_player
    case record_athletic_item
    // Devices, books and materials checked out to students (0378). A family sees its own in the family portal.
    case check_out
    case check_in
    case checkout_overview
    case checkout_students
    case checkout_student
    case checkout_item
    case record_item_loss
    case take_back_item_loss
    case start_item_count
    case count_items
    case item_count
    case close_item_count
    case checkout_lists
    case save_material_title
    case save_material_copies
    case save_checkout_price
    case set_checkout_campus
    case withdraw_student
    // Attendance follow-up and discipline limits (0366, 0367)
    case add_packet_paper
    case assign_discipline_action
    case attendance_follow_up
    case attendance_follow_up_student
    case attendance_letter
    case attendance_packet
    case close_attendance_follow_up
    case complete_discipline_reminder
    case decide_attendance_letter
    case decide_discipline_request
    case decide_student_limit
    case discipline_limits
    case draft_attendance_letter
    case email_attendance_letter
    case prepare_attendance_packet
    case record_attendance_step
    case record_letter_delivery
    case record_packet_result
    case review_attendance_packet
    case save_attendance_letter
    case save_attendance_template
    case save_student_limit
    // Next year, look-alike students, terms and Compare (0404 to 0407)
    case next_year_overview
    case plan_next_year
    case set_campus_feeder
    case set_next_year
    case approve_next_year
    case rehearse_next_year
    case start_next_year
    case undo_next_year
    case registration_matches
    case same_students
    case mark_students_differ
    case save_school_term
    case remove_school_term
    case comparison_history
    case compare_students
    case finish_comparison
    case student_schedule
    case suggest_schedule
    case place_student
    // Courses for staff (0409)
    case staff_courses_overview
    case staff_course_edit
    case save_staff_course
    case set_staff_course_status
    case staff_course_people
    case my_staff_courses
    case staff_course
    case start_staff_course
    case do_course_step
    // The person's own notices and how they want each kind (0146)
    case my_notifications
    case mark_notification_read
    case save_notification_prefs
    // Technology screens (0298)
    case technology_app_overview
    case technology_app_supplies
    case technology_app_replacement
    case technology_app_plan_lines
    case technology_app_purchasing
    case technology_app_team
    case technology_app_automations
    case equipment_search
    case save_device
    case it_device
    case change_device
    case it_find_devices
    case it_tickets_page
    case request_restock
    case adjust_it_stock
    case create_replacement_plan
    case adopt_replacement_plan
    case archive_replacement_plan
    case receive_po
    case approve_department_requisition
    case return_department_requisition
    case team_locations
    case net_overview
    case net_search
    case net_ups_list
    case net_node
    case net_ack
    case net_open_ticket
    case net_set_maintenance
    case net_discovery_state
    case net_save_discovery_config
    case net_revoke_collector
    case net_demo_discover
    case net_discovered_list
    case net_apply_discovered
    case net_save_sites
    case net_place_discovered
    case net_save_ups
    case cyber_overview
    case cyber_run_audit
    case cyber_set_applies
    case cyber_record_evidence
    case cyber_log_incident
    case cyber_incident_step
    case cyber_record_training
    case cyber_update_staff_training
    case cyber_people_options
    case cyber_save_settings
    case cyber_save_app
    case cyber_save_metric
    case cyber_clear_prohibited
    case cyber_audit_run
    // Business and Finance screens, to read (0297)
    case business_app_screen
    // Where my pay goes (0606, 0610): the person's own bank account, Social Security number, and name and address
    case my_numbers
    case save_my_number
    // My own W-2 figures, to view and print (0865)
    case my_w2s
    case w2_paper
    // Scan or send any document (0310, 0311): what it looks like and what the person can do with it, then the step they
    // confirm: a receipt for reimbursement or for their own district card, a delivery received into stock, a paper for
    // a vendor's file, a document kept, or a contract sent for review and read back. Each checks again who may.
    case recognize_document
    case receipt_form
    case submit_receipt
    case attach_card_receipt
    case delivery_form
    case record_delivery
    // An order by its lines: read it, count what came, and send something back (0379)
    case order_lines
    case record_return
    case vendor_matches
    case file_vendor_paper
    case keep_document
    case contract_review_form
    case submit_contract_review
    case contract_review
    // Students and families (0550 to 0553): who is asking, their screens, and what they may do; a student's own work and quizzes
    case family_app
    case family_screen
    case student_app
    case student_screen
    case family_news
    case link_family_account
    case link_student_account
    case write_to_teacher
    case write_to_family
    case write_to_a_family
    case pause_family_thread
    case start_family_payment
    case finish_practice_payment
    case add_student_charge
    case close_student_charge
    case lunch_below_zero_file
    case save_school_event
    case cancel_school_event
    case send_registration
    case report_absence
    case acknowledge_progress_notice
    case send_family_form
    case request_material_review
    case invite_family
    case change_family_access
    case cancel_family_invitation
    case ask_transfer
    case withdraw_transfer
    case my_work_detail
    case save_draft
    case submit_work
    case unsubmit_work
    // Class work without a signal, and each person's notices about classes (0686)
    case submit_work_later
    case my_work_to_take
    case grading_to_take
    case grade_work_later
    case add_work_comment_later
    case save_class_notices
    // Class lists from the district's student system, and grades back to it (0690)
    case ask_class_lists
    case decide_class_lists
    case match_in_student_system
    case try_sample_class_lists
    case send_grades
    case decide_grade_send
    case grade_file
    case save_student_system
    case save_student_sign_in
    // Whether a teacher's drafting help is on, and why it isn't (0687)
    case teacher_draft_ready
    case my_quiz
    case start_quiz
    case save_quiz_answers
    case hand_in_quiz
    // Board and Governance and Communications screens (0301): the readers, then each website step those screens take
    case governance_app_screen
    // Core's lists (0375)
    case core_app_screen
    case communications_app_screen
    case file_document
    case add_impact_obligation
    case answer_trustee_question
    case approve_alert_template
    case approve_message
    case attach_item_document
    case build_board_packet
    case cancel_message
    case change_closed_record
    case confirm_posting
    case correct_segment
    case decide_policy_finding
    case draft_message
    case draft_minutes
    case edit_minutes
    case file_closed_record
    case file_policy
    case link_finding_revision
    case load_transcript
    case mark_item_ready
    case move_impact
    case move_policy_revision
    case note_item_outcome
    case open_closed_record
    case place_agenda_item
    case preview_audience
    case publish_agenda
    case publish_board_packet
    case raise_policy_finding
    case record_item_review
    case record_minutes_approval
    case record_motion
    case record_policy_action
    case record_policy_review
    case record_trustee_training
    case reopen_agenda
    case run_policy_audit
    case save_agenda_item
    case save_agenda_section
    case save_board_meeting
    case save_board_member
    case save_impact
    case save_law_change
    case save_mark
    case save_message_version
    case approve_message_version
    case save_alert_template
    case save_comm_audience
    case remove_comm_audience
    case save_non_business_day
    case save_obligation
    case save_policy
    case save_policy_revision
    case save_recording
    case save_training_requirement
    case record_training
    // Who a required training is for, the list as a file, and training sessions (0834, 0835)
    case training_pick_add
    case training_pick_remove
    case training_status_file
    case training_session_save
    case training_session_cancel
    case training_sign_up
    case training_give_up
    // New hire papers, the I-9, personnel files and the State's list of new hires (0870 to 0874)
    case file_w4
    case i9_name_person
    case i9_section1
    case i9_section2
    case i9_supplement_b
    case i9_reopen
    case start_hire_papers
    case hire_notice_add
    case hire_notice_end
    case hire_notice_send
    case mark_new_hire_reported
    case personnel_file_add
    case personnel_file_open
    case personnel_file_take_out
    case personnel_kind_save
    case personnel_kinds_start
    case personnel_file_path
    // One applicant (0875)
    case hr_app_application
    case hr_app_application_file
    case schedule_interview
    case update_interview
    case score_interview
    case add_application_note
    case add_reference
    case request_reference
    case record_reference
    case training_sign_in
    case training_mark_here
    case training_session_finish
    case training_transcript_paper
    case training_roster_paper
    case send_alert
    case send_revision_to_board
    case set_aside_law_change
    case set_impact_policy
    case set_minutes_status
    case set_trustee_access
    case strike_mark
    case strike_motion
    case strike_trustee_training
    case submit_message
    case verify_law_change
    case withdraw_agenda_item
    case withdraw_board_packet
    // Screens described once for the website and the phone (0450): the reader, then the website's own steps
    case start_attendance_map
    case save_attendance_area
    case remove_attendance_area
    case load_attendance_areas
    case put_away_attendance_map
    case adopt_attendance_map
    case count_homes_into_blocks
    case save_facility_need
    case close_facility_need
    case find_facility_needs
    case save_unit_cost
    case save_capital_plan
    case set_plan_money
    case pick_plan_need
    case share_capital_plan
    case save_campus_capacity
    case save_facility_plan_part
    case remove_facility_plan_part
    case record_plan_presentation
    case save_project_cash
    case load_schedule
    case mark_key_date
    case start_closeout
    case save_closeout_item
    case decide_closeout_item
    case save_handover_equipment
    case hand_over_equipment
    case save_field_report
    case sign_field_report
    case add_field_report_note
    case save_field_item
    case fix_field_item
    case close_field_item
    case withdraw_field_item
    case add_project_file
    case save_site_meeting
    case save_site_action
    case finish_site_action
    case save_site_material
    case add_drawing_sheet
    case share_drawing_sheet
    case add_drawing_mark
    case remove_drawing_mark
    case save_model_link
    case remove_model_link
    case invite_contractor
    case change_contractor_access
    case resend_contractor_invite
    case save_sub_payment
    // Human Resource's hiring desk, job descriptions, contracts, pay plans and service records, and every employee's My job
    // (0570 to 0575). Making pay rates from a plan, and saying there is money for a position, stay on the website.
    case answer_my_contract
    case answer_offer_request
    case answer_resignation
    case approve_loaded_postings
    case approve_pay_plan
    case change_applicants
    case change_contract_season
    case close_contract_season
    case close_service_year
    case comment_job_description
    case contract_board_paper
    case contract_paper
    case copy_pay_plan
    case decide_position
    case issue_service_record
    case job_description_paper
    case link_job_description
    case move_application
    case open_contract_season
    case place_people
    case place_person
    case put_away_pay_plan
    case recommend_all_contracts
    case recommend_contract
    case record_contract_board
    case record_contract_notice
    case record_paper_contract
    case remove_service_year
    case request_position
    case review_contracts
    case save_contract_words
    case save_job_description
    case save_pay_plan
    case save_pay_plan_line
    case save_pay_stipend
    case save_service_request
    case save_service_year
    case screen_application
    case send_contracts
    case send_resignation
    case service_record_paper
    case set_retiree
    case sign_my_job_description
    case submit_pay_plan
    case take_back_position_request
    case take_back_resignation
    case verify_service_years
    // Raise options, benefits sign-up and the 1095-C (0616 to 0618)
    case save_raise_option
    case set_raise_for_plan
    case take_out_raise_option
    case choose_raise_option
    case share_raise_option
    case save_benefit_year
    case save_benefit_plan
    case take_out_benefit_plan
    case open_benefit_year
    case close_benefit_sign_up
    case check_benefits
    case accept_plain_benefits
    case save_my_family
    case take_off_my_family
    case start_my_life_event
    case drop_my_choices
    case choose_my_benefit
    case send_my_benefits
    case save_health_form_year
    case fix_health_months
    case undo_health_fixes
    case finish_health_forms
    case health_form_paper
    // Shop (0620)
    case add_to_cart
    case buy_again
    case change_cart_line
    case send_cart
    case shared_screen
    case start_enrollment_outlook
    case change_enrollment_figure
    case save_enrollment_births
    case share_enrollment_outlook
    case hold_meeting
    // Planning and Funding and Public Information screens (0300): the two readers, and each website function the
    // screens' steps call (each checks again who may)
    case planning_app_screen
    case pir_app_screen
    case planning_app_record_meeting
    case pir_attach_upload
    case delegate_task
    case pf_create_plan
    case pf_submit_plan
    case pf_revise_plan
    case pf_copy_plan_forward
    case pf_record_board_action
    case pf_save_need
    case pf_save_goal
    case pf_save_objective
    case pf_save_strategy
    case pf_save_funding
    case pf_withdraw_funding
    case pf_save_action
    case pf_set_strategy_status
    case pf_record_measurement
    case pf_set_addresses
    case pf_save_review_window
    case pf_save_committee
    case pf_save_committee_member
    case pf_end_committee_member
    case pf_save_meeting
    case pf_save_priority
    case fp_save_grant
    case fp_add_amendment
    case fp_set_allocation
    case fp_save_requirement
    case fp_activate_template
    case fp_mark_not_applicable
    case fp_link_plan
    // A plan on paper and in public, and a grant's list with its files (0365)
    case pf_plan_paper
    case pf_publish_plan
    case pf_unpublish_plan
    case fp_package
    case pir_intake
    case pir_assign
    case pir_update_assignment
    case pir_cancel_assignment
    case pir_send_back
    case pir_record_event
    case pir_correct_event
    case pir_withdraw_by_rule
    case pir_update
    case pir_note
    case pir_set_status
    case pir_certify
    case pir_save_nonbusiness_day
    case pir_remove_nonbusiness_day
    case pir_set_reading
    case pir_search_records
    case pir_queue_search
    case pir_cancel_search
    case pir_explain_sources
    case pir_decide_suggestion
    case pir_suggest
    case pir_review_items
    case pir_save_connector
    case pir_verify_connector
    case pir_save_source
    case pir_retire_source
    // Release (0371): prepare a set and mark it, decide a set another person prepared, send it, end a link, pull a set
    // back; and counsel's own reasons to withhold
    case pir_release
    case pir_file_path
    case pir_file_add
    case pir_file_treat
    case pir_file_remove
    case pir_mark_add
    case pir_mark_change
    case pir_released_copy
    case pir_set_submit
    case pir_set_take_back
    case pir_save_withhold_reason
    case pir_retire_withhold_reason
    case pir_set_decide
    case pir_deliver
    case pir_delivery_end
    case pir_set_pull_back
    // A second sign-in step (0288): the person's own status, recording a code that checked out, turning it off before
    // the last app is removed, the district's rule (read only on the phone), and a reset two administrators approve.
    // The authenticator apps themselves are added and removed with the sign-in service's own MFA API.
    case mfa_status
    case mfa_verified
    case mfa_turn_off
    case mfa_rules
    case mfa_resets_list
    case mfa_reset_request
    case mfa_reset_decide
    // District backups (0289): status and history to read. Run now goes through the district-backup service.
    // Keys, where copies go, approvals and downloads stay on the website.
    case backup_overview
    // A full copy of the district's records and the reporting copy, to read (0368); a list shared as a spreadsheet, which
    // the server allows and logs first; one search over the three asset lists, to read (0369)
    case district_copies_overview
    case reporting_copy_overview
    case log_list_download
    case asset_find
    // Board papers, policy, grievances, records and legal holds (0362 to 0364), each the website's own function. The
    // first is the district's public Board pages, read with or without a sign-in; the last three give a place for a file.
    case public_board_screen
    case public_districts
    case public_portals
    // The ways a district's students sign in, asked before anyone has (0690)
    case public_sign_in_ways
    // A public information request, filed and followed with no sign-in (0372)
    case public_request_page
    case public_request_submit
    case public_request_status
    case acknowledge_hold
    case add_grievance_file
    case add_hold_custodians
    case add_my_grievance_file
    case approve_destruction
    case approve_legal_change
    case ask_trustee_question
    case assign_grievance
    case assign_legal_role
    case board_paper
    case cancel_destruction
    case classify_records
    case confirm_copy_destroyed
    case decide_district_grievance
    case end_legal_role
    case enter_grievance
    case enter_grievance_appeal
    case execute_destruction
    case extend_hold_scope
    case file_closed_paper
    case file_public_grievance
    case grievance_file
    case my_grievance_file
    case my_grievance_step
    case note_grievance
    case open_closed_paper
    case place_hold
    case propose_legal_change
    case record_grievance_hearing
    case release_closed_paper
    case release_hold
    case remove_closed_paper
    case request_destruction
    case review_hold
    case send_grievance_back
    case set_grievance_hearing
    case set_grievance_named
    case set_policy_public
    case step_aside_from_grievance
    case trustee_closed_paper
    case trustee_paper
    case withdraw_trustee_question
    case board_file_path
    case my_grievance_file_path
    case link_trustee_account

    /// The few functions a person may read with no sign-in: a district's public pages.
    private static let publicPages: Set<ServerCall> = [.public_board_screen, .public_districts, .public_portals, .public_sign_in_ways,
                                                        .public_request_page, .public_request_submit, .public_request_status]
    public var isPublic: Bool { Self.publicPages.contains(self) }
    /// The doors of the picture view for young children (0692). The app never sends anybody's sign-in with one of these.
    public var isForChildren: Bool { rawValue.hasPrefix("public_picture_") }
}

/// The one way the assistant reaches the server. The app's own client implements it; tests use a pretend one.
public protocol ServerTransport: Sendable {
    func call(_ function: ServerCall, _ args: JSONValue) async throws -> JSONValue
}

public enum ServerError: Error, Equatable, Sendable {
    case notSetUp
    case signedOut
    case rejected(status: Int, code: String?, message: String)
    case transport(String)
    case unreadable

    public var message: String {
        switch self {
        case .notSetUp: return "Open K12 Stack and add your district's server first."
        case .signedOut: return "Open K12 Stack and sign in first."
        case let .rejected(status, code, message): return Self.plain(status: status, code: code, message: message)
        case let .transport(message): return "I could not reach K12 Stack. \(message)"
        case .unreadable: return "K12 Stack sent an answer I could not read."
        }
    }

    /// What a person reads when the server says no. A message a stack wrote for people (raised as P0001 and the like,
    /// or a refusal from sign-in) is shown as it is. The database's own errors, such as a call that ran past its time
    /// limit or a broken query, are never shown raw: they become plain words and a way forward.
    public static func plain(status: Int, code: String?, message: String) -> String {
        let code = code ?? ""
        if code == "57014" || message.localizedCaseInsensitiveContains("statement timeout")
            || message.localizedCaseInsensitiveContains("canceling statement") {
            return "K12 Stack took too long to answer. Try again in a moment."
        }
        if code == "42501" || message.localizedCaseInsensitiveContains("permission denied") {
            return "You don't have access to that in K12 Stack."
        }
        if code.hasPrefix("P0") { return message }
        if code.isEmpty && status < 500 { return message }
        return "Something went wrong in K12 Stack. Try again in a moment. If it keeps happening, tell your district's K12 Stack team."
    }

    /// The server has no such function yet (a database older than the app expects).
    public var isMissingFunction: Bool {
        if case let .rejected(status, code, _) = self { return code == "PGRST202" || status == 404 }
        return false
    }

    /// The first readable message in an error body from the API or from sign-in.
    public static func from(status: Int, body: Data) -> ServerError {
        let json = (try? JSONValue.parse(body)) ?? .null
        let message = json["message"]?.string ?? json["error_description"]?.string ?? json["msg"]?.string
            ?? json["error"]?.string ?? json["reason"]?.string
            ?? (status == 429 ? "Too many tries. Wait a minute and try again." : "K12 Stack answered with an error (\(status)).")
        return .rejected(status: status, code: json["code"]?.string ?? json["error_code"]?.string, message: message)
    }
}

/// Where the district's K12 Stack is. The key is the publishable one, the same one the web App ships in the
/// browser: row-level security protects the data, not this key. A secret key is refused.
public struct ServerAddress: Codable, Sendable, Equatable {
    public enum Problem: Error, Equatable, Sendable {
        case notAnAddress, notHTTPS, missingKey, secretKey

        public var message: String {
            switch self {
            case .notAnAddress: return "That is not a server address."
            case .notHTTPS: return "The server address must start with https."
            case .missingKey: return "The publishable key is missing."
            case .secretKey: return "That is a secret key. Use the publishable key, the one the web App uses."
            }
        }
    }

    public let url: URL
    public let key: String
    /// The district's K12 Stack on the web, for opening the records behind an answer.
    public let web: URL?

    public init(url rawURL: String, key rawKey: String, web rawWeb: String? = nil) throws {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var parts = URLComponents(string: trimmed), let host = parts.host, !host.isEmpty else { throw Problem.notAnAddress }
        guard parts.scheme?.lowercased() == "https" else { throw Problem.notHTTPS }
        parts.query = nil
        parts.fragment = nil
        parts.path = Self.basePath(parts.path)
        guard let cleaned = parts.url else { throw Problem.notAnAddress }
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw Problem.missingKey }
        guard !Self.isSecret(key) else { throw Problem.secretKey }
        url = cleaned
        self.key = key
        if let rawWeb, let webParts = URLComponents(string: rawWeb.trimmingCharacters(in: .whitespacesAndNewlines)),
           webParts.scheme?.lowercased() == "https", webParts.host?.isEmpty == false {
            web = webParts.url
        } else {
            web = nil
        }
    }

    /// A setup link a district hands out, often as a QR code: k12stack://setup?url=...&key=...&web=...
    public init?(setupLink: URL) {
        guard setupLink.scheme?.lowercased() == ServerRequests.callbackScheme, setupLink.host?.lowercased() == "setup",
              let items = URLComponents(url: setupLink, resolvingAgainstBaseURL: false)?.queryItems
        else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard let url = value("url"), let key = value("key"),
              let address = try? ServerAddress(url: url, key: key, web: value("web"))
        else { return nil }
        self = address
    }

    /// The server's own address, without a trailing slash or the ending of one of its services ("/rest/v1"),
    /// which people often copy from the dashboard. The app adds those endings itself, so a second one fails.
    static func basePath(_ raw: String) -> String {
        var path = raw
        var changed = true
        while changed {
            changed = false
            while path.hasSuffix("/") { path.removeLast(); changed = true }
            for ending in ["/rest/v1", "/auth/v1", "/functions/v1", "/storage/v1", "/graphql/v1"]
            where path.lowercased().hasSuffix(ending) {
                path.removeLast(ending.count)
                changed = true
            }
        }
        return path
    }

    /// A key that would let the app act as the server itself. It must never be on a phone.
    static func isSecret(_ key: String) -> Bool {
        if key.hasPrefix("sb_secret_") || key.contains("service_role") { return true }
        let parts = key.split(separator: ".")
        guard parts.count == 3 else { return false }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload), let json = try? JSONValue.parse(data) else { return false }
        return json["role"]?.string == "service_role"
    }

    /// A path inside K12 Stack ("#/business_office/inventory") as a web address, when the district gave one.
    public func webLink(_ path: String?) -> URL? {
        guard let web, let path, path.hasPrefix("#/") else { return nil }
        var base = web.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        return URL(string: base + "/" + path)
    }
}

/// The signed-in session, kept in the Keychain. Nothing else on the phone holds it.
public struct SessionTokens: Codable, Sendable, Equatable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    /// A demo session: a temporary visitor of the made-up demo district, not a staff account.
    public var isAnonymous: Bool
    public var email: String?
    /// Signed in with an emailed code for a district's public pages (a parent, a trustee), not as staff (0362).
    public var forPublicPages: Bool?

    public init(accessToken: String, refreshToken: String, expiresAt: Date, isAnonymous: Bool, email: String? = nil) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        self.isAnonymous = isAnonymous
        self.email = email
    }

    /// From the sign-in service's token answer.
    public init?(tokenReply json: JSONValue, now: Date = Date()) {
        guard let access = json["access_token"]?.string, !access.isEmpty,
              let refresh = json["refresh_token"]?.string, !refresh.isEmpty
        else { return nil }
        accessToken = access
        refreshToken = refresh
        if let at = json["expires_at"]?.number {
            expiresAt = Date(timeIntervalSince1970: at)
        } else {
            expiresAt = now.addingTimeInterval(json["expires_in"]?.number ?? 3600)
        }
        isAnonymous = json["user"]?["is_anonymous"]?.bool ?? false
        email = json["user"]?["email"]?.string.flatMap { $0.isEmpty ? nil : $0 }
    }

    public func needsRefresh(now: Date = Date()) -> Bool {
        expiresAt.timeIntervalSince(now) < 90
    }
}

/// Builds every request the app sends. Pure, so each one can be read and tested without a network.
public struct ServerRequests: Sendable, Equatable {
    public static let callbackScheme = "k12stack"
    public static let redirect = "k12stack://auth-callback"

    public let address: ServerAddress

    public init(address: ServerAddress) {
        self.address = address
    }

    private func endpoint(_ path: String, query: [URLQueryItem] = []) -> URL {
        var parts = URLComponents(url: address.url, resolvingAgainstBaseURL: false) ?? URLComponents()
        parts.path += path
        if !query.isEmpty { parts.queryItems = query }
        return parts.url ?? address.url
    }

    private func request(_ method: String, _ url: URL, accessToken: String?, body: JSONValue? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue(address.key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let accessToken { request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization") }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body.data
        }
        return request
    }

    // MARK: Server functions

    /// One server function, run as the signed-in person. This is the only way the app reads or changes anything.
    public func rpc(_ function: ServerCall, args: JSONValue, accessToken: String) -> URLRequest {
        let body: JSONValue = args.object == nil ? .object([:]) : args
        return request("POST", endpoint("/rest/v1/rpc/\(function.rawValue)"), accessToken: accessToken, body: body)
    }

    /// A district's public pages, read with no sign-in. Nil for any other function: those need a person.
    public func publicRPC(_ function: ServerCall, args: JSONValue) -> URLRequest? {
        guard function.isPublic || function.isForChildren else { return nil }
        return request("POST", endpoint("/rest/v1/rpc/\(function.rawValue)"), accessToken: nil, body: args.object == nil ? .object([:]) : args)
    }

    /// One of the district's own services (EdgeFunction), run as the signed-in person. It may take longer than a
    /// database function, because it may wait on a model.
    /// A service with more than one route (district-backup) takes the route as `?do=`: lower-case letters and dashes.
    public func function(_ function: EdgeFunction, route: String? = nil, body: JSONValue, accessToken: String) -> URLRequest {
        var query: [URLQueryItem] = []
        if let route, Self.isRoute(route) { query.append(URLQueryItem(name: "do", value: route)) }
        var made = request("POST", endpoint("/functions/v1/\(function.rawValue)", query: query), accessToken: accessToken, body: body)
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// A service a young child's word opens, with no sign-in. Nil for any other.
    public func publicFunction(_ function: EdgeFunction, body: JSONValue) -> URLRequest? {
        guard function.isPublic else { return nil }
        var made = request("POST", endpoint("/functions/v1/\(function.rawValue)"), accessToken: nil, body: body)
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    static func isRoute(_ route: String) -> Bool {
        !route.isEmpty && route.count <= 40 && route.allSatisfy { ($0.isASCII && $0.isLowercase) || $0 == "-" }
    }

    public static let functionTimeout: TimeInterval = 75

    // MARK: Photos

    /// The one bucket the phone stores into or reads from (Facilities 0235), always as the signed-in person.
    public static let photoBucket = "work-order-photos"

    /// A storage path the server handed out: "<org>/<WO-n or IT-n>/<sha256>.<jpg|heic|png>", nothing else.
    public static func isPhotoPath(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 3, UUID(uuidString: String(parts[0])) != nil,
              parts[1].hasPrefix("WO-") || parts[1].hasPrefix("IT-"), parts[1].dropFirst(3).allSatisfy(\.isNumber), parts[1].count > 3 else { return false }
        let file = parts[2].split(separator: ".")
        guard file.count == 2, file[0].count == 64, file[0].allSatisfy({ $0.isHexDigit && !$0.isUppercase }),
              ["jpg", "heic", "png"].contains(String(file[1])) else { return false }
        return true
    }

    private func photoURL(_ path: String, authenticated: Bool) -> URL {
        endpoint("/storage/v1/object/\(authenticated ? "authenticated/" : "")\(Self.photoBucket)/\(path)")
    }

    /// Store one photo at the path work_order_photo_path gave. Nil if the path is not one.
    public func uploadPhoto(_ jpeg: Data, path: String, accessToken: String) -> URLRequest? {
        guard Self.isPhotoPath(path) else { return nil }
        var made = request("POST", photoURL(path, authenticated: false), accessToken: accessToken)
        made.setValue(path.hasSuffix(".png") ? "image/png" : path.hasSuffix(".heic") ? "image/heic" : "image/jpeg",
                      forHTTPHeaderField: "Content-Type")
        // A repeat of the same photo is the same file: say so rather than fail.
        made.setValue("true", forHTTPHeaderField: "x-upsert")
        made.httpBody = jpeg
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// Read one stored photo, as the signed-in person. Nil if the path is not one.
    public func downloadPhoto(path: String, accessToken: String) -> URLRequest? {
        guard Self.isPhotoPath(path) else { return nil }
        var made = request("GET", photoURL(path, authenticated: true), accessToken: accessToken)
        made.setValue("image/*", forHTTPHeaderField: "Accept")
        return made
    }

    // MARK: Class files

    /// The bucket for files of a class (Teaching and Learning 0400): what a teacher hands out and a student turns in.
    public static let classFileBucket = "learning-files"

    /// A storage path learning_file_path gave: "<org>/<class>/shared/<sha256>.<ext>" for a file of the class, or
    /// "<org>/<class>/work/<assignment>/<student>/<sha256>.<ext>" for a student's work. Nothing else.
    public static func isClassFilePath(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4 || parts.count == 6, UUID(uuidString: parts[0]) != nil, UUID(uuidString: parts[1]) != nil else { return false }
        if parts.count == 4 {
            guard parts[2] == "shared" else { return false }
        } else {
            // A student's own files, or a teacher's voice comment on them (0592)
            guard parts[2] == "work" || parts[2] == "voice", UUID(uuidString: parts[3]) != nil, UUID(uuidString: parts[4]) != nil else { return false }
        }
        return parts[parts.count - 1].range(of: #"^[0-9a-f]{64}\.[a-z0-9]{2,5}$"#, options: .regularExpression) != nil
    }

    /// A described screen names a file of a class as "class-files/<path>" (0553), so it is read from that bucket. Nil for
    /// anything else.
    public static func classFilePath(_ path: String) -> String? {
        guard path.hasPrefix("class-files/") else { return nil }
        let rest = String(path.dropFirst("class-files/".count))
        return isClassFilePath(rest) ? rest : nil
    }

    /// Store one file of a class at the path the server gave. The same file twice is the same file, and the bucket
    /// says so with a conflict. Nil if the path is not one.
    public func uploadClassFile(_ data: Data, path: String, accessToken: String) -> URLRequest? {
        guard Self.isClassFilePath(path) else { return nil }
        let ext = path.split(separator: ".").last.map(String.init) ?? ""
        var made = request("POST", endpoint("/storage/v1/object/\(Self.classFileBucket)/\(path)"), accessToken: accessToken)
        made.setValue(UploadedDocument.mimeType(ext), forHTTPHeaderField: "Content-Type")
        made.httpBody = data
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// Read one file of a class, as the signed-in person. The bucket's own rule checks them again. Nil if the path is
    /// not one.
    public func downloadClassFile(path: String, accessToken: String) -> URLRequest? {
        guard Self.isClassFilePath(path) else { return nil }
        var made = request("GET", endpoint("/storage/v1/object/authenticated/\(Self.classFileBucket)/\(path)"), accessToken: accessToken)
        made.setValue("*/*", forHTTPHeaderField: "Accept")
        return made
    }

    // MARK: Documents

    /// The bucket for a district's documents (Core 0125): pay applications, invoices and quotes sent from the phone.
    public static let documentBucket = "district-documents"

    /// A storage path document_upload_path gave: "<org>/<sha256>.<ext>" with a kind the bucket takes, nothing else.
    /// A made-up drawing of the demo district ships with the website, so it opens in every copy of the demo. Nil for any
    /// other path.
    public static func sampleURL(_ path: String) -> URL? {
        guard path.range(of: #"^sample/[a-z0-9-]+\.(pdf|jpg|wav)$"#, options: .regularExpression) != nil else { return nil }
        return URL(string: "https://app.k12stack.org/app/samples/" + path.dropFirst(7))
    }

    public static func isDocumentPath(_ path: String) -> Bool {
        // "<org>/<sha256>.<ext>", or a contractor's own folder between the two (0462)
        var parts = path.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count == 3, UUID(uuidString: String(parts[1])) != nil { parts.remove(at: 1) }
        guard parts.count == 2, UUID(uuidString: String(parts[0])) != nil else { return false }
        let file = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        guard file.count == 2, file[0].count == 64, file[0].allSatisfy({ $0.isHexDigit && !$0.isUppercase }),
              UploadedDocument.extensions.contains(String(file[1])) else { return false }
        return true
    }

    /// A file on an opened bid (0481): "sealed-bids/<org>/<firm>/<sha256>.<ext>", in a bucket of its own.
    public static func isBidPath(_ path: String) -> Bool {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        return parts.count == 4 && parts[0] == "sealed-bids" && UUID(uuidString: parts[2]) != nil && isDocumentPath(parts[1] + "/" + parts[3])
    }

    /// Store one document at the path document_upload_path gave, as the signed-in person. The bucket's own rule
    /// keeps it inside the person's district. Nil if the path is not one.
    public func uploadDocument(_ data: Data, path: String, accessToken: String) -> URLRequest? {
        guard Self.isDocumentPath(path), let ext = path.split(separator: ".").last else { return nil }
        var made = request("POST", endpoint("/storage/v1/object/\(Self.documentBucket)/\(path)"), accessToken: accessToken)
        made.setValue(UploadedDocument.mimeType(String(ext)), forHTTPHeaderField: "Content-Type")
        // The same file again is the same document: say so rather than fail.
        made.setValue("true", forHTTPHeaderField: "x-upsert")
        made.httpBody = data
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// The document a signer signs, by the signing link's token (the district's signatures service, 0204): the same
    /// file the signer's page opens. Nothing but the token says which one.
    public func signatureFile(token: String, accessToken: String) -> URLRequest? {
        guard token.count <= 200, token.range(of: #"^[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)?$"#, options: .regularExpression) != nil else { return nil }
        let url = endpoint("/functions/v1/\(EdgeFunction.signatures.rawValue)", query: [URLQueryItem(name: "do", value: "file"), URLQueryItem(name: "t", value: token)])
        var made = request("GET", url, accessToken: accessToken)
        made.setValue("application/pdf", forHTTPHeaderField: "Accept")
        return made
    }

    /// The private store for records to release (0371), and a path in it that pir_file_path gave:
    /// "<district>/<request>/<sha256>.pdf", nothing else.
    public static let releaseBucket = "public-records"
    public static func isReleasePath(_ path: String) -> Bool {
        path.range(of: "^[0-9a-f-]{36}/[0-9a-f-]{36}/[0-9a-f]{64}\\.pdf$", options: .regularExpression) != nil
    }

    /// Store a record's PDF, or the copy made of it, as the signed-in person. The bucket's own rule checks who. Nil if
    /// the path is not one.
    public func uploadRelease(_ data: Data, path: String, accessToken: String) -> URLRequest? {
        guard Self.isReleasePath(path) else { return nil }
        var made = request("POST", endpoint("/storage/v1/object/\(Self.releaseBucket)/\(path)"), accessToken: accessToken)
        made.setValue("application/pdf", forHTTPHeaderField: "Content-Type")
        made.httpBody = data
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// One file of a set of records to release (0371): the original, or what goes out, from the district's pir-release
    /// service, which asks the database as this person and logs that it was opened. Nil if the id is not one.
    public func releaseFile(_ file: String, which: String, accessToken: String) -> URLRequest? {
        guard UUID(uuidString: file) != nil, which == "original" || which == "released" else { return nil }
        var made = function(.pirReleaseStaff, body: .object(["file": .string(file), "which": .string(which)]), accessToken: accessToken)
        made.setValue("application/pdf", forHTTPHeaderField: "Accept")
        return made
    }

    /// Read one stored document, as the signed-in person. The bucket's own rule keeps it inside the person's district.
    /// Nil if the path is not one.
    public func downloadDocument(path: String, accessToken: String) -> URLRequest? {
        if Self.isBidPath(path) {
            var made = request("GET", endpoint("/storage/v1/object/authenticated/\(path)"), accessToken: accessToken)
            made.timeoutInterval = Self.functionTimeout
            return made
        }
        guard Self.isDocumentPath(path) else { return nil }
        var made = request("GET", endpoint("/storage/v1/object/authenticated/\(Self.documentBucket)/\(path)"), accessToken: accessToken)
        made.setValue("*/*", forHTTPHeaderField: "Accept")
        return made
    }

    // MARK: Stored files of any of the district's private places (0362, 0364)

    private func storedURL(_ file: StoredFile, reading: Bool) -> URL {
        endpoint("/storage/v1/object/\(reading ? "authenticated/" : "")\(file.bucket)/\(file.path)")
    }

    /// Read a stored file, as the signed-in person. The place's own rule decides again who may.
    public func readStored(_ file: StoredFile, accessToken: String) -> URLRequest? {
        guard file.isStored else { return nil }
        var made = request("GET", storedURL(file, reading: true), accessToken: accessToken)
        made.setValue("*/*", forHTTPHeaderField: "Accept")
        return made
    }

    /// Store a file where the server said to put it.
    public func putStored(_ file: StoredFile, data: Data, accessToken: String) -> URLRequest? {
        guard file.isStored, let ext = file.ext else { return nil }
        var made = request("POST", storedURL(file, reading: false), accessToken: accessToken)
        made.setValue(UploadedDocument.mimeType(ext), forHTTPHeaderField: "Content-Type")
        made.httpBody = data
        made.timeoutInterval = Self.functionTimeout
        return made
    }

    /// Remove a stored file, for a record whose destruction was approved. The place's own rule allows only that file.
    public func removeStored(_ file: StoredFile, accessToken: String) -> URLRequest? {
        guard file.isStored else { return nil }
        return request("DELETE", storedURL(file, reading: false), accessToken: accessToken)
    }

    /// One of the demo's own papers, served with the website and holding nothing real.
    public func sample(_ file: StoredFile) -> URLRequest? {
        guard let name = file.sampleName, let web = address.webLink("#/") else { return nil }
        var parts = URLComponents(url: web, resolvingAgainstBaseURL: false)
        parts?.fragment = nil
        let folder = (parts?.path ?? "").replacingOccurrences(of: #"/+$"#, with: "", options: .regularExpression)
        parts?.path = folder + "/app/samples/" + name
        guard let url = parts?.url else { return nil }
        var made = URLRequest(url: url)
        made.timeoutInterval = 20
        return made
    }

    // MARK: Sign-in

    /// Emails a sign-in code to a parent, a trustee or anyone else with no staff account, as the district's page does.
    /// Nil when it is not a whole address.
    public func emailCode(_ email: String) -> URLRequest? {
        guard let email = Self.wholeEmail(email) else { return nil }
        return request("POST", endpoint("/auth/v1/otp"), accessToken: nil, body: .object(["email": .string(email), "create_user": .bool(true)]))
    }

    /// Trades the emailed code for a session. Nil when the code is not six to ten digits.
    public func checkEmailCode(_ email: String, code: String) -> URLRequest? {
        let digits = code.filter { $0.isASCII && $0.isNumber }
        guard let email = Self.wholeEmail(email), (6...10).contains(digits.count) else { return nil }
        return request("POST", endpoint("/auth/v1/verify"), accessToken: nil,
                       body: .object(["type": .string("email"), "email": .string(email), "token": .string(digits)]))
    }

    public static func wholeEmail(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t.range(of: #"^[^@\s]+@[^@\s]+\.[^@\s]+$"#, options: .regularExpression) == nil ? nil : t
    }

    /// Which sign-in providers the district turned on.
    public func authSettings() -> URLRequest {
        request("GET", endpoint("/auth/v1/settings"), accessToken: nil)
    }

    /// The page to open in the system sign-in sheet. Microsoft needs the email scope or no email comes back.
    public func authorizeURL(provider: String, codeChallenge: String) -> URL {
        var items = [
            URLQueryItem(name: "provider", value: provider),
            URLQueryItem(name: "redirect_to", value: Self.redirect),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "s256"),
        ]
        if provider == "azure" { items.append(URLQueryItem(name: "scopes", value: "email")) }
        return endpoint("/auth/v1/authorize", query: items)
    }

    /// Reads the code (or the error) from the address the sign-in sheet came back with.
    public func authorizationCode(from callback: URL) throws -> String {
        guard callback.scheme?.lowercased() == Self.callbackScheme,
              let parts = URLComponents(url: callback, resolvingAgainstBaseURL: false)
        else { throw ServerError.unreadable }
        var items = parts.queryItems ?? []
        if let fragment = parts.fragment, !fragment.isEmpty {
            var extra = URLComponents()
            extra.percentEncodedQuery = fragment
            items += extra.queryItems ?? []
        }
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 }
        }
        if let code = value("code") { return code }
        if let message = value("error_description") ?? value("error") {
            throw ServerError.rejected(status: 400, code: nil, message: message.replacingOccurrences(of: "+", with: " "))
        }
        throw ServerError.unreadable
    }

    public func pkceToken(code: String, verifier: String) -> URLRequest {
        request("POST", endpoint("/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "pkce")]), accessToken: nil,
                body: .object(["auth_code": .string(code), "code_verifier": .string(verifier)]))
    }

    public func refresh(refreshToken: String) -> URLRequest {
        request("POST", endpoint("/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "refresh_token")]), accessToken: nil,
                body: .object(["refresh_token": .string(refreshToken)]))
    }

    /// A temporary visitor session for the demo district, as the web App starts one.
    public func anonymous() -> URLRequest {
        request("POST", endpoint("/auth/v1/signup"), accessToken: nil,
                body: .object(["data": .object([:]), "gotrue_meta_security": .object([:])]))
    }

    // MARK: A second sign-in step (the sign-in service's own MFA API, as the signed-in person)

    /// The signed-in account, with its authenticator apps under "factors".
    public func authUser(accessToken: String) -> URLRequest {
        request("GET", endpoint("/auth/v1/user"), accessToken: accessToken)
    }

    /// Start adding an authenticator app. The answer carries the otpauth link and the secret.
    public func mfaEnroll(name: String, accessToken: String) -> URLRequest {
        request("POST", endpoint("/auth/v1/factors"), accessToken: accessToken,
                body: .object(["factor_type": .string("totp"), "friendly_name": .string(name), "issuer": .string(SignInSecurity.issuer)]))
    }

    /// A challenge for one of the person's apps, answered with its code. Nil if the id is not a factor id.
    public func mfaChallenge(factor: String, accessToken: String) -> URLRequest? {
        guard SignInSecurity.isFactorID(factor) else { return nil }
        return request("POST", endpoint("/auth/v1/factors/\(factor)/challenge"), accessToken: accessToken, body: .object([:]))
    }

    /// The code for a challenge. The answer is a new session, which replaces the stored one exactly as a sign-in does.
    public func mfaVerify(factor: String, challenge: String, code: String, accessToken: String) -> URLRequest? {
        guard SignInSecurity.isFactorID(factor), SignInSecurity.isFactorID(challenge),
              let digits = SignInSecurity.code(code) else { return nil }
        return request("POST", endpoint("/auth/v1/factors/\(factor)/verify"), accessToken: accessToken,
                       body: .object(["challenge_id": .string(challenge), "code": .string(digits)]))
    }

    /// Remove one of the person's apps. Nil if the id is not a factor id.
    public func mfaUnenroll(factor: String, accessToken: String) -> URLRequest? {
        guard SignInSecurity.isFactorID(factor) else { return nil }
        return request("DELETE", endpoint("/auth/v1/factors/\(factor)"), accessToken: accessToken)
    }

    public func signOut(accessToken: String) -> URLRequest {
        request("POST", endpoint("/auth/v1/logout", query: [URLQueryItem(name: "scope", value: "local")]), accessToken: accessToken)
    }
}

/// RFC 7636 pieces that need no cryptography. The app hashes the verifier itself.
public enum PKCE {
    public static func verifier(fromRandomBytes bytes: [UInt8]) -> String {
        base64URL(Data(bytes))
    }

    public static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
